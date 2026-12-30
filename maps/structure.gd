class_name Structure
extends StaticBody3D
## A piece of the battlefield that can be shot apart. Its mesh and colliders are
## its own; when it falls, rubble takes its place and the way is open.

## type -> [health, rubble colours, rubble height]
const KINDS := {
	"hanok": [520.0, ["#8a8478", "#d8ccaa", "#7c2c22", "#3c444e"], 0.9],
	"block": [2400.0, ["#c4b49c", "#a89880", "#8c8474", "#54504c"], 2.4],
	"wall": [380.0, ["#8a8478", "#6c685e", "#9c968a"], 0.7],
	"lab": [750.0, ["#565a66", "#3c4048", "#8a5a30"], 1.0],
	"radar": [320.0, ["#70767c", "#40464c", "#c02020"], 0.5],
	"truck": [220.0, ["#2c3020", "#24221e", "#56603a"], 0.5],
	"barrels": [40.0, ["#24201c", "#5c4838"], 0.2],
	"crates": [90.0, ["#94764a", "#6c5434"], 0.3],
}
## Bullets and energy bolts barely mark masonry; blasts do the work.
const SMALL_ARMS := 0.12

var game: Game
var map: BattleMap
var kind := "wall"
var health := 100.0
var destroyed := false
var footprints: Array = []
var bounds := AABB()
var _visual: Node3D
var _picture: SceneSprite

func setup(owner_map: BattleMap, type: String) -> void:
	map = owner_map
	kind = type
	health = KINDS[type][0]
	collision_layer = 1
	_visual = Node3D.new()
	add_child(_visual)

## Called once the parts have been laid down.
func finish(mesh: ArrayMesh, rects: Array) -> void:
	var mi := Meshes.instance(mesh, _visual)
	bounds = mi.mesh.get_aabb()
	footprints = rects

func holder() -> Node3D:
	return _visual

## Shows a drawn sprite in place of the built mesh, which still gives the bounds.
func dress(node: SceneSprite, at: Vector3) -> void:
	for c in _visual.get_children():
		(c as Node3D).visible = false
	_picture = node
	_visual.add_child(node)
	node.global_position = at
	var shade := Effects.blob(6.5 if node.kind == "truck" else 2.4)
	_visual.add_child(shade)
	shade.global_position = at + Vector3(0, 0.05, 0)

## Distance from a point to the nearest part of the structure's box.
func distance_to(p: Vector3) -> float:
	return p.distance_to(p.clamp(bounds.position, bounds.end))

func take_damage(amount: float, attacker: Soldier) -> void:
	if destroyed:
		return
	health -= amount
	if is_instance_valid(_picture):
		_picture.struck()
	if health <= 0.0:
		destroy(attacker)

func destroy(attacker: Soldier) -> void:
	if destroyed:
		return
	destroyed = true
	health = 0.0
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	var centre := bounds.get_center()
	var spec: Array = KINDS[kind]
	_visual.queue_free()
	_visual = Node3D.new()
	add_child(_visual)
	Meshes.instance(_rubble(spec), _visual)
	map.on_structure_destroyed(self)
	if game:
		var reach := maxf(bounds.size.x, bounds.size.z) * 0.5
		var ground := map.height_at(centre.x, centre.z)
		game.effects.collapse(centre, reach, Color(spec[1][0]), ground)
		game.effects.scorch(Vector3(centre.x, ground + 0.07, centre.z), reach * 2.2)
		game.shake_at(centre, clampf(reach * 0.12, 0.15, 0.8))
		if kind == "barrels":
			# after this frame, so that a chain of drums cannot recurse
			game.explode.call_deferred(centre, 6.5, 170.0, attacker, -1)
		else:
			Sfx.play_at("explosion", centre)

## A low heap inside each footprint. Seeded by position, so it is repeatable.
func _rubble(spec: Array) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(bounds.position.x * 131.0 + bounds.position.z * 17.0)
	var g := Geo.new()
	var floor_y := map.height_at(bounds.get_center().x, bounds.get_center().z)
	var rects: Array = footprints if footprints else [Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)]
	for r in rects:
		var area: float = r.size.x * r.size.y
		var mid: Vector2 = r.get_center()
		for i in clampi(int(area * 0.7), 6, 60):
			var at := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
			# heaped toward the middle
			var pile := 1.0 - minf(at.distance_to(mid) / maxf(r.size.length() * 0.5, 0.1), 1.0)
			var y := floor_y + rng.randf_range(0.0, float(spec[2])) * pile
			var s := Vector3(rng.randf_range(0.2, 1.1), rng.randf_range(0.12, 0.5), rng.randf_range(0.2, 0.9)) * (0.6 if area < 8.0 else 1.0)
			var tone := Color(spec[1][rng.randi() % spec[1].size()]).darkened(rng.randf_range(0.05, 0.4))
			var turn := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)))
			g.box("stone" if kind in ["block", "wall", "hanok"] else "paint", Vector3(at.x, y, at.y), s, tone, turn)
		if kind in ["hanok", "block", "wall"]:
			# broken stumps of wall and splintered timber still standing
			for i in 6:
				var edge := Vector2(rng.randf_range(r.position.x, r.end.x), r.position.y if i % 2 == 0 else r.end.y)
				var h := rng.randf_range(0.3, 1.0)
				g.box("stone", Vector3(edge.x, floor_y + h * 0.5, edge.y), Vector3(rng.randf_range(0.4, 1.4), h, 0.35), Color(spec[1][0]).darkened(rng.randf_range(0.2, 0.45)))
				g.tube("wood", [[Vector3(edge.x, floor_y, edge.y), 0.12, 0.12, Color("#2c1c14")],
					[Vector3(edge.x + rng.randf_range(-0.8, 0.8), floor_y + rng.randf_range(0.6, 1.8), edge.y + rng.randf_range(-0.8, 0.8)), 0.04, 0.04, Color("#181008")]], 6)
	return g.commit()
