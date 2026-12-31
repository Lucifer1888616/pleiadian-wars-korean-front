extends Node
## All sound and music is synthesised at start-up; there are no recorded assets.
## Effects are built from layers (crack, body, tail, echo) with several takes of
## each, so that repeated fire does not sound like one sample played again.

const RATE := 22050
var sounds := {}            # name -> Array of takes
var music := {}
var _loops := {}            # engines and ambiences, built when first wanted
var _pool: Array[AudioStreamPlayer3D] = []   # weapons and explosions
var _small: Array[AudioStreamPlayer3D] = []  # steps, reloads, impacts
var _ui: AudioStreamPlayer
var _cue: AudioStreamPlayer
var _music: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _next := 0
var _next_small := 0
var _quiet_until := {}      # name -> msec, to keep rapid cues from piling up
var _jobs := {}             # theme -> worker task composing it
var _composers: Array[Node] = []
var _wanted := ""
var enabled := true
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	enabled = DisplayServer.get_name() != "headless"
	if not enabled:
		return
	_add_buses()
	sounds = build_bank()
	for i in 24:
		_pool.append(_player(18.0, 170.0))
	for i in 14:
		_small.append(_player(7.0, 45.0))
	_ui = _flat_player("Master")
	_cue = _flat_player("Master")
	_music = _flat_player("Master")
	_ambient = _flat_player("Master")
	# music is composed on worker threads so that nothing stalls on it
	for theme in ["menu", "north", "south"]:
		var composer := _composer()
		_composers.append(composer)
		_jobs[theme] = WorkerThreadPool.add_task(_compose_into.bind(composer, theme))

func _add_buses() -> void:
	if AudioServer.get_bus_index("World") >= 0:
		return
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, "World")
	AudioServer.set_bus_send(bus, "Master")
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.75
	reverb.wet = 0.35
	reverb.damping = 0.4
	AudioServer.add_bus_effect(bus, reverb)
	AudioServer.set_bus_effect_enabled(bus, 0, false)

