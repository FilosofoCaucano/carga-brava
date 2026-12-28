class_name TownKit
extends RefCounted
## Shapes of the colonial towns: houses, churches and what goes on a square.
##
## Every shape looks at +Z from the origin, which is the middle of its front wall at street level. It is built once and
## then copied with MeshBuilder.stamp(), so a street full of houses costs less than drawing them one by one.

enum House { SMALL, WIDE, PORCH, BALCONY, SHOP, INN, FLATS }

const WIDTH := {House.SMALL: 8.4, House.WIDE: 11.2, House.PORCH: 11.0, House.BALCONY: 10.4, House.SHOP: 9.2, House.INN: 12.0, House.FLATS: 13.0}
const DEPTH := 8.0
const SIGN_Y := {House.SHOP: 3.22, House.INN: 3.42}     ## Where the name of a shop goes.

## Wall, first colour (skirting and frames) and second colour (doors and railings).
const PALETTES := [
	[0xFBF6E8, 0x2A5FA8, 0xE9AE34], [0xFBF6E8, 0x1E7A46, 0xC8452F], [0xF8EFD8, 0xB93A2B, 0x2F7F8C], [0xF9E6B4, 0x0F7F80, 0xD9692B],
	[0xFBF6E8, 0xD9772B, 0x2A5FA8], [0xE3EEF2, 0x5A4FA0, 0xE9AE34], [0xF8DFD2, 0x8E2F2A, 0x2F8A5B], [0xFBF6E8, 0x7A4A2A, 0x2F8A5B],
]
const FLATS_WALLS := [0xF1EADB, 0xBF7A55, 0xE4D3B4, 0xD9DEDC, 0xA9674A, 0xF3E3C8]     ## Plaster and bare brick.
const TILES := [0xAE4E30, 0xA0452A, 0xBA5C3C]
const RIDGE := 0xC56B4A
const WOOD := 0x6E4326
const STONE := [0xD3C8AE, 0xC4B89B]
const FLOWERS := [0xE0457B, 0xF2C14E, 0xE8663C, 0xF7F1E6, 0xA24FB5]
const GLASS := Color(0.17, 0.235, 0.27)
const HAT := 0xF2E6C4
const PORT_WALLS := [0x2FA4A8, 0xE8794A, 0xF2C14E, 0x5B8DD6, 0xE58FA6, 0x7FB86A]
const STILT_WIDTH := 9.8

static var _houses := {}


## Its meshes: what is seen from far away, what is only seen from close, and what lights up at night.
class Piece:
	var base := MeshBuilder.new()
	var detail := MeshBuilder.new()
	var glow := MeshBuilder.new()
	var pools := MeshBuilder.new()     ## Light that the lamps leave on the ground.

	func stamp(other: Piece, t: Transform3D) -> void:
		base.stamp(other.base, t)
		detail.stamp(other.detail, t)
		glow.stamp(other.glow, t)
		pools.stamp(other.pools, t)


# --- Houses -----------------------------------------------------------------------------------------

static func house(kind: House, palette: int) -> Piece:
	var key := Vector2i(kind, palette)
	if not _houses.has(key):
		_houses[key] = _house(kind, palette)
	return _houses[key]


static func _house(kind: House, palette: int) -> Piece:
	var p := Piece.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind * 100 + palette + 7
	var colors: Array = PALETTES[palette]
	var wall := MathX.rgb(colors[0])
	var first := MathX.rgb(colors[1])
	var second := MathX.rgb(colors[2])
	var w: float = WIDTH[kind]
	match kind:
		House.SMALL:
			_walls(p, w, 3.4, 0.0, wall, first)
			_roof(p.base, w, 3.4, 0.8, 0.0, wall)
			_window(p, -2.7, 0.95, 1.05, 1.6, first, second, palette % 2 == 0)     # Somebody is always at home.
			_window(p, -0.3, 0.95, 1.05, 1.6, first, second, palette % 2 == 1)
			_door(p, 2.5, 1.3, 2.4, first, second)
		House.WIDE:
			_walls(p, w, 3.5, 0.0, wall, first)
			_roof(p.base, w, 3.5, 0.8, 0.0, wall)
			for x: float in [-3.7, 3.7]:
				_window(p, x, 1.0, 1.2, 1.6, first, second, x > 0.0 or rng.randf() < 0.5)
				_flowers(p.detail, x, 0.62, 0.1, 1.5, rng)
			_door(p, 0.0, 1.5, 2.5, first, second)
		House.PORCH:
			_walls(p, w, 3.4, -1.7, wall, first)
			_roof(p.base, w, 3.4, 0.35, 0.0, wall)
			for x: float in [-3.4, 3.4]:
				_window(p, x, 0.95, 1.2, 1.6, first, second, x < 0.0 or rng.randf() < 0.5, -1.7)
			_door(p, 0.0, 1.4, 2.4, first, second, -1.7)
			_slab(p.base, 0.0, -0.6, w, 0.68, -1.7, 0.1, MathX.rgb(STONE[1]))
			for x: float in [-5.35, -1.75, 1.75, 5.35]:
				_slab(p.base, x, 0.0, 0.18, 3.3, -0.2, -0.02, second)
			for side: float in [-1.0, 1.0]:
				_railing(p, side * 3.55, 3.6, 0.1, -0.05, second)
				_pot(p.detail, side * 2.65, 2.35, -0.1, rng)
				_pot(p.detail, side * 4.45, 2.35, -0.1, rng)
		House.BALCONY:
			_walls(p, w, 6.5, 0.0, wall, first)
			_roof(p.base, w, 6.5, 1.35, 0.0, wall)
			_door(p, -3.1, 1.5, 2.5, first, second)
			_window(p, 0.0, 0.95, 1.1, 1.6, first, second, rng.randf() < 0.5)
			_door(p, 3.1, 1.5, 2.5, first, second)
			for x: float in [-3.1, 0.0, 3.1]:
				_balcony_door(p, x, 3.4, first, second, x == 0.0 or rng.randf() < 0.4)
			_balcony(p, 0.0, w - 0.3, 3.3, 1.15, second, 6.1, rng)
		House.SHOP:
			_walls(p, w, 3.9, 0.0, wall, first)
			_roof(p.base, w, 3.9, 0.7, 0.0, wall)
			for x: float in [-2.2, 2.2]:
				_counter(p, x, 3.0, 2.35, first, rng)
			_awning(p, 0.0, 8.2, 2.85, first)
			_slab(p.base, 0.0, 2.95, 7.4, 0.56, 0.0, 0.14, first)
		House.INN:
			_walls(p, w, 6.8, 0.0, wall, first)
			_roof(p.base, w, 6.8, 0.8, 0.0, wall)
			for x: float in [-3.9, 3.9]:
				_counter(p, x, 2.7, 2.4, first, rng)
			_door(p, 0.0, 1.6, 2.5, first, second)
			_awning(p, -3.9, 3.4, 2.85, second)
			_awning(p, 3.9, 3.4, 2.85, second)
			_slab(p.base, 0.0, 3.14, 7.4, 0.56, 0.0, 0.14, first)
			for x: float in [-3.9, 0.0, 3.9]:
				_balcony_door(p, x, 4.1, first, second, rng.randf() < 0.6)
				_balcony(p, x, 2.5, 4.0, 0.7, second, 0.0, rng)
		House.FLATS:
			_flats(p, w, 5 + palette * 3 % 4, MathX.rgb(FLATS_WALLS[palette % FLATS_WALLS.size()]), first, second, rng)
	return p


