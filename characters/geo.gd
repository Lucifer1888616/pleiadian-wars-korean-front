class_name Geo
## Procedural mesh builder: tubes, ellipsoids and rounded boxes with smooth
## normals, grouped into one surface per material, optionally skinned.

var skinned := false
## Above 1 gives curved pieces more sides.
var smooth := 1.0
## Cell size for baked crevice shading; 0 bakes only the soft top-to-bottom light.
var occlusion := 0.0
## Height below which paint takes on road dust and mud; 0 leaves it clean.
var mud := 0.0
## Set by builders that have already chosen their own abstract shapes and colours.
var exact := false
## Below 1 builds a coarse copy: fewer sides, no bevels, tiny pieces dropped.
var detail := 1.0
## When set, vertices also get atlas UVs inside `region` (see Geo.CELLS).
var textured := false
var region := "plain"

## name -> [x, y, size] in the 512 pixel character atlas
const CELLS := {"face": [0, 0, 256], "torso": [256, 0, 128], "legs": [384, 0, 128], "sleeve": [256, 128, 128], "boots": [384, 128, 128],
	"metal": [0, 256, 128], "cloth": [128, 256, 128], "scales": [256, 256, 128], "hair": [384, 256, 128], "pouch": [0, 384, 128],
	"armor": [128, 384, 128], "plain": [256, 384, 128], "wood": [384, 384, 128]}
## material -> vertex arrays, filled directly (far quicker than a SurfaceTool)
var _surfaces := {}

class Surface:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var index := PackedInt32Array()

func _surface(mat: String) -> Surface:
	var out: Surface = _surfaces.get(mat)
	if out == null:
		out = Surface.new()
		_surfaces[mat] = out
	return out

## Adds a quad grid given as rows of [position, normal, colour, bind, (uv)]; the
## winding is chosen per triangle so that it faces along the normals.
func _grid(mat: String, rows: Array) -> void:
	var out := _surface(mat)
	var first := out.v.size()
	var wide: int = rows[0].size()
	var cell: Array = CELLS[region] if textured else []
	var corner := Vector2.ZERO
	var span := 0.0
	if textured:
		corner = Vector2(cell[0] + 1.5, cell[1] + 1.5)
		span = cell[2] - 3.0
	var soft := occlusion <= 0.0 and mat != "glow" and not DB.abstract()
	var middle := Vector2(0.5, 0.5)
	for row in rows:
		for q in row:
			var normal: Vector3 = q[1]
			var colour: Color = q[2]
			if soft:
				var light := 0.86 + 0.16 * (normal.y * 0.5 + 0.5)
				colour = Color(colour.r * light, colour.g * light, colour.b * light, colour.a)
			out.v.append(q[0])
			out.n.append(normal)
			out.c.append(colour)
			var uv: Vector2 = q[4] if q.size() > 4 else middle
			out.uv.append((corner + uv * span) / Vector2(512.0, 1024.0) if textured else uv)
			if skinned:
				var bind: Array = q[3]
				var blend: float = bind[2]
				out.bones.append(bind[0])
				out.bones.append(bind[1])
				out.bones.append(0)
				out.bones.append(0)
				out.weights.append(1.0 - blend)
				out.weights.append(blend)
				out.weights.append(0.0)
				out.weights.append(0.0)
	var v := out.v
	var n := out.n
	for i in rows.size() - 1:
		for j in wide - 1:
			var a := first + i * wide + j
			var b := a + wide
			for tri in 2:
				var p := a
				var q := b if tri == 0 else b + 1
				var r := b + 1 if tri == 0 else a + 1
				var face := (v[q] - v[p]).cross(v[r] - v[p])
				if face.length_squared() < 1e-12:
					continue
				# Godot treats clockwise triangles as front faces.
				out.index.append(p)
				if face.dot(n[p] + n[q] + n[r]) < 0.0:
					out.index.append(q)
					out.index.append(r)
				else:
					out.index.append(r)
					out.index.append(q)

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
	if DB.abstract() and not exact:
		if sides > 4:
			sides = clampi(sides / 3, 4, 7)
	elif smooth > 1.0 and sides >= 6:
		sides = int(sides * smooth)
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
	elif smooth > 1.0:
		lat = int(lat * smooth)
		lon = int(lon * smooth)
	if DB.abstract() and not exact:
		lat = 2 if maxf(r.x, r.z) < 1.0 else 4
		lon = 4 if maxf(r.x, r.z) < 1.0 else 8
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
	if DB.abstract():
		bevel = 0.0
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
	if DB.abstract() and mat in ["needles", "leafcard"]:
		return
	var out := _surface(mat)
	var first := out.v.size()
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for k in 4:
		out.v.append(corners[k])
		out.n.append(normal)
		out.c.append(color.darkened(shade) if k in [0, 3] else color)
		out.uv.append(uvs[k])
	for k in [0, 1, 2, 0, 2, 3]:
		out.index.append(first + k)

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

## A flat five-pointed star facing along the basis Z.
func star(mat: String, centre: Vector3, radius: float, color: Color, rot := Basis.IDENTITY) -> void:
	var middle := [centre, rot.z, color, [0, 0, 0.0]]
	for i in 10:
		var edge: Array = []
		for k in [i, i + 1]:
			var a: float = TAU * k / 10.0
			var r: float = radius * (1.0 if k % 2 == 0 else 0.42)
			edge.append([centre + rot * Vector3(sin(a) * r, cos(a) * r, 0), rot.z, color, [0, 0, 0.0]])
		_grid(mat, [[middle, middle], edge])