func _player(unit: float, reach: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.unit_size = unit
	p.max_distance = reach
	# far sounds lose their edge
	p.attenuation_filter_cutoff_hz = 3200.0
	p.attenuation_filter_db = -18.0
	p.bus = "World"
	add_child(p)
	return p

func _flat_player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

# ------------------------------------------------------------------ building blocks

static func buffer(dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	return out

## Filtered noise from `at` seconds, dying away at `decay` per second.
func _noise(out: PackedFloat32Array, at: float, amp: float, decay: float, low_pass: float, high_pass := 0.0, attack := 0.0) -> void:
	var a := 1.0 - exp(-TAU * low_pass / RATE)
	var b := 1.0 - exp(-TAU * high_pass / RATE)
	var lp := 0.0
	var slow := 0.0
	var first := int(at * RATE)
	for i in range(first, out.size()):
		var t := float(i - first) / RATE
		var env := exp(-decay * t) * (minf(t / attack, 1.0) if attack > 0.0 else 1.0)
		if env < 0.002 and t > attack:
			break
		lp += a * (_rng.randf_range(-1.0, 1.0) - lp)
		slow += b * (lp - slow)
		out[i] += (lp - slow if high_pass > 0.0 else lp) * env * amp

## A sine sliding from f0 to f1, optionally frequency-modulated for a metallic edge.
func _sine(out: PackedFloat32Array, at: float, amp: float, decay: float, f0: float, f1: float, slide := 12.0, mod := 0.0, mod_ratio := 1.5) -> void:
	var phase := 0.0
	var first := int(at * RATE)
	for i in range(first, out.size()):
		var t := float(i - first) / RATE
		var env := exp(-decay * t)
		if env < 0.002:
			break
		var f := f1 + (f0 - f1) * exp(-slide * t)
		phase += TAU * f / RATE
		out[i] += sin(phase + mod * sin(phase * mod_ratio)) * env * amp * minf(t * 800.0, 1.0)

## A plucked string (Karplus-Strong), after the manner of a gayageum.
func _pluck(out: PackedFloat32Array, at: float, freq: float, amp: float, damp := 0.996) -> void:
	var size := maxi(int(RATE / freq), 2)
	var ring := PackedFloat32Array()
	ring.resize(size)
	for i in size:
		ring[i] = _rng.randf_range(-1.0, 1.0)
	var first := int(at * RATE)
	var head := 0
	for i in range(first, mini(first + int(RATE * 1.8), out.size())):
		var next := (head + 1) % size
		var v := ring[head]
		ring[head] = (v + ring[next]) * 0.5 * damp
		head = next
		out[i] += v * amp

## Discrete echoes off the surrounding ground and walls.
static func _echo(out: PackedFloat32Array, delay: float, gain: float, times := 2) -> void:
	var d := int(delay * RATE)
	for k in times:
		for i in range(out.size() - 1, d - 1, -1):
			out[i] += out[i - d] * gain
		d = int(d * 1.7)
		gain *= 0.6

## Scales to a peak level and eases the last few milliseconds to silence.
static func _level(out: PackedFloat32Array, peak: float, fade := true) -> PackedFloat32Array:
	var top := 0.0001
	for v in out:
		top = maxf(top, absf(v))
	var k := peak / top
	var n := out.size()
	var tail := mini(int(0.012 * RATE), n)
	for i in n:
		out[i] = out[i] * k * (minf(float(n - i) / tail, 1.0) if fade else 1.0)
	return out

static func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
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

# ------------------------------------------------------------------------- effects

## Every effect, each as a list of takes.
func build_bank() -> Dictionary:
	_rng.seed = 1957
	var bank := {}
	var takes := func(name: String, count: int, make: Callable) -> void:
		var list: Array = []
		for k in count:
			list.append(_wav(make.call(1.0 + (k - (count - 1) * 0.5) * 0.09)))
		bank[name] = list
	takes.call("rifle", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.45)
		_noise(o, 0.0, 1.0, 70.0, 9000.0 * v, 900.0)        # crack
		_noise(o, 0.0, 0.8, 22.0, 2200.0 * v)               # report
		_sine(o, 0.0, 0.9, 26.0, 190.0 * v, 55.0, 30.0)     # thump
		_noise(o, 0.03, 0.22, 8.0, 900.0)                   # tail
		_echo(o, 0.085, 0.22)
		return _level(o, 0.85))
	takes.call("sniper", 2, func(v: float) -> PackedFloat32Array:
		var o := buffer(1.3)
		_noise(o, 0.0, 1.0, 45.0, 10000.0, 700.0)
		_noise(o, 0.0, 1.0, 11.0, 1500.0 * v)
		_sine(o, 0.0, 1.0, 12.0, 150.0 * v, 40.0, 18.0)
		_noise(o, 0.05, 0.3, 2.8, 700.0)
		_echo(o, 0.19, 0.3, 3)
		return _level(o, 0.95))
	takes.call("photon", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.34)
		_sine(o, 0.0, 0.8, 14.0, 2100.0 * v, 300.0 * v, 22.0, 2.2, 1.41)
		_sine(o, 0.0, 0.4, 20.0, 900.0 * v, 120.0, 18.0)
		_noise(o, 0.0, 0.35, 90.0, 9000.0, 2000.0)
		_echo(o, 0.07, 0.25)
		return _level(o, 0.7))
	takes.call("plasma", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.4)
		_sine(o, 0.0, 0.9, 11.0, 620.0 * v, 90.0, 14.0, 4.0, 0.51)
		_noise(o, 0.0, 0.5, 26.0, 3000.0 * v, 300.0)
		_sine(o, 0.0, 0.7, 18.0, 160.0, 50.0, 20.0)
		_echo(o, 0.09, 0.2)
		return _level(o, 0.75))
	takes.call("launcher", 2, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.9)
		_sine(o, 0.0, 1.0, 9.0, 140.0 * v, 38.0, 14.0)
		_noise(o, 0.0, 0.9, 16.0, 1400.0 * v)
		_noise(o, 0.05, 0.45, 5.0, 3200.0, 500.0, 0.12)     # the rocket leaving
		_echo(o, 0.13, 0.25)
		return _level(o, 0.9))
	takes.call("explosion", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(2.4)
		_noise(o, 0.0, 1.0, 14.0, 5000.0 * v)               # the blast
		_noise(o, 0.0, 1.0, 3.2, 420.0 * v)                 # the roll
		_sine(o, 0.0, 1.0, 3.6, 75.0 * v, 26.0, 6.0)        # the thud
		for k in 26:                                        # falling debris
			_noise(o, 0.15 + _rng.randf() * 1.1, _rng.randf_range(0.05, 0.22), _rng.randf_range(60.0, 140.0), 4000.0, 800.0)
		_echo(o, 0.23, 0.28)
		return _level(o, 0.98))
	takes.call("blade", 2, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.4)
		_noise(o, 0.0, 0.7, 9.0, 2400.0 * v, 500.0, 0.09)   # the sweep
		_sine(o, 0.0, 0.6, 7.0, 180.0 * v, 420.0 * v, 8.0, 1.5, 2.0)
		return _level(o, 0.65))
	takes.call("repair", 2, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.14)
		_sine(o, 0.0, 0.6, 18.0, 850.0 * v, 1200.0 * v, 10.0, 0.8, 2.01)
		_noise(o, 0.0, 0.2, 30.0, 6000.0, 2500.0)
		return _level(o, 0.4))
	for surface in [["step_dirt", 900.0, 0.0, 45.0], ["step_stone", 3800.0, 500.0, 75.0], ["step_snow", 2600.0, 900.0, 24.0]]:
		takes.call(surface[0], 4, func(v: float) -> PackedFloat32Array:
			var o := buffer(0.16)
			_noise(o, 0.0, 0.9, float(surface[3]) * v, float(surface[1]) * v, float(surface[2]), 0.006)
			_sine(o, 0.0, 0.35, 55.0, 110.0 * v, 70.0)
			_noise(o, 0.045, 0.3, 60.0, float(surface[1]), float(surface[2]))   # toe after heel
			return _level(o, 0.5))
	takes.call("reload", 2, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.75)
		for click in [[0.0, 0.7], [0.28, 0.9], [0.55, 1.0], [0.63, 0.8]]:
			_noise(o, click[0], click[1], 120.0, 5200.0 * v, 1200.0)
			_sine(o, click[0], float(click[1]) * 0.35, 90.0, 1700.0 * v, 700.0, 40.0)
		return _level(o, 0.45))
	takes.call("impact", 4, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.18)
		_noise(o, 0.0, 1.0, 55.0 * v, 3200.0 * v, 250.0)
		_sine(o, 0.0, 0.4, 45.0, 320.0 * v, 90.0, 30.0)
		return _level(o, 0.5))
	takes.call("whiz", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.22)
		_noise(o, 0.0, 0.8, 16.0, 5200.0 * v, 1800.0, 0.05)
		_sine(o, 0.0, 0.25, 14.0, 1900.0 * v, 800.0 * v, 9.0)
		return _level(o, 0.45))
	takes.call("hit", 1, func(_v: float) -> PackedFloat32Array:
		var o := buffer(0.08)
		_sine(o, 0.0, 0.8, 50.0, 1400.0, 1000.0)
		_noise(o, 0.0, 0.4, 90.0, 6000.0, 1500.0)
		return _level(o, 0.5))
	# a short cry as a soldier is struck down, and the body meeting the ground
	takes.call("cry", 4, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.34)
		var pitch := 190.0 + v * 120.0
		_sine(o, 0.0, 0.8, 9.0, pitch * 1.25, pitch * 0.62, 7.0, 2.4, 1.0)
		_noise(o, 0.0, 0.25, 14.0, 1800.0, 500.0)
		return _level(o, 0.4))
	takes.call("thud", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.3)
		_sine(o, 0.0, 0.9, 16.0, 110.0 + v * 30.0, 45.0, 20.0)
		_noise(o, 0.0, 0.5, 24.0, 900.0, 200.0)
		return _level(o, 0.35))
	# menu: a rim tick on moving, a drum and steel strike on choosing
	takes.call("ui_move", 1, func(_v: float) -> PackedFloat32Array:
		var o := buffer(0.1)
		_noise(o, 0.0, 0.8, 70.0, 6000.0, 1500.0)
		_sine(o, 0.0, 0.5, 60.0, 620.0, 420.0, 30.0)
		return _level(o, 0.35))
	takes.call("ui_press", 1, func(_v: float) -> PackedFloat32Array:
		var o := buffer(0.55)
		_sine(o, 0.0, 1.0, 10.0, 130.0, 46.0, 22.0)
		_noise(o, 0.0, 0.7, 30.0, 4200.0, 500.0)
		_sine(o, 0.0, 0.25, 14.0, 1480.0, 1460.0, 4.0, 2.0, 1.41)
		_echo(o, 0.11, 0.22)
		return _level(o, 0.6))
	# ---- what a shot strikes
	takes.call("impact_flesh", 4, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.2)
		_noise(o, 0.0, 1.0, 38.0 * v, 900.0 * v)
		_sine(o, 0.0, 0.7, 34.0, 180.0 * v, 70.0, 26.0)
		_noise(o, 0.02, 0.3, 60.0, 2600.0, 700.0)
		return _level(o, 0.55))
	takes.call("impact_metal", 4, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.45)
		_noise(o, 0.0, 0.8, 120.0, 9000.0, 2500.0)
		_sine(o, 0.0, 0.7, 11.0, 2350.0 * v, 2300.0 * v, 4.0, 1.2, 2.76)
		_sine(o, 0.0, 0.35, 8.0, 3900.0 * v, 3850.0 * v, 4.0)
		return _level(o, 0.45))
	takes.call("impact_wood", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.22)
		_noise(o, 0.0, 0.9, 70.0, 3600.0 * v, 500.0)
		_sine(o, 0.0, 0.8, 38.0, 420.0 * v, 260.0 * v, 30.0)
		for k in 4:
			_noise(o, 0.02 + _rng.randf() * 0.09, 0.3, 190.0, 6000.0, 1800.0)
		return _level(o, 0.5))
	takes.call("impact_stone", 4, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.26)
		_noise(o, 0.0, 1.0, 90.0, 7000.0 * v, 900.0)
		for k in 6:
			_noise(o, 0.03 + _rng.randf() * 0.16, _rng.randf_range(0.1, 0.3), 150.0, 3800.0, 1200.0)
		return _level(o, 0.5))
	takes.call("impact_leaves", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.3)
		for k in 9:
			_noise(o, _rng.randf() * 0.18, _rng.randf_range(0.2, 0.6), 80.0, 5200.0 * v, 1600.0, 0.004)
		return _level(o, 0.35))
	takes.call("impact_water", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.55)
		_noise(o, 0.0, 0.9, 20.0, 2600.0 * v, 250.0, 0.008)
		_sine(o, 0.01, 0.5, 26.0, 260.0 * v, 720.0 * v, 18.0)
		for k in 8:
			_sine(o, 0.08 + _rng.randf() * 0.3, 0.18, 60.0, 500.0 + _rng.randf() * 900.0, 1400.0, 40.0)
		return _level(o, 0.5))
	takes.call("ricochet", 4, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.5)
		_noise(o, 0.0, 0.6, 140.0, 8000.0, 2000.0)
		_sine(o, 0.01, 0.6, 7.0, 3200.0 * v, 900.0 * v, 5.0, 0.5, 0.5)
		return _level(o, 0.32))
	takes.call("crack", 4, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.12)
		_noise(o, 0.0, 1.0, 190.0 * v, 10000.0, 3000.0)
		_noise(o, 0.012, 0.5, 90.0, 4000.0, 900.0)
		return _level(o, 0.5))
	# ---- the weapon in the hands
	takes.call("casing", 5, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.5)
		for k in [[0.2, 0.9], [0.31, 0.5], [0.38, 0.25]]:
			_sine(o, k[0], k[1], 55.0, 3400.0 * v, 3350.0 * v, 4.0, 0.9, 2.41)
		return _level(o, 0.2))
	takes.call("dryfire", 2, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.1)
		_noise(o, 0.0, 1.0, 160.0, 4200.0 * v, 1500.0)
		_sine(o, 0.0, 0.5, 110.0, 1200.0 * v, 900.0)
		return _level(o, 0.35))
	for part in [["draw", [[0.0, 0.4, 900.0], [0.11, 0.9, 3200.0]]], ["ads_in", [[0.0, 0.3, 1400.0], [0.07, 0.5, 2600.0]]],
			["ads_out", [[0.0, 0.4, 2000.0], [0.08, 0.25, 1100.0]]], ["mag_out", [[0.0, 0.9, 3000.0], [0.06, 0.5, 900.0]]],
			["mag_in", [[0.0, 0.5, 1200.0], [0.09, 1.0, 4200.0]]], ["bolt", [[0.0, 0.8, 4800.0], [0.13, 1.0, 5600.0]]]]:
		takes.call(part[0], 2, func(v: float) -> PackedFloat32Array:
			var o := buffer(0.34)
			for c in part[1]:
				_noise(o, c[0], c[1], 95.0, float(c[2]) * v, 500.0, 0.002)
				_sine(o, c[0], float(c[1]) * 0.3, 90.0, float(c[2]) * 0.34 * v, float(c[2]) * 0.2, 40.0)
			return _level(o, 0.45 if part[0] in ["mag_out", "mag_in", "bolt"] else 0.28))
	takes.call("vent", 2, func(v: float) -> PackedFloat32Array:
		var o := buffer(1.2)
		_noise(o, 0.0, 0.8, 3.0, 7800.0 * v, 2200.0, 0.08)
		_sine(o, 0.0, 0.3, 3.5, 900.0 * v, 240.0, 3.0, 1.0, 1.41)
		return _level(o, 0.4))
	takes.call("melee_hit", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.3)
		_sine(o, 0.0, 1.0, 22.0, 240.0 * v, 70.0, 22.0)
		_noise(o, 0.0, 0.8, 34.0, 2000.0 * v, 200.0)
		_sine(o, 0.0, 0.3, 14.0, 1700.0 * v, 1600.0, 4.0, 1.5, 2.6)
		return _level(o, 0.65))
	# ---- the body
	takes.call("jump", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.2)
		_noise(o, 0.0, 0.7, 26.0, 1500.0 * v, 200.0, 0.02)
		_noise(o, 0.0, 0.4, 40.0, 5000.0, 2400.0, 0.01)
		return _level(o, 0.28))
	takes.call("land", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.3)
		_sine(o, 0.0, 0.9, 24.0, 130.0 * v, 55.0, 24.0)
		_noise(o, 0.0, 0.8, 30.0, 1800.0 * v, 100.0)
		_noise(o, 0.05, 0.3, 40.0, 5200.0, 2000.0)          # kit rattling
		return _level(o, 0.45))
	takes.call("roll", 2, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.5)
		for k in [[0.0, 0.6], [0.16, 0.9], [0.3, 0.6]]:
			_noise(o, k[0], k[1], 24.0, 1600.0 * v, 150.0, 0.02)
		return _level(o, 0.35))
	takes.call("clatter", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.45)
		for k in [[0.0, 1.0], [0.09, 0.55], [0.15, 0.3]]:
			_noise(o, k[0], k[1], 90.0, 4600.0 * v, 800.0)
			_sine(o, k[0], float(k[1]) * 0.5, 34.0, 1250.0 * v, 1200.0 * v, 4.0, 1.6, 2.3)
		return _level(o, 0.4))
	takes.call("heartbeat", 1, func(_v: float) -> PackedFloat32Array:
		var o := buffer(0.55)
		_sine(o, 0.0, 1.0, 20.0, 74.0, 40.0, 20.0)
		_sine(o, 0.22, 0.7, 24.0, 64.0, 36.0, 20.0)
		return _level(o, 0.7))
	takes.call("kill", 1, func(_v: float) -> PackedFloat32Array:
		var o := buffer(0.3)
		_sine(o, 0.0, 0.8, 22.0, 880.0, 880.0)
		_sine(o, 0.07, 1.0, 14.0, 1320.0, 1310.0)
		return _level(o, 0.4))
	# ---- grenades, guns of the machines, and the field
	takes.call("grenade_pin", 2, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.3)
		_sine(o, 0.0, 0.7, 40.0, 3100.0 * v, 2900.0, 5.0, 1.0, 2.6)
		_noise(o, 0.08, 0.8, 80.0, 3600.0, 900.0)
		return _level(o, 0.35))
	takes.call("grenade_bounce", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.2)
		_sine(o, 0.0, 0.8, 34.0, 780.0 * v, 700.0 * v, 4.0, 1.4, 2.7)
		_noise(o, 0.0, 0.5, 90.0, 3000.0, 600.0)
		return _level(o, 0.4))
	takes.call("cannon", 2, func(v: float) -> PackedFloat32Array:
		var o := buffer(1.6)
		_noise(o, 0.0, 1.0, 30.0, 7000.0 * v, 300.0)
		_noise(o, 0.0, 1.0, 6.0, 600.0 * v)
		_sine(o, 0.0, 1.0, 6.0, 110.0 * v, 30.0, 9.0)
		_sine(o, 0.02, 0.3, 7.0, 900.0 * v, 880.0, 3.0, 2.0, 1.41)   # the breech ringing
		_echo(o, 0.21, 0.3, 3)
		return _level(o, 0.97))
	takes.call("stomp", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.55)
		_sine(o, 0.0, 1.0, 12.0, 88.0 * v, 34.0, 14.0)
		_noise(o, 0.0, 0.7, 18.0, 800.0 * v)
		_sine(o, 0.01, 0.25, 16.0, 640.0 * v, 610.0, 3.0, 2.2, 1.9)
		return _level(o, 0.7))
	takes.call("crackle", 4, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.9)
		_noise(o, 0.0, 0.22, 1.2, 700.0, 80.0, 0.2)
		for k in 16:
			_noise(o, _rng.randf() * 0.8, _rng.randf_range(0.2, 0.8), _rng.randf_range(200.0, 500.0), 5000.0 * v, 1400.0)
		return _level(o, 0.35))
	takes.call("caw", 3, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.75)
		for k in [0.0, 0.3]:
			_sine(o, k, 0.8, 12.0, 720.0 * v, 520.0 * v, 9.0, 5.0, 1.02)
			_noise(o, k, 0.3, 14.0, 2600.0, 900.0, 0.02)
		return _level(o, 0.28))
	takes.call("pickup", 1, func(_v: float) -> PackedFloat32Array:
		var o := buffer(0.3)
		_noise(o, 0.0, 0.6, 50.0, 3400.0, 900.0)
		_sine(o, 0.05, 0.7, 16.0, 520.0, 780.0, 14.0)
		return _level(o, 0.4))
	takes.call("flag", 1, func(_v: float) -> PackedFloat32Array:
		var o := buffer(0.9)
		for k in 3:
			_brass(o, k * 0.09, 0.3 if k == 2 else 0.1, [440.0, 554.0, 659.0][k], 0.5)
		return _level(o, 0.5))
	takes.call("warp", 2, func(v: float) -> PackedFloat32Array:
		var o := buffer(0.7)
		_sine(o, 0.0, 0.6, 4.5, 240.0 * v, 1800.0 * v, 5.0, 2.0, 1.5)
		_noise(o, 0.0, 0.3, 6.0, 8000.0, 3000.0, 0.15)
		return _level(o, 0.35))
	# ---- shouts: short wordless calls with the shape of speech
	for bark in [["shout_contact", [[0.0, 0.16, 1.1, 700.0, 1200.0], [0.19, 0.24, 1.35, 450.0, 1900.0]]],
			["shout_reload", [[0.0, 0.1, 1.0, 400.0, 2000.0], [0.12, 0.26, 0.82, 600.0, 900.0]]],
			["shout_grenade", [[0.0, 0.09, 1.25, 450.0, 1700.0], [0.11, 0.4, 1.55, 750.0, 1150.0]]],
			["shout_down", [[0.0, 0.2, 1.15, 650.0, 1000.0], [0.24, 0.34, 0.72, 400.0, 800.0]]],
			["shout_charge", [[0.0, 0.55, 1.45, 760.0, 1100.0]]],
			["shout_hurt", [[0.0, 0.26, 1.2, 680.0, 1300.0]]]]:
		takes.call(bark[0], 4, func(v: float) -> PackedFloat32Array:
			var o := buffer(0.75)
			for s in bark[1]:
				_voice(o, s[0], s[1], 150.0 * float(s[2]) * (0.9 + (v - 1.0) * 1.6), s[3], s[4])
			return _level(o, 0.42))
	# brass calls for a post won and a post lost
	for call in [["capture", [392.0, 494.0, 587.0, 784.0]], ["lost", [440.0, 370.0, 294.0, 220.0]]]:
		takes.call(call[0], 1, func(_v: float) -> PackedFloat32Array:
			var o := buffer(1.3)
			var notes: Array = call[1]
			for k in notes.size():
				_brass(o, k * 0.13, 0.75 if k == notes.size() - 1 else 0.16, notes[k], 0.5)
			_echo(o, 0.16, 0.25)
			return _level(o, 0.6))
	return bank

