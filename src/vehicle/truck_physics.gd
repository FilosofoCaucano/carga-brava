class_name TruckPhysics
extends RefCounted
## Arcade-but-honest truck dynamics on an analytic road surface.
##
## No engine rigid bodies: the state is integrated here at a fixed step, so it runs the same on every
## device and can be tested without a window. Models a six-speed box plus crawler gear, traction limit,
## slopes, brake fade, engine heat, lateral grip, body roll, rollover, jack-knifing and falls.

signal impact(strength: float, text_key: String)   ## Damage to apply to truck and cargo.
signal sound(kind: String, volume: float)
signal notice(text_key: String, warning: bool)
signal wrecked(kind: String)                       ## "rollover" or "ravine", after the animation.
signal stranded                                    ## Out of fuel and stopped.

const G := 9.8
const STEP := 1.0 / 90.0
const GEARS := [4.2, 7.5, 12.0, 17.5, 23.0, 34.0]  ## Top speed of each gear in m/s.
const BODY_RADIUS := 1.28

enum State { GO, ROLL, LOST, DRY }

# Controls, set by the player each frame.
var gas_input := 0.0
var brake_input := 0.0
var steer_input := 0.0
var low_gear := false

# Conditions, set by the game.
var spec: TruckSpec
var load_ratio := 0.0       ## Cargo mass over capacity.
var fragile := false
var condition := 100.0
var fuel := 1.0
var rain := 0.0

# Pose. Heading 0 looks towards +Z; x = -west.
var x := 0.0
var y := 0.0
var z := 0.0
var heading := 0.0
var pitch := 0.0
var bank := 0.0
var trailer_heading := 0.0
var trailer_pitch := 0.0
var trailer_bank := 0.0

# Motion.
var vx := 0.0
var vy := 0.0
var vz := 0.0
var speed := 0.0            ## Forward speed; negative in reverse.
var accel := 0.0
var steer := 0.0
var throttle := 0.0
var brake := 0.0
var gear := 0
var shift_timer := 0.0
var rpm := 0.0
var lateral := 0.0          ## Lateral acceleration.
var skid := 0.0
var slipping := false
var airborne := false
var wheel_angle := 0.0
var reversing := false
var reverse_ready := true   ## Stopped with the brake released: the next press goes backwards.

# Body.
var roll := 0.0
var roll_v := 0.0
var squat := 0.0
var squat_v := 0.0
var tip := 0.0              ## Whole-truck tilt when wheels lift.
var tip_v := 0.0
var shake := 0.0

# Temperatures, 0..1.
var brake_heat := 0.0
var engine_heat := 0.0
var overheated := false

var state := State.GO
var on := RoadHit.new()     ## What is under the centre of the truck.
var rolling_back := 0.0     ## Seconds sliding backwards on a climb.
var stuck_on_brake := 0.0
var safe_pose := Vector3.ZERO   ## Last good x, z, heading, used to recover.

var _terrain: Terrain
var _obstacles: ObstacleGrid
var _front := RoadHit.new()
var _back := RoadHit.new()
var _probe := RoadHit.new()
var _rest := 0.0
var _reverse_hold := 0.0
var _fall_from := 0.0
var _end_timer := 0.0
var _end_kind := ""
var _safe_timer := 0.0


func _init(terrain: Terrain, obstacles: ObstacleGrid, truck: TruckSpec) -> void:
	_terrain = terrain
	_obstacles = obstacles
	spec = truck


## Puts the truck at rest somewhere, keeping cargo, fuel and damage.
func place(px: float, pz: float, h: float, trailer_h := NAN) -> void:
	x = px
	z = pz
	heading = h
	trailer_heading = h if is_nan(trailer_h) else trailer_h
	y = _terrain.ground(x, z, on)
	pitch = 0.0
	bank = 0.0
	trailer_pitch = 0.0
	trailer_bank = 0.0
	vx = 0.0
	vy = 0.0
	vz = 0.0
	speed = 0.0
	accel = 0.0
	steer = 0.0
	throttle = 0.0
	brake = 0.0
	gear = 0
	shift_timer = 0.0
	lateral = 0.0
	skid = 0.0
	airborne = false
	roll = 0.0
	roll_v = 0.0
	squat = 0.0
	squat_v = 0.0
	tip = 0.0
	tip_v = 0.0
	shake = 0.0
	state = State.GO
	gas_input = 0.0
	brake_input = 0.0
	steer_input = 0.0
	reverse_ready = true
	_rest = 0.0
	_reverse_hold = 0.0
	_end_timer = 0.0
	_end_kind = ""
	safe_pose = Vector3(px, pz, h)


