extends SceneTree
## Opens the real game, visits a few spots and saves screenshots. Used for the README and to review changes.
## Usage: godot --path . --resolution 1280x720 --script tools/screenshots.gd -- <folder> [shot ...]
## Only one region is open at a time: the one of the first shot in the list.

const SHOTS := {
	"home": {"truck": "troque", "road": 17, "at": 0.35, "screen": "home", "clock": 16.6},
	"town": {"truck": "turbo", "road": 3, "at": 0.45, "clock": 8.5},
	"square": {"truck": "turbo", "road": 1, "at": 0.16, "clock": 9.0, "cam": [-9.0, 8.0, 0.0], "look": [14.0, 1.4, 0.0], "fov": 64.0},
	"evening": {"truck": "troque", "road": 10, "at": 0.2, "clock": 19.1, "cam": [-9.0, 7.0, 6.0], "look": [9.0, 2.4, -7.0], "fov": 62.0},
	"chiva": {"truck": "turbo", "road": 1, "at": 0.1, "clock": 8.4, "chiva": true, "cam": [-7.6, 2.7, 8.6]},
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
	"mouth": {"truck": "troque", "road": 48, "at": 0.17, "clock": 10.0, "gas": 1.0, "job": "aceros"},
	"tunnel": {"truck": "mula", "road": 48, "at": 0.5, "clock": 10.0, "gas": 1.0, "job": "aceros"},
	"pass": {"truck": "troque", "road": 51, "at": 0.3, "clock": 16.0, "gas": 1.0},
	"quindio": {"truck": "turbo", "road": 39, "at": 0.2, "clock": 9.0},
	"gate": {"truck": "turbo", "yard": "peaje", "clock": 9.5, "cam": [-15.0, 6.0, 20.0], "look": [0.0, 3.4, -8.0], "fov": 60.0},
	"gate_dialog": {"truck": "turbo", "yard": "peaje", "clock": 9.5, "screen": "gate"},
	"eje_map": {"region": "eje", "truck": "turbo", "yard": "peaje", "clock": 9.0, "screen": "map"},
	"viaduct": {"region": "eje", "truck": "mula", "road": 6, "at": 0.4, "clock": 16.5, "gas": 1.0},
	"pereira": {"region": "eje", "truck": "turbo", "road": 2, "at": 0.15, "clock": 9.0},
	"manizales": {"region": "eje", "truck": "troque", "road": 12, "at": 0.9, "clock": 7.5, "gas": 1.0},
	"manizales_square": {"region": "eje", "truck": "turbo", "road": 13, "at": 0.15, "clock": 10.0},
	"termales": {"region": "eje", "truck": "turbo", "road": 16, "at": 0.5, "clock": 15.0, "gas": 1.0},
	"sur_map": {"region": "sur", "truck": "turbo", "yard": "betania", "clock": 9.0, "screen": "map"},
	"cali": {"region": "sur", "truck": "troque", "road": 0, "at": 0.25, "clock": 9.0},
	"cali_square": {"region": "sur", "truck": "turbo", "road": 1, "at": 0.42, "clock": 9.0, "cam": [-9.0, 8.0, 0.0], "look": [14.0, 1.4, 0.0], "fov": 64.0},
	"cali_night": {"region": "sur", "truck": "turbo", "road": 2, "at": 0.3, "clock": 19.3},
	"cristo": {"region": "sur", "truck": "troque", "road": 25, "at": 0.06, "clock": 8.5, "gas": 1.0, "cam": [5.0, 3.4, -13.0], "look": [-14.0, 11.0, 30.0], "fov": 62.0},
	"recta": {"region": "sur", "truck": "mula", "road": 12, "at": 0.06, "clock": 16.5, "gas": 1.0, "job": "maiz"},
	"km18": {"region": "sur", "truck": "troque", "road": 25, "at": 0.55, "clock": 7.5, "gas": 1.0, "job": "vivero"},
	"palmira": {"region": "sur", "truck": "turbo", "road": 14, "at": 0.3, "clock": 10.0},
	"buga": {"region": "sur", "truck": "turbo", "road": 19, "at": 0.3, "clock": 15.0},
	"map": {"truck": "turbo", "road": 3, "at": 0.45, "clock": 9.0, "screen": "map", "job": "cafe"},
	"shop": {"truck": "turbo", "yard": "t1", "clock": 9.0, "screen": "shop", "owned": ["turbo"], "money": 2100},
	"pause": {"truck": "turbo", "road": 3, "at": 0.45, "clock": 9.0, "screen": "pause"},
}

const SETTLE_MS := 1600

var game: Game


func _initialize() -> void:
	SaveGame.path = "user://screenshots-save.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))
	var wanted := OS.get_cmdline_user_args().slice(1)
	var fresh := SaveGame.new()
	fresh.region = SHOTS[wanted[0]].get("region", RoadData.FIRST) if wanted else RoadData.FIRST
	fresh.store()
	game = load("res://main.tscn").instantiate()
	game.save.language = "es"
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
		if (args.size() > 1 and shot not in args.slice(1)) or SHOTS[shot].get("region", RoadData.FIRST) != RoadData.region:
			continue
		await _shoot(shot, SHOTS[shot], folder)
	quit()


func _shoot(shot: String, d: Dictionary, folder: String) -> void:
	game.save.money = d.get("money", 480)
	game.save.owned = Array(d.get("owned", TruckSpec.IDS)).duplicate()
	game.save.chiva[d.truck] = 1 if d.get("chiva", false) else 0
	game.choose_truck(d.truck)
	game._rebuild_model()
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
		var from: Site = net.sites.filter(func(s: Site) -> bool: return s.kind == "depot" and s.id != d.job)[0]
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
		"gate": game.cross(game.world.net.site("peaje"))
	var eye: Camera3D
	if d.has("cam"):
		# A free camera. "cam" and "look" are metres to the side, up and forward, seen from the truck.
		eye = Camera3D.new()
		eye.fov = d.get("fov", 48.0)
		eye.far = 4200.0
		root.add_child(eye)
		var t := game.truck
		var at := Vector3(t.x, t.y, t.z)
		var turn := Basis(Vector3.UP, t.heading)
		var look: Array = d.get("look", [0.0, 1.5, 0.0])
		eye.look_at_from_position(at + turn * Vector3(-d.cam[0], d.cam[1], d.cam[2]), at + turn * Vector3(-look[0], look[1], look[2]))
		game.hud.visible = false
	for _i in 6:
		await process_frame
		if eye:
			eye.current = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(shot + ".png"))
	if eye:
		eye.queue_free()
		game.hud.visible = true
	print("%-6s %3d fps  %4d draw calls  %6d triangles  %d km/h" % [shot, frames * 1000 / SETTLE_MS, calls, tris, game.truck.kmh()])
