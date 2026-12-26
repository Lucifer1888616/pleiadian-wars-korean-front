class_name VehicleModels
## A distinct walker, hover transport, saucer and tank for each faction.
## Every builder fills part lists (see Meshes.build); -Z is the front.

## Returns {hull, top, barrel, rotor, legs: [{at, parts}], turret_y}.
static func build(kind: String, look: String, c: Dictionary) -> Dictionary:
	var out := {"hull": [], "top": [], "barrel": [], "rotor": [], "legs": [], "turret_y": 1.6}
	match kind:
		"tank":
			out.turret_y = _build_tank(look, c, out.hull, out.top, out.barrel)
			if look in ["kpa", "rok"]:
				_stowage(Color(c.vehicle), out.hull, out.top)
				_tank_markings(look, c, out)
		"walker":
			_walker(look, c, out)
			_walker_detail(c, out)
		"hover":
			_hover(look, c, out)
			_hover_detail(c, out)
		"saucer":
			_saucer(look, c, out)
			_saucer_detail(c, out)
		"turret":
			_turret(look, c, out)
		"relay":
			var d := Color(c.vehicle).darkened(0.45)
			var g := Color(c.glow)
			out.turret_y = 2.6
			out.hull = [["cyl", Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 8), d, Vector3.ZERO, "metal"], ["box", Vector3(0, 1.7, 0), Vector3(0.6, 2.4, 0.6), Color("#14101c")],
				["ball", Vector3(0, 3.35, 0), Vector3(0.42, 0.42, 0), g, Vector3.ZERO, "glow"]]
			for i in 3:
				out.hull.append(["box", Vector3(0, 1.0 + i * 0.7, 0), Vector3(0.68, 0.08, 0.68), g, Vector3.ZERO, "glow"])
	return out

## What a crew hangs on a tank: cans, bedrolls, tool boxes, spare links, tow
## cable and a roof machine gun.
static func _stowage(v: Color, hull: Array, top: Array) -> void:
	var d := v.darkened(0.5)
	var canvas := Color("#7c7050")
	for x in [-1.0, -0.55, 0.55, 1.0]:
		_box(hull, Vector3(x, 1.12, 3.12), Vector3(0.36, 0.52, 0.2), v.darkened(0.08 if absf(x) > 0.8 else 0.22))
		_box(hull, Vector3(x, 1.42, 3.12), Vector3(0.14, 0.09, 0.1), d, Vector3.ZERO, "metal")
	for x in [-1.75, 1.75]:
		_box(hull, Vector3(x, 1.34, -1.1), Vector3(0.62, 0.3, 1.1), v.darkened(0.15))
		_box(hull, Vector3(x, 1.5, -1.1), Vector3(0.66, 0.05, 1.14), v.darkened(0.3))
		_rod(hull, Vector3(x * 0.92, 1.25, -0.3), Vector3(x * 0.92, 1.25, 2.6), 0.045, d)
		_box(hull, Vector3(x, 1.24, -2.95), Vector3(0.86, 0.06, 0.7), v.darkened(0.2), Vector3(-28, 0, 0))
	for i in 4:
		_box(hull, Vector3(-0.75 + i * 0.5, 1.42, -2.2), Vector3(0.42, 0.1, 0.34), Color("#2c2a26"), Vector3(-20, 0, 0), "metal")
	_cyl(hull, Vector3(1.05, 1.68, 1.35), 0.17, 1.1, canvas, Vector3(90, 0, 0), "cloth")
	_cyl(top, Vector3(0, 0.4, 1.85), 0.24, 1.7, canvas, Vector3(0, 0, 90), "cloth")
	for x in [-0.55, 0.55]:
		_cyl(top, Vector3(x, 0.4, 1.85), 0.26, 0.07, d, Vector3(0, 0, 90), "cloth")
	# pintle machine gun beside the hatch
	_rod(top, Vector3(0.42, 0.9, 0.15), Vector3(0.42, 1.3, 0.15), 0.045, d)
	_box(top, Vector3(0.42, 1.34, 0.05), Vector3(0.12, 0.16, 0.5), d, Vector3.ZERO, "metal")
	_rod(top, Vector3(0.42, 1.36, -0.15), Vector3(0.42, 1.36, -1.0), 0.028, Color("#1c1c1c"))
	_box(top, Vector3(0.56, 1.28, 0.12), Vector3(0.16, 0.2, 0.24), v.darkened(0.3))

# ---------------------------------------------------------------- markings

## Which of the seven bars of a stencilled digit are painted.
const DIGITS := ["abcdef", "bc", "abged", "abgcd", "fgbc", "afgcd", "afgedc", "abc", "abcdefg", "abcdfg"]

static func _number(list: Array, at: Vector3, yaw: float, text: String, size: float, color: Color) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var bars := {"a": [0.0, 1.0, 1], "g": [0.0, 0.0, 1], "d": [0.0, -1.0, 1], "f": [-0.5, 0.5, 0], "b": [0.5, 0.5, 0], "e": [-0.5, -0.5, 0], "c": [0.5, -0.5, 0]}
	for i in text.length():
		var x := (i - (text.length() - 1) * 0.5) * size * 0.85
		for seg in DIGITS[int(text[i])]:
			var bar: Array = bars[seg]
			var flat: bool = bar[2] == 1
			list.append(["box", at + turn * Vector3(x + float(bar[0]) * size * 0.55, float(bar[1]) * size * 0.5, 0),
				Vector3(size * 0.55 if flat else size * 0.13, size * 0.13 if flat else size * 0.5, 0.012), color, Vector3(0, yaw, 0), "default"])

static func _tank_markings(look: String, c: Dictionary, out: Dictionary) -> void:
	var white := Color("#d8d4c4")
	var mark := Color("#b82418") if look in ["", "kpa"] else Color(c.accent)
	var number := "731" if look == "rok" else "215"
	var plate := Color(c.vehicle).darkened(0.12)
	for side in [-1.0, 1.0]:
		var yaw: float = side * 90.0
		# a flat spaced-armour plate on each flank of the turret carries them
		out.top.append(["box", Vector3(side * 1.3, 0.42, 0.25), Vector3(0.07, 0.52, 1.5), plate])
		for z in [-0.3, 0.8]:
			out.top.append(["box", Vector3(side * 1.12, 0.42, z), Vector3(0.34, 0.08, 0.08), plate.darkened(0.3)])
		var face := Vector3(side * 1.343, 0.42, 0.25)
		out.top.append(["star", face + Vector3(0, 0.01, side * 0.48), Vector3(0.19, 0, 0), mark, Vector3(0, yaw, 0), "default"])
		_number(out.top, face + Vector3(0, 0, -side * 0.2), yaw, number, 0.3, white)

# ---------------------------------------------------------------- fittings

## A ring of rivet heads.
static func _rivets(list: Array, centre: Vector3, radius: float, count: int, color: Color, size := 0.045) -> void:
	for i in count:
		var a := TAU * i / count
		_ball(list, centre + Vector3(cos(a) * radius, 0, sin(a) * radius), size, size * 0.8, color, "metal")

## A sagging hose between two points.
static func _hose(list: Array, a: Vector3, b: Vector3, sag: float, r: float, color: Color) -> void:
	var mid := (a + b) * 0.5 - Vector3(0, sag, 0)
	_loft(list, Vector3.ZERO, color, [[a, r], [a.lerp(mid, 0.6), r], [mid, r], [mid.lerp(b, 0.4), r], [b, r]], 7, "leather")

