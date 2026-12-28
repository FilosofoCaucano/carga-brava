class_name Game
extends Node3D
## Ties simulation, world, traffic and interface together, and owns the rules of the game.

const KEYS := {
	"gas": [KEY_UP, KEY_W], "brake": [KEY_DOWN, KEY_S], "steer_left": [KEY_LEFT, KEY_A], "steer_right": [KEY_RIGHT, KEY_D],
	"low_gear": [KEY_F, KEY_SHIFT], "camera": [KEY_C], "horn": [KEY_H], "map": [KEY_M], "radio": [KEY_R], "pause": [KEY_ESCAPE],
	"confirm": [KEY_ENTER, KEY_E],
}
const PAD_BUTTONS := {
	"low_gear": JOY_BUTTON_X, "camera": JOY_BUTTON_Y, "horn": JOY_BUTTON_LEFT_STICK, "map": JOY_BUTTON_BACK, "radio": JOY_BUTTON_DPAD_UP,
	"pause": JOY_BUTTON_START, "confirm": JOY_BUTTON_A,
}
const PAD_AXES := {
	"gas": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"steer_left": [JOY_AXIS_LEFT_X, -1.0], "steer_right": [JOY_AXIS_LEFT_X, 1.0],
}
const SAVE_EVERY := 12.0

var save := SaveGame.restore()
var region := RoadData.use(save.region)     ## Before the world, which is built from the map in use.
var world := World.new()
var sky := DaySky.new()
var traffic := Traffic.new()
var sounds := SoundBoard.new()
var radio := Radio.new()
var tilt := TiltSteering.new()
var camera := CameraRig.new()
var hud := Hud.new()
var screens := Screens.new()
var navigator: Navigator
var truck: TruckPhysics
var model: TruckModel
var offers: Array[Dictionary] = []
var playing := false
var ready_to_play := false

var _rng := RandomNumberGenerator.new()
var _accumulator := 0.0
var _save_timer := 0.0
var _hint_timer := 4.0
var _actions: Array = []
var _sounds_ready := false


func _ready() -> void:
	_rng.randomize()
	_bind_input()
	_apply_language()
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	layer.add_child(screens)
	screens.setup(self)
	hud.visible = false
	var bar := screens.show_loading()
	get_viewport().disable_3d = true     # Drawing a half-built world would only slow the loading down.
	await get_tree().process_frame
	add_child(sky)
	add_child(sounds)
	add_child(radio)
	add_child(world)
	world.progress.connect(func(ratio: float) -> void:
		bar.value = ratio
		WebPage.building(ratio))
	await world.build(_eye())
	get_viewport().disable_3d = false
	_start()


## Where the first picture is taken from: the truck of the saved trip or the starting yard.
func _eye() -> Vector2:
	if save.pose and save.arrival == "":
		return Vector2(save.pose[0], save.pose[1])
	var home := _first_yard()
	return Vector2(home.road_x, home.road_z)


func _first_yard() -> Site:
	var gate := world.net.site(save.arrival)
	return gate if gate else world.net.site(RoadData.home)


