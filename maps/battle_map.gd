class_name BattleMap
extends Node3D
## Builds a battlefield from map JSON: terrain, sky, structures, collision and navigation.

var data: Dictionary
var size := 240.0
var nav := NavGrid.new()
var vehicle_nav := NavGrid.new()
var blockers: Array = []
var _spinners: Array[Node3D] = []
var _statics: Geo
## Sprite trees, shrubs and rocks of the retro look, or null.
var scenery: Scenery = null
## Static geometry is split into squares so that unseen parts are culled.
var _chunks := {}
var _surface := "default"
var theme: Dictionary = {}
var _train: Node3D
var _air: Environment
var _snow: CPUParticles3D
## Impassable rectangles of water. Units cannot wade them; shots fly over.
var water: Array = []
var _rings: Array[Node3D] = []
var _body := StaticBody3D.new()
var structures: Array[Structure] = []
## Where an object's extra nodes (such as a turning dish) are parented.
var _holder: Node3D
var _nav_dirty := false
## Standing places beside solid things, for soldiers to shelter at.
var cover_points: PackedVector3Array = []

func build(d: Dictionary) -> void:
	data = d
	size = d.get("size", 240.0)
	theme = d.get("theme", {})
	_body.collision_layer = 1
	add_child(_body)
	_environment()
	Lighting.set_scene(theme)
	if DB.retro():
		scenery = Scenery.new()
		scenery.snow = theme.get("snow", false)
		add_child(scenery)
	for o in d.get("objects", []):
		_object(o)
	if scenery:
		scenery.plant()
	_terrain()
	_water()
	for p in d.get("posts", []):
		var x: float = p.pos[0]
		var z: float = p.pos[1]
		_collider(Vector3(x, 0.25, z), Vector3(1.8, 0.5, 1.8), 0.0, false)
		_collider(Vector3(x, 2.4, z), Vector3(0.5, 4.8, 0.5), 0.0, false)
	for chunk in _chunks.values():
		Meshes.instance(chunk.commit(), self)
	_chunks = {}
	_statics = null
	_horizon()
	if theme.get("snow", false) and DisplayServer.get_name() != "headless":
		_snowfall()
	nav.build(size, blockers + water, 0.6)
	vehicle_nav.build(size, blockers + water, 2.4)
	_find_cover_points()
	if DisplayServer.get_name() != "headless":
		_grass()

## Each rectangle gets a sheet of water and a barrier on its own collision
## layer (8), which soldiers and ground vehicles touch but shots do not.
func _water() -> void:
	water = []
	var barrier := StaticBody3D.new()
	barrier.collision_layer = 8
	barrier.collision_mask = 0
	add_child(barrier)
	for r in data.get("water", []):
		var rect := Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])
		water.append(rect)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(rect.size.x, 6.0, rect.size.y)
		cs.shape = box
		cs.position = Vector3(rect.get_center().x, 2.0, rect.get_center().y)
		barrier.add_child(cs)
		var sheet := PlaneMesh.new()
		sheet.size = rect.size
		var surface := ShaderMaterial.new()
		surface.shader = load("res://shaders/water.gdshader")
		surface.set_shader_parameter("ripple", load("res://assets/textures/water.png"))
		sheet.material = surface
		Meshes.instance(sheet, self, Vector3(rect.get_center().x, 0.06, rect.get_center().y))

func in_water(x: float, z: float) -> bool:
	return water.any(func(r): return r.has_point(Vector2(x, z)))

## A road deck over the river, with railings and crimson gate towers.
func _bridge(at: Vector3, rot: float, width: float, length: float) -> void:
	var turn := _turn(rot)
	var red := Color("#a82c20")
	var stone := Color("#8c8478")
	if theme.get("cavern", false):
		red = Color("#c89c38")   # gilded rails underground
	_statics.box("stone", at + Vector3(0, 0.07, 0), Vector3(width, 0.06, length), stone, turn, 0.0)
	for side in [-1.0, 1.0]:
		var x: float = side * (width * 0.5 - 0.15)
		_statics.box("stone", at + turn * Vector3(x, 0.2, 0), Vector3(0.4, 0.34, length), stone.darkened(0.2), turn, 0.0)
		_statics.box("metal", at + turn * Vector3(x, 1.1, 0), Vector3(0.14, 0.14, length), red, turn, 0.0)
		for k in int(length / 3.0) + 1:
			_statics.box("metal", at + turn * Vector3(x, 0.7, -length * 0.5 + k * 3.0), Vector3(0.14, 0.9, 0.14), red.darkened(0.2), turn, 0.0)
		for end in ([] if theme.get("cavern", false) else [-1.0, 1.0]):
			var foot: Vector3 = at + turn * Vector3(side * (width * 0.5 + 0.7), 0, end * (length * 0.5 - 0.6))
			_statics.box("stone", foot + Vector3(0, 0.6, 0), Vector3(1.5, 1.2, 1.5), stone, turn, 0.05)
			_statics.frustum("paint", foot + Vector3(0, 1.2, 0), Vector2(0.55, 0.55), Vector2(0.38, 0.38), 6.0, red, turn)
			_statics.frustum("metal", foot + Vector3(0, 7.2, 0), Vector2(0.6, 0.6), Vector2(0.02, 0.02), 1.1, Color("#e0b040"), turn)
			_statics.star("glow", foot + Vector3(0, 8.7, 0), 0.45, Color("#ff4030"), turn)
			_collider(foot + Vector3(0, 3.0, 0), Vector3(1.4, 6.0, 1.4), rot, false)

## A small naval ship of the atomic age, lying at anchor.
func _ship(at: Vector3, rot: float) -> void:
	at.y -= 0.7   # riding low in the water
	var turn := _turn(rot)
	var hull := Color("#5c6670")
	var deck := Color("#8c7858")
	_statics.prism("paint", at, 7.0, [Vector2(-13.0, 2.6), Vector2(-9.0, 0.0), Vector2(9.0, 0.0), Vector2(11.0, 2.4)], hull, turn)
	_statics.box("wood", at + Vector3(0, 2.62, -1.0), Vector3(6.6, 0.08, 19.0), deck, turn, 0.0)
	_statics.box("paint", at + turn * Vector3(0, 3.7, 1.0), Vector3(4.2, 2.1, 6.0), hull.lightened(0.15), turn, 0.08)
	_statics.box("paint", at + turn * Vector3(0, 5.4, 0.2), Vector3(3.0, 1.3, 3.0), hull.lightened(0.25), turn, 0.08)
	_statics.box("glow", at + turn * Vector3(0, 5.55, -1.32), Vector3(2.6, 0.4, 0.04), Color("#ffe8a0"), turn, 0.0)
	_statics.tube("paint", [[at + turn * Vector3(0, 4.6, 3.0), 0.9, 0.9, Color("#a83c28")], [at + turn * Vector3(0, 7.4, 3.3), 0.75, 0.75, Color("#a83c28")]], 12)
	_statics.tube("metal", [[at + turn * Vector3(0, 6.0, -0.4), 0.12, 0.12, hull], [at + turn * Vector3(0, 11.0, -0.4), 0.05, 0.05, hull]], 6)
	for z in [-6.5, 7.0]:
		_statics.tube("paint", [[at + turn * Vector3(0, 2.6, z), 1.3, 1.3, hull], [at + turn * Vector3(0, 3.5, z), 0.9, 0.9, hull]], 10)
		for x in [-0.3, 0.3]:
			_statics.tube("metal", [[at + turn * Vector3(x, 3.25, z), 0.13, 0.13, hull.darkened(0.3)], [at + turn * Vector3(x, 3.4, z + signf(z) * 3.0), 0.1, 0.1, hull.darkened(0.3)]], 8)
	_collider(at + Vector3(0, 3.0, 0), Vector3(7.0, 6.0, 22.0), rot, false)

## A dockside crane: braced mast, jib and hanging load.
func _crane(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var yellow := Color("#d09c28")
	var dark := Color("#34302c")
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_statics.tube("metal", [[at + turn * Vector3(x * 1.2, 0, z * 1.2), 0.14, 0.14, yellow], [at + turn * Vector3(x * 0.6, 10.0, z * 0.6), 0.11, 0.11, yellow]], 6)
	for k in 5:
		var y := 1.0 + k * 2.0
		var w := lerpf(1.18, 0.62, y / 10.0)
		for side in 4:
			var b := turn * Basis(Vector3.UP, side * PI * 0.5)
			_statics.tube("metal", [[at + b * Vector3(-w, y, w), 0.05, 0.05, dark], [at + b * Vector3(w * 0.9, y + 2.0 * 0.9, w * 0.9), 0.05, 0.05, dark]], 4)
	_statics.box("paint", at + Vector3(0, 10.6, 0), Vector3(2.0, 1.2, 2.0), yellow.darkened(0.2), turn, 0.08)
	_statics.tube("metal", [[at + Vector3(0, 11.0, 0), 0.18, 0.18, yellow], [at + turn * Vector3(0, 13.5, -9.0), 0.1, 0.1, yellow]], 6)
	_statics.tube("metal", [[at + turn * Vector3(0, 13.5, -9.0), 0.03, 0.03, dark], [at + turn * Vector3(0, 7.0, -9.0), 0.03, 0.03, dark]], 4)
	_statics.box("wood", at + turn * Vector3(0, 6.4, -9.0), Vector3(1.4, 1.2, 1.4), Color("#8c6c40"), turn, 0.05)
	_collider(at + Vector3(0, 5.0, 0), Vector3(2.4, 10.0, 2.4), rot)

func _find_cover_points() -> void:
	cover_points = PackedVector3Array()
	for r in blockers:
		var mid: Vector2 = r.get_center()
		var half: Vector2 = r.size * 0.5 + Vector2(1.1, 1.1)
		var spots := [mid + Vector2(half.x, 0), mid - Vector2(half.x, 0), mid + Vector2(0, half.y), mid - Vector2(0, half.y)]
		for s in spots:
			var p := Vector3(s.x, height_at(s.x, s.y), s.y)
			if not nav.is_blocked(p):
				cover_points.append(p)

## A nearby spot from which `threat` cannot see a crouching soldier, preferring
## one that can be fired over when standing. Vector3.INF if there is none.
func find_cover(from: Vector3, threat: Vector3, reach := 14.0) -> Vector3:
	var near: Array = []
	for p in cover_points:
		var d := from.distance_squared_to(p)
		if d < reach * reach:
			near.append([d, p])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var best_score := INF
	for i in mini(near.size(), 14):
		var p: Vector3 = near[i][1]
		# not toward the enemy
		if p.distance_to(threat) < from.distance_to(threat) - 8.0:
			continue
		var low := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.8, 0), threat, 1)
		if space.intersect_ray(low).is_empty():
			continue
		var high := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.65, 0), threat, 1)
		var score: float = sqrt(near[i][0]) + (0.0 if space.intersect_ray(high).is_empty() else 7.0)
		if score < best_score:
			best_score = score
			best = p
	return best

## A breastwork of individual bags laid in staggered courses. The collider is a
## plain box, as before.
func _sandbags(at: Vector3, rot: float) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(rot))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 37.0 + at.z * 91.0)
	for course in 5:
		var count := 5 if course % 2 == 0 else 4
		var depth: Array = [-0.2, 0.2] if course < 3 else [0.0]
		for z in depth:
			for k in count:
				var x := (k - (count - 1) * 0.5) * 0.73 + rng.randf_range(-0.04, 0.04)
				var y := 0.11 + course * 0.215
				var c := Color("#8c7c58").lerp(Color("#70684c"), rng.randf()).darkened(rng.randf_range(0.0, 0.18) + (0.12 if course == 0 else 0.0))
				var sag := rng.randf_range(-0.02, 0.02)
				var mid := at + turn * Vector3(x, y + sag, z + rng.randf_range(-0.03, 0.03))
				var along := turn * Vector3(rng.randf_range(0.34, 0.4), rng.randf_range(-0.035, 0.035), rng.randf_range(-0.07, 0.07))
				_statics.tube("cloth", [[mid - along, 0.04, 0.05, c.darkened(0.2)], [mid - along * 0.8, 0.19, 0.11, c], [mid, 0.21, 0.125, c.lightened(0.05)],
					[mid + along * 0.8, 0.19, 0.11, c], [mid + along, 0.04, 0.05, c.darkened(0.2)]], 9)
	_collider(at + Vector3(0, 0.55, 0), Vector3(3.6, 1.1, 0.9), rot)

## An ammunition crate: painted boards, steel corners and bands, rope handles
## and stencilled marks.
func _crate(at: Vector3, rot: float, local: Vector3, size_: float, wood_: Color) -> void:
	var olive := wood_.lerp(Color("#566038"), 0.6)
	var steel := Color("#3c3e38")
	var h := size_ * 0.5
	_part(at, rot, "box", local, Vector3.ONE * (size_ - 0.05), olive)
	for k in 3:
		_part(at, rot, "box", local + Vector3(0, (k - 1) * size_ * 0.3, 0), Vector3(size_ - 0.02, size_ * 0.24, size_ - 0.02), olive.darkened(0.04 + 0.08 * (k % 2)))
	_part(at, rot, "box", local + Vector3(0, h - 0.04, 0), Vector3(size_ + 0.03, 0.09, size_ + 0.03), olive.darkened(0.2))
	for side in [-1.0, 1.0]:
		for edge in [-1.0, 1.0]:
			_with("metal", at, rot, "box", local + Vector3(edge * (h - 0.03), 0, side * (h - 0.03)), Vector3(0.085, size_ + 0.02, 0.085), steel)
		_with("metal", at, rot, "box", local + Vector3(side * size_ * 0.24, 0, 0), Vector3(0.06, size_ + 0.035, size_ + 0.035), steel.lightened(0.08))
		_with("leather", at, rot, "box", local + Vector3(side * (h + 0.04), size_ * 0.1, 0), Vector3(0.05, 0.05, size_ * 0.36), Color("#8c7850"))
		var face: float = side * (h + 0.012)
		_part(at, rot, "box", local + Vector3(0, size_ * 0.06, face), Vector3(size_ * 0.3, size_ * 0.07, 0.006), Color("#d8d0a8"))
		for k in 4:
			_part(at, rot, "box", local + Vector3((k - 1.5) * size_ * 0.07, -size_ * 0.1, face), Vector3(size_ * 0.04, size_ * 0.11, 0.006), Color("#d8d0a8"))
	_collider(at + Basis(Vector3.UP, deg_to_rad(rot)) * local, Vector3.ONE * size_, rot)

