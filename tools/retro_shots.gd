extends Node
## Screens of the game as played. xvfb-run godot --fixed-fps 60 res://tools/retro_shots.tscn -- <folder>

var out := ""
var app: Node

func shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	RenderingServer.render_loop_enabled = false # needs --fixed-fps

func wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func play(cfg: Dictionary, at: Vector3, look: Vector3, name: String) -> void:
	app._clear_battle()
	await wait(3)
	app.start_battle(cfg)
	var g: Game = app.game
	await wait(20)
	var assault: bool = cfg.get("mode", "") == "assault"
	app._on_deploy(g.posts[0], g.hero_data(0, "jacob" if false else "") if assault else DB.factions.kpa.classes[0], assault)
	await wait(30)
	# gather a few soldiers of both sides in view
	var i := 0
	for u in g.units:
		if u != g.player and u.alive and i < 10:
			var p := at + (look - at).normalized() * (7.0 + i * 1.7) + Vector3((i % 3 - 1) * 2.6, 0, 0)
			u.global_position = Vector3(p.x, g.map.height_at(p.x, p.z) + 0.1, p.z)
			i += 1
	g.player.global_position = Vector3(at.x, g.map.height_at(at.x, at.z) + 0.1, at.z)
	g.player.health = 1e9
	g.player.max_health = 1e9
	app.pc.face((look - at).normalized())
	await wait(40)
	g.player.health = g.player.max_health * 0.83
	app.pc.face((look - at).normalized())
	await shot(name)

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DB.settings.style = "retro"
	Run.save_path = "user://shots_run.cfg"
	app = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	RenderingServer.render_loop_enabled = false
	await wait(10)
	await shot("r_menu")
	Run.begin(5)
	app.menu.show_run()
	await shot("r_run")
	app.menu.queue_free()
	app.menu = null
	await play({"map": "kaesong", "bots": 32}, Vector3(1, 0, -34), Vector3(0, 0, 0), "r_battle")
	await play({"map": "kaesong", "bots": 24, "mode": "ctf2"}, Vector3(1, 0, -74), Vector3(1, 0, -50), "r_ctf")
	await play({"map": "temple", "bots": 12, "mode": "assault", "tickets": 30}, Vector3(0, 0, -44), Vector3(0, 0, 0), "r_assault")
	get_tree().quit()
