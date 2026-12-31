class_name BotBrain
extends RefCounted
## Lightweight decision layer. `think` runs a few times a second (staggered);
## `act` turns the cached decisions into soldier commands every tick.
##
## Soldiers take a moment to react, fire in aimed bursts, use cover when shot
## at, advance in squads of four and can be told to follow the player.

const SQUAD_SIZE := 4
const FORMATION := [Vector3.ZERO, Vector3(-3.0, 0, 2.5), Vector3(3.0, 0, 2.5), Vector3(0, 0, 5.0)]

var u: Soldier
var game: Game
var skill := 1.0
var target: Node3D = null
var post: CommandPost = null
var path: PackedVector3Array = []
var step := 0
var goal := Vector3.ZERO
var goal_vehicle: Vehicle = null
var repair_target: Vehicle = null
var strafe := 1.0
## Which squad, and place in it.
var squad := 0
var place := 0
## Set while the player has this soldier in tow.
var following := false
## A cover spot being used, or Vector3.INF.
var cover := Vector3.INF
var _cover_time := 0.0
var _cover_wait := 0.0
var _reaction := 0.0
var _tracking := 0.0
var _burst := 0.0
var _rest := 0.0
var _kneel := false
var _objective_time := 0.0
var _last_pos := Vector3.ZERO
var _stuck := 0.0
var _offset := Vector3.ZERO
var _aim_error := Vector3.ZERO
var _likes_vehicles := false
## Where an enemy was last seen or heard, and for how long it is worth checking.
var last_seen := Vector3.INF
var _search := 0.0
var _flee := Vector3.ZERO
var _flee_time := 0.0
var _dodge := 0.0
var _spread := Vector3.ZERO
var _supply := Vector3.INF
var flank := Vector3.INF
var _flank_time := 0.0
var _flank_wait := 0.0
var _suppress := 0.0
var _attacker: Soldier = null
## A spot of cover on the way forward, and how long to catch breath there.
var bound := Vector3.INF
var _bound_time := 0.0
var _hold := 0.0
var _fall_back := 0.0

func _init(soldier: Soldier, g: Game, difficulty: float) -> void:
	u = soldier
	game = g
	skill = difficulty
	_likes_vehicles = randf() < 0.45

func reset() -> void:
	target = null
	post = null
	path = []
	goal_vehicle = null
	repair_target = null
	cover = Vector3.INF
	following = false
	_objective_time = 0.0
	_cover_wait = 0.0
	last_seen = Vector3.INF
	_search = 0.0
	_flee_time = 0.0
	_dodge = 0.0
	_supply = Vector3.INF
	flank = Vector3.INF
	_flank_time = 0.0
	_suppress = 0.0
	_attacker = null
	bound = Vector3.INF
	_bound_time = 0.0
	_hold = 0.0
	_fall_back = 0.0

## A shot heard, or a squadmate's warning: somewhere to look.
func heard(at: Vector3) -> void:
	if target == null and not following:
		last_seen = at
		_search = maxf(_search, randf_range(3.0, 6.0))

## Picking up a new target costs a moment before the trigger is pulled.
func _notice(t: Node3D) -> void:
	if t == target:
		return
	target = t
	if t:
		_reaction = randf_range(0.45, 1.0) / skill * float(game.pace.react)
		_tracking = 0.0
		Sfx.bark("contact", u, u.faction_id, 8000)
		# call it out to the rest of the squad
		for mate in game.squad_members(u.team, squad):
			if mate != u and mate.alive and mate.brain and mate.global_position.distance_to(u.global_position) < 30.0:
				mate.brain.heard(t.global_position)

## Turns the gun toward `want` at a soldier's pace, not in a single instant.
func _turn(want: Vector3, delta: float) -> void:
	want = want.normalized()
	var now := u.aim.normalized()
	if now.dot(want) > 0.999 or want == Vector3.ZERO:
		if want != Vector3.ZERO:
			u.aim = want
		return
	if now.dot(want) < -0.98:
		now = now.rotated(Vector3.UP, 0.3)
	u.aim = now.slerp(want, minf(delta * (5.0 + 4.0 * skill), 1.0)).normalized()

