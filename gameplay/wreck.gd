class_name Wreck
extends Node3D
## The charred, smoking shell left by a destroyed vehicle.

const LIFE := 10.0

var game: Game
var age := 0.0
var _puff := 0.0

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
		while p != v:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		mi.transform = t
		add_child(mi)

func _process(delta: float) -> void:
	age += delta
	_puff -= delta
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
