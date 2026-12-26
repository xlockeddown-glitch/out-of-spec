extends RefCounted
## Slice 534: the rack's page, opened in the real lobby and worked by key and pad.
## Every global touched is saved first and put back.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const LOBBY: String = ElevatorRooms.LOBBY_ID

var _text: TextSize = TextSize.new()
var _world: ClaimWorld = ClaimWorld.new()


func _in_room(stage: String, body: Callable) -> String:
	var saved: Dictionary = _world._saved()
	var held: Array = [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, ZoneDepth.arrive_at, ZoneDepth.arrive_pending,
		ZoneDepth.arrive_from, GameClock.morning_waits, GameClock.paused, RoverController.input_blocked, FarmCommands.remote]
	FarmCommands.guest = false
	GameState.set_world_seed(534)
	GameState.local_player_id = GameState.HOST_PLAYER_ID
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameClock.paused = true
	GameState.rover_zone = VallesDepth.ZONE
	GameState._set_place(GameState.HOST_PLAYER_ID, VallesDepth.ZONE, 0)
	GameState.elevator_state = _state(stage)
	WalkAreaScene.begin(LOBBY, Transform3D.IDENTITY)
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	_world._tree().root.add_child(scene)
	await _world._frames(3)
	var problem: Variant = await body.call(scene)
	scene.free()
	await _world._frames(1)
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
	return state


## Stands at the rack and presses E, as a player does.
func _open(scene: WalkAreaScene) -> ElevatorRackUI:
	scene.walker.position = scene.area.cell_to_world(ElevatorRooms.CELLS[LOBBY]["rack"])
	await _world._frames(3)
	scene.use_nearest()
	await _world._frames(3)
	return _page(scene)


func _page(scene: WalkAreaScene) -> ElevatorRackUI:
	for child: Node in scene.get_children():
		if child is ElevatorRackUI and not child.is_queued_for_deletion():
			return child
	return null


func _close() -> void:
	_world._tree().root.push_input(_world._press(KEY_ESCAPE))
	await _world._frames(2)


func _focus() -> Control:
	return _world._tree().root.gui_get_focus_owner()