## Eyes face forward. Someone behind goes unseen unless they are close, have
## just shot at this soldier, or were heard there.
func _can_notice(e: Soldier) -> bool:
	var to := e.global_position - u.global_position
	to.y = 0.0
	if to.length() < 12.0 or e == _attacker or u.vehicle:
		return true
	if _search > 0.0 and last_seen != Vector3.INF and e.global_position.distance_to(last_seen) < 12.0:
		return true
	return Vector2(u.aim.x, u.aim.z).normalized().dot(Vector2(to.x, to.z).normalized()) > -0.2

## Smaller is more urgent: whoever is shooting this soldier, a flag runner, a
## hero, or someone nearly down, over whoever merely stands closest.
func _priority(e: Soldier) -> float:
	var weight := 1.0
	if e == _attacker:
		weight *= 0.45
	if e.is_hero:
		weight *= 0.75
	if e.health < e.max_health * 0.35:
		weight *= 0.7
	if game.mode != null and game.mode.carried_by(e) != null:
		weight *= 0.2
	return weight

## Throws a grenade so that it comes down on `at`, unless friends are there.
func _lob(at: Vector3) -> bool:
	var from := u.muzzle()
	var flat := Vector2(at.x - from.x, at.z - from.z).length()
	if u.grenades <= 0 or flat < 9.0 or flat > 30.0:
		return false
	for mate in game.units:
		if mate.alive and mate.team == u.team and mate.global_position.distance_to(at) < 6.0:
			return false
	var time := clampf(flat / 17.0, 0.7, 1.6)
	var miss := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (2.2 / maxf(skill, 0.4))
	u.throw_velocity = (at + miss - from) / time + Vector3(0, 10.0 * time, 0)   # half of gravity
	u.want_grenade = true
	return true

## Under fire and short of the objective, a soldier moves up from one piece of
## cover to the next while the others in the squad hold still and shoot.
func _plan_bound() -> void:
	if bound != Vector3.INF and (_bound_time <= 0.0 or post == null or post.owner_team == u.team):
		bound = Vector3.INF
	if bound != Vector3.INF or cover != Vector3.INF or following or u.is_hero or u.vehicle or goal_vehicle or repair_target:
		return
	if game.mode != null or post == null or post.owner_team == u.team or _flank_time > 0.0 or _bound_time > 0.0:
		return
	if not (_valid_target(target) or u.suppression > 0.2):
		return
	var left := u.global_position.distance_to(post.global_position)
	if left < 18.0:
		return
	for mate in game.squad_members(u.team, squad):
		if mate != u and mate.alive and mate.brain and mate.brain.moving_up():
			return   # their turn; cover them
	var best := Vector3.INF
	var best_score := INF
	for p in game.map.cover_points:
		var reach := u.global_position.distance_to(p)
		if reach > 15.0 or reach < 3.0 or p.distance_to(post.global_position) > left - 4.0:
			continue
		var score := p.distance_to(post.global_position) + reach * 0.4 + randf() * 3.0
		if score < best_score:
			best_score = score
			best = p
	_bound_time = 6.0
	if best != Vector3.INF:
		bound = best
		_hold = randf_range(1.2, 2.8)
		path = []

func moving_up() -> bool:
	return bound != Vector3.INF and u.global_position.distance_to(bound) > 1.4

## Nearly done for and alone, a soldier breaks off toward friends.
func _check_fall_back() -> void:
	if _fall_back > 0.0 or u.is_hero or u.vehicle or following or game.mode != null:
		return
	if u.health > u.max_health * 0.28 or not _valid_target(target):
		return
	for mate in game.units:
		if mate != u and mate.alive and mate.team == u.team and mate.global_position.distance_squared_to(u.global_position) < 100.0:
			return
	_fall_back = 5.0
	bound = Vector3.INF
	path = []

func _refuge() -> Vector3:
	var best := u.global_position
	var near := INF
	for p in game.posts:
		if p.owner_team == u.team:
			var d: float = p.position.distance_squared_to(u.global_position)
			if d < near:
				near = d
				best = p.position
	return best

