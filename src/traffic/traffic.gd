class_name Traffic
extends Node3D
## Cars, pick-ups and chivas that keep their lane, queue, give way at junctions and obey the light.

signal player_ran_red_light
signal horn(at_position: Vector3)

const COUNT := 13
const LANE := 2.25
const JUNCTION_GAP := 9.5
const PAINTS := [0xF1F1EC, 0x2E5F9E, 0xD9A73F, 0x7B8488, 0x3C8A3A, 0xB03A2E, 0xE8E4D8]
const LIGHT := "T0"          ## The only junction with a traffic light.

var axis := 0                ## Which pair of roads has right of way.
var phase := 2               ## 2 green, 1 amber, 0 all red.
var cars: Array[Car] = []

var _net: RoadNetwork
var _terrain: Terrain
var _truck: TruckPhysics
var _clock := 0.0
var _claims := {}            ## junction -> {"car", "time"}
var _rng := RandomNumberGenerator.new()
var _pose := RoadPose.new()
var _hit := RoadHit.new()
var _inside_light := false
var _came_from := -1
var _fine_cooldown := 0.0


func setup(terrain: Terrain) -> void:
	_net = terrain.net
	_terrain = terrain
	_rng.seed = 13
	for i in COUNT:
		var kind := "bus" if i % 5 == 2 else ("pickup" if i % 3 == 1 else "car")
		var car := Car.create(kind, MathX.rgb(PAINTS[i % PAINTS.size()]))
		add_child(car)
		cars.append(car)


func clear() -> void:
	_claims.clear()
	for c in cars:
		c.retire()


func step(dt: float, truck: TruckPhysics) -> void:
	_truck = truck
	_clock += dt
	axis = 0 if fmod(_clock, 26.0) < 13.0 else 1
	var t := fmod(_clock, 13.0)
	phase = 2 if t < 9.0 else (1 if t < 11.0 else 0)
	for key: String in _claims.keys():
		_claims[key].time -= dt
		if _claims[key].time <= 0.0:
			_claims.erase(key)
	var bodies := truck.body_circles()
	for car in cars:
		if not car.active:
			if _rng.randf() < dt * 1.2:
				_spawn(car)
			continue
		if Vector2(car.position.x - truck.x, car.position.z - truck.z).length() > 480.0:
			car.retire()
			continue
		car.cooldown -= dt
		if car.hit_time > 0.0:
			_slide(car, dt)
		else:
			_drive(car, dt, bodies)
		if car.active:
			_touch(car, bodies)
	_watch_red_light(dt)


func _spawn(car: Car) -> void:
	for _try in 14:
		var road := _net.roads[_rng.randi() % _net.roads.size()]
		if road.no_cars or road.length < 90.0:
			continue
		var s := _rng.randf_range(25.0, road.length - 25.0)
		_net.at(road.index, s, 0.0, _pose)
		var d := Vector2(_pose.x - _truck.x, _pose.z - _truck.z).length()
		if d < 170.0 or d > 420.0:
			continue
		if cars.any(func(c: Car) -> bool: return c.active and c != car and c.edge == road.index and absf(c.s - s) < 18.0):
			continue
		car.active = true
		car.visible = true
		car.phase = Car.Phase.LANE
		car.edge = road.index
		car.s = s
		car.dir = 1 if _rng.randf() < 0.5 else -1
		car.speed = 8.0
		car.hit_time = 0.0
		car.waiting = 0.0
		car.honked = false
		car.pull_over = 0.0
		car.pull_time = 0.0
		_net.at(car.edge, car.s, LANE * car.dir, _pose)
		car.position = Vector3(_pose.x, _pose.y, _pose.z)
		car.heading = _pose.heading + (PI if car.dir < 0 else 0.0)
		return
	car.retire()


## Speed that keeps a safe gap with whatever is ahead.
func _gap_speed(car: Car, x: float, z: float, half_width: float, clearance: float) -> float:
	var dx := x - car.position.x
	var dz := z - car.position.z
	var ahead := dx * sin(car.heading) + dz * cos(car.heading)
	var aside := absf(dx * cos(car.heading) - dz * sin(car.heading))
	if ahead > 0.0 and ahead < 7.0 + car.speed * 1.3 and aside < half_width:
		return maxf(0.0, (ahead - car.length / 2.0 - clearance) * 0.7)
	return INF


