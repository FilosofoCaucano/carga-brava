extends TestCase
## The same rules for the towns of the third region, with the blocks of flats of Cali.

var region := RoadData.use("sur")
var world := World.new()


func _init() -> void:
	world.terrain.load_baked()
	world.add_child(world.towns)
	world.towns.setup(world, StandardMaterial3D.new(), Vector2(1e6, 1e6))     # So far away that only the planning is done.
	for step in world.towns.steps():
		step.call()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		world.free()


func _blocked(x: float, z: float) -> bool:
	return world.obstacles.around(x, z).any(func(o: Dictionary) -> bool: return ObstacleGrid.contact(o, x, z, 0.3).z > 0.0)


func test_roads_are_clear() -> void:
	var net := world.net
	var blocked := []
	for i in net.xs.size():
		var r := net.roads[net.owners[i]]
		for lane: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var out := lane * r.half_width
			if _blocked(net.xs[i] - cos(net.headings[i]) * out, net.zs[i] + sin(net.headings[i]) * out):
				blocked.append(r.index)
	check(blocked.is_empty(), "something stands on roads %s" % [blocked])


func test_yards_are_clear() -> void:
	for s in world.net.sites:
		var free := true
		for along in range(-20, 21, 4):
			for depth in range(6, int(s.dock), 4):
				free = free and not _blocked(s.road_x + s.out_x * depth + sin(s.heading) * along, s.road_z + s.out_z * depth + cos(s.heading) * along)
		check(free, "%s has room to turn" % s.title)


func test_every_town_has_a_square_and_houses() -> void:
	check(RoadData.squares.map(func(q: Dictionary) -> String: return q.town) == RoadData.towns.keys(), "one square in each town")
	for q in RoadData.squares:
		var r := world.net.roads[q.e]
		check(r.town, "%s has it on a street" % q.town)
		var middle := world.net.at(q.e, q.at, q.s * (r.half_width + Towns.FRONT + q.d / 2.0))
		check(_blocked(middle.x, middle.z), "trucks stay out of the square of %s" % q.town)
	check(world.obstacles.count > 120, "there are houses: %d" % world.obstacles.count)


func test_cali_has_flats_and_a_landmark() -> void:
	check(world.net.roads.filter(func(r: RoadSegment) -> bool: return r.city).size() == 6, "six streets of Cali are city streets")
	for mark in RoadData.landmarks:
		var hit := RoadHit.new()
		world.net.near(-mark.at.x, mark.at.y, hit)
		check(hit.edge < 0 or hit.dist > 60.0, "%s stands away from the roads" % mark.kind)
		check(world.terrain.height(-mark.at.x, mark.at.y) > 60.0, "and on a hill")
