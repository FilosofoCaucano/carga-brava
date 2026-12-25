extends TestCase
## Radio and tilt steering.

const G := 9.8


func _tilted(degrees: float, lean := 40.0) -> float:
	var a := deg_to_rad(degrees)
	var b := deg_to_rad(lean)
	return TiltSteering.from_gravity(Vector3(sin(a), -cos(a) * cos(b), -cos(a) * sin(b)) * G)


func test_tilt_steering() -> void:
	near(_tilted(0.0), 0.0, 0.001, "level")
	near(_tilted(1.5), 0.0, 0.001, "a small tremble does not steer")
	check(_tilted(15.0) > 0.2 and _tilted(15.0) < 0.6, "half turn, got %.2f" % _tilted(15.0))
	near(_tilted(-15.0), -_tilted(15.0), 0.001, "same to both sides")
	near(_tilted(40.0), 1.0, 0.001, "full lock")
	near(_tilted(15.0, 5.0), _tilted(15.0, 75.0), 0.001, "it does not matter how much the phone leans back")
	near(TiltSteering.from_gravity(Vector3.ZERO), 0.0, 0.001, "without a sensor it goes straight")
	check(not TiltSteering.available(), "only offered on phones")


func test_turning_the_phone_round() -> void:
	var tilt := TiltSteering.new()
	var g := Vector3(3.35, -7.0, -6.0)
	var steady := func(v: Vector3) -> float:
		for _i in 60:
			tilt.follow(v, 1.0 / 60.0)
		return tilt.follow(v, 1.0 / 60.0)
	var right: float = steady.call(g)
	check(right > 0.3, "turns right")
	near(steady.call(Vector3(-g.x, -g.y, g.z)), right, 0.01, "still right with the phone on its other side")
	near(steady.call(Vector3(-g.x, -1.0, -9.0)), right, 0.1, "flat, it remembers the side")
	near(steady.call(Vector3(g.x, g.y, g.z)), right, 0.01, "and back")


func test_radio_stations() -> void:
	var radio := Radio.new()
	check(radio.title() == "", "starts off")
	for i in Radio.STATIONS.size():
		radio.tune(i + 1)
		check(Radio.STATIONS[i].name in radio.title(), "shows the name of station %d" % i)
		var song: AudioStream = load(Radio.FOLDER + Radio.STATIONS[i].song + ".ogg")
		check(song != null and song.get_length() > 60.0, "station %d has a song of more than a minute" % i)
	radio.tune(99)
	check(radio.station == Radio.STATIONS.size(), "an old save cannot break it")
	radio.free()
