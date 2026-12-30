extends Node
## Menu, deployment and battle screens at whatever window size is asked for.
## xvfb-run godot --resolution WxH --fixed-fps 60 res://tools/size_shot.tscn -- <folder> <tag>

var out := ""
var tag := ""

func shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/z_%s_%s.png" % [out, tag, name])
	RenderingServer.render_loop_enabled = false # needs --fixed-fps

func wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	tag = args[1]
	DB.settings.style = "retro"
	Campaign.save_path = "user://shots_campaign.cfg"
	var app: Node = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	RenderingServer.render_loop_enabled = false
	await wait(90)
	await shot("menu")
	app.menu.show_setup()
	await wait(10)
	await shot("setup")
	app.menu.queue_free()
	app.menu = null
	# the fullest roster: the longest names and the most heroes
	app.start_battle({"map": "temple", "bots": 16, "factions": ["minhapi", "kharzathi"]})
	var g: Game = app.game
	await wait(30)
	app.spawn.visible = true
	app.spawn.refresh()
	await wait(10)
	await shot("spawn")
	app._on_deploy(g.posts[0], DB.factions.minhapi.classes[3], false)
	g.player.health = 1e9
	g.player.max_health = 1e9
	await wait(40)
	g.player.health = g.player.max_health * 0.8
	await shot("hud")
	Input.action_press("scores")
	await wait(5)
	await shot("scores")
	Input.action_release("scores")
	# a campaign mission's verdict and results box together
	app._clear_battle()
	await wait(3)
	app.start_battle(Campaign.config("armistice"))
	await wait(20)
	app._on_deploy(app.game.posts[0], DB.factions.kpa.classes[0], false)
	await wait(20)
	app.game.finish(0)
	await wait(90)
	await shot("debrief")
	get_tree().quit()
