class_name SoldierModel
extends Node3D
## A skinned infantry model with procedural walk, crouch and two-handed aiming.
## One mesh and one skeleton per soldier; meshes are cached per look.

enum B { HIPS, SPINE, CHEST, HEAD, UARM_L, FARM_L, UARM_R, FARM_R, THIGH_L, SHIN_L, THIGH_R, SHIN_R, FOOT_L, FOOT_R, TAIL, HAND_L, HAND_R }

## [parent, rest position in model space]
const BONES := [[-1, Vector3(0, 0.95, 0)], [0, Vector3(0, 1.08, 0)], [1, Vector3(0, 1.28, 0)], [2, Vector3(0, 1.56, 0)],
	[2, Vector3(-0.235, 1.45, 0)], [4, Vector3(-0.235, 1.16, 0)], [2, Vector3(0.235, 1.45, 0)], [6, Vector3(0.235, 1.16, 0)],
	[0, Vector3(-0.115, 0.93, 0)], [8, Vector3(-0.115, 0.51, 0)], [0, Vector3(0.115, 0.93, 0)], [10, Vector3(0.115, 0.51, 0)],
	[9, Vector3(-0.115, 0.09, 0)], [11, Vector3(0.115, 0.09, 0)], [0, Vector3(0, 0.95, 0.14)],
	[5, Vector3(-0.235, 0.905, 0)], [7, Vector3(0.235, 0.905, 0)]]
const LOD_DISTANCE := 16.0
const UPPER := 0.29
const FORE := 0.3
## Elbow to wrist; the hand bone turns independently to wrap the grip.
const WRIST := 0.255
## Where a held grip sits in hand space, mirrored by the hand's side.
const GRIP_AT := Vector3(0.026, -0.062, -0.004)
const THIGH := 0.42
const SHIN := 0.42

static var _cache := {}

var skeleton := Skeleton3D.new()
var gun := MeshInstance3D.new()
var _phase := 0.0
var _crouch := 0.0
var ragdoll: Ragdoll = null
var _blob: MeshInstance3D
## 1 just after a shot, decaying; `reload` runs 0..1 and is negative when idle.
var recoil := 0.0
var reload := -1.0
## True while fighting; otherwise the weapon is carried low across the body.
var aiming := true
var _raise := 1.0

## Variants: 0 recruit, 1 veteran, 2 woman, 3 scarred trooper (see Meshes.VARIANTS).
const HEIGHTS := [1.0, 1.02, 0.95, 1.035]

func setup(key: String, colors: Dictionary, helmet: String, class_id: String, look: String, variant := 0) -> void:
	# the books describe the Pleiadians as tall
	scale = Vector3.ONE * float(HEIGHTS[variant]) * (1.055 if look == "pleiadian" else 1.0)
	add_child(skeleton)
	for i in BONES.size():
		skeleton.add_bone("b%d" % i)
		var parent: int = BONES[i][0]
		var rel: Vector3 = BONES[i][1] - (BONES[parent][1] if parent >= 0 else Vector3.ZERO)
		if parent >= 0:
			skeleton.set_bone_parent(i, parent)
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, rel))
		skeleton.set_bone_pose_position(i, rel)
	var id := "%s/%s/%s/%s" % [key, class_id, look, DB.settings.style]
	if not _cache.has(id):
		_cache[id] = [_build(colors, helmet, class_id, look, 1.0), _build(colors, helmet, class_id, look, 0.45)]
	var skin := skeleton.create_skin_from_rest_transforms()
	# full detail up close, the coarse copy further off and for every shadow
	var face := Meshes.atlas_material(variant)
	var near := _attach(_cache[id][0], skin)
	near.material_override = face
	near.visibility_range_end = LOD_DISTANCE
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var far := _attach(_cache[id][1], skin)
	far.material_override = face
	far.visibility_range_begin = LOD_DISTANCE
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if DB.ps2() or DB.abstract():
		_blob = Effects.blob(1.0)
		add_child(_blob)
	else:
		_attach(_cache[id][1], skin).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun.visibility_range_end = 60.0
	gun.scale = Vector3.ONE * 1.14
	add_child(gun)
	animate(0.0, Vector3.ZERO, 0.0, false, -1.0, false)

## Builds and caches the meshes for a look ahead of time.
static func prepare(key: String, colors: Dictionary, helmet: String, class_id: String, look: String) -> void:
	var id := "%s/%s/%s/%s" % [key, class_id, look, DB.settings.style]
	if not _cache.has(id):
		_cache[id] = [_build(colors, helmet, class_id, look, 1.0), _build(colors, helmet, class_id, look, 0.45)]

func _attach(mesh: Mesh, skin: Skin) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	skeleton.add_child(mi)
	mi.skin = skin
	mi.skeleton = NodePath("..")
	mi.custom_aabb = AABB(Vector3(-1.5, -0.3, -1.5), Vector3(3, 3, 3))
	return mi

# ------------------------------------------------------------------ animation

## `local_velocity` is in model space (-Z forward); `swing` runs 1..0 during a
## melee stroke and is negative otherwise.
func animate(delta: float, local_velocity: Vector3, pitch: float, crouching: bool, swing: float, melee: bool) -> void:
	var speed := Vector2(local_velocity.x, local_velocity.z).length()
	var run := clampf(speed / 7.0, 0.0, 1.4)
	_phase += delta * (4.0 + speed * 0.85) * (1.0 if speed > 0.3 else 0.0)
	_crouch = move_toward(_crouch, 1.0 if crouching else 0.0, delta * 5.0)
	var hips_y := 0.93 - _crouch * 0.33 + absf(sin(_phase)) * 0.045 * run - 0.02 * run
	skeleton.set_bone_pose_position(B.HIPS, Vector3(0, hips_y, _crouch * 0.08))
	var lean := -0.16 * run - 0.22 * _crouch
	var twist := sin(_phase) * 0.07 * run
	recoil = move_toward(recoil, 0.0, delta * 7.0)
	_raise = move_toward(_raise, 1.0 if aiming or recoil > 0.0 or reload >= 0.0 else 0.0, delta * 6.0)
	# firing stance: body bladed with the left shoulder forward
	var blade := 0.0 if melee else _raise * (1.0 - minf(run, 1.0) * 0.5)
	var q_hips := Quaternion.from_euler(Vector3(0, twist - 0.16 * blade, 0))
	var q_spine := Quaternion.from_euler(Vector3(lean * 0.6 + pitch * 0.2 - 0.05 * blade, -twist - 0.14 * blade, 0))
	var q_chest := Quaternion.from_euler(Vector3(lean * 0.4 + pitch * 0.3, -twist * 0.6 - 0.14 * blade, 0))
	_set_rot(B.HIPS, q_hips)
	_set_rot(B.SPINE, q_spine)
	_set_rot(B.CHEST, q_chest)
	var g_chest := q_hips * q_spine * q_chest
	# the head stays on the target and drops to the sights
	_set_rot(B.HEAD, g_chest.inverse() * Quaternion.from_euler(Vector3(pitch * 0.7 - 0.07 * blade, 0, -0.13 * blade)))
	_set_rot(B.TAIL, Quaternion.from_euler(Vector3(0, sin(_phase) * 0.3 * run, 0)))

	# legs: plant or swing each ankle, then solve the knee
	var dir := Vector3(local_velocity.x, 0, local_velocity.z).normalized() if speed > 0.3 else Vector3.ZERO
	var hips := Vector3(0, hips_y, _crouch * 0.08)
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var ph := _phase + (0.0 if side == 0 else PI)
		var foot := Vector3(s * (0.16 + _crouch * 0.05), 0.09, s * -0.07 * (1.0 + _crouch * 2.0))
		foot.z += s * 0.09 * blade
		foot += dir * sin(ph) * 0.34 * minf(run, 1.0)
		foot.y += maxf(cos(ph), 0.0) * 0.2 * minf(run, 1.0)
		var root := hips + q_hips * Vector3(s * 0.115, -0.02, 0)
		var q := _ik(root, foot, THIGH, SHIN, Vector3(s * 0.1, 0, -1), Vector3.DOWN)
		var thigh: int = B.THIGH_L if side == 0 else B.THIGH_R
		_set_rot(thigh, q_hips.inverse() * q[0])
		_set_rot(thigh + 1, q[0].inverse() * q[1])
		_set_rot(B.FOOT_L if side == 0 else B.FOOT_R, q[1].inverse())

	# weapon, then arms reaching for its grips
	var pivot := Vector3(0.02, hips_y + 0.52, -0.02)
	var aim := Basis(Vector3.RIGHT, pitch)
	var hold := Vector3(0.11, 0.05 + sin(_phase * 2.0) * 0.012 * run, -0.2)
	var gun_basis := aim
	if melee:
		hold = Vector3(0.18, -0.24, -0.3)
		gun_basis = aim * Basis.from_euler(Vector3(0.75, 0.25, 0))
		if swing >= 0.0:
			var t := 1.0 - swing
			hold = Vector3(lerpf(0.36, -0.2, t), -0.09 - t * 0.2, -0.3 - sin(t * PI) * 0.16)
			gun_basis = aim * Basis.from_euler(Vector3(0.9 - t * 1.3, lerpf(-1.2, 1.3, t), 0))
	elif _raise < 1.0:
		# low ready, carried across the body
		var low := 1.0 - _raise
		gun_basis = gun_basis.slerp(Basis.from_euler(Vector3(-0.52, 0.62, 0.0)), low)
		hold = hold.lerp(Vector3(0.08, -0.3 + sin(_phase * 2.0) * 0.02 * run, -0.19), low)
	var support := Vector3(0, -0.02, 0.14) if melee else Vector3(0.0, -0.038, -0.23)
	var fetching := 0.0
	if not melee:
		hold += Vector3(0, 0.012, 0.075) * recoil
		gun_basis = gun_basis * Basis(Vector3.RIGHT, 0.22 * recoil)
		if reload >= 0.0:
			# muzzle drops, the free hand fetches a fresh charge from the belt
			var dip := sin(clampf(reload, 0.0, 1.0) * PI)
			hold += Vector3(0.0, -0.1, 0.05) * dip
			gun_basis = gun_basis * Basis.from_euler(Vector3(-0.5 * dip, 0.35 * dip, 0.6 * dip))
			fetching = maxf(sin(clampf(reload, 0.0, 1.0) * PI * 2.0), 0.0)
			support = Vector3(0, -0.11, -0.08).lerp(Vector3(-0.2, -0.34, 0.2), fetching)
	gun_basis = gun_basis.orthonormalized()
	gun.transform = Transform3D(gun_basis.scaled_local(Vector3.ONE * 1.14), pivot + aim * hold)

	# how each hand is turned: fingers along -Y, thumb along -Z
	var right_hand := gun_basis * _hand_basis(Vector3(0, -0.2, -1), Vector3(0, 1, -0.2))
	var left_hand := gun_basis * _hand_basis(Vector3(1, 0.25, 0), Vector3(0, 0, -1))
	if melee:
		right_hand = gun_basis * _hand_basis(Vector3(0, -1, 0), Vector3(0, 0, -1))
		left_hand = right_hand
	var hands := [right_hand, left_hand]
	var grips := [gun.transform * Vector3(0, -0.07, 0.045), gun.transform * support]

	var chest_at := hips + q_hips * Vector3(0, 0.13, 0)
	chest_at += q_hips * q_spine * Vector3(0, 0.2, 0)
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var h: Basis = hands[side]
		# the grip rests against the palm, which faces the other hand
		var wrist: Vector3 = grips[side] - h * Vector3(-s * GRIP_AT.x, GRIP_AT.y, GRIP_AT.z)
		var shoulder := chest_at + g_chest * Vector3(s * 0.235, 0.17, 0)
		var pole := Vector3(0.75, -1.0, 0.25) if side == 0 else Vector3(-0.35, -1.0, 0.1)
		var q := _ik(shoulder, wrist, UPPER, WRIST, pole, Vector3.DOWN)
		var upper: int = B.UARM_R if side == 0 else B.UARM_L
		_set_rot(upper, g_chest.inverse() * q[0])
		_set_rot(upper + 1, q[0].inverse() * q[1])
		_set_rot(B.HAND_R if side == 0 else B.HAND_L, q[1].inverse() * h.orthonormalized().get_rotation_quaternion())

