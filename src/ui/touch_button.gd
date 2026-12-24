class_name TouchButton
extends Control
## Pedal-style button that tracks its own finger, so several can be held at once.

signal pressed
signal released

var text := "":
	set(value):
		if text != value:
			text = value
			queue_redraw()
var lit := false:              ## Highlighted: a toggle that is on, or a pedal held with the keyboard.
	set(value):
		if lit != value:
			lit = value
			queue_redraw()
var held := false

var _finger := -1


func _init(caption := "") -> void:
	text = caption
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventScreenTouch:
		return
	var touch := event as InputEventScreenTouch
	if touch.pressed and _finger < 0 and get_global_rect().has_point(touch.position):
		_finger = touch.index
		held = true
		pressed.emit()
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif not touch.pressed and touch.index == _finger:
		release()


func release() -> void:
	if not held:
		return
	_finger = -1
	held = false
	released.emit()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		release()


func _draw() -> void:
	var on := held or lit
	draw_style_box(UiKit.box(UiKit.YELLOW if on else UiKit.INK, 18), Rect2(Vector2.ZERO, size))
	var f := UiKit.font(700)
	var px := 22
	while px > 12 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 14.0:
		px -= 1
	draw_string(f, Vector2(0, size.y / 2.0 + px * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px,
		UiKit.INK_SOLID if on else UiKit.WHITE)
