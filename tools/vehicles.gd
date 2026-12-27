extends Node
## Close views of each vehicle kind for several peoples, lit as in the game.
## godot res://tools/vehicles.tscn -- <folder>

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var g := Game.new()
	add_child(g)
	g.setup({"bots": 0, "spectate": true})
	g.set_physics_process(false)
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.make_current()
	for v in g.find_children("*", "Vehicle", true, false):
		v.visible = false
		v.set_physics_process(false)
		v.collision_layer = 0
	var at := Vector3(0, g.map.height_at(0, -60), -60)
	for kind in ["tank", "walker", "hover", "saucer"]:
		var made: Array = []
		var i := 0
		for fid in ["kpa", "rok", "pleiadian"]:
			var v := Vehicle.new()
			v.game = g
			g.add_child(v)
			v.setup(kind, fid, 0)
			v.set_physics_process(false)
			v.global_position = at + Vector3((1 - i) * (8.0 if kind != "saucer" else 9.0), 1.0 if kind == "saucer" else 0.0, 0)
			v.rotation.y = deg_to_rad(35.0)
			made.append(v)
			i += 1
		cam.look_at_from_position(at + Vector3(2, 5.5, -17), at + Vector3(0, 1.4, 0))
		for k in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/v_" + kind + ".png")
		cam.look_at_from_position(at + Vector3(14.5, 2.6, -5.5), at + Vector3(8, 1.4, 0))
		for k in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/v_" + kind + "_near.png")
		for v in made:
			v.free()
	get_tree().quit()
