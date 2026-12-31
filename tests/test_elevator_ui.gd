extends RefCounted
## Slice 533: the port page and the sheet, opened in the real rooms and worked by key and pad.
## Every global touched is saved first and put back.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const Books: GDScript = preload("res://tests/test_elevator_case.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const LOBBY: String = ElevatorRooms.LOBBY_ID
const CAR: String = ElevatorRooms.CAR_ID
const RIGHT: Array = ["f1", "f3", "f2", "f4", "f5"]

var _books: Books = Books.new()
var _text: TextSize = TextSize.new()
var _world: ClaimWorld = ClaimWorld.new()


func _in_room(id: String, stage: String, body: Callable) -> String:
	var saved: Dictionary = _world._saved()
	var held: Array = [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, ZoneDepth.arrive_at, ZoneDepth.arrive_pending,
		ZoneDepth.arrive_from, GameClock.morning_waits, GameClock.paused, RoverController.input_blocked, FarmCommands.remote]
	FarmCommands.guest = false
	GameState.set_world_seed(533)
	GameState.local_player_id = GameState.HOST_PLAYER_ID
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameClock.paused = true
	GameState.rover_zone = VallesDepth.ZONE
	GameState._set_place(GameState.HOST_PLAYER_ID, VallesDepth.ZONE, 0)
	GameState.elevator_state = _state(stage)
	ElevatorSheetUI._kept = {}
	WalkAreaScene.begin(id, Transform3D.IDENTITY)
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	_world._tree().root.add_child(scene)
	await _world._frames(3)
	var problem: Variant = await body.call(scene)
	scene.free()
	await _world._frames(1)
	ElevatorSheetUI._kept = {}
	RoverController.input_blocked = held[7]
	FarmCommands.remote = held[8]
	GameClock.morning_waits = held[5]
	GameClock.paused = held[6]
	_world._put_back(saved)
	WalkAreaScene.area_id = held[0]
	WalkAreaScene.arrive_cell = held[1]
	ZoneDepth.arrive_at = held[2]
	ZoneDepth.arrive_pending = held[3]
	ZoneDepth.arrive_from = held[4]
	return problem if problem is String else "The check stopped early."


func _state(stage: String) -> Dictionary:
	var state: Dictionary = ElevatorCase.clean()
	state.stage = stage
	state.weights = 1200
	state.matched = stage in ["ordered", "measured"]
	state.readings = _books._rows()
	if stage == "measured":
		state.sheet = _books._sheet()
	return state


## Stands at the station and presses E, as a player does.
func _open(scene: WalkAreaScene, station: String) -> ElevatorPage:
	scene.walker.position = scene.area.cell_to_world(ElevatorRooms.CELLS[scene.area.id][station])
	await _world._frames(3)
	scene.use_nearest()
	await _world._frames(3)
	return _page(scene)


func _page(scene: WalkAreaScene) -> ElevatorPage:
	for child: Node in scene.get_children():
		if child is ElevatorPage and not child.is_queued_for_deletion():
			return child
	return null


func _focus() -> Control:
	return _world._tree().root.gui_get_focus_owner()


## Focus on the button, then Enter or the pad's A.
func _press(page: ElevatorPage, key: String, pad: bool = false) -> void:
	page._buttons[key].grab_focus()
	await _again(pad)


func _again(pad: bool = false) -> void:
	for down: bool in [true, false]:
		var event: InputEvent = InputEventJoypadButton.new() if pad else InputEventKey.new()
		if pad:
			event.button_index = JOY_BUTTON_A
		else:
			event.keycode = KEY_ENTER
			event.physical_keycode = KEY_ENTER
		event.pressed = down
		_world._tree().root.push_input(event)
	await _world._frames(2)


func _hang(page: ElevatorPage, order: Array) -> void:
	page._draft.tags = order.duplicate()
	page._refresh()


## Everything on the page that a player set or was told.
func _shown(page: ElevatorSheetUI) -> String:
	return var_to_str([page._draft, page._numbers["bottom"].text, page._numbers["top"].text, page._share.text, page._strip_words.text])


