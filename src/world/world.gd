class_name World
extends Node3D
## Builds everything you can see and hit from the road network and the terrain.
## Work is split in small steps so the loading bar moves, even on the web where there are no threads.

signal progress(ratio: float)

const TERRAIN_BLOCK := 30          ## Cells per terrain chunk (240 m).
const VIEW_LIMIT := 420.0          ## Further than this from any road, the ground is drawn with large triangles.
const TERRAIN_SIGHT := 3400.0       ## The ground beyond this is lost in the haze.
const FAR_CELLS := 5               ## Side of those large pieces, in cells.
const ROAD_PIECE := 56             ## Samples in each piece of road, about 110 m.
const ROAD_SIGHT := 900.0          ## Further than this they are not drawn.
const CROP_SIGHT := 260.0
const LOADING_SLICE := 100         ## Milliseconds of work between two moves of the loading bar.
const PLAYING_SLICE := 4           ## The same once the game is on screen: it has to stay smooth.

const GRASS_VALLEY := [0x9AB652, 0x86A747, 0xB3BA58, 0x749942, 0xA7A24F]
const GRASS_HILL := [0x5F9A3C, 0x4B8A3A, 0x6FA646, 0x3F7A3A, 0x86AD4C]
const GRASS_MIST := [0x3E8A4C, 0x2F7A45, 0x4E9A50, 0x2B6B42, 0x5FA85A]
const CONTAINERS := [0xB23A2A, 0x1F5FA8, 0xE09F1E, 0x2E8B57, 0x8A8F94]
const CROPS := {"vines": "vine", "pines": "pineapple", "mist": "heliconia"}   ## The valley has cane below and coffee above.
const COBBLES := [0x8B8478, 0x867F73, 0x908A7E]   ## Paving stones of the towns.

static var LEVEL_COLORS: Array[Color] = [MathX.rgb(0x2E8B57), MathX.rgb(0xF2B60D), MathX.rgb(0xC8322B)]   ## Easy, medium, hard.

var net := RoadNetwork.new()
var terrain := Terrain.new(net)
var obstacles := ObstacleGrid.new()
var plots := Plots.new()
var towns := Towns.new()
var leaving := false               ## Set it before changing maps: finish() stops there.
var complete := false              ## True when finish() has added the last piece.

var _rng := RandomNumberGenerator.new()
var _solid := StandardMaterial3D.new()
var _signal_heads: Array[MeshInstance3D] = []
var _hit := RoadHit.new()
var _later: Array[Callable] = []
var _plants := {}                  ## Meshes shared by all the pieces of crops.


## Builds everything that can be seen from `eye`. Roads and crops too far to be drawn wait for finish(), so the game
## starts sooner.
func build(eye: Vector2) -> void:
	_rng.seed = 2026
	_solid.vertex_color_use_as_albedo = true
	_solid.vertex_color_is_srgb = true
	_solid.roughness = 1.0
	_solid.metallic_specular = 0.0
	terrain.load_baked()
	terrain.place_rails(_rng)
	add_child(towns)
	towns.setup(self, _solid, eye)
	var steps: Array[Callable] = []
	for iz in range(0, terrain.nz - 1, TERRAIN_BLOCK):
		for ix in range(0, terrain.nx - 1, TERRAIN_BLOCK):
			steps.append(_terrain_block.bind(ix, iz))
	steps.append_array([_far_ground, _junctions, _bridges, _tunnels, _waterfall])
	if RoadData.river:
		steps.append(_river)
	if RoadData.lake:
		steps.append(_lake)
	if RoadData.coast > -INF:
		steps.append_array([_sea, _harbour])
	for s in net.sites:
		steps.append(_yard.bind(s))
	steps.append_array(towns.steps())
	steps.append_array([_road_signs, _traffic_lights, _trees, _far_mountains])
	var pieces: Array[Dictionary] = []
	for r in net.roads:
		for start in range(0, r.count, ROAD_PIECE):
			var i := r.offset + mini(r.count, start + ROAD_PIECE / 2)
			var away := eye.distance_to(Vector2(net.xs[i], net.zs[i])) - r.step * ROAD_PIECE
			pieces.append({"away": away - ROAD_SIGHT, "build": _road_piece.bind(r, start)})
			pieces.append({"away": away - CROP_SIGHT, "build": _crops_piece.bind(r, start)})
	pieces.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.away < q.away)
	for p in pieces:
		(steps if p.away < 0.0 else _later).append(p.build)
	await _work(steps, LOADING_SLICE, true)
	progress.emit(1.0)


## Something else that finish() has to build.
func later(step: Callable) -> void:
	_later.push_front(step)


## Adds the rest little by little, the closest first, while the game is already on screen.
func finish() -> void:
	await _work(_later, PLAYING_SLICE, false)
	if leaving:
		return
	_later.clear()
	complete = true


func _work(steps: Array[Callable], slice: int, report: bool) -> void:
	var last := Time.get_ticks_msec()
	for i in steps.size():
		steps[i].call()
		if Time.get_ticks_msec() - last >= slice:
			if report:
				progress.emit(float(i + 1) / steps.size())
			await get_tree().process_frame
			if leaving:
				return
			last = Time.get_ticks_msec()


func _add(builder: MeshBuilder, distance := 0.0, shadows := true) -> MeshInstance3D:
	return _add_mesh(builder.mesh(), distance, shadows)


func _add_mesh(mesh: ArrayMesh, distance: float, shadows: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _solid
	node.visibility_range_end = distance
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


static func frame(x: float, y: float, z: float, heading: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, heading), Vector3(x, y, z))


## Which countryside grows here: "valley", "vines", "mist", "pines" or "coast".
static func region(x: float, y: float) -> String:
	if RoadData.region != "valle":
		return "mist" if y > 300.0 else "valley"
	if x < -170.0:
		return "valley"
	if x < 210.0 and y < 14.0:
		return "vines"
	if x > 1180.0 and y < 26.0:
		return "coast"
	return "pines" if y > 98.0 and y < 118.0 and x < 990.0 else "mist"


# --- Ground -----------------------------------------------------------------------------------------