## A voiced syllable: a buzzing source through two vowel resonances.
func _voice(out: PackedFloat32Array, at: float, dur: float, pitch: float, f1: float, f2: float) -> void:
	var first := int(at * RATE)
	var n := int(dur * RATE)
	var phase := 0.0
	var y := [0.0, 0.0, 0.0, 0.0]
	var coef: Array = []
	for f in [f1, f2]:
		var r := 0.975
		coef.append([2.0 * r * cos(TAU * f / RATE), -r * r])
	for i in mini(n, out.size() - first):
		var t := float(i) / RATE
		var env := minf(t / 0.018, 1.0) * clampf((dur - t) / 0.05, 0.0, 1.0)
		var drift := 1.0 + 0.02 * sin(t * 47.0) - 0.12 * (t / dur)
		phase = fmod(phase + pitch * drift / RATE, 1.0)
		var x := (phase * 2.0 - 1.0) + _rng.randf_range(-0.25, 0.25)
		var a: float = x + coef[0][0] * y[0] + coef[0][1] * y[1]
		y[1] = y[0]
		y[0] = a
		var b: float = x + coef[1][0] * y[2] + coef[1][1] * y[3]
		y[3] = y[2]
		y[2] = b
		out[first + i] += (a * 0.06 + b * 0.035) * env

