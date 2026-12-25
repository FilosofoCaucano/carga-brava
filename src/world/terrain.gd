class_name Terrain
extends RefCounted
## Height field around the roads.
##
## The mountains are solved once by `tools/bake_terrain.gd` (a multigrid relaxation that takes a few
## seconds) and stored in `data/terrain.bin`. At runtime this class only loads and samples it.

const CELL := 8.0
const PATH := "res://data/terrain.bin"
const MARGIN := 130.0

var net: RoadNetwork
var origin := RoadNetwork.ORIGIN - Vector2(MARGIN, MARGIN)
var nx := ceili((RoadNetwork.EXTENT.x + 2.0 * MARGIN) / CELL) + 1
var nz := ceili((RoadNetwork.EXTENT.y + 2.0 * MARGIN) / CELL) + 1
var heights := PackedFloat32Array()
var road_dist := PackedFloat32Array()   ## Approximate distance to the closest road.
var fixed := PackedByteArray()          ## 1 where the cell belongs to a road bed or a yard.


func _init(network: RoadNetwork) -> void:
	net = network


func load_baked() -> bool:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null or f.get_32() != nx or f.get_32() != nz:
		return false
	var n := nx * nz
	heights.resize(n)
	road_dist.resize(n)
	var raw := f.get_buffer(f.get_length() - f.get_position()).decompress(n * 5, FileAccess.COMPRESSION_ZSTD)
	fixed = raw.slice(n * 4)
	for i in n:
		heights[i] = raw.decode_s16(i * 2) / 64.0
		road_dist[i] = raw.decode_u16(n * 2 + i * 2) / 64.0
	return true


func save_baked() -> void:
	var n := nx * nz
	var raw := PackedByteArray()
	raw.resize(n * 4)
	for i in n:
		raw.encode_s16(i * 2, roundi(heights[i] * 64.0))
		raw.encode_u16(n * 2 + i * 2, roundi(minf(road_dist[i], 1000.0) * 64.0))
	raw.append_array(fixed)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_32(nx)
	f.store_32(nz)
	f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))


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
	var lake: Dictionary = RoadData.LAKE
	return sqrt(pow((-x - lake.x) / lake.rx, 2.0) + pow((z - lake.z) / lake.rz, 2.0))


static func river_x(z: float) -> float:
	return -(170.0 + 45.0 * sin(z / 310.0) + 18.0 * sin(z / 120.0))


## Guard rails go on the side of the ravine, where the drop is bigger than 3 m.
func place_rails(rng: RandomNumberGenerator) -> void:
	for i in net.xs.size():
		if net.on_bridge(i):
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