## The heaviest step of all, 270,000 triangles in total, so it writes them straight into the arrays.
func _terrain_block(ix0: int, iz0: int) -> void:
	var t := terrain
	var soil := MathX.rgb(0xA5714A)
	var rock := MathX.rgb(0x8A7A63)
	var paramo := MathX.rgb(0x8B9A5C)
	var sand := MathX.rgb(0xB9A678)
	var valley := _colors(GRASS_VALLEY)
	var hill := _colors(GRASS_MIST if t.origin.x + ix0 * Terrain.CELL > 210.0 else GRASS_HILL)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var room := TERRAIN_BLOCK * TERRAIN_BLOCK * 6
	points.resize(room)
	normals.resize(room)
	colors.resize(room)
	var n := 0
	var lake: Dictionary = RoadData.lake
	var size := TERRAIN_BLOCK * Terrain.CELL
	var lakeside: bool = not lake.is_empty() and absf(t.origin.x + ix0 * Terrain.CELL + size / 2.0 + lake.x) < lake.rx * 1.1 + size \
		and absf(t.origin.y + iz0 * Terrain.CELL + size / 2.0 - lake.z) < lake.rz * 1.1 + size
	for iz in range(iz0, mini(iz0 + TERRAIN_BLOCK, t.nz - 1)):
		var z0 := t.origin.y + iz * Terrain.CELL
		for ix in range(ix0, mini(ix0 + TERRAIN_BLOCK, t.nx - 1)):
			var i := iz * t.nx + ix
			var d := t.road_dist[i]
			if d > VIEW_LIMIT or t.holes.has(i):
				continue
			var x0 := t.origin.x + ix * Terrain.CELL
			var a := Vector3(x0, t.heights[i], z0)
			var far := Vector3(x0 + Terrain.CELL, t.heights[i + t.nx + 1], z0 + Terrain.CELL)
			var plot := absi(floori(x0 / 74.0) * 7 + floori((z0 + x0 * 0.2) / 58.0) * 13)
			var wet: bool = lakeside and Terrain.lake_ratio(x0, z0) < 1.08
			for half in 2:
				var side := Vector3(x0, t.heights[i + t.nx], z0 + Terrain.CELL) if half == 0 \
					else Vector3(x0 + Terrain.CELL, t.heights[i + 1], z0)
				var y := (a.y + side.y + far.y) / 3.0
				var slope := (maxf(a.y, maxf(side.y, far.y)) - minf(a.y, minf(side.y, far.y))) / Terrain.CELL
				var high := clampf((y - 9.0) / 30.0, 0.0, 1.0)
				var on_hill := _rng.randf() < high * high * (3.0 - 2.0 * high)
				var shade := (plot + (1 if _rng.randf() < 0.2 else 0)) % 5
				var color := hill[shade] if on_hill else valley[shade]
				if y > 200.0:
					color = color.lerp(paramo, MathX.ease01((y - 200.0) / 90.0) * 0.5)
				if slope > 0.8 and d < 32.0:
					color = color.lerp(soil, 0.72)
				elif slope > 1.05:
					color = color.lerp(rock, 0.55)
				if y < -1.2 or (wet and y < RoadData.lake.y + 1.2):
					color = color.lerp(sand, 0.8)
				color *= 0.8 + _rng.randf() * 0.12
				var b := far if half == 0 else side
				var c := side if half == 0 else far
				var normal := (c - a).cross(b - a).normalized()
				points[n] = a
				points[n + 1] = b
				points[n + 2] = c
				normals[n] = normal
				normals[n + 1] = normal
				normals[n + 2] = normal
				colors[n] = color
				colors[n + 1] = color
				colors[n + 2] = color
				n += 3
	if n == 0:
		return
	points.resize(n)
	normals.resize(n)
	colors.resize(n)
	_add_mesh(MeshBuilder.from_arrays(points, normals, colors), TERRAIN_SIGHT, false)


## The land nobody can reach. Without it, the last hill in sight would float in the sky.
func _far_ground() -> void:
	var t := terrain
	var wide := ceili((t.nx - 1) / float(FAR_CELLS))
	var deep := ceili((t.nz - 1) / float(FAR_CELLS))
	var missing := PackedByteArray()      # How many cells of each piece are beyond the limit.
	missing.resize(wide * deep)
	for iz in t.nz - 1:
		for ix in t.nx - 1:
			if t.road_dist[iz * t.nx + ix] > VIEW_LIMIT:
				missing[iz / FAR_CELLS * wide + ix / FAR_CELLS] += 1
	var whole := FAR_CELLS * FAR_CELLS
	var b := MeshBuilder.new()
	for gz in deep:
		for gx in wide:
			var g := gz * wide + gx
			var ix := gx * FAR_CELLS
			var iz := gz * FAR_CELLS
			if missing[g] == 0:
				continue
			if missing[g] < whole:
				for k in whole:
					_far_cell(b, ix + k % FAR_CELLS, iz + k / FAR_CELLS)
				continue
			# A fan around the middle. Next to small cells its edge follows every one of them, to leave no cracks.
			var edge: Array[Vector3] = []
			for side: Array in [[ix, iz, 1, 0, gz > 0 and missing[g - wide] < whole],
					[ix + FAR_CELLS, iz, 0, 1, gx < wide - 1 and missing[g + 1] < whole],
					[ix + FAR_CELLS, iz + FAR_CELLS, -1, 0, gz < deep - 1 and missing[g + wide] < whole],
					[ix, iz + FAR_CELLS, 0, -1, gx > 0 and missing[g - 1] < whole]]:
				for k in (FAR_CELLS if side[4] else 1):
					edge.append(_ground_point(side[0] + side[2] * k, side[1] + side[3] * k))
			var middle := _ground_point(ix + FAR_CELLS / 2, iz + FAR_CELLS / 2)
			var color := _far_color(middle)
			for k in edge.size():
				b.tri(middle, edge[k], edge[(k + 1) % edge.size()], color)
	_add(b, 0.0, false)


func _far_cell(b: MeshBuilder, ix: int, iz: int) -> void:
	if ix >= terrain.nx - 1 or iz >= terrain.nz - 1 or terrain.road_dist[iz * terrain.nx + ix] <= VIEW_LIMIT:
		return
	var a := _ground_point(ix, iz)
	var c := _ground_point(ix + 1, iz + 1)
	var color := _far_color(a)
	b.tri(a, c, _ground_point(ix, iz + 1), color)
	b.tri(a, _ground_point(ix + 1, iz), c, color)


func _ground_point(ix: int, iz: int) -> Vector3:
	return Vector3(terrain.origin.x + ix * Terrain.CELL, terrain.heights[iz * terrain.nx + ix], terrain.origin.y + iz * Terrain.CELL)


func _far_color(p: Vector3) -> Color:
	var codes := GRASS_VALLEY if p.y < 24.0 else (GRASS_MIST if p.x > 210.0 else GRASS_HILL)
	var color := MathX.rgb(codes[absi(floori(p.x / 74.0) * 7 + floori((p.z + p.x * 0.2) / 58.0) * 13) % 5])
	return color.lerp(MathX.rgb(0x8B9A5C), MathX.ease01((p.y - 200.0) / 90.0) * 0.5) * 0.86


static func _colors(codes: Array) -> PackedColorArray:
	return PackedColorArray(codes.map(func(c: int) -> Color: return MathX.rgb(c)))


func _river() -> void:
	var b := MeshBuilder.new()
	var blue := MathX.rgb(0x6FA3B0)
	for z in range(-200, 2600, 40):
		var a := Terrain.river_x(z)
		var c := Terrain.river_x(z + 40)
		b.floor_quad(Vector3(a - 34, -2.6, z), Vector3(a + 34, -2.6, z), Vector3(c + 34, -2.6, z + 40),
			Vector3(c - 34, -2.6, z + 40), blue)
	_add(b, 0.0, false)


func _lake() -> void:
	var b := MeshBuilder.new()
	var lake: Dictionary = RoadData.lake
	var center := Vector3(-lake.x, lake.y, lake.z)
	for ring in 5:
		for i in 28:
			var corners: Array[Vector3] = []
			for p: Vector2i in [Vector2i(ring, i), Vector2i(ring + 1, i), Vector2i(ring + 1, i + 1), Vector2i(ring, i + 1)]:
				var a := TAU * p.y / 28.0
				corners.append(center + Vector3(cos(a) * lake.rx, 0, sin(a) * lake.rz) * (p.x * 0.22))
			var blue := MathX.rgb([0x2C7DA3, 0x3083A9, 0x2A789D][(ring * 2 + i) % 3])
			b.floor_quad(corners[0], corners[1], corners[2], corners[3], blue)
	# Little sails: this lake is famous for its wind.
	for i in 7:
		var a := TAU * i / 7.0 + 0.5
		var t := frame(center.x + cos(a) * lake.rx * 0.5, center.y, center.z + sin(a) * lake.rz * 0.55, i * 1.3)
		b.box(t, Vector3(0, 0.15, 0), Vector3(0.7, 0.3, 3.0), MathX.rgb(0xF5F1E4))
		var sail := MathX.rgb([0xE5533D, 0xF2B632, 0xF5F1E4][i % 3])
		b.tri(t * Vector3(0, 0.6, 1.1), t * Vector3(0, 5.2, -0.1), t * Vector3(0, 0.6, -1.4), sail)
		b.tri(t * Vector3(0, 0.6, -1.4), t * Vector3(0, 5.2, -0.1), t * Vector3(0, 0.6, 1.1), sail)
	_add(b, 900.0, false)


