class_name Effects
extends Node3D
## Pooled particle bursts for impacts and explosions.

var _pool: Array[CPUParticles3D] = []
var _next := 0

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.09
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	cube.material = mat
	for i in 24:
		var p := CPUParticles3D.new()
		p.mesh = cube
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 1.0
		p.lifetime = 0.6
		p.direction = Vector3.UP
		p.spread = 180.0
		p.gravity = Vector3(0, -9, 0)
		p.scale_amount_min = 0.4
		p.scale_amount_max = 1.6
		add_child(p)
		_pool.append(p)

func burst(pos: Vector3, color: Color, amount: int, speed: float) -> void:
	if _pool.is_empty():
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.global_position = pos
	p.amount = amount
	p.color = color
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.restart()