## Block of flats: a shop below and a row of balconies on every floor. It is cheaper to draw than a colonial house.
static func _flats(p: Piece, w: float, floors: int, wall: Color, first: Color, second: Color, rng: RandomNumberGenerator) -> void:
	var storey := 3.0
	var h := 3.8 + floors * storey
	var concrete := MathX.rgb(0xCFC9BC)
	_slab(p.base, 0.0, -1.0, w, h + 1.0, -DEPTH, 0.0, wall)
	p.base.box(Transform3D(), Vector3(0, 0.0, -DEPTH / 2.0), Vector3(w + 0.08, 1.4, DEPTH + 0.08), concrete.darkened(0.25))
	_slab(p.base, 0.0, h, w + 0.3, 0.7, -DEPTH - 0.15, 0.15, concrete)
	_slab(p.base, -w * 0.22, h + 0.7, 3.2, 2.2, -DEPTH + 1.0, -2.6, wall.darkened(0.08))     # Stairs and water tank.
	p.base.prism(Transform3D(), Vector3(w * 0.24, h + 0.7, -DEPTH * 0.6), 1.7, 1.1, 1.1, 8, MathX.rgb(0x2B6CB0))
	for x: float in [-3.9, 0.0]:
		_counter(p, x, 2.9, 2.4, first, rng)
	_door(p, 4.2, 1.7, 2.5, first, second)
	_awning(p, -1.95, 7.4, 2.95, second)
	for i in floors:
		var y := 3.8 + i * storey
		_slab(p.base, 0.0, y, w + 0.12, 0.22, -DEPTH - 0.06, 0.06, concrete)
		for x: float in [-4.6, -1.55, 1.55, 4.6]:
			_pane(p, x, y + 0.75, 1.9, 1.65, 0.04, rng.randf() < 0.45)
		for x: float in [-3.1, 3.1]:
			_slab(p.base, x, y + 0.02, 4.9, 0.16, 0.0, 0.95, concrete)
			_slab(p.base, x, y + 0.18, 4.9, 0.72, 0.85, 0.95, first if i % 2 == 0 else second)
		for side: float in [-1.0, 1.0]:
			var face := MeshBuilder.new()
			for x: float in [-2.1, 2.1]:
				_front(face, x, y + 0.8, 1.3, 1.5, w / 2.0 + 0.04, GLASS)
			p.base.stamp(face, Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3(0, 0, -DEPTH / 2.0)))


## Walls that go down into the ground, so a sloping street shows no gap, and a coloured skirting.
static func _walls(p: Piece, w: float, h: float, z: float, wall: Color, skirting: Color) -> void:
	var depth := DEPTH + z
	_slab(p.base, 0.0, -1.0, w, h + 1.0, -DEPTH, z, wall)
	p.base.box(Transform3D(), Vector3(0, 0.0, z - depth / 2.0), Vector3(w + 0.08, 1.7, depth + 0.08), skirting)


## Clay tiles on two slopes, with the ridge along the street. `out` is how far the eaves go over the street.
static func _roof(b: MeshBuilder, w: float, h: float, out: float, front: float, wall: Color) -> void:
	var middle := front - DEPTH / 2.0
	var slope := 0.42
	var top := h + DEPTH / 2.0 * slope
	var x0 := -w / 2.0 - 0.22
	var strips := roundi((w + 0.44) / 0.95)
	var step := (w + 0.44) / strips
	for i in strips:
		var tile := MathX.rgb(TILES[[0, 1, 0, 2, 1][i % 5]])
		var x1 := x0 + step
		for side: float in [1.0, -1.0]:
			var over := out if side > 0.0 else 0.5
			var z := middle + side * (DEPTH / 2.0 + over)
			var y := h - over * slope + 0.12
			b.floor_quad(Vector3(x0, y, z), Vector3(x1, y, z), Vector3(x1, top + 0.12, middle), Vector3(x0, top + 0.12, middle),
				tile if side > 0.0 else tile.darkened(0.08))
		x0 = x1
	var half := w / 2.0 + 0.22
	var eave := h - out * slope
	# What you see of the eaves from the street: their edge and the boards below.
	_slab(b, 0.0, eave - 0.06, w + 0.44, 0.18, front + out - 0.08, front + out, MathX.rgb(TILES[1]).darkened(0.12))
	b.quad(Vector3(-half, h, front), Vector3(-half, eave, front + out), Vector3(half, eave, front + out), Vector3(half, h, front),
		MathX.rgb(WOOD))
	b.box(Transform3D(), Vector3(0, top + 0.16, middle), Vector3(w + 0.5, 0.2, 0.42), MathX.rgb(RIDGE))
	for side: float in [-1.0, 1.0]:
		var x := side * w / 2.0
		var a := Vector3(x, h, front)
		var c := Vector3(x, h, front - DEPTH)
		var peak := Vector3(x, top, middle)
		if side > 0.0:
			b.tri(a, peak, c, wall)
		else:
			b.tri(c, peak, a, wall)


static func _door(p: Piece, x: float, w: float, h: float, frame: Color, leaf: Color, z := 0.0, y := 0.0) -> void:
	_slab(p.base, x, y, w + 0.4, h + 0.22, z, z + 0.1, frame)
	_front(p.base, x, y + 0.04, w, h, z + 0.12, leaf)
	_front(p.detail, x, y + 0.04, 0.06, h, z + 0.13, leaf.darkened(0.45))
	var tall := (h - 0.3) / 3.0
	for side: float in [-1.0, 1.0]:
		for row in 3:
			_front(p.detail, x + side * w / 4.0, y + 0.24 + row * tall, w / 2.0 - 0.24, tall - 0.16, z + 0.13, leaf.darkened(0.2))
	_slab(p.detail, x, y - 0.1, w + 0.6, 0.2, z, z + 0.4, MathX.rgb(STONE[1]))