func _sea() -> void:
	var sea := MeshBuilder.new()
	var step := 150.0
	for ix in 22:
		for iz in 34:
			var x0 := -RoadData.coast - 40.0 + ix * step
			var z0 := -1400.0 + iz * step
			var near_coast := MathX.ease01(1.0 - ix / 5.0)
			var color := MathX.rgb(0x1F5F8C).lerp(MathX.rgb(0x3F93A6), near_coast).lightened(0.03 * ((ix * 7 + iz * 3) % 3))
			sea.floor_quad(Vector3(x0, -2.6, z0), Vector3(x0 + step, -2.6, z0), Vector3(x0 + step, -2.6, z0 + step),
				Vector3(x0, -2.6, z0 + step), color)
	_add(sea, 0.0, false)


func _far_mountains() -> void:
	var middle := net.origin + RoadData.extent / 2.0
	var wide := maxf(2800.0, RoadData.extent.x / 2.0 + 500.0)
	var deep := maxf(2300.0, RoadData.extent.y / 2.0 + 700.0)
	for ring in 2:
		var b := MeshBuilder.new()
		var color := MathX.rgb([0x6E93A0, 0x9DB6BF][ring])
		var last := Vector3.ZERO
		for k in 65:
			var a := TAU * k / 64.0
			var tall := 190.0 + ring * 170.0 + 95.0 * sin(k * 1.7 + ring) + 60.0 * sin(k * 3.1)
			var p := Vector3(middle.x + cos(a) * (wide + ring * 700.0), maxf(40.0, tall), middle.y + sin(a) * (deep + ring * 700.0))
			if RoadData.coast > -INF:
				p.y = lerpf(-30.0, p.y, MathX.ease01((1250.0 - p.x) / 1100.0))
			if k > 0 and (RoadData.coast == -INF or maxf(p.x, last.x) < 1300.0):     # The west is open sea.
				b.quad(Vector3(last.x, -40, last.z), Vector3(p.x, -40, p.z), p, last, color)
				b.quad(last, p, Vector3(p.x, -40, p.z), Vector3(last.x, -40, last.z), color)
			last = p
		var node := _add(b, 0.0, false)
		var flat := StandardMaterial3D.new()
		flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flat.vertex_color_use_as_albedo = true
		flat.vertex_color_is_srgb = true
		node.material_override = flat
		node.add_to_group("far")


# --- Roads ------------------------------------------------------------------------------------------

func _road_piece(r: RoadSegment, start: int) -> void:
	var asphalt := [MathX.rgb(0x4A4D50), MathX.rgb(0x505356)]
	var earth := [MathX.rgb(0xA67C52), MathX.rgb(0x9B734A)]
	var rut := MathX.rgb(0x8A6540)
	var gravel := MathX.rgb(0x9B8560)
	var verge := MathX.rgb(0x7C9B48)
	var pavement := MathX.rgb(0xB5B1A4)
	var tiles := [MathX.rgb(0xC6BAA0), MathX.rgb(0xBEB197)]
	var cobbles := COBBLES.map(MathX.rgb)
	var yellow := MathX.rgb(0xF2B60D)
	var white := MathX.rgb(0xE9E6DA)
	var steel := MathX.rgb(0xC9CDD0)
	var b := MeshBuilder.new()
	for k in range(start, mini(r.count, start + ROAD_PIECE)):
		var s := k * r.step
		if net.in_tunnel(r.offset + k) and net.in_tunnel(r.offset + k + 1):
			continue
		var inner := minf(s, r.length - s - r.step)
		var w := r.half_width
		if r.town:
			for lane in 4:
				_strip(b, r, k, w * (lane * 0.5 - 1.0), w * (lane * 0.5 - 0.5), 0.0, 0.0, cobbles[(k * 5 + lane * 2) % 7 % 3])
		else:
			_strip(b, r, k, -w, w, 0.0, 0.0, (earth if r.dirt else asphalt)[(k >> 2) & 1])
		if r.dirt:
			for lane: float in [-1.35, 1.35]:
				_strip(b, r, k, lane - 0.42, lane + 0.42, 0.02, 0.02, rut)
		for side: int in [-1, 1]:
			var mid := net.at(r.index, s, side * (w + 4.0))
			var yard := net.pad_at(mid.x, mid.z)
			if net.on_bridge(r.offset + k):
				_side(b, r, k, side, w, w + 1.5, 0.0, 0.0, pavement)
			elif r.town and yard == null:
				if inner > 11.0:
					_side(b, r, k, side, w, w + Towns.FRONT + 0.1, 0.13, 0.13, tiles[k & 1])
					_side(b, r, k, side, w - 0.02, w, 0.0, 0.13, white)
				_side(b, r, k, side, w + Towns.FRONT, w + 7.0, 0.1, -0.7, verge)
			else:
				_side(b, r, k, side, w, w + 1.7, -0.02, -0.05, asphalt[0] if yard else gravel)
				if yard == null:
					_side(b, r, k, side, w + 1.7, w + 7.0, -0.05, -0.75, verge)
			if not r.dirt and not r.town and inner > 13.0:
				_side(b, r, k, side, w - 0.42, w - 0.27, 0.035, 0.035, white)
			if net.has_rail(r.offset + k, side) and net.has_rail(r.offset + k + 1, side) and not net.enclosed(r.offset + k):
				_rail(b, r, k, side, w + 1.75, steel)
		if r.town and inner > 13.0:
			_strip(b, r, k, -0.16, 0.16, 0.02, 0.02, tiles[k & 1])
		elif not r.dirt and inner > 13.0:
			if absf(net.curvatures[r.offset + k]) > 0.012:
				_strip(b, r, k, -0.22, -0.1, 0.035, 0.035, yellow)
				_strip(b, r, k, 0.1, 0.22, 0.035, 0.035, yellow)
			elif k % 5 < 2:
				_strip(b, r, k, -0.08, 0.08, 0.035, 0.035, yellow)
	_add(b, ROAD_SIGHT, false)


## Point `d` metres to the side of sample k and `up` metres above it.
func _edge(r: RoadSegment, k: int, d: float, up: float) -> Vector3:
	var i := r.offset + k
	return Vector3(net.xs[i] - cos(net.headings[i]) * d, net.ys[i] + up, net.zs[i] + sin(net.headings[i]) * d)


func _strip(b: MeshBuilder, r: RoadSegment, k: int, d0: float, d1: float, y0: float, y1: float, color: Color) -> void:
	var i := r.offset + k
	var p := Vector3(net.xs[i], net.ys[i], net.zs[i])
	var q := Vector3(net.xs[i + 1], net.ys[i + 1], net.zs[i + 1])
	var p_out := Vector3(-cos(net.headings[i]), 0.0, sin(net.headings[i]))
	var q_out := Vector3(-cos(net.headings[i + 1]), 0.0, sin(net.headings[i + 1]))
	var up0 := Vector3(0.0, y0, 0.0)
	var up1 := Vector3(0.0, y1, 0.0)
	b.floor_quad(p + p_out * d0 + up0, p + p_out * d1 + up1, q + q_out * d1 + up1, q + q_out * d0 + up0, color)


func _side(b: MeshBuilder, r: RoadSegment, k: int, side: int, d0: float, d1: float, y0: float, y1: float, color: Color) -> void:
	_strip(b, r, k, d0 * side, d1 * side, y0, y1, color)


func _rail(b: MeshBuilder, r: RoadSegment, k: int, side: int, d: float, color: Color) -> void:
	var a := _edge(r, k, d * side, 0.45)
	var c := _edge(r, k + 1, d * side, 0.45)
	var up := Vector3(0, 0.34, 0)
	b.quad(a, a + up, c + up, c, color)
	b.quad(c, c + up, a + up, a, color)
	if k % 2 == 0:
		b.box(Transform3D(Basis(), a), Vector3(0, -0.1, 0), Vector3(0.12, 1.0, 0.12), color.darkened(0.35))


