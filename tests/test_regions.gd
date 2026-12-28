extends TestCase
## Every region: the map is well made, its roads can be driven and its gates lead somewhere.

const TRIPS := {
	"valle": [["mula", "cafe", "platano"], ["mula", "flores", "arracacha"], ["troque", "arracacha", "guadua"], ["turbo", "citricos", "flores"]],
	"eje": [["mula", "ropa", "papa"], ["mula", "herrajes", "panela"], ["troque", "tostado", "chorizo"], ["turbo", "peaje", "herrajes"]],
	"sur": [["mula", "papel", "maiz"], ["mula", "cemento", "manjar"], ["troque", "sonido", "vivero"], ["troque", "cholado", "betania"],
		["turbo", "vivero", "arroz"]],
}

var net: RoadNetwork
var terrain: Terrain


func _load(region: String) -> void:
	RoadData.use(region)
	net = RoadNetwork.new()
	terrain = Terrain.new(net)
	check(terrain.load_baked(), "%s has its terrain baked" % region)
	terrain.place_rails(RandomNumberGenerator.new())


## A trip with the autopilot. Returns what went wrong, or "".
func _send(id: String, from: String, to: String, mode: String) -> String:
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
	t.load_ratio = 1.0
	t.place(start.x, start.z, start.heading + (0.0 if dir > 0.0 else PI))
	var off := 0
	for k in 90 * 600:
		pilot.drive(t)
		t.step(TruckPhysics.STEP)
		if k % 90 == 0 and t.on.off_road and not t.on.pad:
			off += 1
		if not ended.is_empty():
			return "%s at %d, %d on road %d" % [ended, -t.x, t.z, t.on.edge]
		if pilot.done:
			return "" if off <= 2 else "%d s outside the road" % off
	return "stopped at %d, %d on road %d" % [-t.x, t.z, t.on.edge]


func test_loaded_trucks_cross_every_region() -> void:
	for region: String in TRIPS:
		_load(region)
		for trip: Array in TRIPS[region]:
			var why := _send(trip[0], trip[1], trip[2], "gentle")
			check(why == "", "%s: %s from %s to %s: %s" % [region, trip[0], trip[1], trip[2], why])
	RoadData.use(RoadData.FIRST)


func test_the_hard_roads() -> void:
	_load("valle")
	var why := _send("troque", "arracacha", "guadua", "short")
	check(why == "", "over the Alto de La Línea: " + why)
	_load("eje")
	why = _send("turbo", "peaje", "herrajes", "short")
	check(why == "", "through Los Termales: " + why)
	_load("sur")
	why = _send("turbo", "vivero", "cholado", "short")
	check(why == "", "down to Pance: " + why)
	RoadData.use(RoadData.FIRST)


func test_maps_are_well_made() -> void:
	for region: String in RoadData.REGIONS:
		_load(region)
		var area := Rect2(RoadData.origin, RoadData.extent)
		for i in range(0, net.xs.size(), 8):
			check(area.has_point(Vector2(net.xs[i], net.zs[i])), "%s: road %d is inside the map" % [region, net.owners[i]])
			var y := terrain.height(net.xs[i], net.zs[i])
			check(net.enclosed(i) or net.enclosed(mini(i + 4, net.xs.size() - 1)) or net.enclosed(maxi(i - 4, 0)) or y < net.ys[i] - 0.1, "%s: road %d is not buried at %d, %d" % [region, net.owners[i], -net.xs[i], net.zs[i]])
		for key: String in net.junctions:
			check(net.junctions[key].out.size() >= 2, "%s: no dead end at %s" % [region, key])
		for r in net.roads:
			check(r.max_grade < 0.31, "%s: road %d climbs %d %%" % [region, r.index, roundi(r.max_grade * 100.0)])
		check(net.site(RoadData.home) != null, region + " has a first yard")
	RoadData.use(RoadData.FIRST)


func test_gates_go_both_ways() -> void:
	for region: String in RoadData.REGIONS:
		for data: Dictionary in RoadData.REGIONS[region].SITES:
			if data.kind != "gate":
				continue
			var other: Array = RoadData.REGIONS[data.to].SITES
			check(other.any(func(s: Dictionary) -> bool: return s.id == data.id and s.get("to", "") == region),
				"%s leads from %s to %s and back" % [data.n, region, data.to])
		for lang: String in ["es", "en", "pt"]:
			TranslationServer.set_locale(lang)
			check(tr("region_" + region) != "region_" + region, "%s has a name in %s" % [region, lang])


func test_the_tunnel() -> void:
	_load("valle")
	var road: RoadSegment = net.roads.filter(func(r: RoadSegment) -> bool: return r.tunnel.x >= 0.0)[0]
	var mid := net.at(road.index, (road.tunnel.x + road.tunnel.y) / 2.0)
	check(terrain.height(mid.x, mid.z) > mid.y + 30.0, "there is a mountain above")
	check(not terrain.holes.is_empty(), "its mouths are open")
	var hit := RoadHit.new()
	near(terrain.ground(mid.x, mid.z, hit), mid.y, 0.05, "the truck runs below, on the road")
	var axis := net.tunnel_axis(road)
	for s in range(int(road.tunnel.x), int(road.tunnel.y), 10):
		var p := net.at(road.index, s)
		var aside := absf((p.x - axis.from.x) * axis.dir.y - (p.z - axis.from.z) * axis.dir.x)
		check(aside < 3.0, "it is straight at %d m" % s)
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
		check(ended.is_empty() and absf(t.y - mid.y) < 6.0, "the wall on side %d holds" % side)
	RoadData.use(RoadData.FIRST)
