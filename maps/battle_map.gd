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
## Static geometry is split into squares so that unseen parts are culled.
var _chunks := {}
var _surface := "default"
var theme: Dictionary = {}
var _train: Node3D
var _snow: CPUParticles3D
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
	for o in d.get("objects", []):
		_object(o)
	_terrain()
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
	nav.build(size, blockers, 0.6)
	vehicle_nav.build(size, blockers, 2.4)
	_find_cover_points()
	if DisplayServer.get_name() != "headless":
		_grass()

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
				var c := Color("#9a8862").darkened(rng.randf_range(0.0, 0.22))
				var sag := rng.randf_range(-0.02, 0.02)
				var mid := at + turn * Vector3(x, y + sag, z + rng.randf_range(-0.03, 0.03))
				var along := turn * Vector3(0.37, 0, rng.randf_range(-0.03, 0.03))
				_statics.tube("cloth", [[mid - along, 0.04, 0.05, c.darkened(0.2)], [mid - along * 0.8, 0.19, 0.11, c], [mid, 0.21, 0.125, c.lightened(0.05)],
					[mid + along * 0.8, 0.19, 0.11, c], [mid + along, 0.04, 0.05, c.darkened(0.2)]], 9)
	_collider(at + Vector3(0, 0.55, 0), Vector3(3.6, 1.1, 0.9), rot)

## A plank crate with corner battens and a diagonal brace.
func _crate(at: Vector3, rot: float, local: Vector3, size_: float, wood_: Color) -> void:
	_part(at, rot, "box", local, Vector3.ONE * (size_ - 0.06), wood_.darkened(0.12))
	var h := size_ * 0.5
	for side in [-1.0, 1.0]:
		for edge in [-1.0, 1.0]:
			_part(at, rot, "box", local + Vector3(edge * (h - 0.06), 0, side * h), Vector3(0.11, size_, 0.04), wood_)
			_part(at, rot, "box", local + Vector3(0, edge * (h - 0.06), side * h), Vector3(size_, 0.11, 0.04), wood_)
			_part(at, rot, "box", local + Vector3(side * h, edge * (h - 0.06), 0), Vector3(0.04, 0.11, size_), wood_)
			_part(at, rot, "box", local + Vector3(side * h, 0, edge * (h - 0.06)), Vector3(0.04, size_, 0.11), wood_)
		_part(at, rot, "box", local + Vector3(0, 0, side * (h + 0.005)), Vector3(size_ * 1.22, 0.09, 0.03), wood_.lightened(0.06), Vector3(0, 0, 45))
	_collider(at + Basis(Vector3.UP, deg_to_rad(rot)) * local, Vector3.ONE * size_, rot)