func step(dt: float) -> void:
	var sin_h := sin(heading)
	var cos_h := cos(heading)
	var out := state != State.GO
	var dry := fuel <= 0.0
	var health := 1.0 if condition >= 50.0 else 0.74 + 0.26 * condition / 50.0
	var power := lerpf(spec.power_empty, spec.power_full, load_ratio) * health * (0.4 if overheated else 1.0)
	if dry:
		power = 0.0
	var cg := lerpf(spec.cg_empty, spec.cg_full, load_ratio)
	var gas := 0.0 if out else gas_input
	var pedal := 0.4 if out else brake_input

	_follow_ground(dt, sin_h, cos_h, out)

	var u := vx * sin_h + vz * cos_h        # Forward speed.
	var w := -vx * cos_h + vz * sin_h       # Sideways speed.
	var v := absf(u)
	var contact := 0.0 if airborne else 1.0
	var surface := 0.56 if on.off_road else (0.7 if on.dirt else 0.84)
	var grip := surface * lerpf(1.0, 0.58 if on.dirt else 0.64, rain) * G * cos(bank)

	throttle += (gas - throttle) * minf(1.0, dt * (2.2 if gas > throttle else 6.0))
	brake += (pedal - brake) * minf(1.0, dt * (5.0 if pedal > brake else 9.0))
	_shift_gears(dt, u, dry)

	# Longitudinal forces.
	var slope := -G * sin(pitch)
	var climbing := pitch > 0.045
	var drive := 0.0
	if shift_timer <= 0.0:
		if low_gear:
			drive = throttle * power * minf(3.95, 27.0 / maxf(3.0, v)) * clampf((8.0 - u) * 1.4, 0.0, 1.0)
		else:
			drive = throttle * power * minf(2.15, 27.0 / maxf(3.0, v))
	slipping = drive > grip * 0.62 and contact > 0.0
	drive = minf(drive, grip * 0.62) * contact
	var drag := 0.08 + 0.0015 * u * u
	drag += 0.9 if on.off_road else (0.16 if on.dirt else 0.0)
	if throttle < 0.1:
		drag += 0.2 + clampf(-pitch * 3.0, 0.0, 0.35)
	if low_gear:
		drag += clampf((v - 7.2) * 1.5, 0.0, 2.7)      # Engine braking.
	if airborne:
		drag *= 0.1
	var fade := 1.0 if brake_heat < 0.6 else 1.0 - 0.86 * (brake_heat - 0.6) / 0.4

	_update_reverse(dt, u, v, gas, pedal, climbing, out)
	var braking := 0.0
	if reversing:
		if u > -2.4 and not dry:
			var push := 0.5 if climbing else minf(1.2 + maxf(0.0, slope), minf(grip * 0.62, 3.95 * power))
			drive -= push * contact
		elif u < -2.5:
			braking = minf(4.6, grip * 0.9) * contact
	else:
		braking = minf(5.4 * spec.brakes * brake * fade, grip * 0.9) * contact
	if u < -0.1 and gas > 0.1 and not climbing:
		braking = 3.0 * contact
	if reverse_ready and not reversing and u < -0.05 and gas < 0.1:
		braking = minf(4.6, grip * 0.9) * contact
	rolling_back = rolling_back + dt if u < -0.6 and climbing and not reverse_ready else 0.0
	if gas < 0.05 and pedal < 0.05 and v < 0.4 and not out and not reversing:
		braking = 3.4 * contact                        # Parking brake.
	if out:
		braking = 4.5 * contact
	var worked := 0.0 if reversing else 5.4 * brake * v * 0.003 * (1.0 + load_ratio * 0.25)
	brake_heat = clampf(brake_heat + dt * (worked - 0.012 - 0.022 * brake_heat), 0.0, 1.0)

	var before := u
	u += (drive + (0.0 if airborne else slope)) * dt
	var resist := (drag + braking) * dt
	u = 0.0 if absf(u) <= resist else u - signf(u) * resist
	accel += ((u - before) / dt - accel) * minf(1.0, dt * 10.0)

	# Steering: the angle available shrinks with speed so the default input stays controllable.
	steer += clampf((0.0 if out else steer_input) - steer, -dt * 2.8, dt * 2.8)
	var base := spec.front + spec.back
	var lock := minf(0.56, atan(base * minf(7.9, G * 1.15 / cg * 1.14) / maxf(1.0, u * u)))
	var yaw := -u * tan(steer * lock) / base * contact
	if absf(w) > 1.2:
		yaw *= 1.2 / absf(w)
	if spec.articulated and u < 0.0 and absf(MathX.wrap_angle(heading - trailer_heading)) > 1.12:
		u = 0.0
		yaw = 0.0
		if brake_input > 0.5:
			notice.emit("jackknife", false)
	heading += yaw * dt
	w += (u * yaw + (0.0 if airborne else G * sin(bank))) * dt

	# Tyres cancel the sideways speed up to the friction circle.
	var side_grip := maxf(0.8, sqrt(maxf(0.2, grip * grip - braking * braking))) * contact
	var fix := clampf(-w, -side_grip * dt, side_grip * dt)
	w += fix
	lateral += (fix / dt - lateral) * minf(1.0, dt * 14.0)
	skid = absf(w) + (1.2 if slipping else 0.0)

	_body(dt, cg, contact, out)

	sin_h = sin(heading)
	cos_h = cos(heading)
	vx = u * sin_h - w * cos_h
	vz = u * cos_h + w * sin_h
	x += vx * dt
	z += vz * dt
	speed = u
	wheel_angle = fmod(wheel_angle + u / 0.55 * dt, TAU)
	if spec.articulated:
		_trailer(dt, u, sin_h, cos_h)
	_collide()

	shake = maxf(0.0, shake - dt * 2.4)
	if on.off_road and v > 3.0 and not airborne:
		shake = maxf(shake, 0.13)
	elif on.dirt and on.pad == null and v > 4.0:
		shake = maxf(shake, 0.07)
	_engine(dt, v, power, out, dry)
	_bookkeeping(dt, v, out, dry)


