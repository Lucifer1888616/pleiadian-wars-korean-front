class_name WeaponModels
## One model per weapon, grip at the origin, muzzle towards -Z.

static var _cache := {}

static func mesh(id: String, glow: Color, accent: Color) -> ArrayMesh:
	var key := id + glow.to_html() + accent.to_html() + str(DB.settings.style)
	if _cache.has(key):
		return _cache[key]
	var g := Geo.new()
	g.textured = true
	g.region = "metal"
	g.smooth = 1.4
	g.occlusion = 0.018
	var steel := Color("#2c2c30")
	var dark := Color("#141416")
	var wood := Color("#6c4020")
	var tube := func(mat: String, y: float, z0: float, z1: float, r: float, c: Color) -> void:
		g.tube(mat, [[Vector3(0, y, z0), r, r, c], [Vector3(0, y, z1), r, r, c]], 10)
	var part := func(mat: String, pos: Vector3, size: Vector3, c: Color, tilt := 0.0) -> void:
		g.region = "wood" if mat == "wood" else ("boots" if mat == "leather" else "metal")
		g.box(mat, pos, size, c, Basis(Vector3.RIGHT, tilt), 0.012)
		g.region = "metal"
	var grip := func() -> void:
		part.call("leather", Vector3(0, -0.075, 0.05), Vector3(0.036, 0.11, 0.05), dark, -0.3)
		part.call("metal", Vector3(0, -0.045, -0.005), Vector3(0.012, 0.012, 0.075), steel)
	## A side profile in (z, y) pairs, extruded to `width`.
	var shape := func(area: String, width: float, points: Array, c: Color) -> void:
		g.region = area
		g.prism("metal", Vector3.ZERO, width, points, c)
		g.region = "metal"
	var sling := func(front: Vector3, rear: Vector3, hang: float) -> void:
		var strap: Array = []
		for k in 7:
			var f := k / 6.0
			strap.append([front.lerp(rear, f) - Vector3(0, sin(f * PI) * hang, 0), 0.004, 0.013, Color("#6c5c3c")])
		g.region = "cloth"
		g.tube("cloth", strap, 4)
		g.region = "metal"
	var walnut := Color("#74421f")
	match id:
		"rifle":
			# receiver, wood furniture, curved magazine, gas tube and fixed sights
			shape.call("metal", 0.046, [Vector2(-0.2, -0.028), Vector2(-0.2, 0.034), Vector2(0.075, 0.034), Vector2(0.105, -0.005), Vector2(0.09, -0.03)], steel)
			tube.call("metal", 0.028, -0.19, 0.07, 0.022, steel.lightened(0.08))
			shape.call("wood", 0.038, [Vector2(0.08, 0.02), Vector2(0.37, 0.006), Vector2(0.38, -0.118), Vector2(0.33, -0.112), Vector2(0.1, -0.032)], walnut)
			shape.call("metal", 0.042, [Vector2(0.374, 0.008), Vector2(0.392, 0.004), Vector2(0.394, -0.12), Vector2(0.378, -0.12)], dark)
			shape.call("wood", 0.032, [Vector2(0.025, -0.03), Vector2(0.065, -0.03), Vector2(0.1, -0.128), Vector2(0.062, -0.14)], walnut.darkened(0.15))
			tube.call("metal", -0.05, -0.04, 0.02, 0.006, dark)
			shape.call("metal", 0.026, [Vector2(-0.05, -0.028), Vector2(-0.125, -0.028), Vector2(-0.158, -0.122), Vector2(-0.085, -0.122)], dark)
			shape.call("metal", 0.026, [Vector2(-0.085, -0.122), Vector2(-0.158, -0.122), Vector2(-0.215, -0.215), Vector2(-0.152, -0.24)], dark)
			shape.call("wood", 0.05, [Vector2(-0.42, -0.02), Vector2(-0.2, -0.03), Vector2(-0.2, 0.014), Vector2(-0.42, 0.012)], walnut)
			g.region = "wood"
			tube.call("wood", 0.036, -0.205, -0.37, 0.018, walnut.lightened(0.08))
			g.region = "metal"
			tube.call("metal", 0.036, -0.37, -0.47, 0.01, steel)
			tube.call("metal", 0.008, -0.42, -0.66, 0.0105, steel)
			tube.call("metal", 0.008, -0.66, -0.715, 0.0155, dark)
			part.call("metal", Vector3(0, 0.02, -0.475), Vector3(0.026, 0.05, 0.026), steel)
			shape.call("metal", 0.012, [Vector2(-0.625, 0.008), Vector2(-0.61, 0.066), Vector2(-0.6, 0.066), Vector2(-0.585, 0.008)], dark)
			part.call("metal", Vector3(0, 0.052, -0.19), Vector3(0.024, 0.022, 0.05), dark)
			part.call("metal", Vector3(0.028, 0.012, -0.03), Vector3(0.006, 0.012, 0.07), steel.lightened(0.25))
			# the atomic cell, a small lamp in the side of the receiver
			part.call("glow", Vector3(-0.026, 0.004, -0.11), Vector3(0.008, 0.016, 0.05), glow)
			sling.call(Vector3(-0.026, -0.005, -0.4), Vector3(-0.024, -0.085, 0.32), 0.07)
		"photon", "emerald":
			var shell := Color("#e8ecf4") if id == "photon" else Color("#146844")
			grip.call()
			g.tube("metal", [[Vector3(0, -0.03, 0.3), 0.018, 0.035, shell], [Vector3(0, -0.005, 0.12), 0.036, 0.062, shell], [Vector3(0, 0.005, -0.22), 0.04, 0.055, shell], [Vector3(0, 0.01, -0.44), 0.022, 0.028, accent]], 8)
			for y in [0.035, -0.02]:
				tube.call("metal", y, -0.4, -0.66, 0.009, accent)
			tube.call("glow", 0.008, -0.38, -0.7, 0.008, glow)
			for i in 3:
				g.tube("glow", [[Vector3(0, 0.012, -0.08 - i * 0.09), 0.047, 0.064, glow], [Vector3(0, 0.012, -0.095 - i * 0.09), 0.047, 0.064, glow]], 8)
		"plasma":
			grip.call()
			g.tube("metal", [[Vector3(0, -0.01, 0.24), 0.028, 0.05, dark], [Vector3(0, 0.01, 0.0), 0.06, 0.075, steel.darkened(0.3)], [Vector3(0, 0.005, -0.3), 0.048, 0.055, dark], [Vector3(0, 0.0, -0.42), 0.03, 0.03, steel]], 6)
			for side in [-0.035, 0.035]:
				g.tube("metal", [[Vector3(side, -0.02, -0.3), 0.014, 0.018, accent], [Vector3(side * 0.5, -0.01, -0.62), 0.004, 0.006, steel]], 6)
			g.ellipsoid("glow", Vector3(0, 0.055, -0.08), Vector3(0.028, 0.04, 0.08), glow)
			tube.call("glow", 0.0, -0.4, -0.52, 0.015, glow)
		"repeater":
			grip.call()
			part.call("metal", Vector3(0, 0.005, -0.02), Vector3(0.09, 0.11, 0.34), steel)
			shape.call("wood", 0.044, [Vector2(0.14, 0.03), Vector2(0.35, 0.01), Vector2(0.36, -0.11), Vector2(0.3, -0.1), Vector2(0.15, -0.03)], walnut)
			sling.call(Vector3(-0.04, -0.01, -0.45), Vector3(-0.02, -0.09, 0.3), 0.09)
			g.tube("paint", [[Vector3(-0.035, -0.11, -0.08), 0.085, 0.085, Color("#3c4028")], [Vector3(0.035, -0.11, -0.08), 0.085, 0.085, Color("#3c4028")]], 16)
			tube.call("metal", 0.015, -0.18, -0.52, 0.034, dark)
			tube.call("metal", 0.015, -0.5, -0.74, 0.016, steel)
			for i in 5:
				tube.call("metal", 0.015, -0.24 - i * 0.055, -0.26 - i * 0.055, 0.044, steel)
			for side in [-0.04, 0.04]:
				g.tube("metal", [[Vector3(side, -0.01, -0.6), 0.008, 0.008, steel], [Vector3(side * 2.4, -0.2, -0.62), 0.008, 0.008, steel]], 6)
		"launcher":
			grip.call()
			tube.call("paint", 0.075, 0.36, -0.62, 0.072, Color("#4c5434"))
			tube.call("metal", 0.075, -0.6, -0.68, 0.09, steel)
			tube.call("metal", 0.075, 0.34, 0.44, 0.098, steel)
			g.tube("paint", [[Vector3(0, 0.075, -0.68), 0.058, 0.058, Color("#8c2820")], [Vector3(0, 0.075, -0.8), 0.004, 0.004, Color("#8c2820")]], 12)
			part.call("metal", Vector3(-0.09, 0.13, -0.1), Vector3(0.03, 0.06, 0.12), steel)
		"marksman":
			grip.call()
			shape.call("metal", 0.046, [Vector2(-0.22, -0.028), Vector2(-0.22, 0.036), Vector2(0.09, 0.036), Vector2(0.11, -0.028)], steel)
			shape.call("wood", 0.04, [Vector2(0.09, 0.022), Vector2(0.21, -0.004), Vector2(0.41, 0.008), Vector2(0.42, -0.125), Vector2(0.36, -0.12), Vector2(0.11, -0.04)], walnut)
			sling.call(Vector3(-0.02, -0.035, -0.42), Vector3(-0.02, -0.11, 0.33), 0.08)
			part.call("wood", Vector3(0, -0.012, -0.32), Vector3(0.048, 0.05, 0.24), wood)
			tube.call("metal", 0.008, -0.22, -0.98, 0.012, dark)
			tube.call("metal", 0.088, 0.08, -0.2, 0.024, dark)
			tube.call("metal", 0.088, -0.19, -0.25, 0.033, steel)
			tube.call("glow", 0.088, -0.25, -0.256, 0.026, glow)
			for z in [0.02, -0.13]:
				part.call("metal", Vector3(0, 0.052, z), Vector3(0.016, 0.05, 0.02), steel)
		"scatter":
			grip.call()
			part.call("metal", Vector3(0, 0.0, -0.04), Vector3(0.07, 0.09, 0.24), steel)
			shape.call("wood", 0.042, [Vector2(0.07, 0.025), Vector2(0.3, -0.02), Vector2(0.31, -0.13), Vector2(0.25, -0.125), Vector2(0.08, -0.04)], walnut)
			part.call("wood", Vector3(0, -0.03, -0.27), Vector3(0.072, 0.06, 0.14), wood)
			for x in [-0.022, 0.022]:
				g.tube("metal", [[Vector3(x, 0.018, -0.16), 0.022, 0.022, dark], [Vector3(x, 0.018, -0.46), 0.022, 0.022, dark], [Vector3(x, 0.018, -0.5), 0.03, 0.03, accent]], 10)
		"pistol":
			part.call("leather", Vector3(0, -0.07, 0.04), Vector3(0.034, 0.11, 0.05), wood, -0.3)
			part.call("metal", Vector3(0, 0.005, -0.05), Vector3(0.042, 0.06, 0.21), steel)
			tube.call("metal", 0.012, -0.14, -0.25, 0.012, dark)
			tube.call("glow", 0.045, 0.0, -0.09, 0.009, glow)
		"repair":
			grip.call()
			part.call("paint", Vector3(0, 0.0, -0.06), Vector3(0.08, 0.1, 0.26), Color("#b07818"))
			tube.call("metal", 0.0, -0.18, -0.34, 0.022, steel)
			for i in 3:
				g.tube("glow", [[Vector3(0, 0, -0.36 - i * 0.035), 0.05 - i * 0.012, 0.05 - i * 0.012, glow], [Vector3(0, 0, -0.372 - i * 0.035), 0.05 - i * 0.012, 0.05 - i * 0.012, glow]], 12)
		"blade":
			g.tube("leather", [[Vector3(0, 0, 0.11), 0.022, 0.022, dark], [Vector3(0, 0, -0.07), 0.02, 0.02, dark]], 10)
			g.ellipsoid("metal", Vector3(0, 0, 0.13), Vector3.ONE * 0.028, accent)
			part.call("metal", Vector3(0, 0, -0.085), Vector3(0.04, 0.15, 0.025), accent)
			g.tube("glow", [[Vector3(0, 0, -0.1), 0.008, 0.034, glow.lightened(0.55)], [Vector3(0, 0, -0.85), 0.007, 0.028, glow.lightened(0.35)], [Vector3(0, 0, -1.08), 0.001, 0.001, glow]], 6)
		"staff":
			g.tube("metal", [[Vector3(0, 0, 0.6), 0.02, 0.02, accent], [Vector3(0, 0, -0.9), 0.022, 0.022, accent]], 10)
			for z in [0.55, 0.1, -0.2, -0.86]:
				tube.call("metal", 0.0, z, z - 0.05, 0.032, accent.darkened(0.3))
			g.ellipsoid("glow", Vector3(0, 0, -1.04), Vector3.ONE * 0.075, glow.lightened(0.25))
			for side in [-1.0, 1.0]:
				g.tube("metal", [[Vector3(side * 0.02, 0, -0.9), 0.016, 0.016, accent], [Vector3(side * 0.13, 0, -1.02), 0.014, 0.014, accent], [Vector3(side * 0.04, 0, -1.19), 0.003, 0.003, accent]], 6)
	# glowing parts keep their own unlit material
	var out := g.commit()
	for i in out.get_surface_count():
		if out.surface_get_material(i) != Meshes.material("glow"):
			out.surface_set_material(i, Meshes.atlas_material())
	_cache[key] = out
	return out