func _junctions() -> void:
	var b := MeshBuilder.new()
	for key: String in net.junctions:
		var j: Dictionary = net.junctions[key]
		var urban: bool = j.out.any(func(e: int) -> bool: return net.roads[e].town)
		var floor_color := MathX.rgb(COBBLES[0] if urban else 0x4D5053)
		var c := Vector3(j.x, j.y + 0.012, j.z)
		for i in 20:
			var a := TAU * i / 20.0
			var e := TAU * (i + 1) / 20.0
			var p := c + Vector3(cos(a), 0, sin(a)) * 8.2
			var q := c + Vector3(cos(e), 0, sin(e)) * 8.2
			b.floor_quad(c, p, q, c, floor_color)
	_add(b, 900.0, false)


## Iron pony truss: tall sides, open top, so the camera always sees the truck.
func _bridges() -> void:
	var iron := MathX.rgb(0xE2A72E)
	var rust := MathX.rgb(0xB9802A)
	var stone := MathX.rgb(0xA9A493)
	for r in net.roads:
		if r.bridge.x < 0.0:
			continue
		var b := MeshBuilder.new()
		var bays := roundi((r.bridge.y - r.bridge.x) / 8.0)
		var bay := (r.bridge.y - r.bridge.x) / bays
		for i in bays:
			var s := r.bridge.x + i * bay
			var p := net.at(r.index, s)
			var q := net.at(r.index, s + bay)
			var t := frame(p.x, p.y, p.z, atan2(q.x - p.x, q.z - p.z))
			var length := Vector2(q.x - p.x, q.z - p.z).length()
			b.box(t, Vector3(0, -0.55, length / 2.0), Vector3(r.half_width * 2.0 + 3.6, 1.0, length), stone.darkened(0.25))
			for side: float in [-1.0, 1.0]:
				var x := side * (r.half_width + 1.95)
				# The truss arches: it is taller in the middle of every span of six bays.
				var h0 := 1.6 + 2.6 * sin(PI * (i % 6) / 6.0)
				var h1 := 1.6 + 2.6 * sin(PI * (i % 6 + 1) / 6.0)
				b.box(t, Vector3(x, h0 / 2.0, 0), Vector3(0.24, h0, 0.24), iron)
				b.box(t, Vector3(x, 0.75, length / 2.0), Vector3(0.12, 0.16, length), rust)
				_beam(b, t, Vector3(x, h0, 0), Vector3(x, h1, length), 0.28, iron)
				if h0 < h1:
					_beam(b, t, Vector3(x, 0.1, 0), Vector3(x, h1, length), 0.16, rust)
				else:
					_beam(b, t, Vector3(x, h0, 0), Vector3(x, 0.1, length), 0.16, rust)
			if i % 6 == 0:
				b.box(t, Vector3(0, -5.0, 0), Vector3(r.half_width * 2.0 + 1.6, 9.0, 1.8), stone, Vector2(1.0, 0.7))
		_add(b, 900.0)


## Lit from the inside: its colours do not change with the sun. Outside, a wall of concrete holds the mountain.
func _tunnels() -> void:
	var tiles := MathX.rgb(0xD8D2BE)
	var concrete := MathX.rgb(0x77736A)
	var asphalt := MathX.rgb(0x5A5C60)
	var lamp := MathX.rgb(0xFFF0C8)
	for r in net.roads:
		if r.tunnel.x < 0.0:
			continue
		var b := MeshBuilder.new()
		var w := r.half_width + 1.6
		var shape: Array[Vector2] = [Vector2(-w, -0.1), Vector2(-w, 1.3), Vector2(-w, 4.4), Vector2(-w * 0.72, 7.0), Vector2(-w * 0.3, 8.2),
			Vector2(w * 0.3, 8.2), Vector2(w * 0.72, 7.0), Vector2(w, 4.4), Vector2(w, 1.3), Vector2(w, -0.1)]
		var first := ceili(r.tunnel.x / r.step)
		var last := floori(r.tunnel.y / r.step)
		for k in range(first, last):
			var glow := 0.62 + 0.38 * absf(cos(PI * k / 6.0))     # Brighter under each lamp, every 15 m.
			for i in shape.size() - 1:
				var p := shape[i]
				var q := shape[i + 1]
				var color := (MathX.rgb(0xD9A520) if p.y + q.y < 1.5 else tiles) if p.x == q.x else concrete
				b.quad(_edge(r, k, p.x, p.y), _edge(r, k, q.x, q.y), _edge(r, k + 1, q.x, q.y), _edge(r, k + 1, p.x, p.y), color * glow)
			_strip(b, r, k, -w, w, 0.0, 0.0, asphalt * glow)
			for side: float in [-1.0, 1.0]:
				_strip(b, r, k, side * r.half_width - 0.1, side * r.half_width + 0.1, 0.035, 0.035, Color.WHITE * glow)
				_strip(b, r, k, side * 0.17 - 0.06, side * 0.17 + 0.06, 0.035, 0.035, MathX.rgb(0xF2B60D) * glow)
				if k % 6 < 2:
					_strip(b, r, k, side * w * 0.62 - 0.3, side * w * 0.62 + 0.3, 7.2, 7.2, lamp)
		var node := _add(b, 1000.0, false)
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.disable_fog = true
		node.material_override = paint
		_tunnel_mouth(r, first, 1.0, shape)
		_tunnel_mouth(r, last, -1.0, shape)


## `inward` is 1 when the tunnel continues along the road from sample k, -1 when it comes from there.
func _tunnel_mouth(r: RoadSegment, k: int, inward: float, shape: Array[Vector2]) -> void:
	var b := MeshBuilder.new()
	var i := r.offset + k
	var stone := MathX.rgb(0xB9B3A2)
	var heading := net.headings[i] + (PI if inward > 0.0 else 0.0)     # +z looks out of the mountain.
	var t := frame(net.xs[i], net.ys[i], net.zs[i], heading)
	var w := shape[-1].x
	for side: float in [-1.0, 1.0]:
		b.box(t, Vector3(side * (w + 6.0), 5.5, -0.8), Vector3(12.0, 15.0, 1.6), stone)
		b.box(t, Vector3(side * (w + 0.9), 5.0, 0.3), Vector3(1.8, 14.0, 1.0), stone.darkened(0.18))
		for j in range(2, 4):     # What is left between the arch and the wall.
			var p := Vector3(-side * shape[j].x, shape[j].y, 0.0)
			var q := Vector3(-side * shape[j + 1].x, shape[j + 1].y, 0.0)
			var corner := Vector3(side * w, 8.3, 0.0)
			b.tri(t * corner, t * p, t * q, stone.darkened(0.1))
			b.tri(t * corner, t * q, t * p, stone.darkened(0.1))
		obstacles.add_box((t * Vector3(side * (w + 6.0), 0, -0.8)).x, (t * Vector3(side * (w + 6.0), 0, -0.8)).z, heading, 5.9, 0.8)
	b.box(t, Vector3(0, 10.6, -0.8), Vector3(w * 2.0, 4.8, 1.6), stone)
	b.box(t, Vector3(0, 13.2, -0.6), Vector3(w * 2.0 + 25.0, 0.7, 2.4), stone.darkened(0.3))
	# The first cells of the mountain are open: this slope closes them.
	var reach := w + 13.0
	var slope: Array[Vector3] = [t * Vector3(-reach, 12.6, -0.4), t * Vector3(reach, 12.6, -0.4), t * Vector3(reach, 23.0, -21.0), t * Vector3(-reach, 23.0, -21.0)]
	b.quad(slope[0], slope[1], slope[2], slope[3], MathX.rgb(0x8C7A48))
	b.quad(slope[3], slope[2], slope[1], slope[0], MathX.rgb(0x8C7A48))
	b.box(t, Vector3(0, -1.35, 5.0), Vector3(w * 2.0 + 22.0, 1.6, 12.0), MathX.rgb(0x9B8560))
	_add(b, 1000.0)
	_sign(r.title, t * Vector3(0, 10.7, 0.12), heading, MathX.rgb(0x0E6B3C), 1.1)


