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
enum Death { BACK, FORWARD, CRUMPLE, BLAST, HEADSHOT, SPIN }
const DEATHS := 6
const DIE_FRAMES := 7
const DIE_STEP := 0.1          # seconds for each frame of a fall
const RUN_SPEED := 4.6
## One-off actions, kept on a third sheet, "<name>_act".
enum Act { THROW, CAST, ROLL, FIDGET, CHEER }
## For each: first row, rows, seconds a row is held, and times it repeats.
const ACTS := {Act.THROW: [0, 3, 0.11, 1], Act.CAST: [3, 2, 0.2, 1], Act.ROLL: [5, 4, 0.11, 1], Act.FIDGET: [9, 4, 0.55, 1], Act.CHEER: [13, 3, 0.2, 2]}
const ACT_ROWS := 16

## Vehicles: 16 angles round, seen from low and from above, each with its frames
## of motion. Turrets are a second sheet so that they train independently.
## cell in pixels; height of the middle of the picture; reach toward the viewer.
const VCOLUMNS := 16
const VPIXEL := 0.042
const VPITCH := [6.0, 30.0]
const VEHICLES := {
	"tank": {"cell": Vector2i(200, 128), "middle": 1.7, "frames": 4, "turret": true, "reach": 3.6},
	"walker": {"cell": Vector2i(150, 176), "middle": 2.8, "frames": 8, "turret": true, "reach": 2.2},
	"hover": {"cell": Vector2i(200, 128), "middle": 1.6, "frames": 4, "turret": true, "reach": 3.0},
	"saucer": {"cell": Vector2i(200, 112), "middle": 0.9, "frames": 4, "turret": false, "reach": 3.4},
	"turret": {"cell": Vector2i(128, 104), "middle": 1.1, "frames": 1, "turret": true, "reach": 1.9},
	"relay": {"cell": Vector2i(80, 112), "middle": 1.8, "frames": 4, "turret": false, "reach": 1.1},
}

static func vehicle_column(to_camera: Vector3) -> int:
	return posmod(int(round(atan2(to_camera.x, -to_camera.z) / (TAU / VCOLUMNS))), VCOLUMNS)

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
		_cache[name] = _lighten(load(path)) if ResourceLoader.exists(path) else null
	return _cache[name]

## The art has a small palette, so sheets are held in 16-bit colour: half the
## video memory with nothing to see for it.
static func _lighten(texture: Texture2D) -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return texture
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA4444)
	return ImageTexture.create_from_image(image)

## Which column shows a figure whose own frame sees the camera at `to_camera`.
static func column(to_camera: Vector3) -> int:
	return posmod(int(round(atan2(to_camera.x, -to_camera.z) / (TAU / COLUMNS))), COLUMNS)