## Basis whose -Y follows the fingers and -Z the thumb.
static func _hand_basis(fingers: Vector3, thumb: Vector3) -> Basis:
	var y := -fingers.normalized()
	var z := -(thumb - y * thumb.dot(y)).normalized()
	return Basis(y.cross(z), y, z)

func _set_rot(bone: int, q: Quaternion) -> void:
	skeleton.set_bone_pose_rotation(bone, q.normalized())

## Two-bone solve. Returns global rotations for both segments.
func _ik(root: Vector3, target: Vector3, a: float, b: float, pole: Vector3, rest: Vector3) -> Array:
	var to := target - root
	var d := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.002)
	var n := to.normalized()
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var perp := (pole - n * pole.dot(n)).normalized()
	var mid := root + n * a * cos_a + perp * a * sqrt(1.0 - cos_a * cos_a)
	var end := root + n * d
	return [Quaternion(rest, (mid - root).normalized()), Quaternion(rest, (end - mid).normalized())]

## A still pose for statuary: both free hands raised in blessing, no weapon,
## full detail and no blob shadow.
func bless() -> void:
	animate(0.0, Vector3.ZERO, 0.0, false, -1.0, false)
	gun.visible = false
	for side in [-1.0, 1.0]:
		var upper: int = B.UARM_L if side < 0 else B.UARM_R
		var chest := skeleton.get_bone_global_pose(B.CHEST).basis.get_rotation_quaternion()
		var out := Quaternion(Vector3.DOWN, Vector3(side * 0.75, -0.66, -0.05).normalized())
		var raised := Quaternion(Vector3.DOWN, Vector3(side * 0.25, 0.7, -0.67).normalized())
		_set_rot(upper, chest.inverse() * out)
		_set_rot(upper + 1, out.inverse() * raised)
		_set_rot(B.HAND_L if side < 0 else B.HAND_R, Quaternion.IDENTITY)
	for bone in [B.HIPS, B.SPINE, B.CHEST, B.HEAD]:
		_set_rot(bone, Quaternion.IDENTITY)
	if _blob:
		_blob.visible = false
	for child in skeleton.get_children():
		var mi := child as MeshInstance3D
		if mi and mi.visibility_range_end > 0.0:
			mi.visibility_range_end = 120.0
		elif mi and mi.visibility_range_begin > 0.0:
			mi.visibility_range_begin = 120.0

# ------------------------------------------------------------------- ragdoll

## Start falling from the current pose with a world-space velocity.
func start_ragdoll(velocity: Vector3) -> void:
	var xf := global_transform
	var at := func(bone: int, offset := Vector3.ZERO) -> Vector3:
		return xf * (skeleton.get_bone_global_pose(bone) * offset)
	var points := PackedVector3Array([at.call(B.HIPS), at.call(B.CHEST, Vector3(0, 0.08, 0)), at.call(B.HEAD, Vector3(0, 0.15, 0)),
		at.call(B.UARM_L), at.call(B.FARM_L), at.call(B.FARM_L, Vector3(0, -FORE, 0)),
		at.call(B.UARM_R), at.call(B.FARM_R), at.call(B.FARM_R, Vector3(0, -FORE, 0)),
		at.call(B.THIGH_L), at.call(B.SHIN_L), at.call(B.FOOT_L), at.call(B.THIGH_R), at.call(B.SHIN_R), at.call(B.FOOT_R)])
	ragdoll = Ragdoll.new(points, velocity)

func stop_ragdoll() -> void:
	ragdoll = null
	if _blob:
		_blob.position = Vector3(0, _blob.position.y, 0)

func tick_ragdoll(delta: float, ground: Callable) -> void:
	if ragdoll and ragdoll.step(delta, ground):
		_pose_from_ragdoll()

## Turns the fifteen points back into bone rotations.
func _pose_from_ragdoll() -> void:
	var inv := global_transform.affine_inverse()
	var p: Array = []
	for w in ragdoll.pos:
		p.append(inv * w)
	var hips: Vector3 = p[Ragdoll.P.HIPS]
	var spine: Vector3 = (p[Ragdoll.P.CHEST] - hips).normalized()
	var q_hips := _frame(p[Ragdoll.P.HIP_R] - p[Ragdoll.P.HIP_L], spine)
	var q_chest := _frame(p[Ragdoll.P.SH_R] - p[Ragdoll.P.SH_L], spine)
	skeleton.set_bone_pose_position(B.HIPS, hips)
	_set_rot(B.HIPS, q_hips)
	_set_rot(B.SPINE, q_hips.inverse() * q_chest)
	_set_rot(B.CHEST, Quaternion.IDENTITY)
	_set_rot(B.HEAD, q_chest.inverse() * Quaternion(Vector3.UP, (p[Ragdoll.P.HEAD] - p[Ragdoll.P.CHEST]).normalized()))
	for limb in [[B.UARM_L, Ragdoll.P.SH_L, q_chest], [B.UARM_R, Ragdoll.P.SH_R, q_chest], [B.THIGH_L, Ragdoll.P.HIP_L, q_hips], [B.THIGH_R, Ragdoll.P.HIP_R, q_hips]]:
		var bone: int = limb[0]
		var i: int = limb[1]
		var q_up := Quaternion(Vector3.DOWN, (p[i + 1] - p[i]).normalized())
		var q_low := Quaternion(Vector3.DOWN, (p[i + 2] - p[i + 1]).normalized())
		_set_rot(bone, (limb[2] as Quaternion).inverse() * q_up)
		_set_rot(bone + 1, q_up.inverse() * q_low)
	_set_rot(B.FOOT_L, Quaternion.IDENTITY)
	_set_rot(B.FOOT_R, Quaternion.IDENTITY)
	_set_rot(B.HAND_L, Quaternion.IDENTITY)
	_set_rot(B.HAND_R, Quaternion.IDENTITY)
	gun.transform = Transform3D(gun.basis, p[Ragdoll.P.HA_R])
	if _blob:
		_blob.position = Vector3(hips.x, _blob.position.y, hips.z)

## Orientation whose +X follows `right` and +Y follows `up`.
func _frame(right: Vector3, up: Vector3) -> Quaternion:
	var x := (right - up * right.dot(up)).normalized()
	return Basis(x, up, x.cross(up)).get_rotation_quaternion()

# ------------------------------------------------------------------ geometry

static func _w(a: int, b := -1, t := 0.0) -> Array:
	return [a, a if b < 0 else b, t]

