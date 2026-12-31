class_name Wreck
extends Node3D
## The charred, smoking shell left by a destroyed vehicle.

const LIFE := 10.0

var game: Game
var age := 0.0
var _puff := 0.0
var _crackle := 0.0
var _flames: Array[Sprite3D] = []
var _top: Node3D
var _top_speed := Vector3.ZERO
var _top_spin := Vector3.ZERO
## Sprite wrecks: the burnt body, the flying turret and the blasts that follow.
var _body: Sprite3D
var _turret: Sprite3D
var _spec: Dictionary = {}
var _heading := 0.0
var _thrown := Vector3.ZERO
var _spun := 0.0
var _blasts := 0

## Takes a blackened copy of every mesh the vehicle was made of.
func take(v: Vehicle) -> void:
	transform = v.transform
	if v._flat:
		_take_flat(v)
		return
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

func _take_flat(v: Vehicle) -> void:
	_spec = Sprites.VEHICLES[v.kind]
	_heading = v.rotation.y
	_body = Vehicle.flat_sprite(v._flat.texture, v._flat.vframes)
	_body.modulate = Color(0.2, 0.17, 0.15)
	add_child(_body)
	if v._flat_top:
		_turret = Vehicle.flat_sprite(v._flat_top.texture, v._flat_top.vframes)
		_turret.modulate = Color(0.26, 0.22, 0.2)
		add_child(_turret)
		_thrown = Vector3.ZERO
		_top_speed = Vector3(randf_range(-2.5, 2.5), randf_range(8.0, 11.0), randf_range(-2.5, 2.5))
		_spun = randf_range(10.0, 18.0)
	for i in 3:
		var flame := Effects.looping("fire", randf_range(1.4, 2.3), 6)
		flame.position = Vector3(randf_range(-1.1, 1.1), float(v.def.size[1]) * 0.6 + randf_range(0.0, 0.5), 0)
		add_child(flame)
		_flames.append(flame)

func _show_flat(delta: float) -> void:
	# ammunition cooks off in the seconds after the hit
	if _blasts < 4 and age > 0.3 + _blasts * 0.45:
		_blasts += 1
		game.effects.anim("boom", global_position + Vector3(randf_range(-1.5, 1.5), randf_range(0.8, 2.4), randf_range(-1.5, 1.5)), randf_range(2.0, 3.6))
		game.effects.debris(global_position + Vector3(0, 1.4, 0), Color("#2c2824"), 5, 6.0, game.map.height_at(position.x, position.z))
	if _turret and _thrown.y >= -0.7:
		_top_speed.y -= 18.0 * delta
		_thrown += _top_speed * delta
		_spun = move_toward(_spun, 0.0, delta * 4.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var middle := global_position + Vector3(0, float(_spec.middle), 0)
	var rel := Basis(Vector3.UP, _heading).inverse() * (cam.global_position - middle)
	var band := Vehicle.view_band(cam.global_position - middle)
	Vehicle.place_sprite(_body, middle, float(_spec.reach), cam, 0.04)
	_body.frame_coords = Vector2i(Sprites.vehicle_column(rel), band * int(_spec.frames))
	if _turret:
		var flying := _thrown.y > -0.7
		var at := middle + Vector3(_thrown.x, maxf(_thrown.y, -0.7), _thrown.z)
		Vehicle.place_sprite(_turret, at, float(_spec.reach) + 0.4, cam, age * _spun if flying else 0.45)
		_turret.frame_coords = Vector2i(posmod(Sprites.vehicle_column(rel) + int(age * _spun * 2.0), Sprites.VCOLUMNS), band * 2)
	var toward := (cam.global_position - middle).normalized() * (float(_spec.reach) + 0.6)
	for flame in _flames:
		var local := flame.position
		flame.global_position = global_position + Vector3(0, local.y, 0) + cam.global_basis.x * local.x + toward

func _process(delta: float) -> void:
	age += delta
	_crackle -= delta
	if _crackle <= 0.0 and age < LIFE - 2.5:
		_crackle = 0.75
		Sfx.play_small("crackle", global_position + Vector3(0, 1.2, 0))
	if _body:
		_show_flat(delta)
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
