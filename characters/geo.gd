class_name Geo
## Procedural mesh builder: tubes, ellipsoids and rounded boxes with smooth
## normals, grouped into one surface per material, optionally skinned.

var skinned := false
## Below 1 builds a coarse copy: fewer sides, no bevels, tiny pieces dropped.
var detail := 1.0
## When set, vertices also get atlas UVs inside `region` (see Geo.CELLS).
var textured := false
var region := "plain"

## name -> [x, y, size] in the 512 pixel character atlas
const CELLS := {"face": [0, 0, 256], "torso": [256, 0, 128], "legs": [384, 0, 128], "sleeve": [256, 128, 128], "boots": [384, 128, 128],
	"metal": [0, 256, 128], "cloth": [128, 256, 128], "scales": [256, 256, 128], "hair": [384, 256, 128], "pouch": [0, 384, 128],
	"armor": [128, 384, 128], "plain": [256, 384, 128], "wood": [384, 384, 128]}
var _tools := {}

func _tool(mat: String) -> SurfaceTool:
	if not _tools.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[mat] = st
	return _tools[mat]

## bind is [bone_a, bone_b, weight_b]
func _vertex(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, bind: Array, uv := Vector2(0.5, 0.5)) -> void:
	if textured:
		var cell: Array = CELLS[region]
		st.set_uv((Vector2(cell[0], cell[1]) + Vector2(1.5, 1.5) + uv * (cell[2] - 3.0)) / Vector2(512.0, 1024.0))
	st.set_color(c)
	st.set_normal(n)
	if skinned:
		st.set_bones(PackedInt32Array([bind[0], bind[1], 0, 0]))
		st.set_weights(PackedFloat32Array([1.0 - bind[2], bind[2], 0.0, 0.0]))
	st.add_vertex(p)

## Adds a quad grid given as rows of [position, normal, colour, bind, (uv)]; the winding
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
					_vertex(st, tri[k][0], tri[k][1], tri[k][2], tri[k][3], tri[k][4] if tri[k].size() > 4 else Vector2(0.5, 0.5))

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
	var low := INF
	var high := -INF
	for r in rings:
		low = minf(low, r[0].y)
		high = maxf(high, r[0].y)
	var upright: bool = high - low > absf(rings[n - 1][0].z - rings[0][0].z) and high - low > 0.02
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
			var v: float = (high - r[0].y) / (high - low) if upright else float(i) / maxi(n - 1, 1)
			row.append([p, (nrm + axis * slope).normalized(), r[3], bind, Vector2(float(j) / sides, v)])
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
			rim.append([v[0], out, v[2], v[3], v[4]])
			mid.append([r[0], out, v[2], v[3], v[4]])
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
			row.append([c + u * r * jag, (u / r).normalized(), color, bind, Vector2(float(j) / lon, 1.0 - float(i) / lat)])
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
					var uv := Vector2(p[u] / size[u] + 0.5, p[v] / size[v] + 0.5)
					if axis == 0:
						uv = Vector2(uv.y, 1.0 - uv.x)
					elif axis == 2:
						uv = Vector2(uv.x, 1.0 - uv.y)
					row.append([c + rot * p, rot * n, color, bind, uv])
				rows.append(row)
			_grid(mat, rows)

## Extrudes a convex side profile of (z, y) points across `width`.
func prism(mat: String, c: Vector3, width: float, profile: Array, color: Color, rot := Basis.IDENTITY) -> void:
	var mid := Vector2.ZERO
	for q in profile:
		mid += q
	mid /= profile.size()
	var at := func(x: float, q: Vector2) -> Vector3:
		return c + rot * Vector3(x, q.y, q.x)
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for q in profile:
		low = low.min(q)
		high = high.max(q)
	var uv := func(q: Vector2) -> Vector2:
		return Vector2((q.x - low.x) / maxf(high.x - low.x, 0.001), (high.y - q.y) / maxf(high.y - low.y, 0.001))
	for i in profile.size():
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[(i + 1) % profile.size()]
		var out := Vector2(b.y - a.y, a.x - b.x).normalized()
		if out.dot((a + b) * 0.5 - mid) < 0.0:
			out = -out
		var n: Vector3 = rot * Vector3(0, out.y, out.x)
		var h := width * 0.5
		_grid(mat, [[[at.call(-h, a), n, color, [0, 0, 0.0], uv.call(a)], [at.call(h, a), n, color, [0, 0, 0.0], uv.call(a) + Vector2(0, 0.1)]],
			[[at.call(-h, b), n, color, [0, 0, 0.0], uv.call(b)], [at.call(h, b), n, color, [0, 0, 0.0], uv.call(b) + Vector2(0, 0.1)]]])
		for side in [-1.0, 1.0]:
			var face: Vector3 = rot * Vector3(side, 0, 0)
			_grid(mat, [[[at.call(side * h, mid), face, color, [0, 0, 0.0], uv.call(mid)], [at.call(side * h, mid), face, color, [0, 0, 0.0], uv.call(mid)]],
				[[at.call(side * h, a), face, color, [0, 0, 0.0], uv.call(a)], [at.call(side * h, b), face, color, [0, 0, 0.0], uv.call(b)]]])

## A flat textured card, visible from both sides. Corners run round from the
## texture's bottom-left; `normal` sets how the light falls on it.
func card(mat: String, corners: Array, normal: Vector3, color: Color, shade := 0.0) -> void:
	var st := _tool(mat)
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(color.darkened(shade) if k in [0, 3] else color)
		st.set_normal(normal)
		st.set_uv(uvs[k])
		st.add_vertex(corners[k])

## A tapering four-sided block: `bottom` and `top` are half widths (x, z).
func frustum(mat: String, base: Vector3, bottom: Vector2, top: Vector2, height: float, color: Color, rot := Basis.IDENTITY) -> void:
	var ring := func(h: Vector2, y: float) -> Array:
		return [Vector3(-h.x, y, -h.y), Vector3(h.x, y, -h.y), Vector3(h.x, y, h.y), Vector3(-h.x, y, h.y)]
	var low: Array = ring.call(bottom, 0.0)
	var high: Array = ring.call(top, height)
	for i in 4:
		var j := (i + 1) % 4
		var n: Vector3 = rot * (low[j] - low[i]).cross(high[i] - low[i]).normalized()
		if n.dot(rot * ((low[i] + low[j]) * 0.5)) < 0.0:
			n = -n
		_grid(mat, [[[base + rot * low[i], n, color, [0, 0, 0.0]], [base + rot * low[j], n, color, [0, 0, 0.0]]],
			[[base + rot * high[i], n, color, [0, 0, 0.0]], [base + rot * high[j], n, color, [0, 0, 0.0]]]])
	var up: Vector3 = rot * Vector3.UP
	_grid(mat, [[[base + rot * high[0], up, color, [0, 0, 0.0]], [base + rot * high[1], up, color, [0, 0, 0.0]]],
		[[base + rot * high[3], up, color, [0, 0, 0.0]], [base + rot * high[2], up, color, [0, 0, 0.0]]]])

## One surface with the given material (used for atlas-textured models).
func commit_with(material: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat in _tools:
		var st: SurfaceTool = _tools[mat]
		st.index()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh

func commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat in _tools:
		var st: SurfaceTool = _tools[mat]
		st.index()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Meshes.material(mat))
	return mesh