static func _build(colors: Dictionary, helmet: String, class_id: String, look: String, detail: float) -> ArrayMesh:
	if DB.abstract():
		return _build_abstract(colors, helmet, class_id, look)
	var g := Geo.new()
	g.skinned = true
	g.detail = detail
	g.textured = true
	if detail >= 1.0:
		g.smooth = 1.2
		g.occlusion = 0.028
	var u := Color(colors.uniform)
	var a := Color(colors.armor)
	var s := Color(colors.skin)
	var t := Color(colors.accent)
	var glow := Color(colors.glow)
	var boot := u.darkened(0.65)
	var leather := Color("#3a2416")
	var goddess := look == "minhapi" and helmet == "atef"
	var reptile := helmet == "reptile"
	if not goddess:
		s.a = 0.5  # marks skin for the variant's tone
	var skin_mat := "scales" if reptile else "skin"
	var k := 1.12 if class_id in ["heavy", "special"] else 1.0
	var trousers := u.darkened(0.14)

	# Min-Hapi wears plain linen, without a uniform's seams and pockets
	var clean := look == "pleiadian" or helmet in ["crest", "hair"]
	if clean:
		boot = a.darkened(0.12)
	# field soldiers are thickset and heavy-booted; the others keep a slim line
	var bulk := 1.0 if goddess or clean or reptile else 1.0 + 0.17
	var girth := 1.0 + (bulk - 1.0) * 0.45   # the trunk fills out less than limbs
	var body := k * girth
	g.region = "cloth" if goddess else ("plain" if clean else "torso")
	# torso: hips, waist, ribcage, shoulders
	var hips := _w(B.HIPS)
	var spine := _w(B.SPINE)
	var chest := _w(B.CHEST)
	g.tube("cloth", [
		[Vector3(0, 0.84, 0), 0.14 * body, 0.1 * body, trousers, hips],
		[Vector3(0, 0.92, 0.008), 0.178 * body, 0.132 * body, trousers, hips],
		[Vector3(0, 1.02, 0), 0.168 * body, 0.118 * body, u, _w(B.HIPS, B.SPINE, 0.6)],
		[Vector3(0, 1.12, -0.004), 0.17 * body, 0.12 * body, u, spine],
		[Vector3(0, 1.23, -0.012), 0.2 * body, 0.142 * body, u, _w(B.SPINE, B.CHEST, 0.6)],
		[Vector3(0, 1.34, -0.016), 0.228 * body, 0.155 * body, u, chest],
		[Vector3(0, 1.43, -0.006), 0.232 * body, 0.138 * body, u, chest],
		[Vector3(0, 1.49, 0.006), 0.196 * body, 0.108, u, chest],
		[Vector3(0, 1.525, 0.01), 0.128, 0.09, u, chest],
		[Vector3(0, 1.56, 0.01), 0.078, 0.072, u, chest]], 18)
	g.region = "armor"
	if not goddess:
		# body armour, belt and buckle
		if look == "kpa" and not class_id.begins_with("hero"):
			a = Color("#584a30")
		g.tube("leather" if helmet == "steel" else "metal", [
			[Vector3(0, 1.15, -0.012), 0.18 * body, 0.132 * body, a, spine],
			[Vector3(0, 1.29, -0.02), 0.224 * body, 0.163 * body, a, _w(B.SPINE, B.CHEST, 0.6)],
			[Vector3(0, 1.4, -0.016), 0.234 * body, 0.156 * body, a, chest]], 18)
		g.region = "boots"
		g.tube("leather", [[Vector3(0, 0.985, 0), 0.19 * body, 0.138 * body, leather, hips], [Vector3(0, 1.05, 0), 0.178 * body, 0.128 * body, leather, hips]], 18)
		g.box("metal", Vector3(0, 1.015, -0.14 * body), Vector3(0.07, 0.05, 0.02), t, Basis.IDENTITY, 0.008, hips)
		g.region = "pouch"
		for px in [-0.11, -0.04, 0.09]:
			g.box("leather", Vector3(px * 1.15, 0.985, -0.148 * body), Vector3(0.078, 0.11, 0.065), leather.lightened(0.12), Basis.IDENTITY, 0.015, hips)
		# a canteen, a holster and a bandolier strap
		g.region = "cloth"
		g.ellipsoid("cloth", Vector3(0.16 * body, 0.93, 0.13 * body), Vector3(0.075, 0.1, 0.05), Color("#4c5030"), hips, 8, 10)
		g.region = "boots"
		g.box("leather", Vector3(-0.21 * body, 0.9, -0.01), Vector3(0.06, 0.2, 0.11), leather, Basis(Vector3.BACK, -0.08), 0.018, hips)
		g.region = "metal"
		for i in 4:
			g.ellipsoid("metal", Vector3(0.015, 1.12 + i * 0.075, -0.142 * body - 0.014 * mini(i, 2)), Vector3(0.012, 0.012, 0.008), t, spine if i < 2 else chest, 4, 6)

	a = Color(colors.armor)
	if not goddess:
		g.tube("cloth", [[Vector3(0, 1.5, 0), 0.098 * bulk, 0.09 * bulk, u.darkened(0.1), chest], [Vector3(0, 1.575, 0.008), 0.076 * bulk, 0.08 * girth, u.darkened(0.1), chest]], 16)
	# neck and head
	var head := _w(B.HEAD)
	g.region = "plain"
	g.tube(skin_mat, [[Vector3(0, 1.49, 0), 0.072, 0.072, s, chest], [Vector3(0, 1.6, 0), 0.064, 0.068, s, head]], 12)
	if reptile:
		_reptile_head(g, s, a)
	else:
		g.region = "face"
		# chin, jaw, cheeks, eye line, forehead, crown
		g.tube("skin", [
			[Vector3(0, 1.575, -0.028), 0.03, 0.04, s, head],
			[Vector3(0, 1.6, -0.018), 0.075, 0.082, s, head],
			[Vector3(0, 1.645, -0.006), 0.092, 0.099, s, head],
			[Vector3(0, 1.69, 0.002), 0.095, 0.106, s, head],
			[Vector3(0, 1.74, 0.006), 0.098, 0.108, s, head],
			[Vector3(0, 1.785, 0.008), 0.08, 0.09, s, head],
			[Vector3(0, 1.815, 0.008), 0.012, 0.012, s, head]], 24)
		g.region = "plain"
		g.tube("skin", [[Vector3(0, 1.714, -0.094), 0.008, 0.006, s, head], [Vector3(0, 1.69, -0.108), 0.009, 0.01, s, head], [Vector3(0, 1.668, -0.117), 0.014, 0.013, s, head], [Vector3(0, 1.658, -0.105), 0.012, 0.008, s.darkened(0.08), head]], 10)
		for px in [-1.0, 1.0]:
			# nostril wings and the ridge of the brow
			g.ellipsoid("skin", Vector3(px * 0.012, 1.663, -0.103), Vector3(0.009, 0.007, 0.009), s.darkened(0.05), head, 5, 8)
			g.tube("skin", [[Vector3(px * 0.006, 1.72, -0.098), 0.008, 0.008, s, head], [Vector3(px * 0.036, 1.726, -0.098), 0.01, 0.009, s, head], [Vector3(px * 0.066, 1.717, -0.082), 0.005, 0.006, s, head]], 6)
		g.tube("skin", [[Vector3(-0.024, 1.63, -0.096), 0.003, 0.003, s.lerp(Color("#7c382c", 0.5), 0.45), head], [Vector3(0, 1.633, -0.103), 0.006, 0.005, s.lerp(Color("#7c382c", 0.5), 0.45), head], [Vector3(0.024, 1.63, -0.096), 0.003, 0.003, s.lerp(Color("#7c382c", 0.5), 0.45), head]], 6)
		var fair: bool = helmet in ["crest", "hair"]
		# fair hair is marked so that each variant can have its own shade
		var hair := Color("#e0c478", 0.75) if fair else Color("#14100c")
		if not goddess:
			# hair tied at the nape, shown only by the variant that wears it
			g.region = "hair"
			g.ellipsoid("cloth", Vector3(0, 1.645, 0.105), Vector3(0.055, 0.06, 0.05), Color(hair, 0.25), head, 6, 10)
			g.region = "plain"
		for px in [-1.0, 1.0]:
			g.ellipsoid("skin", Vector3(px * 0.096, 1.682, 0.008), Vector3(0.012, 0.027, 0.018), s.darkened(0.06), head, 5, 8)
			if goddess or helmet in ["crest", "hair"]:
				# coloured irises read at a distance
				g.ellipsoid("glow", Vector3(px * 0.035, 1.702, -0.105), Vector3(0.0085, 0.0065, 0.003), Color("#ffc020") if goddess else Color("#50a0ff"), head, 4, 6)
		g.region = "hair"
		g.ellipsoid("cloth", Vector3(0, 1.715, 0.028), Vector3(0.104, 0.106, 0.1), hair, head, 8, 14)
		if fair:
			# a full crown and hairline
			g.ellipsoid("cloth", Vector3(0, 1.783, 0.014), Vector3(0.1, 0.056, 0.106), hair, head, 8, 16)
			_long_hair(g, hair)

	g.region = "metal"
	_headgear(g, helmet, class_id, u, a, t, glow)

	# arms
	var thick := k * bulk if not goddess else 0.9
	for side in 2:
		g.region = "plain" if goddess or clean else "sleeve"
		var x := -0.235 if side == 0 else 0.235
		var up: int = B.UARM_L if side == 0 else B.UARM_R
		var sleeve := s if goddess else u
		var mat := skin_mat if goddess else "cloth"
		# deltoid, biceps, elbow with rolled cloth, forearm, cuff
		g.ellipsoid(mat, Vector3(x * 0.95, 1.425, 0.0), Vector3(0.076, 0.082, 0.08) * thick, sleeve, _w(up, B.CHEST, 0.35), 8, 12)
		g.tube(mat, [
			[Vector3(x, 1.45, 0), 0.078 * thick, 0.082 * thick, sleeve, _w(up, B.CHEST, 0.3)],
			[Vector3(x, 1.33, 0), 0.074 * thick, 0.078 * thick, sleeve, _w(up)],
			[Vector3(x, 1.2, 0), 0.06 * thick, 0.064 * thick, sleeve, _w(up)],
			[Vector3(x, 1.16, 0), 0.066 * thick, 0.07 * thick, sleeve, _w(up, up + 1, 0.5)],
			[Vector3(x, 1.1, 0), 0.064 * thick, 0.066 * thick, sleeve, _w(up + 1)],
			[Vector3(x, 0.99, 0), 0.048 * bulk, 0.05 * bulk, sleeve, _w(up + 1)],
			[Vector3(x, 0.93, 0), 0.047 * bulk, 0.049 * bulk, sleeve, _w(up + 1)],
			[Vector3(x, 0.915, 0), 0.038 * girth, 0.04 * girth, sleeve, _w(up + 1)]], 14)
		g.region = "plain"
		var hand := skin_mat if helmet != "steel" or class_id.begins_with("hero") else "leather"
		var hc := s if hand != "leather" else leather
		add_hand(g, hand, Vector3(x, 0.905, 0.0), -1.0 if side == 0 else 1.0, hc, _w(B.HAND_L if side == 0 else B.HAND_R))
		if reptile:
			_claws(g, Vector3(x, 0.905, 0.0), -1.0 if side == 0 else 1.0, s, _w(B.HAND_L if side == 0 else B.HAND_R))
		g.region = "armor"
		if not goddess:
			g.tube("leather" if helmet == "steel" else "metal", [[Vector3(x, 1.01, 0), 0.055, 0.057, a.darkened(0.15), _w(up + 1)], [Vector3(x, 0.94, 0), 0.052, 0.054, a.darkened(0.15), _w(up + 1)]], 10)
		if helmet != "steel" or class_id.begins_with("hero") or look == "rok":
			g.ellipsoid("metal", Vector3(x * 1.08, 1.45, 0), Vector3(0.095 * thick, 0.07, 0.1 * thick), a, _w(up, B.CHEST, 0.35), 6, 10)

	# legs and boots
	for side in 2:
		var x := -0.115 if side == 0 else 0.115
		var th: int = B.THIGH_L if side == 0 else B.THIGH_R
		g.region = "plain" if goddess or clean else "legs"
		var leg := s if goddess else trousers
		var mat := skin_mat if goddess else "cloth"
		# baggy trousers, bloused over the boot tops
		var bag := 1.0 if goddess else 1.05 * bulk
		g.tube(mat, [
			[Vector3(x * 0.95, 0.98, 0), 0.092 * k * bulk, 0.108 * k * girth, leg, _w(th, B.HIPS, 0.6)],
			[Vector3(x, 0.86, 0), 0.108 * k * bag, 0.114 * k * bag, leg, _w(th, B.HIPS, 0.15)],
			[Vector3(x, 0.7, 0), 0.095 * k * bag, 0.1 * k * bag, leg, _w(th)],
			[Vector3(x, 0.56, 0), 0.072 * k * bag, 0.076 * k * bag, leg, _w(th)],
			[Vector3(x, 0.51, -0.006), 0.076 * k * bag, 0.082 * k * bag, leg, _w(th, th + 1, 0.5)],
			[Vector3(x, 0.45, 0.006), 0.07 * k * bag, 0.076 * k * bag, leg, _w(th + 1)],
			[Vector3(x, 0.37, 0.008), 0.079 * bag, 0.086 * bag, leg, _w(th + 1)],
			[Vector3(x, 0.31, 0.008), 0.058 * bulk, 0.064 * bulk, leg, _w(th + 1)],
			[Vector3(x, 0.09, 0), 0.046 * bulk, 0.05 * bulk, leg, _w(th + 1)]], 16)
		var foot: int = B.FOOT_L if side == 0 else B.FOOT_R
		g.region = "boots"
		if not goddess:
			g.tube("leather", [[Vector3(x, 0.325, 0.006), 0.072 * bulk, 0.08 * bulk, boot, _w(th + 1)], [Vector3(x, 0.2, 0.004), 0.064 * bulk, 0.072 * bulk, boot, _w(th + 1)], [Vector3(x, 0.07, 0), 0.068 * bulk, 0.078 * bulk, boot, _w(th + 1)]], 14)
		if reptile:
			g.ellipsoid("scales", Vector3(x, 0.07, -0.02), Vector3(0.068, 0.06, 0.095), s, _w(foot), 8, 10)
			for toe in [-1.0, 0.0, 1.0]:
				var end := Vector3(x + toe * 0.06, 0.028, -0.17 + absf(toe) * 0.035)
				g.tube("scales", [[Vector3(x + toe * 0.02, 0.055, -0.06), 0.033, 0.03, s, _w(foot)], [end, 0.02, 0.018, s.darkened(0.1), _w(foot)]], 7)
				g.tube("default", [[end, 0.012, 0.012, Color("#d8d0b4"), _w(foot)], [end + Vector3(toe * 0.012, -0.024, -0.05), 0.001, 0.001, Color("#4c4434"), _w(foot)]], 5)
			g.tube("scales", [[Vector3(x, 0.07, 0.03), 0.035, 0.035, s, _w(foot)], [Vector3(x, 0.03, 0.14), 0.006, 0.006, s.darkened(0.2), _w(foot)]], 6)
			continue
		var shoe := s if goddess else boot
		g.box("leather", Vector3(x, 0.062, -0.05), Vector3(0.138 * bulk, 0.105 * girth, 0.285 * girth), shoe, Basis.IDENTITY, 0.048, _w(foot))
		g.box("default", Vector3(x, 0.014, -0.05), Vector3(0.148 * bulk, 0.036, 0.296 * girth), Color("#181410"), Basis.IDENTITY, 0.008, _w(foot))

	if helmet == "steel" and not class_id.begins_with("hero"):
		_field_gear(g, class_id, k * girth, u)
	g.region = "cloth"
	# kit
	if class_id in ["engineer", "support", "heavy"]:
		g.box("cloth", Vector3(0, 1.28, 0.21), Vector3(0.3, 0.36, 0.16), Color("#4c4630"), Basis.IDENTITY, 0.06, chest)
		g.tube("cloth", [[Vector3(-0.17, 1.49, 0.2), 0.065, 0.065, Color("#6c6048"), chest], [Vector3(0.17, 1.49, 0.2), 0.065, 0.065, Color("#6c6048"), chest]], 10)
		g.tube("metal", [[Vector3(0.11, 1.12, 0.31), 0.045, 0.045, glow, chest], [Vector3(0.11, 1.36, 0.31), 0.045, 0.045, glow, chest]], 10)
	g.region = "metal"
	if class_id == "officer" or class_id.begins_with("hero"):
		for px in [-0.2, 0.2]:
			g.box("metal", Vector3(px, 1.515, 0), Vector3(0.1, 0.022, 0.09), t, Basis(Vector3.BACK, -signf(px) * 0.25), 0.008, chest)
	if (class_id.begins_with("hero") or class_id == "officer") and not goddess:
		g.region = "cloth"
		_cloak(g, a.darkened(0.3))
	g.region = "scales" if look in ["kharzathi", "cape"] else ("cloth" if look in ["kpa", "minhapi"] else "metal")
	_look(g, look, colors)
	return g.commit_with(Meshes.atlas_material())

