class_name Hud
extends Control
## Analog-instrument battlefield overlay: radar, reinforcement counters, posts, vitals.

const BRASS := Color("#d8b05a")
const PAPER := Color("#f0e4c0")
const INK := Color(0.07, 0.05, 0.04, 0.72)

var game: Game
var pc: PlayerController
var font: Font
var _feed: Array = []
var _msgs: Array = []
var _sweep := 0.0
var _lines: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font
	game.message.connect(func(t): _msgs.append([t, 4.5]))
	game.kill_feed.connect(func(t): _feed.append([t, 5.0]))
	if game.director:
		game.director.said.connect(func(who, line): _lines.append([who, line, clampf(2.0 + line.length() * 0.05, 3.0, 8.0)]))

func _process(delta: float) -> void:
	_sweep += delta * 2.0
	for list in [_feed, _msgs]:
		for e in list:
			e[1] -= delta
		while list.size() and (list[0][1] <= 0.0 or list.size() > 5):
			list.pop_front()
	if _lines and not get_tree().paused:
		_lines[0][2] -= delta
		if _lines[0][2] <= 0.0:
			_lines.pop_front()
	queue_redraw()

func _text(p: Vector2, t: String, s := 16, c := PAPER, center := false) -> void:
	if center:
		p.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x * 0.5
	draw_string(font, p + Vector2(1, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(0, 0, 0, 0.8))
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)

func _bar(r: Rect2, v: float, c: Color) -> void:
	draw_rect(r, INK)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), c)
	draw_rect(r, BRASS, false, 1.0)

func _draw() -> void:
	if game == null or game.map == null:
		return
	var w := size.x
	var h := size.y
	_tickets(w)
	if game.mode:
		_text(Vector2(w * 0.5, 96), game.mode.status(), 17, BRASS, true)
		_flag_markers()
	_posts_on_screen()
	_radar(Vector2(110, 110), 92.0)
	if game.director:
		_mission(w, h)
	var y := 30.0
	for e in _feed:
		_text(Vector2(w - 260, y), e[0], 14)
		y += 19.0
	y = 110.0
	for e in _msgs:
		_text(Vector2(w * 0.5, y), e[0], 19, Color(PAPER, minf(e[1], 1.0)), true)
		y += 24.0
	var u := game.player
	if u and u.alive:
		if DB.retro():
			_retro_vitals(u, w, h)
		else:
			_vitals(u, w, h)
		_wounds(w, h)
	if Input.is_action_pressed("scores") or (game.over and game.director == null):
		_scoreboard(w, h)
	_verdict(w, h)

func _mission(w: float, h: float) -> void:
	var d := game.director
	var o := d.objective()
	if o and not d.done:
		draw_rect(Rect2(16, 222, 330, 62), INK)
		draw_rect(Rect2(16, 222, 330, 62), BRASS, false, 1.0)
		_text(Vector2(26, 240), "OBJECTIVE %d / %d" % [d.index + 1, d.data.objectives.size()], 12, BRASS)
		_text(Vector2(26, 259), o.text, 15)
		_text(Vector2(26, 277), d.progress_text(), 13, BRASS)
	var at: Variant = d.marker()
	if at != null and game.player and game.player.alive and not pc.camera.is_position_behind(at + Vector3(0, 3, 0)):
		var s := pc.camera.unproject_position(at + Vector3(0, 3, 0))
		s = s.clamp(Vector2(30, 40), Vector2(w - 30, h - 30))
		draw_colored_polygon(PackedVector2Array([s + Vector2(-9, -12), s + Vector2(9, -12), s]), Color("#ffe060"))
		_text(s + Vector2(0, -18), "%dm" % int(game.player.global_position.distance_to(at)), 13, Color("#ffe060"), true)
	if _lines:
		var line: String = _lines[0][1]
		var width := minf(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 40.0, w - 80.0)
		var box := Rect2((w - width) * 0.5, h - 210, width, 58)
		draw_rect(box, INK)
		_text(Vector2(w * 0.5, box.position.y + 20), _lines[0][0], 13, BRASS, true)
		draw_multiline_string(font, Vector2(box.position.x + 20, box.position.y + 42), line, HORIZONTAL_ALIGNMENT_CENTER, width - 40, 17, 2, PAPER)