## A six-wheeled army truck: flat bonnet, square cab, treaded tyres and a
## sagging canvas tilt.
func _truck(at: Vector3, rot: float) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(rot))
	var paint := Color("#4c5434")
	var dark := Color("#1c1a16")
	var glass := Color("#4c646c")
	var mud := Color("#6c5438")
	var side := func(width: float, x: float, profile: Array, c: Color, mat: String) -> void:
		_statics.prism(mat, at + turn * Vector3(x, 0, 0), width, profile, c, turn)
	# chassis rails, bumper and tow hooks
	for x in [-0.55, 0.55]:
		_part(at, rot, "box", Vector3(x, 0.82, -0.1), Vector3(0.16, 0.26, 6.3), dark)
	_part(at, rot, "box", Vector3(0, 0.78, -3.56), Vector3(2.4, 0.26, 0.2), paint.darkened(0.35))
	for x in [-0.6, 0.6]:
		_with("metal", at, rot, "box", Vector3(x, 0.74, -3.72), Vector3(0.09, 0.14, 0.16), dark)
	# bonnet, radiator and grille
	side.call(1.3, 0.0, [Vector2(-3.42, 0.9), Vector2(-3.4, 1.62), Vector2(-3.25, 1.72), Vector2(-2.4, 1.82), Vector2(-2.4, 0.9)], paint, "paint")
	_part(at, rot, "box", Vector3(0, 1.3, -3.43), Vector3(1.08, 0.68, 0.04), dark)
	for k in 9:
		_part(at, rot, "box", Vector3(-0.44 + k * 0.11, 1.3, -3.46), Vector3(0.04, 0.62, 0.03), paint.darkened(0.15))
	for k in 5:
		_part(at, rot, "box", Vector3(0.66, 1.35, -3.15 + k * 0.14), Vector3(0.02, 0.34, 0.06), dark)
		_part(at, rot, "box", Vector3(-0.66, 1.35, -3.15 + k * 0.14), Vector3(0.02, 0.34, 0.06), dark)
	# cab: body, split windscreen, side windows, roof hatch
	side.call(2.2, 0.0, [Vector2(-2.42, 0.95), Vector2(-2.42, 1.85), Vector2(-2.22, 2.55), Vector2(-2.05, 2.64), Vector2(-1.0, 2.64), Vector2(-0.92, 0.95)], paint.lightened(0.04), "paint")
	for x in [-0.5, 0.5]:
		side.call(0.84, x, [Vector2(-2.43, 1.92), Vector2(-2.27, 2.47), Vector2(-2.23, 2.47), Vector2(-2.39, 1.92)], glass, "metal")
	_part(at, rot, "box", Vector3(0, 2.7, -1.5), Vector3(0.7, 0.08, 0.6), paint.darkened(0.2))
	for x in [-1.0, 1.0]:
		side.call(0.02, x * 1.11, [Vector2(-2.12, 1.86), Vector2(-2.0, 2.42), Vector2(-1.22, 2.44), Vector2(-1.22, 1.86)], glass, "metal")
		# door seams, handle, red star, step, mirror on its arm
		for z in [-2.22, -1.12]:
			_part(at, rot, "box", Vector3(x * 1.115, 1.45, z), Vector3(0.012, 0.95, 0.025), dark)
		_part(at, rot, "box", Vector3(x * 1.125, 1.72, -1.3), Vector3(0.03, 0.05, 0.16), dark)
		_statics.star("paint", at + turn * Vector3(x * 1.128, 1.38, -1.68), 0.24, Color("#b42418"), turn * Basis(Vector3.UP, x * PI * 0.5))
		_part(at, rot, "box", Vector3(x * 1.2, 0.72, -1.65), Vector3(0.28, 0.07, 0.8), dark)
		_part(at, rot, "box", Vector3(x * 1.27, 1.94, -2.28), Vector3(0.3, 0.04, 0.04), dark)
		_part(at, rot, "box", Vector3(x * 1.43, 2.08, -2.28), Vector3(0.06, 0.34, 0.2), dark)
		# front wings: a flat top swelling over the wheel
		side.call(0.6, x * 0.96, [Vector2(-3.46, 1.06), Vector2(-3.2, 1.3), Vector2(-2.3, 1.36), Vector2(-1.95, 1.05), Vector2(-2.12, 1.02), Vector2(-2.36, 1.22), Vector2(-3.18, 1.18), Vector2(-3.36, 0.98)] if false else [Vector2(-3.44, 1.1), Vector2(-3.15, 1.3), Vector2(-2.28, 1.33), Vector2(-1.96, 1.1)], paint.darkened(0.1), "paint")
		_part(at, rot, "box", Vector3(x * 0.84, 1.42, -3.3), Vector3(0.3, 0.3, 0.2), paint.darkened(0.1))
		_with("glow", at, rot, "ball", Vector3(x * 0.84, 1.42, -3.41), Vector3(0.1, 0.1, 0), Color("#e8dcb0"))
		# wheels with tread blocks and bolted hubs, rear mud flaps
		for wz in [-2.68, 0.7, 1.95]:
			var hub := Vector3(x * 1.08, 0.56, wz)
			_with("leather", at, rot, "cyl", hub, Vector3(0.53, 0.4, 16), dark, Vector3(0, 0, 90))
			for t in 18:
				var a := TAU * t / 18.0
				_statics.box("leather", at + turn * (hub + Vector3(0, sin(a) * 0.54, cos(a) * 0.54)), Vector3(0.42, 0.07, 0.11), dark.lerp(mud, 0.35), turn * Basis(Vector3.RIGHT, a - PI * 0.5), 0.0)
			_with("metal", at, rot, "cyl", hub + Vector3(x * 0.2, 0, 0), Vector3(0.3, 0.05, 14), paint.darkened(0.05), Vector3(0, 0, 90))
			_with("metal", at, rot, "cyl", hub + Vector3(x * 0.26, 0, 0), Vector3(0.11, 0.09, 8), paint.darkened(0.3), Vector3(0, 0, 90))
			for t in 6:
				var a := TAU * t / 6.0
				_with("metal", at, rot, "box", hub + Vector3(x * 0.235, sin(a) * 0.2, cos(a) * 0.2), Vector3(0.03, 0.05, 0.05), dark)
		_part(at, rot, "box", Vector3(x * 1.08, 0.72, 2.66), Vector3(0.42, 0.56, 0.05), dark)
		# cargo bed sides with stakes
		_part(at, rot, "box", Vector3(x * 1.12, 1.36, 1.02), Vector3(0.1, 0.66, 3.6), paint.darkened(0.06))
		for post in 5:
			_part(at, rot, "box", Vector3(x * 1.19, 1.36, -0.62 + post * 0.82), Vector3(0.05, 0.7, 0.09), paint.darkened(0.25))
		_part(at, rot, "box", Vector3(x * 1.13, 1.05, 1.02), Vector3(0.11, 0.1, 3.62), mud.darkened(0.2))
	# fuel tank, spare wheel, exhaust
	_with("metal", at, rot, "cyl", Vector3(-0.98, 0.78, -0.42), Vector3(0.3, 0.85, 12), paint.darkened(0.2), Vector3(90, 0, 0))
	_with("leather", at, rot, "cyl", Vector3(0.0, 1.75, -0.74), Vector3(0.52, 0.28, 16), dark, Vector3(90, 0, 0))
	_with("metal", at, rot, "cyl", Vector3(0.0, 1.75, -0.6), Vector3(0.26, 0.05, 12), paint.darkened(0.1), Vector3(90, 0, 0))
	_with("metal", at, rot, "cyl", Vector3(0.82, 1.9, -0.78), Vector3(0.09, 2.0, 10), dark)
	_part(at, rot, "box", Vector3(0, 1.02, 1.02), Vector3(2.2, 0.14, 3.65), Color("#4c3c28"))
	_part(at, rot, "box", Vector3(0, 1.36, 2.84), Vector3(2.22, 0.66, 0.09), paint.darkened(0.12))
	for x in [-0.82, 0.82]:
		_with("glow", at, rot, "box", Vector3(x, 1.05, 2.9), Vector3(0.16, 0.1, 0.03), Color("#c02010"))
	# canvas: it sags between the hoops and ties down to the bed
	var canvas := Color("#7c6c48")
	var arch := [Vector2(-1.15, 1.66), Vector2(-1.12, 2.36), Vector2(-0.76, 2.76), Vector2(0.0, 2.92), Vector2(0.76, 2.76), Vector2(1.12, 2.36), Vector2(1.15, 1.66)]
	for bay in 6:
		var z := -0.5 + bay * 0.57
		var dip := 0.0 if bay % 2 == 0 else 0.045
		for k in arch.size() - 1:
			var a: Vector2 = arch[k] * Vector2(1.0 - dip, 1.0) - Vector2(0, dip if k in [2, 3] else 0.0)
			var b: Vector2 = arch[k + 1] * Vector2(1.0 - dip, 1.0) - Vector2(0, dip if k in [1, 2] else 0.0)
			var mid := (a + b) * 0.5
			_with("cloth", at, rot, "box", Vector3(mid.x, mid.y, z + 0.11), Vector3(a.distance_to(b) + 0.05, 0.05, 0.58), canvas.darkened(0.03 + 0.09 * (bay % 2)), Vector3(0, 0, rad_to_deg((b - a).angle())))
		for x in [-1.0, 1.0]:
			_with("leather", at, rot, "box", Vector3(x * 1.17, 1.6, z + 0.11), Vector3(0.02, 0.22, 0.03), Color("#3c3020"))
	side.call(2.2, 0.0, [Vector2(-0.82, 1.68), Vector2(-0.82, 2.7), Vector2(-0.76, 2.7), Vector2(-0.76, 1.68)], canvas.darkened(0.25), "cloth")
	_collider(at + Vector3(0, 1.4, 0) + turn * Vector3(0, 0, -0.2), Vector3(2.4, 2.6, 6.4), rot)

## A pine with whorls of drooping needle boughs.
func _pine(at: Vector3) -> void:
	var snow: bool = theme.get("snow", false)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 53.0 + at.z * 29.0)
	var h := rng.randf_range(0.85, 1.25)
	var bark := Color("#5c4030")
	var leaf := Color("#3c5c34").lerp(Color("#566c34"), rng.randf())
	_statics.tube("wood", [[at, 0.28 * h, 0.28 * h, bark], [at + Vector3(0.05, 2.6 * h, 0), 0.17 * h, 0.17 * h, bark], [at + Vector3(0, 6.6 * h, 0), 0.03, 0.03, bark]], 7)
	# a dark core, so the trunk does not show through the crown
	_statics.tube("foliage", [[at + Vector3(0, 2.0 * h, 0), 0.48 * h, 0.48 * h, leaf.darkened(0.45)], [at + Vector3(0, 4.0 * h, 0), 0.32 * h, 0.32 * h, leaf.darkened(0.35)], [at + Vector3(0, 6.4 * h, 0), 0.04, 0.04, leaf.darkened(0.2)]], 9, 0.3)
	for tier in 8:
		var y := (1.5 + tier * 0.66) * h
		var reach := (2.4 - tier * 0.25) * h
		var count := 11 if tier < 5 else 8
		for k in count:
			var a := TAU * (k + rng.randf_range(-0.3, 0.3)) / count + tier * 0.9
			var out := Vector3(cos(a), 0, sin(a))
			var across := out.cross(Vector3.UP) * reach * 0.72
			var root := at + Vector3(0, y + rng.randf_range(-0.12, 0.12), 0)
			var tip := root + out * reach - Vector3(0, reach * rng.randf_range(0.22, 0.45), 0)
			var c := leaf.darkened(0.2 * rng.randf()).lightened(tier * 0.02)
			if snow and tier % 2 == 1:
				c = c.lerp(Color("#eef4fc"), 0.65)
			_statics.card("needles", [root - across * 0.25, tip - across, tip + across, root + across * 0.25], (Vector3.UP + out * 0.5).normalized(), c, 0.3)
	# the leader at the top
	for a in [0.0, PI * 0.5]:
		var side := Vector3(cos(a), 0, sin(a)) * 0.55 * h
		var foot := at + Vector3(0, 6.0 * h, 0)
		_statics.card("needles", [foot - side, foot + Vector3(0, 1.3 * h, 0) - side * 0.1, foot + Vector3(0, 1.3 * h, 0) + side * 0.1, foot + side], Vector3.UP, leaf)
	_collider(at + Vector3(0, 1.3, 0), Vector3(0.6, 2.6, 0.6))

## A broadleaf tree: forked limbs carrying clusters of leaf cards.
func _broadleaf(at: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 71.0 + at.z * 43.0)
	var h := rng.randf_range(0.85, 1.25)
	var bark := Color("#54402e")
	var leaf := Color("#66803a").lerp(Color("#a08c30"), rng.randf())
	var fork := at + Vector3(rng.randf_range(-0.15, 0.15), 2.2 * h, rng.randf_range(-0.15, 0.15))
	_statics.tube("wood", [[at, 0.38 * h, 0.38 * h, bark], [at.lerp(fork, 0.4), 0.25 * h, 0.25 * h, bark], [fork, 0.2 * h, 0.2 * h, bark]], 8)
	for limb in 5:
		var a := TAU * limb / 5.0 + rng.randf()
		var end := fork + Vector3(cos(a) * rng.randf_range(0.9, 1.9), rng.randf_range(1.0, 2.6), sin(a) * rng.randf_range(0.9, 1.9)) * h
		if limb == 4:
			end = fork + Vector3(0, 3.0 * h, 0)
		_statics.tube("wood", [[fork, 0.14 * h, 0.14 * h, bark], [fork.lerp(end, 0.55) + Vector3(0, 0.25, 0), 0.08, 0.08, bark], [end, 0.025, 0.025, bark]], 5)
		for clump in 9:
			var centre := end + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.8), rng.randf_range(-1, 1)) * h * 0.85
			var turn := Basis.from_euler(Vector3(rng.randf_range(-0.9, 0.9), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)))
			var half := rng.randf_range(0.55, 0.85) * h
			var c := leaf.darkened(clampf((end.y - centre.y) * 0.18 + rng.randf() * 0.15, 0.0, 0.4))
			_statics.card("leafcard", [centre + turn * Vector3(-half, -half, 0), centre + turn * Vector3(half, -half, 0),
				centre + turn * Vector3(half, half, 0), centre + turn * Vector3(-half, half, 0)], (centre - fork).normalized().lerp(Vector3.UP, 0.5).normalized(), c)
	_collider(at + Vector3(0, 1.4, 0), Vector3(0.6, 2.8, 0.6))

## Min-Hapi in stone and paint: the same figure as her battlefield manifestation,
## so her seven arms and regalia never differ.
func _statue(at: Vector3, rot: float) -> void:
	var d: Dictionary = DB.heroes.minhapi
	var model := SoldierModel.new()
	model.flat = false
	add_child(model)
	model.setup(d.name, d.colors, d.helmet, "hero", str(d.look), int(d.get("variant", 0)))
	model.bless()
	model.position = at
	model.rotation.y = deg_to_rad(rot) + PI
	model.scale = Vector3.ONE * 2.6

# -------------------------------------------------------------------- buildings

## A plain box, local to an object turned by `turn`.
func _slab(mat: String, at: Vector3, turn: Basis, pos: Vector3, size_: Vector3, color: Color, bevel := 0.0, tilt := Basis.IDENTITY) -> void:
	_statics.box(mat, at + turn * pos, size_, color, turn * tilt, bevel)

## An earthenware storage jar with its lid.
func _jar(at: Vector3, scale_: float, color: Color) -> void:
	var rings: Array = []
	for r in [[0.0, 0.2], [0.12, 0.34], [0.36, 0.42], [0.6, 0.36], [0.72, 0.22], [0.76, 0.25]]:
		rings.append([at + Vector3(0, float(r[0]) * scale_, 0), float(r[1]) * scale_, float(r[1]) * scale_, color])
	_statics.tube("paint", rings, 14)
	_statics.tube("paint", [[at + Vector3(0, 0.76 * scale_, 0), 0.28 * scale_, 0.28 * scale_, color.darkened(0.2)],
		[at + Vector3(0, 0.86 * scale_, 0), 0.08 * scale_, 0.08 * scale_, color.darkened(0.2)], [at + Vector3(0, 0.9 * scale_, 0), 0.001, 0.001, color]], 14)

