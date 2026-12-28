extends SceneTree
## Solves the height field of a region and writes its file in data/.
## Usage: godot --headless --path . --script tools/bake_terrain.gd -- [region]
##
## Cells under roads and yards are fixed. The rest is relaxed from coarse to fine (multigrid) towards
## the average of its neighbours, with a weak pull to a "base" shape: flat valley, then mountain.

var net: RoadNetwork
var t: Terrain
var road_y: PackedFloat32Array
var owner_edge: PackedInt32Array
var tunnels: Array[Dictionary] = []


func _initialize() -> void:
	var start := Time.get_ticks_msec()
	var args := OS.get_cmdline_user_args()
	RoadData.use(args[0] if args else RoadData.FIRST)
	net = RoadNetwork.new()
	for r in net.roads:
		if r.tunnel.x >= 0.0:
			tunnels.append(net.tunnel_axis(r))
	t = Terrain.new(net)
	var n := t.nx * t.nz
	t.heights.resize(n)
	t.road_dist.resize(n)
	t.road_dist.fill(999.0)
	t.fixed.resize(n)
	road_y.resize(n)
	owner_edge.resize(n)
	owner_edge.fill(-1)
	_pin_roads()
	_pin_yards()
	_pin_landmarks()
	_spread_distance()
	_relax_and_detail()
	t.save_baked()
	print("Terrain baked: %d x %d cells in %d ms" % [t.nx, t.nz, Time.get_ticks_msec() - start])
	quit()


func _pin_roads() -> void:
	var c := Terrain.CELL
	var n := t.nx * t.nz
	var best := PackedFloat32Array()
	best.resize(n)
	best.fill(1e9)
	for i in range(0, net.xs.size(), 2):
		var fx := (net.xs[i] - t.origin.x) / c
		var fz := (net.zs[i] - t.origin.y) / c
		for iz in range(maxi(0, ceili(fz - 6)), mini(t.nz - 1, floori(fz + 6)) + 1):
			for ix in range(maxi(0, ceili(fx - 6)), mini(t.nx - 1, floori(fx + 6)) + 1):
				var dx := t.origin.x + ix * c - net.xs[i]
				var dz := t.origin.y + iz * c - net.zs[i]
				var d2 := dx * dx + dz * dz
				var k := iz * t.nx + ix
				if d2 < best[k]:
					best[k] = d2
					owner_edge[k] = i
	var hit := RoadHit.new()
	for k in n:
		var i := owner_edge[k]
		if i < 0:
			continue
		net.near(t.origin.x + (k % t.nx) * c, t.origin.y + (k / t.nx) * c, hit)
		t.road_dist[k] = sqrt(best[k]) if hit.edge < 0 else hit.dist
		road_y[k] = net.ys[i] if hit.edge < 0 else hit.road_y
		if t.road_dist[k] < net.roads[net.owners[i]].half_width + 7.4 and not net.enclosed(i):
			t.fixed[k] = 1
			t.heights[k] = road_y[k] - 0.6


func _pin_yards() -> void:
	for k in t.nx * t.nz:
		var x := t.origin.x + (k % t.nx) * Terrain.CELL
		var z := t.origin.y + (k / t.nx) * Terrain.CELL
		var pad := net.pad_at(x, z, 9.0)
		if pad != null and net.pad_depth(pad, x, z) > 13.0:
			t.fixed[k] = 1
			t.heights[k] = pad.y - 0.35
			t.road_dist[k] = minf(t.road_dist[k], 5.0)


## The top of a hill with something on it is flat and as high as the map says.
func _pin_landmarks() -> void:
	for mark in RoadData.landmarks:
		for k in t.nx * t.nz:
			var at := Vector2(-t.origin.x - (k % t.nx) * Terrain.CELL, t.origin.y + (k / t.nx) * Terrain.CELL)
			if at.distance_to(mark.at) < 15.0:
				t.fixed[k] = 1
				t.heights[k] = mark.y