func _tickets(w: float) -> void:
	if game.director:
		draw_rect(Rect2(w * 0.5 - 70, 10, 140, 44), INK)
		draw_rect(Rect2(w * 0.5 - 70, 10, 140, 44), BRASS, false, 2.0)
		_text(Vector2(w * 0.5, 30), "REINFORCEMENTS", 12, PAPER, true)
		_text(Vector2(w * 0.5, 50), str(game.tickets[0]), 22, BRASS, true)
	for t in (0 if game.director else 2):
		var x := w * 0.5 + (-190.0 if t == 0 else 90.0)
		draw_rect(Rect2(x, 10, 100, 44), INK)
		draw_rect(Rect2(x, 10, 100, 44), CommandPost.COLORS[t], false, 2.0)
		_text(Vector2(x + 50, 30), DB.factions[game.config.factions[t]].short, 14, PAPER, true)
		# flag matches count captures, not soldiers
		var count: int = game.mode.score[t] if game.mode and game.mode.kind.begins_with("ctf") else game.tickets[t]
		_text(Vector2(x + 50, 50), str(count), 22, BRASS, true)
	for i in game.posts.size():
		var p := game.posts[i]
		var c := Vector2(w * 0.5 + (i - (game.posts.size() - 1) * 0.5) * 24.0, 70)
		draw_circle(c, 9, INK)
		draw_circle(c, 7, CommandPost.COLORS[p.owner_team])
		if p.contested:
			draw_arc(c, 11, 0, TAU, 16, Color.WHITE, 2.0)

func _flag_markers() -> void:
	for f in game.mode.flags:
		var at: Vector3 = game.mode.flag_position(f) + Vector3(0, 3.4, 0)
		if pc.camera.is_position_behind(at):
			continue
		var s := pc.camera.unproject_position(at).clamp(Vector2(20, 120), size - Vector2(20, 120))
		var c: Color = CommandPost.COLORS[f.team] if f.team >= 0 else Color("#e8c848")
		draw_colored_polygon(PackedVector2Array([s + Vector2(-8, -12), s + Vector2(10, -7), s + Vector2(-8, -2)]), c)
		draw_line(s + Vector2(-8, -12), s + Vector2(-8, 6), PAPER, 2.0)

func _posts_on_screen() -> void:
	var cam := pc.camera
	if game.player == null or not game.player.alive:
		return
	for p in game.posts:
		var at := p.global_position + Vector3(0, 6.0, 0)
		if cam.is_position_behind(at):
			continue
		var s := cam.unproject_position(at)
		var c: Color = CommandPost.COLORS[p.owner_team]
		draw_polyline(PackedVector2Array([s + Vector2(0, -8), s + Vector2(8, 0), s + Vector2(0, 8), s + Vector2(-8, 0), s + Vector2(0, -8)]), c, 2.0)
		_text(s + Vector2(0, -14), "%dm" % int(cam.global_position.distance_to(p.global_position)), 12, c, true)

func _radar(c: Vector2, r: float) -> void:
	draw_circle(c, r + 8, Color("#2a1f14"))
	draw_circle(c, r, Color(0.05, 0.14, 0.09, 0.9))
	draw_arc(c, r + 4, 0, TAU, 48, BRASS, 3.0)
	for k in [0.33, 0.66]:
		draw_arc(c, r * k, 0, TAU, 32, Color(0.3, 0.7, 0.4, 0.35), 1.0)
	draw_line(c, c + Vector2.from_angle(_sweep) * r, Color(0.5, 1.0, 0.6, 0.5), 2.0)
	var u := game.player
	var center := pc.camera.global_position
	var rot := pc.yaw
	if u and u.alive:
		center = u.global_position
	var scale := r / 90.0
	var put := func(p: Vector3) -> Vector2:
		return Vector2(p.x - center.x, p.z - center.z).rotated(rot) * scale
	for p in game.posts:
		var q: Vector2 = put.call(p.global_position)
		q = q.limit_length(r - 6)
		draw_rect(Rect2(c + q - Vector2(4, 4), Vector2(8, 8)), CommandPost.COLORS[p.owner_team])
	var my_team := u.team if u else 0
	for e in game.units:
		if not e.alive or e == u:
			continue
		var q: Vector2 = put.call(e.global_position)
		# Enemies show only when close or firing.
		if q.length() < r and (e.team == my_team or e.fire or e.global_position.distance_to(center) < 25.0):
			draw_circle(c + q, 2.2, Color("#70ff90") if e.team == my_team else Color("#ff5040"))
	for v in game.vehicles:
		var q: Vector2 = put.call(v.global_position)
		if q.length() < r:
			draw_rect(Rect2(c + q - Vector2(3, 3), Vector2(6, 6)), Color("#70ff90") if v.team == my_team else Color("#ff5040"), false, 1.5)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(5, 5), c + Vector2(-5, 5)]), PAPER)

