class_name Ambient
extends Node3D
## Life about the battlefield in the retro look: crows wheeling over open ground
## and a watch fire burning beside every command post.

const FLOCK := 7

var game: Game
var birds: Array = []
var fires: Array[Sprite3D] = []
var _time := 0.0
var _caw := 5.0
var _drift: CPUParticles3D
var _glow: StandardMaterial3D

func setup(g: Game) -> void:
	game = g
	var theme: Dictionary = g.map.data.get("theme", {})
	for p in g.posts:
		var spot := p.position + Vector3(2.6, 0, 1.8)
		var fire := Effects.looping("fire", 0.9, 6)
		fire.position = Vector3(spot.x, g.map.height_at(spot.x, spot.z) + 0.45, spot.z)
		add_child(fire)
		fires.append(fire)
	_glow = Meshes.material("glow")
	if not theme.get("snow", false):
		_drift = _drifting(theme.get("cavern", false))
		add_child(_drift)
	if theme.get("cavern", false):
		return   # nothing flies underground
	var reach: float = g.map.size * 0.3
	for flock in 2:
		var centre := Vector3(randf_range(-reach, reach), randf_range(22.0, 34.0), randf_range(-reach, reach))
		for i in FLOCK:
			var node := Effects.looping("bird", randf_range(0.9, 1.4), 4)
			add_child(node)
			birds.append({"node": node, "centre": centre, "radius": randf_range(9.0, 24.0), "angle": randf() * TAU,
				"speed": randf_range(0.18, 0.34) * (1.0 if flock == 0 else -1.0), "beat": randf_range(7.0, 11.0), "offset": randf() * 4.0})

## Leaves tumbling past in the open, or slow motes of light underground.
func _drifting(cavern: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 0.05) if cavern else Vector2(0.13, 0.08)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	p.mesh = quad
	p.amount = 90 if cavern else 70
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(22, 5, 22)
	p.direction = Vector3(0, 1, 0) if cavern else Vector3(1, -0.2, 0.3)
	p.spread = 25.0
	p.gravity = Vector3(0, 0.02, 0) if cavern else Vector3(0.1, -0.22, 0.04)
	p.initial_velocity_min = 0.1 if cavern else 0.7
	p.initial_velocity_max = 0.4 if cavern else 1.8
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = 0.0 if cavern else -240.0
	p.angular_velocity_max = 0.0 if cavern else 240.0
	p.color = Color(0.6, 0.95, 1.0) if cavern else Color(0.68, 0.46, 0.14)
	return p

func _exit_tree() -> void:
	if _glow:
		_glow.albedo_color = Color.WHITE

## Gunfire and blasts scatter them upward for a while.
func startle(at: Vector3) -> void:
	if game.map.scenery:
		game.map.scenery.blast(at)
	for b in birds:
		if Vector2(at.x - b.centre.x, at.z - b.centre.z).length() < 40.0:
			b["fright"] = 2.5

func _process(delta: float) -> void:
	_time += delta
	_caw -= delta
	if _caw <= 0.0 and not birds.is_empty():
		_caw = randf_range(5.0, 14.0)
		Sfx.play_at("caw", (birds.pick_random().node as Node3D).global_position, 0.7)
	# lamps, crystals and reactor seams breathe
	if _glow:
		var level := 0.92 + 0.16 * sin(_time * 3.1) + 0.05 * sin(_time * 11.0)
		_glow.albedo_color = Color(level, level, level)
	var cam := get_viewport().get_camera_3d()
	if _drift and cam:
		_drift.global_position = cam.global_position + Vector3(0, 1.5, 0)
	for i in fires.size():
		fires[i].frame = int(_time * 10.0 + i * 2) % 6
	for b in birds:
		var fright: float = maxf(float(b.get("fright", 0.0)) - delta, 0.0)
		b["fright"] = fright
		b.angle += b.speed * delta * (1.0 + fright)
		var node: Sprite3D = b.node
		node.position = b.centre + Vector3(cos(b.angle) * b.radius, sin(_time * 0.7 + b.offset) * 1.5 + fright * 2.5, sin(b.angle) * b.radius)
		# a few beats, then a glide with the wings held out
		var gliding: bool = fright <= 0.0 and sin(_time * 0.5 + b.offset * 3.0) > 0.4
		node.frame = 1 if gliding else int(_time * float(b.beat) * (1.0 + fright * 0.6) + b.offset) % 4
