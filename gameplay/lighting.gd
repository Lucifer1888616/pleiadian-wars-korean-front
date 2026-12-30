class_name Lighting
## How bright the retro sprites stand. Sprites are not lit by the engine, so the
## map's gloom and the flare of shots and shells are applied to them here.

const MOST := 6

static var tint := Color.WHITE
## {pos, color, reach, life, age}
static var flashes: Array = []

static func set_scene(theme: Dictionary) -> void:
	flashes = []
	if theme.get("cavern", false):
		tint = Color(0.72, 0.75, 0.84)
	else:
		# a dim map dims the figures with it, though never to murk
		var ambient := Color(str(theme.get("ambient", "#a0a0a4")))
		var level := clampf(0.55 + ambient.get_luminance() * 0.75, 0.66, 1.0)
		tint = Color(level, level, level)

static func flash(pos: Vector3, color: Color, reach: float, life: float) -> void:
	if flashes.size() >= MOST:
		flashes.pop_front()
	flashes.append({"pos": pos, "color": color, "reach": reach, "life": life, "age": 0.0})

static func tick(delta: float) -> void:
	for f in flashes:
		f.age += delta
	flashes = flashes.filter(func(f): return f.age < f.life)

static func strength(f: Dictionary) -> float:
	return 1.0 - float(f.age) / float(f.life)

## The colour to multiply a sprite at `pos` by.
static func at(pos: Vector3) -> Color:
	var c := tint
	for f in flashes:
		var near: float = 1.0 - pos.distance_to(f.pos) / float(f.reach)
		if near > 0.0:
			var add: float = near * strength(f) * 1.3
			c.r += f.color.r * add
			c.g += f.color.g * add
			c.b += f.color.b * add
	return c
