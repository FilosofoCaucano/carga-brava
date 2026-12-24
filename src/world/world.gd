class_name World
extends Node3D
## Builds everything you can see and hit from the road network and the terrain.
## Work is split in small steps so the loading bar moves, even on the web where there are no threads.

signal progress(ratio: float)

const TERRAIN_BLOCK := 30          ## Cells per terrain chunk (240 m).
const VIEW_LIMIT := 420.0          ## Terrain further than this from any road is not built.

const GRASS_VALLEY := [0x9AB652, 0x86A747, 0xB3BA58, 0x749942, 0xA7A24F]
const GRASS_HILL := [0x5F9A3C, 0x4B8A3A, 0x6FA646, 0x3F7A3A, 0x86AD4C]
const HOUSE_WALLS := [0xF3EEDD, 0xF6E3B4, 0xDCE9E6, 0xF2D3C2, 0xE8E4F0]
const HOUSE_TRIM := [0x1E7A46, 0xC97B12, 0x2A62A8, 0x7A3FA0, 0xB23A2A, 0x0F8A8A]

var net := RoadNetwork.new()
var terrain := Terrain.new(net)
var obstacles := ObstacleGrid.new()
var lamps: Array[Node3D] = []

var _rng := RandomNumberGenerator.new()
var _solid := StandardMaterial3D.new()
var _houses: Array[Vector3] = []   ## x, z, radius: keeps props from overlapping.
var _signal_heads: Array[MeshInstance3D] = []
var _hit := RoadHit.new()


func build() -> void:
	_rng.seed = 2026
	_solid.vertex_color_use_as_albedo = true
	_solid.vertex_color_is_srgb = true
	_solid.roughness = 1.0
	_solid.metallic_specular = 0.0
	terrain.load_baked()
	terrain.place_rails(_rng)
	var steps: Array[Callable] = []
	for iz in range(0, terrain.nz - 1, TERRAIN_BLOCK):
		for ix in range(0, terrain.nx - 1, TERRAIN_BLOCK):
			steps.append(_terrain_block.bind(ix, iz))
	steps.append(_river)
	for r in net.roads:
		steps.append(_road.bind(r))
	steps.append(_junctions)
	for s in net.sites:
		steps.append(_yard.bind(s))
	for r in net.roads:
		steps.append(_houses_along.bind(r))
	steps.append(_farmhouses)
	steps.append(_road_signs)
	steps.append(_traffic_lights)
	steps.append(_trees)
	steps.append(_crops)
	steps.append(_far_mountains)
	var last := Time.get_ticks_msec()
	for i in steps.size():
		steps[i].call()
		if Time.get_ticks_msec() - last > 30:
			progress.emit(float(i + 1) / steps.size())
			await get_tree().process_frame
			last = Time.get_ticks_msec()
	progress.emit(1.0)


func _add(builder: MeshBuilder, distance := 0.0, shadows := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = builder.mesh()
	node.material_override = _solid
	node.visibility_range_end = distance
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


static func frame(x: float, y: float, z: float, heading: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, heading), Vector3(x, y, z))


# --- Ground -----------------------------------------------------------------------------------------

func _terrain_block(ix0: int, iz0: int) -> void:
	var b := MeshBuilder.new()
	var t := terrain
	var soil := MathX.rgb(0xA5714A)
	var rock := MathX.rgb(0x8A7A63)
	var paramo := MathX.rgb(0x8B9A5C)
	var sand := MathX.rgb(0xB9A678)
	for iz in range(iz0, mini(iz0 + TERRAIN_BLOCK, t.nz - 1)):
		for ix in range(ix0, mini(ix0 + TERRAIN_BLOCK, t.nx - 1)):
			var i := iz * t.nx + ix
			var d := t.road_dist[i]
			if d > VIEW_LIMIT:
				continue
			var x0 := t.origin.x + ix * Terrain.CELL
			var z0 := t.origin.y + iz * Terrain.CELL
			var x1 := x0 + Terrain.CELL
			var z1 := z0 + Terrain.CELL
			var p00 := Vector3(x0, t.heights[i], z0)
			var p10 := Vector3(x1, t.heights[i + 1], z0)
			var p01 := Vector3(x0, t.heights[i + t.nx], z1)
			var p11 := Vector3(x1, t.heights[i + t.nx + 1], z1)
			var plot := absi(floori(x0 / 74.0) * 7 + floori((z0 + x0 * 0.2) / 58.0) * 13)
			for half in 2:
				var a := p00
				var c := p11
				var m := p01 if half == 0 else p10
				var y := (a.y + m.y + c.y) / 3.0
				var slope := (maxf(a.y, maxf(m.y, c.y)) - minf(a.y, minf(m.y, c.y))) / Terrain.CELL
				var palette := GRASS_HILL if _rng.randf() < MathX.ease01((y - 9.0) / 30.0) else GRASS_VALLEY
				var color := MathX.rgb(palette[(plot + (1 if _rng.randf() < 0.2 else 0)) % 5])
				if y > 200.0:
					color = color.lerp(paramo, MathX.ease01((y - 200.0) / 90.0) * 0.5)
				if slope > 0.8 and d < 32.0:
					color = color.lerp(soil, 0.72)
				elif slope > 1.05:
					color = color.lerp(rock, 0.55)
				if y < -1.2:
					color = color.lerp(sand, 0.8)
				color *= 0.8 + _rng.randf() * 0.12
				b.floor_quad_half(a, m, c, color)
	if not b.is_empty():
		_add(b, 0.0, false)


