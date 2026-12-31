class_name Game
extends Node3D
## One battle: rules, rosters, reinforcements, respawns and victory.

signal message(text: String)
signal kill_feed(text: String)
signal match_over(winner: int)
signal unit_fell(u: Soldier)

var config := {"map": "kaesong", "factions": ["kpa", "rok"], "bots": 32, "difficulty": 1.0,
	"tickets": 150, "heroes": true, "friendly_fire": false, "respawn": 6.0, "player_team": 0, "spectate": false, "mission": "", "pace": "", "mode": "conquest", "vehicles": true, "perks": []}
var mode: Mode = null
var map: BattleMap
var projectiles: Projectiles
var effects: Effects
var posts: Array[CommandPost] = []
var units: Array[Soldier] = []
var vehicles: Array[Vehicle] = []
var player: Soldier = null
var tickets := [250, 250]
var friendly_fire := false
var over := false
var winner := -1
var elapsed := 0.0
var hero_out: Array = [null, null]
var hero_used := {}
var director: MissionDirector = null
## Post index each side's AI favours, or -1.
var focus := [-1, -1]
## Camera shake still to be felt by the player.
var shake := 0.0
## How brisk the battle is. Tactical is the default; Arcade is the old speed.
const PACES := {
	"tactical": {"speed": 0.5, "sprint": 1.32, "health": 2.2, "capture": 3.0, "respawn": 13.0, "react": 2.1, "vehicle": 0.58, "rest": 1.9},
	"arcade": {"speed": 1.0, "sprint": 1.55, "health": 1.0, "capture": 1.0, "respawn": 6.0, "react": 0.4, "vehicle": 1.0, "rest": 1.0},
}
var pace: Dictionary = PACES.tactical
const FOLLOWERS := 4
var preferred_hero := ""
var _respawns := {}
var _vehicle_slots: Array = []
var _bleed := [0.0, 0.0]
var _wiped := [0.0, 0.0]
var _think_i := 0
var _squads := {}
var _pickups: Node3D

func setup(cfg: Dictionary) -> void:
	config.merge(cfg, true)
	friendly_fire = config.friendly_fire
	pace = PACES.get(str(config.pace), PACES.get(str(DB.settings.pace), PACES.tactical))
	if not cfg.has("respawn"):
		config.respawn = pace.respawn
	tickets = [int(config.tickets), int(config.tickets)]
	map = BattleMap.new()
	add_child(map)
	map.build(DB.maps[config.map])
	_set_the_scene()
	for s in map.structures:
		s.game = self
	effects = Effects.new()
	add_child(effects)
	projectiles = Projectiles.new()
	projectiles.game = self
	add_child(projectiles)
	_pickups = Node3D.new()
	add_child(_pickups)
	for i in map.data.posts.size():
		var d: Dictionary = map.data.posts[i]
		var p := CommandPost.new()
		p.game = self
		add_child(p)
		p.position = Vector3(d.pos[0], map.height_at(d.pos[0], d.pos[1]), d.pos[1])
		p.setup(i, d)
		posts.append(p)
	var mission: Dictionary = Campaign.mission(config.mission) if config.mission != "" else {}
	if mission:
		for i in posts.size():
			posts[i].force_owner(int(mission.posts[i]))
		# the enemy's home post cannot be taken, so their troops keep arriving
		posts[posts.size() - 1].locked = true
	_prepare_models()
	if config.has("team_tickets"):
		tickets = [int(config.team_tickets[0]), int(config.team_tickets[1])]
	for v in (map.data.get("vehicles", []) if mission.get("vehicles", config.vehicles) else []):
		_vehicle_slots.append({"data": v, "vehicle": null, "timer": 0.0})
	_update_vehicle_spawns(0.0)
	var per_team := int(config.bots) / 2
	for t in 2:
		if mission:
			per_team = int(mission.allies if t == 0 else mission.enemies)
		for i in per_team:
			var is_p: bool = not config.spectate and t == int(config.player_team) and i == 0
			var u := _make_unit(t, i, is_p)
			if is_p:
				player = u
				u.visible = false
				u.alive = false
			else:
				# campaign enemies aim a little worse than your own company
				var skill: float = config.difficulty * (0.7 if mission and t == 1 else 1.0)
				if t == 0 and has_perk("veterans"):
					skill *= 1.4
				u.brain = BotBrain.new(u, self, skill)
				u.brain.squad = i / BotBrain.SQUAD_SIZE
				u.brain.place = i % BotBrain.SQUAD_SIZE
				_respawns[u] = 0.05 * i
	for u in units:
		if u.brain:
			var key: int = u.team * 1000 + u.brain.squad
			if not _squads.has(key):
				_squads[key] = []
			_squads[key].append(u)
	if mission:
		director = MissionDirector.new()
		add_child(director)
		director.setup(self, mission)
	elif str(config.mode) != "conquest":
		mode = Mode.new()
		add_child(mode)
		mode.setup(self)
	if DB.retro():
		ambient = Ambient.new()
		add_child(ambient)
		ambient.setup(self)

