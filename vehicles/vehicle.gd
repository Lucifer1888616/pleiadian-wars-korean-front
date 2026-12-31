class_name Vehicle
extends CharacterBody3D
## Tanks, walkers, hover transports, saucers and turrets. Seat 0 drives and fires
## the main gun; seat 1 operates the secondary gun; further seats ride.

var game: Game
var kind := "tank"
var def: Dictionary
var team := 0
var faction_id := "kpa"
var title := ""
var health := 100.0
var alive := true
var occupants: Array = []
var spawn_index := -1
var home := Vector3.ZERO
var idle_time := 0.0
var _cd := [0.0, 0.0]
var _heading := 0.0
var _turret: Node3D
var _barrel: Node3D
var _rotor: Node3D
var _legs: Array[Node3D] = []
var _walk := 0.0
var _altitude := 0.0
var _dust_time := 0.0
var _kick := 0.0
var _exhaust := 0.0
var _shadow: MeshInstance3D
## Everything drawn hangs from this, so the body can pitch and roll on its springs.
var _chassis := Node3D.new()
var _fire: Sprite3D
var _smoulder := 0.0
var _speed_was := Vector3.ZERO
var _tilt := Vector2.ZERO
var _rumble := 0.0
## The retro look: the body and turret are sprites (see Sprites.VEHICLES).
var _flat: Sprite3D
var _flat_top: Sprite3D
var _cycle := 0.0
var _lift := 0.0
var _struck := 0.0
var _footfall := 0
var _crackle := 0.0

func setup(k: String, fid: String, t: int) -> void:
	kind = k
	faction_id = fid
	team = t
	def = DB.vehicles[k]
	title = DB.factions[fid].vehicles.get(k, "Covenant Relay")
	health = def.health
	occupants.resize(int(def.seats))
	collision_layer = 4
	# hovercraft and saucers cross water
	collision_mask = 1 | 4 | (0 if kind in ["hover", "saucer"] else 8)
	var s := Vector3(def.size[0], def.size[1], def.size[2])
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = s * Vector3(1.0, 0.85, 1.0)
	shape.shape = box
	shape.position.y = s.y * 0.5 + 0.1
	add_child(shape)
	_build(s)
	if DB.ps2() and kind != "relay":
		_shadow = Effects.blob(maxf(s.x, s.z) * 1.5)
		_shadow.visibility_range_end = 150.0
		add_child(_shadow)

static var _models := {}

func _build(_s: Vector3) -> void:
	var m := _meshes_for(kind, faction_id)
	add_child(_chassis)
	var sheet := "veh_%s_%s" % [kind, faction_id]
	if DB.retro() and Sprites.sheet(sheet):
		_flat = flat_sprite(Sprites.sheet(sheet), int(Sprites.VEHICLES[kind].frames) * 2)
		add_child(_flat)
		if Sprites.VEHICLES[kind].turret:
			_flat_top = flat_sprite(Sprites.sheet(sheet + "_top"), 4)
			add_child(_flat_top)
		# the nodes the guns aim from, without their meshes
		_turret = Node3D.new()
		_turret.position.y = m.turret_y
		_chassis.add_child(_turret)
		_barrel = Node3D.new()
		_turret.add_child(_barrel)
		return
	if m.hull:
		Meshes.instance(m.hull, _chassis)
	if m.rotor:
		_rotor = Node3D.new()
		_rotor.position.y = 0.9
		_chassis.add_child(_rotor)
		Meshes.instance(m.rotor, _rotor)
	for spec in m.legs:
		var leg := Node3D.new()
		leg.position = spec.at
		_chassis.add_child(leg)
		Meshes.instance(spec.mesh, leg)
		_legs.append(leg)
	_turret = Node3D.new()
	_turret.position.y = m.turret_y
	_chassis.add_child(_turret)
	if m.top:
		Meshes.instance(m.top, _turret)
	_barrel = Node3D.new()
	_barrel.position.y = 0.3
	_turret.add_child(_barrel)
	if m.barrel:
		Meshes.instance(m.barrel, _barrel)

