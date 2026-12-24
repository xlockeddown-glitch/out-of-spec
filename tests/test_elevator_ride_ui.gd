extends RefCounted
## The scene keeps its own note. A host can answer after dawn, a guest can see dawn in two packets.

const Tape: GDScript = preload("res://tests/test_elevator_tape_ui.gd")
const Top: GDScript = preload("res://tests/test_elevator_top.gd")
const CAR: String = ElevatorRooms.CAR_ID
const HOST: String = GameState.HOST_PLAYER_ID
const FRIEND: String = "player_2"

var _t: Tape = Tape.new()


func _in_car(body: Callable) -> String:
	var held: Array = [CoopSession.players.duplicate(), CoopBeds.in_bed.duplicate(), CoopBeds.cooldown_ms,
		CoopBeds._last_solo_msec, GameClock.seconds_per_day, SaveGame.farm_open, SaveGame.open_path,
		GameClock._host_days, GameClock._host_limit, CoopBeds.is_processing()]
	SaveGame.farm_open = false
	GameClock.seconds_per_day = 0.0
	CoopSession.players.assign([HOST])
	CoopBeds.cooldown_ms = 0
	CoopBeds.in_bed.clear()
	var why: String = await _t._in_room(CAR, "ordered", func(scene: WalkAreaScene) -> String:
		Top.new()._ready_to_ride(GameState)
		GameState.elevator_state.car = {"from": "f1", "to": "f1", "left": 6.0}
		GameClock.paused = false
		scene.walker.position = scene.area.cell_to_world(ElevatorRooms.CELLS[CAR].lever)
		await _t._world._frames(3)
		var out: Variant = await body.call(scene)
		FarmCommands.guest = false
		return out if out is String else "The ride test stopped early.")
	CoopSession.players.assign(held[0])
	CoopBeds.in_bed.assign(held[1])
	CoopBeds.cooldown_ms = held[2]
	CoopBeds._last_solo_msec = held[3]
	GameClock.seconds_per_day = held[4]
	SaveGame.farm_open = held[5]
	SaveGame.open_path = held[6]
	GameClock._host_days = held[7]
	GameClock._host_limit = held[8]
	CoopBeds.set_process(held[9])
	return why


func _lever(scene: WalkAreaScene) -> ElevatorCarUI:
	scene.use_nearest()
	await _t._world._frames(3)
	for child: Node in scene.get_children():
		if child is ElevatorCarUI:
			return child
	return null


func _ride(scene: WalkAreaScene) -> ElevatorRideUI:
	for child: Node in scene.get_children():
		if child is ElevatorRideUI:
			return child
	return null


func _cancel(pad: bool) -> void:
	for down: bool in [true, false]:
		var event: InputEvent = InputEventJoypadButton.new() if pad else InputEventKey.new()
		if pad:
			event.button_index = JOY_BUTTON_B
		else:
			event.keycode = KEY_ESCAPE
			event.physical_keycode = KEY_ESCAPE
		event.pressed = down
		_t._world._tree().root.push_input(event)
	await _t._world._frames(3)


func test_solo_notes_the_day_before_the_request() -> String:
	return await _in_car(func(scene: WalkAreaScene) -> String:
		var page: ElevatorCarUI = await _lever(scene)
		if page == null or not page._doze.visible or page._said_key.visible:
			return "The lever should offer the first ride."
		var was_blocked: bool = page._blocked_before
		page._doze.grab_focus()
		page._doze.pressed.emit()
		page._doze.pressed.emit()
		if GameClock.get_day_index() != 8 or _t._focus() != page._close:
			return "A double press should give one immediate morning and harmless focus."
		await _t._world._frames(3)
		var ride: ElevatorRideUI = _ride(scene)
		if ride == null or not ride.story or ride.from_m != 800.0 or _t._focus() != ride.skip or not RoverController.input_blocked:
			return "The solo request lost the evening, starting height, or Skip focus."
		ride.set_process(false)
		var previous: float = ride.from_m
		for i: int in 5:
			ride._show_at(ElevatorRideUI.WORDS_AT[i])
			if ride.words.text != ElevatorTop.said()[i] or ride.height_m <= previous:
				return "The climb or words stopped at %d." % i
			previous = ride.height_m
		if previous != 5000.0 or not ride.words.text.contains("Floor 6."):
			return "The doors should open at 5000 m."
		# The friend's pose still reaches this screen while the picture is up.
		CoopWalkers.enter_area(FRIEND, CAR, [-1.0, 0.0, 0.0, 0.0, 1.0])
		scene._show_friends(0.1)
		var first: Vector3 = scene.friends[FRIEND].position
		CoopWalkers.enter_area(FRIEND, CAR, [1.0, 0.0, 0.0, 0.0, 1.0])
		scene._show_friends(0.1)
		if scene.friends[FRIEND].position.x <= first.x:
			return "The ride stopped a friend."
		await _cancel(false)
		if _ride(scene) != null or RoverController.input_blocked != was_blocked or not scene._doze_note.is_empty():
			return "Esc did not give the room back."
		page = await _lever(scene)
		if page == null or not page._said_key.visible:
			return "The words are missing after Skip."
		page._said_key.grab_focus()
		await _t._again(true)
		for i: int in 5:
			if not page._said.visible or page._said.get_child(i).text != ElevatorTop.said()[i]:
				return "The replay lost line %d." % i
		await _t._again()
		page._doze.grab_focus()
		await _t._again()
		await _t._world._frames(2)
		ride = _ride(scene)
		if ride == null or ride.story or GameClock.get_day_index() != 9:
			return "Later nights should still have a ride."
		ride._show_at(20.0)
		if ride.words.text != "":
			return "Merritt told it twice."
		await _t._click_spot(ride.skip)
		return "" if _ride(scene) == null else "The mouse did not skip.")