func _spread_distance() -> void:
	for sweep in 2:
		var dir := 1 if sweep == 1 else -1
		var steps := [[dir, 0, 8.0], [0, dir, 8.0], [dir, dir, 11.3], [-dir, dir, 11.3]]
		for j in t.nx * t.nz:
			var k := t.nx * t.nz - 1 - j if sweep == 1 else j
			var ix := k % t.nx
			var iz := k / t.nx
			for s: Array in steps:
				var jx: int = ix + s[0]
				var jz: int = iz + s[1]
				if jx >= 0 and jx < t.nx and jz >= 0 and jz < t.nz:
					t.road_dist[k] = minf(t.road_dist[k], t.road_dist[jz * t.nx + jx] + s[2])


func _base_height(x: float, z: float) -> float:
	var west := -x
	if RoadData.region != "valle":
		return RoadData.REGIONS[RoadData.region].base_height(west, z)
	if west < 170.0:
		return _pacific_height(west)
	var h := 1.0 + MathX.ease01((west - 1130.0) / 780.0) * 225.0
	# Behind Sevilla: high mountain to the south, the hills of Quindío to the north and the Central Cordillera at the end.
	h += MathX.ease01((west - 2150.0) / 420.0) * 90.0 * MathX.ease01((1700.0 - z) / 250.0)
	h += MathX.ease01((west - 3560.0) / 250.0) * 140.0 - MathX.ease01((west - 3960.0) / 200.0) * 95.0
	return h + (MathX.ease01((west - 850.0) / 260.0) * 9.0 if west < 1100.0 else 0.0)


## The other bank: flat land, a mountain with a lake on top and the coast.
func _pacific_height(west: float) -> float:
	var up := MathX.ease01((-230.0 - west) / 420.0) * 128.0
	var down := MathX.ease01((-960.0 - west) / 420.0) * 128.0
	return 1.0 + up - down - MathX.ease01((RoadData.coast + 45.0 - west) / 60.0) * 9.0


func _relax_and_detail() -> void:
	var coarse := PackedFloat32Array()
	var coarse_w := 0
	var coarse_h := 0
	var sweeps := {8: 260, 4: 90, 2: 40, 1: 24}
	for f: int in [8, 4, 2, 1]:
		var w := ceili(float(t.nx) / f)
		var h := ceili(float(t.nz) / f)
		var v := PackedFloat32Array()
		var count := PackedInt32Array()
		v.resize(w * h)
		count.resize(w * h)
		for k in t.nx * t.nz:
			if t.fixed[k]:
				var c := (k / t.nx / f) * w + (k % t.nx) / f
				v[c] += t.heights[k]
				count[c] += 1
		var base := PackedFloat32Array()
		base.resize(w * h)
		for c in w * h:
			var ix := c % w
			var iz := c / w
			base[c] = _base_height(t.origin.x + (ix + 0.5) * f * Terrain.CELL, t.origin.y + (iz + 0.5) * f * Terrain.CELL)
			if count[c] > 0:
				v[c] /= count[c]
			elif coarse_w > 0:
				v[c] = _bilinear(coarse, coarse_w, coarse_h, (ix + 0.5) / 2.0 - 0.5, (iz + 0.5) / 2.0 - 0.5)
			else:
				v[c] = base[c]
		var pull := 9e-4 * f * f
		for _n in sweeps[f]:
			for iz in range(1, h - 1):
				for c in range(iz * w + 1, iz * w + w - 1):
					if count[c] == 0:
						v[c] = (1.0 - pull) * 0.25 * (v[c - 1] + v[c + 1] + v[c - w] + v[c + w]) + pull * base[c]
		coarse = v
		coarse_w = w
		coarse_h = h
	_add_detail(coarse)


