extends RefCounted
## The camp radio (slice 417) on the real farm scene: the prompt, E, and both quests played
## through with the screen's own buttons.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const Rules: GDScript = preload("res://tests/test_ring_case.gd")
const SORT: Array[String] = ["rooms_room", "rooms_unit", "units_room", "units_unit"]
const PLOT: Array[String] = ["slope_-10", "slope_10", "doubt_-1", "doubt_1", "days"]
const SCRUB: Array[String] = ["scrub_-100", "scrub_-10", "scrub_-1", "scrub_1", "scrub_10", "scrub_100", "scrub"]
const PLACES: Array[String] = ["places_-10", "places_-1", "places_1", "places_10", "places"]


func _on_the_farm(body: Callable) -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameState.groundfall_state = Rules.LANDED.duplicate(true)
	for id: String in [RingCase.QUEST, RingCase.STAY_QUEST]:
		GameState.quest_state.erase(id)
	var farm: Node = await world._open_farm()
	var problem: String = await body.call(world, farm)
	for screen: Node in world._tree().get_nodes_in_group(RingUI.GROUP):
		screen.free()
	GameState.groundfall_state = {}
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.morning_waits = waits
	return problem


func _call() -> void:
	GameState.quest_state[RingCase.QUEST] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	GameState.quests_changed.emit()


func _open(world: ClaimWorld) -> RingUI:
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	return world._tree().get_first_node_in_group(RingUI.GROUP) as RingUI


func _live(screen: RingUI) -> Array:
	return screen._buttons.keys().filter(func(key: String) -> bool: return screen.button_for(key) != null)


## Every label on show, joined.
func _words(screen: RingUI) -> String:
	var out: PackedStringArray = []
	for label: Label in screen.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			out.append(label.text)
	return "\n".join(out)


## Presses `key` `times` and says what is wrong with the screen after it, or "".
func _press(world: ClaimWorld, screen: RingUI, key: String, live: Array, sound: String = "", times: int = 1) -> String:
	screen._sound.stream = null
	for i: int in times:
		var button: Button = screen.button_for(key)
		if button == null:
			return "'%s' can't be pressed; live: %s" % [key, _live(screen)]
		button.pressed.emit()
	await world._frames(3)
	var now: Array = _live(screen)
	var want: Array = live.duplicate()
	now.sort()
	want.sort()
	if now != want:
		return "After %s these are live: %s, not %s. (%s)" % [key, now, want, screen._message.text]
	if screen._sound.stream != (null if sound == "" else RingUI.SOUNDS[sound]):
		return "%s should sound '%s'." % [key, sound]
	var extent: Vector2 = screen.get_viewport().get_visible_rect().size
	if screen._panel.size.x > extent.x or screen._panel.size.y > extent.y:
		return "After %s the screen is larger than the window: %s in %s" % [key, screen._panel.size, extent]
	if _words(screen).contains("%s") or _words(screen).contains("[PLACEHOLDER]"):
		return "After %s a line isn't filled in." % key
	return ""


func test_both_quests_play_through_on_the_screen() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		await world._stand(RingCase.RADIO_AT)
		if farm._ring_target().size() > 0 or await _open(world) != null:
			return "Nobody has called, so there is nothing to answer."
		_call()
		await world._frames(3)
		if not farm._groundfall_camp._radio_label.visible or RingUI.verb() != RingCase.line("verb_called"):
			return "The radio should be marked and ask to be answered."
		var screen: RingUI = await _open(world)
		if screen == null or not RoverController.input_blocked:
			return "E should answer the radio."
		if _live(screen) != ["answer"] or not _words(screen).contains("53"):
			return "The call says the wall gives 53 days: %s" % _words(screen)
		var asks: Array = RingCase.ASKS.duplicate()
		var why: String = await _press(world, screen, "answer", asks, "page")
		if why == "" and (RingUI.cell_text("hall", "wall") != "4700" or RingUI.cell_text("hall", "portable") != "?" or RingUI.cell_text("green", "wall") != "?" or _words(screen).contains("6500")):
			why = "Only what Quade has read is on the table."
		for ask: String in ["again", "photo"]:
			if why == "":
				why = await _press(world, screen, ask, asks, "page")
		if why == "":
			why = await _press(world, screen, "swap", SORT, "read")
		if why == "" and screen._cell_labels[1].text != "6500":
			why = "After the swap the table should be full."
		for turn: Array in [["rooms_unit", SORT], ["units_room", SORT + ["sort"]]]:
			if why == "":
				why = await _press(world, screen, turn[0], turn[1])
		if why == "":
			why = await _wrong(world, screen, "sort", SORT + ["sort"])
		for turn: Array in [["rooms_room", SORT + ["sort"], ""], ["units_unit", SORT + ["sort"], ""], ["sort", ["span"], "good"], ["span", PLOT, "good"]]:
			if why == "":
				why = await _press(world, screen, turn[0], turn[1], turn[2])
		if why == "":
			why = await _wrong(world, screen, "days", PLOT)
		if why == "":
			why = await _press(world, screen, "slope_10", PLOT, "", 4)
		if why == "" and (not screen._reach.text.contains("35") or screen._plot.slope != 100.0):
			why = "At 100 a day the line meets the limit in 35 days: " + screen._reach.text
		if why == "":
			why = await _wrong(world, screen, "days", PLOT)
		if why == "":
			why = await _press(world, screen, "doubt_1", PLOT, "", 3)
		if why == "":
			why = await _press(world, screen, "days", SCRUB, "good")
		if why == "":
			why = await _wrong(world, screen, "scrub", SCRUB)
		for turn: Array in [["scrub_100", 2], ["scrub_-10", 2]]:
			if why == "":
				why = await _press(world, screen, turn[0], SCRUB, "", turn[1])
		if why == "":
			why = await _press(world, screen, "scrub", PLACES, "good")
		if why == "":
			why = await _wrong(world, screen, "places", PLACES)
		if why == "":
			why = await _press(world, screen, "places_-10", PLACES, "", 7)
		if why == "":
			why = await _press(world, screen, "places", ["tell"], "good")
		if why == "" and farm._groundfall_camp._people["tamsin"].position != ClaimPatch.ground(RingCase.TAMSIN_AT):
			why = "Tamsin should walk over to the radio to say it."
		if why == "":
			why = await _press(world, screen, "tell", [], "good")
		if why == "" and (GameState.ring_stage != "told" or not _words(screen).contains("170") or not _words(screen).contains("70")):
			why = "The ring should hear 170 can stay and 70 come down: " + _words(screen)
		if why != "":
			return why
		screen._close.pressed.emit()
		await world._frames(3)
		if is_instance_valid(screen) or RoverController.input_blocked:
			return "Closing should give the controls back."
		screen = await _open(world)
		return "" if screen != null and _live(screen) == [] and _words(screen).contains(PlayerText.glue(RingCase.after_line(GameClock.get_day_index()))) else "Afterwards the radio still talks."
	)


