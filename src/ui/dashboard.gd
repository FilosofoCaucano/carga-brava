class_name Dashboard
extends Control
## Speedometer with six gauges: fuel, engine and brakes on the left; cargo, bonus time and truck on the right.

const ICONS := ["fuel", "engine", "brakes", "cargo", "time", "truck"]

var speed := 0
var slope := 0                 ## Percent; 0 hides the sign.
var values := [1.0, 0.0, 0.0, 0.0, 0.0, 1.0]
var alerts := [0, 0, 0, -1, -1, 0]   ## -1 not in use, 0 fine, 1 careful, 2 critical

var _drawn := []


func _init() -> void:
	custom_minimum_size = Vector2(330, 104)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Draws again only when a figure, a colour or the length of a bar changed.
func refresh() -> void:
	var now := [speed, slope, alerts, values.map(func(v: float) -> int: return roundi(clampf(v, 0.0, 1.0) * 66.0))]
	if now != _drawn:
		_drawn = now
		queue_redraw()


func _draw() -> void:
	draw_style_box(UiKit.box(UiKit.INK, 18), Rect2(Vector2.ZERO, size))
	var mid := size.x / 2.0
	draw_string(UiKit.font(800), Vector2(mid - 50, 62), str(speed), HORIZONTAL_ALIGNMENT_CENTER, 100, 54, UiKit.WHITE)
	draw_string(UiKit.font(600), Vector2(mid - 50, 86), "km/h", HORIZONTAL_ALIGNMENT_CENTER, 100, 17, UiKit.MUTED)
	for i in 6:
		var p := Vector2(16.0 if i < 3 else mid + 52.0, 20.0 + (i % 3) * 28.0)
		_gauge(p, i)
	if slope != 0:
		var steep := absi(slope) >= 14
		var tag := Rect2(mid - 46, -36, 92, 30)
		draw_style_box(UiKit.box(UiKit.RED if steep else UiKit.INK, 10), tag)
		var up := 1.0 if slope > 0 else -1.0
		var c := tag.position + Vector2(20, 15)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7 * up), c + Vector2(8, 6 * up), c + Vector2(-8, 6 * up)]), UiKit.WHITE)
		draw_string(UiKit.font(700), tag.position + Vector2(32, 22), "%d %%" % absi(slope), HORIZONTAL_ALIGNMENT_LEFT, 60, 19, UiKit.WHITE)


func _gauge(p: Vector2, i: int) -> void:
	var state: int = alerts[i]
	var color: Color = [UiKit.WHITE, UiKit.YELLOW, UiKit.RED][maxi(0, state)]
	if state < 0:
		color = Color(UiKit.MUTED, 0.35)
	_icon(p + Vector2(9, 8), ICONS[i], color)
	var bar := Rect2(p + Vector2(28, 4), Vector2(66, 8))
	draw_style_box(UiKit.box(Color(1, 1, 1, 0.14), 4, 0), bar)
	if state >= 0 and values[i] > 0.01:
		bar.size.x = maxf(8.0, bar.size.x * clampf(values[i], 0.0, 1.0))
		draw_style_box(UiKit.box(color, 4, 0), bar)


func _icon(c: Vector2, kind: String, color: Color) -> void:
	match kind:
		"fuel":
			draw_rect(Rect2(c + Vector2(-7, -8), Vector2(9, 16)), color, false, 2.0)
			draw_polyline(PackedVector2Array([c + Vector2(2, -2), c + Vector2(6, -2), c + Vector2(6, 6), c + Vector2(8, 6), c + Vector2(8, -5)]), color, 2.0)
		"engine":
			draw_line(c + Vector2(-2, -8), c + Vector2(-2, 3), color, 3.0)
			draw_circle(c + Vector2(-2, 5), 4.0, color)
			draw_line(c + Vector2(3, -6), c + Vector2(8, -6), color, 2.0)
			draw_line(c + Vector2(3, -1), c + Vector2(8, -1), color, 2.0)
		"brakes":
			draw_arc(c, 5.0, 0, TAU, 20, color, 2.0, true)
			draw_arc(c, 9.0, -0.8, 0.8, 8, color, 2.0, true)
			draw_arc(c, 9.0, PI - 0.8, PI + 0.8, 8, color, 2.0, true)
		"cargo":
			draw_rect(Rect2(c + Vector2(-7, -6), Vector2(14, 13)), color, false, 2.0)
			draw_line(c + Vector2(-7, -1), c + Vector2(7, -1), color, 2.0)
		"time":
			draw_arc(c + Vector2(0, 1), 7.0, 0, TAU, 20, color, 2.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(0, -3), c + Vector2(0, 1), c + Vector2(3, 3)]), color, 2.0)
		"truck":
			draw_rect(Rect2(c + Vector2(-9, -6), Vector2(10, 9)), color, false, 2.0)
			draw_rect(Rect2(c + Vector2(1, -2), Vector2(7, 5)), color, false, 2.0)
			draw_circle(c + Vector2(-5, 5), 2.5, color)
			draw_circle(c + Vector2(4, 5), 2.5, color)
