class_name CentripetalCurve
extends RefCounted
## Centripetal Catmull-Rom spline on the XZ plane, sampled at equal arc lengths.

const DIVISIONS := 600

var _points: PackedVector2Array
var _lengths := PackedFloat32Array()
var length := 0.0


func _init(points: PackedVector2Array) -> void:
	_points = points
	_lengths.append(0.0)
	var last := _raw(0.0)
	for i in range(1, DIVISIONS + 1):
		var p := _raw(float(i) / DIVISIONS)
		length += p.distance_to(last)
		_lengths.append(length)
		last = p


func evenly_spaced(intervals: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var k := 0
	for i in intervals + 1:
		var target := length * i / intervals
		while k < DIVISIONS - 1 and _lengths[k + 1] < target:
			k += 1
		var span := _lengths[k + 1] - _lengths[k]
		var f := (target - _lengths[k]) / span if span > 0.0 else 0.0
		out.append(_raw((k + clampf(f, 0.0, 1.0)) / DIVISIONS))
	return out


func _raw(t: float) -> Vector2:
	var last := _points.size() - 1
	var f := t * last
	var i := mini(int(f), last - 1)
	var w := f - i
	var p1 := _points[i]
	var p2 := _points[i + 1]
	var p0 := _points[i - 1] if i > 0 else p1 * 2.0 - p2
	var p3 := _points[i + 2] if i + 2 <= last else p2 * 2.0 - p1
	var d0 := maxf(pow(p0.distance_squared_to(p1), 0.25), 1e-4)
	var d1 := maxf(pow(p1.distance_squared_to(p2), 0.25), 1e-4)
	var d2 := maxf(pow(p2.distance_squared_to(p3), 0.25), 1e-4)
	var m1 := ((p1 - p0) / d0 - (p2 - p0) / (d0 + d1) + (p2 - p1) / d1) * d1
	var m2 := ((p2 - p1) / d1 - (p3 - p1) / (d1 + d2) + (p3 - p2) / d2) * d1
	return p1 + m1 * w + (-3.0 * p1 + 3.0 * p2 - 2.0 * m1 - m2) * w * w + (2.0 * p1 - 2.0 * p2 + m1 + m2) * w * w * w
