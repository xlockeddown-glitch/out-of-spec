extends RefCounted
## Slice 535: the port page's hold/record/match controls, the tape page, the sheet's persistent
## paid hint, and second-press safety by key, pad and mouse, solo and as guest.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const Books: GDScript = preload("res://tests/test_elevator_case.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const UI: GDScript = preload("res://tests/test_elevator_ui.gd")
const LOBBY: String = ElevatorRooms.LOBBY_ID
const CAR: String = ElevatorRooms.CAR_ID
const MINUTE: float = 1.0 / 1440.0

var _books: Books = Books.new()
var _text: TextSize = TextSize.new()
var _world: ClaimWorld = ClaimWorld.new()
var _ui: UI = UI.new()


func _in_room(id: String, stage: String, body: Callable) -> String:
	return await _ui._in_room(id, stage, body)


## Everything of the books but the readings, and what the page says.
func _so_far(page: ElevatorPage) -> String:
	var books: Dictionary = GameState.elevator_state.duplicate(true)
	books.erase("readings")
	return var_to_str([books, page._message.text])


func _click_at(pos: Vector2) -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = pos
		ev.global_position = pos
		_world._tree().root.push_input(ev, true)
	await _world._frames(4)


## A farm whose two barometers are 19 Pa apart at that minute.
func _seed_with_19(minute: int) -> int:
	for world_seed: int in range(1, 200):
		var both: Array = ["first", "second"].map(func(meter: String) -> int: return ElevatorCase.read_pa(world_seed, "lobby", meter, true, minute, -1))
		if both[1] - both[0] == 19:
			return world_seed
	return 1


## Plays the host for a page that belongs to a guest: answers a few frames later.
func _as_guest() -> void:
	var tree: SceneTree = _world._tree()
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		await tree.process_frame
		await tree.process_frame
		FarmCommands.guest = false
		var answer: Variant = FarmCommands.execute(GameState.HOST_PLAYER_ID, action, args)
		FarmCommands.guest = true
		return answer
	FarmCommands.guest = true


func _open(scene: WalkAreaScene, station: String) -> ElevatorPage:
	return await _ui._open(scene, station)


func _page(scene: WalkAreaScene) -> ElevatorPage:
	return _ui._page(scene)


func _focus() -> Control:
	return _ui._focus()


func _press(page: ElevatorPage, key: String, pad: bool = false) -> void:
	await _ui._press(page, key, pad)


func _again(pad: bool = false) -> void:
	await _ui._again(pad)


func _click_spot(btn: Button) -> void:
	var pos: Vector2 = btn.global_position + btn.size / 2.0
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = pos
		ev.global_position = pos
		_world._tree().root.push_input(ev, true)
	await _world._frames(2)


func test_new_pages_fit_at_each_text_size() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		for kind: String in ["port_lobby", "port_asks", "port_held", "port_alone", "tape", "sheet_matched"]:
			var why: String = await _text._at(size, func() -> String:
				return await _in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
					GameState.elevator_state.second_at = "lobby"
					GameState.elevator_state.recorder_from = 100
					GameState.elevator_state.matched = kind == "sheet_matched"
					CoopSession.players.assign([GameState.HOST_PLAYER_ID, "player_2"])
					if kind == "port_held":
						GameState.elevator_state.recorder_from = -1
						GameState.elevator_state.second_at = "player_2"
					if kind == "port_alone":
						GameState.elevator_state.recorder_from = -1
						GameState.elevator_state.second_at = GameState.HOST_PLAYER_ID
						CoopSession.players.erase("player_2")
					for i: int in 12:
						GameState.elevator_state.readings.append(_books._row("lobby", "second", 6 * 1440 + i))
					var page: ElevatorPage = await _open(scene, "card" if kind == "sheet_matched" else "port")
					if kind == "tape":
						await _press(page, "tape")
						page = _page(scene)
					if page == null:
						return "Nothing opened."
					if kind == "port_asks":
						await _press(page, "stop_record")
					page._say(ElevatorBottom.line("match_missing"))
					await _world._frames(2)
					var problem: String = _text._outside(page)
					CoopSession.players.clear()
					if problem != "":
						return problem
					for button: Button in page._buttons.values():
						if button.is_visible_in_tree() and button.get_minimum_size().x > button.size.x + 0.5:
							return "'%s' is cut." % button.text
					return ""))
			if why != "":
				return "%s at %s: %s" % [kind, size, why]
	return ""


