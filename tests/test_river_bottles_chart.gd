extends RefCounted
## The bottle chart screen and the names board (slice 754). Every global touched is saved first
## and put back, also when a check fails.

const Rules: GDScript = preload("res://scripts/world/river_bottles.gd")
const View: GDScript = preload("res://scripts/world/bottle_view.gd")
const World: GDScript = preload("res://tests/test_claim_world.gd")
const REEDS := Vector2(-49, 29)

signal released


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _stick(value: float) -> InputEventJoypadMotion:
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = value
	return stick


# Runs body(world, farm, chart, said) with the farm open and the walker at the reeds.
func _chart_run(body: Callable) -> String:
	var world: World = World.new()
	var held: Dictionary = world._saved()
	var paused: bool = GameClock.paused
	var book: Dictionary = GameState.bottle_post
	var remote: Callable = FarmCommands.remote
	var waiting: bool = FarmCommands._waiting
	var list: Callable = Pads.list
	var note: Variant = CoopScenes.get(&"_note")
	var scale: float = _tree().root.content_scale_factor
	var said: Array[String] = []
	var listen: Callable = func(text: String) -> void: said.append(text)
	GameState.phone_message.connect(listen)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 22)
	var farm: Node = await world._open_farm()
	await world._stand(REEDS)
	var post: Node = farm._bottles
	post.refresh()
	var chart: Node = farm.find_child("BottleChart", true, false)
	var why: String = "No bottle in reach."
	if post.target() >= 0:
		var got: Variant = await body.call(world, farm, chart, said)
		why = got if got is String else "Stopped early."
	released.emit()
	Input.parse_input_event(_stick(0.0))
	Input.flush_buffered_events()
	if PlaytestNotes._box != null:
		PlaytestNotes._box.hide()
	PlaytestNotes._closing = false
	GameState.phone_message.disconnect(listen)
	world._end_farm(farm)
	world._put_back(held)
	RoverController.input_blocked = false
	GameState.bottle_post = book
	FarmCommands.remote = remote
	FarmCommands._waiting = waiting
	Pads.list = list
	CoopScenes.set(&"_note", note)
	GameClock.paused = paused
	_tree().root.content_scale_factor = scale
	return why


func _right(chart: Node) -> int:
	return Rules.answer(chart.day, chart.slot, GameState.world_seed)


func _later(answer: String) -> Callable:
	return func(_action: StringName, _args: Array) -> String: return answer


func test_answer_before_the_sync() -> String:
	return await _chart_run(func(_world: World, _farm: Node, chart: Node, _said: Array[String]) -> String:
		var book: Dictionary = GameState.bottle_post
		for answer: String in ["", Rules.ALREADY]:
			chart._reset()
			GameState.bottle_post = book
			chart.open()
			FarmCommands.guest = true
			FarmCommands.remote = _later(answer)
			chart.send(_right(chart))
			FarmCommands.guest = false
			if not chart.paid or chart.retry.visible or not chart.close.has_focus() or chart.message.text != "Saved. Waiting for the letter.":
				return "After '%s': paid %s, retry %s, close focused %s, '%s'." % [answer, chart.paid, chart.retry.visible, chart.close.has_focus(), chart.message.text]
			GameState.bottle_post = {"total": 1, "readers": {GameState.local_player_id: PackedInt32Array([3 * chart.day + chart.slot])}}
			GameState.bottles_changed.emit()
			if chart.message.text != Rules.LETTERS[0]:
				return "The letter didn't arrive after '%s'." % answer
		return "")


func test_wrong_bay_and_unsaved_try() -> String:
	return await _chart_run(func(_world: World, _farm: Node, chart: Node, _said: Array[String]) -> String:
		chart.open()
		var right: int = _right(chart)
		var wrong: int = (right + 1) % 3
		var other: int = (right + 2) % 3
		FarmCommands.guest = true
		FarmCommands.remote = _later(Rules.WRONG)
		chart.send(wrong)
		var first: String = ""
		if not chart.bays[wrong].disabled or chart.message.text != Rules.WRONG or chart.retry.visible or chart.pick != -1 or chart.waiting:
			first = "Wrong bay: disabled %s, '%s', retry %s, pick %d." % [chart.bays[wrong].disabled, chart.message.text, chart.retry.visible, chart.pick]
		FarmCommands.remote = _later("Stand on the riverbank.")
		chart.send(other)
		FarmCommands.guest = false
		if first != "":
			return first
		if chart.message.text != "This try wasn't saved. Stand on the riverbank." or chart.retry.visible or chart.pick != -1 or chart.waiting or chart.bays[other].disabled:
			return "Unsaved try: '%s', retry %s, pick %d." % [chart.message.text, chart.retry.visible, chart.pick]
		return "")


func test_dawn_with_a_lost_answer() -> String:
	return await _chart_run(func(_world: World, _farm: Node, chart: Node, said: Array[String]) -> String:
		chart.open()
		FarmCommands.guest = true
		FarmCommands.remote = _later(ZonePresence.NO_ANSWER)
		chart.send(_right(chart))
		FarmCommands.guest = false
		if chart.pick != _right(chart) or not chart.retry.visible or chart.waiting:
			return "The lost answer wasn't kept."
		said.clear()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(chart.day + 1, 8)
		chart._process(0.1)
		if chart.page.visible or said != ["New day. The last chart was not confirmed."] or chart.pick != -1:
			return "Dawn with a lost answer said %s." % [said]
		# While a reply is truly on its way the old wording is right.
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 22)
		chart._reset()
		chart.open()
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> String:
			await released
			return ""
		chart.send(_right(chart))
		FarmCommands.guest = false
		said.clear()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(chart.day + 1, 8)
		chart._process(0.1)
		var line: String = said[0] if said.size() == 1 else str(said)
		released.emit()
		return "" if line == "New day! The last chart hasn't been confirmed yet." else "Dawn with a reply on its way said %s." % line)


