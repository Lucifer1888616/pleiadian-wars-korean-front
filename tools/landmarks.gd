extends Node
## Close views of trees, a command post, the Min-Hapi shrine and the turrets.

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var g := Game.new()
	add_child(g)
	g.setup({"bots": 0, "spectate": true})
	g.set_physics_process(false)
	var cam := Camera3D.new()
	cam.fov = 50.0
	cam.far = 600.0
	add_child(cam)
	cam.make_current()
	var find := func(kind: String) -> Vector3:
		for o in g.map.data.objects:
			if o.type == kind:
				return Vector3(o.pos[0], 0, o.pos[1])
		return Vector3.ZERO
	var shot := func(name: String, from: Vector3, to: Vector3) -> void:
		cam.look_at_from_position(from, to)
		for i in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	var tree: Vector3 = find.call("tree")
	await shot.call("m_tree", tree + Vector3(9, 3.0, 9), tree + Vector3(0, 3.2, 0))
	var pine: Vector3 = find.call("pine")
	await shot.call("m_pine", pine + Vector3(8, 3.0, 8), pine + Vector3(0, 3.0, 0))
	var post: Vector3 = g.posts[0].position
	await shot.call("m_post", post + Vector3(5.5, 3.4, 6.5), post + Vector3(0.3, 2.8, 0))
	var shrine: Vector3 = find.call("shrine")
	var face: float = 0.0
	for o in g.map.data.objects:
		if o.type == "shrine":
			face = deg_to_rad(o.get("rot", 0))
	var front := Basis(Vector3.UP, face) * Vector3(0, 0, 1)
	await shot.call("m_statue", shrine + front * 9.0 + Vector3(0, 4.5, 0), shrine + Vector3(0, 4.4, 0) - front * 3.0)
	for v in g.vehicles:
		v.visible = false
	var n := 0
	for fid in DB.factions:
		var v := Vehicle.new()
		v.game = g
		add_child(v)
		v.setup("turret", fid, 0)
		v.set_physics_process(false)
		v.position = Vector3((n - 2) * 4.6, 0, -52)
		v.rotation.y = PI + 0.7
		n += 1
	await shot.call("m_turrets", Vector3(0, 6.5, -35), Vector3(0, 0.8, -52))
	get_tree().quit()
