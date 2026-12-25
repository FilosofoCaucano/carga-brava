class_name SoundBoard
extends Node
## Every sound is synthesised by the game, so the project ships without audio files.

const RATE := 22050
const SLICE := 4               ## Milliseconds of synthesis per frame: it happens with the menu on screen.

var enabled := true

var _loops := {}
var _shots := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _rng := RandomNumberGenerator.new()
var _slice_end := 0


func _ready() -> void:
	for _i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


## Makes the sounds a bit in every frame, the ones of the truck first. Until its turn comes, a sound is just silent.
func prepare() -> void:
	_rng.seed = 5
	_loop("engine", await _wave(1.0, _engine))
	_loop("road", await _noise(1.5, 0.06, 0.0))
	_loop("skid", await _noise(1.0, 0.55, 0.35))
	_loop("rain", await _noise(1.5, 0.8, 0.2))
	_shots["crash"] = await _burst(0.6, 0.35)
	_shots["thud"] = await _burst(0.35, 0.05)
	_shots["steam"] = await _burst(1.2, 0.95)
	_shots["air"] = await _burst(0.35, 0.95)
	_shots["click"] = await _tones([700.0], 0.06, 0.25)
	_shots["cash"] = await _tones([392.0, 523.0, 659.0, 784.0], 0.55, 0.3, 0.09)
	_shots["fuel"] = await _tones([330.0, 440.0], 0.4, 0.3, 0.12)
	_shots["car_horn"] = await _tones([392.0, 494.0], 0.35, 0.25)
	for id: String in TruckSpec.IDS:
		_shots["horn_" + id] = await _tones(TruckSpec.of(id).horn, 0.75, 0.5)


func play(id: String, volume := 1.0) -> void:
	if not enabled or not _shots.has(id) or volume <= 0.01:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _shots[id]
	p.volume_db = linear_to_db(clampf(volume, 0.0, 1.0))
	p.pitch_scale = _rng.randf_range(0.94, 1.06) if id in ["crash", "thud"] else 1.0
	p.play()


func silence() -> void:
	for id: String in _loops:
		_loops[id].volume_db = -80.0


func drive(p: TruckPhysics, rain: float) -> void:
	if not enabled:
		silence()
		return
	var running := p.fuel > 0.0
	_set_loop("engine", (0.16 + 0.34 * p.throttle) if running else 0.0, (0.55 + p.rpm * 1.15) * p.spec.engine_pitch)
	var v := absf(p.speed)
	_set_loop("road", 0.0 if p.airborne else minf(0.5, v / 26.0 * (0.75 if p.on.dirt else 0.4)), 0.7 + v / 40.0)
	_set_loop("skid", 0.0 if p.airborne else clampf((p.skid - 1.0) * 0.12, 0.0, 0.4), 1.0)
	_set_loop("rain", rain * 0.25, 1.0)


func _set_loop(id: String, volume: float, pitch: float) -> void:
	if not _loops.has(id):
		return
	var p: AudioStreamPlayer = _loops[id]
	p.volume_db = linear_to_db(maxf(volume, 0.0001))
	p.pitch_scale = clampf(pitch, 0.1, 4.0)


func _loop(id: String, stream: AudioStreamWAV) -> void:
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = stream.data.size() / 2
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = -80.0
	add_child(p)
	p.play()
	_loops[id] = p


func _wave(seconds: float, f: Callable) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(f.call(float(i) / RATE), -1.0, 1.0) * 32000.0))
		if i % 256 == 0 and Time.get_ticks_msec() >= _slice_end:
			await get_tree().process_frame
			_slice_end = Time.get_ticks_msec() + SLICE
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = RATE
	out.data = data
	return out


## Diesel idle: uneven combustion pulses. Whole number of cycles per second, so the loop is seamless.
func _engine(t: float) -> float:
	var v := 0.0
	for h in 7:
		v += sin(TAU * 40.0 * (h + 1) * t + h * 0.7) / (h + 1.4)
	var pulse := 0.65 + 0.35 * sin(TAU * 20.0 * t) + 0.12 * sin(TAU * 10.0 * t)
	return v * pulse * 0.5


## Noise through a one-pole low-pass; `bright` 0..1 opens it. `thin` removes the lows.
func _noise(seconds: float, bright: float, thin: float) -> AudioStreamWAV:
	var low := [0.0, 0.0]
	return await _wave(seconds, func(_t: float) -> float:
		var x := _rng.randf() * 2.0 - 1.0
		low[0] += (x - low[0]) * bright
		low[1] += (low[0] - low[1]) * thin * 0.3
		return (low[0] - low[1]) * (0.5 + (1.0 - bright) * 2.2))


func _burst(seconds: float, bright: float) -> AudioStreamWAV:
	var low := [0.0]
	return await _wave(seconds, func(t: float) -> float:
		low[0] += (_rng.randf() * 2.0 - 1.0 - low[0]) * bright
		return low[0] * pow(1.0 - t / seconds, 2.5) * (0.8 + (1.0 - bright) * 2.4))


func _tones(freqs: Array, seconds: float, volume: float, stagger := 0.0) -> AudioStreamWAV:
	return await _wave(seconds, func(t: float) -> float:
		var v := 0.0
		for i in freqs.size():
			var local := t - i * stagger
			if local < 0.0:
				continue
			var wave := sin(TAU * freqs[i] * local) + 0.35 * sin(TAU * freqs[i] * 2.0 * local)
			v += wave * minf(1.0, local * 60.0) * minf(1.0, (seconds - t) * 12.0) * (exp(-local * 5.0) if stagger > 0.0 else 1.0)
		return v * volume / sqrt(freqs.size()))