func _follow_ground(dt: float, sin_h: float, cos_h: float, out: bool) -> void:
	var yf := _terrain.ground(x + sin_h * spec.front, z + cos_h * spec.front, _front)
	var yb := _terrain.ground(x - sin_h * spec.back, z - cos_h * spec.back, _back)
	var yl := _terrain.ground(x + cos_h * 1.1, z - sin_h * 1.1, _probe)
	var yr := _terrain.ground(x - cos_h * 1.1, z + sin_h * 1.1, _probe)
	_terrain.ground(x, z, on)
	var base := spec.front + spec.back
	var floor_y := (yf * spec.back + yb * spec.front) / base
	var want_pitch := atan((yf - yb) / base)
	var want_bank := atan((yl - yr) / 2.2)
	var k := minf(1.0, dt * 14.0)
	vy -= G * dt
	var next_y := y + vy * dt
	if floor_y >= next_y - 0.1:
		var climb := (floor_y - y) / dt
		if airborne:
			var hit := climb - vy
			if hit > 2.6:
				sound.emit("thud", minf(1.0, hit * 0.09))
				shake = minf(1.3, hit * 0.1)
				impact.emit(pow(hit - 2.0, 1.5) * 1.6, "hit")
			airborne = false
		y = floor_y
		vy = clampf(climb, -14.0, 14.0)
		pitch += (want_pitch - pitch) * k
		bank += (want_bank - bank) * k
		return
	y = next_y
	if next_y - floor_y > 0.5 and not airborne:
		airborne = true
		_fall_from = y
	if airborne:
		pitch -= dt * 0.25
		if _fall_from - y > 9.0 and not out:
			_wreck("ravine", 1.6)
	else:
		pitch += (want_pitch - pitch) * k * 0.5
		bank += (want_bank - bank) * k * 0.5


func _shift_gears(dt: float, u: float, dry: bool) -> void:
	shift_timer = maxf(0.0, shift_timer - dt)
	if low_gear:
		gear = 0
	elif u > GEARS[gear] * 0.97 and gear < 5:
		gear += 1
		shift_timer = 0.34
	elif gear > 0 and u < GEARS[gear - 1] * 0.72:
		gear -= 1
	var target := 0.0
	if not dry:
		target = clampf(absf(u) / (7.4 if low_gear else GEARS[gear]), 0.16, 1.15) * (0.8 if shift_timer > 0.0 else 1.0)
		if absf(u) < 2.0:
			target += throttle * 0.3
	rpm += (target - rpm) * minf(1.0, dt * 7.0)