static func _window(p: Piece, x: float, y: float, w: float, h: float, frame: Color, bars: Color, lit: bool, z := 0.0) -> void:
	_slab(p.base, x, y - 0.12, w + 0.3, h + 0.24, z, z + 0.1, frame)
	_pane(p, x, y, w, h, z + 0.12, lit)
	for i in 5:
		_bar(p.detail, x + (i - 2) * w / 5.0, y, h, z + 0.2, bars)
	_slab(p.detail, x, y - 0.26, w + 0.5, 0.14, z, z + 0.3, frame)
	_slab(p.detail, x, y + h + 0.1, w + 0.5, 0.12, z, z + 0.28, frame)


static func _pane(p: Piece, x: float, y: float, w: float, h: float, z: float, lit: bool) -> void:
	_front(p.glow if lit else p.base, x, y, w, h, z, Color.WHITE if lit else GLASS)


## Tall double doors that open to a balcony, with panes on top.
static func _balcony_door(p: Piece, x: float, y: float, frame: Color, leaf: Color, lit: bool) -> void:
	_slab(p.base, x, y, 1.6, 2.45, 0.0, 0.1, frame)
	_front(p.base, x, y + 0.04, 1.26, 1.1, 0.12, leaf)
	_pane(p, x, y + 1.18, 1.26, 1.08, 0.12, lit)
	_front(p.detail, x, y + 0.04, 0.09, 2.24, 0.13, frame)
	_front(p.detail, x, y + 1.7, 1.26, 0.07, 0.13, frame)


static func _railing(p: Piece, x: float, w: float, y: float, z: float, color: Color) -> void:
	_slab(p.base, x, y + 0.86, w, 0.1, z - 0.1, z, color)
	_slab(p.detail, x, y + 0.08, w, 0.07, z - 0.08, z - 0.02, color)
	var n := roundi(w / 0.32)
	for i in n:
		_bar(p.detail, x - w / 2.0 + (i + 0.5) * w / n, y + 0.1, 0.8, z - 0.02, color)


## `posts` is the height they reach to hold the roof; 0 leaves the balcony without them.
static func _balcony(p: Piece, x: float, w: float, y: float, out: float, color: Color, posts: float, rng: RandomNumberGenerator) -> void:
	_slab(p.base, x, y - 0.16, w, 0.16, 0.0, out, MathX.rgb(WOOD))
	_railing(p, x, w, y, out, color)
	for side: float in [-1.0, 1.0]:
		_slab(p.base, x + side * (w / 2.0 - 0.05), y + 0.86, 0.1, 0.1, 0.0, out, color)
		for i in 3:
			_slab(p.detail, x + side * (w / 2.0 - 0.05), y, 0.06, 0.88, out * (0.2 + i * 0.28), out * (0.2 + i * 0.28) + 0.06, color)
	if posts > 0.0:
		for i in 4:
			_slab(p.base, x - w / 2.0 + 0.08 + i * (w - 0.16) / 3.0, y, 0.14, posts - y, out - 0.15, out - 0.01, color)
	var pots := maxi(1, roundi(w / 2.4))
	for i in pots:
		_flowers(p.detail, x - w / 2.0 + (i + 0.5) * w / pots, y + 0.62, out, 1.1, rng)


static func _flowers(b: MeshBuilder, x: float, y: float, z: float, w: float, rng: RandomNumberGenerator) -> void:
	_slab(b, x, y, w, 0.2, z, z + 0.24, MathX.rgb(0xA8532F))
	var n := maxi(2, roundi(w / 0.4))
	for i in n:
		var at := Vector3(x - w / 2.0 + (i + 0.5) * w / n, y + 0.3, z + 0.13)
		b.box(Transform3D(), at, Vector3(w / n, 0.24, 0.3), MathX.rgb(0x3F8A45), Vector2(0.7, 0.7))
		b.box(Transform3D(), at + Vector3(0, 0.16, 0.04), Vector3(0.22, 0.18, 0.24), MathX.rgb(FLOWERS[rng.randi() % FLOWERS.size()]), Vector2(0.5, 0.5))


## Fern in a hanging pot.
static func _pot(b: MeshBuilder, x: float, y: float, z: float, rng: RandomNumberGenerator) -> void:
	b.box(Transform3D(), Vector3(x, y + 0.75, z), Vector3(0.03, 0.8, 0.03), MathX.rgb(0x3A3A3A))
	b.box(Transform3D(), Vector3(x, y, z), Vector3(0.24, 0.24, 0.24), MathX.rgb(0xA8532F))
	b.box(Transform3D(), Vector3(x, y + 0.22, z), Vector3(0.62, 0.26, 0.62), MathX.rgb(0x3F8A45), Vector2(0.5, 0.5))
	b.box(Transform3D(), Vector3(x, y + 0.36, z), Vector3(0.24, 0.14, 0.24), MathX.rgb(FLOWERS[rng.randi() % FLOWERS.size()]))


## Open front of a shop: shelves with things on them, lit at night.
static func _counter(p: Piece, x: float, w: float, h: float, frame: Color, rng: RandomNumberGenerator) -> void:
	_slab(p.base, x, 0.0, w + 0.3, h + 0.15, 0.0, 0.08, frame)
	_front(p.glow, x, 0.0, w, h, 0.1, Color(1.0, 0.92, 0.82))
	_slab(p.detail, x, 0.0, w - 0.3, 0.95, 0.1, 0.4, MathX.rgb(WOOD))
	for row in 2:
		_front(p.detail, x, 1.3 + row * 0.5, w - 0.4, 0.05, 0.12, MathX.rgb(WOOD))
		for i in 7:
			if rng.randf() < 0.8:
				_front(p.detail, x + (i - 3) * (w - 0.7) / 7.0, 1.35 + row * 0.5, 0.24, rng.randf_range(0.18, 0.36), 0.13,
					MathX.rgb([0xE9AE34, 0xC8452F, 0x2F8A5B, 0xF4EEDC, 0x2A5FA8, 0xD9692B][rng.randi() % 6]))
	# A crate of fruit on the pavement.
	var side := x + (w / 2.0 - 0.45) * (1.0 if rng.randf() < 0.5 else -1.0)
	_slab(p.detail, side, 0.0, 0.8, 0.5, 0.5, 1.0, MathX.rgb(0x9A6A3A))
	_slab(p.detail, side, 0.5, 0.68, 0.1, 0.56, 0.94, MathX.rgb([0xE8862E, 0xF2C14E, 0x6FA646, 0xC8452F][rng.randi() % 4]))


