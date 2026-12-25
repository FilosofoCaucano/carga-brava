extends SceneTree
## Films the trailer inside the real game: an autopilot drives and this script moves the camera.
## Usage: godot --path . --resolution 1920x1080 --fixed-fps 30 --write-movie frames/f.png --script tools/trailer.gd
## Preview of one frame per shot: ... --script tools/trailer.gd -- preview <folder>

## from/to: yards of the trip · road, f: where the shot starts · cam: [side, up, forward] in metres, seen from
## the truck, at the start and at the end of the shot · fixed: the camera waits by the road instead.
const SHOTS: Array[Dictionary] = [
	{"truck": "turbo", "chiva": true, "cargo": "coffee", "from": "cafe", "to": "b1", "road": 1, "f": 0.02, "clock": 8.4, "secs": 4.2,
		"cam": [[-8.4, 3.2, 8], [-8.8, 5.4, -1.5]], "text": "Carga Brava", "big": true},
	{"truck": "mula", "cargo": "sugar", "from": "berta", "to": "aceros", "road": 8, "f": 0.4, "clock": 9.0, "secs": 3.0,
		"cam": [[8, 1.4, 34], [8, 1.4, 34]], "fixed": true, "text": "Nueve cargas"},
	{"truck": "turbo", "cargo": "move", "from": "saman", "to": "cafe", "road": 3, "f": 0.25, "clock": 8.2, "secs": 2.8,
		"cam": [[2.2, 2.0, 11], [1.9, 2.6, 9]]},
	{"truck": "turbo", "cargo": "coffee", "from": "leche", "to": "saman", "road": 22, "f": 0.02, "clock": 9.6, "secs": 3.6,
		"cam": [[17, 15, 12], [15, 12, -4]], "text": "Pueblos con plaza, iglesia y balcones"},
	{"truck": "troque", "cargo": "coffee", "from": "b2", "to": "t2", "mode": "short", "road": 18, "f": 0.42, "clock": 15.2, "secs": 3.2,
		"cam": [[-9, 5, 17], [-14, 9, 9]], "text": "Tú escoges por dónde subir"},
	{"truck": "turbo", "cargo": "milk", "from": "leche", "to": "aceros", "mode": "short", "road": 19, "f": 0.4, "clock": 17.5, "secs": 3.0,
		"cam": [[-5, 2.2, -14], [-7, 5.0, -15]]},
	{"truck": "mula", "cargo": "steel", "from": "aceros", "to": "berta", "road": 8, "f": 0.5, "clock": 18.75, "rain": 1.0, "secs": 3.2,
		"cam": [[7, 1.6, 21], [5, 2.6, 15]], "text": "Con aguacero y de noche"},
	{"truck": "troque", "chiva": true, "cargo": "sugar", "from": "saman", "to": "cafe", "mode": "short", "road": 10, "f": 0.02, "clock": 18.9, "secs": 4.0,
		"cam": [[-8.2, 3.0, 9], [-8.6, 5.2, -1]], "text": "Compra tu camión y píntalo de chiva"},
	{"truck": "troque", "cargo": "pineapple", "from": "parral", "to": "marea", "road": 28, "f": 0.5, "clock": 7.2, "secs": 3.2,
		"cam": [[9, 7, -19], [4, 5, -15]], "text": "De los cafetales al Pacífico"},
	{"truck": "turbo", "cargo": "grapes", "from": "parral", "to": "marea", "road": 29, "f": 0.42, "clock": 10.4, "secs": 3.4,
		"cam": [[-30, 15, -20], [-22, 20, -30]]},
	{"truck": "mula", "cargo": "container", "from": "aceros", "to": "marea", "road": 31, "f": 0.87, "clock": 15.6, "secs": 3.6,
		"cam": [[11, 10, -25], [13, 15, -33]]},
	{"truck": "mula", "chiva": true, "cargo": "sugar", "from": "cafe", "to": "muelle", "road": 33, "f": 0.02, "clock": 16.3, "secs": 5.6,
		"cam": [[7, 6, -25], [12, 17, -36]], "text": "Juégalo gratis en el navegador y en Android", "end": true},
]
const FPS := 30
const FADE := 0.35

var game: Game
var eye := Camera3D.new()
var caption := Label.new()
var title := Label.new()
var veil := ColorRect.new()


func _initialize() -> void:
	SaveGame.path = "user://trailer-save.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))
	game = load("res://main.tscn").instantiate()
	game.save.language = "es"
	root.add_child(game)
	_run()


func _overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	root.add_child(layer)
	veil.color = UiKit.INK_SOLID
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(veil)
	for item: Array in [[title, 124, 900, UiKit.YELLOW], [caption, 46, 800, UiKit.WHITE]]:
		var l: Label = item[0]
		l.add_theme_font_override("font", UiKit.font(item[2]))
		l.add_theme_font_size_override("font_size", item[1])
		l.add_theme_color_override("font_color", item[3])
		l.add_theme_color_override("font_outline_color", UiKit.INK_SOLID)
		l.add_theme_constant_override("outline_size", 18)
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_left = 64
		l.offset_top = -250 if l == title else -118
		l.offset_bottom = -110 if l == title else -44
		layer.add_child(l)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[1] if args.size() > 1 else ""
	_overlay()
	while not game.world.complete:
		await process_frame
	game.screens.close()
	game.camera.orbit = false
	game.hud.visible = false
	root.add_child(eye)
	eye.far = 4200.0
	if folder == "":
		game.radio.tune(3)
		game.radio.resume()
		game.radio._player.volume_db = -3.0
	for i in SHOTS.size():
		await _film(i, SHOTS[i], folder)
	quit()


func _film(number: int, d: Dictionary, folder: String) -> void:
	var net := game.world.net
	game.save.job = {}
	game.save.chiva[d.truck] = 1 if d.get("chiva", false) else 0
	game._put_truck(d.truck)
	game.save.job = JobBoard.make(net, d.cargo, net.site("saman"), net.site("aceros"), game.truck.spec.capacity)
	game.save.job.loaded = true
	game._rebuild_model()
	game.traffic.clear()
	var a := net.site(d.from)
	var pilot := Autopilot.new(net, net.route(a.road_x, a.road_z, a.heading, net.site(d.to), d.get("mode", "gentle")))
	var start := net.at(d.road, net.roads[d.road].length * d.f)
	for i in pilot.path.size() - 8:
		if pilot.path[i].distance_squared_to(Vector2(start.x, start.z)) < pilot.path[pilot._i].distance_squared_to(Vector2(start.x, start.z)):
			pilot._i = i
	var p := pilot.path[pilot._i]
	var q := pilot.path[pilot._i + 2]
	var t := game.truck
	t.place(p.x, p.y, atan2(q.x - p.x, q.y - p.y))
	t.fuel = 1.0
	game.sky.clock = d.clock
	game.sky.raining = d.get("rain", 0.0) > 0.0
	game.sky.rain = d.get("rain", 0.0)
	t.rain = game.sky.rain
	# Get up to speed before the camera rolls.
	for _k in 90 * 4:
		pilot.drive(t)
		t.step(TruckPhysics.STEP)
	game.camera.snap()
	var frames := int(d.secs * FPS)
	var hit := RoadHit.new()
	var fixed := Vector3.INF
	var look := Vector3.INF
	title.text = d.text if d.get("big", false) else ("Carga Brava" if d.get("end", false) else "")
	caption.text = "" if d.get("big", false) else d.get("text", "")
	for f in frames:
		if folder != "" and f > frames / 2:
			break
		for _k in 90 / FPS:
			pilot.drive(t)
			t.step(TruckPhysics.STEP)
			game.traffic.step(TruckPhysics.STEP, t)
		if folder == "":
			game.sounds.drive(t, game.sky.rain * 0.6)
		var w := smoothstep(0.0, 1.0, float(f) / frames)
		var cam: Array = d.cam
		var at := Vector3(cam[0][0], cam[0][1], cam[0][2]).lerp(Vector3(cam[1][0], cam[1][1], cam[1][2]), w)
		var fwd := Vector3(sin(t.heading), 0, cos(t.heading))
		var right := Vector3(-cos(t.heading), 0, sin(t.heading))
		var here := Vector3(t.x, t.y, t.z)
		var from := here + right * at.x + fwd * at.z + Vector3(0, at.y, 0)
		if d.get("fixed", false):
			if fixed == Vector3.INF:
				fixed = from
			from = fixed
		from.y = maxf(from.y, game.world.terrain.ground(from.x, from.z, hit) + 1.2)
		var target := here + Vector3(0, 1.7, 0) - fwd * (3.5 if t.spec.articulated else 0.0)
		look = target if look == Vector3.INF else look.lerp(target, 0.35)
		eye.look_at_from_position(from, look, Vector3.UP)
		eye.fov = 48.0
		eye.current = true
		var time := float(f) / FPS
		var dark := 0.0
		if number == 0:
			dark = 1.0 - time / 0.8
		elif d.get("end", false):
			dark = (time - d.secs + 1.0) / 0.9
		veil.modulate.a = clampf(dark, 0.0, 1.0)
		var shown := clampf(minf(time - 0.3, d.secs - 0.25 - time) / FADE, 0.0, 1.0)
		caption.modulate.a = 1.0 if d.get("end", false) and time > 1.0 else shown
		title.modulate.a = 1.0 if d.get("end", false) and time > 1.0 else shown
		await process_frame
	if folder != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(folder.path_join("t%02d.jpg" % number), 0.88)
		print("shot %d: %d km/h, road %d at %d, %d" % [number, t.kmh(), t.on.edge, -t.x, t.z])