var ambient: Ambient = null

func mode_name() -> String:
	return mode.kind if mode else "conquest"

func has_perk(id: String) -> bool:
	return id in config.perks

## Footstep surface and background sound, from the map's theme.
var step_sound := "step_dirt"

func _set_the_scene() -> void:
	var theme: Dictionary = map.data.get("theme", {})
	var snow: bool = theme.get("snow", false)
	var cavern: bool = theme.get("cavern", false)
	var paved: bool = str(theme.get("layers", ["grass"])[0]) == "paving"
	step_sound = "step_snow" if snow else ("step_stone" if paved or cavern else "step_dirt")
	Sfx.play_ambience("cavern" if cavern else ("snow" if snow else ("water" if map.data.has("water") else "wind")), cavern)

func _exit_tree() -> void:
	Sfx.stop_ambience()

## Every soldier and vehicle mesh this battle can call on, built during loading
## so that none is built in the middle of a fight.
func _prepare_models() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var peoples: Array = config.factions.duplicate()
	if str(config.get("ally", "")) != "":
		peoples.append(config.ally)
	for fid in peoples:
		var f: Dictionary = DB.factions[fid]
		if str(config.mode) == "hunt" and fid == config.factions[1]:
			SoldierModel.prepare(fid, f.colors, f.helmet, "stalker", str(f.get("look", "")))
		for c in f.classes:
			SoldierModel.prepare(fid, c.get("colors", f.colors), c.get("helmet", f.helmet), c.id, str(f.get("look", "")))
		if config.heroes:
			for id in f.heroes:
				var h: Dictionary = DB.heroes[id]
				SoldierModel.prepare(h.name, h.get("colors", f.colors), h.get("helmet", f.helmet), "hero", str(h.get("look", "")))
		for spec in map.data.get("vehicles", []):
			if DB.retro():
				for suffix in ["", "_top"]:
					Sprites.sheet("veh_%s_%s%s" % [spec.kind, fid, suffix])
			else:
				Vehicle._meshes_for(spec.kind, fid)

func _make_unit(t: int, i: int, is_p: bool) -> Soldier:
	var u := Soldier.new()
	u.game = self
	u.team = t
	u.faction_id = config.factions[t]
	# in some missions every other comrade comes from an allied people
	if t == 0 and not is_p and i % 2 == 1 and str(config.get("ally", "")) != "":
		u.faction_id = str(config.ally)
	u.is_player = is_p
	u.variant = 0 if is_p else (i + t) % 4
	u.display_name = "You" if is_p else "%s-%02d" % [DB.factions[u.faction_id].short, i + 1]
	add_child(u)
	u.equip(DB.factions[u.faction_id].classes[0])
	u.alive = false
	u.visible = false
	u._shape.disabled = true
	units.append(u)
	return u

func owned_posts(t: int) -> Array:
	return posts.filter(func(p): return p.owner_team == t)

func class_unlocked(u: Soldier, data: Dictionary) -> bool:
	# the basic classes are never lost, however far a score has fallen
	var need := int(data.get("unlock_score", 0))
	return need <= 0 or u.score >= need

