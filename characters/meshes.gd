class_name Meshes
## Shared materials and the part-list builder used by props and vehicles.

static var _mats := {}

## surface key -> [albedo detail, normal map, triplanar scale, normal depth, roughness, metallic]
const SURFACES := {
	"default": ["grain", "grain_n", 0.7, 0.35, 0.8, 0.0],
	"cloth": ["cloth", "cloth_n", 3.0, 0.7, 0.95, 0.0],
	"skin": ["grain", "grain_n", 4.0, 0.15, 0.6, 0.0],
	"scales": ["scales", "scales_n", 4.0, 1.0, 0.45, 0.1],
	"leather": ["grain", "grain_n", 3.0, 0.5, 0.5, 0.0],
	"metal": ["grain", "grain_n", 0.9, 0.25, 0.42, 0.55],
	"paint": ["grime", "grain_n", 0.35, 0.3, 0.55, 0.25],
	"stone": ["stone", "stone_n", 0.35, 1.0, 0.9, 0.0],
	"wood": ["wood", "wood_n", 0.6, 0.6, 0.75, 0.0],
	"plaster": ["grime", "grain_n", 0.3, 0.5, 0.95, 0.0],
	"tile": ["roof", "roof_n", 0.5, 1.0, 0.6, 0.1],
	"foliage": ["leaves", "leaves_n", 0.8, 1.0, 0.95, 0.0],
	"rock": ["grime", "stone_n", 0.3, 0.9, 0.9, 0.0],
}

## Each faction's one colour in the abstract style.
const SIGNATURE := {"kpa": Color("#d8321c"), "rok": Color("#1c58c8"), "pleiadian": Color("#eceef2"),
	"minhapi": Color("#14946c"), "kharzathi": Color("#6c2c9c"), "cape": Color("#6c2c9c")}

## Snaps any colour to a small poster palette.
static func abstract_color(c: Color) -> Color:
	var out: Color
	if c.v > 0.8 and c.s < 0.3:
		return c   # pale tints stay as they are, so that ice never reads as blue
	if DB.front():
		# field colours: the same hue, dulled, in a few steps of light
		var muted := Color.from_hsv(c.h, minf(c.s, 0.8) * 0.68, clampf(snappedf(c.v, 0.11), 0.11, 0.9))
		muted.a = c.a
		return muted
	if c.s < 0.16 or c.v < 0.14:
		out = Color("#f2ead4") if c.v > 0.72 else (Color("#7c8494") if c.v > 0.36 else Color("#1c1c28"))
	else:
		var hues := [0.015, 0.075, 0.125, 0.36, 0.48, 0.6, 0.76, 0.93, 1.015]
		var h: float = hues[0]
		for k in hues:
			if absf(k - c.h) < absf(h - c.h):
				h = k
		var v := 0.95 if c.v > 0.66 else (0.76 if c.v > 0.36 else 0.5)
		out = Color.from_hsv(fposmod(h, 1.0), 0.76, v)
	out.a = c.a
	return out

static func material(key := "default") -> StandardMaterial3D:
	var classic: bool = DB.ps2()
	var id := key + str(DB.settings.style)
	if _mats.has(id):
		return _mats[id]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if DB.abstract():
		m.roughness = 1.0
		m.metallic_specular = 0.0
		if key == "glow":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mats[id] = m
		return m
	if key in ["needles", "leafcard"]:
		m.albedo_texture = load("res://assets/textures/%s.png" % key)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.45
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 1.0
		if classic:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	elif key == "glow":
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		var s: Array = SURFACES.get(key, SURFACES.default)
		# PS2 look: painted vehicle plates, no normal maps, Gouraud shading
		var albedo: String = "hull" if key == "paint" else s[0]
		m.albedo_texture = load("res://assets/textures/%s.png" % albedo)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * float(s[2])
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if classic:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		else:
			m.normal_enabled = true
			m.normal_texture = load("res://assets/textures/%s.png" % s[1])
			m.normal_scale = s[3]
			m.roughness = s[4]
			m.metallic = s[5]
	_mats[id] = m
	return m

static var _skin := {}