## Flowing Pleiadian hair: a fall down the back and a lock before each ear.
static func _long_hair(g: Geo, hair: Color) -> void:
	var head := _w(B.HEAD)
	var chest := _w(B.CHEST)
	g.tube("cloth", [[Vector3(0, 1.79, 0.045), 0.075, 0.05, hair, head], [Vector3(0, 1.69, 0.095), 0.115, 0.05, hair, head], [Vector3(0, 1.58, 0.11), 0.125, 0.042, hair, head],
		[Vector3(0, 1.47, 0.165), 0.13, 0.03, hair, _w(B.CHEST, B.HEAD, 0.25)], [Vector3(0, 1.34, 0.185), 0.1, 0.022, hair, chest], [Vector3(0, 1.22, 0.185), 0.03, 0.01, hair, chest]], 14, 0.12)
	for px in [-1.0, 1.0]:
		g.tube("cloth", [[Vector3(px * 0.085, 1.775, -0.035), 0.022, 0.035, hair, head], [Vector3(px * 0.108, 1.69, -0.005), 0.018, 0.032, hair, head],
			[Vector3(px * 0.11, 1.59, -0.005), 0.022, 0.028, hair, head], [Vector3(px * 0.125, 1.47, -0.03), 0.018, 0.018, hair, _w(B.CHEST, B.HEAD, 0.3)], [Vector3(px * 0.12, 1.38, -0.12), 0.004, 0.005, hair, chest]], 8, 0.1)

## Broad amphibious skull with a hinged jaw, teeth, side-set slit eyes, gill
## frills and a spined crest.
static func _reptile_head(g: Geo, s: Color, a: Color) -> void:
	var head := _w(B.HEAD)
	var chest := _w(B.CHEST)
	var dark := Color(s.darkened(0.35), s.a)
	var belly := Color(s.lerp(Color("#c8c088"), 0.55), s.a)
	var bone := Color("#e4dcc0")
	g.region = "scales"
	g.tube("scales", [[Vector3(0, 1.49, 0.01), 0.1, 0.095, s, chest], [Vector3(0, 1.58, 0.02), 0.082, 0.085, s, _w(B.HEAD, B.CHEST, 0.5)], [Vector3(0, 1.66, 0.025), 0.09, 0.08, s, head]], 14)
	# skull and upper snout
	g.tube("scales", [[Vector3(0, 1.672, 0.11), 0.05, 0.04, s, head], [Vector3(0, 1.684, 0.055), 0.11, 0.07, s, head], [Vector3(0, 1.684, -0.03), 0.128, 0.062, s, head],
		[Vector3(0, 1.664, -0.105), 0.094, 0.04, s, head], [Vector3(0, 1.652, -0.18), 0.074, 0.031, s, head], [Vector3(0, 1.652, -0.225), 0.046, 0.024, s, head]], 18, 0.04)
	# lower jaw, pale beneath, with the dark seam of the mouth above it
	g.tube("scales", [[Vector3(0, 1.622, 0.05), 0.105, 0.036, belly, head], [Vector3(0, 1.608, -0.02), 0.112, 0.032, belly, head], [Vector3(0, 1.612, -0.11), 0.08, 0.022, belly, head],
		[Vector3(0, 1.618, -0.205), 0.042, 0.016, belly, head]], 18)
	g.tube("leather", [[Vector3(0, 1.632, -0.02), 0.11, 0.007, Color("#2a0c10"), head], [Vector3(0, 1.633, -0.11), 0.082, 0.006, Color("#2a0c10"), head], [Vector3(0, 1.633, -0.205), 0.042, 0.005, Color("#2a0c10"), head]], 16)
	g.ellipsoid("scales", Vector3(0, 1.585, -0.035), Vector3(0.06, 0.035, 0.07), belly, head, 6, 12)
	g.region = "plain"
	for px in [-1.0, 1.0]:
		for k in 6:
			var f := k / 5.0
			var at := Vector3(px * lerpf(0.096, 0.038, f), 1.641, lerpf(-0.055, -0.212, f))
			g.tube("default", [[at, 0.006, 0.006, bone, head], [at - Vector3(0, 0.022 - f * 0.004, 0), 0.0005, 0.0005, bone, head]], 4)
		# nostrils on top of the snout
		g.ellipsoid("default", Vector3(px * 0.022, 1.674, -0.21), Vector3(0.009, 0.006, 0.012), Color("#0c0806"), head, 4, 8)
		# raised eyes with a slit pupil under a heavy brow
		var eye := Vector3(px * 0.096, 1.716, -0.055)
		g.ellipsoid("scales", eye - Vector3(px * 0.012, 0.006, -0.004), Vector3(0.034, 0.03, 0.036), s, head, 8, 10)
		g.ellipsoid("glow", eye, Vector3(0.022, 0.02, 0.024), Color("#e8b820"), head, 8, 10)
		g.box("default", eye + Vector3(px * 0.019, 0.001, -0.011), Vector3(0.006, 0.03, 0.006), Color.BLACK, Basis(Vector3.UP, -px * 0.9), 0.0, head)
		g.tube("scales", [[eye + Vector3(-px * 0.03, 0.022, -0.03), 0.01, 0.008, dark, head], [eye + Vector3(px * 0.006, 0.03, -0.004), 0.017, 0.012, dark, head], [eye + Vector3(px * 0.012, 0.012, 0.05), 0.006, 0.005, dark, head]], 8)
		# gill frill: three spines joined by membrane
		var root := Vector3(px * 0.108, 1.66, 0.045)
		var tips := [Vector3(px * 0.21, 1.745, 0.1), Vector3(px * 0.235, 1.665, 0.125), Vector3(px * 0.195, 1.575, 0.11)]
		for tip in tips:
			g.tube("scales", [[root, 0.009, 0.009, dark, head], [tip, 0.001, 0.001, dark, head]], 5)
		for k in 2:
			var mid: Vector3 = (tips[k] + tips[k + 1]) * 0.5
			g.tube("leather", [[root, 0.006, 0.006, Color(a.lightened(0.25)), head], [root.lerp(mid, 0.55), 0.004, 0.042, Color(a.lightened(0.3)), head], [root.lerp(mid, 0.82), 0.002, 0.012, a, head]], 6)
	# crest from brow to nape
	for k in 6:
		var at := Vector3(0, 1.742 - absf(k - 1.5) * 0.008, -0.06 + k * 0.036)
		g.tube("scales", [[at, 0.012, 0.022, dark, head], [at + Vector3(0, 0.075 - k * 0.006, 0.035), 0.001, 0.001, Color(a.lightened(0.35)), head]], 5)
	for k in 4:
		var at := Vector3(0, 1.73 - k * 0.04, 0.04 + k * 0.03)
		g.tube("leather", [[at, 0.003, 0.02, a, head], [at + Vector3(0, 0.035, 0.03), 0.001, 0.006, a, head]], 5)