func heroes_for(t: int) -> Array:
	return DB.factions[config.factions[t]].heroes

func hero_data(t: int, id := "") -> Dictionary:
	return DB.heroes[id if id != "" else str(heroes_for(t)[0])]

## One hero per side at a time; `once` heroes manifest a single time per battle.
func hero_ready(u: Soldier, id: String) -> bool:
	var h = hero_out[u.team]
	var free: bool = h == null or not is_instance_valid(h) or not h.alive or not h.is_hero
	var d: Dictionary = DB.heroes[id]
	if mode_name() == "assault":
		# every fighter is a hero; only the rare manifestations stay single
		return not d.get("once", false) or not units.any(func(o): return o != u and o.alive and o.is_hero and o.class_data.name == d.name)
	var spent: bool = d.get("once", false) and hero_used.has("%d/%s" % [u.team, id])
	var need := 5 if has_perk("herocall") and u.team == 0 else int(d.unlock_score)
	return config.heroes and free and not spent and u.score >= need

func ready_heroes(u: Soldier) -> Array:
	return heroes_for(u.team).filter(func(id): return hero_ready(u, id))

func hero_available(u: Soldier) -> bool:
	return not ready_heroes(u).is_empty()

## Place a soldier at an owned command post as the given class (or hero).
func deploy(u: Soldier, post: CommandPost, data: Dictionary, hero := false) -> bool:
	if over or post == null or post.owner_team != u.team or tickets[u.team] <= 0:
		return false
	var forced: Variant = mode.class_for(u.team) if mode else null
	if forced != null and not hero:
		data = forced
	u.equip(data, hero)
	if u == player:
		hurts.clear()
	if hero and mode_name() == "assault":
		u.hero_time = 1e9
	var spot := post.global_position
	for attempt in 12:
		var a := randf() * TAU
		spot = post.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(2.5, 7.0)
		if not map.nav.is_blocked(spot):
			break
	spot.y = map.height_at(spot.x, spot.z) + 0.1
	u.spawn_at(spot)
	# a shaft of light where a reinforcement steps in
	if DB.retro() and elapsed > 1.0:
		effects.anim("warp", spot + Vector3(0, 1.4, 0), 3.0)
		Sfx.play_small("warp", spot + Vector3(0, 1.0, 0))
	if hero:
		hero_out[u.team] = u
		for id in DB.heroes:
			if DB.heroes[id].name == data.name:
				hero_used["%d/%s" % [u.team, id]] = true
		if mode_name() != "assault" or u == player:
			message.emit("%s has entered the battle." % data.name)
	if u.brain:
		u.brain.reset()
		var toward := -spot.normalized()
		u.aim = Vector3(toward.x, 0, toward.z).normalized()
	_respawns.erase(u)
	return true

func respawn_left(u: Soldier) -> float:
	return maxf(_respawns.get(u, 0.0), 0.0)

func _spawn_bot(u: Soldier) -> void:
	var owned := owned_posts(u.team)
	if owned.is_empty() or tickets[u.team] <= 0:
		_respawns[u] = 2.0
		return
	# Prefer posts near the fighting.
	var best: CommandPost = owned[0]
	var score := -INF
	for p in owned:
		var near := INF
		for q in posts:
			if q.owner_team != u.team:
				near = minf(near, p.position.distance_to(q.position))
		# reinforce a post under threat, but do not arrive in the thick of it
		var foes: int = p.present[1 - u.team]
		var s := randf() * 60.0 - near + (40.0 if foes == 1 else 0.0) - (90.0 if foes >= 2 else 0.0)
		if s > score:
			score = s
			best = p
	if mode_name() == "assault":
		# as varied a company of heroes as the roster allows
		var choices := ready_heroes(u)
		var absent := choices.filter(func(id): return not units.any(func(o): return o.alive and o.is_hero and o.class_data.name == DB.heroes[id].name))
		deploy(u, best, hero_data(u.team, (absent if absent else choices).pick_random()), true)
		return
	if mode_name() != "hunt" and director == null and hero_available(u) and randf() < 0.5:
		deploy(u, best, hero_data(u.team, ready_heroes(u).pick_random()), true)
		return
	var classes: Array = DB.factions[u.faction_id].classes.filter(func(c): return class_unlocked(u, c))
	var weights := {"rifleman": 5, "heavy": 2, "engineer": 2, "marksman": 1, "support": 2, "officer": 1, "special": 1}
	var bag: Array = []
	for c in classes:
		for i in weights.get(c.id, 1):
			bag.append(c)
	deploy(u, best, bag.pick_random())

