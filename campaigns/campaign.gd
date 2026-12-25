class_name Campaign
## Mission data and saved progress.

static var save_path := "user://campaign.cfg"

static func act() -> Dictionary:
	return DB.read_json("res://campaigns/act1.json")

static func missions() -> Array:
	return act().get("missions", [])

static func mission(id: String) -> Dictionary:
	for m in missions():
		if m.id == id:
			return m
	return {}

## Number of missions completed in order; the next one is unlocked.
static func progress() -> int:
	var cfg := ConfigFile.new()
	return int(cfg.get_value("act1", "done", 0)) if cfg.load(save_path) == OK else 0

static func complete(id: String) -> void:
	var list := missions()
	for i in list.size():
		if list[i].id == id and i + 1 > progress():
			var cfg := ConfigFile.new()
			cfg.load(save_path)
			cfg.set_value("act1", "done", i + 1)
			cfg.save(save_path)

static func next_after(id: String) -> String:
	var list := missions()
	for i in list.size() - 1:
		if list[i].id == id:
			return list[i + 1].id
	return ""

## The battle configuration for a mission.
static func config(id: String, difficulty := 1.0) -> Dictionary:
	return {"map": mission(id).map, "mission": id, "factions": ["kpa", "rok"], "player_team": 0, "difficulty": difficulty,
		"tickets": int(mission(id).lives), "heroes": true, "friendly_fire": false, "spectate": false}
