extends Node
## Close views of the reptilian and Pleiadian soldiers and heroes.

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var g := Game.new()
	add_child(g)
	g.setup({"bots": 0, "spectate": true})
	g.set_physics_process(false)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	for fid in ["kharzathi", "pleiadian"]:
		var made: Array = []
		var classes := [0, 1, 5, 3]
		for n in 4:
			var u := Soldier.new()
			u.game = g
			u.faction_id = fid
			u.variant = n
			add_child(u)
			u.equip(DB.factions[fid].classes[classes[n]])
			u.set_physics_process(false)
			u.set_process(false)
			u.position = Vector3(n * 0.95, 0, -40)
			u.rotation.y = PI + [0.0, 0.7, -0.5, 1.45][n]
			u.model.aiming = false
			u.model.animate(1.0, Vector3.ZERO, 0.0, false, -1.0, false)
			made.append(u)
		for spec in [["_body", Vector3(1.4, 1.35, -35.0), Vector3(1.4, 0.98, -40), 35.0], ["_heads", Vector3(1.4, 1.75, -35.4), Vector3(1.4, 1.62, -40), 24.0]]:
			cam.fov = spec[3]
			cam.look_at_from_position(spec[1], spec[2])
			for i in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/a_" + fid + spec[0] + ".png")
		for u in made:
			u.free()
	get_tree().quit()