func _start() -> void:
	navigator = Navigator.new(world.net)
	navigator.mode = save.gps
	traffic.setup(world.terrain)
	add_child(traffic)
	traffic.player_ran_red_light.connect(func() -> void:
		save.money -= 20
		hud.say(tr("red_light"), true))
	traffic.horn.connect(func(_where: Vector3) -> void: sounds.play("car_horn", 0.6))
	add_child(camera)
	camera.setup(world.terrain)
	camera.view = save.camera as CameraRig.View
	sky.clock = save.clock
	sky.rain_started.connect(func() -> void: hud.say(tr("rain_starts")))
	hud.setup(world.net)
	hud.use_steering(save.steering)
	hud.map_requested.connect(open_map)
	hud.pause_requested.connect(pause)
	hud.camera_requested.connect(next_camera)
	hud.radio_requested.connect(next_station)
	hud.horn_requested.connect(func() -> void: sounds.play("horn_" + save.truck))
	hud.low_gear_toggled.connect(toggle_low_gear)
	screens.map.setup(world.net, false)
	screens.map.site_tapped.connect(func(s: Site) -> void: screens.show_map(s))
	sounds.enabled = save.sound
	radio.tune(save.radio)
	_put_truck(save.truck)
	if save.pose and save.arrival == "":
		truck.place(save.pose[0], save.pose[1], save.pose[2], save.pose[3])
	else:
		_park_at(_first_yard())
	if save.job:
		navigator.go_to(world.net.site(save.job.to if save.job.loaded else save.job.from))
	refresh_offers()
	ready_to_play = true
	if save.arrival == "":
		show_home()
	else:
		save.arrival = ""
		play()
		hud.say(tr("region_" + region), false, 5.0)
	for _i in 2:
		await get_tree().process_frame     # By then the first picture is drawn.
	WebPage.ready()
	await sounds.prepare()
	_sounds_ready = true
	await world.finish()


func _bind_input() -> void:
	for action: String in KEYS:
		if InputMap.has_action(action):
			continue     # The scene has started again: this is another region.
		InputMap.add_action(action, 0.2)
		for code: Key in KEYS[action]:
			var key := InputEventKey.new()
			key.physical_keycode = code
			InputMap.action_add_event(action, key)
		if PAD_BUTTONS.has(action):
			var button := InputEventJoypadButton.new()
			button.button_index = PAD_BUTTONS[action]
			InputMap.action_add_event(action, button)
		if PAD_AXES.has(action):
			var axis := InputEventJoypadMotion.new()
			axis.axis = PAD_AXES[action][0]
			axis.axis_value = PAD_AXES[action][1]
			InputMap.action_add_event(action, axis)


# --- Loop -------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not ready_to_play:
		return
	var dt := minf(delta, 0.05)
	if playing:
		_read_controls()
		_accumulator += dt
		while _accumulator >= TruckPhysics.STEP and playing:
			_accumulator -= TruckPhysics.STEP
			truck.rain = 0.0 if sheltered() else sky.rain
			truck.step(TruckPhysics.STEP)
			traffic.step(TruckPhysics.STEP, truck)
			if save.job and save.job.loaded:
				save.job.time += TruckPhysics.STEP
	if playing:
		sky.advance(dt)
		navigator.update(dt, truck.x, truck.z, truck.heading, truck.speed, truck.on.pad)
		save.fuel[save.truck] = truck.fuel
		save.clock = sky.clock
		_update_hud(dt)
		sounds.drive(truck, sky.rain)
		_save_timer += dt
		if _save_timer > SAVE_EVERY:
			store()
	model.update(truck, sky.night)
	camera.follow(dt, truck, model)
	sky.sheltered = sheltered()
	sky.paint(model.position, camera.global_position)
	world.show_signals(traffic.axis, traffic.phase)
	world.towns.show_night(sky.night)


func sheltered() -> bool:
	return truck.on.edge >= 0 and world.net.in_tunnel(truck.on.index)


func _read_controls() -> void:
	var gas := Input.get_action_strength("gas")
	var brake := Input.get_action_strength("brake")
	hud.gas.lit = gas > 0.1
	hud.brake.lit = brake > 0.1
	hud.low.lit = truck.low_gear
	truck.gas_input = 1.0 if hud.gas.held else gas
	truck.brake_input = 1.0 if hud.brake.held else brake
	var keys := Input.get_axis("steer_left", "steer_right")
	hud.left.lit = keys < -0.1
	hud.right.lit = keys > 0.1
	if hud.steering.is_held():
		truck.steer_input = hud.steering.value
	elif save.steering == "tilt" and absf(keys) < 0.1:
		truck.steer_input = tilt.read(get_process_delta_time())
		hud.steering.show_value(truck.steer_input)
	else:
		truck.steer_input = clampf(keys + float(hud.right.held) - float(hud.left.held), -1.0, 1.0)
		hud.steering.show_value(truck.steer_input)