func test_every_page_fits_at_each_text_size() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		for case: Array in [["running", LOBBY, "card"], ["ordered", LOBBY, "card"], ["measured", LOBBY, "card"], ["running", LOBBY, "port"], ["running", "elevator_f5", "gauge"]]:
			var why: String = await _text._at(size, func() -> String:
				return await _in_room(case[1], case[0], func(scene: WalkAreaScene) -> String:
					for i: int in 30:  # A full list, with long names.
						GameState.elevator_state.readings.append(_books._row("f5", "second", 6 * 1440 + i))
					var page: ElevatorPage = await _open(scene, case[2])
					if page == null:
						return "Nothing opened."
					for long: String in ["", ElevatorCase.hint("sheet", { "slip": "missing", "place": "f5" })]:
						page._say(long)
						for place: String in ElevatorCase.FLOORS:
							if page is ElevatorSheetUI:
								page._draft.heights[place] = 9999
								page._pick(place)
							await _world._frames(2)
							var problem: String = _text._outside(page)
							if problem != "":
								return problem
							for button: Button in page._buttons.values():
								if button.is_visible_in_tree() and button.get_minimum_size().x > button.size.x + 0.5:
									return "'%s' is cut." % button.text
					return ""))
			if why != "":
				return "%s at %s: %s" % [case, size, why]
	return ""


func test_reading_at_the_port_by_key_and_pad() -> String:
	return await _in_room("elevator_f3", "running", func(scene: WalkAreaScene) -> String:
		GameState.elevator_state.readings.clear()
		var page := await _open(scene, "port") as ElevatorPortUI
		if page == null or not RoverController.input_blocked or _focus() != page._buttons["read"]:
			return "E at the port should open its page with the focus on reading."
		if page._number.text != ElevatorPage.line("no_number") or not page._empty.visible or not page._where.text.contains("Floor 3"):
			return "Before a reading: %s, %s." % [page._number.text, page._where.text]
		await _press(page, "read")
		var row: Dictionary = GameState.elevator_state.readings[0]
		if page._number.text != SP811.integer(row.pa) + " Pa" or page._dial.pa != row.pa or page._where.text != "Floor 3, Day 7, 08:00":
			return "After it: %s, %s." % [page._number.text, page._where.text]
		var cells: Array = page._cells.slice(0, 5).map(func(label: Label) -> String: return label.text)
		if cells != ["Floor 3", "Day 7, 08:00", SP811.integer(row.pa) + " Pa", "outside", CoopUI.player_name(row.by)]:
			return "The list says %s." % [cells]
		await _again()
		if GameState.elevator_state.readings.size() != 1 or _focus() != page._buttons["read"]:
			return "The same minute again should add nothing and keep the focus."
		GameClock.elapsed_days += 1.0 / 1440.0
		await _press(page, "read", true)
		if GameState.elevator_state.readings.size() != 2 or page._cells[1].text != "Day 7, 08:01":
			return "The pad's reading should be on top: %s." % page._cells[1].text
		_world._tree().root.push_input(_world._press(KEY_ESCAPE))
		await _world._frames(2)
		return "" if _page(scene) == null and not RoverController.input_blocked else "Escape should close it and let the player walk."
	)


func test_the_gauge_is_hard_over_and_midnight_is_no_new_day() -> String:
	return await _in_room("elevator_f3", "running", func(scene: WalkAreaScene) -> String:
		GameState.elevator_state.readings.clear()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 0.5) + (1.0 if GameClock.elapsed_at_hour(7, 0.5) < 6.0 else 0.0)
		var page := await _open(scene, "gauge") as ElevatorPortUI
		await _press(page, "read")
		if not is_equal_approx(page._dial.turn(), ElevatorPortUI.Dial.SWING) or page._cells[3].text != "room":
			return "Room air should drive the needle hard over: %s." % page._dial.turn()
		return "" if GameClock.format_now().containsn("day 7") and page._where.text.contains("Day 7, 00:30") else "The page says %s, the clock %s." % [page._where.text, GameClock.format_now()]
	)