func _bilinear(v: PackedFloat32Array, w: int, h: int, fx: float, fz: float) -> float:
	fx = clampf(fx, 0.0, w - 1.01)
	fz = clampf(fz, 0.0, h - 1.01)
	var i := int(fz) * w + int(fx)
	var u := fx - int(fx)
	return lerpf(lerpf(v[i], v[i + 1], u), lerpf(v[i + w], v[i + w + 1], u), fz - int(fz))


func _add_detail(smooth: PackedFloat32Array) -> void:
	for k in t.nx * t.nz:
		if t.fixed[k]:
			continue
		var x := t.origin.x + (k % t.nx) * Terrain.CELL
		var z := t.origin.y + (k / t.nx) * Terrain.CELL
		var y := smooth[k]
		var d := t.road_dist[k]
		var hill := MathX.ease01((y - 12.0) / 70.0)
		var ridge := 1.0 - absf(_noise(x / 210.0, z / 210.0)) * 2.0
		y += hill * MathX.ease01((d - 14.0) / 85.0) * (ridge * 38.0 + _noise(x / 70.0, z / 70.0) * 13.0)
		y += MathX.ease01((d - 14.0) / 40.0) * _noise(x / 34.0, z / 34.0) * (0.7 + hill * 3.4)
		var bridge := owner_edge[k] >= 0 and net.on_bridge(owner_edge[k])
		var under := owner_edge[k] >= 0 and net.in_tunnel(owner_edge[k])
		y = _over_tunnels(x, z, y)
		var to_river := absf(x - Terrain.river_x(z))
		if to_river < 60.0 and (d > 22.0 or bridge):
			y = lerpf(-6.5, y, MathX.ease01((to_river - 16.0) / 42.0))
		var lake := Terrain.lake_ratio(x, z)
		if lake < 2.5:
			# A bowl for the water, with a rim that slopes down on the outside.
			var surface: float = RoadData.lake.y
			var rim := surface + 2.2 - maxf(0.0, lake - 1.25) * 125.0
			y = lerpf(surface - 6.0, maxf(y, rim), MathX.ease01((lake - 0.86) / 0.28))
		if -x < RoadData.coast + 40.0 and d > 14.0:
			y = lerpf(y, -7.0, MathX.ease01((RoadData.coast + 40.0 + x) / 40.0))
		if bridge and not RoadData.river:
			y = minf(y, road_y[k] - 18.0 + d * 0.3)     # A gorge under the viaducts.
		if owner_edge[k] >= 0 and not bridge and not under:
			# Keep banks and ravines within a believable slope next to the road.
			var out := maxf(0.0, d - 11.0)
			y = clampf(y, road_y[k] - 0.6 - out * 1.75, road_y[k] - 0.6 + out * 1.1)
		t.heights[k] = y


## The mountain on top of the tunnels: 13 m above the road at their mouths and much more inside.
func _over_tunnels(x: float, z: float, y: float) -> float:
	for axis in tunnels:
		var dx: float = x - axis.from.x
		var dz: float = z - axis.from.z
		var dir: Vector2 = axis.dir
		var s := dx * dir.x + dz * dir.y
		var into: float = minf(s, axis.length - s)
		var aside := absf(dx * dir.y - dz * dir.x)
		if into < 0.0 or aside > 240.0:
			continue
		var top: float = lerpf(axis.from.y, axis.to.y, s / axis.length) + 13.0 + 55.0 * MathX.ease01(into / 110.0)
		y = maxf(y, lerpf(top, y, MathX.ease01((aside - 40.0) / 200.0)))
	return y


func _hash(ix: float, iz: float) -> float:
	var v := sin(ix * 127.1 + iz * 311.7) * 43758.5453
	return v - floorf(v)


func _noise(x: float, z: float) -> float:
	var ix := floorf(x)
	var iz := floorf(z)
	var u := MathX.ease01(x - ix)
	var v := MathX.ease01(z - iz)
	return lerpf(lerpf(_hash(ix, iz), _hash(ix + 1, iz), u), lerpf(_hash(ix, iz + 1), _hash(ix + 1, iz + 1), u), v) * 2.0 - 1.0