## A cargo truck: sloped bonnet, glazed cab, mudguards and a ribbed canvas back.
func _truck(at: Vector3, rot: float) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(rot))
	var paint := Color("#56603a")
	var dark := Color("#1c1a16")
	var side := func(width: float, x: float, profile: Array, c: Color, mat: String) -> void:
		_statics.prism(mat, at + turn * Vector3(x, 0, 0), width, profile, c, turn)
	side.call(1.5, 0.0, [Vector2(-3.3, 0.7), Vector2(-3.3, 0.95), Vector2(2.9, 0.95), Vector2(2.9, 0.7)], dark, "metal")
	# bonnet and cab
	side.call(1.35, 0.0, [Vector2(-3.45, 0.85), Vector2(-3.35, 1.55), Vector2(-2.45, 1.7), Vector2(-2.45, 0.85)], paint, "paint")
	side.call(2.15, 0.0, [Vector2(-2.45, 0.95), Vector2(-2.45, 1.75), Vector2(-2.12, 2.45), Vector2(-1.0, 2.5), Vector2(-0.95, 0.95)], paint.lightened(0.05), "paint")
	side.call(1.85, 0.0, [Vector2(-2.43, 1.82), Vector2(-2.15, 2.35), Vector2(-2.08, 2.35), Vector2(-2.36, 1.82)], Color("#6c8894"), "metal")
	for x in [-1.09, 1.09]:
		side.call(0.03, x, [Vector2(-2.15, 1.75), Vector2(-1.98, 2.32), Vector2(-1.2, 2.34), Vector2(-1.2, 1.75)], Color("#54707c"), "metal")
		_part(at, rot, "box", Vector3(x, 1.55, -1.25), Vector3(0.05, 0.07, 0.2), dark)
		_part(at, rot, "box", Vector3(x * 1.2, 1.95, -2.3), Vector3(0.06, 0.3, 0.18), dark)
	for k in 7:
		_part(at, rot, "box", Vector3(-0.45 + k * 0.15, 1.22, -3.43), Vector3(0.05, 0.5, 0.06), dark)
	_part(at, rot, "box", Vector3(0, 0.72, -3.55), Vector3(2.3, 0.2, 0.16), dark)
	for x in [-0.95, 0.95]:
		# mudguards arched over the front wheels
		side.call(0.56, x, [Vector2(-3.4, 0.95), Vector2(-3.15, 1.32), Vector2(-2.3, 1.34), Vector2(-1.95, 0.95), Vector2(-2.3, 1.2), Vector2(-3.1, 1.18)] if false else [Vector2(-3.35, 1.1), Vector2(-3.0, 1.3), Vector2(-2.3, 1.3), Vector2(-1.98, 1.1)], paint.darkened(0.15), "paint")
		_with("glow", at, rot, "ball", Vector3(x * 0.75, 1.3, -3.38), Vector3(0.12, 0.12, 0), Color("#f0e4b0"))
		for wz in [-2.65, 0.75, 2.05]:
			_with("leather", at, rot, "cyl", Vector3(x * 1.1, 0.55, wz), Vector3(0.55, 0.38, 14), dark, Vector3(0, 0, 90))
			_with("metal", at, rot, "cyl", Vector3(x * 1.31, 0.55, wz), Vector3(0.28, 0.06, 10), paint.darkened(0.1), Vector3(0, 0, 90))
			_with("metal", at, rot, "cyl", Vector3(x * 1.36, 0.55, wz), Vector3(0.1, 0.06, 8), dark, Vector3(0, 0, 90))
		_part(at, rot, "box", Vector3(x * 1.12, 1.35, 1.0), Vector3(0.1, 0.7, 3.6), paint.darkened(0.1))
		for post in 4:
			_part(at, rot, "box", Vector3(x * 1.19, 1.35, -0.6 + post * 1.1), Vector3(0.05, 0.72, 0.1), paint.darkened(0.28))
	_part(at, rot, "box", Vector3(0, 1.02, 1.0), Vector3(2.2, 0.14, 3.7), Color("#5c4830"))
	_part(at, rot, "box", Vector3(0, 1.35, 2.82), Vector3(2.2, 0.7, 0.1), paint.darkened(0.1))
	# canvas tilt over hoops
	var canvas := Color("#86764e")
	var arch := [Vector2(-1.14, 1.65), Vector2(-1.1, 2.35), Vector2(-0.72, 2.72), Vector2(0.0, 2.85), Vector2(0.72, 2.72), Vector2(1.1, 2.35), Vector2(1.14, 1.65)]
	for k in arch.size() - 1:
		var a: Vector2 = arch[k]
		var b: Vector2 = arch[k + 1]
		var mid := (a + b) * 0.5
		_with("cloth", at, rot, "box", Vector3(mid.x, mid.y, 1.0), Vector3(a.distance_to(b) + 0.04, 0.05, 3.55), canvas.darkened(0.04 * (k % 2)), Vector3(0, 0, rad_to_deg((b - a).angle())))
		for hoop in 4:
			_with("cloth", at, rot, "box", Vector3(mid.x * 1.02, mid.y + 0.015, -0.7 + hoop * 1.13), Vector3(a.distance_to(b) + 0.05, 0.06, 0.09), canvas.darkened(0.25), Vector3(0, 0, rad_to_deg((b - a).angle())))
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
	add_child(model)
	model.setup(d.name, d.colors, d.helmet, "hero", str(d.look), int(d.get("variant", 0)))
	model.bless()
	model.position = at
	model.rotation.y = deg_to_rad(rot) + PI
	model.scale = Vector3.ONE * 2.6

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
		env.ambient_light_energy = 0.95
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
	sun.light_energy = 1.5 if DB.ps2() else 1.15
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
	nav.build(size, blockers, 0.6)
	vehicle_nav.build(size, blockers, 2.4)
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
		"temple": "metal", "tree": "foliage", "bush": "foliage", "truck": "paint", "barrels": "metal", "crates": "wood", "pole": "wood", "emerald": "stone", "block": "plaster", "monument": "stone", "pad": "metal", "rail": "metal"}.get(o.type, "default")
	match o.type:
		"hanok":
			_solid(at, rot, Vector3(0, 0.3, 0), Vector3(10, 0.6, 7), stone)
			_solid(at, rot, Vector3(0, 2.1, -1.0), Vector3(8.6, 3.0, 3.8), paper)
			for px in [-4.3, -2.15, 0.0, 2.15, 4.3]:
				_part(at, rot, "cyl", Vector3(px, 2.1, 2.3), Vector3(0.18, 3.0, 8), wood)
				_part(at, rot, "box", Vector3(px, 2.1, 0.93), Vector3(0.22, 3.0, 0.14), wood)
			_part(at, rot, "box", Vector3(0, 3.65, 0.4), Vector3(9.4, 0.35, 4.6), jade)
			# lattice doors and windows, beams and stone steps
			for bay in [-3.2, -1.07, 1.07, 3.2]:
				_with("plaster", at, rot, "box", Vector3(bay, 1.85, 0.93), Vector3(1.7, 2.3, 0.06), Color("#efe6cc"))
				for k in 5:
					_part(at, rot, "box", Vector3(bay - 0.68 + k * 0.34, 1.85, 0.98), Vector3(0.05, 2.3, 0.04), wood.darkened(0.2))
				for k in 4:
					_part(at, rot, "box", Vector3(bay, 0.85 + k * 0.66, 0.98), Vector3(1.7, 0.05, 0.04), wood.darkened(0.2))
			_part(at, rot, "box", Vector3(0, 3.25, 2.3), Vector3(9.2, 0.22, 0.22), jade.darkened(0.2))
			for k in 9:
				_part(at, rot, "box", Vector3(-4.4 + k * 1.1, 3.46, 2.45), Vector3(0.16, 0.16, 0.9), wood)
			_with("stone", at, rot, "box", Vector3(0, 0.15, 3.9), Vector3(3.0, 0.3, 0.8), stone.darkened(0.1))
			_roof(at, rot, 3.8, 11.0, 8.4)
		"gate":
			# Pavilion on a stone rampart with an open central passage.
			for sx in [-1.0, 1.0]:
				_solid(at, rot, Vector3(sx * 8.0, 2.5, 0), Vector3(8, 5, 8), stone)
				for i in 4:
					_part(at, rot, "box", Vector3(sx * 8.0, 0.9 + i * 1.2, 0), Vector3(8.15, 0.08, 8.15), stone.darkened(0.3))
			_solid(at, rot, Vector3(0, 5.5, 0), Vector3(25, 1.0, 9), stone.darkened(0.1), false)
			for px in [-9.0, -4.5, 0.0, 4.5, 9.0]:
				for pz in [-2.8, 2.8]:
					_part(at, rot, "cyl", Vector3(px, 7.8, pz), Vector3(0.3, 3.6, 8), wood)
			_part(at, rot, "box", Vector3(0, 9.7, 0), Vector3(21, 0.5, 7), jade)
			_roof(at, rot, 9.9, 24.0, 11.0)
		"wall":
			_solid(at, rot, Vector3(0, 1.4, 0), Vector3(10, 2.8, 1.4), stone.darkened(0.12))
			_part(at, rot, "box", Vector3(0, 2.95, 0), Vector3(10.2, 0.3, 1.9), Color("#32363e"))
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
			var ice := Color("#b8e0f8")
			_solid(at, rot, Vector3(0, 0.3, 0), Vector3(10, 0.6, 10), Color("#e0e4ea"), false)
			for i in 7:
				var ang := TAU * i / 7.0
				var p := Vector3(cos(ang) * 4.0, 2.4, sin(ang) * 4.0)
				_solid(at, rot, p, Vector3(0.8, 4.2, 0.8), ice)
				_part(at, rot, "cone", p + Vector3(0, 2.7, 0), Vector3(0.6, 1.2, 6), ice.lightened(0.4))
		"obelisk":
			_solid(at, rot, Vector3(0, 3.0, 0), Vector3(1.6, 6.0, 1.6), Color("#1a1622"))
			_part(at, rot, "cone", Vector3(0, 6.8, 0), Vector3(1.15, 1.6, 4), Color("#1a1622"), Vector3(0, 45, 0))
			for i in 3:
				_part(at, rot, "box", Vector3(0, 1.5 + i * 1.5, 0), Vector3(1.66, 0.12, 1.66), Color("#c050ff"))
		"lab":
			var metal := Color("#565a66")
			_solid(at, rot, Vector3(0, 2.0, 0), Vector3(9, 4, 6), metal)
			_part(at, rot, "ball", Vector3(0, 4.0, 0), Vector3(2.6, 2.0, 0), metal.lightened(0.15))
			_part(at, rot, "box", Vector3(0, 2.4, 3.02), Vector3(7, 0.5, 0.05), Color("#80ffc0"))
			for px in [-3.5, 3.5]:
				_part(at, rot, "cyl", Vector3(px, 5.2, -1.5), Vector3(0.45, 2.6, 8), Color("#8a5a30"))
		"radar":
			var steel := Color("#70767c")
			_solid(at, rot, Vector3(0, 4.0, 0), Vector3(1.4, 8.0, 1.4), steel)
			var dish := Node3D.new()
			dish.position = at + Vector3(0, 8.6, 0)
			_holder.add_child(dish)
			Meshes.instance(Meshes.build([["cyl", Vector3(0, 0.6, 0), Vector3(2.4, 0.25, 14), steel.lightened(0.3), Vector3(70, 0, 0)],
				["cyl", Vector3(0, 0.7, 1.0), Vector3(0.1, 2.0, 6), Color("#c02020"), Vector3(70, 0, 0)]]), dish)
			_spinners.append(dish)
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
			var red := Color("#b01c1c") if int(o.get("side", 0)) == 0 else Color("#4c2c8c")
			_part(at, rot, "cyl", Vector3(0, 4.0, 0), Vector3(0.12, 8.0, 6), Color("#c0a050"))
			_part(at, rot, "box", Vector3(0.95, 6.2, 0), Vector3(1.8, 3.2, 0.08), red)
			_part(at, rot, "cyl", Vector3(0.95, 6.6, 0), Vector3(0.45, 0.12, 7), Color("#f0d060"), Vector3(90, 0, 0))
		"cover":
			_sandbags(at, rot)
			_crate(at, rot, Vector3(2.5, 0.6, 0.2), 1.2, Color("#6c6c44"))
		"tree":
			_broadleaf(at)
		"bush":
			var leaf := Color("#46592a").lerp(Color("#76682c"), absf(sin(x + z * 0.7)))
			if theme.get("snow", false):
				leaf = Color("#5c6660")
			for k in 3:
				_statics.ellipsoid("foliage", at + Vector3(cos(k * 2.4) * 0.5, 0.28, sin(k * 2.4) * 0.5), Vector3(0.65, 0.5, 0.65) * (1.0 - k * 0.15), leaf.darkened(k * 0.08), [0, 0, 0.0], 4, 8, 0.35)
		"truck":
			_truck(at, rot)
		"barrels":
			var steel := Color("#5c6048")
			for spot in [Vector3(0, 0.6, 0), Vector3(0.82, 0.6, 0.15), Vector3(0.35, 0.6, -0.72)]:
				_part(at, rot, "cyl", spot, Vector3(0.39, 1.2, 8), steel.lerp(Color("#8c4428"), absf(sin(spot.x * 7.0 + x))))
				for band in [-0.35, 0.35]:
					_part(at, rot, "cyl", spot + Vector3(0, band, 0), Vector3(0.42, 0.07, 8), steel.darkened(0.3))
			_collider(at + Vector3(0.35, 0.6, -0.15), Vector3(1.7, 1.2, 1.5), rot)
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
			var grey := Color("#7a7a7e")
			_statics.ellipsoid("rock", at + Vector3(0, 0.45, 0), Vector3(1.5, 1.1, 1.3), grey, [0, 0, 0.0], 9, 13, 0.22)
			_statics.ellipsoid("rock", at + Vector3(1.1, 0.25, 0.4), Vector3(0.85, 0.7, 0.9), grey.darkened(0.15), [0, 0, 0.0], 7, 10, 0.25)
			if theme.get("snow", false):
				_statics.ellipsoid("plaster", at + Vector3(0, 1.25, 0), Vector3(1.05, 0.38, 0.95), Color("#eef2fa"), [0, 0, 0.0], 6, 12, 0.18)
			_collider(at + Vector3(0, 0.7, 0), Vector3(2.8, 1.6, 2.4), rot)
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
			var crystal := Color("#a8d8f8")
			_solid(at, rot, Vector3(0, 0.3, 0), Vector3(9, 0.6, 9), Color("#c8ccd8"), false)
			for px in [-3.2, 3.2]:
				for pz in [-3.2, 3.2]:
					_solid(at, rot, Vector3(px, 2.8, pz), Vector3(0.9, 4.4, 0.9), crystal)
			_part(at, rot, "box", Vector3(0, 5.3, 0), Vector3(8.4, 0.6, 8.4), Color("#d8dce8"))
			_part(at, rot, "cone", Vector3(0, 7.6, 0), Vector3(3.6, 4.0, 7), crystal.lightened(0.3))
		"emerald":
			var green := Color("#10905c")
			_solid(at, rot, Vector3(0, 0.6, 0), Vector3(4, 1.2, 4), Color("#d8d0b8"))
			_part(at, rot, "cone", Vector3(0, 5.2, 0), Vector3(1.5, 8.0, 4), green)
			_part(at, rot, "cyl", Vector3(0, 9.8, 0), Vector3(1.1, 0.2, 16), Color("#f0c040"), Vector3(90, 0, 0))
		"block":
			var bw: float = o.get("w", 18.0)
			var bh: float = o.get("h", 16.0)
			var bd: float = o.get("d", 10.0)
			var sand := Color("#c4b49c")
			_solid(at, rot, Vector3(0, bh * 0.5, 0), Vector3(bw, bh, bd), sand)
			_part(at, rot, "box", Vector3(0, bh + 0.4, 0), Vector3(bw + 1.2, 0.8, bd + 1.2), sand.darkened(0.25))
			_part(at, rot, "box", Vector3(0, bh + 2.0, 0), Vector3(bw * 0.4, 2.6, bd * 0.5), sand.darkened(0.1))
			_part(at, rot, "cyl", Vector3(0, bh + 4.6, 0), Vector3(1.0, 0.2, 5), Color("#d82020"), Vector3(90, 0, 0))
			for floor_i in int((bh - 3.0) / 3.0):
				for face in [-1.0, 1.0]:
					_part(at, rot, "box", Vector3(0, 3.6 + floor_i * 3.0, face * (bd * 0.5 + 0.03)), Vector3(bw - 2.0, 1.4, 0.05), Color("#3c4c68"))
			for floor_i in int((bh - 3.0) / 3.0) + 1:
				_part(at, rot, "box", Vector3(0, 2.6 + floor_i * 3.0, 0), Vector3(bw + 0.45, 0.18, bd + 0.45), sand.lightened(0.14))
			for m in int(bw - 2.0):
				for face in [-1.0, 1.0]:
					_part(at, rot, "box", Vector3(-bw * 0.5 + 1.5 + m, bh * 0.5 + 0.8, face * (bd * 0.5 + 0.08)), Vector3(0.07, bh - 4.0, 0.05), sand.darkened(0.15))
			for k in 6:
				_part(at, rot, "cyl", Vector3(-bw * 0.4 + k * bw * 0.16, 1.5, bd * 0.5 + 1.3), Vector3(0.32, 3.0, 8), sand.lightened(0.18))
			_part(at, rot, "box", Vector3(0, 3.2, bd * 0.5 + 0.8), Vector3(bw * 0.92, 0.45, 1.8), sand.lightened(0.05))
			_part(at, rot, "box", Vector3(0, 1.3, bd * 0.5 + 0.06), Vector3(2.6, 2.6, 0.1), Color("#4a2c18"))
			for k in 7:
				_part(at, rot, "box", Vector3(-bw * 0.5 + 0.6 + k * (bw - 1.2) / 6.0, bh * 0.5, bd * 0.5 + 0.2), Vector3(0.5, bh, 0.4), sand.lightened(0.1))
			_part(at, rot, "box", Vector3(bw * 0.25, bh * 0.55, bd * 0.5 + 0.45), Vector3(2.4, bh * 0.6, 0.1), Color("#b01818"))
		"monument":
			var white := Color("#e4dccc")
			_solid(at, rot, Vector3(0, 0.8, 0), Vector3(7, 1.6, 7), white.darkened(0.15))
			_solid(at, rot, Vector3(0, 9.0, 0), Vector3(2.2, 15.0, 2.2), white)
			_part(at, rot, "cone", Vector3(0, 18.0, 0), Vector3(1.6, 3.0, 4), Color("#e0a830"))
			var holder := Node3D.new()
			holder.position = at + Vector3(0, 22.0, 0)
			add_child(holder)
			var orbit: Array = [["ball", Vector3.ZERO, Vector3(1.0, 1.0, 0), Color("#ff5030")]]
			for tilt in [0.0, 60.0, -60.0]:
				for k in 24:
					var ang := TAU * k / 24.0
					var p := Basis.from_euler(Vector3(0, 0, deg_to_rad(tilt))) * Vector3(cos(ang) * 3.6, 0, sin(ang) * 3.6)
					orbit.append(["ball", p, Vector3(0.18, 0.18, 0), Color("#ffd860")])
			Meshes.instance(Meshes.build(orbit), holder)
			_rings.append(holder)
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
	for layer in [[390.0, 34.0, 34.0, 0.45], [300.0, 15.0, 22.0, 0.22]]:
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
	if _train:
		_train.position.x = wrapf(_train.position.x + delta * 16.0, -size * 0.5, size * 0.5 - 28.0)
	if _snow:
		var cam := get_viewport().get_camera_3d()
		if cam:
			_snow.global_position = cam.global_position + Vector3(0, 12, 0)
