extends Node
## A staged firefight as the player sees it, a frame at a time.
## xvfb-run godot --fixed-fps 60 res://tools/action_shot.tscn -- <folder>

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
	app.start_battle({"map": "kaesong", "bots": 24, "factions": ["kpa", "rok"]})
	var g: Game = app.game
	await wait(20)
	app._on_deploy(g.posts[0], DB.factions.kpa.classes[0], false)
	await wait(30)
	var at := Vector3(1, 0, -34)
	var ahead := Vector3(0, 0, 1)
	g.player.global_position = Vector3(at.x, g.map.height_at(at.x, at.z) + 0.1, at.z)
	g.player.health = 1e9
	g.player.max_health = 1e9
	app.pc.face(ahead)
	var cast: Array = []
	var i := 0
	for u in g.units:
		if u != g.player and u.alive and cast.size() < 8:
			var p := at + ahead * (7.0 + (i % 4) * 2.6) + Vector3((i - 3.5) * 1.5, 0, 0)
			u.global_position = Vector3(p.x, g.map.height_at(p.x, p.z) + 0.1, p.z)
			u.health = 1e9
			u.aim = -ahead if u.team != 0 else ahead
			u.look_at(u.global_position + u.aim, Vector3.UP)
			cast.append(u)
			i += 1
	await wait(30)
	# one of each thing a soldier can be seen doing
	for u in cast:
		u.brain = Still.new(u, g, 1.0)   # holds still and does only what is staged
	cast[0].fire = true
	cast[1].crouch = true
	cast[2].move = Vector3(1, 0, 0)
	cast[3].fire = true
	cast[4].move = Vector3(-1, 0, 0)
	cast[4].sprint = true
	await wait(8)
	cast[5].die(null)
	await wait(5)
	cast[6].die(null)
	g.effects.explosion(at + ahead * 17.0 + Vector3(4, 0.5, 0), 2.2)
	g.effects.burst(cast[7].global_position + Vector3.UP * 1.2, Color("#ffb040"), 8, 3.0)
	cast[7].take_damage(10.0, null)
	g.player.fire = true
	Input.action_press("fire")
	await wait(3)
	await shot("a_fire")
	await wait(12)
	await shot("a_later")
	Input.action_release("fire")
	g.player.set_weapon(1)
	await wait(20)
	await shot("a_side")
	g.player.set_weapon(0)
	await wait(30)
	g.player.weapon().mag = 3
	g.player.want_reload = true
	await wait(30)
	await shot("a_reload_1")
	await wait(30)
	await shot("a_reload_2")
	await wait(30)
	await shot("a_reload_3")
	await wait(60)
	await shot("a_after")
	g.player.max_health = 100.0
	g.player.health = 40.0
	g.player.take_damage(10.0, cast[0])
	await wait(4)
	await shot("a_hit")
	g.player.take_damage(1e9, cast[0])
	await wait(50)
	await shot("a_death")
	get_tree().quit()