func on_death(u: Soldier, attacker: Soldier) -> void:
	# In missions reinforcements are the player's own lives.
	if not over and (director == null or u == player):
		tickets[u.team] = maxi(tickets[u.team] - 1, 0)
	unit_fell.emit(u)
	# a comrade close by calls it
	for mate in units:
		if mate != u and mate.alive and mate.team == u.team and not mate.is_player and mate.global_position.distance_to(u.global_position) < 14.0:
			Sfx.bark("down", mate, mate.faction_id, 9000)
			break
	if attacker and attacker != u:
		if attacker.team != u.team:
			attacker.kills += 1
			attacker.score += 3 if u.is_hero else 1
		else:
			attacker.score -= 1
		kill_feed.emit("%s  ▸  %s" % [attacker.display_name, u.display_name])
	if u.is_hero:
		if mode_name() != "assault":
			message.emit("%s has fallen." % u.class_data.name)
		u.is_hero = false
		if mode_name() != "assault":
			u.score = 0
	_respawns[u] = float(config.respawn)

## The mark at the crosshair when the player's shot tells: 1 and falling.
var hit_mark := 0.0
var kill_mark := 0.0
var last_kill := ""

func player_dealt(victim: Soldier, killed: bool) -> void:
	hit_mark = 1.0
	if killed:
		kill_mark = 1.0
		Sfx.play_ui("kill")
		last_kill = victim.display_name if not victim.is_hero else str(victim.class_data.name)

## Where the player's last wounds came from, for the screen to show.
var hurts: Array = []

func player_hit(attacker: Soldier, amount: float) -> void:
	var from: Vector3 = attacker.global_position if attacker else player.global_position
	hurts.append({"from": from, "t": 1.0, "amount": amount})
	if hurts.size() > 8:
		hurts.remove_at(0)
	shake_at(player.global_position, clampf(amount / 160.0, 0.05, 0.4))

func say_to(u: Soldier, text: String) -> void:
	if u == player:
		message.emit(text)

## Those who took the ground, or won the day, let it show.
func cheer(team: int, near := Vector3.INF, reach := 14.0) -> void:
	for u in units:
		if u.alive and u.team == team and u.vehicle == null and u.model and (near == Vector3.INF or u.global_position.distance_to(near) < reach):
			if u.brain == null or not u.brain._valid_target(u.brain.target):
				u.model.play(Sprites.Act.CHEER)

func on_post_captured(p: CommandPost) -> void:
	cheer(p.owner_team, p.position)
	if DB.retro():
		effects.anim("warp", p.position + Vector3(0, 4.0, 0), 8.0, CommandPost.COLORS[p.owner_team].lightened(0.5))
	for u in units:
		if u.alive and u.team == p.owner_team and u.global_position.distance_to(p.global_position) < CommandPost.RADIUS + 1.0:
			u.captures += 1
			u.score += 3
	message.emit("%s captured %s" % [DB.factions[config.factions[p.owner_team]].name, p.post_name])
	if player:
		Sfx.play_ui("capture" if p.owner_team == player.team else "lost")

func on_post_neutralised(p: CommandPost, old: int) -> void:
	message.emit("%s lost %s" % [DB.factions[config.factions[old]].short, p.post_name])

func on_vehicle_destroyed(v: Vehicle) -> void:
	vehicles.erase(v)
	for slot in _vehicle_slots:
		if slot.vehicle == v:
			slot.vehicle = null
			slot.timer = float(v.def.respawn)
	if v.kind != "relay" and DisplayServer.get_name() != "headless" or config.get("keep_wrecks", false):
		var wreck := Wreck.new()
		wreck.game = self
		add_child(wreck)
		wreck.take(v)
	v.queue_free()

