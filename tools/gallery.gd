extends Node
## Renders line-ups and battlefield views into the folder given after `--`.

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
	if OS.get_cmdline_user_args().size():
		out = OS.get_cmdline_user_args()[0]
	await _lineup()
	var app: Node = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	await wait(3)
	for id in ["paektu", "pyongyang"]:
		app.start_battle({"map": id, "bots": 32})
		var g: Game = app.game
		Engine.max_physics_steps_per_frame = 60
		while g.elapsed < 14.0:
			await get_tree().process_frame
		if id == "paektu":
			app.spawn.visible = true
			app.spawn.refresh()
			await wait(4)
			await shot("spawn")
		app._on_deploy(g.posts[0], DB.factions.kpa.classes[0], false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		g.player.max_health = 1e7
		g.player.health = 1e7
		g.player.global_position = Vector3(4, 4.0, -30)
		app.pc.face(Vector3(-0.1, 0, 1))
		await wait(10)
		await shot(id + "_ground")
		app.pc.enabled = false
		app.hud.visible = false
		app.spawn.visible = false
		app.pc.camera.global_position = Vector3(62, 46, -100)
		app.pc.camera.look_at(Vector3(0, 0, -8))
		await wait(3)
		await shot(id + "_overview")
		app.show_menu()
		await wait(3)
	get_tree().quit()

func _lineup() -> void:
	var g := Game.new()
	add_child(g)
	g.setup({"bots": 0, "spectate": true})
	g.set_physics_process(false)
	for v in g.vehicles:
		v.queue_free()
	g.vehicles.clear()
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.make_current()
	var place := func(fid: String, data: Dictionary, hero: bool, pos: Vector3) -> Soldier:
		var u := Soldier.new()
		u.game = g
		u.faction_id = fid
		add_child(u)
		u.equip(data, hero)
		u.set_physics_process(false)
		u.set_process(false)
		u.position = pos
		u.rotation.y = PI + 0.65
		return u
	var made: Array = []
	var i := 0
	for fid in DB.factions:
		made.append(place.call(fid, DB.factions[fid].classes[0], false, Vector3(-8 + i * 1.7, 0, -40)))
		made.append(place.call(fid, DB.factions[fid].classes[5], false, Vector3(1 + i * 1.7, 0, -40)))
		i += 1
	i = 0
	for id in DB.heroes:
		made.append(place.call("kpa", DB.heroes[id], true, Vector3(-10 + i * 2.2, 0, -30)))
		i += 1
	cam.position = Vector3(0.4, 2.6, -22)
	cam.look_at_from_position(cam.position, Vector3(0.4, 1.2, -40))
	cam.fov = 30.0
	for u in made:
		u.visible = u.position.z < -35
	await wait(4)
	await shot("lineup_factions")
	cam.fov = 30.0
	cam.look_at_from_position(Vector3(-4.6, 1.75, -35.2), Vector3(-5.6, 1.15, -40))
	await wait(3)
	await shot("closeup")
	var faces: Array = []
	for n in 4:
		var u := Soldier.new()
		u.game = g
		u.faction_id = "kpa"
		u.variant = n
		add_child(u)
		u.equip(DB.factions.kpa.classes[0])
		u.set_physics_process(false)
		u.set_process(false)
		u.position = Vector3(20 + n * 0.62, 0, -40)
		u.rotation.y = PI
		faces.append(u)
	cam.fov = 30.0
	cam.look_at_from_position(Vector3(20.93, 1.66, -35.6), Vector3(20.93, 1.52, -40))
	await wait(3)
	await shot("faces")
	for n in 4:
		var u: Soldier = faces[n]
		u.position = Vector3(20 + n * 1.25, 0, -40)
		u.rotation.y = PI * 0.5 + (0.0 if n < 2 else PI * 0.28)
		u.model.aiming = n != 1
		u.model.animate(1.0, Vector3.ZERO, 0.0, false, -1.0, false)
	cam.fov = 34.0
	cam.look_at_from_position(Vector3(21.9, 1.5, -33.4), Vector3(21.9, 1.05, -40))
	await wait(3)
	await shot("stance")
	cam.fov = 17.0
	cam.look_at_from_position(Vector3(20.0, 1.55, -35.0), Vector3(20.0, 1.4, -40))
	await wait(3)
	await shot("hands")
	for u in faces:
		u.free()
	for u in made:
		u.visible = u.position.z > -35
		if u.weapon().def.type == "melee":
			u.model.animate(1.0, Vector3.ZERO, 0.0, false, -1.0, true)
	cam.look_at_from_position(Vector3(0, 2.4, -13), Vector3(0, 1.3, -30))
	cam.fov = 46.0
	await wait(3)
	await shot("lineup_heroes")
	for u in made:
		u.queue_free()
	i = 0
	for fid in DB.factions:
		var v := Vehicle.new()
		v.game = g
		add_child(v)
		v.setup("tank", fid, 0)
		v.set_physics_process(false)
		v.position = Vector3(-18 + i * 9.0, 0, -40)
		v.rotation.y = PI + 0.6
		i += 1
	cam.look_at_from_position(Vector3(0, 11, -12), Vector3(0, 1.0, -40))
	cam.fov = 45.0
	await wait(3)
	await shot("lineup_tanks")
	cam.look_at_from_position(Vector3(10.5, 4.0, -30), Vector3(1, 1.0, -40))
	await wait(3)
	await shot("tanks_close")
	for kind in ["walker", "hover", "saucer"]:
		var set_: Array = []
		var n := 0
		for fid in DB.factions:
			var v := Vehicle.new()
			v.game = g
			add_child(v)
			v.setup(kind, fid, 0)
			v.set_physics_process(false)
			var gap := 8.5 if kind == "saucer" else 6.0
			v.position = Vector3((n - 2) * gap, 0.9 if kind == "saucer" else 0.0, -55 - (2 - absf(n - 2)) * 1.0)
			v.rotation.y = PI + 0.55
			n += 1
			set_.append(v)
		var shown := get_children().filter(func(c): return c is Vehicle and c not in set_)
		for c in shown:
			c.visible = false
		cam.fov = 50.0 if kind == "saucer" else 36.0
		cam.look_at_from_position(Vector3(0, 11, -26), Vector3(0, 1.4, -55))
		await wait(3)
		await shot("lineup_" + kind)
		for c in set_:
			c.free()
		for c in shown:
			c.visible = true
	# fallen soldiers and wrecks
	for c in get_children():
		if c is Vehicle:
			var wreck := Wreck.new()
			wreck.game = g
			g.add_child(wreck)
			wreck.take(c)
			c.queue_free()
	# photographed at once: wrecks only last ten seconds
	cam.fov = 45.0
	cam.look_at_from_position(Vector3(10.5, 4.0, -30), Vector3(1, 1.0, -40))
	await wait(4)
	await shot("wrecks")
	var bodies: Array = []
	for n in 5:
		var u: Soldier = place.call("kpa", DB.factions.kpa.classes[n], false, Vector3(-4.0 + n * 2.0, 0, -31))
		bodies.append(u)
	await wait(2)
	for u in bodies:
		u.model.start_ragdoll(Vector3(randf_range(-4, 4), 4.0, randf_range(-5, 3)))
	for k in 150:
		for u in bodies:
			u.model.tick_ragdoll(1.0 / 60.0, func(_p): return 0.0)
		await get_tree().process_frame
	cam.fov = 55.0
	cam.look_at_from_position(Vector3(0, 11, -12), Vector3(0, 0.0, -36))
	await wait(3)
	await shot("ragdoll")
	for c in get_children():
		c.queue_free()
	await wait(3)
