extends Node
## Close views of the ruins and monuments.

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 600.0
	add_child(cam)
	for spec in [
			["kaesong", "r_excavation", Vector3(40, 9, -4), Vector3(65, 3.5, 24)],
			["kaesong", "r_colossus", Vector3(58, 6, 34), Vector3(44, 5.5, 30)],
			["kaesong", "r_sanctuary", Vector3(76, 7, -30), Vector3(89, 2.5, -45)],
			["paektu", "r_temple", Vector3(-60, 7, -26), Vector3(-73, 4.5, 4)],
			["paektu", "r_emerald", Vector3(62, 6, 9), Vector3(73, 6, -5)],
			["pyongyang", "r_monument", Vector3(12, 7, -34), Vector3(0, 8, -18)]]:
		var g := Game.new()
		add_child(g)
		g.setup({"map": spec[0], "bots": 0, "spectate": true})
		g.set_physics_process(false)
		cam.make_current()
		cam.look_at_from_position(spec[2], spec[3])
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/" + spec[1] + ".png")
		g.free()
		await get_tree().process_frame
	get_tree().quit()
