class_name TruckModel
extends Node3D
## Low-poly truck drawn from boxes. It only shows the state of a TruckPhysics; it never changes it.

const DARK := 0x22262A
const CHROME := 0xC9CDD0
const WOOD := 0x8A4B22
const GLASS := 0x16242C
const FLOOR_Y := 1.25
const WHEEL_RADIUS := 0.55
const PIVOT := 1.15         ## Distance to the outer wheels, the axis of a rollover.
const CHIVA := [0xF2B60D, 0x1F6FB5, 0xD9402B, 0x1E9A5A, 0xF7F1E0, 0xE0457B]     ## Colours of the painted buses of the mountains.

const MOTTOES := {
	"turbo": "Si va de afán, madrugue",
	"troque": "Despacio, que voy cargado",
	"mula": "Dios sabe la hora",
}

var spec: TruckSpec
var trailer: Node3D

var _tilt := Node3D.new()        ## Whole-truck tilt when tipping over.
var _body := Node3D.new()        ## Sprung mass: leans in turns.
var _cab: MeshInstance3D
var _dash: MeshInstance3D
var _steering_wheel: MeshInstance3D
var _trailer_tilt: Node3D
var _cargo: MeshInstance3D
var _wheels: Array[Node3D] = []
var _front_wheels: Array[Node3D] = []
var _brake_material := StandardMaterial3D.new()
var _lamp_material := StandardMaterial3D.new()
var _headlight := SpotLight3D.new()
var _paint: Color
var _chiva := false
var _mat := StandardMaterial3D.new()


## `chiva` covers it with the drawings of the mountain buses.
static func create(truck: TruckSpec, paint: Color, body: String, chiva := false) -> TruckModel:
	var m := TruckModel.new()
	m.spec = truck
	m._paint = paint
	m._chiva = chiva
	m._build(body)
	return m


func _build(body: String) -> void:
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 0.75
	_mat.metallic_specular = 0.2
	for m: StandardMaterial3D in [_brake_material, _lamp_material]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(_tilt)
	_tilt.add_child(_body)
	_build_cab()
	_build_dash()
	var chassis := MeshBuilder.new()
	var id := Transform3D()
	chassis.box(id, Vector3(0, 0.82, -0.2), Vector3(1.0, 0.3, 8.2 if not spec.articulated else 6.2), MathX.rgb(DARK))
	for side: float in [-1.0, 1.0]:
		chassis.box(id, Vector3(side * 0.98, 0.8, 0.2), Vector3(0.42, 0.55, 1.1), MathX.rgb(CHROME))
	_tilt.add_child(_part(chassis))
	if spec.articulated:
		_build_trailer(body)
		var plate := MeshBuilder.new()
		plate.box(id, Vector3(0, 1.1, -spec.hitch), Vector3(1.3, 0.16, 1.5), MathX.rgb(DARK))
		_tilt.add_child(_part(plate))
	else:
		_build_bed(_body, 0.75, -spec.rear_bumper, body)
	_axle(_tilt, spec.front, true)
	for z: float in ([-1.15, -2.3] if spec.articulated else ([-1.75, -2.95] if spec.id == "troque" else [-2.3])):
		_axle(_tilt, z, false)
	if not spec.articulated:
		_tail(_tilt, -spec.rear_bumper)
	_headlight.position = Vector3(0, 1.4, 4.4)
	_headlight.rotation = Vector3(deg_to_rad(-6), PI, 0)
	_headlight.spot_range = 80.0
	_headlight.spot_angle = 38.0
	_headlight.light_energy = 24.0
	_headlight.light_color = Color(1.0, 0.93, 0.78)
	_headlight.visible = false
	_tilt.add_child(_headlight)


