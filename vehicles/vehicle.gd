class_name Vehicle
extends CharacterBody3D
## Tanks, walkers, hover transports, saucers and turrets. Seat 0 drives and fires
## the main gun; seat 1 operates the secondary gun; further seats ride.

var game: Game
var kind := "tank"
var def: Dictionary
var team := 0
var faction_id := "kpa"
var title := ""
var health := 100.0
var alive := true
var occupants: Array = []
var spawn_index := -1
var home := Vector3.ZERO
var idle_time := 0.0
var _cd := [0.0, 0.0]
var _heading := 0.0
var _turret: Node3D
var _barrel: Node3D
var _rotor: Node3D
var _legs: Array[Node3D] = []
var _walk := 0.0
var _altitude := 0.0
var _shadow: MeshInstance3D

func setup(k: String, fid: String, t: int) -> void:
	kind = k
	faction_id = fid
	team = t
	def = DB.vehicles[k]
	title = DB.factions[fid].vehicles.get(k, "Covenant Relay")
	health = def.health
	occupants.resize(int(def.seats))
	collision_layer = 4
	collision_mask = 1 | 4
	var s := Vector3(def.size[0], def.size[1], def.size[2])
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = s * Vector3(1.0, 0.85, 1.0)
	shape.shape = box
	shape.position.y = s.y * 0.5 + 0.1
	add_child(shape)
	_build(s)
	if DB.ps2() and kind != "relay":
		_shadow = Effects.blob(maxf(s.x, s.z) * 1.5)
		_shadow.visibility_range_end = 150.0
		add_child(_shadow)

