class_name Towns
extends Node3D
## Builds the towns: a square with its church in each one, streets of colonial houses and farms in the countryside.
##
## Planning (who goes where, and what a truck can hit) is always done at once. The meshes of the towns too far to be
## seen wait for World.finish(), so the game starts sooner.

const FRONT := 3.4            ## Metres from the road to the front walls: that is the pavement.
const BLOCK := 62.0           ## Length of street that shares the same meshes.
const FARM_BLOCK := 260.0
const SIGHT := 560.0          ## Buildings are not drawn further than this...
const DETAIL_SIGHT := 135.0   ## ...nor balusters, flowers and people further than this.
const SHOPS := ["Panadería La Espiga", "Tienda Doña Rosa", "Café El Recreo", "Droguería San José", "Billares El Triunfo",
	"Asadero El Fogón", "Ferretería El Tornillo", "Miscelánea Lucy", "Peluquería Don Pacho", "Heladería La Fuente",
	"Sastrería Moderna", "Zapatería El Paso", "Papelería El Lápiz", "Granero La Cosecha", "Talabartería El Arriero"]
const INNS := ["Hotel La Posada", "Hotel El Viajero", "Hospedaje Las Brisas", "Restaurante La Fonda", "Hotel Central"]
const WARM := Color(1.0, 0.8, 0.46)

var net: RoadNetwork
var terrain: Terrain
var obstacles: ObstacleGrid
var plots: Plots

var _world: World
var _eye: Vector2
var _solid: Material
var _windows := StandardMaterial3D.new()
var _pools := StandardMaterial3D.new()
var _pool_nodes: Array[MeshInstance3D] = []
var _night := -1.0
var _hit := RoadHit.new()
var _rng := RandomNumberGenerator.new()
var _shops := 0
var _inns := 0


func setup(world: World, solid: Material, eye: Vector2) -> void:
	_world = world
	_eye = eye
	net = world.net
	terrain = world.terrain
	obstacles = world.obstacles
	plots = world.plots
	_solid = solid
	_rng.seed = 1810
	_windows.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_windows.vertex_color_use_as_albedo = true
	_pools.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pools.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pools.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_pools.vertex_color_use_as_albedo = true
	_pools.disable_fog = true
	show_night(0.0)


## What there is to build, in small steps. Squares go first: houses take the ground that is left.
func steps() -> Array[Callable]:
	var out: Array[Callable] = []
	for data in RoadData.squares:
		out.append(_square.bind(data))
	for r in net.roads:
		if r.town:
			out.append(_street.bind(r))
	out.append(_farms)
	return out


## Lit windows and street lamps. 0 is day and 1 is night.
func show_night(night: float) -> void:
	if is_equal_approx(night, _night):
		return
	_night = night
	_windows.albedo_color = TownKit.GLASS.lerp(WARM, night)
	_pools.albedo_color = Color(1.0, 1.0, 1.0, night * 0.55)
	for node in _pool_nodes:
		node.visible = night > 0.02


## Builds now what can be seen from the first picture, and leaves the rest for later.
func _when_seen(center: Vector2, reach: float, build: Callable) -> void:
	if _eye.distance_to(center) < SIGHT + reach:
		build.call()
	else:
		_world.later(build)


func _add(piece: TownKit.Piece) -> void:
	_mesh(piece.base, SIGHT, _solid, true)
	_mesh(piece.detail, DETAIL_SIGHT, _solid, false)
	_mesh(piece.glow, SIGHT, _windows, false)
	var pools := _mesh(piece.pools, 260.0, _pools, false)
	if pools:
		pools.visible = _night > 0.02
		_pool_nodes.append(pools)


func _mesh(b: MeshBuilder, distance: float, material: Material, shadows: bool) -> MeshInstance3D:
	if b.is_empty():
		return null
	var node := MeshInstance3D.new()
	node.mesh = b.mesh()
	node.material_override = material
	node.visibility_range_end = distance
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


# --- Streets ----------------------------------------------------------------------------------------