func test_port_hold_record_match_and_second_press_safety() -> String:
	return await _in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
		var st: Dictionary = GameState.elevator_state
		st.second_at = "lobby"
		st.matched = false
		CoopSession.players.assign([GameState.HOST_PLAYER_ID])
		var page := await _open(scene, "port") as ElevatorPortUI
		if not page._hold_status.text.contains("The recorder stays when you go.") or page._buttons["hold"].visible:
			return "Alone should show recorder_stays line and hide hold."
		CoopSession.players.assign([GameState.HOST_PLAYER_ID, "player_2"])
		page._refresh()
		if not page._buttons["hold"].visible:
			return "In co-op hold should be visible."
		# Hold by key, then second press by key, pad and mouse does nothing.
		await _press(page, "hold")
		if st.second_at != GameState.HOST_PLAYER_ID or not page._hold_status.text.contains("HOLDING THE BOTTOM"):
			return "Should be holding: %s." % st.second_at
		if _focus() == page._close:
			return "Focus must never land on Close for a holder."
		await _again()
		await _again(true)
		await _click_spot(page._buttons["hold"])
		if st.second_at != GameState.HOST_PLAYER_ID:
			return "Second press on hold should do nothing."
		# Closing lets go.
		page.queue_free()
		await _world._frames(2)
		if st.second_at != "lobby":
			return "Closing should let go."
		# Start recorder, then stop asks on another spot with focus on Keep it.
		page = await _open(scene, "port") as ElevatorPortUI
		await _press(page, "record")
		if st.recorder_from < 0:
			return "Recorder should start."
		await _press(page, "stop_record")
		if not page._ask_words.visible or _focus() == page._buttons["yes_stop"] or _focus() != page._buttons["keep_recording"]:
			return "Stop confirmation focus wrong: %s." % _focus()
		await _press(page, "keep_recording")
		if st.recorder_from < 0:
			return "Keep it should keep recorder running."
		# Match wrong clears choice, second press does nothing.
		await _press(page, "read")
		await _press(page, "read_second")
		await _press(page, "match_1")
		await _press(page, "match")
		var msg: String = page._message.text
		if not msg.contains("Which one is higher?") or not page._buttons["match"].disabled:
			return "Wrong match should clear choice: '%s'." % msg
		await _again()
		await _again(true)
		await _click_spot(page._buttons["match"])
		if page._message.text != msg:
			return "Second press wiped message."
		CoopSession.players.clear()
		return ""
	)


func test_tape_ui_and_second_press_as_guest() -> String:
	return await _in_room("elevator_f1", "ordered", func(scene: WalkAreaScene) -> String:
		var st: Dictionary = GameState.elevator_state
		st.second_at = "lobby"
		st.recorder_from = 100
		GameClock.elapsed_days = 6.0 + 120.0 * MINUTE
		st.readings = [_books._row("f1", "first", 108)]
		var port := await _open(scene, "port") as ElevatorPortUI
		if not port._cells[3].text.contains("no bottom"):
			return "Outside floor row without lobby pair should say no bottom: %s." % port._cells[3].text
		await _press(port, "tape")
		var tape := _page(scene) as ElevatorTapeUI
		if tape == null:
			return "Tape page did not open."
		await _world._frames(3)
		if tape._lines.size() != 5:
			return "Expected 5 tape lines, got %d." % tape._lines.size()
		# Pick a 3-minute-off line (105) as guest.
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			FarmCommands.guest = false
			var res: Variant = FarmCommands.execute(GameState.HOST_PLAYER_ID, action, args)
			FarmCommands.guest = true
			return res
		for i: int in tape._lines.size():
			if int(tape._lines[i][0]) == 105:
				await _press(tape, "line_%d" % i)
				break
		await _press(tape, "take")
		FarmCommands.guest = false
		var msg: String = tape._message.text
		if not msg.contains("3 minutes off") or not tape._buttons["take"].disabled:
			return "Wrong tape line should clear choice: '%s'." % msg
		await _again()
		await _click_spot(tape._buttons["take"])
		return "" if tape._message.text == msg else "Second press wiped tape message."
	)


