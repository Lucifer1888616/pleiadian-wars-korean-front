extends Node
## Renders the scenery sheets, "sc_<kind>", from the same builders that shape
## the 3D maps. xvfb-run godot --path . res://tools/bake_scenery.tscn -- <raw>
## then tools/finish_sprites.py.

var out := ""

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DB.settings.style = "ps2"
	for kind in Scenery.KINDS:
		await _sheet(kind, false)
		if kind in ["pine", "rock", "bush"]:
			await _sheet(kind, true)
	print("BAKE scenery done")
	get_tree().quit()

## One piece of scenery standing at the origin.
func _piece(kind: String, look: int, snowy: bool) -> Node3D:
	var root := Node3D.new()
	if kind == "supply":
		var pack := Pickup.new()
		root.add_child(pack)
		pack.ready.connect(func(): pack.set_physics_process(false))
		pack.set_physics_process.call_deferred(false)
		return root
	var map := BattleMap.new()
	map.theme = {"snow": snowy}
	map._statics = Geo.new()
	# each look is seeded by where it is built, then carried back to the middle
	var at := Vector3(11.0 + look * 7.31, 0, 5.0 + look * 3.77)
	match kind:
		"pine":
			map._surface = "foliage"
			map._pine(at)
		"tree":
			map._surface = "foliage"
			map._broadleaf(at)
		"bush":
			map._surface = "foliage"
			map._bush(at)
		"rock":
			map._surface = "rock"
			map._rock(at, 0.0)
		"barrels":
			map._surface = "metal"
			map._barrels(at, 0.0)
		"crates":
			map._surface = "wood"
			map._shape_object({"type": "crates", "pos": [0.0, 0.0]})
			at = Vector3(0.5, 0, 0)
		"truck":
			map._surface = "paint"
			map._truck(at, 0.0)
	var mesh := MeshInstance3D.new()
	mesh.mesh = map._statics.commit()
	mesh.position = -at
	root.add_child(mesh)
	map._body.free()
	map.free()
	return root

func _sheet(kind: String, snowy: bool) -> void:
	var spec: Dictionary = Scenery.KINDS[kind]
	var cell: Vector2i = spec.cell
	var across: int = spec.across
	var angles: bool = kind in ["barrels", "crates", "truck", "supply"]
	var view := SubViewport.new()
	view.size = Vector2i(cell.x * across, cell.y)
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c0c0c8")
	env.ambient_light_energy = 0.95
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.35
	view.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = cell.y * float(spec.pixel)
	cam.position = Vector3(0, 0, 100)
	cam.far = 300.0
	view.add_child(cam)
	cam.make_current()
	var width: float = cell.x * float(spec.pixel)
	for i in across:
		var stage := Node3D.new()
		stage.position = Vector3((i - (across - 1) * 0.5) * width, -cell.y * float(spec.pixel) * 0.5 + float(spec.below), 0)
		stage.rotation.x = deg_to_rad(5.0)
		view.add_child(stage)
		var piece := _piece(kind, 0 if angles else i, snowy)
		var turn := Node3D.new()
		if angles:
			turn.rotation.y = i * TAU / across - PI
		turn.add_child(piece)
		stage.add_child(turn)
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("%s/%s.png" % [out, Scenery.sheet_name(kind, snowy)])
	view.queue_free()