func test_a_long_list_goes_back_and_starts_again() -> String:
	return await _in_room("elevator_f3", "running", func(scene: WalkAreaScene) -> String:
		var page := await _open(scene, "port") as ElevatorPortUI
		var first: String = page._cells[1].text
		if not page._buttons["older"].visible or page._cells[0].text != "Lobby" and page._cells[0].text != ElevatorPage.floor_name("lobby"):
			return "Ten readings are two pages, the newest first: %s." % page._cells[0].text
		await _press(page, "older")
		if page._cells[1].text == first or page._cells[10].text != "":
			return "The second page has two rows."
		await _press(page, "older", true)
		return "" if page._cells[1].text == first else "After the last page comes the newest again."
	)


func test_a_friends_reading_shows_and_moves_no_dial() -> String:
	return await _in_room(LOBBY, "running", func(scene: WalkAreaScene) -> String:
		var row: Dictionary = _books._row("f1", "first", 7 * 1440)
		var page: ElevatorPage = await _open(scene, "port")
		page._buttons["sheet"].grab_focus()
		GameState.elevator_state.readings.append(row.duplicate())
		GameState.elevator_changed.emit()
		if page._cells[2].text != SP811.integer(row.pa) + " Pa" or _focus() != page._buttons["sheet"] or page._dial.pa == row.pa:
			return "A friend's reading at f1 should be in the list at once, not on this dial."
		page.queue_free()
		await _world._frames(2)
		page = await _open(scene, "card")
		await _press(page, "bottom_10")
		await _press(page, "top_-1")
		await _press(page, "f1")
		await _press(page, "bottom_10")
		var before: String = _shown(page)
		var words: String = page._pair.text
		GameState.elevator_state.readings.append(_books._row("lobby", "first", 7 * 1440 + 3))
		GameState.elevator_changed.emit()
		if _shown(page) != before:
			return "A friend's reading moved a dial."
		return "" if page._pair.text != words and page._pair.text.contains("3 minutes") else "The new pair should show: %s." % page._pair.text
	)


func test_each_button_of_the_sheet_by_key_and_pad() -> String:
	for stage: String in ["running", "ordered"]:
		for pad: bool in [false, true]:
			var why: String = await _in_room(LOBBY, stage, func(scene: WalkAreaScene) -> String:
				var page := await _open(scene, "card") as ElevatorSheetUI
				if page == null or _focus() != page._buttons["f1"]:
					return "The card should open on the picked floor."
				if stage == "running" and (page._dials.visible or not page._tags.visible) or stage == "ordered" and (page._tags.visible or not page._dials.visible):
					return "The wrong answer is asked for."
				for key: String in page._buttons:
					if key in ["f1", "file", "close"] or not page._buttons[key].is_visible_in_tree():
						continue
					if key == "use":
						page._nudge("top", 1)
					if key.begins_with("height_-"):
						page._draft.heights[page._draft.floor] = 500
						page._refresh()
					if page._buttons[key].disabled:
						return "%s is grey." % key
					var before: String = _shown(page)
					await _press(page, key, pad)
					if _shown(page) == before or _focus() != page._buttons[key]:
						return "%s did nothing, or lost the focus." % key
				await _press(page, "close", pad)
				return "" if _page(scene) == null and not RoverController.input_blocked else "Close should close it.")
			if why != "":
				return "%s, pad %s: %s" % [stage, pad, why]
	return ""


func test_every_button_is_reached_with_the_arrows() -> String:
	for case: Array in [["running", "card"], ["ordered", "card"], ["running", "port"]]:
		var why: String = await _in_room(LOBBY, case[0], func(scene: WalkAreaScene) -> String:
			var page: ElevatorPage = await _open(scene, case[1])
			if page is ElevatorSheetUI:
				_hang(page, ["f1", "f2", "f3", "f4", "f5"])
				page._draft.heights = _books._sheet()
				page._refresh()
				await _world._frames(2)
			var seen: Array[Control] = [_focus()]
			var next: int = 0
			while next < seen.size():
				for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
					var to: Control = seen[next].find_valid_focus_neighbor(side)
					if to != null and to not in seen:
						if not page.is_ancestor_of(to):
							return "The arrows leave the page."
						seen.append(to)
				next += 1
			for key: String in page._buttons:
				if PadPlace.can_press(page._buttons[key]) and page._buttons[key] not in seen:
					return "%s can't be reached." % key
			return "")
		if why != "":
			return "%s: %s" % [case, why]
	return ""


