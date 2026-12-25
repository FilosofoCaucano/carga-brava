extends TestCase
## The road to the coast: it can be driven end to end, and the bridge does not let anybody fall.

var net := RoadNetwork.new()
var terrain := Terrain.new(net)


func _init() -> void:
	terrain.load_baked()
	terrain.place_rails(RandomNumberGenerator.new())


## Sends a truck from one yard to another. Returns {"ok", "why", "seconds"}.
func _send(id: String, load_ratio: float, from: String, to: String, mode := "gentle", rain := 0.0) -> Dictionary:
	var t := TruckPhysics.new(terrain, ObstacleGrid.new(), TruckSpec.of(id))
	var a := net.site(from)
	var route := net.route(a.road_x, a.road_z, a.heading, net.site(to), mode)
	var first: Dictionary = route.legs[0]
	var dir := 1.0 if first.to >= first.from else -1.0
	var start := net.at(first.road.index, first.from, Autopilot.LANE * dir)
	var pilot := Autopilot.new(net, route)
	var ended := []
	t.wrecked.connect(func(kind: String) -> void: ended.append(kind))
	t.stranded.connect(func() -> void: ended.append("no fuel"))
	t.load_ratio = load_ratio
	t.rain = rain
	t.place(start.x, start.z, start.heading + (0.0 if dir > 0.0 else PI))
	var off := 0.0
	var where := ""
	for k in 90 * 900:
		pilot.drive(t)
		t.step(TruckPhysics.STEP)
		if k % 90 == 0 and t.on.off_road and not t.on.pad:
			off += 1.0
			where = "%d, %d on road %d" % [-t.x, t.z, t.on.edge]
		if pilot.done or not ended.is_empty():
			return {"ok": pilot.done and ended.is_empty(), "why": "%s at %d, %d" % [ended, -t.x, t.z], "seconds": k / 90.0, "off": off, "where": where}
	return {"ok": false, "why": "never arrived, stopped at %d, %d" % [-t.x, t.z], "seconds": 900.0, "off": off, "where": where}


func _expect(trip: Dictionary, what: String) -> void:
	check(trip.ok, "%s: %s" % [what, trip.why])
	check(trip.off <= 2.0, "%s stays on the road, %d s outside, last at %s" % [what, trip.off, trip.where])


func test_loaded_trucks_reach_the_port_and_come_back() -> void:
	_expect(_send("mula", 1.0, "saman", "muelle"), "mula to the port")
	_expect(_send("mula", 1.0, "marea", "parral"), "mula back to the valley")
	_expect(_send("troque", 1.0, "parral", "marea", "gentle", 1.0), "troque to the port in the rain")


func test_the_old_road() -> void:
	_expect(_send("turbo", 1.0, "marea", "pina", "short"), "the small truck climbs La Vieja loaded")
	_expect(_send("troque", 0.0, "pina", "marea", "short"), "an empty troque comes down La Vieja")


func test_a_fast_trip_fits_in_the_target_time() -> void:
	for pair: Array in [["container", "muelle", "aceros"], ["fish", "marea", "parral"], ["grapes", "parral", "cafe"]]:
		var job := JobBoard.make(net, pair[0], net.site(pair[1]), net.site(pair[2]), 4.0)
		var trip := _send("turbo", 1.0, pair[1], pair[2])
		_expect(trip, pair[0])
		check(trip.seconds < job.target_time, "%s can be on time: %d s of %d s" % [pair[0], trip.seconds, job.target_time])


func test_the_bridge_keeps_trucks_out_of_the_river() -> void:
	var road := net.roads[24]
	check(road.bridge.x > 0.0, "road 24 has the bridge")
	var mid := net.at(24, (road.bridge.x + road.bridge.y) / 2.0)
	check(terrain.height(mid.x, mid.z) < mid.y - 5.0, "there is a river below, not a dam")
	var hit := RoadHit.new()
	near(terrain.ground(mid.x, mid.z, hit), mid.y, 0.05, "the deck holds the truck")
	for side: float in [-1.0, 1.0]:
		var t := TruckPhysics.new(terrain, ObstacleGrid.new(), TruckSpec.of("troque"))
		var ended := []
		t.wrecked.connect(func(kind: String) -> void: ended.append(kind))
		t.place(mid.x, mid.z, mid.heading)
		t.vx = sin(mid.heading) * 12.0
		t.vz = cos(mid.heading) * 12.0
		t.gas_input = 1.0
		t.steer_input = side * 0.5
		for _k in 90 * 3:
			t.step(TruckPhysics.STEP)
		check(ended.is_empty() and not t.airborne and t.y > mid.y - 1.0, "the railing on side %d holds" % side)


func test_water_stays_away_from_the_road() -> void:
	for i in range(0, net.xs.size(), 4):
		if net.on_bridge(i):
			continue
		check(net.ys[i] > -1.0, "sample %d is above the sea" % i)
		check(Terrain.lake_ratio(net.xs[i], net.zs[i]) > 1.05, "sample %d is out of the lake" % i)
