extends Node
## Screens of the menu. xvfb-run godot --fixed-fps 60 res://tools/menu_shots.tscn -- <folder>

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	Run.save_path = "user://shots_run.cfg"
	var app: Node = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	RenderingServer.render_loop_enabled = false # needs --fixed-fps
	for screen in ["menu_main", "menu_setup", "menu_campaign", "menu_settings", "menu_codex", "menu_run", "menu_back"]:
		if screen == "menu_setup":
			app.menu.show_setup()
		elif screen == "menu_campaign":
			app.menu.show_campaign()
		elif screen == "menu_settings":
			app.menu.show_settings()
		elif screen == "menu_codex":
			app.menu.show_codex()
		elif screen == "menu_run":
			Run.begin(5)
			app.menu.show_run()
		elif screen == "menu_back":
			app.menu.show_main()
		for i in 420:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/" + screen + ".png")
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
