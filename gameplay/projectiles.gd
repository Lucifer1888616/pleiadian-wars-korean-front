class_name Projectiles
extends Node3D
## Pooled energy bolts and grenades, ray-marched against world, infantry and vehicles.

const MAX := 600
## Bolt colour for each people in the default look.
const BOLTS := {"kpa": Color("#ff3018"), "rok": Color("#2870ff"), "pleiadian": Color("#70e8ff"), "minhapi": Color("#30ff80"), "kharzathi": Color("#c040ff")}
var game: Game
var live: Array = []
var _mm := MultiMesh.new()
var _query := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	var bolt := BoxMesh.new()
	bolt.size = Vector3(0.075, 0.075, 2.0) if DB.front() else Vector3(0.045, 0.045, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if DB.front():
		# solid colour: added light washes out to white against a bright sky
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		mat.vertex_color_is_srgb = true
		mat.disable_fog = true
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

func fire(owner: Soldier, from: Vector3, dir: Vector3, d: Dictionary, boost := 1.0) -> void:
	if live.size() >= MAX:
		return
	var exclude: Array[RID] = [owner.get_rid()]
	if owner.vehicle:
		exclude.append(owner.vehicle.get_rid())
	live.append({"pos": from, "vel": dir * float(d.speed), "owner": owner, "team": owner.team,
		"damage": float(d.damage) * boost, "splash": float(d.get("splash", 0.0)), "life": float(d.get("life", 1.6)),
		"color": BOLTS.get(owner.faction_id, Color("#ffd060")) if DB.front() else Color(d.get("color", "#ffd060")), "grenade": false, "exclude": exclude})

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
					var head: float = 1.6 if to.y - col.global_position.y > 1.5 else 1.0
					col.take_damage(p.damage * head, shooter)
				elif col is Vehicle:
					col.take_damage(p.damage, shooter)
				elif col is Structure and p.splash <= 0.0:
					col.take_damage(p.damage * Structure.SMALL_ARMS, shooter)
		p.pos = to
		if done:
			if p.splash > 0.0:
				game.explode(p.pos, p.splash, p.damage, p.owner if is_instance_valid(p.owner) else null, p.team)
			elif hit:
				game.effects.burst(p.pos, p.color, 6, 3.0)
			live.remove_at(i)
		i -= 1
	_mm.visible_instance_count = live.size()
	for n in live.size():
		var p: Dictionary = live[n]
		var v: Vector3 = p.vel
		var dir := v.normalized() if v.length() > 0.1 else Vector3.FORWARD
		var b := Basis.looking_at(dir, Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP)
		if p.grenade:
			b = b.scaled(Vector3(2.5, 2.5, 0.2))
		_mm.set_instance_transform(n, Transform3D(b, p.pos))
		_mm.set_instance_color(n, p.color)