func _part(b: MeshBuilder, material: Material = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = b.mesh()
	node.material_override = material if material else _mat
	return node


func _build_cab() -> void:
	var b := MeshBuilder.new()
	var t := Transform3D()
	var white := MathX.rgb(0xEFEBDD)
	var glass := MathX.rgb(GLASS)
	var chrome := MathX.rgb(CHROME)
	# Hood, cab and roof.
	b.box(t, Vector3(0, 1.62, 3.35), Vector3(1.75, 1.05, 1.75), _paint, Vector2(0.9, 0.96))
	b.box(t, Vector3(0, 1.75, 1.75), Vector3(2.3, 1.35, 1.75), _paint)
	b.box(t, Vector3(0, 2.85, 1.7), Vector3(2.24, 0.95, 1.65), _paint, Vector2(0.92, 0.86))
	b.box(t, Vector3(0, 3.38, 1.68), Vector3(2.1, 0.12, 1.5), white)
	b.box(t, Vector3(0, 1.32, 2.6), Vector3(2.34, 0.1, 3.4), white)
	# Windows.
	b.box(t, Vector3(0, 2.86, 2.5), Vector3(1.86, 0.66, 0.1), glass, Vector2(0.95, 1.0))
	b.box(t, Vector3(0, 2.86, 0.92), Vector3(1.7, 0.55, 0.1), glass)
	for side: float in [-1.0, 1.0]:
		b.box(t, Vector3(side * 1.1, 2.84, 1.75), Vector3(0.08, 0.6, 1.05), glass)
		b.box(t, Vector3(side * 0.98, 1.05, 2.95), Vector3(0.5, 0.42, 1.5), _paint)
		b.box(t, Vector3(side * 1.42, 2.55, 2.45), Vector3(0.12, 0.62, 0.3), MathX.rgb(DARK))
	# Grille and bumper.
	b.box(t, Vector3(0, 1.62, 4.24), Vector3(1.15, 0.8, 0.08), chrome)
	for i in 4:
		b.box(t, Vector3(0, 1.36 + i * 0.18, 4.29), Vector3(1.0, 0.06, 0.04), MathX.rgb(DARK))
	b.box(t, Vector3(0, 0.86, 4.32), Vector3(2.4, 0.4, 0.26), chrome if spec.id != "turbo" else white)
	if spec.id != "turbo":
		for side: float in ([-1.0, 1.0] if spec.articulated else [1.0]):
			b.prism(t, Vector3(side * 1.12, 1.4, 0.72), 2.9, 0.11, 0.11, 8, chrome)
		for i in 5:
			b.box(t, Vector3(-0.8 + i * 0.4, 3.5, 2.3), Vector3(0.18, 0.12, 0.12), MathX.rgb(0xF2B60D))
	if spec.articulated:
		b.box(t, Vector3(0, 3.8, 1.35), Vector3(2.0, 0.8, 1.0), _paint, Vector2(0.95, 0.35))
	if _chiva:
		_paint_cab(b)
	_cab = _part(b)
	_body.add_child(_cab)
	if _chiva:
		_name_board()
	var lamps := MeshBuilder.new()
	for side: float in [-1.0, 1.0]:
		lamps.box(t, Vector3(side * 0.95, 1.5, 4.2), Vector3(0.34, 0.3, 0.1), Color.WHITE)
	_body.add_child(_part(lamps, _lamp_material))


func _paint_cab(b: MeshBuilder) -> void:
	var t := Transform3D()
	for side: float in [-1.0, 1.0]:
		# A rose on each door and a row of diamonds along the hood.
		_rose(b, Vector3(side * 1.165, 1.78, 1.75), side, 0.5)
		_diamonds(b, side, 0.885, 1.62, 2.62, 4.12, 0.34)
		b.box(t, Vector3(side * 1.16, 2.33, 1.75), Vector3(0.03, 0.09, 1.7), MathX.rgb(CHIVA[0]))
		b.box(t, Vector3(side * 1.16, 1.22, 1.75), Vector3(0.03, 0.09, 1.7), MathX.rgb(CHIVA[0]))
	# Fringe over the windscreen.
	for i in 10:
		var x := -0.9 + i * 0.2
		b.tri(Vector3(x - 0.1, 3.3, 2.56), Vector3(x + 0.1, 3.3, 2.56), Vector3(x, 3.12, 2.58), MathX.rgb(CHIVA[i % CHIVA.size()]))
	b.box(t, Vector3(0, 3.62, 2.3), Vector3(1.9, 0.42, 0.12), MathX.rgb(CHIVA[0]))
	b.box(t, Vector3(0, 3.62, 2.33), Vector3(1.78, 0.32, 0.12), MathX.rgb(CHIVA[2]))
	for x: float in [-0.95, 0.95]:
		b.prism(t, Vector3(x, 3.42, 2.3), 0.62, 0.05, 0.02, 6, MathX.rgb(CHIVA[0]))


## Name of the truck over the cab, like the route of a bus.
func _name_board() -> void:
	var label := Label3D.new()
	label.text = spec.title
	label.font = UiKit.font(800)
	label.font_size = 48
	label.pixel_size = 0.0052
	label.outline_size = 0
	label.double_sided = false
	label.position = Vector3(0, 3.6, 2.4)
	label.visibility_range_end = 60.0
	_cab.add_child(label)


## Diamonds one after the other on a wall that looks sideways, `x` metres from the middle of the truck.
func _diamonds(b: MeshBuilder, side: float, x: float, y: float, z0: float, z1: float, half: float) -> void:
	var n := maxi(2, roundi((z1 - z0) / (half * 1.25)))
	var step := (z1 - z0) / n
	for i in n:
		var z := z0 + (i + 0.5) * step
		for k in 2:
			var r := Vector2(step * 0.5, half) * (1.0 - k * 0.5)
			var out := side * (x + 0.012 * (k + 1))
			var points: Array[Vector3] = [Vector3(out, y - r.y, z), Vector3(out, y, z - r.x), Vector3(out, y + r.y, z), Vector3(out, y, z + r.x)]
			if side > 0.0:
				points.reverse()
			b.quad(points[0], points[1], points[2], points[3], MathX.rgb(CHIVA[(i * 2 + k * 3) % CHIVA.size()]))


func _rose(b: MeshBuilder, center: Vector3, side: float, radius: float) -> void:
	for ring in 3:
		var r: float = radius * [1.0, 0.7, 0.34][ring]
		for i in 12:
			var a := side * TAU * i / 12.0
			var c := side * TAU * (i + 1) / 12.0
			var out := Vector3(side * 0.012 * (ring + 1), 0, 0)
			var color := MathX.rgb([CHIVA[1 + i % 2 * 3], CHIVA[2 + i % 2 * 3], CHIVA[0]][ring])
			b.tri(center + out, center + out + Vector3(0, sin(a), cos(a)) * r, center + out + Vector3(0, sin(c), cos(c)) * r, color)


## Interior shown only by the cab camera.
func _build_dash() -> void:
	var b := MeshBuilder.new()
	var t := Transform3D()
	b.box(t, Vector3(0, 1.62, 3.35), Vector3(1.75, 1.05, 1.75), _paint, Vector2(0.9, 0.96))
	b.box(t, Vector3(0, 1.95, 2.35), Vector3(2.24, 0.42, 0.55), MathX.rgb(0x2B3134))
	b.box(t, Vector3(0.5, 2.2, 2.3), Vector3(0.7, 0.16, 0.3), MathX.rgb(0x14191C))
	b.box(t, Vector3(0, 3.36, 2.1), Vector3(2.24, 0.14, 0.9), MathX.rgb(0x3A4145))
	for side: float in [-1.0, 1.0]:
		b.box(t, Vector3(side * 1.08, 2.7, 2.42), Vector3(0.1, 1.3, 0.12), MathX.rgb(0x3A4145))
	_dash = _part(b)
	_dash.visible = false
	_body.add_child(_dash)
	var wheel := MeshBuilder.new()
	for i in 16:
		var a := TAU * i / 16.0
		wheel.box(Transform3D(Basis(Vector3(0, 0, 1), a), Vector3(cos(a), sin(a), 0) * 0.27), Vector3.ZERO,
			Vector3(0.05, 0.12, 0.05), MathX.rgb(0x15191B))
	wheel.box(t, Vector3.ZERO, Vector3(0.5, 0.06, 0.04), MathX.rgb(0x15191B))
	_steering_wheel = _part(wheel)
	_steering_wheel.position = Vector3(0.5, 2.18, 1.98)
	_dash.add_child(_steering_wheel)


func _axle(parent: Node3D, z: float, steering: bool) -> void:
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.95, WHEEL_RADIUS, z)
		var b := MeshBuilder.new()
		b.wheel(Transform3D(), WHEEL_RADIUS, 0.34 if steering else 0.52, MathX.rgb(0x1B1E21), MathX.rgb(CHROME))
		var wheel := _part(b)
		pivot.add_child(wheel)
		parent.add_child(pivot)
		_wheels.append(wheel)
		if steering:
			_front_wheels.append(pivot)


