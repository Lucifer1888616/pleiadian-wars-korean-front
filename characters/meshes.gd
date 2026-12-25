class_name Meshes
## Low-poly procedural geometry. Boxes and prisms are merged into one vertex-coloured
## ArrayMesh per part, so a soldier costs only five draw calls.

static var _mat: StandardMaterial3D
static var _cache := {}

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.roughness = 0.75
		_mat.metallic_specular = 0.35
	return _mat

static func flat_material(c: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## parts: [shape, center, size, colour, (rotation degrees)]
## shape: "box", "cyl" (size = radius, height, sides), "cone", "ball"
static func build(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		var prim: PrimitiveMesh
		var size: Vector3 = p[2]
		match p[0]:
			"box":
				var b := BoxMesh.new()
				b.size = size
				prim = b
			"cyl", "cone":
				var c := CylinderMesh.new()
				c.bottom_radius = size.x
				c.top_radius = 0.0 if p[0] == "cone" else size.x
				c.height = size.y
				c.radial_segments = int(size.z)
				c.rings = 0
				prim = c
			"ball":
				var s := SphereMesh.new()
				s.radius = size.x
				s.height = size.y * 2.0
				s.radial_segments = 8
				s.rings = 4
				prim = s
		var rot: Vector3 = p[4] if p.size() > 4 else Vector3.ZERO
		var xf := Transform3D(Basis.from_euler(rot * PI / 180.0), p[1])
		var arr := prim.get_mesh_arrays()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var col: Color = p[3]
		for i in idx:
			st.set_color(col)
			st.set_normal(xf.basis * norms[i])
			st.add_vertex(xf * verts[i])
	st.set_material(material())
	return st.commit()

static func instance(mesh: Mesh, parent: Node3D, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

## Returns {torso, leg, arm, gun, blade} meshes for a look. Cached per key.
static func soldier(key: String, colors: Dictionary, helmet: String, class_id: String, look := "") -> Dictionary:
	var k := key + "/" + class_id + "/" + look
	if _cache.has(k):
		return _cache[k]
	var u := Color(colors.uniform)
	var a := Color(colors.armor)
	var s := Color(colors.skin)
	var t := Color(colors.accent)
	var g := Color(colors.glow)
	var boot := u.darkened(0.6)
	var bulk := 1.2 if class_id in ["heavy", "special"] else 1.0
	var torso := [
		["box", Vector3(0, 1.15, 0), Vector3(0.52 * bulk, 0.62, 0.3 * bulk), u],
		["box", Vector3(0, 1.24, -0.03), Vector3(0.54 * bulk, 0.34, 0.32 * bulk), a],
		["box", Vector3(0, 0.86, 0), Vector3(0.5, 0.1, 0.32), boot],
		["box", Vector3(0, 0.86, -0.17), Vector3(0.1, 0.08, 0.02), t],
		["ball", Vector3(0, 1.66, 0), Vector3(0.17, 0.19, 0), s],
		["box", Vector3(-0.06, 1.68, -0.16), Vector3(0.05, 0.03, 0.03), Color.BLACK],
		["box", Vector3(0.06, 1.68, -0.16), Vector3(0.05, 0.03, 0.03), Color.BLACK]]
	match helmet:
		"steel":
			torso.append(["ball", Vector3(0, 1.79, 0), Vector3(0.22, 0.13, 0), u.darkened(0.15)])
			torso.append(["cyl", Vector3(0, 1.76, 0), Vector3(0.24, 0.03, 10), u.darkened(0.3)])
			torso.append(["box", Vector3(0, 1.82, -0.21), Vector3(0.07, 0.07, 0.02), Color("#d01818")])
		"crest":
			torso.append(["ball", Vector3(0, 1.75, 0.03), Vector3(0.2, 0.17, 0), a])
			torso.append(["box", Vector3(0, 1.93, 0.04), Vector3(0.04, 0.12, 0.3), t])
			torso.append(["box", Vector3(0, 1.55, 0.14), Vector3(0.3, 0.3, 0.06), Color("#e8d890")])
		"nemes":
			torso.append(["ball", Vector3(0, 1.77, 0.02), Vector3(0.2, 0.15, 0), t])
			torso.append(["box", Vector3(-0.2, 1.57, 0.03), Vector3(0.09, 0.34, 0.2), a.darkened(0.45)])
			torso.append(["box", Vector3(0.2, 1.57, 0.03), Vector3(0.09, 0.34, 0.2), a.darkened(0.45)])
			torso.append(["cyl", Vector3(0, 1.45, -0.02), Vector3(0.24, 0.05, 10), t])
			torso.append(["ball", Vector3(0, 1.86, -0.17), Vector3(0.04, 0.04, 0), g])
		"reptile":
			torso.append(["box", Vector3(0, 1.62, -0.18), Vector3(0.24, 0.12, 0.2), s.darkened(0.1)])
			torso.append(["box", Vector3(-0.15, 1.75, -0.02), Vector3(0.09, 0.09, 0.12), s.lightened(0.15)])
			torso.append(["box", Vector3(0.15, 1.75, -0.02), Vector3(0.09, 0.09, 0.12), s.lightened(0.15)])
			torso.append(["box", Vector3(0, 1.86, 0.06), Vector3(0.05, 0.12, 0.24), a])
			torso.append(["box", Vector3(0, 1.2, 0.2), Vector3(0.1, 0.45, 0.1), s])
		"hair":
			torso.append(["ball", Vector3(0, 1.73, 0.04), Vector3(0.2, 0.19, 0), Color("#e8d088")])
			torso.append(["box", Vector3(0, 1.52, 0.15), Vector3(0.28, 0.38, 0.08), Color("#e8d088")])
		"atef":
			torso.append(["cyl", Vector3(0, 2.02, 0), Vector3(0.09, 0.42, 8), Color("#f4f0e4")])
			torso.append(["ball", Vector3(0, 2.25, 0), Vector3(0.07, 0.07, 0), t])
			for px in [-0.15, 0.15]:
				torso.append(["box", Vector3(px, 2.02, 0), Vector3(0.07, 0.42, 0.04), t, Vector3(0, 0, -px * 70)])
	_add_look(torso, look, colors)
	if class_id in ["engineer", "support", "heavy"]:
		torso.append(["box", Vector3(0, 1.2, 0.27), Vector3(0.38, 0.42, 0.2), boot.lightened(0.15)])
		torso.append(["cyl", Vector3(0.12, 1.48, 0.27), Vector3(0.05, 0.2, 6), g])
	if class_id == "officer" or class_id.begins_with("hero"):
		torso.append(["box", Vector3(0, 1.05, 0.2), Vector3(0.56, 0.95, 0.05), a.darkened(0.2)])
		torso.append(["box", Vector3(-0.32, 1.45, 0), Vector3(0.18, 0.08, 0.24), t])
		torso.append(["box", Vector3(0.32, 1.45, 0), Vector3(0.18, 0.08, 0.24), t])
	var gun_len := {"marksman": 1.15, "heavy": 0.95, "engineer": 0.55}.get(class_id, 0.75) as float
	var out := {
		"torso": build(torso),
		"leg": build([["box", Vector3(0, -0.36, 0), Vector3(0.2 * bulk, 0.72, 0.22), u.darkened(0.12)],
			["box", Vector3(0, -0.76, -0.04), Vector3(0.22 * bulk, 0.18, 0.32), boot]]),
		"arm": build([["box", Vector3(0, -0.2, 0), Vector3(0.14, 0.46, 0.16), u],
			["box", Vector3(0, -0.46, -0.04), Vector3(0.12, 0.12, 0.14), s],
			["box", Vector3(0, 0.0, 0), Vector3(0.17 * bulk, 0.1, 0.19 * bulk), a]]),
		"gun": build([["box", Vector3(0, 0, -gun_len * 0.4), Vector3(0.09, 0.13, gun_len), Color("#26221e")],
			["box", Vector3(0, -0.04, 0.05), Vector3(0.08, 0.16, 0.24), Color("#5a3a20")],
			["box", Vector3(0, 0.08, -gun_len * 0.45), Vector3(0.05, 0.05, gun_len * 0.4), g]]),
		"staff": build([["cyl", Vector3(0, 0, -0.45), Vector3(0.03, 1.9, 6), t, Vector3(90, 0, 0)],
			["ball", Vector3(0, 0, -1.45), Vector3(0.11, 0.11, 0), g.lightened(0.3)],
			["cyl", Vector3(0, 0, -1.33), Vector3(0.14, 0.03, 8), t, Vector3(90, 0, 0)]]),
		"blade": build([["box", Vector3(0, 0, -0.62), Vector3(0.05, 0.05, 1.05), g.lightened(0.4)],
			["box", Vector3(0, 0, -0.04), Vector3(0.09, 0.09, 0.2), t]])}
	_cache[k] = out
	return out

## Faction and hero silhouettes, so sides read apart at a distance.
static func _add_look(torso: Array, look: String, colors: Dictionary) -> void:
	var u := Color(colors.uniform)
	var a := Color(colors.armor)
	var s := Color(colors.skin)
	var t := Color(colors.accent)
	var g := Color(colors.glow)
	match look:
		"kpa":
			# long greatcoat skirt, red collar tabs, chest belt
			torso.append(["box", Vector3(0, 0.66, 0), Vector3(0.56, 0.34, 0.34), u.darkened(0.08)])
			torso.append(["box", Vector3(0, 1.43, -0.17), Vector3(0.3, 0.07, 0.03), a])
			torso.append(["box", Vector3(0, 1.17, -0.185), Vector3(0.07, 0.66, 0.02), Color("#4a2c18"), Vector3(0, 0, 38)])
		"rok":
			# broad squared pauldrons and a whip aerial
			for px in [-0.34, 0.34]:
				torso.append(["box", Vector3(px, 1.48, 0), Vector3(0.24, 0.1, 0.34), a])
			torso.append(["box", Vector3(0.18, 1.75, 0.2), Vector3(0.025, 0.75, 0.025), Color("#202020")])
			torso.append(["ball", Vector3(0.18, 2.13, 0.2), Vector3(0.04, 0.04, 0), g])
		"pleiadian":
			torso.append(["box", Vector3(0, 1.74, 0.11), Vector3(0.32, 0.22, 0.1), Color("#e8d088")])
			for px in [-0.33, 0.33]:
				torso.append(["cone", Vector3(px, 1.6, 0.02), Vector3(0.09, 0.3, 5), g.lightened(0.4), Vector3(0, 0, -px * 80)])
			torso.append(["ball", Vector3(0, 1.3, -0.19), Vector3(0.06, 0.06, 0), g])
		"minhapi":
			if colors.skin != "#1e8a62":
				torso.append(["box", Vector3(0, 0.66, 0), Vector3(0.54, 0.34, 0.34), Color("#f0ece0")])
				torso.append(["box", Vector3(0, 0.66, -0.19), Vector3(0.14, 0.36, 0.02), t])
				torso.append(["cyl", Vector3(0, 1.45, -0.02), Vector3(0.27, 0.04, 12), t])
			else:
				_goddess(torso, s, t)
		"kharzathi":
			# heavy tail, jutting snout, dorsal spines
			torso.append(["box", Vector3(0, 0.66, 0.34), Vector3(0.18, 0.18, 0.62), s, Vector3(32, 0, 0)])
			torso.append(["box", Vector3(0, 0.38, 0.72), Vector3(0.11, 0.11, 0.44), s.darkened(0.15), Vector3(18, 0, 0)])
			torso.append(["box", Vector3(0, 1.57, -0.3), Vector3(0.18, 0.08, 0.12), s])
			for i in 3:
				torso.append(["cone", Vector3(0, 1.45 - i * 0.2, 0.22), Vector3(0.07, 0.22, 4), a.lightened(0.2), Vector3(60, 0, 0)])
		"shield":
			torso.append(["cyl", Vector3(-0.58, 1.1, -0.28), Vector3(0.42, 0.07, 12), t, Vector3(90, 0, 0)])
			torso.append(["ball", Vector3(-0.58, 1.1, -0.32), Vector3(0.12, 0.08, 0), g])
		"cape":
			torso.append(["box", Vector3(0, 0.95, 0.28), Vector3(0.66, 1.2, 0.05), a.darkened(0.25), Vector3(8, 0, 0)])
			_add_look(torso, "kharzathi", colors)

## Min-Hapi: long black hair, golden eyes, Wesekh collar, white linen and five
## arms here; with the two animated arms she has exactly seven.
static func _goddess(torso: Array, skin: Color, gold: Color) -> void:
	var linen := Color("#f4f0e4")
	var hair := Color("#0a0808")
	torso.append(["box", Vector3(0, 1.73, 0.08), Vector3(0.38, 0.3, 0.2), hair])
	torso.append(["box", Vector3(0, 1.32, 0.2), Vector3(0.34, 0.66, 0.08), hair])
	for px in [-0.06, 0.06]:
		torso.append(["box", Vector3(px, 1.68, -0.182), Vector3(0.055, 0.032, 0.012), Color("#ffd030")])
		torso.append(["box", Vector3(px * 1.9, 1.68, -0.17), Vector3(0.05, 0.014, 0.012), hair])
	torso.append(["cyl", Vector3(0, 1.45, -0.02), Vector3(0.3, 0.05, 14), gold])
	torso.append(["cyl", Vector3(0, 1.43, -0.02), Vector3(0.24, 0.07, 14), Color("#2090a0")])
	torso.append(["box", Vector3(0, 0.62, 0), Vector3(0.56, 0.44, 0.36), linen])
	var arms := [[-1, 35.0], [1, 35.0], [-1, -10.0], [1, -10.0], [0, 90.0]]
	for spec in arms:
		var side: int = spec[0]
		var ang := deg_to_rad(spec[1])
		var dir := Vector3(cos(ang) * side, sin(ang), 0)
		var root := Vector3(0.22 * side, 1.32 if side else 1.75, 0.18)
		var roll: float = spec[1] * side if side else 90.0
		torso.append(["box", root + dir * 0.38, Vector3(0.7, 0.1, 0.1), skin, Vector3(0, 0, roll)])
		torso.append(["box", root + dir * 0.6, Vector3(0.07, 0.13, 0.13), gold, Vector3(0, 0, roll)])
		torso.append(["ball", root + dir * 0.78, Vector3(0.08, 0.08, 0), skin])
