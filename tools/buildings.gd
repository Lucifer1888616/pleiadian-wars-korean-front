extends Node
## Close views of each kind of building. godot res://tools/buildings.tscn -- <folder>

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 600.0
	add_child(cam)
	var g: Game = null
	var loaded := ""
	for spec in [["kaesong", "hanok", 13.0, 4.0], ["kaesong", "gate", 20.0, 5.0], ["kaesong", "wall", 9.0, 2.0],
			["pyongyang", "block", 34.0, 9.0], ["kaesong", "shrine", 16.0, 4.0]]:
		if loaded != spec[0]:
			if g:
				g.free()
			loaded = spec[0]
			g = Game.new()
			add_child(g)
			g.setup({"map": loaded, "bots": 0, "spectate": true})
			g.set_physics_process(false)
		cam.make_current()
		for o in g.map.data.objects:
			if o.type != spec[1]:
				continue
			var at := Vector3(o.pos[0], g.map.height_at(o.pos[0], o.pos[1]), o.pos[1])
			var turn := Basis(Vector3.UP, deg_to_rad(float(o.get("rot", 0))))
			var dist: float = spec[2]
			cam.look_at_from_position(at + turn * Vector3(dist * 0.55, float(spec[3]) * 0.9, dist * 0.85), at + Vector3(0, float(spec[3]) * 0.7, 0))
			for i in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/b_" + str(spec[1]) + ".png")
			break
	get_tree().quit()