func _street(r: RoadSegment) -> void:
	var lots: Array[Dictionary] = []
	var port := r.a == "P1"
	for side: int in [-1, 1]:
		var s := 15.0
		var palette := -1
		var first := lots.size()
		while s < r.length - 15.0:
			var kind := TownKit.House.FLATS if r.city and _rng.randf() < 0.5 else _pick_house()
			var width: float = TownKit.STILT_WIDTH if port else TownKit.WIDTH[kind]
			var middle := s + width / 2.0
			var center := net.at(r.index, middle, side * (r.half_width + FRONT + TownKit.DEPTH / 2.0))
			net.near(center.x, center.z, _hit)
			if middle + width / 2.0 > r.length - 13.0 or _hit.dist < r.half_width + TownKit.DEPTH / 2.0 + 1.5 \
					or net.pad_at(center.x, center.z, 9.0) or not plots.is_free(center.x, center.z, width / 2.0 - 1.0):
				s += 3.0
				continue
			var colors := TownKit.PORT_WALLS.size() if port else TownKit.PALETTES.size()
			palette = (palette + 1 + _rng.randi() % (colors - 1)) % colors     # Never the same as next door.
			var front := net.at(r.index, middle, side * (r.half_width + FRONT))
			lots.append({"at": World.frame(front.x, front.y, front.z, front.heading + side * PI / 2.0), "s": middle, "kind": kind,
				"palette": palette, "name": "" if port else _shop_name(kind), "center": center, "width": width})
			s += width
			if port:
				s += _rng.randf_range(0.8, 2.5)
			elif _rng.randf() < 0.14:
				s += _rng.randf_range(3.0, 6.0)
		for lot in lots.slice(first):
			var c: RoadPose = lot.center
			obstacles.add_box(c.x, c.z, c.heading, TownKit.DEPTH / 2.0, lot.width / 2.0)
			plots.take(c.x, c.z, maxf(TownKit.DEPTH, lot.width) / 2.0)
	# A lamp every 36 m, first on one side and then on the other.
	var lamps: Array[Dictionary] = []
	for i in int((r.length - 39.0) / 18.0) + 1:
		var p := net.at(r.index, 21.0 + i * 18.0, (1 - i % 2 * 2) * (r.half_width + 0.75))
		if net.pad_at(p.x, p.z, 1.0) == null:
			lamps.append({"at": World.frame(p.x, p.y + 0.1, p.z, p.heading), "s": 21.0 + i * 18.0})
			obstacles.add_circle(p.x, p.z, 0.15)
	var mid := net.at(r.index, r.length / 2.0)
	_when_seen(Vector2(mid.x, mid.z), r.length / 2.0, _raise_street.bind(r, lots, lamps, port))


func _raise_street(r: RoadSegment, lots: Array[Dictionary], lamps: Array[Dictionary], port: bool) -> void:
	var blocks: Array[TownKit.Piece] = []
	for _i in ceili(r.length / BLOCK):
		blocks.append(TownKit.Piece.new())
	for lot in lots:
		var block := blocks[int(lot.s / BLOCK)]
		if port:
			block.stamp(TownKit.stilt_house(lot.palette), lot.at)
		else:
			_house(block, lot.kind, lot.palette, lot.at, lot.name)
	for lamp in lamps:
		blocks[int(lamp.s / BLOCK)].stamp(TownKit.lamp(), lamp.at)
	for block in blocks:
		_add(block)


func _pick_house() -> TownKit.House:
	var f := _rng.randf()
	if f < 0.2:
		return TownKit.House.SMALL
	if f < 0.38:
		return TownKit.House.WIDE
	if f < 0.48:
		return TownKit.House.PORCH
	if f < 0.74:
		return TownKit.House.BALCONY
	return TownKit.House.SHOP if f < 0.88 else TownKit.House.INN


func _house(piece: TownKit.Piece, kind: TownKit.House, palette: int, t: Transform3D, title := "") -> void:
	piece.stamp(TownKit.house(kind, palette), t)
	_foundation(piece, t, TownKit.WIDTH[kind], TownKit.DEPTH)
	_board(title, kind, palette, t)


## Stone wall below a house whose back hangs over a slope.
func _foundation(piece: TownKit.Piece, t: Transform3D, w: float, d: float) -> void:
	var low := t.origin.y
	for x: float in [-w / 2.0, w / 2.0]:
		var back := t * Vector3(x, 0, -d)
		low = minf(low, terrain.height(back.x, back.z))
	var drop := t.origin.y - low
	if drop > 0.7:
		piece.base.box(t, Vector3(0, -drop / 2.0 - 0.8, -d / 2.0), Vector3(w - 0.1, drop + 0.6, d - 0.1), MathX.rgb(0xA89C82))