func test_the_numbers_are_as_read_and_never_judged() -> String:
	return await _in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
		var page := await _open(scene, "card") as ElevatorSheetUI
		await _press(page, "f5")
		var pair: Dictionary = ElevatorCase.pair(GameState.elevator_state.readings, "f5", 5)
		for part: String in [SP811.integer(pair.top.pa) + " Pa", SP811.integer(pair.bottom.pa) + " Pa", "first barometer", "second barometer", "0 minutes"]:
			if not page._pair.text.contains(part):
				return "The pair doesn't say '%s': %s" % [part, page._pair.text]
		var share: float = float(pair.top.pa) / pair.bottom.pa
		if not page._share.text.contains(SP811.number(share, 3)) or page._draft.mars or page._strip.heading() != "EARTH, 8.4 km":
			return "The strip starts Earth side up: %s, %s." % [page._share.text, page._strip.heading()]
		for scale_m: float in [8400.0, 11100.0]:
			var height: int = roundi(-scale_m * log(share) / 10.0) * 10
			if not page._strip_words.text.contains(SP811.integer(height) + " m"):
				return "The strip says %s, not %d." % [page._strip_words.text, height]
			await _press(page, "take")
			if page._draft.heights.f5 != height:
				return "Taking it from the strip wrote %s." % page._draft.heights.f5
			await _press(page, "turn")
		if page._strip.heading() != "EARTH, 8.4 km":
			return "Turned twice, it is Earth again."
		page._draft.heights.f5 = 9950
		await _press(page, "height_100")
		if page._draft.heights.f5 != 9999:
			return "A height ends at 9999."
		page._draft.heights.f5 = 50
		await _press(page, "height_-100")
		if page._draft.heights.f5 != 0:
			return "A height ends at 0."
		page._draft.bottom = 0
		page._refresh()
		return "" if page._share.text == ElevatorPage.line("no_share") and page._buttons["take"].disabled else "Nothing can be taken from an empty strip."
	)


func test_a_missing_reading_is_named() -> String:
	return await _in_room(LOBBY, "running", func(scene: WalkAreaScene) -> String:
		var page := await _open(scene, "card") as ElevatorSheetUI
		var up: Dictionary = _books._row("f1", "first", 100)
		var down: Dictionary = _books._row("lobby", "first", 175)
		for case: Array in [[[], "neither there nor in the lobby"], [[up], "in the lobby yet"], [[down], "there yet"], [[up, down], "75 minutes apart"],
				[[_books._row("f1", "first", 100, false), down], "there yet"]]:
			GameState.elevator_state.readings = case[0].duplicate(true)
			GameState.elevator_changed.emit()
			if not page._pair.text.contains(case[1]) or not page._buttons["use"].disabled:
				return "%s: %s" % [case[1], page._pair.text]
		return ""
	)