## Striped cloth over the pavement.
static func _awning(p: Piece, x: float, w: float, y: float, color: Color) -> void:
	var n := roundi(w / 0.55) | 1
	var white := MathX.rgb(0xF7F1E0)
	for i in n:
		var x0 := x - w / 2.0 + w * i / n
		var x1 := x0 + w / n
		var tint := color if i % 2 == 0 else white
		var a := Vector3(x0, y, 0.08)
		var b := Vector3(x1, y, 0.08)
		var c := Vector3(x1, y - 0.42, 1.25)
		var d := Vector3(x0, y - 0.42, 1.25)
		p.base.floor_quad(a, b, c, d, tint)
		p.base.quad(d, c, b, a, tint.darkened(0.35))
		_front(p.base, (x0 + x1) / 2.0, y - 0.62, w / n, 0.2, 1.25, tint)


## Plank house on stilts with a zinc roof, like the ones on the Pacific coast.
static func stilt_house(palette: int) -> Piece:
	var key := Vector2i(-1, palette)
	if _houses.has(key):
		return _houses[key]
	var p := Piece.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = palette + 900
	var wall := MathX.rgb(PORT_WALLS[palette])
	var trim := MathX.rgb(0xF7F1E0)
	var wood := MathX.rgb(0x8A6540)
	var w := STILT_WIDTH
	for x: float in [-0.44, 0.0, 0.44]:
		for z: float in [-0.3, -3.8, -DEPTH + 0.3]:
			_slab(p.base, x * w, -1.4, 0.26, 2.7, z - 0.13, z + 0.13, MathX.rgb(0x6B4F37))
	_slab(p.base, 0.0, 1.2, w + 0.3, 0.2, -DEPTH, 0.0, wood)
	_slab(p.base, 0.0, 1.4, w, 2.9, -DEPTH + 0.2, -1.9, wall)
	for i in 5:
		_front(p.detail, 0.0, 1.85 + i * 0.5, w, 0.05, -1.89, wall.darkened(0.16))
	_door(p, 0.0, 1.1, 2.1, trim, wall.darkened(0.4), -1.9, 1.4)
	for x: float in [-3.0, 3.0]:
		_window(p, x, 2.3, 1.1, 1.2, trim, wall.darkened(0.3), rng.randf() < 0.7, -1.9)
		_pot(p.detail, x, 3.55, -0.2, rng)
	for side: float in [-1.0, 1.0]:
		_railing(p, side * 2.95, 3.6, 1.4, -0.05, trim)
		for x: float in [1.1, 4.7]:
			_slab(p.base, side * x, 1.4, 0.13, 2.8, -0.2, -0.07, trim)
	for i in 3:
		_slab(p.base, 0.0, 0.85 - i * 0.4, 1.6, 0.14, 0.05 + i * 0.42, 0.5 + i * 0.42, wood)
	# Sheets of zinc, some of them rusty.
	var strips := 11
	for i in strips:
		var sheet := MathX.rgb([0xA9B4B7, 0x9AA5A8, 0xA9B4B7, 0xB07A58][rng.randi() % 4])
		var x0 := -w / 2.0 - 0.35 + (w + 0.7) * i / strips
		var x1 := x0 + (w + 0.7) / strips
		for z: float in [0.45, -DEPTH - 0.4]:
			p.base.floor_quad(Vector3(x0, 4.2, z), Vector3(x1, 4.2, z), Vector3(x1, 5.7, -4.0), Vector3(x0, 5.7, -4.0), sheet)
	p.base.quad(Vector3(-w / 2.0, 4.3, -1.9), Vector3(-w / 2.0, 4.18, 0.45), Vector3(w / 2.0, 4.18, 0.45), Vector3(w / 2.0, 4.3, -1.9), wood)
	for side: float in [-1.0, 1.0]:
		var x := side * w / 2.0
		var a := Vector3(x, 4.25, -0.1)
		var c := Vector3(x, 4.25, -DEPTH + 0.2)
		var peak := Vector3(x, 5.65, -4.0)
		if side > 0.0:
			p.base.tri(a, peak, c, wall)
		else:
			p.base.tri(c, peak, a, wall)
	_houses[key] = p
	return p


## Two windows for the side wall of a corner house: `x` is that wall.
static func side_windows(palette: int) -> Piece:
	var p := Piece.new()
	var first := MathX.rgb(PALETTES[palette][1])
	var second := MathX.rgb(PALETTES[palette][2])
	for x: float in [-2.0, 2.0]:
		_window(p, x, 1.0, 1.1, 1.6, first, second, x > 0.0)
	return p


# --- Church and landmarks ---------------------------------------------------------------------------

