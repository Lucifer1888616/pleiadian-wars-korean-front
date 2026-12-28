class_name MissionDirector
extends Node
## Runs a mission's objectives in order and reports dialogue, markers and outcome.

signal said(speaker: String, line: String)

var game: Game
var data: Dictionary
var index := -1
var timer := 0.0
var kills := 0
var failure := ""
var done := false
var targets: Array[Vehicle] = []
var rival: Soldier = null
var _points: Array = []
var _beacons: Array[Node3D] = []
var _held := false

func objective() -> Dictionary:
	return data.objectives[index] if index >= 0 and index < data.objectives.size() else {}

func setup(g: Game, mission: Dictionary) -> void:
	game = g
	data = mission
	game.unit_fell.connect(func(u): if u.team == 1: kills += 1)

## Objectives begin once the player first reaches the field.
func _physics_process(delta: float) -> void:
	if done or game.over:
		return
	if index < 0:
		if game.player and game.player.alive:
			_begin(0)
		return
	var o := objective()
	var u := game.player
	var here: bool = u != null and u.alive
	var complete := false
	match o.type:
		"reach":
			complete = here and _near(u.global_position, _at(o.at), float(o.radius))
		"capture":
			complete = game.posts[int(o.post)].owner_team == 0
		"hold":
			var post: CommandPost = game.posts[int(o.post)]
			if post.owner_team == 0:
				_held = true
				timer += delta
			elif _held and post.owner_team == 1:
				_fail("%s fell to the enemy." % post.post_name)
				return
			complete = timer >= float(o.seconds)
		"eliminate":
			complete = kills >= int(o.count)
		"scan":
			for i in range(_points.size() - 1, -1, -1):
				if here and u.vehicle == null and _near(u.global_position, _points[i], 4.0):
					timer += delta
					if timer >= float(o.seconds):
						timer = 0.0
						_points.remove_at(i)
						_beacons[i].queue_free()
						_beacons.remove_at(i)
						Sfx.play_ui("capture")
					break
			complete = _points.is_empty()
		"destroy":
			complete = targets.all(func(v): return not is_instance_valid(v) or not v.alive)
		"duel":
			if not rival.alive or not rival.is_hero:
				complete = true
			elif o.get("withdraw", false) and rival.health < rival.max_health * 0.25:
				rival.is_hero = false
				rival.die(null)
				rival.visible = false
				complete = true
	if complete:
		_say(o.say_done)
		if index + 1 < data.objectives.size():
			_begin(index + 1)
		else:
			done = true
			game.finish(0)

func _at(a: Array) -> Vector3:
	return Vector3(a[0], game.map.height_at(a[0], a[1]), a[1])

func _near(p: Vector3, q: Vector3, r: float) -> bool:
	return Vector2(p.x - q.x, p.z - q.z).length() < r

func _fail(why: String) -> void:
	failure = why
	done = true
	game.finish(1)

func _say(lines: Array) -> void:
	for l in lines:
		said.emit(l[0], l[1])

func _begin(i: int) -> void:
	index = i
	timer = 0.0
	kills = 0
	_held = false
	var o := objective()
	_say(o.say_start)
	for who in o.get("arrive", []):
		var spot := Vector3(who[1], 0, who[2])
		spot.y = game.map.height_at(spot.x, spot.z)
		game.spawn_ally(who[0], spot)
	var at: int = o.get("focus", o.get("post", data.get("focus", -1)))
	game.focus = [at, at]
	# squads turn to a new objective at once
	for unit in game.units:
		if unit.brain:
			unit.brain._objective_time = 0.0
	match o.type:
		"hold":
			# a post the player must defend starts in friendly hands unless it has to be taken
			var post: CommandPost = game.posts[int(o.post)]
			if not o.get("capture_first", false):
				post.force_owner(0)
		"scan":
			for p in o.points:
				_points.append(_at(p))
				var beacon := Node3D.new()
				beacon.position = _at(p)
				game.add_child(beacon)
				Meshes.instance(Meshes.build([["cyl", Vector3(0, 0.15, 0), Vector3(0.5, 0.3, 8), Color("#404048"), Vector3.ZERO, "metal"],
					["cyl", Vector3(0, 0.9, 0), Vector3(0.06, 1.3, 6), Color("#b08a3a"), Vector3.ZERO, "metal"],
					["ball", Vector3(0, 1.7, 0), Vector3(0.22, 0.22, 0), Color("#50ffb0"), Vector3.ZERO, "glow"]]), beacon)
				_beacons.append(beacon)
		"destroy":
			targets = []
			for t in o.targets:
				targets.append(game.spawn_target(t.kind, _at(t.at), float(t.get("health", 0.0))))
		"duel":
			rival = game.spawn_rival(o.hero, _at(o.at), float(o.get("health", 0.0)))

## Where the current objective is, or null when it has no single place.
func marker() -> Variant:
	var o := objective()
	if o.is_empty() or done:
		return null
	match o.type:
		"reach":
			return _at(o.at)
		"capture", "hold":
			return game.posts[int(o.post)].global_position
		"scan":
			return _points[0] if _points.size() else null
		"destroy":
			for v in targets:
				if is_instance_valid(v) and v.alive:
					return v.global_position
		"duel":
			return rival.global_position
	return null

func progress_text() -> String:
	var o := objective()
	if o.is_empty():
		return ""
	match o.type:
		"hold":
			return "%d s remaining" % ceili(float(o.seconds) - timer)
		"eliminate":
			return "%d / %d" % [mini(kills, int(o.count)), int(o.count)]
		"scan":
			return "%d left · recording %d%%" % [_points.size(), int(timer / float(o.seconds) * 100.0)]
		"destroy":
			return "%d left" % targets.filter(func(v): return is_instance_valid(v) and v.alive).size()
		"duel":
			return "%d%%" % int(rival.health / rival.max_health * 100.0)
	return ""