## Hooked claws over the fingertips and webbing between the fingers.
static func _claws(g: Geo, wrist: Vector3, side: float, skin: Color, bind: Array) -> void:
	var inward := -side
	var at := func(x: float, y: float, z: float) -> Vector3:
		return wrist + Vector3(x * inward, y, z)
	for f in 4:
		var z := -0.033 + f * 0.022
		g.tube("default", [[at.call(0.05, -0.108, z), 0.0075, 0.0075, Color("#d8d0b4"), bind], [at.call(0.062, -0.088, z), 0.004, 0.004, Color("#8c8470"), bind], [at.call(0.062, -0.07, z), 0.0005, 0.0005, Color("#3c382c"), bind]], 5)
		if f < 3:
			g.tube("leather", [[at.call(0.004, -0.085, z + 0.011), 0.004, 0.011, skin.darkened(0.2), bind], [at.call(0.014, -0.112, z + 0.011), 0.002, 0.008, skin.darkened(0.25), bind]], 5)

## A hand hanging from the wrist: palm, four fingers curled toward the inner
## side and a thumb ahead of them. `s` is +1 for the right hand.
static func add_hand(g: Geo, mat: String, wrist: Vector3, s: float, color: Color, bind: Array) -> void:
	var inward := -s
	var at := func(x: float, y: float, z: float) -> Vector3:
		return wrist + Vector3(x * inward, y, z)
	g.tube(mat, [[at.call(0.0, 0.01, 0.0), 0.03, 0.038, color, bind], [at.call(0.0, -0.02, 0.0), 0.022, 0.044, color, bind],
		[at.call(0.0, -0.075, 0.0), 0.019, 0.046, color, bind], [at.call(0.004, -0.09, 0.0), 0.013, 0.042, color, bind]], 10)
	for f in 4:
		var z := -0.033 + f * 0.022
		var reach := 1.0 if f in [1, 2] else 0.86
		g.tube(mat, [[at.call(0.002, -0.084, z), 0.0115, 0.0115, color, bind], [at.call(0.016, -0.084 - 0.036 * reach, z), 0.0105, 0.0105, color, bind],
			[at.call(0.044 * reach, -0.084 - 0.038 * reach, z), 0.0098, 0.0098, color, bind], [at.call(0.055 * reach, -0.1, z), 0.008, 0.008, color.darkened(0.06), bind]], 6)
	g.tube(mat, [[at.call(0.008, -0.018, -0.032), 0.018, 0.018, color, bind], [at.call(0.028, -0.05, -0.052), 0.0125, 0.0125, color, bind],
		[at.call(0.046, -0.078, -0.052), 0.0095, 0.0095, color, bind]], 6)

## Load-bearing webbing: shoulder straps, chest pouches, pack, bedroll, spade.
static func _field_gear(g: Geo, class_id: String, k: float, u: Color) -> void:
	var web := u.lerp(Color("#8c7c54"), 0.6)
	var chest := _w(B.CHEST)
	var hips := _w(B.HIPS)
	var spine := _w(B.SPINE)
	g.region = "cloth"
	for px in [-0.12, 0.12]:
		g.tube("cloth", [[Vector3(px * 0.9, 1.04, -0.14 * k), 0.026, 0.008, web, spine], [Vector3(px, 1.23, -0.18 * k), 0.028, 0.008, web, _w(B.SPINE, B.CHEST, 0.6)],
			[Vector3(px, 1.4, -0.168 * k), 0.028, 0.008, web, chest], [Vector3(px * 1.05, 1.515, -0.08), 0.028, 0.008, web, chest], [Vector3(px * 1.05, 1.525, 0.05), 0.028, 0.008, web, chest],
			[Vector3(px, 1.4, 0.152 * k), 0.028, 0.008, web, chest], [Vector3(px * 0.9, 1.06, 0.135 * k), 0.026, 0.008, web, spine]], 6)
	g.region = "pouch"
	if class_id != "marksman":
		for px in [-0.105, 0.0, 0.105]:
			g.box("cloth", Vector3(px, 1.17, -0.168 * k), Vector3(0.09, 0.135, 0.07), web.darkened(0.08), Basis.IDENTITY, 0.022, spine)
	else:
		for i in 6:
			g.box("cloth", Vector3(-0.13 + i * 0.052, 1.33 - i * 0.035, -0.17 * k), Vector3(0.04, 0.075, 0.04), web, Basis(Vector3.BACK, 0.6), 0.012, chest)
	if class_id in ["rifleman", "marksman", "officer", "special"]:
		# loaded field pack: body, flap, two pockets, rolled blanket and mess tin
		g.box("cloth", Vector3(0, 1.23, 0.222 * k), Vector3(0.34, 0.34, 0.16), web.darkened(0.15), Basis.IDENTITY, 0.065, chest)
		g.box("cloth", Vector3(0, 1.36, 0.232 * k), Vector3(0.35, 0.1, 0.175), web.darkened(0.05), Basis.IDENTITY, 0.035, chest)
		for px in [-0.085, 0.085]:
			g.box("cloth", Vector3(px, 1.15, 0.31 * k), Vector3(0.13, 0.14, 0.055), web.darkened(0.22), Basis.IDENTITY, 0.025, chest)
			g.box("leather", Vector3(px, 1.3, 0.323 * k), Vector3(0.024, 0.2, 0.012), Color("#3a2a18"), Basis.IDENTITY, 0.0, chest)
		g.tube("cloth", [[Vector3(-0.23, 1.45, 0.215 * k), 0.066, 0.066, Color("#6c6448"), chest], [Vector3(0.23, 1.45, 0.215 * k), 0.066, 0.066, Color("#6c6448"), chest]], 12)
		for px in [-0.13, 0.13]:
			g.tube("leather", [[Vector3(px, 1.45, 0.215 * k), 0.07, 0.07, Color("#3a2a18"), chest], [Vector3(px + 0.022, 1.45, 0.215 * k), 0.07, 0.07, Color("#3a2a18"), chest]], 12)
	for px in [-1.0, 1.0]:
		g.box("cloth", Vector3(px * 0.175 * k, 0.975, 0.075), Vector3(0.085, 0.13, 0.11), web.darkened(0.2), Basis.IDENTITY, 0.028, hips)
	g.region = "metal"
	g.tube("wood", [[Vector3(-0.15 * k, 1.02, 0.155), 0.016, 0.016, Color("#6c4c2c"), hips], [Vector3(-0.17 * k, 0.76, 0.17), 0.016, 0.016, Color("#6c4c2c"), hips]], 6)
	g.box("metal", Vector3(-0.172 * k, 0.72, 0.175), Vector3(0.12, 0.17, 0.035), Color("#3c4028"), Basis.IDENTITY, 0.015, hips)

## A draped cloak hanging from the shoulders to the calves.
static func _cloak(g: Geo, c: Color) -> void:
	var rows := [[1.49, 0.17, 0.13, B.CHEST], [1.28, 0.22, 0.19, B.CHEST], [1.02, 0.24, 0.2, B.HIPS], [0.72, 0.28, 0.23, B.HIPS], [0.4, 0.32, 0.26, B.HIPS]]
	for px in [-1.0, -0.5, 0.0, 0.5]:
		for i in rows.size() - 1:
			var p := func(row: Array, f: float) -> Vector3:
				return Vector3(f * row[1], row[0], row[2] + sin(f * 9.0) * 0.015)
			var a: Vector3 = p.call(rows[i], px)
			var b: Vector3 = p.call(rows[i], px + 0.5)
			var d: Vector3 = p.call(rows[i + 1], px)
			var e: Vector3 = p.call(rows[i + 1], px + 0.5)
			for n in [Vector3.BACK, Vector3.FORWARD]:
				var off: Vector3 = n * 0.006
				var col := c if n == Vector3.BACK else c.darkened(0.3)
				g._grid("cloth", [[[a + off, n, col, _w(rows[i][3])], [b + off, n, col, _w(rows[i][3])]],
					[[d + off, n, col, _w(rows[i + 1][3])], [e + off, n, col, _w(rows[i + 1][3])]]])