## `towers`: 2 for a big church, 1 for a village one, 0 for a chapel with its bells on the front wall.
static func church(towers: int, trim_code: int, dome_code: int, length: float) -> Piece:
	var p := Piece.new()
	var b := p.base
	var id := Transform3D()
	var wall := MathX.rgb(0xFBF6E8)
	var trim := MathX.rgb(trim_code)
	var dome := MathX.rgb(dome_code)
	var wood := MathX.rgb(0x5E3820)
	var w := 11.0 if towers > 0 else 8.6
	var h := 8.4 if towers > 0 else 6.2
	_slab(b, 0.0, -1.0, w, h + 1.0, -length, -0.4, wall)
	_slab(b, 0.0, -1.0, w + 0.1, 2.0, -length - 0.05, -0.35, trim)
	# Nave roof: the ridge goes away from the square.
	var rise := w * 0.27
	var strips := roundi(length / 1.1)
	for i in strips:
		var z0 := -0.6 - (length + 0.2) * i / strips
		var z1 := -0.6 - (length + 0.2) * (i + 1) / strips
		var tile := MathX.rgb(TILES[[0, 1, 0, 2, 1][i % 5]])
		for side: float in [-1.0, 1.0]:
			var x := side * (w / 2.0 + 0.5)
			b.floor_quad(Vector3(x, h - 0.2, z0), Vector3(0, h + rise, z0), Vector3(0, h + rise, z1), Vector3(x, h - 0.2, z1), tile)
	b.tri(Vector3(-w / 2.0, h, -length), Vector3(w / 2.0, h, -length), Vector3(0, h + rise - 0.1, -length), wall)
	for side: float in [-1.0, 1.0]:
		for i in int(length / 4.5):
			var at := Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3(side * w / 2.0, 0, -3.2 - i * 4.3))
			var tall := MeshBuilder.new()
			_slab(tall, 0.0, 2.8, 1.3, 3.0, 0.0, 0.1, trim)
			b.stamp(tall, at)
			var pane := MeshBuilder.new()
			_front(pane, 0.0, 3.0, 0.9, 2.6, 0.12, Color(1.0, 0.86, 0.6))
			p.glow.stamp(pane, at)
	# Front wall, higher than the nave.
	var front := h + 1.6
	_slab(b, 0.0, -1.0, w + 0.6, front + 1.0, -0.8, 0.0, wall)
	_slab(b, 0.0, -1.0, w + 0.7, 2.0, -0.85, 0.05, trim)
	_slab(b, 0.0, h - 0.3, w + 0.9, 0.35, -0.9, 0.18, trim)
	var peak := front + w * 0.25
	for z: float in [0.0, -0.8]:
		var a := Vector3(-w / 2.0 - 0.3, front, z)
		var c := Vector3(w / 2.0 + 0.3, front, z)
		if z == 0.0:
			b.tri(a, Vector3(0, peak, z), c, wall)
		else:
			b.tri(c, Vector3(0, peak, z), a, wall)
	for side: float in [-1.0, 1.0]:
		var run := Vector2(w / 2.0 + 0.3, peak - front)
		var lean := Transform3D(Basis(Vector3.BACK, -side * run.angle()), Vector3(side * run.x / 2.0, (front + peak) / 2.0 + 0.1, -0.4))
		b.box(lean, Vector3.ZERO, Vector3(run.length() + 0.4, 0.3, 1.1), trim)
		_slab(b, side * w * 0.34, 0.0, 0.5, h - 0.3, 0.0, 0.16, trim)
	_arch(b, 0.0, 0.0, 2.9, 4.3, 0.12, trim)
	_arch(b, 0.0, 0.0, 2.3, 3.9, 0.16, wood)
	_front(p.detail, 0.0, 0.0, 0.08, 4.6, 0.18, wood.darkened(0.5))
	_disc(b, Vector3(0, h - 1.7, 0.1), 1.05, trim)
	_disc(p.glow, Vector3(0, h - 1.7, 0.13), 0.78, Color(1.0, 0.75, 0.5))
	for i in 3:
		_slab(b, 0.0, -0.9, 5.4 + i * 1.2, 1.35 - i * 0.16, 0.0, 0.5 + i * 0.45, MathX.rgb(STONE[i % 2]))
	if towers == 0:
		# Bell gable: three openings on top of the front wall.
		_slab(b, 0.0, front + 0.6, 3.4, 2.9, -0.8, 0.0, wall)
		_slab(b, 0.0, front + 3.5, 3.9, 0.3, -0.9, 0.1, trim)
		b.box(id, Vector3(0, front + 4.1, -0.4), Vector3(2.4, 0.9, 0.7), wall, Vector2(0.1, 1.0))
		for x: float in [-0.8, 0.8]:
			_arch(b, x, front + 1.1, 0.8, 1.2, 0.03, GLASS)
			b.prism(id, Vector3(x, front + 1.4, 0.1), 0.6, 0.3, 0.14, 6, MathX.rgb(0xD9A32E))
		_cross(b, Vector3(0, front + 4.5, -0.4))
	elif towers == 1:
		_tower(p, 0.0, -2.2, peak - 1.2, 4.4, trim, dome)
	else:
		for side: float in [-1.0, 1.0]:
			_tower(p, side * (w / 2.0 + 2.1), -2.0, front + 1.0, 4.2, trim, dome)
	return p


## Bell tower with its belfry, dome and cross. `y` is where the belfry starts.
static func _tower(p: Piece, x: float, z: float, y: float, w: float, trim: Color, dome: Color) -> void:
	var b := p.base
	var id := Transform3D()
	var wall := MathX.rgb(0xFBF6E8)
	b.box(id, Vector3(x, y / 2.0 - 0.5, z), Vector3(w, y + 1.0, w), wall)
	b.box(id, Vector3(x, 0.0, z), Vector3(w + 0.1, 2.0, w + 0.1), trim)
	b.box(id, Vector3(x, y, z), Vector3(w + 0.5, 0.35, w + 0.5), trim)
	b.box(id, Vector3(x, y + 1.9, z), Vector3(w - 0.4, 3.8, w - 0.4), wall)
	b.box(id, Vector3(x, y + 3.9, z), Vector3(w + 0.4, 0.35, w + 0.4), trim)
	for i in 4:
		var side := Transform3D(Basis(Vector3.UP, i * PI / 2.0), Vector3(x, 0, z))
		var face := MeshBuilder.new()
		_arch(face, 0.0, y + 0.7, 1.7, 1.7, w / 2.0 - 0.16, GLASS)
		face.prism(id, Vector3(0, y + 1.2, w / 2.0 - 0.1), 0.9, 0.5, 0.22, 6, MathX.rgb(0xD9A32E))
		b.stamp(face, side)
	b.prism(id, Vector3(x, y + 4.0, z), 1.3, w * 0.47, w * 0.42, 8, dome)
	b.prism(id, Vector3(x, y + 5.3, z), 1.2, w * 0.42, w * 0.2, 8, dome)
	b.prism(id, Vector3(x, y + 6.5, z), 0.9, w * 0.1, 0.05, 8, trim)
	_cross(b, Vector3(x, y + 7.2, z))


static func _cross(b: MeshBuilder, at: Vector3) -> void:
	var gold := MathX.rgb(0xD9A32E)
	b.box(Transform3D(), at + Vector3(0, 0.7, 0), Vector3(0.14, 1.5, 0.14), gold)
	b.box(Transform3D(), at + Vector3(0, 0.95, 0), Vector3(0.8, 0.14, 0.14), gold)