func _drive(car: Car, dt: float, bodies: Array[Vector4]) -> void:
	var road := _net.roads[car.edge]
	var want := 8.5 if road.town else 13.0
	for body in bodies:
		want = minf(want, _gap_speed(car, body.x, body.y, 2.3, 3.4))
	for other in cars:
		if other != car and other.active and cos(other.heading - car.heading) > -0.3:
			want = minf(want, _gap_speed(car, other.position.x, other.position.z, 1.7, other.length / 2.0 + 2.0))
	var y := 0.0
	var grade := 0.0
	if car.phase == Car.Phase.LANE:
		var left := road.length - car.s if car.dir > 0 else car.s
		var node := road.b if car.dir > 0 else road.a
		_net.at(car.edge, clampf(car.s + car.dir * 14.0, 0.0, road.length), 0.0, _pose)
		want = minf(want, sqrt(3.2 / maxf(0.004, absf(_pose.curvature))))
		if left < 34.0:
			if _must_wait(car, node):
				want = minf(want, maxf(0.0, (left - 13.0) * 0.8))
			elif left < 15.0:
				_claims[node] = {"car": car, "time": 4.0}
			want = minf(want, 5.0 + left * 0.28)
		car.speed += clampf(want - car.speed, -7.0 * dt, 2.4 * dt)
		car.s += car.dir * car.speed * dt
		_net.at(car.edge, car.s, (LANE + car.pull_over) * car.dir, _pose)
		car.position = Vector3(_pose.x, _pose.y, _pose.z)
		car.heading = _pose.heading + (PI if car.dir < 0 else 0.0)
		grade = _pose.grade * car.dir
		if left < JUNCTION_GAP:
			_enter_junction(car, node)
	else:
		want = minf(want, 5.5)
		car.speed += clampf(want - car.speed, -7.0 * dt, 2.4 * dt)
		car.curve_t += car.speed * dt / car.curve_length
		var f := clampf(car.curve_t, 0.0, 1.0)
		var p := car.curve[0].bezier_interpolate(car.curve[1], car.curve[2], car.curve[3], f)
		var d := car.curve[0].bezier_derivative(car.curve[1], car.curve[2], car.curve[3], f)
		y = lerpf(car.curve_y.x, car.curve_y.y, f)
		car.position = Vector3(p.x, y, p.y)
		car.heading = atan2(d.x, d.y)
		if f >= 1.0:
			_leave_junction(car)
	_patience(car, dt, want, road)
	car.rotation = Vector3(-atan(grade), car.heading, 0)


func _must_wait(car: Car, node: String) -> bool:
	var j: Dictionary = _net.junctions[node]
	if Vector2(j.x - _truck.x, j.z - _truck.z).length() < 13.0 and absf(_truck.speed) > 0.6:
		return true
	if node == LIGHT and (axis != (0 if car.edge < 2 else 1) or phase < 2):
		return true
	return _claims.has(node) and _claims[node].car != car


func _enter_junction(car: Car, node: String) -> void:
	var options: Array = _net.junctions[node].out.filter(func(e: int) -> bool:
		return e != car.edge and not _net.roads[e].no_cars)
	car.next_edge = options[_rng.randi() % options.size()] if options else car.edge
	var next := _net.roads[car.next_edge]
	car.next_dir = 1 if next.a == node else -1
	_net.at(car.next_edge, JUNCTION_GAP if car.next_dir > 0 else next.length - JUNCTION_GAP, LANE * car.next_dir, _pose)
	var from := Vector2(car.position.x, car.position.z)
	var to := Vector2(_pose.x, _pose.z)
	var out := _pose.heading + (PI if car.next_dir < 0 else 0.0)
	var reach := from.distance_to(to) * 0.5
	car.curve = PackedVector2Array([from, from + Vector2(sin(car.heading), cos(car.heading)) * reach,
		to - Vector2(sin(out), cos(out)) * reach, to])
	car.curve_y = Vector2(car.position.y, _pose.y)
	car.curve_length = reach * 2.25 + 0.1
	car.curve_t = 0.0
	car.phase = Car.Phase.JUNCTION
	car.junction = node
	_claims[node] = {"car": car, "time": 3.5}


