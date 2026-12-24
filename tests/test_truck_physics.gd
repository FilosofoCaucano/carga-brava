extends TestCase
## Replays scripted drives recorded from the web prototype and compares the whole trajectory.

var net := RoadNetwork.new()
var terrain := Terrain.new(net)


func _init() -> void:
	terrain.load_baked()


func _truck(id: String) -> TruckPhysics:
	return TruckPhysics.new(terrain, ObstacleGrid.new(), TruckSpec.of(id))


func test_drives_match_prototype() -> void:
	for d: Dictionary in Golden.data().drives:
		_replay(d)


func _replay(d: Dictionary) -> void:
	var t := _truck(d.truck)
	var start := net.at(int(d.edge), d.s, 2.2 * d.dir)
	t.load_ratio = d.tons / t.spec.capacity
	t.rain = d.rain
	t.place(start.x, start.z, start.heading + (PI if d.dir < 0 else 0.0))
	var worst := 0.0
	for k in int(d.secs) * 90:
		var now: Array = d.script[0]
		for c: Array in d.script:
			if k / 90.0 >= c[0]:
				now = c
		t.gas_input = now[1]
		t.brake_input = now[2]
		t.steer_input = now[3]
		t.low_gear = now.size() > 4 and now[4] > 0
		t.step(TruckPhysics.STEP)
		if k % 45 == 44:
			var want: Array = d.trace[k / 45]
			worst = maxf(worst, Vector2(t.x - want[0], t.z - want[2]).length())
			near(t.speed, want[4], 0.15, "%s speed at %.1f s" % [d.name, (k + 1) / 90.0])
	near(worst, 0.0, 0.8, d.name + " worst position error")


func test_brakes_stop_the_truck() -> void:
	var t := _truck("turbo")
	var p := net.at(7, 200.0, 2.2)
	t.place(p.x, p.z, p.heading)
	t.gas_input = 1.0
	for _i in 90 * 8:
		t.step(TruckPhysics.STEP)
	check(t.speed > 10.0, "accelerates past 36 km/h")
	t.gas_input = 0.0
	t.brake_input = 1.0
	for _i in 90 * 5:
		t.step(TruckPhysics.STEP)
	near(t.speed, 0.0, 0.05, "speed after braking")


func test_loaded_truck_rolls_over_in_a_fast_turn() -> void:
	var t := _truck("troque")
	var ended := []
	t.wrecked.connect(func(kind: String) -> void: ended.append(kind))
	t.load_ratio = 1.0
	var p := net.at(7, 150.0, 0.0)
	t.place(p.x, p.z, p.heading)
	t.vx = sin(p.heading) * 24.0
	t.vz = cos(p.heading) * 24.0
	t.tip = 0.35
	t.tip_v = 1.2
	for _i in 90 * 4:
		t.step(TruckPhysics.STEP)
	check(ended == ["rollover"], "ends in a rollover once past the tipping point, got %s" % [ended])


func test_fuel_and_heat() -> void:
	var t := _truck("mula")
	t.load_ratio = 1.0
	var p := net.at(18, 300.0, 2.2)
	t.place(p.x, p.z, p.heading)
	t.gas_input = 1.0
	for _i in 90 * 20:
		t.step(TruckPhysics.STEP)
	check(t.fuel < 1.0, "burns fuel")
	check(t.engine_heat > 0.3, "a loaded climb in a normal gear heats the engine")


func test_walls_stop_the_truck() -> void:
	var grid := ObstacleGrid.new()
	var t := TruckPhysics.new(terrain, grid, TruckSpec.of("turbo"))
	var p := net.at(7, 200.0, 0.0)
	grid.add_box(p.x + sin(p.heading) * 40.0, p.z + cos(p.heading) * 40.0, p.heading, 6.0, 1.0)
	var damage := [0.0]
	t.impact.connect(func(strength: float, _key: String) -> void: damage[0] += strength)
	t.place(p.x, p.z, p.heading)
	t.gas_input = 1.0
	for _i in 90 * 9:
		t.step(TruckPhysics.STEP)
	var gone := Vector2(t.x - p.x, t.z - p.z).length()
	check(gone < 40.0, "stays in front of the wall, moved %.1f m" % gone)
	check(damage[0] > 2.0, "the crash does damage")