func _shop_name(kind: TownKit.House) -> String:
	if kind == TownKit.House.INN:
		_inns += 1
		return INNS[_inns % INNS.size()]
	if kind == TownKit.House.SHOP:
		_shops += 1
		return SHOPS[_shops % SHOPS.size()]
	return ""


## Name of a shop, painted on the board above its door.
func _board(title: String, kind: TownKit.House, palette: int, t: Transform3D) -> void:
	if title == "":
		return
	var label := Label3D.new()
	label.text = title
	label.font = UiKit.font(700)
	label.font_size = 64
	label.pixel_size = minf(0.0066, 6.9 / (title.length() * 33.0))
	label.outline_size = 0
	label.double_sided = false
	label.modulate = Color.WHITE if MathX.rgb(TownKit.PALETTES[palette][1]).get_luminance() < 0.5 else MathX.rgb(0x1B2427)
	label.transform = t.translated_local(Vector3(0, TownKit.SIGN_Y[kind], 0.16))
	label.visibility_range_end = 95.0
	add_child(label)


# --- Squares ----------------------------------------------------------------------------------------

func _square(data: Dictionary) -> void:
	var r := net.roads[data.e]
	var p := net.at(r.index, data.at, data.s * (r.half_width + FRONT))
	var t := World.frame(p.x, p.y, p.z, p.heading + data.s * PI / 2.0)
	var houses: Array = data.get("houses", [])
	var full := Vector2(data.w + (TownKit.DEPTH * 2.0 if houses else 0.0), data.d + data.get("church", 0.0))
	var middle := t * Vector3(0, 0, -full.y / 2.0)
	obstacles.add_box(middle.x, middle.z, p.heading + data.s * PI / 2.0, full.x / 2.0, full.y / 2.0)
	for i in ceili(full.x / 8.0):
		for j in ceili(full.y / 8.0):
			var spot := t * Vector3(-full.x / 2.0 + 4.0 + i * 8.0, 0, -4.0 - j * 8.0)
			plots.take(spot.x, spot.z, 5.0)
	var names := []
	for _row in 2:
		names.append(houses.map(_shop_name))
	_when_seen(Vector2(middle.x, middle.z), 60.0, _raise_square.bind(data, t, full, names))


func _raise_square(data: Dictionary, t: Transform3D, full: Vector2, names: Array) -> void:
	var w: float = data.w
	var d: float = data.d
	var houses: Array = data.get("houses", [])
	var piece := TownKit.paving(full.x, full.y, data.get("deep", 1.6))
	if data.has("church"):
		piece.stamp(TownKit.church(data.towers, data.trim, data.dome, data.church), World.frame(0, 0.1, -d, 0))
	for row in 2:
		var side := -1.0 if row == 0 else 1.0
		var z := -0.2
		for i in houses.size():
			var k := i if row == 0 else houses.size() - 1 - i
			var kind: TownKit.House = houses[k]
			var palette := (i * 3 + (4 if row == 0 else 1)) % TownKit.PALETTES.size()
			var width: float = TownKit.WIDTH[kind]
			var spot := World.frame(side * w / 2.0, 0.1, z - width / 2.0, -side * PI / 2.0)
			piece.stamp(TownKit.house(kind, palette), spot)
			_board(names[row][k], kind, palette, t * spot)
			if i == 0:
				piece.stamp(TownKit.side_windows(palette), World.frame(side * (w + TownKit.DEPTH) / 2.0, 0.1, z, 0))
			z -= width
	_garden(piece, data, t)
	_add(_moved(piece, t))


func _moved(piece: TownKit.Piece, t: Transform3D) -> TownKit.Piece:
	var out := TownKit.Piece.new()
	out.stamp(piece, t)
	return out


