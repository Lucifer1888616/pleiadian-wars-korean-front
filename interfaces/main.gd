extends Node
## Application flow: menu, battle, spawn screen, pause.

var menu: Menu
var game: Game
var pc: PlayerController
var hud: Hud
var spawn: SpawnScreen
var pause_panel: PanelContainer
var debrief: PanelContainer
var layer := CanvasLayer.new()
var post := CanvasLayer.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	# the picture filter sits between the 3D view and the interface
	layer.layer = 2
	post.layer = 1
	add_child(post)
	var filter := ColorRect.new()
	filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ps2_post.gdshader")
	filter.material = mat
	post.add_child(filter)
	_filter = filter
	post.visible = false
	show_menu()

var _filter: ColorRect

func show_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clear_battle()
	menu = Menu.new()
	menu.start_battle.connect(start_battle)
	menu.start_mission.connect(func(id): start_battle(Campaign.config(id, menu.choice.difficulty)))
	layer.add_child(menu)
	Sfx.play_music("menu")

func _clear_battle() -> void:
	get_tree().paused = false
	for n in [game, hud, spawn, pause_panel, debrief]:
		if n:
			n.queue_free()
	debrief = null
	game = null
	hud = null
	spawn = null
	pause_panel = null

func start_battle(config: Dictionary) -> void:
	if menu:
		menu.queue_free()
		menu = null
	game = Game.new()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	game.setup(config)
	pc = PlayerController.new()
	pc.game = game
	game.add_child(pc)
	hud = Hud.new()
	hud.game = game
	hud.pc = pc
	layer.add_child(hud)
	spawn = SpawnScreen.new()
	spawn.game = game
	spawn.visible = false
	layer.add_child(spawn)
	spawn.deploy_requested.connect(_on_deploy)
	game.match_over.connect(_on_match_over)
	Sfx.play_music("north" if int(game.config.player_team) == 0 else "south")

func _on_match_over(winner: int) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	spawn.visible = false
	pc.enabled = false
	if game.director:
		_show_debrief(winner == 0)
	elif game.config.get("run", false):
		_finish_run(winner == 0)

func _finish_run(won: bool) -> void:
	var state := Run.load_run()
	var deaths: int = game.player.deaths if game.player else 0
	state = Run.finish(state, game.mode_name(), won, game.tickets[0], deaths)
	debrief = PanelContainer.new()
	debrief.theme = Ui.theme()
	debrief.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	debrief.grow_horizontal = Control.GROW_DIRECTION_BOTH
	debrief.grow_vertical = Control.GROW_DIRECTION_BOTH
	layer.add_child(debrief)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	debrief.add_child(box)
	Ui.label("VICTORY" if won else "DEFEAT", box, 28, Color("#d8b05a"))
	Ui.label("Reinforcements left: %d" % int(state.strength), box, 16)
	if state.over:
		Ui.label("The run is won." if state.won else "The run is over.", box, 18)
	Ui.button("Continue", func():
		show_menu()
		menu.show_run(), box, 300)
	Ui.focus_first.call_deferred(box)

func _show_debrief(won: bool) -> void:
	var id: String = game.config.mission
	var difficulty: float = game.config.difficulty
	var m := Campaign.mission(id)
	if won:
		Campaign.complete(id)
	debrief = PanelContainer.new()
	debrief.theme = Ui.theme()
	debrief.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	debrief.grow_horizontal = Control.GROW_DIRECTION_BOTH
	debrief.grow_vertical = Control.GROW_DIRECTION_BOTH
	layer.add_child(debrief)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	debrief.add_child(box)
	Ui.label("MISSION COMPLETE" if won else "MISSION FAILED", box, 28, Color("#d8b05a"))
	Ui.label(m.title, box, 18)
	var text := Ui.label(m.debrief if won else game.director.failure, box, 16)
	text.custom_minimum_size.x = 480
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var next := Campaign.next_after(id)
	var replay := func():
		var target := next if won and next != "" else id
		_clear_battle()
		start_battle(Campaign.config(target, difficulty))
	if won and next == "":
		Ui.label("End of Act IV.", box, 16, Color("#d8b05a"))
	else:
		Ui.button("Next mission" if won else "Try again", replay, box)
	Ui.button("Main menu", show_menu, box)
	Ui.focus_first.call_deferred(box)