func _vitals(u: Soldier, w: float, h: float) -> void:
	var mid := Vector2(w, h) * 0.5
	var spread := 5.0 if pc.zoomed else 9.0
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(mid + d * spread, mid + d * (spread + 7), PAPER, 2.0)
	draw_circle(mid, 1.5, PAPER)
	draw_rect(Rect2(16, h - 110, 290, 96), INK)
	_text(Vector2(26, h - 90), u.class_data.name, 16, BRASS)
	_bar(Rect2(26, h - 80, 260, 16), u.health / u.max_health, Color("#c03028"))
	_text(Vector2(30, h - 67), "%d" % ceili(u.health), 13)
	if u.shield > 0.0:
		_bar(Rect2(26, h - 62, 260, 5), u.shield / 200.0, Color("#70c8ff"))
	_bar(Rect2(26, h - 54, 260, 8), u.stamina, Color("#c8a030"))
	_text(Vector2(26, h - 26), "Grenades %d     Score %d     Kills %d" % [u.grenades, u.score, u.kills], 14)
	var squad := game.followers().size()
	_text(Vector2(26, h - 6), "[T] squad following: %d" % squad if squad else "[T] order nearby troops to follow", 12, BRASS if squad else PAPER)
	if u.is_hero:
		_text(Vector2(26, h - 120), "HERO  %ds" % int(u.hero_time), 18, BRASS)
	draw_rect(Rect2(w - 306, h - 110, 290, 96), INK)
	if u.vehicle:
		var v := u.vehicle
		_text(Vector2(w - 296, h - 88), v.title, 16, BRASS)
		_bar(Rect2(w - 296, h - 76, 270, 16), v.health / float(v.def.health), Color("#60a060"))
		var seats := ["Pilot" if v.kind == "saucer" else "Driver", "Gunner", "Passenger"]
		_text(Vector2(w - 296, h - 42), "Seat: %s   [E] exit  [X] switch" % seats[u.seat], 13)
		if v.kind == "saucer":
			_text(Vector2(w - 296, h - 22), "[Space] climb   [C] descend", 13)
	else:
		var wp := u.weapon()
		_text(Vector2(w - 296, h - 88), wp.def.name, 16, BRASS)
		match wp.def.type:
			"ammo":
				_text(Vector2(w - 296, h - 52), "%d" % wp.mag, 32)
				_text(Vector2(w - 226, h - 52), "/ %d" % wp.reserve, 18)
				if wp.reload > 0.0:
					_bar(Rect2(w - 296, h - 40, 270, 8), 1.0 - wp.reload / wp.reload_len, PAPER)
			"heat":
				_bar(Rect2(w - 296, h - 72, 270, 18), wp.heat, Color("#ff5020") if wp.overheated else Color("#e0a020"))
				_text(Vector2(w - 296, h - 34), "OVERHEATED" if wp.overheated else "Heat", 14)
		_text(Vector2(w - 296, h - 20), "[F] swap   [Q] ability   [V] view", 12)
	var near := pc.nearby_vehicle()
	if near:
		_text(mid + Vector2(0, 70), "[E] Enter %s" % near.title, 18, PAPER, true)
	if game.hero_available(u) and not u.is_hero:
		_text(Vector2(w * 0.5, h - 130), "HERO AVAILABLE — press [H] at a friendly command post", 17, BRASS, true)
	for p in game.posts:
		if u.global_position.distance_to(p.global_position) < CommandPost.RADIUS:
			_text(Vector2(w * 0.5, h - 80), p.post_name + ("  — CONTESTED" if p.contested else ""), 16, PAPER, true)
			var t := p.owner_team if p.owner_team >= 0 else p.claimant
			_bar(Rect2(w * 0.5 - 110, h - 70, 220, 12), p.meter, CommandPost.COLORS[t])

func _scoreboard(w: float, h: float) -> void:
	var r := Rect2(w * 0.5 - 390, 130, 780, h - 260)
	draw_rect(r, Color(0.06, 0.04, 0.03, 0.9))
	draw_rect(r, BRASS, false, 2.0)
	for t in 2:
		var x := r.position.x + 20 + t * 390
		_text(Vector2(x, r.position.y + 30), DB.factions[game.config.factions[t]].name, 18, CommandPost.COLORS[t].lightened(0.3))
		_text(Vector2(x, r.position.y + 54), "Soldier                 Kills  Deaths  Posts  Score", 13, BRASS)
		var list := game.units.filter(func(u): return u.team == t)
		list.sort_custom(func(a, b): return a.score > b.score)
		var y := r.position.y + 76
		for u in list.slice(0, int((r.size.y - 180) / 18)):
			var c := BRASS if u.is_player else PAPER
			_text(Vector2(x, y), u.display_name, 14, c)
			var cols := [u.kills, u.deaths, u.captures, u.score]
			for i in 4:
				_text(Vector2(x + 165 + i * 52, y), str(cols[i]), 14, c)
			y += 18
	if game.over:
		var y := r.end.y - 92
		_text(Vector2(w * 0.5, y), "VICTORY — " + DB.factions[game.config.factions[game.winner]].name, 24, BRASS, true)
		for a in game.awards():
			y += 20
			_text(Vector2(w * 0.5, y), a, 14, PAPER, true)
		_text(Vector2(w * 0.5, r.end.y - 8), "Press Esc to return to the menu", 14, PAPER, true)

