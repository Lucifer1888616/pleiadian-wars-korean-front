class_name Soldier
extends CharacterBody3D
## One infantry combatant. Players and AI drive it through the same `cmd` fields,
## which is the seam a networked server would feed.

const GRAVITY := 20.0
const VENT := 1.4          # seconds to vent an energy weapon
const DRAW := 0.35         # seconds before a freshly drawn weapon can be used
const STEP := 0.45         # ledges up to this height are walked up

var game: Game
var team := 0
var faction_id := "kpa"
var class_data: Dictionary = {}
var is_hero := false
var is_player := false
var display_name := ""
var alive := true
var health := 100.0
var max_health := 100.0
var stamina := 1.0
var weapons: Array = []
var weapon_index := 0
var grenades := 0
var kills := 0
var deaths := 0
var captures := 0
var score := 0
var vehicle: Vehicle = null
var seat := -1
var brain: RefCounted = null

# command inputs
var move := Vector3.ZERO
var aim := Vector3.FORWARD
var fire := false
var want_jump := false
var sprint := false
var crouch := false
var want_roll := false
var want_reload := false
var _last_footfall := 0
var want_grenade := false
var want_ability := false
## Looking along the sights: steadier shots, slower feet.
var aiming_down := false
## A bot's aimed lob; zero means "straight from the hand", as the player throws.
var throw_velocity := Vector3.ZERO

var _roll_time := 0.0
var _ability_cd := 0.0
var _grenade_cd := 0.0
var rally_time := 0.0
var shield := 0.0
var hero_time := 0.0
var thin_time := 0.0
## Extra velocity from a blast, applied to the body if this blow kills.
var knock := Vector3.ZERO
## Seconds for which the weapon stays raised after the last shot.
var alert := 0.0
## Rises when fire comes close; spoils aim and sends soldiers to cover.
var suppression := 0.0
## Which of the four faces and builds this soldier has.
var variant := 0
var _field_time := 0.0
var _field_pos := Vector3.ZERO
var _field_tick := 0.0
var _body: Node3D
var model: SoldierModel
var _colors: Dictionary
var _anim_skip := 0
var _anim_time := 0.0
var _shape: CollisionShape3D
var _corpse_time := 0.0
var _coyote := 0.0
var _jump_wanted := 0.0
var _low := false
var _yaw_was := 0.0
var _thumped := false
var _clattered := false
var _air_time := 0.0
var _reload_stage := 0
## Set by the shot that struck the head, to choose the fall.
var head_hit := false

func _init() -> void:
	collision_layer = 2
	collision_mask = 1 | 4 | 8   # 8 is the water's edge
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.4
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.9
	_shape.shape = cap
	_shape.position.y = 0.95
	add_child(_shape)

## Dress and arm the soldier. `data` is a class or hero dictionary.
func equip(data: Dictionary, hero := false) -> void:
	class_data = data
	is_hero = hero
	var f: Dictionary = DB.factions[faction_id]
	max_health = float(data.health) * float(game.pace.health)
	health = max_health
	weapons = []
	for id in data.weapons:
		var w: Dictionary = DB.weapons[id]
		weapons.append({"id": id, "def": w, "mag": int(w.get("mag", 0)), "reserve": int(w.get("reserve", 0)),
			"heat": 0.0, "overheated": false, "cd": 0.0, "reload": 0.0, "reload_len": float(w.get("reload", VENT)),
			# `kick` is 1 just after a shot and drives the animation; `bloom` widens sustained fire
			"kick": 0.0, "bloom": 0.0})
	weapon_index = 0
	grenades = int(data.grenades)
	# upgrades won in a conquest run
	if is_player:
		if game.has_perk("armor"):
			max_health *= 1.25
			health = max_health
		if game.has_perk("pouches"):
			for w in weapons:
				w.reserve = int(w.reserve * 1.5)
		if game.has_perk("grenadier"):
			grenades += 2
	hero_time = float(data.get("duration", 0.0))
	_ability_cd = 0.0
	shield = 0.0
	thin_time = 0.0
	_field_time = 0.0
	if _body:
		_body.free()
	_body = Node3D.new()
	add_child(_body)
	_colors = data.get("colors", f.colors)
	model = SoldierModel.new()
	_body.add_child(model)
	model.setup(data.name if hero else faction_id, _colors, data.get("helmet", f.helmet), "hero" if hero else data.id,
		data.get("look", "") if hero else str(f.get("look", "")), int(data.get("variant", 0)) if hero else variant)
	if is_hero:
		_body.scale = Vector3.ONE * 1.12
	_refresh_gun()