func _beam(b: MeshBuilder, t: Transform3D, from: Vector3, to: Vector3, thick: float, color: Color) -> void:
	var mid := (from + to) / 2.0
	var tilt := Transform3D(Basis(Vector3.RIGHT, -atan2(to.y - from.y, to.z - from.z)), mid)
	b.box(t * tilt, Vector3.ZERO, Vector3(thick, thick, from.distance_to(to)), color)


## White water down the bank with the highest wall above the road to the lake.
func _waterfall() -> void:
	var best := 0.0
	var at_i := -1
	var at_side := 1
	for r in net.roads:
		if r.title != "La Niebla":
			continue
		for k in range(60, r.count - 60, 3):
			for side: int in [-1, 1]:
				var p := net.at(r.index, k * r.step, side * 44.0)
				net.near(p.x, p.z, _hit)
				var rise := terrain.height(p.x, p.z) - net.ys[r.offset + k]
				if (_hit.edge < 0 or _hit.dist > 38.0) and rise > best:
					best = rise
					at_i = r.offset + k
					at_side = side
	if at_i < 0:
		return
	var b := MeshBuilder.new()
	var foam := [MathX.rgb(0xF2F8F8), MathX.rgb(0xCFE6EC), MathX.rgb(0xDDF0F2)]
	var h := net.headings[at_i]
	var out := Vector2(-cos(h), sin(h)) * at_side
	var along := Vector2(sin(h), cos(h))
	var first := net.roads[net.owners[at_i]].half_width + 6.0
	for step in 17:
		for lane in 3:
			var corners: Array[Vector3] = []
			for c: Vector2 in [Vector2(step, lane), Vector2(step + 1, lane), Vector2(step + 1, lane + 1), Vector2(step, lane + 1)]:
				var d := first + c.x * 2.4
				var wide := (c.y - 1.5) * (2.1 - c.x * 0.05)
				var g := Vector2(net.xs[at_i], net.zs[at_i]) + out * d + along * wide
				corners.append(Vector3(g.x, terrain.ground(g.x, g.y, _hit) + 0.35, g.y))
			b.floor_quad(corners[0], corners[1], corners[2], corners[3], foam[(step + lane) % 3])
	_add(b, 500.0, false)


## Container stacks, two cranes and a ship: what you see when you reach the coast.
func _harbour() -> void:
	var b := MeshBuilder.new()
	var p3: Dictionary = net.junctions["P3"]
	var quay_x := -RoadData.coast - 12.0
	var concrete := MathX.rgb(0xB5B1A4)
	b.box(frame(quay_x + 6.0, 0, p3.z, 0), Vector3(0, -2.4, 0), Vector3(26, 7.0, 250), concrete)
	for i in 26:
		var row := i % 13
		var col := i / 13
		var z: float = p3.z - 108.0 + row * 17.0
		if absf(z - p3.z) < 16.0:
			continue
		for level in 1 + _rng.randi() % 3:
			var paint := MathX.rgb(CONTAINERS[_rng.randi() % CONTAINERS.size()])
			_container(b, frame(quay_x - 1.0 + col * 5.5, 1.1 + level * 2.6, z, 0), 12.0, paint)
	for z: float in [-52.0, 48.0]:
		_crane(b, frame(quay_x + 13.0, 1.1, p3.z + z, PI / 2.0))
	var ship := frame(quay_x + 46.0, -2.6, p3.z - 6.0, 0)
	b.box(ship, Vector3(0, 3.0, 0), Vector3(19, 9.0, 128), MathX.rgb(0x7A2A20), Vector2(1.0, 1.04))
	b.box(ship, Vector3(0, 7.8, 0), Vector3(19.4, 0.7, 133), MathX.rgb(0xE8E4D8))
	b.box(ship, Vector3(0, 14.5, -52), Vector3(16, 13.0, 11), MathX.rgb(0xF5F1E4))
	b.box(ship, Vector3(0, 19.4, -46.4), Vector3(14, 1.6, 0.4), MathX.rgb(0x16242C))
	b.box(ship, Vector3(0, 23.5, -54), Vector3(4, 6.0, 4), MathX.rgb(0xE09F1E))
	for i in 7:
		for j in 3:
			for level in 1 + (i * 5 + j * 3) % 3:
				var paint := MathX.rgb(CONTAINERS[(i * 3 + j + level) % CONTAINERS.size()])
				_container(b, ship * frame(-5.6 + j * 5.6, 8.2 + level * 2.6, -34.0 + i * 13.2, 0), 12.0, paint)
	_add(b, 1300.0)
	obstacles.add_box(quay_x + 5.0, p3.z - 66.0, 0, 9.0, 50.0)
	obstacles.add_box(quay_x + 5.0, p3.z + 66.0, 0, 9.0, 50.0)


static func _container(b: MeshBuilder, t: Transform3D, length: float, paint: Color) -> void:
	b.box(t, Vector3(0, 1.28, 0), Vector3(2.44, 2.5, length), paint)
	for i in int(length / 1.5):
		for side: float in [-1.0, 1.0]:
			b.box(t, Vector3(side * 1.23, 1.28, -length / 2.0 + 0.9 + i * 1.5), Vector3(0.06, 2.1, 0.5), paint.darkened(0.16))


func _crane(b: MeshBuilder, t: Transform3D) -> void:
	var blue := MathX.rgb(0x2A62A8)
	var white := MathX.rgb(0xF5F1E4)
	for x: float in [-7.0, 7.0]:
		for z: float in [-7.0, 7.0]:
			b.box(t, Vector3(x, 14.0, z), Vector3(1.1, 28.0, 1.1), blue)
		b.box(t, Vector3(x, 12.0, 0), Vector3(0.8, 1.0, 14.0), blue)
	b.box(t, Vector3(0, 28.0, 8.0), Vector3(3.0, 2.0, 62.0), white)
	b.box(t, Vector3(0, 35.0, -2.0), Vector3(1.0, 13.0, 1.0), blue)
	_beam(b, t, Vector3(0, 41.0, -2.0), Vector3(0, 29.0, 36.0), 0.4, blue)
	_beam(b, t, Vector3(0, 41.0, -2.0), Vector3(0, 29.0, -21.0), 0.4, blue)
	b.box(t, Vector3(0, 25.6, 20.0), Vector3(2.6, 2.4, 3.0), MathX.rgb(0xE09F1E))


# --- Yards ------------------------------------------------------------------------------------------

func _yard(s: Site) -> void:
	var b := MeshBuilder.new()
	var t := frame(s.road_x, s.y, s.road_z, s.inward)
	var near_edge := net.roads[s.edge].half_width + 0.6
	var far_edge := RoadData.LANE_HALF_WIDTH + 2.0 + RoadData.PAD_DEPTH
	var slabs := [MathX.rgb(0x6F706C), MathX.rgb(0x777873)]
	var cols := 8
	var rows := 8
	for i in cols:
		for j in rows:
			var x0 := lerpf(-RoadData.PAD_WIDTH / 2, RoadData.PAD_WIDTH / 2, float(i) / cols)
			var x1 := lerpf(-RoadData.PAD_WIDTH / 2, RoadData.PAD_WIDTH / 2, float(i + 1) / cols)
			var z0 := lerpf(near_edge, far_edge, float(j) / rows)
			var z1 := lerpf(near_edge, far_edge, float(j + 1) / rows)
			var corners: Array[Vector3] = []
			for p: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]:
				var g := t * Vector3(p.x, 0, p.y)
				g.y = terrain.ground(g.x, g.z, _hit) + 0.02
				corners.append(g)
			b.floor_quad(corners[0], corners[1], corners[2], corners[3], slabs[(i + j) & 1])
	var paint := MathX.rgb(0xF2B60D)
	match s.kind:
		"depot": _depot(b, t, s, paint)
		"fuel": _fuel_station(b, t, s)
		"shop": _workshop(b, t, s)
		"gate": _toll_gate(b, t, s)
	_add(b, 700.0)