## Brake doubles as reverse: release it at a standstill and press it again.
func _update_reverse(dt: float, u: float, v: float, gas: float, pedal: float, climbing: bool, out: bool) -> void:
	if u > 0.9 or gas > 0.1:
		reverse_ready = false
		_rest = 0.0
	elif pedal < 0.1 and v < 0.3:
		_rest += dt
		if _rest > 0.3:
			reverse_ready = true
	elif not reverse_ready:
		_rest = 0.0
	stuck_on_brake = stuck_on_brake + dt if pedal > 0.5 and v < 0.2 and not reverse_ready and not climbing else 0.0
	var wants := reverse_ready and pedal > 0.5 and u < 0.35 and not out
	_reverse_hold = _reverse_hold + dt if wants else 0.0
	reversing = _reverse_hold > 0.2 or (reverse_ready and u < -0.2 and pedal > 0.2 and not out)


func _body(dt: float, cg: float, contact: float, out: bool) -> void:
	var push := -lateral
	roll_v += (push * 1.35 - roll * 26.0 - roll_v * 5.2) * dt
	roll += roll_v * dt
	squat_v += (-accel - squat * 30.0 - squat_v * 5.5) * dt
	squat += squat_v * dt

	# Rollover: the truck pivots over its outer wheels (1.15 m from the centre).
	var side := signf(tip) if absf(tip) > 0.001 else signf(push)
	var a := absf(tip)
	var torque := (push * side * cg * cos(a) - G * 1.15 * cos(a) * contact + G * cg * sin(a)) / 5.2
	if airborne:
		torque = 0.5 if a > 0.02 else 0.0
	if out and a > 0.5:
		torque = maxf(torque, 3.0)
	tip_v += torque * side * dt
	tip += tip_v * dt
	if signf(tip) != side or (a < 0.001 and torque < 0.0):
		if absf(tip_v) > 0.35:
			sound.emit("thud", 0.35)
			shake = maxf(shake, 0.35)
			impact.emit(absf(tip_v) * 2.0, "")
		tip = 0.0
		tip_v = 0.0
	if a > 0.85 and not out:
		sound.emit("crash", 0.9)
		shake = 1.3
		_wreck("rollover", 1.9)
		impact.emit(26.0, "")
	if a > 1.5:
		tip = signf(tip) * 1.5
		tip_v = 0.0
	if fragile and not out:
		var harm := maxf(0.0, absf(lateral) - 4.7) * 3.0 + maxf(0.0, -accel - 4.2) * 4.0
		if harm > 0.3:
			impact.emit(harm * dt, "")


func _wreck(kind: String, seconds: float) -> void:
	state = State.ROLL
	_end_kind = kind
	_end_timer = seconds


func _trailer(dt: float, u: float, sin_h: float, cos_h: float) -> void:
	trailer_heading += u / spec.trailer_axle * sin(MathX.wrap_angle(heading - trailer_heading)) * dt
	var bend := MathX.wrap_angle(heading - trailer_heading)
	if absf(bend) > 1.3:
		trailer_heading = heading - signf(bend) * 1.3
	var st := sin(trailer_heading)
	var ct := cos(trailer_heading)
	var ax := x - sin_h * spec.hitch - st * spec.trailer_axle
	var az := z - cos_h * spec.hitch - ct * spec.trailer_axle
	var axle_y := _terrain.ground(ax, az, _probe)
	var yl := _terrain.ground(ax + ct * 1.1, az - st * 1.1, _probe)
	var yr := _terrain.ground(ax - ct * 1.1, az + st * 1.1, _probe)
	var hitch_y := y - sin(pitch) * spec.hitch
	var k := minf(1.0, dt * 14.0)
	trailer_pitch += (atan((hitch_y - axle_y) / spec.trailer_axle) - trailer_pitch) * k
	trailer_bank += (atan((yl - yr) / 2.2) - trailer_bank) * k


## Circles that cover the truck: Vector4(x, z, lever arm, 1 if it belongs to the trailer).
func body_circles() -> Array[Vector4]:
	var out: Array[Vector4] = []
	var s := sin(heading)
	var c := cos(heading)
	for a: float in ([3.2, 0.6] if spec.articulated else [3.1, 0.0, -3.1]):
		out.append(Vector4(x + s * a, z + c * a, a, 0.0))
	if spec.articulated:
		var st := sin(trailer_heading)
		var ct := cos(trailer_heading)
		var hx := x - s * spec.hitch
		var hz := z - c * spec.hitch
		for a: float in [2.6, 5.4, 8.2, 10.4]:
			out.append(Vector4(hx - st * a, hz - ct * a, -spec.hitch - a, 1.0))
	return out