func _build(s: Vector3) -> void:
	var c: Dictionary = DB.factions[faction_id].colors
	var v := Color(c.vehicle)
	var d := v.darkened(0.45)
	var a := Color(c.accent)
	var g := Color(c.glow)
	var hull: Array = []
	var top: Array = []
	var barrel: Array = [["cyl", Vector3(0, 0, -1.5), Vector3(0.16, 3.0, 8), d, Vector3(90, 0, 0)]]
	var turret_y := 1.6
	match kind:
		"tank":
			turret_y = _build_tank(str(DB.factions[faction_id].get("look", "")), c, hull, top, barrel)
		"walker":
			turret_y = 2.9
			top = [["ball", Vector3(0, 0.3, 0), Vector3(1.35, 0.85, 0), v], ["cyl", Vector3(0, -0.35, 0), Vector3(0.9, 0.5, 10), d, Vector3.ZERO, "metal"],
				["ball", Vector3(0, 0.95, 0.15), Vector3(0.65, 0.38, 0), v.darkened(0.12)], ["cyl", Vector3(0, 1.28, 0.15), Vector3(0.32, 0.12, 10), d],
				["box", Vector3(0, 0.45, -1.22), Vector3(0.95, 0.24, 0.3), g, Vector3.ZERO, "glow"], ["box", Vector3(0, 0.65, -1.22), Vector3(1.15, 0.14, 0.45), v.darkened(0.2)],
				["box", Vector3(0, 0.35, 1.3), Vector3(1.3, 0.8, 0.55), v.darkened(0.2)],
				["cyl", Vector3(-0.35, 0.8, 1.45), Vector3(0.14, 0.7, 8), d, Vector3.ZERO, "metal"], ["cyl", Vector3(0.35, 0.8, 1.45), Vector3(0.14, 0.7, 8), d, Vector3.ZERO, "metal"]]
			for px in [-1.45, 1.45]:
				top.append(["cyl", Vector3(px, 0.3, 0), Vector3(0.45, 0.45, 12), v.darkened(0.08), Vector3(0, 0, 90)])
				top.append(["box", Vector3(px, 0.3, -0.35), Vector3(0.45, 0.5, 1.0), a.darkened(0.45)])
			barrel = [["cyl", Vector3(-1.45, 0, -1.0), Vector3(0.18, 2.4, 8), d, Vector3(90, 0, 0)], ["cyl", Vector3(1.45, 0, -1.0), Vector3(0.18, 2.4, 8), d, Vector3(90, 0, 0)]]
			for x in [-1.1, 1.1]:
				var leg := Node3D.new()
				leg.position = Vector3(x, 2.5, 0)
				add_child(leg)
				var limb := Geo.new()
				var knee := Vector3(0, -1.15, 0.55)
				var ankle := Vector3(0, -2.3, 0)
				limb.ellipsoid("metal", Vector3.ZERO, Vector3.ONE * 0.36, d)
				limb.tube("paint", [[Vector3.ZERO, 0.22, 0.24, v], [knee * 0.4, 0.34, 0.36, v], [knee, 0.18, 0.2, v]], 12)
				limb.ellipsoid("metal", knee, Vector3.ONE * 0.26, d)
				limb.tube("paint", [[knee, 0.16, 0.18, v], [knee.lerp(ankle, 0.35), 0.27, 0.29, v], [ankle, 0.13, 0.15, v]], 12)
				limb.tube("metal", [[knee * 0.5 + Vector3(0, 0, 0.3), 0.06, 0.06, d], [knee.lerp(ankle, 0.5) + Vector3(0, 0, 0.25), 0.06, 0.06, d]], 8)
				limb.ellipsoid("metal", ankle, Vector3.ONE * 0.2, d)
				limb.box("metal", Vector3(0, -2.45, -0.1), Vector3(0.85, 0.2, 1.3), d, Basis.IDENTITY, 0.09)
				for toe in [-0.27, 0.0, 0.27]:
					limb.box("metal", Vector3(toe, -2.48, -0.82), Vector3(0.2, 0.13, 0.35), d.darkened(0.2), Basis.IDENTITY, 0.05)
				Meshes.instance(limb.commit(), leg)
				_legs.append(leg)
		"hover":
			turret_y = 1.35
			hull = [["box", Vector3(0, 0.75, 0.2), Vector3(2.6, 0.7, 4.0), v], ["box", Vector3(0, 0.7, -2.3), Vector3(1.8, 0.45, 1.2), v.lightened(0.1)],
				["cyl", Vector3(-1.4, 0.55, 0.6), Vector3(0.5, 2.8, 8), d, Vector3(90, 0, 0)], ["cyl", Vector3(1.4, 0.55, 0.6), Vector3(0.5, 2.8, 8), d, Vector3(90, 0, 0)],
				["box", Vector3(-1.4, 0.55, 2.05), Vector3(0.6, 0.6, 0.1), g], ["box", Vector3(1.4, 0.55, 2.05), Vector3(0.6, 0.6, 0.1), g],
				["box", Vector3(0, 1.5, 1.9), Vector3(0.12, 1.0, 0.9), a]]
			top = [["ball", Vector3(0, 0.15, 0), Vector3(0.6, 0.4, 0), d]]
			barrel = [["cyl", Vector3(0, 0, -1.0), Vector3(0.11, 2.0, 6), d, Vector3(90, 0, 0)]]
		"saucer":
			turret_y = 0.3
			_rotor = Node3D.new()
			_rotor.position.y = 0.9
			add_child(_rotor)
			var disc: Array = [["cyl", Vector3.ZERO, Vector3(3.2, 0.28, 16), v], ["cyl", Vector3(0, 0.25, 0), Vector3(2.2, 0.28, 16), v.lightened(0.15)],
				["cyl", Vector3(0, -0.25, 0), Vector3(2.0, 0.28, 16), d], ["ball", Vector3(0, 0.45, 0), Vector3(1.05, 0.75, 0), g.lightened(0.5)]]
			for i in 7:
				var ang := TAU * i / 7.0
				disc.append(["ball", Vector3(cos(ang) * 2.75, -0.05, sin(ang) * 2.75), Vector3(0.22, 0.22, 0), g])
			var rim := Geo.new()
			rim.tube("paint", [[Vector3(0, -0.42, 0), 1.2, 1.2, d], [Vector3(0, -0.22, 0), 2.4, 2.4, d], [Vector3(0, -0.04, 0), 3.25, 3.25, v.darkened(0.1)],
				[Vector3(0, 0.06, 0), 3.25, 3.25, v], [Vector3(0, 0.28, 0), 2.3, 2.3, v.lightened(0.1)], [Vector3(0, 0.45, 0), 1.25, 1.25, v]], 36)
			rim.ellipsoid("metal", Vector3(0, 0.45, 0), Vector3(1.05, 0.75, 1.05), g.lightened(0.5), [0, 0, 0.0], 12, 24)
			rim.tube("metal", [[Vector3(0, 0.44, 0), 1.14, 1.14, d], [Vector3(0, 0.56, 0), 1.08, 1.08, d]], 36)
			Meshes.instance(rim.commit(), _rotor)
			Meshes.instance(Meshes.build(disc.slice(4), "glow"), _rotor)
			barrel = [["cyl", Vector3(0, -0.1, -2.4), Vector3(0.14, 1.8, 6), d, Vector3(90, 0, 0)]]
		"relay":
			turret_y = 2.6
			hull = [["cyl", Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 8), d, Vector3.ZERO, "metal"], ["box", Vector3(0, 1.7, 0), Vector3(0.6, 2.4, 0.6), Color("#14101c")],
				["ball", Vector3(0, 3.35, 0), Vector3(0.42, 0.42, 0), g, Vector3.ZERO, "glow"]]
			for i in 3:
				hull.append(["box", Vector3(0, 1.0 + i * 0.7, 0), Vector3(0.68, 0.08, 0.68), g, Vector3.ZERO, "glow"])
			barrel = []
		"turret":
			turret_y = 1.2
			hull = [["cyl", Vector3(0, 0.35, 0), Vector3(1.0, 0.7, 8), d], ["cyl", Vector3(0, 0.9, 0), Vector3(0.45, 0.5, 8), v]]
			top = [["box", Vector3(0, 0.25, 0.2), Vector3(1.3, 0.7, 1.0), v], ["box", Vector3(0, 0.55, -0.32), Vector3(0.5, 0.15, 0.1), g]]
	if kind != "tank":
		_livery(str(DB.factions[faction_id].get("look", "")), hull, top, c)
	if hull:
		Meshes.instance(Meshes.build(hull, "paint"), self)
	_turret = Node3D.new()
	_turret.position.y = turret_y
	add_child(_turret)
	if top:
		Meshes.instance(Meshes.build(top, "paint"), _turret)
	_barrel = Node3D.new()
	_barrel.position.y = 0.3
	_turret.add_child(_barrel)
	if barrel:
		Meshes.instance(Meshes.build(barrel, "metal"), _barrel)

