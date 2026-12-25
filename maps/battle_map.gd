class_name BattleMap
extends Node3D
## Builds a battlefield from map JSON: terrain, sky, structures, collision and navigation.

var data: Dictionary
var size := 240.0
var nav := NavGrid.new()
var vehicle_nav := NavGrid.new()
var blockers: Array = []
var _spinners: Array[Node3D] = []
var _statics: Array = []
var _body := StaticBody3D.new()

func build(d: Dictionary) -> void:
	data = d
	size = d.get("size", 240.0)
	_body.collision_layer = 1
	add_child(_body)
	_environment()
	_terrain()
	for o in d.get("objects", []):
		_object(o)
	for p in d.get("posts", []):
		var x: float = p.pos[0]
		var z: float = p.pos[1]
		_collider(Vector3(x, 0.25, z), Vector3(1.8, 0.5, 1.8), 0.0, false)
		_collider(Vector3(x, 2.4, z), Vector3(0.5, 4.8, 0.5), 0.0, false)
	if _statics:
		Meshes.instance(Meshes.build(_statics), self)
	nav.build(size, blockers, 0.6)
	vehicle_nav.build(size, blockers, 2.4)

## Flat battle area, rolling hills near the border.
func height_at(x: float, z: float) -> float:
	var half := size * 0.5
	var edge := maxf(absf(x), absf(z))
	var t := clampf((edge - (half - 16.0)) / 16.0, 0.0, 1.0)
	return t * t * (11.0 + 4.0 * sin(x * 0.09) * cos(z * 0.07))

func _environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("#3c5c96")
	mat.sky_horizon_color = Color("#f0b060")
	mat.ground_horizon_color = Color("#c08858")
	mat.ground_bottom_color = Color("#40342c")
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#9a8c98")
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color("#d8a878")
	env.fog_density = 0.004
	env.fog_sky_affect = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, 48, 0)
	sun.light_color = Color("#ffd8a0")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)

func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 4.0
	var n := int(size / step)
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var tint: Array = []
	for i in (n + 1) * (n + 1):
		tint.append(rng.randf_range(-0.07, 0.07))
	var vert := func(i: int, j: int) -> void:
		var x := -size * 0.5 + i * step
		var z := -size * 0.5 + j * step
		var c := Color("#7a7438")
		# packed-earth roads along the two axes
		if absf(x) < 6.0 or (absf(z - x * 0.32) < 5.0 and absf(x) < 80.0):
			c = Color("#a08460")
		elif height_at(x, z) > 4.0:
			c = Color("#4c5c30")
		c = c.lightened(tint[i * (n + 1) + j]) if tint[i * (n + 1) + j] > 0 else c.darkened(-tint[i * (n + 1) + j])
		st.set_color(c)
		st.set_uv(Vector2(x, z) / 5.0)
		st.add_vertex(Vector3(x, height_at(x, z), z))
	for i in n:
		for j in n:
			for q in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
				vert.call(i + q[0], j + q[1])
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = load("res://assets/textures/ground.png")
	mat.roughness = 1.0
	mesh.surface_set_material(0, mat)
	Meshes.instance(mesh, self)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	_body.add_child(cs)
	# Distant plain so the world does not end at the border hills.
	var plain := PlaneMesh.new()
	plain.size = Vector2(1600, 1600)
	plain.material = Meshes.flat_material(Color("#5c5830"))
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
	_statics.append([shape, origin + b * pos, s, color, Vector3(tilt.x, tilt.y + rot, tilt.z)])

func _solid(origin: Vector3, rot: float, pos: Vector3, s: Vector3, color: Color, block := true) -> void:
	_part(origin, rot, "box", pos, s, color)
	_collider(origin + Basis(Vector3.UP, deg_to_rad(rot)) * pos, s, rot, block)

func _roof(origin: Vector3, rot: float, y: float, w: float, d: float) -> void:
	var tex: Texture2D = load("res://assets/textures/roof.png")
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.uv1_scale = Vector3(5, 3, 1)
	var holder := Node3D.new()
	holder.position = origin + Vector3(0, y, 0)
	holder.rotation_degrees.y = rot
	add_child(holder)
	for side in [-1.0, 1.0]:
		var slope := BoxMesh.new()
		slope.size = Vector3(w, 0.22, d * 0.62)
		slope.material = mat
		var mi := Meshes.instance(slope, holder, Vector3(0, 0.75, side * d * 0.26))
		mi.rotation.x = side * 0.5
		# upturned eave tips
		for end in [-1.0, 1.0]:
			_part(origin, rot, "box", Vector3(end * (w * 0.5 - 0.2), y + 0.15, side * d * 0.54), Vector3(0.9, 0.16, 0.5), Color("#2c3038"), Vector3(0, 0, end * 24))
	_part(origin, rot, "box", Vector3(0, y + 1.55, 0), Vector3(w * 0.96, 0.3, 0.35), Color("#24282e"))

