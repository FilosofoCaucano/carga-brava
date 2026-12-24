class_name ObstacleGrid
extends RefCounted
## Solid things (walls, trees, posts) stored in a uniform grid.

const CELL := 16.0

var _cells := {}
var count := 0


func add_circle(x: float, z: float, radius: float) -> void:
	_add({"x": x, "z": z, "r": radius}, radius)


func add_box(x: float, z: float, heading: float, half_x: float, half_z: float) -> void:
	_add({"x": x, "z": z, "r": 0.0, "h": heading, "a": half_x, "b": half_z}, Vector2(half_x, half_z).length())


func _add(o: Dictionary, reach: float) -> void:
	count += 1
	reach += 1.4
	for iz in range(floori((o.z - reach) / CELL), floori((o.z + reach) / CELL) + 1):
		for ix in range(floori((o.x - reach) / CELL), floori((o.x + reach) / CELL) + 1):
			_cells.get_or_add(Vector2i(ix, iz), []).append(o)


func around(x: float, z: float) -> Array:
	return _cells.get(Vector2i(floori(x / CELL), floori(z / CELL)), [])


## Pushes a circle out of an obstacle. Returns Vector3(nx, nz, depth); depth <= 0 means no contact.
static func contact(o: Dictionary, x: float, z: float, radius: float) -> Vector3:
	var dx: float = x - o.x
	var dz: float = z - o.z
	if o.r > 0.0:
		var d := Vector2(dx, dz).length()
		return Vector3(dx / d, dz / d, radius + o.r - d) if d > 0.01 else Vector3.ZERO
	var s := sin(o.h)
	var c := cos(o.h)
	var lx := dx * c - dz * s
	var lz := dx * s + dz * c
	var ex := lx - clampf(lx, -o.a, o.a)
	var ez := lz - clampf(lz, -o.b, o.b)
	var gap := Vector2(ex, ez).length()
	var depth := radius - gap
	if depth <= 0.0:
		return Vector3.ZERO
	if gap < 0.01:
		ex = 0.0
		ez = 1.0 if lz >= 0.0 else -1.0
		gap = 1.0
		depth = o.b - absf(lz) + radius
	ex /= gap
	ez /= gap
	return Vector3(ex * c + ez * s, -ex * s + ez * c, depth)