## Lighthouse of the sea front.
static func lighthouse() -> Piece:
	var p := Piece.new()
	var id := Transform3D()
	var white := MathX.rgb(0xFBF6E8)
	var red := MathX.rgb(0xC8452F)
	p.base.prism(id, Vector3(0, -1.0, 0), 1.8, 4.2, 4.0, 8, MathX.rgb(STONE[0]))
	for i in 6:
		p.base.prism(id, Vector3(0, 0.8 + i * 2.3, 0), 2.3, 2.5 - i * 0.16, 2.34 - i * 0.16, 8, white if i % 2 == 0 else red)
	p.base.prism(id, Vector3(0, 14.6, 0), 0.35, 2.3, 2.3, 8, MathX.rgb(0x2B3338))
	for i in 8:
		var a := TAU * i / 8.0
		p.detail.box(id, Vector3(cos(a) * 2.1, 15.4, sin(a) * 2.1), Vector3(0.08, 0.9, 0.08), white)
	p.glow.prism(id, Vector3(0, 14.95, 0), 1.7, 1.1, 1.1, 8, Color(1.0, 0.95, 0.75))
	p.base.prism(id, Vector3(0, 16.65, 0), 1.3, 1.5, 0.1, 8, red)
	var door := MeshBuilder.new()
	_arch(door, 0.0, 0.8, 1.2, 1.6, 2.4, MathX.rgb(WOOD))
	p.base.stamp(door, id)
	return p


# --- Square -----------------------------------------------------------------------------------------

## Paved ground of a square, `w` by `d` metres, going back from the street. `deep` is how far its walls go down.
static func paving(w: float, d: float, deep: float) -> Piece:
	var p := Piece.new()
	_slab(p.base, 0.0, -deep, w, deep + 0.1, -d, 0.0, MathX.rgb(0xA89C82))
	var cols := maxi(4, roundi(w / 3.4))
	var rows := maxi(3, roundi(d / 3.4))
	for i in cols:
		for j in rows:
			var x0 := -w / 2.0 + w * i / cols
			var z0 := -d * j / rows
			var x1 := x0 + w / cols
			var z1 := z0 - d / rows
			p.base.floor_quad(Vector3(x0, 0.12, z0), Vector3(x1, 0.12, z0), Vector3(x1, 0.12, z1), Vector3(x0, 0.12, z1),
				MathX.rgb(STONE[(i + j) % 2]))
	return p


static func fountain() -> Piece:
	var p := Piece.new()
	var id := Transform3D()
	var stone := MathX.rgb(0xE6DCC4)
	var water := MathX.rgb(0x4FB3C8)
	p.base.prism(id, Vector3(0, 0.1, 0), 0.25, 3.5, 3.5, 12, MathX.rgb(STONE[1]))
	p.base.prism(id, Vector3(0, 0.3, 0), 0.55, 2.9, 3.0, 12, stone)
	p.base.prism(id, Vector3(0, 0.84, 0), 0.04, 2.6, 2.6, 12, water)
	p.base.prism(id, Vector3(0, 0.8, 0), 1.3, 0.4, 0.3, 8, stone)
	p.base.prism(id, Vector3(0, 2.0, 0), 0.4, 0.5, 1.5, 10, stone)
	p.base.prism(id, Vector3(0, 2.38, 0), 0.04, 1.3, 1.3, 10, water)
	p.base.prism(id, Vector3(0, 2.3, 0), 0.9, 0.2, 0.14, 6, stone)
	p.detail.prism(id, Vector3(0, 3.2, 0), 0.6, 0.12, 0.02, 5, MathX.rgb(0xBFE6EE))
	for i in 8:
		var a := TAU * i / 8.0
		p.detail.box(Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 1.38, 1.6, sin(a) * 1.38)), Vector3.ZERO,
			Vector3(0.06, 1.5, 0.1), MathX.rgb(0xBFE6EE))
	return p


## Octagonal bandstand.
static func bandstand() -> Piece:
	var p := Piece.new()
	var id := Transform3D()
	var white := MathX.rgb(0xFBF6E8)
	var green := MathX.rgb(0x1E7A46)
	p.base.prism(id, Vector3(0, 0.1, 0), 0.8, 3.6, 3.4, 8, MathX.rgb(0xE6DCC4))
	for i in 8:
		var a := TAU * i / 8.0
		var out := Vector3(cos(a), 0, sin(a)) * 3.05
		p.base.box(id, out + Vector3(0, 2.3, 0), Vector3(0.18, 2.9, 0.18), white)
		var next := TAU * (i + 0.5) / 8.0
		if i != 1:
			p.base.box(Transform3D(Basis(Vector3.UP, -next + PI / 2.0), Vector3(cos(next), 0, sin(next)) * 2.82 + Vector3(0, 1.75, 0)),
				Vector3.ZERO, Vector3(2.3, 0.1, 0.1), green)
	p.base.prism(id, Vector3(0, 3.7, 0), 0.25, 3.7, 3.7, 8, green)
	p.base.prism(id, Vector3(0, 3.95, 0), 1.7, 3.8, 0.5, 8, MathX.rgb(TILES[0]))
	p.base.prism(id, Vector3(0, 5.65, 0), 0.7, 0.3, 0.04, 8, MathX.rgb(0xD9A32E))
	p.glow.prism(id, Vector3(0, 3.35, 0), 0.3, 0.3, 0.3, 6, Color(1.0, 0.95, 0.8))
	return p


## Statue on a pedestal: a coffee picker with his basket.
static func statue() -> Piece:
	var p := Piece.new()
	var id := Transform3D()
	var bronze := MathX.rgb(0x5E7A66)
	p.base.prism(id, Vector3(0, 0.1, 0), 0.35, 2.6, 2.6, 8, MathX.rgb(STONE[1]))
	p.base.box(id, Vector3(0, 1.3, 0), Vector3(1.7, 1.8, 1.7), MathX.rgb(0xE6DCC4), Vector2(0.85, 0.85))
	p.base.box(id, Vector3(0, 2.3, 0), Vector3(1.7, 0.22, 1.7), MathX.rgb(0xE6DCC4))
	_person(p.base, Transform3D(Basis().scaled(Vector3.ONE * 1.5), Vector3(0, 2.4, 0)), [bronze, bronze, bronze, bronze.lightened(0.1)])
	p.base.prism(Transform3D(), Vector3(0, 3.5, 0.62), 0.6, 0.38, 0.5, 8, bronze.darkened(0.15))
	return p