func test_sheet_shows_20_pa_note_and_saved_hint() -> String:
	return await _in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
		var st: Dictionary = GameState.elevator_state
		st.matched = true
		st.wrong = _books._sheet_with("f1", 930)
		st.miss = 1
		var page := await _open(scene, "card") as ElevatorSheetUI
		if not page._matched_note.visible or not page._matched_note.text.contains("20 Pa high"):
			return "Sheet should say second one reads 20 Pa high."
		if not page._message.text.contains("Floor 1"):
			return "Sheet should show saved wrong hint on open: '%s'." % page._message.text
		page._draft.heights = st.wrong.duplicate()
		page._refresh()
		return "" if page._buttons["file"].disabled else "Saved wrong heights should be disabled."
	)


## Each button of the lobby's port: pressed, and then the same spot, Enter and the pad's A again.
func test_no_second_press_undoes_the_first() -> String:
	for guest: bool in [false, true]:
		var why: String = await _in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
			var st: Dictionary = GameState.elevator_state
			st.merge({ "second_at": "lobby", "matched": false }, true)
			CoopSession.players.assign([GameState.HOST_PLAYER_ID, "player_2"])
			GameState.set_world_seed(_seed_with_19(ElevatorCase.minute_at(GameClock.elapsed_days)))
			var page := await _open(scene, "port") as ElevatorPortUI
			if guest:
				_as_guest()
			for key: String in ["read", "read_second", "hold", "let_go", "record", "stop_record", "keep_recording",
					"stop_record", "yes_stop", "match_1", "match", "match_10", "match_10", "match_-1", "match"]:
				var button: Button = page._buttons[key]
				if button.disabled or not button.is_visible_in_tree():
					return "'%s' can't be pressed." % key
				var spot: Vector2 = button.get_global_rect().get_center()
				var pressed: Array[int] = [0]
				button.pressed.connect(func() -> void: pressed[0] += 1, CONNECT_ONE_SHOT)
				await _click_at(spot)
				if pressed[0] != 1:
					return "The mouse did not press '%s'." % key
				await _world._frames(6)
				var after: String = _so_far(page)
				if key.begins_with("match_"):
					continue
				if _focus() == page._close or _focus() == page._buttons["yes_stop"] or _focus() == null:
					return "After '%s' the focus is on %s." % [key, _focus()]
				var question: bool = page._confirm_stop
				await _click_at(spot)
				await _world._frames(6)
				if _so_far(page) != after or page._confirm_stop != question:
					return "A second click on '%s' did something: %s, then %s." % [key, after, _so_far(page)]
				if key in ["stop_record", "keep_recording"]:
					continue  # Focus on the way back, "Keep it", or on the question again: looked at below.
				for pad: bool in [false, true]:
					await _again(pad)
					await _world._frames(6)
					if _so_far(page) != after:
						return "Pressing again after '%s' did something: %s, then %s." % [key, after, _so_far(page)]
			# Two readings of the same minute, 19 Pa apart on this farm.
			if not st.matched or st.recorder_from != -1 or st.second_at != "lobby":
				return "At the end: %s." % st
			# Enter twice on "Stop the recorder" leaves it running.
			await _press(page, "record")
			await _world._frames(6)
			await _press(page, "stop_record")
			for i: int in 5:
				await _again(i % 2 == 1)
			return "" if st.recorder_from >= 0 else "Pressing on and on stopped the recorder."
		)
		FarmCommands.guest = false
		CoopSession.players.clear()
		if why != "":
			return "%s: %s" % ["As a guest" if guest else "Alone", why]
	return ""


func test_closing_while_hold_is_on_its_way_lets_go() -> String:
	var why: String = await _in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
		var st: Dictionary = GameState.elevator_state
		st.second_at = "lobby"
		CoopSession.players.assign([GameState.HOST_PLAYER_ID, "player_2"])
		var page: ElevatorPage = await _open(scene, "port")
		var held: Array[int] = [0]
		var count: Callable = func() -> void: held[0] += int(st.second_at == GameState.HOST_PLAYER_ID)
		GameState.elevator_changed.connect(count)
		_as_guest()
		page._buttons["hold"].pressed.emit()
		page.queue_free()
		await _world._frames(10)
		GameState.elevator_changed.disconnect(count)
		if held[0] != 1 or st.second_at != "lobby":
			return "Held %d times, now '%s'." % [held[0], st.second_at]
		# The same for a holder who closes while a reading is on its way.
		FarmCommands.guest = false
		st.second_at = GameState.HOST_PLAYER_ID
		page = await _open(scene, "port")
		FarmCommands.guest = true
		page._buttons["read"].pressed.emit()
		page.queue_free()
		await _world._frames(10)
		return "" if st.second_at == "lobby" else "Closed while reading, and still held by '%s'." % st.second_at
	)
	FarmCommands.guest = false
	CoopSession.players.clear()
	return why