## Some of a squad work round the side while the rest hold the enemy's eye.
func _plan_flank() -> void:
	if _flank_time > 0.0 and not _valid_target(target) and _search <= 0.0:
		_flank_time = 0.0
	if _flank_time > 0.0 or _flank_wait > 0.0 or place < 2 or following or u.is_hero or not _valid_target(target) or not (target is Soldier):
		return
	if game.mode != null or u.class_data.get("id", "") in ["marksman", "heavy"] or post == null or post.owner_team == u.team:
		return
	var to := target.global_position - u.global_position
	to.y = 0.0
	if to.length() < 22.0 or to.length() > 55.0:
		return
	_flank_wait = randf_range(9.0, 16.0)
	var side := Vector3(-to.z, 0, to.x).normalized() * (1.0 if place == 2 else -1.0)
	var spot := target.global_position - to.normalized() * 6.0 + side * 15.0
	var free := game.map.nav.world2(game.map.nav.nearest_free(game.map.nav.cell(spot)))
	flank = Vector3(free.x, game.map.height_at(free.x, free.y), free.y)
	_flank_time = 6.0
	cover = Vector3.INF
	bound = Vector3.INF
	Sfx.bark("charge", u, u.faction_id, 12000)
	path = []

## One squad in four stays behind for a while to hold what has been taken; the
## rest push straight on.
func _rear_guard() -> bool:
	return squad % 4 == 3

## Holding a taken post: stand apart round it, each watching a different way
## toward where the enemy will come from.
func _guard_spot() -> Vector3:
	var threat := Vector3.ZERO
	var near := INF
	for p in game.posts:
		if p.owner_team != u.team:
			var d: float = p.global_position.distance_squared_to(post.global_position)
			if d < near:
				near = d
				threat = p.global_position - post.global_position
	threat.y = 0.0
	if threat.length() < 1.0:
		threat = Vector3(0, 0, 1.0 if u.team == 0 else -1.0)
	var angle: float = [0.0, -0.9, 0.9, 2.6][place % 4] + (squad % 3) * 0.3
	var way := threat.normalized().rotated(Vector3.UP, angle)
	var spot := post.global_position + way * (CommandPost.RADIUS - 2.5)
	var free := game.map.nav.world2(game.map.nav.nearest_free(game.map.nav.cell(spot)))
	return Vector3(free.x, spot.y, free.y)

var _watch := Vector3.ZERO

## Aim ahead of a moving target by the time the shot takes to arrive.
func _lead(t: Node3D, speed: float) -> Vector3:
	var at := _point_of(t)
	var moving: Vector3 = t.velocity if t is CharacterBody3D else Vector3.ZERO
	return at + moving * (u.muzzle().distance_to(at) / maxf(speed, 1.0)) * clampf(skill * 0.6, 0.0, 1.0)

func on_hurt(attacker: Soldier) -> void:
	u.suppression = minf(u.suppression + 0.3, 1.0)
	_attacker = attacker
	if target == null and attacker.alive and attacker.team != u.team:
		_notice(attacker.vehicle if attacker.vehicle else attacker)
	# jink, and now and then dive, when hit in the open
	if cover == Vector3.INF and u.vehicle == null and _dodge <= 0.0 and randf() < 0.3 * skill:
		_dodge = 0.6
		strafe = -strafe
		if randf() < 0.3:
			u.want_roll = true

## Untyped on purpose: a destroyed vehicle leaves a freed reference behind.
func _valid_target(t) -> bool:
	return is_instance_valid(t) and t.alive and t.team != u.team

func _point_of(t: Node3D) -> Vector3:
	var height := 1.5 if t is Vehicle else (0.8 if t is Soldier and t.crouch else 1.1)
	return t.global_position + Vector3(0, height, 0)

