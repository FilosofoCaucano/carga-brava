extends TestCase
## The baked height field must load and stay close to the prototype.

var terrain := Terrain.new(RoadNetwork.new())


func test_terrain_matches_prototype() -> void:
	check(terrain.load_baked(), "data/terrain.bin loads")
	for p: Array in Golden.data().terrain:
		if p[0] < -2150.0 or (p[0] < -1960.0 and p[1] > 1650.0):
			continue     # The prototype ended behind Sevilla: now the land goes on to Quindío.
		# The prototype ended at the river: its west bank now rises towards the new mountains.
		var bank := absf(p[0] - Terrain.river_x(p[1])) < 100.0
		near(terrain.height(p[0], p[1]), p[2], 0.6 if bank else 0.35, "height at %d, %d" % [p[0], p[1]])


func test_road_surface_is_above_terrain() -> void:
	var hit := RoadHit.new()
	for i in range(0, terrain.net.xs.size(), 25):
		if terrain.net.in_tunnel(i):
			continue
		var y := terrain.ground(terrain.net.xs[i], terrain.net.zs[i], hit)
		check(y > terrain.height(terrain.net.xs[i], terrain.net.zs[i]) + 0.1, "road sample %d is not buried" % i)
