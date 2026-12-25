class_name Radio
extends Node
## The truck's radio. The songs are original and come from tools/music.py.

const STATIONS: Array[Dictionary] = [
	{"name": "Radio Cañaveral 94.1", "genre": "genre_cumbia", "song": "cumbia"},
	{"name": "La Voz de la Montaña 101.3", "genre": "genre_bambuco", "song": "bambuco"},
	{"name": "Marea Estéreo 107.9", "genre": "genre_currulao", "song": "currulao"},
]
const FOLDER := "res://assets/music/"
const VOLUME_DB := -11.0       ## Under the engine, like a real cab.

var station := 0               ## 0 = off.

var _player := AudioStreamPlayer.new()
var _spots := {}               ## Where each song was, to come back to the same place.
var _on_page := false          ## The browser is playing it.


func _ready() -> void:
	_player.volume_db = VOLUME_DB
	add_child(_player)


func title() -> String:
	return "" if station == 0 else "%s · %s" % [STATIONS[station - 1].name, tr(STATIONS[station - 1].genre)]


func tune(number: int) -> void:
	pause()
	station = clampi(number, 0, STATIONS.size())


func pause() -> void:
	if _on_page:
		_on_page = false
		WebPage.pause_song()
	if _player.playing:
		_spots[station] = _player.get_playback_position()
		_player.stop()


func resume() -> void:
	if station == 0 or is_playing():
		return
	var id: String = STATIONS[station - 1].song
	if WebPage.is_open():
		_on_page = true
		WebPage.play_song(id, db_to_linear(VOLUME_DB))
		return
	var song := load(FOLDER + id + ".ogg") as AudioStream
	if song == null:
		return
	song.set("loop", true)
	_player.stream = song
	_player.play(_spots.get(station, 0.0))


func is_playing() -> bool:
	return _on_page or _player.playing