func _unhandled_input(event: InputEvent) -> void:
	if not ready_to_play or event.is_echo():
		return
	if event.is_action_pressed("pause"):
		if playing:
			pause()
		elif screens.current() in ["pause", "map", "shop"]:
			play()
	elif event.is_action_pressed("map") and screens.current() in ["", "map"]:
		open_map() if playing else play()
	elif not playing:
		return
	elif event.is_action_pressed("low_gear"):
		toggle_low_gear()
	elif event.is_action_pressed("camera"):
		next_camera()
	elif event.is_action_pressed("radio"):
		next_station()
	elif event.is_action_pressed("horn"):
		sounds.play("horn_" + save.truck)
	elif event.is_action_pressed("confirm") and _actions:
		_actions[0][1].call()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if playing and OS.has_feature("mobile"):
				pause()
			store()
		NOTIFICATION_WM_CLOSE_REQUEST:
			store()
		NOTIFICATION_WM_GO_BACK_REQUEST:     # Android back button.
			if playing:
				pause()
			elif screens.current() == "home":
				store()
				get_tree().quit()
			elif screens.current() != "dialog" and ready_to_play:
				play()


func store() -> void:
	_save_timer = 0.0
	if not ready_to_play:
		return
	# Changing the language on the first screen also saves: that is not a trip to continue yet.
	var started := playing or has_progress()
	if started and truck.state == TruckPhysics.State.GO and not truck.airborne:
		save.pose = [truck.x, truck.z, truck.heading, truck.trailer_heading]
	save.store()


# --- Screens ----------------------------------------------------------------------------------------

func _stop() -> void:
	playing = false
	hud.visible = false
	sounds.silence()
	radio.pause()


func play() -> void:
	screens.close()
	camera.orbit = false
	camera.h_offset = 0.0
	camera.snap()
	hud.visible = true
	playing = true
	tilt.start()
	if save.sound:
		radio.resume()
	store()


func show_home() -> void:
	_stop()
	camera.orbit = true
	screens.show_home()


func pause() -> void:
	_stop()
	store()
	screens.show_pause()


func open_map() -> void:
	_stop()
	screens.map.truck = Vector2(truck.x, truck.z)
	screens.map.truck_heading = truck.heading
	screens.map.target = navigator.target
	screens.map.route = navigator.line
	screens.show_map()


func open_shop() -> void:
	_stop()
	store()
	camera.orbit = true
	camera.h_offset = 2.6     # Leaves room for the panel.
	screens.show_shop()


func has_progress() -> bool:
	return save.pose.size() > 0


# --- Settings ---------------------------------------------------------------------------------------

func _apply_language() -> void:
	if save.language == "":
		var system := OS.get_locale_language()
		save.language = system if system in ["en", "pt"] else "es"
	TranslationServer.set_locale(save.language)


func set_language(code: String) -> void:
	save.language = code
	_apply_language()
	hud.retranslate()
	store()
	if screens.current() == "home":
		screens.show_home()
	else:
		screens.show_pause()


func set_steering(kind: String) -> void:
	save.steering = kind
	hud.use_steering(kind)
	screens.show_pause()


func set_camera(index: int) -> void:
	save.camera = index
	camera.view = index as CameraRig.View
	screens.show_pause()


func next_camera() -> void:
	save.camera = (save.camera + 1) % 3
	camera.view = save.camera as CameraRig.View
	camera.snap()


func set_sound(on: bool) -> void:
	save.sound = on
	sounds.enabled = on
	screens.show_pause()


func set_radio(station: int) -> void:
	save.radio = station
	radio.tune(station)
	screens.show_pause()


func next_station() -> void:
	save.radio = (save.radio + 1) % (Radio.STATIONS.size() + 1)
	radio.tune(save.radio)
	if save.sound:
		radio.resume()
	sounds.play("click", 0.6)
	hud.say(radio.title() if save.radio else tr("radio_off"))