# ------------------------------------------------------------- the retro screen

const RED := Color("#d83018")
const BAR := 92.0
var _faces := {}

## The view along the sights, which sit at the middle of the screen; false if
## this weapon has none drawn.
func _draw_sights(u: Soldier, weapon: Dictionary, kick: float, w: float, h: float, scale: float) -> bool:
	var frame := 1 if kick > 0.6 else (2 if kick > 0.15 else 0)
	var art := Sprites.sheet("weapon_%s_ads_%d" % [weapon.id, frame])
	if art == null:
		return false
	var size := art.get_size() * scale
	var rising := (1.0 - _ads) * 2.0
	var breathe := Vector2(sin(Time.get_ticks_msec() * 0.0011), cos(Time.get_ticks_msec() * 0.0017)) * 1.6 * scale
	var walk := Vector2(sin(_stride) * 2.5, absf(cos(_stride)) * 2.0) * scale * clampf(Vector2(u.velocity.x, u.velocity.z).length() / 3.0, 0.0, 1.0)
	var at := Vector2(w, h) * 0.5 - size * 0.5 + Vector2(_sway * scale * 0.08, rising * size.y * 0.55 + kick * 3.0 * scale) + breathe + walk
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shade := Lighting.at(u.global_position)
	draw_texture_rect(art, Rect2(at, size), false, Color(maxf(shade.r, 0.86), maxf(shade.g, 0.86), maxf(shade.b, 0.9)))
	return true

## Which drawn frame of a weapon shows. A gun: 0 ready, 1 firing, 2 recovering,
## then reloading through 3 (charge out), 4 (charge in) and 5 (action worked).
## A blade: drawn back (1), cutting (2) and following through (3).
static func weapon_frame(melee: bool, kick: float, reload: float, swing: float) -> int:
	if melee:
		if swing <= 0.0:
			return 0
		var t := 1.0 - swing
		return 1 if t < 0.2 else (2 if t < 0.5 else (3 if t < 0.82 else 0))
	if kick > 0.6:
		return 1
	if kick > 0.15:
		return 2
	if reload >= 0.0:
		return 3 if reload < 0.36 else (4 if reload < 0.72 else (5 if reload < 0.93 else 0))
	return 0

var _stride := 0.0
var _held := ""
var _drawing := 0.0
var _land := 0.0
var _fell := 0.0
var _sway := 0.0
var _last_yaw := 0.0
var _last_kick := 0.0
var _grenades := 0
var _throwing := -1.0
var _casting := -1.0
var _sprinting := 0.0
## 0 with the weapon at the hip, 1 with its sights at the eye.
var _ads := 0.0
var _casings: Array = []

