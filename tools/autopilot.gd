class_name Autopilot
extends RefCounted
## Drives a truck along a GPS route with the same controls the player has. Tests use it to prove that
## the roads can be driven, and tools/trailer.gd to film.

const LANE := 2.2
const SPACING := 4.0

var path := PackedVector2Array()
var top_speed := 14.0            ## m/s
var done := false

var _limits := PackedFloat32Array()    ## Speed that each point of the path allows.
var _grades := PackedFloat32Array()
var _i := 0


func _init(net: RoadNetwork, route: Route) -> void:
	var pose := RoadPose.new()
	for leg in route.legs:
		var dir := 1.0 if leg.to >= leg.from else -1.0
		# Junctions are cut short: a truck turns through them, it does not touch the centre.
		var trim := minf(8.0, leg.len * 0.3)
		var n := maxi(1, int((leg.len - trim * 2.0) / SPACING))
		for k in n + 1:
			net.at(leg.road.index, lerpf(leg.from + dir * trim, leg.to - dir * trim, float(k) / n), LANE * dir, pose)
			path.append(Vector2(pose.x, pose.z))
			_grades.append(pose.grade * dir)
	for i in path.size():
		var a := path[maxi(0, i - 3)]
		var b := path[i]
		var c := path[mini(path.size() - 1, i + 3)]
		var bend := absf((b - a).angle_to(c - b)) / maxf(1.0, a.distance_to(b)) if a != b and b != c else 0.0
		var limit := sqrt(1.9 / maxf(bend, 0.002))
		if _grades[i] < -0.05:
			limit = minf(limit, 9.0 if _grades[i] > -0.12 else 6.5)
		_limits.append(limit)


func drive(t: TruckPhysics) -> void:
	var here := Vector2(t.x, t.z)
	while _i < path.size() - 1 and here.distance_squared_to(path[_i + 1]) <= here.distance_squared_to(path[_i]):
		_i += 1
	if _i >= path.size() - 3:
		done = true
	var speed := absf(t.speed)
	var reach := 7.0 + speed * 0.55
	var aim := _i
	while aim < path.size() - 1 and here.distance_to(path[aim]) < reach:
		aim += 1
	var to := path[aim] - here
	var error := MathX.wrap_angle(atan2(to.x, to.y) - t.heading)
	var base := t.spec.front + t.spec.back
	var cg := lerpf(t.spec.cg_empty, t.spec.cg_full, t.load_ratio)
	var lock := minf(0.56, atan(base * minf(7.9, TruckPhysics.G * 1.15 / cg * 1.14) / maxf(1.0, speed * speed)))
	t.steer_input = clampf(-atan(2.0 * sin(error) / maxf(to.length(), 4.0) * base) / lock, -1.0, 1.0)

	var want := 0.0 if done else top_speed
	var braking_room := 0.0
	for k in range(_i, mini(path.size(), _i + 22)):
		want = minf(want, sqrt(_limits[k] ** 2 + 2.0 * 1.5 * braking_room))
		braking_room += SPACING
	var grade := _grades[mini(_i + 2, _grades.size() - 1)]
	t.low_gear = (grade > 0.06 and speed < 6.5) or (grade < -0.09 and speed < 7.5) or (t.low_gear and grade > 0.05 and speed < 7.0)
	t.gas_input = clampf((want - t.speed) * 0.8 + maxf(0.0, grade) * 9.0, 0.0, 1.0)
	t.brake_input = clampf((t.speed - want - 0.4) * 0.45, 0.0, 1.0) if t.speed > 0.5 or done else 0.0
	if t.brake_input > 0.0:
		t.gas_input = 0.0
