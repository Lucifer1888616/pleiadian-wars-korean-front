extends Node
## Renders every vehicle into sprite sheets: "veh_<kind>_<faction>" for the body
## and "..._top" for a turret. Columns are the 16 angles; rows are the frames of
## motion seen from low, then the same from above.
## xvfb-run godot --path . res://tools/bake_vehicles.tscn -- <raw folder>
## then tools/finish_sprites.py, as for the soldiers.

var out := ""

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DB.settings.style = "ps2"
	for fid in DB.factions:
		for kind in Sprites.VEHICLES:
			var spec: Dictionary = Sprites.VEHICLES[kind]
			await _sheet(kind, fid, "veh_%s_%s" % [kind, fid], false, spec.frames)
			if spec.turret:
				await _sheet(kind, fid, "veh_%s_%s_top" % [kind, fid], true, 2)
	print("BAKE vehicles done")
	get_tree().quit()

## The vehicle posed for frame `f`: the body, or only the turret and gun.
func _model(kind: String, fid: String, turret: bool, f: int, frames: int) -> Node3D:
	var faction: Dictionary = DB.factions[fid]
	var spec: Dictionary = Sprites.VEHICLES[kind]
	VehicleModels.anim_phase = 0.0 if turret else float(f) / frames
	var parts := VehicleModels.build(kind, str(faction.get("look", "")), faction.colors)
	var root := Node3D.new()
	var mesh := func(piece: String) -> Mesh:
		return Meshes.build(parts[piece], "metal" if piece == "barrel" else "paint", 1.3 if piece == "hull" and kind == "tank" else 0.0) if parts[piece] else null
	if not turret:
		if parts.hull:
			Meshes.instance(mesh.call("hull"), root)
		if parts.rotor:
			var rotor := Node3D.new()
			rotor.position.y = 0.9
			rotor.rotation.y = float(f) / frames * TAU / 12.0
			root.add_child(rotor)
			Meshes.instance(mesh.call("rotor"), rotor)
		var cycle := float(f) / frames * TAU
		for i in parts.legs.size():
			var leg := Node3D.new()
			leg.position = parts.legs[i].at
			root.add_child(leg)
			var opposite: bool = i == 1 if parts.legs.size() == 2 else i in [1, 2]
			leg.rotation.x = sin(cycle) * (-0.45 if opposite else 0.45) * (1.0 if parts.legs.size() == 2 else 0.6)
			Meshes.instance(Meshes.build(parts.legs[i].parts, "paint"), leg)
	if turret or not spec.turret:
		var top := Node3D.new()
		top.position.y = parts.turret_y
		root.add_child(top)
		if parts.top:
			Meshes.instance(mesh.call("top"), top)
		if parts.barrel:
			# the second turret frame is the gun run back on firing
			Meshes.instance(mesh.call("barrel"), top, Vector3(0, 0.3, 0.5 if turret and f == 1 else 0.0))
	VehicleModels.anim_phase = 0.0
	return root

func _sheet(kind: String, fid: String, name: String, turret: bool, frames: int) -> void:
	var spec: Dictionary = Sprites.VEHICLES[kind]
	var cell: Vector2i = spec.cell
	var rows: int = frames * Sprites.VPITCH.size()
	var view := SubViewport.new()
	view.size = cell * Vector2i(Sprites.VCOLUMNS, rows)
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c0c0c8")
	env.ambient_light_energy = 0.9
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 1.4
	view.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = rows * cell.y * Sprites.VPIXEL
	cam.position = Vector3(0, 0, 200)
	cam.far = 500.0
	view.add_child(cam)
	cam.make_current()
	var size := Vector2(cell) * Sprites.VPIXEL
	for row in rows:
		var f := row % frames
		var pitch := deg_to_rad(float(Sprites.VPITCH[row / frames]))
		for col in Sprites.VCOLUMNS:
			# each cell is its own little stage, tipped toward the camera
			var stage := Node3D.new()
			stage.position = Vector3((col - (Sprites.VCOLUMNS - 1) * 0.5) * size.x, ((rows - 1) * 0.5 - row) * size.y, 0)
			stage.rotation.x = pitch
			view.add_child(stage)
			var model := _model(kind, fid, turret, f, frames)
			var turn := Node3D.new()
			turn.rotation.y = col * TAU / Sprites.VCOLUMNS - PI
			model.position.y = -float(spec.middle)
			turn.add_child(model)
			stage.add_child(turn)
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	view.queue_free()
