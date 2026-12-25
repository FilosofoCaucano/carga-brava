class_name Hud
extends Control
## Everything on screen while driving.

signal map_requested
signal pause_requested
signal camera_requested
signal horn_requested
signal radio_requested
signal low_gear_toggled

var steering := SteeringPad.new()
var left := TouchButton.new("‹")
var right := TouchButton.new("›")
var gas := TouchButton.new()
var brake := TouchButton.new()
var low := TouchButton.new()
var dashboard := Dashboard.new()
var minimap := MapView.new()

var _clock := UiKit.label("08:00", 20, 700)
var _money := UiKit.label("", 20, 700, UiKit.YELLOW)
var _nav := PanelContainer.new()
var _nav_arrow := NavArrow.new()
var _nav_distance := UiKit.label("", 26, 800, UiKit.YELLOW)
var _nav_text := UiKit.label("", 21)
var _message := PanelContainer.new()
var _message_text := UiKit.label("", 22, 700)
var _message_time := 0.0
var _chips := UiKit.row()
var _chip_key := ""
var _tilt_left := TiltWarning.new(-1)
var _tilt_right := TiltWarning.new(1)


## Arrow of the GPS banner.
class NavArrow extends Control:
	var angle := 0.0:
		set(value):
			if absf(angle - value) > 0.01:
				angle = value
				queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(44, 44)

	func _draw() -> void:
		draw_set_transform(size / 2.0, -angle)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -19), Vector2(15, 1), Vector2(6, 1), Vector2(6, 17),
			Vector2(-6, 17), Vector2(-6, 1), Vector2(-15, 1)]), UiKit.YELLOW)


## Red glow on the side towards which the truck is tipping.
class TiltWarning extends Control:
	var side := 1
	var strength := 0.0:
		set(value):
			if not is_equal_approx(strength, value):
				strength = value
				queue_redraw()

	func _init(which: int) -> void:
		side = which
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if strength < 0.02:
			return
		var outer := Color(UiKit.RED, 0.75 * strength)
		var inner := Color(UiKit.RED, 0.0)
		var colors := PackedColorArray([outer, inner, inner, outer]) if side < 0 else PackedColorArray([inner, outer, outer, inner])
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), colors)


func setup(net: RoadNetwork) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.theme()
	_place(_tilt_left, Control.PRESET_LEFT_WIDE, Vector2(0, 0), Vector2(150, 0))
	_place(_tilt_right, Control.PRESET_RIGHT_WIDE, Vector2(-150, 0), Vector2(150, 0))

	var ring := Panel.new()
	var round_box := UiKit.box(UiKit.INK_SOLID, 80, 0)
	ring.add_theme_stylebox_override("panel", round_box)
	ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_place(ring, Control.PRESET_TOP_LEFT, Vector2(20, 16), Vector2(150, 150))
	minimap.setup(net, true)
	minimap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.add_child(minimap)
	var frame := Button.new()
	var line := UiKit.box(Color.TRANSPARENT, 80, 0)
	line.border_color = UiKit.YELLOW
	line.set_border_width_all(6)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		frame.add_theme_stylebox_override(state, line)
	frame.focus_mode = Control.FOCUS_NONE
	frame.pressed.connect(func() -> void: map_requested.emit())
	_place(frame, Control.PRESET_TOP_LEFT, Vector2(17, 13), Vector2(156, 156))
	var under := UiKit.row(12)
	under.add_child(_clock)
	under.add_child(_money)
	for l: Label in [_clock, _money]:
		l.add_theme_constant_override("outline_size", 7)
		l.add_theme_color_override("font_outline_color", UiKit.INK_SOLID)
	_place(under, Control.PRESET_TOP_LEFT, Vector2(24, 174), Vector2(200, 30))

	var banner := UiKit.row(14)
	banner.add_child(_nav_arrow)
	banner.add_child(_nav_distance)
	_nav_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.add_child(_nav_text)
	_nav.add_child(banner)
	_center_top(_nav, 16)
	_message_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_child(_message_text)
	_center_top(_message, 100)
	_message.visible = false

	var corner := UiKit.row(10)
	corner.alignment = BoxContainer.ALIGNMENT_END
	for item: Array in [["radio", radio_requested], ["camera", camera_requested], ["horn", horn_requested], ["pause", pause_requested]]:
		corner.add_child(_icon_button(item[0], item[1]))
	_place(corner, Control.PRESET_TOP_RIGHT, Vector2(-284, 16), Vector2(264, 58))

	_place(steering, Control.PRESET_BOTTOM_LEFT, Vector2(0, -330), Vector2(470, 330))
	_place(left, Control.PRESET_BOTTOM_LEFT, Vector2(28, -150), Vector2(120, 122))
	_place(right, Control.PRESET_BOTTOM_LEFT, Vector2(162, -150), Vector2(120, 122))
	_place(gas, Control.PRESET_BOTTOM_RIGHT, Vector2(-134, -178), Vector2(112, 156))
	_place(brake, Control.PRESET_BOTTOM_RIGHT, Vector2(-258, -132), Vector2(112, 110))
	_place(low, Control.PRESET_BOTTOM_RIGHT, Vector2(-258, -208), Vector2(112, 64))
	low.pressed.connect(func() -> void: low_gear_toggled.emit())
	_place(dashboard, Control.PRESET_CENTER_BOTTOM, Vector2(-165, -122), Vector2(330, 104))
	_chips.alignment = BoxContainer.ALIGNMENT_CENTER
	_place(_chips, Control.PRESET_CENTER_BOTTOM, Vector2(-300, -236), Vector2(600, 60))
	retranslate()


