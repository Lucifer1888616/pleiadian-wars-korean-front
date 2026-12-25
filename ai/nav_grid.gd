class_name NavGrid
## Grid navigation built from the map's solid footprints (AStarGrid2D).

const CELL := 2.0
var astar: AStarGrid2D
var half := 120.0

func build(size: float, blockers: Array, inflate: float) -> void:
	half = size * 0.5
	var n := int(size / CELL)
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, n, n)
	astar.cell_size = Vector2(CELL, CELL)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for r in blockers:
		var g: Rect2 = (r as Rect2).grow(inflate)
		var a := cell(Vector3(g.position.x, 0, g.position.y))
		var b := cell(Vector3(g.end.x, 0, g.end.y))
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				if g.has_point(world2(Vector2i(x, y))):
					astar.set_point_solid(Vector2i(x, y), true)

func cell(p: Vector3) -> Vector2i:
	var n := astar.region.size.x
	return Vector2i(clampi(int((p.x + half) / CELL), 0, n - 1), clampi(int((p.z + half) / CELL), 0, n - 1))

func world2(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * CELL - half, (c.y + 0.5) * CELL - half)

func is_blocked(p: Vector3) -> bool:
	return astar.is_point_solid(cell(p))

func nearest_free(c: Vector2i) -> Vector2i:
	if not astar.is_point_solid(c):
		return c
	for r in range(1, 8):
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if astar.region.has_point(q) and not astar.is_point_solid(q):
					return q
	return c

## World-space waypoints (y = 0), skipping cells that lie on a clear straight line.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var ids := astar.get_id_path(nearest_free(cell(from)), nearest_free(cell(to)), true)
	var out := PackedVector3Array()
	var anchor := 0
	for i in range(1, ids.size()):
		if i == ids.size() - 1 or not _clear(ids[anchor], ids[i + 1]):
			var w := world2(ids[i])
			out.append(Vector3(w.x, 0, w.y))
			anchor = i
	return out

func _clear(a: Vector2i, b: Vector2i) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in range(1, steps):
		var p := Vector2(a).lerp(Vector2(b), float(i) / steps)
		for off in [Vector2(-0.3, -0.3), Vector2(0.3, 0.3), Vector2(-0.3, 0.3), Vector2(0.3, -0.3)]:
			var q: Vector2 = (p + off).round()
			if astar.is_point_solid(Vector2i(q)):
				return false
	return true
