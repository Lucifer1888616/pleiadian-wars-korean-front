extends Node
## Views of the Act II battlefields, through the in-game picture filter.

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var post := CanvasLayer.new()
	add_child(post)
	var filter := ColorRect.new()
	filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ps2_post.gdshader")
	filter.material = mat
	post.add_child(filter)
	var cam := Camera3D.new()
	cam.far = 700.0
	cam.fov = 60.0
	add_child(cam)
	for spec in [
			["kumgang", "k_valley", Vector3(-10, 34, -96), Vector3(2, 0, 4)],
			["kumgang", "k_falls", Vector3(-82, 6, -44), Vector3(-108, 5, -30)],
			["kumgang", "k_shrine", Vector3(-4, 4, 17), Vector3(0, 4, 33)],
			["temple", "t_hall", Vector3(-4, 6, -52), Vector3(1, 2.5, 20)],
			["temple", "t_over", Vector3(-30, 36, -66), Vector3(2, 0, 4)],
			["temple", "t_shrine", Vector3(3.5, 4, 27), Vector3(0, 4, 43)]]:
		var g := Game.new()
		add_child(g)
		g.setup({"map": spec[0], "bots": 24, "factions": ["kpa", "kharzathi"], "spectate": true})
		cam.make_current()
		cam.look_at_from_position(spec[2], spec[3])
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/" + spec[1] + ".png")
		g.free()
		await get_tree().process_frame
	get_tree().quit()
