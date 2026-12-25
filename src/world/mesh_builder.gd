class_name MeshBuilder
extends RefCounted
## Collects flat-shaded, vertex-coloured triangles and turns them into a single mesh.
## Winding does not matter to callers: materials are double sided only where needed, and boxes and
## quads are emitted facing outwards.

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