func _on_deploy(post: CommandPost, data: Dictionary, hero: bool) -> void:
	if game.deploy(game.player, post, data, hero):
		spawn.visible = false
		pc.enabled = true
		var toward := -game.player.global_position
		toward.y = 0.0
		pc.face(toward.normalized() if toward.length() > 1.0 else Vector3.FORWARD)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _overview() -> void:
	pc.camera.global_position = Vector3(sin(game.elapsed * 0.05) * 95.0, 55.0, cos(game.elapsed * 0.05) * 95.0)
	pc.camera.look_at(Vector3.ZERO)
	pc.camera.fov = 70.0

## 448 lines of 3D in PS2 mode; the interface stays sharp.
func _apply_style() -> void:
	var classic: bool = game != null and DB.ps2()
	post.visible = classic
	var retro: bool = game != null and DB.retro()
	if _filter:
		var wanted := "res://shaders/retro_post.gdshader" if retro else "res://shaders/ps2_post.gdshader"
		var mat := _filter.material as ShaderMaterial
		if mat.shader.resource_path != wanted:
			mat.shader = load(wanted)
	var view := get_viewport()
	var lines := 400.0 if retro else 448.0
	var scale := clampf(lines / _screen_height(), 0.25, 1.0) if classic else 1.0
	if not is_equal_approx(view.scaling_3d_scale, scale):
		view.scaling_3d_scale = scale
	view.msaa_3d = Viewport.MSAA_DISABLED if classic else Viewport.MSAA_4X

func _screen_height() -> float:
	return maxf(float(get_viewport().get_visible_rect().size.y), float(DisplayServer.window_get_size().y))

func _process(_delta: float) -> void:
	_apply_style()
	if game == null or game.player == null:
		if game:
			_overview()
		return
	if not game.player.alive and not game.over:
		# A short look at the fallen before the deployment map.
		if not spawn.visible and game.respawn_left(game.player) < float(game.config.respawn) - minf(2.2, float(game.config.respawn) * 0.6):
			pc.enabled = false
			spawn.visible = true
			spawn.refresh()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if spawn.visible:
			_overview()

func _unhandled_input(e: InputEvent) -> void:
	if game == null:
		return
	if e.is_action_pressed("menu"):
		if game.over:
			show_menu()
		else:
			_toggle_pause()
	elif e.is_action_pressed("hero") and game.player and game.player.alive and not get_tree().paused:
		var u := game.player
		if game.hero_available(u) and not u.is_hero and u.vehicle == null:
			for p in game.posts:
				if p.owner_team == u.team and p.global_position.distance_to(u.global_position) < CommandPost.RADIUS:
					var ready := game.ready_heroes(u)
					var id: String = game.preferred_hero if game.preferred_hero in ready else ready[0]
					game.deploy(u, p, game.hero_data(u.team, id), true)
					return

func _toggle_pause() -> void:
	if pause_panel:
		pause_panel.queue_free()
		pause_panel = null
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if pc.enabled else Input.MOUSE_MODE_VISIBLE
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_panel = PanelContainer.new()
	pause_panel.theme = Ui.theme()
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	layer.add_child(pause_panel)
	var box := VBoxContainer.new()
	pause_panel.add_child(box)
	Ui.label("PAUSED", box, 24)
	Ui.button("Resume", _toggle_pause, box, 260).grab_focus.call_deferred()
	Ui.button("Abandon battle", func():
		if game and game.config.get("run", false) and not game.over:
			Run.abandon(Run.load_run())
		show_menu(), box, 260)
