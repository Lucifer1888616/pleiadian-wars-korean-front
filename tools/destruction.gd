extends Node
## Before, during and after a barrage. Renders into the folder given after `--`.

func _ready() -> void:
	seed(5)
	var out := OS.get_cmdline_user_args()[0]
	var app: Node = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	app.start_battle({"map": "kaesong", "bots": 0, "spectate": true})
	var g: Game = app.game
	app._apply_style()
	app.set_process(false)
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 600.0
	add_child(cam)
	cam.make_current()
	cam.look_at_from_position(Vector3(-36, 17, 16), Vector3(-64, 0.5, -24))
	var shot := func(name: String) -> void:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	for i in 6:
		await get_tree().process_frame
	await shot.call("d1_before")
	# slow time so the collapse can be caught on a slow renderer
	Engine.time_scale = 0.08
	for at in [Vector3(-66, 2, -44), Vector3(-60, 2, 4), Vector3(-48, 2, -6), Vector3(-52, 2, -34)]:
		for i in 6:
			g.explode(at + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), 6.0, 160.0, null, -1)
	for i in 5:
		await get_tree().process_frame
	await shot.call("d2_blast")
	Engine.time_scale = 4.0
	for i in 30:
		await get_tree().process_frame
	await shot.call("d3_after")
	get_tree().quit()
