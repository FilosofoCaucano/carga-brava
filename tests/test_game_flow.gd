extends TestCase
## Plays a whole trip through the same functions the buttons call, without a window.

var _tree := Engine.get_main_loop() as SceneTree


func _game() -> Game:
	SaveGame.path = "user://test-save.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))
	var game: Game = load("res://main.tscn").instantiate()
	_tree.root.add_child(game)
	return game


func run_async() -> void:
	var game := _game()
	for _i in 2000:
		if game.ready_to_play:
			break
		await _tree.process_frame
	check(game.ready_to_play, "the world finishes loading")
	check(game.screens.current() == "home", "starts at the home screen")
	var visible := game.world.get_child_count()
	for _i in 4000:
		if game.world.complete:
			break
		await _tree.process_frame
	check(game.world.complete and game.world.get_child_count() > visible, "far roads and crops arrive later")
	check(game.sounds._loops.size() == 4 and game.sounds._shots.size() == 11, "every sound is ready")
	game.set_language("en")
	check(not game.has_progress(), "choosing a language is not a trip to continue")
	game.set_language("es")
	game.play()
	check(game.has_progress(), "the trip is saved as soon as it starts")
	game.pause()
	_trip(game)
	_station(game)
	_workshop(game)
	await _swipe(game)
	_cab(game)
	_accidents(game)
	_save(game)
	_every_text_is_translated()
	game.queue_free()
	await _tree.process_frame


func _names(game: Game) -> Array:
	return game.available_actions().map(func(a: Array) -> Callable: return a[1])


func _trip(game: Game) -> void:
	var net := game.world.net
	var job := JobBoard.make(net, "coffee", net.site("cafe"), net.site("aceros"), game.truck.spec.capacity)
	var before := game.save.money
	game.accept_job(job)
	check(game.playing and game.navigator.target.id == "cafe", "the GPS goes to the pick-up yard")
	check(_names(game) != [game.load_cargo], "cannot load from another yard")
	game._park_at(net.site("cafe"))
	check(_names(game) == [game.load_cargo], "offers to load at the pick-up yard")
	game.load_cargo()
	check(game.truck.load_ratio == 1.0, "the truck carries the weight")
	check(game.navigator.target.id == "aceros", "the GPS switches to the destination")
	game._park_at(net.site("aceros"))
	game.truck.x -= net.site("aceros").out_x * 6.0
	game.truck.z -= net.site("aceros").out_z * 6.0
	check(not game.truck.is_docked(net.site("aceros")), "away from the dock there is no bonus")
	game._park_at(net.site("aceros"))
	check(_names(game) == [game.deliver], "offers to deliver at the destination")
	game.deliver()
	check(game.save.money >= before + int(job.pay), "gets paid at least the freight")
	check(game.save.job.is_empty() and game.truck.load_ratio == 0.0, "the truck is empty again")
	check(game.screens.current() == "dialog" and not game.playing, "shows the receipt")


func _station(game: Game) -> void:
	game.play()
	game.truck.fuel = 0.4
	game._park_at(game.world.net.site("b1"))
	check(_names(game) == [game.refuel, game.rest], "fuel station actions")
	var cost := game.refuel_cost()
	var before := game.save.money
	game.refuel()
	check(cost > 0 and game.save.money == before - cost and game.truck.fuel == 1.0, "pays for the fuel")
	game.rest()
	near(game.sky.clock, 6.2, 0.001, "sleeps until morning")


func _workshop(game: Game) -> void:
	game.truck.condition = 60.0
	game.save.condition[game.save.truck] = 60.0
	game.open_shop()
	game.repair()
	check(game.truck.condition == 100.0, "repairs the truck")
	_dealer(game)
	for id: String in TruckSpec.IDS:
		game.choose_truck(id)
		check(game.truck.spec.id == id, "switches to " + id)


## On a phone the list of trips has to follow a finger that lands on a button, without pressing it.
func _swipe(game: Game) -> void:
	var size := _tree.root.size
	_tree.root.size = Vector2i(1280, 720)
	game.open_map()
	await _tree.process_frame
	await _tree.process_frame
	var list: ScrollContainer = game.screens.find_children("*", "ScrollContainer", true, false)[0]
	var accept: Button = list.find_children("*", "Button", true, false)[1]
	var from := accept.get_global_rect().get_center()
	_touch(game, from, true)
	for i in 12:
		var move := InputEventMouseMotion.new()
		move.position = from - Vector2(0, 10.0 * (i + 1))
		move.global_position = move.position
		move.relative = Vector2(0, -10)
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		game.get_viewport().push_input(move, true)
	_touch(game, from - Vector2(0, 120), false)
	check(list.scroll_vertical > 40, "the list follows the finger (%d px)" % list.scroll_vertical)
	check(game.save.job.is_empty(), "scrolling does not press the button")
	game.open_map()
	await _tree.process_frame
	await _tree.process_frame
	var close: Button = game.screens.find_children("*", "ScrollContainer", true, false)[0].find_children("*", "Button", true, false)[0]
	_touch(game, close.get_global_rect().get_center(), true)
	_touch(game, close.get_global_rect().get_center(), false)
	check(game.playing, "a tap still presses a button")
	_tree.root.size = size


