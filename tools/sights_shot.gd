extends Node
## Iron sights and hip view for several weapons, and soldiers up close.
## xvfb-run godot --fixed-fps 60 res://tools/sights_shot.tscn -- <folder>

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
	app.start_battle({"map": "kaesong", "bots": 16})
	var g: Game = app.game
	await wait(20)
	app._on_deploy(g.posts[0], DB.factions.kpa.classes[0], false)
	var me := g.player
	var at := Vector3(1, 0, -34)
	me.global_position = Vector3(at.x, g.map.height_at(at.x, at.z) + 0.2, at.z)
	me.max_health = 1e9
	me.health = 1e9
	var cast: Array = []
	for u in g.units:
		if u != me:
			u.brain = Still.new(u, g, 1.0)
			u.health = 1e9
			if u.alive and cast.size() < 5:
				var p := at + Vector3((cast.size() - 2) * 1.7, 0, 6.0 + (cast.size() % 2) * 2.5)
				u.global_position = Vector3(p.x, g.map.height_at(p.x, p.z) + 0.1, p.z)
				u.aim = Vector3(0, 0, -1)
				cast.append(u)
	app.pc.face(Vector3(0, 0, 1))
	await wait(30)
	await shot("i_hip")
	Input.action_press("zoom")
	await wait(40)
	await shot("i_ads")
	Input.action_press("fire")
	await wait(2)
	await shot("i_ads_fire")
	Input.action_release("fire")
	Input.action_release("zoom")
	me.set_weapon(1)
	await wait(30)
	Input.action_press("zoom")
	await wait(30)
	await shot("i_ads_pistol")
	Input.action_release("zoom")
	cast[0].die(null)
	cast[1].head_hit = true
	cast[1].die(null)
	cast[3].knock = Vector3(6, 3, 2)
	cast[3].die(null)
	await wait(16)
	await shot("i_falling")
	await wait(60)
	await shot("i_fallen")
	get_tree().quit()