static func flat_sprite(sheet: Texture2D, rows: int) -> Sprite3D:
	var node := Sprite3D.new()
	node.texture = sheet
	node.hframes = Sprites.VCOLUMNS
	node.vframes = rows
	node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	node.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## Stands a sprite facing the camera, its middle at `middle`, drawn `reach`
## metres nearer (and as much smaller, so that it looks no different) so that
## the ground does not cut it off. `roll` tips the picture.
static func place_sprite(node: Sprite3D, middle: Vector3, reach: float, cam: Camera3D, roll := 0.0) -> Vector3:
	var to := cam.global_position - middle
	var far := maxf(to.length(), 0.1)
	var near := minf(reach, far * 0.6)
	node.global_position = middle + to / far * near
	node.global_rotation = Vector3(0, atan2(to.x, to.z), roll)
	node.pixel_size = Sprites.VPIXEL * (far - near) / far
	return to

## Which band of the sheet a camera this high above sees.
static func view_band(to_camera: Vector3) -> int:
	return 1 if atan2(to_camera.y, Vector2(to_camera.x, to_camera.z).length()) > deg_to_rad(18.0) else 0

func _process(delta: float) -> void:
	if _flat == null:
		return
	var spec: Dictionary = Sprites.VEHICLES[kind]
	var frames := int(spec.frames)
	# the running gear turns with the ground covered; craft and relays never rest
	var forward := velocity.dot(-global_basis.z)
	match kind:
		"saucer":
			_cycle += delta * (14.0 if driver() else 3.0)
		"hover":
			_cycle += delta * (16.0 if driver() else 2.0)
		"relay":
			_cycle += delta * 5.0
		"tank":
			_cycle += delta * forward * 1.6
		"walker":
			if absf(forward) > 0.3:
				_walk += delta * Vector2(velocity.x, velocity.z).length() * 0.9
			_cycle = _walk / TAU * frames
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var middle := global_position + Vector3(0, float(spec.middle) + _lift, 0)
	var seen := cam.global_position - middle
	var rel := global_basis.orthonormalized().inverse() * seen
	var yaw := atan2(rel.x, -rel.z)
	var roll := -_chassis.rotation.x * sin(yaw) + _chassis.rotation.z * cos(yaw)
	var band := view_band(seen)
	var f := posmod(int(floor(_cycle)), frames)
	place_sprite(_flat, middle, float(spec.reach), cam, roll)
	_flat.frame_coords = Vector2i(Sprites.vehicle_column(rel), band * frames + f)
	# scorched when badly hit, and a flash where a shot has just landed
	var shade := Color(2.0, 1.5, 1.3) if _struck > 0.0 else (Color(0.68, 0.6, 0.55) if health < float(def.health) * 0.45 else Color.WHITE) * (Color.WHITE if _struck > 0.0 else Lighting.at(global_position))
	_flat.modulate = shade
	_struck = maxf(_struck - delta, 0.0)
	if _flat_top:
		place_sprite(_flat_top, middle, float(spec.reach) + 0.35, cam, roll)
		var turret_rel := _turret.global_basis.orthonormalized().inverse() * seen
		_flat_top.frame_coords = Vector2i(Sprites.vehicle_column(turret_rel), band * 2 + (1 if _kick > 0.35 else 0))
		_flat_top.modulate = shade
	if _fire and _fire.visible:
		# flames lick in front of the picture, not inside it
		_fire.global_position = global_position + Vector3(0, float(def.size[1]) * 0.8, 0) + seen.normalized() * (float(spec.reach) + 0.6)

## Built once for each kind, faction and graphics style.
static func _meshes_for(k: String, fid: String) -> Dictionary:
	var id := "%s/%s/%s" % [k, fid, DB.settings.style]
	if not _models.has(id):
		var f: Dictionary = DB.factions[fid]
		var parts := VehicleModels.build(k, str(f.get("look", "")), f.colors)
		var out := {"turret_y": parts.turret_y, "legs": []}
		for piece in ["hull", "rotor", "top", "barrel"]:
			out[piece] = Meshes.build(parts[piece], "metal" if piece == "barrel" else "paint", 1.3 if piece == "hull" and k == "tank" else 0.0) if parts[piece] else null
		for spec in parts.legs:
			out.legs.append({"at": spec.at, "mesh": Meshes.build(spec.parts, "paint")})
		_models[id] = out
	return _models[id]

