class_name Terrain
extends RefCounted
## Height field around the roads.
##
## The mountains are solved once by `tools/bake_terrain.gd` (a multigrid relaxation that takes a few
## seconds) and stored in `data/`, one file for each region. At runtime this class only loads and samples it.

const CELL := 8.0
const MARGIN := 130.0

var net: RoadNetwork
var origin := RoadData.origin - Vector2(MARGIN, MARGIN)
var nx := ceili((RoadData.extent.x + 2.0 * MARGIN) / CELL) + 1
var nz := ceili((RoadData.extent.y + 2.0 * MARGIN) / CELL) + 1
var heights := PackedFloat32Array()
var road_dist := PackedFloat32Array()   ## Approximate distance to the closest road.
var holes := {}                         ## Cells that a tunnel crosses: they are not drawn.
var fixed := PackedByteArray()          ## 1 where the cell belongs to a road bed or a yard.


func _init(network: RoadNetwork) -> void:
	net = network


func load_baked() -> bool:
	var f := FileAccess.open(RoadData.terrain, FileAccess.READ)
	if f == null or f.get_32() != nx or f.get_32() != nz:
		return false
	var n := nx * nz
	var raw := f.get_buffer(f.get_length() - f.get_position()).decompress(n * 5, FileAccess.COMPRESSION_ZSTD)
	heights = _unpack(raw, 0)
	road_dist = _unpack(raw, n * 2)
	fixed = raw.slice(n * 4)
	_open_tunnels()
	return true


func _open_tunnels() -> void:
	for r in net.roads:
		if r.tunnel.x < 0.0:
			continue
		var axis := net.tunnel_axis(r)
		var dir: Vector2 = axis.dir
		for step in int(axis.length / 4.0) + 1:
			var x: float = axis.from.x + dir.x * step * 4.0
			var z: float = axis.from.z + dir.y * step * 4.0
			var roof := lerpf(axis.from.y, axis.to.y, step * 4.0 / axis.length) + 9.5
			for side in range(-10, 11, 5):
				var i := int((z + dir.x * side - origin.y) / CELL) * nx + int((x - dir.y * side - origin.x) / CELL)
				if minf(minf(heights[i], heights[i + 1]), minf(heights[i + nx], heights[i + nx + 1])) < roof:
					holes[i] = true


func save_baked() -> void:
	var raw := _pack(heights)
	raw.append_array(_pack(road_dist))
	raw.append_array(fixed)
	var f := FileAccess.open(RoadData.terrain, FileAccess.WRITE)
	f.store_32(nx)
	f.store_32(nz)
	f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))


## Values go in steps of 1/64 m, up to 500. Each one is stored as its difference with the slope its neighbours suggest,
## which is nearly always tiny: the file ends up three times smaller. All the low bytes go first, then the high ones.
func _pack(values: PackedFloat32Array) -> PackedByteArray:
	var n := nx * nz
	var raw := PackedByteArray()
	raw.resize(n * 2)
	var row := PackedInt32Array()
	row.resize(nx)
	var i := 0
	for iz in nz:
		var left := 0
		var corner := 0
		for ix in nx:
			var here := roundi(minf(values[i], 500.0) * 64.0)
			var rest := here - (left + row[ix] - corner)
			var code := (rest << 1) ^ (rest >> 63)
			raw[i] = code & 255
			raw[n + i] = code >> 8
			corner = row[ix]
			row[ix] = here
			left = here
			i += 1
	return raw


func _unpack(raw: PackedByteArray, at: int) -> PackedFloat32Array:
	var n := nx * nz
	var values := PackedFloat32Array()
	values.resize(n)
	var row := PackedInt32Array()
	row.resize(nx)
	var i := 0
	for iz in nz:
		var left := 0
		var corner := 0
		for ix in nx:
			var code := raw[at + i] | (raw[at + n + i] << 8)
			var up := row[ix]
			left += up - corner + ((code >> 1) ^ -(code & 1))
			corner = up
			row[ix] = left
			values[i] = left / 64.0
			i += 1
	return values