func _wall_box(b: MeshBuilder, t: Transform3D, heading: float, center: Vector3, size: Vector3, color: Color) -> void:
	b.box(t, center, size, color)
	var p := t * center
	obstacles.add_box(p.x, p.z, heading, size.x / 2.0, size.z / 2.0)
	plots.take(p.x, p.z, maxf(size.x, size.z) / 2.0)


func _depot(b: MeshBuilder, t: Transform3D, s: Site, paint: Color) -> void:
	var front := s.dock
	_wall_box(b, t, s.inward, Vector3(0, 3.2, front + 5.0), Vector3(34, 6.4, 10), MathX.rgb(0xE6D6B0))
	b.box(t, Vector3(0, 6.7, front + 5.0), Vector3(35, 0.7, 11), s.color)
	for door: float in [-10.0, 0.0, 10.0]:
		b.box(t, Vector3(door, 2.5, front - 0.02), Vector3(4.2, 3.6, 0.12), MathX.rgb(0x7E8485))
		b.box(t, Vector3(door, 0.55, front - 0.15), Vector3(4.6, 0.9, 0.3), MathX.rgb(0x2A2D2F))
	# Painted bay in front of the middle door: that is where the bonus is.
	for side: float in [-2.2, 2.2]:
		b.box(t, Vector3(side, 0.03, front - 9.0), Vector3(0.16, 0.03, 17.0), paint)
	b.box(t, Vector3(0, 0.03, front - 17.5), Vector3(4.56, 0.03, 0.16), paint)
	_sign(s.title, t * Vector3(0, 5.4, front - 0.12), s.inward + PI, s.color)


func _fuel_station(b: MeshBuilder, t: Transform3D, s: Site) -> void:
	var c := s.dock
	b.box(t, Vector3(0, 5.4, c - 8.0), Vector3(20, 0.8, 9), s.color)
	b.box(t, Vector3(0, 4.95, c - 8.0), Vector3(19.4, 0.2, 8.4), MathX.rgb(0xF5F1E4))
	for x: float in [-7.5, 7.5]:
		_wall_box(b, t, s.inward, Vector3(x, 2.5, c - 8.0), Vector3(0.5, 5.0, 0.5), MathX.rgb(0xF5F1E4))
		_wall_box(b, t, s.inward, Vector3(x * 0.55, 0.9, c - 8.0), Vector3(1.0, 1.8, 0.7), MathX.rgb(0xF2B60D))
	_wall_box(b, t, s.inward, Vector3(0, 1.8, c + 2.6), Vector3(14, 3.6, 5), MathX.rgb(0xF3EEDD))
	b.box(t, Vector3(0, 3.8, c + 2.6), Vector3(15, 0.5, 6), s.color)
	_sign(s.title, t * Vector3(0, 5.4, c - 12.56), s.inward + PI, s.color)


func _workshop(b: MeshBuilder, t: Transform3D, s: Site) -> void:
	var c := s.dock
	_wall_box(b, t, s.inward, Vector3(0, 2.8, c + 5.0), Vector3(26, 5.6, 10), MathX.rgb(0xD9D4C4))
	b.box(t, Vector3(0, 5.9, c + 5.0), Vector3(27, 0.7, 11), s.color)
	for x: float in [-7.5, 7.5]:
		b.box(t, Vector3(x, 2.2, c - 0.02), Vector3(6.5, 4.2, 0.12), MathX.rgb(0x2E3436))
	for i in 5:
		var tyre := t * Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), Vector3(12.0, 0.2 + i * 0.32, c - 1.4))
		b.wheel(tyre, 0.55, 0.3, MathX.rgb(0x22262A), MathX.rgb(0x4A4F54))
	_sign(s.title, t * Vector3(0, 4.95, c - 0.12), s.inward + PI, s.color)


## Toll booths of the way out to another region, painted with the colour of its difficulty.
func _toll_gate(b: MeshBuilder, t: Transform3D, s: Site) -> void:
	var c := s.dock + 6.0
	var level: int = RoadData.REGIONS[s.leads_to].LEVEL
	b.box(t, Vector3(0, 6.2, c - 4.0), Vector3(36, 1.0, 9), s.color)
	b.box(t, Vector3(0, 5.6, c - 4.0), Vector3(35.4, 0.25, 8.4), MathX.rgb(0xF5F1E4))
	for x: float in [-13.5, -4.5, 4.5, 13.5]:
		_wall_box(b, t, s.inward, Vector3(x, 1.5, c - 4.0), Vector3(1.8, 3.0, 4.0), MathX.rgb(0xF5F1E4))
		b.box(t, Vector3(x, 2.0, c - 6.02), Vector3(1.3, 1.0, 0.1), MathX.rgb(0x16242C))
		b.box(t, Vector3(x, 4.3, c - 4.0), Vector3(0.4, 2.6, 0.4), MathX.rgb(0x8D9497))
	for x: float in [-9.0, 0.0, 9.0]:
		for i in 6:     # Striped barrier.
			b.box(t, Vector3(x - 3.0 + i * 1.2, 1.1, c - 5.6), Vector3(1.2, 0.2, 0.12), MathX.rgb(0xD8341A if i % 2 else 0xF5F1E4))
	_wall_box(b, t, s.inward, Vector3(0, 0.9, c + 1.2), Vector3(26, 1.8, 0.8), MathX.rgb(0xB9B3A2))
	_sign(s.title, t * Vector3(0, 6.2, c - 8.56), s.inward + PI, s.color)
	_sign(tr("region_" + s.leads_to), t * Vector3(0, 8.0, c - 8.4), s.inward + PI, LEVEL_COLORS[level - 1], 1.1)


func _sign(text: String, at_point: Vector3, heading: float, color: Color, size := 1.0) -> void:
	var board := MeshInstance3D.new()
	var quad_mesh := QuadMesh.new()
	quad_mesh.size = Vector2(text.length() * 0.62 + 1.2, 1.5) * size
	board.mesh = quad_mesh
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 1.0
	board.material_override = paint
	board.visibility_range_end = 380.0
	board.transform = frame(at_point.x, at_point.y, at_point.z, heading)
	add_child(board)
	var label := Label3D.new()
	label.text = text
	label.font = UiKit.font(700)
	label.font_size = 96
	label.pixel_size = 0.0105 * size
	label.outline_size = 0
	label.double_sided = false
	label.modulate = Color.WHITE if color.get_luminance() < 0.45 else MathX.rgb(0x1B2427)
	label.position.z = 0.03
	label.visibility_range_end = 380.0
	board.add_child(label)


# --- Signs and traffic lights -----------------------------------------------------------------------

func _road_signs() -> void:
	var b := MeshBuilder.new()
	for r in net.roads:
		if r.title == "":
			continue
		for from_start: bool in [true, false]:
			var s := 40.0 if from_start else r.length - 40.0
			var p := net.at(r.index, s, (r.half_width + 2.6) * (1.0 if from_start else -1.0))
			var heading := p.heading + (PI if from_start else 0.0)
			var t := frame(p.x, p.y, p.z, heading)
			b.box(t, Vector3(0, 1.4, -0.1), Vector3(0.16, 3.4, 0.16), MathX.rgb(0x8D9497))
			var steep := r.max_grade > 0.05
			var text := "%s  %d %%" % [r.title, roundi(r.max_grade * 100.0)] if steep else r.title
			_sign(text, t * Vector3(0, 3.4, 0.05), heading, MathX.rgb(0xF2B60D if steep else 0x0E6B3C), 0.75)
			obstacles.add_circle(p.x, p.z, 0.15)
	_add(b, 400.0)