static func _walker_detail(c: Dictionary, out: Dictionary) -> void:
	var d := Color(c.vehicle).darkened(0.45)
	var v := Color(c.vehicle)
	var top: Array = out.top
	var rubber := Color("#1c1a18")
	# turntable bearing, crew hatch with handle, vents, hydraulic hoses, lamps, aerial
	_rivets(top, Vector3(0, -0.42, 0), 0.92, 16, d)
	_cyl(top, Vector3(-0.45, 1.05, -0.35), 0.3, 0.09, v.darkened(0.2), Vector3.ZERO, "paint", 12)
	_rod(top, Vector3(-0.6, 1.14, -0.35), Vector3(-0.3, 1.14, -0.35), 0.025, d)
	for i in 4:
		_box(top, Vector3(0.5, 0.95 - i * 0.09, 1.12), Vector3(0.5, 0.035, 0.1), rubber, Vector3.ZERO, "metal")
	for x in [-1.0, 1.0]:
		_hose(top, Vector3(x * 0.7, -0.2, 0.9), Vector3(x * 1.3, 0.05, 0.3), 0.35, 0.07, rubber)
		_cyl(top, Vector3(x * 0.82, 0.78, -1.0), 0.11, 0.16, d, Vector3(90, 0, 0), "metal", 10)
		_ball(top, Vector3(x * 0.82, 0.78, -1.09), 0.08, 0.08, Color("#fff0c0"), "glow")
	_rod(top, Vector3(0.75, 0.9, 0.7), Vector3(0.85, 2.3, 0.85), 0.018, rubber)
	for leg in out.legs:
		var parts: Array = leg.parts
		_rod(parts, Vector3(0.0, -0.15, 0.22), Vector3(0.0, -1.0, 0.62), 0.05, Color("#b8bcc0"))
		_hose(parts, Vector3(0.15, -0.1, 0.1), Vector3(0.12, -1.3, 0.55), 0.15, 0.035, rubber)

static func _hover_detail(c: Dictionary, out: Dictionary) -> void:
	var v := Color(c.vehicle)
	var d := v.darkened(0.45)
	var hull: Array = out.hull
	var top: Array = out.top
	# hand rails, deck hatches, headlamps, tail lamps and a whip aerial
	for x in [-1.05, 1.05]:
		_rod(hull, Vector3(x, 1.55, -0.8), Vector3(x, 1.55, 1.3), 0.03, d)
		for z in [-0.8, 0.25, 1.3]:
			_rod(hull, Vector3(x, 1.25, z), Vector3(x, 1.55, z), 0.025, d)
		_cyl(hull, Vector3(x * 0.6, 1.05, -2.45), 0.13, 0.14, d, Vector3(90, 0, 0), "metal", 12)
		_ball(hull, Vector3(x * 0.6, 1.05, -2.53), 0.1, 0.1, Color("#fff0c0"), "glow")
		_box(hull, Vector3(x * 0.8, 1.15, 2.2), Vector3(0.18, 0.1, 0.05), Color("#e02818"), Vector3.ZERO, "glow")
	for z in [0.7, 1.45]:
		_box(hull, Vector3(0, 1.37, z), Vector3(0.7, 0.07, 0.55), v.darkened(0.22))
		_rod(hull, Vector3(-0.15, 1.45, z), Vector3(0.15, 1.45, z), 0.022, d)
	_rod(hull, Vector3(-0.95, 1.2, 1.8), Vector3(-1.1, 3.0, 2.1), 0.016, Color("#1c1a18"))
	_rivets(top, Vector3(0, 0.02, 0.1), 0.56, 12, d, 0.035)

static func _saucer_detail(c: Dictionary, out: Dictionary) -> void:
	var v := Color(c.vehicle)
	var d := v.darkened(0.45)
	var rotor: Array = out.rotor
	var hull: Array = out.hull
	# rivet seams, portholes round the dome, hatch lines
	_rivets(rotor, Vector3(0, 0.1, 0), 2.95, 40, d)
	_rivets(rotor, Vector3(0, 0.34, 0), 2.05, 28, d)
	for i in 10:
		var a := TAU * (i + 0.5) / 10.0
		var at := Vector3(cos(a) * 1.22, 0.55, sin(a) * 1.22)
		_ball(rotor, at, 0.13, 0.11, d, "metal")
		_ball(rotor, at * Vector3(1.06, 1.0, 1.06), 0.08, 0.07, Color("#ffe8a0"), "glow")
	for i in 5:
		var a := TAU * i / 5.0
		_box(rotor, Vector3(cos(a) * 2.45, 0.2, sin(a) * 2.45), Vector3(0.75, 0.05, 0.05), d, Vector3(0, -rad_to_deg(a), -12), "metal")
	# three folded landing struts and a belly emitter
	for i in 3:
		var a := TAU * i / 3.0 + PI / 2
		var root := Vector3(cos(a) * 1.5, 0.45, sin(a) * 1.5)
		var foot := Vector3(cos(a) * 2.1, -0.02, sin(a) * 2.1)
		_rod(hull, root, foot, 0.09, d)
		_rod(hull, root + Vector3(0, -0.05, 0), foot.lerp(root, 0.4) + Vector3(0, -0.15, 0), 0.05, Color("#b8bcc0"))
		_cyl(hull, foot, 0.28, 0.09, d, Vector3.ZERO, "metal", 12)
	_cyl(hull, Vector3(0, 0.18, 0), 0.6, 0.16, d, Vector3.ZERO, "metal", 16)
	_ball(hull, Vector3(0, 0.08, 0), 0.34, 0.16, Color(c.glow), "glow")

# ------------------------------------------------------------------- helpers

## A tube through [offset, radius] pairs or [offset, side, depth] triples.
static func _loft(list: Array, at: Vector3, color: Color, rings: Array, sides := 16, surface := "paint") -> void:
	list.append(["lathe", at, Vector3(sides, 0, 0), color, Vector3.ZERO, surface, rings])

static func _rod(list: Array, a: Vector3, b: Vector3, r: float, color: Color, surface := "metal") -> void:
	_loft(list, Vector3.ZERO, color, [[a, r], [b, r]], 8, surface)

static func _cyl(list: Array, at: Vector3, r: float, h: float, color: Color, rot := Vector3.ZERO, surface := "paint", sides := 10) -> void:
	list.append(["cyl", at, Vector3(r, h, sides), color, rot, surface])

static func _box(list: Array, at: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO, surface := "paint") -> void:
	list.append(["box", at, size, color, rot, surface])

static func _ball(list: Array, at: Vector3, r: float, ry: float, color: Color, surface := "paint") -> void:
	list.append(["ball", at, Vector3(r, ry, 0), color, Vector3.ZERO, surface])

static func _cone(list: Array, at: Vector3, r: float, h: float, color: Color, rot := Vector3.ZERO, surface := "metal", sides := 6) -> void:
	list.append(["cone", at, Vector3(r, h, sides), color, rot, surface])

static func _gun(list: Array, x: float, y: float, r: float, length: float, color: Color, muzzle: Color) -> void:
	_cyl(list, Vector3(x, y, -length * 0.5), r, length, color, Vector3(90, 0, 0), "metal", 8)
	_cyl(list, Vector3(x, y, -length), r * 1.5, 0.22, muzzle, Vector3(90, 0, 0), "metal", 8)

# ------------------------------------------------------------------- turrets

