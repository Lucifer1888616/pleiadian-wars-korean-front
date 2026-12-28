class_name Run
## The roguelite conquest: six battles, a carried army and an upgrade after
## every victory. One defeat that empties the army ends the run.

static var save_path := "user://run.cfg"

const STAGES := 6
const START := 120
const CAP := 250
const PERKS := {
	"armor": ["Plated vests", "+25% health for you"],
	"hotloads": ["Hot loads", "+20% damage for you"],
	"pouches": ["Deep pouches", "+50% spare ammunition"],
	"grenadier": ["Grenadier", "+2 grenades each deployment"],
	"sprinter": ["Forced march", "You move 12% faster"],
	"medic": ["Field dressing", "Your wounds close slowly"],
	"veterans": ["Veteran comrades", "Your side aims far better"],
	"squad": ["Bigger squad", "Three more soldiers follow your order"],
	"herocall": ["Hero's call", "Heroes answer at a score of 5"],
	"reserves": ["Reserves", "+40 reinforcements at once"],
}

static func load_run() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return {}
	return cfg.get_value("run", "state", {})

static func store(state: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(save_path)
	cfg.set_value("run", "state", state)
	cfg.set_value("run", "best", maxi(best(), int(state.get("stage", 0))))
	cfg.save(save_path)

static func best() -> int:
	var cfg := ConfigFile.new()
	return int(cfg.get_value("run", "best", 0)) if cfg.load(save_path) == OK else 0

static func begin(seed_ := -1) -> Dictionary:
	var state := {"seed": seed_ if seed_ >= 0 else randi() % 100000, "stage": 0, "strength": START, "perks": [], "over": false, "won": false, "offers": []}
	store(state)
	return state

static func _rng(state: Dictionary, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(state.seed) * 131 + int(state.stage) * 17 + salt
	return rng

## The battles to choose between at this stage.
static func offers(state: Dictionary) -> Array:
	if int(state.stage) >= STAGES - 1:
		return [{"map": "hollow", "mode": "conquest", "enemy": "kharzathi", "twist": "citadel"}]
	var rng := _rng(state, 1)
	var maps: Array = DB.maps.keys()
	var out: Array = []
	for i in 2:
		var map: String = maps[rng.randi() % maps.size()]
		while out.any(func(o): return o.map == map):
			map = maps[rng.randi() % maps.size()]
		var mode: String = ["conquest", "conquest", "ctf2", "ctf1", "assault", "hunt"][rng.randi() % 6]
		var twist: String = ["", "", "elite", "noheroes", "novehicles"][rng.randi() % 5]
		out.append({"map": map, "mode": mode, "enemy": "kharzathi" if mode == "hunt" or rng.randf() < 0.5 else "rok", "twist": twist})
	return out

static func describe(o: Dictionary) -> String:
	var note: String = {"": "", "elite": " · elite enemy", "noheroes": " · no heroes", "novehicles": " · no vehicles", "citadel": " · the last citadel"}[o.twist]
	return "%s — %s vs %s%s" % [Mode.NAMES[o.mode], DB.maps[o.map].name, DB.factions[o.enemy].short, note]

static func config(state: Dictionary, o: Dictionary) -> Dictionary:
	var stage := int(state.stage)
	var skill := 0.6 + stage * 0.12 + (0.4 if o.twist == "elite" else 0.0) + (0.2 if o.twist == "citadel" else 0.0)
	var cfg := {"map": o.map, "mode": o.mode, "factions": ["kpa", o.enemy], "player_team": 0, "difficulty": skill, "run": true,
		"bots": 16 if o.mode == "assault" else (24 if o.mode == "hunt" else 32), "heroes": o.twist != "noheroes", "vehicles": o.twist != "novehicles",
		"perks": state.perks.duplicate(), "tickets": 150, "friendly_fire": false}
	if o.mode == "conquest":
		cfg.team_tickets = [int(state.strength), 60 + stage * 20 + (60 if o.twist == "citadel" else 0)]
	elif o.mode == "assault":
		cfg.tickets = 20 + stage * 2
	elif o.mode == "hunt":
		cfg.team_tickets = [40, 40 + stage * 6]
	return cfg

## Settles a battle: the army that is left, and the choice of upgrades.
static func finish(state: Dictionary, mode: String, won: bool, remaining: int, deaths: int) -> Dictionary:
	if mode == "conquest":
		state.strength = mini((remaining if won else 0) + (35 if won else 0), CAP)
		if not won:
			state.strength = maxi(int(state.strength), 0)
	else:
		state.strength = mini(int(state.strength) - deaths * 4 + (20 if won else -40), CAP)
	if not won and mode == "conquest" or int(state.strength) <= 0:
		state.over = true
		state.strength = maxi(int(state.strength), 0)
	elif won:
		state.stage = int(state.stage) + 1
		if int(state.stage) >= STAGES:
			state.over = true
			state.won = true
		else:
			var pool: Array = PERKS.keys().filter(func(p): return p == "reserves" or p not in state.perks)
			var rng := _rng(state, 2)
			var picks: Array = []
			while picks.size() < 3 and not pool.is_empty():
				picks.append(pool.pop_at(rng.randi() % pool.size()))
			state.offers = picks
	store(state)
	return state

static func choose(state: Dictionary, perk: String) -> Dictionary:
	if perk == "reserves":
		state.strength = mini(int(state.strength) + 40, CAP)
	else:
		state.perks.append(perk)
	state.offers = []
	store(state)
	return state

## Walking away from a battle costs soldiers.
static func abandon(state: Dictionary) -> Dictionary:
	state.strength = maxi(int(state.strength) - 25, 0)
	state.over = int(state.strength) <= 0
	store(state)
	return state
