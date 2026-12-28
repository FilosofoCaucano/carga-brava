class_name RoadNetwork
extends RefCounted
## Turns RoadData into sampled roads, and answers spatial and routing queries.

const SAMPLE_STEP := 2.5
const CELL := 24.0
const DOCK_SETBACK := {"depot": 10.0, "fuel": 7.0, "shop": 10.5, "gate": 10.0}   ## Metres from the back of the yard.

var origin := RoadData.origin
var roads: Array[RoadSegment] = []
var sites: Array[Site] = []
var junctions := {}          ## name -> {"x", "y", "z", "out": Array[int]}

# One entry per road sample.
var xs := PackedFloat32Array()
var zs := PackedFloat32Array()
var ys := PackedFloat32Array()
var headings := PackedFloat32Array()
var grades := PackedFloat32Array()
var curvatures := PackedFloat32Array()
var owners := PackedInt32Array()
var rails := PackedInt32Array()   ## 0 none, 1 / -1 = side that has a guard rail, BOTH = bridge or tunnel.

const BOTH := 2

var _cols := 0
var _rows := 0
var _cells: Array[PackedInt32Array] = []


func _init() -> void:
	for key: String in RoadData.nodes:
		var n: Array = RoadData.nodes[key]
		junctions[key] = {"x": -float(n[0]), "z": float(n[1]), "y": float(n[2]), "out": []}
	for i in RoadData.edges.size():
		_build_road(i, RoadData.edges[i])
	rails.resize(xs.size())
	_build_index()
	for data in RoadData.sites:
		sites.append(_build_site(data))


func on_bridge(i: int) -> bool:
	var r := roads[owners[i]]
	var s := (i - r.offset) * r.step
	return r.bridge.x >= 0.0 and s >= r.bridge.x and s <= r.bridge.y


func in_tunnel(i: int) -> bool:
	var r := roads[owners[i]]
	var s := (i - r.offset) * r.step
	return r.tunnel.x >= 0.0 and s >= r.tunnel.x and s <= r.tunnel.y


## Bridges and tunnels: there is no ground next to the road.
func enclosed(i: int) -> bool:
	return on_bridge(i) or in_tunnel(i)


## Straight axis of a tunnel: where it starts and ends, its direction and its length.
func tunnel_axis(r: RoadSegment) -> Dictionary:
	var a := at(r.index, r.tunnel.x)
	var b := at(r.index, r.tunnel.y)
	var along := Vector2(b.x - a.x, b.z - a.z)
	return {"from": Vector3(a.x, a.y, a.z), "to": Vector3(b.x, b.y, b.z), "dir": along.normalized(), "length": along.length()}


func has_rail(i: int, side: int) -> bool:
	return rails[i] == side or rails[i] == BOTH


func site(id: String) -> Site:
	for s in sites:
		if s.id == id:
			return s
	return null


func _build_road(i: int, data: Dictionary) -> void:
	var r := RoadSegment.new()
	r.index = i
	r.a = data.a
	r.b = data.b
	r.title = data.get("n", "")
	r.town = data.get("town", false)
	r.city = data.get("city", false)
	r.dirt = data.get("dirt", false)
	r.no_cars = data.get("no_cars", false)
	r.rail_chance = data.get("rail", 0.0)
	if data.has("bridge"):
		r.bridge = Vector2(data.bridge[0], data.bridge[1])
	if data.has("tunnel"):
		r.tunnel = Vector2(data.tunnel[0], data.tunnel[1])
	r.half_width = data.get("w", RoadData.LANE_HALF_WIDTH)
	var from: Dictionary = junctions[r.a]
	var to: Dictionary = junctions[r.b]
	var pts := PackedVector2Array([Vector2(from.x, from.z)])
	for p: Array in data.p:
		pts.append(Vector2(-p[0], p[1]))
	pts.append(Vector2(to.x, to.z))
	var curve := CentripetalCurve.new(pts)
	r.length = curve.length
	r.count = roundi(r.length / SAMPLE_STEP)
	r.step = r.length / r.count
	r.offset = xs.size()
	from.out.append(i)
	to.out.append(i)
	var samples := curve.evenly_spaced(r.count)

	# Spread the climb following the grade profile, flat near both junctions.
	var profile: Array = data.get("g", [1, 1])
	var weights := PackedFloat32Array()
	var total := 0.0
	for k in r.count + 1:
		var s := k * r.step
		var f := float(k) / r.count * (profile.size() - 1)
		var j := mini(profile.size() - 2, int(f))
		var w := lerpf(profile[j], profile[j + 1], MathX.ease01(f - j))
		w *= MathX.ease01((s - 14.0) / 22.0) * MathX.ease01((r.length - 14.0 - s) / 22.0)
		weights.append(w)
		total += w
	var scale := (float(to.y) - float(from.y)) / maxf(total * r.step, 1.0)
	var y: float = from.y
	for k in r.count + 1:
		var prev := samples[maxi(0, k - 1)]
		var next := samples[mini(r.count, k + 1)]
		var grade := weights[k] * scale
		xs.append(samples[k].x)
		zs.append(samples[k].y)
		ys.append(y)
		headings.append(atan2(next.x - prev.x, next.y - prev.y))
		grades.append(grade)
		owners.append(i)
		r.max_grade = maxf(r.max_grade, absf(grade))
		y += grade * r.step
	for k in r.count + 1:
		var k0 := maxi(0, k - 2)
		var k1 := mini(r.count, k + 2)
		var turn := MathX.wrap_angle(headings[r.offset + k1] - headings[r.offset + k0])
		curvatures.append(turn / (r.step * maxi(1, k1 - k0)))
	roads.append(r)