static func _turret(look: String, c: Dictionary, out: Dictionary) -> void:
	var v := Color(c.vehicle)
	var d := v.darkened(0.45)
	var a := Color(c.accent)
	var g := Color(c.glow)
	var hull: Array = out.hull
	var top: Array = out.top
	var barrel: Array = out.barrel
	out.turret_y = 1.2
	# a ring of sandbags and a splayed mounting, common to every army
	for i in 14:
		var ang := TAU * i / 14.0
		if absf(wrapf(ang - PI * 0.5, -PI, PI)) < 0.5:
			continue
		for course in 2:
			var at := Vector3(cos(ang + course * 0.22) * 1.55, 0.14 + course * 0.24, sin(ang + course * 0.22) * 1.55)
			var along := Vector3(-sin(ang), 0, cos(ang)) * 0.33
			_loft(hull, Vector3.ZERO, Color("#9a8862").darkened(0.08 * (i % 3)), [[at - along, 0.05], [at - along * 0.6, 0.16], [at + along * 0.6, 0.16], [at + along, 0.05]], 8, "cloth")
	for k in 3:
		var ang := TAU * k / 3.0 + PI / 6.0
		_rod(hull, Vector3(0, 0.55, 0), Vector3(cos(ang) * 1.15, 0.08, sin(ang) * 1.15), 0.1, d)
		_cyl(hull, Vector3(cos(ang) * 1.15, 0.06, sin(ang) * 1.15), 0.22, 0.1, d, Vector3.ZERO, "metal")
	_cyl(hull, Vector3(0, 0.75, 0), 0.34, 0.7, v)
	_cyl(hull, Vector3(0, 1.12, 0), 0.55, 0.12, d, Vector3.ZERO, "metal", 14)
	match look:
		"pleiadian":
			# a floating crystal emitter between two silver arms
			for x in [-0.55, 0.55]:
				_rod(top, Vector3(x, 0.0, 0.2), Vector3(x * 0.8, 0.75, -0.2), 0.07, a)
			_ball(top, Vector3(0, 0.55, 0.1), 0.36, 0.42, g.lightened(0.35), "glow")
			for i in 7:
				var ang := TAU * i / 7.0
				_cone(top, Vector3(cos(ang) * 0.55, 0.55 + sin(ang) * 0.55, 0.1), 0.07, 0.35, g.lightened(0.5), Vector3(0, 0, rad_to_deg(ang) - 90), "metal", 5)
			_gun(barrel, 0.0, 0.25, 0.09, 2.4, a, g)
		"minhapi":
			# a gilded solar lance before its disc
			_box(top, Vector3(0, 0.3, 0.2), Vector3(0.9, 0.55, 0.8), v)
			_cyl(top, Vector3(0, 0.75, 0.62), 0.62, 0.09, a, Vector3(90, 0, 0), "metal", 20)
			_cyl(top, Vector3(0, 0.75, 0.56), 0.3, 0.09, Color("#ff9030"), Vector3(90, 0, 0), "glow", 16)
			for x in [-0.55, 0.55]:
				_box(top, Vector3(x, 0.3, -0.1), Vector3(0.12, 0.8, 0.5), a, Vector3(0, 0, -x * 20), "metal")
			_gun(barrel, 0.0, 0.0, 0.12, 2.5, a, g)
		"kharzathi":
			# a black pod with a single eye and spines
			_loft(top, Vector3(0, 0.35, 0), v, [[Vector3(0, 0, -0.75), 0.18], [Vector3(0, 0, -0.35), 0.55], [Vector3(0, 0, 0.3), 0.62], [Vector3(0, 0, 0.85), 0.15]], 10)
			_ball(top, Vector3(0, 0.55, -0.55), 0.16, 0.12, g, "glow")
			for i in 4:
				_cone(top, Vector3(0, 0.9, -0.2 + i * 0.27), 0.11, 0.55, a, Vector3(25, 0, 0))
			for x in [-0.6, 0.6]:
				_cone(top, Vector3(x, 0.35, 0.1), 0.14, 0.7, a, Vector3(0, 0, -x * 140))
				_gun(barrel, x * 0.5, -0.1, 0.09, 1.9, d, a)
		"rok":
			# four heavy machine guns behind a split shield
			for x in [-0.55, 0.55]:
				_box(top, Vector3(x, 0.45, -0.3), Vector3(0.55, 0.95, 0.08), v, Vector3(0, -x * 25, 0))
			_box(top, Vector3(0, 0.3, 0.25), Vector3(0.7, 0.45, 0.8), d)
			for x in [-0.22, 0.22]:
				for y in [-0.08, 0.2]:
					_gun(barrel, x, y, 0.045, 1.9, d, d)
				_box(top, Vector3(x * 2.4, 0.2, 0.35), Vector3(0.28, 0.35, 0.4), v.darkened(0.25))
			_cyl(top, Vector3(0, 0.85, 0.45), 0.26, 0.06, d, Vector3(75, 0, 0), "metal", 12)
		_:
			# twin anti-aircraft cannon with a sloped shield, drum magazines and a seat
			for x in [-0.6, 0.6]:
				_prism(top, Vector3(x, 0.0, -0.25), 0.55, v, [Vector2(-0.3, 0.0), Vector2(-0.05, 1.0), Vector2(0.06, 1.0), Vector2(-0.16, 0.0)])
				_cyl(top, Vector3(x * 0.72, 0.42, 0.15), 0.24, 0.2, d, Vector3(0, 0, 90), "metal", 14)
				_cyl(top, Vector3(x * 1.45, 0.38, 0.0), 0.16, 0.05, Color("#d81818"), Vector3(90, 0, 0), "paint", 5)
			_box(top, Vector3(0, 0.25, 0.2), Vector3(0.55, 0.4, 0.9), d, Vector3.ZERO, "metal")
			_rod(top, Vector3(0, 0.1, 0.65), Vector3(0, -0.15, 1.05), 0.05, d)
			_box(top, Vector3(0, -0.12, 1.1), Vector3(0.45, 0.08, 0.35), Color("#4a3420"), Vector3.ZERO, "leather")
			for x in [-0.2, 0.2]:
				_gun(barrel, x, 0.0, 0.07, 2.6, d, d)

# ------------------------------------------------------------------- walkers

## A two-segment leg from the hip to a foot 2.45 below it.
static func _leg(hip: Vector3, knee: Vector3, ankle: Vector3, thick: float, shell: Color, joint: Color, foot: String) -> Array:
	var p: Array = []
	_ball(p, Vector3.ZERO, thick * 1.35, thick * 1.35, joint, "metal")
	_loft(p, Vector3.ZERO, shell, [[Vector3.ZERO, thick * 0.8], [knee * 0.4, thick * 1.3], [knee, thick * 0.7]], 10)
	_ball(p, knee, thick, thick, joint, "metal")
	_loft(p, Vector3.ZERO, shell, [[knee, thick * 0.6], [knee.lerp(ankle, 0.35), thick], [ankle, thick * 0.5]], 10)
	_ball(p, ankle, thick * 0.75, thick * 0.75, joint, "metal")
	var sole := Vector3(ankle.x, -2.45, ankle.z)
	match foot:
		"claw":
			for toe in [-0.25, 0.0, 0.25]:
				_cone(p, sole + Vector3(toe, 0.0, -0.45), 0.13, 0.8, joint.darkened(0.2), Vector3(-90, -toe * 70, 0))
			_box(p, sole, Vector3(0.6, 0.2, 0.7), joint, Vector3.ZERO, "metal")
		"point":
			_cone(p, sole + Vector3(0, 0.05, 0), thick * 0.9, 0.5, joint, Vector3(180, 0, 0))
		"disc":
			_cyl(p, sole, 0.55, 0.18, joint, Vector3.ZERO, "metal", 12)
		_:
			_box(p, sole + Vector3(0, 0, -0.1), Vector3(0.85, 0.2, 1.3), joint, Vector3.ZERO, "metal")
			for toe in [-0.27, 0.0, 0.27]:
				_box(p, sole + Vector3(toe, -0.03, -0.82), Vector3(0.2, 0.13, 0.35), joint.darkened(0.2), Vector3.ZERO, "metal")
	return p