func _refresh_gun() -> void:
	if model and not weapons.is_empty():
		model.gun.mesh = held_mesh()

func held_mesh() -> Mesh:
	return WeaponModels.mesh(weapon().id, Color(_colors.glow), Color(_colors.accent))

func weapon() -> Dictionary:
	return weapons[weapon_index]

func set_weapon(i: int) -> void:
	if i != weapon_index and i >= 0 and i < weapons.size():
		weapon().reload = 0.0
		weapon_index = i
		weapon().cd = maxf(weapon().cd, DRAW)
		Sfx.play_small("draw", global_position + Vector3(0, 1.2, 0), 1.0 if is_player else 0.6)
		_refresh_gun()

func eye() -> Vector3:
	return global_position + Vector3(0, 1.15 if crouch else 1.6, 0)

func muzzle() -> Vector3:
	var right := aim.cross(Vector3.UP).normalized()
	return eye() + right * 0.22 + aim * 0.7 - Vector3(0, 0.22, 0)

func set_model_visible(v: bool) -> void:
	if _body:
		_body.visible = v

func spawn_at(pos: Vector3) -> void:
	alive = true
	visible = true
	vehicle = null
	seat = -1
	velocity = Vector3.ZERO
	global_position = pos
	_shape.disabled = false
	_body.rotation = Vector3.ZERO
	_body.position = Vector3.ZERO
	_corpse_time = 0.0
	_thumped = false
	head_hit = false
	knock = Vector3.ZERO
	suppression = 0.0
	aiming_down = false
	_low = false
	_set_low(false)
	model.stop_ragdoll()
	set_model_visible(true)

func _physics_process(delta: float) -> void:
	if not alive:
		_tick_corpse(delta)
		return
	_tick_timers(delta)
	if is_hero:
		hero_time -= delta
		if hero_time <= 0.0:
			game.say_to(self, "The hero's manifestation has ended.")
			take_damage(1e9, null)
			return
	if vehicle:
		return
	if brain == null and not is_player:
		return
	_set_low(crouch and _roll_time <= 0.0)
	var speed: float = float(class_data.speed) * float(game.pace.speed) * (1.12 if is_player and game.has_perk("sprinter") else 1.0)
	var moving := move.length() > 0.1
	if aiming_down:
		speed *= 0.6
	if crouch:
		speed *= 0.45
	elif sprint and not aiming_down and moving and stamina > 0.05:
		speed *= float(game.pace.sprint)
		stamina = maxf(stamina - delta * 0.22, 0.0)
	if not sprint:
		stamina = minf(stamina + delta * 0.18, 1.0)
	if want_roll and _roll_time <= 0.0 and is_on_floor() and stamina > 0.25 and moving:
		_roll_time = 0.45
		stamina -= 0.25
		model.play(Sprites.Act.ROLL)
		Sfx.play_small("roll", global_position)
	want_roll = false
	if _roll_time > 0.0:
		_roll_time -= delta
		speed *= 1.9
	var target := move.limit_length(1.0) * speed
	var accel := 60.0 if is_on_floor() else 14.0
	velocity.x = move_toward(velocity.x, target.x, accel * delta)
	velocity.z = move_toward(velocity.z, target.z, accel * delta)
	# a jump pressed just before landing, or just after a ledge, still counts
	_coyote = 0.12 if is_on_floor() else maxf(_coyote - delta, 0.0)
	_jump_wanted = 0.14 if want_jump else maxf(_jump_wanted - delta, 0.0)
	want_jump = false
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	if _jump_wanted > 0.0 and _coyote > 0.0 and velocity.y <= 0.1:
		velocity.y = 9.5 if is_hero else 7.0
		_jump_wanted = 0.0
		_coyote = 0.0
		Sfx.play_small("jump", global_position, 1.0 if is_player else 0.6)
	if moving and is_on_floor() and velocity.y <= 0.0:
		_step_up(delta)
	move_and_slide()
	if is_on_floor():
		if _air_time > 0.28:
			Sfx.play_small("land", global_position, clampf(_air_time * 1.4, 0.5, 1.3))
		_air_time = 0.0
	else:
		_air_time += delta
	if global_position.y < -10.0:
		take_damage(1e9, null)
		return
	rotation.y = atan2(-aim.x, -aim.z)
	_handle_weapon(delta)
	# a sprite has its own tumbling frames; the 3D figure is turned over
	var turning: bool = _roll_time > 0.0 and model._flat == null
	_body.rotation.x = -(0.45 - _roll_time) / 0.45 * TAU if turning else 0.0
	_body.position.y = 0.3 if turning else 0.0