## The weapon, drawn large and flat at the foot of the screen: it sways with the
## turn of the head, bobs with the stride, kicks, reloads, lands and is drawn.
func _weapon_view(u: Soldier, w: float, h: float) -> void:
	var weapon := u.weapon()
	var delta := get_process_delta_time()
	var melee: bool = weapon.def.type == "melee"
	var kick: float = weapon.kick
	var reload: float = clampf(1.0 - weapon.reload / weapon.reload_len, 0.0, 1.0) if weapon.reload > 0.0 else -1.0
	var swing: float = float(weapon.cd) / float(weapon.def.rate) if melee else 0.0
	var frame := weapon_frame(melee, kick, reload, swing)
	# held in the cache: a texture let go before the frame is drawn shows white
	var art := Sprites.sheet("weapon_%s_%d" % [weapon.id, frame])
	if art == null:
		return
	if weapon.id != _held:
		_held = weapon.id
		_drawing = 1.0
	_drawing = move_toward(_drawing, 0.0, delta * 4.5)
	if u.is_on_floor():
		if _fell > 4.0:
			_land = clampf(_fell / 12.0, 0.3, 1.0)
		_fell = 0.0
	else:
		_fell = maxf(-u.velocity.y, _fell)
	_land = move_toward(_land, 0.0, delta * 3.5)
	var turned := wrapf(pc.yaw - _last_yaw, -PI, PI)
	_last_yaw = pc.yaw
	_sway = lerpf(_sway, clampf(turned / maxf(delta, 0.001) * 22.0, -70.0, 70.0), minf(delta * 9.0, 1.0))
	# the free hand: a throw follows the grenade leaving, a power lifts the palm
	if weapon.id == _held and u.grenades < _grenades:
		_throwing = 0.0
	_grenades = u.grenades
	if u.model.acting() == Sprites.Act.CAST and _casting < 0.0:
		_casting = 0.0
	_throwing = -1.0 if _throwing < 0.0 or _throwing > 0.42 else _throwing + delta
	_casting = -1.0 if _casting < 0.0 or _casting > 0.45 else _casting + delta
	_sprinting = move_toward(_sprinting, 1.0 if u.sprint and Vector2(u.velocity.x, u.velocity.z).length() > 3.0 and kick <= 0.0 else 0.0, delta * 5.0)
	_ads = move_toward(_ads, 1.0 if u.aiming_down else 0.0, delta * 5.5)
	var scale := h / 290.0
	if _ads > 0.5 and _draw_sights(u, weapon, kick, w, h, scale):
		_last_kick = kick
		return
	var size := art.get_size() * scale
	var speed := Vector2(u.velocity.x, u.velocity.z).length()
	_stride += delta * (3.0 + speed * 1.6) * (1.0 if speed > 0.5 else 0.0)
	var moving := clampf(speed / 3.0, 0.0, 1.0)
	var bob := Vector2(sin(_stride) * 9.0, absf(cos(_stride)) * 7.0) * scale * 0.5 * moving
	bob.y += sin(Time.get_ticks_msec() * 0.0019) * 2.0 * scale * (1.0 - moving)   # breathing
	var drop: float = kick * 7.0 * scale + _drawing * size.y * 0.7 + _land * 34.0 * scale
	if reload >= 0.0:
		drop += sin(reload * PI) * 8.0 * scale
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var at := Vector2((w - size.x) * 0.5 + _sway * scale * 0.4, h - BAR - size.y + 10.0 * scale + drop) + bob
	# on the way up to the eye the weapon swings in toward the middle
	at += Vector2(-55.0, -18.0) * clampf(_ads * 2.0, 0.0, 1.0) * scale
	# running, the weapon is swung down across the body; throwing, it drops aside
	var aside := maxf(sin(clampf(_throwing / 0.42, 0.0, 1.0) * PI) if _throwing >= 0.0 else 0.0, 0.0)
	at += Vector2(34.0 * _sprinting + 90.0 * aside, 4.0 * _sprinting + 50.0 * aside + absf(sin(_stride)) * 14.0 * _sprinting) * scale
	var pivot := at + size * Vector2(0.55, 0.9)
	draw_set_transform(pivot, 0.42 * _sprinting + 0.2 * aside)
	# gloom dims the weapon less than the figures: it is close to the eye
	var shade := Lighting.at(u.global_position)
	shade = Color(maxf(shade.r, 0.86), maxf(shade.g, 0.86), maxf(shade.b, 0.9))
	draw_texture_rect(art, Rect2(at - pivot, size), false, shade)
	draw_set_transform(Vector2.ZERO)
	var hand := ""
	if _throwing >= 0.0:
		hand = "hand_throw_%d" % clampi(int(_throwing / 0.13), 0, 2)
	elif _casting >= 0.0:
		hand = "hand_cast"
	if hand != "":
		var palm := Sprites.sheet(hand)
		if palm:
			var reach := sin(clampf((_throwing / 0.42 if _throwing >= 0.0 else _casting / 0.45), 0.0, 1.0) * PI)
			draw_texture_rect(palm, Rect2(Vector2((w - size.x) * 0.5 - 40.0 * scale, h - BAR - size.y + (44.0 - 34.0 * reach) * scale), size), false)
	# spent cases tumble out to the right
	if weapon.def.type == "ammo" and kick > 0.9 and _last_kick <= 0.9:
		_casings.append({"at": at + size * Vector2(0.6, 0.55), "vel": Vector2(randf_range(150, 290), randf_range(-330, -200)), "age": 0.0})
	_last_kick = kick
	# a vented energy weapon steams
	if weapon.def.type == "heat" and reload >= 0.0:
		for i in 7:
			var rise := fposmod(Time.get_ticks_msec() * 0.0011 + i * 0.29, 1.0)
			var puff := at + size * Vector2(0.52 + 0.04 * sin(i * 2.4 + rise * 5.0), 0.56 - rise * 0.3)
			draw_rect(Rect2(puff, Vector2.ONE * (4.0 + rise * 14.0) * scale * 0.5), Color(0.85, 0.9, 0.92, 0.6 * (1.0 - rise)))
	for c in _casings:
		c.age += delta
		c.vel.y += 900.0 * delta
		c.at += c.vel * delta
		var long := int(c.age * 18.0) % 2 == 0
		draw_rect(Rect2(c.at, Vector2(9, 4) if long else Vector2(4, 9)), Color("#e0b040"))
		draw_rect(Rect2(c.at, Vector2(3, 3)), Color("#fff0a0"))
	_casings = _casings.filter(func(c): return c.age < 0.55 and c.at.y < h - BAR)

func _panel(r: Rect2) -> void:
	draw_rect(r, Color("#4c4640"))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color("#7c746a"))
	draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color("#7c746a"))
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 4), Vector2(r.size.x, 4)), Color("#24201c"))
	draw_rect(Rect2(r.position + Vector2(r.size.x - 4, 0), Vector2(4, r.size.y)), Color("#24201c"))