## Running gear shared by the tracked designs.
func _tracks(hull: Array, v: Color, half_width: float, skirt: bool) -> void:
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
			hull.append(["cyl", Vector3(x, 0.45, -2.0 + i), Vector3(0.36, 0.72, 10), d, Vector3(0, 0, 90), "metal"])
			hull.append(["cyl", Vector3(x * 1.215, 0.45, -2.0 + i), Vector3(0.12, 0.08, 8), v.darkened(0.2), Vector3(0, 0, 90), "metal"])
		if skirt:
			for i in 4:
				hull.append(["box", Vector3(x * 1.25, 0.82, -2.1 + i * 1.4), Vector3(0.08, 0.6, 1.3), v.darkened(0.08)])

func _prism(list: Array, at: Vector3, width: float, color: Color, profile: Array, surface := "paint") -> void:
	list.append(["prism", at, Vector3(width, 0, 0), color, Vector3.ZERO, surface, profile])

## Fills the tank's hull, turret and gun for one faction; returns the turret height.
func _build_tank(look: String, c: Dictionary, hull: Array, top: Array, barrel: Array) -> float:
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
			top.append(["cyl", Vector3(1.02, 0.45, 0.6), Vector3(0.34, 0.05, 5), Color("#e8e4d8"), Vector3(0, 0, 90)])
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
			for x in [-1.0, 1.0]:
				top.append(["cyl", Vector3(x * 1.36, 0.35, 0.2), Vector3(0.36, 0.05, 5), Color("#d81818"), Vector3(0, 0, 90)])
			hull.append(["cyl", Vector3(0, 1.85, 2.3), Vector3(0.5, 2.0, 12), d, Vector3(0, 0, 90), "metal"])
			for x in [-0.6, 0.0, 0.6]:
				hull.append(["cyl", Vector3(x, 1.85, 2.3), Vector3(0.53, 0.14, 12), g, Vector3(0, 0, 90), "glow"])
			top.append(["box", Vector3(0.7, 1.4, 0.9), Vector3(0.04, 1.4, 0.04), d, Vector3.ZERO, "metal"])
			top.append(["box", Vector3(1.0, 1.95, 0.9), Vector3(0.6, 0.36, 0.03), Color("#d01818")])
			gun.call(0.18, 3.2, d)
			barrel.append(["cyl", Vector3(0, 0, -3.1), Vector3(0.27, 0.4, 8), d, Vector3(90, 0, 0), "metal"])
	for x in [-1.25, 1.25]:
		hull.append(["ball", Vector3(x, 1.3, -2.75), Vector3(0.14, 0.14, 0), lamp, Vector3.ZERO, "glow"])
	return 1.6