## A crouched soldier really is smaller, so that low cover protects.
func _set_low(low: bool) -> void:
	if low == _low and (_shape.shape as CapsuleShape3D).height == (1.3 if low else 1.9):
		return
	_low = low
	(_shape.shape as CapsuleShape3D).height = 1.3 if low else 1.9
	_shape.position.y = 0.65 if low else 0.95

## Walks up onto kerbs, sandbag courses and low rubble instead of stopping dead.
func _step_up(delta: float) -> void:
	var ahead := Vector3(velocity.x, 0, velocity.z) * delta
	if ahead.length_squared() < 1e-6 or not test_move(global_transform, ahead):
		return
	var raised := global_transform.translated(Vector3(0, STEP, 0))
	if test_move(global_transform, Vector3(0, STEP, 0)) or test_move(raised, ahead.normalized() * 0.3):
		return
	global_position.y += STEP

func _tick_timers(delta: float) -> void:
	if is_player and game.has_perk("medic"):
		health = minf(health + delta * 3.0, max_health)
	_ability_cd = maxf(_ability_cd - delta, 0.0)
	alert = maxf(alert - delta, 0.0)
	suppression = maxf(suppression - delta * 0.3, 0.0)
	_grenade_cd = maxf(_grenade_cd - delta, 0.0)
	rally_time = maxf(rally_time - delta, 0.0)
	thin_time = maxf(thin_time - delta, 0.0)
	if _field_time > 0.0:
		_tick_field(delta)
	shield = maxf(shield - delta * 6.0, 0.0)
	for w in weapons:
		w.cd = maxf(w.cd - delta, 0.0)
		w.kick = maxf(w.kick - delta * 7.0, 0.0)
		w.bloom = maxf(w.bloom - delta * 2.2, 0.0)
		if w.def.type == "heat":
			w.heat = maxf(w.heat - delta * float(w.def.cool) * (1.0 if w.cd <= 0.0 else 0.25), 0.0)
			if w.overheated and w.heat <= 0.25:
				w.overheated = false
		if w.reload > 0.0:
			w.reload -= delta
			_reload_sounds(w)
			if w.reload <= 0.0:
				if w.def.type == "heat":
					w.heat = 0.0
					w.overheated = false
				else:
					var n: int = mini(int(w.def.mag) - w.mag, w.reserve)
					w.mag += n
					w.reserve -= n

## The charge out, the new one home, the action worked: each heard as it happens.
func _reload_sounds(w: Dictionary) -> void:
	if w.def.type == "heat" or w != weapon():
		return
	var done: float = 1.0 - w.reload / w.reload_len
	var steps := [[0.12, "mag_out"], [0.5, "mag_in"], [0.8, "bolt"]]
	while _reload_stage < steps.size() and done >= float(steps[_reload_stage][0]):
		Sfx.play_small(steps[_reload_stage][1], global_position + Vector3(0, 1.2, 0))
		_reload_stage += 1

func start_reload() -> void:
	var w := weapon()
	var wanted: bool = (w.def.type == "ammo" and w.mag < int(w.def.mag) and w.reserve > 0) or (w.def.type == "heat" and w.heat > 0.15)
	if wanted and w.reload <= 0.0:
		w.reload = w.reload_len
		_reload_stage = 0
		if w.def.type == "heat":
			Sfx.play_small("vent", global_position + Vector3(0, 1.2, 0))
		if not is_player:
			Sfx.bark("reload", self, faction_id, 6000)