func _touch(game: Game, at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.global_position = at
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	game.get_viewport().push_input(e, true)


func _dealer(game: Game) -> void:
	check(game.save.owned == ["turbo"], "starts with one truck")
	game.choose_truck("mula")
	check(game.truck.spec.id == "turbo", "nobody lends a truck")
	var next := game.next_truck()
	check(next.id == "troque" and next.price > 0, "the next one to save for")
	game.save.money = next.price - 1
	game.buy_truck("troque")
	check(game.save.money == next.price - 1 and "troque" not in game.save.owned, "no credit for trucks")
	check(SaveGame.pesos(1) in game._savings() and next.title in game._savings(), "says what is missing: " + game._savings())
	game.save.money = next.price + 7
	game.buy_truck("troque")
	check(game.save.money == 7 and game.truck.spec.id == "troque", "pays and drives it away")
	game.buy_truck("troque")
	check(game.save.owned.count("troque") == 1 and game.save.money == 7, "the same truck is not sold twice")
	var net := game.world.net
	game.accept_job(JobBoard.make(net, "sugar", net.site("saman"), net.site("cafe"), 16.0))
	game.open_shop()
	game.save.money = TruckSpec.of("mula").price
	game.buy_truck("mula")
	check(game.truck.spec.id == "troque" and not game.save.job.is_empty(), "buying does not drop the trip")
	check(game.next_truck() == null and game._savings() == "", "nothing left to buy")
	game.drop_job()
	game.open_shop()
	game.save.money = TruckSpec.CHIVA_PRICE - 1
	game.toggle_chiva()
	check(int(game.save.chiva.troque) == 0, "the painter does not work for free")
	game.save.money = TruckSpec.CHIVA_PRICE + 500
	for expected: int in [1, 2, 1]:
		game.toggle_chiva()
		check(int(game.save.chiva.troque) == expected and game.save.money == 500, "the drawings are paid once: %d" % expected)


func _cab(game: Game) -> void:
	game.play()
	var first := game.save.radio
	check(first == game.radio.station, "the radio starts on the saved station")
	for _i in Radio.STATIONS.size() + 1:
		game.next_station()
		check(game.radio.station == game.save.radio, "tunes station %d" % game.save.radio)
	check(game.save.radio == first, "goes round all the stations and off")
	game.pause()
	check(not game.radio.is_playing(), "silent while paused")
	game.set_steering("tilt")
	check(game.hud.steering.visible and game.hud.steering.display_only, "tilt mode shows the wheel but ignores the thumb")
	game.play()
	game._read_controls()
	near(game.truck.steer_input, 0.0, 0.001, "without a sensor the truck goes straight")
	game.set_steering("slide")
	check(not game.hud.steering.display_only, "back to sliding")
	for cargo: String in JobBoard.CARGO:
		var net := game.world.net
		var from := net.site(JobBoard.CARGO[cargo].from)
		if from == null:
			from = net.site("saman")     # It belongs to another region: here only its body matters.
		game.accept_job(JobBoard.make(net, cargo, from, net.site("berta" if from.id != "berta" else "cafe"), game.truck.spec.capacity))
		game.load_cargo()
		check(game.model.is_inside_tree() and game.truck.load_ratio > 0.0, "the body for %s can be built" % cargo)
	game.drop_job()


func _accidents(game: Game) -> void:
	var net := game.world.net
	game.play()
	game.accept_job(JobBoard.make(net, "milk", net.site("leche"), net.site("saman"), 16.0))
	game.load_cargo()
	game.truck.impact.emit(500.0, "crash")
	check(game.save.job.is_empty(), "a huge crash loses the cargo")
	check(game.truck.condition >= 8.0, "the truck always survives")
	game.truck.state = TruckPhysics.State.GO
	game._on_wrecked("rollover")
	check(game.screens.current() == "dialog", "a rollover offers help")
	game.return_to_road()
	check(game.playing and game.truck.state == TruckPhysics.State.GO, "back on the road")


func _save(game: Game) -> void:
	game.save.money = 4321
	game.store()
	var loaded := SaveGame.restore()
	check(loaded.money == 4321 and loaded.pose.size() == 4, "progress survives a restart")
	check(loaded.owned == TruckSpec.IDS, "and so do the trucks")
	_save_from_0_2()
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string("{ broken")
	f.close()
	check(SaveGame.restore().money == 120, "a broken save starts a new game")
	check(SaveGame.pesos(1234567) == "$1.234.567.000" and SaveGame.pesos(-20) == "-$20.000", "money format")


## In version 0.2 the three trucks were free and nothing was written about them.
func _save_from_0_2() -> void:
	for case: Array in [["mula", 1.0, ["turbo", "mula"]], ["turbo", 1.0, ["turbo"]], ["turbo", 0.4, ["turbo", "troque"]]]:
		var old := {"version": 1, "money": 900, "truck": case[0], "fuel": {"turbo": 0.5, "troque": case[1], "mula": 1.0}}
		var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
		f.store_string(JSON.stringify(old))
		f.close()
		var save := SaveGame.restore()
		check(save.owned == case[2] and save.truck == case[0] and save.money == 900, "an old save keeps its trucks: %s" % [save.owned])


func _every_text_is_translated() -> void:
	var f := FileAccess.open("res://data/strings.csv", FileAccess.READ)
	if f == null:
		return
	var header := f.get_csv_line()
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line[0] == "":
			continue
		check(line.size() == header.size() and "" not in line, "complete translation of " + line[0])