func _leave_junction(car: Car) -> void:
	car.phase = Car.Phase.LANE
	car.pull_over = 0.0
	car.pull_time = 0.0
	car.edge = car.next_edge
	car.dir = car.next_dir
	car.s = JUNCTION_GAP if car.dir > 0 else _net.roads[car.edge].length - JUNCTION_GAP
	if _claims.has(car.junction) and _claims[car.junction].car == car:
		_claims.erase(car.junction)


## Stuck drivers honk, then squeeze past on the shoulder, and finally give up.
func _patience(car: Car, dt: float, want: float, road: RoadSegment) -> void:
	car.waiting = car.waiting + dt if car.speed < 0.4 and want < 0.5 else 0.0
	var away := Vector2(car.position.x - _truck.x, car.position.z - _truck.z).length()
	if car.waiting > 3.0 and not car.honked and away < 24.0:
		car.honked = true
		horn.emit(car.position)
	if car.waiting > 4.0 and car.phase == Car.Phase.LANE and away < 16.0 and not road.town:
		car.pull_time = 9.0
	car.pull_time = maxf(0.0, car.pull_time - dt)
	car.pull_over = clampf(car.pull_over + (1.3 if car.pull_time > 0.0 else -0.8) * dt, 0.0, 3.1)
	if car.waiting > 25.0:
		car.retire()


func _slide(car: Car, dt: float) -> void:
	car.hit_time -= dt
	car.speed = 0.0
	car.position.x += car.push.x * dt
	car.position.z += car.push.y * dt
	car.heading += car.push.z * dt
	car.push *= maxf(0.0, 1.0 - 3.0 * dt)
	car.position.y = _terrain.ground(car.position.x, car.position.z, _hit)
	car.rotation = Vector3(0, car.heading, 0)
	if car.hit_time > 0.0:
		return
	_net.near(car.position.x, car.position.z, _hit)
	if _hit.edge < 0 or Vector2(car.position.x - _truck.x, car.position.z - _truck.z).length() > 60.0:
		car.retire()
	elif _hit.dist < 9.0:
		car.edge = _hit.edge
		car.s = clampf(_hit.s, 12.0, _net.roads[_hit.edge].length - 12.0)
		car.phase = Car.Phase.LANE
	else:
		car.hit_time = 2.0


func _touch(car: Car, bodies: Array[Vector4]) -> void:
	var s := sin(car.heading)
	var c := cos(car.heading)
	for body in bodies:
		for o: float in [-car.length / 4.0, car.length / 4.0]:
			var d := Vector2(body.x - car.position.x - s * o, body.y - car.position.z - c * o)
			var gap := d.length()
			var depth := 2.2 - gap
			if depth <= 0.0 or gap < 0.05:
				continue
			var n := d / gap
			var into := -((_truck.vx - s * car.speed) * n.x + (_truck.vz - c * car.speed) * n.y)
			if into > 0.8:
				_truck.sound.emit("crash", minf(1.0, into * 0.08))
				if car.cooldown <= 0.0:
					car.cooldown = 1.5
					if into > 1.4:
						_truck.impact.emit(pow(into, 1.15) * 1.7, "crash")
				if into > 2.5:
					car.hit_time = 6.0
					car.push = Vector3(-n.x * into * 0.7, -n.y * into * 0.7, (_rng.randf() - 0.5) * 2.4)
				var back := clampf(into * 0.3, 0.0, 5.0)
				_truck.vx += n.x * back
				_truck.vz += n.y * back
			else:
				car.speed = 0.0
			_truck.x += n.x * depth * 0.6
			_truck.z += n.y * depth * 0.6
			return


func _watch_red_light(dt: float) -> void:
	_fine_cooldown = maxf(0.0, _fine_cooldown - dt)
	if not _net.junctions.has(LIGHT):
		return
	var j: Dictionary = _net.junctions[LIGHT]
	var d := Vector2(j.x - _truck.x, j.z - _truck.z).length()
	if d < 11.0 and not _inside_light and _fine_cooldown <= 0.0:
		_inside_light = true
		var mine := 0 if _came_from < 2 else 1
		if _came_from >= 0 and _came_from < 4 and absf(_truck.speed) > 2.0 and (axis != mine or phase == 0):
			_fine_cooldown = 15.0
			player_ran_red_light.emit()
	elif d > 16.0:
		_inside_light = false
		if _truck.on.edge >= 0:
			_came_from = _truck.on.edge