## The largest size, up to `most`, at which `text` fits in `width`.
func fit_size(text: String, width: float, most: int) -> int:
	var s := most
	while s > 7 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > width:
		s -= 1
	return s

func _figure_box(r: Rect2, value: String, label: String, colour := RED) -> void:
	_panel(r)
	_text(Vector2(r.get_center().x, r.position.y + 52), value, 44, colour, true)
	_text(Vector2(r.get_center().x, r.end.y - 12), label, 13, PAPER, true)

var _glance := 0
var _glance_for := 0.0
var _health_was := 0.0
var _ouch := 0.0

## Which of the five portraits to show: struck and hurt come first, then a
## look toward whoever fired, and otherwise a restless glance about.
func face_frame(u: Soldier, delta: float) -> int:
	if u.health < _health_was - 1.0:
		_ouch = 0.55 if _health_was - u.health > u.max_health * 0.15 else 0.3
		if not game.hurts.is_empty():
			var from: Vector3 = game.hurts[-1].from
			var local := Basis(Vector3.UP, pc.yaw).inverse() * (from - u.global_position)
			_glance = 1 if local.x < -2.0 else (2 if local.x > 2.0 else 0)
			_glance_for = 1.0
	_health_was = u.health
	_ouch = maxf(_ouch - delta, 0.0)
	_glance_for -= delta
	if _glance_for <= 0.0:
		_glance = [0, 0, 1, 2].pick_random()
		_glance_for = randf_range(0.7, 2.2)
	if _ouch > 0.0:
		return 3
	if u.health < u.max_health * 0.15:
		return 4
	return _glance

## The soldier's own face in the status bar; it watches, winces and reddens.
func _face(u: Soldier, r: Rect2) -> void:
	_panel(r)
	var name: String = Sprites.sheet_name(u.class_data.name if u.is_hero else u.faction_id, "hero" if u.is_hero else str(u.class_data.id))
	var sheet := Sprites.sheet(name + "_face")
	if sheet == null:
		return
	var hurt := 1.0 - clampf(u.health / u.max_health, 0.0, 1.0)
	var side := r.size.y - 8.0
	var frame := face_frame(u, get_process_delta_time())
	var jolt := Vector2(randf_range(-3, 3), randf_range(-2, 2)) if _ouch > 0.15 else Vector2.ZERO
	draw_texture_rect_region(sheet, Rect2(r.get_center() - Vector2(side, side) * 0.5 + jolt, Vector2(side, side)), Rect2(frame * 64, 0, 64, 64), Color(1.0, 1.0 - hurt * 0.55, 1.0 - hurt * 0.6))

var _flare := 0.0

## Marks at the crosshair when a shot tells, a flare when a shell bursts close,
## the heartbeat of a bad wound and the marksman's glass.
func _combat_marks(u: Soldier, w: float, h: float) -> void:
	var delta := get_process_delta_time()
	var mid := Vector2(w, h) * 0.5
	for f in Lighting.flashes:
		if f.reach > 8.0:
			var near: float = 1.0 - u.global_position.distance_to(f.pos) / float(f.reach)
			_flare = maxf(_flare, near * Lighting.strength(f) * 0.55)
	if _flare > 0.01:
		draw_rect(Rect2(0, 0, w, h - BAR), Color(1.0, 0.75, 0.4, _flare))
	_flare = move_toward(_flare, 0.0, delta * 2.5)
	var share := u.health / u.max_health
	if share < 0.3:
		var beat := pow(maxf(sin(Time.get_ticks_msec() * 0.0075), 0.0), 3.0)
		var red := Color(0.6, 0.0, 0.0, 0.1 + beat * 0.22 * (1.0 - share))
		Sfx.play_ui("heartbeat", 830)
		for band in 3:
			var edge := 22.0 * (band + 1)
			draw_rect(Rect2(0, 0, w, edge), red)
			draw_rect(Rect2(0, h - BAR - edge, w, edge), red)
			draw_rect(Rect2(0, 0, edge, h - BAR), red)
			draw_rect(Rect2(w - edge, 0, edge, h - BAR), red)
	if game.hit_mark > 0.0:
		var out := 10.0 + (1.0 - game.hit_mark) * 6.0
		var long := 9.0 if game.kill_mark <= 0.0 else 15.0
		var tone := Color(1, 1, 1, game.hit_mark) if game.kill_mark <= 0.0 else Color(1.0, 0.22, 0.12, minf(game.kill_mark * 2.0, 1.0))
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(mid + d * out, mid + d * (out + long), tone, 3.0)
	if game.kill_mark > 0.0:
		var pop := 1.0 + maxf(game.kill_mark - 0.8, 0.0) * 3.0
		_text(mid + Vector2(0, -52 - (1.0 - game.kill_mark) * 16.0), "ELIMINATED  %s" % game.last_kill, int(17 * pop), Color(1.0, 0.85, 0.4, minf(game.kill_mark * 3.0, 1.0)), true)
	game.hit_mark = move_toward(game.hit_mark, 0.0, delta * 4.0)
	game.kill_mark = move_toward(game.kill_mark, 0.0, delta * 0.65)

