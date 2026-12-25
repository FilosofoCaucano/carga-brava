class_name UiKit
extends RefCounted
## Shared look: Overpass (a road-sign typeface), dark rounded panels and traffic-yellow accents.

const INK := Color(0.07, 0.095, 0.105, 0.86)
const INK_SOLID := Color(0.105, 0.14, 0.153)
const PANEL := Color(0.132, 0.17, 0.184)
const CARD := Color(0.17, 0.21, 0.225)
const YELLOW := Color(0.961, 0.722, 0.11)
const WHITE := Color(0.96, 0.965, 0.95)
const MUTED := Color(0.68, 0.73, 0.74)
const RED := Color(0.94, 0.33, 0.24)
const GREEN := Color(0.36, 0.77, 0.42)

static var _fonts := {}


static func font(weight := 600) -> Font:
	if not _fonts.has(weight):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/Overpass.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = f
	return _fonts[weight]


static func box(color: Color, radius := 14, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(600)
	t.default_font_size = 22
	t.set_color("font_color", "Label", WHITE)
	t.set_stylebox("panel", "PanelContainer", box(INK))
	for state: Array in [["normal", CARD], ["hover", CARD.lightened(0.08)], ["pressed", CARD.darkened(0.2)], ["disabled", CARD.darkened(0.1)]]:
		t.set_stylebox(state[0], "Button", box(state[1], 12, 12))
	var focus := box(Color.TRANSPARENT, 12, 12)
	focus.border_color = YELLOW
	focus.set_border_width_all(3)
	t.set_stylebox("focus", "Button", focus)
	t.set_font("font", "Button", font(700))
	t.set_color("font_color", "Button", WHITE)
	t.set_color("font_hover_color", "Button", WHITE)
	t.set_color("font_pressed_color", "Button", WHITE)
	t.set_color("font_focus_color", "Button", WHITE)
	t.set_color("font_disabled_color", "Button", MUTED.darkened(0.25))
	return t


static func label(text: String, size := 22, weight := 600, color := WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_font_override("font", font(weight))
	l.add_theme_color_override("font_color", color)
	return l


static func paragraph(text: String, size := 20, color := MUTED) -> Label:
	var l := label(text, size, 500, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Button at least 56 px tall, comfortable for a thumb. `primary` paints it yellow.
static func button(text: String, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 56)
	# Lets a finger that lands on the button still scroll the list behind it.
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(action)
	if primary:
		for state: Array in [["normal", YELLOW], ["hover", YELLOW.lightened(0.15)], ["pressed", YELLOW.darkened(0.15)]]:
			b.add_theme_stylebox_override(state[0], box(state[1], 12, 12))
		for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(key, INK_SOLID)
	return b


static func bar(value: float, height := 10) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size.y = height
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.0
	b.value = value
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", box(CARD, height / 2, 0))
	b.add_theme_stylebox_override("fill", box(YELLOW, height / 2, 0))
	return b


static func row(separation := 10) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", separation)
	return r


static func column(separation := 10) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", separation)
	return c
