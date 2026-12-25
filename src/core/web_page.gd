class_name WebPage
extends RefCounted
## The page around the game in the browser (web/shell.html). Everywhere else these calls do nothing.

static var _page: JavaScriptObject = JavaScriptBridge.get_interface("gamePage") if OS.has_feature("web") else null


static func is_open() -> bool:
	return _page != null


## Moves the loading bar of the page while the world is built.
static func building(ratio: float) -> void:
	if _page:
		_page.building(ratio)


## The first picture is on screen: the page can take its cover away.
static func ready() -> void:
	if _page:
		_page.ready()


## The browser plays the songs by itself, so they are not part of the first download.
static func play_song(file: String, volume: float) -> void:
	if _page:
		_page.playSong(file, volume)


static func pause_song() -> void:
	if _page:
		_page.pauseSong()