## Looking down a marksman's sight: all dark but the glass.
func scoped(u: Soldier) -> bool:
	return pc.zoomed and pc.enabled and pc.first_person and not game.over and u.vehicle == null and float(u.weapon().def.get("zoom", 45.0)) < 35.0

func _scope(w: float, h: float) -> void:
	var mid := Vector2(w, h) * 0.5
	var r := (h - BAR) * 0.44
	draw_arc(mid, r + w * 0.5, 0.0, TAU, 96, Color(0.02, 0.02, 0.015), w, false)
	draw_arc(mid, r, 0.0, TAU, 96, Color(0.1, 0.09, 0.07), 10.0)
	draw_arc(mid, r - 8.0, 0.0, TAU, 96, Color(0.6, 0.9, 0.7, 0.18), 6.0)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(mid + d * 14.0, mid + d * r, Color(0, 0, 0, 0.85), 1.5)
		for k in range(1, 5):
			var at: Vector2 = mid + d * (14.0 + k * 34.0)
			var across := Vector2(-d.y, d.x) * 5.0
			draw_line(at - across, at + across, Color(0, 0, 0, 0.85), 1.5)
	draw_circle(mid, 2.0, Color(1.0, 0.2, 0.1))

var _ended := 0.0

## The verdict slides in across the screen with the seven stars over it.
func _verdict(w: float, h: float) -> void:
	if not game.over or game.player == null:
		_ended = 0.0
		return
	_ended += get_process_delta_time()
	var won := game.winner == game.player.team
	var t := clampf(_ended / 0.6, 0.0, 1.0)
	var glide := 1.0 - pow(1.0 - t, 3.0)
	var y := h * 0.2
	var x := lerpf(-w, 0.0, glide)
	draw_rect(Rect2(x, y - 46, w, 92), Color("#8c140a") if won else Color("#1c1820"))
	for edge in [-46.0, 42.0]:
		draw_rect(Rect2(x, y + edge, w, 4), Color("#f0c040") if won else Color("#6c6878"))
	var word := "VICTORY" if won else "DEFEAT"
	_text(Vector2(w * 0.5 + x + 3, y + 23), word, 68, Color(0, 0, 0, 0.6), true)
	_text(Vector2(w * 0.5 + x, y + 20), word, 68, Color("#f8e0a0") if won else Color("#b8b0c0"), true)
	for i in 7:
		var appear := clampf((_ended - 0.5 - i * 0.09) * 5.0, 0.0, 1.0)
		if appear > 0.0:
			var at := Vector2(w * 0.5 + (i - 3) * 52.0, y - 66.0 - sin(i * PI / 6.0) * 26.0)
			var r := 13.0 * (2.0 - appear) * (1.0 + 0.12 * sin(_ended * 4.0 + i))
			var pts := PackedVector2Array()
			for k in 10:
				pts.append(at + Vector2.from_angle(-PI * 0.5 + k * PI / 5.0 + (1.0 - appear) * 3.0) * (r if k % 2 == 0 else r * 0.42))
			draw_colored_polygon(pts, Color("#fff0b0", appear) if won else Color("#8c88a0", appear))

static func weapon_busy(u: Soldier) -> bool:
	return u.vehicle == null and u.weapon().reload > 0.0

## Red at the edges when struck, with a wedge pointing toward whoever did it.
func _wounds(w: float, h: float) -> void:
	var delta := get_process_delta_time()
	var worst := 0.0
	for hit in game.hurts:
		hit.t -= delta * 1.1
		worst = maxf(worst, hit.t)
		var to: Vector3 = hit.from - game.player.global_position
		if Vector2(to.x, to.z).length() > 1.0 and hit.t > 0.0:
			var local := Basis(Vector3.UP, pc.yaw).inverse() * to
			var a := atan2(local.z, local.x)
			var c := Vector2(w, h) * 0.5
			var tip := c + Vector2.from_angle(a) * 150.0
			draw_colored_polygon(PackedVector2Array([tip, c + Vector2.from_angle(a - 0.2) * 112.0, c + Vector2.from_angle(a + 0.2) * 112.0]), Color(0.95, 0.12, 0.08, minf(hit.t, 0.85)))
	game.hurts = game.hurts.filter(func(x): return x.t > 0.0)
	if worst > 0.0:
		for band in 4:
			var edge := 16.0 * (band + 1)
			var red := Color(0.8, 0.05, 0.02, worst * 0.14)
			draw_rect(Rect2(0, 0, w, edge), red)
			draw_rect(Rect2(0, h - edge, w, edge), red)
			draw_rect(Rect2(0, 0, edge, h), red)
			draw_rect(Rect2(w - edge, 0, edge, h), red)

