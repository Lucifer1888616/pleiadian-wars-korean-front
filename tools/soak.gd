extends Node
## Plays battle after battle with the picture on, to shake out faults the
## headless tests cannot see. The player is run by a bot, dies, redeploys,
## boards vehicles, pauses, zooms and changes view.
## xvfb-run godot --fixed-fps 60 res://tools/soak.tscn -- <style> <first> <count>

var app: Node

class Driver extends BotBrain:
	func think(dt: float) -> void:
		super.think(dt)

func wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## A few drawn frames, so that drawing code runs too.
func draw() -> void:
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false # needs --fixed-fps

func press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	app.pc._unhandled_input(e)

func battle(cfg: Dictionary, label: String) -> void:
	print("SOAK ", label)
	app._clear_battle()
	await wait(3)
	app.start_battle(cfg)
	var g: Game = app.game
	await wait(10)
	app.spawn.visible = true
	app.spawn.refresh()
	await draw()
	for round_ in 6:
		var u := g.player
		if u == null:
			return
		if not u.alive:
			await wait(int(g.respawn_left(u) * 60.0) + 5)
			var mine := g.owned_posts(u.team)
			if mine.is_empty() or g.over:
				break
			var forced: Variant = g.mode.class_for(u.team) if g.mode else null
			var classes: Array = DB.factions[u.faction_id].classes
			if g.mode_name() == "assault":
				app._on_deploy(mine[0], g.hero_data(u.team, g.heroes_for(u.team)[round_ % g.heroes_for(u.team).size()]), true)
			else:
				app._on_deploy(mine[0], forced if forced != null else classes[round_ % classes.size()], false)
		elif not app.pc.enabled:
			var forced: Variant = g.mode.class_for(u.team) if g.mode else null
			var classes: Array = DB.factions[u.faction_id].classes
			if g.mode_name() == "assault":
				app._on_deploy(g.owned_posts(u.team)[0], g.hero_data(u.team, g.heroes_for(u.team)[0]), true)
			else:
				app._on_deploy(g.owned_posts(u.team)[0], forced if forced != null else classes[round_ % classes.size()], false)
		if not u.alive:
			continue
		u.brain = Driver.new(u, g, 1.5)
		await wait(120)
		app.pc.face(Vector3(u.aim.x, 0, u.aim.z).normalized() if Vector2(u.aim.x, u.aim.z).length() > 0.1 else Vector3.FORWARD)
		await draw()
		for action in ["swap", "reload", "grenade", "ability", "view"]:
			if u.alive:
				press(action)
				await wait(12)
				await draw()
		if u.alive:
			press("view")
			Input.action_press("zoom")
			await wait(10)
			await draw()
			Input.action_release("zoom")
		# board whatever is nearest of our own
		var ours: Array = g.vehicles.filter(func(v): return v.alive and v.team == u.team and v.kind != "relay" and v.occupants.find(null) >= 0)
		if round_ % 2 == 1 and u.alive and not ours.is_empty():
			var v: Vehicle = ours[round_ % ours.size()]
			if v.enter(u):
				await wait(90)
				await draw()
				if u.alive and u.vehicle:
					if round_ == 3:
						v.take_damage(1e9, null)
					else:
						u.vehicle.exit(u)
				await wait(30)
				await draw()
		# wreck something and blow something up
		if not g.map.structures.is_empty():
			var s: Structure = g.map.structures[round_ * 7 % g.map.structures.size()]
			g.explode(s.bounds.get_center(), 6.0, 900.0, u if u.alive else null, -1)
		await draw()
		if u.alive and round_ % 3 == 2:
			u.take_damage(1e9, null)
			await wait(40)
			await draw()
	app._toggle_pause()
	await draw()
	app._toggle_pause()
	if not g.over:
		g.finish(round_robin(label))
	await wait(30)
	await draw()

func round_robin(s: String) -> int:
	return s.length() % 2

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	DB.settings.style = args[0]
	Campaign.save_path = "user://soak.cfg"
	Run.save_path = "user://soak_run.cfg"
	app = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	RenderingServer.render_loop_enabled = false
	await wait(5)
	app.menu.queue_free()
	app.menu = null
	var jobs: Array = []
	var maps: Array = DB.maps.keys()
	var modes: Array = Mode.NAMES.keys()
	for i in maps.size():
		var mode: String = modes[i % modes.size()]
		jobs.append([{"map": maps[i], "mode": mode, "bots": 24, "factions": [["kpa", "rok"], ["pleiadian", "kharzathi"], ["minhapi", "kharzathi"]][i % 3], "tickets": 60}, "%s %s" % [maps[i], mode]])
	for id in ["armistice", "alliance", "jacob", "chapel", "hollowmountain"]:
		jobs.append([Campaign.config(id), "mission " + id])
	var first := int(args[1])
	for k in range(first, mini(first + int(args[2]), jobs.size())):
		await battle(jobs[k][0], jobs[k][1])
	print("SOAK menu")
	app.show_menu()
	for screen in ["show_setup", "show_campaign", "show_run", "show_settings", "show_codex", "show_main"]:
		app.menu.call(screen)
		await wait(3)
		await draw()
	print("SOAK done ", args[0])
	get_tree().quit()