## Vehicles belong to whoever holds their command post.
func _update_vehicle_spawns(delta: float) -> void:
	for slot in _vehicle_slots:
		var d: Dictionary = slot.data
		var post: CommandPost = posts[int(d.post)]
		var v: Vehicle = slot.vehicle
		if v != null:
			var abandoned: bool = v.is_empty() and v.idle_time > 40.0 and v.position.distance_to(v.home) > 6.0
			var stale: bool = v.is_empty() and post.owner_team != v.team
			if abandoned or stale:
				vehicles.erase(v)
				slot.vehicle = null
				slot.timer = 4.0
				v.queue_free()
			continue
		slot.timer -= delta
		if slot.timer > 0.0 or post.owner_team < 0:
			continue
		var x: float = post.position.x + float(d.offset[0])
		var z: float = post.position.z + float(d.offset[1])
		v = Vehicle.new()
		v.game = self
		add_child(v)
		v.setup(d.kind, config.factions[post.owner_team], post.owner_team)
		v.position = Vector3(x, map.height_at(x, z) + 0.2, z)
		v.home = v.position
		v.set_heading(PI if post.position.z < 0.0 else 0.0)
		slot.vehicle = v
		vehicles.append(v)

func explode(pos: Vector3, radius: float, damage: float, attacker: Soldier, team: int) -> void:
	if ambient:
		ambient.startle(pos)
	effects.burst(pos, Color("#ffa030"), 30, radius * 2.0)
	var ground := map.height_at(pos.x, pos.z)
	if pos.y - ground < 1.6:
		effects.scorch(Vector3(pos.x, ground + 0.06, pos.z), radius * 0.8)
		effects.debris(Vector3(pos.x, ground + 0.3, pos.z), Color("#7c6444"), int(radius), 5.0, ground)
	Sfx.play_at("explosion", pos)
	for u in units:
		if u.alive and u.vehicle == null and (friendly_fire or u.team != team or u == attacker):
			var d := pos.distance_to(u.global_position + Vector3.UP)
			if d < radius:
				var away := (u.global_position + Vector3.UP - pos).normalized()
				u.knock = away * (11.0 * (1.0 - d / radius * 0.6)) + Vector3(0, 4.0, 0)
				u.take_damage(damage * (1.0 - d / radius * 0.6), attacker)
				u.knock = Vector3.ZERO
	shake_at(pos, radius * 0.07)
	for u in units:
		if u.alive and u.global_position.distance_to(pos) < radius * 2.5:
			u.suppression = minf(u.suppression + 0.5, 1.0)
	for s in map.structures:
		if not s.destroyed:
			var near := s.distance_to(pos)
			if near < radius:
				s.take_damage(damage * (1.0 - near / radius * 0.5), attacker)
	for v in vehicles.duplicate():
		if v.alive and (friendly_fire or v.team != team):
			var d: float = pos.distance_to(v.global_position + Vector3.UP)
			var reach: float = radius + float(v.def.size[0]) * 0.5
			if d < reach:
				v.take_damage(damage * (1.0 - d / reach * 0.6), attacker)

## Shake falls off with distance from the player.
func shake_at(pos: Vector3, strength: float) -> void:
	if player and player.alive:
		var d := pos.distance_to(player.global_position)
		shake = minf(shake + strength * clampf(1.0 - d / 35.0, 0.0, 1.0), 0.9)

func melee(u: Soldier, damage: float, reach: float) -> void:
	var fwd := Vector3(u.aim.x, 0, u.aim.z).normalized()
	for e in units:
		if e.alive and e.team != u.team and e.vehicle == null:
			var to := e.global_position - u.global_position
			if to.length() < reach and fwd.dot(to.normalized()) > 0.35:
				e.take_damage(damage, u)
				Sfx.play_small("melee_hit", e.global_position + Vector3(0, 1.0, 0))
	for v in vehicles.duplicate():
		if v.alive and v.team != u.team and v.global_position.distance_to(u.global_position) < reach + float(v.def.size[2]) * 0.5:
			v.take_damage(damage * 0.6, u)