func _traffic_lights() -> void:
	if not net.junctions.has("T0"):
		return
	var j: Dictionary = net.junctions["T0"]
	var b := MeshBuilder.new()
	for e: int in j.out:
		var r := net.roads[e]
		var forward := r.a == "T0"
		var p := net.at(e, 12.5 if forward else r.length - 12.5, (-1.0 if forward else 1.0) * (r.half_width + 1.0))
		var heading := p.heading + (0.0 if forward else PI)
		var t := frame(p.x, p.y, p.z, heading)
		b.box(t, Vector3(0, 2.4, 0), Vector3(0.18, 4.8, 0.18), MathX.rgb(0x3A4145))
		b.box(t, Vector3(0, 4.3, 0), Vector3(0.6, 1.7, 0.4), MathX.rgb(0x1B2022))
		for lamp in 3:
			var head := MeshInstance3D.new()
			var disc := SphereMesh.new()
			disc.radius = 0.2
			disc.height = 0.4
			disc.radial_segments = 10
			disc.rings = 5
			head.mesh = disc
			var glow := StandardMaterial3D.new()
			glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			head.material_override = glow
			head.position = t * Vector3(0, 4.82 - lamp * 0.52, 0.2)
			head.visibility_range_end = 300.0
			head.set_meta("lamp", lamp)
			head.set_meta("axis", 0 if e < 2 else 1)
			add_child(head)
			_signal_heads.append(head)
		obstacles.add_circle(p.x, p.z, 0.2)
	_add(b, 400.0)


## `axis` has right of way; phase 2 = green, 1 = amber, 0 = everyone waits.
func show_signals(axis: int, phase: int) -> void:
	for head in _signal_heads:
		var lit := 0
		if head.get_meta("axis") == axis:
			lit = [0, 1, 2][phase]
		var on: bool = head.get_meta("lamp") == lit
		var color := MathX.rgb([0xFF3B2E, 0xFFC02E, 0x3DE06A][head.get_meta("lamp")])
		(head.material_override as StandardMaterial3D).albedo_color = color if on else color.darkened(0.8)


# --- Vegetation -------------------------------------------------------------------------------------

func _trees() -> void:
	var kinds: Array[ArrayMesh] = [_saman(), bush_tree(), palm(), _yarumo(), _fern(), _mangrove()]
	var spots: Array = [{}, {}, {}, {}, {}, {}]
	for i in range(0, net.xs.size(), 3):
		var r := net.roads[net.owners[i]]
		for side: int in [-1, 1]:
			var place := region(net.xs[i], net.ys[i])
			if net.enclosed(i) or _rng.randf() > (0.16 if r.town else (0.95 if place == "mist" else 0.42)):
				continue
			var d := side * (r.half_width + (12.0 if r.town else 4.6) + pow(_rng.randf(), 1.6) * 70.0)
			var x := net.xs[i] - cos(net.headings[i]) * d
			var z := net.zs[i] + sin(net.headings[i]) * d
			net.near(x, z, _hit)
			if (_hit.edge >= 0 and _hit.dist < _hit.half_width + 4.2) or net.pad_at(x, z, 4.0) or not plots.is_free(x, z, 3.0):
				continue
			var y := terrain.height(x, z)
			if y < -1.0:
				continue
			var pick := _rng.randf()
			var kind := 1
			if place == "mist":
				kind = 3 if pick < 0.3 else (4 if pick < 0.72 else 1)
			elif place == "coast":
				kind = 5 if pick < 0.35 and absf(d) > 16.0 else (2 if pick < 0.85 else 4)
			elif y < 25.0:
				kind = 0 if pick < 0.35 else (2 if pick > 0.86 else 1)
			var size := _rng.randf_range(0.75, 1.35)
			var t := frame(x, y - 0.2, z, _rng.randf() * TAU)
			_bucket(spots[kind], x, z).append(Transform3D(t.basis.scaled(Vector3.ONE * size), t.origin))
			if _hit.dist < 16.0:
				obstacles.add_circle(x, z, 0.35 * size)
	for k in kinds.size():
		_scatter(kinds[k], spots[k], 620.0, true)


func _crops_piece(r: RoadSegment, start: int) -> void:
	if r.town:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(r.index, start))     # Every piece grows the same whenever it is built.
	var spots := {}
	for i in range(r.offset + start, r.offset + mini(r.count + 1, start + ROAD_PIECE)):
		var place := region(net.xs[i], net.ys[i])
		if place == "coast" or net.enclosed(i):
			continue
		var crop: String = CROPS.get(place, "")
		var out := Vector2(-cos(net.headings[i]), sin(net.headings[i]))
		for side: int in [-1, 1]:
			var plot := absi(floori(net.xs[i] / 130.0) * 5 + floori(net.zs[i] / 130.0) * 3 + side) % 4
			if plot == 0:
				continue
			for row in 5:
				var d := side * (r.half_width + 9.0 + row * 2.7 + rng.randf() * 0.8)
				var x := net.xs[i] + out.x * d
				var z := net.zs[i] + out.y * d
				var y := terrain.height(x, z)
				if y < -0.5 or ((y >= 30.0 or place != "valley") and (i + row) % 2 == 0):
					continue
				if terrain.clearance(x, z) < RoadData.LANE_HALF_WIDTH + 7.0 or net.pad_at(x, z, 3.0) or not plots.is_free(x, z, 2.0):
					continue
				var kind := crop if crop else ("cane" if y < 30.0 else "coffee")
				if (kind == "heliconia" and row > 2) or (kind == "pineapple" and Terrain.lake_ratio(x, z) <= 1.1):
					continue
				var t := frame(x, y, z, net.headings[i])
				if kind != "vine":
					t = frame(x, y - 0.1, z, rng.randf() * TAU).scaled_local(Vector3(1.0, rng.randf_range(0.8, 1.2), 1.0))
				if kind == "pineapple":
					t = t.scaled_local(Vector3.ONE * 0.7)
				spots.get_or_add(kind, []).append(t)
	for kind: String in spots:
		if not _plants.has(kind):
			_plants[kind] = call("_" + kind)
		plant(_plants[kind], spots[kind], 220.0 if kind in ["pineapple", "heliconia"] else CROP_SIGHT, false)


func _bucket(spots: Dictionary, x: float, z: float) -> Array:
	return spots.get_or_add(Vector2i(floori(x / 160.0), floori(z / 160.0)), [])


func _scatter(mesh: ArrayMesh, spots: Dictionary, distance: float, shadows: bool) -> void:
	for cell: Vector2i in spots:
		plant(mesh, spots[cell], distance, shadows)


## Many copies of the same plant, drawn in one go.
func plant(mesh: ArrayMesh, list: Array, distance: float, shadows: bool) -> void:
	var mid: Vector3 = list[list.size() / 2].origin
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		var t: Transform3D = list[i]
		t.origin -= mid
		mm.set_instance_transform(i, t)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _solid
	node.position = mid
	node.visibility_range_end = distance
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Samán: the wide umbrella tree of the Cauca valley.
func _saman() -> ArrayMesh:
	var b := MeshBuilder.new()
	var t := Transform3D()
	b.prism(t, Vector3.ZERO, 3.6, 0.45, 0.3, 5, MathX.rgb(0x6B4F37))
	b.prism(t, Vector3(0, 3.2, 0), 1.5, 2.0, 5.2, 8, MathX.rgb(0x3F7A3A))
	b.prism(t, Vector3(0, 4.7, 0), 1.5, 5.2, 2.6, 8, MathX.rgb(0x5B9A45))
	return b.mesh()


func bush_tree() -> ArrayMesh:
	var b := MeshBuilder.new()
	var t := Transform3D()
	b.prism(t, Vector3.ZERO, 2.2, 0.24, 0.18, 5, MathX.rgb(0x6B4F37))
	b.prism(t, Vector3(0, 1.8, 0), 1.3, 1.0, 1.9, 6, MathX.rgb(0x35703A))
	b.prism(t, Vector3(0, 3.1, 0), 1.9, 1.9, 0.6, 6, MathX.rgb(0x4B8A3A))
	return b.mesh()


