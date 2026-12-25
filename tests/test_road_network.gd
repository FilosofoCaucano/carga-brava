extends TestCase
## The road network must match the one of the web prototype.

const MODES := {"suave": "gentle", "corta": "short"}

var net := RoadNetwork.new()


func test_roads_match_prototype() -> void:
	var roads: Array = Golden.data().roads
	check(net.roads.size() >= roads.size(), "the prototype roads are still there")
	for i in roads.size():
		near(net.roads[i].length, roads[i].len, 0.05, "length of road %d" % i)
		near(net.roads[i].max_grade, roads[i].max, 0.0005, "max grade of road %d" % i)
		check(net.roads[i].count == int(roads[i].n), "samples of road %d" % i)


func test_roads_reach_their_junctions() -> void:
	for r in net.roads:
		var end: Dictionary = net.junctions[r.b]
		var i := r.offset + r.count
		near(net.ys[i], end.y, 0.35, "height at the end of road %d" % r.index)
		near(Vector2(net.xs[i], net.zs[i]).distance_to(Vector2(end.x, end.z)), 0.0, 0.01, "end of road %d" % r.index)


func test_sites_match_prototype() -> void:
	for expected: Dictionary in Golden.data().sites:
		var s := net.site(expected.id)
		near(s.center.x, expected.x, 0.05, expected.id + " x")
		near(s.center.y, expected.z, 0.05, expected.id + " z")
		near(s.y, expected.y, 0.05, expected.id + " height")
		near(s.dock, expected.dock, 0.01, expected.id + " dock")


func test_routes_match_prototype() -> void:
	for r: Array in Golden.data().routes:
		var from := net.site(r[0])
		var route := net.route(from.road_x, from.road_z, from.heading, net.site(r[1]), MODES[r[2]])
		var what := "%s > %s (%s)" % [r[0], r[1], r[2]]
		near(route.length, r[3], 1.0, what + " length")
		near(route.seconds, r[4], 0.5, what + " time")


func test_near_and_at_are_inverse() -> void:
	var hit := RoadHit.new()
	for r in net.roads:
		for f: float in [0.3, 0.5, 0.7]:
			var pose := net.at(r.index, r.length * f, 2.0)
			net.near(pose.x, pose.z, hit)
			check(hit.edge == r.index, "road %d found at %.1f" % [r.index, f])
			near(hit.s, r.length * f, 1.0, "position along road %d" % r.index)
			near(hit.d, 2.0, 0.15, "lateral offset on road %d" % r.index)
