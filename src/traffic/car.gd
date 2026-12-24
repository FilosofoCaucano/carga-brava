class_name Car
extends Node3D
## One traffic vehicle: follows its lane, then a curve through the junction.

enum Phase { LANE, JUNCTION }

var active := false
var phase := Phase.LANE
var edge := 0
var s := 0.0
var dir := 1
var speed := 0.0
var heading := 0.0
var length := 4.2
var hit_time := 0.0          ## Seconds left spinning after a hit.
var push := Vector3.ZERO     ## x, z drift and spin while hit.
var cooldown := 0.0
var waiting := 0.0
var honked := false
var pull_over := 0.0
var pull_time := 0.0

# Junction curve.
var curve := PackedVector2Array()
var curve_y := Vector2.ZERO
var curve_length := 1.0
var curve_t := 0.0
var next_edge := 0
var next_dir := 1
var junction := ""


static func create(kind: String, paint: Color) -> Car:
	var car := Car.new()
	var b := MeshBuilder.new()
	var t := Transform3D()
	var glass := MathX.rgb(0x1C2C34)
	var tyre := MathX.rgb(0x1B1E21)
	var hub := MathX.rgb(0xC9CDD0)
	var axle := 1.35
	var radius := 0.34
	match kind:
		"bus":    # Chiva: the open wooden bus of the mountains.
			car.length = 7.6
			axle = 2.5
			radius = 0.45
			b.box(t, Vector3(0, 1.0, 0), Vector3(2.2, 1.0, 7.4), paint)
			b.box(t, Vector3(0, 1.62, -0.5), Vector3(2.24, 0.26, 6.2), MathX.rgb(0xF2B60D))
			for i in 6:
				b.box(t, Vector3(0, 2.15, -3.4 + i * 1.1), Vector3(2.16, 0.85, 0.12), MathX.rgb([0x1E7A46, 0x2A62A8, 0xC8322B][i % 3]))
			b.box(t, Vector3(0, 2.68, -0.4), Vector3(2.4, 0.2, 6.6), MathX.rgb(0xF2B60D))
			for i in 4:
				b.box(t, Vector3(-0.6 + (i % 2) * 1.1, 3.0, -2.6 + i * 1.3), Vector3(0.9, 0.5, 0.9), MathX.rgb(0x8A6540))
			b.box(t, Vector3(0, 2.1, 2.72), Vector3(1.95, 0.75, 0.1), glass)
		"pickup":
			car.length = 4.9
			axle = 1.5
			radius = 0.4
			b.box(t, Vector3(0, 0.85, 0), Vector3(1.8, 0.65, 4.8), paint)
			b.box(t, Vector3(0, 1.48, 0.35), Vector3(1.66, 0.7, 1.7), paint, Vector2(0.86, 0.72))
			b.box(t, Vector3(0, 1.46, 0.35), Vector3(1.7, 0.42, 1.55), glass, Vector2(0.9, 0.8))
			b.box(t, Vector3(0, 1.2, -1.55), Vector3(1.5, 0.08, 1.5), MathX.rgb(0x2A2D2F))
		_:
			b.box(t, Vector3(0, 0.72, 0), Vector3(1.7, 0.6, 4.1), paint)
			b.box(t, Vector3(0, 1.26, -0.2), Vector3(1.55, 0.58, 2.2), paint, Vector2(0.84, 0.66))
			b.box(t, Vector3(0, 1.24, -0.2), Vector3(1.6, 0.36, 2.05), glass, Vector2(0.88, 0.76))
	for z: float in [-axle, axle]:
		for side: float in [-0.8, 0.8]:
			b.wheel(Transform3D(Basis(), Vector3(side, radius, z)), radius, 0.24, tyre, hub)
	for side: float in [-0.6, 0.6]:
		b.box(t, Vector3(side, 0.8, car.length / 2.0 - 0.02), Vector3(0.3, 0.2, 0.08), MathX.rgb(0xF5F1D8))
		b.box(t, Vector3(side, 0.8, -car.length / 2.0 + 0.02), Vector3(0.3, 0.18, 0.08), MathX.rgb(0xC8201A))
	var mesh := MeshInstance3D.new()
	mesh.mesh = b.mesh()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.7
	mesh.material_override = material
	car.add_child(mesh)
	car.visible = false
	return car


func retire() -> void:
	active = false
	visible = false