func _place(c: Control, preset: Control.LayoutPreset, offset: Vector2, extent: Vector2) -> void:
	add_child(c)
	c.set_anchors_and_offsets_preset(preset)
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + extent.x
	c.offset_bottom = offset.y + extent.y


func _center_top(c: Control, y: float) -> void:
	var line := UiKit.row()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	line.offset_top = y
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(c)


func _icon_button(kind: String, target: Signal) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(58, 58)
	b.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, UiKit.box(UiKit.INK if state != "pressed" else UiKit.CARD, 29, 0))
	b.pressed.connect(func() -> void: target.emit())
	b.draw.connect(_draw_icon.bind(b, kind))
	return b


func _draw_icon(b: Button, kind: String) -> void:
	var c := b.size / 2.0
	match kind:
		"pause":
			for i in 3:
				b.draw_line(c + Vector2(-11, -8 + i * 8), c + Vector2(11, -8 + i * 8), UiKit.WHITE, 3.0)
		"camera":
			b.draw_rect(Rect2(c + Vector2(-13, -7), Vector2(26, 17)), UiKit.WHITE, false, 2.5)
			b.draw_arc(c + Vector2(0, 1), 5.0, 0, TAU, 18, UiKit.WHITE, 2.5, true)
			b.draw_line(c + Vector2(-5, -10), c + Vector2(5, -10), UiKit.WHITE, 3.0)
		"radio":
			b.draw_rect(Rect2(c + Vector2(-13, -5), Vector2(26, 16)), UiKit.WHITE, false, 2.5)
			b.draw_line(c + Vector2(-9, -6), c + Vector2(9, -13), UiKit.WHITE, 2.5, true)
			b.draw_circle(c + Vector2(-5, 3), 4.0, UiKit.WHITE, true, -1.0, true)
			b.draw_line(c + Vector2(3, 0), c + Vector2(9, 0), UiKit.WHITE, 2.5)
			b.draw_line(c + Vector2(3, 6), c + Vector2(9, 6), UiKit.WHITE, 2.5)
		"horn":
			b.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -4), c + Vector2(-5, -4), c + Vector2(2, -10),
				c + Vector2(2, 10), c + Vector2(-5, 4), c + Vector2(-11, 4)]), UiKit.WHITE)
			b.draw_arc(c + Vector2(2, 0), 7.0, -0.9, 0.9, 8, UiKit.WHITE, 2.5, true)
			b.draw_arc(c + Vector2(2, 0), 12.0, -0.9, 0.9, 10, UiKit.WHITE, 2.5, true)


func retranslate() -> void:
	gas.text = tr("gas")
	brake.text = tr("brake")
	low.text = tr("low_gear")
	_chip_key = "-"


func use_steering(kind: String) -> void:
	steering.visible = kind != "arrows"
	steering.display_only = kind == "tilt"
	steering.release()
	left.visible = kind == "arrows"
	right.visible = kind == "arrows"


func say(text: String, warning := false, seconds := 2.4) -> void:
	_message_text.text = text
	_message.add_theme_stylebox_override("panel", UiKit.box(UiKit.RED.darkened(0.25) if warning else UiKit.INK))
	_message.visible = true
	_message_time = seconds


func is_quiet() -> bool:
	return _message_time <= 0.0


func refresh(dt: float, clock: float, money: int, reversing: bool) -> void:
	_message_time -= dt
	if _message_time <= 0.0:
		_message.visible = false
	_clock.text = "%02d:%02d" % [int(clock), int(fmod(clock, 1.0) * 60.0)]
	_money.text = SaveGame.pesos(money)
	var ink := UiKit.RED if money < 0 else UiKit.YELLOW
	if _money.get_theme_color("font_color") != ink:
		_money.add_theme_color_override("font_color", ink)
	brake.text = tr("reverse" if reversing else "brake")
	dashboard.refresh()
	minimap.refresh()


func show_tilt(risk: float, direction: float) -> void:
	_tilt_left.strength = risk if direction < 0.0 else 0.0
	_tilt_right.strength = risk if direction > 0.0 else 0.0


func show_navigation(nav: Navigator) -> void:
	_nav.visible = nav.target != null and nav.text_key != ""
	if not _nav.visible:
		return
	_nav_arrow.visible = nav.text_key != "wait_in_yard"
	_nav_arrow.angle = nav.angle
	var d := ""
	if nav.distance > 1000.0:
		d = ("%.1f km" % (nav.distance / 1000.0)).replace(".", ",")
	elif nav.distance > 5.0:
		d = "%d m" % (roundi(nav.distance / 10.0) * 10)
	_nav_distance.visible = d != ""
	_nav_distance.text = d
	var text := tr(nav.text_key)
	if nav.text_key in ["straight", "left", "right"]:
		text += " %s %s" % [tr("towards"), nav.target.title]
	if _nav_text.text != text:
		_nav_text.text = text


## Contextual actions: [[text, callable, primary], ...]. Rebuilt only when the texts change.
func show_actions(actions: Array) -> void:
	var key := "|".join(actions.map(func(a: Array) -> String: return a[0]))
	if key == _chip_key:
		return
	_chip_key = key
	for c in _chips.get_children():
		c.queue_free()
	for a: Array in actions:
		var b := UiKit.button(a[0], a[1], a[2])
		b.focus_mode = Control.FOCUS_NONE
		_chips.add_child(b)