## A brass-like note: two detuned saws through a filter that opens on the attack.
func _brass(out: PackedFloat32Array, at: float, dur: float, freq: float, amp: float, bright := 5.0) -> void:
	var first := int(at * RATE)
	var n := int((dur + 0.12) * RATE)
	var a := 0.0
	var b := 0.0
	var lp := 0.0
	for i in mini(n, out.size() - first):
		var t := float(i) / RATE
		var env := minf(t / 0.035, 1.0) * clampf((dur + 0.12 - t) / 0.12, 0.0, 1.0) * (0.8 + 0.2 * exp(-t * 3.0))
		var vib := 1.0 + 0.004 * sin(t * 34.0) * minf(t * 3.0, 1.0)
		a = fmod(a + freq * vib / RATE, 1.0)
		b = fmod(b + freq * 1.006 * vib / RATE, 1.0)
		var cut := freq * (1.5 + bright * minf(t / 0.06, 1.0))
		lp += (1.0 - exp(-TAU * cut / RATE)) * ((a + b - 1.0) - lp)
		out[first + i] += lp * env * amp

# -------------------------------------------------------------------------- loops

## Joins the end of a noisy loop back onto its start.
static func _seamless(out: PackedFloat32Array, overlap: float) -> PackedFloat32Array:
	var n := int(overlap * RATE)
	var keep := out.size() - n
	for i in n:
		var k := float(i) / n
		out[i] = out[i] * k + out[keep + i] * (1.0 - k)
	out.resize(keep)
	return out