func _river() -> void:
	var b := MeshBuilder.new()
	var blue := MathX.rgb(0x6FA3B0)
	for z in range(-200, 2600, 40):
		var a := Terrain.river_x(z)
		var c := Terrain.river_x(z + 40)
		b.floor_quad(Vector3(a - 34, -2.6, z), Vector3(a + 34, -2.6, z), Vector3(c + 34, -2.6, z + 40),
			Vector3(c - 34, -2.6, z + 40), blue)
	_add(b, 0.0, false)


func _far_mountains() -> void:
	for ring in 2:
		var b := MeshBuilder.new()
		var color := MathX.rgb([0x6E93A0, 0x9DB6BF][ring])
		var radius := 2300.0 + ring * 700.0
		var last := Vector3.ZERO
		for k in 65:
			var a := TAU * k / 64.0
			var tall := 190.0 + ring * 170.0 + 95.0 * sin(k * 1.7 + ring) + 60.0 * sin(k * 3.1)
			var p := Vector3(-1400.0 + cos(a) * radius, maxf(40.0, tall), 1150.0 + sin(a) * radius)
			if k > 0:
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

func _road(r: RoadSegment) -> void:
	var asphalt := [MathX.rgb(0x4A4D50), MathX.rgb(0x505356)]
	var earth := [MathX.rgb(0xA67C52), MathX.rgb(0x9B734A)]
	var rut := MathX.rgb(0x8A6540)
	var gravel := MathX.rgb(0x9B8560)
	var verge := MathX.rgb(0x7C9B48)
	var pavement := MathX.rgb(0xB5B1A4)
	var yellow := MathX.rgb(0xF2B60D)
	var white := MathX.rgb(0xE9E6DA)
	var steel := MathX.rgb(0xC9CDD0)
	for start in range(0, r.count, 56):
		var b := MeshBuilder.new()
		for k in range(start, mini(r.count, start + 56)):
			var s := k * r.step
			var inner := minf(s, r.length - s - r.step)
			var w := r.half_width
			_strip(b, r, k, -w, w, 0.0, 0.0, (earth if r.dirt else asphalt)[(k >> 2) & 1])
			if r.dirt:
				for lane: float in [-1.35, 1.35]:
					_strip(b, r, k, lane - 0.42, lane + 0.42, 0.02, 0.02, rut)
			for side: int in [-1, 1]:
				var mid := net.at(r.index, s, side * (w + 4.0))
				var yard := net.pad_at(mid.x, mid.z)
				if r.town and yard == null:
					if inner > 11.0:
						_side(b, r, k, side, w, w + 2.3, 0.13, 0.13, pavement)
						_side(b, r, k, side, w - 0.02, w, 0.0, 0.13, white)
					_side(b, r, k, side, w + 2.3, w + 7.0, 0.1, -0.7, verge)
				else:
					_side(b, r, k, side, w, w + 1.7, -0.02, -0.05, asphalt[0] if yard else gravel)
					if yard == null:
						_side(b, r, k, side, w + 1.7, w + 7.0, -0.05, -0.75, verge)
				if not r.dirt and inner > 13.0:
					_side(b, r, k, side, w - 0.42, w - 0.27, 0.035, 0.035, white)
				if net.rails[r.offset + k] == side and net.rails[r.offset + k + 1] == side:
					_rail(b, r, k, side, w + 1.75, steel)
			if not r.dirt and inner > 13.0:
				if absf(net.curvatures[r.offset + k]) > 0.012:
					_strip(b, r, k, -0.22, -0.1, 0.035, 0.035, yellow)
					_strip(b, r, k, 0.1, 0.22, 0.035, 0.035, yellow)
				elif k % 5 < 2:
					_strip(b, r, k, -0.08, 0.08, 0.035, 0.035, yellow)
		_add(b, 900.0, false)


func _edge(r: RoadSegment, k: int, d: float, up: float) -> Vector3:
	var i := r.offset + k
	return Vector3(net.xs[i] - cos(net.headings[i]) * d, net.ys[i] + up, net.zs[i] + sin(net.headings[i]) * d)


