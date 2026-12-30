class_name Menu
extends Control
## Main menu, Instant Action setup, lore codex and settings.

signal start_battle(config: Dictionary)
signal start_mission(id: String)

var _panel: PanelContainer
var _box: VBoxContainer
var _t := 0.0
var choice := {"map": "kaesong", "factions": ["kpa", "rok"], "bots": 32, "difficulty": 1.0, "tickets": 150, "heroes": true, "friendly_fire": false, "player_team": 0, "mode": "conquest"}

const ORDERS := {"CAMPAIGN": "Four acts, twenty-two operations. From Kaesong to the Hollow Mountain.",
	"CONQUEST RUN": "Six battles. One army. No second chances.",
	"INSTANT ACTION": "Conquest, Capture the Flag, Hero Assault or Hunt, on any front.",
	"CODEX": "Intelligence files: what the books say, and what is new to this war.",
	"SETTINGS": "Controls, sound and graphics.",
	"QUIT": "Stand down."}
const SUB_TOP := 132.0

var _logo: Texture2D
var _strip: Texture2D
var _tank: Texture2D
var _saucer: Texture2D
var _walker: Texture2D
var _troops: Texture2D
var _embers: Array = []
var _order := ""
var _main := false

func _ready() -> void:
	theme = Ui.menu_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo = load("res://assets/menu/logo.png")
	_strip = load("res://assets/menu/banner_kr.png")
	_tank = load("res://assets/sprites/menu_tank.png")
	_saucer = load("res://assets/sprites/menu_saucer.png")
	_walker = load("res://assets/sprites/menu_walker.png")
	_troops = Sprites.sheet("kpa_rifleman")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 90:
		_embers.append([rng.randf(), rng.randf(), rng.randf_range(0.02, 0.09), rng.randf_range(1.0, 3.0), rng.randf() * TAU])
	_panel = PanelContainer.new()
	_panel.position = Vector2(56, 222)
	add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	_panel.add_child(_box)
	show_main()

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _poly(points: Array, top: Color, bottom: Color) -> void:
	var lo := INF
	var hi := -INF
	for p in points:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	var colors := PackedColorArray()
	for p in points:
		colors.append(top.lerp(bottom, (p.y - lo) / maxf(hi - lo, 1.0)))
	draw_polygon(PackedVector2Array(points), colors)

func _star(c: Vector2, r: float, colour: Color, turn := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(turn - PI * 0.5 + i * PI / 5.0) * (r if i % 2 == 0 else r * 0.42))
	draw_colored_polygon(pts, colour)