static func _walker(look: String, c: Dictionary, out: Dictionary) -> void:
	var v := Color(c.vehicle)
	var d := v.darkened(0.45)
	var a := Color(c.accent)
	var g := Color(c.glow)
	var top: Array = out.top
	var barrel: Array = out.barrel
	out.turret_y = 2.9
	var biped := func(spread: float, knee: Vector3, thick: float, shell: Color, foot: String) -> void:
		for x in [-spread, spread]:
			out.legs.append({"at": Vector3(x, 2.5, 0), "parts": _leg(Vector3.ZERO, knee, Vector3(0, -2.3, 0), thick, shell, d, foot)})
	match look:
		"rok":
			# slab-armoured cab, missile boxes and an obsidian engine
			_prism(top, Vector3.ZERO, 2.3, v, [Vector2(-1.45, 0.0), Vector2(-0.8, 1.1), Vector2(1.1, 1.1), Vector2(1.3, -0.2), Vector2(-0.8, -0.35)])
			_box(top, Vector3(0, 0.6, -1.18), Vector3(1.3, 0.2, 0.12), g, Vector3(-32, 0, 0), "glow")
			for x in [-1.5, 1.5]:
				_box(top, Vector3(x, 0.75, 0.2), Vector3(0.7, 0.75, 1.3), v.darkened(0.12))
				for k in 4:
					_cyl(top, Vector3(x - 0.16 + (k % 2) * 0.32, 0.6 + (k / 2) * 0.32, -0.48), 0.12, 0.12, Color("#141018"), Vector3(90, 0, 0), "metal", 8)
				_gun(barrel, x, -0.35, 0.16, 2.4, d, a)
			_cone(top, Vector3(0, 1.55, 0.9), 0.45, 1.1, Color("#1c1030"), Vector3(20, 0, 0), "metal", 5)
			_box(top, Vector3(0, 0.55, 1.35), Vector3(1.2, 0.5, 0.2), g, Vector3.ZERO, "glow")
			biped.call(1.1, Vector3(0, -1.15, 0.55), 0.3, v, "pad")
		"pleiadian":
			# a crystal dome on slender stilts
			_loft(top, Vector3.ZERO, v, [[Vector3(0, -0.4, 0), 0.3], [Vector3(0, 0.0, 0), 1.2], [Vector3(0, 0.45, 0), 1.35], [Vector3(0, 0.7, 0), 1.0]], 20)
			_ball(top, Vector3(0, 0.75, 0), 0.85, 0.85, g.lightened(0.35), "glow")
			_cyl(top, Vector3(0, 0.72, 0), 1.08, 0.1, a, Vector3.ZERO, "metal", 16)
			for i in 7:
				var ang := TAU * i / 7.0
				_cone(top, Vector3(cos(ang) * 1.3, 0.95, sin(ang) * 1.3), 0.11, 0.9, g.lightened(0.5), Vector3(sin(ang) * 25, 0, -cos(ang) * 25), "metal", 5)
			for x in [-1.35, 1.35]:
				_gun(barrel, x, -0.1, 0.1, 2.8, a, g)
			biped.call(1.15, Vector3(0, -1.05, -0.45), 0.17, v.lightened(0.1), "point")
		"minhapi":
			# the sacred solar walker: nemes cockpit beneath a sun disc
			_loft(top, Vector3.ZERO, v, [[Vector3(0, -0.3, 0), 0.6, 0.6], [Vector3(0, 0.2, 0), 1.15, 1.2], [Vector3(0, 0.95, 0), 0.9, 0.95], [Vector3(0, 1.15, 0), 0.4, 0.4]], 14)
			_ball(top, Vector3(0, 0.6, -1.05), 0.5, 0.6, a, "metal")
			for x in [-0.62, 0.62]:
				_box(top, Vector3(x, 0.45, -0.9), Vector3(0.28, 1.15, 0.35), a, Vector3(0, 0, -x * 24), "metal")
				_ball(top, Vector3(x * 0.3, 0.68, -1.52), 0.09, 0.07, g, "glow")
			_cyl(top, Vector3(0, 1.45, 0.75), 1.15, 0.12, a, Vector3(90, 0, 0), "metal", 20)
			_cyl(top, Vector3(0, 1.45, 0.68), 0.6, 0.12, Color("#ff9030"), Vector3(90, 0, 0), "glow", 20)
			for x in [-1.4, 1.4]:
				_ball(top, Vector3(x, 0.25, 0), 0.4, 0.4, a, "metal")
				_gun(barrel, x, -0.05, 0.14, 2.3, a, g)
			biped.call(1.05, Vector3(0, -1.15, 0.6), 0.27, v, "disc")
		"kharzathi":
			# four-legged crawler under a black carapace
			_loft(top, Vector3(0, -0.2, 0), v, [[Vector3(0, -0.35, 0), 0.7, 1.0], [Vector3(0, 0.0, 0), 1.35, 1.7], [Vector3(0, 0.55, 0.15), 1.0, 1.35], [Vector3(0, 0.85, 0.3), 0.15, 0.2]], 12)
			for i in 4:
				_cone(top, Vector3(0, 0.75 - i * 0.05, -0.5 + i * 0.5), 0.2, 0.9 - i * 0.1, a, Vector3(30, 0, 0))
			for x in [-0.45, 0.0, 0.45]:
				_ball(top, Vector3(x, 0.05 - absf(x) * 0.2, -1.62 + absf(x) * 0.3), 0.14, 0.12, g, "glow")
			for x in [-0.55, 0.55]:
				_gun(barrel, x, -0.6, 0.15, 2.3, d, a)
				_cone(top, Vector3(x * 1.3, -0.45, -1.7), 0.14, 0.9, a, Vector3(-100, x * 40, 0))
			for x in [-1.0, 1.0]:
				for z in [-0.9, 0.9]:
					var knee := Vector3(x * 0.95, -0.35, z * 0.5)
					out.legs.append({"at": Vector3(x, 2.45, z), "parts": _leg(Vector3.ZERO, knee, Vector3(x * 0.8, -2.25, z * 0.8), 0.19, v, d, "point")})
		_:
			# Chollima: a riveted boiler with smokestacks and a horse-head prow
			_loft(top, Vector3(0, 0.3, 0), v, [[Vector3(0, 0, -1.25), 0.7], [Vector3(0, 0, -0.9), 1.05], [Vector3(0, 0, 0.9), 1.05], [Vector3(0, 0, 1.3), 0.7]], 16)
			for z in [-0.75, 0.0, 0.75]:
				_loft(top, Vector3(0, 0.3, 0), d, [[Vector3(0, 0, z - 0.06), 1.1], [Vector3(0, 0, z + 0.06), 1.1]], 16, "metal")
			_prism(top, Vector3(0, 0.85, -1.05), 0.55, a.darkened(0.15), [Vector2(-0.75, 0.2), Vector2(-0.3, 0.95), Vector2(0.15, 0.9), Vector2(0.35, 0.0), Vector2(-0.15, 0.0)])
			_box(top, Vector3(0, 0.45, -1.3), Vector3(0.9, 0.22, 0.12), g, Vector3.ZERO, "glow")
			for x in [-0.5, 0.5]:
				_cyl(top, Vector3(x, 1.55, 0.75), 0.17, 1.0, d, Vector3.ZERO, "metal")
				_cyl(top, Vector3(x, 2.05, 0.75), 0.22, 0.12, a, Vector3.ZERO, "metal")
			for x in [-1.45, 1.45]:
				_cyl(top, Vector3(x, 0.25, 0), 0.5, 0.5, v.darkened(0.1), Vector3(0, 0, 90))
				_cyl(top, Vector3(x * 1.19, 0.25, 0), 0.28, 0.05, Color("#d81818"), Vector3(0, 0, 90), "paint", 5)
				_gun(barrel, x, -0.3, 0.18, 2.4, d, d)
			biped.call(1.1, Vector3(0, -1.15, 0.55), 0.25, v, "pad")

