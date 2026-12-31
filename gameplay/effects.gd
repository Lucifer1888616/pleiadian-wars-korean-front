class_name Effects
extends Node3D
## Pooled particle bursts for impacts and explosions.

var _pool: Array[CPUParticles3D] = []
var _next := 0
var _sprites: Array = []
var _next_sprite := 0
var _scorches: Array[MeshInstance3D] = []
var _next_scorch := 0
var _debris: Array = []
var _next_debris := 0
static var _blob: StandardMaterial3D
## Frame animations of the retro look: name -> [frames, frames a second].
const STRIPS := {"boom": [9, 16.0], "puff": [6, 14.0], "spark": [5, 22.0], "muzzle": [3, 30.0], "warp": [7, 14.0],
	"hit": [4, 20.0], "chips": [5, 15.0], "leaves": [6, 8.0], "splash": [7, 14.0]}
var _marks: Array[MeshInstance3D] = []
var _lamps: Array[OmniLight3D] = []
var _next_mark := 0
var _anims: Array = []
var _next_anim := 0

## A shot or a blast throws light on the ground and on the figures near it.
func light(pos: Vector3, color: Color, reach: float, life: float) -> void:
	if DB.retro():
		Lighting.flash(pos, color, reach, life)

## The real lights follow the strongest flashes.
func _light_the_ground(delta: float) -> void:
	Lighting.tick(delta)
	for i in _lamps.size():
		var lamp := _lamps[i]
		var n := Lighting.flashes.size() - 1 - i
		lamp.visible = n >= 0
		if n >= 0:
			var f: Dictionary = Lighting.flashes[n]
			lamp.global_position = f.pos
			lamp.light_color = f.color
			lamp.omni_range = f.reach
			lamp.light_energy = Lighting.strength(f) * 3.0

## What a shot kicks up depends on what it strikes.
func impact(surface: String, pos: Vector3, normal: Vector3, color: Color) -> void:
	match surface:
		"soldier":
			anim("hit", pos, 0.8)
		"metal":
			anim("spark", pos, 0.9, color.lightened(0.55))
			anim("chips", pos, 0.9, Color(0.75, 0.77, 0.8))
		"wood":
			anim("chips", pos, 1.1, Color(0.66, 0.48, 0.26))
		"leaves":
			anim("leaves", pos, 1.5)
		"water":
			anim("splash", Vector3(pos.x, maxf(pos.y, 0.0) + 0.5, pos.z), 1.5)
		_:
			anim("spark", pos, 0.7, color.lightened(0.55))
			anim("chips", pos, 0.9, Color(0.62, 0.55, 0.45))
			anim("puff", pos, 0.9, Color(1.2, 1.1, 1.0))
			mark(pos, normal)

## A bullet pock on whatever was hit; the oldest is reused.
func mark(pos: Vector3, normal: Vector3) -> void:
	if _marks.is_empty():
		return
	var m := _marks[_next_mark]
	_next_mark = (_next_mark + 1) % _marks.size()
	var up := Vector3.RIGHT if absf(normal.y) > 0.99 else Vector3.UP
	m.global_transform = Transform3D(Basis.looking_at(-normal, up), pos + normal * 0.02)
	m.visible = true

## Plays one of the drawn animations, `width` metres across, facing the camera.
func anim(name: String, pos: Vector3, width: float, tint := Color.WHITE, rise := 0.0) -> Sprite3D:
	if _anims.is_empty():
		return null
	# dust and flecks right under the viewer's nose would only be great squares
	if name in ["puff", "chips", "leaves"]:
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_squared_to(pos) < 6.25:
			return null
	var a: Dictionary = _anims[_next_anim]
	_next_anim = (_next_anim + 1) % _anims.size()
	var node: Sprite3D = a.node
	var texture: Texture2D = Sprites.sheet("fx_" + name)
	if texture == null:
		return null
	node.hframes = 1   # before the texture changes, so that the frame stays in range
	node.frame = 0
	node.texture = texture
	node.hframes = STRIPS[name][0]
	node.pixel_size = width / texture.get_height()
	node.modulate = tint
	node.global_position = pos
	node.flip_h = randf() < 0.5
	node.visible = true
	a.merge({"age": 0.0, "fps": STRIPS[name][1], "frames": STRIPS[name][0], "rise": rise}, true)
	return node

