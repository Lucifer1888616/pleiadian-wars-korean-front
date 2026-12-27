extends Node
## Close views of soldiers from several sides and in several poses, lit as in
## the game. godot --path . res://tools/soldiers.tscn -- <folder>

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var g := Game.new()
	add_child(g)
	g.setup({"bots": 0, "spectate": true})
	g.set_physics_process(false)
	var cam := Camera3D.new()
	cam.fov = 30.0
	add_child(cam)
	cam.make_current()
	var at := Vector3(0, g.map.height_at(0, -70), -70)
	# [faction, class, yaw, forward speed, crouching]
	var rows := {
		"s_turn": [["kpa", 0, 180, 0.0, false], ["kpa", 0, 90, 0.0, false], ["kpa", 0, 0, 0.0, false], ["rok", 0, 180, 0.0, false], ["rok", 0, 0, 0.0, false]],
		"s_move": [["kpa", 0, 90, 5.0, false], ["kpa", 1, 90, 5.0, false], ["rok", 0, 90, 7.0, false], ["kpa", 0, 120, 0.0, true], ["rok", 2, 150, 0.0, true]],
		"s_class": [["kpa", 1, 165, 0.0, false], ["kpa", 2, 195, 0.0, false], ["kpa", 3, 170, 0.0, false], ["kpa", 4, 190, 0.0, false], ["kpa", 5, 180, 0.0, false]],
		"s_peoples": [["rok", 1, 165, 0.0, false], ["pleiadian", 0, 190, 0.0, false], ["minhapi", 0, 170, 0.0, false], ["kharzathi", 0, 190, 0.0, false], ["kharzathi", 1, 100, 0.0, false]]}
	for name in rows:
		var made: Array = []
		var i := 0
		for r in rows[name]:
			var f: Dictionary = DB.factions[r[0]]
			var c: Dictionary = f.classes[r[1] % f.classes.size()]
			var m := SoldierModel.new()
			g.add_child(m)
			m.setup(r[0], c.get("colors", f.colors), c.get("helmet", f.helmet), c.id, str(f.get("look", "")), i % 4)
			m.position = at + Vector3((i - 2) * 1.25, 0, 0)
			m.rotation.y = deg_to_rad(float(r[2]))
			m.gun.mesh = WeaponModels.mesh(c.weapons[0], Color(f.colors.glow), Color(f.colors.accent))
			m.aiming = name != "s_move" and name != "s_turn"
			for k in 40:
				m.animate(1.0 / 60.0, Vector3(0, 0, -float(r[3])), 0.0, r[4], -1.0, false)
			made.append(m)
			i += 1
		cam.look_at_from_position(at + Vector3(0, 1.45, -8.2), at + Vector3(0, 0.98, 0))
		for k in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
		if name == "s_turn":
			cam.look_at_from_position(at + Vector3(-1.9, 1.75, -2.0), at + Vector3(-2.3, 1.45, 0))
			for k in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/s_head.png")
		for m in made:
			m.free()
	get_tree().quit()
