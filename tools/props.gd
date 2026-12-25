extends Node
## Close views of field defences, transport and tank running gear.

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var g := Game.new()
	add_child(g)
	g.setup({"bots": 0, "spectate": true})
	g.set_physics_process(false)
	var cam := Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	cam.make_current()
	var find := func(kind: String) -> Vector3:
		for o in g.map.data.objects:
			if o.type == kind:
				return Vector3(o.pos[0], 0, o.pos[1])
		return Vector3.ZERO
	var shot := func(name: String, at: Vector3, from: Vector3) -> void:
		cam.look_at_from_position(at + from, at + Vector3(0, 0.8, 0))
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	await shot.call("p_sandbags", find.call("cover") + Vector3(0.8, 0, 0), Vector3(3.5, 2.6, 4.5))
	await shot.call("p_truck", find.call("truck"), Vector3(7, 3.5, -7))
	var tank: Vehicle = g.vehicles.filter(func(v): return v.kind == "tank")[0]
	await shot.call("p_tank", tank.global_position, Vector3(-7, 2.5, 5))
	get_tree().quit()
