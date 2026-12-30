class_name Ambient
extends Node3D
## Life about the battlefield in the retro look: crows wheeling over open ground
## and a watch fire burning beside every command post.

const FLOCK := 7

var game: Game
var birds: Array = []
var fires: Array[Sprite3D] = []
var _time := 0.0

func setup(g: Game) -> void:
	game = g
	var theme: Dictionary = g.map.data.get("theme", {})
	for p in g.posts:
		var spot := p.position + Vector3(2.6, 0, 1.8)
		var fire := Effects.looping("fire", 0.9, 6)
		fire.position = Vector3(spot.x, g.map.height_at(spot.x, spot.z) + 0.45, spot.z)
		add_child(fire)
		fires.append(fire)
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

## Gunfire and blasts scatter them upward for a while.
func startle(at: Vector3) -> void:
	for b in birds:
		if Vector2(at.x - b.centre.x, at.z - b.centre.z).length() < 40.0:
			b["fright"] = 2.5

func _process(delta: float) -> void:
	_time += delta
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