func palm() -> ArrayMesh:
	var b := MeshBuilder.new()
	b.prism(Transform3D(), Vector3.ZERO, 8.0, 0.24, 0.15, 5, MathX.rgb(0x9A8767))
	for i in 7:
		var turn := Transform3D(Basis(Vector3.UP, TAU * i / 7.0), Vector3(0, 8.0, 0))
		var root := turn * Vector3.ZERO
		var mid_l := turn * Vector3(-0.35, 0.5, 1.4)
		var mid_r := turn * Vector3(0.35, 0.5, 1.4)
		var end := turn * Vector3(0, -0.9, 3.0)
		var green := MathX.rgb(0x4C8F3F)
		b.quad(root, mid_l, end, mid_r, green)
		b.quad(mid_r, end, mid_l, root, green.darkened(0.2))
	return b.mesh()


## Yarumo: thin white trunk and silver leaves that shine in the mist.
func _yarumo() -> ArrayMesh:
	var b := MeshBuilder.new()
	b.prism(Transform3D(), Vector3.ZERO, 7.4, 0.22, 0.14, 5, MathX.rgb(0xC9CBBE))
	for i in 9:
		var level := i / 3
		var turn := Transform3D(Basis(Vector3.UP, TAU * i / 3.0 + level * 0.7), Vector3(0, 5.4 + level * 1.0, 0))
		var silver := MathX.rgb([0xDCE6DA, 0xBFD2BE, 0xEDF2E8][i % 3])
		var tip := turn * Vector3(0, 0.5, 2.7 - level * 0.4)
		var left := turn * Vector3(-0.95, 0.75, 1.3)
		var right := turn * Vector3(0.95, 0.75, 1.3)
		var root := turn * Vector3.ZERO
		b.quad(root, left, tip, right, silver)
		b.quad(right, tip, left, root, MathX.rgb(0x5E9A5E))
	return b.mesh()


func _fern() -> ArrayMesh:
	var b := MeshBuilder.new()
	b.prism(Transform3D(), Vector3.ZERO, 3.0, 0.2, 0.16, 5, MathX.rgb(0x4B3A2A))
	for i in 8:
		var turn := Transform3D(Basis(Vector3.UP, TAU * i / 8.0), Vector3(0, 3.0, 0))
		var green := MathX.rgb([0x2F8A4A, 0x46A058][i % 2])
		var root := turn * Vector3.ZERO
		var left := turn * Vector3(-0.42, 0.55, 1.1)
		var right := turn * Vector3(0.42, 0.55, 1.1)
		var end := turn * Vector3(0, -0.35, 2.4)
		b.quad(root, left, end, right, green)
		b.quad(right, end, left, root, green.darkened(0.2))
	return b.mesh()


func _mangrove() -> ArrayMesh:
	var b := MeshBuilder.new()
	for i in 5:
		var a := TAU * i / 5.0
		_beam(b, Transform3D(Basis(Vector3.UP, a), Vector3.ZERO), Vector3(0, 1.9, 0), Vector3(0, -0.4, 1.5), 0.16, MathX.rgb(0x6B4B38))
	b.prism(Transform3D(), Vector3(0, 1.7, 0), 1.4, 0.24, 0.2, 5, MathX.rgb(0x6B4B38))
	b.prism(Transform3D(), Vector3(0, 2.7, 0), 1.2, 1.3, 2.4, 7, MathX.rgb(0x2B6E45))
	b.prism(Transform3D(), Vector3(0, 3.9, 0), 1.3, 2.4, 0.9, 7, MathX.rgb(0x3F8A50))
	return b.mesh()


## One post of a trellis with its bunches: rows of them make the vineyard.
func _vine() -> ArrayMesh:
	var b := MeshBuilder.new()
	var t := Transform3D()
	for z: float in [-1.2, 1.2]:
		b.box(t, Vector3(0, 0.9, z), Vector3(0.1, 1.8, 0.1), MathX.rgb(0x7A5C3E))
	b.box(t, Vector3(0, 1.75, 0), Vector3(1.5, 0.34, 3.4), MathX.rgb(0x5E9A3E), Vector2(0.8, 0.94))
	for i in 4:
		b.prism(t, Vector3(0.4 if i % 2 else -0.4, 1.12, -1.2 + i * 0.8), 0.46, 0.05, 0.2, 5, MathX.rgb(0x5B2A6E))
	return b.mesh()


func _pineapple() -> ArrayMesh:
	var b := MeshBuilder.new()
	for i in 6:
		var turn := Transform3D(Basis(Vector3.UP, TAU * i / 6.0), Vector3.ZERO)
		var green := MathX.rgb([0x6FA88A, 0x5B9678][i % 2])
		b.tri(turn * Vector3(-0.13, 0, 0.1), turn * Vector3(0, 0.75, 0.85), turn * Vector3(0.13, 0, 0.1), green)
		b.tri(turn * Vector3(0.13, 0, 0.1), turn * Vector3(0, 0.75, 0.85), turn * Vector3(-0.13, 0, 0.1), green.darkened(0.15))
	b.prism(Transform3D(), Vector3(0, 0.35, 0), 0.5, 0.2, 0.17, 6, MathX.rgb(0xD9962E))
	b.prism(Transform3D(), Vector3(0, 0.85, 0), 0.35, 0.12, 0.02, 5, MathX.rgb(0x4F8A5A))
	return b.mesh()


func _heliconia() -> ArrayMesh:
	var b := MeshBuilder.new()
	for i in 5:
		var turn := Transform3D(Basis(Vector3.UP, TAU * i / 5.0 + 0.3), Vector3.ZERO)
		var green := MathX.rgb([0x3E9A4C, 0x2F8245][i % 2])
		b.quad(turn * Vector3(0, 0, 0.1), turn * Vector3(-0.32, 1.2, 0.5), turn * Vector3(0, 2.1, 1.0), turn * Vector3(0.32, 1.2, 0.5), green)
		b.quad(turn * Vector3(0.32, 1.2, 0.5), turn * Vector3(0, 2.1, 1.0), turn * Vector3(-0.32, 1.2, 0.5), turn * Vector3(0, 0, 0.1), green.darkened(0.15))
	for i in 3:
		b.box(Transform3D(Basis(Vector3.UP, i * 2.1), Vector3.ZERO), Vector3(0.18, 1.15 + i * 0.22, 0), Vector3(0.42, 0.14, 0.12), MathX.rgb([0xE5392E, 0xF2B632, 0xE5533D][i]))
	return b.mesh()


func _cane() -> ArrayMesh:
	var b := MeshBuilder.new()
	for i in 6:
		var a := TAU * i / 6.0
		var foot := Vector3(cos(a), 0, sin(a)) * 0.45
		var lean := Vector3(cos(a + 0.7), 0, sin(a + 0.7)) * 0.7
		var side := Vector3(-sin(a), 0, cos(a)) * 0.28
		var tip := foot + lean + Vector3(0, 2.7 + 0.5 * (i % 3), 0)
		var green := MathX.rgb([0x8FA83C, 0x7B9A38, 0xA3B24A][i % 3])
		b.tri(foot - side, tip, foot + side, green)
		b.tri(foot + side, tip, foot - side, green.darkened(0.12))
	return b.mesh()


func _coffee() -> ArrayMesh:
	var b := MeshBuilder.new()
	b.prism(Transform3D(), Vector3.ZERO, 0.8, 0.5, 0.95, 6, MathX.rgb(0x1F5B2E))
	b.prism(Transform3D(), Vector3(0, 0.8, 0), 0.8, 0.95, 0.35, 6, MathX.rgb(0x2B7038))
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		b.box(Transform3D(), Vector3(cos(a) * 0.86, 0.9, sin(a) * 0.86), Vector3.ONE * 0.16, MathX.rgb(0xC8322B))
	return b.mesh()
