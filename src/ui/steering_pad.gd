class_name SteeringPad
extends Control
## Sliding steering control: the knob appears where the thumb lands.

var value := 0.0
var display_only := false      ## Tilt mode: it shows the wheel, but the thumb does nothing.

var _finger := -1
var _origin := 0.0
const REACH := 84.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if display_only or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0 and get_global_rect().has_point(event.position):
			_finger = event.index
			_origin = event.position.x
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _finger:
			release()
	elif event is InputEventScreenDrag and event.index == _finger:
		var d: float = event.position.x - _origin
		if absf(d) > REACH:
			_origin = event.position.x - signf(d) * REACH
			d = signf(d) * REACH
		value = signf(d) * pow(absf(d) / REACH, 1.25)
	queue_redraw()


func release() -> void:
	_finger = -1
	value = 0.0
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		release()


func show_value(steer: float) -> void:
	if _finger < 0 and not is_equal_approx(steer, value):
		value = steer
		queue_redraw()


func is_held() -> bool:
	return _finger >= 0


func _draw() -> void:
	var mid := Vector2(size.x / 2.0, size.y - 62.0)
	draw_style_box(UiKit.box(UiKit.INK, 30), Rect2(mid - Vector2(REACH + 34, 30), Vector2((REACH + 34) * 2.0, 60)))
	for s: float in [-1.0, 1.0]:
		var tip := mid + Vector2(s * (REACH + 14), 0)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-s * 12, -9), tip + Vector2(-s * 12, 9)]), UiKit.MUTED)
	var knob := signf(value) * pow(absf(value), 1.0 / 1.25) * REACH
	draw_circle(mid + Vector2(knob, 0), 26.0, UiKit.YELLOW if _finger >= 0 else UiKit.WHITE, true, -1.0, true)