## Engine sound for a vehicle kind: "tank", "walker", "hover" or "saucer".
func engine_loop(kind: String) -> AudioStreamWAV:
	var id := "engine_" + kind
	if _loops.has(id):
		return _loops[id]
	_rng.seed = hash(id)
	var o := buffer(2.2)
	match kind:
		"tank":
			_noise(o, 0.0, 1.0, 0.0, 260.0)
			for i in o.size():
				var t := float(i) / RATE
				# firing strokes and the clatter of the tracks
				o[i] = o[i] * (0.55 + 0.45 * sin(TAU * 17.0 * t)) + 0.3 * sin(TAU * 47.0 * t) + 0.16 * sin(TAU * 94.0 * t)
			for k in 22:
				_noise(o, k * 0.1, 0.22, 90.0, 3200.0, 700.0)
		"walker":
			for i in o.size():
				var t := float(i) / RATE
				o[i] = 0.18 * sin(TAU * 62.0 * t) + 0.1 * sin(TAU * (240.0 + 60.0 * sin(TAU * t)) * t)
			for k in 4:
				_sine(o, k * 0.5, 0.9, 14.0, 110.0, 34.0, 20.0)
				_noise(o, k * 0.5, 0.5, 30.0, 1800.0)
		"hover":
			_noise(o, 0.0, 0.9, 0.0, 1500.0, 220.0)
			for i in o.size():
				var t := float(i) / RATE
				o[i] = o[i] * (0.7 + 0.3 * sin(TAU * 31.0 * t)) + 0.14 * sin(TAU * 385.0 * t) + 0.2 * sin(TAU * 77.0 * t)
		_:
			for i in o.size():
				var t := float(i) / RATE
				# the warbling hum of a saucer
				o[i] = 0.35 * sin(TAU * 175.0 * t + 3.0 * sin(TAU * 4.0 * t)) + 0.2 * sin(TAU * 263.0 * t + 2.0 * sin(TAU * 7.0 * t)) + 0.2 * sin(TAU * 88.0 * t)
	_loops[id] = _wav(_level(_seamless(o, 0.2), 0.5, false), true)
	return _loops[id]

