extends RefCounted
## Slice 536a: the hotel's desk and the port page that turns the barometers round, opened in the
## real rooms and worked by key, pad and mouse, as host and as guest.

const TapeUI: GDScript = preload("res://tests/test_elevator_tape_ui.gd")
const LOBBY: String = ElevatorRooms.LOBBY_ID
const HOTEL: String = ElevatorSwap.ROOM_ID
const HOST: String = GameState.HOST_PLAYER_ID
const FIRST: String = ElevatorCase.FIRST
const SECOND: String = ElevatorCase.SECOND
const HOUR: float = 1.0 / 24.0
const INPUTS: Array[String] = ["key", "pad", "mouse"]

var _t: TapeUI = TapeUI.new()


## The room with everything measured, both ways round read, and Aurelia's question open.
func _in_room(id: String, body: Callable) -> String:
	var why: String = await _t._in_room(id, "measured", func(scene: WalkAreaScene) -> String:
		GameState.elevator_state.merge({ "second_at": "lobby", "readings": _t._books._swap_rows() }, true)
		GameState.quest_state[ElevatorSwap.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [HOST], "done": -1 }
		GameState.elevator_changed.emit()
		CoopSession.players.assign([HOST])
		return await body.call(scene))
	FarmCommands.guest = false
	CoopSession.players.clear()
	return why


## The same check as host and as guest, by key, pad and mouse.
func _each_way(id: String, check: Callable) -> String:
	for guest: bool in [false, true]:
		for by: String in INPUTS:
			var why: String = await _in_room(id, func(scene: WalkAreaScene) -> String: return await check.call(scene, guest, by))
			if why != "":
				return "%s, by %s: %s" % ["As a guest" if guest else "As host", by, why]
	return ""


## Presses a button and waits for the answer. "" or why it could not be pressed.
func _press(page: ElevatorPage, key: String, by: String) -> String:
	var button: Button = page._buttons[key]
	if button.disabled or not button.is_visible_in_tree():
		return "'%s' can't be pressed." % key
	var pressed: Array[int] = [0]
	button.pressed.connect(func() -> void: pressed[0] += 1, CONNECT_ONE_SHOT)
	if by == "mouse":
		await _t._click_at(button.get_global_rect().get_center())
	else:
		await _t._press(page, key, by == "pad")
	await _t._world._frames(6)
	return "" if pressed[0] == 1 else "'%s' was not pressed." % key


## Presses the same spot again, and then whatever has the focus, by key and pad: nothing changes,
## not even the line that was just said.
func _second_press(page: ElevatorPage, spot: Vector2) -> String:
	var after: String = _t._so_far(page)
	var now: float = GameClock.elapsed_days
	await _t._click_at(spot)
	await _t._world._frames(6)
	if _t._so_far(page) != after or GameClock.elapsed_days != now:
		return "A second click did something: %s, then %s." % [after, _t._so_far(page)]
	for pad: bool in [false, true]:
		await _t._again(pad)
		await _t._world._frames(6)
		if not is_instance_valid(page) or page.is_queued_for_deletion():
			return "Pressing again closed the page."
		if _t._so_far(page) != after or GameClock.elapsed_days != now:
			return "Pressing again did something: %s, then %s." % [after, _t._so_far(page)]
	return ""