func think(dt: float) -> void:
	if not is_instance_valid(target):
		target = null
	if not is_instance_valid(goal_vehicle):
		goal_vehicle = null
	if not is_instance_valid(repair_target):
		repair_target = null
	_objective_time -= dt
	_cover_time -= dt
	_cover_wait -= dt
	var had := target
	_acquire()
	# keep an eye on where a target that slipped out of sight had got to
	if target:
		last_seen = target.global_position
		_search = 0.0
	elif is_instance_valid(had) and had.alive and had.team != u.team:
		_search = randf_range(3.0, 6.0)
		# keep their heads down where they vanished
		if u.class_data.get("id", "") == "heavy" or randf() < 0.3:
			_suppress = randf_range(0.8, 1.8)
	_look_around()
	_plan_flank()
	_plan_bound()
	_check_fall_back()
	# aim settles the longer a target is held, and suffers under fire
	var settle := lerpf(2.6, 1.0, clampf(_tracking / 2.0, 0.0, 1.0)) * (1.0 + u.suppression * 1.5)
	# a target on the run is far harder to hold in the sights
	if target is CharacterBody3D:
		settle *= 1.0 + minf(Vector2(target.velocity.x, target.velocity.z).length(), 9.0) * 0.08
	_aim_error = Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * (0.045 / skill * settle)
	if randf() < 0.08:
		strafe = -strafe
	if u.vehicle == null:
		_infantry_choices()
		if game.mode != null and game.mode.kind.begins_with("ctf"):
			cover = Vector3.INF   # nobody hides while there is a flag to run
		else:
			_cover_choices()
	var leader := game.squad_leader(u.team, squad)
	var led: bool = leader != null and leader != u and leader.brain.post != null and leader.vehicle == null and u.vehicle == null
	if led:
		post = leader.brain.post
	elif post == null or _objective_time <= 0.0 or (not _rear_guard() and post.owner_team == u.team and not post.contested and post.present[1 - u.team] == 0 and u.global_position.distance_to(post.global_position) < 8.0):
		_choose_post()
	var dest := post.global_position + _offset
	_watch = Vector3.ZERO
	if _rear_guard() and post.owner_team == u.team and not post.contested and not following and not u.is_hero and game.mode == null \
			and u.global_position.distance_to(post.global_position) < CommandPost.RADIUS + 6.0:
		dest = _guard_spot()
		_watch = dest - post.global_position
	if following and game.player and game.player.alive:
		dest = game.player.global_position + Basis(Vector3.UP, game.player.rotation.y) * (FORMATION[place % 4] + Vector3(0, 0, 2.5))
	elif led and u.global_position.distance_to(leader.global_position) > 9.0:
		# close up on the squad before going on
		dest = leader.global_position + Basis(Vector3.UP, leader.rotation.y) * FORMATION[place]
	if game.mode:
		var aim_at: Variant = game.mode.objective_for(u)
		if aim_at != null:
			dest = aim_at
		if game.mode.kind.begins_with("ctf"):
			goal_vehicle = null   # flags go on foot; bots leave the vehicles
	if goal_vehicle:
		dest = goal_vehicle.global_position
	elif repair_target:
		dest = repair_target.global_position
	elif cover != Vector3.INF:
		dest = cover
	elif _fall_back > 0.0:
		dest = _refuge()
	elif _supply != Vector3.INF:
		dest = _supply
	elif _flank_time > 0.0:
		dest = flank
	elif bound != Vector3.INF:
		dest = bound
	elif _search > 0.0 and last_seen != Vector3.INF and not following and (game.mode == null or not game.mode.kind.begins_with("ctf")) \
			and u.global_position.distance_to(last_seen) < 40.0:
		dest = last_seen
		# flush them out
		if randf() < 0.05 * skill:
			_lob(last_seen)
	if path.is_empty() or step >= path.size() or goal.distance_to(dest) > (2.0 if cover != Vector3.INF else 5.0):
		goal = dest
		var grid: NavGrid = game.map.vehicle_nav if u.vehicle and u.vehicle.kind != "saucer" else game.map.nav
		path = grid.path(u.global_position, dest)
		step = 0
	# stuck recovery
	var moved := u.global_position.distance_to(_last_pos)
	_last_pos = u.global_position
	var wants := u.move.length() > 0.5
	_stuck = _stuck + dt if wants and moved < 0.25 else 0.0
	if _stuck > 1.2:
		u.want_jump = true
		strafe = -strafe
		path = []
		cover = Vector3.INF
		_offset = Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		if _stuck > 3.0:
			_stuck = 0.0
			_objective_time = 0.0
			if u.vehicle and u.vehicle.kind in ["tank", "walker", "hover"]:
				u.vehicle.exit(u)