## The bulletin running along the foot of the screen.
func _ticker(font: Font) -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, h - 30, w, 30), Color("#8c140a"))
	draw_rect(Rect2(0, h - 30, w, 2), Color("#f0c040"))
	var line := "GENERAL MOBILISATION  ◆  THE SEVEN STARS STAND OVER PAEKTU  ◆  HOLD THE PENINSULA  ◆  ALTERNATE-HISTORY FICTION  ◆  "
	var length := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var x := -fposmod(_t * 60.0, length)
	while x < w:
		draw_string(font, Vector2(x, h - 10), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#f8e8c0"))
		x += length

## The poster behind the orders: a red sky, searchlights, the mountains, craft
## overhead, armour on the skyline and a column marching past.
func _draw() -> void:
	var w := size.x
	var h := size.y
	var ground := h - 96.0
	_poly([Vector2(0, 0), Vector2(w, 0), Vector2(w, ground), Vector2(0, ground)], Color("#140406"), Color("#c4481c"))
	# the rising sun and its rays
	var sun := Vector2(w * 0.68, ground - 205.0)
	for i in 28:
		var a := _t * 0.03 + i * TAU / 28.0
		draw_colored_polygon(PackedVector2Array([sun, sun + Vector2.from_angle(a) * 1700, sun + Vector2.from_angle(a + 0.11) * 1700]), Color(1.0, 0.55, 0.15, 0.085))
	draw_circle(sun, 138, Color(1.0, 0.6, 0.2, 0.25))
	draw_circle(sun, 112, Color("#f0a030"))
	draw_circle(sun, 92, Color("#ffcc58"))
	# the seven stars
	for i in 7:
		var a := PI * (1.13 + i * 0.123)
		_star(sun + Vector2.from_angle(a) * 215.0, 13.0 * (1.0 + 0.18 * sin(_t * 2.0 + i * 0.9)), Color("#fff0c0"))
	# searchlights
	for beam in [[w * 0.36, 0.55, 0.0], [w * 0.86, 0.4, 2.1], [w * 0.55, 0.7, 4.0]]:
		var foot := Vector2(beam[0], ground)
		var a := -PI * 0.5 + sin(_t * float(beam[1]) + float(beam[2])) * 0.55
		_poly([foot, foot + Vector2.from_angle(a - 0.055) * 1100, foot + Vector2.from_angle(a + 0.055) * 1100], Color(1.0, 0.95, 0.75, 0.0), Color(1.0, 0.95, 0.75, 0.3))
	# two ranges of mountains
	for layer in [[132.0, 66.0, Color("#5c1c14"), 0.0071], [70.0, 36.0, Color("#2c0c0a"), 0.0123]]:
		var pts: Array = [Vector2(0, ground)]
		var x := 0.0
		while x <= w + 40.0:
			var f: float = layer[3]
			pts.append(Vector2(x, ground - float(layer[0]) - sin(x * f) * float(layer[1]) * 0.6 - absf(sin(x * f * 2.7 + 1.3)) * float(layer[1]) * 0.5))
			x += 40.0
		pts.append(Vector2(w + 40.0, ground))
		draw_colored_polygon(PackedVector2Array(pts), layer[2])
	# saucers on patrol
	for craft in [[0.0, 120.0, 1.0, 26.0], [0.47, 215.0, 0.55, 40.0]]:
		var x := fposmod(float(craft[0]) * w + _t * float(craft[3]), w + 420.0) - 300.0
		var at := Vector2(x, float(craft[1]) + sin(_t * 1.3 + float(craft[0]) * 9.0) * 8.0)
		var sc: float = craft[2]
		_poly([at + Vector2(165, 92) * sc, at + Vector2(195, 92) * sc, Vector2(at.x + 300 * sc, ground), Vector2(at.x + 60 * sc, ground)], Color(0.6, 1.0, 0.8, 0.16), Color(0.6, 1.0, 0.8, 0.0))
		draw_texture_rect(_saucer, Rect2(at, _saucer.get_size() * sc), false, Color(0.62, 0.5, 0.46))
	# a walker and armour advancing on the skyline
	var shade := Color(0.2, 0.07, 0.05)
	draw_texture_rect(_walker, Rect2(Vector2(w * 0.76 - fposmod(_t * 6.0, 120.0), ground - 290), _walker.get_size()), false, shade.lightened(0.1))
	for i in 4:
		var x := fposmod(i * 340.0 + _t * 17.0, w + 500.0) - 330.0
		var at := Vector2(x, ground - 172.0 + sin(_t * 9.0 + i) * 1.2)
		draw_texture_rect(_tank, Rect2(at + Vector2(-2, -3), _tank.get_size() * 0.82), false, Color(1.5, 0.5, 0.18))
		draw_texture_rect(_tank, Rect2(at, _tank.get_size() * 0.82), false, shade)
	# the ground, and the column marching
	_poly([Vector2(0, ground), Vector2(w, ground), Vector2(w, h), Vector2(0, h)], Color("#1c0806"), Color("#060202"))
	draw_rect(Rect2(0, ground - 2, w, 3), Color("#f08030"))
	var step := int(_t * 8.0)
	for rank in [[0.86, 62.0, 30.0, Color(0.42, 0.15, 0.1), ground - 88.0], [1.32, 132.0, 50.0, Color(0.62, 0.4, 0.3), h - 172.0]]:
		var sc: float = rank[0]
		var gap: float = rank[1]
		var cell := Vector2(Sprites.CELL) * sc
		var count := int(w / gap) + 3
		for i in count:
			var x := fposmod(i * gap + _t * float(rank[2]), count * gap) - gap * 2.0
			var frame := Sprites.Row.WALK + posmod(step + i * 3, Sprites.WALK_FRAMES)
			var region := Rect2(Vector2(2 * Sprites.CELL.x, frame * Sprites.CELL.y), Vector2(Sprites.CELL))
			var at := Vector2(x, float(rank[4]))
			# a rim of firelight, then the figure in shadow
			draw_texture_rect_region(_troops, Rect2(at + Vector2(3, -2), cell), region, Color(1.8, 0.7, 0.25))
			draw_texture_rect_region(_troops, Rect2(at, cell), region, rank[3])
	# war banners hanging at the right
	for b in [[w - 112.0, 0.0], [w - 236.0, 1.7]]:
		var x: float = b[0]
		var left: Array = []
		var right: Array = []
		for k in 13:
			var sway := sin(_t * 1.8 + k * 0.5 + float(b[1])) * k * 0.6
			left.append(Vector2(x + sway, k * 26.0))
			right.append(Vector2(x + 84.0 + sway, k * 26.0))
		var cloth: Array = left.duplicate()
		cloth.append(Vector2(left[12].x + 42.0, left[12].y - 34.0))
		right.reverse()
		cloth.append_array(right)
		_poly(cloth, Color("#8c1208"), Color("#c42414"))
		draw_polyline(PackedVector2Array(left), Color("#e8b848"), 3.0)
		_star(Vector2(x + 42.0 + sin(_t * 1.8 + 3.0 + float(b[1])) * 3.6, 150), 27, Color("#f8cc50"))
	# embers on the wind
	for e in _embers:
		var y := fposmod(float(e[1]) * h - _t * float(e[2]) * h, h)
		var x := fposmod(float(e[0]) * w + sin(_t * 0.8 + float(e[4])) * 30.0 + _t * 12.0, w)
		draw_rect(Rect2(x, y, e[3], e[3]), Color(1.0, 0.62, 0.2, 0.25 + 0.6 * y / h))
	# the title: full on the front page, smaller elsewhere
	var font := ThemeDB.fallback_font
	if _main:
		draw_texture(_logo, Vector2(52, 16))
		draw_texture(_strip, Vector2(56, 16 + _logo.get_height() + 2))
		var year := Vector2(72 + _strip.get_width(), 46 + _logo.get_height())
		draw_string_outline(font, year, "THE KOREAN FRONT · 1957", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color(0, 0, 0, 0.8))
		draw_string(font, year, "THE KOREAN FRONT · 1957", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#f8e0a8"))
	else:
		draw_texture_rect(_logo, Rect2(Vector2(52, 10), _logo.get_size() * 0.72), false)
	# a star marks the order under the pointer, and its brief runs below
	var chosen := get_viewport().gui_get_focus_owner()
	if _main and chosen and _box.is_ancestor_of(chosen):
		_star(Vector2(34, chosen.global_position.y + chosen.size.y * 0.5), 12, Color("#f8cc50"), _t * 1.5)
		var key: String = str(chosen.get_meta("order", ""))
		if key != "":
			_order = key
	_ticker(font)
	if _order != "" and _main:
		var at := Vector2(56, _panel.position.y + _panel.size.y + 28)
		draw_string_outline(font, at, ORDERS[_order], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 7, Color(0, 0, 0, 0.85))
		draw_string(font, at, ORDERS[_order], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#f8e8c0"))

func _clear() -> void:
	_main = false
	_panel.position.y = SUB_TOP
	_panel.reset_size.call_deferred()
	(func():
		Ui.focus_first(_box)
		_wire(_box)).call_deferred()
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()

## Every button ticks when reached and strikes when chosen.
func _wire(node: Node) -> void:
	if node is Button and not node.has_meta("wired"):
		node.set_meta("wired", true)
		node.focus_entered.connect(func(): Sfx.play_ui("ui_move", 60))
		node.mouse_entered.connect(func():
			if not node.disabled:
				node.grab_focus())
		node.pressed.connect(func(): Sfx.play_ui("ui_press"))
	for c in node.get_children():
		_wire(c)

func show_main() -> void:
	_clear()
	_main = true
	_panel.position.y = 222
	var number := 1
	for spec in [["CAMPAIGN", show_campaign], ["CONQUEST RUN", show_run], ["INSTANT ACTION", show_setup], ["CODEX", show_codex], ["SETTINGS", show_settings], ["QUIT", func(): get_tree().quit()]]:
		var b := Ui.button("%02d    %s" % [number, spec[0]], spec[1], _box, 340)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 42
		b.set_meta("order", spec[0])
		number += 1

func _option(label: String, items: Array, values: Array, current: Variant, on_pick: Callable, into: Control = null, width := 300) -> void:
	var row := HBoxContainer.new()
	(into if into else _box).add_child(row)
	Ui.label(label, row).custom_minimum_size.x = 160 if into == null else 128
	var o := OptionButton.new()
	o.custom_minimum_size.x = width
	o.fit_to_longest_item = false
	o.clip_text = true
	for i in items.size():
		o.add_item(items[i])
		if values[i] == current:
			o.select(i)
	o.item_selected.connect(func(i): on_pick.call(values[i]))
	row.add_child(o)

## One act at a time; opens on the act holding the next unfinished mission.
func show_campaign(which := 0) -> void:
	_clear()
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
	Ui.label("BATTLE ORDERS", _box, 24, Color("#d8b05a"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 8)
	_box.add_child(grid)
	_option("Mode", Mode.NAMES.values(), Mode.NAMES.keys(), choice.mode, func(v): choice.mode = v, grid, 352)
	_option("Battlefield", ids.map(func(i): return DB.maps[i].name), ids, choice.map, func(v): choice.map = v, grid, 352)
	for side in 2:
		var fids: Array = DB.factions.keys().filter(func(f): return int(DB.factions[f].side) == side)
		_option("Northern force" if side == 0 else "Southern force", fids.map(func(f): return DB.factions[f].name), fids, choice.factions[side], func(v): choice.factions[side] = v, grid, 352)
	_option("Fight for", ["Northern Radiant Alliance", "Southern Obsidian Alliance"], [0, 1], choice.player_team, func(v): choice.player_team = v, grid, 352)
	_option("Combatants", ["16", "32", "64", "128"], [16, 32, 64, 128], choice.bots, func(v): choice.bots = v, grid, 352)
	_option("Difficulty", ["Recruit", "Veteran", "Elite"], [0.6, 1.0, 1.7], choice.difficulty, func(v): choice.difficulty = v, grid, 352)
	_option("Pace", ["Tactical (slower)", "Arcade (fast)"], ["tactical", "arcade"], DB.settings.pace, func(v): DB.settings.pace = v; DB.save_settings(), grid, 352)
	_option("Reinforcements", ["75", "150", "300"], [75, 150, 300], choice.tickets, func(v): choice.tickets = v, grid, 352)
	_option("Heroes", ["On", "Off"], [true, false], choice.heroes, func(v): choice.heroes = v, grid, 352)
	_option("Friendly fire", ["Off", "On"], [false, true], choice.friendly_fire, func(v): choice.friendly_fire = v, grid, 352)
	Ui.button("BEGIN BATTLE", func():
		var cfg := choice.duplicate(true)
		if cfg.mode == "assault":
			cfg.tickets = 30
			cfg.bots = mini(cfg.bots, 16)
		elif cfg.mode == "hunt":
			cfg.tickets = 50
		start_battle.emit(cfg), _box)
	Ui.button("Back", show_main, _box)

## The roguelite conquest: pick an upgrade after a win, then the next battle.
func show_run() -> void:
	_clear()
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