## A paper window in a timber frame with a lattice, facing local +Z of `face`.
func _lattice(at: Vector3, turn: Basis, pos: Vector3, face: Basis, w: float, h: float, bars: int) -> void:
	var wood := Color("#7c2c22")
	var put := func(p: Vector3, size_: Vector3, c: Color, mat: String) -> void:
		_statics.box(mat, at + turn * (pos + face * p), size_, c, turn * face, 0.0)
	put.call(Vector3.ZERO, Vector3(w, h, 0.05), Color("#efe6cc"), "plaster")
	for side in [-1.0, 1.0]:
		put.call(Vector3(side * w * 0.5, 0, 0.02), Vector3(0.11, h + 0.1, 0.08), wood, "wood")
		put.call(Vector3(0, side * h * 0.5, 0.02), Vector3(w + 0.1, 0.11, 0.08), wood, "wood")
	for k in bars:
		put.call(Vector3(-w * 0.5 + w * (k + 1) / (bars + 1), 0, 0.04), Vector3(0.035, h, 0.03), wood.darkened(0.2), "wood")
	for k in 3:
		put.call(Vector3(0, -h * 0.5 + h * (k + 1) / 4.0, 0.045), Vector3(w, 0.035, 0.03), wood.darkened(0.2), "wood")

## A tiled Korean house on a stone platform, with its jars and woodpile.
func _hanok(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var stone := Color("#8a8478")
	var paper := Color("#d8ccaa")
	var wood := Color("#7c2c22")
	var jade := Color("#2f6c58")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 17.0 + at.z * 67.0)
	_solid(at, rot, Vector3(0, 0.3, 0), Vector3(10, 0.6, 7), stone)
	_solid(at, rot, Vector3(0, 2.1, -1.0), Vector3(8.6, 3.0, 3.8), paper)
	# dressed stones facing the platform
	for side in [-1.0, 1.0]:
		var x := -5.0
		while x < 4.7:
			var w := rng.randf_range(0.7, 1.3)
			w = minf(w, 5.0 - x)
			_slab("stone", at, turn, Vector3(x + w * 0.5, 0.28, side * 3.53), Vector3(w - 0.06, 0.52, 0.1), stone.darkened(rng.randf_range(0.0, 0.3)), 0.03)
			x += w
		for k in 7:
			_slab("stone", at, turn, Vector3(side * 5.03, 0.28, -3.0 + k), Vector3(0.1, 0.52, 0.94), stone.darkened(rng.randf_range(0.0, 0.3)), 0.03)
	# front colonnade on stone bases, with bracket sets under the eaves
	for px in [-4.3, -2.15, 0.0, 2.15, 4.3]:
		_slab("stone", at, turn, Vector3(px, 0.68, 2.3), Vector3(0.46, 0.18, 0.46), stone.lightened(0.1), 0.05)
		_with("wood", at, rot, "cyl", Vector3(px, 2.1, 2.3), Vector3(0.17, 3.0, 8), wood)
		_slab("wood", at, turn, Vector3(px, 2.1, 0.93), Vector3(0.22, 3.0, 0.14), wood)
		_slab("wood", at, turn, Vector3(px, 3.36, 2.3), Vector3(0.62, 0.14, 0.3), jade, 0.03)
		_slab("wood", at, turn, Vector3(px, 3.5, 2.3), Vector3(0.9, 0.14, 0.24), wood, 0.03)
	_slab("wood", at, turn, Vector3(0, 3.65, 0.4), Vector3(9.4, 0.3, 4.6), jade.darkened(0.2))
	_slab("wood", at, turn, Vector3(0, 3.23, 2.3), Vector3(9.2, 0.2, 0.22), jade.darkened(0.2))
	# doors to the front, with their ring pulls
	for bay in [-3.2, -1.07, 1.07, 3.2]:
		_lattice(at, turn, Vector3(bay, 1.85, 0.93), Basis.IDENTITY, 1.66, 2.3, 4)
		_slab("metal", at, turn, Vector3(bay + 0.1, 1.7, 1.02), Vector3(0.1, 0.1, 0.04), Color("#b89048"), 0.02)
	# windows and framing round the sides and back
	for side in [-1.0, 1.0]:
		var face := Basis(Vector3.UP, side * PI * 0.5)
		_lattice(at, turn, Vector3(side * 4.33, 2.15, -1.0), face, 1.2, 1.2, 2)
		for z in [-2.9, 0.9]:
			_slab("wood", at, turn, Vector3(side * 4.32, 2.1, z), Vector3(0.14, 3.0, 0.18), wood)
		for y in [0.72, 3.0]:
			_slab("wood", at, turn, Vector3(side * 4.33, y, -1.0), Vector3(0.1, 0.16, 3.8), wood)
	for x in [-2.2, 2.2]:
		_lattice(at, turn, Vector3(x, 2.15, -2.93), Basis(Vector3.UP, PI), 1.2, 1.2, 2)
	for x in [-4.3, 0.0, 4.3]:
		_slab("wood", at, turn, Vector3(x, 2.1, -2.93), Vector3(0.18, 3.0, 0.12), wood)
	_slab("wood", at, turn, Vector3(0, 3.0, -2.93), Vector3(8.6, 0.16, 0.1), wood)
	# round rafter ends under both eaves
	for k in 17:
		for side in [-1.0, 1.0]:
			var x := -4.6 + k * 0.575
			_statics.tube("wood", [[at + turn * Vector3(x, 3.72, side * 2.0 + 0.4), 0.075, 0.075, wood], [at + turn * Vector3(x, 3.66, side * 3.2 + 0.4), 0.07, 0.07, Color("#d8b060")]], 7)
	_with("stone", at, rot, "box", Vector3(0, 0.15, 3.9), Vector3(3.0, 0.3, 0.8), stone.darkened(0.1))
	# storage jars, a woodpile and the flue from the floor stove
	for k in 3:
		_jar(at + turn * Vector3(-4.55 + k * 0.12, 0.6, -1.7 - k * 0.6), 0.85 - k * 0.13, Color("#5c3824"))
	for row in 3:
		for k in 6 - row:
			var p: Vector3 = at + turn * Vector3(1.4 + k * 0.26 + row * 0.13, 0.72 + row * 0.22, -3.25)
			_statics.tube("wood", [[p - turn * Vector3(0, 0, 0.28), 0.12, 0.12, Color("#8c6440")], [p + turn * Vector3(0, 0, 0.18), 0.12, 0.12, Color("#6c4828")]], 7)
	_slab("stone", at, turn, Vector3(-3.6, 1.7, -3.2), Vector3(0.55, 2.2, 0.55), Color("#8c5c44"), 0.04)
	_slab("stone", at, turn, Vector3(-3.6, 2.9, -3.2), Vector3(0.72, 0.16, 0.72), Color("#4c4844"), 0.03)
	_roof(at, rot, 3.8, 11.0, 8.4)

## The old south gate: a timber pavilion on a stone rampart over an open passage.
func _gate(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var stone := Color("#8a8478")
	var wood := Color("#8c2c20")
	var jade := Color("#2f6c58")
	var gold := Color("#d8a840")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 41.0 + at.z * 13.0)
	for sx in [-1.0, 1.0]:
		_solid(at, rot, Vector3(sx * 8.0, 2.5, 0), Vector3(8, 5, 8), stone)
		# great footing stones, and dressed blocks standing proud of each face
		for face in [-1.0, 1.0]:
			var x := -4.0
			while x < 3.9:
				var w := minf(rng.randf_range(1.0, 2.1), 4.0 - x)
				_slab("stone", at, turn, Vector3(sx * 8.0 + x + w * 0.5, 0.5, face * 4.04), Vector3(w - 0.08, 0.98, 0.16), stone.darkened(rng.randf_range(0.1, 0.35)), 0.05)
				x += w
			for k in 14:
				_slab("stone", at, turn, Vector3(sx * 8.0 + rng.randf_range(-3.4, 3.4), 1.35 + int(rng.randf() * 7.0) * 0.5, face * 4.02), Vector3(rng.randf_range(0.6, 1.0), 0.46, 0.08), stone.lerp(Color("#a89c84"), rng.randf()), 0.02)
		# stepped stones turning the passage into an arch
		for step_i in 4:
			var reach := 0.34 * (step_i + 1)
			_slab("stone", at, turn, Vector3(sx * (4.0 - reach * 0.5), 3.5 + step_i * 0.375, 0), Vector3(reach, 0.36, 8.1), stone.darkened(0.08 + 0.06 * (step_i % 2)), 0.04)
		# timber gate leaves, standing open inside the passage
		_slab("wood", at, turn, Vector3(sx * 3.86, 1.8, -1.9), Vector3(0.16, 3.4, 3.2), Color("#5c2418"), 0.02)
		for row in 4:
			for k in 5:
				_slab("metal", at, turn, Vector3(sx * 3.76, 0.6 + row * 0.8, -3.2 + k * 0.65), Vector3(0.05, 0.12, 0.12), Color("#3c3830"), 0.02)
	_solid(at, rot, Vector3(0, 5.5, 0), Vector3(25, 1.0, 9), stone.darkened(0.1), false)
	_slab("stone", at, turn, Vector3(0, 6.05, 0), Vector3(25.4, 0.16, 9.4), stone.lightened(0.08))
	# crenellated parapet
	for side in [-1.0, 1.0]:
		for k in 21:
			_slab("stone", at, turn, Vector3(-12.0 + k * 1.2, 6.48, side * 4.5), Vector3(0.78, 0.7, 0.32), stone, 0.05)
			_slab("tile", at, turn, Vector3(-12.0 + k * 1.2, 6.87, side * 4.5), Vector3(0.9, 0.1, 0.46), Color("#3c424c"), 0.02)
		for k in 7:
			_slab("stone", at, turn, Vector3(side * 12.45, 6.48, -3.6 + k * 1.2), Vector3(0.32, 0.7, 0.78), stone, 0.05)
	for px in [-9.0, -4.5, 0.0, 4.5, 9.0]:
		for pz in [-2.8, 2.8]:
			_slab("stone", at, turn, Vector3(px, 6.24, pz), Vector3(0.8, 0.24, 0.8), stone.lightened(0.12), 0.08)
			_with("wood", at, rot, "cyl", Vector3(px, 7.85, pz), Vector3(0.27, 3.5, 12), wood)
			_slab("wood", at, turn, Vector3(px, 9.42, pz), Vector3(0.9, 0.22, 0.6), jade, 0.04)
	# balustrade between the columns, and painted bracket clusters under the eaves
	for pz in [-2.8, 2.8]:
		for y in [6.6, 7.05]:
			_slab("wood", at, turn, Vector3(0, y, pz), Vector3(18.0, 0.09, 0.09), wood)
		for k in 36:
			_slab("wood", at, turn, Vector3(-8.75 + k * 0.5, 6.58, pz), Vector3(0.07, 0.9, 0.07), jade.darkened(0.1))
		for k in 41:
			var x := -10.0 + k * 0.5
			_slab("wood", at, turn, Vector3(x, 9.42, pz * 1.12), Vector3(0.3, 0.3, 0.22), [jade, wood, Color("#2858a0"), gold][k % 4], 0.03)
	_slab("wood", at, turn, Vector3(0, 9.75, 0), Vector3(21, 0.4, 7), jade.darkened(0.1))
	# the name board, facing both ways
	var lettering := StandardMaterial3D.new()
	lettering.albedo_texture = load("res://assets/textures/sign_gate.png")
	lettering.emission_enabled = true
	lettering.emission_texture = lettering.albedo_texture
	lettering.emission_energy_multiplier = 0.2
	for side in [-1.0, 1.0]:
		_slab("wood", at, turn, Vector3(0, 8.85, side * 3.2), Vector3(3.9, 1.35, 0.14), Color("#140e0c"), 0.03)
		var board := QuadMesh.new()
		board.size = Vector2(3.7, 1.23)
		board.material = lettering
		var face := Meshes.instance(board, self, at + turn * Vector3(0, 8.85, side * 3.29))
		face.rotation.y = deg_to_rad(rot) + (0.0 if side > 0.0 else PI)
	_roof(at, rot, 9.9, 24.0, 11.0)

## A cliff with a stream pouring over its lip into a foaming pool.
func _waterfall(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 7.0 + at.z * 11.0)
	var rock := Color("#6c6c64")
	for k in 26:
		var x := rng.randf_range(-11.0, 11.0)
		var y := rng.randf_range(0.0, 13.0) * (1.0 - absf(x) / 16.0)
		if absf(x) < 3.0 and y < 12.0:
			continue
		_statics.boulder("rock", at + turn * Vector3(x, y, -2.2 + rng.randf_range(-0.8, 0.6)), Vector3(rng.randf_range(2.0, 3.6), rng.randf_range(1.6, 3.0), 2.0),
			rock.darkened(rng.randf_range(0.0, 0.3)), rng, turn)
	_statics.boulder("rock", at + turn * Vector3(0, 6.0, -3.6), Vector3(6.0, 7.0, 1.6), rock.darkened(0.4), rng, turn)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(5.0, 13.0)
	var flow := ShaderMaterial.new()
	flow.shader = load("res://shaders/falls.gdshader")
	flow.set_shader_parameter("ripple", load("res://assets/textures/water.png"))
	sheet.material = flow
	var mi := Meshes.instance(sheet, self, at + turn * Vector3(0, 6.5, -0.9))
	mi.rotation.y = deg_to_rad(rot)
	for k in 14:
		_statics.boulder("glow", at + turn * Vector3(rng.randf_range(-2.8, 2.8), 0.1, rng.randf_range(-0.6, 0.8)), Vector3(0.45, 0.22, 0.4) * rng.randf_range(0.6, 1.4), Color("#c8dce0"), rng)
	_collider(at + turn * Vector3(0, 5.0, -2.5), Vector3(22.0, 10.0, 3.0), rot)

## A painted lotus column: banded shaft, spreading capital and abacus.
func _column(at: Vector3, rot: float) -> void:
	var stone := Color("#c8b488")
	var gold := Color("#d8a838")
	var teal := Color("#1c807c")
	var lapis := Color("#28448c")
	_statics.tube("stone", [[at, 1.0, 1.0, stone.darkened(0.25)], [at + Vector3(0, 0.35, 0), 0.95, 0.95, stone.darkened(0.15)], [at + Vector3(0, 0.4, 0), 0.62, 0.62, stone],
		[at + Vector3(0, 1.6, 0), 0.72, 0.72, stone], [at + Vector3(0, 6.0, 0), 0.56, 0.56, stone]], 16)
	for band in [[0.9, gold], [1.2, teal], [1.5, gold], [5.2, lapis], [5.45, gold], [5.7, teal]]:
		var y: float = band[0]
		_statics.tube("metal", [[at + Vector3(0, y, 0), 0.74, 0.74, band[1]], [at + Vector3(0, y + 0.18, 0), 0.74, 0.74, band[1]]], 16)
	# the open lotus at the head
	for i in 14:
		var a := TAU * i / 14.0
		var out := Vector3(cos(a), 0, sin(a))
		var root := at + Vector3(0, 5.95, 0) + out * 0.45
		var tip := root + out * 0.75 + Vector3(0, 1.05, 0)
		_statics.tube("metal", [[root, 0.2, 0.08, teal if i % 2 else gold], [(root + tip) * 0.5 + out * 0.08, 0.24, 0.07, teal if i % 2 else gold], [tip, 0.01, 0.01, gold]], 6)
	_statics.tube("stone", [[at + Vector3(0, 6.0, 0), 0.5, 0.5, stone], [at + Vector3(0, 7.1, 0), 0.72, 0.72, stone]], 12)
	_statics.box("stone", at + Vector3(0, 7.3, 0), Vector3(2.0, 0.4, 2.0), stone.darkened(0.1), _turn(rot), 0.06)
	_collider(at + Vector3(0, 3.0, 0), Vector3(1.4, 6.0, 1.4), rot)

