class_name BotBrain
extends RefCounted
## Lightweight decision layer. `think` runs a few times a second (staggered);
## `act` turns the cached decisions into soldier commands every tick.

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
var _objective_time := 0.0
var _last_pos := Vector3.ZERO
var _stuck := 0.0
var _offset := Vector3.ZERO
var _aim_error := Vector3.ZERO
var _likes_vehicles := false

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
	_objective_time = 0.0

func on_hurt(attacker: Soldier) -> void:
	if target == null and attacker.alive and attacker.team != u.team:
		target = attacker.vehicle if attacker.vehicle else attacker

## Untyped on purpose: a destroyed vehicle leaves a freed reference behind.
func _valid_target(t) -> bool:
	return is_instance_valid(t) and t.alive and t.team != u.team

func _point_of(t: Node3D) -> Vector3:
	return t.global_position + Vector3(0, 1.5 if t is Vehicle else 1.1, 0)

func think(dt: float) -> void:
	if not is_instance_valid(target):
		target = null
	if not is_instance_valid(goal_vehicle):
		goal_vehicle = null
	if not is_instance_valid(repair_target):
		repair_target = null
	_objective_time -= dt
	_acquire()
	_aim_error = Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * (0.06 / skill)
	if randf() < 0.15:
		strafe = -strafe
	if u.vehicle == null:
		_infantry_choices()
	if post == null or _objective_time <= 0.0 or (post.owner_team == u.team and not post.contested and post.present[1 - u.team] == 0 and u.global_position.distance_to(post.global_position) < 8.0):
		_choose_post()
	var dest := post.global_position + _offset
	if goal_vehicle:
		dest = goal_vehicle.global_position
	elif repair_target:
		dest = repair_target.global_position
	if path.is_empty() or step >= path.size() or goal.distance_to(dest) > 6.0:
		goal = dest
		var grid: NavGrid = game.map.vehicle_nav if u.vehicle and u.vehicle.kind != "saucer" else game.map.nav
		path = grid.path(u.global_position, dest)
		step = 0
	# stuck recovery
	var moved := u.global_position.distance_to(_last_pos)
	_last_pos = u.global_position
	var wants := u.move.length() > 0.5
	_stuck = _stuck + dt if wants and moved < 0.4 else 0.0
	if _stuck > 1.2:
		u.want_jump = true
		strafe = -strafe
		path = []
		_offset = Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		if _stuck > 3.0:
			_stuck = 0.0
			_objective_time = 0.0
			if u.vehicle and u.vehicle.kind in ["tank", "walker", "hover"]:
				u.vehicle.exit(u)

func _acquire() -> void:
	if _valid_target(target) and _visible(target) and u.global_position.distance_to(target.global_position) < 90.0:
		return
	target = null
	var reach := 100.0 if u.vehicle or u.class_data.get("id", "") == "marksman" else 65.0
	var candidates: Array = []
	for e in game.units:
		if e.alive and e.team != u.team and e.vehicle == null:
			var d: float = u.global_position.distance_squared_to(e.global_position)
			if d < reach * reach:
				candidates.append([d, e])
	var anti_armor: bool = u.vehicle != null or "launcher" in u.class_data.weapons
	for v in game.vehicles:
		if v.alive and v.team != u.team and (not v.is_empty() or v.kind == "relay"):
			var d: float = u.global_position.distance_squared_to(v.global_position)
			if d < reach * reach:
				candidates.append([d * (0.4 if anti_armor else 2.0), v])
	candidates.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(candidates.size(), 3):
		if _visible(candidates[i][1]):
			target = candidates[i][1]
			return

func _visible(t: Node3D) -> bool:
	var from := u.eye()
	if u.vehicle:
		from = u.vehicle.aim_origin() + Vector3(0, 1.0, 0)
	var q := PhysicsRayQueryParameters3D.create(from, _point_of(t), 1)
	return u.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _choose_post() -> void:
	_objective_time = randf_range(12.0, 24.0)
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
	if goal_vehicle == null and _likes_vehicles and not u.is_hero:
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
			"supply": want = u.health < u.max_health * 0.6 or randf() < 0.01
			"barrier", "ward", "relational": want = target != null and u.health < u.max_health * 0.8
			"sevenfold": want = target != null and u.global_position.distance_to(target.global_position) < 24.0
			_: want = target != null and u.global_position.distance_to(target.global_position) < 14.0
		if want:
			u.want_ability = true
	if target and u.grenades > 0 and randf() < 0.03:
		var d := u.global_position.distance_to(target.global_position)
		if d > 8.0 and d < 24.0:
			u.want_grenade = true
	if not u.is_hero and has_tool < 0 and u.weapons.size() > 1 and u.weapons[1].id == "launcher":
		var use_launcher: bool = target is Vehicle and (u.weapons[1].mag + u.weapons[1].reserve) > 0
		u.set_weapon(1 if use_launcher else 0)

func act(_delta: float) -> void:
	u.fire = false
	u.sprint = false
	u.crouch = false
	var move := Vector3.ZERO
	if step < path.size():
		var to := path[step] - u.global_position
		to.y = 0.0
		if to.length() < (4.0 if u.vehicle else 1.2):
			step += 1
		else:
			move = to.normalized()
	if u.vehicle:
		_act_vehicle(move)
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
	if _valid_target(target):
		var to := _point_of(target) - u.muzzle()
		var dist := to.length()
		var wdef: Dictionary = u.weapon().def
		u.aim = (to.normalized() + _aim_error).normalized()
		if wdef.type == "melee":
			if dist < 16.0:
				move = Vector3(to.x, 0, to.z).normalized()
				u.fire = dist < float(wdef.range) + 0.3
				u.want_jump = dist > 7.0 and randf() < 0.01
				u.set_weapon(0)
			else:
				u.set_weapon(1)
		elif dist <= float(wdef.get("range", 60)):
			# Fire in bursts; keep capturing while inside a command post.
			u.fire = fmod(Time.get_ticks_msec() * 0.001 + u.get_instance_id() % 7, 1.6) < 0.8 * minf(skill, 1.4)
			var holding := post != null and u.global_position.distance_to(post.global_position) < CommandPost.RADIUS - 2.0
			var side := Vector3(-to.z, 0, to.x).normalized() * strafe * 0.55
			if holding or dist < 30.0:
				move = side
				u.crouch = wdef.type == "ammo" and dist > 35.0
		if u.is_hero and u.weapon_index == 1 and dist < 14.0:
			u.set_weapon(0)
	else:
		if move.length() > 0.1:
			u.aim = move
			u.sprint = post != null and u.global_position.distance_to(post.global_position) > 25.0
		if u.is_hero:
			u.set_weapon(0)
		elif u.weapon().def.type == "ammo" and u.weapon().mag < int(u.weapon().def.mag) / 2:
			u.want_reload = true
	u.move = move

func _act_vehicle(move: Vector3) -> void:
	var v := u.vehicle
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
		u.fire = to.length() < 90.0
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
