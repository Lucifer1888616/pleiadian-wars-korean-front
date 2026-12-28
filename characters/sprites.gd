class_name Sprites
## Sprite sheets rendered from the 3D models by tools/bake_sprites. Each soldier
## sheet has eight columns (the angle seen from) and seven rows (the pose).

const COLUMNS := 8
const CELL := Vector2i(80, 96)
const PIXEL := 2.4 / 96.0      # metres per sprite pixel
## The pixel row of a cell on which the feet stand.
const GROUND := 90.0
enum Row { IDLE, WALK1, WALK2, WALK3, WALK4, FIRE, DEAD }

static var _cache := {}

## Sheet name for a soldier of `key` (a faction, or a hero's name) and class.
static func sheet_name(key: String, class_id: String) -> String:
	if class_id == "hero":
		for id in DB.heroes:
			if DB.heroes[id].name == key:
				return "hero_" + str(id)
	return "%s_%s" % [key, class_id]

static func sheet(name: String) -> Texture2D:
	if not _cache.has(name):
		var path := "res://assets/sprites/%s.png" % name
		_cache[name] = load(path) if ResourceLoader.exists(path) else null
	return _cache[name]

## Which column shows a figure whose own frame sees the camera at `to_camera`.
static func column(to_camera: Vector3) -> int:
	return posmod(int(round(atan2(to_camera.x, -to_camera.z) / (TAU / COLUMNS))), COLUMNS)