# ---------------------------------------------------------------- hover craft

static func _hover(look: String, c: Dictionary, out: Dictionary) -> void:
	var v := Color(c.vehicle)
	var d := v.darkened(0.45)
	var a := Color(c.accent)
	var g := Color(c.glow)
	var hull: Array = out.hull
	var top: Array = out.top
	var barrel: Array = out.barrel
	out.turret_y = 1.35
	match look:
		"rok":
			# Thunderbolt: an open troop bed between two jet engines
			_prism(hull, Vector3.ZERO, 2.0, v, [Vector2(-2.7, 0.6), Vector2(-1.6, 1.25), Vector2(-1.2, 0.95), Vector2(2.1, 0.95), Vector2(2.3, 0.4), Vector2(-2.0, 0.4)])
			for x in [-0.95, 0.95]:
				_box(hull, Vector3(x, 1.25, 0.6), Vector3(0.14, 0.55, 2.8), v.darkened(0.1))
			for x in [-0.45, 0.45]:
				_box(hull, Vector3(x, 1.05, 0.9), Vector3(0.45, 0.14, 1.8), d, Vector3.ZERO, "wood")
			for x in [-1.55, 1.55]:
				_loft(hull, Vector3(x, 0.85, 0.3), v.lightened(0.1), [[Vector3(0, 0, -1.7), 0.32], [Vector3(0, 0, -1.4), 0.55], [Vector3(0, 0, 1.2), 0.5], [Vector3(0, 0, 1.7), 0.35]], 14)
				_cyl(hull, Vector3(x, 0.85, -1.42), 0.4, 0.1, Color("#101014"), Vector3(90, 0, 0), "metal", 14)
				_cyl(hull, Vector3(x, 0.85, 2.03), 0.3, 0.1, g, Vector3(90, 0, 0), "glow", 14)
				_box(hull, Vector3(x * 1.36, 0.85, -0.3), Vector3(0.05, 0.16, 1.6), Color("#f0d040"), Vector3(14, 0, 0))
				_box(hull, Vector3(x, 1.55, 1.3), Vector3(0.08, 0.8, 0.7), a, Vector3(-22, 0, 0))
			_box(hull, Vector3(0, 1.5, -1.35), Vector3(1.3, 0.45, 0.08), Color("#90b8d8"), Vector3(-30, 0, 0), "metal")
			_ball(top, Vector3(0, 0.1, 0), 0.4, 0.3, d, "metal")
			_gun(barrel, 0.0, 0.0, 0.11, 1.9, d, a)
		"pleiadian":
			# Harmonic transport: a teardrop with a crystal keel inside a ring
			_loft(hull, Vector3(0, 0.95, 0), v, [[Vector3(0, 0, -2.7), 0.1, 0.08], [Vector3(0, 0, -1.6), 0.95, 0.42], [Vector3(0, 0, 0.6), 1.25, 0.6], [Vector3(0, 0, 1.9), 0.7, 0.45], [Vector3(0, 0, 2.5), 0.15, 0.12]], 20)
			_loft(hull, Vector3(0, 0.4, 0), g.lightened(0.3), [[Vector3(0, 0, -1.9), 0.02], [Vector3(0, -0.1, 0), 0.28], [Vector3(0, 0, 1.9), 0.02]], 6, "glow")
			for i in 24:
				var ang := TAU * i / 24.0
				var next := TAU * (i + 1) / 24.0
				_rod(hull, Vector3(cos(ang) * 1.75, 0.85, sin(ang) * 2.0), Vector3(cos(next) * 1.75, 0.85, sin(next) * 2.0), 0.09, a)
			for x in [-1.75, 1.75]:
				_ball(hull, Vector3(x, 0.85, 0), 0.3, 0.3, g, "glow")
				_box(hull, Vector3(x * 0.75, 0.85, 0), Vector3(0.9, 0.1, 0.35), d)
			_ball(hull, Vector3(0, 1.45, -0.9), 0.55, 0.38, g.lightened(0.55), "metal")
			_ball(top, Vector3(0, 0.15, 0.3), 0.45, 0.35, v.lightened(0.1))
			for x in [-0.18, 0.18]:
				_gun(barrel, x, 0.0, 0.07, 1.9, a, g)
		"minhapi":
			# Lotus chariot: petals about a golden deck
			_loft(hull, Vector3(0, 0.75, 0), v, [[Vector3(0, -0.45, 0), 0.6, 1.1], [Vector3(0, -0.1, 0), 1.35, 2.1], [Vector3(0, 0.2, 0), 1.45, 2.25]], 20)
			_cyl(hull, Vector3(0, 0.95, 0), 1.3, 0.1, a, Vector3.ZERO, "metal", 20)
			for i in 14:
				var ang := TAU * (i + 0.5) / 14.0
				var at := Vector3(cos(ang) * 1.45, 0.95, sin(ang) * 2.2)
				_cone(hull, at, 0.36, 0.9, Color("#f4f0e4") if i % 2 == 0 else g, Vector3(sin(ang) * 42, 0, -cos(ang) * 42), "paint", 5)
			_prism(hull, Vector3.ZERO, 0.9, a, [Vector2(-3.0, 1.7), Vector2(-2.4, 0.8), Vector2(-1.8, 0.95), Vector2(-2.35, 1.95)], "metal")
			_ball(hull, Vector3(0, 2.0, -2.75), 0.24, 0.28, g, "glow")
			_cyl(hull, Vector3(0, 1.85, 2.0), 0.75, 0.1, a, Vector3(90, 0, 0), "metal", 18)
			_cyl(hull, Vector3(0, 1.85, 1.93), 0.35, 0.1, Color("#ff9030"), Vector3(90, 0, 0), "glow", 14)
			_cyl(top, Vector3(0, 0.0, 0), 0.4, 0.45, a, Vector3.ZERO, "metal", 12)
			_gun(barrel, 0.0, 0.05, 0.11, 2.0, a, g)
		"kharzathi":
			# Tidebreaker: a manta with swept wings and a stinger tail
			_loft(hull, Vector3(0, 0.85, 0), v, [[Vector3(0, -0.1, -2.6), 0.35, 0.12], [Vector3(0, 0, -1.2), 1.1, 0.45], [Vector3(0, 0.05, 0.8), 1.0, 0.55], [Vector3(0, 0, 2.3), 0.3, 0.2]], 10)
			for x in [-1.0, 1.0]:
				_loft(hull, Vector3(x * 1.5, 0.8, 0.3), v.darkened(0.12), [[Vector3(-x * 0.8, 0, -0.2), 0.16, 1.4], [Vector3(x * 0.3, 0, 0.3), 0.1, 0.85], [Vector3(x * 0.8, -0.15, 1.1), 0.03, 0.12]], 6)
				_cone(hull, Vector3(x * 0.55, 0.7, -2.8), 0.14, 1.3, a, Vector3(-90, x * 14, 0))
				_ball(hull, Vector3(x * 0.55, 1.2, -1.7), 0.14, 0.11, g, "glow")
				_box(hull, Vector3(x * 1.2, 0.5, 0.2), Vector3(0.4, 0.08, 1.8), g, Vector3.ZERO, "glow")
			_rod(hull, Vector3(0, 0.95, 2.1), Vector3(0, 1.5, 3.4), 0.12, d)
			_cone(hull, Vector3(0, 1.75, 3.75), 0.2, 0.8, a, Vector3(55, 0, 0))
			for i in 3:
				_cone(hull, Vector3(0, 1.5, -0.3 + i * 0.65), 0.14, 0.7, a, Vector3(28, 0, 0))
			_ball(top, Vector3(0, 0.1, 0), 0.45, 0.3, d, "metal")
			for x in [-0.2, 0.2]:
				_gun(barrel, x, 0.0, 0.09, 1.8, d, a)
		_:
			# Taedong: a river-boat hull on a skirt, pushed by two ducted fans
			_loft(hull, Vector3(0, 0.45, 0), Color("#2c2a24"), [[Vector3(0, -0.3, 0), 1.4, 2.2], [Vector3(0, 0.05, 0), 1.65, 2.5], [Vector3(0, 0.25, 0), 1.45, 2.3]], 20, "cloth")
			_prism(hull, Vector3.ZERO, 2.5, v, [Vector2(-2.6, 1.15), Vector2(-1.7, 1.35), Vector2(1.9, 1.35), Vector2(1.9, 0.6), Vector2(-2.0, 0.6)])
			_box(hull, Vector3(0, 1.55, -0.9), Vector3(1.4, 0.45, 0.9), v.lightened(0.06))
			_box(hull, Vector3(0, 1.62, -1.37), Vector3(1.0, 0.18, 0.06), Color("#90b8d8"), Vector3.ZERO, "metal")
			for x in [-0.8, 0.8]:
				for i in 12:
					var ang := TAU * i / 12.0
					var next := TAU * (i + 1) / 12.0
					_rod(hull, Vector3(x + cos(ang) * 0.68, 1.85 + sin(ang) * 0.68, 2.1), Vector3(x + cos(next) * 0.68, 1.85 + sin(next) * 0.68, 2.1), 0.1, d)
				for blade in 4:
					_box(hull, Vector3(x, 1.85, 2.12), Vector3(1.2, 0.14, 0.04), a.darkened(0.2), Vector3(0, 0, blade * 45), "metal")
				_cyl(hull, Vector3(x * 1.58, 1.0, 0), 0.26, 0.05, Color("#d81818"), Vector3(0, 0, 90), "paint", 5)
			_ball(top, Vector3(0, 0.15, 0.2), 0.55, 0.38, v.darkened(0.08))
			_gun(barrel, 0.0, 0.1, 0.12, 2.2, d, d)

