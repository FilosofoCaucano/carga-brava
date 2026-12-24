class_name Navigator
extends RefCounted
## Turn-by-turn GPS. Recomputes the route now and then, never in the middle of a junction.

var target: Site = null
var route: Route = null
var line := PackedVector2Array()
var mode := "gentle"

# Current instruction.
var text_key := ""
var angle := 0.0
var distance := 0.0

var _net: RoadNetwork
var _timer := 0.0
var _hit := RoadHit.new()


func _init(net: RoadNetwork) -> void:
	_net = net


func go_to(site: Site) -> void:
	target = site
	route = null
	line = PackedVector2Array()
	text_key = ""
	_timer = 0.0


func update(dt: float, x: float, z: float, heading: float, speed: float, pad: Site) -> void:
	if target == null:
		return
	_timer -= dt
	if route != null:
		route.travelled += absf(speed) * dt
	if _timer <= 0.0 and (route == null or absf(speed) < 0.5 or not _near_junction(x, z)):
		_timer = 0.5
		route = _net.route(x, z, heading, target, mode)
		line = route.polyline(_net)
	if route != null:
		_instruct(x, z, heading, pad)


func _near_junction(x: float, z: float) -> bool:
	for key: String in _net.junctions:
		var j: Dictionary = _net.junctions[key]
		if j.out.size() > 1 and (j.x - x) ** 2 + (j.z - z) ** 2 < 170.0:
			return true
	return false


func _say(key: String, turn := 0.0, metres := 0.0) -> void:
	text_key = key
	angle = turn
	distance = metres


func _instruct(x: float, z: float, heading: float, pad: Site) -> void:
	if pad == target:
		_say("wait_in_yard")
		return
	_net.near(x, z, _hit)
	var first: Dictionary = route.legs[0]
	var flip := 0.0 if first.to >= first.from else PI
	if pad != null:
		var out := MathX.wrap_angle(_net.at(first.road.index, first.from).heading + flip - heading)
		_say("straight" if absf(out) < 0.4 else ("left" if out > 0.0 else "right"), out)
		return
	if _hit.dist > _hit.half_width + 9.0:
		_say("back_to_road", 0.0, _hit.dist if _hit.dist < 500.0 else 0.0)
		return
	if cos(heading - _hit.heading - flip) < -0.4 and first.len > 30.0:
		_say("turn_around", PI)
		return
	var ahead := 0.0
	var turn := 0.0
	var last := route.legs.size() - 1
	for i in route.legs.size():
		ahead += route.legs[i].len
		if i == last:
			var leg: Dictionary = route.legs[i]
			var dir := 1 if leg.to >= leg.from else -1
			turn = -PI / 2.0 if target.side * dir > 0 else PI / 2.0
			ahead = maxf(0.0, ahead - route.travelled)
			_say("arriving" if ahead < 90.0 else "straight", turn if ahead <= 260.0 else 0.0, ahead)
			return
		turn = _turn_between(route.legs[i], route.legs[i + 1])
		if absf(turn) > 0.5:
			break
	ahead = maxf(0.0, ahead - route.travelled)
	if ahead > 420.0:
		_say("straight", 0.0, ahead)
	else:
		_say("left" if turn > 0.0 else "right", turn, ahead)


func _turn_between(a: Dictionary, b: Dictionary) -> float:
	var out_forward: bool = a.to > a.from or a.to == a.road.length
	var in_forward: bool = b.to > b.from
	var h0 := _net.at(a.road.index, a.road.length - 10.0 if out_forward else 10.0).heading + (0.0 if out_forward else PI)
	var h1 := _net.at(b.road.index, 10.0 if in_forward else b.road.length - 10.0).heading + (0.0 if in_forward else PI)
	return MathX.wrap_angle(h1 - h0)