func test_the_page_names_the_barometer_just_read() -> String:
	return await _in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
		GameState.elevator_state.second_at = "lobby"
		var page := await _open(scene, "port") as ElevatorPortUI
		for turn: Array in [["read", "first"], ["read_second", "second"], ["read", "first"]]:
			await _press(page, turn[0])
			var want: Dictionary = {}
			for row: Dictionary in GameState.elevator_state.readings:
				if row.place == "lobby" and row.meter == turn[1]:
					want = row
			if page._kind.text != PlayerText.glue(ElevatorPage.line("kind_" + turn[1])) or page._number.text != ElevatorPage.pa_text(want.pa):
				return "After '%s' the page shows %s, %s." % [turn[0], page._kind.text, page._number.text]
		return ""
	)


func test_a_newer_reading_brings_new_tape_lines() -> String:
	return await _in_room("elevator_f1", "ordered", func(scene: WalkAreaScene) -> String:
		var st: Dictionary = GameState.elevator_state
		st.merge({ "second_at": "lobby", "recorder_from": 100, "readings": [_books._row("f1", "first", 200)] }, true)
		GameClock.elapsed_days = 400.5 * MINUTE
		var port: ElevatorPage = await _open(scene, "port")
		await _press(port, "tape")
		var tape := _page(scene) as ElevatorTapeUI
		await _world._frames(3)
		await _press(tape, "line_0")
		if tape._picked_line < 0:
			return "Nothing picked."
		st.readings.append(_books._row("f1", "first", 300))
		GameState.elevator_changed.emit()
		await _world._frames(3)
		if tape._top_at != 300 or tape._picked_line != -1 or not tape._lines.any(func(l: Array) -> bool: return absi(l[0] - 300) <= 2):
			return "Still the old lines: %d, %s." % [tape._top_at, tape._lines]
		# The page points at none of them.
		for i: int in tape._lines.size():
			if tape._buttons["line_%d" % i].text != "%s — %s" % [ElevatorPage.when_text(tape._lines[i][0]), ElevatorPage.pa_text(tape._lines[i][1])]:
				return "A line is pointed out: %s." % tape._buttons["line_%d" % i].text
		for i: int in tape._lines.size():
			if absi(tape._lines[i][0] - 300) <= 2:
				await _press(tape, "line_%d" % i)
		await _press(tape, "take")
		var said: String = tape._message.text
		for pad: bool in [false, true]:
			await _again(pad)
		return "" if st.readings.size() == 3 and said != "" and tape._message.text == said else "Taken: %s, '%s' then '%s'." % [st.readings, said, tape._message.text]
	)


func test_a_friends_paid_hint_shows_on_an_open_sheet() -> String:
	return await _in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
		var st: Dictionary = GameState.elevator_state
		var page := await _open(scene, "card") as ElevatorSheetUI
		if page._message.text != "":
			return "Nothing is paid for yet: '%s'." % page._message.text
		st.wrong = _books._sheet_with("f1", 930)
		st.miss = 1
		GameState.elevator_changed.emit()
		await _world._frames(2)
		var hint: String = page._message.text
		if not hint.contains("Floor 1"):
			return "The friend's hint is missing: '%s'." % hint
		page._say("")
		GameState.elevator_changed.emit()
		return "" if page._message.text == "" else "It says the hint at every change."
	)