## Everything that stands on the paving, in the coordinates of the square: the street is at z = 0.
func _garden(piece: TownKit.Piece, data: Dictionary, t: Transform3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = data.e
	var w: float = data.w
	var d: float = data.d
	var ground := 0.12
	var heart := -d * 0.5
	match data.mark:
		"fountain": piece.stamp(TownKit.fountain(), World.frame(0, 0, heart, 0))
		"bandstand": piece.stamp(TownKit.bandstand(), World.frame(0, 0, heart, 0))
		"cat": piece.stamp(TownKit.cat(), World.frame(0, 0, heart, 0))
		"statue": piece.stamp(TownKit.statue(), World.frame(0, 0, heart, 0))
		"lighthouse": piece.stamp(TownKit.lighthouse(), World.frame(0, 0, -d + 6.0, 0))
	var trees: Array[Transform3D] = []
	if d > 18.0:
		for x: float in [-0.31, 0.31]:
			for z: float in [-0.24, -0.76]:
				var bed := World.frame(x * w, ground, z * d, 0)
				piece.stamp(TownKit.garden(w * 0.22, d * 0.24, rng), bed)
				var size := rng.randf_range(0.8, 1.05)
				trees.append(t * World.frame(x * w, ground, z * d, rng.randf() * TAU).scaled_local(Vector3.ONE * size))
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			var turn := atan2(-sin(a), -cos(a))
			var bench := World.frame(sin(a) * 5.4, ground, heart + cos(a) * 5.4, turn)
			piece.stamp(TownKit.bench(), bench)
			if rng.randf() < 0.5:
				TownKit.person(piece.detail, bench * Transform3D(Basis(), Vector3(rng.randf_range(-0.6, 0.6), 0, 0)), rng, true)
		TownKit.bunting(piece, Vector3(-w / 2.0, 5.6, -d * 0.2), Vector3(w / 2.0, 5.6, -d * 0.2))
		TownKit.bunting(piece, Vector3(-w / 2.0, 5.6, -d * 0.8), Vector3(w / 2.0, 5.6, -d * 0.8))
	for x: float in [-1.0, 1.0]:
		piece.stamp(TownKit.lamp(), World.frame(x * 3.6, ground, -1.6, 0))
		piece.stamp(TownKit.lamp(), World.frame(x * 3.6, ground, -d + 1.8, 0))
		piece.stamp(TownKit.stand(rng), World.frame(x * w * 0.3, ground, -2.2, 0))
	for i in int(w / 2.4):
		var x := -w / 2.0 + 1.2 + i * 2.4
		piece.base.prism(Transform3D(), Vector3(x, 0.1, -0.35), 0.75, 0.17, 0.12, 6, MathX.rgb(0xF7F1E0))
	for _i in int(w * d / 75.0):
		var x := rng.randf_range(-0.44, 0.44) * w
		var z := -rng.randf_range(0.08, 0.95) * d
		if absf(x) > w * 0.19 and absf(x) < w * 0.43 and absf(z / d + 0.5) > 0.12:
			x = rng.randf_range(-0.16, 0.16) * w
		if Vector2(x, z - heart).length() < 4.2:
			continue
		var turn := rng.randf() * TAU
		TownKit.person(piece.detail, World.frame(x, ground, z, turn), rng)
		if rng.randf() < 0.5:
			TownKit.person(piece.detail, World.frame(x + sin(turn) * 0.95, ground, z + cos(turn) * 0.95, turn + PI), rng)
	if trees:
		_world.plant_trees("palm" if data.get("palms", false) else "mango", trees, SIGHT)


# --- Farms ------------------------------------------------------------------------------------------

func _farms() -> void:
	var blocks := {}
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
		if _hit.dist < 19.0 or y < -0.6 or absf(y - net.ys[k]) > 5.0 or net.pad_at(x, z, 14.0) or not plots.is_free(x, z, 8.0):
			continue
		var kind := TownKit.House.PORCH if _rng.randf() < 0.6 else TownKit.House.WIDE
		var heading := net.headings[k] + side * PI / 2.0
		blocks.get_or_add(Vector2i(floori(x / FARM_BLOCK), floori(z / FARM_BLOCK)), []).append({"kind": kind,
			"palette": _rng.randi() % TownKit.PALETTES.size(),
			"at": World.frame(x, y + 0.35, z, heading).translated_local(Vector3(0, 0, TownKit.DEPTH / 2.0))})
		obstacles.add_box(x, z, heading, TownKit.WIDTH[kind] / 2.0, TownKit.DEPTH / 2.0)
		plots.take(x, z, TownKit.WIDTH[kind] / 2.0)
	for key: Vector2i in blocks:
		_when_seen((Vector2(key) + Vector2(0.5, 0.5)) * FARM_BLOCK, FARM_BLOCK, _raise_farms.bind(blocks[key]))


func _raise_farms(farms: Array) -> void:
	var piece := TownKit.Piece.new()
	for farm: Dictionary in farms:
		_house(piece, farm.kind, farm.palette, farm.at)
	_add(piece)