## Cargo bed between two z positions: "stakes" (estacas), "flatbed" (plancha), "container" or "box" (furgón).
func _build_bed(parent: Node3D, z0: float, z1: float, kind: String) -> void:
	var b := MeshBuilder.new()
	var t := Transform3D()
	var length := z0 - z1
	var mid := (z0 + z1) / 2.0
	var white := MathX.rgb(0xEFEBDD)
	var green := MathX.rgb(0x1E7A46)
	b.box(t, Vector3(0, FLOOR_Y - 0.08, mid), Vector3(2.4, 0.16, length), MathX.rgb(0x4B3524))
	if kind == "box":
		b.box(t, Vector3(0, FLOOR_Y + 1.25, mid), Vector3(2.44, 2.5, length), white)
		b.box(t, Vector3(0, FLOOR_Y + 1.0, mid), Vector3(2.47, 0.35, length + 0.02), MathX.rgb(0x2A7FC0))
		if _chiva:
			for side: float in [-1.0, 1.0]:
				_diamonds(b, side, 1.24, FLOOR_Y + 1.0, z1 + 0.1, z0 - 0.1, 0.62)
		b.box(t, Vector3(0, FLOOR_Y + 1.25, z1 - 0.02), Vector3(0.06, 2.4, 0.04), MathX.rgb(DARK))
	else:
		var tall := 1.55 if kind == "stakes" else 0.35
		var posts := maxi(3, roundi(length / 1.25))
		for i in posts + 1:
			var z := lerpf(z0 - 0.05, z1 + 0.05, float(i) / posts)
			for side: float in [-1.0, 1.0]:
				b.box(t, Vector3(side * 1.18, FLOOR_Y + tall / 2.0, z), Vector3(0.09, tall, 0.12), white if i % 2 else green)
		for row in (4 if kind == "stakes" else 1):
			var y := FLOOR_Y + 0.18 + row * 0.4
			var board := MathX.rgb(CHIVA[[0, 1, 2, 3][row]] if _chiva else WOOD)
			for side: float in [-1.0, 1.0]:
				b.box(t, Vector3(side * 1.21, y, mid), Vector3(0.06, 0.24, length), board)
				if _chiva:
					_diamonds(b, side, 1.24, y, z1 + 0.05, z0 - 0.05, 0.12)
			b.box(t, Vector3(0, y, z1), Vector3(2.44, 0.24, 0.07), board)
			b.box(t, Vector3(0, y, z0), Vector3(2.44, 0.24, 0.07), board)
	parent.add_child(_part(b))

	var load := MeshBuilder.new()
	if kind == "stakes":
		var rows := int((length - 0.4) / 0.95)
		for i in rows:
			for j in 3:
				for k in 2:
					var shade := MathX.rgb(0xD8C49A).darkened(0.05 * ((i + j + k) % 3))
					load.box(t, Vector3(-0.74 + j * 0.74, FLOOR_Y + 0.33 + k * 0.62, z0 - 0.75 - i * 0.95),
						Vector3(0.68, 0.56, 0.86), shade, Vector2(0.85, 0.88))
	elif kind == "container":
		var paint := MathX.rgb(0x1F5FA8)
		load.box(t, Vector3(0, FLOOR_Y + 1.32, mid), Vector3(2.3, 2.6, length - 0.3), paint)
		for i in int((length - 0.6) / 0.7):
			for side: float in [-1.0, 1.0]:
				load.box(t, Vector3(side * 1.16, FLOOR_Y + 1.32, z0 - 0.6 - i * 0.7), Vector3(0.06, 2.2, 0.3), paint.darkened(0.16))
		for side: float in [-0.55, 0.55]:
			load.box(t, Vector3(side, FLOOR_Y + 1.32, z1 + 0.13), Vector3(0.06, 2.3, 0.05), MathX.rgb(CHROME))
	elif kind == "flatbed":
		for j in 4:
			for k in 3:
				load.box(t, Vector3(-0.75 + j * 0.5, FLOOR_Y + 0.15 + k * 0.27, mid), Vector3(0.4, 0.2, length - 0.7),
					MathX.rgb(0x8A969C).darkened(0.08 * ((j + k) % 2)))
	_cargo = _part(load)
	parent.add_child(_cargo)