func test_the_desk_and_the_port_fit_at_each_text_size() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		for kind: String in ["desk", "desk_empty", "desk_no_bottom", "desk_paid", "desk_filed", "port_lobby", "port_hotel"]:
			var room: String = LOBBY if kind == "port_lobby" else HOTEL
			var why: String = await _t._text._at(size, func() -> String:
				return await _in_room(room, func(scene: WalkAreaScene) -> String:
					var state: Dictionary = GameState.elevator_state
					match kind:
						"desk_empty":
							state.readings = []
						"desk_no_bottom":
							state.readings = [_t._books._row("f2", "first", 360), _t._books._row("f2", "second", 1800)]
						"desk_paid":
							state.swap_wrong = 2439
						"port_lobby":
							state.recorder_from = 100
							CoopSession.players.assign([HOST, "player_2"])
						"port_hotel":
							state.merge({ "up": SECOND, "recorder_from": 100 }, true)
					if kind.begins_with("port"):
						for i: int in 12:  # A full list.
							state.readings.append(_t._books._row("lobby", "second", 6 * 1440 + i))
					var page: ElevatorPage = await _t._open(scene, "port" if kind.begins_with("port") else "desk")
					if page == null:
						return "Nothing opened."
					if kind == "desk_filed":
						state.swap = 2568
						GameState.elevator_changed.emit()
					# The longest line that this page can say.
					page._say(ElevatorDeskUI.paid_text(state) if kind == "desk_paid" else ElevatorSwap.line("swapped_second" if kind == "port_lobby" else "swap_right"))
					await _t._world._frames(2)
					var problem: String = _t._text._outside(page)
					if problem != "":
						return problem
					for button: Button in page._buttons.values():
						if button.is_visible_in_tree() and button.get_minimum_size().x > button.size.x + 0.5:
							return "'%s' is cut." % button.text
					return ""
				)
			)
			if why != "":
				return "%s at %s: %s" % [kind, size, why]
	return ""


func test_the_desk_and_the_talk_are_two_cells() -> String:
	return await _in_room(HOTEL, func(scene: WalkAreaScene) -> String:
		if ElevatorRooms.CELLS[HOTEL]["desk"] != Vector2i(6, 3):
			return "The desk's cell is (6, 3)."
		var page: ElevatorPage = await _t._open(scene, "desk")
		if not page is ElevatorDeskUI:
			return "E at (6, 3) should open the desk."
		page.queue_free()
		await _t._world._frames(3)
		scene.walker.position = scene.area.cell_to_world(Vector2i(7, 3))
		await _t._world._frames(3)
		scene.use_nearest()
		await _t._world._frames(3)
		var talk := _t._world._tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		var whose: String = "" if talk == null else talk.npc_id
		if talk != null:
			talk.free()
			RoverController.input_blocked = false
		if whose != "aurelia" or _t._page(scene) != null:
			return "E at (7, 3) should open Aurelia's talk, not '%s'." % whose
		return ""
	)


## What a click at that spot of the room finds, as the viewport picks it.
func _clicked(scene: WalkAreaScene, at: Vector3) -> Node:
	var pixel: Vector2 = scene.camera.unproject_position(at)
	var from: Vector3 = scene.camera.project_ray_origin(pixel)
	var ray := PhysicsRayQueryParameters3D.create(from, from + scene.camera.project_ray_normal(pixel) * scene.camera.far, 0xFFFFFFFF)
	ray.collide_with_areas = true
	var passed: Array[RID] = []
	for _try: int in 64:
		ray.exclude = passed
		var hit := scene.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") as CollisionObject3D
		if hit == null or hit.input_ray_pickable:
			return hit
		passed.append(hit.get_rid())
	return null


## With the Penhallows standing there: a click on her is the talk, and one at the desk's spot the page.
func test_a_click_on_aurelia_talks_and_one_at_the_desk_opens_it() -> String:
	return await _in_room(HOTEL, func(scene: WalkAreaScene) -> String:
		var desk: Vector3 = scene.area.cell_to_world(ElevatorRooms.CELLS[HOTEL]["desk"])
		scene.walker.position = desk
		await _t._world._frames(3)
		scene.camera.global_position = scene.camera._desired_position()
		var her: Vector3 = ElevatorTalk.PLACES["aurelia"]["figures"]["aurelia"][0]
		for height: float in [1.0, 1.5]:
			var found: Node = _clicked(scene, her + Vector3(0.0, height, 0.0))
			if found == null or found.name != "TalkSpotAurelia":
				return "A click on Aurelia at %s m finds %s." % [height, found]
		var click: Clickable = scene._interactions["elevator:desk"][1]
		for height: float in [0.05, 1.0]:
			if _clicked(scene, desk + Vector3(0.0, height, 0.0)) != click:
				return "A click at the desk, %s m up, finds %s." % [height, _clicked(scene, desk + Vector3(0.0, height, 0.0))]
		click.clicked.emit()
		await _t._world._frames(3)
		return "" if _t._page(scene) is ElevatorDeskUI else "A click at the desk opens %s." % _t._page(scene)
	)


