class_name Sprites
## Sprite sheets rendered from the 3D models by tools/bake_sprites. Each soldier
## sheet has eight columns (the angle seen from) and seven rows (the pose).

const COLUMNS := 8
const CELL := Vector2i(96, 112)
const PIXEL := 2.5 / 112.0     # metres per sprite pixel
## The pixel row of a cell on which the feet stand.
const GROUND := 106.0
## The first row of each pose; the cycles take as many rows as their length.
enum Row { IDLE = 0, IDLE2 = 1, AIM = 2, FIRE = 3, FIRE2 = 4, RELOAD = 5, PAIN = 8, JUMP = 9, CROUCH = 10, CFIRE = 11,
	CRELOAD = 12, CWALK = 13, WALK = 17, RUN = 25, MELEE = 31 }
const ROWS := 34
const RELOAD_FRAMES := 3
const CWALK_FRAMES := 4
const WALK_FRAMES := 8
const RUN_FRAMES := 6
const MELEE_FRAMES := 3
## Falls are kept on a second sheet, "<name>_die": a band of rows for each kind.
enum Death { BACK, FORWARD, CRUMPLE, BLAST }
const DEATHS := 4
const DIE_FRAMES := 5
const DIE_STEP := 0.11         # seconds for each frame of a fall
const RUN_SPEED := 4.6
## One-off actions, kept on a third sheet, "<name>_act".
enum Act { THROW, CAST, ROLL, FIDGET, CHEER }
## For each: first row, rows, seconds a row is held, and times it repeats.
const ACTS := {Act.THROW: [0, 3, 0.11, 1], Act.CAST: [3, 2, 0.2, 1], Act.ROLL: [5, 4, 0.11, 1], Act.FIDGET: [9, 4, 0.55, 1], Act.CHEER: [13, 3, 0.2, 2]}
const ACT_ROWS := 16

## The row of an action `t` seconds in, or -1 once it is over.
static func act_row(act: int, t: float) -> int:
	var a: Array = ACTS[act]
	var frame := int(t / float(a[2]))
	return a[0] + frame % int(a[1]) if frame < int(a[1]) * int(a[3]) else -1

## The row that shows a living soldier doing this.
static func pose(speed: float, crouching: bool, airborne: bool, hurt: bool, recoil: float, swing: float, melee: bool, reload: float, aiming: bool, phase: float, clock: float) -> int:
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
		if reload >= 0.0 and speed <= 0.3:
			return Row.CRELOAD
		return Row.CWALK + int(turn * CWALK_FRAMES) % CWALK_FRAMES if speed > 0.3 else Row.CROUCH
	if speed > RUN_SPEED:
		return Row.RUN + int(turn * RUN_FRAMES) % RUN_FRAMES
	if recoil > 0.25 and not melee:
		return Row.FIRE if recoil > 0.65 else Row.FIRE2
	# reloading shows even on the walk; only a run hides it
	if reload >= 0.0:
		return Row.RELOAD + clampi(int(reload * RELOAD_FRAMES), 0, RELOAD_FRAMES - 1)
	if speed > 0.3:
		return Row.WALK + int(turn * WALK_FRAMES) % WALK_FRAMES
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