func set_gps_mode(mode: String) -> void:
	save.gps = mode
	navigator.mode = mode
	go_to(navigator.target, false)
	open_map()


func toggle_low_gear() -> void:
	truck.low_gear = not truck.low_gear
	sounds.play("click", 0.6)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(15)


# --- Truck ------------------------------------------------------------------------------------------

func _put_truck(id: String) -> void:
	var low := false
	if model:
		model.queue_free()
	save.truck = id
	truck = TruckPhysics.new(world.terrain, world.obstacles, TruckSpec.of(id))
	truck.low_gear = low
	truck.fuel = save.fuel[id]
	truck.condition = save.condition[id]
	truck.impact.connect(_on_impact)
	truck.sound.connect(func(kind: String, volume: float) -> void: sounds.play(kind, volume))
	truck.notice.connect(func(key: String, warning: bool) -> void: hud.say(tr(key), warning))
	truck.wrecked.connect(_on_wrecked)
	truck.stranded.connect(_on_stranded)
	_rebuild_model()


func _rebuild_model() -> void:
	if model:
		model.queue_free()
	var carrying: bool = not save.job.is_empty() and save.job.loaded
	var body: String = JobBoard.CARGO[save.job.cargo].body if carrying else "stakes"
	var paint := MathX.rgb(TruckSpec.PAINTS[int(save.paint[save.truck]) % TruckSpec.PAINTS.size()])
	model = TruckModel.create(TruckSpec.of(save.truck), paint, body, int(save.chiva[save.truck]) == 1)
	model.show_cargo(carrying)
	add_child(model)
	truck.load_ratio = save.job.tons / truck.spec.capacity if carrying else 0.0
	truck.fragile = carrying and JobBoard.CARGO[save.job.cargo].get("fragile", false)


func _park_at(s: Site) -> void:
	var depth := s.dock - (15.5 if truck.spec.articulated else 17.0)
	truck.place(s.road_x + s.out_x * depth, s.road_z + s.out_z * depth, MathX.wrap_angle(s.inward + PI))
	camera.snap()


## The next truck to save for, or null when there are none left.
func next_truck() -> TruckSpec:
	for id: String in TruckSpec.IDS:
		if id not in save.owned:
			return TruckSpec.of(id)
	return null


func buy_truck(id: String) -> void:
	var price := TruckSpec.of(id).price
	if id in save.owned or save.money < price:
		return
	save.money -= price
	save.owned.append(id)
	sounds.play("cash")
	if save.job:
		store()
		screens.show_shop()     # With a trip half done, changing trucks is for the player to decide.
	else:
		choose_truck(id)


func choose_truck(id: String) -> void:
	if id not in save.owned:
		return
	var here := truck.on.pad if truck.on.pad else world.net.site(RoadData.home)
	if save.job:
		save.job = {}
		go_to(null, false)
	_put_truck(id)
	_park_at(here)
	refresh_offers()
	store()
	screens.show_shop()


func choose_paint(index: int) -> void:
	save.paint[save.truck] = index
	_rebuild_model()
	store()
	screens.show_shop()


## Buys the drawings of a chiva for this truck; once bought, they go on and off for free.
func toggle_chiva() -> void:
	var now := int(save.chiva[save.truck])
	if now == 0:
		if save.money < TruckSpec.CHIVA_PRICE:
			return
		save.money -= TruckSpec.CHIVA_PRICE
		sounds.play("cash")
	save.chiva[save.truck] = 2 if now == 1 else 1
	_rebuild_model()
	store()
	screens.show_shop()


func repair_cost() -> int:
	return ceili((100.0 - save.condition[save.truck]) * 4.0 * truck.spec.repair_factor / 5.0) * 5


func repair() -> void:
	save.money -= repair_cost()
	save.condition[save.truck] = 100.0
	truck.condition = 100.0
	sounds.play("thud", 0.4)
	store()
	screens.show_shop()


