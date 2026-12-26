class_name CameraRig
extends Camera3D
## Chase, cab and aerial cameras, plus a slow orbit for the menus.

enum View { CHASE, CAB, AERIAL }

var view := View.CHASE
var orbit := false:            ## Menu mode.
	set(on):
		if on and not orbit:
			_orbit_from = Time.get_ticks_msec()
		orbit = on

var _terrain: Terrain
var _hit := RoadHit.new()
var _heading := 0.0
var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _snap := true
var _peek := 0.0               ## Keeps the aerial view for a moment while reversing into a dock.
var _held := Vector3.INF       ## Camera spot while the truck falls or rolls.
var _orbit_from := 0
var _under := false            ## The truck is inside a tunnel.


func setup(terrain: Terrain) -> void:
	_terrain = terrain
	near = 0.15
	far = 4200.0
	current = true


func snap() -> void:
	_snap = true


func follow(dt: float, p: TruckPhysics, model: TruckModel) -> void:
	var fwd := Vector3(sin(p.heading), 0, cos(p.heading))
	var at := Vector3(p.x, p.y, p.z)
	var long := p.spec.articulated
	var mode := view
	var under := p.on.edge >= 0 and _terrain.net.in_tunnel(p.on.index)
	if under != _under:
		_under = under
		_snap = _snap or view == View.AERIAL
	if orbit:
		model.show_interior(false)
		_orbit(at, fwd, p.heading, long)
		return
	if mode == View.CHASE and _near_dock(p, fwd, long):
		_peek = 2.5 if p.speed < -0.3 else maxf(_peek, 0.8)
	_peek = maxf(0.0, _peek - dt)
	if mode == View.CHASE and _peek > 0.0:
		mode = View.AERIAL
	if _under and mode == View.AERIAL:
		mode = View.CHASE     # From above, only the mountain would be seen.
	model.show_interior(mode == View.CAB)
	var fast := maxf(0.0, p.speed)
	var ending := p.state == TruckPhysics.State.ROLL or p.state == TruckPhysics.State.LOST
	var want := MathX.wrap_angle(p.heading - p.trailer_heading) * 0.35 if long and p.speed > -0.5 else 0.0
	if _snap:
		_heading = p.heading
	elif not ending:
		_heading += MathX.wrap_angle(p.heading - want - _heading) * minf(1.0, dt * 3.0)
	match mode:
		View.CAB:
			var eye := model.eye_transform()
			eye.basis = eye.basis * Basis(Vector3.UP, -p.steer * 0.12)
			global_transform = eye.orthonormalized()
			fov = 64.0
			_snap = true
		View.AERIAL:
			var back := 15.0 + (6.0 if long else 0.0)
			var goal := at - fwd * back + Vector3(0, 40.0 if long else 28.0, 0)
			_pos = goal if _snap else _pos.lerp(goal, minf(1.0, dt * 7.0))
			look_at_from_position(_pos, at - fwd * (back - 17.0), Vector3.UP)
			fov = 46.0
			_snap = false
		_:
			_chase(dt, p, at, fwd, fast, long, ending)


func _chase(dt: float, p: TruckPhysics, at: Vector3, fwd: Vector3, fast: float, long: bool, ending: bool) -> void:
	var back := (23.5 if long else 11.4) + fast * 0.1 + p.accel * 0.3
	var lift := 4.7 if _under else (8.8 if long else 4.9)
	var dir := Vector3(sin(_heading), 0, cos(_heading))
	var goal := at - dir * back + Vector3(0, lift - sin(p.pitch) * back * (0.5 if p.pitch > 0.0 else 0.85), 0)
	var falling := ending or p.airborne
	if falling:
		if _held == Vector3.INF:
			_held = _pos
		goal = _held + Vector3(0, 1.5, 0)
	else:
		_held = Vector3.INF
	_pos = goal if _snap else _pos.lerp(goal, minf(1.0, dt * 9.0))
	_pos = _keep_out_of_the_ground(_pos)
	var focus := at + Vector3(0, 1.0, 0)
	if not falling:
		focus = at + fwd * 7.0 + Vector3(0, 1.9 + sin(p.pitch) * (3.0 if p.pitch > 0.0 else 7.0), 0)
	_look = focus if _snap else _look.lerp(focus, minf(1.0, dt * 8.0))
	_snap = false
	var jolt := p.shake * 0.35
	var from := _pos + Vector3(randf() - 0.5, randf() - 0.5, 0) * jolt
	look_at_from_position(from, _look, Vector3.UP)
	rotate_object_local(Vector3.BACK, clampf(p.lateral * 0.0045, -0.04, 0.04))
	fov = lerpf(fov, 56.0 + fast * 0.6, minf(1.0, dt * 3.0))


## Above the ground or, in a tunnel, between its walls and under its lamps.
func _keep_out_of_the_ground(at: Vector3) -> Vector3:
	var floor_y := _terrain.ground(at.x, at.z, _hit)
	if _hit.edge < 0 or not _terrain.net.in_tunnel(_hit.index):
		return Vector3(at.x, maxf(at.y, floor_y + 1.7), at.z)
	var beyond := _hit.d - clampf(_hit.d, -_hit.half_width, _hit.half_width)
	return Vector3(at.x + cos(_hit.heading) * beyond, clampf(at.y, _hit.road_y + 1.7, _hit.road_y + 6.4),
		at.z - sin(_hit.heading) * beyond)


func _orbit(at: Vector3, fwd: Vector3, heading: float, long: bool) -> void:
	var a := heading + 2.35 + sin((Time.get_ticks_msec() - _orbit_from) * 22e-5) * 0.35
	var r := 19.0 if long else 12.5
	if _under:
		a = heading + PI - 0.22
	var mid := at - (fwd * 5.0 if long else Vector3.ZERO)
	var from := mid + Vector3(sin(a) * r, 6.0 if long else 4.2, cos(a) * r)
	from = _keep_out_of_the_ground(from)
	look_at_from_position(from, mid + Vector3(0, 1.8, 0), Vector3.UP)
	fov = 50.0
	_snap = true


func _near_dock(p: TruckPhysics, fwd: Vector3, long: bool) -> bool:
	var s := p.on.pad
	if s == null:
		return false
	var m := 23.0 if long else 11.5
	var dx := p.x - fwd.x * m - s.road_x
	var dz := p.z - fwd.z * m - s.road_z
	return dx * s.out_x + dz * s.out_z > s.dock - 1.5 and absf(dx * sin(s.heading) + dz * cos(s.heading)) < 17.0