func _handle_weapon(_delta: float) -> void:
	if want_reload:
		start_reload()
		want_reload = false
	if want_grenade:
		want_grenade = false
		if grenades > 0 and _grenade_cd <= 0.0:
			grenades -= 1
			_grenade_cd = 1.0
			Sfx.play_small("grenade_pin", global_position + Vector3(0, 1.4, 0))
			if not is_player:
				Sfx.bark("grenade", self, faction_id)
			game.projectiles.grenade(self, muzzle(), throw_velocity if throw_velocity != Vector3.ZERO else aim * 20.0 + Vector3(0, 5, 0))
			model.play(Sprites.Act.THROW)
		throw_velocity = Vector3.ZERO
	if want_ability:
		want_ability = false
		if use_ability():
			model.play(Sprites.Act.CAST)
	if fire and _roll_time <= 0.0:
		try_fire()

func try_fire() -> bool:
	var w := weapon()
	var d: Dictionary = w.def
	if w.cd > 0.0 or w.reload > 0.0 or w.overheated:
		return false
	match d.type:
		"ammo":
			if w.mag <= 0:
				if w.reserve <= 0:
					w.cd = 0.4
					Sfx.play_small("dryfire", global_position + Vector3(0, 1.2, 0))
				start_reload()
				return false
			w.mag -= 1
		"heat":
			w.heat += float(d.heat)
			if w.heat >= 1.0:
				w.overheated = true
	w.cd = d.rate
	if d.type != "melee":
		w.kick = 1.0
	if w.overheated:
		start_reload()
	var boost := 1.25 if rally_time > 0.0 else 1.0
	match d.type:
		"melee":
			game.melee(self, float(d.damage) * boost, float(d.range))
		"repair":
			game.repair_beam(self, float(d.repair), float(d.range))
		_:
			# sustained fire, running and leaping all throw shots wide
			var loose: float = 1.0 + w.bloom * 0.9 + (1.4 if not is_on_floor() else clampf(Vector2(velocity.x, velocity.z).length() / 9.0, 0.0, 0.6))
			var spread: float = deg_to_rad(float(d.spread)) * (0.5 if crouch else 1.0) * (0.4 if aiming_down else 1.0) * loose
			w.bloom = minf(w.bloom + float(d.rate) * 1.6, 1.0)
			game.effects.flash(muzzle() + aim * 0.15, Color(d.get("color", "#ffd060")))
			model.recoil = 1.0
			alert = 3.0
			game.noise(self)
			for i in int(d.get("pellets", 1)):
				var dir := (aim + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread).normalized()
				game.projectiles.fire(self, muzzle(), dir, d, boost)
	Sfx.play_at(d.sound, global_position + Vector3(0, 1.4, 0))
	if is_player and d.type == "ammo":
		Sfx.play_ui("casing", 110)
	return true

