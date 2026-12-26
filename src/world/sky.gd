class_name DaySky
extends Node3D
## Sun, sky, fog and rain. A full day lasts 20 minutes.

signal rain_started

const DAY_SECONDS := 1200.0
const SUN_GAIN := 0.62
const AMBIENT_GAIN := 0.42
## The renderer adds the sunlight after the fog, so the fog leaves this much room for it. Without it, the hills in the
## distance would be brighter than the sky.
const SUN_OVER_FOG := Color(0.15, 0.195, 0.1)
## hour, sky top, horizon, sunlight, sun energy, ambient energy
const KEYS := [
	[0.0, 0x0A1330, 0x1E2D52, 0x9DB8FF, 0.3, 0.8], [4.8, 0x0D1730, 0x2B3654, 0x9DB8FF, 0.3, 0.8],
	[6.0, 0x5D7FB4, 0xF3C49A, 0xFFB978, 0.7, 0.6], [7.6, 0x5FA0D2, 0xDFE6DC, 0xFFE3BD, 1.15, 0.8],
	[12.0, 0x4F9AD4, 0xCFE3E6, 0xFFF4DD, 1.3, 0.9], [16.0, 0x5FA0D0, 0xDDE2D2, 0xFFE6C0, 1.2, 0.82],
	[17.7, 0x5A76AE, 0xF4B988, 0xFFA05E, 0.9, 0.65], [18.9, 0x1D2A4E, 0x5E5570, 0x9DB8FF, 0.3, 0.7],
	[20.0, 0x0A1330, 0x1E2D52, 0x9DB8FF, 0.3, 0.8], [24.0, 0x0A1330, 0x1E2D52, 0x9DB8FF, 0.3, 0.8],
]

var clock := 8.0
var night := 0.0
var rain := 0.0
var sheltered := false        ## Inside a tunnel no drops fall.
var raining := false

var _sun := DirectionalLight3D.new()
var _disc := DirectionalLight3D.new()     ## The sun, or the moon, that is seen in the sky. It lights nothing.
var _env := Environment.new()
var _material := ProceduralSkyMaterial.new()
var _drops := CPUParticles3D.new()
var _until_change := 160.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_until_change = _rng.randf_range(90.0, 260.0)
	var sky := Sky.new()
	_material.sun_curve = 0.06
	_material.sky_curve = 0.12
	_material.ground_curve = 0.05
	sky.sky_material = _material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_sky_affect = 0.0
	_env.fog_depth_curve = 1.4
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var holder := WorldEnvironment.new()
	holder.environment = _env
	add_child(holder)
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 70.0
	_sun.shadow_blur = 0.6
	_sun.shadow_opacity = 0.75
	_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(_sun)
	_disc.sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
	add_child(_disc)
	_drops.amount = 420
	_drops.lifetime = 0.55
	_drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drops.emission_box_extents = Vector3(18, 1, 18)
	_drops.direction = Vector3.DOWN
	_drops.spread = 1.5
	_drops.gravity = Vector3.ZERO
	_drops.initial_velocity_min = 26.0
	_drops.initial_velocity_max = 30.0
	_drops.local_coords = false
	var drop := BoxMesh.new()
	drop.size = Vector3(0.015, 0.7, 0.015)
	var water := StandardMaterial3D.new()
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.82, 0.9, 0.95, 0.4)
	drop.material = water
	_drops.mesh = drop
	_drops.emitting = false
	add_child(_drops)


func advance(dt: float) -> void:
	clock = fmod(clock + dt * 24.0 / DAY_SECONDS, 24.0)
	_until_change -= dt
	if _until_change <= 0.0:
		raining = not raining
		_until_change = _rng.randf_range(70.0, 130.0) if raining else _rng.randf_range(200.0, 460.0)
		if raining:
			rain_started.emit()
	rain += ((1.0 if raining else 0.0) - rain) * minf(1.0, dt * 0.35)


func clear_weather() -> void:
	raining = false
	rain = 0.0
	_until_change = _rng.randf_range(200.0, 460.0)


## `focus` is the truck; `eye` is the camera, which the rain follows.
func paint(focus: Vector3, eye: Vector3) -> void:
	var i := 0
	while i < KEYS.size() - 2 and KEYS[i + 1][0] <= clock:
		i += 1
	var a: Array = KEYS[i]
	var b: Array = KEYS[i + 1]
	var f: float = (clock - a[0]) / (b[0] - a[0])
	night = MathX.ease01(((6.4 - clock) if clock < 12.0 else (clock - 17.8)) / 0.9)
	var wet := rain * 0.75
	var light := 1.0 - night * 0.85
	var top := MathX.rgb(a[1]).lerp(MathX.rgb(b[1]), f).lerp(Color(0.42, 0.47, 0.5) * light, wet)
	var horizon := MathX.rgb(a[2]).lerp(MathX.rgb(b[2]), f).lerp(Color(0.56, 0.61, 0.63) * light, wet)
	_material.sky_top_color = top
	_material.sky_horizon_color = horizon
	_material.ground_horizon_color = horizon
	_material.ground_bottom_color = horizon.darkened(0.2)
	# Mountain mist, thicker at dawn and dusk.
	var high := MathX.ease01((focus.y - 150.0) / 80.0)
	var mist := 0.18 + 0.5 * MathX.ease01(1.0 - absf(clock - 6.5) / 2.2) + 0.4 * MathX.ease01(1.0 - absf(clock - 18.6) / 1.8)
	if focus.x > 210.0:      # The cloud forest on the way to the Pacific is never quite clear.
		high = MathX.ease01((focus.y - 22.0) / 35.0) * (1.0 - 0.55 * MathX.ease01((focus.y - 92.0) / 14.0))
		mist += 0.24
	var haze := maxf(rain * 0.55, high * mist)
	_env.fog_depth_begin = lerpf(150.0, 18.0, haze)
	_env.fog_depth_end = lerpf(1500.0, 260.0, haze)
	_env.fog_density = 0.8
	_env.ambient_light_color = top.lerp(horizon, 0.6).lerp(Color.WHITE, 0.35)
	_env.ambient_light_energy = lerpf(a[5], b[5], f) * AMBIENT_GAIN
	_sun.light_color = MathX.rgb(a[3]).lerp(MathX.rgb(b[3]), f)
	_sun.light_energy = lerpf(a[4], b[4], f) * SUN_GAIN * (1.0 - wet * 0.6)
	var room := SUN_OVER_FOG * _sun.light_energy
	_env.fog_light_color = Color(maxf(horizon.r - room.r, 0.0), maxf(horizon.g - room.g, 0.0), maxf(horizon.b - room.b, 0.0))
	var u := (clock - 6.0) / 12.0 * PI
	var from := Vector3(-cos(u) * 0.9, 0.8 if night > 0.5 else maxf(0.16, sin(u)), -0.35).normalized()
	_sun.look_at_from_position(focus + from * 60.0, focus)
	_disc.look_at_from_position(focus + from * 60.0, focus)
	_disc.light_color = _sun.light_color.lerp(Color.WHITE, 0.35).lerp(horizon, rain)
	_disc.light_energy = lerpf(1.6, 1.0, rain)
	var shown := MathX.ease01(absf(night - 0.5) * 5.0)     # It shrinks away while the sun gives its place to the moon.
	_disc.light_angular_distance = lerpf(1.5, 1.0, night) * shown
	_material.sun_angle_max = 16.0 * shown
	_drops.emitting = rain > 0.05 and not sheltered
	_drops.position = eye + Vector3(0, 9, 0)