func _strip(b: MeshBuilder, r: RoadSegment, k: int, d0: float, d1: float, y0: float, y1: float, color: Color) -> void:
	b.floor_quad(_edge(r, k, d0, y0), _edge(r, k, d1, y1), _edge(r, k + 1, d1, y1), _edge(r, k + 1, d0, y0), color)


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
	var asphalt := MathX.rgb(0x4D5053)
	for key: String in net.junctions:
		var j: Dictionary = net.junctions[key]
		var c := Vector3(j.x, j.y + 0.012, j.z)
		for i in 20:
			var a := TAU * i / 20.0
			var e := TAU * (i + 1) / 20.0
			var p := c + Vector3(cos(a), 0, sin(a)) * 8.2
			var q := c + Vector3(cos(e), 0, sin(e)) * 8.2
			b.floor_quad(c, p, q, c, asphalt)
	_add(b, 900.0, false)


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
	_add(b, 700.0)


func _wall_box(b: MeshBuilder, t: Transform3D, heading: float, center: Vector3, size: Vector3, color: Color) -> void:
	b.box(t, center, size, color)
	var p := t * center
	obstacles.add_box(p.x, p.z, heading, size.x / 2.0, size.z / 2.0)
	_houses.append(Vector3(p.x, p.z, maxf(size.x, size.z) / 2.0))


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
	label.font_size = 96
	label.pixel_size = 0.0105 * size
	label.outline_size = 0
	label.double_sided = false
	label.modulate = Color.WHITE if color.get_luminance() < 0.45 else MathX.rgb(0x1B2427)
	label.position.z = 0.03
	label.visibility_range_end = 380.0
	board.add_child(label)


# --- Towns and countryside --------------------------------------------------------------------------

func _free(x: float, z: float, radius: float) -> bool:
	for h in _houses:
		if absf(h.x - x) < h.z + radius and absf(h.y - z) < h.z + radius:
			return false
	return true


func _houses_along(r: RoadSegment) -> void:
	if not r.town:
		return
	var b := MeshBuilder.new()
	for side: int in [-1, 1]:
		var s := 24.0
		while s < r.length - 24.0:
			var width := _rng.randf_range(8.0, 12.0)
			var depth := _rng.randf_range(7.0, 9.0)
			var p := net.at(r.index, s, side * (r.half_width + 3.4 + depth / 2.0))
			net.near(p.x, p.z, _hit)
			var clear := _hit.dist > r.half_width + depth / 2.0 + 1.5
			if clear and net.pad_at(p.x, p.z, 9.0) == null and _free(p.x, p.z, width / 2.0 - 1.0):
				_house(b, p.x, p.y, p.z, p.heading, side, depth, width, 2 if _rng.randf() < 0.35 else 1)
			s += width + _rng.randf_range(0.3, 1.6)
	_add(b, 520.0)


## Bahareque house: white walls, coloured skirting, red tile roof. `side` says where the street is.
func _house(b: MeshBuilder, x: float, y: float, z: float, heading: float, side: int, depth: float, width: float, floors: int) -> void:
	var wall := MathX.rgb(HOUSE_WALLS[_rng.randi() % HOUSE_WALLS.size()])
	var trim := MathX.rgb(HOUSE_TRIM[_rng.randi() % HOUSE_TRIM.size()])
	var t := frame(x, y, z, heading)
	var h := 3.1 * floors
	b.box(t, Vector3(0, h / 2.0 - 0.6, 0), Vector3(depth, h + 1.2, width), wall)
	b.box(t, Vector3(0, 0.45, 0), Vector3(depth + 0.08, 0.9, width + 0.08), trim)
	b.box(t, Vector3(0, h + 0.75, 0), Vector3(depth + 1.4, 1.5, width + 1.0), MathX.rgb(0xB9502E), Vector2(0.08, 0.72))
	var face := (depth / 2.0 + 0.03) * side
	for level in floors:
		for k: float in [-0.3, 0.3]:
			b.box(t, Vector3(face, 1.75 + level * 3.1, width * k), Vector3(0.1, 1.2, 1.1), trim)
			b.box(t, Vector3(face * 1.004, 1.75 + level * 3.1, width * k), Vector3(0.12, 0.9, 0.8), MathX.rgb(0x3C5560))
	b.box(t, Vector3(face, 1.15, 0), Vector3(0.12, 2.2, 1.1), trim.darkened(0.15))
	obstacles.add_box(x, z, heading, depth / 2.0, width / 2.0)
	_houses.append(Vector3(x, z, maxf(depth, width) / 2.0))