# ------------------------------------------------------------------- saucers

## The spinning disc goes in `rotor` (0.9 above the origin); the rest holds still.
static func _saucer(look: String, c: Dictionary, out: Dictionary) -> void:
	var v := Color(c.vehicle)
	var d := v.darkened(0.45)
	var a := Color(c.accent)
	var g := Color(c.glow)
	var rotor: Array = out.rotor
	var hull: Array = out.hull
	var barrel: Array = out.barrel
	out.turret_y = 0.3
	var disc := func(color: Color, rings: Array, sides: int) -> void:
		var list: Array = []
		for r in rings:
			list.append([Vector3(0, r[0], 0), r[1]])
		_loft(rotor, Vector3.ZERO, color, list, sides)
	var lights := func(count: int, radius: float, y: float, size: float) -> void:
		for i in count:
			var ang := TAU * i / count
			_ball(rotor, Vector3(cos(ang) * radius, y, sin(ang) * radius), size, size, g, "glow")
	var dome := func(y: float, r: float, ry: float, color: Color) -> void:
		_ball(rotor, Vector3(0, y, 0), r, ry, color, "metal")
	_gun(barrel, 0.0, -0.1, 0.12, 3.2, d, a)
	match look:
		"rok":
			# Earth-built hull, Martian core, two jet nacelles
			disc.call(v, [[-0.4, 1.4], [-0.12, 3.0], [0.1, 3.0], [0.42, 1.9], [0.55, 1.2]], 12)
			dome.call(0.55, 0.9, 0.55, Color("#90b8d8"))
			lights.call(6, 2.6, 0.0, 0.18)
			for x in [-2.7, 2.7]:
				_loft(hull, Vector3(x, 0.9, 0.3), v.lightened(0.1), [[Vector3(0, 0, -1.5), 0.3], [Vector3(0, 0, -1.2), 0.5], [Vector3(0, 0, 1.2), 0.45], [Vector3(0, 0, 1.6), 0.3]], 12)
				_cyl(hull, Vector3(x, 0.9, 1.93), 0.26, 0.1, g, Vector3(90, 0, 0), "glow", 12)
				_box(hull, Vector3(x, 1.55, 1.1), Vector3(0.08, 0.75, 0.7), a, Vector3(-25, 0, 0))
			_cone(hull, Vector3(0, 0.0, 0), 0.7, 0.9, g, Vector3(180, 0, 0), "glow", 8)
		"pleiadian":
			# Celestial scout: a thin white disc within a floating halo
			disc.call(v, [[-0.22, 0.7], [-0.05, 2.3], [0.03, 2.3], [0.22, 1.1], [0.32, 0.8]], 32)
			dome.call(0.45, 0.8, 0.75, g.lightened(0.5))
			for i in 32:
				var ang := TAU * i / 32.0
				var next := TAU * (i + 1) / 32.0
				_rod(rotor, Vector3(cos(ang) * 3.15, 0, sin(ang) * 3.15), Vector3(cos(next) * 3.15, 0, sin(next) * 3.15), 0.13, a)
			for i in 7:
				var ang := TAU * i / 7.0
				_rod(rotor, Vector3(cos(ang) * 2.2, 0, sin(ang) * 2.2), Vector3(cos(ang) * 3.1, 0, sin(ang) * 3.1), 0.05, g.lightened(0.4))
				_ball(rotor, Vector3(cos(ang) * 3.15, 0, sin(ang) * 3.15), 0.24, 0.24, g, "glow")
			_cone(hull, Vector3(0, 0.25, 0), 0.4, 0.9, g.lightened(0.4), Vector3(180, 0, 0), "glow", 6)
		"minhapi":
			# Emerald Disc: a gold solar rim and seven jewels
			disc.call(v, [[-0.45, 1.3], [-0.15, 2.9], [0.05, 3.05], [0.3, 2.4], [0.55, 1.4]], 28)
			disc.call(a, [[-0.08, 3.15], [0.1, 3.15]], 28)
			dome.call(0.6, 1.05, 0.6, a)
			dome.call(1.2, 0.35, 0.35, g)
			for i in 7:
				var ang := TAU * i / 7.0
				_ball(rotor, Vector3(cos(ang) * 2.2, 0.42, sin(ang) * 2.2), 0.3, 0.22, g, "glow")
				_box(rotor, Vector3(cos(ang) * 1.55, 0.6, sin(ang) * 1.55), Vector3(1.1, 0.07, 0.14), a, Vector3(0, -rad_to_deg(ang), -14), "metal")
				_cone(rotor, Vector3(cos(ang) * 3.45, 0, sin(ang) * 3.45), 0.2, 0.7, a, Vector3(0, -rad_to_deg(ang), -90))
		"kharzathi":
			# Abyssal: a black spiked lens with forward claws
			disc.call(v, [[-0.7, 0.3], [-0.2, 2.4], [0.0, 2.85], [0.2, 2.2], [0.75, 0.8], [1.0, 0.1]], 10)
			for i in 10:
				var ang := TAU * i / 10.0
				_cone(rotor, Vector3(cos(ang) * 3.2, 0, sin(ang) * 3.2), 0.22, 1.1 if i % 2 == 0 else 0.7, a, Vector3(0, -rad_to_deg(ang), -90), "metal", 4)
			lights.call(5, 1.8, 0.4, 0.2)
			_box(rotor, Vector3(0, 1.35, 0), Vector3(0.65, 0.65, 0.65), Color("#08060c"), Vector3(45, 45, 0), "metal")
			for x in [-1.0, 1.0]:
				_rod(hull, Vector3(x * 1.4, 0.55, -1.6), Vector3(x * 1.7, 0.45, -3.3), 0.16, d)
				_cone(hull, Vector3(x * 1.45, 0.4, -3.75), 0.18, 1.0, a, Vector3(-95, x * 22, 0))
		_:
			# Liberation: the classic riveted disc of the posters, with tail fins
			disc.call(d, [[-0.55, 1.0], [-0.3, 2.2], [-0.05, 2.4]], 36)
			disc.call(v, [[-0.08, 3.25], [0.08, 3.25], [0.32, 2.2], [0.5, 1.35]], 36)
			disc.call(v.lightened(0.14), [[0.45, 1.35], [0.8, 1.2]], 24)
			dome.call(0.8, 1.15, 0.7, g.lightened(0.55))
			lights.call(12, 2.85, 0.1, 0.15)
			for i in 3:
				var ang := TAU * i / 3.0
				_ball(hull, Vector3(cos(ang + PI / 2) * 1.6, 0.25, sin(ang + PI / 2) * 1.6), 0.42, 0.34, d, "metal")
			for x in [-1.3, 1.3]:
				_prism(hull, Vector3(x, 1.0, 1.7), 0.1, Color("#c01818"), [Vector2(0.0, 0.3), Vector2(1.0, 1.25), Vector2(1.45, 1.25), Vector2(1.2, 0.2)])