## An Obsidian tower: a faceted black shaft, ribbed with violet light.
func _spire(at: Vector3, rot: float, h: float) -> void:
	var turn := _turn(rot)
	var black := Color("#1c1624")
	var glow := Color("#a050ff")
	var w := 0.9 + h * 0.05
	_statics.frustum("metal", at, Vector2(w * 1.35, w * 1.35), Vector2(w * 1.15, w * 1.15), 0.8, black.lightened(0.1), turn)
	_statics.frustum("metal", at + Vector3(0, 0.8, 0), Vector2(w, w), Vector2(w * 0.45, w * 0.45), h - 0.8, black, turn)
	_statics.frustum("metal", at + Vector3(0, h, 0), Vector2(w * 0.55, w * 0.55), Vector2(0.02, 0.02), h * 0.22, black.lightened(0.06), turn)
	for face in 4:
		var side := turn * Basis(Vector3.UP, face * PI * 0.5)
		for k in int(h / 2.2):
			var y := 1.8 + k * 2.2
			var half := lerpf(w, w * 0.45, (y - 0.8) / (h - 0.8))
			_statics.box("glow", at + side * Vector3(0, y, half + 0.01), Vector3(half * 1.1, 0.09, 0.02), glow.darkened(0.15 * (k % 3)), side, 0.0)
		_statics.tube("metal", [[at + side * Vector3(w, 0.8, w), 0.09, 0.09, black.lightened(0.18)], [at + side * Vector3(w * 0.45, h, w * 0.45), 0.05, 0.05, black.lightened(0.18)]], 5)
	_collider(at + Vector3(0, h * 0.5, 0), Vector3(w * 2.0, h, w * 2.0), rot)

## A power pylon carrying a violet charge between insulator discs.
func _pylon(at: Vector3, rot: float) -> void:
	var iron := Color("#3c3844")
	_statics.tube("metal", [[at, 0.55, 0.55, iron], [at + Vector3(0, 0.4, 0), 0.5, 0.5, iron], [at + Vector3(0, 0.45, 0), 0.18, 0.18, iron], [at + Vector3(0, 4.6, 0), 0.14, 0.14, iron]], 10)
	for k in 5:
		var y := 1.6 + k * 0.55
		_statics.tube("metal", [[at + Vector3(0, y, 0), 0.42 - k * 0.04, 0.42 - k * 0.04, Color("#8c8498")], [at + Vector3(0, y + 0.12, 0), 0.34 - k * 0.04, 0.34 - k * 0.04, Color("#6c6478")]], 12)
	_statics.ellipsoid("glow", at + Vector3(0, 4.95, 0), Vector3.ONE * 0.38, Color("#c080ff"))
	_collider(at + Vector3(0, 2.3, 0), Vector3(0.8, 4.6, 0.8), rot)

## Three growth vessels on a plinth: dim glass, a still shape inside each.
func _vats(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var metal := Color("#4c5860")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 13.0 + at.z * 37.0)
	_slab("metal", at, turn, Vector3(0, 0.2, 0), Vector3(6.2, 0.4, 1.9), metal.darkened(0.25), 0.06)
	var glass := Geo.new()
	for k in 3:
		var p: Vector3 = at + turn * Vector3((k - 1) * 2.0, 0, 0)
		var hue: Color = [Color("#50e0b0"), Color("#50c8e0"), Color("#80e0a0")][rng.randi() % 3]
		_statics.tube("metal", [[p + Vector3(0, 0.4, 0), 0.82, 0.82, metal], [p + Vector3(0, 0.75, 0), 0.72, 0.72, metal]], 14)
		_statics.ellipsoid("glow", p + Vector3(0, 0.78, 0), Vector3(0.55, 0.05, 0.55), hue, [0, 0, 0.0], 4, 12)
		_statics.tube("metal", [[p + Vector3(0, 2.9, 0), 0.72, 0.72, metal], [p + Vector3(0, 3.25, 0), 0.6, 0.6, metal.darkened(0.2)], [p + Vector3(0, 3.3, 0), 0.001, 0.001, metal]], 14)
		if rng.randf() < 0.75:
			# some vessels were never filled
			var dark := Color("#1c3430")
			_statics.ellipsoid("default", p + Vector3(0, 2.25, 0), Vector3(0.16, 0.2, 0.16), dark)
			_statics.ellipsoid("default", p + Vector3(0, 1.65, 0), Vector3(0.24, 0.45, 0.18), dark)
			_statics.ellipsoid("default", p + Vector3(0, 1.1, 0), Vector3(0.16, 0.35, 0.14), dark)
		_statics.tube("metal", [[p + Vector3(0, 3.25, 0), 0.09, 0.09, metal], [p + turn * Vector3(0, 4.1, -0.7), 0.09, 0.09, metal]], 7)
		glass.tube("default", [[turn * Vector3((k - 1) * 2.0, 0.75, 0), 0.66, 0.66, hue], [turn * Vector3((k - 1) * 2.0, 2.9, 0), 0.66, 0.66, hue]], 14)
	var pane := Meshes.flat_material(Color(0.45, 0.85, 0.8, 0.22), true)
	Meshes.instance(glass.commit_with(pane), self, at)
	_collider(at + Vector3(0, 1.6, 0), Vector3(6.0, 3.2, 1.6), rot)

## A bank of dials, lamps and levers.
func _console(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var enamel := Color("#566860")
	_slab("paint", at, turn, Vector3(0, 0.55, 0), Vector3(2.6, 1.1, 0.8), enamel, 0.06)
	_slab("paint", at, turn, Vector3(0, 1.3, -0.2), Vector3(2.6, 0.9, 0.35), enamel.lightened(0.08), 0.05, Basis(Vector3.RIGHT, -0.3))
	for k in 6:
		var x := -1.05 + k * 0.42
		_statics.ellipsoid("metal", at + turn * Vector3(x, 1.4, 0.0), Vector3(0.15, 0.15, 0.05), Color("#d8d4c0"))
		_statics.ellipsoid("glow", at + turn * Vector3(x, 1.12, 0.42), Vector3.ONE * 0.05, Color("#ff5030") if k % 3 == 0 else Color("#40ffa0"))
		_statics.tube("metal", [[at + turn * Vector3(x, 1.1, 0.3), 0.025, 0.025, Color("#2c2c30")], [at + turn * Vector3(x, 1.3, 0.5), 0.04, 0.04, Color("#c03028")]], 6)
	_collider(at + Vector3(0, 0.8, 0), Vector3(2.6, 1.6, 0.9), rot)

## A lesser Black Cube, turning slowly above its altar.
func _black_cube(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var stone := Color("#2c2430")
	for step_i in 3:
		var w := 4.6 - step_i * 0.9
		_slab("stone", at, turn, Vector3(0, 0.2 + step_i * 0.4, 0), Vector3(w, 0.4, w), stone.lightened(step_i * 0.05), 0.06)
	_statics.ellipsoid("glow", at + Vector3(0, 1.25, 0), Vector3(0.8, 0.08, 0.8), Color("#a040ff"), [0, 0, 0.0], 4, 16)
	var holder := Node3D.new()
	holder.position = at + Vector3(0, 4.6, 0)
	add_child(holder)
	var g := Geo.new()
	var tip := Basis.from_euler(Vector3(0.6155, 0.0, PI * 0.25))   # balanced on a corner
	g.box("metal", Vector3.ZERO, Vector3.ONE * 2.6, Color("#08060c"), tip, 0.04)
	for x in [-1.32, 1.32]:
		for y in [-1.32, 1.32]:
			g.box("glow", tip * Vector3(x, y, 0), Vector3(0.05, 0.05, 2.66), Color("#b060ff"), tip, 0.0)
			g.box("glow", tip * Vector3(x, 0, y), Vector3(0.05, 2.66, 0.05), Color("#b060ff"), tip, 0.0)
			g.box("glow", tip * Vector3(0, x, y), Vector3(2.66, 0.05, 0.05), Color("#b060ff"), tip, 0.0)
	Meshes.instance(g.commit(), holder)
	_spinners.append(holder)
	_collider(at + Vector3(0, 0.6, 0), Vector3(3.6, 1.2, 3.6), rot)

## A courtyard wall: boulder footing, earth and set stones, and a tiled coping.
func _wall(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var earth := Color("#a08c6c")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 29.0 + at.z * 53.0)
	if theme.get("cavern", false):
		# underground the walls are dressed stone with a painted frieze
		var sand := Color("#a8946c")
		_solid(at, rot, Vector3(0, 1.4, 0), Vector3(10, 2.8, 1.1), sand)
		_slab("stone", at, turn, Vector3(0, 0.25, 0), Vector3(10.2, 0.5, 1.35), sand.darkened(0.25), 0.05)
		_slab("stone", at, turn, Vector3(0, 2.95, 0), Vector3(10.4, 0.3, 1.45), sand.lightened(0.1), 0.06)
		for side in [-1.0, 1.0]:
			_slab("metal", at, turn, Vector3(0, 2.45, side * 0.57), Vector3(10.0, 0.14, 0.04), Color("#d8a838"))
			for k in 20:
				_slab("paint", at, turn, Vector3(-4.75 + k * 0.5, 2.12, side * 0.565), Vector3(0.3, 0.36, 0.03), [Color("#1c807c"), Color("#28448c"), Color("#a84428")][k % 3])
		return
	_solid(at, rot, Vector3(0, 1.4, 0), Vector3(10, 2.8, 1.1), earth.darkened(0.12))
	for side in [-1.0, 1.0]:
		for row in 2:
			var x := -5.0
			while x < 4.8:
				var w := minf(rng.randf_range(0.6, 1.1), 5.0 - x)
				_slab("rock", at, turn, Vector3(x + w * 0.5, 0.24 + row * 0.45, side * 0.57), Vector3(w - 0.05, rng.randf_range(0.38, 0.45), 0.18), Color("#7c766c").darkened(rng.randf_range(0.0, 0.3)), 0.11, Basis(Vector3.BACK, rng.randf_range(-0.09, 0.09)))
				x += w
		# courses of small stones set in the clay above
		for row in 4:
			var x := -4.8 + (row % 2) * 0.3
			while x < 4.6:
				var w := rng.randf_range(0.34, 0.66)
				_slab("stone", at, turn, Vector3(x + w * 0.5, 1.22 + row * 0.36, side * 0.565), Vector3(w - 0.08, 0.2, 0.06), Color("#8c8478").lerp(Color("#6c5c4c"), rng.randf()), 0.02)
				x += w
	# coping: two tiled slopes, ridge and tile ends
	var tile := Color("#383e48")
	for side in [-1.0, 1.0]:
		_slab("tile", at, turn, Vector3(0, 2.95, side * 0.46), Vector3(10.3, 0.1, 1.0), tile, 0.0, Basis(Vector3.RIGHT, side * 0.45))
		for k in 25:
			var x := -4.95 + k * 0.4125
			_statics.tube("tile", [[at + turn * Vector3(x, 3.24, side * 0.06), 0.075, 0.075, tile.lightened(0.08)], [at + turn * Vector3(x, 2.8, side * 0.96), 0.075, 0.075, tile.lightened(0.08)],
				[at + turn * Vector3(x, 2.79, side * 0.98), 0.001, 0.001, tile]], 8)
	_statics.tube("tile", [[at + turn * Vector3(-5.2, 3.27, 0), 0.14, 0.14, tile.darkened(0.15)], [at + turn * Vector3(5.2, 3.27, 0), 0.14, 0.14, tile.darkened(0.15)]], 10)
	for x in [-5.2, 5.2]:
		_statics.ellipsoid("tile", at + turn * Vector3(x, 3.3, 0), Vector3(0.12, 0.14, 0.14), tile.darkened(0.2), [0, 0, 0.0], 6, 10)

## A monumental apartment or ministry block: framed windows on every face, a
## colonnaded entrance, a red banner and the usual clutter on the roof.
func _block(at: Vector3, rot: float, bw: float, bh: float, bd: float) -> void:
	var turn := _turn(rot)
	var sand := _tone("block_color", "#c4b49c")
	var trim := sand.lightened(0.14)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 19.0 + at.z * 71.0)
	_solid(at, rot, Vector3(0, bh * 0.5, 0), Vector3(bw, bh, bd), sand)
	# rusticated plinth, cornice and parapet
	_slab("stone", at, turn, Vector3(0, 0.7, 0), Vector3(bw + 0.5, 1.4, bd + 0.5), Color("#8c8070"), 0.05)
	_slab("plaster", at, turn, Vector3(0, bh + 0.15, 0), Vector3(bw + 1.3, 0.35, bd + 1.3), trim, 0.06)
	_slab("plaster", at, turn, Vector3(0, bh + 0.6, 0), Vector3(bw + 0.8, 0.6, bd + 0.8), sand.darkened(0.2), 0.06)
	var floors := int((bh - 3.0) / 3.0)
	var panes := [Color("#38486c"), Color("#283450"), Color("#5c6c88"), Color("#c8b47c"), Color("#38486c")]
	if theme.has("block_color"):
		panes = [Color("#181020"), Color("#241838"), Color("#181020"), Color("#b070ff"), Color("#181020")]
	# the four faces: [outward yaw, half depth, width]
	for face in [[0.0, bd * 0.5, bw], [PI, bd * 0.5, bw], [PI * 0.5, bw * 0.5, bd], [-PI * 0.5, bw * 0.5, bd]]:
		var side := Basis(Vector3.UP, face[0])
		var out: float = face[1]
		var width: float = face[2]
		var bays := maxi(int((width - 1.6) / 2.1), 1)
		var pitch_ := (width - 1.2) / bays
		for f in floors:
			var y := 4.6 + f * 3.0
			_slab("plaster", at, turn, side * Vector3(0, y - 1.35, out + 0.06), Vector3(width + 0.14, 0.16, 0.14), trim, 0.0, side)
			for b in bays:
				var x := -width * 0.5 + 0.6 + (b + 0.5) * pitch_
				var pane: Color = panes[rng.randi() % panes.size()]
				_slab("metal", at, turn, side * Vector3(x, y, out + 0.02), Vector3(1.15, 1.6, 0.04), pane, 0.0, side)
				_slab("wood", at, turn, side * Vector3(x, y, out + 0.05), Vector3(0.06, 1.6, 0.03), Color("#d8d0bc"), 0.0, side)
				_slab("wood", at, turn, side * Vector3(x, y + 0.3, out + 0.055), Vector3(1.15, 0.06, 0.03), Color("#d8d0bc"), 0.0, side)
				_slab("plaster", at, turn, side * Vector3(x, y - 0.9, out + 0.12), Vector3(1.4, 0.14, 0.24), trim, 0.0, side)
				_slab("plaster", at, turn, side * Vector3(x, y + 0.9, out + 0.08), Vector3(1.32, 0.18, 0.16), sand.darkened(0.12), 0.0, side)
				if f > 0 and f % 2 == 1 and b % 3 == 1:
					# an iron balcony, sometimes with washing hung out
					_slab("plaster", at, turn, side * Vector3(x, y - 0.95, out + 0.45), Vector3(1.7, 0.12, 0.8), trim, 0.0, side)
					_slab("metal", at, turn, side * Vector3(x, y - 0.25, out + 0.82), Vector3(1.7, 0.06, 0.06), Color("#3c3c40"), 0.0, side)
					for k in 7:
						_slab("metal", at, turn, side * Vector3(x - 0.78 + k * 0.26, y - 0.57, out + 0.82), Vector3(0.035, 0.65, 0.035), Color("#3c3c40"), 0.0, side)
					if rng.randf() < 0.5:
						_slab("cloth", at, turn, side * Vector3(x - 0.3, y - 0.5, out + 0.86), Vector3(0.5, 0.55, 0.02), [Color("#d8d4c8"), Color("#8c3c2c"), Color("#4c6c8c")][rng.randi() % 3], 0.0, side)
		# pilasters between bays, and a drainpipe at one corner
		for b in bays + 1:
			var x := -width * 0.5 + 0.6 + b * pitch_
			_slab("plaster", at, turn, side * Vector3(x, bh * 0.5 + 0.7, out + 0.1), Vector3(0.22, bh - 1.4, 0.16), sand.lightened(0.06), 0.0, side)
		_statics.tube("metal", [[at + turn * (side * Vector3(width * 0.5 - 0.25, bh, out + 0.2)), 0.08, 0.08, Color("#54504c")], [at + turn * (side * Vector3(width * 0.5 - 0.25, 0.2, out + 0.2)), 0.08, 0.08, Color("#54504c")]], 6)
	# entrance: steps, double doors, canopy on columns
	for k in 3:
		_slab("stone", at, turn, Vector3(0, 0.1 + k * 0.18, bd * 0.5 + 1.9 - k * 0.4), Vector3(5.4 - k * 0.4, 0.2, 1.2), Color("#9c9080"), 0.03)
	for x in [-0.68, 0.68]:
		_slab("wood", at, turn, Vector3(x, 1.85, bd * 0.5 + 0.3), Vector3(1.28, 2.5, 0.1), Color("#4a2c18"), 0.02)
		_slab("metal", at, turn, Vector3(x * 0.2, 1.8, bd * 0.5 + 0.38), Vector3(0.07, 0.5, 0.07), Color("#c8a048"), 0.02)
	for k in 6:
		_with("stone", at, rot, "cyl", Vector3(-bw * 0.4 + k * bw * 0.16, 1.75, bd * 0.5 + 1.3), Vector3(0.3, 2.9, 12), sand.lightened(0.18))
	_slab("plaster", at, turn, Vector3(0, 3.3, bd * 0.5 + 0.8), Vector3(bw * 0.92, 0.45, 1.8), trim, 0.06)
	# whose banner hangs here; "" for none
	var flag := str(theme.get("flag", "#b01818"))
	if flag != "":
		_slab("cloth", at, turn, Vector3(bw * 0.25, bh * 0.55, bd * 0.5 + 0.34), Vector3(2.4, bh * 0.6, 0.08), Color(flag))
		_statics.star("paint", at + turn * Vector3(bw * 0.25, bh * 0.77, bd * 0.5 + 0.39), 0.75, Color("#e8c048"), turn)
	# roof: stair house with its emblem, water tanks, vents and aerials
	_slab("plaster", at, turn, Vector3(0, bh + 2.0, 0), Vector3(bw * 0.4, 2.3, bd * 0.5), sand.darkened(0.1), 0.06)
	if flag != "":
		_statics.star("paint", at + turn * Vector3(0, bh + 2.2, bd * 0.25 + 0.03), 0.8, Color(flag).lightened(0.15), turn)
	for x in [-bw * 0.36, bw * 0.34]:
		for leg in [-0.5, 0.5]:
			_slab("metal", at, turn, Vector3(x + leg, bh + 1.3, 0), Vector3(0.12, 0.8, 1.0), Color("#3c3c40"))
		_with("metal", at, rot, "cyl", Vector3(x, bh + 2.45, 0), Vector3(0.85, 1.6, 12), Color("#7c6c58"))
		_with("metal", at, rot, "cone", Vector3(x, bh + 3.5, 0), Vector3(0.95, 0.5, 12), Color("#54483c"))
	for k in 4:
		_slab("metal", at, turn, Vector3(rng.randf_range(-bw * 0.28, bw * 0.28), bh + 1.15, rng.randf_range(bd * 0.3, bd * 0.42) * (1.0 if k % 2 else -1.0)), Vector3(0.6, 0.5, 0.6), Color("#6c6c70"), 0.06)
	for x in [-bw * 0.12, bw * 0.14]:
		_statics.tube("metal", [[at + turn * Vector3(x, bh + 3.1, 0), 0.05, 0.05, Color("#2c2c30")], [at + turn * Vector3(x, bh + 7.0, 0), 0.02, 0.02, Color("#2c2c30")]], 5)
		for y in [5.2, 6.0]:
			_slab("metal", at, turn, Vector3(x, bh + y, 0), Vector3(0.9, 0.04, 0.04), Color("#2c2c30"))

# -------------------------------------------------------------------- props

## A pole with a crossbar and a hanging cloth that stirs in the wind.
func _banner(at: Vector3, rot: float, side: int) -> void:
	var turn := _turn(rot)
	var brass := Color("#b09850")
	_statics.tube("metal", [[at, 0.16, 0.16, Color("#5c5440")], [at + Vector3(0, 0.5, 0), 0.11, 0.11, brass], [at + Vector3(0, 8.0, 0), 0.08, 0.08, brass]], 8)
	_statics.ellipsoid("metal", at + Vector3(0, 8.14, 0), Vector3(0.14, 0.18, 0.14), brass)
	_statics.tube("metal", [[at + Vector3(0, 7.8, 0), 0.05, 0.05, brass], [at + turn * Vector3(2.0, 7.8, 0), 0.05, 0.05, brass]], 7)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.8, 3.2)
	sheet.subdivide_width = 10
	sheet.subdivide_depth = 6
	var cloth := ShaderMaterial.new()
	cloth.shader = load("res://shaders/flag.gdshader")
	cloth.set_shader_parameter("cloth", Color("#a01c1c") if side == 0 else Color("#46288c"))
	sheet.material = cloth
	var flag := Meshes.instance(sheet, self, at + turn * Vector3(1.0, 6.18, 0))
	flag.rotation.y = deg_to_rad(rot)

