class_name Scenery
extends Node3D
## The retro look's scenery: trees, shrubs and rocks drawn as sprites that sway
## in the wind, bend as someone pushes through and shake when a shell lands.
## Sheets come from tools/bake_scenery.

## cell in pixels, metres a pixel, metres of the cell below the ground line, the
## pictures across the sheet (looks, or angles for things that face a way), and
## how far the top moves in the wind.
const KINDS := {
	"pine": {"cell": Vector2i(128, 224), "pixel": 0.045, "below": 0.3, "across": 4, "sway": 0.16},
	"tree": {"cell": Vector2i(160, 208), "pixel": 0.045, "below": 0.3, "across": 4, "sway": 0.22},
	"bush": {"cell": Vector2i(56, 40), "pixel": 0.04, "below": 0.2, "across": 4, "sway": 0.09},
	"rock": {"cell": Vector2i(120, 72), "pixel": 0.045, "below": 0.45, "across": 4, "sway": 0.0},
	"barrels": {"cell": Vector2i(64, 48), "pixel": 0.04, "below": 0.2, "across": 4, "sway": 0.0},
	"crates": {"cell": Vector2i(80, 72), "pixel": 0.04, "below": 0.2, "across": 4, "sway": 0.0},
	"truck": {"cell": Vector2i(176, 96), "pixel": 0.045, "below": 0.4, "across": 16, "sway": 0.0},
	"supply": {"cell": Vector2i(64, 40), "pixel": 0.022, "below": 0.1, "across": 8, "sway": 0.0},
}
const NATURAL := ["pine", "tree", "bush", "rock"]
const BLASTS := 4

var _spots := {}
var _materials: Array[ShaderMaterial] = []
var _blasts: Array[Vector4] = []
var _next_blast := 0
var snow := false

static func sheet_name(kind: String, snowy: bool) -> String:
	return "sc_%s%s" % [kind, "_snow" if snowy and kind in ["pine", "rock", "bush"] else ""]

## Takes over one tree, shrub or rock; false if it has no picture.
func add(kind: String, at: Vector3) -> bool:
	if kind not in NATURAL or Sprites.sheet(sheet_name(kind, snow)) == null:
		return false
	if not _spots.has(kind):
		_spots[kind] = []
	_spots[kind].append(at)
	return true

func count(kind: String) -> int:
	return _spots.get(kind, []).size()

## A soft shadow under each, so that nothing seems to float.
func _shadows() -> void:
	var all: Array = []
	for kind in _spots:
		var width: float = {"pine": 3.6, "tree": 3.8, "bush": 1.6, "rock": 3.6}[kind]
		for at in _spots[kind]:
			all.append([at, width])
	if all.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Effects.blob(1.0).mesh
	mm.instance_count = all.size()
	for i in all.size():
		var at: Vector3 = all[i][0]
		var w: float = all[i][1]
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(w, 1.0, w)), at + Vector3(0, 0.05, 0)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 80, 400))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

## Called once every object of the map has been offered.
func plant() -> void:
	_shadows()
	for i in BLASTS:
		_blasts.append(Vector4(0, 0, 0, 100.0))
	for kind in _spots:
		var spec: Dictionary = KINDS[kind]
		var quad := QuadMesh.new()
		quad.size = Vector2(spec.cell) * float(spec.pixel)
		quad.center_offset = Vector3(0, quad.size.y * 0.5 - float(spec.below), 0)
		var material := ShaderMaterial.new()
		material.shader = load("res://shaders/scenery.gdshader")
		material.set_shader_parameter("sheet", Sprites.sheet(sheet_name(kind, snow)))
		material.set_shader_parameter("across", float(spec.across))
		material.set_shader_parameter("sway", float(spec.sway))
		quad.material = material
		_materials.append(material)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = quad
		mm.instance_count = _spots[kind].size()
		for i in _spots[kind].size():
			var at: Vector3 = _spots[kind][i]
			var rng := RandomNumberGenerator.new()
			rng.seed = int(at.x * 53.0 + at.z * 29.0)
			var scale_ := rng.randf_range(0.85, 1.18)
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * scale_), at))
			mm.set_instance_custom_data(i, Color(float(rng.randi() % int(spec.across)), rng.randf(), rng.randf_range(0.85, 1.05), 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 80, 400))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

## Whether a point lies in the trunk or stems of a tree or shrub.
func foliage_at(at: Vector3) -> bool:
	for kind in ["pine", "tree", "bush"]:
		for spot in _spots.get(kind, []):
			if Vector2(at.x - spot.x, at.z - spot.z).length_squared() < 0.6 and at.y - spot.y < 3.0:
				return true
	return false

## Shares these movements with another material, such as the grass.
func follow(material: ShaderMaterial) -> void:
	_materials.append(material)

## A blast nearby sets the branches thrashing.
func blast(at: Vector3) -> void:
	if _blasts.is_empty():
		return
	_blasts[_next_blast] = Vector4(at.x, at.y, at.z, 0.0)
	_next_blast = (_next_blast + 1) % BLASTS

func _process(delta: float) -> void:
	for i in _blasts.size():
		_blasts[i].w += delta
	var pusher := Vector3(0, -1000, 0)
	var game := get_parent().get_parent() as Game
	if game and game.player and game.player.alive:
		pusher = game.player.global_position
	var lamps: Array[Vector4] = []
	var colours: Array[Color] = []
	for i in BLASTS:
		var n := Lighting.flashes.size() - 1 - i
		var f: Dictionary = Lighting.flashes[n] if n >= 0 else {}
		lamps.append(Vector4(f.pos.x, f.pos.y, f.pos.z, f.reach) if f else Vector4(0, -1000, 0, 1))
		colours.append(f.color * Lighting.strength(f) if f else Color.BLACK)
	for m in _materials:
		m.set_shader_parameter("tint", Lighting.tint)
		m.set_shader_parameter("lamps", lamps)
		m.set_shader_parameter("lamp_colours", colours)
		m.set_shader_parameter("pusher", pusher)
		m.set_shader_parameter("blasts", _blasts)