func _retro_vitals(u: Soldier, w: float, h: float) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if scoped(u):
		_scope(w, h)
	elif u.vehicle == null and pc.first_person:
		_weapon_view(u, w, h)
	_combat_marks(u, w, h)
	var mid := Vector2(w, h) * 0.5
	# the sight opens as fire is sustained
	var gap: float = 9.0 + u.weapon().bloom * 14.0
	for d in ([] if _ads > 0.5 else [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]):
		draw_rect(Rect2(mid + d * gap - Vector2(2, 2), Vector2(4, 4)), PAPER)
	if weapon_busy(u):
		var w0 := u.weapon()
		_bar(Rect2(mid.x - 60, mid.y + 34, 120, 8), 1.0 - w0.reload / w0.reload_len, PAPER)
		_text(mid + Vector2(0, 60), "VENTING" if w0.def.type == "heat" else "RELOADING", 14, PAPER, true)
	if u.stamina < 0.98:
		_bar(Rect2(mid.x - 45, h - BAR - 14, 90, 6), u.stamina, Color("#d8b05a"))
	var top := h - BAR
	_panel(Rect2(0, top, w, BAR))
	var unit := w / 8.0
	var weapon := u.weapon()
	if u.vehicle:
		var v := u.vehicle
		_figure_box(Rect2(0, top, unit * 1.4, BAR), "%d" % ceili(v.health), "HULL")
		_figure_box(Rect2(unit * 1.4, top, unit * 1.6, BAR), "%d%%" % ceili(u.health / u.max_health * 100.0), "HEALTH")
	else:
		var ammo := "--"
		match weapon.def.type:
			"ammo":
				ammo = str(weapon.mag)
			"heat":
				ammo = "%d%%" % int((1.0 - weapon.heat) * 100.0)
		var label := "AMMO  / %d" % weapon.reserve if weapon.def.type == "ammo" else ("OVERHEATED" if weapon.overheated else ("CHARGE" if weapon.def.type == "heat" else "BLADE"))
		_figure_box(Rect2(0, top, unit * 1.4, BAR), ammo, label)
		_figure_box(Rect2(unit * 1.4, top, unit * 1.6, BAR), "%d%%" % ceili(u.health / u.max_health * 100.0), "HEALTH")
	# the arms carried
	var arms := Rect2(unit * 3.0, top, unit * 1.1, BAR)
	_panel(arms)
	for i in u.weapons.size():
		var label := "%d %s" % [i + 1, u.weapons[i].def.name]
		_text(Vector2(arms.position.x + 10, top + 28 + i * 20), label, fit_size(label, arms.size.x - 18, 13), Color("#f8d040") if i == u.weapon_index else Color("#8c847c"))
	_text(Vector2(arms.get_center().x, h - 12), "ARMS", 13, PAPER, true)
	_face(u, Rect2(unit * 4.1, top, unit * 0.9, BAR))
	_figure_box(Rect2(unit * 5.0, top, unit * 1.0, BAR), str(u.grenades), "GRENADES", Color("#d8a020"))
	_figure_box(Rect2(unit * 6.0, top, unit * 1.0, BAR), str(u.score), "SCORE", Color("#d8a020"))
	_figure_box(Rect2(unit * 7.0, top, unit, BAR), str(game.tickets[u.team]) if game.tickets[u.team] < 9000 else "--", "REINFORCE", Color("#d8a020"))
	_text(Vector2(12, top - 30), u.class_data.name + ("   HERO %s" % ("" if u.hero_time > 999.0 else "%ds" % int(u.hero_time)) if u.is_hero else ""), 16, BRASS)
	var squad := game.followers().size()
	_text(Vector2(12, top - 10), "[T] squad following: %d" % squad if squad else "[T] order squad · [F] swap · [Q] ability · [V] view", 12, BRASS if squad else PAPER)
	var near := pc.nearby_vehicle()
	if near:
		_text(mid + Vector2(0, 70), "[E] Enter %s" % near.title, 18, PAPER, true)
	if game.hero_available(u) and not u.is_hero and game.mode_name() == "conquest":
		_text(Vector2(w * 0.5, top - 56), "HERO AVAILABLE — press [H] at a friendly command post", 17, BRASS, true)
	for p in game.posts:
		if u.global_position.distance_to(p.global_position) < CommandPost.RADIUS and not p.locked:
			_text(Vector2(w * 0.5, top - 24), p.post_name + ("  — CONTESTED" if p.contested else ""), 16, PAPER, true)
			var t := p.owner_team if p.owner_team >= 0 else p.claimant
			_bar(Rect2(w * 0.5 - 110, top - 16, 220, 12), p.meter, CommandPost.COLORS[t])
