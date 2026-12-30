extends Node
## The newer motion in the running game: a throw, a sprint, a burning wreck.
## xvfb-run godot --fixed-fps 60 res://tools/motion_shot.tscn -- <folder>

class Still extends BotBrain:
	func think(_dt: float) -> void:
		pass
	func act(_delta: float) -> void:
		pass

var out := ""
var app: Node

func shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	RenderingServer.render_loop_enabled = false # needs --fixed-fps

func wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DB.settings.style = "retro"
	app = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	RenderingServer.render_loop_enabled = false
	await wait(5)
	app.menu.queue_free()
	app.menu = null
	app.start_battle({"map": "kaesong", "bots": 16, "factions": ["kpa", "rok"]})
	var g: Game = app.game
	await wait(30)
	app._on_deploy(g.posts[0], DB.factions.kpa.classes[0], false)
	var at := Vector3(1, 0, -34)
	var ahead := Vector3(0, 0, 1)
	g.player.global_position = Vector3(at.x, g.map.height_at(at.x, at.z) + 0.1, at.z)
	g.player.max_health = 1e9
	g.player.health = 1e9
	app.pc.face(ahead)
	var cast: Array = []
	for u in g.units:
		if u != g.player:
			u.brain = Still.new(u, g, 1.0)
			u.health = 1e9
			if u.alive and cast.size() < 6:
				var p := at + ahead * (8.0 + (cast.size() % 2) * 3.0) + Vector3((cast.size() - 2.5) * 2.2, 0, 0)
				u.global_position = Vector3(p.x, g.map.height_at(p.x, p.z) + 0.1, p.z)
				u.aim = -ahead
				cast.append(u)
	var tank: Vehicle = g.vehicles.filter(func(v): return v.kind == "tank").front()
	var spot := at + ahead * 17.0 + Vector3(-7, 0, 0)
	tank.global_position = Vector3(spot.x, g.map.height_at(spot.x, spot.z) + 0.2, spot.z)
	tank.set_heading(PI * 0.5)
	tank.health = float(tank.def.health) * 0.2
	await wait(40)
	g.player.want_grenade = true
	cast[0].model.play(Sprites.Act.CHEER)
	cast[1].model.play(Sprites.Act.CAST)
	cast[2].want_grenade = true
	cast[3].model.play(Sprites.Act.ROLL)
	cast[4].model.play(Sprites.Act.FIDGET)
	await wait(10)
	await shot("m_throw")
	await wait(9)
	await shot("m_throw2")
	await wait(40)
	Input.action_press("forward")
	Input.action_press("sprint")
	await wait(20)
	await shot("m_sprint")
	Input.action_release("forward")
	Input.action_release("sprint")
	g.player.global_position = Vector3(at.x, g.map.height_at(at.x, at.z) + 0.1, at.z)
	tank.take_damage(1e9, null)
	await wait(22)
	await shot("m_wreck")
	await wait(60)
	await shot("m_wreck2")
	get_tree().quit()