func test_a_wrong_order_leaves_its_hint_and_a_harmless_focus() -> String:
	return await _in_room(LOBBY, "running", func(scene: WalkAreaScene) -> String:
		var page := await _open(scene, "card") as ElevatorSheetUI
		if not page._buttons["file"].disabled:
			return "Empty hooks can't be filed."
		_hang(page, ["f1", "f2", "f3", "f4", "f5"])
		var now: float = GameClock.elapsed_days
		await _press(page, "file")
		var hint: String = page._message.text
		var before: String = _shown(page)
		if not hint.contains("on the wrong hook") or GameState.elevator_state.miss != 1 or not page._buttons["file"].disabled:
			return "The wrong order: '%s'." % hint
		if _focus() != page._harmless() or _focus() == page._close:
			return "The focus went to %s." % _focus()
		await _again()
		await _again(true)
		if page._message.text != hint or _shown(page) != before or GameState.elevator_state.miss != 1 or absf(GameClock.elapsed_days - now - 1.0 / 24.0) > 1.0e-6:
			return "A second press did something: '%s'." % page._message.text
		page.queue_free()
		await _world._frames(2)
		page = await _open(scene, "card") as ElevatorSheetUI
		if page._message.text != hint or not page._buttons["file"].disabled or not page._misses.text.contains("1"):
			return "Opened again it says '%s'." % page._message.text
		# Another floor picked is no change, a tag moved is, and moved back it is the same again.
		await _press(page, "f2")
		if not page._buttons["file"].disabled:
			return "Picking a floor changes no answer."
		await _press(page, "tag_2")
		if page._draft.tags != RIGHT or page._buttons["file"].disabled:
			return "Moving a tag should swap the two and free the answer: %s." % [page._draft.tags]
		await _press(page, "tag_1")
		if not page._buttons["file"].disabled:
			return "It is the wrong one again."
		page.queue_free()
		await _world._frames(2)
		page = await _open(scene, "card") as ElevatorSheetUI
		if page._message.text != hint:
			return "The hint should not depend on the entry."
		await _press(page, "tag_2")
		await _press(page, "file")
		if GameState.elevator_state.stage != "ordered" or page._message.text != PlayerText.glue(ElevatorSheet.line("order_right")) or _focus() != page._harmless():
			return "The right order: %s, '%s', %s." % [GameState.elevator_state.stage, page._message.text, _focus()]
		await _again()
		return "" if page._message.text == PlayerText.glue(ElevatorSheet.line("order_right")) and page._dials.visible else "A second Enter wiped it."
	)


func test_an_older_save_has_no_hint_yet() -> String:
	return await _in_room(LOBBY, "running", func(scene: WalkAreaScene) -> String:
		var page := await _open(scene, "card") as ElevatorSheetUI
		_hang(page, ["f1", "f2", "f3", "f4", "f5"])
		await _press(page, "file")
		page.queue_free()
		await _world._frames(2)
		GameState.elevator_state.miss = 0
		page = await _open(scene, "card") as ElevatorSheetUI
		if page._message.text != "" or page._buttons["file"].disabled or page._misses.text != "":
			return "That answer was never given in this save."
		page.queue_free()
		await _world._frames(2)
		GameState.elevator_state.miss = 1
		GameState.set_world_seed(534)
		page = await _open(scene, "card") as ElevatorSheetUI
		return "" if page._draft.tags == ["", "", "", "", ""] and page._message.text == "" else "Another farm has its own tags."
	)


func test_an_older_save_has_no_heights_yet() -> String:
	return await _in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
		var page := await _open(scene, "card") as ElevatorSheetUI
		page._draft.heights = _books._sheet()
		page._refresh()
		if page._buttons["file"].disabled:
			return "Five heights are written, so they can be filed."
		page.queue_free()
		await _world._frames(2)
		# A save from before the order was filed, and then the order again.
		GameState.elevator_state.stage = "running"
		page = await _open(scene, "card") as ElevatorSheetUI
		page.queue_free()
		await _world._frames(2)
		GameState.elevator_state.stage = "ordered"
		page = await _open(scene, "card") as ElevatorSheetUI
		if not page._buttons["file"].disabled:
			return "Heights from the later save can still be filed."
		for place: String in ElevatorCase.FLOORS:
			if page._draft.heights[place] != ElevatorSheetUI.UNWRITTEN:
				return "%s still has a height from the later save." % place
		return ""
	)