func _on_impact(strength: float, key: String) -> void:
	if truck.state != TruckPhysics.State.GO and truck.state != TruckPhysics.State.ROLL:
		return
	truck.condition = maxf(8.0, truck.condition - strength * 0.32)
	save.condition[save.truck] = truck.condition
	if save.job and save.job.loaded:
		save.job.health = maxf(0.0, save.job.health - strength * (1.4 if truck.fragile else 1.0))
		if save.job.health <= 0.0 and truck.state == TruckPhysics.State.GO:
			_lose_cargo()
			return
	if strength > 2.0:
		truck.shake = maxf(truck.shake, minf(1.2, strength / 14.0))
		if OS.has_feature("mobile"):
			Input.vibrate_handheld(int(minf(160.0, 20.0 + strength * 5.0)))
		if key != "":
			hud.say(tr(key), true, 1.6)


func _on_wrecked(kind: String) -> void:
	if save.job and save.job.loaded:
		save.job.health = maxf(5.0, save.job.health - 20.0)
	var fee := 60 if kind == "ravine" else 40
	_stop()
	screens.show_dialog(tr(kind), tr(kind + "_tip"), [], [
		["%s  %s" % [tr("back_on_road"), SaveGame.pesos(fee)], func() -> void:
			save.money -= fee
			return_to_road()],
		["%s  %s" % [tr("tow"), SaveGame.pesos(fee + 30)], func() -> void:
			save.money -= fee + 30
			_tow()],
	])


func _on_stranded() -> void:
	_stop()
	screens.show_dialog(tr("stranded"), tr("stranded_tip"), [], [
		["%s  %s" % [tr("bring_fuel"), SaveGame.pesos(60)], func() -> void:
			save.money -= 60
			truck.fuel = 0.25
			truck.state = TruckPhysics.State.GO
			play()],
	])


func return_to_road() -> void:
	truck.place(truck.safe_pose.x, truck.safe_pose.y, truck.safe_pose.z)
	traffic.clear()
	play()


func _tow() -> void:
	var here := Vector2(truck.x, truck.z)
	var shops := world.net.sites.filter(func(s: Site) -> bool: return s.kind == "shop")
	shops.sort_custom(func(a: Site, b: Site) -> bool:
		return a.center.distance_squared_to(here) < b.center.distance_squared_to(here))
	_park_at(shops[0])
	traffic.clear()
	play()


# --- Jobs -------------------------------------------------------------------------------------------

func refresh_offers() -> void:
	offers = JobBoard.offers(world.net, truck.spec.capacity, Vector2(truck.x, truck.z), _rng)


func go_to(s: Site, then_play := true) -> void:
	navigator.go_to(s)
	hud.minimap.target = s
	if then_play:
		play()


func accept_job(job: Dictionary) -> void:
	save.job = job.duplicate()
	go_to(world.net.site(job.from))
	store()


func drop_job() -> void:
	save.job = {}
	_rebuild_model()
	refresh_offers()
	go_to(null)
	store()


func load_cargo() -> void:
	save.job.loaded = true
	save.job.health = 100.0
	save.job.time = 0.0
	_rebuild_model()
	go_to(world.net.site(save.job.to))
	sounds.play("thud", 0.5)
	hud.say(tr("loaded"))
	store()


func deliver() -> void:
	var receipt := JobBoard.settle(save.job, truck.is_docked(world.net.site(save.job.to)))
	var health := ceili(save.job.health)
	save.money += receipt.total
	save.delivered += 1
	save.job = {}
	_rebuild_model()
	go_to(null, false)
	refresh_offers()
	_stop()
	store()
	sounds.play("cash")
	var rows := [["%s, %s %d %%" % [tr("freight"), tr("cargo_at"), health], receipt.freight]]
	if receipt.parking > 0:
		rows.append([tr("parking_bonus"), receipt.parking])
	if receipt.on_time > 0:
		rows.append([tr("time_bonus"), receipt.on_time])
	rows.append([tr("earned"), receipt.total])
	screens.show_dialog(tr("delivered"), "", rows, [[tr("another_trip"), open_map], [tr("back_to_game"), play]], _savings())


