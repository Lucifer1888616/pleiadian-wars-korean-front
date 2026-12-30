class_name SpawnScreen
extends PanelContainer
## Class and command-post selection.

signal deploy_requested(post: CommandPost, data: Dictionary, hero: bool)

var game: Game
var class_index := 0
var hero := ""
var post_index := -1
var _classes: VBoxContainer
var _map: Control
var _status: Label
var _deploy: Button
var _timer := 0.0
var _parade: Control
var _sheet: Texture2D
var _march := 0.0

func _ready() -> void:
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	add_child(row)
	_classes = VBoxContainer.new()
	row.add_child(_classes)
	if DB.retro():
		_parade = Control.new()
		_parade.custom_minimum_size = Vector2(220, 340)
		_parade.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_parade.draw.connect(_draw_parade)
		row.add_child(_parade)
	var right := VBoxContainer.new()
	row.add_child(right)
	Ui.label("Select a command post", right, 18, Color("#d8b05a"))
	_map = Control.new()
	_map.custom_minimum_size = Vector2(360, 360)
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_map_input)
	right.add_child(_map)
	_status = Ui.label("", right, 15)
	Ui.button("Next command post", _cycle_post, right)
	_deploy = Ui.button("DEPLOY", _on_deploy, right)

func refresh() -> void:
	for c in _classes.get_children():
		_classes.remove_child(c)
		c.queue_free()
	var u := game.player
	var f: Dictionary = DB.factions[u.faction_id]
	Ui.label(f.name, _classes, 20, Color("#d8b05a"))
	var selected: Button = null
	var assault := game.mode_name() == "assault"
	var forced: Variant = game.mode.class_for(u.team) if game.mode else null
	if assault and hero == "":
		hero = game.heroes_for(u.team)[0]
	if forced != null:
		Ui.label("You hunt as a %s" % forced.name, _classes, 16)
	for i in (0 if assault or forced != null else f.classes.size()):
		var c: Dictionary = f.classes[i]
		var locked: bool = not game.class_unlocked(u, c)
		var text: String = c.name + ("  (score %d)" % c.unlock_score if locked else "")
		var on: bool = i == class_index and hero == ""
		var b := Ui.button(("▶ " if on else "") + text, func(): class_index = i; hero = ""; refresh(), _classes, 330)
		b.disabled = locked
		if on:
			selected = b
	if forced == null:
		Ui.label("Heroes", _classes, 14, Color("#d8b05a"))
	if hero != "" and not game.hero_ready(u, hero):
		hero = ""
	for id in (game.heroes_for(u.team) if forced == null else []):
		var h: Dictionary = DB.heroes[id]
		var ready := game.hero_ready(u, id)
		var note := "" if ready else ("  (score %d)" % h.unlock_score if u.score < int(h.unlock_score) else "  (unavailable)")
		var b := Ui.button(("▶ " if hero == id else "") + h.name + note, func(): hero = id; game.preferred_hero = id; refresh(), _classes, 330)
		b.disabled = not ready
		b.tooltip_text = h.title
		if hero == id:
			selected = b
	var chosen: Dictionary = forced if forced != null else (DB.heroes[hero] if hero != "" else f.classes[class_index])
	var key: String = chosen.name if hero != "" else u.faction_id
	_sheet = Sprites.sheet(Sprites.sheet_name(key, "hero" if hero != "" else str(chosen.id)))
	var names: Array = chosen.weapons.map(func(w): return DB.weapons[w].name)
	Ui.label("%s\nHealth %d   Grenades %d" % [", ".join(names), chosen.health, chosen.grenades], _classes, 13)
	if selected and visible:
		selected.grab_focus.call_deferred()
	var mine := game.owned_posts(u.team)
	if post_index < 0 or game.posts[post_index].owner_team != u.team:
		post_index = mine[0].index if mine.size() else -1

## The chosen fighter turning on a plinth: marching, then taking aim.
func _draw_parade() -> void:
	var box := _parade.size
	_parade.draw_rect(Rect2(Vector2.ZERO, box), Color("#2c1410"))
	for i in 14:
		var a := _march * 0.2 + i * TAU / 14.0
		var c := box * Vector2(0.5, 0.55)
		_parade.draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * 400, c + Vector2.from_angle(a + 0.22) * 400]), Color(1.0, 0.45, 0.2, 0.09))
	_parade.draw_rect(Rect2(20, box.y - 34, box.x - 40, 14), Color("#8c7440"))
	_parade.draw_rect(Rect2(20, box.y - 34, box.x - 40, 3), Color("#f0d080"))
	if _sheet == null:
		return
	var turn := int(_march / 1.6) % Sprites.COLUMNS
	var walking := fposmod(_march, 6.4) < 4.0
	var row: int = Sprites.Row.WALK + int(_march * 9.0) % Sprites.WALK_FRAMES if walking else (Sprites.Row.FIRE if fposmod(_march, 0.5) < 0.08 else Sprites.Row.AIM)
	var cell := Vector2(Sprites.CELL)
	var scale := 2.6
	var at := Vector2((box.x - cell.x * scale) * 0.5, box.y - 30 - Sprites.GROUND * scale)
	_parade.draw_texture_rect_region(_sheet, Rect2(at, cell * scale), Rect2(Vector2(turn * cell.x, row * cell.y), cell))

## Controller-friendly alternative to clicking the map.
func _cycle_post() -> void:
	var mine := game.owned_posts(game.player.team)
	if mine.is_empty():
		return
	var at := 0
	for i in mine.size():
		if mine[i].index == post_index:
			at = i
	post_index = mine[(at + 1) % mine.size()].index

func _to_map(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) / game.map.size + Vector2(0.5, 0.5)) * _map.size

func _draw_map() -> void:
	_map.draw_rect(Rect2(Vector2.ZERO, _map.size), Color("#4a4428"))
	for b in game.map.blockers:
		var a := _to_map(Vector3(b.position.x, 0, b.position.y))
		_map.draw_rect(Rect2(a, b.size / game.map.size * _map.size), Color("#8a7c5c"))
	for p in game.posts:
		var at := _to_map(p.position)
		_map.draw_circle(at, 11, CommandPost.COLORS[p.owner_team])
		if p.index == post_index:
			_map.draw_arc(at, 17, 0, TAU, 24, Color.WHITE, 3.0)
		_map.draw_string(ThemeDB.fallback_font, at + Vector2(-90, 30), p.post_name, HORIZONTAL_ALIGNMENT_CENTER, 180, 11)

func _map_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		for p in game.posts:
			if p.owner_team == game.player.team and e.position.distance_to(_to_map(p.position)) < 20.0:
				post_index = p.index

func _on_deploy() -> void:
	var u := game.player
	if post_index < 0 or game.respawn_left(u) > 0.0:
		return
	var data: Dictionary = DB.heroes[hero] if hero != "" else DB.factions[u.faction_id].classes[class_index]
	deploy_requested.emit(game.posts[post_index], data, hero != "")

func _process(delta: float) -> void:
	if not visible or game.player == null:
		return
	_map.queue_redraw()
	if _parade:
		_march += delta
		_parade.queue_redraw()
	_timer -= delta
	if _timer <= 0.0:
		_timer = 1.0
		if post_index < 0 or game.posts[post_index].owner_team != game.player.team:
			refresh()
	var left := game.respawn_left(game.player)
	_deploy.disabled = left > 0.0 or post_index < 0
	_status.text = "Reinforcing in %.0f…" % ceilf(left) if left > 0.0 else ("No command post held!" if post_index < 0 else game.posts[post_index].post_name)