## The answer on the screen is wrong: 1 h once, then the same press is free.
func _wrong(world: ClaimWorld, screen: RingUI, key: String, live: Array) -> String:
	var step: int = RingCase.step_of(GameState)
	var said: String = ""
	for again: bool in [false, true]:
		var why: String = await _press(world, screen, key, live, "bad")
		if why != "":
			return why
		if again and screen._message.text != said:
			return "The same hint should show again."
		said = screen._message.text
	return "" if said != "" and RingCase.step_of(GameState) == step + 1 else "The same wrong answer should be charged once."


func test_a_friends_step_replaces_the_old_message() -> String:
	return await _on_the_farm(func(world: ClaimWorld, _farm: Node) -> String:
		_call()
		await world._stand(RingCase.RADIO_AT)
		await world._frames(3)
		var screen: RingUI = await _open(world)
		if screen == null:
			return "The screen should open."
		screen._step("answer")
		await world._frames(3)
		var said: String = screen._message.text
		GameState.groundfall_changed.emit()
		if said == "" or screen._message.text != said:
			return "Your own answer should stand until something moves on."
		GameState.groundfall_state[RingCase.KEY].step += 1
		GameState.groundfall_changed.emit()
		return "" if screen._message.text == PlayerText.glue(RingUI._opening()) and screen._message.text != said else "A friend's step should replace the old message: " + screen._message.text
	)


func test_tamsin_is_spoken_to_where_she_stands() -> String:
	return await _on_the_farm(func(_world: ClaimWorld, _farm: Node) -> String:
		var home: Vector2 = GroundfallCamp.STAND_AT["tamsin"]
		if GroundfallCamp.person_near(home) != "tamsin":
			return "Before the number she stands by the pod."
		GameState.groundfall_state = { RingCase.KEY: { "step": 9, "swapped": true, "sorted": true, "span": true, "days": 35, "doubt": 4, "scrub": 205, "places": 170, "told": -1 } }
		if GameState.ring_stage != "places_known":
			return "The test's state should be the last step before telling, not %s." % GameState.ring_stage
		return "" if GroundfallCamp.person_near(RingCase.TAMSIN_AT) == "tamsin" and GroundfallCamp.person_near(home) != "tamsin" else "At the radio, she isn't at the pod any more."
	)


func test_the_screen_closes_when_the_player_leaves_or_the_farm_changes() -> String:
	return await _on_the_farm(func(world: ClaimWorld, _farm: Node) -> String:
		_call()
		for way: String in ["escape", "walk", "load"]:
			await world._stand(RingCase.RADIO_AT)
			await world._frames(3)
			var screen: RingUI = await _open(world)
			if screen == null:
				return "The screen should open (%s)." % way
			match way:
				"escape":
					world._tree().root.push_input(world._press(KEY_ESCAPE))
				"walk":
					await world._stand(RingCase.RADIO_AT + Vector2(15, 10))
				"load":
					GameState.groundfall_state = {}
					GameState.groundfall_changed.emit()
			await world._frames(3)
			if is_instance_valid(screen) or RoverController.input_blocked:
				return "Closing by %s should give the controls back." % way
		return ""
	)