func test_a_wrong_height_and_then_the_right_sheet() -> String:
	return await _in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
		var page := await _open(scene, "card") as ElevatorSheetUI
		page._draft.heights = _books._sheet()
		page._draft.heights.f1 = 930
		await _press(page, "f1")
		page._refresh()
		await _press(page, "file")
		var hint: String = page._message.text
		if not hint.contains("Floor 1") or not page._buttons["file"].disabled or _focus() != page._harmless():
			return "The wrong sheet: '%s'." % hint
		await _press(page, "height_-10")
		if page._buttons["file"].disabled:
			return "Another height frees the answer."
		await _press(page, "file")
		if GameState.elevator_state.stage != "measured" or not page._buttons["f5"].text.contains(SP811.integer(4660) + " m"):
			return "The filed heights should show: %s." % page._buttons["f5"].text
		if page._dials.visible or page._tags.visible or page._buttons["file"].visible or _focus() != page._harmless():
			return "There is nothing left to file."
		return ""
	)


func test_the_sheet_can_be_read_but_not_filed_elsewhere() -> String:
	return await _in_room("elevator_f3", "running", func(scene: WalkAreaScene) -> String:
		var page: ElevatorPage = await _open(scene, "port")
		await _press(page, "sheet")
		var sheet := _page(scene) as ElevatorSheetUI
		if sheet == null or not RoverController.input_blocked or _focus() != sheet._harmless():
			return "The port should open the sheet."
		_hang(sheet, RIGHT)
		if not sheet._buttons["file"].disabled or not sheet._buttons["tag_0"].disabled or not sheet._status.text.contains("lobby"):
			return "Away from the card it should say where the tags hang: %s." % sheet._status.text
		await _press(sheet, "turn")
		if not sheet._draft.mars:
			return "The strip works anywhere."
		sheet.queue_free()
		await _world._frames(2)
		return "" if not RoverController.input_blocked else "Closing the second page should let the player walk."
	)


func test_a_double_press_sends_one_request() -> String:
	return await _in_room(LOBBY, "running", func(scene: WalkAreaScene) -> String:
		var sent: Array = []
		var gate: Dictionary = { "open": false }
		var tree: SceneTree = _world._tree()
		var state: Dictionary = GameState.elevator_state
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			sent.append([action, args])
			while not gate.open:
				await tree.process_frame
			if action == &"elevator_answer":
				return { "ok": false, "cost": true, "line": "No." }
			return { "ok": true, "line": "", "row": _books._row("lobby", "first", 7 * 1440) }
		var page: ElevatorPage = await _open(scene, "port")
		FarmCommands.guest = true
		await _press(page, "read")
		await _again()
		await _again(true)
		if sent.size() != 1 or not page._buttons["read"].disabled or page._close.disabled:
			return "One reading at a time, and Close still works: %s." % [sent]
		gate.open = true
		await _world._frames(3)
		if page._buttons["read"].disabled or _focus() != page._buttons["read"] or page._dial.pa < 0:
			return "The reading should come back to a live button."
		page.queue_free()
		await _world._frames(2)
		FarmCommands.guest = false
		page = await _open(scene, "card")
		_hang(page, ["f1", "f2", "f3", "f4", "f5"])
		FarmCommands.guest = true
		gate.open = false
		sent.clear()
		await _press(page, "file")
		await _again()
		for key: String in page._buttons:
			if key != "close" and page._buttons[key].is_visible_in_tree() and not page._buttons[key].disabled:
				return "%s is live while asking." % key
		if sent.size() != 1:
			return "One answer at a time: %d." % sent.size()
		if not CoopSession.plain_arguments(sent[0][1]):
			return "The session would hang up on that guest: %s." % [sent]
		# Closed before the answer comes: the hint is kept all the same.
		page.queue_free()
		await _world._frames(2)
		gate.open = true
		await _world._frames(3)
		state.miss = 1
		FarmCommands.guest = false
		page = await _open(scene, "card")
		return "" if page._message.text == "No." and page._buttons["file"].disabled else "The hint was lost: '%s'." % page._message.text
	)


func test_no_answer_leaves_the_entry_free() -> String:
	return await _in_room(LOBBY, "running", func(scene: WalkAreaScene) -> String:
		var page: ElevatorPage = await _open(scene, "card")
		_hang(page, RIGHT)
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			return FarmCommands.refusal(action, "The host is gone.")
		FarmCommands.guest = true
		await _press(page, "file")
		FarmCommands.guest = false
		return "" if page._message.text.contains("The host is gone.") and not page._buttons["file"].disabled and page._draft.wrong.is_empty() else "'%s'" % page._message.text
	)