## Face cell offset, skin tone, hair and tied-back hair for each soldier variant.
## The last entry is the shade of fair hair: gold, silver, pale gold, deep gold.
const VARIANTS := [[Vector2(0, 0), 1.0, "#14100c", false, "#e0c478"], [Vector2(0, 0.5), 0.9, "#4a4642", false, "#d4d8e0"],
	[Vector2(0.5, 0.5), 1.05, "#1c120a", true, "#f0dca0"], [Vector2(0, 0.75), 0.82, "#2c1e10", false, "#b4904c"]]

## Atlas material shared by soldiers and hand-held weapons.
static func atlas_material(variant := 0) -> Material:
	if DB.abstract():
		return material("default")
	var classic: bool = DB.ps2()
	var id := "%s/%d" % [classic, variant]
	if not _skin.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/character.gdshader" if classic else "res://shaders/character_hd.gdshader")
		m.set_shader_parameter("atlas", load("res://assets/textures/atlas.png"))
		var v: Array = VARIANTS[variant]
		var hair := Color(v[2])
		m.set_shader_parameter("face_offset", v[0])
		m.set_shader_parameter("tone", v[1])
		m.set_shader_parameter("hair_color", Vector3(hair.r, hair.g, hair.b))
		m.set_shader_parameter("bun", v[3])
		var fair := Color(v[4])
		m.set_shader_parameter("fair_hair", Vector3(fair.r, fair.g, fair.b))
		_skin[id] = m
	return _skin[id]

static func flat_material(c: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## parts: [shape, center, size, colour, (rotation degrees), (surface)]
## shape: "box", "cyl" (size = radius, height, sides), "cone", "ball"
static func build(parts: Array, surface := "default", mud := 0.0) -> ArrayMesh:
	var g := Geo.new()
	g.mud = mud
	# the crease-shading cell follows the size of the thing being built
	var span := 0.0
	for p in parts:
		var at: Vector3 = p[1]
		span = maxf(span, at.length() + (p[2] as Vector3).x * 0.5)
	g.occlusion = clampf(span * 0.04, 0.03, 0.16)
	g.smooth = 1.25
	for p in parts:
		add_part(g, p, surface)
	return g.commit()

static func add_part(g: Geo, p: Array, surface: String) -> void:
	var c: Vector3 = p[1]
	var size: Vector3 = p[2]
	var col: Color = p[3]
	var rot: Vector3 = p[4] if p.size() > 4 else Vector3.ZERO
	var mat: String = p[5] if p.size() > 5 else surface
	var b := Basis.from_euler(rot * PI / 180.0)
	match p[0]:
		"lathe":
			# p[6] is a list of [offset, radius] or [offset, side, depth]; size.x = sides
			var rings: Array = []
			for r in p[6]:
				rings.append([c + b * (r[0] as Vector3), r[1], r[2] if r.size() > 2 else r[1], col])
			g.tube(mat, rings, int(size.x))
		"prism":
			# size.x is the width; p[6] is the side profile
			g.prism(mat, c, size.x, p[6], col, b)
		"box":
			var least := minf(size.x, minf(size.y, size.z))
			g.box(mat, c, size, col, b, minf(least * 0.22, 0.09) if least > 0.12 else 0.0)
		"cyl", "cone":
			var sides := int(size.z)
			sides = sides * 2 if sides >= 8 else sides
			var half := b * Vector3(0, size.y * 0.5, 0)
			if p[0] == "cone":
				g.tube(mat, [[c - half, size.x, size.x, col], [c + half, 0.001, 0.001, col]], sides)
			else:
				var lip := minf(size.x, size.y) * 0.12
				var up := b * Vector3(0, lip, 0)
				g.tube(mat, [[c - half, size.x - lip, size.x - lip, col], [c - half + up, size.x, size.x, col],
					[c + half - up, size.x, size.x, col], [c + half, size.x - lip, size.x - lip, col]], sides)
		"ball":
			g.ellipsoid(mat, c, Vector3(size.x, size.y, size.x), col)
		"star":
			g.star(mat, c, size.x, col, b)

static func instance(mesh: Mesh, parent: Node3D, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi
