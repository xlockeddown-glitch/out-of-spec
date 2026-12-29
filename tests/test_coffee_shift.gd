extends RefCounted
## The Ice Point's shift game, Pour the Drink (slice 425): played start to end through
## advance() and press() in every setting, and the shift screen's small helpers.

const SCENE: String = "res://ui/minigames/coffee_pour.tscn"
const STEP: float = 1.0 / 240.0
const SEED: int = 4250

var _scores: Array[int] = []


func _on_finished(score: int) -> void:
	_scores.append(score)


func _game(order: Dictionary) -> CoffeePour:
	var game: CoffeePour = (load(SCENE) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	_scores.clear()
	game.finished.connect(_on_finished)
	game.setup(order)
	return game


## Plays by pressing when the level is on the line; `late` presses that many mL after it.
func _play_through(game: CoffeePour, late: float) -> void:
	var gone: float = 0.0
	while game.stage() != BenchGame.Stage.RESULT and _scores.is_empty() and gone < 200.0:
		if game.stage() == BenchGame.Stage.PLAY and game.level() >= game.target() + late:
			game.press()
		game.advance(STEP)
		gone += STEP
	if _scores.is_empty():
		game.advance(BenchGame.RESULT_S + 0.1)


func test_every_setting_plays_from_start_to_end_and_a_good_pour_earns_the_tip() -> String:
	var order: Dictionary = CoffeeOrders.order(385, 1, 2)
	for mode: int in [MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.SHARP]:
		var game: CoffeePour = _game(order)
		game.play(0.0, mode, SEED)
		if not game.is_playing():
			game.free()
			return "Mode %d should start a game." % mode
		_play_through(game, 0.0)
		var levels: Array = game.result_levels()
		var graded: Dictionary = CoffeeOrders.grade(order, levels)
		game.free()
		if _scores.size() != 1 or _scores[0] < 0:
			return "Mode %d should finish once with a score: %s" % [mode, _scores]
		if levels.size() != (order["steps"] as Array).size() or not graded["in_spec"]:
			return "Mode %d: a pour on the lines should be in spec: %s vs %s" % [mode, levels, order["steps"]]
	return ""


func test_a_pour_that_never_stops_still_ends_and_pays_the_base() -> String:
	var order: Dictionary = CoffeeOrders.order(385, 1, 5)
	var game: CoffeePour = _game(order)
	game.play(0.0, MinigameSettings.Mode.STANDARD, SEED)
	var gone: float = 0.0
	while _scores.is_empty() and gone < 400.0:
		game.advance(0.1)
		gone += 0.1
	var levels: Array = game.result_levels()
	game.free()
	if _scores.size() != 1:
		return "A pour left alone should still finish."
	if not CoffeeOrders.poured_ok(order, levels) or CoffeeOrders.pay(order, levels)["pay"] != CoffeeOrders.base_cr():
		return "A ruined cup should be a legal pour that pays the base: %s" % [levels]
	return ""


func test_off_and_skip_let_maple_pour_the_base_pay_without_a_tip() -> String:
	var order: Dictionary = CoffeeOrders.order(385, 2, 7)
	var off: CoffeePour = _game(order)
	off.play(0.0, MinigameSettings.Mode.OFF, SEED)
	var off_scores: Array[int] = _scores.duplicate()
	var off_levels: Array = off.result_levels()
	var still_on: bool = off.is_playing()
	off.free()
	if off_scores != [MinigameScore.SKIPPED] or still_on:
		return "Off should finish at once as skipped: %s" % [off_scores]
	var skipped: CoffeePour = _game(order)
	skipped.play(0.0, MinigameSettings.Mode.STANDARD, SEED)
	skipped.advance(0.5)
	skipped.skip()
	var skip_levels: Array = skipped.result_levels()
	skipped.free()
	if _scores != [MinigameScore.SKIPPED]:
		return "A skip should finish as skipped: %s" % [_scores]
	for levels: Array in [off_levels, skip_levels]:
		var paid: Dictionary = CoffeeOrders.pay(order, levels)
		if levels != CoffeeOrders.seller_pour(order) or int(paid["pay"]) != CoffeeOrders.base_cr() or int(paid["tip"]) != 0:
			return "Maple's pour should pay the base and no tip: %s" % [paid]
	return ""


func test_a_press_in_the_first_instant_is_ignored() -> String:
	var order: Dictionary = CoffeeOrders.order(385, 1, 2)
	var game: CoffeePour = _game(order)
	game.play(0.0, MinigameSettings.Mode.STANDARD, SEED)
	game.press()
	var still: bool = game.point_index() == 0 and game.stage() == BenchGame.Stage.PLAY
	game.free()
	return "" if still else "A stray press at the very start should do nothing."


func test_the_timetable_clock_and_the_shift_screen_counts() -> String:
	if CoffeeTruckUI.clock_text(7.5) != "07:30" or CoffeeTruckUI.clock_text(14.75) != "14:45" or CoffeeTruckUI.clock_text(0.0) != "00:00":
		return "Times should read as 24 hour clock text."
	if CoffeeTruckUI.clock_text(23.999) != "00:00":
		return "A time that rounds up to midnight should wrap."
	return ""


func test_the_hatch_screen_builds_blocks_input_and_closes_cleanly() -> String:
	var held: bool = RoverController.input_blocked
	var screen: CoffeeTruckUI = CoffeeTruckUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(screen)
	var problem: String = ""
	if not RoverController.input_blocked:
		problem = "The screen should hold the game's own keys."
	for key: String in ["buy", "sell", "shift", "bye"]:
		if screen.button_for(key) == null:
			problem = "The hatch screen should have a '%s' button." % key
	screen.close()
	screen.free()
	if RoverController.input_blocked != held:
		problem = "Closing should give the keys back."
	return problem


func test_a_coffee_paid_for_as_the_truck_drives_off_still_gives_its_boost() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var guest: bool = FarmCommands.guest
	var remote: Callable = FarmCommands.remote
	var answers: Array = [false]
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		while not answers[0]:
			await tree.process_frame
		return ""
	MealBuffs.clear()
	var me: String = GameState.local_player_id
	var screen: CoffeeTruckUI = CoffeeTruckUI.new()
	tree.root.add_child(screen)
	var previous := CoopWalkers.coffee_order_visit
	CoopWalkers.coffee_order_visit = -1
	screen._buy()
	var remembered := CoopWalkers.coffee_order_visit == CoopWalkers.coffee_visit
	CoopWalkers.coffee_order_visit = previous
	# There is no truck here, so the screen would close itself on its next frame.
	screen.close()
	for i: int in 3:
		await tree.process_frame
	var problem: String = ""
	if not remembered:
		problem = "The order should remember this visit before the answer arrives."
	elif not is_instance_valid(screen) or screen.is_queued_for_deletion():
		problem = "The screen should wait for the host's answer."
	elif MealBuffs.remaining(me, MealBuffs.MOVE_SPEED) > 0.0:
		problem = "Nothing is sold before the host says so."
	answers[0] = true
	for i: int in 4:
		await tree.process_frame
	if problem == "" and MealBuffs.remaining(me, MealBuffs.MOVE_SPEED) <= 0.0:
		problem = "A coffee that was paid for should give its boost."
	if problem == "" and is_instance_valid(screen):
		problem = "With the answer in and the hatch out of reach the screen should close."
	if is_instance_valid(screen):
		screen.free()
	MealBuffs.clear()
	FarmCommands.guest = guest
	FarmCommands.remote = remote
	return problem
