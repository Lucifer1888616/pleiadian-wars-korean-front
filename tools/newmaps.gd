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
			["metropolis", "m_city", Vector3(6, 6, -76), Vector3(-4, 9, 0)],
			["abyss", "m_abyss", Vector3(4, 24, -70), Vector3(-60, 0, 8)],
			["facility", "m_lab", Vector3(-10, 7, -52), Vector3(-26, 1.5, -8)],
			["chapel", "m_chapel", Vector3(4, 6, -8), Vector3(0, 3.5, 40)],
			["hollow", "m_hollow", Vector3(-26, 20, -80), Vector3(8, 3, 4)],
			["facility", "m_vats", Vector3(-17, 3.5, -27), Vector3(-25, 1.8, -17)]]:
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