## The sound of a place: "wind", "snow", "water" or "cavern".
func ambience_loop(kind: String) -> AudioStreamWAV:
	var id := "amb_" + kind
	if _loops.has(id):
		return _loops[id]
	_rng.seed = hash(id)
	var o := buffer(9.0)
	_noise(o, 0.0, 1.0, 0.0, 420.0 if kind != "cavern" else 140.0, 60.0)
	for i in o.size():
		var t := float(i) / RATE
		o[i] *= 0.65 + 0.35 * sin(TAU * t / 4.25) * sin(TAU * t / 2.9)
	match kind:
		"snow":
			var howl := buffer(9.0)
			_noise(howl, 0.0, 1.0, 0.0, 900.0, 620.0)
			for i in o.size():
				var t := float(i) / RATE
				o[i] += howl[i] * 1.6 * maxf(sin(TAU * t / 8.5), 0.0)
		"water":
			for k in 40:
				_noise(o, _rng.randf() * 8.4, _rng.randf_range(0.25, 0.7), _rng.randf_range(5.0, 11.0), _rng.randf_range(700.0, 2000.0), 250.0, 0.08)
		"cavern":
			for i in o.size():
				var t := float(i) / RATE
				o[i] += 0.12 * sin(TAU * 55.0 * t) + 0.07 * sin(TAU * 82.5 * t)
			for k in 11:   # drips
				_sine(o, _rng.randf() * 8.3, _rng.randf_range(0.25, 0.6), 22.0, _rng.randf_range(1200.0, 1900.0), 700.0, 30.0)
		_:
			for k in 9:    # a few birds far off
				var at := _rng.randf() * 8.3
				for j in 3:
					_sine(o, at + j * 0.11, 0.12, 40.0, _rng.randf_range(2600.0, 3400.0), 2000.0, 14.0)
	_loops[id] = _wav(_level(_seamless(o, 0.6), 0.4, false), true)
	return _loops[id]

# -------------------------------------------------------------------------- music

## Original pieces: a brass march (north), a low drum-driven ostinato (south)
## and a war march for the menu.
func compose(theme: String) -> AudioStreamWAV:
	var composer := _composer()
	var out: AudioStreamWAV = composer._score(theme)
	composer.free()
	return out