## Per-faction ornament, so hulls sharing a chassis still read apart.
func _livery(look: String, hull: Array, top: Array, c: Dictionary) -> void:
	if kind in ["turret", "relay"]:
		return
	var a := Color(c.accent)
	var g := Color(c.glow)
	var w := float(def.size[0]) * 0.5
	var l := float(def.size[2]) * 0.5
	var y := 0.9 if kind != "walker" else 0.7
	var deck: Array = top if kind in ["walker", "saucer"] else hull
	var h := {"tank": 1.5, "walker": 1.45, "hover": 1.15, "saucer": 0.75}[kind] as float
	match look:
		"kpa":
			for px in [-1.0, 1.0]:
				deck.append(["cyl", Vector3(px * w * 0.72, y, l * 0.2), Vector3(0.34, 0.06, 5), Color("#d01818"), Vector3(0, 0, 90)])
			deck.append(["box", Vector3(-w * 0.5, h + 0.7, l * 0.6), Vector3(0.05, 1.5, 0.05), Color("#303030")])
			deck.append(["box", Vector3(-w * 0.5 + 0.32, h + 1.25, l * 0.6), Vector3(0.6, 0.38, 0.03), Color("#d01818")])
		"rok":
			for px in [-1.0, 1.0]:
				deck.append(["box", Vector3(px * w * 0.6, h + 0.25, l * 0.6), Vector3(0.08, 0.7, 0.9), Color("#3858b0"), Vector3(-25, 0, px * -12)])
			deck.append(["cyl", Vector3(0, h + 0.55, l * 0.45), Vector3(0.45, 0.07, 10), a, Vector3(60, 0, 0)])
		"pleiadian":
			for i in 3:
				deck.append(["cone", Vector3((i - 1) * w * 0.45, h + 0.45, l * 0.55), Vector3(0.18, 1.1 - absf(i - 1) * 0.3, 5), g.lightened(0.4)])
			for px in [-1.0, 1.0]:
				deck.append(["box", Vector3(px * w * 0.95, y + 0.25, 0), Vector3(0.08, 0.14, l * 1.3), a])
		"minhapi":
			# sphinx head at the prow and a solar disc astern
			var z := -l * 0.75
			deck.append(["ball", Vector3(0, h + 0.25, z), Vector3(0.34, 0.38, 0), a])
			deck.append(["box", Vector3(0, h + 0.1, z + 0.14), Vector3(0.95, 0.55, 0.22), Color("#108860")])
			deck.append(["cyl", Vector3(0, h + 0.8, l * 0.7), Vector3(0.6, 0.08, 14), a, Vector3(90, 0, 0)])
		"kharzathi":
			for i in 4:
				for px in [-1.0, 1.0]:
					deck.append(["cone", Vector3(px * w * 0.8, h - 0.1, -l * 0.6 + i * l * 0.4), Vector3(0.16, 0.8, 4), a, Vector3(0, 0, px * -35)])
			deck.append(["box", Vector3(0, h + 0.55, l * 0.5), Vector3(0.6, 0.6, 0.6), Color("#08060c"), Vector3(45, 45, 0)])