func _build_index() -> void:
	_cols = ceili(RoadData.extent.x / CELL)
	_rows = ceili(RoadData.extent.y / CELL)
	_cells.resize(_cols * _rows)
	for i in xs.size():
		var c := int((zs[i] - origin.y) / CELL) * _cols + int((xs[i] - origin.x) / CELL)
		_cells[c].append(i)


func _build_site(data: Dictionary) -> Site:
	var s := Site.new()
	var road := roads[data.e]
	var pose := at(data.e, road.length * float(data.f))
	s.id = data.id
	s.kind = data.kind
	s.title = data.n
	s.town = data.get("town", "")
	s.leads_to = data.get("to", "")
	s.color = MathX.rgb(data.col)
	s.edge = data.e
	s.side = data.s
	s.edge_s = road.length * float(data.f)
	s.road_x = pose.x
	s.road_z = pose.z
	s.y = pose.y
	s.heading = pose.heading
	s.out_x = -cos(pose.heading) * s.side
	s.out_z = sin(pose.heading) * s.side
	s.inward = atan2(s.out_x, s.out_z)
	var depth := road.half_width + 2.0 + RoadData.PAD_DEPTH / 2.0
	s.center = Vector2(pose.x + s.out_x * depth, pose.z + s.out_z * depth)
	s.dock = RoadData.LANE_HALF_WIDTH + 2.0 + RoadData.PAD_DEPTH - DOCK_SETBACK[s.kind]
	return s


## Fills `hit` with the closest road within one or two cells.
func near(x: float, z: float, hit: RoadHit) -> void:
	var cx := floori((x - origin.x) / CELL)
	var cz := floori((z - origin.y) / CELL)
	var best := -1
	var best_d2 := 1e12
	for row in range(maxi(0, cz - 1), mini(_rows - 1, cz + 1) + 1):
		for col in range(maxi(0, cx - 1), mini(_cols - 1, cx + 1) + 1):
			for i in _cells[row * _cols + col]:
				var ex := x - xs[i]
				var ez := z - zs[i]
				var d2 := ex * ex + ez * ez
				if d2 < best_d2:
					best_d2 = d2
					best = i
	if best < 0:
		hit.clear()
		return
	var road := roads[owners[best]]
	var h := headings[best]
	var dx := x - xs[best]
	var dz := z - zs[best]
	var along := clampf(dx * sin(h) + dz * cos(h), -road.step, road.step)
	hit.index = best
	hit.edge = road.index
	hit.s = clampf((best - road.offset) * road.step + along, 0.0, road.length)
	hit.d = -dx * cos(h) + dz * sin(h)
	hit.dist = maxf(absf(hit.d), sqrt(best_d2) - road.step)
	hit.curvature = curvatures[best]
	hit.heading = h + hit.curvature * along
	hit.grade = grades[best]
	hit.road_y = ys[best] + hit.grade * along
	hit.half_width = road.half_width


## Pose at distance `s` along road `edge`, shifted `lateral` metres to its right.
func at(edge: int, s: float, lateral := 0.0, pose: RoadPose = null) -> RoadPose:
	if pose == null:
		pose = RoadPose.new()
	var road := roads[edge]
	var f := clampf(s / road.step, 0.0, road.count - 0.001)
	var i := road.offset + int(f)
	var w := f - int(f)
	pose.heading = headings[i] + MathX.wrap_angle(headings[i + 1] - headings[i]) * w
	pose.x = lerpf(xs[i], xs[i + 1], w) - cos(pose.heading) * lateral
	pose.z = lerpf(zs[i], zs[i + 1], w) + sin(pose.heading) * lateral
	pose.y = lerpf(ys[i], ys[i + 1], w)
	pose.grade = grades[i]
	pose.curvature = curvatures[i]
	pose.index = i
	return pose