static func _headgear(g: Geo, helmet: String, class_id: String, u: Color, a: Color, t: Color, glow: Color) -> void:
	var head := _w(B.HEAD)
	match helmet:
		"steel":
			if class_id == "officer":
				g.tube("cloth", [[Vector3(0, 1.755, 0.005), 0.108, 0.118, u, head], [Vector3(0, 1.8, 0), 0.14, 0.148, u, head], [Vector3(0, 1.83, 0.01), 0.13, 0.14, u.lightened(0.05), head]], 16)
				g.tube("cloth", [[Vector3(0, 1.758, 0.005), 0.111, 0.121, a, head], [Vector3(0, 1.782, 0.003), 0.122, 0.131, a, head]], 16)
				g.box("leather", Vector3(0, 1.752, -0.135), Vector3(0.15, 0.012, 0.07), Color("#141008"), Basis(Vector3.RIGHT, -0.25), 0.004, head)
			else:
				var shell := u.lightened(0.04)
				# deep pot with a flared brim, a liner band and netting cord
				g.tube("paint", [[Vector3(0, 1.744, 0.012), 0.156, 0.176, shell.darkened(0.25), head], [Vector3(0, 1.766, 0.01), 0.139, 0.155, shell, head],
					[Vector3(0, 1.822, 0.008), 0.132, 0.146, shell, head], [Vector3(0, 1.872, 0.008), 0.108, 0.12, shell, head], [Vector3(0, 1.900, 0.008), 0.062, 0.07, shell, head], [Vector3(0, 1.910, 0.008), 0.01, 0.01, shell, head]], 22)
				g.tube("cloth", [[Vector3(0, 1.780, 0.009), 0.14, 0.156, u.darkened(0.35), head], [Vector3(0, 1.800, 0.009), 0.138, 0.153, u.darkened(0.35), head]], 22)
			_star(g, Vector3(0, 1.837, -0.146), 0.024, Color("#d81818") if t != Color("#9b7bd4") else t)
		"crest":
			if class_id not in ["heavy", "special"]:
				# an open circlet with a crystal and swept temple wings
				g.tube("metal", [[Vector3(0, 1.744, 0.006), 0.104, 0.114, t, head], [Vector3(0, 1.758, 0.006), 0.104, 0.114, t, head]], 24)
				g.ellipsoid("glow", Vector3(0, 1.754, -0.112), Vector3(0.014, 0.022, 0.008), glow, head, 5, 8)
				for px in [-1.0, 1.0]:
					g.tube("metal", [[Vector3(px * 0.105, 1.752, -0.02), 0.004, 0.02, t, head], [Vector3(px * 0.13, 1.8, 0.06), 0.003, 0.014, a.lightened(0.3), head], [Vector3(px * 0.125, 1.86, 0.14), 0.001, 0.002, t, head]], 8)
				return
			g.tube("metal", [[Vector3(0, 1.73, 0.02), 0.112, 0.122, a, head], [Vector3(0, 1.8, 0.012), 0.11, 0.12, a.lightened(0.2), head], [Vector3(0, 1.85, 0.01), 0.055, 0.075, a, head], [Vector3(0, 1.862, 0.01), 0.008, 0.01, a, head]], 18)
			g.tube("metal", [[Vector3(0, 1.82, -0.1), 0.012, 0.012, t, head], [Vector3(0, 1.91, -0.02), 0.014, 0.04, t, head], [Vector3(0, 1.88, 0.11), 0.012, 0.03, t, head], [Vector3(0, 1.73, 0.17), 0.006, 0.01, t, head]], 8)
			g.ellipsoid("glow", Vector3(0, 1.775, -0.11), Vector3(0.018, 0.022, 0.01), glow, head, 5, 8)
		"nemes":
			g.tube("cloth", [[Vector3(0, 1.73, 0.012), 0.11, 0.122, t, head], [Vector3(0, 1.8, 0.01), 0.115, 0.122, t, head], [Vector3(0, 1.845, 0.01), 0.07, 0.085, t, head], [Vector3(0, 1.86, 0.01), 0.008, 0.008, t, head]], 16)
			for px in [-1.0, 1.0]:
				for i in 7:
					var y := 1.76 - i * 0.035
					g.box("cloth", Vector3(px * (0.108 + i * 0.006), y, 0.015), Vector3(0.035, 0.032, 0.12), t if i % 2 == 0 else a.darkened(0.55), Basis(Vector3.BACK, px * 0.16), 0.008, head if i < 4 else _w(B.CHEST))
			g.ellipsoid("glow", Vector3(0, 1.78, -0.12), Vector3(0.016, 0.028, 0.012), glow, head, 5, 8)
		"atef":
			var white := Color("#f4f0e4")
			g.tube("metal", [[Vector3(0, 1.775, 0.01), 0.108, 0.118, t, head], [Vector3(0, 1.81, 0.01), 0.098, 0.108, t, head]], 16)
			g.tube("plaster", [[Vector3(0, 1.8, 0.015), 0.075, 0.075, white, head], [Vector3(0, 1.93, 0.015), 0.068, 0.068, white, head], [Vector3(0, 2.05, 0.015), 0.035, 0.035, white, head], [Vector3(0, 2.09, 0.015), 0.045, 0.045, white, head], [Vector3(0, 2.11, 0.015), 0.01, 0.01, white, head]], 14)
			for px in [-1.0, 1.0]:
				g.tube("metal", [[Vector3(px * 0.085, 1.8, 0.02), 0.028, 0.01, t, head], [Vector3(px * 0.135, 1.93, 0.02), 0.04, 0.01, t, head], [Vector3(px * 0.12, 2.07, 0.02), 0.022, 0.008, Color("#2090a0"), head], [Vector3(px * 0.095, 2.11, 0.02), 0.004, 0.004, t, head]], 8)
			g.ellipsoid("glow", Vector3(0, 1.79, -0.11), Vector3(0.016, 0.022, 0.012), Color("#ff7030"), head, 5, 8)
		"reptile":
			g.tube("metal", [[Vector3(-0.115, 1.7, 0.045), 0.012, 0.02, a, head], [Vector3(-0.07, 1.74, 0.075), 0.014, 0.03, a.lightened(0.15), head],
				[Vector3(0.07, 1.74, 0.075), 0.014, 0.03, a.lightened(0.15), head], [Vector3(0.115, 1.7, 0.045), 0.012, 0.02, a, head]], 8)
			if class_id in ["officer", "special", "heavy"] or class_id.begins_with("hero"):
				for px in [-1.0, 1.0]:
					g.tube("metal", [[Vector3(px * 0.09, 1.735, 0.03), 0.022, 0.022, t.darkened(0.2), head], [Vector3(px * 0.16, 1.81, 0.12), 0.013, 0.013, t.darkened(0.3), head], [Vector3(px * 0.17, 1.83, 0.22), 0.002, 0.002, t, head]], 7)

static func _star(g: Geo, c: Vector3, r: float, color: Color) -> void:
	for i in 5:
		var ang := TAU * i / 5.0
		var tip := c + Vector3(sin(ang), cos(ang), -0.002) * r
		g.tube("glow", [[c, r * 0.3, 0.003, color, _w(B.HEAD)], [tip, 0.001, 0.001, color, _w(B.HEAD)]], 4)

## Faction and hero silhouettes, so sides read apart at a distance.
static func _look(g: Geo, look: String, colors: Dictionary) -> void:
	var u := Color(colors.uniform)
	var a := Color(colors.armor)
	var s := Color(colors.skin)
	var t := Color(colors.accent)
	var glow := Color(colors.glow)
	var chest := _w(B.CHEST)
	var hips := _w(B.HIPS)
	match look:
		"kpa":
			# greatcoat skirt, red collar tabs and a shoulder strap
			g.tube("cloth", [[Vector3(0, 1.02, 0), 0.172, 0.128, u, hips], [Vector3(0, 0.86, 0), 0.215, 0.16, u, hips], [Vector3(0, 0.68, 0), 0.232, 0.172, u.darkened(0.1), hips]], 16)
			for px in [-0.05, 0.05]:
				g.box("cloth", Vector3(px, 1.485, -0.1), Vector3(0.055, 0.035, 0.018), a.lightened(0.1), Basis(Vector3.BACK, px * 6.0), 0.004, chest)
			g.box("leather", Vector3(-0.005, 1.25, -0.165), Vector3(0.042, 0.52, 0.016), Color("#4a2c18"), Basis(Vector3.BACK, 0.62), 0.005, chest)
		"rok":
			g.tube("default", [[Vector3(0.13, 1.4, 0.18), 0.007, 0.007, Color("#202020"), chest], [Vector3(0.14, 2.14, 0.22), 0.004, 0.004, Color("#202020"), chest]], 6)
			g.ellipsoid("glow", Vector3(0.14, 2.15, 0.22), Vector3.ONE * 0.022, glow, chest, 4, 6)
			g.box("metal", Vector3(0, 1.28, 0.17), Vector3(0.24, 0.26, 0.09), a.darkened(0.2), Basis.IDENTITY, 0.03, chest)
		"pleiadian":
			for px in [-1.0, 1.0]:
				g.tube("metal", [[Vector3(px * 0.21, 1.48, 0.02), 0.045, 0.02, glow.lightened(0.45), chest], [Vector3(px * 0.33, 1.66, 0.08), 0.003, 0.003, glow, chest]], 6)
				g.tube("metal", [[Vector3(px * 0.11, 1.45, -0.135), 0.008, 0.008, t, chest], [Vector3(0, 1.29, -0.17), 0.008, 0.008, t, chest]], 6)
			g.ellipsoid("glow", Vector3(0, 1.3, -0.17), Vector3(0.03, 0.04, 0.015), glow, chest, 6, 8)
			# gold trim at the collar, cuffs, belt and boot tops
			g.tube("metal", [[Vector3(0, 1.556, 0.008), 0.079, 0.081, t, chest], [Vector3(0, 1.578, 0.008), 0.078, 0.08, t, chest]], 18)
			g.tube("metal", [[Vector3(0, 1.052, 0), 0.182, 0.132, t, hips], [Vector3(0, 1.068, 0), 0.178, 0.128, t, hips]], 20)
			for side in 2:
				var x := -0.235 if side == 0 else 0.235
				var fore := _w(B.FARM_L if side == 0 else B.FARM_R)
				g.tube("metal", [[Vector3(x, 0.952, 0), 0.052, 0.054, t, fore], [Vector3(x, 0.932, 0), 0.052, 0.054, t, fore]], 14)
				var leg_x := -0.115 if side == 0 else 0.115
				var shin := _w(B.SHIN_L if side == 0 else B.SHIN_R)
				g.tube("metal", [[Vector3(leg_x, 0.34, 0.006), 0.078, 0.086, t, shin], [Vector3(leg_x, 0.315, 0.006), 0.077, 0.085, t, shin]], 16)
		"minhapi":
			var linen := Color("#f0ece0")
			g.tube("cloth", [[Vector3(0, 1.03, 0), 0.17, 0.125, linen, hips], [Vector3(0, 0.82, 0), 0.215, 0.158, linen, hips], [Vector3(0, 0.66, 0), 0.228, 0.168, linen.darkened(0.08), hips]], 18)
			g.box("cloth", Vector3(0, 0.82, -0.172), Vector3(0.11, 0.38, 0.016), t, Basis(Vector3.RIGHT, 0.12), 0.004, hips)
			g.tube("metal", [[Vector3(0, 1.525, -0.005), 0.085, 0.078, t, chest], [Vector3(0, 1.47, -0.012), 0.175, 0.122, t, chest], [Vector3(0, 1.425, -0.016), 0.212, 0.15, Color("#2090a0"), chest]], 18)
			if colors.skin == "#1e8a62":
				_goddess(g, s, t)
		"kharzathi":
			for k in 6:
				var f := k / 5.0
				var at := Vector3(0, lerpf(0.9, 0.33, f), lerpf(0.24, 0.86, f))
				g.tube("leather", [[at, 0.006, 0.05 * (1.0 - f * 0.6), a.lightened(0.15), _w(B.TAIL)], [at + Vector3(0, 0.12 * (1.0 - f * 0.55), 0.06), 0.001, 0.004, a.lightened(0.35), _w(B.TAIL)]], 5)
			g.tube("scales", [[Vector3(0, 0.96, 0.08), 0.085, 0.085, s, hips], [Vector3(0, 0.8, 0.3), 0.07, 0.07, s, _w(B.TAIL, B.HIPS, 0.4)], [Vector3(0, 0.55, 0.52), 0.048, 0.048, s.darkened(0.1), _w(B.TAIL)], [Vector3(0, 0.36, 0.74), 0.028, 0.028, s.darkened(0.15), _w(B.TAIL)], [Vector3(0, 0.3, 0.98), 0.004, 0.004, s.darkened(0.2), _w(B.TAIL)]], 10)
			for i in 4:
				g.tube("metal", [[Vector3(0, 1.44 - i * 0.11, 0.12), 0.012, 0.035, a.lightened(0.25), chest if i < 2 else _w(B.SPINE)], [Vector3(0, 1.52 - i * 0.11, 0.23), 0.002, 0.002, a.lightened(0.4), chest if i < 2 else _w(B.SPINE)]], 6)
		"shield":
			var on := _w(B.FARM_L)
			for spec in [[0.34, 0.0, t], [0.25, 0.018, a.darkened(0.2)], [0.1, 0.04, t]]:
				g.tube("metal", [[Vector3(-0.3, 1.02, -spec[1]), spec[0] * 0.02 + 0.03, spec[0], spec[2], on], [Vector3(-0.33, 1.02, -spec[1]), spec[0] * 0.02 + 0.02, spec[0] * 0.97, spec[2], on]], 20)
			g.ellipsoid("glow", Vector3(-0.34, 1.02, 0), Vector3(0.03, 0.07, 0.07), glow, on, 6, 10)
		"cape":
			_look(g, "kharzathi", colors)

