extends Node
## A command post with its watch fire, and crows overhead.
## xvfb-run godot --fixed-fps 60 res://tools/ambient_shot.tscn -- <folder>

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DB.settings.style = "retro"
	var app: Node = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	RenderingServer.render_loop_enabled = false
	for i in 5:
		await get_tree().physics_frame
	app.menu.queue_free()
	app.menu = null
	app.start_battle({"map": "kaesong", "bots": 16})
	var g: Game = app.game
	for i in 30:
		await get_tree().physics_frame
	app._on_deploy(g.posts[0], DB.factions.kpa.classes[0], false)
	var post: Vector3 = g.posts[0].position
	g.player.global_position = post + Vector3(2.0, 1.0, -7.0)
	g.player.health = 1e9
	g.player.max_health = 1e9
	app.pc.face(Vector3(0.05, 0, 1))
	for i in 60:
		await get_tree().physics_frame
	for k in g.ambient.birds.size():
		g.ambient.birds[k].centre = post + Vector3((k % 7 - 3) * 1.5, 9.0 + (k % 3) * 1.5, 16.0 + (k / 7) * 5.0)
		g.ambient.birds[k].radius = 5.0
	app.pc.pitch = 0.18
	for i in 20:
		await get_tree().physics_frame
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/ambient.png")
	get_tree().quit()