## A broken stone: a coarse ball pushed about at random, each face kept flat so
## that it catches the light like a split surface.
func boulder(mat: String, centre: Vector3, radii: Vector3, color: Color, rng: RandomNumberGenerator, rot := Basis.IDENTITY) -> void:
	var lat := 5
	var lon := 9
	var points: Array = []
	for i in lat + 1:
		var row: Array = []
		var v := PI * i / lat
		for j in lon:
			var u := TAU * (j + (i % 2) * 0.5) / lon
			var d := Vector3(sin(v) * cos(u), -cos(v), sin(v) * sin(u))
			var r := rng.randf_range(0.72, 1.18)
			# squash towards a block, so that it has shoulders and flat flanks
			d = Vector3(signf(d.x) * pow(absf(d.x), 0.7), signf(d.y) * pow(absf(d.y), 0.7), signf(d.z) * pow(absf(d.z), 0.7))
			row.append(centre + rot * (d * radii * (r if i > 0 and i < lat else 1.0)))
		points.append(row)
	for i in lat:
		for j in lon:
			var a: Vector3 = points[i][j]
			var b: Vector3 = points[i][(j + 1) % lon]
			var c: Vector3 = points[i + 1][(j + 1) % lon]
			var d2: Vector3 = points[i + 1][j]
			for tri in [[a, b, c], [a, c, d2]]:
				var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0])
				if n.length_squared() < 1e-10:
					continue
				n = n.normalized()
				if n.dot((tri[0] + tri[1] + tri[2]) / 3.0 - centre) < 0.0:
					n = -n
				var tone := color.darkened(rng.randf_range(0.0, 0.14))
				var corners: Array = []
				for q in tri:
					corners.append([q, n, tone, [0, 0, 0.0]])
				_grid(mat, [[corners[0], corners[1]], [corners[2], corners[2]]])

## Surfaces that glow or are flat cards keep their colours as given.
const UNSHADED := ["glow", "needles", "leafcard"]

## One surface with the given material (used for atlas-textured models).
func commit_with(material: Material) -> ArrayMesh:
	return _finish(func(_mat: String) -> Material: return material)

func commit() -> ArrayMesh:
	return _finish(func(mat: String) -> Material: return Meshes.material(mat))

## Assembles the surfaces, first baking creases and overlaps when `occlusion`
## is set (the soft top-to-bottom light is otherwise applied as parts are added).
func _finish(material_for: Callable) -> ArrayMesh:
	if DB.abstract():
		return _finish_abstract(material_for)
	var filled := {}
	if occlusion > 0.0:
		var scale := 1.0 / occlusion
		for surface in _surfaces.values():
			for p in (surface as Surface).v:
				filled[Vector3i((p * scale).floor())] = true
	var mesh := ArrayMesh.new()
	for mat in _surfaces:
		var from: Surface = _surfaces[mat]
		if from.index.is_empty():
			continue
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = from.v
		arr[Mesh.ARRAY_NORMAL] = from.n
		arr[Mesh.ARRAY_COLOR] = from.c
		arr[Mesh.ARRAY_TEX_UV] = from.uv
		if skinned:
			arr[Mesh.ARRAY_BONES] = from.bones
			arr[Mesh.ARRAY_WEIGHTS] = from.weights
		arr[Mesh.ARRAY_INDEX] = from.index
		if occlusion > 0.0 and mat not in UNSHADED:
			_shade(arr, filled)
		if mud > 0.0 and mat not in UNSHADED:
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			for i in v.size():
				var k := clampf((mud - v[i].y) / mud, 0.0, 1.0)
				if k > 0.0:
					var patch := 0.35 + 0.4 * absf(sin(v[i].x * 5.3 + v[i].z * 3.1))
					c[i] = c[i].lerp(Color(0.46, 0.36, 0.25, c[i].a), k * patch)
			arr[Mesh.ARRAY_COLOR] = c
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material_for.call(mat))
	return mesh

## Flat facets, each with its own normal, in palette colour.
func _finish_abstract(material_for: Callable) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var seen := {}
	for mat in _surfaces:
		var from: Surface = _surfaces[mat]
		if from.index.is_empty():
			continue
		var count := from.index.size()
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		v.resize(count)
		n.resize(count)
		c.resize(count)
		for t in range(0, count, 3):
			var a := from.v[from.index[t]]
			var normal := (from.v[from.index[t + 2]] - a).cross(from.v[from.index[t + 1]] - a).normalized()
			for k in 3:
				var i := from.index[t + k]
				v[t + k] = from.v[i]
				n[t + k] = normal
				var colour := from.c[i]
				if not exact:
					if not seen.has(colour):
						seen[colour] = Meshes.abstract_color(colour)
					colour = seen[colour]
				c[t + k] = colour
				if skinned:
					for b in 4:
						bones.append(from.bones[i * 4 + b])
						weights.append(from.weights[i * 4 + b])
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		if skinned:
			arr[Mesh.ARRAY_BONES] = bones
			arr[Mesh.ARRAY_WEIGHTS] = weights
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material_for.call(mat))
	return mesh

## A vertex darkens for each nearby cell, out along its normal, that holds surface.
func _shade(arr: Array, filled: Dictionary) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var scale := 1.0 / occlusion
	var reach := occlusion * 2.3
	for i in v.size():
		var normal := n[i]
		var at := v[i] + normal * reach
		var light := 0.86 + 0.16 * (normal.y * 0.5 + 0.5)
		if filled.has(Vector3i((at * scale).floor())):
			light *= 0.8
		if filled.has(Vector3i(((at + Vector3(normal.y, normal.z, normal.x) * reach) * scale).floor())):
			light *= 0.88
		if filled.has(Vector3i(((at - Vector3(normal.z, normal.x, normal.y) * reach) * scale).floor())):
			light *= 0.88
		var col := c[i]
		c[i] = Color(col.r * light, col.g * light, col.b * light, col.a)
	arr[Mesh.ARRAY_COLOR] = c