## Min-Hapi: long black hair, Wesekh collar, white linen and five arms here;
## with the two animated arms she has exactly seven.
static func _goddess(g: Geo, skin: Color, gold: Color) -> void:
	var hair := Color("#0c0a0a")
	var head := _w(B.HEAD)
	var chest := _w(B.CHEST)
	g.tube("cloth", [[Vector3(0, 1.79, 0.05), 0.09, 0.07, hair, head], [Vector3(0, 1.66, 0.085), 0.135, 0.06, hair, head], [Vector3(0, 1.45, 0.14), 0.14, 0.04, hair, chest], [Vector3(0, 1.14, 0.16), 0.1, 0.028, hair, _w(B.SPINE)], [Vector3(0, 0.98, 0.17), 0.02, 0.01, hair, _w(B.SPINE)]], 14)
	for px in [-1.0, 1.0]:
		g.tube("cloth", [[Vector3(px * 0.095, 1.75, -0.02), 0.022, 0.03, hair, head], [Vector3(px * 0.115, 1.58, -0.04), 0.026, 0.024, hair, head], [Vector3(px * 0.12, 1.4, -0.13), 0.012, 0.01, hair, chest]], 8)
	g.tube("cloth", [[Vector3(0, 1.2, -0.005), 0.175, 0.132, Color("#f4f0e4"), _w(B.SPINE)], [Vector3(0, 1.4, -0.012), 0.21, 0.148, Color("#f4f0e4"), chest]], 18)
	for spec in [[-1, 38.0], [1, 38.0], [-1, -8.0], [1, -8.0], [0, 90.0]]:
		var side: int = spec[0]
		var ang := deg_to_rad(spec[1])
		var dir := Vector3(cos(ang) * side, sin(ang), 0)
		var root := Vector3(0.17 * side, 1.36 if side else 1.45, 0.13)
		var bend := Vector3(0, 0.1, -0.06) if side else Vector3(0.12, 0, 0)
		var elbow := root + dir * 0.34
		var wrist := elbow + (dir * 0.6 + bend).normalized() * 0.3
		if not side:
			wrist = Vector3(0.0, 2.36, 0.12)
			elbow = Vector3(0.2, 1.93, 0.18)
		g.tube("skin", [[root, 0.052, 0.052, skin, chest], [elbow, 0.036, 0.036, skin, chest], [wrist, 0.024, 0.024, skin, chest]], 8)
		g.ellipsoid("metal", root.lerp(elbow, 0.6), Vector3.ONE * 0.05, gold, chest, 5, 8)
		g.ellipsoid("metal", elbow.lerp(wrist, 0.82), Vector3.ONE * 0.034, gold, chest, 5, 8)
		g.ellipsoid("skin", wrist + (wrist - elbow).normalized() * 0.04, Vector3(0.032, 0.045, 0.02), skin, chest, 6, 8)

# ------------------------------------------------------------------ abstract

## A square-ish rod from a to b, `ra` and `rb` wide, riding one bone.
static func _rod_(g: Geo, a: Vector3, b: Vector3, ra: float, rb: float, color: Color, bone: int, sides := 4) -> void:
	g.tube("default", [[a, 0.001, 0.001, color, _w(bone)], [a, ra, ra, color, _w(bone)], [b, rb, rb, color, _w(bone)], [b, 0.001, 0.001, color, _w(bone)]], sides)

static func _solid_(g: Geo, centre: Vector3, radii: Vector3, color: Color, bone: int, lat := 2, lon := 4, mat := "default") -> void:
	g.ellipsoid(mat, centre, radii, color, _w(bone), lat, lon)

## The soldier as a composition of solids. Head shape names the people, body
## colour the side, and the shape carried on the back the duty.
static func _build_abstract(colors: Dictionary, helmet: String, class_id: String, look: String) -> ArrayMesh:
	var g := Geo.new()
	g.skinned = true
	g.exact = true
	var goddess := look == "minhapi" and helmet == "atef"
	var side: Color = Meshes.SIGNATURE.get(look, Meshes.abstract_color(Color(colors.uniform)))
	var skin := Color("#1e8a62") if goddess else (Color("#38b048") if helmet == "reptile" else Color("#f0c49c"))
	var ink := Color("#1c1c28")
	var paper := Color("#f4f0e0")
	var gold := Color("#f4b820")
	var accent := Color(colors.accent)
	var hero := class_id.begins_with("hero")
	var wide := 1.18 if class_id in ["heavy", "special"] else 1.0
	var field := DB.front() and not goddess
	if field:
		wide *= 1.12
	var slim := 0.8 if goddess or look == "pleiadian" else 1.0
	var trunk := skin if goddess else side
	if DB.front() and not goddess:
		# fatigues in army drab; the side colour stays bright on the helmet
		trunk = side.lerp(Color("#55543f"), 0.74)
		ink = Color("#2c2c28")

	# chest: an inverted wedge; hips: a smaller block in ink
	g.tube("default", [[Vector3(0, 1.04, 0), 0.001, 0.001, trunk, _w(B.SPINE)], [Vector3(0, 1.04, 0), 0.14 * wide * slim, 0.11 * slim, trunk, _w(B.SPINE)],
		[Vector3(0, 1.48, 0), 0.34 * wide * slim, 0.19 * slim, trunk, _w(B.CHEST)], [Vector3(0, 1.55, 0), 0.001, 0.001, trunk, _w(B.CHEST)]], 4)
	g.tube("default", [[Vector3(0, 0.84, 0), 0.001, 0.001, ink, _w(B.HIPS)], [Vector3(0, 0.86, 0), 0.17 * slim, 0.12, ink, _w(B.HIPS)],
		[Vector3(0, 1.06, 0), 0.2 * slim, 0.13, ink, _w(B.HIPS)], [Vector3(0, 1.08, 0), 0.001, 0.001, ink, _w(B.HIPS)]], 4)
	g.box("default", Vector3(0, 1.3, -0.17 * slim), Vector3(0.11, 0.11, 0.03), paper if not goddess else gold, Basis(Vector3.BACK, PI * 0.25), 0.0, _w(B.CHEST))
	_rod_(g, Vector3(0, 1.5, 0), Vector3(0, 1.62, 0), 0.055, 0.05, skin, B.CHEST)

	var head := Vector3(0, 1.73, 0)
	if goddess:
		_solid_(g, head, Vector3(0.11, 0.135, 0.11), skin, B.HEAD, 4, 8)
	else:
		match look:
			"kpa":
				g.box("default", head, Vector3(0.22, 0.22, 0.22), skin, Basis.IDENTITY, 0.0, _w(B.HEAD))
				if not (DB.front()):
					g.box("default", head + Vector3(0, 0.14, 0), Vector3(0.28, 0.08, 0.28), side, Basis.IDENTITY, 0.0, _w(B.HEAD))
			"rok":
				_solid_(g, head, Vector3(0.12, 0.13, 0.12), skin, B.HEAD, 4, 8)
				if not (DB.front()):
					_solid_(g, head + Vector3(0, 0.09, 0), Vector3(0.17, 0.1, 0.17), side, B.HEAD, 3, 8)
			"pleiadian":
				_solid_(g, head + Vector3(0, 0.03, 0), Vector3(0.11, 0.21, 0.11), paper, B.HEAD)
				_solid_(g, head + Vector3(0, 0.32, 0), Vector3(0.05, 0.08, 0.05), gold, B.HEAD)
			"minhapi":
				_rod_(g, head + Vector3(0, -0.12, 0), head + Vector3(0, 0.2, 0), 0.17, 0.005, gold, B.HEAD)
			_:
				_rod_(g, head + Vector3(0, 0, 0.1), head + Vector3(0, -0.03, -0.24), 0.15, 0.01, skin, B.HEAD, 3)
				for k in 3:
					_rod_(g, head + Vector3((k - 1) * 0.07, 0.05, 0.05), head + Vector3((k - 1) * 0.14, 0.27, 0.12), 0.035, 0.002, side, B.HEAD, 3)
		for px in [-0.05, 0.05]:
			g.box("glow", head + Vector3(px, 0.02, -0.122), Vector3(0.036, 0.03, 0.01), Color("#ffd020") if helmet == "reptile" else ink, Basis.IDENTITY, 0.0, _w(B.HEAD))

	for i in 2:
		var x := -0.235 if i == 0 else 0.235
		var up: int = B.UARM_L if i == 0 else B.UARM_R
		var sleeve := skin if goddess else (trunk if field else side).darkened(0.12)
		_solid_(g, Vector3(x, 1.44, 0), Vector3(0.1, 0.1, 0.1) * slim, trunk.darkened(0.25) if not goddess else gold, up)
		_rod_(g, Vector3(x, 1.45, 0), Vector3(x, 1.16, 0), 0.085 * wide * slim, 0.055 * slim, sleeve, up)
		_rod_(g, Vector3(x, 1.16, 0), Vector3(x, 0.93, 0), 0.07 * slim, 0.045 * slim, sleeve.lightened(0.12), up + 1)
		g.box("default", Vector3(x, 0.87, 0), Vector3(0.085, 0.1, 0.085) * slim, skin, Basis(Vector3.UP, 0.7), 0.0, _w(B.HAND_L if i == 0 else B.HAND_R))
		var lx := -0.115 if i == 0 else 0.115
		var th: int = B.THIGH_L if i == 0 else B.THIGH_R
		var leg := skin if goddess else ink.lerp(trunk if field else side, 0.55 if field else 0.35)
		_rod_(g, Vector3(lx, 0.98, 0), Vector3(lx, 0.5, 0), 0.12 * wide * slim, 0.065 * slim, leg, th)
		_rod_(g, Vector3(lx, 0.5, 0), Vector3(lx, 0.09, 0), 0.085 * slim, 0.05 * slim, leg.lightened(0.08), th + 1)
		g.box("default", Vector3(lx, 0.05, -0.06), Vector3(0.14, 0.1, 0.3) * Vector3(slim, 1.0, slim), ink, Basis.IDENTITY, 0.0, _w(B.FOOT_L if i == 0 else B.FOOT_R))

	if helmet == "reptile":
		_rod_(g, Vector3(0, 0.95, 0.08), Vector3(0, 0.5, 0.6), 0.1, 0.05, skin, B.TAIL, 3)
		_rod_(g, Vector3(0, 0.5, 0.6), Vector3(0, 0.3, 1.0), 0.05, 0.002, side, B.TAIL, 3)

	if field:
		_field_armor(g, side, trunk, ink, helmet == "reptile", look, wide)
	if goddess:
		_abstract_goddess(g, skin, gold, ink, paper)
	else:
		var back := Vector3(0, 1.3, 0.27)
		var mark: Color = gold if class_id == "officer" or hero else accent
		match class_id:
			"heavy", "special":
				g.box("default", back, Vector3(0.34, 0.34, 0.2), mark, Basis.IDENTITY, 0.0, _w(B.CHEST))
			"engineer":
				_rod_(g, back + Vector3(-0.2, 0, 0), back + Vector3(0.2, 0, 0), 0.11, 0.11, mark, B.CHEST, 8)
			"support":
				_solid_(g, back, Vector3(0.17, 0.17, 0.11), mark, B.CHEST, 4, 8)
			"marksman":
				_rod_(g, back + Vector3(0.12, -0.2, 0), back + Vector3(0.18, 0.95, 0.05), 0.02, 0.004, mark, B.CHEST)
			"officer":
				_solid_(g, head + Vector3(0, 0.38, 0), Vector3(0.09, 0.09, 0.09), mark, B.HEAD)
			_:
				_rod_(g, back + Vector3(0, -0.14, 0), back + Vector3(0, 0.2, 0), 0.16, 0.003, mark, B.CHEST, 3)
		if hero:
			# a great triangular cloak
			g.tube("default", [[Vector3(0, 1.5, 0.17), 0.001, 0.001, mark, _w(B.CHEST)], [Vector3(0, 1.48, 0.19), 0.24, 0.02, side.darkened(0.3), _w(B.CHEST)],
				[Vector3(0, 0.3, 0.45), 0.5, 0.02, side.darkened(0.45), _w(B.HIPS)]], 4)
	return g.commit_with(Meshes.atlas_material())