func set_heading(h: float) -> void:
	_heading = h
	rotation.y = h

func driver() -> Soldier:
	return occupants[0] if occupants.size() else null

func is_empty() -> bool:
	for o in occupants:
		if o != null:
			return false
	return true

func enter(u: Soldier) -> bool:
	if not alive or not u.alive or u.vehicle or u.is_hero or (u.team != team and not is_empty()):
		return false
	# a flag cannot be driven away
	if u.game.mode and u.game.mode.carried_by(u) != null:
		return false
	var i := occupants.find(null)
	if i < 0:
		return false
	if u.team != team:
		return false
	occupants[i] = u
	u.vehicle = self
	u.seat = i
	u.velocity = Vector3.ZERO
	u.set_model_visible(false)
	u._shape.disabled = true
	return true

func remove(u: Soldier) -> void:
	var i := occupants.find(u)
	if i >= 0:
		occupants[i] = null
	u.vehicle = null
	u.seat = -1

## Leave the vehicle and stand beside it.
func exit(u: Soldier) -> void:
	remove(u)
	var side: Vector3 = global_basis.x * (float(def.size[0]) * 0.5 + 1.0)
	var spot: Vector3 = global_position + (side if randf() < 0.5 else -side)
	spot.y = maxf(game.map.height_at(spot.x, spot.z), 0.0) + 0.3
	if kind == "saucer" and global_position.y > spot.y + 3.0:
		spot.y = global_position.y
	u.global_position = spot
	u.set_model_visible(true)
	u._shape.disabled = false

func switch_seat(u: Soldier) -> void:
	for step in range(1, occupants.size()):
		var i := (u.seat + step) % occupants.size()
		if occupants[i] == null:
			occupants[u.seat] = null
			occupants[i] = u
			u.seat = i
			return

func take_damage(amount: float, attacker: Soldier) -> void:
	if not alive:
		return
	health -= amount
	_struck = 0.08
	if health <= 0.0:
		destroy(attacker)

func destroy(attacker: Soldier) -> void:
	alive = false
	health = 0.0
	for o in occupants.duplicate():
		if o:
			o.take_damage(1e9, attacker)
	if attacker and attacker.team != team:
		attacker.score += 4
	game.effects.burst(global_position + Vector3.UP * 1.5, Color("#ff9020"), 80, 16.0)
	Sfx.play_at("explosion", global_position)
	game.on_vehicle_destroyed(self)

func repair(amount: float) -> bool:
	if not alive or health >= float(def.health):
		return false
	health = minf(health + amount, def.health)
	return true

func aim_origin() -> Vector3:
	return global_position + Vector3(0, _turret.position.y + 0.3, 0)

var _engine: AudioStreamPlayer3D

## The engine runs while someone is at the controls, rising with speed.
func _sound_engine() -> void:
	if not Sfx.enabled or kind in ["turret", "relay"]:
		return
	var running: bool = alive and driver() != null
	if _engine == null:
		if not running:
			return
		_engine = Sfx._player(9.0, 90.0)
		_engine.stream = Sfx.engine_loop(kind)
		_engine.reparent(self)
		_engine.position = Vector3(0, 1.0, 0)
	if not running:
		_engine.stop()
		return
	if not _engine.playing:
		_engine.volume_db = Sfx._volume(0.6)
		_engine.play()
	_engine.pitch_scale = 0.85 + clampf(velocity.length() / 14.0, 0.0, 1.0) * 0.5