# --------------------------------------------------------------------- tanks

## Running gear shared by the tracked designs.
static func _tracks(hull: Array, v: Color, half_width: float, skirt: bool) -> void:
	var d := v.darkened(0.45)
	var track := Color("#262422")
	for x in [-half_width, half_width]:
		for i in 17:
			var tz := -2.7 + i * 0.3375
			hull.append(["box", Vector3(x, 0.1, tz), Vector3(0.82, 0.12, 0.3), track, Vector3.ZERO, "metal"])
			hull.append(["box", Vector3(x, 1.0, tz), Vector3(0.82, 0.1, 0.3), track, Vector3.ZERO, "metal"])
		for end in [-1.0, 1.0]:
			for k in 5:
				var ang := deg_to_rad(-72.0 + k * 36.0)
				hull.append(["box", Vector3(x, 0.55 + sin(ang) * 0.45, end * (2.72 + cos(ang) * 0.42)), Vector3(0.82, 0.3, 0.12), track, Vector3(-end * rad_to_deg(ang), 0, 0), "metal"])
			hull.append(["cyl", Vector3(x, 0.55, end * 2.72), Vector3(0.4, 0.7, 10), d.lightened(0.05), Vector3(0, 0, 90), "metal"])
		for i in 5:
			# rubber tyre, dished hub and cap
			hull.append(["cyl", Vector3(x, 0.45, -2.0 + i), Vector3(0.43, 0.6, 12), Color("#1a1816"), Vector3(0, 0, 90), "leather"])
			hull.append(["cyl", Vector3(x, 0.45, -2.0 + i), Vector3(0.3, 0.74, 10), v.darkened(0.12), Vector3(0, 0, 90), "paint"])
			hull.append(["cyl", Vector3(x * 1.22, 0.45, -2.0 + i), Vector3(0.11, 0.1, 8), d, Vector3(0, 0, 90), "metal"])
		if skirt:
			for i in 4:
				hull.append(["box", Vector3(x * 1.25, 0.82, -2.1 + i * 1.4), Vector3(0.08, 0.6, 1.3), v.darkened(0.08)])

static func _prism(list: Array, at: Vector3, width: float, color: Color, profile: Array, surface := "paint") -> void:
	list.append(["prism", at, Vector3(width, 0, 0), color, Vector3.ZERO, surface, profile])