## Grenades to run from, comrades to give room, supplies to fetch.
func _look_around() -> void:
	_spread = Vector3.ZERO
	_supply = Vector3.INF
	if u.vehicle:
		return
	for p in game.projectiles.live:
		if p.grenade and p.pos.distance_squared_to(u.global_position) < 42.0 and skill > 0.55:
			var away: Vector3 = u.global_position - p.pos
			away.y = 0.0
			_flee = away.normalized() if away.length() > 0.1 else Vector3.RIGHT
			_flee_time = 0.9
			break
	for mate in game.squad_members(u.team, squad):
		if mate != u and mate.alive:
			var gap: Vector3 = u.global_position - mate.global_position
			gap.y = 0.0
			if gap.length() < 1.8 and gap.length() > 0.05:
				_spread += gap.normalized() * (1.8 - gap.length())
	if u.health < u.max_health * 0.55 and not following:
		for pack in game.pickups():
			if pack.global_position.distance_squared_to(u.global_position) < 500.0:
				_supply = pack.global_position
				break

## Break for cover when fire comes close; leave it after a while.
func _cover_choices() -> void:
	if cover != Vector3.INF:
		if _cover_time <= 0.0 or not _valid_target(target) and u.suppression < 0.1:
			cover = Vector3.INF
			_cover_wait = randf_range(3.0, 7.0)
		return
	if u.is_hero or repair_target or goal_vehicle or _cover_wait > 0.0 or not _valid_target(target):
		return
	var dry: bool = u.weapon().reload > 0.0
	if not dry and u.suppression < 0.3 and u.health > u.max_health * 0.7:
		return
	cover = game.map.find_cover(u.global_position, _point_of(target) + Vector3(0, 0.5, 0))
	# an attacker close to its objective shelters inside the circle or presses on
	if cover != Vector3.INF and post and post.owner_team != u.team and u.global_position.distance_to(post.global_position) < 24.0 \
			and cover.distance_to(post.global_position) > CommandPost.RADIUS - 0.5:
		cover = Vector3.INF
	if cover == Vector3.INF:
		_cover_wait = 2.0
	else:
		_cover_time = randf_range(4.0, 9.0)
		path = []

func _acquire() -> void:
	if _valid_target(target) and _visible(target) and u.global_position.distance_to(target.global_position) < 90.0:
		return
	var reach := 100.0 if u.vehicle or u.class_data.get("id", "") == "marksman" else 60.0
	var candidates: Array = []
	for e in game.units:
		if e.alive and e.team != u.team and e.vehicle == null:
			var d: float = u.global_position.distance_squared_to(e.global_position)
			if d < reach * reach and _can_notice(e):
				candidates.append([d * _priority(e), e])
	var anti_armor: bool = u.vehicle != null or "launcher" in u.class_data.weapons
	for v in game.vehicles:
		if v.alive and v.team != u.team and (not v.is_empty() or v.kind == "relay"):
			var d: float = u.global_position.distance_squared_to(v.global_position)
			if d < reach * reach:
				candidates.append([d * (0.4 if anti_armor else 2.0), v])
	candidates.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(candidates.size(), 3):
		if _visible(candidates[i][1]):
			_notice(candidates[i][1])
			return
	target = null

func _visible(t: Node3D) -> bool:
	var from := u.eye()
	if u.vehicle:
		from = u.vehicle.aim_origin() + Vector3(0, 1.0, 0)
	elif cover != Vector3.INF:
		# peeking: judge sight from standing height
		from = u.global_position + Vector3(0, 1.6, 0)
	var q := PhysicsRayQueryParameters3D.create(from, _point_of(t), 1)
	return u.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _choose_post() -> void:
	_objective_time = randf_range(20.0, 40.0)
	_offset = Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
	var best := INF
	for p in game.posts:
		if p.locked and p.owner_team != u.team:
			continue
		var cost: float = u.global_position.distance_to(p.global_position) * randf_range(0.7, 1.5)
		if p.owner_team == u.team:
			if p.present[1 - u.team] > 0 or p.meter < 1.0:
				cost *= 0.5
			else:
				cost = cost * 4.0 + 150.0
		elif p.owner_team == -1:
			cost *= 0.8
		if p.index == game.focus[u.team]:
			cost = cost * 0.25 - 20.0
		if cost < best:
			best = cost
			post = p
	path = []