## A weathered outcrop: a split boulder with smaller blocks and scree about it.
func _rock(at: Vector3, rot: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 23.0 + at.z * 61.0)
	var snow: bool = theme.get("snow", false)
	var grey := Color("#746e68")
	var yaw := rng.randf() * TAU
	for part in [[Vector3(0, 0.55, 0), Vector3(1.35, 1.05, 1.15)], [Vector3(0.95, 0.25, 0.35), Vector3(0.75, 0.6, 0.7)], [Vector3(-0.85, 0.15, -0.5), Vector3(0.6, 0.5, 0.65)]]:
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)))
		var p: Vector3 = at + Basis(Vector3.UP, yaw) * (part[0] as Vector3)
		var r: Vector3 = part[1]
		_statics.boulder("rock", p, r, grey, rng, turn)
		if snow:
			_statics.boulder("plaster", p + Vector3(0, r.y * 0.72, 0), Vector3(r.x * 0.72, r.y * 0.3, r.z * 0.72), Color("#e8eef8"), rng, turn)
	for k in 7:
		var a := rng.randf() * TAU
		var q := at + Vector3(cos(a) * rng.randf_range(1.5, 2.3), 0.05, sin(a) * rng.randf_range(1.5, 2.3))
		_statics.boulder("rock", q, Vector3(0.22, 0.14, 0.18) * rng.randf_range(0.6, 1.5), grey.darkened(0.15), rng)
	_collider(at + Vector3(0, 0.7, 0), Vector3(2.8, 1.6, 2.4), rot)

## Twiggy shrubs of leaf cards.
func _bush(at: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 31.0 + at.z * 17.0)
	var leaf := Color("#5c7438").lerp(Color("#948030"), rng.randf())
	if theme.get("snow", false):
		leaf = Color("#8c948c")
	for k in 5:
		var a := TAU * k / 5.0 + rng.randf()
		var tip := at + Vector3(cos(a) * 0.55, rng.randf_range(0.45, 0.85), sin(a) * 0.55)
		_statics.tube("wood", [[at, 0.035, 0.035, Color("#3c2c1c")], [tip, 0.008, 0.008, Color("#3c2c1c")]], 4)
	for k in 14:
		var c := at + Vector3(rng.randf_range(-0.65, 0.65), rng.randf_range(0.2, 0.75), rng.randf_range(-0.65, 0.65))
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.8, 0.8), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)))
		var h := rng.randf_range(0.28, 0.45)
		_statics.card("leafcard", [c + turn * Vector3(-h, -h, 0), c + turn * Vector3(h, -h, 0), c + turn * Vector3(h, h, 0), c + turn * Vector3(-h, h, 0)],
			(c - at).normalized().lerp(Vector3.UP, 0.6).normalized(), leaf.darkened(rng.randf_range(0.0, 0.35)))

## Fuel drums with rolled hoops, recessed lids and filler caps.
func _barrels(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var olive := Color("#5c6448")
	var rust := Color("#8c4c2c")
	for spot in [Vector3(0, 0, 0), Vector3(0.84, 0, 0.15), Vector3(0.36, 0, -0.74)]:
		var p: Vector3 = at + turn * spot
		var c := olive.lerp(rust, absf(sin(spot.x * 7.0 + at.x)))
		var rings: Array = []
		for r in [[0.0, 0.37], [0.04, 0.41], [0.09, 0.385], [0.36, 0.385], [0.4, 0.42], [0.45, 0.385], [0.76, 0.385], [0.8, 0.42], [0.85, 0.385], [1.11, 0.385], [1.16, 0.41], [1.2, 0.39]]:
			rings.append([p + Vector3(0, r[0], 0), r[1], r[1], c.darkened(0.3) if r[1] > 0.4 else c])
		_statics.tube("paint", rings, 16)
		_statics.tube("metal", [[p + Vector3(0, 1.165, 0), 0.35, 0.35, c.darkened(0.25)], [p + Vector3(0, 1.175, 0), 0.35, 0.35, c.darkened(0.25)]], 16)
		_statics.tube("metal", [[p + turn * Vector3(0.2, 1.17, 0.08), 0.06, 0.06, Color("#3c3c38")], [p + turn * Vector3(0.2, 1.22, 0.08), 0.05, 0.05, Color("#3c3c38")]], 8)
		_statics.box("paint", p + turn * Vector3(0, 0.6, 0.386), Vector3(0.3, 0.18, 0.012), Color("#d8b830"), turn, 0.0)
	_collider(at + turn * Vector3(0.35, 0.6, -0.15), Vector3(1.7, 1.2, 1.5), rot)

## A lattice mast carrying a turning, ribbed dish.
func _radar(at: Vector3, rot: float) -> void:
	var steel := Color("#7c848c")
	var dark := Color("#3c4046")
	_solid(at, rot, Vector3(0, 0.2, 0), Vector3(2.6, 0.4, 2.6), Color("#8a8478"), false)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_statics.tube("metal", [[at + Vector3(corner.x * 0.8, 0.3, corner.y * 0.8), 0.07, 0.07, steel], [at + Vector3(corner.x * 0.3, 8.0, corner.y * 0.3), 0.055, 0.055, steel]], 6)
	var ring := func(y: float) -> Array:
		var w := lerpf(0.8, 0.3, y / 8.0)
		return [at + Vector3(-w, y, -w), at + Vector3(w, y, -w), at + Vector3(w, y, w), at + Vector3(-w, y, w)]
	for level in 6:
		var low: Array = ring.call(0.4 + level * 1.26)
		var high: Array = ring.call(0.4 + (level + 1) * 1.26)
		for i in 4:
			var j := (i + 1) % 4
			_statics.tube("metal", [[low[i], 0.028, 0.028, dark], [high[j], 0.028, 0.028, dark]], 4)
			_statics.tube("metal", [[high[i], 0.03, 0.03, dark], [high[j], 0.03, 0.03, dark]], 4)
	_statics.box("paint", at + Vector3(0, 8.15, 0), Vector3(1.0, 0.3, 1.0), dark, Basis.IDENTITY, 0.05)
	_collider(at + Vector3(0, 4.0, 0), Vector3(1.4, 8.0, 1.4), rot)
	var dish := Node3D.new()
	dish.position = at + Vector3(0, 8.9, 0)
	_holder.add_child(dish)
	var g := Geo.new()
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(70))
	var bowl := func(r: float, a: float) -> Vector3:
		return tilt * Vector3(cos(a) * r, r * r * 0.13, sin(a) * r) + Vector3(0, 0.4, 0)
	for i in 20:
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		for k in 4:
			var r0 := 0.1 + k * 0.65
			var r1 := r0 + 0.65
			g.card("metal", [bowl.call(r0, a), bowl.call(r0, b), bowl.call(r1, b), bowl.call(r1, a)], tilt.y, steel.lightened(0.2 if i % 2 else 0.12))
			g.card("metal", [bowl.call(r1, a), bowl.call(r1, b), bowl.call(r0, b), bowl.call(r0, a)], -tilt.y, steel.darkened(0.2))
		g.tube("metal", [[bowl.call(2.7, a), 0.045, 0.045, dark], [bowl.call(2.7, b), 0.045, 0.045, dark]], 5)
	var focus: Vector3 = tilt * Vector3(0, 2.1, 0) + Vector3(0, 0.4, 0)
	for k in 3:
		g.tube("metal", [[bowl.call(2.5, TAU * k / 3.0), 0.03, 0.03, dark], [focus, 0.03, 0.03, dark]], 5)
	g.ellipsoid("paint", focus, Vector3.ONE * 0.16, Color("#c02828"))
	g.tube("metal", [[Vector3(0, -0.6, 0), 0.22, 0.22, dark], [bowl.call(0.0, 0.0), 0.12, 0.12, dark]], 8)
	Meshes.instance(g.commit(), dish)
	_spinners.append(dish)

# ------------------------------------------------------ ruins and monuments

func _turn(rot: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(rot))

## A faceted crystal; `broken` ones end in a jagged slope.
func _crystal(base: Vector3, radius: float, height: float, color: Color, broken := false, lean := Vector3.ZERO) -> void:
	var top := base + Vector3(0, height, 0) + lean
	var rings: Array = [[base, radius * 1.1, radius * 1.1, color.darkened(0.3)], [base.lerp(top, 0.18), radius, radius, color], [base.lerp(top, 0.8), radius * 0.86, radius * 0.86, color.lightened(0.2)]]
	if broken:
		rings[2] = [base.lerp(top, 0.8), radius * 0.9, radius * 0.9, color]
		rings.append([top, radius * 0.45, radius * 0.45, color.lightened(0.45)])
	else:
		rings.append([top, 0.01, 0.01, Color.WHITE])
	_statics.tube("metal", rings, 6, 0.3 if broken else 0.0)

## Fallen blocks and slabs strewn about a ruin. Scenery only.
func _fallen(at: Vector3, spread: float, count: int, color: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 19.0 + at.z * 83.0)
	for i in count:
		var a := rng.randf() * TAU
		var p := at + Vector3(cos(a), 0, sin(a)) * rng.randf_range(spread * 0.45, spread)
		p.y = height_at(p.x, p.z) + 0.08
		var s := Vector3(rng.randf_range(0.25, 1.1), rng.randf_range(0.12, 0.35), rng.randf_range(0.2, 0.7))
		_statics.box("rock", p, s, color.darkened(rng.randf_range(0.0, 0.35)), Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))), 0.06)

## A Martian monolith: stepped footing, worn tapering shaft and bands of script.
func _obelisk(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var stone := Color("#2c2634")
	var script := Color("#c060ff")
	for step_i in 3:
		var w := 1.5 - step_i * 0.24
		_statics.box("stone", at + Vector3(0, 0.12 + step_i * 0.22, 0), Vector3(w * 2.0, 0.24, w * 2.0), Color("#5c545c").darkened(step_i * 0.12), turn, 0.05)
	_statics.frustum("stone", at + Vector3(0, 0.6, 0), Vector2(0.78, 0.78), Vector2(0.5, 0.5), 5.4, stone, turn)
	_statics.frustum("metal", at + Vector3(0, 6.0, 0), Vector2(0.56, 0.56), Vector2(0.62, 0.62), 0.18, Color("#8c6c34"), turn)
	_statics.frustum("stone", at + Vector3(0, 6.18, 0), Vector2(0.52, 0.52), Vector2(0.02, 0.02), 1.1, stone.darkened(0.2), turn)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 7.0 + at.z * 3.0)
	# columns of glyphs cut into each face
	for face in 4:
		var side := turn * Basis(Vector3.UP, face * PI * 0.5)
		for row in 13:
			var y := 1.15 + row * 0.36
			var half := lerpf(0.78, 0.5, (y - 0.6) / 5.4)
			for k in rng.randi_range(2, 3):
				var x := -0.24 + k * 0.22 + rng.randf_range(-0.04, 0.04)
				var mark := Vector3(rng.randf_range(0.05, 0.14), rng.randf_range(0.04, 0.2), 0.02)
				_statics.box("glow" if rng.randf() < 0.55 else "metal", at + side * Vector3(x, y, half + 0.004), mark, script.darkened(rng.randf_range(0.0, 0.45)), side)
	_fallen(at, 2.6, 9, Color("#4c444c"))
	_collider(at + Vector3(0, 3.0, 0), Vector3(1.6, 6.0, 1.6), rot)

