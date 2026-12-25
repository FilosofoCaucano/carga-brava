class_name Radio
extends Node
## The truck's radio. The songs are original and come from tools/music.py.

const STATIONS: Array[Dictionary] = [
	{"name": "Radio Cañaveral 94.1", "genre": "genre_cumbia", "file": "res://assets/music/cumbia.ogg"},
	{"name": "La Voz de la Montaña 101.3", "genre": "genre_bambuco", "file": "res://assets/music/bambuco.ogg"},
	{"name": "Marea Estéreo 107.9", "genre": "genre_currulao", "file": "res://assets/music/currulao.ogg"},
]
const VOLUME_DB := -11.0       ## Under the engine, like a real cab.

var station := 0               ## 0 = off.

var _player := AudioStreamPlayer.new()
var _spots := {}               ## Where each song was, to come back to the same place.


func _ready() -> void:
	_player.volume_db = VOLUME_DB
	add_child(_player)


func title() -> String:
	return "" if station == 0 else "%s · %s" % [STATIONS[station - 1].name, tr(STATIONS[station - 1].genre)]


func tune(number: int) -> void:
	pause()
	station = clampi(number, 0, STATIONS.size())


func pause() -> void:
	if _player.playing:
		_spots[station] = _player.get_playback_position()
		_player.stop()


func resume() -> void:
	if station == 0 or _player.playing:
		return
	var song: AudioStream = load(STATIONS[station - 1].file)
	if song is AudioStreamOggVorbis:
		song.loop = true
	_player.stream = song
	_player.play(_spots.get(station, 0.0))


func is_playing() -> bool:
	return _player.playing
