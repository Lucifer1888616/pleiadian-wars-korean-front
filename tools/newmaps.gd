extends Node
## Views of the Act II battlefields, through the in-game picture filter.

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var post := CanvasLayer.new()
	add_child(post)
	var filter := ColorRect.new()
	filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/abstract_post.gdshader")
	filter.material = mat
	post.add_child(filter)
	var cam := Camera3D.new()
	cam.far = 700.0
	cam.fov = 60.0
	add_child(cam)
	for spec in [
			["taedong", "n_taedong", Vector3(-44, 22, -62), Vector3(8, 0, 4)],
			["taedong", "n_bridge", Vector3(6, 4, -30), Vector3(-2, 3, 6)],
			["wonsan", "n_wonsan", Vector3(8, 30, -76), Vector3(60, 0, 8)],
			["wonsan", "n_pier", Vector3(32, 5, -26), Vector3(76, 3, -34)],
			["sanctuary", "n_sanctuary", Vector3(-20, 34, -74), Vector3(2, 0, 4)],
			["sanctuary", "n_heart", Vector3(6, 4, -30), Vector3(0, 2, 6)]]:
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