## The abandoned research works: a ribbed vault of rusting plate, tanks, pipes
## and a row of dim windows.
func _lab(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var plate := Color("#646a70")
	var rust := Color("#80543c")
	_solid(at, rot, Vector3(0, 0.3, 0), Vector3(9.2, 0.6, 6.2), Color("#6c685e"), false)
	_solid(at, rot, Vector3(0, 1.4, 0), Vector3(9, 2.0, 6), plate.darkened(0.15))
	for k in 7:
		var a := deg_to_rad(12.0 + k * 26.0)
		var b := deg_to_rad(38.0 + k * 26.0)
		if k == 6:
			break
		var p := Vector2(cos(a) * 3.0, sin(a) * 2.2)
		var q := Vector2(cos(b) * 3.0, sin(b) * 2.2)
		var mid := (p + q) * 0.5
		var c := rust if k in [1, 4] else plate.darkened(0.05 * (k % 3))
		_statics.box("paint", at + turn * Vector3(0, 2.3 + mid.y, mid.x), Vector3(9.0, 0.1, p.distance_to(q) + 0.06), c, turn * Basis(Vector3.RIGHT, -(q - p).angle() + PI), 0.02)
		for rib in 5:
			_statics.box("metal", at + turn * Vector3(-4.4 + rib * 2.2, 2.34 + mid.y, mid.x), Vector3(0.16, 0.14, p.distance_to(q) + 0.1), Color("#34383c"), turn * Basis(Vector3.RIGHT, -(q - p).angle() + PI), 0.02)
	for x in [-4.45, 4.45]:
		for h in [0.4, 1.0, 1.6]:
			var w := 2.9 * sqrt(1.0 - pow(h / 2.25, 2.0))
			_statics.box("paint", at + turn * Vector3(x, 2.3 + h, 0), Vector3(0.08, 0.62, w * 2.0), plate.darkened(0.3), turn, 0.02)
	for k in 6:
		var lit := k in [1, 4]
		_part(at, rot, "box", Vector3(-3.4 + k * 1.36, 1.75, 3.02), Vector3(0.9, 0.65, 0.06), Color("#20282c"))
		_with("glow" if lit else "metal", at, rot, "box", Vector3(-3.4 + k * 1.36, 1.75, 3.05), Vector3(0.74, 0.5, 0.04), Color("#70e8b0") if lit else Color("#48585c"))
		_part(at, rot, "box", Vector3(-3.4 + k * 1.36, 1.75, 3.08), Vector3(0.05, 0.56, 0.03), Color("#20282c"))
	_part(at, rot, "box", Vector3(0, 1.3, -3.03), Vector3(1.5, 1.9, 0.08), Color("#302820"))
	for x in [-3.2, 3.2]:
		_with("paint", at, rot, "cyl", Vector3(x, 1.7, -3.7), Vector3(0.62, 2.8, 12), rust)
		_with("metal", at, rot, "ball", Vector3(x, 3.1, -3.7), Vector3(0.62, 0.35, 0), rust.darkened(0.2))
		_statics.tube("metal", [[at + turn * Vector3(x, 3.3, -3.7), 0.11, 0.11, plate], [at + turn * Vector3(x, 4.3, -3.0), 0.11, 0.11, plate], [at + turn * Vector3(x * 0.6, 4.5, -1.6), 0.11, 0.11, plate]], 8)
	_part(at, rot, "cyl", Vector3(2.4, 5.0, -0.6), Vector3(0.3, 2.2, 10), rust.darkened(0.25))
	_part(at, rot, "cyl", Vector3(2.4, 6.15, -0.6), Vector3(0.4, 0.18, 10), Color("#34383c"))

## Vaelith's forgotten sanctuary: seven crystal pylons, some broken, round an
## inlaid floor and a stone that still hangs in the air.
func _sanctuary(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var pale := Color("#d4d8e0")
	var ice := Color("#8cc8f0")
	_statics.tube("stone", [[at, 5.4, 5.4, pale.darkened(0.2)], [at + Vector3(0, 0.25, 0), 5.3, 5.3, pale], [at + Vector3(0, 0.3, 0), 5.0, 5.0, pale.darkened(0.08)]], 21)
	for i in 7:
		var a := TAU * i / 7.0
		var b := TAU * (i + 3) / 7.0
		var from := at + turn * Vector3(cos(a) * 3.6, 0.33, sin(a) * 3.6)
		var to := at + turn * Vector3(cos(b) * 3.6, 0.33, sin(b) * 3.6)
		_statics.tube("glow", [[from, 0.06, 0.012, ice.darkened(0.2)], [to, 0.06, 0.012, ice.darkened(0.2)]], 4)
		var p := turn * Vector3(cos(a) * 4.0, 0, sin(a) * 4.0)
		var broken := i in [2, 5]
		_crystal(at + p + Vector3(0, 0.3, 0), 0.48, 2.4 if broken else 5.4, ice, broken, -p.normalized() * (0.1 if broken else 0.35))
		for k in 2:
			_crystal(at + p + turn * Vector3(0.6 - k * 1.1, 0.25, 0.35), 0.16, 1.0 + k * 0.4, ice.lightened(0.15), false, Vector3(0.25 - k * 0.5, 0, 0.2))
		_collider(at + p + Vector3(0, 2.4, 0), Vector3(0.8, 4.2, 0.8), rot)
	_crystal(at + Vector3(0, 2.6, 0), 0.55, 1.3, ice.lightened(0.3))
	_statics.tube("metal", [[at + Vector3(0, 2.6, 0), 0.55, 0.55, ice], [at + Vector3(0, 1.7, 0), 0.01, 0.01, Color.WHITE]], 6)
	_fallen(at, 7.0, 14, pale)

## The Seven Star Temple: a stepped crystal pavilion beneath a tiered spire.
func _temple(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var pale := Color("#c8ccda")
	var ice := Color("#a0d0f4")
	var gold := Color("#d8b458")
	for step_i in 3:
		var w := 5.1 - step_i * 0.3
		_statics.box("stone", at + Vector3(0, 0.1 + step_i * 0.18, 0), Vector3(w * 2.0, 0.2, w * 2.0), pale.darkened(0.2 - step_i * 0.08), turn, 0.04)
	for px in [-3.2, 3.2]:
		for pz in [-3.2, 3.2]:
			var foot := at + turn * Vector3(px, 0, pz)
			_statics.frustum("stone", foot + Vector3(0, 0.55, 0), Vector2(0.7, 0.7), Vector2(0.55, 0.55), 0.4, pale, turn)
			_crystal_column(foot + Vector3(0, 0.95, 0), 0.36, 3.9, ice)
			_statics.frustum("metal", foot + Vector3(0, 4.85, 0), Vector2(0.42, 0.42), Vector2(0.64, 0.64), 0.35, gold, turn)
			_collider(at + turn * Vector3(px, 2.8, pz), Vector3(0.9, 4.4, 0.9), rot)
	_statics.box("stone", at + Vector3(0, 5.45, 0), Vector3(8.2, 0.5, 8.2), pale, turn, 0.06)
	_statics.box("metal", at + Vector3(0, 5.72, 0), Vector3(8.6, 0.12, 8.6), gold, turn, 0.04)
	var y := 5.78
	for tier in 3:
		var w := 3.7 - tier * 1.05
		_statics.frustum("metal", at + Vector3(0, y, 0), Vector2(w, w), Vector2(w * 0.55, w * 0.55), 0.95, ice.darkened(0.15 - tier * 0.1), turn)
		_statics.box("metal", at + Vector3(0, y + 1.0, 0), Vector3(w * 1.2, 0.12, w * 1.2), gold, turn, 0.03)
		y += 1.06
	_crystal(at + Vector3(0, y, 0), 0.4, 2.2, ice.lightened(0.3))
	for i in 7:
		var a := TAU * i / 7.0
		_statics.ellipsoid("glow", at + turn * Vector3(cos(a) * 2.2, 3.9 + sin(i * 2.0) * 0.2, sin(a) * 2.2), Vector3.ONE * 0.14, Color("#fff0c0"), [0, 0, 0.0], 5, 8)

func _crystal_column(base: Vector3, radius: float, height: float, color: Color) -> void:
	_statics.tube("metal", [[base, radius * 1.2, radius * 1.2, color.darkened(0.25)], [base + Vector3(0, height * 0.5, 0), radius, radius, color.lightened(0.1)],
		[base + Vector3(0, height, 0), radius * 1.15, radius * 1.15, color]], 6)

## The Emerald Watch: an obelisk of the Commonwealth on a lotus footing.
func _emerald(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var stone := Color("#d8d0b8")
	var green := Color("#12885a")
	var gold := Color("#e0b448")
	_solid(at, rot, Vector3(0, 0.3, 0), Vector3(4.2, 0.6, 4.2), stone.darkened(0.12), false)
	_solid(at, rot, Vector3(0, 0.9, 0), Vector3(3.2, 0.6, 3.2), stone, false)
	for i in 14:
		var a := TAU * i / 14.0
		var out := turn * Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP) * 0.3
		var root := at + Vector3(0, 1.2, 0) + out * 0.85
		var tip := root + out * 0.75 + Vector3(0, 0.55, 0)
		_statics.tube("stone", [[root, 0.3, 0.1, gold if i % 2 else stone], [(root + tip) * 0.5, 0.24, 0.07, stone], [tip, 0.01, 0.01, gold]], 6)
	_statics.frustum("metal", at + Vector3(0, 1.2, 0), Vector2(0.9, 0.9), Vector2(0.55, 0.55), 7.4, green, turn)
	for k in 4:
		var y := 2.4 + k * 1.6
		var w := lerpf(0.92, 0.57, (y - 1.2) / 7.4)
		_statics.box("metal", at + Vector3(0, y, 0), Vector3(w * 2.0, 0.12, w * 2.0), gold, turn, 0.02)
		for face in 4:
			var b := turn * Basis(Vector3.UP, face * PI * 0.5)
			_statics.ellipsoid("glow", at + Vector3(0, y + 0.55, 0) + b * Vector3(0, 0, w - 0.02), Vector3(0.11, 0.17, 0.11), Color("#60ffb0"), [0, 0, 0.0], 5, 8)
	_statics.frustum("metal", at + Vector3(0, 8.6, 0), Vector2(0.55, 0.55), Vector2(0.02, 0.02), 1.2, gold, turn)
	_statics.tube("metal", [[at + Vector3(0, 10.55, 0) - turn * Vector3(0, 0, 0.09), 0.95, 0.95, gold], [at + Vector3(0, 10.55, 0) + turn * Vector3(0, 0, 0.09), 0.95, 0.95, gold]], 24)
	for side in [-1.0, 1.0]:
		_statics.tube("metal", [[at + turn * Vector3(side * 0.3, 9.7, 0), 0.1, 0.1, gold], [at + turn * Vector3(side * 1.3, 10.5, 0), 0.08, 0.08, gold], [at + turn * Vector3(side * 0.75, 11.7, 0), 0.02, 0.02, gold]], 8)
	_collider(at + Vector3(0, 0.6, 0), Vector3(4, 1.2, 4), rot)

## A stone or bronze figure made from a soldier model, set wholly in one material.
func _figure(look: Dictionary, at: Vector3, yaw: float, scale_by: float, surface: Color, class_id: String, pose: String) -> SoldierModel:
	var model := SoldierModel.new()
	model.flat = false
	add_child(model)
	model.setup(str(look.key), look.colors, look.helmet, class_id, str(look.look), int(look.get("variant", 0)))
	if pose == "raise":
		model.animate(0.0, Vector3.ZERO, 0.95, false, -1.0, false)
	else:
		model.bless()
	var mat := Meshes.flat_material(surface)
	mat.albedo_texture = load("res://assets/textures/grime.png")
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 1.4
	if not DB.ps2():
		mat.roughness = 0.6
		mat.metallic = 0.3
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or mi == model._blob:
			continue
		mi.material_override = mat
		mi.visibility_range_end = 0.0 if mi.visibility_range_begin <= 0.0 else mi.visibility_range_end
		if mi.visibility_range_begin > 0.0:
			mi.visible = false
	if model._blob:
		model._blob.visible = false
	model.position = at
	model.rotation.y = yaw
	model.scale = Vector3.ONE * scale_by
	return model

## A colossus of the Oceanic Age: a Martian explorer, not a warlord, holding an
## instrument. Figures alternate between a farming tool and a star disc.
func _colossus(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var stone := Color("#9c8c78")
	_solid(at, rot, Vector3(0, 0.5, 0), Vector3(3.4, 1.0, 3.4), stone.darkened(0.3))
	_solid(at, rot, Vector3(0, 1.2, 0), Vector3(2.6, 0.4, 2.6), stone.darkened(0.15), false)
	var look := {"key": "kharzathi", "colors": DB.factions.kharzathi.colors, "helmet": "reptile", "look": "kharzathi"}
	_figure(look, at + Vector3(0, 1.4, 0), deg_to_rad(rot), 3.1, stone, "rifleman", "bless")
	var disc := int(absf(at.x)) % 2 == 0
	var hand := at + turn * Vector3(1.55, 0, -0.45)
	_statics.tube("rock", [[hand + Vector3(0, 1.4, 0), 0.11, 0.11, stone], [hand + Vector3(0, 7.2, 0), 0.09, 0.09, stone]], 8)
	if disc:
		for k in 12:
			var a := TAU * k / 12.0
			var b := TAU * (k + 1) / 12.0
			_statics.tube("rock", [[hand + turn * Vector3(cos(a) * 0.75, 8.0 + sin(a) * 0.75, 0), 0.09, 0.09, stone], [hand + turn * Vector3(cos(b) * 0.75, 8.0 + sin(b) * 0.75, 0), 0.09, 0.09, stone]], 6)
		_statics.ellipsoid("glow", hand + Vector3(0, 8.0, 0), Vector3.ONE * 0.18, Color("#c060ff"))
	else:
		for k in 5:
			var x := -0.6 + k * 0.3
			_statics.tube("rock", [[hand + Vector3(0, 6.9, 0), 0.08, 0.08, stone], [hand + turn * Vector3(x, 7.45, 0), 0.07, 0.07, stone], [hand + turn * Vector3(x, 8.2, 0), 0.01, 0.01, stone]], 6)
	_fallen(at, 4.0, 10, stone)

## The Atomic Dawn: a stepped plinth with bronze figures of the trades beneath a
## fluted column and the orbiting atom.
func _monument(at: Vector3, rot: float) -> void:
	var turn := _turn(rot)
	var granite := Color("#d8d0c0")
	var bronze := Color("#8c6c38")
	_solid(at, rot, Vector3(0, 0.4, 0), Vector3(7, 0.8, 7), granite.darkened(0.2))
	_solid(at, rot, Vector3(0, 1.2, 0), Vector3(5.6, 0.8, 5.6), granite.darkened(0.08), false)
	_statics.frustum("stone", at + Vector3(0, 1.6, 0), Vector2(1.7, 1.7), Vector2(1.35, 1.35), 2.2, granite, turn)
	_statics.box("stone", at + Vector3(0, 3.95, 0), Vector3(3.2, 0.3, 3.2), granite.darkened(0.1), turn, 0.05)
	_statics.frustum("stone", at + Vector3(0, 4.1, 0), Vector2(0.95, 0.95), Vector2(0.55, 0.55), 12.4, granite, turn)
	for face in 4:
		var b := turn * Basis(Vector3.UP, face * PI * 0.5)
		for x in [-0.32, 0.0, 0.32]:
			_statics.tube("stone", [[at + Vector3(0, 4.3, 0) + b * Vector3(x, 0, 0.93), 0.09, 0.09, granite.darkened(0.12)], [at + Vector3(0, 16.2, 0) + b * Vector3(x * 0.55, 0, 0.56), 0.05, 0.05, granite.darkened(0.12)]], 6)
		_statics.box("metal", at + Vector3(0, 2.7, 0) + b * Vector3(0, 0, 1.56), Vector3(1.9, 1.3, 0.08), bronze, b, 0.03)
		for k in 7:
			var a := PI * (0.12 + k * 0.127)
			_statics.tube("metal", [[at + Vector3(0, 2.3, 0) + b * Vector3(0, 0, 1.62), 0.05, 0.02, Color("#e0b448")], [at + Vector3(0, 2.3, 0) + b * Vector3(cos(a) * 0.85, sin(a) * 0.85, 1.62), 0.01, 0.01, Color("#e0b448")]], 4)
	_statics.frustum("metal", at + Vector3(0, 16.5, 0), Vector2(0.75, 0.75), Vector2(0.95, 0.95), 0.4, Color("#c89838"), turn)
	_statics.frustum("metal", at + Vector3(0, 16.9, 0), Vector2(0.8, 0.8), Vector2(0.02, 0.02), 2.2, Color("#e8b848"), turn)
	var kpa := {"key": "kpa", "colors": DB.factions.kpa.colors, "helmet": "steel", "look": "kpa"}
	var spots := [[Vector3(0, 1.6, 2.25), PI, "rifleman", 0], [Vector3(2.25, 1.6, 0), -PI * 0.5, "engineer", 1], [Vector3(-2.25, 1.6, 0), PI * 0.5, "support", 2]]
	for spot in spots:
		kpa.variant = spot[3]
		_figure(kpa, at + turn * (spot[0] as Vector3), float(spot[1]) + deg_to_rad(rot), 1.55, bronze, str(spot[2]), "raise")
	var holder := Node3D.new()
	holder.position = at + Vector3(0, 22.0, 0)
	add_child(holder)
	var orbit := Geo.new()
	orbit.ellipsoid("glow", Vector3.ZERO, Vector3.ONE, Color("#ff5030"))
	for tilt in [0.0, 60.0, -60.0]:
		var b := Basis.from_euler(Vector3(0, 0, deg_to_rad(tilt)))
		for k in 36:
			var a := TAU * k / 36.0
			var c := TAU * (k + 1) / 36.0
			orbit.tube("glow", [[b * Vector3(cos(a) * 3.6, 0, sin(a) * 3.6), 0.06, 0.06, Color("#ffd860")], [b * Vector3(cos(c) * 3.6, 0, sin(c) * 3.6), 0.06, 0.06, Color("#ffd860")]], 5)
		orbit.ellipsoid("glow", b * Vector3(3.6, 0, 0), Vector3.ONE * 0.26, Color("#fff0b0"))
	Meshes.instance(orbit.commit(), holder)
	_rings.append(holder)

## Flat battle area, rolling hills near the border and any hills the map lists
## as [x, z, radius, height].
func height_at(x: float, z: float) -> float:
	var half := size * 0.5
	var edge := maxf(absf(x), absf(z))
	var t := clampf((edge - (half - 16.0)) / 16.0, 0.0, 1.0)
	var y := t * t * (11.0 + 4.0 * sin(x * 0.09) * cos(z * 0.07))
	for h in data.get("hills", []):
		var d := Vector2(x - float(h[0]), z - float(h[1])).length()
		if d < float(h[2]):
			y += float(h[3]) * (0.5 + 0.5 * cos(PI * d / float(h[2])))
	return y

func _tone(key: String, fallback: String) -> Color:
	return Color(str(theme.get(key, fallback)))

## Road segments are [x1, z1, x2, z2, half_width].
func _on_road(x: float, z: float) -> bool:
	if not data.has("roads"):
		return absf(x) < 6.0 or (absf(z - x * 0.32) < 5.0 and absf(x) < 80.0)
	var p := Vector2(x, z)
	for r in data.roads:
		var on := Geometry2D.get_closest_point_to_segment(p, Vector2(r[0], r[1]), Vector2(r[2], r[3]))
		if p.distance_to(on) < float(r[4]):
			return true
	return false

func _snowfall() -> void:
	var flake := BoxMesh.new()
	flake.size = Vector3.ONE * 0.06
	flake.material = Meshes.flat_material(Color.WHITE, true)
	_snow = CPUParticles3D.new()
	_snow.mesh = flake
	_snow.amount = 600
	_snow.lifetime = 6.0
	_snow.preprocess = 6.0
	_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snow.emission_box_extents = Vector3(30, 1, 30)
	_snow.direction = Vector3(0.3, -1, 0.1)
	_snow.spread = 12.0
	_snow.gravity = Vector3.ZERO
	_snow.initial_velocity_min = 2.0
	_snow.initial_velocity_max = 3.5
	add_child(_snow)

func _environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	var cover: Texture2D = load("res://assets/textures/clouds.png")
	mat.sky_cover = cover
	mat.sky_cover_modulate = _tone("sky_horizon", "#f0b060").lightened(0.45)
	mat.sky_top_color = _tone("sky_top", "#4c6484")
	mat.sky_horizon_color = _tone("sky_horizon", "#d4c4a4")
	mat.ground_horizon_color = _tone("sky_horizon", "#c08858").darkened(0.2)
	mat.ground_bottom_color = Color("#40342c")
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	_air = env
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _tone("ambient", "#8c8c94")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.tonemap_white = 1.8
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	env.fog_enabled = true
	env.fog_light_color = _tone("fog", "#b4ac9c")
	env.fog_density = 0.004
	env.fog_sky_affect = 0.15
	env.glow_enabled = true
	if DB.ps2():
		# thick painted haze, as draw distance was short
		env.fog_density = 0.0036
		env.glow_intensity = 0.3
		env.glow_bloom = 0.0
		# hard daylight and muted colour, as in war games of the period
		env.ambient_light_energy = 0.92
		env.tonemap_exposure = 1.15
		env.tonemap_white = 2.0
		env.adjustment_contrast = 1.14
		env.adjustment_saturation = 0.82
	env.glow_intensity = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, 48, 0)
	sun.light_color = _tone("sun", "#ffecd0")
	sun.light_energy = 1.85 if DB.ps2() else 1.15
	sun.shadow_enabled = not DB.ps2()
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 3.0
	var n := int(size / step)
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var tint: Array = []
	for i in (n + 1) * (n + 1):
		tint.append(rng.randf_range(-0.05, 0.05))
	# Baked contact shadow around walls, buildings and cover, stamped per blocker.
	var shade := PackedFloat32Array()
	shade.resize((n + 1) * (n + 1))
	for r in blockers:
		var reach: Rect2 = r.grow(3.5)
		var strength := 0.45 if r.size.x * r.size.y > 6.0 else 0.3
		for i in range(maxi(ceili((reach.position.x + size * 0.5) / step), 0), mini(int((reach.end.x + size * 0.5) / step), n) + 1):
			for j in range(maxi(ceili((reach.position.y + size * 0.5) / step), 0), mini(int((reach.end.y + size * 0.5) / step), n) + 1):
				var at := Vector2(-size * 0.5 + i * step, -size * 0.5 + j * step)
				var d := at.distance_to(at.clamp(r.position, r.end))
				if d < 3.5:
					shade[i * (n + 1) + j] = maxf(shade[i * (n + 1) + j], (1.0 - d / 3.5) * strength)
	var vert := func(i: int, j: int) -> void:
		var x := -size * 0.5 + i * step
		var z := -size * 0.5 + j * step
		var road := 1.0 if _on_road(x, z) else 0.0
		var c := _tone("ground", "#8c8a44")
		if road > 0.0:
			c = _tone("road", "#b09470")
		elif height_at(x, z) > 4.0:
			c = _tone("high", "#68743c")
		c = c.lightened(tint[i * (n + 1) + j]) if tint[i * (n + 1) + j] > 0 else c.darkened(-tint[i * (n + 1) + j])
		c = c.darkened(shade[i * (n + 1) + j])
		st.set_color(c)
		st.set_uv2(Vector2(road, 0.0))
		st.set_uv(Vector2(x, z) / 5.0)
		st.add_vertex(Vector3(x, height_at(x, z), z))
	for i in n:
		for j in n:
			for q in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
				vert.call(i + q[0], j + q[1])
	st.index()
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	var layers: Array = theme.get("layers", ["grass", "dirt"])
	var names := ["base", "road"]
	for i in 2:
		mat.set_shader_parameter(names[i] + "_tex", load("res://assets/textures/ground_%s.png" % layers[i]))
		mat.set_shader_parameter(names[i] + "_n", load("res://assets/textures/ground_%s_n.png" % layers[i]))
	mat.set_shader_parameter("bump", 0.0 if DB.ps2() else 0.55)
	mesh.surface_set_material(0, mat)
	Meshes.instance(mesh, self)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	_body.add_child(cs)
	# Distant plain so the world does not end at the border hills.
	var plain := PlaneMesh.new()
	plain.size = Vector2(760, 760)
	plain.material = Meshes.flat_material(_tone("plain", "#4c5028"))
	Meshes.instance(plain, self, Vector3(0, -0.6, 0))

func _collider(center: Vector3, s: Vector3, rot_deg := 0.0, block := true) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = s
	cs.shape = box
	cs.position = center
	cs.rotation_degrees.y = rot_deg
	_body.add_child(cs)
	if block:
		var turned: bool = absi(int(round(rot_deg)) % 180) > 45 and absi(int(round(rot_deg)) % 180) < 135
		var w := s.z if turned else s.x
		var d := s.x if turned else s.z
		blockers.append(Rect2(center.x - w * 0.5, center.z - d * 0.5, w, d))

## Appends a part in the object's local space to the merged static mesh.
func _part(origin: Vector3, rot: float, shape: String, pos: Vector3, s: Vector3, color: Color, tilt := Vector3.ZERO) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(rot))
	Meshes.add_part(_statics, [shape, origin + b * pos, s, color, Vector3(tilt.x, tilt.y + rot, tilt.z)], _surface)

func _with(surface: String, origin: Vector3, rot: float, shape: String, pos: Vector3, s: Vector3, color: Color, tilt := Vector3.ZERO) -> void:
	var keep := _surface
	_surface = surface
	_part(origin, rot, shape, pos, s, color, tilt)
	_surface = keep

## Ground tufts scattered off the roads; one MultiMesh, no collision.
func _grass() -> void:
	var kind: String = theme.get("layers", ["grass", "dirt"])[0]
	if kind == "paving":
		return
	var quad := SurfaceTool.new()
	quad.begin(Mesh.PRIMITIVE_TRIANGLES)
	for turn in 3:
		var b := Basis(Vector3.UP, turn * PI / 3.0)
		for v in [[-0.5, 0.0], [-0.5, 1.0], [0.5, 1.0], [-0.5, 0.0], [0.5, 1.0], [0.5, 0.0]]:
			quad.set_normal(Vector3.UP)
			quad.set_uv(Vector2(v[0] + 0.5, 1.0 - v[1]))
			quad.add_vertex(b * Vector3(v[0], v[1], 0))
	var mesh := quad.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/textures/blades.png")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mesh.surface_set_material(0, mat)
	if scenery:
		# in the retro look the tufts ripple and part
		var moving := ShaderMaterial.new()
		moving.shader = load("res://shaders/grass.gdshader")
		moving.set_shader_parameter("blades", load("res://assets/textures/blades.png"))
		mesh.surface_set_material(0, moving)
		scenery.follow(moving)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tone := Color("#c8c4a0") if kind == "snow" else _tone("ground", "#8c8a44").lightened(0.08)
	var count := 900 if kind == "snow" else 9000
	# chunked so that off-screen and distant tufts are culled
	var cell := size / 6.0
	for cx in 6:
		for cz in 6:
			var spots: Array = []
			for i in count / 36:
				var x := -size * 0.5 + (cx + rng.randf()) * cell
				var z := -size * 0.5 + (cz + rng.randf()) * cell
				if in_water(x, z):
					continue
				if not _on_road(x, z) and not nav.is_blocked(Vector3(x, 0, z)):
					spots.append(Vector3(x, height_at(x, z) - 0.03, z))
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = mesh
			mm.instance_count = spots.size()
			var mid := Vector3(-size * 0.5 + (cx + 0.5) * cell, 0, -size * 0.5 + (cz + 0.5) * cell)
			for i in spots.size():
				var sc := rng.randf_range(0.25, 0.55)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc * 1.3, sc * rng.randf_range(0.6, 1.0), sc * 1.3))
				mm.set_instance_transform(i, Transform3D(basis, spots[i] - mid))
				mm.set_instance_color(i, tone.darkened(rng.randf() * 0.25))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.position = mid
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = 95.0
			add_child(mmi)