## The car stands at the lobby, with everything fetched and the recorder running outside it.
func test_the_cars_port_at_the_lobby_is_not_the_lobbys() -> String:
	return await _in_room(CAR, "ordered", func(scene: WalkAreaScene) -> String:
		var st: Dictionary = GameState.elevator_state
		var now: int = ElevatorCase.minute_at(GameClock.elapsed_days)
		CoopSession.players.assign([GameState.HOST_PLAYER_ID, "player_2"])
		for recorder: int in [-1, now - 30]:
			st.merge({ "second_at": "lobby", "matched": false, "recorder_from": recorder,
				"readings": [_books._row("lobby", "first", now - 9), _books._row("lobby", "second", now - 3)] }, true)
			var page := await _open(scene, "port") as ElevatorPortUI
			if page == null or page._here() != "lobby":
				return "The car's port did not open at the lobby."
			for key: String in ["read_second", "hold", "let_go", "record", "stop_record", "match", "match_1", "yes_stop"]:
				if page._buttons[key].is_visible_in_tree() or not page._buttons[key].disabled:
					return "'%s' is on the car's page." % key
			if page._match_row.visible or page._hold_row.visible or page._rows_shown != ElevatorPortUI.ROWS:
				return "The lobby's rows are on the car's page."
			if page._buttons["read"].text != ElevatorPage.line("read") or page._kind.text != PlayerText.glue(ElevatorPage.line("port_kind")):
				return "The words are the lobby's: %s, %s." % [page._buttons["read"].text, page._kind.text]
			if page._number.text != ElevatorPage.pa_text(st.readings[0].pa):
				return "The dial shows the other barometer: %s." % page._number.text
			await _press(page, "read")
			var row: Dictionary = st.readings[-1]
			if st.readings.size() != 3 or row.place != "lobby" or row.meter != "first" or page._number.text != ElevatorPage.pa_text(row.pa):
				return "The first barometer should read from the car: %s." % [st.readings]
			page.queue_free()
			await _world._frames(2)
			for asked: Array in [[&"elevator_read", ["second", true], "second_lobby"], [&"elevator_leave", ["hold", "lobby"], "wrong_room"],
					[&"elevator_leave", ["stop", "lobby"], "wrong_room"], [&"elevator_match", [20], "wrong_room"]]:
				var before: String = var_to_str(st)
				var got: Dictionary = FarmCommands.execute(GameState.HOST_PLAYER_ID, asked[0], asked[1])
				if got.ok or got.line != ElevatorSheet.line(asked[2]) or var_to_str(st) != before:
					return "%s from the car: %s." % [asked, got]
		CoopSession.players.clear()
		return ""
	)


func test_a_holder_left_alone_can_let_go() -> String:
	return await _in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
		var st: Dictionary = GameState.elevator_state
		for mouse: bool in [false, true]:
			st.merge({ "second_at": "lobby", "recorder_from": -1 }, true)
			CoopSession.players.assign([GameState.HOST_PLAYER_ID, "player_2"])
			var page := await _open(scene, "port") as ElevatorPortUI
			await _press(page, "hold")
			if st.second_at != GameState.HOST_PLAYER_ID:
				return "Could not hold."
			CoopSession.players.erase("player_2")
			CoopSession.player_left.emit("player_2")
			await _world._frames(3)
			var button: Button = page._buttons["let_go"]
			if page._buttons["hold"].visible or not button.is_visible_in_tree() or button.disabled or not page._buttons["record"].disabled:
				return "Alone and holding, 'Let go' should be there and 'Hold' gone."
			if page._hold_status.text != PlayerText.glue(ElevatorPage.line("holding_alone")):
				return "The status says: %s." % page._hold_status.text
			if _focus() == null or _focus() == page._close or not page.is_ancestor_of(_focus()):
				return "When the friend left the focus went to %s." % _focus()
			var spot: Vector2 = button.get_global_rect().get_center()
			if mouse:
				await _click_at(spot)
			else:
				await _press(page, "let_go")
			await _world._frames(2)
			if st.second_at != "lobby" or page._buttons["record"].disabled or _focus() != page._buttons["read"]:
				return "After letting go: '%s', focus on %s." % [st.second_at, _focus()]
			# The same spot again must not start the recorder.
			var after: String = _so_far(page)
			await _click_at(spot)
			await _again(true)
			if _so_far(page) != after:
				return "A second press did something: %s." % _so_far(page)
			await _press(page, "record")
			if st.recorder_from < 0:
				return "The recorder should start again."
			page.queue_free()
			await _world._frames(2)
		CoopSession.players.clear()
		return ""
	)
