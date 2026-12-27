extends Node
## Data registry. Loads the base JSON, then merges mods from res://mods and user://mods.

var weapons := {}
var factions := {}
var heroes := {}
var vehicles := {}
var maps := {}
var lore := {}
var errors: PackedStringArray = []
var settings := {"sensitivity": 1.0, "volume": 0.8, "music": 0.5, "invert_y": false, "style": "front", "pace": "tactical"}

func _ready() -> void:
	load_all()
	_setup_input()
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		for k in settings:
			settings[k] = cfg.get_value("settings", k, settings[k])
		# the default look has changed; older saves are moved to it once
		if not cfg.has_section_key("settings", "look_3"):
			settings.style = "front"

## Per-vertex light, painted textures, 448-line picture.
func ps2() -> bool:
	return settings.style == "ps2"

## Faceted solids in flat colour: the default battlefield look and the poster one.
func abstract() -> bool:
	return settings.style in ["front", "abstract"]

## The default: abstract shapes in muted war colours, haze, glow and bright bolts.
func front() -> bool:
	return settings.style == "front"

## Bold flat colour with ink outlines.
func poster() -> bool:
	return settings.style == "abstract"

func save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in settings:
		cfg.set_value("settings", k, settings[k])
	cfg.set_value("settings", "look_3", true)
	cfg.save("user://settings.cfg")

func read_json(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text)
	if data == null:
		errors.append("Invalid JSON: " + path)
		return {}
	return data

func load_all() -> void:
	errors = []
	weapons = read_json("res://weapons/weapons.json")
	factions = read_json("res://factions/factions.json")
	heroes = read_json("res://heroes/heroes.json")
	vehicles = read_json("res://vehicles/vehicles.json")
	lore = read_json("res://lore/database.json")
	maps = {}
	_load_maps("res://maps")
	for root in ["res://mods", "user://mods"]:
		_load_mods(root)
	validate()

## A mod is a folder holding any of weapons/factions/heroes/vehicles.json and maps/*.json.
func _load_mods(root: String) -> void:
	var dir := DirAccess.open(root)
	if dir == null:
		return
	for mod in dir.get_directories():
		var base: String = root + "/" + mod
		for pair in [["weapons", weapons], ["factions", factions], ["heroes", heroes], ["vehicles", vehicles]]:
			var p: String = base + "/" + str(pair[0]) + ".json"
			if FileAccess.file_exists(p):
				var data: Variant = read_json(p)
				if data is Dictionary:
					pair[1].merge(data, true)
		_load_maps(base + "/maps")

func _load_maps(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	var files := Array(dir.get_files())
	files.sort()
	for f in files:
		if f.ends_with(".json"):
			var m: Dictionary = read_json(path + "/" + f)
			if m.has("id"):
				maps[m["id"]] = m

func validate() -> void:
	for fid in factions:
		var f: Dictionary = factions[fid]
		for c in f.get("classes", []):
			for w in c.get("weapons", []):
				if not weapons.has(w):
					errors.append("%s/%s: unknown weapon %s" % [fid, c.get("id"), w])
		if f.get("heroes", []).is_empty():
			errors.append("%s: no heroes" % fid)
		for h in f.get("heroes", []):
			if not heroes.has(h):
				errors.append("%s: unknown hero %s" % [fid, h])
	for hid in heroes:
		for w in heroes[hid].get("weapons", []):
			if not weapons.has(w):
				errors.append("hero %s: unknown weapon %s" % [hid, w])
	for mid in maps:
		var m: Dictionary = maps[mid]
		if m.get("posts", []).size() < 2:
			errors.append("map %s needs at least two command posts" % mid)
		for v in m.get("vehicles", []):
			if not vehicles.has(v.get("kind", "")) or int(v.get("post", -1)) >= m.get("posts", []).size():
				errors.append("map %s: bad vehicle entry" % mid)
	for e in errors:
		push_warning(e)

func _setup_input() -> void:
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var j := InputEventJoypadButton.new()
		j.button_index = pair[1]
		if not InputMap.action_has_event(pair[0], j):
			InputMap.action_add_event(pair[0], j)
	var keys := {
		"forward": [KEY_W], "back": [KEY_S], "left": [KEY_A], "right": [KEY_D],
		"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "crouch": [KEY_C, KEY_CTRL], "roll": [KEY_ALT],
		"reload": [KEY_R], "grenade": [KEY_G], "ability": [KEY_Q], "use": [KEY_E],
		"view": [KEY_V], "swap": [KEY_F], "order": [KEY_T], "seat": [KEY_X], "scores": [KEY_TAB], "hero": [KEY_H], "menu": [KEY_ESCAPE],
		"fire": [], "zoom": []}
	var buttons := {"jump": JOY_BUTTON_A, "crouch": JOY_BUTTON_B, "reload": JOY_BUTTON_X, "use": JOY_BUTTON_Y,
		"grenade": JOY_BUTTON_RIGHT_SHOULDER, "ability": JOY_BUTTON_LEFT_SHOULDER, "sprint": JOY_BUTTON_LEFT_STICK,
		"view": JOY_BUTTON_RIGHT_STICK, "scores": JOY_BUTTON_BACK, "menu": JOY_BUTTON_START,
		"swap": JOY_BUTTON_DPAD_UP, "roll": JOY_BUTTON_DPAD_DOWN, "hero": JOY_BUTTON_DPAD_RIGHT, "seat": JOY_BUTTON_DPAD_LEFT, "order": JOY_BUTTON_MISC1}
	var axes := {"forward": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0], "left": [JOY_AXIS_LEFT_X, -1.0],
		"right": [JOY_AXIS_LEFT_X, 1.0], "fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "zoom": [JOY_AXIS_TRIGGER_LEFT, 1.0]}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.25)
		for k in keys[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
		if buttons.has(a):
			var b := InputEventJoypadButton.new()
			b.button_index = buttons[a]
			InputMap.action_add_event(a, b)
		if axes.has(a):
			var m := InputEventJoypadMotion.new()
			m.axis = axes[a][0]
			m.axis_value = axes[a][1]
			InputMap.action_add_event(a, m)
	for pair in [["fire", MOUSE_BUTTON_LEFT], ["zoom", MOUSE_BUTTON_RIGHT]]:
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)