## Terrain height, ignoring roads and yards. Matches the triangulation of the terrain mesh.
func height(x: float, z: float) -> float:
	var fx := clampf((x - origin.x) / CELL, 0.0, nx - 1.01)
	var fz := clampf((z - origin.y) / CELL, 0.0, nz - 1.01)
	var ix := int(fx)
	var iz := int(fz)
	var i := iz * nx + ix
	var u := fx - ix
	var v := fz - iz
	if v > u:
		return heights[i] + (heights[i + nx + 1] - heights[i + nx]) * u + (heights[i + nx] - heights[i]) * v
	return heights[i] + (heights[i + 1] - heights[i]) * u + (heights[i + nx + 1] - heights[i + 1]) * v


## Baked distance to the closest road, good to about a metre near it. Much cheaper than RoadNetwork.near().
func clearance(x: float, z: float) -> float:
	var fx := clampf((x - origin.x) / CELL, 0.0, nx - 1.01)
	var fz := clampf((z - origin.y) / CELL, 0.0, nz - 1.01)
	var i := int(fz) * nx + int(fx)
	var u := fx - int(fx)
	return lerpf(lerpf(road_dist[i], road_dist[i + 1], u), lerpf(road_dist[i + nx], road_dist[i + nx + 1], u), fz - int(fz))


## Drivable surface height plus what kind of surface it is. Fills `hit` and returns the height.
func ground(x: float, z: float, hit: RoadHit) -> float:
	net.near(x, z, hit)
	var pad := net.pad_at(x, z)
	if pad != null and net.pad_depth(pad, x, z) > hit.half_width:
		var depth := net.pad_depth(pad, x, z)
		hit.pad = pad
		hit.dirt = false
		hit.off_road = false
		var from := hit.road_y if hit.dist < 14.0 else pad.y
		hit.ground_y = lerpf(from, pad.y, MathX.ease01((depth - 6.0) / 8.0))
		return hit.ground_y
	hit.pad = null
	if hit.edge < 0:
		hit.off_road = true
		hit.dirt = true
		hit.ground_y = height(x, z)
		return hit.ground_y
	var beyond := hit.dist - hit.half_width
	hit.off_road = beyond > 0.7
	hit.dirt = hit.off_road or net.roads[hit.edge].dirt
	if beyond < 1.8:
		hit.ground_y = hit.road_y
	else:
		hit.ground_y = lerpf(hit.road_y - 0.05, height(x, z), MathX.ease01((beyond - 1.8) / 5.0))
	return hit.ground_y


## 0 at the centre of the lake, 1 at its shore.
static func lake_ratio(x: float, z: float) -> float:
	var lake := RoadData.lake
	if lake.is_empty():
		return INF
	return sqrt(pow((-x - lake.x) / lake.rx, 2.0) + pow((z - lake.z) / lake.rz, 2.0))


static func river_x(z: float) -> float:
	if not RoadData.river:
		return INF
	return -(170.0 + 45.0 * sin(z / 310.0) + 18.0 * sin(z / 120.0))


## Guard rails go on the side of the ravine, where the drop is bigger than 3 m.
func place_rails(rng: RandomNumberGenerator) -> void:
	for i in net.xs.size():
		if net.enclosed(i):
			net.rails[i] = RoadNetwork.BOTH
	for r in net.roads:
		if r.rail_chance <= 0.0:
			continue
		for k in range(0, r.count, 14):
			var i := r.offset + mini(r.count, k + 7)
			var pose := net.at(r.index, (k + 7) * r.step)
			var c := cos(pose.heading) * 20.0
			var s := sin(pose.heading) * 20.0
			var left := height(pose.x + c, pose.z - s) - pose.y
			var right := height(pose.x - c, pose.z + s) - pose.y
			var chance := r.rail_chance + (0.25 if absf(net.curvatures[i]) > 0.02 else 0.0)
			if minf(left, right) > -3.0 or rng.randf() > chance:
				continue
			for m in range(k, mini(k + 14, r.count + 1)):
				if m * r.step > 24.0 and m * r.step < r.length - 24.0:
					net.rails[r.offset + m] = 1 if right < left else -1
