class_name Mode
extends Node3D
## Battle modes beside Conquest: Capture the Flag with two flags or one, Hero
## Assault and Hunt. Posts are fixed in all of them; each side deploys at home.

const NAMES := {"conquest": "Conquest", "ctf2": "Capture the Flag", "ctf1": "One-Flag Capture", "assault": "Hero Assault", "hunt": "Hunt"}
const RETURN_AFTER := 20.0
const TIME_LIMIT := 900.0

var game: Game
var kind := "ctf2"
var limit := 3
var score := [0, 0]
var flags: Array = []
var clock := TIME_LIMIT

func setup(g: Game) -> void:
	game = g
	kind = str(g.config.mode)
	limit = int(g.config.get("limit", 3))
	var last := g.posts.size() - 1
	for i in g.posts.size():
		g.posts[i].force_owner(0 if i == 0 else (1 if i == last else -1))
		g.posts[i].locked = true
	if kind.begins_with("ctf"):
		g.tickets = [9999, 9999]
		if kind == "ctf2":
			_add_flag(0, _stand(0))
			_add_flag(1, _stand(1))
		else:
			_add_flag(-1, g.posts[last / 2].position + Vector3(2.0, 0, 2.0))

func _add_flag(team: int, home: Vector3) -> void:
	var node := Node3D.new()
	add_child(node)
	var color: Color = CommandPost.COLORS[team] if team >= 0 else Color("#e8c848")
	Meshes.instance(Meshes.build([["cyl", Vector3(0, 1.3, 0), Vector3(0.05, 2.6, 8), Color("#b8a060"), Vector3.ZERO, "metal"],
		["ball", Vector3(0, 2.7, 0), Vector3(0.1, 0.1, 0), Color("#f0d060"), Vector3.ZERO, "glow"]]), node)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.3, 0.8)
	sheet.subdivide_width = 12
	sheet.subdivide_depth = 3
	var cloth := ShaderMaterial.new()
	cloth.shader = load("res://shaders/flag.gdshader")
	cloth.set_shader_parameter("cloth", color)
	sheet.material = cloth
	Meshes.instance(sheet, node, Vector3(0.68, 2.15, 0))
	node.position = home
	flags.append({"team": team, "home": home, "node": node, "carrier": null, "loose": 0.0})

func flag_position(f: Dictionary) -> Vector3:
	return (f.node as Node3D).position

func at_home(f: Dictionary) -> bool:
	return f.carrier == null and flag_position(f).distance_to(f.home) < 0.5

func carried_by(u: Soldier) -> Variant:
	for f in flags:
		if f.carrier == u:
			return f
	return null

func _home_of(team: int) -> Vector3:
	return _stand(team)

## A side's flag stand: open ground a third of the way out from its base, so
## that attackers need not fight through the spawn point itself.
func _stand(team: int) -> Vector3:
	var base := game.posts[0 if team == 0 else game.posts.size() - 1].position
	var spot := base.lerp(Vector3(0, base.y, 0), 0.34)
	var free := game.map.nav.world2(game.map.nav.nearest_free(game.map.nav.cell(spot)))
	return Vector3(free.x, game.map.height_at(free.x, free.y), free.y)

func _near(a: Vector3, b: Vector3, r: float) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length() < r and absf(a.y - b.y) < 4.0

func _physics_process(delta: float) -> void:
	if game.over:
		return
	clock -= delta
	for f in flags:
		_tick_flag(f, delta)
	if kind.begins_with("ctf") and clock <= 0.0:
		# level on captures: the side with more eliminations takes it
		var kills := [0, 0]
		for u in game.units:
			kills[u.team] += u.kills
		game.finish(0 if score[0] > score[1] or (score[0] == score[1] and kills[0] >= kills[1]) else 1)