## The big bronze cat that sits by the river of Cali.
static func cat() -> Piece:
	var p := Piece.new()
	var id := Transform3D()
	var bronze := MathX.rgb(0x6B6455)
	p.base.prism(id, Vector3(0, 0.1, 0), 0.5, 3.0, 3.0, 10, MathX.rgb(STONE[1]))
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.95, 0.95]:
			p.base.limb(Vector3(x, 0.55, z * 1.15), Vector3(x * 0.8, 2.0, z), 0.2, 0.3, 5, bronze)
	p.base.blob(Vector3(0, 2.35, 0), Vector3(0.85, 0.8, 1.65), bronze, 1)
	p.base.blob(Vector3(0, 3.25, 1.5), Vector3(0.78, 0.7, 0.7), bronze, 2)
	for x: float in [-0.4, 0.4]:
		p.base.limb(Vector3(x, 3.7, 1.45), Vector3(x * 1.15, 4.3, 1.4), 0.24, 0.02, 4, bronze)
		p.detail.prism(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(x * 0.8, 3.4, 2.08)), Vector3.ZERO, 0.1, 0.13, 0.1, 6, MathX.rgb(0xE9C64A))
	for x: float in [-1.0, 1.0]:
		for y: float in [0.0, 0.12]:
			p.detail.limb(Vector3(x * 0.2, 3.12 + y, 2.12), Vector3(x * 0.95, 3.05 + y * 2.5, 2.3), 0.02, 0.01, 3, bronze.lightened(0.3))
	var tail := [Vector3(0, 2.6, -1.4), Vector3(0, 3.4, -2.2), Vector3(0.1, 4.4, -2.2), Vector3(0.3, 5.0, -1.7)]
	for i in 3:
		p.base.limb(tail[i], tail[i + 1], 0.2 - i * 0.03, 0.17 - i * 0.03, 5, bronze)
	return p


## Cristo Rey on its pedestal, with open arms. The map makes it bigger than the real one, so it is seen from the streets.
static func christ() -> Piece:
	var p := Piece.new()
	var id := Transform3D()
	var white := MathX.rgb(0xF3EFE4)
	var fold := white.darkened(0.1)
	p.base.prism(id, Vector3(0, -6.0, 0), 6.6, 9.0, 9.0, 12, MathX.rgb(STONE[1]))
	p.base.box(id, Vector3(0, 3.0, 0), Vector3(6.4, 5.4, 6.4), MathX.rgb(0xD8CFB8), Vector2(0.86, 0.86))
	p.base.prism(id, Vector3(0, 5.6, 0), 9.0, 2.5, 1.9, 8, white)
	p.base.prism(id, Vector3(0, 14.6, 0), 5.0, 1.95, 2.2, 8, white)
	p.base.prism(id, Vector3(0, 19.6, 0), 1.3, 2.2, 0.7, 8, white)
	p.base.blob(Vector3(0, 22.2, 0.1), Vector3(1.1, 1.45, 1.15), white, 3)
	p.base.blob(Vector3(0, 21.9, -0.35), Vector3(1.25, 1.75, 1.0), fold, 5)
	for side: float in [-1.0, 1.0]:
		p.base.limb(Vector3(side * 1.4, 19.3, 0), Vector3(side * 8.4, 18.6, 0.5), 1.05, 0.75, 6, white)
		p.base.blob(Vector3(side * 9.0, 18.6, 0.5), Vector3(0.8, 0.45, 0.6), white, 2)
		p.base.tri(Vector3(side * 1.8, 18.6, 0), Vector3(side * 8.2, 18.2, 0.5), Vector3(side * 4.6, 14.2, 0.1), fold)
		p.base.tri(Vector3(side * 8.2, 18.2, 0.5), Vector3(side * 1.8, 18.6, 0), Vector3(side * 4.6, 14.2, 0.1), fold)
	return p


static func bench() -> Piece:
	var p := Piece.new()
	var green := MathX.rgb(0x2F6B45)
	_slab(p.base, 0.0, 0.52, 2.0, 0.09, -0.25, 0.25, green)
	_slab(p.base, 0.0, 0.72, 2.0, 0.42, -0.32, -0.25, green)
	for x: float in [-0.8, 0.8]:
		_slab(p.base, x, 0.1, 0.12, 0.45, -0.25, 0.2, MathX.rgb(0x2B3338))
	return p


## Street lamp with two lanterns.
static func lamp() -> Piece:
	var p := Piece.new()
	var iron := MathX.rgb(0x2B3A34)
	var id := Transform3D()
	p.base.box(id, Vector3(0, 0.4, 0), Vector3(0.36, 0.7, 0.36), iron, Vector2(0.6, 0.6))
	p.base.box(id, Vector3(0, 2.2, 0), Vector3(0.13, 3.6, 0.13), iron)
	p.base.box(id, Vector3(0, 3.7, 0), Vector3(1.3, 0.09, 0.09), iron)
	for x: float in [-0.6, 0.6]:
		p.glow.box(id, Vector3(x, 4.05, 0), Vector3(0.3, 0.46, 0.3), Color(1.0, 0.96, 0.86), Vector2(1.25, 1.25))
		p.base.box(id, Vector3(x, 4.38, 0), Vector3(0.48, 0.2, 0.48), iron, Vector2(0.2, 0.2))
	p.pools.pool(Vector3(0, 0.17, 0), 5.5, Color(1.0, 0.74, 0.38))
	return p


## Garden bed with a hedge around, `w` by `d` metres.
static func garden(w: float, d: float, rng: RandomNumberGenerator) -> Piece:
	var p := Piece.new()
	var id := Transform3D()
	var hedge := MathX.rgb(0x3F7A3A)
	p.base.box(id, Vector3(0, 0.12, 0), Vector3(w, 0.2, d), MathX.rgb(0x7DA646))
	for side: float in [-1.0, 1.0]:
		p.base.box(id, Vector3(0, 0.36, side * d / 2.0), Vector3(w + 0.3, 0.55, 0.36), hedge)
		p.base.box(id, Vector3(side * w / 2.0, 0.36, 0), Vector3(0.36, 0.55, d), hedge)
	for _i in int(w * d / 2.2):
		var at := Vector3(rng.randf_range(-0.42, 0.42) * w, 0.36, rng.randf_range(-0.42, 0.42) * d)
		p.detail.box(id, at, Vector3(0.5, 0.3, 0.5), MathX.rgb(0x4B8A3A), Vector2(0.6, 0.6))
		p.detail.box(id, at + Vector3(0, 0.2, 0), Vector3(0.26, 0.18, 0.26), MathX.rgb(FLOWERS[rng.randi() % FLOWERS.size()]), Vector2(0.6, 0.6))
	return p


## Little flags of the town fair hanging from one point to another.
static func bunting(p: Piece, from: Vector3, to: Vector3) -> void:
	var n := maxi(6, roundi(from.distance_to(to) / 0.9))
	var side := (to - from).normalized()
	for i in n:
		var a := _hang(from, to, float(i) / n)
		var c := _hang(from, to, float(i + 1) / n)
		var tint := MathX.rgb([0xF2C230, 0x2456B0, 0xC8322B][i % 3])
		var tip := (a + c) / 2.0 - Vector3(0, 0.62, 0)
		p.detail.tri(a + side * 0.1, c - side * 0.1, tip, tint)
		p.detail.tri(c - side * 0.1, a + side * 0.1, tip, tint)
		var up := Vector3(0, 0.03, 0)
		p.detail.quad(a, a + up, c + up, c, Color(0.2, 0.2, 0.2))
		p.detail.quad(c, c + up, a + up, a, Color(0.2, 0.2, 0.2))