func _physics_process(delta: float) -> void:
	_sound_engine()
	if _shadow:
		_shadow.global_position.y = game.map.height_at(global_position.x, global_position.z) + 0.06
	_cd[0] = maxf(_cd[0] - delta, 0.0)
	_cd[1] = maxf(_cd[1] - delta, 0.0)
	if _rotor:
		_rotor.rotation.y += delta * (3.0 if driver() else 0.3)
	var d := driver()
	# the gun slides back on firing and runs out again; a running engine smokes
	_kick = move_toward(_kick, 0.0, delta * 3.0)
	if _barrel:
		_barrel.position.z = _kick * _kick * 0.5
	_exhaust -= delta
	if d and _exhaust <= 0.0 and kind in ["tank", "jeep", "walker"]:
		_exhaust = 0.45
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_squared_to(global_position) < 3600.0:
			game.effects.anim("puff", global_position + global_basis.z * float(def.size[2]) * 0.5 + Vector3(0, 1.0, 0), 0.9, Color(0.42, 0.4, 0.4), 1.1)
	idle_time = 0.0 if not is_empty() else idle_time + delta
	_drive(d, delta)
	_ride(delta)
	for i in occupants.size():
		var o: Soldier = occupants[i]
		if o == null:
			continue
		o.global_position = global_position + Vector3(0, 0.4, 0)
		if i == 0:
			_point_turret(o.aim)
			if o.fire:
				_shoot(o, 0, def.gun)
		elif i == 1 and def.has("mg") and o.fire:
			_shoot(o, 1, def.mg)

## The body rides its springs: it pitches as it pulls away and brakes, leans in
## turns, rocks to its own gun, jolts over ground, and burns when badly hit.
func _ride(delta: float) -> void:
	var local := global_basis.inverse() * velocity
	var change := (local - _speed_was) / maxf(delta, 0.001)
	_speed_was = local
	var flying := kind == "saucer"
	var want := Vector2(clampf(change.z * 0.006, -0.07, 0.07), clampf(change.x * 0.006, -0.06, 0.06))
	if flying:   # a craft leans into the way it is going
		want = Vector2(clampf(local.z * 0.014, -0.2, 0.2), clampf(-local.x * 0.014, -0.2, 0.2))
	if kind in ["turret", "relay"]:
		want = Vector2.ZERO
	_tilt = _tilt.lerp(want, minf(delta * 6.0, 1.0))
	var speed := Vector2(velocity.x, velocity.z).length()
	_rumble += delta * (6.0 + speed * 2.2)
	var lift := 0.0
	if driver() != null and kind not in ["turret", "relay"]:
		match kind:
			"saucer", "hover":
				lift = sin(_rumble * 0.45) * 0.08
			"walker":
				lift = absf(sin(_walk)) * 0.18 * clampf(speed / 3.0, 0.0, 1.0)
			_:
				lift = sin(_rumble * 2.3) * 0.015 + absf(sin(_rumble)) * 0.05 * clampf(speed / 8.0, 0.0, 1.0)
	var recoil := _kick * _kick * (0.05 if def.gun.has("splash") else 0.01)
	var turned := _turret.rotation.y
	_chassis.rotation = Vector3(_tilt.x + recoil * cos(turned), 0.0, _tilt.y - recoil * sin(turned))
	_chassis.position.y = lift
	_lift = lift
	var hurt: float = health / float(def.health)
	# a walker's tread shakes the ground; a burning hull spits
	if kind == "walker" and speed > 0.4:
		var step_now := int(_walk / PI)
		if step_now != _footfall:
			_footfall = step_now
			Sfx.play_at("stomp", global_position, 0.8)
			game.shake_at(global_position, 0.05)
	_crackle -= delta
	if hurt < 0.25 and _crackle <= 0.0:
		_crackle = 0.8
		Sfx.play_small("crackle", global_position + Vector3(0, 1.5, 0))
	_smoulder -= delta
	if hurt < 0.45 and _smoulder <= 0.0:
		_smoulder = 0.3 if hurt > 0.2 else 0.16
		game.effects.smoke(global_position + Vector3(0, float(def.size[1]) + 0.3, 0))
	if hurt < 0.25:
		if _fire == null:
			_fire = Effects.looping("fire", 1.3, 6)
			_fire.position = Vector3(0.4, float(def.size[1]) * 0.9, 0.8)
			_chassis.add_child(_fire)
		_fire.frame = int(_rumble * 1.4) % 6
	if _fire:
		_fire.visible = hurt < 0.25

func _point_turret(dir: Vector3) -> void:
	var local := global_basis.inverse() * dir
	_turret.rotation.y = atan2(-local.x, -local.z)
	_barrel.rotation.x = clampf(asin(clampf(local.y, -1.0, 1.0)), -0.5, 0.7)