func _key(down: bool, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.physical_keycode = KEY_ENTER
	event.pressed = down
	event.echo = echo
	_world._tree().root.push_input(event)


## Enter or the pad's A, on whatever has the focus.
func _again(pad: bool = false) -> void:
	for down: bool in [true, false]:
		if pad:
			var event := InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_A
			event.pressed = down
			_world._tree().root.push_input(event)
		else:
			_key(down)
	await _world._frames(2)


func _press(page: ElevatorRackUI, key: String, pad: bool = false) -> void:
	page._buttons[key].grab_focus()
	await _again(pad)


## "" while "Set it" has the focus and is neither greyed nor gone.
func _held(page: ElevatorRackUI, when: String) -> String:
	var button: Button = page._buttons["set"]
	if page.is_queued_for_deletion() or _focus() != button or button.disabled or not button.is_visible_in_tree():
		return "%s: the focus should stay on a live 'Set it', not %s." % [when, _focus()]
	return ""


func _all(page: ElevatorRackUI) -> String:
	return var_to_str([GameState.elevator_state, GameClock.elapsed_days, page._total, page._kg.text, page._message.text])


func _total(kg: int) -> String:
	return ElevatorRackUI.words("total").format({ "kg": SP811.integer(kg) })


func _hint(kg: int) -> String:
	return PlayerText.glue(ElevatorCase.hint("weigh", ElevatorCase.weigh_slip(kg)))


func test_the_page_opens_and_closes() -> String:
	return await _in_room("", func(scene: WalkAreaScene) -> String:
		var page: ElevatorRackUI = await _open(scene)
		if page != null:
			return "Before the card is read the rack has only its words."
		GameState.elevator_state.stage = "called"
		page = await _open(scene)
		if page == null or not RoverController.input_blocked:
			return "E should open the page and hold the walker."
		if page._kg.text != _total(900) or _focus() != page._buttons["more"] or page._message.text != "":
			return "900 on the rack, no hint yet: '%s', '%s'." % [page._kg.text, page._message.text]
		await _press(page, "less")
		if page._kg.text != _total(850) or GameState.elevator_state.weights != 900:
			return "A plate off moves only the page: '%s'." % page._kg.text
		await _close()
		return "" if _page(scene) == null and not RoverController.input_blocked else "Escape should close it.")


func test_set_it_keeps_the_focus_by_key_and_pad() -> String:
	return await _in_room("called", func(scene: WalkAreaScene) -> String:
		for pad: bool in [false, true]:
			GameState.elevator_state = _state("called")
			var page: ElevatorRackUI = await _open(scene)
			var now: float = GameClock.elapsed_days
			await _press(page, "set", pad)
			var why: String = _held(page, "After a wrong total")
			if why != "":
				return why
			if page._message.text != _hint(900) or GameState.elevator_state.miss != 1 or not is_equal_approx(GameClock.elapsed_days, now + 1.0 / 24.0):
				return "900 is one miss and one hour: '%s'." % page._message.text
			var before: String = _all(page)
			await _again(pad)
			why = _held(page, "A second press")
			if why != "" or _all(page) != before:
				return why if why != "" else "A second press should do nothing."
			for i: int in 6:
				await _press(page, "more", pad)
			await _press(page, "set", pad)
			if GameState.elevator_stage != "running" or not page._close.has_focus() or not page._message.text.begins_with("Already set. Nothing to do here."):
				return "1200 should run the car and leave just Close: '%s'." % page._message.text
			var settled: String = var_to_str([GameState.elevator_state, GameClock.elapsed_days])
			await _again(pad)
			if _page(scene) != null or settled != var_to_str([GameState.elevator_state, GameClock.elapsed_days]):
				return "A second press should only close."
		return "")


func test_a_held_enter_sends_one_request_and_waits() -> String:
	return await _in_room("called", func(scene: WalkAreaScene) -> String:
		var sent: Array = []
		var gate: Dictionary = { "open": false }
		var tree: SceneTree = _world._tree()
		FarmCommands.remote = func(_action: StringName, args: Array) -> Variant:
			sent.append(args[0])
			while not gate.open:
				await tree.process_frame
			GameState.elevator_state.weights = args[0]
			GameState.elevator_state.miss = 1
			GameState.elevator_changed.emit()
			return { "ok": false, "cost": true, "line": ElevatorCase.hint("weigh", ElevatorCase.weigh_slip(args[0])) }
		var page: ElevatorRackUI = await _open(scene)
		FarmCommands.guest = true
		page._buttons["set"].grab_focus()
		_key(true)
		_key(true, true)
		_key(true, true)
		_key(false)
		await _world._frames(2)
		await _again()
		await _again(true)
		var why: String = _held(page, "While the request is out")
		if why != "":
			return why
		if sent != [900] or page._kg.text != _total(900):
			return "One press, one request: %s." % [sent]
		gate.open = true
		await _world._frames(3)
		why = _held(page, "When the answer has come")
		if why != "":
			return why
		await _again()
		return "" if sent == [900] and page._message.text == _hint(900) else "The wrong total is spent: %s, '%s'." % [sent, page._message.text])


func test_a_friend_never_moves_your_total() -> String:
	return await _in_room("called", func(scene: WalkAreaScene) -> String:
		var page: ElevatorRackUI = await _open(scene)
		await _press(page, "more")
		page._buttons["set"].grab_focus()
		GameState.elevator_state.weights = 1500
		GameState.elevator_state.miss = 1
		GameState.elevator_changed.emit()
		await _world._frames(2)
		var why: String = _held(page, "A friend's wrong total")
		if why != "" or page._kg.text != _total(950) or page._message.text != _hint(1500):
			return why if why != "" else "The total is yours: '%s', '%s'." % [page._kg.text, page._message.text]
		GameState.elevator_state.weights = 1200
		GameState.elevator_state.stage = "running"
		GameState.elevator_changed.emit()
		await _world._frames(2)
		if not page._close.has_focus() or page._total != 950 or not page._message.text.begins_with("Already set. Nothing to do here."):
			return "The page should say so and leave the draft alone: '%s'." % page._message.text
		var before: String = var_to_str([GameState.elevator_state, GameClock.elapsed_days])
		await _again(true)
		return "" if _page(scene) == null and before == var_to_str([GameState.elevator_state, GameClock.elapsed_days]) else "Nothing is left to send.")


## A friend's change while the answer is out leaves the page's words and total alone,
## and a guest told "ok" before its farm has caught up still ends on Close.
func test_a_friend_while_busy_and_a_guest_before_sync() -> String:
	return await _in_room("called", func(scene: WalkAreaScene) -> String:
		var page: ElevatorRackUI = await _open(scene)
		page._busy = true
		var said: String = page._message.text
		GameState.elevator_state.miss = 2
		GameState.elevator_changed.emit()
		await _world._frames(2)
		if page._message.text != said or page._total != 900:
			return "A friend's miss while busy changed the page: '%s'." % page._message.text
		page._busy = false
		var tree: SceneTree = _world._tree()
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
			await tree.process_frame
			return { "ok": true }
		page._total = ElevatorCase.WEIGHT_RIGHT
		page._send()
		await _world._frames(4)
		if not page._done or not page._close.has_focus() or page._buttons["set"].is_visible_in_tree():
			return "A guest's ok before the sync should end on Close."
		return "")


func test_the_hint_is_there_again() -> String:
	return await _in_room("called", func(scene: WalkAreaScene) -> String:
		GameState.elevator_state.weights = 1500
		GameState.elevator_state.miss = 3
		for guest: bool in [false, true]:  # And for somebody who joins later.
			FarmCommands.guest = guest
			var page: ElevatorRackUI = await _open(scene)
			if page == null or page._message.text != _hint(1500) or page._kg.text != _total(1500):
				return "The last hint should be on the page (guest %s)." % guest
			await _close()
		return "")


func test_the_rack_page_fits_at_each_text_size() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		var why: String = await _text._at(size, func() -> String:
			return await _in_room("called", func(scene: WalkAreaScene) -> String:
				var page: ElevatorRackUI = await _open(scene)
				if page == null:
					return "Nothing opened."
				for long: String in ["", ElevatorCase.hint("weigh", { "slip": "light" }), ElevatorCase.hint("weigh", { "slip": "heavy" })]:
					page._say(long)
					await _world._frames(2)
					var problem: String = _text._outside(page)
					if problem != "":
						return problem
				for button: Button in page._buttons.values():
					if button.get_minimum_size().x > button.size.x + 0.5:
						return "'%s' is cut." % button.text
				return ""))
		if why != "":
			return "At %s: %s" % [size, why]
	return ""


func test_every_station_keeps_its_cell_and_the_plates_follow() -> String:
	return await _in_room("called", func(scene: WalkAreaScene) -> String:
		var checks: Array = []
		for station: String in ElevatorRooms.CELLS[LOBBY]:
			checks.append([ElevatorRooms.CELLS[LOBBY][station], "elevator:" + station])
		for stair: Dictionary in scene.area.stairs:
			checks.append([stair["cell"], "stairs:" + str(stair["id"])])
		if scene.area.has_exit():
			checks.append([scene.area.hatch_cell, "hatch"])
		for check: Array in checks:
			scene.walker.position = scene.area.cell_to_world(check[0])
			await _world._frames(1)
			var target: Dictionary = scene.nearest_target()
			if target.is_empty() or target["call"] != scene._interactions[check[1]][0]:
				return "E on the cell of %s should use it." % check[1]
		for guest: bool in [false, true]:
			FarmCommands.guest = guest
			for kg: int in [0, 900, 1500, 1200]:
				GameState.elevator_state.weights = kg
				GameState.elevator_changed.emit()
				await _world._frames(3)
				if scene._elevator.rack.stacked != kg / ElevatorCase.PLATE_KG:
					return "%d kg should show %d plates, not %d." % [kg, kg / ElevatorCase.PLATE_KG, scene._elevator.rack.stacked]
		return "")