func test_reply_in_flight_over_a_load_and_a_lost_session() -> String:
	return await _chart_run(func(world: World, _farm: Node, chart: Node, said: Array[String]) -> String:
		var slow: Callable = func(_action: StringName, _args: Array) -> String:
			await released
			return ""
		chart.open()
		FarmCommands.guest = true
		FarmCommands.remote = slow
		chart.send(_right(chart))
		FarmCommands.guest = false
		if not chart.waiting:
			return "The reply wasn't in flight."
		GameState.farm_loaded.emit()
		released.emit()
		if chart.waiting or chart.paid or chart.page.visible or not said.is_empty() or chart.pick != -1:
			return "A reply from the old farm landed: waiting %s, paid %s, said %s." % [chart.waiting, chart.paid, said]
		await world._stand(REEDS)
		chart.post.refresh()
		chart.open()
		if not chart.page.visible:
			return "Reopen failed: available %s, target %d, blocked %s." % [chart._available(), chart.post.target(), chart._blocked()]
		FarmCommands.guest = true
		FarmCommands.remote = slow
		chart.send(_right(chart))
		FarmCommands.guest = false
		CoopSync.stopped.emit("")
		if chart.page.visible or RoverController.input_blocked or not chart.waiting:
			return "Losing the session: page %s, blocked %s, waiting %s." % [chart.page.visible, RoverController.input_blocked, chart.waiting]
		released.emit()
		if chart.waiting or chart.page.visible or RoverController.input_blocked or said != ["Saved. Waiting for the letter."]:
			return "The late reply said %s." % [said]
		return "")


func test_stick_held_at_open() -> String:
	return await _chart_run(func(_world: World, _farm: Node, chart: Node, _said: Array[String]) -> String:
		Pads.list = func() -> Array[int]: return [0]
		Input.parse_input_event(_stick(0.9))
		Input.flush_buffered_events()
		chart.open()
		var at: Array[bool] = []
		for lean: float in [0.9, 0.95, 0.0, 0.9]:
			chart._input(_stick(lean))
			at.append(chart.bays[1].has_focus())
		return "" if at == [false, false, false, true] else "The held stick moved focus: %s." % [at])


func test_no_chart_while_typing() -> String:
	return await _chart_run(func(_world: World, _farm: Node, chart: Node, _said: Array[String]) -> String:
		if PlaytestNotes._box == null:
			return "No note box to type in."
		PlaytestNotes._box.show()
		if not PlaytestNotes.is_typing():
			return "The note box isn't typing."
		chart.open()
		if chart.page.visible:
			return "The chart opened over the note box."
		PlaytestNotes._box.hide()
		chart.open()
		if not chart.page.visible:
			return "The chart didn't open."
		PlaytestNotes._box.show()
		var before: String = chart.message.text
		chart.send(_right(chart))
		var typed := InputEventKey.new()
		typed.keycode = KEY_ESCAPE
		typed.physical_keycode = KEY_ESCAPE
		typed.pressed = true
		chart._input(typed)
		var still: bool = chart.page.visible and not chart.waiting and chart.message.text == before
		PlaytestNotes._box.hide()
		PlaytestNotes._closing = false
		return "" if still else "Typing still reached the chart.")


func test_names_follow_rename_join_and_leave() -> String:
	var held_book: Dictionary = GameState.bottle_post
	var held_loads: Dictionary = GameState.player_loadouts
	var held_players: Array[String] = CoopSession.players.duplicate()
	GameState.bottle_post = {"total": 60, "readers": {"player_5": PackedInt32Array([1, 2, 3]), "player_6": PackedInt32Array([4, 5])}}
	GameState.player_loadouts = {}
	CoopSession.players.assign(["player_5"])
	var post: Node3D = View.new()
	_tree().root.add_child(post)
	var seen: Array[String] = [post.names.text]
	GameState.player_loadouts = {"player_5": {"name": "Ada"}, "player_6": {"name": "Ada"}}
	GameState.loadouts_changed.emit()
	seen.append(post.names.text)
	CoopSession.players.assign(["player_5", "player_6"])
	CoopSession.player_joined.emit("player_6")
	seen.append(post.names.text)
	CoopSession.players.assign(["player_5"])
	CoopSession.player_left.emit("player_6")
	seen.append(post.names.text)
	GameState.player_loadouts = {"player_5": {"name": "Bo"}}
	GameState.loadouts_changed.emit()
	seen.append(post.names.text)
	_tree().root.remove_child(post)
	post.free()
	GameState.bottle_post = held_book
	GameState.player_loadouts = held_loads
	CoopSession.players.assign(held_players)
	var want: Array[String] = ["TOP READERS\nPLAYER 5\nPLAYER 6", "TOP READERS\nAda\nAda (6)", "TOP READERS\nAda (5)\nAda (6)", "TOP READERS\nAda\nAda (6)", "TOP READERS\nBo\nPLAYER 6"]
	return "" if seen == want else "The names board said %s." % [seen]