func set_heading(h: float) -> void:
	_heading = h
	rotation.y = h

func driver() -> Soldier:
	return occupants[0] if occupants.size() else null

func is_empty() -> bool:
	for o in occupants:
		if o != null:
			return false
	return true

func enter(u: Soldier) -> bool:
	if not alive or not u.alive or u.vehicle or u.is_hero or (u.team != team and not is_empty()):
		return false
	var i := occupants.find(null)
	if i < 0:
		return false
	if u.team != team:
		return false
	occupants[i] = u
	u.vehicle = self
	u.seat = i
	u.velocity = Vector3.ZERO
	u.set_model_visible(false)
	u._shape.disabled = true
	return true

func remove(u: Soldier) -> void:
	var i := occupants.find(u)
	if i >= 0:
		occupants[i] = null
	u.vehicle = null
	u.seat = -1

## Leave the vehicle and stand beside it.
func exit(u: Soldier) -> void:
	remove(u)
	var side: Vector3 = global_basis.x * (float(def.size[0]) * 0.5 + 1.0)
	var spot: Vector3 = global_position + (side if randf() < 0.5 else -side)
	spot.y = maxf(game.map.height_at(spot.x, spot.z), 0.0) + 0.3
	if kind == "saucer" and global_position.y > spot.y + 3.0:
		spot.y = global_position.y
	u.global_position = spot
	u.set_model_visible(true)
	u._shape.disabled = false

func switch_seat(u: Soldier) -> void:
	for step in range(1, occupants.size()):
		var i := (u.seat + step) % occupants.size()
		if occupants[i] == null:
			occupants[u.seat] = null
			occupants[i] = u
			u.seat = i
			return

func take_damage(amount: float, attacker: Soldier) -> void:
	if not alive:
		return
	health -= amount
	if health <= 0.0:
		destroy(attacker)

func destroy(attacker: Soldier) -> void:
	alive = false
	health = 0.0
	for o in occupants.duplicate():
		if o:
			o.take_damage(1e9, attacker)
	if attacker and attacker.team != team:
		attacker.score += 4
	game.effects.burst(global_position + Vector3.UP * 1.5, Color("#ff9020"), 80, 16.0)
	Sfx.play_at("explosion", global_position)
	game.on_vehicle_destroyed(self)

func repair(amount: float) -> bool:
	if not alive or health >= float(def.health):
		return false
	health = minf(health + amount, def.health)
	return true

func aim_origin() -> Vector3:
	return global_position + Vector3(0, _turret.position.y + 0.3, 0)

