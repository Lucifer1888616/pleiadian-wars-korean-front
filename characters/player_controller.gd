class_name PlayerController
extends Node3D
## Camera and input. Fills the player soldier's command fields.

var game: Game
var yaw := 0.0
var pitch := -0.1
var first_person := false
var enabled := false
var zoomed := false
var camera := Camera3D.new()
var _viewmodel := Node3D.new()
var _vm_gun: MeshInstance3D
var _punch := 0.0
var _kick_seen := 0.0
var _eye_height := 1.6
var _bob := 0.0
var _dip := 0.0
var _falling := 0.0
var _dead_for := 0.0

## Whether holding the aim button brings this weapon's sights up to the eye.
func can_sight(u: Soldier) -> bool:
	var w := u.weapon()
	return first_person and u.vehicle == null and w.def.type != "melee" and w.reload <= 0.0

func _set_sights(u: Soldier, on: bool) -> void:
	if on != u.aiming_down:
		u.aiming_down = on
		Sfx.play_ui("ads_in" if on else "ads_out")

func _ready() -> void:
	first_person = DB.retro()
	camera.fov = 75.0
	camera.far = 600.0
	add_child(camera)
	camera.make_current()
	camera.add_child(_viewmodel)
	camera.near = 0.08
	_vm_gun = MeshInstance3D.new()
	_vm_gun.position = Vector3(0.24, -0.22, -0.45)
	_viewmodel.add_child(_vm_gun)

func face(dir: Vector3) -> void:
	yaw = atan2(-dir.x, -dir.z)
	pitch = -0.08

func _unhandled_input(e: InputEvent) -> void:
	if not enabled:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = 0.0025 * DB.settings.sensitivity * (camera.fov / 75.0)
		yaw -= e.relative.x * s
		pitch -= e.relative.y * s * (-1.0 if DB.settings.invert_y else 1.0)
	var u := game.player
	if u == null or not u.alive:
		return
	if e.is_action_pressed("order"):
		game.command_squad()
	elif e.is_action_pressed("view"):
		first_person = not first_person
	elif e.is_action_pressed("use"):
		_use(u)
	elif e.is_action_pressed("swap") and u.vehicle == null:
		u.set_weapon((u.weapon_index + 1) % u.weapons.size())
	elif e.is_action_pressed("seat") and u.vehicle:
		u.vehicle.switch_seat(u)
	elif e.is_action_pressed("jump") and u.vehicle == null:
		u.want_jump = true
	elif e.is_action_pressed("roll"):
		u.want_roll = true
	elif e.is_action_pressed("reload"):
		u.want_reload = true
	elif e.is_action_pressed("grenade"):
		u.want_grenade = true
	elif e.is_action_pressed("ability"):
		u.want_ability = true

func _use(u: Soldier) -> void:
	if u.vehicle:
		u.vehicle.exit(u)
		return
	var v := nearby_vehicle()
	if v and v.enter(u):
		face(-v.global_basis.z)

func nearby_vehicle() -> Vehicle:
	var u := game.player
	if u == null or not u.alive or u.vehicle:
		return null
	for v in game.vehicles:
		if v.alive and v.team == u.team and v.occupants.find(null) >= 0 and v.global_position.distance_to(u.global_position) < float(v.def.size[2]) * 0.5 + 2.0:
			return v
	return null

func look_dir() -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD

func _process(delta: float) -> void:
	var u := game.player
	if not enabled or u == null or not u.alive:
		_viewmodel.visible = false
		if enabled and u != null and not u.alive:
			_watch_fall(u, delta)
		return
	_dead_for = 0.0
	_set_sights(u, Input.is_action_pressed("zoom") and can_sight(u))
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.15:
		yaw -= stick.x * delta * 2.8 * DB.settings.sensitivity
		pitch -= stick.y * delta * 2.0 * DB.settings.sensitivity * (-1.0 if DB.settings.invert_y else 1.0)
	pitch = clampf(pitch, -1.3, 1.3)
	var dir := look_dir()
	var basis := Basis(Vector3.UP, yaw)
	zoomed = Input.is_action_pressed("zoom")
	var fov := 75.0
	if zoomed:
		fov = float(u.weapon().def.get("zoom", 55.0 if u.aiming_down else 45.0)) if u.vehicle == null else 45.0
	camera.fov = lerpf(camera.fov, fov, minf(delta * 14.0, 1.0))
	var pos: Vector3
	var fp := first_person and u.vehicle == null
	if u.vehicle:
		var v := u.vehicle
		var back := float(v.def.size[2]) * 1.7
		var pivot := v.global_position + Vector3(0, float(v.def.size[1]) + 1.6, 0)
		pos = _boom(pivot, -dir * back, v.get_rid())
	elif fp:
		# the eyes ride the stride, sink into a crouch and dip on landing
		var speed := Vector2(u.velocity.x, u.velocity.z).length()
		_eye_height = lerpf(_eye_height, 1.15 if u.crouch else 1.6, minf(delta * 12.0, 1.0))
		if u.is_on_floor():
			if _falling > 4.0:
				_dip = clampf(_falling * 0.018, 0.06, 0.28)
			_falling = 0.0
			if speed > 0.5:
				_bob += delta * (3.0 + speed * 1.5)
		else:
			_falling = maxf(-u.velocity.y, _falling)
		_dip = move_toward(_dip, 0.0, delta * 0.8)
		var sway := sin(_bob) * (0.012 if u.aiming_down else 0.045) * clampf(speed / 6.0, 0.0, 1.0)
		pos = u.global_position + Vector3(0, _eye_height + absf(sway) - _dip, 0)
	else:
		var pivot := u.eye() + Vector3(0, 0.2, 0)
		var sc := 0.55 if zoomed else 1.0
		pos = _boom(pivot, basis.x * 0.75 * sc + Basis.from_euler(Vector3(pitch, yaw, 0)).z * 3.6 * sc + Vector3(0, 0.25, 0), u.get_rid())
	camera.global_position = pos
	# each shot knocks the view up a little, and strafing leans it
	var kick: float = u.weapon().kick if u.vehicle == null else 0.0
	if kick > 0.9 and _kick_seen <= 0.9:
		_punch = minf(_punch + float(u.weapon().def.get("damage", 10)) * 0.0007 * (0.5 if u.crouch else 1.0), 0.05)
	_kick_seen = kick
	_punch = move_toward(_punch, 0.0, delta * 0.16)
	var lean: float = -u.velocity.dot(basis_right()) * 0.0035 if fp else 0.0
	camera.rotation = Vector3(pitch + _punch, yaw, lerpf(camera.rotation.z, lean, minf(delta * 8.0, 1.0)))
	game.shake = maxf(game.shake - delta * 1.8, 0.0)
	var jolt := game.shake * game.shake * 0.35
	camera.h_offset = randf_range(-jolt, jolt)
	camera.v_offset = randf_range(-jolt, jolt)
	u.set_model_visible(u.vehicle == null and not fp)
	# in the retro look the HUD draws the weapon as a flat sprite
	_viewmodel.visible = fp and not DB.retro()
	if fp and not DB.retro():
		_vm_gun.mesh = u.held_mesh()
		_pose_arms(u)
		var w := u.weapon()
		var dip := sin(clampf(1.0 - float(w.reload) / w.reload_len, 0.0, 1.0) * PI) if w.reload > 0.0 else 0.0
		_vm_gun.position = Vector3(0.24, -0.22 - 0.14 * dip, -0.45 + 0.05 * u.model.recoil)
		_vm_gun.rotation += Vector3(-0.7 * dip + 0.08 * u.model.recoil, 0, 0.5 * dip)
		var swing: float = u.weapon().cd / float(u.weapon().def.rate)
		_vm_gun.rotation = Vector3(-swing, swing * 1.5, 0) if u.weapon().def.type == "melee" else Vector3(swing * 0.06, 0, 0)

## Struck down: the view steps back and up, and watches the body fall.
func _watch_fall(u: Soldier, delta: float) -> void:
	_dead_for += delta
	var body: Vector3 = u.model.global_position if u.model else u.global_position
	var back := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
	var want := _boom(body + Vector3(0, 1.2, 0), back * 3.4 + Vector3(0, 1.5, 0), u.get_rid())
	camera.global_position = camera.global_position.lerp(want, minf(delta * 5.0, 1.0))
	var at := body + Vector3(0, 0.6, 0)
	if camera.global_position.distance_to(at) > 0.3:
		camera.look_at(at)
	camera.fov = lerpf(camera.fov, 70.0, minf(delta * 4.0, 1.0))