func test_without_the_question_the_desk_says_one_line() -> String:
	return await _in_room(HOTEL, func(scene: WalkAreaScene) -> String:
		GameState.quest_state.erase(ElevatorSwap.QUEST_ID)
		if await _t._open(scene, "desk") != null or scene._hint.text != ElevatorRoom.say("desk"):
			return "Without the quest: '%s'." % scene._hint.text
		GameState.quest_state[ElevatorSwap.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [HOST], "done": -1 }
		GameState.elevator_state.swap = 2568
		if await _t._open(scene, "desk") != null or scene._hint.text != ElevatorSwap.line("swap_filed"):
			return "With its height: '%s'." % scene._hint.text
		return ""
	)


func test_the_desk_shows_both_heights_and_never_the_middle() -> String:
	return await _in_room(HOTEL, func(scene: WalkAreaScene) -> String:
		var state: Dictionary = GameState.elevator_state
		var heights: Array[float] = ElevatorSwap.heights(state.readings)
		var page := await _t._open(scene, "desk") as ElevatorDeskUI
		for i: int in 2:
			if page._heights[i].text != ElevatorPage.m_text(roundi(heights[i])) or not page._pairs[i].text.contains(ElevatorSheetUI.minutes_text([0, 5][i])):
				return "Row %d says %s, %s." % [i, page._heights[i].text, page._pairs[i].text]
		if page._value != roundi(heights[0] / 10.0) * 10 or page._picked.text != ElevatorPage.m_text(page._value):
			return "It should start at the first height: %d." % page._value
		var middle: int = roundi((heights[0] + heights[1]) / 2.0)
		for label: Label in page.find_children("*", "Label", true, false):
			for said: int in [middle, roundi(middle / 10.0) * 10]:
				if label.text.contains(SP811.integer(said)):
					return "The page gives the middle away: %s." % label.text
		page.queue_free()
		await _t._world._frames(2)
		# One way missing: it says which, and starts at the other's height.
		state.readings = state.readings.slice(2)
		page = await _t._open(scene, "desk") as ElevatorDeskUI
		if page._heights[0].text != "" or page._pairs[0].text != PlayerText.glue(ElevatorDeskUI.pair_text(state.readings, FIRST, {})) \
				or page._value != roundi(heights[1] / 10.0) * 10:
			return "With one way: '%s', %d." % [page._pairs[0].text, page._value]
		page.queue_free()
		await _t._world._frames(2)
		state.readings = []
		page = await _t._open(scene, "desk") as ElevatorDeskUI
		return "" if page._buttons["give"].disabled and page._picked.text == ElevatorPage.line("no_number") else "With nothing read there is nothing to give."
	)


func test_giving_the_number_and_pressing_again() -> String:
	return await _each_way(HOTEL, func(scene: WalkAreaScene, guest: bool, by: String) -> String:
		var state: Dictionary = GameState.elevator_state
		var page := await _t._open(scene, "desk") as ElevatorDeskUI
		if _t._focus() != page._buttons["by_-10"]:
			return "The focus starts on %s." % _t._focus()
		if guest:
			_t._as_guest()
		var give: Vector2 = page._buttons["give"].get_global_rect().get_center()
		var now: float = GameClock.elapsed_days
		var wrong: int = page._value
		var why: String = await _press(page, "give", by)
		if why != "":
			return why
		if state.swap_wrong != wrong or state.miss != 1 or absf(GameClock.elapsed_days - now - HOUR) > 1.0e-6:
			return "%d should cost an hour: %s." % [wrong, state]
		if page._message.text != PlayerText.glue(ElevatorPage.line("desk_hour")) or page._paid.text != PlayerText.glue(ElevatorDeskUI.paid_text(state)):
			return "It says '%s' and '%s'." % [page._message.text, page._paid.text]
		why = await _second_press(page, give)
		if why != "":
			return "After a wrong number: " + why
		for i: int in 3:
			why = await _press(page, "by_-100", by)
			if why != "":
				return why
		var value: int = wrong - 300
		if page._value != value or value < ElevatorCase.SWAP_M.x or value > ElevatorCase.SWAP_M.y:
			return "Three times 100 m less: %d." % page._value
		now = GameClock.elapsed_days
		why = await _press(page, "give", by)
		if why != "":
			return why
		if state.swap != value or GameClock.elapsed_days != now or page._message.text != PlayerText.glue(ElevatorSwap.line("swap_right")):
			return "%d should be right: %d, '%s'." % [value, state.swap, page._message.text]
		if _t._focus() == null or _t._focus() == page._close or page._buttons["give"].text != ElevatorPage.line("desk_given") or not page._buttons["by_10"].disabled:
			return "Once it is filed the focus is on %s." % _t._focus()
		why = await _second_press(page, give)
		return "" if why == "" else "After the right number: " + why
	)