## A second synthesiser, outside the tree, with its own random source. It must
## be made on the main thread; a worker may then use it freely.
func _composer() -> Node:
	return (get_script() as GDScript).new()

func _score(theme: String) -> AudioStreamWAV:
	_rng.seed = hash(theme)
	var semi := func(root: float, n: float) -> float:
		return root * pow(2.0, n / 12.0)
	var beat: float = {"north": 0.53, "south": 0.62, "menu": 0.5}[theme]
	var bars := 16 if theme == "menu" else 8
	var o := buffer(bars * 4 * beat)
	match theme:
		"north":
			var root := 196.0
			var chords := [0, 0, 5, 7, 0, 9, 5, 7]
			var tune := [[7, 7, 12, 11], [9, 7, 4, -1], [9, 9, 12, 9], [11, 14, 11, 7], [12, 12, 16, 14], [12, 9, 4, 9], [9, 12, 14, 12], [11, 7, 14, -1]]
			for bar in bars:
				var at: float = bar * 4 * beat
				for b in 4:
					var note: int = tune[bar][b]
					if note >= 0:
						_brass(o, at + b * beat, beat * 0.85, semi.call(root, note), 0.3)
					_brass(o, at + b * beat, beat * 0.35, semi.call(root / 4.0, chords[bar] + (0 if b % 2 == 0 else 7)), 0.34, 2.0)
					if b % 2 == 1:
						for third in [0, 4, 7]:
							_brass(o, at + b * beat, beat * 0.3, semi.call(root / 2.0, chords[bar] + third), 0.09, 3.0)
						_noise(o, at + b * beat, 0.34, 26.0, 5000.0, 900.0)        # snare
					else:
						_sine(o, at + b * beat, 0.55, 14.0, 120.0, 52.0, 25.0)     # bass drum
				for k in 3:
					_noise(o, at + (3.0 + 0.25 + k * 0.25) * beat, 0.14, 45.0, 5000.0, 1200.0)
		"south":
			var root := 110.0
			var walk := [0, 0, 1, 0, 5, 3, 1, 0]
			for bar in bars:
				var at: float = bar * 4 * beat
				_brass(o, at, beat * 3.8, semi.call(root, walk[bar]), 0.22, 1.5)
				_brass(o, at, beat * 3.8, semi.call(root * 1.5, walk[bar]), 0.12, 1.5)
				for k in 8:
					_pluck(o, at + k * beat * 0.5, semi.call(root / 2.0, walk[bar] + [0, 12, 7, 12, 1, 12, 7, 6][k]), 0.3, 0.99)
				for hit in [0.0, 1.5, 2.0, 3.0, 3.5]:
					_sine(o, at + hit * beat, 0.7, 9.0, 105.0, 42.0, 20.0)
					_noise(o, at + hit * beat, 0.2, 28.0, 900.0)
		_:
			_war_march(o, beat, bars)
	return _wav(_level(o, 0.7, false), true)

## The menu: sixteen bars in D minor. A drum cadence alone, then low brass
## marching under a trumpet theme, a rising middle strain and a closing fanfare.
func _war_march(o: PackedFloat32Array, beat: float, bars: int) -> void:
	var note := func(n: float) -> float:
		return 146.83 * pow(2.0, n / 12.0)   # semitones above D
	# harmony of each bar, as the root's distance from D
	var chords := [0, 0, 0, 0, -4, -2, 0, -5, 0, 0, 3, 5, 7, 8, -5, 0]
	# trumpet line, one entry per beat: [semitones, length in beats]; -99 rests
	var tune := {
		2: [[12, 1.5], [12, 0.5], [12, 1], [19, 1]], 3: [[17, 1.5], [15, 0.5], [14, 1], [12, 1]],
		4: [[15, 1.5], [15, 0.5], [15, 1], [20, 1]], 5: [[19, 1.5], [17, 0.5], [14, 2]],
		6: [[12, 1.5], [12, 0.5], [12, 1], [19, 1]], 7: [[22, 1.5], [20, 0.5], [19, 2]],
		8: [[24, 2], [22, 1], [20, 1]], 9: [[19, 1.5], [17, 0.5], [19, 2]],
		10: [[15, 1], [19, 1], [22, 1.5], [22, 0.5]], 11: [[17, 1], [20, 1], [24, 1.5], [24, 0.5]],
		12: [[19, 1], [23, 1], [26, 2]], 13: [[27, 1.5], [26, 0.5], [24, 2]],
		14: [[23, 0.5], [23, 0.5], [23, 1], [26, 1], [23, 1]], 15: [[24, 1], [-99, 0.5], [12, 0.25], [12, 0.25], [24, 1.5]]}
	for bar in bars:
		var at: float = bar * 4 * beat
		var root: int = chords[bar]
		var minor: bool = root in [0, -5, 5]
		# snare: a marching cadence, with a roll into each new strain
		for hit in [[0.0, 0.5], [0.75, 0.16], [1.0, 0.36], [1.5, 0.18], [1.75, 0.18], [2.0, 0.46], [2.75, 0.16], [3.0, 0.34]]:
			_noise(o, at + float(hit[0]) * beat, hit[1], 30.0, 6000.0, 900.0)
			_sine(o, at + float(hit[0]) * beat, float(hit[1]) * 0.3, 45.0, 230.0, 180.0, 30.0)
		var roll := 8 if bar in [1, 9, 13, 15] else 4
		for k in roll:
			_noise(o, at + (4.0 - float(roll - k) / 8.0) * beat, 0.14 + 0.3 * k / roll, 55.0, 6500.0, 1100.0)
		# bass drum and timpani tramp on the strong beats
		for b in [0, 2]:
			_sine(o, at + b * beat, 0.95, 9.0, 105.0, 45.0, 22.0)
			_noise(o, at + b * beat, 0.25, 34.0, 700.0)
		_sine(o, at + 2.0 * beat, 0.4, 6.0, note.call(root - 12.0), note.call(root - 12.0), 1.0)
		_sine(o, at + 3.5 * beat, 0.3, 8.0, note.call(root - 17.0), note.call(root - 17.0), 1.0)
		# low brass marching: root and fifth, then the chord stabbed off the beat
		if bar >= 2:
			for b in 4:
				_brass(o, at + b * beat, beat * 0.55, note.call(root - 12.0 + (0.0 if b % 2 == 0 else -5.0)), 0.3, 2.5)
			for b in [1.0, 3.0]:
				for third in [0, 3 if minor else 4, 7]:
					_brass(o, at + float(b) * beat, beat * 0.3, note.call(root + third), 0.075, 3.0)
		else:
			_brass(o, at, beat * 3.8, note.call(-24.0), 0.34, 1.5)
		if tune.has(bar):
			var when := at
			for n in tune[bar]:
				if n[0] > -99:
					var length: float = beat * float(n[1]) * 0.86
					_brass(o, when, length, note.call(n[0]), 0.3, 7.0)
					_brass(o, when, length, note.call(n[0] - 12.0), 0.16, 4.0)
				when += float(n[1]) * beat
		# cymbals at the head of each strain
		if bar in [2, 6, 10, 14]:
			_noise(o, at, 0.3, 2.6, 9000.0, 3000.0)
	# press the peaks down so that the band is not buried under the drums
	_level(o, 1.0, false)
	for i in o.size():
		o[i] = tanh(o[i] * 2.4)

