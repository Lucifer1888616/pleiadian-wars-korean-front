class_name Ragdoll
extends RefCounted
## Verlet ragdoll over the soldier skeleton, in the PS2 manner: fifteen points,
## distance constraints and a flat ground test.

enum P { HIPS, CHEST, HEAD, SH_L, EL_L, HA_L, SH_R, EL_R, HA_R, HIP_L, KN_L, FT_L, HIP_R, KN_R, FT_R }

## Sticks that hold lengths: limbs first, then braces that keep the trunk rigid.
const LINKS := [[P.HIPS, P.CHEST], [P.CHEST, P.HEAD], [P.CHEST, P.SH_L], [P.CHEST, P.SH_R], [P.SH_L, P.SH_R],
	[P.SH_L, P.EL_L], [P.EL_L, P.HA_L], [P.SH_R, P.EL_R], [P.EL_R, P.HA_R],
	[P.HIPS, P.HIP_L], [P.HIPS, P.HIP_R], [P.HIP_L, P.HIP_R], [P.HIP_L, P.KN_L], [P.KN_L, P.FT_L], [P.HIP_R, P.KN_R], [P.KN_R, P.FT_R],
	[P.SH_L, P.HIPS], [P.SH_R, P.HIPS], [P.SH_L, P.HIP_L], [P.SH_R, P.HIP_R], [P.CHEST, P.HIP_L], [P.CHEST, P.HIP_R]]

var pos := PackedVector3Array()
var prev := PackedVector3Array()
var rest := PackedFloat32Array()
var age := 0.0

func _init(start: PackedVector3Array, velocity: Vector3) -> void:
	pos = start
	for i in pos.size():
		# the trunk takes more of the blow than the feet
		var share := 1.25 if i in [P.CHEST, P.HEAD, P.SH_L, P.SH_R] else (0.55 if i in [P.FT_L, P.FT_R] else 1.0)
		var jitter := Vector3(randf_range(-0.8, 0.8), randf_range(-0.3, 0.8), randf_range(-0.8, 0.8))
		prev.append(pos[i] - (velocity * share + jitter) / 60.0)
	for l in LINKS:
		rest.append(pos[l[0]].distance_to(pos[l[1]]))

## `ground` returns the floor height at a point. Returns false once at rest.
func step(delta: float, ground: Callable) -> bool:
	age += delta
	if age > 3.5:
		return false
	var fall := Vector3(0, -18.0, 0) * delta * delta
	for i in pos.size():
		var v := (pos[i] - prev[i]) * 0.99
		prev[i] = pos[i]
		pos[i] += v + fall
	for pass_i in 4:
		for n in LINKS.size():
			var a: int = LINKS[n][0]
			var b: int = LINKS[n][1]
			var d := pos[b] - pos[a]
			var length := d.length()
			if length < 0.0001:
				continue
			var fix := d * (0.5 * (length - rest[n]) / length)
			pos[a] += fix
			pos[b] -= fix
		for i in pos.size():
			var floor_y: float = ground.call(pos[i]) + 0.09
			if pos[i].y < floor_y:
				# land and drag
				prev[i] = prev[i].lerp(pos[i], 0.45)
				pos[i].y = floor_y
	return true