## Frontline armour over the solids: a helmet with a dark visor, plate across
## the chest and back, shoulder and knee guards, and kit on the belt. The side's
## colour is on the helmet band, the shoulders and a chest flash.
static func _field_armor(g: Geo, side: Color, trunk: Color, ink: Color, reptile: bool, look: String, wide: float) -> void:
	var plate := trunk.lightened(0.18)
	var head := Vector3(0, 1.73, 0)
	var chest := _w(B.CHEST)
	var hips := _w(B.HIPS)
	if not reptile:
		var shell := plate if look != "pleiadian" else Color("#e4e6ea")
		g.tube("default", [[head + Vector3(0, 0.01, 0.01), 0.175, 0.19, shell.darkened(0.2), _w(B.HEAD)], [head + Vector3(0, 0.1, 0.01), 0.16, 0.175, shell, _w(B.HEAD)],
			[head + Vector3(0, 0.19, 0.01), 0.09, 0.1, shell, _w(B.HEAD)], [head + Vector3(0, 0.21, 0.01), 0.001, 0.001, shell, _w(B.HEAD)]], 8)
		g.tube("default", [[head + Vector3(0, 0.055, 0.01), 0.176, 0.192, side, _w(B.HEAD)], [head + Vector3(0, 0.09, 0.01), 0.17, 0.186, side, _w(B.HEAD)]], 8)
		g.box("default", head + Vector3(0, 0.005, -0.135), Vector3(0.21, 0.055, 0.04), ink, Basis.IDENTITY, 0.0, _w(B.HEAD))
	g.box("default", Vector3(0, 1.32, -0.17), Vector3(0.36 * wide, 0.26, 0.07), plate, Basis(Vector3.RIGHT, -0.08), 0.0, chest)
	g.box("default", Vector3(0.09, 1.38, -0.212), Vector3(0.09, 0.07, 0.012), side, Basis.IDENTITY, 0.0, chest)
	g.box("default", Vector3(0, 1.31, 0.165), Vector3(0.38 * wide, 0.32, 0.07), plate.darkened(0.15), Basis.IDENTITY, 0.0, chest)
	g.box("default", Vector3(0, 1.04, 0), Vector3(0.42, 0.075, 0.28), ink, Basis.IDENTITY, 0.0, hips)
	for x in [-0.14, -0.045, 0.14]:
		g.box("default", Vector3(x, 0.97, -0.155), Vector3(0.08, 0.11, 0.07), trunk.darkened(0.25), Basis.IDENTITY, 0.0, hips)
	for i in 2:
		var x := -0.29 * wide if i == 0 else 0.29 * wide
		var up: int = B.UARM_L if i == 0 else B.UARM_R
		g.ellipsoid("default", Vector3(x * 0.92, 1.47, 0), Vector3(0.13, 0.09, 0.14), side, _w(up, B.CHEST, 0.35), 3, 8)
		var lx := -0.115 if i == 0 else 0.115
		var shin: int = B.SHIN_L if i == 0 else B.SHIN_R
		g.box("default", Vector3(lx, 0.5, -0.085), Vector3(0.12, 0.13, 0.06), plate, Basis.IDENTITY, 0.0, _w(shin))
		g.box("default", Vector3(lx, 0.17, 0), Vector3(0.14, 0.2, 0.16), ink, Basis.IDENTITY, 0.0, _w(shin))

## Min-Hapi in solids: emerald skin, long black hair, golden eyes lined in
## black, the Atef crown, white linen, the gold Wesekh collar with turquoise
## and lapis, bracelets, and five arms here to make seven with the living two.
static func _abstract_goddess(g: Geo, skin: Color, gold: Color, ink: Color, paper: Color) -> void:
	var head := _w(B.HEAD)
	var chest := _w(B.CHEST)
	var turquoise := Color("#20c0c0")
	var lapis := Color("#1c3cac")
	g.tube("default", [[Vector3(0, 1.06, 0), 0.13, 0.11, paper, _w(B.HIPS)], [Vector3(0, 0.72, 0), 0.26, 0.19, paper, _w(B.HIPS)], [Vector3(0, 0.3, 0), 0.19, 0.14, paper, _w(B.HIPS)]], 6)
	g.tube("default", [[Vector3(0, 1.3, 0), 0.24, 0.16, paper, chest], [Vector3(0, 1.08, 0), 0.14, 0.11, paper, chest]], 6)
	g.tube("default", [[Vector3(0, 1.54, -0.01), 0.07, 0.07, gold, chest], [Vector3(0, 1.45, -0.02), 0.27, 0.18, gold, chest], [Vector3(0, 1.42, -0.02), 0.28, 0.19, turquoise, chest]], 10)
	for k in 5:
		g.ellipsoid("default", Vector3((k - 2) * 0.09, 1.43 - absf(k - 2) * -0.012, -0.21), Vector3(0.025, 0.035, 0.02), lapis if k % 2 == 0 else turquoise, chest, 2, 4)
	# long black hair
	g.tube("default", [[Vector3(0, 1.84, 0.04), 0.13, 0.08, ink, head], [Vector3(0, 1.62, 0.11), 0.17, 0.06, ink, head], [Vector3(0, 1.18, 0.21), 0.14, 0.03, ink, chest], [Vector3(0, 0.98, 0.21), 0.001, 0.001, ink, chest]], 4)
	for px in [-1.0, 1.0]:
		g.box("glow", Vector3(px * 0.045, 1.745, -0.112), Vector3(0.05, 0.03, 0.01), Color("#ffc820"), Basis.IDENTITY, 0.0, head)
		g.box("glow", Vector3(px * 0.075, 1.752, -0.108), Vector3(0.06, 0.012, 0.012), ink, Basis(Vector3.BACK, px * 0.35), 0.0, head)
		# crown plumes
		_rod_(g, Vector3(px * 0.09, 1.84, 0), Vector3(px * 0.16, 2.2, 0), 0.04, 0.008, gold, B.HEAD)
	_rod_(g, Vector3(0, 1.83, 0), Vector3(0, 2.18, 0), 0.085, 0.035, paper, B.HEAD, 6)
	_solid_(g, Vector3(0, 2.21, 0), Vector3(0.045, 0.05, 0.045), paper, B.HEAD)
	g.tube("default", [[Vector3(0, 1.82, 0), 0.125, 0.125, gold, head], [Vector3(0, 1.86, 0), 0.11, 0.11, gold, head]], 8)
	# five more arms, fanned: two pairs and one rising behind
	for spec in [[-1.0, 0.55], [1.0, 0.55], [-1.0, -0.15], [1.0, -0.15], [0.0, 1.0]]:
		var sx: float = spec[0]
		var lift: float = spec[1]
		var shoulder := Vector3(sx * 0.16, 1.38, 0.14)
		var elbow := shoulder + Vector3(sx * 0.3, lift * 0.26, 0.05)
		var hand := elbow + Vector3(sx * 0.2, 0.2 + lift * 0.12, -0.04)
		if sx == 0.0:
			elbow = Vector3(0.1, 1.95, 0.24)
			hand = Vector3(0.02, 2.4, 0.2)
		_rod_(g, shoulder, elbow, 0.055, 0.04, skin, B.CHEST)
		_rod_(g, elbow, hand, 0.042, 0.03, skin.lightened(0.1), B.CHEST)
		_solid_(g, hand, Vector3(0.045, 0.06, 0.045), skin, B.CHEST)
		var wrist := elbow.lerp(hand, 0.82)
		g.tube("default", [[wrist, 0.045, 0.045, gold, chest], [wrist.lerp(hand, 0.35), 0.045, 0.045, gold, chest]], 6)