func _collide() -> void:
	for body in body_circles():
		for o: Dictionary in _obstacles.around(body.x, body.y):
			var hit := ObstacleGrid.contact(o, body.x, body.y, BODY_RADIUS)
			if hit.z > 0.0:
				push_out(hit.x, hit.y, hit.z, body.z, body.w > 0.0, "hit" if o.r > 0.0 else "wall")
	for axle: Array in [[_front, 1.0], [_back, -1.0]]:
		var h: RoadHit = axle[0]
		if h.edge < 0 or h.pad != null:
			continue
		var side := signf(h.d)
		var rail := h.half_width + 1.75
		var reach := absf(h.d) + 1.12
		if _terrain.net.has_rail(h.index, int(side)) and reach > rail and absf(h.d) < rail + 1.6 and y > h.road_y - 1.0:
			push_out(cos(h.heading) * side, -sin(h.heading) * side, reach - rail, axle[1] * 2.4, false, "guardrail", 1.6)


func push_out(nx: float, nz: float, depth: float, lever: float, trailer: bool, text_key: String, harm := 2.0) -> void:
	x += nx * depth
	z += nz * depth
	if trailer:
		trailer_heading += (cos(trailer_heading) * nx - sin(trailer_heading) * nz) * -depth * 0.06
	else:
		heading += (cos(heading) * nx - sin(heading) * nz) * depth * lever * 0.035
	var into := -(vx * nx + vz * nz)
	if into <= 0.0:
		return
	vx += nx * into * 1.15
	vz += nz * into * 1.15
	if into > 0.9:
		sound.emit("crash", minf(0.8, into * 0.1))
		impact.emit(pow(into, 1.3) * harm, text_key if into > 2.2 else "")


func _engine(dt: float, v: float, power: float, out: bool, dry: bool) -> void:
	var labour := maxf(0.0, 7.0 - v) / 7.0 * (0.45 if low_gear else 1.6)
	var idle := v < 0.5 and throttle < 0.15
	var cooling := 0.005 + 9e-4 * v + (0.01 if throttle < 0.1 else 0.0) + (0.06 if idle else 0.0)
	engine_heat += dt * (throttle * 0.0118 * (1.0 + labour) / (power * 0.55 + 0.45) - cooling * engine_heat)
	engine_heat = clampf(engine_heat, 0.0, 1.0)
	if engine_heat >= 1.0 and not overheated:
		overheated = true
		sound.emit("steam", 0.4)
		notice.emit("overheated", true)
	elif overheated and engine_heat < 0.55:
		overheated = false
		notice.emit("engine_ok", false)
	if not out and not dry:
		fuel = maxf(0.0, fuel - dt * (95e-5 * throttle + 2e-5))


func _bookkeeping(dt: float, v: float, out: bool, dry: bool) -> void:
	if dry and v < 0.3 and not out:
		state = State.DRY
		stranded.emit()
	_safe_timer += dt
	if _safe_timer > 1.5 and not out and not airborne and not on.off_road \
			and absf(on.d) < on.half_width - 0.5 and absf(tip) < 0.05:
		_safe_timer = 0.0
		safe_pose = Vector3(x, z, heading)
	if _end_timer > 0.0:
		_end_timer -= dt
		if _end_timer <= 0.0:
			wrecked.emit(_end_kind)


## How close the truck is to tipping over, 0..1.
func rollover_risk() -> float:
	var cg := lerpf(spec.cg_empty, spec.cg_full, load_ratio)
	return clampf(maxf(absf(tip) * 5.0, (absf(lateral) * cg / (G * 1.15) - 0.74) * 1.9), 0.0, 1.0)


## True when the rear end is lined up with the loading dock of a yard.
func is_docked(s: Site) -> bool:
	var h := trailer_heading if spec.articulated else heading
	var bx := x - sin(heading) * spec.rear_bumper
	var bz := z - cos(heading) * spec.rear_bumper
	if spec.articulated:
		bx = x - sin(heading) * spec.hitch - sin(h) * spec.trailer_back
		bz = z - cos(heading) * spec.hitch - cos(h) * spec.trailer_back
	var dx := bx - s.road_x
	var dz := bz - s.road_z
	var along := dx * sin(s.heading) + dz * cos(s.heading)
	var depth := dx * s.out_x + dz * s.out_z
	return absf(MathX.wrap_angle(h - s.inward - PI)) < 0.24 and absf(along) < 2.6 and depth > s.dock - 5.5


func kmh() -> int:
	return roundi(absf(speed) * 3.6)
