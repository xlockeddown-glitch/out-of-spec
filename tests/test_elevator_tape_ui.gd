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
		_world._tree().root.push_input(ev)
	await _world._frames(2)


func test_new_pages_fit_at_each_text_size() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		for kind: String in ["port_lobby", "tape", "sheet_matched"]:
			var why: String = await _text._at(size, func() -> String:
				return await _in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
					GameState.elevator_state.second_at = "lobby"
					GameState.elevator_state.recorder_from = 100
					GameState.elevator_state.matched = kind == "sheet_matched"
					var page: ElevatorPage = await _open(scene, "card" if kind == "sheet_matched" else "port")
					if kind == "tape":
						await _press(page, "tape")
						page = _page(scene)
					if page == null:
						return "Nothing opened."
					await _world._frames(2)
					var problem: String = _text._outside(page)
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
		if not page._confirm_row.visible or _focus() == page._buttons["yes_stop"] or _focus() != page._buttons["keep_recording"]:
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