func use_ability() -> bool:
	if _ability_cd > 0.0:
		return false
	match class_data.get("ability", ""):
		"supply":
			_ability_cd = 14.0
			game.drop_pickup(global_position - global_basis.z * 1.6, "supply")
		"rally":
			_ability_cd = 25.0
			for u in game.units:
				if u.alive and u.team == team and u.global_position.distance_to(global_position) < 14.0:
					u.rally_time = 10.0
		"barrier":
			_ability_cd = 20.0
			shield = 120.0
		"harmonic_heal":
			_ability_cd = 18.0
			for u in game.units:
				if u.alive and u.team == team and u.global_position.distance_to(global_position) < 12.0:
					u.health = minf(u.health + 70.0, u.max_health)
			game.effects.burst(global_position + Vector3.UP, Color("#40ffa0"), 40, 9.0)
		"resonance_pulse":
			_ability_cd = 14.0
			game.effects.burst(global_position + Vector3.UP, Color("#80c8ff"), 40, 12.0)
			for u in game.units:
				if u.alive and u.team != team and u.vehicle == null and u.global_position.distance_to(global_position) < 9.0:
					u.velocity += (u.global_position - global_position).normalized() * 14.0 + Vector3(0, 6, 0)
					u.take_damage(55.0, self)
		"ward":
			_ability_cd = 20.0
			shield = 200.0
			for u in _allies(10.0):
				u.shield = maxf(u.shield, 70.0)
			game.effects.burst(global_position + Vector3.UP, Color("#ffd040"), 30, 8.0)
		"relational":
			_ability_cd = 18.0
			for u in _allies(16.0):
				u.shield = maxf(u.shield, 100.0)
				u.rally_time = 6.0
			game.effects.burst(global_position + Vector3.UP, Color("#60e0ff"), 40, 14.0)
		"sacred_field":
			_ability_cd = 22.0
			_field_time = 8.0
			_field_pos = global_position
			_field_tick = 0.0
		"dominion":
			_ability_cd = 16.0
			for u in _enemies(11.0):
				u.take_damage(45.0, self)
				health = minf(health + 45.0, max_health)
				game.effects.burst(u.global_position + Vector3.UP, Color("#d040ff"), 8, 4.0)
		"sevenfold":
			_ability_cd = 20.0
			# Seven bolts seek the nearest foes; casting leaves the manifestation thin.
			var foes := _enemies(30.0)
			foes.sort_custom(func(a, b): return a.global_position.distance_squared_to(global_position) < b.global_position.distance_squared_to(global_position))
			for i in mini(foes.size(), 7):
				game.effects.burst(foes[i].global_position + Vector3.UP, Color("#50ffb0"), 16, 6.0)
				foes[i].take_damage(90.0, self)
			for u in _allies(14.0):
				u.health = u.max_health if u != self else minf(health + 60.0, max_health)
			thin_time = 4.0
		_:
			return false
	return true

func _allies(reach: float) -> Array:
	return game.units.filter(func(u): return u.alive and u.team == team and u.global_position.distance_to(global_position) < reach)

func _enemies(reach: float) -> Array:
	return game.units.filter(func(u): return u.alive and u.team != team and u.vehicle == null and u.global_position.distance_to(global_position) < reach)

## Master Sean's consecrated ground: mends allies and burns intruders.
func _tick_field(delta: float) -> void:
	_field_time -= delta
	_field_tick -= delta
	if _field_tick > 0.0:
		return
	_field_tick = 1.0
	game.effects.burst(_field_pos + Vector3(0, 0.4, 0), Color("#60ffc0"), 40, 7.0)
	for u in game.units:
		if u.alive and u.global_position.distance_to(_field_pos) < 8.0:
			if u.team == team:
				u.health = minf(u.health + 15.0, u.max_health)
			elif u.vehicle == null:
				u.take_damage(18.0, self)

func take_damage(amount: float, attacker: Soldier) -> void:
	if not alive:
		return
	if thin_time > 0.0:
		amount *= 2.0
	if shield > 0.0 and amount < 1e8:
		var absorbed := minf(shield, amount)
		shield -= absorbed
		amount -= absorbed
	health -= amount
	if self == game.player and attacker != self and amount > 0.5:
		game.player_hit(attacker, amount)
	if brain and attacker:
		brain.on_hurt(attacker)
	if attacker and attacker.is_player and attacker != self:
		Sfx.play_ui("hit")
		if attacker == game.player and team != attacker.team:
			game.player_dealt(self, health <= 0.0)
	if model and amount > 4.0:
		model.hurt = 0.14
		if health > 0.0 and amount > max_health * 0.2:
			Sfx.bark("hurt", self, faction_id, 2000)
	if health <= 0.0:
		die(attacker)

func die(attacker: Soldier) -> void:
	alive = false
	health = 0.0
	deaths += 1
	if vehicle:
		vehicle.remove(self)
	_shape.set_deferred("disabled", true)
	_corpse_time = 0.0
	_thumped = false
	_clattered = false
	Sfx.play_small("cry", global_position + Vector3(0, 1.5, 0))
	var blow := velocity + knock + Vector3(0, 1.5, 0)
	if attacker and attacker != self:
		blow += (global_position - attacker.global_position).normalized() * 3.5
	velocity = Vector3.ZERO
	_body.rotation = Vector3.ZERO
	_body.position = Vector3.ZERO
	if model:
		# seen even in first person, where the camera steps out to watch
		set_model_visible(true)
		model.start_ragdoll(blow, _death_kind(attacker))
	game.on_death(self, attacker)