func _physics_process(delta: float) -> void:
	if _shadow:
		_shadow.global_position.y = game.map.height_at(global_position.x, global_position.z) + 0.06
	_cd[0] = maxf(_cd[0] - delta, 0.0)
	_cd[1] = maxf(_cd[1] - delta, 0.0)
	if _rotor:
		_rotor.rotation.y += delta * (3.0 if driver() else 0.3)
	var d := driver()
	idle_time = 0.0 if not is_empty() else idle_time + delta
	_drive(d, delta)
	for i in occupants.size():
		var o: Soldier = occupants[i]
		if o == null:
			continue
		o.global_position = global_position + Vector3(0, 0.4, 0)
		if i == 0:
			_point_turret(o.aim)
			if o.fire:
				_shoot(o, 0, def.gun)
		elif i == 1 and def.has("mg") and o.fire:
			_shoot(o, 1, def.mg)

func _point_turret(dir: Vector3) -> void:
	var local := global_basis.inverse() * dir
	_turret.rotation.y = atan2(-local.x, -local.z)
	_barrel.rotation.x = clampf(asin(clampf(local.y, -1.0, 1.0)), -0.5, 0.7)

func _shoot(o: Soldier, slot: int, gun: Dictionary) -> void:
	if _cd[slot] > 0.0:
		return
	_cd[slot] = gun.rate
	var dir := o.aim
	var from := aim_origin() + dir * (float(def.size[2]) * 0.5 + 0.6)
	if slot == 1:
		from = aim_origin() + Vector3(0, 0.6, 0) + dir * 1.8
	var spread := deg_to_rad(float(gun.spread))
	dir = (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread).normalized()
	var shot := gun.duplicate()
	shot.color = DB.factions[faction_id].colors.glow
	game.projectiles.fire(o, from, dir, shot)
	game.effects.flash(from, Color(shot.color))
	Sfx.play_at("launcher" if gun.has("splash") else "rifle", global_position)

## The driver's `move` is in world space; hulls steer toward it.
func _drive(d: Soldier, delta: float) -> void:
	if kind == "turret" or kind == "relay":
		return
	var want := Vector3.ZERO
	if d:
		want = Vector3(d.move.x, 0, d.move.z).limit_length(1.0)
	var target := Vector3.ZERO
	if want.length() > 0.1:
		var desired := atan2(-want.x, -want.z)
		var reverse := kind == "tank" and want.normalized().dot(-global_basis.z) < -0.6
		if reverse:
			desired += PI
		_heading = rotate_toward(_heading, desired, float(def.turn) * delta)
		rotation.y = _heading
		var fwd := -global_basis.z
		var align := maxf(absf(fwd.dot(want.normalized())), 0.25)
		target = fwd * float(def.speed) * want.length() * align * (-0.6 if reverse else 1.0)
	var accel := float(def.speed) * (1.6 if kind != "tank" else 0.9)
	velocity.x = move_toward(velocity.x, target.x, accel * delta)
	velocity.z = move_toward(velocity.z, target.z, accel * delta)
	var ground: float = game.map.height_at(global_position.x, global_position.z)
	match kind:
		"saucer":
			# jump climbs, crouch descends; an empty saucer settles to the ground.
			if d:
				var climb := (1.0 if d.want_jump else 0.0) - (1.0 if d.crouch else 0.0)
				_altitude = clampf(_altitude + climb * 10.0 * delta, 0.3, 40.0)
			else:
				_altitude = maxf(_altitude - 8.0 * delta, 0.0)
			velocity.y = clampf((ground + _altitude - global_position.y) * 2.5, -12.0, 12.0)
		"hover":
			velocity.y = clampf((ground + 0.6 - global_position.y) * 6.0, -10.0, 10.0)
		_:
			velocity.y = -1.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()
	var half: float = game.map.size * 0.5 - 4.0
	global_position.x = clampf(global_position.x, -half, half)
	global_position.z = clampf(global_position.z, -half, half)
	if _legs:
		_walk += delta * Vector2(velocity.x, velocity.z).length() * 0.9
		_legs[0].rotation.x = sin(_walk) * 0.45
		_legs[1].rotation.x = -sin(_walk) * 0.45
	if kind in ["tank", "hover", "walker"] and Vector2(velocity.x, velocity.z).length() > 6.0:
		game.run_over(self)
