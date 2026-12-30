class_name Sprites
## Sprite sheets rendered from the 3D models by tools/bake_sprites. Each soldier
## sheet has eight columns (the angle seen from) and seven rows (the pose).

const COLUMNS := 8
const CELL := Vector2i(96, 112)
const PIXEL := 2.5 / 112.0     # metres per sprite pixel
## The pixel row of a cell on which the feet stand.
const GROUND := 106.0
## The first row of each pose; the cycles take as many rows as their length.
enum Row { IDLE = 0, IDLE2 = 1, AIM = 2, FIRE = 3, FIRE2 = 4, RELOAD = 5, PAIN = 6, JUMP = 7, CROUCH = 8, CFIRE = 9,
	CWALK = 10, WALK = 14, RUN = 22, MELEE = 28, DIE = 31 }
const ROWS := 35
const CWALK_FRAMES := 4
const WALK_FRAMES := 8
const RUN_FRAMES := 6
const MELEE_FRAMES := 3
const DIE_FRAMES := 4
const DIE_STEP := 0.11         # seconds for each frame of a fall
const RUN_SPEED := 4.6

## The row that shows a living soldier doing this.
static func pose(speed: float, crouching: bool, airborne: bool, hurt: bool, recoil: float, swing: float, melee: bool, reloading: bool, aiming: bool, phase: float, clock: float) -> int:
	if hurt:
		return Row.PAIN
	if melee and swing >= 0.0:
		return Row.MELEE + clampi(int((1.0 - swing) * MELEE_FRAMES), 0, MELEE_FRAMES - 1)
	if airborne:
		return Row.JUMP
	var turn := fposmod(phase, TAU) / TAU
	if crouching:
		if recoil > 0.25 and not melee:
			return Row.CFIRE
		return Row.CWALK + int(turn * CWALK_FRAMES) % CWALK_FRAMES if speed > 0.3 else Row.CROUCH
	if speed > RUN_SPEED:
		return Row.RUN + int(turn * RUN_FRAMES) % RUN_FRAMES
	if recoil > 0.25 and not melee:
		return Row.FIRE if recoil > 0.65 else Row.FIRE2
	if speed > 0.3:
		return Row.WALK + int(turn * WALK_FRAMES) % WALK_FRAMES
	if reloading:
		return Row.RELOAD
	if aiming:
		return Row.AIM
	return Row.IDLE + int(clock * 1.6) % 2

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