func _infantry_choices() -> void:
	if goal_vehicle and (not is_instance_valid(goal_vehicle) or not goal_vehicle.alive or goal_vehicle.team != u.team or goal_vehicle.occupants.find(null) < 0):
		goal_vehicle = null
	if following:
		goal_vehicle = null
	elif goal_vehicle == null and _likes_vehicles and not u.is_hero:
		for v in game.vehicles:
			if v.alive and v.team == u.team and v.kind != "relay" and v.driver() == null and u.global_position.distance_squared_to(v.global_position) < 400.0:
				if v.kind != "turret" or target != null:
					goal_vehicle = v
					break
	repair_target = null
	var has_tool := -1
	for i in u.weapons.size():
		if u.weapons[i].def.type == "repair":
			has_tool = i
	if has_tool >= 0:
		for v in game.vehicles:
			if v.alive and v.team == u.team and v.health < float(v.def.health) * 0.8 and u.global_position.distance_squared_to(v.global_position) < 300.0:
				repair_target = v
				break
		u.set_weapon(has_tool if repair_target else 0)
	if u.class_data.get("ability", "") != "":
		var want := false
		match u.class_data.ability:
			"supply":
				# for a hurt or empty comrade as much as for oneself
				want = u.health < u.max_health * 0.6 or randf() < 0.01
				for m in game.squad_members(u.team, squad):
					if m != u and m.alive and m.health < m.max_health * 0.55 and m.global_position.distance_to(u.global_position) < 8.0:
						want = true
			"rally": want = target != null and game.squad_members(u.team, squad).filter(func(m): return m.alive and m.brain and m.brain.target != null).size() >= 2
			"barrier", "ward", "relational": want = target != null and u.health < u.max_health * 0.8
			"sevenfold": want = target != null and u.global_position.distance_to(target.global_position) < 24.0
			_: want = target != null and u.global_position.distance_to(target.global_position) < 14.0
		if want:
			u.want_ability = true
	if _valid_target(target) and _reaction <= 0.0 and randf() < 0.02 * skill:
		_lob(target.global_position)
	if not u.is_hero and has_tool < 0 and u.weapons.size() > 1 and u.weapons[1].id == "launcher":
		var use_launcher: bool = target is Vehicle and (u.weapons[1].mag + u.weapons[1].reserve) > 0
		u.set_weapon(1 if use_launcher else 0)

## Trigger discipline: a short burst, then a pause to settle the weapon.
func _trigger(delta: float) -> bool:
	if _reaction > 0.0:
		return false
	if _rest > 0.0:
		_rest -= delta
		if _rest <= 0.0:
			_burst = randf_range(0.3, 0.75) * minf(skill, 1.4)
		return false
	_burst -= delta
	if _burst <= 0.0:
		_rest = randf_range(0.7, 1.6) / skill * float(game.pace.rest)
		_kneel = randf() < 0.55
	return _burst > 0.0