func _solid(origin: Vector3, rot: float, pos: Vector3, s: Vector3, color: Color, block := true) -> void:
	_part(origin, rot, "box", pos, s, color)
	_collider(origin + Basis(Vector3.UP, deg_to_rad(rot)) * pos, s, rot, block)

## A Korean hip-and-gable roof: concave slopes with corners that sweep upward.
func _roof(origin: Vector3, rot: float, y: float, w: float, d: float) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(rot))
	var rise := d * 0.24
	var ridge := w * 0.5
	var half_w := w * 0.5
	var half_d := d * 0.55
	var clay := Color("#5c6672")
	# (u along the eave, v from ridge to eave) -> point on one of the four slopes
	var long_side := func(u: float, v: float, side: float) -> Vector3:
		var x := u * lerpf(ridge * 0.5, half_w, v)
		var lift := pow(absf(u), 4.0) * v * v * 0.95
		return Vector3(x, y + rise * pow(1.0 - v, 1.7) + lift, side * half_d * v)
	var end_side := func(u: float, v: float, side: float) -> Vector3:
		var z := u * half_d * v
		var lift := pow(absf(u), 4.0) * v * v * 0.95
		return Vector3(side * lerpf(ridge * 0.5, half_w, v), y + rise * pow(1.0 - v, 1.7) + lift, z)
	for side in [-1.0, 1.0]:
		for f in [long_side, end_side]:
			var rows: Array = []
			for j in 7:
				var row: Array = []
				var across := 16 if f == long_side else 8
				for k in across + 1:
					var u: float = -1.0 + 2.0 * k / across
					var v := j / 6.0
					var at: Vector3 = f.call(u, v, side)
					var along: Vector3 = f.call(minf(u + 0.05, 1.0), v, side) - f.call(maxf(u - 0.05, -1.0), v, side)
					var down: Vector3 = f.call(u, minf(v + 0.05, 1.0), side) - f.call(u, maxf(v - 0.05, 0.0), side)
					var normal: Vector3 = along.cross(down).normalized() if along.length() > 0.001 else Vector3.UP
					if normal.y < 0.0:
						normal = -normal
					row.append([origin + turn * at, turn * normal, clay, [0, 0, 0.0]])
				rows.append(row)
			_statics._grid("tile", rows)
			# the shaded underside
			var under: Array = []
			for row in rows:
				under.append(row.map(func(q): return [q[0] - Vector3(0, 0.14, 0), -q[1], Color("#3a2c24"), q[3]]))
			_statics._grid("wood", under)
		# rounded tile ends along the eaves, and ribs running down the slopes
		for k in 17:
			var u := -1.0 + k / 8.0
			var rib: Array = []
			for j in 5:
				var at: Vector3 = long_side.call(u, j / 4.0, side)
				rib.append([origin + turn * (at + Vector3(0, 0.05, 0)), 0.07, 0.07, Color("#3c444e")])
			_statics.tube("tile", rib, 6)
			_statics.ellipsoid("metal", origin + turn * (long_side.call(u, 1.0, side) as Vector3), Vector3.ONE * 0.11, Color("#2a3038"), [0, 0, 0.0], 4, 6)
		for end in [-1.0, 1.0]:
			var hip: Array = []
			for j in 6:
				var at: Vector3 = long_side.call(end, j / 5.0, side)
				hip.append([origin + turn * (at + Vector3(0, 0.12, 0)), 0.16, 0.16, Color("#262c34")])
			_statics.tube("tile", hip, 8)
	# the ridge beam with its raised ends
	var top: Array = []
	for k in 9:
		var u := -1.0 + k / 4.0
		var at := Vector3(u * ridge * 0.52, y + rise + 0.16 + pow(absf(u), 6.0) * 0.45, 0)
		top.append([origin + turn * at, 0.17, 0.21, Color("#d8d0c0") if k % 8 == 0 else Color("#2a3038")])
	_statics.tube("tile", top, 8)

