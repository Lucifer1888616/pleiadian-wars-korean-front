extends Node
## The scenery as a player meets it, on several maps.
## xvfb-run godot --fixed-fps 60 res://tools/scenery_shot.tscn -- <folder>

var out := ""
var app: Node

func shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	RenderingServer.render_loop_enabled = false # needs --fixed-fps

func wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## Stands the player 9 m short of the densest scenery of the given type.
func visit(map: String, kind: String, name: String) -> void:
	app._clear_battle()
	await wait(3)
	app.start_battle({"map": map, "bots": 2})
	var g: Game = app.game
	await wait(20)
	app._on_deploy(g.posts[0], DB.factions.kpa.classes[0], false)
	for u in g.units:
		u.brain = null
		if u != g.player:
			u.global_position = Vector3(0, -50, 0)
			u.set_model_visible(false)
	var things: Array = DB.maps[map].objects.filter(func(o): return o.type == kind)
	var best := Vector2.ZERO
	var most := -1
	for o in things:
		var p := Vector2(o.pos[0], o.pos[1])
		var near: int = DB.maps[map].objects.filter(func(q): return q.type in ["pine", "tree", "rock", "bush", "barrels", "crates", "truck"] and Vector2(q.pos[0], q.pos[1]).distance_to(p) < 14.0).size()
		if near > most:
			most = near
			best = p
	var from := best + (Vector2.ZERO - best).normalized() * 11.0
	g.player.global_position = Vector3(from.x, g.map.height_at(from.x, from.y) + 0.2, from.y)
	g.player.health = 1e9
	g.player.max_health = 1e9
	app.pc.face(Vector3(best.x - from.x, 0, best.y - from.y).normalized())
	app.pc.pitch = 0.08
	await wait(30)
	await shot(name)

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DB.settings.style = "retro"
	app = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	RenderingServer.render_loop_enabled = false
	await wait(5)
	app.menu.queue_free()
	app.menu = null
	await visit("kaesong", "tree", "s_kaesong")
	await visit("paektu", "pine", "s_paektu")
	await visit("kumgang", "pine", "s_kumgang")
	await visit("kaesong", "truck", "s_truck")
	await visit("kaesong", "barrels", "s_drums")
	await visit("pyongyang", "tree", "s_city")
	# shots landing: on drums and trees, and on the ground
	await visit("kaesong", "barrels", "s_aim")
	var g: Game = app.game
	for i in 14:
		var from: Vector3 = g.player.eye()
		var ahead: Vector3 = app.pc.look_dir()
		var side := Vector3(-ahead.z, 0, ahead.x)
		var to := from + ahead * (9.0 + (i % 3)) + side * ((i % 7) - 3) * 0.7
		to.y = g.map.height_at(to.x, to.z) + (0.0 if i % 2 else 0.6)
		g.projectiles.fire(g.player, from + side * 0.3, (to - from).normalized(), DB.weapons.rifle)
		await wait(2)
	await shot("s_shots")
	get_tree().quit()