## First-person forearms and hands in the soldier's own uniform.
var _arm_key := ""
var _vm_arms: MeshInstance3D

func _pose_arms(u: Soldier) -> void:
	var melee: bool = u.weapon().def.type == "melee"
	var key: String = u.class_data.name + str(melee)
	if key == _arm_key:
		return
	_arm_key = key
	if _vm_arms:
		for c in _vm_arms.get_children():
			c.free()
	if _vm_arms == null:
		_vm_arms = MeshInstance3D.new()
		_vm_gun.add_child(_vm_arms)
	var colors: Dictionary = u.class_data.get("colors", DB.factions[u.faction_id].colors)
	var sleeve := Color(colors.uniform)
	var skin := Color(colors.skin)
	var g := Geo.new()
	g.textured = true
	g.region = "sleeve"
	var colors_hand := skin
	if u.class_data.get("colors", null) == null and str(DB.factions[u.faction_id].helmet) == "steel":
		colors_hand = Color("#3a2416")
	# [grip point, elbow, hand orientation]
	var turns := [SoldierModel._hand_basis(Vector3(0, -0.2, -1), Vector3(0, 1, -0.2)), SoldierModel._hand_basis(Vector3(1, 0.25, 0), Vector3(0, 0, -1))]
	var hands := [[Vector3(0, -0.07, 0.045), Vector3(0.13, -0.28, 0.45)],
		[Vector3(0, -0.02, 0.14) if melee else Vector3(0.0, -0.04, -0.23), Vector3(-0.3, -0.3, 0.2)]]
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var h: Basis = turns[0 if melee else i]
		var wrist: Vector3 = hands[i][0] - h * Vector3(-s * SoldierModel.GRIP_AT.x, SoldierModel.GRIP_AT.y, SoldierModel.GRIP_AT.z)
		var part := Geo.new()
		part.textured = true
		part.region = "plain"
		SoldierModel.add_hand(part, "skin", Vector3.ZERO, s, colors_hand, [0, 0, 0.0])
		var hand_mesh := MeshInstance3D.new()
		hand_mesh.mesh = part.commit_with(Meshes.atlas_material())
		hand_mesh.transform = Transform3D(h, wrist)
		_vm_arms.add_child(hand_mesh)
		g.tube("cloth", [[wrist, 0.03, 0.03, sleeve], [wrist.lerp(hands[i][1], 0.5), 0.05, 0.05, sleeve], [hands[i][1], 0.065, 0.065, sleeve]], 12)
	_vm_arms.mesh = g.commit_with(Meshes.atlas_material())

## Pull the camera in when a wall is between it and the pivot.
func _boom(pivot: Vector3, offset: Vector3, exclude: RID) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(pivot, pivot + offset, 1, [exclude])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		return hit.position.lerp(pivot, 0.12)
	return pivot + offset

func _physics_process(_delta: float) -> void:
	var u := game.player
	if u == null:
		return
	if not enabled or not u.alive:
		u.move = Vector3.ZERO
		u.fire = false
		return
	var input := Input.get_vector("left", "right", "forward", "back")
	u.move = Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	u.fire = Input.is_action_pressed("fire")
	u.sprint = Input.is_action_pressed("sprint")
	u.crouch = Input.is_action_pressed("crouch")
	if u.vehicle and u.vehicle.kind == "saucer":
		u.want_jump = Input.is_action_pressed("jump")
	# Converge the shot on whatever is under the crosshair.
	var dir := look_dir()
	var from := camera.global_position
	var skip: Array[RID] = [u.get_rid()]
	if u.vehicle:
		skip.append(u.vehicle.get_rid())
	var start := from + dir * maxf((u.global_position + Vector3.UP - from).dot(dir), 0.0)
	var q := PhysicsRayQueryParameters3D.create(start, from + dir * 300.0, 7, skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var point: Vector3 = hit.position if hit else from + dir * 300.0
	var origin := u.vehicle.aim_origin() if u.vehicle else u.eye() - Vector3(0, 0.22, 0) + basis_right() * 0.22
	u.aim = (point - origin).normalized()
	if u.aim.dot(dir) < 0.5:
		u.aim = dir

func basis_right() -> Vector3:
	return Basis(Vector3.UP, yaw).x