func test_a_friend_files_while_the_sheet_is_open() -> String:
	return await _in_room(LOBBY, "running", func(scene: WalkAreaScene) -> String:
		var page: ElevatorPage = await _open(scene, "card")
		_hang(page, ["f1", "f2", "f3", "f4", "f5"])
		page._buttons["tag_1"].grab_focus()
		GameState.elevator_state.stage = "ordered"
		GameState.elevator_changed.emit()
		if _focus() != page._harmless() or not page._dials.visible or page._message.text != ElevatorPage.line("friend_filed"):
			return "The focus fell to %s, '%s'." % [_focus(), page._message.text]
		await _again()
		return "" if page._message.text == ElevatorPage.line("friend_filed") else "A second Enter wiped it."
	)


func test_the_page_closes_when_the_car_leaves() -> String:
	return await _in_room(CAR, "running", func(scene: WalkAreaScene) -> String:
		for sheet: bool in [false, true]:
			GameState.elevator_state.car = { "from": "f3", "to": "f3", "left": 0.0 }
			var page: ElevatorPage = await _open(scene, "port")
			if page == null or not page._where.text.contains("Floor 3"):
				return "The standing car's port should open."
			if sheet:
				await _press(page, "sheet")
			GameState.elevator_state.car = { "from": "f3", "to": "f1", "left": GameClock.elapsed_days }
			GameState.elevator_changed.emit()
			await _world._frames(2)
			if _page(scene) != null or RoverController.input_blocked:
				return "The car left with the page open (sheet %s)." % sheet
		return "" if await _open(scene, "port") == null else "The moving car's port should not open."
	)


func test_the_prompts_change_when_the_car_runs() -> String:
	return await _in_room(LOBBY, "running", func(_scene: WalkAreaScene) -> String:
		for station: String in ["port", "gauge", "card"]:
			GameState.elevator_state = ElevatorCase.clean()
			var before: String = ElevatorRoom.hint(station)
			GameState.elevator_state = _state("running")
			if not ElevatorRoom.hint(station).contains("to read the " + station) or before == ElevatorRoom.hint(station):
				return "%s: %s / %s." % [station, before, ElevatorRoom.hint(station)]
		return ""
	)


func test_no_word_is_missing_or_wrong() -> String:
	var files: Array[String] = ["elevator_page", "elevator_port_ui", "elevator_sheet_ui", "elevator_tape_ui", "elevator_desk_ui"]
	for key: String in DataManager.get_value(ElevatorCase.TABLE, "site/pages", {}):
		if not files.any(func(file: String) -> bool: return FileAccess.get_file_as_string("res://scripts/ui/%s.gd" % file).contains(key.get_slice("_", 0))):
			return "Nobody says '%s'." % key
	for part: String in ["pages", "reading", "prompts"]:
		var words: Dictionary = DataManager.get_value(ElevatorCase.TABLE, "site/" + part, {})
		for key: String in words:
			var said: String = words[key]
			if said == "" or said.containsn("lift ") or said.containsn("metre") or said.contains("->"):
				return "%s: '%s'" % [key, said]
	var pattern := RegEx.create_from_string("(?<![\\w.])line\\(\"(\\w+)\"\\)")
	for file: String in files + (["quest", "bottom"] as Array[String]):
		var part: String = "reading" if file in ["quest", "bottom"] else "pages"
		var path: String = "res://scripts/quest/elevator_%s.gd" % ("sheet" if file == "quest" else "bottom") if file in ["quest", "bottom"] else "res://scripts/ui/%s.gd" % file
		for found: RegExMatch in pattern.search_all(FileAccess.get_file_as_string(path)):
			if ElevatorRooms.word(part + "/" + found.get_string(1)) == "":
				return "%s has no words for '%s'." % [file, found.get_string(1)]
	return ""
