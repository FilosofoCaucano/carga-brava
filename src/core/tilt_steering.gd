class_name TiltSteering
extends RefCounted
## Steers by turning the phone like a wheel. Only gravity along the screen matters, so it works the
## same with the phone upright or lying back on the lap.

const DEAD_ZONE := 2.5        ## Degrees that count as holding it straight.
const FULL_LOCK := 32.0       ## Degrees for the wheel at its limit.
const SMOOTHING := 12.0

var _value := 0.0
var _flipped := false


static func available() -> bool:
	return OS.has_feature("mobile") and not OS.has_feature("web")


func start() -> void:
	_value = 0.0


func read(dt: float) -> float:
	return follow(Input.get_accelerometer(), dt)


## Android does not report half turns, from one landscape side to the other, so Godot keeps the axes of
## the first side. Gravity then seems to point up: that is the sign to swap left and right.
func follow(g: Vector3, dt: float) -> float:
	if absf(g.y) > 2.5:          # Lying flat it says nothing: keep the last answer.
		_flipped = g.y > 0.0
	_value = lerpf(_value, from_gravity(Vector3(-g.x, g.y, g.z) if _flipped else g), minf(1.0, dt * SMOOTHING))
	return _value


## Gravity in screen axes (x to the right) to a steering value between -1 and 1.
static func from_gravity(g: Vector3) -> float:
	if g.length() < 3.0:          # No sensor, or falling.
		return 0.0
	var degrees := rad_to_deg(atan2(g.x, Vector2(g.y, g.z).length()))
	var turn := (absf(degrees) - DEAD_ZONE) / (FULL_LOCK - DEAD_ZONE)
	return signf(degrees) * pow(clampf(turn, 0.0, 1.0), 1.2)