func _shoot(o: Soldier, slot: int, gun: Dictionary) -> void:
	if _cd[slot] > 0.0:
		return
	_cd[slot] = gun.rate
	if slot == 0:
		_kick = 1.0 if gun.has("splash") else 0.35
	var dir := o.aim
	var from := aim_origin() + dir * (float(def.size[2]) * 0.5 + 0.6)
	if slot == 1:
		from = aim_origin() + Vector3(0, 0.6, 0) + dir * 1.8
	var spread := deg_to_rad(float(gun.spread))
	dir = (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread).normalized()
	var shot := gun.duplicate()
	shot.color = DB.factions[faction_id].colors.glow
	game.projectiles.fire(o, from, dir, shot)
	var spark := from
	var cam := get_viewport().get_camera_3d()
	if _flat and cam:
		spark = from + (cam.global_position - from).normalized() * (float(Sprites.VEHICLES[kind].reach) + 0.6)
	game.effects.flash(spark, Color(shot.color))
	Sfx.play_at(("cannon" if kind == "tank" else "launcher") if gun.has("splash") else "rifle", global_position)

## The driver's `move` is in world space; hulls steer toward it.
func _drive(d: Soldier, delta: float) -> void:
	if kind == "turret" or kind == "relay":
		return
	var want := Vector3.ZERO
	if d:
		want = Vector3(d.move.x, 0, d.move.z).limit_length(1.0)
	var target := Vector3.ZERO
	if want.length() > 0.1:
		var desired := atan2(-want.x, -want.z)
		var reverse := kind == "tank" and want.normalized().dot(-global_basis.z) < -0.6
		if reverse:
			desired += PI
		_heading = rotate_toward(_heading, desired, float(def.turn) * delta)
		rotation.y = _heading
		var fwd := -global_basis.z
		var align := maxf(absf(fwd.dot(want.normalized())), 0.25)
		target = fwd * float(def.speed) * float(game.pace.vehicle) * want.length() * align * (-0.6 if reverse else 1.0)
	var accel := float(def.speed) * (1.6 if kind != "tank" else 0.9)
	velocity.x = move_toward(velocity.x, target.x, accel * delta)
	velocity.z = move_toward(velocity.z, target.z, accel * delta)
	var ground: float = game.map.height_at(global_position.x, global_position.z)
	match kind:
		"saucer":
			# jump climbs, crouch descends; an empty saucer settles to the ground.
			if d:
				var climb := (1.0 if d.want_jump else 0.0) - (1.0 if d.crouch else 0.0)
				_altitude = clampf(_altitude + climb * 10.0 * delta, 0.3, 40.0)
			else:
				_altitude = maxf(_altitude - 8.0 * delta, 0.0)
			velocity.y = clampf((ground + _altitude - global_position.y) * 2.5, -12.0, 12.0)
		"hover":
			velocity.y = clampf((ground + 0.6 - global_position.y) * 6.0, -10.0, 10.0)
		_:
			velocity.y = -1.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()
	var half: float = game.map.size * 0.5 - 4.0
	global_position.x = clampf(global_position.x, -half, half)
	global_position.z = clampf(global_position.z, -half, half)
	if _legs:
		_walk += delta * Vector2(velocity.x, velocity.z).length() * 0.9
		# two legs alternate; four move in diagonal pairs
		for i in _legs.size():
			var opposite := i == 1 if _legs.size() == 2 else i in [1, 2]
			_legs[i].rotation.x = sin(_walk) * (-0.45 if opposite else 0.45) * (1.0 if _legs.size() == 2 else 0.6)
	_dust_time -= delta
	if kind != "saucer" and _dust_time <= 0.0 and Vector2(velocity.x, velocity.z).length() > 5.0:
		_dust_time = 0.14
		var snowy: bool = game.map.theme.get("snow", false)
		var back := global_basis.z * float(def.size[2]) * 0.45
		game.effects.dust(global_position + back + Vector3(randf_range(-1, 1), 0.3, 0), Color(0.93, 0.95, 1.0, 0.55) if snowy else Color(0.62, 0.5, 0.36, 0.5))
	if kind in ["tank", "hover", "walker"] and Vector2(velocity.x, velocity.z).length() > 6.0:
		game.run_over(self)
