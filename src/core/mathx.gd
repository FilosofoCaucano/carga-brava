class_name MathX
extends RefCounted
## Small math helpers shared by the simulation and the world builder.


## Smoothstep with clamped input: 0 at t<=0, 1 at t>=1.
static func ease01(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Wraps an angle to [-PI, PI].
static func wrap_angle(a: float) -> float:
	return wrapf(a, -PI, PI)


## Colour from a 0xRRGGBB integer.
static func rgb(hex: int) -> Color:
	return Color.from_rgba8((hex >> 16) & 255, (hex >> 8) & 255, hex & 255)
