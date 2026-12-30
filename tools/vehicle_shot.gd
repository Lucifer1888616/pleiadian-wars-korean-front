extends Node
## Vehicle sprites in the running game.
## xvfb-run godot --fixed-fps 60 res://tools/vehicle_shot.tscn -- <folder>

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
	app.start_battle({"map": "kaesong", "bots": 12, "factions": ["kpa", "kharzathi"]})
	var g: Game = app.game
	await wait(30)
	app._on_deploy(g.posts[0], DB.factions.kpa.classes[0], false)
	for u in g.units:
		if u != g.player:
			u.brain = null
			u.global_position = Vector3(60, 1, -60)
	g.player.max_health = 1e9
	g.player.health = 1e9
	var at := Vector3(1, 0, -40)
	var row: Array = []
	var x := -13.0
	for kind in ["tank", "walker", "hover", "saucer"]:
		var v := g.spawn_target(kind, at + Vector3(x, 0, 18.0 + absf(x) * 0.2), 500.0)
		if kind == "saucer":
			v.global_position.y += 4.0
		v.set_heading(PI * 0.3 + x * 0.05)
		row.append(v)
		x += 8.5
	var mine: Vehicle = g.vehicles.filter(func(v): return v.kind == "tank" and v.team == 0).front()
	mine.global_position = Vector3(8, g.map.height_at(8, -30) + 0.2, -30)
	mine.set_heading(PI * 0.75)
	g.player.global_position = Vector3(at.x, g.map.height_at(at.x, at.z) + 0.1, at.z)
	app.pc.face(Vector3(0, 0, 1))
	await wait(40)
	await shot("v_line")
	print("VRAM textures %d MB, total video %d MB, draw calls %d" % [Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	row[0].take_damage(350.0, null)
	row[1].take_damage(1e9, null)
	await wait(20)
	await shot("v_hit")
	row[0].take_damage(1e9, null)
	await wait(14)
	await shot("v_wreck")
	await wait(90)
	await shot("v_burn")
	mine.enter(g.player)
	app.pc.face(Vector3(0.6, 0, 0.8))
	await wait(20)
	Input.action_press("forward")
	await wait(50)
	await shot("v_drive")
	Input.action_press("fire")
	await wait(4)
	await shot("v_fire")
	get_tree().quit()