static func _hang(from: Vector3, to: Vector3, f: float) -> Vector3:
	return from.lerp(to, f) - Vector3(0, 4.0 * f * (1.0 - f) * from.distance_to(to) * 0.05, 0)


## Fruit stand with an umbrella.
static func stand(rng: RandomNumberGenerator) -> Piece:
	var p := Piece.new()
	var id := Transform3D()
	_slab(p.base, 0.0, 0.5, 1.9, 0.5, -0.5, 0.5, MathX.rgb(0x2F7F8C))
	for x: float in [-0.65, 0.65]:
		p.base.wheel(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x, 0.42, 0.52)), 0.32, 0.08, MathX.rgb(0x22262A), MathX.rgb(0xE9AE34))
	for i in 8:
		p.detail.box(id, Vector3(-0.8 + (i % 4) * 0.52, 1.1, -0.25 + (i / 4) * 0.5), Vector3(0.36, 0.24, 0.36),
			MathX.rgb([0xE8862E, 0xF2C14E, 0x6FA646, 0xC8452F, 0xE0457B][rng.randi() % 5]), Vector2(0.6, 0.6))
	p.base.box(id, Vector3(0, 1.8, 0), Vector3(0.07, 1.8, 0.07), MathX.rgb(0xF7F1E0))
	for i in 8:
		var a := TAU * i / 8.0
		var b := TAU * (i + 1) / 8.0
		var tint := MathX.rgb(0xC8452F if i % 2 == 0 else 0xF7F1E0)
		var top := Vector3(0, 3.0, 0)
		var q := Vector3(cos(a) * 1.6, 2.45, sin(a) * 1.6)
		var r := Vector3(cos(b) * 1.6, 2.45, sin(b) * 1.6)
		p.base.tri(top, q, r, tint)
		p.base.tri(top, r, q, tint.darkened(0.3))
	return p


## Somebody with a hat and a ruana, standing or sitting on a bench.
static func person(b: MeshBuilder, t: Transform3D, rng: RandomNumberGenerator, sitting := false) -> void:
	var shirts := [0xC8452F, 0x2A5FA8, 0xE9AE34, 0x2F8A5B, 0xF7F1E0, 0x8A5A9E, 0xD9692B]
	var skins := [0xB9815A, 0x8D5B3C, 0xD9A67E, 0x6B4430]
	_person(b, t, [MathX.rgb(shirts[rng.randi() % shirts.size()]), MathX.rgb([0x2F3E55, 0x4A3A2C, 0x3D4A3E][rng.randi() % 3]),
		MathX.rgb(skins[rng.randi() % skins.size()]), MathX.rgb(HAT if rng.randf() < 0.7 else 0x3A2A1E)], sitting)


## colors: shirt, trousers, skin and hat.
static func _person(b: MeshBuilder, t: Transform3D, colors: Array, sitting := false) -> void:
	var drop := 0.32 if sitting else 0.0
	if sitting:
		b.box(t, Vector3(0, 0.5, 0.16), Vector3(0.36, 0.18, 0.5), colors[1])
		b.box(t, Vector3(0, 0.24, 0.36), Vector3(0.34, 0.5, 0.16), colors[1])
	else:
		b.box(t, Vector3(0, 0.42, 0), Vector3(0.34, 0.84, 0.22), colors[1], Vector2(1.1, 1.1))
	b.box(t, Vector3(0, 1.12 - drop, 0), Vector3(0.62, 0.62, 0.42), colors[0], Vector2(0.62, 0.62))
	b.box(t, Vector3(0, 1.56 - drop, 0), Vector3(0.22, 0.26, 0.22), colors[2])
	b.prism(t, Vector3(0, 1.68 - drop, 0), 0.04, 0.33, 0.31, 7, colors[3])
	b.prism(t, Vector3(0, 1.72 - drop, 0), 0.15, 0.17, 0.13, 6, colors[3])


# --- Small helpers ----------------------------------------------------------------------------------

## Box that stands on `y`, centred on `x`, from depth `z0` to `z1`.
static func _slab(b: MeshBuilder, x: float, y: float, w: float, h: float, z0: float, z1: float, color: Color) -> void:
	b.box(Transform3D(), Vector3(x, y + h / 2.0, (z0 + z1) / 2.0), Vector3(w, h, z1 - z0), color)


## Flat rectangle that looks at the street.
static func _front(b: MeshBuilder, x: float, y: float, w: float, h: float, z: float, color: Color) -> void:
	var half := w / 2.0
	b.quad(Vector3(x - half, y, z), Vector3(x - half, y + h, z), Vector3(x + half, y + h, z), Vector3(x + half, y, z), color)


## Thin upright bar, without the faces nobody sees.
static func _bar(b: MeshBuilder, x: float, y: float, h: float, z: float, color: Color) -> void:
	var half := 0.03
	_front(b, x, y, half * 2.0, h, z, color)
	var side := color.darkened(0.12)
	b.quad(Vector3(x - half, y, z - 0.06), Vector3(x - half, y + h, z - 0.06), Vector3(x - half, y + h, z), Vector3(x - half, y, z), side)
	b.quad(Vector3(x + half, y, z), Vector3(x + half, y + h, z), Vector3(x + half, y + h, z - 0.06), Vector3(x + half, y, z - 0.06), side)


## Doorway with a round top; `h` is the height of its straight part.
static func _arch(b: MeshBuilder, x: float, y: float, w: float, h: float, z: float, color: Color) -> void:
	_front(b, x, y, w, h, z, color)
	var middle := Vector3(x, y + h, z)
	for i in 8:
		var a := PI - PI * i / 8.0
		var c := PI - PI * (i + 1) / 8.0
		b.tri(middle, middle + Vector3(cos(a), sin(a), 0) * w / 2.0, middle + Vector3(cos(c), sin(c), 0) * w / 2.0, color)


static func _disc(b: MeshBuilder, middle: Vector3, radius: float, color: Color) -> void:
	for i in 12:
		var a := -TAU * i / 12.0
		var c := -TAU * (i + 1) / 12.0
		b.tri(middle, middle + Vector3(cos(a), sin(a), 0) * radius, middle + Vector3(cos(c), sin(c), 0) * radius, color)
