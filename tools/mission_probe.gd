extends Node
## godot --headless --path . res://tools/mission_probe.tscn
## A bot plays the player's part: fights normally, and heads for objective spots.
func _ready() -> void:
	Campaign.save_path = "user://probe.cfg"
	Engine.time_scale = 8.0
	Engine.physics_ticks_per_second = 480
	Engine.max_physics_steps_per_frame = 64
	var only := OS.get_cmdline_user_args()
	for m in Campaign.missions():
		if only and str(m.id) not in only:
			continue
		var line: String = str(m.id) + ":"
		for run in 3:
			seed(run * 101 + 5)
			var g := Game.new()
			add_child(g)
			g.setup(Campaign.config(m.id))
			var p := g.player
			var mind := BotBrain.new(p, g, 1.0)
			p.brain = mind
			g.deploy(p, g.posts[0], DB.factions.kpa.classes[0])
			var ticks := 0
			var route: PackedVector3Array = []
			var step := 0
			var goal := Vector3.INF
			var pinned := 0
			while not g.over and ticks < 60 * 720:
				await get_tree().physics_frame
				ticks += 1
				var d := g.director
				var o := d.objective()
				var walking: bool = o.get("type", "") in ["reach", "scan"] and p.alive
				p.brain = null if walking else mind
				if walking:
					p.fire = false
				if not p.alive or o.is_empty():
					route = []   # a new life starts somewhere else
					continue
				var at: Variant = d.marker()
				if at != null and o.type in ["reach", "scan", "destroy", "duel", "hold", "capture"]:
					var flat: Vector3 = at - p.global_position
					flat.y = 0
					var want := 2.0 if o.type in ["reach", "scan"] else (25.0 if o.type == "destroy" else 6.0)
					if flat.length() > want:
						# override the bot's own wandering with a route to the objective
						# keep one route and walk its waypoints in turn
						if route.is_empty() or step >= route.size() or goal.distance_to(at) > 3.0:
							goal = at
							route = g.map.nav.path(p.global_position, at)
							step = 0
						while step < route.size() and Vector2(route[step].x - p.global_position.x, route[step].z - p.global_position.z).length() < 1.0:
							step += 1
						if step < route.size():
							var toward: Vector3 = route[step] - p.global_position
							p.move = Vector3(toward.x, 0, toward.z).normalized()
							# as the soldiers do: if the way is blocked, edge round it
							if Vector2(p.velocity.x, p.velocity.z).length() < 0.4:
								pinned += 1
							else:
								pinned = maxi(pinned - 2, 0)
							if pinned > 60:
								p.move = p.move.rotated(Vector3.UP, PI * 0.5)
								if pinned > 100:
									pinned = 0
									route = []
			line += "  [%s obj %d/%d, %.0fs, lives lost %d]" % ["WON" if g.over and g.winner == 0 else ("LOST" if g.over else "STUCK"), g.director.index + 1, m.objectives.size(), g.elapsed, int(m.lives) - g.tickets[0]]
			g.free()
			await get_tree().physics_frame
		print("AUTO ", line)
	get_tree().quit()
