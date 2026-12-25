class_name Plots
extends RefCounted
## Remembers which ground is taken, so buildings and trees never overlap.

const CELL := 32.0

var _taken := {}     ## Cell -> Array[Vector3] of x, z and radius.


func take(x: float, z: float, radius: float) -> void:
	_taken.get_or_add(Vector2i(floori(x / CELL), floori(z / CELL)), []).append(Vector3(x, z, radius))


func is_free(x: float, z: float, radius: float) -> bool:
	var cx := floori(x / CELL)
	var cz := floori(z / CELL)
	for ix in range(cx - 1, cx + 2):
		for iz in range(cz - 1, cz + 2):
			for p: Vector3 in _taken.get(Vector2i(ix, iz), []):
				if absf(p.x - x) < p.z + radius and absf(p.y - z) < p.z + radius:
					return false
	return true
