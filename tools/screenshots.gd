extends Node
## Renders reference screenshots into the folder given after `--`.

var out := "user://"

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("saved ", name)

func wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	seed(7)
	var args := OS.get_cmdline_user_args()
	if args.size():
		out = args[0]
	var app: Node = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	await wait(20)
	await shot("1_menu")
	app.menu.show_codex()
	await wait(3)
	await shot("1b_codex")
	app.menu.show_setup()
	await wait(3)
	await shot("1c_setup")
	app.start_battle({"bots": 32, "tickets": 250})
	var g: Game = app.game
	Engine.max_physics_steps_per_frame = 60
	while g.elapsed < 4.0:
		await get_tree().process_frame
	app.spawn.visible = true
	app.spawn.refresh()
	await wait(4)
	await shot("2_spawn")
	app._on_deploy(g.posts[0], DB.factions.kpa.classes[0], false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	g.player.max_health = 1e7
	g.player.health = 1e7
	await wait(8)
	await shot("3_third_person_base")
	g.player.global_position = Vector3(3, 0.2, -24)
	app.pc.face(Vector3(-0.1, 0, 1))
	while g.elapsed < 22.0:
		g.player.health = 1e7
		await get_tree().process_frame
	g.player.global_position = Vector3(3, 0.2, -22)
	app.pc.pitch = 0.02
	await wait(3)
	await shot("4_gate_battle")
	app.pc.first_person = true
	g.player.global_position = Vector3(-46, 0.2, -12)
	app.pc.face(Vector3(-1, 0, -0.5))
	await wait(5)
	await shot("5_first_person_hanok")
	app.pc.first_person = false
	g.player.global_position = Vector3(40, 0.2, 4)
	app.pc.face(Vector3(1, 0, 0.6))
	await wait(5)
	await shot("6_excavation")
	g.player.global_position = Vector3(2, 0.2, -66)
	app.pc.face(Vector3(0.5, 0, -1))
	await wait(5)
	await shot("7_posters")
	app.spawn.visible = false
	app.pc.first_person = false
	g.player.score = 30
	g.deploy(g.player, g.posts[0], g.hero_data(0), true)
	g.player.global_position = Vector3(10, 0.2, -50)
	app.pc.face(Vector3(0, 0, 1))
	await wait(8)
	await shot("9_hero")
	app.pc.enabled = false
	app.pc.camera.global_position = Vector3(55, 48, -105)
	app.pc.camera.look_at(Vector3(0, 0, -10))
	app.hud.visible = false
	await wait(3)
	await shot("8_overview")
	get_tree().quit()