func repair_beam(u: Soldier, amount: float, reach: float) -> void:
	for v in vehicles:
		if v.team == u.team and v.global_position.distance_to(u.global_position) < reach:
			if v.repair(amount):
				effects.burst(v.global_position + Vector3(0, 1.6, 0), Color("#60ffff"), 5, 3.0)
				return

func run_over(v: Vehicle) -> void:
	var d := v.driver()
	for u in units:
		if u.alive and u.vehicle == null and u.team != v.team and u.global_position.distance_to(v.global_position) < float(v.def.size[0]) * 0.6 + 0.4:
			u.take_damage(200.0, d)

func drop_pickup(pos: Vector3, _kind: String) -> void:
	var p := Pickup.new()
	p.game = self
	p.position = Vector3(pos.x, map.height_at(pos.x, pos.z), pos.z)
	_pickups.add_child(p)

func _physics_process(delta: float) -> void:
	if map == null:
		return
	_drive_bots(delta)
	if over:
		return
	elapsed += delta
	_tick_posts(delta)
	_update_vehicle_spawns(delta)
	for u in _respawns.keys():
		_respawns[u] -= delta
		if _respawns[u] <= 0.0 and u.brain:
			_spawn_bot(u)
	_check_victory(delta)

## Each bot thinks roughly five times a second, a slice per tick.
func _drive_bots(delta: float) -> void:
	var n := units.size()
	if n == 0 or over:
		return
	var slice := maxi(int(ceil(n / 12.0)), 1)
	for i in slice:
		_think_i = (_think_i + 1) % n
		var u := units[_think_i]
		if u.brain and u.alive:
			u.brain.think(delta * n / slice)
	for u in units:
		if u.brain and u.alive:
			u.brain.act(delta)

func _tick_posts(delta: float) -> void:
	for p in posts:
		var count := [0, 0]
		for u in units:
			if u.alive and Vector2(u.global_position.x - p.position.x, u.global_position.z - p.position.z).length() < CommandPost.RADIUS:
				if u.vehicle == null or u.vehicle.kind != "saucer":
					count[u.team] += 1
		p.tick(delta, count[0], count[1])

func squad_members(t: int, squad: int) -> Array:
	return _squads.get(t * 1000 + squad, [])

func pickups() -> Array:
	return _pickups.get_children()

var _noise_at := {}

## Gunfire carries: enemies nearby who see nothing turn to look.
func noise(from: Soldier) -> void:
	if elapsed < float(_noise_at.get(from, 0.0)):
		return
	_noise_at[from] = elapsed + 1.5
	for u in units:
		if u.alive and u.brain and u.team != from.team and u.global_position.distance_squared_to(from.global_position) < 1600.0:
			u.brain.heard(from.global_position)

## The first member of a squad still on foot and alive leads it.
func squad_leader(t: int, squad: int) -> Soldier:
	for u in _squads.get(t * 1000 + squad, []):
		if u.alive and u.vehicle == null and not u.brain.following:
			return u
	return null

## True when someone in the squad has fallen well behind its leader.
func squad_straggles(t: int, squad: int) -> bool:
	var leader := squad_leader(t, squad)
	if leader == null:
		return false
	for u in _squads.get(t * 1000 + squad, []):
		if u != leader and u.alive and u.vehicle == null:
			var d: float = u.global_position.distance_to(leader.global_position)
			if d > 14.0 and d < 40.0:
				return true
	return false

func followers() -> Array:
	return units.filter(func(u): return u.alive and u.brain and u.brain.following)