func _tail(parent: Node3D, z: float) -> void:
	var b := MeshBuilder.new()
	var t := Transform3D()
	b.box(t, Vector3(0, 0.72, z - 0.03), Vector3(2.3, 0.34, 0.12), MathX.rgb(DARK))
	b.box(t, Vector3(0, FLOOR_Y - 0.1, z - 0.06), Vector3(2.3, 0.36, 0.06), MathX.rgb(0xF2B60D))
	parent.add_child(_part(b))
	var lights := MeshBuilder.new()
	for side: float in [-1.0, 1.0]:
		lights.box(t, Vector3(side * 0.95, 0.74, z - 0.1), Vector3(0.36, 0.24, 0.06), Color.WHITE)
	parent.add_child(_part(lights, _brake_material))
	var motto := Label3D.new()
	motto.text = MOTTOES[spec.id]
	motto.font = UiKit.font(700)
	motto.font_size = 48
	motto.pixel_size = 0.0036
	motto.outline_size = 0
	motto.modulate = MathX.rgb(0x1B2427)
	motto.position = Vector3(0, FLOOR_Y - 0.1, z - 0.1)
	motto.rotation.y = PI
	motto.visibility_range_end = 60.0
	parent.add_child(motto)


func _build_trailer(body: String) -> void:
	trailer = Node3D.new()
	trailer.top_level = true
	_trailer_tilt = Node3D.new()
	trailer.add_child(_trailer_tilt)
	add_child(trailer)
	var b := MeshBuilder.new()
	var t := Transform3D()
	b.box(t, Vector3(0, 0.98, -5.0), Vector3(0.9, 0.32, 12.0), MathX.rgb(DARK))
	for side: float in [-1.0, 1.0]:
		b.box(t, Vector3(side * 0.7, 0.55, -2.6), Vector3(0.16, 1.0, 0.16), MathX.rgb(CHROME))
	_trailer_tilt.add_child(_part(b))
	_build_bed(_trailer_tilt, 1.0, -spec.trailer_back, body)
	for z: float in [-8.0, -9.2, -10.4]:
		_axle(_trailer_tilt, z, false)
	_tail(_trailer_tilt, -spec.trailer_back)