func _guest() -> void:
	# The host sends the list, so no local host tick should prune it.
	CoopBeds.set_process(false)
	CoopSession.players.assign([HOST, FRIEND])
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
		await _t._world._tree().process_frame
		if action == &"get_up":
			CoopBeds.in_bed.clear()
			return ""
		return {"ok": action == &"elevator_doze", "line": ElevatorTop.line("dozed")}


func _clock(days: float, asleep: bool) -> String:
	var packet: Dictionary = FarmSync.clock()
	packet.elapsed_days = days
	packet.in_bed = [HOST] if asleep else []
	return FarmSync.follow_clock(packet)


func _morning() -> void:
	GameState.elevator_state.stage = "top"
	GameState.elevator_state.car = {"from": "top", "to": "top", "left": 7.0}
	GameState.elevator_changed.emit()


func test_guest_waits_for_both_clock_and_car_and_rides_once() -> String:
	return await _in_car(func(scene: WalkAreaScene) -> String:
		_guest()
		var page: ElevatorCarUI = await _lever(scene)
		page._doze.grab_focus()
		await _t._again(true)
		await _t._world._frames(3)
		if _clock(6.5, true) != "":
			return "The guest rejected the evening."
		await _t._world._frames(2)
		if not scene.walker.asleep or not scene.nearest_target().hint.contains("get up"):
			return "The waiting guest should stand still with Get up."
		if _clock(7.0, false) != "":
			return "The guest rejected the morning."
		await _t._world._frames(2)
		if _ride(scene) != null:
			return "The guest rode before the car arrived."
		_morning()
		await _t._world._frames(3)
		var ride: ElevatorRideUI = _ride(scene)
		if ride == null or not ride.story or _t._focus() != ride.skip or scene.walker.asleep:
			return "The guest missed the first ride."
		ride.set_process(false)
		ride._show_at(0.3)
		await _cancel(true)
		if _ride(scene) == null:
			return "The first press lost the ride."
		ride._show_at(1.0)
		await _cancel(true)
		_morning()
		await _t._world._frames(3)
		return "" if _ride(scene) == null else "Pad B did not skip, or the guest rode twice.")


## A notebook stays open at dawn. Under the ride it would hand the input back in the wrong order.
func test_the_ride_waits_for_an_open_page() -> String:
	return await _in_car(func(scene: WalkAreaScene) -> String:
		var free_before: bool = RoverController.input_blocked
		# As when a guest closes the lever and opens a page before the host has answered.
		var other: ElevatorPlateUI = ElevatorPlateUI.new()
		other.scene = scene
		scene.add_child(other)
		scene.request_doze()
		await _t._world._frames(3)
		if GameClock.get_day_index() != 8 or _ride(scene) != null:
			return "The ride opened over another page."
		# A friend may take the car down while the page is up. The night was still ridden.
		GameState.elevator_state.car = {"from": "top", "to": "lobby", "left": 8.0}
		await _t._world._frames(2)
		other.queue_free()
		await _t._world._frames(4)
		var ride: ElevatorRideUI = _ride(scene)
		if ride == null or not ride.story or _t._focus() != ride.skip:
			return "The ride did not come after the page."
		ride.set_process(false)
		ride._show_at(0.2)
		ride.skip.pressed.emit()
		await _t._world._frames(2)
		if _ride(scene) == null:
			return "A press by habit skipped the ride."
		for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]:
			var event := InputEventAction.new()
			event.action = action
			event.pressed = true
			_t._world._tree().root.push_input(event)
			await _t._world._frames(1)
			if _t._focus() != ride.skip:
				return "%s left the ride." % action
		ride._show_at(1.0)
		ride.skip.pressed.emit()
		await _t._world._frames(3)
		if _ride(scene) != null or RoverController.input_blocked != free_before:
			return "The ride kept the input."
		return "")