## How far the next truck is, for the receipt.
func _savings() -> String:
	var next := next_truck()
	if next == null:
		return ""
	if save.money >= next.price:
		return tr("can_buy") % next.title
	return tr("missing_for") % [SaveGame.pesos(next.price - save.money), next.title]


func _lose_cargo() -> void:
	save.job = {}
	truck.state = TruckPhysics.State.LOST
	_rebuild_model()
	go_to(null, false)
	refresh_offers()
	_stop()
	var resume := func(next: Callable) -> void:
		truck.state = TruckPhysics.State.GO
		next.call()
	screens.show_dialog(tr("cargo_lost"), tr("cargo_lost_tip"), [],
		[[tr("another_trip"), resume.bind(open_map)], [tr("back_to_game"), resume.bind(play)]])


func refuel_cost() -> int:
	return ceili((1.0 - truck.fuel) * truck.spec.tank / 5.0) * 5


func refuel() -> void:
	save.money -= refuel_cost()
	truck.fuel = 1.0
	save.fuel[save.truck] = 1.0
	sounds.play("fuel")
	hud.say(tr("tank_full"))
	store()


func rest() -> void:
	sky.clock = 6.2
	sky.clear_weather()
	truck.engine_heat = 0.1
	truck.brake_heat = 0.0
	hud.say(tr("good_morning"))
	store()


## What the player can do right now, standing still in a yard.
func available_actions() -> Array:
	var s := truck.on.pad
	if s == null or absf(truck.speed) >= 0.5 or truck.state != TruckPhysics.State.GO:
		return []
	match s.kind:
		"depot":
			var job := save.job
			if job.is_empty():
				return [[tr("see_jobs"), open_map, false]]
			if not job.loaded and job.from == s.id:
				return [["%s %s" % [tr("load"), tr("cargo_" + job.cargo).to_lower()], load_cargo, true]]
			if job.loaded and job.to == s.id:
				var bonus := " +25 %% %s" % tr("reverse_bonus") if truck.is_docked(s) else ""
				return [[tr("deliver") + bonus, deliver, true]]
		"fuel":
			var out := []
			if truck.fuel < 0.97:
				out.append(["%s %s" % [tr("refuel"), SaveGame.pesos(refuel_cost())], refuel, true])
			out.append([tr("rest"), rest, false])
			return out
		"shop":
			return [[tr("enter_shop"), open_shop, true]]
		"gate":
			return [["%s %s" % [tr("cross_to"), tr("region_" + s.leads_to)], cross.bind(s), true]]
	return []


# --- Regions ----------------------------------------------------------------------------------------

## Goes through a toll gate. The first time, the region asks for experience and for its toll.
func cross(gate: Site) -> void:
	var map: GDScript = RoadData.REGIONS[gate.leads_to]
	var stay := [tr("back_to_game"), play]
	if save.job:
		_stop()
		screens.show_dialog(gate.title, tr("gate_busy"), [], [stay])
	elif gate.leads_to in save.open or map.TOLL == 0:
		_travel(gate)
	else:
		_stop()
		var pay := ["%s  %s" % [tr("pay_toll"), SaveGame.pesos(map.TOLL)], func() -> void:
			save.money -= map.TOLL
			save.open.append(gate.leads_to)
			sounds.play("cash")
			_travel(gate)]
		var allowed: bool = save.delivered >= map.TRIPS and save.money >= map.TOLL
		screens.show_dialog("%s, %s" % [tr("region_" + gate.leads_to), tr("zone_%d" % map.LEVEL)],
			tr("gate_tip_" + gate.leads_to) % [map.TRIPS, save.delivered, SaveGame.pesos(map.TOLL)], [], [pay, stay] if allowed else [stay])