## Fills the tank's hull, turret and gun for one faction; returns the turret height.
static func _build_tank(look: String, c: Dictionary, hull: Array, top: Array, barrel: Array) -> float:
	var v := Color(c.vehicle)
	var d := v.darkened(0.45)
	var a := Color(c.accent)
	var g := Color(c.glow)
	var lamp := Color("#fff0c0")
	barrel.clear()
	var gun := func(r: float, length: float, color: Color, x := 0.0) -> void:
		barrel.append(["cyl", Vector3(x, 0, -length * 0.5), Vector3(r, length, 8), color, Vector3(90, 0, 0), "metal"])
	match look:
		"pleiadian":
			# no tracks: a crystalline hull riding on four light pods
			_prism(hull, Vector3.ZERO, 2.6, v, [Vector2(-3.3, 0.85), Vector2(-1.8, 1.45), Vector2(2.2, 1.45), Vector2(2.9, 0.95), Vector2(1.8, 0.5), Vector2(-2.0, 0.5)])
			for x in [-1.7, 1.7]:
				for z in [-1.9, 1.9]:
					hull.append(["ball", Vector3(x, 0.75, z), Vector3(0.62, 0.42, 0), v.lightened(0.1)])
					hull.append(["cyl", Vector3(x, 0.32, z), Vector3(0.42, 0.14, 12), g, Vector3.ZERO, "glow"])
					hull.append(["box", Vector3(x * 0.75, 0.85, z), Vector3(0.9, 0.18, 0.4), d])
				hull.append(["box", Vector3(x * 0.78, 1.25, 0), Vector3(0.1, 0.1, 3.6), a])
				hull.append(["cone", Vector3(x * 0.6, 2.0, 2.0), Vector3(0.18, 1.2, 5), g.lightened(0.45), Vector3(-20, 0, 0)])
			top.append(["ball", Vector3(0, 0.25, 0.1), Vector3(1.15, 0.55, 0), v.lightened(0.08)])
			top.append(["ball", Vector3(0, 0.7, 0.35), Vector3(0.5, 0.42, 0), g.lightened(0.3), Vector3.ZERO, "glow"])
			for x in [-0.22, 0.22]:
				gun.call(0.09, 3.2, a, x)
			barrel.append(["ball", Vector3(0, 0, -3.2), Vector3(0.16, 0.16, 0), g, Vector3.ZERO, "glow"])
			return 1.6
		"kharzathi":
			# low, sloped and spined, with a Black Cube riding astern
			_tracks(hull, v, 1.75, true)
			_prism(hull, Vector3.ZERO, 2.9, v, [Vector2(-3.5, 0.8), Vector2(-1.2, 1.55), Vector2(2.6, 1.55), Vector2(3.0, 0.8), Vector2(2.0, 0.5), Vector2(-2.4, 0.5)])
			_prism(top, Vector3.ZERO, 1.9, v.lightened(0.07), [Vector2(-1.7, 0.1), Vector2(-0.3, 0.8), Vector2(1.3, 0.65), Vector2(1.5, 0.05)])
			for i in 4:
				for x in [-1.3, 1.3]:
					hull.append(["cone", Vector3(x, 1.85, -0.6 + i * 0.9), Vector3(0.16, 0.85, 4), a, Vector3(25, 0, -x * 22), "metal"])
			hull.append(["box", Vector3(0, 2.15, 2.35), Vector3(0.75, 0.75, 0.75), Color("#08060c"), Vector3(45, 45, 0), "metal"])
			hull.append(["box", Vector3(0, 1.62, 2.35), Vector3(1.2, 0.06, 1.2), g, Vector3.ZERO, "glow"])
			top.append(["box", Vector3(0, 0.55, -0.9), Vector3(0.7, 0.12, 0.1), g, Vector3(-28, 0, 0), "glow"])
			for x in [-0.28, 0.28]:
				gun.call(0.13, 2.6, d, x)
				barrel.append(["cone", Vector3(x, 0, -2.85), Vector3(0.18, 0.5, 6), a, Vector3(-90, 0, 0), "metal"])
			return 1.65
		"minhapi":
			# the Emerald Sphinx: paws forward, a headdressed turret
			var gold := a
			_tracks(hull, v, 1.75, true)
			_prism(hull, Vector3.ZERO, 2.7, v, [Vector2(-2.7, 0.6), Vector2(-2.2, 1.35), Vector2(2.5, 1.5), Vector2(3.0, 0.9), Vector2(2.4, 0.5)])
			for x in [-0.8, 0.8]:
				hull.append(["box", Vector3(x, 0.95, -3.1), Vector3(0.6, 0.42, 1.5), v.lightened(0.1)])
				for k in 3:
					hull.append(["ball", Vector3(x - 0.18 + k * 0.18, 0.92, -3.85), Vector3(0.11, 0.13, 0), gold])
			for i in 5:
				hull.append(["box", Vector3(0, 1.5, -1.4 + i * 0.85), Vector3(2.8, 0.07, 0.16), gold, Vector3.ZERO, "metal"])
			top.append(["cyl", Vector3(0, 0.3, 0.2), Vector3(1.15, 0.65, 10), v.lightened(0.06)])
			top.append(["ball", Vector3(0, 1.05, -0.45), Vector3(0.48, 0.55, 0), gold, Vector3.ZERO, "metal"])
			_prism(top, Vector3.ZERO, 1.9, v.darkened(0.2), [Vector2(-0.45, 0.5), Vector2(-0.3, 1.65), Vector2(0.15, 1.6), Vector2(0.4, 0.4)])
			for x in [-0.18, 0.18]:
				top.append(["ball", Vector3(x, 1.12, -0.9), Vector3(0.08, 0.06, 0), g, Vector3.ZERO, "glow"])
			top.append(["cyl", Vector3(0, 1.2, 0.75), Vector3(0.7, 0.08, 14), gold, Vector3(90, 0, 0), "metal"])
			gun.call(0.17, 3.1, gold)
			barrel.append(["ball", Vector3(0, 0, -3.15), Vector3(0.24, 0.24, 0), g, Vector3.ZERO, "glow"])
			return 1.55
		"rok":
			# boxy, long-turreted and skirted
			_tracks(hull, v, 1.75, true)
			_prism(hull, Vector3.ZERO, 3.0, v, [Vector2(-3.2, 0.95), Vector2(-2.3, 1.5), Vector2(2.8, 1.5), Vector2(2.8, 0.6), Vector2(-2.6, 0.55)])
			_prism(top, Vector3.ZERO, 2.0, v.lightened(0.08), [Vector2(-1.35, 0.05), Vector2(-0.9, 0.85), Vector2(2.0, 0.85), Vector2(2.1, 0.2), Vector2(1.0, 0.0)])
			top.append(["box", Vector3(0, 0.45, -1.4), Vector3(0.9, 0.55, 0.4), v.darkened(0.12)])
			top.append(["cyl", Vector3(-0.5, 0.95, 0.5), Vector3(0.4, 0.2, 12), v.darkened(0.15)])
			top.append(["box", Vector3(0.6, 0.98, 0.0), Vector3(0.3, 0.22, 0.5), d, Vector3.ZERO, "metal"])
			top.append(["box", Vector3(0, 0.5, 2.3), Vector3(1.7, 0.4, 0.5), v.darkened(0.2)])
			top.append(["box", Vector3(-0.85, 1.7, 1.8), Vector3(0.04, 1.7, 0.04), d, Vector3.ZERO, "metal"])
			for x in [-1.0, 1.0]:
				hull.append(["box", Vector3(x * 1.15, 1.65, 2.2), Vector3(0.5, 0.3, 0.9), v.darkened(0.2)])
				hull.append(["cyl", Vector3(x * 0.8, 1.2, 3.0), Vector3(0.14, 0.6, 8), d, Vector3(90, 0, 0), "metal"])
			gun.call(0.15, 3.6, d)
			barrel.append(["box", Vector3(0, 0, -3.6), Vector3(0.45, 0.34, 0.4), d, Vector3.ZERO, "metal"])
		_:
			# Chollima: sloped glacis, round cast turret, atomic drum astern
			_tracks(hull, v, 1.75, false)
			_prism(hull, Vector3.ZERO, 2.9, v, [Vector2(-3.3, 0.75), Vector2(-1.9, 1.5), Vector2(2.4, 1.5), Vector2(3.0, 0.9), Vector2(2.4, 0.5), Vector2(-2.5, 0.5)])
			top.append(["ball", Vector3(0, 0.15, 0.1), Vector3(1.4, 0.8, 0), v.lightened(0.08)])
			top.append(["cyl", Vector3(0, 0.1, 0.1), Vector3(1.4, 0.25, 14), v.darkened(0.1)])
			top.append(["cyl", Vector3(-0.45, 0.95, 0.35), Vector3(0.38, 0.2, 12), v.darkened(0.12)])
			top.append(["box", Vector3(0, 0.32, -1.25), Vector3(0.75, 0.55, 0.45), v.darkened(0.1)])
			hull.append(["cyl", Vector3(0, 1.85, 2.3), Vector3(0.5, 2.0, 12), d, Vector3(0, 0, 90), "metal"])
			for x in [-0.6, 0.0, 0.6]:
				hull.append(["cyl", Vector3(x, 1.85, 2.3), Vector3(0.53, 0.14, 12), g, Vector3(0, 0, 90), "glow"])
			top.append(["box", Vector3(0.7, 1.4, 0.9), Vector3(0.04, 1.4, 0.04), d, Vector3.ZERO, "metal"])
			top.append(["box", Vector3(1.0, 1.95, 0.9), Vector3(0.6, 0.36, 0.03), Color("#d01818")])
			gun.call(0.18, 3.2, d)
			barrel.append(["cyl", Vector3(0, 0, -3.1), Vector3(0.27, 0.4, 8), d, Vector3(90, 0, 0), "metal"])
	for x in [-1.25, 1.25]:
		hull.append(["ball", Vector3(x, 1.3, -2.75), Vector3(0.14, 0.14, 0), lamp, Vector3.ZERO, "glow"])
		for bar in [-0.18, 0.18]:
			_rod(hull, Vector3(x + bar, 1.2, -2.72), Vector3(x + bar, 1.5, -2.95), 0.025, d)
		_rod(hull, Vector3(x - 0.18, 1.5, -2.95), Vector3(x + 0.18, 1.5, -2.95), 0.025, d)
	return 1.6