func test_the_paid_hint_stands_and_a_friend_speaks_once() -> String:
	return await _in_room(HOTEL, func(scene: WalkAreaScene) -> String:
		var state: Dictionary = GameState.elevator_state
		state.swap_wrong = 2850
		var page := await _t._open(scene, "desk") as ElevatorDeskUI
		if page._paid.text != PlayerText.glue(ElevatorDeskUI.paid_text(state)) or page._message.text != "":
			return "On opening: '%s', '%s'." % [page._paid.text, page._message.text]
		if not page._paid.text.contains(PlayerText.glue(ElevatorSwap.paid_hint(state))):
			return "The hint is not in '%s'." % page._paid.text
		# A friend pays for another one.
		state.swap_wrong = 2439
		GameState.elevator_changed.emit()
		var words: String = PlayerText.glue(ElevatorDeskUI.paid_text(state))
		if page._message.text != words or page._paid.text != words:
			return "A friend's wrong number: '%s', '%s'." % [page._message.text, page._paid.text]
		page._say("")
		GameState.elevator_changed.emit()
		if page._message.text != "" or page._paid.text != words:
			return "It should speak once and stand: '%s'." % page._message.text
		# And then a friend has it.
		state.merge({ "swap": 2568, "swap_wrong": 0 }, true)
		GameState.elevator_changed.emit()
		await _t._world._frames(2)
		if page._message.text != PlayerText.glue(ElevatorPage.line("friend_filed")) or page._paid.text != "" or _t._focus() == page._close:
			return "A friend's right number: '%s', focus on %s." % [page._message.text, _t._focus()]
		return await _second_press(page, page._buttons["give"].get_global_rect().get_center())
	)


func test_the_port_turns_them_round_once() -> String:
	return await _each_way(LOBBY, func(scene: WalkAreaScene, guest: bool, by: String) -> String:
		var state: Dictionary = GameState.elevator_state
		var page := await _t._open(scene, "port") as ElevatorPortUI
		if guest:
			_t._as_guest()
		for up: String in [SECOND, FIRST]:
			var button: Button = page._buttons["swap"]
			if button.text != ElevatorPage.line("take_%s_up" % up) or not page._buttons["read"].visible or not page._buttons["read_second"].visible:
				return "The button says '%s'." % button.text
			var spot: Vector2 = button.get_global_rect().get_center()
			var why: String = await _press(page, "swap", by)
			if why != "":
				return why
			if state.up != up or page._message.text != PlayerText.glue(ElevatorSwap.line("swapped_" + up)):
				return "%s should go up: %s, '%s'." % [up, state.up, page._message.text]
			if _t._focus() == null or _t._focus() == page._close or _t._focus() == button:
				return "After it the focus is on %s." % _t._focus()
			why = await _second_press(page, spot)
			if why != "":
				return why
			# A reading, and they can be turned again.
			why = await _press(page, "read", by)
			if why != "":
				return why
		# The recorder is in the way, and the page says so.
		state.recorder_from = 100
		GameState.elevator_changed.emit()
		var refused: String = await _press(page, "swap", by)
		if refused != "":
			return refused
		return "" if state.up == FIRST and page._message.text == PlayerText.glue(ElevatorSwap.line("recorder_first")) else "With the recorder on: '%s'." % page._message.text
	)


