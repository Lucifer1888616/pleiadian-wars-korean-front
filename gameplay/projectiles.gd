class_name Projectiles
extends Node3D
## Pooled energy bolts and grenades, ray-marched against world, infantry and vehicles.

const MAX := 600
var game: Game
var live: Array = []
var _mm := MultiMesh.new()
var _lobbed: Array[Sprite3D] = []
var _halos := MultiMesh.new()
var _query := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	var bolt := BoxMesh.new()
	bolt.size = Vector3(0.11, 0.11, 0.55) if DB.retro() else Vector3(0.045, 0.045, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bolt.material = mat
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = bolt
	_mm.instance_count = MAX
	_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 150, 400))
	add_child(mmi)
	if DB.retro():
		var quad := QuadMesh.new()
		quad.size = Vector2(0.55, 0.55)
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.vertex_color_use_as_albedo = true
		glow.albedo_texture = Sprites.sheet("fx_halo")
		glow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		glow.billboard_keep_scale = true
		quad.material = glow
		_halos.transform_format = MultiMesh.TRANSFORM_3D
		_halos.use_colors = true
		_halos.mesh = quad
		_halos.instance_count = MAX
		_halos.visible_instance_count = 0
		var rings := MultiMeshInstance3D.new()
		rings.multimesh = _halos
		rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rings.custom_aabb = mmi.custom_aabb
		add_child(rings)

func fire(owner: Soldier, from: Vector3, dir: Vector3, d: Dictionary, boost := 1.0) -> void:
	if live.size() >= MAX:
		return
	var exclude: Array[RID] = [owner.get_rid()]
	if owner.vehicle:
		exclude.append(owner.vehicle.get_rid())
	live.append({"pos": from, "vel": dir * float(d.speed), "owner": owner, "team": owner.team,
		"damage": float(d.damage) * boost * (1.2 if owner.is_player and game.has_perk("hotloads") else 1.0), "splash": float(d.get("splash", 0.0)), "life": float(d.get("life", 1.6)),
		"color": Color(d.get("color", "#ffd060")), "grenade": false, "exclude": exclude})

## What the thing hit is made of, as far as the effects care.
func surface_of(col: Object, at: Vector3) -> String:
	if col is Soldier:
		return "soldier"
	if col is Vehicle:
		return "metal"
	if col is Structure:
		return "wood" if col.kind in ["crates", "hanok"] else ("metal" if col.kind in ["truck", "barrels", "radar", "lab"] else "stone")
	if at.y < 0.4 and game.map.in_water(at.x, at.z):
		return "water"
	if game.map.scenery and game.map.scenery.foliage_at(at):
		return "leaves"
	return "stone"

func grenade(owner: Soldier, from: Vector3, vel: Vector3) -> void:
	if live.size() < MAX:
		live.append({"pos": from, "vel": vel, "owner": owner, "team": owner.team, "damage": 130.0, "splash": 6.0,
			"life": 2.2, "color": Color("#a0ff60"), "grenade": true, "exclude": [owner.get_rid()] as Array[RID]})

func _physics_process(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var i := live.size() - 1
	while i >= 0:
		var p: Dictionary = live[i]
		p.life -= delta
		var done: bool = p.life <= 0.0
		if p.grenade:
			p.vel.y -= 20.0 * delta
		var from: Vector3 = p.pos
		var to: Vector3 = from + p.vel * delta
		_query.from = from
		_query.to = to
		_query.collision_mask = 1 if p.grenade else 7
		_query.exclude = p.exclude
		var hit := space.intersect_ray(_query)
		if hit:
			var col: Object = hit.collider
			if p.grenade:
				if p.vel.length() > 3.0:
					Sfx.play_small("grenade_bounce", p.pos)
				p.vel = p.vel.bounce(hit.normal) * 0.4
				to = hit.position + hit.normal * 0.05
			elif not game.friendly_fire and (col is Soldier or col is Vehicle) and col.team == p.team:
				p.exclude.append(col.get_rid())
				to = from
			else:
				to = hit.position
				done = true
				var shooter: Soldier = p.owner if is_instance_valid(p.owner) else null
				if col is Soldier:
					var head: float = 1.6 if to.y - col.global_position.y > (1.0 if col.crouch else 1.5) else 1.0
					col.head_hit = head > 1.0
					col.take_damage(p.damage * head, shooter)
				elif col is Vehicle:
					col.take_damage(p.damage, shooter)
				elif col is Structure and p.splash <= 0.0:
					col.take_damage(p.damage * Structure.SMALL_ARMS, shooter)
		# an enemy bolt cracking past the player's ear
		var me: Soldier = game.player
		if me and me.alive and not p.grenade and p.team != me.team:
			var ear: Vector3 = me.global_position + Vector3(0, 1.6, 0)
			var near := Geometry3D.get_closest_point_to_segment(ear, from, to)
			if near.distance_squared_to(ear) < 4.0 and from.distance_squared_to(ear) > 9.0:
				Sfx.play_ui("whiz", 90)
				if near.distance_squared_to(ear) < 1.6:
					Sfx.play_ui("crack", 120)
		p.pos = to
		if done:
			if p.splash > 0.0:
				game.explode(p.pos, p.splash, p.damage, p.owner if is_instance_valid(p.owner) else null, p.team)
			elif hit:
				if DB.retro():
					game.effects.impact(surface_of(hit.collider, p.pos), p.pos, hit.normal, p.color)
				else:
					game.effects.burst(p.pos, p.color, 6, 3.0)
					if not (hit.collider is Soldier):
						game.effects.dust(p.pos, Color(0.6, 0.52, 0.4, 0.55))
				var surface := surface_of(hit.collider, p.pos)
				Sfx.play_small("impact_" + surface, p.pos)
				if surface in ["stone", "metal"] and randf() < 0.18:
					Sfx.play_small("ricochet", p.pos)
			live.remove_at(i)
		i -= 1
	# in the retro look a grenade is a tumbling sprite
	if DB.retro():
		var used := 0
		for p in live:
			if p.grenade:
				if used >= _lobbed.size():
					_lobbed.append(Effects.looping("grenade", 0.42, 4))
					add_child(_lobbed[used])
				_lobbed[used].position = p.pos
				_lobbed[used].frame = int(p.life * 14.0) % 4
				_lobbed[used].visible = true
				used += 1
		for k in range(used, _lobbed.size()):
			_lobbed[k].visible = false
	_mm.visible_instance_count = live.size()
	for n in live.size():
		var p: Dictionary = live[n]
		var v: Vector3 = p.vel
		var dir := v.normalized() if v.length() > 0.1 else Vector3.FORWARD
		var b := Basis.looking_at(dir, Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP)
		if p.grenade:
			b = b.scaled(Vector3.ONE * 0.001 if DB.retro() else Vector3(2.5, 2.5, 0.2))
		_mm.set_instance_transform(n, Transform3D(b, p.pos))
		_mm.set_instance_color(n, p.color)
		if _halos.instance_count > 0:
			# none round a grenade, nor right in the shooter's eye
			var ring := Basis().scaled(Vector3.ONE * (0.0 if p.grenade else 1.0))
			_halos.set_instance_transform(n, Transform3D(ring, p.pos))
			_halos.set_instance_color(n, Color(p.color, 0.55))
	if _halos.instance_count > 0:
		_halos.visible_instance_count = live.size()
