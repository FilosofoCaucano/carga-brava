class_name Route
extends RefCounted
## Ordered list of road stretches from the truck to its destination.

var legs: Array[Dictionary] = []   ## {"road": RoadSegment, "from": float, "to": float, "len": float}
var length := 0.0
var seconds := 0.0                 ## Estimated driving time for a loaded truck.
var max_grade := 0.0
var travelled := 0.0


func add_leg(road: RoadSegment, from: float, to: float) -> void:
	var leg_len := absf(to - from)
	legs.append({"road": road, "from": from, "to": to, "len": leg_len})
	length += leg_len
	var speed := 12.5
	if road.max_grade > 0.22:
		speed = 5.5
	elif road.max_grade > 0.13:
		speed = 7.5
	elif road.max_grade > 0.05:
		speed = 10.0
	seconds += leg_len / speed
	if leg_len > 120.0:
		max_grade = maxf(max_grade, road.max_grade)


## Points every ~9 m along the route, on the XZ plane.
func polyline(net: RoadNetwork) -> PackedVector2Array:
	var out := PackedVector2Array()
	var pose := RoadPose.new()
	for leg in legs:
		var n := maxi(1, ceili(leg.len / 9.0))
		for k in n + 1:
			net.at(leg.road.index, lerpf(leg.from, leg.to, float(k) / n), 0.0, pose)
			out.append(Vector2(pose.x, pose.z))
	return out
