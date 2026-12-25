class_name Geo
## Procedural mesh builder: tubes, ellipsoids and rounded boxes with smooth
## normals, grouped into one surface per material, optionally skinned.

var skinned := false
## Below 1 builds a coarse copy: fewer sides, no bevels, tiny pieces dropped.
var detail := 1.0
var _tools := {}

func _tool(mat: String) -> SurfaceTool:
	if not _tools.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[mat] = st
	return _tools[mat]

## bind is [bone_a, bone_b, weight_b]
func _vertex(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, bind: Array) -> void:
	st.set_color(c)
	st.set_normal(n)
	if skinned:
		st.set_bones(PackedInt32Array([bind[0], bind[1], 0, 0]))
		st.set_weights(PackedFloat32Array([1.0 - bind[2], bind[2], 0.0, 0.0]))
	st.add_vertex(p)

## Adds a quad grid given as rows of [position, normal, colour, bind]; the winding
## is chosen per triangle so that it faces along the normals.
func _grid(mat: String, rows: Array) -> void:
	var st := _tool(mat)
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for j in a.size() - 1:
			for tri in [[a[j], b[j], b[j + 1]], [a[j], b[j + 1], a[j + 1]]]:
				var face: Vector3 = (tri[1][0] - tri[0][0]).cross(tri[2][0] - tri[0][0])
				if face.length_squared() < 1e-12:
					continue
				# Godot treats clockwise triangles as front faces.
				var order: Array = [0, 1, 2] if face.dot(tri[0][1] + tri[1][1] + tri[2][1]) < 0.0 else [0, 2, 1]
				for k in order:
					_vertex(st, tri[k][0], tri[k][1], tri[k][2], tri[k][3])

## A tube through `rings`, each [centre, radius_side, radius_depth, colour, bind].
## The axis may point any way; both ends are closed.
func tube(mat: String, rings: Array, sides := 10, rough := 0.0) -> void:
	if detail < 1.0:
		var widest := 0.0
		for r in rings:
			widest = maxf(widest, maxf(r[1], r[2]))
		if widest < 0.018:
			return
		sides = maxi(int(sides * detail), 4)
		if rings.size() > 4:
			var fewer: Array = []
			for i in rings.size():
				if i % 2 == 0 or i == rings.size() - 1:
					fewer.append(rings[i])
			rings = fewer
	var rows: Array = []
	var n := rings.size()
	for i in n:
		var r: Array = rings[i]
		var axis: Vector3 = (rings[mini(i + 1, n - 1)][0] - rings[maxi(i - 1, 0)][0]).normalized()
		var side := axis.cross(Vector3.BACK if absf(axis.z) < 0.9 else Vector3.UP).normalized()
		var depth := side.cross(axis).normalized()
		var prev: Array = rings[maxi(i - 1, 0)]
		var next: Array = rings[mini(i + 1, n - 1)]
		var run: float = maxf(prev[0].distance_to(next[0]), 0.001)
		var slope: float = ((prev[1] + prev[2]) - (next[1] + next[2])) * 0.5 / run
		var row: Array = []
		var bind: Array = r[4] if r.size() > 4 else [0, 0, 0.0]
		for j in sides + 1:
			var a := TAU * (j % sides) / sides
			var jag := 1.0 + rough * sin(j % sides * 7.3 + i * 3.1)
			var p: Vector3 = r[0] + side * cos(a) * r[1] * jag + depth * sin(a) * r[2] * jag
			var nrm: Vector3 = (side * cos(a) / maxf(r[1], 0.001) + depth * sin(a) / maxf(r[2], 0.001)).normalized()
			row.append([p, (nrm + axis * slope).normalized(), r[3], bind])
		rows.append(row)
	_grid(mat, rows)
	for end in [0, n - 1]:
		var r: Array = rings[end]
		if r[1] < 0.002:
			continue
		var out: Vector3 = (r[0] - rings[1 if end == 0 else n - 2][0]).normalized()
		var rim: Array = []
		var mid: Array = []
		for v in rows[end]:
			rim.append([v[0], out, v[2], v[3]])
			mid.append([r[0], out, v[2], v[3]])
		_grid(mat, [mid, rim])

func ellipsoid(mat: String, c: Vector3, r: Vector3, color: Color, bind := [0, 0, 0.0], lat := 8, lon := 12, rough := 0.0) -> void:
	if detail < 1.0:
		if maxf(r.x, maxf(r.y, r.z)) < 0.03:
			return
		lat = maxi(int(lat * detail), 3)
		lon = maxi(int(lon * detail), 5)
	var rows: Array = []
	for i in lat + 1:
		var phi := -PI * 0.5 + PI * i / lat
		var row: Array = []
		for j in lon + 1:
			var th := TAU * (j % lon) / lon
			var u := Vector3(cos(phi) * cos(th), sin(phi), cos(phi) * sin(th))
			var jag := 1.0 + rough * sin(float(j % lon) * 5.1 + i * 9.7) * cos(phi)
			row.append([c + u * r * jag, (u / r).normalized(), color, bind])
		rows.append(row)
	_grid(mat, rows)

## Box with rounded edges of radius `bevel`.
func box(mat: String, c: Vector3, size: Vector3, color: Color, rot := Basis.IDENTITY, bevel := 0.0, bind := [0, 0, 0.0]) -> void:
	if detail < 1.0:
		if maxf(size.x, maxf(size.y, size.z)) < 0.08:
			return
		bevel = 0.0
	var h := size * 0.5
	bevel = minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	var inner := h - Vector3.ONE * bevel
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for s in [-1.0, 1.0]:
			var us: Array = [-h[u], h[u]] if bevel <= 0.0 else [-h[u], -inner[u], inner[u], h[u]]
			var vs: Array = [-h[v], h[v]] if bevel <= 0.0 else [-h[v], -inner[v], inner[v], h[v]]
			var rows: Array = []
			for a in us:
				var row: Array = []
				for b in vs:
					var p := Vector3.ZERO
					p[axis] = h[axis] * s
					p[u] = a
					p[v] = b
					var n := Vector3.ZERO
					n[axis] = s
					if bevel > 0.0:
						var q := p.clamp(-inner, inner)
						n = (p - q).normalized()
						p = q + n * bevel
					row.append([c + rot * p, rot * n, color, bind])
				rows.append(row)
			_grid(mat, rows)

func commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat in _tools:
		var st: SurfaceTool = _tools[mat]
		st.index()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Meshes.material(mat))
	return mesh
