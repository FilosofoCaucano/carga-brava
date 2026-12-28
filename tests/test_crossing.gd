extends TestCase
## Goes through the toll gates to the other regions and comes back, with the real scene changing underneath.

var _tree := Engine.get_main_loop() as SceneTree


## Waits for the scene that comes after `before`.
func _ready_game(before: int = 0) -> Game:
	for _i in 6000:
		var game := _tree.current_scene as Game
		if game and game.get_instance_id() != before and game.ready_to_play:
			return game
		await _tree.process_frame
	return null


func run_async() -> void:
	SaveGame.path = "user://test-crossing.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))
	_tree.change_scene_to_file("res://main.tscn")
	var game: Game = await _ready_game()
	check(game != null, "the first region opens")
	if game == null:
		return
	check(game.region == "valle", "a new game starts in Valle and Quindío")
	var gate := game.world.net.site("peaje")
	game.play()
	game._park_at(gate)
	check(game.available_actions().size() == 1, "the gate offers to cross")
	game.cross(gate)
	check(game.screens.current() == "dialog" and game.save.region == "valle", "a beginner is told what is missing")
	game.save.delivered = 4
	game.save.money = 1000
	game.save.job = {"cargo": "sugar", "loaded": false}
	game.cross(gate)
	check(game.save.region == "valle", "nobody crosses in the middle of a trip")
	game.save.job = {}
	game.cross(gate)
	await _tree.process_frame     # The dialogs from before leave.
	_press_first(game)
	check(game.save.money == 600 and "eje" in game.save.open, "the toll is paid")
	game = await _ready_game(game.get_instance_id())
	check(game != null and game.region == "eje" and game.playing, "the second region opens and the trip goes on")
	if game == null:
		return
	gate = game.world.net.site("peaje")
	check(game.truck.on.pad == gate or gate.center.distance_to(Vector2(game.truck.x, game.truck.z)) < 30.0, "the truck comes out of the same gate")
	check(game.offers.size() == 5, "there is work here: %d offers" % game.offers.size())
	check(game.save.money == 600, "with the same money")
	game.cross(gate)
	game = await _ready_game(game.get_instance_id())
	check(game != null and game.region == "valle" and game.save.money == 600, "coming back is free")
	if game == null:
		return
	gate = game.world.net.site("betania")
	game.play()
	game._park_at(gate)
	game.cross(gate)
	await _tree.process_frame
	_press_first(game)
	check(game.save.money == 400 and "sur" in game.save.open, "the toll of Betania is paid")
	game = await _ready_game(game.get_instance_id())
	check(game != null and game.region == "sur" and game.offers.size() == 5, "Cali opens, and there is work there")
	if game == null:
		return
	game.cross(game.world.net.site("betania"))
	game = await _ready_game(game.get_instance_id())
	check(game != null and game.region == "valle" and game.save.money == 400, "and it is free to come back from there")
	if game == null:
		return
	for _i in 3000:
		if game.world.complete:
			break
		await _tree.process_frame
	_tree.unload_current_scene()
	await _tree.process_frame
	RoadData.use(RoadData.FIRST)


## Presses the first button of the dialog on screen.
func _press_first(game: Game) -> void:
	for b: Button in game.screens.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.is_queued_for_deletion():
			b.pressed.emit()
			return
