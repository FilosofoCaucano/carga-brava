extends SceneTree
## Opens the real game, visits a few spots and saves screenshots. Used for the README and to review changes.
## Usage: godot --path . --resolution 1280x720 --script tools/screenshots.gd -- <folder> [shot ...]

const SHOTS := {
	"home": {"truck": "troque", "road": 17, "at": 0.35, "screen": "home", "clock": 16.6},
	"town": {"truck": "turbo", "road": 3, "at": 0.45, "clock": 8.5},
	"square": {"truck": "turbo", "road": 1, "at": 0.1, "clock": 9.0},
	"evening": {"truck": "troque", "road": 9, "at": 0.5, "clock": 19.2},
	"cane": {"truck": "mula", "road": 8, "at": 0.3, "clock": 10.0, "job": "aceros"},
	"climb": {"truck": "troque", "road": 18, "at": 0.42, "clock": 15.5, "job": "cafe", "gas": 1.0},
	"dirt": {"truck": "turbo", "road": 19, "at": 0.5, "clock": 17.6, "gas": 1.0},
	"night": {"truck": "troque", "road": 7, "at": 0.3, "clock": 20.5, "gas": 1.0, "rain": 1.0},
	"cab": {"truck": "turbo", "road": 17, "at": 0.6, "clock": 9.0, "camera": 1, "gas": 1.0},
	"dock": {"truck": "mula", "yard": "saman", "clock": 11.0},
	"bridge": {"truck": "troque", "road": 24, "at": 0.3, "clock": 16.8, "gas": 1.0, "job": "muelle"},
	"vines": {"truck": "turbo", "road": 26, "at": 0.15, "clock": 9.5, "gas": 1.0},
	"mist": {"truck": "troque", "road": 28, "at": 0.55, "clock": 7.4, "gas": 1.0, "job": "muelle"},
	"lake": {"truck": "turbo", "road": 29, "at": 0.3, "clock": 10.5, "gas": 1.0},
	"old": {"truck": "turbo", "road": 32, "at": 0.45, "clock": 15.0, "gas": 1.0},
	"coast": {"truck": "mula", "road": 31, "at": 0.9, "clock": 17.2, "job": "muelle"},
	"port": {"truck": "mula", "road": 34, "at": 0.2, "clock": 9.0, "job": "muelle"},
	"quay": {"truck": "troque", "yard": "marea", "clock": 16.5},
	"map": {"truck": "turbo", "road": 3, "at": 0.45, "clock": 9.0, "screen": "map", "job": "cafe"},
	"shop": {"truck": "troque", "yard": "t1", "clock": 9.0, "screen": "shop"},
	"pause": {"truck": "turbo", "road": 3, "at": 0.45, "clock": 9.0, "screen": "pause"},
}

const SETTLE_MS := 1600

var game: Game


func _initialize() -> void:
	SaveGame.path = "user://screenshots-save.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))
	game = load("res://main.tscn").instantiate()
	game.save.language = "es"
	game.save.owned = TruckSpec.IDS.duplicate()
	root.add_child(game)
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if args else "user://"
	var t0 := Time.get_ticks_msec()
	while not game.world.complete:
		await process_frame
	print("World ready in %d ms, %d obstacles" % [Time.get_ticks_msec() - t0, game.world.obstacles.count])
	for shot: String in SHOTS:
		if args.size() > 1 and shot not in args.slice(1):
			continue
		await _shoot(shot, SHOTS[shot], folder)
	quit()


func _shoot(shot: String, d: Dictionary, folder: String) -> void:
	game.choose_truck(d.truck)
	var net := game.world.net
	if d.has("yard"):
		game._park_at(net.site(d.yard))
	else:
		var p := net.at(d.road, net.roads[d.road].length * d.at, 2.2)
		game.truck.place(p.x, p.z, p.heading)
	game.sky.clock = d.clock
	game.sky.raining = d.get("rain", 0.0) > 0.0
	game.sky.rain = d.get("rain", 0.0)
	game.set_camera(d.get("camera", 0))
	if d.has("job"):
		var from := net.site("saman" if d.job != "saman" else "aceros")
		game.accept_job(JobBoard.make(net, "sugar", from, net.site(d.job), game.truck.spec.capacity))
		game.load_cargo()
	game.play()
	game.hud._message_time = 0.0
	var key := InputEventAction.new()
	key.action = "gas"
	key.pressed = true
	key.strength = d.get("gas", 0.0)
	if key.strength > 0.0:
		Input.parse_input_event(key)
	var frames := 0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < SETTLE_MS:
		await process_frame
		frames += 1
	var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	key.pressed = false
	Input.parse_input_event(key)
	match d.get("screen", ""):
		"home": game.show_home()
		"map": game.open_map()
		"shop": game.open_shop()
		"pause": game.pause()
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(shot + ".png"))
	print("%-6s %3d fps  %4d draw calls  %6d triangles  %d km/h" % [shot, frames * 1000 / SETTLE_MS, calls, tris, game.truck.kmh()])