func show_cargo(visible_now: bool) -> void:
	_cargo.visible = visible_now


func show_interior(inside: bool) -> void:
	_cab.visible = not inside
	_dash.visible = inside


func update(p: TruckPhysics, night: float) -> void:
	position = Vector3(p.x, p.y, p.z)
	rotation = Vector3(-p.pitch, p.heading, p.bank)
	_apply_tip(_tilt, p.tip)
	_body.rotation.z = clampf(p.roll * 1.5, -0.2, 0.2) + sin(Time.get_ticks_msec() * 0.05) * 0.004 * (1.0 - p.rpm * 0.6)
	_body.rotation.x = clampf(p.squat * 1.6, -0.08, 0.1)
	for w in _wheels:
		w.rotation.x = p.wheel_angle
	for w in _front_wheels:
		w.rotation.y = -p.steer * 0.45
	_steering_wheel.rotation.z = p.steer * 2.2
	if trailer:
		var back := spec.hitch * cos(p.pitch)
		trailer.position = Vector3(p.x - sin(p.heading) * back, p.y - sin(p.pitch) * spec.hitch, p.z - cos(p.heading) * back)
		trailer.rotation = Vector3(-p.trailer_pitch, p.trailer_heading, p.trailer_bank)
		_apply_tip(_trailer_tilt, p.tip)
	_brake_material.albedo_color = MathX.rgb(0xFF2A18 if p.brake_input > 0.1 else (0x9A1A10 if night > 0.3 else 0x5A1510))
	_lamp_material.albedo_color = MathX.rgb(0xFFF1C9 if night > 0.25 else 0xD9DAD2)
	_headlight.visible = night > 0.25


func _apply_tip(node: Node3D, tip: float) -> void:
	var a := absf(tip)
	node.rotation.z = tip
	node.position = Vector3(-signf(tip) * PIVOT * (1.0 - cos(a)), PIVOT * sin(a), 0)


## World transform of the driver's eyes.
func eye_transform() -> Transform3D:
	return _body.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0.5, 2.78, 1.35))