func _compose_into(composer: Node, theme: String) -> void:
	music[theme] = composer._score(theme)

# ------------------------------------------------------------------------ playing

func _volume(scale := 1.0) -> float:
	return linear_to_db(maxf(DB.settings.volume * scale, 0.001))

func play_music(theme: String) -> void:
	if not enabled:
		return
	_wanted = theme
	_music.stop()

func _process(_delta: float) -> void:
	if _wanted == "" or not _jobs.has(_wanted) or not WorkerThreadPool.is_task_completed(_jobs[_wanted]):
		return
	_music.stream = music[_wanted]
	_music.volume_db = _volume(DB.settings.music)
	_music.play()
	_wanted = ""

func _exit_tree() -> void:
	for task in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(task)
	for composer in _composers:
		composer.free()

## Starts the background of a battlefield; `echoing` adds cave reverberation.
func play_ambience(kind: String, echoing := false) -> void:
	if not enabled:
		return
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("World"), 0, echoing)
	_ambient.stream = ambience_loop(kind)
	_ambient.volume_db = _volume(0.55)
	_ambient.play()

func stop_ambience() -> void:
	if enabled:
		_ambient.stop()

func _audible(pos: Vector3, reach: float) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam == null or cam.global_position.distance_squared_to(pos) < reach * reach

func play_at(sound: String, pos: Vector3, scale := 1.0) -> void:
	if not enabled or not sounds.has(sound) or not _audible(pos, 170.0):
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	_start(p, sound, pos, scale)

## Quiet nearby noises, which must never cut off gunfire.
func play_small(sound: String, pos: Vector3, scale := 1.0) -> void:
	if not enabled or not sounds.has(sound) or not _audible(pos, 40.0):
		return
	var p := _small[_next_small]
	_next_small = (_next_small + 1) % _small.size()
	_start(p, sound, pos, scale)

func _start(p: AudioStreamPlayer3D, sound: String, pos: Vector3, scale: float) -> void:
	var list: Array = sounds[sound]
	p.stream = list[randi() % list.size()]
	p.pitch_scale = randf_range(0.95, 1.05)
	p.volume_db = _volume(scale)
	p.global_position = pos
	p.play()

## A shout from a soldier's throat: the great reptiles lower, the star folk
## higher. Each speaker, and the field as a whole, keeps from talking over itself.
func bark(kind: String, who: Node3D, faction: String, gap := 2500) -> void:
	if not enabled or not sounds.has("shout_" + kind) or not _audible(who.global_position, 45.0):
		return
	var now := Time.get_ticks_msec()
	if now < int(_quiet_until.get("bark", 0)) or now < int(who.get_meta("quiet_until", 0)):
		return
	_quiet_until["bark"] = now + 350
	who.set_meta("quiet_until", now + gap)
	var p := _small[_next_small]
	_next_small = (_next_small + 1) % _small.size()
	_start(p, "shout_" + kind, who.global_position + Vector3(0, 1.6, 0), 0.9)
	p.pitch_scale *= {"kharzathi": 0.68, "pleiadian": 1.22, "minhapi": 1.12}.get(faction, 1.0)

## Interface sounds; `gap` is the least number of milliseconds between two.
func play_ui(sound: String, gap := 0) -> void:
	if not enabled or not sounds.has(sound):
		return
	var now := Time.get_ticks_msec()
	if now < int(_quiet_until.get(sound, 0)):
		return
	_quiet_until[sound] = now + gap
	var p := _cue if sound in ["capture", "lost"] else _ui
	p.stream = sounds[sound][randi() % sounds[sound].size()]
	p.volume_db = _volume()
	p.play()