func act(delta: float) -> void:
	u.fire = false
	u.sprint = false
	u.crouch = false
	_reaction -= delta
	_search -= delta
	_flank_time -= delta
	_bound_time -= delta
	_fall_back -= delta
	_flank_wait -= delta
	_suppress -= delta
	_dodge -= delta
	_flee_time -= delta
	if target:
		_tracking += delta
	var move := Vector3.ZERO
	if step < path.size():
		var to := path[step] - u.global_position
		to.y = 0.0
		if to.length() < (4.0 if u.vehicle else 1.0):
			step += 1
		else:
			move = to.normalized()
	if u.vehicle:
		_act_vehicle(delta, move)
		return
	if goal_vehicle and is_instance_valid(goal_vehicle) and u.global_position.distance_to(goal_vehicle.global_position) < 5.0:
		if goal_vehicle.enter(u):
			path = []
		goal_vehicle = null
	if repair_target and is_instance_valid(repair_target) and u.global_position.distance_to(repair_target.global_position) < 6.0:
		u.aim = (repair_target.global_position + Vector3.UP - u.eye()).normalized()
		u.fire = true
		u.move = Vector3.ZERO
		return
	var holding := post != null and not following and u.global_position.distance_to(post.global_position) < CommandPost.RADIUS - 2.0
	var in_cover := cover != Vector3.INF and u.global_position.distance_to(cover) < 1.1
	if following and game.player and u.global_position.distance_to(game.player.global_position) < 6.0 and cover == Vector3.INF:
		move = Vector3.ZERO
	if _valid_target(target):
		var wdef: Dictionary = u.weapon().def
		var to := _lead(target, float(wdef.get("speed", 100.0))) - u.muzzle()
		var dist := to.length()
		var want := (to.normalized() + _aim_error).normalized()
		_turn(want, delta)
		var on_target := u.aim.angle_to(want) < 0.22 or dist < 4.0
		if wdef.type == "melee":
			if dist < 16.0:
				move = Vector3(to.x, 0, to.z).normalized()
				u.fire = dist < float(wdef.range) + 0.3 and _reaction <= 0.0
				u.want_jump = dist > 7.0 and randf() < 0.01
				u.set_weapon(0)
			else:
				u.set_weapon(1)
		elif dist <= float(wdef.get("range", 60)):
			var shooting := _trigger(delta)
			u.fire = shooting and on_target
			if shooting and target is Soldier:
				target.suppression = minf(target.suppression + delta * 0.5, 1.0)
			var flag_run: bool = game.mode != null and game.mode.kind.begins_with("ctf")
			if flag_run and (game.mode.carried_by(u) != null or dist > 14.0):
				# the flag matters more than the firefight: shoot on the move
				u.sprint = game.mode.carried_by(u) != null
			elif cover != Vector3.INF:
				if in_cover:
					# down between bursts, up to shoot
					move = Vector3.ZERO
					u.crouch = not shooting and _rest > 0.25
				else:
					u.sprint = u.global_position.distance_to(cover) > 4.0
					u.fire = false
			else:
				# Fire and movement: stop to shoot; between bursts an attacker
				# presses on toward the objective while a defender stays put.
				var attacking := post != null and not following and post.owner_team != u.team and not holding
				if shooting:
					move = Vector3.ZERO
					u.crouch = _kneel
				elif attacking and dist > 10.0:
					pass
				elif holding or dist < 35.0:
					move = Vector3(-to.z, 0, to.x).normalized() * strafe * 0.35 if dist < 20.0 else Vector3.ZERO
					u.crouch = _kneel
				else:
					move *= 0.7
		if u.is_hero and u.weapon_index == 1 and dist < 14.0:
			u.set_weapon(0)
		if _flank_time > 0.0 and dist > 13.0 and step < path.size() and cover == Vector3.INF:
			# on the way round: keep going, firing from the move
			var onward := path[step] - u.global_position
			move = Vector3(onward.x, 0, onward.z).normalized()
			u.crouch = false
		elif u.class_data.get("id", "") == "marksman" and cover == Vector3.INF and wdef.type != "melee":
			# a marksman holds the range and will not be closed with
			if dist < 16.0:
				move = -Vector3(to.x, 0, to.z).normalized()
			elif dist > 25.0:
				move = Vector3.ZERO
				u.crouch = true
		# caught reloading in the open: get low and keep moving
		if u.weapon().reload > 0.0 and cover == Vector3.INF:
			u.crouch = true
			move = Vector3(-to.z, 0, to.x).normalized() * strafe * 0.6
		elif _dodge > 0.0:
			move = Vector3(-to.z, 0, to.x).normalized() * strafe
			u.crouch = false
	else:
		if _search > 0.0 and last_seen != Vector3.INF:
			# come on watchfully, gun toward the last sign of them
			var look := last_seen + Vector3(0, 1.1, 0) - u.eye()
			if look.length() > 0.5:
				_turn(look.normalized(), delta)
			if u.global_position.distance_to(last_seen) < 3.0:
				_search = 0.0
		if _suppress > 0.0 and last_seen != Vector3.INF and u.weapon().def.type != "melee" and u.weapon().def.type != "repair" \
				and u.aim.angle_to(last_seen + Vector3(0, 0.9, 0) - u.muzzle()) < 0.2:
			u.fire = true
		if _watch != Vector3.ZERO and move.length() <= 0.1 and _search <= 0.0:
			# on guard: sweep the gun slowly across the approach
			var sweep := sin(game.elapsed * 0.6 + place * 1.7 + squad) * 0.7
			_turn(Vector3(_watch.x, 0, _watch.z).normalized().rotated(Vector3.UP, sweep), delta * 0.3)
		if move.length() > 0.1:
			if _search <= 0.0:
				_turn(move, delta)
			var far := post != null and u.global_position.distance_to(post.global_position) > 45.0
			if following:
				u.sprint = game.player != null and u.global_position.distance_to(game.player.global_position) > 10.0
			else:
				u.sprint = far and u.suppression < 0.1
				# walk the last stretch, watching
				if not far:
					move *= 0.7
		elif following and game.player:
			u.aim = Vector3(game.player.aim.x, 0, game.player.aim.z).normalized()
		u.crouch = in_cover or (holding and _kneel)
		if u.is_hero:
			u.set_weapon(0)
		elif (u.weapon().def.type == "ammo" and u.weapon().mag < int(u.weapon().def.mag) / 2) or (u.weapon().def.type == "heat" and u.weapon().heat > 0.6):
			u.want_reload = true
	# a squad leader waits for stragglers
	if place == 0 and not following and cover == Vector3.INF and not _valid_target(target) and game.squad_straggles(u.team, squad) \
			and (post == null or u.global_position.distance_to(post.global_position) > 40.0):
		move *= 0.45
		u.sprint = false
	if moving_up() and move.length() < 0.1 and step < path.size():
		# keep going to the cover, whatever the trigger finger is doing
		var onward := path[step] - u.global_position
		move = Vector3(onward.x, 0, onward.z).normalized()
		u.crouch = false
	elif bound != Vector3.INF and not moving_up():
		# down behind it, catching breath
		_hold -= delta
		move = Vector3.ZERO
		u.crouch = true
		if _hold <= 0.0:
			bound = Vector3.INF
	# pinned by fire in the open: flat against the ground and barely moving
	if u.suppression > 0.75 and cover == Vector3.INF and _flee_time <= 0.0 and _fall_back <= 0.0:
		u.crouch = true
		u.sprint = false
		move *= 0.35
	if _flee_time > 0.0:
		move = _flee
		u.sprint = true
		u.crouch = false
	elif cover == Vector3.INF:
		move = (move + _spread * 0.5).limit_length(1.0)
	u.move = move

