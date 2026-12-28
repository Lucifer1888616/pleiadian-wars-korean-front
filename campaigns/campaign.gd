class_name Campaign
## Mission data and saved progress.

static var save_path := "user://campaign.cfg"

const ACTS := ["res://campaigns/act1.json", "res://campaigns/act2.json", "res://campaigns/act3.json", "res://campaigns/act4.json"]

static func acts() -> Array:
	return ACTS.map(func(path): return DB.read_json(path))

## Every mission of every act, in story order.
static func missions() -> Array:
	var out: Array = []
	for a in acts():
		out.append_array(a.get("missions", []))
	return out

## The act (1, 2, ...) a mission belongs to, or 0.
static func act_of(id: String) -> int:
	for a in acts():
		for m in a.get("missions", []):
			if m.id == id:
				return int(a.act)
	return 0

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
	var m := mission(id)
	return {"map": m.map, "mission": id, "factions": ["kpa", str(m.get("enemy", "rok"))], "ally": str(m.get("ally", "")), "player_team": 0, "difficulty": difficulty,
		"tickets": int(m.lives), "heroes": true, "friendly_fire": false, "spectate": false}
