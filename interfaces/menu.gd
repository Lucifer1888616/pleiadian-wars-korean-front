class_name Menu
extends Control
## Main menu, Instant Action setup, lore codex and settings.

signal start_battle(config: Dictionary)
signal start_mission(id: String)

var _panel: PanelContainer
var _box: VBoxContainer
var _t := 0.0
var _posters: Array[Texture2D] = []
var choice := {"map": "kaesong", "factions": ["kpa", "rok"], "bots": 32, "difficulty": 1.0, "tickets": 150, "heroes": true, "friendly_fire": false, "player_team": 0, "mode": "conquest"}

func _ready() -> void:
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in [1, 0, 3]:
		_posters.append(load("res://assets/textures/poster_%d.png" % i))
	_panel = PanelContainer.new()
	_panel.position = Vector2(60, 180)
	add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	_panel.add_child(_box)
	show_main()

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1a0e0a"))
	var c := Vector2(size.x * 0.72, size.y * 0.56)
	for i in 24:
		var a := _t * 0.04 + i * TAU / 24.0
		draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * 1600, c + Vector2.from_angle(a + 0.13) * 1600]), Color("#3a140e"))
	for r in [90, 180, 270]:
		draw_arc(c, r, 0, TAU, 64, Color(0.4, 0.8, 0.5, 0.25), 2.0)
	draw_line(c, c + Vector2.from_angle(_t * 1.3) * 270, Color(0.5, 1.0, 0.6, 0.5), 3.0)
	for i in 3:
		var p := Vector2(size.x - 690 + i * 222, 250 + sin(_t * 0.6 + i * 2.0) * 8.0)
		if p.x > 460:
			draw_texture_rect(_posters[i], Rect2(p, Vector2(205, 273)), false)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(60, 80), "THE PLEIADIAN WARS", HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Color("#f0c860"))
	draw_string(font, Vector2(62, 120), "THE KOREAN FRONT  ·  War of the Seven Stars and the Black Cube  ·  1957", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#f0e4c0"))
	draw_string(font, Vector2(62, size.y - 20), "Alternate-history fiction. Early playable build.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#a89878"))

func _clear() -> void:
	(func(): Ui.focus_first(_box)).call_deferred()
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()

func show_main() -> void:
	_clear()
	Ui.button("CAMPAIGN", show_campaign, _box, 360)
	Ui.button("CONQUEST RUN", show_run, _box, 360)
	Ui.button("INSTANT ACTION", show_setup, _box, 360)
	Ui.button("CODEX", show_codex, _box, 360)
	Ui.button("SETTINGS", show_settings, _box, 360)
	Ui.button("QUIT", func(): get_tree().quit(), _box, 360)

func _option(label: String, items: Array, values: Array, current: Variant, on_pick: Callable) -> void:
	var row := HBoxContainer.new()
	_box.add_child(row)
	Ui.label(label, row).custom_minimum_size.x = 160
	var o := OptionButton.new()
	o.custom_minimum_size.x = 300
	for i in items.size():
		o.add_item(items[i])
		if values[i] == current:
			o.select(i)
	o.item_selected.connect(func(i): on_pick.call(values[i]))
	row.add_child(o)

## One act at a time; opens on the act holding the next unfinished mission.
func show_campaign(which := 0) -> void:
	_clear()
	_panel.position.y = 180
	var acts := Campaign.acts()
	var done := Campaign.progress()
	var every := Campaign.missions()
	if which == 0:
		which = Campaign.act_of(every[mini(done, every.size() - 1)].id)
	var before := 0
	var roman := ["I", "II", "III", "IV", "V", "VI"]
	for i in which - 1:
		before += acts[i].missions.size()
	var act: Dictionary = acts[which - 1]
	Ui.label("ACT %s — %s" % [roman[which - 1], str(act.title).to_upper()], _box, 20, Color("#d8b05a"))
	var list: Array = act.missions
	for i in list.size():
		var id: String = list[i].id
		var number := before + i
		var mark := "✓ " if number < done else ""
		var b := Ui.button("%s%d. %s" % [mark, number + 1, list[i].title], show_briefing.bind(id), _box, 420)
		b.disabled = number > done
	# the other acts, below the list so that a gamepad starts on a mission
	var row := HBoxContainer.new()
	_box.add_child(row)
	for i in acts.size():
		var tab := Ui.button("Act %s" % roman[i], show_campaign.bind(i + 1), row, 100)
		tab.disabled = i + 1 == which
	Ui.button("Back", show_main, _box)

func show_briefing(id: String) -> void:
	_clear()
	_panel.position.y = 180
	var m := Campaign.mission(id)
	Ui.label(m.title, _box, 24, Color("#d8b05a"))
	Ui.label(DB.maps[m.map].name, _box, 14)
	var text := Ui.label(m.briefing, _box, 17)
	text.custom_minimum_size.x = 460
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_option("Difficulty", ["Recruit", "Veteran", "Elite"], [0.6, 1.0, 1.7], choice.difficulty, func(v): choice.difficulty = v)
	Ui.button("BEGIN MISSION", func(): start_mission.emit(id), _box)
	Ui.button("Back", show_campaign.bind(Campaign.act_of(id)), _box)

