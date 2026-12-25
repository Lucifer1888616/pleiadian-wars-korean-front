class_name Pickup
extends Node3D
## Health and ammunition supply pack.

var game: Game
var life := 30.0
var charges := 3

func _ready() -> void:
	Meshes.instance(Meshes.build([
		["box", Vector3(0, 0.25, 0), Vector3(0.6, 0.4, 0.5), Color("#c8bfa0")],
		["box", Vector3(0, 0.47, 0), Vector3(0.36, 0.05, 0.1), Color("#c02020")],
		["box", Vector3(0, 0.47, 0), Vector3(0.1, 0.05, 0.36), Color("#c02020")]]), self)

func _physics_process(delta: float) -> void:
	life -= delta
	rotation.y += delta
	for u in game.units:
		if u.alive and u.vehicle == null and u.global_position.distance_squared_to(global_position) < 2.2:
			if _give(u):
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
