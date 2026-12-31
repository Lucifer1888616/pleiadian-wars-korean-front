class_name Pickup
extends Node3D
## Health and ammunition supply pack.

var game: Game
var life := 30.0
var charges := 3
var _base := INF

func _ready() -> void:
	if DB.retro():
		var picture := SceneSprite.make("supply")
		if picture:
			picture.spin = 7.0
			add_child(picture)
			return
	Meshes.instance(Meshes.build([
		# ammunition tin with latches and stencil band
		["box", Vector3(-0.16, 0.2, 0), Vector3(0.34, 0.36, 0.52), Color("#4c5434"), Vector3.ZERO, "paint"],
		["box", Vector3(-0.16, 0.4, 0), Vector3(0.36, 0.05, 0.54), Color("#3c4428"), Vector3.ZERO, "paint"],
		["box", Vector3(-0.16, 0.22, 0.265), Vector3(0.3, 0.07, 0.01), Color("#d8b830")],
		["cyl", Vector3(-0.16, 0.46, 0), Vector3(0.025, 0.24, 8), Color("#2c2c28"), Vector3(90, 0, 0), "metal"],
		# field dressing satchel with its cross
		["box", Vector3(0.22, 0.17, 0), Vector3(0.34, 0.3, 0.44), Color("#c8bfa0"), Vector3.ZERO, "cloth"],
		["box", Vector3(0.22, 0.33, 0), Vector3(0.36, 0.05, 0.46), Color("#b0a684"), Vector3.ZERO, "cloth"],
		["box", Vector3(0.22, 0.365, 0), Vector3(0.22, 0.015, 0.07), Color("#c02020")],
		["box", Vector3(0.22, 0.365, 0), Vector3(0.07, 0.015, 0.22), Color("#c02020")],
		["box", Vector3(0.22, 0.2, 0.228), Vector3(0.05, 0.3, 0.012), Color("#6c5c3c"), Vector3.ZERO, "leather"]]), self)

func _physics_process(delta: float) -> void:
	life -= delta
	rotation.y += delta * 1.6
	if _base == INF:
		_base = position.y
	position.y = _base + 0.12 + sin(life * 4.0) * 0.1
	for u in game.units:
		if u.alive and u.vehicle == null and u.global_position.distance_squared_to(global_position) < 2.2:
			if _give(u):
				Sfx.play_small("pickup", global_position)
				charges -= 1
				break
	if life <= 0.0 or charges <= 0:
		queue_free()

func _give(u: Soldier) -> bool:
	var used: bool = u.health < u.max_health
	u.health = minf(u.health + 50.0, u.max_health)
	for w in u.weapons:
		if w.def.type == "ammo" and w.reserve < int(w.def.reserve):
			w.reserve = mini(w.reserve + int(w.def.reserve) / 2, int(w.def.reserve))
			used = true
	var cap := int(u.class_data.grenades)
	if u.grenades < cap:
		u.grenades += 1
		used = true
	return used
