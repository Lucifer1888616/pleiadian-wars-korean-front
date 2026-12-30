class_name Wreck
extends Node3D
## The charred, smoking shell left by a destroyed vehicle.

const LIFE := 10.0

var game: Game
var age := 0.0
var _puff := 0.0
var _flames: Array[Sprite3D] = []
var _top: Node3D
var _top_speed := Vector3.ZERO
var _top_spin := Vector3.ZERO

## Takes a blackened copy of every mesh the vehicle was made of.
func take(v: Vehicle) -> void:
	transform = v.transform
	var soot := Meshes.flat_material(Color("#1a1614"))
	soot.albedo_texture = load("res://assets/textures/hull.png")
	soot.uv1_triplanar = true
	soot.uv1_scale = Vector3.ONE * 0.4
	for n in v.find_children("*", "MeshInstance3D", true, false):
		var src := n as MeshInstance3D
		if src == v._shadow:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = src.mesh
		mi.material_override = soot
		var t := src.transform
		var p := src.get_parent()
		var on_turret := false
		while p != v:
			t = (p as Node3D).transform * t
			on_turret = on_turret or p == v._turret
			p = p.get_parent()
		mi.transform = t
		if on_turret and v.kind in ["tank", "hover", "walker"]:
			if _top == null:
				_top = Node3D.new()
				add_child(_top)
			_top.add_child(mi)
		else:
			add_child(mi)
	# the turret is blown clear, and the hull burns
	if _top:
		_top_speed = Vector3(randf_range(-2.5, 2.5), randf_range(8.0, 11.0), randf_range(-2.5, 2.5))
		_top_spin = Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4))
	for i in 3:
		var flame := Effects.looping("fire", randf_range(1.4, 2.3), 6)
		flame.position = Vector3(randf_range(-0.9, 0.9), float(v.def.size[1]) * 0.85 + randf_range(0.0, 0.4), randf_range(-1.1, 1.1))
		add_child(flame)
		_flames.append(flame)

func _process(delta: float) -> void:
	age += delta
	_puff -= delta
	for i in _flames.size():
		_flames[i].frame = int(age * 12.0 + i * 2) % 6
		_flames[i].visible = age < LIFE - 2.5 + i * 0.4
	if _top and _top.position.y >= -0.6:
		_top_speed.y -= 18.0 * delta
		_top.position += _top_speed * delta
		_top.rotation += _top_spin * delta
		if _top.position.y < -0.6:
			_top.position.y = -0.7
	if _puff <= 0.0 and age < LIFE - 2.0:
		_puff = 0.22
		game.effects.smoke(global_position + Vector3(randf_range(-0.8, 0.8), 1.4, randf_range(-0.8, 0.8)))
	# settle to the ground, then sink out of sight
	var ground: float = game.map.height_at(position.x, position.z)
	if age < LIFE - 2.0:
		position.y = move_toward(position.y, ground - 0.15, delta * 12.0)
	else:
		position.y -= delta * 1.2
	if age >= LIFE:
		queue_free()