func show_setup() -> void:
	_clear()
	var ids: Array = DB.maps.keys()
	_option("Mode", Mode.NAMES.values(), Mode.NAMES.keys(), choice.mode, func(v): choice.mode = v)
	_option("Battlefield", ids.map(func(i): return DB.maps[i].name), ids, choice.map, func(v): choice.map = v)
	for side in 2:
		var fids: Array = DB.factions.keys().filter(func(f): return int(DB.factions[f].side) == side)
		_option("Northern force" if side == 0 else "Southern force", fids.map(func(f): return DB.factions[f].name), fids, choice.factions[side], func(v): choice.factions[side] = v)
	_option("Fight for", ["Northern Radiant Alliance", "Southern Obsidian Alliance"], [0, 1], choice.player_team, func(v): choice.player_team = v)
	_option("Combatants", ["16", "32", "64", "128"], [16, 32, 64, 128], choice.bots, func(v): choice.bots = v)
	_option("Difficulty", ["Recruit", "Veteran", "Elite"], [0.6, 1.0, 1.7], choice.difficulty, func(v): choice.difficulty = v)
	_option("Pace", ["Tactical (slower)", "Arcade (fast)"], ["tactical", "arcade"], DB.settings.pace, func(v): DB.settings.pace = v; DB.save_settings())
	_option("Reinforcements", ["75", "150", "300"], [75, 150, 300], choice.tickets, func(v): choice.tickets = v)
	_option("Heroes", ["On", "Off"], [true, false], choice.heroes, func(v): choice.heroes = v)
	_option("Friendly fire", ["Off", "On"], [false, true], choice.friendly_fire, func(v): choice.friendly_fire = v)
	Ui.button("BEGIN BATTLE", func():
		var cfg := choice.duplicate(true)
		if cfg.mode == "assault":
			cfg.tickets = 30
			cfg.bots = mini(cfg.bots, 16)
		elif cfg.mode == "hunt":
			cfg.tickets = 50
		start_battle.emit(cfg), _box)
	Ui.button("Back", show_main, _box)
	_panel.position.y = 140

## The roguelite conquest: pick an upgrade after a win, then the next battle.
func show_run() -> void:
	_clear()
	_panel.position.y = 160
	var state := Run.load_run()
	Ui.label("CONQUEST RUN", _box, 24, Color("#d8b05a"))
	if state.is_empty() or state.over:
		if not state.is_empty():
			Ui.label("The peninsula is yours. The run is won." if state.won else "Your army is spent. The run ended at battle %d of %d." % [int(state.stage) + 1, Run.STAGES], _box, 16)
		var intro := Ui.label("Six battles with one army. Win to earn an upgrade; lose a Conquest, or run out of soldiers, and it is over.  Furthest so far: %d." % Run.best(), _box, 15)
		intro.custom_minimum_size.x = 460
		intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Ui.button("Begin a new run", func():
			Run.begin()
			show_run(), _box, 360)
	else:
		Ui.label("Battle %d of %d      Reinforcements %d" % [int(state.stage) + 1, Run.STAGES, int(state.strength)], _box, 18)
		if not state.perks.is_empty():
			var held := Ui.label("Upgrades: " + ", ".join(state.perks.map(func(p): return Run.PERKS[p][0])), _box, 13)
			held.custom_minimum_size.x = 460
			held.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if not state.offers.is_empty():
			Ui.label("Choose one upgrade", _box, 16, Color("#d8b05a"))
			for p in state.offers:
				Ui.button("%s — %s" % [Run.PERKS[p][0], Run.PERKS[p][1]], func():
					Run.choose(state, p)
					show_run(), _box, 460)
		else:
			Ui.label("Choose the next battle", _box, 16, Color("#d8b05a"))
			for o in Run.offers(state):
				Ui.button(Run.describe(o), func(): start_battle.emit(Run.config(state, o)), _box, 460)
		Ui.button("Give up this run", func():
			state.over = true
			Run.store(state)
			show_run(), _box, 360)
	Ui.button("Back", show_main, _box)

func show_codex() -> void:
	_clear()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_box.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(290, 440)
	row.add_child(scroll)
	var list := VBoxContainer.new()
	scroll.add_child(list)
	var body := RichTextLabel.new()
	body.custom_minimum_size = Vector2(620, 440)
	body.add_theme_color_override("default_color", Color("#f0e4c0"))
	body.text = "Choose an entry."
	row.add_child(body)
	for e in DB.lore.get("entries", []):
		Ui.button(e.name, func():
			var origin: String = "Book canon — " + e.source if e.canon else "Game-specific lore (not in the three volumes)"
			body.text = "%s\n%s\n%s\n\n%s" % [e.name.to_upper(), e.category, origin, e.text], list, 270)
	Ui.button("Back", show_main, _box)
	_panel.position.y = 140

func show_settings() -> void:
	_clear()
	for spec in [["Look sensitivity", "sensitivity", 0.2, 3.0], ["Effects volume", "volume", 0.0, 1.0], ["Music volume", "music", 0.0, 1.0]]:
		var row := HBoxContainer.new()
		_box.add_child(row)
		Ui.label(spec[0], row).custom_minimum_size.x = 160
		var s := HSlider.new()
		s.custom_minimum_size = Vector2(260, 24)
		s.min_value = spec[2]
		s.max_value = spec[3]
		s.step = 0.05
		s.value = DB.settings[spec[1]]
		s.value_changed.connect(func(v): DB.settings[spec[1]] = v)
		row.add_child(s)
	_option("Invert look", ["No", "Yes"], [false, true], DB.settings.invert_y, func(v): DB.settings.invert_y = v)
	_option("Graphics", ["Retro first-person", "PlayStation 2", "Enhanced (heavier)"], ["retro", "ps2", "enhanced"], DB.settings.style, func(v): DB.settings.style = v)
	Ui.label("WASD move · Shift sprint · Space jump · C crouch · Alt roll\nMouse fire/zoom · R reload · F swap · G grenade · Q ability\nE enter/exit · X switch seat · V first/third person · H hero\nTab scores · T squad follow · Esc pause. Gamepads are mapped as well.", _box, 14)
	Ui.button("Back", func(): DB.save_settings(); show_main(), _box)