## Call nearby friendly infantry to follow the player, or dismiss them.
func command_squad() -> void:
	if player == null or not player.alive:
		return
	var mine := followers()
	if mine:
		for u in mine:
			u.brain.following = false
		message.emit("Squad dismissed.")
		return
	var near := units.filter(func(u): return u != player and u.alive and u.brain and u.team == player.team and u.vehicle == null and not u.is_hero and u.global_position.distance_to(player.global_position) < 30.0)
	near.sort_custom(func(a, b): return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	var room := FOLLOWERS + (3 if has_perk("squad") else 0)
	for i in mini(near.size(), room):
		near[i].brain.following = true
		near[i].brain.cover = Vector3.INF
		near[i].brain.path = []
	message.emit("Squad, follow me! (%d)" % mini(near.size(), room) if near else "No one close enough to hear you.")

func finish(who: int) -> void:
	if over:
		return
	over = true
	cheer.call_deferred(who)
	winner = who
	match_over.emit(winner)

## Spawns a mission objective: a covenant relay, or an enemy vehicle with a pilot.
func spawn_target(kind: String, at: Vector3, health := 0.0) -> Vehicle:
	var v := Vehicle.new()
	v.game = self
	add_child(v)
	v.setup(kind, config.factions[1], 1)
	v.position = at + Vector3(0, 0.2, 0)
	v.home = v.position
	if health > 0.0:
		v.def = v.def.duplicate()
		v.def.health = health
		v.health = health
	vehicles.append(v)
	if kind != "relay":
		var pilot := _spare_enemy()
		if pilot and deploy(pilot, posts[posts.size() - 1], DB.factions[pilot.faction_id].classes[0]):
			pilot.global_position = v.position
			v.enter(pilot)
	return v

func spawn_rival(id: String, at: Vector3, health := 0.0) -> Soldier:
	var u := _spare_enemy()
	deploy(u, posts[posts.size() - 1], DB.heroes[id], true)
	u.global_position = at + Vector3(0, 0.2, 0)
	u.hero_time = 1e9
	if health > 0.0:
		u.max_health = health
		u.health = health
	u.display_name = DB.heroes[id].name
	return u

## A named ally joins the field. They take one comrade's place and do not use up
## the side's hero slot, so the player may still become a hero.
func spawn_ally(id: String, at: Vector3) -> Soldier:
	var spare: Soldier = null
	for u in units:
		if u.team == 0 and not u.is_player and u.vehicle == null and not u.is_hero:
			spare = u
	var owned := owned_posts(0)
	if spare == null or owned.is_empty():
		return null
	var slot: Variant = hero_out[0]
	var d: Dictionary = DB.heroes[id]
	if not deploy(spare, owned[0], d, true):
		return null
	hero_out[0] = slot
	spare.global_position = at + Vector3(0, 0.2, 0)
	# the goddess manifests only for a time; the others stay
	if not d.get("once", false):
		spare.hero_time = 1e9
	spare.display_name = d.name
	return spare

func _spare_enemy() -> Soldier:
	for u in units:
		if u.team == 1 and u.vehicle == null and not u.is_hero:
			return u
	return units[units.size() - 1]

func _check_victory(delta: float) -> void:
	if director:
		if tickets[0] <= 0 and not player.alive:
			director._fail("Your company has no reinforcements left.")
		return
	for t in 2:
		# Holding the majority of posts drains the enemy's reinforcements.
		if owned_posts(t).size() * 2 > posts.size():
			_bleed[1 - t] += delta
			if _bleed[1 - t] >= 4.0:
				_bleed[1 - t] = 0.0
				tickets[1 - t] = maxi(tickets[1 - t] - 1, 0)
		var alive_any := units.any(func(u): return u.team == t and u.alive)
		var has_post := not owned_posts(t).is_empty()
		_wiped[t] = _wiped[t] + delta if not has_post else 0.0
		if tickets[t] <= 0 or (not has_post and (not alive_any or _wiped[t] > 30.0)):
			finish(1 - t)
			return

func awards() -> Array:
	var out: Array = []
	var ranked := units.duplicate()
	for spec in [["Order of the Seven Stars (most eliminations)", "kills"], ["Banner of the Horizon (most captures)", "captures"], ["Sacred Current Citation (highest score)", "score"]]:
		ranked.sort_custom(func(a, b): return a.get(spec[1]) > b.get(spec[1]))
		if ranked.size() and ranked[0].get(spec[1]) > 0:
			out.append("%s: %s (%d)" % [spec[0], ranked[0].display_name, ranked[0].get(spec[1])])
	return out