func _object(o: Dictionary) -> void:
	var x: float = o.pos[0]
	var z: float = o.pos[1]
	var rot: float = o.get("rot", 0)
	var at := Vector3(x, height_at(x, z), z)
	var stone := Color("#8a8478")
	var wood := Color("#7c2c22")
	var paper := Color("#d8ccaa")
	var jade := Color("#2c7c64")
	match o.type:
		"hanok":
			_solid(at, rot, Vector3(0, 0.3, 0), Vector3(10, 0.6, 7), stone)
			_solid(at, rot, Vector3(0, 2.1, -1.0), Vector3(8.6, 3.0, 3.8), paper)
			for px in [-4.3, -2.15, 0.0, 2.15, 4.3]:
				_part(at, rot, "cyl", Vector3(px, 2.1, 2.3), Vector3(0.18, 3.0, 8), wood)
				_part(at, rot, "box", Vector3(px, 2.1, 0.93), Vector3(0.22, 3.0, 0.14), wood)
			_part(at, rot, "box", Vector3(0, 3.65, 0.4), Vector3(9.4, 0.35, 4.6), jade)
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
				_part(at, rot, "cone", Vector3(px, 8.2, -3.0), Vector3(1.1, 1.6, 4), gold)
			_part(at, rot, "cyl", Vector3(0, 6.0, -4.0), Vector3(2.2, 0.3, 18), gold, Vector3(90, 0, 0))
			# The seven-armed figure of Min-Hapi.
			_part(at, rot, "cone", Vector3(0, 2.4, -3.0), Vector3(1.3, 3.4, 10), Color("#f0ece0"))
			_part(at, rot, "box", Vector3(0, 4.2, -3.0), Vector3(1.0, 1.4, 0.6), emerald)
			_part(at, rot, "ball", Vector3(0, 5.4, -3.0), Vector3(0.45, 0.5, 0), emerald)
			_part(at, rot, "ball", Vector3(0, 5.3, -2.8), Vector3(0.5, 0.75, 0), Color("#101010"))
			_part(at, rot, "ball", Vector3(0, 5.45, -2.6), Vector3(0.36, 0.42, 0), emerald)
			for ex in [-0.13, 0.13]:
				_part(at, rot, "ball", Vector3(ex, 5.5, -2.24), Vector3(0.06, 0.05, 0), Color("#ffd040"))
			_part(at, rot, "cone", Vector3(0, 6.4, -2.9), Vector3(0.35, 1.3, 8), gold)
			for i in 7:
				var ang := -30.0 + i * 40.0
				var dir := Vector3(cos(deg_to_rad(ang)), sin(deg_to_rad(ang)), 0)
				_part(at, rot, "box", Vector3(0, 4.3, -3.2) + dir * 1.3, Vector3(2.0, 0.22, 0.22), emerald, Vector3(0, 0, ang))
				_part(at, rot, "ball", Vector3(0, 4.3, -3.2) + dir * 2.4, Vector3(0.2, 0.2, 0), gold)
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
			add_child(dish)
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
			var bag := Color("#96845c")
			_solid(at, rot, Vector3(0, 0.55, 0), Vector3(3.6, 1.1, 0.9), bag)
			for i in 4:
				_part(at, rot, "ball", Vector3(-1.35 + i * 0.9, 1.15, 0), Vector3(0.5, 0.2, 0), bag.lightened(0.1))
			_solid(at, rot, Vector3(2.5, 0.6, 0.2), Vector3(1.2, 1.2, 1.2), Color("#5c6038"))
		"pine":
			_part(at, rot, "cyl", Vector3(0, 1.3, 0), Vector3(0.25, 2.6, 6), Color("#5c3c24"))
			var leaf := Color("#2c4c2c")
			_part(at, rot, "cone", Vector3(0, 3.4, 0), Vector3(2.0, 2.6, 7), leaf)
			_part(at, rot, "cone", Vector3(0, 4.8, 0), Vector3(1.4, 2.2, 7), leaf.lightened(0.08))
			_collider(at + Vector3(0, 1.3, 0), Vector3(0.6, 2.6, 0.6))

func _process(delta: float) -> void:
	for s in _spinners:
		s.rotation.y += delta * 0.8