## Yard that contains the point (grown by `margin`), or null.
func pad_at(x: float, z: float, margin := 0.0) -> Site:
	for s in sites:
		var dx := x - s.road_x
		var dz := z - s.road_z
		if dx * dx + dz * dz > 5000.0:
			continue
		var along := dx * sin(s.heading) + dz * cos(s.heading)
		var depth := pad_depth(s, x, z)
		if absf(along) < RoadData.PAD_WIDTH / 2.0 + margin and depth > 0.0 \
				and depth < RoadData.LANE_HALF_WIDTH + 2.0 + RoadData.PAD_DEPTH + margin:
			return s
	return null


func pad_depth(s: Site, x: float, z: float) -> float:
	return (x - s.road_x) * s.out_x + (z - s.road_z) * s.out_z


## Cost used by the GPS. "gentle" avoids steep and dirt roads; "short" only looks at distance.
func edge_cost(road: RoadSegment, mode: String) -> float:
	var k := 1.0
	if mode == "gentle":
		k = 9.0 if road.max_grade > 0.13 else (1.3 if road.max_grade > 0.085 else 1.0)
	return road.length * k * (3.0 if road.dirt and mode != "short" else 1.0)


## Best route from a position and heading to a site.
func route(x: float, z: float, heading: float, target: Site, mode: String) -> Route:
	var hit := RoadHit.new()
	near(x, z, hit)
	if hit.edge < 0:
		_nearest_anywhere(x, z, hit)
	var start := roads[hit.edge]
	var goal := roads[target.edge]
	var forward := cos(heading - hit.heading) >= 0.0
	var unit_start := edge_cost(start, mode) / start.length
	var unit_goal := edge_cost(goal, mode) / goal.length
	# Turning around costs as much as 160 m.
	var seeds := {start.a: hit.s * unit_start + (160.0 if forward else 0.0)}
	var to_b := (start.length - hit.s) * unit_start + (0.0 if forward else 160.0)
	seeds[start.b] = minf(to_b, seeds.get(start.b, INF))
	var prev := {}
	var cost := _dijkstra(seeds, mode, prev)

	var best := INF
	var via := ""
	if goal == start:
		best = absf(target.edge_s - hit.s) * unit_start + (0.0 if (target.edge_s > hit.s) == forward else 160.0)
		via = "direct"
	if cost[goal.a] + target.edge_s * unit_goal < best:
		best = cost[goal.a] + target.edge_s * unit_goal
		via = "a"
	if cost[goal.b] + (goal.length - target.edge_s) * unit_goal < best:
		via = "b"
	var out := Route.new()
	if via == "direct":
		out.add_leg(start, hit.s, target.edge_s)
		return out
	var legs := [[goal, 0.0 if via == "a" else goal.length, target.edge_s]]
	var node: String = goal.a if via == "a" else goal.b
	while prev.has(node):
		var before: String = prev[node][0]
		var road := roads[prev[node][1]]
		legs.push_front([road, 0.0 if road.a == before else road.length, road.length if road.a == before else 0.0])
		node = before
	legs.push_front([start, hit.s, 0.0 if node == start.a else start.length])
	for leg: Array in legs:
		out.add_leg(leg[0], leg[1], leg[2])
	return out


func _nearest_anywhere(x: float, z: float, hit: RoadHit) -> void:
	var best := INF
	for i in range(0, xs.size(), 6):
		var d2 := (xs[i] - x) ** 2 + (zs[i] - z) ** 2
		if d2 < best:
			best = d2
			hit.edge = owners[i]
			hit.s = (i - roads[owners[i]].offset) * roads[owners[i]].step
			hit.heading = headings[i]


func _dijkstra(seeds: Dictionary, mode: String, prev: Dictionary) -> Dictionary:
	var cost := {}
	for key: String in junctions:
		cost[key] = seeds.get(key, INF)
	var open := junctions.keys()
	while not open.is_empty():
		var node: String = open[0]
		for key: String in open:
			if cost[key] < cost[node]:
				node = key
		open.erase(node)
		for e: int in junctions[node].out:
			var road := roads[e]
			var other := road.b if road.a == node else road.a
			var c: float = cost[node] + edge_cost(road, mode)
			if c < cost[other]:
				cost[other] = c
				prev[other] = [node, e]
	return cost