func _farmhouses() -> void:
	var b := MeshBuilder.new()
	for _i in 90:
		var k := _rng.randi() % net.xs.size()
		var r := net.roads[net.owners[k]]
		if r.town or r.dirt or absf(net.grades[k]) > 0.05:
			continue
		var side := 1 if _rng.randf() < 0.5 else -1
		var d := side * _rng.randf_range(22.0, 36.0)
		var x := net.xs[k] - cos(net.headings[k]) * d
		var z := net.zs[k] + sin(net.headings[k]) * d
		var y := terrain.height(x, z)
		net.near(x, z, _hit)
		if _hit.dist < 19.0 or y < -0.6 or absf(y - net.ys[k]) > 5.0 or net.pad_at(x, z, 14.0) or not _free(x, z, 7.0):
			continue
		_house(b, x, y + 0.3, z, net.headings[k], -side, 7.0, 9.0, 1)
	_add(b, 900.0)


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
	var kinds: Array[ArrayMesh] = [_saman(), _bush_tree(), _palm()]
	var spots: Array = [{}, {}, {}]
	for i in range(0, net.xs.size(), 3):
		var r := net.roads[net.owners[i]]
		for side: int in [-1, 1]:
			if _rng.randf() > (0.16 if r.town else 0.42):
				continue
			var d := side * (r.half_width + (12.0 if r.town else 4.6) + pow(_rng.randf(), 1.6) * 70.0)
			var x := net.xs[i] - cos(net.headings[i]) * d
			var z := net.zs[i] + sin(net.headings[i]) * d
			net.near(x, z, _hit)
			if (_hit.edge >= 0 and _hit.dist < _hit.half_width + 4.2) or net.pad_at(x, z, 4.0) or not _free(x, z, 3.0):
				continue
			var y := terrain.height(x, z)
			if y < -1.0:
				continue
			var pick := _rng.randf()
			var kind := 1
			if y < 25.0:
				kind = 0 if pick < 0.35 else (2 if pick > 0.86 else 1)
			var size := _rng.randf_range(0.75, 1.35)
			var t := frame(x, y - 0.2, z, _rng.randf() * TAU)
			_bucket(spots[kind], x, z).append(Transform3D(t.basis.scaled(Vector3.ONE * size), t.origin))
			if _hit.dist < 16.0:
				obstacles.add_circle(x, z, 0.35 * size)
	for k in kinds.size():
		_scatter(kinds[k], spots[k], 620.0, true)


func _crops() -> void:
	var cane: Dictionary = {}
	var coffee: Dictionary = {}
	for i in range(0, net.xs.size(), 1):
		var r := net.roads[net.owners[i]]
		if r.town:
			continue
		for side: int in [-1, 1]:
			var plot := absi(floori(net.xs[i] / 130.0) * 5 + floori(net.zs[i] / 130.0) * 3 + side) % 4
			if plot == 0:
				continue
			for row in 5:
				var d := side * (r.half_width + 9.0 + row * 2.7 + _rng.randf() * 0.8)
				var x := net.xs[i] - cos(net.headings[i]) * d
				var z := net.zs[i] + sin(net.headings[i]) * d
				var y := terrain.height(x, z)
				if y < -0.5 or (y >= 30.0 and (i + row) % 2 == 0):
					continue
				net.near(x, z, _hit)
				if _hit.dist < _hit.half_width + 7.0 or net.pad_at(x, z, 3.0) or not _free(x, z, 2.0):
					continue
				var t := frame(x, y - 0.1, z, _rng.randf() * TAU)
				var size := _rng.randf_range(0.8, 1.2)
				var spot := Transform3D(t.basis.scaled(Vector3(1.0, size, 1.0)), t.origin)
				if y < 30.0:
					_bucket(cane, x, z).append(spot)
				else:
					_bucket(coffee, x, z).append(spot)
	_scatter(_cane(), cane, 260.0, false)
	_scatter(_coffee(), coffee, 260.0, false)


func _bucket(spots: Dictionary, x: float, z: float) -> Array:
	return spots.get_or_add(Vector2i(floori(x / 160.0), floori(z / 160.0)), [])


func _scatter(mesh: ArrayMesh, spots: Dictionary, distance: float, shadows: bool) -> void:
	for cell: Vector2i in spots:
		var list: Array = spots[cell]
		var mid := Vector3((cell.x + 0.5) * 160.0, list[0].origin.y, (cell.y + 0.5) * 160.0)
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


func _bush_tree() -> ArrayMesh:
	var b := MeshBuilder.new()
	var t := Transform3D()
	b.prism(t, Vector3.ZERO, 2.2, 0.24, 0.18, 5, MathX.rgb(0x6B4F37))
	b.prism(t, Vector3(0, 1.8, 0), 1.3, 1.0, 1.9, 6, MathX.rgb(0x35703A))
	b.prism(t, Vector3(0, 3.1, 0), 1.9, 1.9, 0.6, 6, MathX.rgb(0x4B8A3A))
	return b.mesh()


func _palm() -> ArrayMesh:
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
