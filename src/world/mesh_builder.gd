class_name MeshBuilder
extends RefCounted
## Collects flat-shaded, vertex-coloured triangles and turns them into a single mesh.
## Winding does not matter to callers: materials are double sided only where needed, and boxes and
## quads are emitted facing outwards.

const ICO: Array[Vector3] = [Vector3(-1, 1.618, 0), Vector3(1, 1.618, 0), Vector3(-1, -1.618, 0), Vector3(1, -1.618, 0),
	Vector3(0, -1, 1.618), Vector3(0, 1, 1.618), Vector3(0, -1, -1.618), Vector3(0, 1, -1.618),
	Vector3(1.618, 0, -1), Vector3(1.618, 0, 1), Vector3(-1.618, 0, -1), Vector3(-1.618, 0, 1)]
const ICO_FACES: Array[int] = [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
	3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()


func is_empty() -> bool:
	return _v.is_empty()


## Triangle facing the side from which a, b, c look clockwise (Godot's front face).
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	_v.append(a)
	_v.append(b)
	_v.append(c)
	for _i in 3:
		_n.append(n)
		_c.append(color)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	tri(a, b, c, color)
	tri(a, c, d, color)


## Quad that always faces up, whatever the order of its corners.
func floor_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	if (c - a).cross(b - a).y >= 0.0:
		quad(a, b, c, d, color)
	else:
		quad(d, c, b, a, color)


## Box centred on `center` in the space of `t`. `taper` shrinks the top, for roofs and hoods.
func box(t: Transform3D, center: Vector3, size: Vector3, color: Color, taper := Vector2.ONE) -> void:
	var h := size * 0.5
	var p: Array[Vector3] = []
	for y: float in [-1.0, 1.0]:
		var k := Vector2.ONE if y < 0.0 else taper
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append(t * (center + Vector3(corner.x * h.x * k.x, y * h.y, corner.y * h.z * k.y)))
	quad(p[4], p[5], p[6], p[7], color)
	quad(p[3], p[2], p[1], p[0], color)
	for i in 4:
		var j := (i + 1) % 4
		quad(p[j], p[j + 4], p[i + 4], p[i], color)


## Prism along Y with `sides` faces; top radius can differ, for cones and tree crowns.
func prism(t: Transform3D, base: Vector3, height: float, r0: float, r1: float, sides: int, color: Color) -> void:
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var a0 := t * (base + Vector3(cos(a) * r0, 0, sin(a) * r0))
		var b0 := t * (base + Vector3(cos(b) * r0, 0, sin(b) * r0))
		var a1 := t * (base + Vector3(cos(a) * r1, height, sin(a) * r1))
		var b1 := t * (base + Vector3(cos(b) * r1, height, sin(b) * r1))
		quad(a0, a1, b1, b0, color.darkened(0.06 * (i % 2)))
		if r1 > 0.01:
			tri(t * (base + Vector3(0, height, 0)), b1, a1, color)


## Triangle of a plant. Whatever the order of its corners it faces `out`, and it takes light from above, so nothing is black.
func leaf(a: Vector3, b: Vector3, c: Vector3, out: Vector3, color: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.dot(out) < 0.0:
		n = -n
		var swap := b
		b = c
		c = swap
	_v.append(a)
	_v.append(b)
	_v.append(c)
	n = (n + Vector3(0, 0.55, 0)).normalized()
	for _i in 3:
		_n.append(n)
		_c.append(color)


## Mass of leaves: twenty uneven facets, darker below and lighter on top.
func blob(center: Vector3, size: Vector3, color: Color, seed_value: int) -> void:
	var points := PackedVector3Array()
	var turn := Basis(Vector3.UP, seed_value * 1.3) * Basis(Vector3.RIGHT, 0.35)
	for i in ICO.size():
		var wave := 1.0 + 0.13 * sin(i * 2.4 + seed_value * 1.7)
		points.append(turn * ICO[i].normalized() * wave)
	for i in range(0, ICO_FACES.size(), 3):
		var a := points[ICO_FACES[i]]
		var b := points[ICO_FACES[i + 1]]
		var c := points[ICO_FACES[i + 2]]
		var out := a + b + c
		var up := out.y / 3.0
		var shade := color.darkened(-up * 0.3) if up < 0.0 else color.lightened(up * 0.14)
		leaf(center + a * size, center + b * size, center + c * size, out / size, shade)


## Trunk or branch: a thin cone between two points, without lids.
func limb(from: Vector3, to: Vector3, r0: float, r1: float, sides: int, color: Color) -> void:
	var axis := (to - from).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.BACK).normalized()
	var v := axis.cross(u)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var da := u * cos(a) + v * sin(a)
		var db := u * cos(b) + v * sin(b)
		var shade := color.darkened(0.08 * (i % 2))
		leaf(from + da * r0, to + da * r1, to + db * r1, da + db, shade)
		leaf(from + da * r0, to + db * r1, from + db * r0, da + db, shade)


## Long leaf that rises from `root` and droops. `lift` is how much it rises; it is seen from both sides.
func frond(root: Vector3, angle: float, lift: float, length: float, width: float, color: Color) -> void:
	var out := Vector3(cos(angle), 0, sin(angle))
	var side := Vector3(-out.z, 0, out.x) * width
	var mid := root + out * length * 0.5 + Vector3(0, lift, 0)
	var tip := root + out * length + Vector3(0, lift - length * 0.42, 0)
	for s: float in [-1.0, 1.0]:
		var edge := mid + side * s - Vector3(0, width * 0.45, 0)
		var shade := color if s > 0.0 else color.darkened(0.1)
		leaf(root, mid, edge, Vector3.UP, shade)
		leaf(mid, tip, edge, Vector3.UP, shade)
		leaf(root, mid, edge, Vector3.DOWN, shade.darkened(0.22))
		leaf(mid, tip, edge, Vector3.DOWN, shade.darkened(0.22))


## Wheel: a prism along X with a lighter hub.
func wheel(t: Transform3D, radius: float, width: float, tyre: Color, hub: Color) -> void:
	var side := t * Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), Vector3(width / 2.0, 0, 0))
	prism(side, Vector3.ZERO, width, radius, radius, 12, tyre)
	for s: float in [-1.0, 1.0]:
		for i in 8:
			var a := TAU * i / 8 * s
			var b := TAU * (i + 1) / 8 * s
			var x := s * (width / 2.0 + 0.01)
			tri(t * Vector3(x, 0, 0), t * Vector3(x, cos(a) * radius * 0.55, sin(a) * radius * 0.55),
				t * Vector3(x, cos(b) * radius * 0.55, sin(b) * radius * 0.55), hub)


## Copy of everything another builder has, moved by `t`. Much faster than building the shape again.
func stamp(other: MeshBuilder, t: Transform3D) -> void:
	_v.append_array(t * other._v)
	_n.append_array(Transform3D(t.basis.orthonormalized(), Vector3.ZERO) * other._n)
	_c.append_array(other._c)


## Round patch of light on the ground: `color` in the middle, nothing at the edge.
func pool(center: Vector3, radius: float, color: Color) -> void:
	var edge := Color(color, 0.0)
	for i in 14:
		_v.append(center)
		_c.append(color)
		for k in 2:
			var a := TAU * (i + k) / 14.0
			_v.append(center + Vector3(cos(a), 0, sin(a)) * radius)
			_c.append(edge)
		for _k in 3:
			_n.append(Vector3.UP)


func mesh() -> ArrayMesh:
	return ArrayMesh.new() if _v.is_empty() else from_arrays(_v, _n, _c)


static func from_arrays(points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