## The other region is another map: the scene starts again with it, and this one leaves the memory.
func _travel(gate: Site) -> void:
	_stop()
	save.region = gate.leads_to
	save.arrival = gate.id
	save.pose = []
	save.store()
	ready_to_play = false
	screens.show_loading()
	world.leaving = true
	while not _sounds_ready:     # They are made little by little: let them end.
		await get_tree().process_frame
	await get_tree().process_frame
	if get_tree().current_scene == self:
		get_tree().reload_current_scene()


# --- HUD --------------------------------------------------------------------------------------------

func _update_hud(dt: float) -> void:
	var d := hud.dashboard
	var carrying: bool = not save.job.is_empty() and save.job.loaded
	d.speed = truck.kmh()
	var slope := roundi(tan(truck.pitch) * 100.0)
	d.slope = slope if absi(slope) >= 5 and not truck.airborne else 0
	var left: float = save.job.target_time - save.job.time if carrying else 0.0
	d.values = [truck.fuel, truck.engine_heat, truck.brake_heat, save.job.health / 100.0 if carrying else 0.0,
		clampf(left / save.job.target_time, 0.0, 1.0) if carrying else 0.0, truck.condition / 100.0]
	d.alerts = [
		_level(truck.fuel < 0.25, truck.fuel < 0.12),
		_level(truck.engine_heat > 0.62, truck.engine_heat > 0.85 or truck.overheated),
		_level(truck.brake_heat > 0.45, truck.brake_heat > 0.62),
		_level(save.job.health < 85.0, save.job.health < 60.0) if carrying else -1,
		_level(left < save.job.target_time * 0.25, left <= 0.0) if carrying else -1,
		_level(truck.condition < 60.0, truck.condition < 35.0),
	]
	hud.minimap.truck = Vector2(truck.x, truck.z)
	hud.minimap.truck_heading = truck.heading
	hud.minimap.zoom = 0.42 - minf(absf(truck.speed) / 26.0, 1.0) * 0.14
	hud.minimap.route = navigator.line
	hud.show_navigation(navigator)
	hud.show_tilt(truck.rollover_risk(), truck.tip if absf(truck.tip) > 0.001 else truck.roll)
	_actions = available_actions()
	hud.show_actions(_actions)
	hud.refresh(dt, sky.clock, save.money, truck.reverse_ready)
	_hints(dt)


func _level(careful: bool, critical: bool) -> int:
	return 2 if critical else (1 if careful else 0)


func _hints(dt: float) -> void:
	_hint_timer -= dt
	if _hint_timer > 0.0 or not hud.is_quiet():
		return
	var key := hint()
	if key != "":
		hud.say(tr(key), false, 3.2)
		_hint_timer = 9.0


## The most useful advice for what is happening, or "".
func hint() -> String:
	var climb := tan(truck.pitch)
	if truck.rolling_back > 0.4:
		return "hint_rolling"
	if truck.overheated:
		return "hint_hot"
	if truck.stuck_on_brake > 1.2:
		return "hint_reverse"
	if climb > 0.07 and truck.gas_input > 0.5 and truck.speed < 5.0 and truck.speed > -0.5 and not truck.low_gear:
		return "hint_low"
	if climb < -0.07 and truck.brake_heat > 0.4 and not truck.low_gear:
		return "hint_descent"
	if truck.low_gear and absf(climb) < 0.025 and truck.speed > 6.0:
		return "hint_flat"
	if sky.rain > 0.5 and truck.slipping:
		return "hint_wet"
	if truck.fuel < 0.15:
		return "hint_fuel"
	if save.job and save.job.loaded and truck.on.pad and truck.on.pad.id == save.job.to and not truck.is_docked(truck.on.pad):
		return "hint_dock"
	if save.delivered == 0 and save.job.is_empty() and navigator.target == null and absf(truck.speed) < 0.5:
		return "hint_start"
	return ""
