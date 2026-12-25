extends Node
## Application flow: menu, battle, spawn screen, pause.

var menu: Menu
var game: Game
var pc: PlayerController
var hud: Hud
var spawn: SpawnScreen
var pause_panel: PanelContainer
var layer := CanvasLayer.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	show_menu()

func show_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for n in [game, hud, spawn, pause_panel]:
		if n:
			n.queue_free()
	game = null
	hud = null
	spawn = null
	pause_panel = null
	menu = Menu.new()
	menu.start_battle.connect(start_battle)
	layer.add_child(menu)
	Sfx.play_music("menu")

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
	game.match_over.connect(func(_w): Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; spawn.visible = false; pc.enabled = false)
	Sfx.play_music("north" if int(game.config.player_team) == 0 else "south")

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

func _process(_delta: float) -> void:
	if game == null or game.player == null:
		if game:
			_overview()
		return
	if not game.player.alive and not game.over:
		# A short look at the fallen before the deployment map.
		if not spawn.visible and game.respawn_left(game.player) < float(game.config.respawn) - 1.5:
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
	Ui.button("Abandon battle", show_menu, box, 260)