## How a soldier goes down depends on what did it: a blast throws them, a blow
## from behind pitches them forward, and from the front they fall back or crumple.
func _death_kind(attacker: Soldier) -> int:
	if knock.length() > 6.0:
		return Sprites.Death.BLAST
	if head_hit:
		return Sprites.Death.HEADSHOT
	if attacker and attacker != self:
		var from := attacker.global_position - global_position
		var facing := Vector2(from.x, from.z).normalized().dot(Vector2(aim.x, aim.z).normalized())
		if facing < -0.35:
			return Sprites.Death.FORWARD
		if facing < 0.45:
			return Sprites.Death.SPIN   # caught in the side, turned as they go down
	return Sprites.Death.CRUMPLE if randf() < 0.4 else Sprites.Death.BACK

## The body falls as a ragdoll, lies a while, then is removed.
func _tick_corpse(delta: float) -> void:
	if not visible or _body == null:
		return
	_corpse_time += delta
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) < 6400.0:
		model.tick_ragdoll(delta, _floor_at)
		# dust where the body hits the ground
		if not _thumped and _corpse_time > 0.45:
			_thumped = true
			game.effects.dust(model.global_position + Vector3(0, 0.3, 0), Color(0.6, 0.5, 0.36, 0.6))
			Sfx.play_small("thud", model.global_position)
		# the dropped weapon lands a moment later
		if not _clattered and _corpse_time > 0.62:
			_clattered = true
			Sfx.play_small("clatter", model.global_position + Vector3(0.4, 0.1, 0))
	# the fallen lie a while, then sink out of sight
	if _corpse_time > 10.0:
		_body.position.y = -(_corpse_time - 10.0) * 0.25
	if _corpse_time > 12.0:
		visible = false

func _floor_at(p: Vector3) -> float:
	return game.map.height_at(p.x, p.z)

## Posing runs per rendered frame, less often for soldiers far from the camera.
func _process(delta: float) -> void:
	# the player's own body is hidden in first person, but its weapon timers,
	# reload and footsteps must still run
	if not alive or vehicle or model == null:
		return
	_anim_time += delta
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := cam.global_position.distance_squared_to(global_position)
		_anim_skip = (_anim_skip + 1) % (1 if d < 1600.0 else (3 if d < 6400.0 else 8))
		if _anim_skip != 0:
			return
	var local := global_basis.inverse() * velocity
	var w := weapon()
	var melee: bool = w.def.type == "melee"
	var swing: float = w.cd / float(w.def.rate) if melee and w.cd > 0.0 else -1.0
	model.reload = clampf(1.0 - float(w.reload) / w.reload_len, 0.0, 1.0) if w.reload > 0.0 else -1.0
	model.airborne = not is_on_floor() and absf(velocity.y) > 1.5
	model.turning = absf(wrapf(rotation.y - _yaw_was, -PI, PI)) / maxf(_anim_time, 0.001)
	_yaw_was = rotation.y
	model.aiming = aiming_down or alert > 0.0 or (brain != null and is_instance_valid(brain.target)) or (is_player and Input.is_action_pressed("zoom"))
	model.animate(_anim_time, local if is_on_floor() else local * 0.2, asin(clampf(aim.y, -1.0, 1.0)), crouch or not is_on_floor(), swing, melee)
	# a footfall each time a boot comes down
	var fall := model.footfalls()
	if fall != _last_footfall:
		_last_footfall = fall
		if sprint and is_on_floor() and cam and cam.global_position.distance_squared_to(global_position) < 900.0 and not is_player:
			game.effects.dust(global_position + Vector3(0, 0.15, 0), Color(0.62, 0.52, 0.38, 0.4))
		if is_on_floor() and Vector2(local.x, local.z).length() > 0.6:
			Sfx.play_small(game.step_sound, global_position, 0.3 if crouch else (1.0 if is_player else 0.7))
	_anim_time = 0.0
