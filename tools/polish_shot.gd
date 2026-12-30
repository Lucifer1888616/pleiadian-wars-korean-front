extends Node
## Lighting, portraits, the scope, the deployment parade and the verdict.
## xvfb-run godot --fixed-fps 60 res://tools/polish_shot.tscn -- <folder>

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
	app.start_battle({"map": "temple", "bots": 16})
	var g: Game = app.game
	await wait(20)
	app.spawn.visible = true
	app.spawn.class_index = 3
	app.spawn.refresh()
	await wait(40)
	await shot("p_spawn")
	app._on_deploy(g.posts[0], DB.factions.kpa.classes[3], false)
	var me := g.player
	var at: Vector3 = g.posts[0].position + Vector3(0, 0, 12)
	me.global_position = Vector3(at.x, g.map.height_at(at.x, at.z) + 0.2, at.z)
	me.max_health = 1e9
	me.health = 1e9
	var cast: Array = []
	for u in g.units:
		if u != me:
			u.brain = Still.new(u, g, 1.0)
			if u.alive and cast.size() < 6:
				var p := at + Vector3((cast.size() - 2.5) * 2.0, 0, 9.0 + (cast.size() % 2) * 3.0)
				u.global_position = Vector3(p.x, g.map.height_at(p.x, p.z) + 0.1, p.z)
				u.aim = Vector3(0, 0, -1)
				u.health = 1e9
				cast.append(u)
	app.pc.face(Vector3(0, 0, 1))
	await wait(30)
	await shot("p_dark")
	g.effects.explosion(at + Vector3(3.5, 0.5, 11.0), 2.4)
	g.player.fire = true
	Input.action_press("fire")
	cast[0].fire = true
	await wait(5)
	await shot("p_flash")
	Input.action_release("fire")
	cast[0].fire = false
	await wait(40)
	cast[2].health = 1.0
	cast[2].take_damage(50.0, me)
	await wait(6)
	await shot("p_kill")
	me.max_health = 100.0
	me.health = 24.0
	me.take_damage(2.0, cast[0])
	await wait(8)
	await shot("p_hurt")
	Input.action_press("zoom")
	await wait(30)
	await shot("p_scope")
	Input.action_release("zoom")
	me.health = 100.0
	g.finish(0)
	await wait(80)
	await shot("p_victory")
	get_tree().quit()