func _tick_flag(f: Dictionary, delta: float) -> void:
	var node: Node3D = f.node
	var carrier = f.carrier
	if carrier != null:
		if not is_instance_valid(carrier) or not carrier.alive:
			f.carrier = null
			f.loose = 0.0
			node.position.y = game.map.height_at(node.position.x, node.position.z)
			game.message.emit("The flag has been dropped!")
			return
		node.position = carrier.global_position
		# brought home: with two flags, only while your own still stands there
		var goal := _home_of(carrier.team) if kind == "ctf2" else _home_of(1 - carrier.team)
		var own_safe: bool = kind != "ctf2" or flags.any(func(o): return o.team == carrier.team and at_home(o))
		if own_safe and _near(carrier.global_position, goal, 6.0):
			score[carrier.team] += 1
			carrier.captures += 1
			carrier.score += 10
			game.message.emit("%s scores for %s!" % [carrier.display_name, DB.factions[game.config.factions[carrier.team]].short])
			Sfx.play_ui("capture" if game.player == null or carrier.team == game.player.team else "lost")
			_send_home(f)
			if score[carrier.team] >= limit:
				game.finish(carrier.team)
		return
	if not at_home(f):
		f.loose += delta
		if f.loose > RETURN_AFTER:
			_send_home(f)
			game.message.emit("A flag has returned.")
			return
	for u in game.units:
		if not u.alive or u.vehicle or not _near(u.global_position, node.position, 2.4):
			continue
		if kind == "ctf1" or u.team != f.team:
			f.carrier = u
			game.message.emit("%s has taken the flag!" % u.display_name)
			Sfx.play_ui("flag", 600)
			Sfx.play_ui("capture" if game.player == null or u.team == game.player.team else "lost")
			return
		elif not at_home(f):
			u.score += 4
			_send_home(f)
			game.message.emit("%s returned the flag." % u.display_name)
			return

func _send_home(f: Dictionary) -> void:
	f.carrier = null
	f.loose = 0.0
	(f.node as Node3D).position = f.home

## Where a bot should head, or null to leave it to its own judgement.
func objective_for(u: Soldier) -> Variant:
	if kind == "assault" or kind == "hunt":
		return _nearest_enemy(u)
	if carried_by(u) != null:
		if kind == "ctf2":
			return _home_of(u.team)
		return _round_wing(u, _home_of(1 - u.team))
	var spread := Vector3((u.brain.place - 1.5) * 1.6, 0, (u.brain.squad % 3 - 1) * 2.0)
	if kind == "ctf1":
		var f: Dictionary = flags[0]
		return flag_position(f) + (spread if f.carrier != null else Vector3.ZERO)
	var mine: Dictionary = flags[u.team]
	var theirs: Dictionary = flags[1 - u.team]
	# part of each side guards or chases; the rest go for the other flag
	# we hold theirs but ours is gone: nothing counts until it is won back
	if theirs.carrier != null and theirs.carrier.team == u.team and not at_home(mine):
		return flag_position(mine)
	if u.brain.place == 3:
		return flag_position(mine) + (spread * 2.0 if at_home(mine) else Vector3.ZERO)
	if theirs.carrier != null:
		return flag_position(theirs) + spread
	# attack round a wing; the two sides take opposite ones, so that they do not
	# simply meet head on in the middle
	return _round_wing(u, flag_position(theirs))

## The way to a goal in the enemy's half: round a wing first, then in.
func _round_wing(u: Soldier, goal: Vector3) -> Vector3:
	var enemy_way := 1.0 if u.team == 0 else -1.0
	if u.global_position.z * enemy_way < -6.0:
		var wing := (1.0 if u.brain.squad % 2 == 0 else -1.0) * enemy_way
		return Vector3(wing * game.map.size * 0.22, 0, 4.0 * enemy_way)
	return goal

func _nearest_enemy(u: Soldier) -> Variant:
	var best: Variant = null
	var near := INF
	for e in game.units:
		if e.alive and e.team != u.team:
			var d: float = e.global_position.distance_squared_to(u.global_position)
			if d < near:
				near = d
				best = e.global_position
	return best

## The class forced on a side by the mode, or null for a free choice.
func class_for(team: int) -> Variant:
	if kind == "hunt" and team == 1:
		return stalker(game.config.factions[1])
	return null

## The quarry of a Hunt: fast, tough and armed only with a blade.
static func stalker(faction_id: String) -> Dictionary:
	return {"id": "stalker", "name": "Stalker", "weapons": ["blade"], "health": 150, "speed": 9.6, "grenades": 0}

func status() -> String:
	var a: String = DB.factions[game.config.factions[0]].short
	var b: String = DB.factions[game.config.factions[1]].short
	if kind.begins_with("ctf"):
		return "%s  %d — %d  %s      first to %d      %d:%02d" % [a, score[0], score[1], b, limit, int(maxf(clock, 0)) / 60, int(maxf(clock, 0)) % 60]
	return NAMES.get(kind, kind).to_upper()