## Destructible objects are built into their own body; the rest is merged.
func _object(o: Dictionary) -> void:
	_holder = self
	if scenery and str(o.type) in Scenery.NATURAL:
		var spot := Vector3(o.pos[0], height_at(o.pos[0], o.pos[1]), o.pos[1])
		if scenery.add(o.type, spot):
			# the builder still lays the colliders; its geometry is thrown away
			_statics = Geo.new()
			_shape_object(o)
			return
	if not Structure.KINDS.has(o.type):
		var cell := Vector2i(floori(o.pos[0] / 60.0), floori(o.pos[1] / 60.0))
		if not _chunks.has(cell):
			_chunks[cell] = Geo.new()
		_statics = _chunks[cell]
		_shape_object(o)
		return
	var s := Structure.new()
	add_child(s)
	s.setup(self, o.type)
	var world := _body
	var first := blockers.size()
	_body = s
	_holder = s.holder()
	_statics = Geo.new()
	_shape_object(o)
	s.finish(_statics.commit(), blockers.slice(first))
	if scenery and Scenery.KINDS.has(o.type):
		var yaw := deg_to_rad(float(o.get("rot", 0)))
		var node := SceneSprite.make(o.type, yaw, scenery.snow)
		if node:
			var spot := Vector3(o.pos[0], height_at(o.pos[0], o.pos[1]), o.pos[1])
			if o.type == "crates":
				spot += Basis(Vector3.UP, yaw) * Vector3(0.5, 0, 0)
			s.dress(node, spot)
	_body = world
	structures.append(s)

func on_structure_destroyed(s: Structure) -> void:
	for r in s.footprints:
		blockers.erase(r)
	_spinners = _spinners.filter(func(n): return is_instance_valid(n) and not n.get_parent().is_queued_for_deletion())
	# rebuilt once, however many fall in the same tick
	_nav_dirty = true

func rebuild_navigation() -> void:
	_nav_dirty = false
	nav.build(size, blockers + water, 0.6)
	vehicle_nav.build(size, blockers + water, 2.4)
	_find_cover_points()

func _physics_process(_delta: float) -> void:
	if _nav_dirty:
		rebuild_navigation()

func _shape_object(o: Dictionary) -> void:
	var x: float = o.pos[0]
	var z: float = o.pos[1]
	var rot: float = o.get("rot", 0)
	var at := Vector3(x, height_at(x, z), z)
	var stone := Color("#8a8478")
	var wood := Color("#7c2c22")
	var paper := Color("#d8ccaa")
	var jade := Color("#2c7c64")
	_surface = {"hanok": "wood", "gate": "stone", "wall": "stone", "shrine": "stone", "sanctuary": "stone", "obelisk": "metal",
		"lab": "metal", "radar": "metal", "poster": "wood", "banner": "cloth", "cover": "cloth", "pine": "foliage", "rock": "rock",
		"temple": "metal", "colossus": "rock", "bridge": "stone", "waterfall": "rock", "column": "stone", "spire": "metal", "pylon": "metal", "vat": "metal", "console": "paint", "cube": "metal", "ship": "paint", "crane": "metal", "tree": "foliage", "bush": "foliage", "truck": "paint", "barrels": "metal", "crates": "wood", "pole": "wood", "emerald": "stone", "block": "plaster", "monument": "stone", "pad": "metal", "rail": "metal"}.get(o.type, "default")
	match o.type:
		"hanok":
			_hanok(at, rot)
		"gate":
			_gate(at, rot)
		"wall":
			_wall(at, rot)
		"shrine":
			var gold := Color("#e0b040")
			var emerald := Color("#108860")
			_solid(at, rot, Vector3(0, 0.4, 0), Vector3(12, 0.8, 10), Color("#d8d0b8"), false)
			for px in [-4.5, 4.5]:
				_solid(at, rot, Vector3(px, 4.0, -3.0), Vector3(1.4, 7.0, 1.4), Color("#d8d0b8"))
				_with("metal", at, rot, "cone", Vector3(px, 8.2, -3.0), Vector3(1.1, 1.6, 4), gold)
			_with("metal", at, rot, "cyl", Vector3(0, 6.0, -4.0), Vector3(2.2, 0.3, 18), gold, Vector3(90, 0, 0))
			_solid(at, rot, Vector3(0, 1.05, -3.0), Vector3(2.6, 0.5, 2.0), Color("#b8ac90"), false)
			_statue(at + Basis(Vector3.UP, deg_to_rad(rot)) * Vector3(0, 1.3, -3.0), rot)
		"sanctuary":
			_sanctuary(at, rot)
		"obelisk":
			_obelisk(at, rot)
		"lab":
			_lab(at, rot)
		"radar":
			_radar(at, rot)
		"poster":
			for px in [-2.2, 2.2]:
				_part(at, rot, "box", Vector3(px, 2.0, -0.2), Vector3(0.25, 4.0, 0.25), wood)
			_solid(at, rot, Vector3(0, 4.6, -0.2), Vector3(4.8, 6.3, 0.2), Color("#3a2418"))
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = load("res://assets/textures/poster_%d.png" % int(o.get("art", 0)))
			mat.emission_enabled = true
			mat.emission_texture = mat.albedo_texture
			mat.emission_energy_multiplier = 0.15
			for face in [0.0, 180.0]:
				var quad := QuadMesh.new()
				quad.size = Vector2(4.5, 6.0)
				quad.material = mat
				var yaw := deg_to_rad(rot + face)
				var mi := Meshes.instance(quad, self, at + Vector3(0, 4.6, 0) + Basis(Vector3.UP, deg_to_rad(rot)) * Vector3(0, 0, -0.2) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.12))
				mi.rotation.y = yaw
		"banner":
			_banner(at, rot, int(o.get("side", 0)))
		"cover":
			_sandbags(at, rot)
			_crate(at, rot, Vector3(2.5, 0.6, 0.2), 1.2, Color("#6c6c44"))
		"tree":
			_broadleaf(at)
		"bush":
			_bush(at)
		"truck":
			_truck(at, rot)
		"barrels":
			_barrels(at, rot)
		"crates":
			var pine := Color("#94764a")
			for spot in [[Vector3(0, 0.55, 0), 1.1, 0.0], [Vector3(1.2, 0.45, 0.1), 0.9, 14.0], [Vector3(0.25, 1.45, 0.05), 0.7, 32.0]]:
				_part(at, rot, "box", spot[0], Vector3.ONE * spot[1], pine, Vector3(0, spot[2], 0))
				for band in [-0.42, 0.42]:
					_part(at, rot, "box", spot[0] + Vector3(0, band * spot[1], 0), Vector3(spot[1] * 1.04, 0.09, spot[1] * 1.04), pine.darkened(0.35), Vector3(0, spot[2], 0))
			_collider(at + Vector3(0.5, 0.7, 0), Vector3(2.2, 1.4, 1.3), rot)
		"pole":
			var timber := Color("#4a3828")
			_statics.tube("wood", [[at, 0.18, 0.18, timber], [at + Vector3(0, 7.2, 0), 0.12, 0.12, timber]], 7)
			_part(at, rot, "box", Vector3(0, 6.7, 0), Vector3(1.7, 0.14, 0.14), timber)
			for px in [-0.7, 0.7]:
				_with("metal", at, rot, "cyl", Vector3(px, 6.88, 0), Vector3(0.07, 0.2, 6), Color("#7ca4b0"))
			if o.has("wire_to"):
				var to := Vector3(o.wire_to[0], height_at(o.wire_to[0], o.wire_to[1]), o.wire_to[1])
				for px in [-0.7, 0.7]:
					var run: Array = []
					for k in 9:
						var f := k / 8.0
						var p := (at + Vector3(px, 6.95, 0)).lerp(to + Vector3(px, 6.95, 0), f) - Vector3(0, sin(f * PI) * 0.45, 0)
						run.append([p, 0.014, 0.014, Color("#1c1a18")])
					_statics.tube("metal", run, 4)
			_collider(at + Vector3(0, 1.5, 0), Vector3(0.4, 3.0, 0.4))
		"rock":
			_rock(at, rot)
		"lake":
			var disc := CylinderMesh.new()
			disc.top_radius = o.get("radius", 20.0)
			disc.bottom_radius = disc.top_radius
			disc.height = 0.04
			disc.radial_segments = 36
			var ice := Meshes.flat_material(Color("#6c98c8"))
			ice.roughness = 0.15
			disc.material = ice
			Meshes.instance(disc, self, at + Vector3(0, 0.03, 0))
		"temple":
			_temple(at, rot)
		"emerald":
			_emerald(at, rot)
		"block":
			_block(at, rot, float(o.get("w", 18.0)), float(o.get("h", 16.0)), float(o.get("d", 10.0)))
		"monument":
			_monument(at, rot)
		"pad":
			var metal := Color("#787c88")
			_solid(at, rot, Vector3(0, 0.3, 0), Vector3(10, 0.6, 10), metal.darkened(0.2), false)
			_part(at, rot, "cyl", Vector3(0, 0.66, 0), Vector3(4.6, 0.12, 20), Color("#e0c040"))
			_part(at, rot, "cyl", Vector3(0, 0.72, 0), Vector3(4.0, 0.12, 20), metal)
			for px in [-4.6, 4.6]:
				_part(at, rot, "cyl", Vector3(px, 2.6, -4.6), Vector3(0.16, 4.0, 6), metal)
				_part(at, rot, "ball", Vector3(px, 4.8, -4.6), Vector3(0.35, 0.35, 0), Color("#60ffc0"))
		"rail":
			var length: float = o.get("length", 200.0)
			var steel := Color("#54505c")
			var k := -length * 0.5
			while k <= length * 0.5:
				# leave the avenue and side streets clear
				if absf(k) > 12.0 and absf(absf(k) - 60.0) > 6.0:
					_solid(at, rot, Vector3(k, 3.8, 0), Vector3(1.2, 7.6, 1.2), steel)
				k += 16.0
			_solid(at, rot, Vector3(0, 8.0, 0), Vector3(length, 0.8, 4.0), steel.lightened(0.1), false)
			_train = Node3D.new()
			_train.position = at + Vector3(0, 8.4, 0)
			add_child(_train)
			var cars: Array = []
			for c in 4:
				cars.append(["box", Vector3(c * 7.0, 1.4, 0), Vector3(6.4, 2.6, 3.0), Color("#a82820")])
				cars.append(["box", Vector3(c * 7.0, 1.8, 0), Vector3(5.6, 0.8, 3.06), Color("#ffe8a0")])
			Meshes.instance(Meshes.build(cars), _train)
		"pine":
			_pine(at)
		"colossus":
			_colossus(at, rot)
		"bridge":
			_bridge(at, rot, float(o.get("w", 14.0)), float(o.get("length", 26.0)))
		"ship":
			_ship(at, rot)
		"crane":
			_crane(at, rot)
		"waterfall":
			_waterfall(at, rot)
		"column":
			_column(at, rot)
		"spire":
			_spire(at, rot, float(o.get("h", 18.0)))
		"pylon":
			_pylon(at, rot)
		"vat":
			_vats(at, rot)
		"console":
			_console(at, rot)
		"cube":
			_black_cube(at, rot)

## Painted mountain ranges standing beyond the play area, hazed with distance.
func _horizon() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var haze := _tone("sky_horizon", "#f0b060")
	var snow: bool = theme.get("snow", false)
	var rng := RandomNumberGenerator.new()
	rng.seed = str(data.get("id", "")).hash()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.disable_fog = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# radius, base height, relief, how far it has faded into the sky
	var deep: bool = theme.get("cavern", false)
	for layer in ([[240.0, 150.0, 40.0, 0.0], [160.0, 46.0, 34.0, 0.0]] if deep else [[390.0, 34.0, 34.0, 0.45], [300.0, 15.0, 22.0, 0.22]]):
		# distance turns ranges blue-grey before they fade into the sky
		var rock := Color("#3c4c68" if snow else "#2c3a44").lerp(_tone("sky_top", "#3c5c96"), 0.2).lerp(haze, layer[3])
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 240
		var phase := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
		var ridge: Array = []
		for i in n:
			var a := TAU * i / n
			var h: float = layer[1] + layer[2] * (0.5 * sin(a * 4 + phase[0]) + 0.32 * sin(a * 9 + phase[1]) + 0.18 * sin(a * 19 + phase[2]))
			ridge.append(maxf(h + rng.randf_range(-1.3, 1.3), 6.0))
		for i in n:
			var j := (i + 1) % n
			var at := func(k: int, y: float) -> Vector3:
				var a := TAU * k / n
				return Vector3(cos(a) * layer[0], y, sin(a) * layer[0])
			var light := 1.0 + clampf((ridge[j] - ridge[i]) * 0.025, -0.07, 0.07)
			var face := Color(rock.r * light, rock.g * light, rock.b * light)
			var cap := Color("#eef2fa").lerp(haze, layer[3] * 0.7) if snow else face.lightened(0.07)
			var mid_i: float = ridge[i] * 0.62
			var mid_j: float = ridge[j] * 0.62
			var foot := rock.lerp(haze, 0.35)
			for quad in [[at.call(i, -8.0), foot, at.call(j, -8.0), foot, at.call(j, mid_j), face, at.call(i, mid_i), face],
					[at.call(i, mid_i), face, at.call(j, mid_j), face, at.call(j, ridge[j]), cap, at.call(i, ridge[i]), cap]]:
				for k in [0, 1, 2, 0, 2, 3]:
					st.set_color(quad[k * 2 + 1])
					st.add_vertex(quad[k * 2])
		var mesh := st.commit()
		mesh.surface_set_material(0, mat)
		Meshes.instance(mesh, self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(delta: float) -> void:
	for s in _spinners:
		s.rotation.y += delta * 0.8
	for r in _rings:
		r.rotation.y += delta * 0.5
	if _air:
		_air.sky_rotation.y = wrapf(_air.sky_rotation.y + delta * 0.006, -PI, PI)
	if _train:
		_train.position.x = wrapf(_train.position.x + delta * 16.0, -size * 0.5, size * 0.5 - 28.0)
	if _snow:
		var cam := get_viewport().get_camera_3d()
		if cam:
			_snow.global_position = cam.global_position + Vector3(0, 12, 0)