static func _billboard(texture: String, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = load("res://assets/textures/%s.png" % texture)
	return m

## A looping animated sprite (flames, a grenade) that its owner keeps and moves.
static func looping(name: String, width: float, frames: int) -> Sprite3D:
	var node := Sprite3D.new()
	node.texture = Sprites.sheet("fx_" + name)
	node.hframes = frames
	node.pixel_size = width / node.texture.get_height()
	node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	node.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## Round contact shadow laid on the ground.
static func blob(width: float) -> MeshInstance3D:
	if _blob == null:
		_blob = _billboard("fx_blob", false)
		_blob.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		_blob.render_priority = -1
	var quad := PlaneMesh.new()
	quad.size = Vector2(width, width)
	quad.material = _blob
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.position.y = 0.04
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 60.0
	return mi

## A short-lived textured billboard that grows and fades.
func _sprite(texture: String, additive: bool, pos: Vector3, color: Color, from: float, to: float, life: float, rise := 0.0) -> void:
	if _sprites.is_empty():
		return
	var s: Dictionary = _sprites[_next_sprite]
	_next_sprite = (_next_sprite + 1) % _sprites.size()
	var mat: StandardMaterial3D = s.mat
	mat.albedo_texture = load("res://assets/textures/%s.png" % texture)
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.albedo_color = color
	s.node.global_position = pos
	s.node.visible = true
	s.merge({"age": 0.0, "life": life, "from": from, "to": to, "rise": rise, "alpha": color.a}, true)

## Lumps thrown out under gravity, coming to rest briefly before vanishing.
func debris(pos: Vector3, color: Color, count: int, speed: float, floor_y: float) -> void:
	if _debris.is_empty():
		return
	for i in count:
		var d: Dictionary = _debris[_next_debris]
		_next_debris = (_next_debris + 1) % _debris.size()
		var node: MeshInstance3D = d.node
		node.global_position = pos + Vector3(randf_range(-1, 1), randf_range(-0.5, 1.0), randf_range(-1, 1))
		node.scale = Vector3.ONE * randf_range(0.5, 1.8)
		(node.material_override as StandardMaterial3D).albedo_color = color.darkened(randf_range(0.1, 0.5))
		node.visible = true
		d.vel = Vector3(randf_range(-1, 1), randf_range(0.6, 1.6), randf_range(-1, 1)) * speed
		d.spin = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		d.life = randf_range(1.8, 3.2)
		d.floor = floor_y + 0.08

## A structure coming down: fire, flying masonry and a rolling dust cloud.
func collapse(pos: Vector3, reach: float, color: Color, floor_y: float) -> void:
	explosion(pos, clampf(reach * 0.6, 1.0, 4.0))
	debris(pos, color, clampi(int(reach * 5.0), 8, 36), 7.0, floor_y)
	for i in clampi(int(reach * 2.5), 4, 14):
		var at := pos + Vector3(randf_range(-reach, reach), randf_range(-1.0, 1.0), randf_range(-reach, reach))
		_sprite("fx_smoke", false, at, Color(0.55, 0.5, 0.43, 0.85), reach * 0.6, reach * 1.8, randf_range(1.6, 3.0), 0.8)

func flash(pos: Vector3, color: Color) -> void:
	if DB.retro():
		light(pos, color.lightened(0.35), 6.0, 0.09)
		# the holder's own flash is already drawn on the weapon in their hands
		var cam := get_viewport().get_camera_3d()
		if cam == null or cam.global_position.distance_squared_to(pos) > 4.0:
			anim("muzzle", pos, 0.6, color.lightened(0.6))
		return
	_sprite("fx_flash", true, pos, Color(color.lightened(0.5), 0.9), 0.35, 0.6, 0.07)

func explosion(pos: Vector3, size: float) -> void:
	if DB.retro():
		light(pos + Vector3(0, 0.6, 0), Color(1.0, 0.62, 0.25), 7.0 + size * 4.0, 0.55)
		anim("boom", pos + Vector3(0, size * 0.35, 0), size * 2.6, Color.WHITE, 0.6)
		for i in 2:
			anim("boom", pos + Vector3(randf_range(-0.6, 0.6), randf_range(0.0, 0.8), randf_range(-0.6, 0.6)) * size, size * randf_range(1.0, 1.7))
		for i in 3:
			var at := pos + Vector3(randf_range(-0.5, 0.5), randf_range(0.2, 0.8), randf_range(-0.5, 0.5)) * size
			_sprite("fx_smoke", false, at, Color(0.3, 0.27, 0.25, 0.7), size * 0.5, size * 1.6, randf_range(1.0, 1.8), 1.4)
		return
	_sprite("fx_glow", true, pos, Color(1.0, 0.8, 0.45, 0.9), size, size * 2.4, 0.25)
	for i in 4:
		var at := pos + Vector3(randf_range(-0.4, 0.4), randf_range(-0.1, 0.5), randf_range(-0.4, 0.4)) * size * 0.5
		_sprite("fx_fire", true, at, Color(1, 1, 1, 0.95), size * 0.4, size * 1.3, randf_range(0.3, 0.55), 1.0)
	for i in 5:
		var at := pos + Vector3(randf_range(-0.6, 0.6), randf_range(0.0, 0.6), randf_range(-0.6, 0.6)) * size * 0.5
		_sprite("fx_smoke", false, at, Color(0.3, 0.27, 0.25, 0.75), size * 0.5, size * 1.8, randf_range(1.0, 1.8), 1.6)

## A burnt patch left on the ground; the oldest is reused.
func scorch(pos: Vector3, radius: float) -> void:
	if _scorches.is_empty():
		return
	var mark := _scorches[_next_scorch]
	_next_scorch = (_next_scorch + 1) % _scorches.size()
	mark.global_position = pos
	mark.rotation.y = randf() * TAU
	mark.scale = Vector3(radius * randf_range(0.8, 1.1), 1.0, radius * randf_range(0.8, 1.1))
	mark.visible = true

func dust(pos: Vector3, color: Color) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(pos) < 4900.0:
		if DB.retro():
			anim("puff", pos, 0.75, color.lightened(0.45) * Color(1, 1, 1, 1.0 / maxf(color.a, 0.1)))
			return
		_sprite("fx_smoke", false, pos, color, 0.8, 2.8, 0.9, 0.7)

func smoke(pos: Vector3) -> void:
	_sprite("fx_smoke", false, pos, Color(0.16, 0.14, 0.13, 0.7), 0.9, 3.2, 2.0, 1.8)
	if randf() < 0.5:
		_sprite("fx_fire", true, pos - Vector3(0, 0.6, 0), Color(1, 1, 1, 0.8), 0.6, 1.2, 0.4, 0.8)

func _process(delta: float) -> void:
	if DB.retro():
		_light_the_ground(delta)
	for d in _debris:
		var node: MeshInstance3D = d.node
		if not node.visible:
			continue
		d.life -= delta
		if d.life <= 0.0:
			node.visible = false
			continue
		if node.global_position.y > d.floor or d.vel.y > 0.0:
			d.vel.y -= 16.0 * delta
			node.global_position += d.vel * delta
			node.rotation += d.spin * delta
	for a in _anims:
		var sprite: Sprite3D = a.node
		if not sprite.visible:
			continue
		a.age += delta
		var frame := int(a.age * a.fps)
		if frame >= a.frames:
			sprite.visible = false
			continue
		sprite.frame = frame
		sprite.position.y += a.rise * delta
	for s in _sprites:
		if not s.node.visible:
			continue
		s.age += delta
		var t: float = s.age / s.life
		if t >= 1.0:
			s.node.visible = false
			continue
		s.node.scale = Vector3.ONE * lerpf(s.from, s.to, sqrt(t))
		s.node.position.y += s.rise * delta
		s.mat.albedo_color.a = s.alpha * (1.0 - t * t)

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if DB.retro():
		for i in 5:
			var lamp := OmniLight3D.new()
			lamp.visible = false
			lamp.shadow_enabled = false
			add_child(lamp)
			_lamps.append(lamp)
		var quad_mark := QuadMesh.new()
		quad_mark.size = Vector2(0.22, 0.22)
		var pock := StandardMaterial3D.new()
		pock.albedo_texture = Sprites.sheet("fx_mark")
		pock.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		pock.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		pock.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		quad_mark.material = pock
		for i in 90:
			var m := MeshInstance3D.new()
			m.mesh = quad_mark
			m.visible = false
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visibility_range_end = 60.0
			add_child(m)
			_marks.append(m)
	for i in 60:
		var sprite := Sprite3D.new()
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sprite.visible = false
		add_child(sprite)
		_anims.append({"node": sprite})
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var lump := BoxMesh.new()
	lump.size = Vector3(0.35, 0.22, 0.28)
	for i in 80:
		var chunk := MeshInstance3D.new()
		chunk.mesh = lump
		chunk.material_override = Meshes.flat_material(Color.GRAY)
		chunk.visible = false
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(chunk)
		_debris.append({"node": chunk, "vel": Vector3.ZERO, "spin": Vector3.ZERO, "life": 0.0, "floor": 0.0})
	for i in 24:
		var mark := blob(1.0)
		mark.visibility_range_end = 120.0
		mark.visible = false
		add_child(mark)
		_scorches.append(mark)
	for i in 150:
		var mat := _billboard("fx_glow", true)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_sprites.append({"node": mi, "mat": mat})
	# sparks are soft additive sprites
	var spark := QuadMesh.new()
	spark.size = Vector2.ONE * 0.22
	var mat := _billboard("fx_glow", true)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	spark.material = mat
	for i in 24:
		var p := CPUParticles3D.new()
		p.mesh = spark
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
	if DB.retro() and amount < 25:
		anim("spark", pos, 0.85, color.lightened(0.55))
		return
	if amount >= 25:
		explosion(pos, clampf(speed * 0.22, 1.2, 4.0))
	else:
		_sprite("fx_glow", true, pos, Color(color, 0.8), 0.3, 0.8, 0.15)