func test_getting_up_and_sleeping_elsewhere_give_no_picture() -> String:
	for way: String in ["interact", "menu", "elsewhere"]:
		var why: String = await _in_car(func(scene: WalkAreaScene) -> String:
			_guest()
			if way != "elsewhere":
				var page: ElevatorCarUI = await _lever(scene)
				page._doze.grab_focus()
				await _t._again()
				await _t._world._frames(3)
				if _clock(6.5, true) != "":
					return "No evening."
				await _t._world._frames(3)
				if _t._focus() != page._close:
					return "The second press could wake the sleeper."
				await _t._again(true)
				if not scene.walker.asleep:
					return "The second press got the sleeper up."
				var menu := EndDayPage.new()
				scene.add_child(menu)
				menu.open()
				if menu._go.text != "GET UP" or menu._go.disabled:
					return "The End Day page cannot wake the sleeper."
				if way == "menu":
					menu._go.pressed.emit()
				else:
					scene.use_nearest()
				await _t._world._frames(3)
				if scene.walker.asleep or not scene._doze_note.is_empty():
					return "The ride survived getting up."
			if _clock(7.0, false) != "":
				return "No morning."
			_morning()
			await _t._world._frames(3)
			return "" if _ride(scene) == null else "A non-rider saw the ride.")
		if why != "":
			return way + " " + why
	return ""


## A guest dozes twice before the host has answered: the refusal of the second keeps the ride.
func test_a_second_doze_before_the_answer_keeps_the_ride() -> String:
	return await _in_car(func(scene: WalkAreaScene) -> String:
		_guest()
		scene.request_doze()
		var second: Variant = await scene.request_doze()
		if second is Dictionary and second.get("ok", false):
			return "Setup: the second doze should be refused."
		await _t._world._frames(3)
		return "" if scene._doze_note.get("accepted", false) else "The second press lost the ride.")


func test_lever_story_picture_and_plate_fit() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		var why: String = await _t._text._at(size, func() -> String:
			var car: String = await _in_car(func(scene: WalkAreaScene) -> String:
				_morning()
				var page: ElevatorCarUI = await _lever(scene)
				var outside: String = _t._text._outside(page)
				if outside != "":
					return outside
				page._said_key.pressed.emit()
				await _t._world._frames(3)
				outside = _t._text._outside(page)
				if outside != "":
					return outside
				page.free()
				var ride: ElevatorRideUI = ElevatorRideUI.open_over(scene, 0.0, true)
				ride.set_process(false)
				for second: float in ElevatorRideUI.WORDS_AT:
					ride._show_at(second)
					await _t._world._frames(3)
					outside = _t._text._outside(ride)
					if outside != "":
						return outside
				return "")
			if car != "":
				return car
			return await _t._in_room("elevator_top", "ordered", _plate_and_room))
		if why != "":
			return "At size %s: %s" % [size, why]
	return ""


func _plate_and_room(scene: WalkAreaScene) -> String:
	Top.new()._ready_to_ride(GameState)
	_morning()
	var page := await _t._open(scene, "plate") as ElevatorPlateUI
	if page == null or _t._focus() != page._close or not page._buttons.write.visible:
		return "The blank plate should open on Close."
	await _t._press(page, "write")
	if page._message.text != "Read the port first, dear.":
		return "No reminder at the plate."
	var outside: String = _t._text._outside(page)
	if outside != "":
		return outside
	GameState.elevator_state.readings.append(_t._books._row("top", "first", 0))
	await _t._press(page, "write", true)
	if page._buttons.write.visible or _t._focus() != page._close or page._body.text != ElevatorTop.line("written"):
		return "The plate did not settle on Close."
	page.free()
	var room: ElevatorRoom = scene._elevator
	var kettle: ElevatorFloorProps = room.furniture.piece("kettle")
	if kettle.steaming or not scene._elevator_people.has("merritt"):
		return "The kettle or Merritt is wrong before tea."
	var merritt: Node3D = room._people["merritt"][0]
	for near: bool in [false, true, false]:
		scene.walker.position = scene.area.cell_to_world(Vector2i(3, 2) if near else Vector2i(6, 3))
		var walkers: Array[Node3D] = [scene.walker]
		room.turn_people(walkers, 10.0)
		if is_equal_approx(wrapf(merritt.rotation.y, -PI, PI), PI / 2.0) == near:
			return "Merritt should watch the window, and turn only to somebody near."
	scene.walker.position = scene.area.cell_to_world(Vector2i(2, 2)) + Vector3(0.0, 0.0, 0.3)
	await _t._world._frames(3)
	scene.use_nearest()
	await _t._world._frames(3)
	if not kettle.steaming or GameState.elevator_tea != "done":
		return "Sitting beside the love seat did not start the kettle."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 20.0)
	scene._update_elevator(0.0)
	if scene._elevator_people.has("merritt") or not is_equal_approx(room.furniture.piece("sunrise_window").dawn, 0.5) \
			or not is_equal_approx(room.furniture.piece("lamp").lighted, 0.5):
		return "The room did not follow the evening clock."
	return ""