func _act_vehicle(delta: float, move: Vector3) -> void:
	var v := u.vehicle
	cover = Vector3.INF
	if post == null:
		_choose_post()
	u.want_jump = false
	u.crouch = false
	if u.seat > 0 and v.driver() == null:
		v.switch_seat(u)
	if v.kind == "saucer" and u.seat == 0:
		var alt := v.global_position.y - game.map.height_at(v.global_position.x, v.global_position.z)
		u.want_jump = alt < 13.0
		u.crouch = alt > 18.0
		var to := post.global_position - v.global_position
		to.y = 0.0
		if to.length() < 28.0:
			move = Vector3(-to.z, 0, to.x).normalized() * 0.7
		else:
			move = to.normalized()
	if _valid_target(target):
		var origin := v.aim_origin()
		var to := _point_of(target) - origin
		u.aim = (to.normalized() + _aim_error).normalized()
		u.fire = to.length() < 90.0 and _trigger(delta)
		if u.seat == 0 and v.kind == "tank" and to.length() < 45.0:
			move = Vector3.ZERO
	else:
		u.fire = false
		if move.length() > 0.1:
			u.aim = move
	if u.seat == 0:
		u.move = move
		if v.kind == "turret" and target == null and randf() < 0.004:
			v.exit(u)
		elif v.kind != "saucer" and v.kind != "turret" and post and post.owner_team != u.team and v.global_position.distance_to(post.global_position) < 6.0:
			v.exit(u)
