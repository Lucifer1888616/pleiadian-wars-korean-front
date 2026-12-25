extends Node
## All sound and music is synthesised at start-up; there are no recorded assets.

const RATE := 22050
var sounds := {}
var music := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _ui: AudioStreamPlayer
var _music: AudioStreamPlayer
var _next := 0
var enabled := true

func _ready() -> void:
	enabled = DisplayServer.get_name() != "headless"
	if not enabled:
		return
	sounds = {
		"rifle": _tone(0.14, 320, 70, 0.55), "photon": _tone(0.22, 1500, 380, 0.05), "plasma": _tone(0.25, 700, 120, 0.2),
		"sniper": _tone(0.4, 2200, 90, 0.3), "launcher": _tone(0.45, 180, 45, 0.6), "explosion": _tone(0.9, 110, 28, 0.85),
		"blade": _tone(0.3, 240, 520, 0.1), "repair": _tone(0.12, 900, 1100, 0.0), "capture": _tone(0.7, 440, 880, 0.0),
		"hit": _tone(0.06, 1200, 900, 0.0), "lost": _tone(0.7, 440, 180, 0.0)}
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 14.0
		p.max_distance = 140.0
		add_child(p)
		_pool.append(p)
	_ui = AudioStreamPlayer.new()
	add_child(_ui)
	_music = AudioStreamPlayer.new()
	add_child(_music)

func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = samples.size()
	return s

func _tone(dur: float, f0: float, f1: float, noise: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += TAU * lerpf(f0, f1, t) / RATE
		out[i] = (sin(phase) * (1.0 - noise) + randf_range(-1, 1) * noise) * pow(1.0 - t, 2.0) * 0.6
	return _wav(out)

## A short original march (north), a darker ostinato (south) or a theremin air (menu).
func _compose(theme: String) -> AudioStreamWAV:
	var scale := [0, 2, 4, 7, 9, 12, 14] if theme != "south" else [0, 1, 5, 6, 8, 12, 13]
	var root := {"north": 196.0, "south": 110.0, "menu": 220.0}[theme] as float
	var beat := 0.5 if theme != "menu" else 0.9
	var seq := [0, 2, 3, 3, 4, 3, 2, 0, 1, 2, 4, 5, 4, 2, 1, 0]
	var out := PackedFloat32Array()
	out.resize(int(seq.size() * beat * RATE))
	var per := int(beat * RATE)
	var phase := 0.0
	var freq := root
	for i in out.size():
		var step: int = i / per
		var t := float(i % per) / per
		var target: float = root * pow(2.0, scale[seq[step % seq.size()]] / 12.0)
		var v := 0.0
		if theme == "menu":
			freq = lerpf(freq, target * 2.0, 0.0004)
			phase += TAU * freq * (1.0 + 0.012 * sin(i * TAU * 5.5 / RATE)) / RATE
			v = sin(phase) * 0.22 + sin(TAU * root * 0.5 * i / RATE) * 0.12
		else:
			phase += TAU * target / RATE
			var env := minf(t * 20.0, 1.0) * (1.0 - t * 0.6)
			v = (sin(phase) + 0.5 * sin(2 * phase) + 0.33 * sin(3 * phase)) * env * 0.14
			v += sin(TAU * root * 0.5 * i / RATE) * 0.1
			var drum := float(i % (per / 2)) / (per / 2)
			v += randf_range(-1, 1) * pow(1.0 - drum, 8.0) * (0.14 if step % 2 == 0 else 0.07)
		out[i] = v
	return _wav(out, true)

func play_music(theme: String) -> void:
	if not enabled:
		return
	if not music.has(theme):
		music[theme] = _compose(theme)
	_music.stream = music[theme]
	_music.volume_db = linear_to_db(maxf(DB.settings.music * DB.settings.volume, 0.001))
	_music.play()

func play_at(sound: String, pos: Vector3) -> void:
	if not enabled or not sounds.has(sound):
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(pos) > 130.0 * 130.0:
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = sounds[sound]
	p.volume_db = linear_to_db(maxf(DB.settings.volume, 0.001))
	p.global_position = pos
	p.play()

func play_ui(sound: String) -> void:
	if enabled and sounds.has(sound):
		_ui.stream = sounds[sound]
		_ui.volume_db = linear_to_db(maxf(DB.settings.volume, 0.001))
		_ui.play()
