class_name MapView
extends Control
## Draws the road map. Used both as the rotating minimap and as the full-screen map.

signal site_tapped(site: Site)

const DOTS := {"depot": Color(0.9, 0.92, 0.92), "fuel": Color(0.96, 0.72, 0.11), "shop": Color(0.36, 0.77, 0.42)}

const TOWN_LABEL := {"Calima": Vector2(56, 4), "Buenaventura": Vector2(58, 92), "Riofrío": Vector2(-6, 32)}
const WATER := Color(0.2, 0.37, 0.46)

var mini := true
var zoom := 0.6
var center := Vector2.ZERO
var truck := Vector2.ZERO
var truck_heading := 0.0
var route := PackedVector2Array()
var target: Site = null

var _net: RoadNetwork
var _roads: Array[PackedVector2Array] = []
var _steep: Array[bool] = []
var _river := PackedVector2Array()
var _lake := PackedVector2Array()


## World XZ to map: north up, west left.
static func to_map(x: float, z: float) -> Vector2:
	return Vector2(-x, -z)


func setup(net: RoadNetwork, is_mini: bool) -> void:
	_net = net
	mini = is_mini
	if not mini:
		resized.connect(fit)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE if mini else Control.MOUSE_FILTER_STOP
	for r in net.roads:
		var line := PackedVector2Array()
		for k in range(0, r.count, 3):
			line.append(to_map(net.xs[r.offset + k], net.zs[r.offset + k]))
		line.append(to_map(net.xs[r.offset + r.count], net.zs[r.offset + r.count]))
		_roads.append(line)
		_steep.append(r.max_grade > 0.13)
	var lake: Dictionary = RoadData.LAKE
	for i in 32:
		_lake.append(Vector2(lake.x + cos(TAU * i / 32.0) * lake.rx, -lake.z + sin(TAU * i / 32.0) * lake.rz))
	for z in range(-150, 2560, 40):
		_river.append(to_map(Terrain.river_x(z), z))


func fit() -> void:
	var area := Rect2(-1660, -2330, 4020, 2140)
	zoom = minf(size.x / area.size.x, size.y / area.size.y)
	center = area.get_center()
	queue_redraw()


func _view() -> Transform2D:
	if mini:
		return Transform2D(truck_heading, Vector2.ONE * zoom, 0.0, size * Vector2(0.5, 0.6)) \
			* Transform2D(0.0, -to_map(truck.x, truck.y))
	return Transform2D(0.0, Vector2.ONE * zoom, 0.0, size / 2.0) * Transform2D(0.0, -center)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.INK_SOLID)
	if _net == null:
		return
	var view := _view()
	var road_w := 13.0 * zoom if mini else 4.0
	var sea := Rect2(RoadData.COAST - 4000.0, -5000, 4000, 9000)
	draw_colored_polygon(view * PackedVector2Array([sea.position, sea.position + Vector2(sea.size.x, 0), sea.end,
		sea.position + Vector2(0, sea.size.y)]), WATER)
	draw_colored_polygon(view * _lake, WATER)
	draw_polyline(view * _river, WATER, (68.0 * zoom) if mini else 12.0)
	for i in _roads.size():
		draw_polyline(view * _roads[i], Color(0.85, 0.45, 0.25) if _steep[i] else Color(0.5, 0.56, 0.58), road_w, true)
	if route.size() > 1:
		var line := PackedVector2Array()
		for p in route:
			line.append(view * to_map(p.x, p.y))
		draw_polyline(line, UiKit.YELLOW, road_w * 1.15, true)
	for s in _net.sites:
		var p := view * to_map(s.center.x, s.center.y)
		var is_target := s == target
		draw_circle(p, (7.0 if mini else 8.0) * (1.5 if is_target else 1.0), Color.WHITE if is_target else DOTS[s.kind], true, -1.0, true)
		if is_target:
			draw_circle(p, 6.0 if mini else 7.5, UiKit.YELLOW, true, -1.0, true)
	if not mini:
		_names(view)
	var at := view * to_map(truck.x, truck.y)
	draw_set_transform(at, 0.0 if mini else -truck_heading, Vector2.ONE)
	var arrow := PackedVector2Array([Vector2(0, -14), Vector2(10, 11), Vector2(0, 5), Vector2(-10, 11)])
	draw_colored_polygon(arrow, Color.WHITE)
	arrow.append(arrow[0])
	draw_polyline(arrow, UiKit.INK_SOLID, 2.0, true)
	draw_set_transform(Vector2.ZERO)


func _names(view: Transform2D) -> void:
	for town: String in RoadData.TOWNS:
		var j: Dictionary = _net.junctions[RoadData.TOWNS[town]]
		_text(view * to_map(j.x, j.z) + TOWN_LABEL.get(town, Vector2(0, -20)), town, 22, UiKit.WHITE)
	for r in _net.roads:
		if r.title != "" and r.max_grade > 0.05:
			var p := _net.at(r.index, r.length * (0.3 if r.title == "Vía al Mar" else 0.5))
			_text(view * to_map(p.x, p.z) + Vector2(0, 28 if r.title in ["La Vieja", "La Niebla"] else -14), "%s %d %%" % [r.title, roundi(r.max_grade * 100)], 18, UiKit.YELLOW)


func _text(at: Vector2, text: String, px: int, color: Color) -> void:
	var f := UiKit.font(700)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at - Vector2(w / 2.0, 0)
	draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, UiKit.INK_SOLID)
	draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _gui_input(event: InputEvent) -> void:
	if mini or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var view := _view()
	var best: Site = null
	var reach := 44.0
	for s in _net.sites:
		var d := (view * to_map(s.center.x, s.center.y)).distance_to(event.position)
		if d < reach:
			reach = d
			best = s
	site_tapped.emit(best)