## A friend turns them, first with the page just open and then after a turn of one's own. The button
## never waits for that: pressed, it says so and changes nothing, and after a reading it turns them.
func test_a_friends_turn_is_said_and_never_undone() -> String:
	return await _each_way(LOBBY, func(scene: WalkAreaScene, guest: bool, by: String) -> String:
		var state: Dictionary = GameState.elevator_state
		var page := await _t._open(scene, "port") as ElevatorPortUI
		if guest:
			_t._as_guest()
		for turn: String in ["just opened", "after a turn of one's own"]:
			var button: Button = page._buttons["swap"]
			button.grab_focus()
			state.up = ElevatorSwap.other(state.up)
			GameState.elevator_changed.emit()
			await _t._world._frames(2)
			var up: String = state.up
			var spot: Vector2 = button.get_global_rect().get_center()
			var why: String = await _press(page, "swap", by)
			if why == "" and (state.up != up or page._message.text != PlayerText.glue(ElevatorSwap.line("changed"))):
				why = "it is %s, '%s'." % [state.up, page._message.text]
			if why == "":
				why = await _second_press(page, spot)
			if why == "":
				why = await _press(page, "read", by)
			if why == "":
				why = await _press(page, "swap", by)
			if why == "" and state.up == up:
				why = "after a reading they don't turn: '%s'." % page._message.text
			if why != "":
				return "%s: %s" % [turn, why]
		return ""
	)


func test_without_the_question_the_port_is_as_before() -> String:
	return await _in_room(LOBBY, func(scene: WalkAreaScene) -> String:
		GameState.quest_state.erase(ElevatorSwap.QUEST_ID)
		var page := await _t._open(scene, "port") as ElevatorPortUI
		return "The page offers to change them." if page._buttons["swap"].is_visible_in_tree() or not page._buttons["swap"].disabled else ""
	)


func test_upstairs_the_port_reads_the_one_that_is_up() -> String:
	for up: String in ElevatorCase.METERS:
		var why: String = await _in_room(HOTEL, func(scene: WalkAreaScene) -> String:
			var state: Dictionary = GameState.elevator_state
			var now: int = ElevatorCase.minute_at(GameClock.elapsed_days)
			# Below only the same barometer was read just now: that is no bottom for this one.
			state.merge({ "up": up, "readings": [_t._books._row("lobby", up, now)] }, true)
			var page := await _t._open(scene, "port") as ElevatorPortUI
			if page._buttons["read"].text != ElevatorPage.line("read_up_" + up) or page._buttons["read_second"].visible or page._buttons["swap"].is_visible_in_tree():
				return "The button says '%s'." % page._buttons["read"].text
			await _t._press(page, "read")
			var row: Dictionary = state.readings[-1]
			if state.readings.size() != 2 or row.place != "f2" or row.meter != up:
				return "It read %s." % row
			if page._kind.text != PlayerText.glue(ElevatorPage.line("kind_" + up)) or page._cells[3].text != ElevatorPage.line("no_bottom"):
				return "It says '%s', '%s'." % [page._kind.text, page._cells[3].text]
			state.readings.append(_t._books._row("lobby", ElevatorSwap.other(up), now))
			state.readings.append(state.readings.pop_at(1))  # Upstairs on top of the list again.
			GameState.elevator_changed.emit()
			return "" if page._cells[3].text != ElevatorPage.line("no_bottom") else "With the other one below it still says so."
		)
		if why != "":
			return "The %s one up: %s" % [up, why]
	return ""


func test_the_lobbys_wall_shows_the_one_that_stayed() -> String:
	return await _in_room(LOBBY, func(scene: WalkAreaScene) -> String:
		var scuffs: Node3D = scene._elevator.second_barometer.parts["scuffs"]
		for guest: bool in [false, true]:
			FarmCommands.guest = guest
			for up: String in [SECOND, FIRST]:
				GameState.elevator_state.up = up
				GameState.elevator_changed.emit()
				await _t._world._frames(3)
				if not scene._elevator.second_barometer.visible or scuffs.visible != (up == FIRST):
					return "%s, with the %s one up the wall shows the wrong one." % ["On a guest" if guest else "On the host", up]
		return ""
	)
