class_name Ui
## Shared widgets for the mid-century interface theme.

static func theme() -> Theme:
	var t := Theme.new()
	for state in [["normal", Color("#2c1c14")], ["hover", Color("#6a2018")], ["pressed", Color("#8c2a1c")], ["disabled", Color("#1c1814")], ["focus", Color(1.0, 0.85, 0.3, 0.12)]]:
		var s := StyleBoxFlat.new()
		s.bg_color = state[1]
		s.border_color = Color("#d8b05a")
		s.set_border_width_all(2)
		s.set_content_margin_all(5)
		if state[0] == "focus":
			s.border_color = Color("#fff0a0")
			s.set_border_width_all(3)
		for type in ["Button", "OptionButton", "CheckButton"]:
			t.set_stylebox(state[0], type, s)
	for type in ["Button", "Label", "OptionButton", "CheckButton"]:
		t.set_color("font_color", type, Color("#f0e4c0"))
	t.set_font_size("font_size", "Button", 15)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.07, 0.05, 0.04, 0.9)
	panel.border_color = Color("#d8b05a")
	panel.set_border_width_all(2)
	panel.set_content_margin_all(18)
	t.set_stylebox("panel", "PanelContainer", panel)
	return t

static func button(text: String, action: Callable, parent: Control, width := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.x = width
	b.pressed.connect(action)
	parent.add_child(b)
	return b

static func label(text: String, parent: Control, size := 16, color := Color("#f0e4c0")) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

## Give controller and keyboard users somewhere to start.
static func focus_first(root: Node) -> bool:
	if root is Button and not root.disabled:
		root.grab_focus()
		return true
	for c in root.get_children():
		if focus_first(c):
			return true
	return false
