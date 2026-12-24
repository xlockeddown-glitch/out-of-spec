extends RefCounted
## Slice 537: the commissioning card's page in the real lobby, by key, pad and mouse, alone and as
## a guest, with the car's lamp and the lever page at the last stop.

const Tape: GDScript = preload("res://tests/test_elevator_tape_ui.gd")
const LOBBY: String = ElevatorRooms.LOBBY_ID
const CAR: String = ElevatorRooms.CAR_ID
const Q: String = ElevatorMissing.QUEST_ID
## Longer than the time a changed page lets presses go by. [PLACEHOLDER]
const WAITED: float = 0.5

var _t: Tape = Tape.new()


## The book quest 4 leaves behind, with no clue looked at.
func _agreed(more: Dictionary = {}) -> Dictionary:
	var state: Dictionary = _t._books._state("agreed")
	state["seen"] = []
	state.merge(more, true)
	return state


func _take() -> void:
	GameState.quest_state[Q] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [GameState.HOST_PLAYER_ID], "done": -1 }
	CoopSession.players.assign([GameState.HOST_PLAYER_ID])


## In the lobby with the quest taken and the book in `more`.
func _taken(more: Dictionary, body: Callable) -> String:
	var why: String = await _t._in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
		GameState.elevator_state = _agreed(more)
		_take()
		return await body.call(scene))
	FarmCommands.guest = false
	CoopSession.players.clear()
	return why


func _card(scene: WalkAreaScene) -> ElevatorMissingUI:
	return await _t._open(scene, "card") as ElevatorMissingUI


func _wait() -> void:
	await _t._world._tree().create_timer(WAITED).timeout


func _dial(page: ElevatorPage, what: String, steps: Array) -> void:
	for by: int in steps:
		await _t._press(page, "%s_%d" % [what, by])


func _glued(said: String) -> String:
	return PlayerText.glue(said)


## The same spot, Enter and the pad's A, right after a press: nothing on the farm or the page moves.
## `since` is when the press that changed the part was made: the page must have started its hold
## then. The hold is started over, so a slow machine can't run out of it halfway through.
func _again_does_nothing(scene: WalkAreaScene, page: ElevatorMissingUI, spot: Vector2, since: int = -1) -> String:
	await _t._world._frames(6)
	var after: String = _so_far(page)
	if since >= 0:
		if page._hold_until < since + ElevatorMissingUI.HOLD_MS:
			return "A part that changed should hold presses for a moment."
		page._hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
	await _t._click_at(spot)
	for pad: bool in [false, true]:
		await _t._again(pad)
	await _t._world._frames(6)
	if _t._page(scene) != page:
		return "A second press closed the page."
	return "" if _so_far(page) == after else "A second press did something: %s, then %s." % [after, _so_far(page)]


func _so_far(page: ElevatorMissingUI) -> String:
	return var_to_str([GameState.elevator_state, GameClock.elapsed_days, page._message.text])


func test_which_page_the_card_opens() -> String:
	for taken: bool in [false, true]:
		for stage: String in ["running", "ordered", "agreed", "counted", "top"]:
			var why: String = await _t._in_room(LOBBY, "ordered", func(scene: WalkAreaScene) -> String:
				GameState.elevator_state = _t._books._state(stage)
				if taken:
					_take()
				var page: ElevatorPage = await _t._open(scene, "card")
				var want: bool = taken and stage in ["agreed", "counted", "top"]
				if (page is ElevatorMissingUI) != want or (not want and not page is ElevatorSheetUI):
					return "At %s, taken %s, the card opened %s." % [stage, taken, page]
				return "")
			CoopSession.players.clear()
			if why != "":
				return why
	return ""


func test_the_three_parts_alone_and_as_a_guest() -> String:
	for guest: bool in [false, true]:
		var why: String = await _taken({}, func(scene: WalkAreaScene) -> String:
			var page: ElevatorMissingUI = await _card(scene)
			if page == null or _t._focus() != page._buttons["left_100"]:
				return "The page should open on the dial: %s." % _t._focus()
			if guest:
				_t._as_guest()
			await _dial(page, "left", [100, 100, 100, 10, 10, 10, 10])
			if page._picked["left"].text != ElevatorPage.m_text(340):
				return "The dial shows %s." % page._picked["left"].text
			# Part one.
			var spot: Vector2 = page._buttons["give_left"].get_global_rect().get_center()
			var since: int = Time.get_ticks_msec()
			await _t._press(page, "give_left")
			await _t._world._frames(6)
			var st: Dictionary = GameState.elevator_state
			if st.left != 340 or page._part != 1 or _t._focus() != page._close or page._message.text != _glued(ElevatorMissing.line("right_left")):
				return "After 340: %s, part %d, focus %s, '%s'." % [st.left, page._part, _t._focus(), page._message.text]
			var problem: String = await _again_does_nothing(scene, page, spot, since)
			if problem != "":
				return problem
			# Part two: the five excuses, each once.
			await _wait()
			var keys: Array = ["stretch", "warm_cable", "wheel", "air", "barometers"]
			for key: String in keys.slice(0, 4):
				await _t._press(page, "most_" + key)
				await _t._press(page, "most_" + key)
				if page._buttons["most_" + key].text != ElevatorMissing.line("given"):
					return "'%s' should read as given." % key
			if page._tally.text != _glued(ElevatorMissing.line("tally").format({ "given": ElevatorPage.m_text(103), "missing": ElevatorPage.m_text(237) })):
				return "After four the tally says '%s'." % page._tally.text
			if GameState.elevator_state.why:
				return "Four excuses are not all."
			spot = page._buttons["most_barometers"].get_global_rect().get_center()
			since = Time.get_ticks_msec()
			await _t._press(page, "most_barometers")
			await _t._world._frames(6)
			if page._tally.text != _glued(ElevatorMissing.line("tally").format({ "given": ElevatorPage.m_text(148), "missing": ElevatorPage.m_text(192) })):
				return "All five: '%s'." % page._tally.text
			if not GameState.elevator_state.why or page._part != 2 or _t._focus() != page._close or page._message.text != _glued(ElevatorMissing.why_words("most")):
				return "After all five: part %d, focus %s, '%s'." % [page._part, _t._focus(), page._message.text]
			if not page._found[0].visible or not page._found[1].visible or page._found[2].visible:
				return "What is done stays above as one line each."
			problem = await _again_does_nothing(scene, page, spot, since)
			if problem != "":
				return problem
			# Part three: a wrong height is paid once, however often it is pressed.
			await _wait()
			await _dial(page, "stop", [100, 100, 100, 10, 10, 10, 10])
			var now: float = GameClock.elapsed_days
			spot = page._buttons["give_stop"].get_global_rect().get_center()
			await _t._press(page, "give_stop")
			await _t._world._frames(6)
			st = GameState.elevator_state
			if st.stop_wrong != 340 or GameClock.elapsed_days <= now or page._message.text != _glued(ElevatorPage.line("desk_hour")):
				return "340 should cost an hour: %s, '%s'." % [st, page._message.text]
			if not page._paid["stop"].text.contains(ElevatorMissing.paid_hint(st, "stop").left(20)):
				return "The paid words should stand on the page: '%s'." % page._paid["stop"].text
			problem = await _again_does_nothing(scene, page, spot)
			if problem != "":
				return problem
			# 340 + 4000 + 600 + 60 = 5000.
			await _dial(page, "stop", [1000, 1000, 1000, 1000, 100, 100, 100, 100, 100, 100, 10, 10, 10, 10, 10, 10])
			spot = page._buttons["give_stop"].get_global_rect().get_center()
			since = Time.get_ticks_msec()
			await _t._press(page, "give_stop")
			await _t._world._frames(6)
			if GameState.elevator_state.stage != "counted" or page._part != 3 or _t._focus() != page._close:
				return "5000 should count it: %s, part %d, focus %s." % [GameState.elevator_state.stage, page._part, _t._focus()]
			if not page._closing.visible or page._closing.text != _glued("\n".join(PackedStringArray(ElevatorMissing.closing_lines(GameState.elevator_state)))):
				return "Merritt should speak: '%s'." % page._closing.text
			problem = await _again_does_nothing(scene, page, spot, since)
			if problem != "":
				return problem
			await _wait()
			await _t._again()
			await _t._world._frames(3)
			return "" if _t._page(scene) == null else "Close should close the page after a moment.")
		if why != "":
			return "%s: %s" % ["As a guest" if guest else "Alone", why]
	return ""


func test_it_is_only_an_error() -> String:
	return await _taken({ "left": 340 }, func(scene: WalkAreaScene) -> String:
		var page: ElevatorMissingUI = await _card(scene)
		await _t._press(page, "error")
		await _t._world._frames(4)
		if not GameState.elevator_state.why or page._message.text != _glued(ElevatorMissing.why_words("error")) or page._part != 2:
			return "The error button: part %d, '%s'." % [page._part, page._message.text]
		return "")


func test_a_friends_work_reaches_an_open_page() -> String:
	return await _taken({}, func(scene: WalkAreaScene) -> String:
		var page: ElevatorMissingUI = await _card(scene)
		var st: Dictionary = GameState.elevator_state
		await _dial(page, "left", [100, 100])
		st.left_wrong = 4660
		GameState.elevator_changed.emit()
		await _t._world._frames(2)
		if page._picked["left"].text != ElevatorPage.m_text(200) or not page._paid["left"].text.contains(ElevatorPage.m_text(4660)):
			return "A friend's wrong number should not move the dial: %s, '%s'." % [page._picked["left"].text, page._paid["left"].text]
		# This player pays for 200, and a friend's number takes its place: 200 stays paid, and says so.
		await _dial(page, "left", [10])
		await _t._press(page, "give_left")
		await _t._world._frames(4)
		var paid: float = GameClock.elapsed_days
		st.left_wrong = 4660
		GameState.elevator_changed.emit()
		await _t._world._frames(2)
		await _t._press(page, "give_left")
		await _t._world._frames(4)
		if GameClock.elapsed_days != paid or not page._message.text.contains(ElevatorPage.m_text(210)):
			return "A number paid for says its words again: '%s'." % page._message.text
		await _dial(page, "left", [10, 10])
		# The friend finds it, and this screen has not heard yet.
		st.left_wrong = 0
		st.left = 340
		var now: float = GameClock.elapsed_days
		await _t._press(page, "give_left")
		await _t._world._frames(4)
		if page._message.text != _glued(ElevatorMissing.line("done_left")) or page._part != 1 or GameClock.elapsed_days != now or st.left != 340:
			return "The slower one: part %d, '%s'." % [page._part, page._message.text]
		# The friend goes on while this page only looks.
		await _wait()
		st.why = true
		GameState.elevator_changed.emit()
		await _t._world._frames(2)
		if page._part != 2 or page._message.text != _glued(ElevatorPage.line("friend_filed")):
			return "The page should move on: part %d, '%s'." % [page._part, page._message.text]
		# A press meant for the excuses must not turn the dial that took their place.
		page._hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
		page._nudge("stop", 1000)
		if page._dial["stop"] != 0:
			return "The dial turned during the hold: %d." % page._dial["stop"]
		await _wait()
		page._nudge("stop", 1000)
		return "" if page._dial["stop"] == 1000 else "The dial should turn after the hold: %d." % page._dial["stop"])


func test_the_paid_words_and_the_clues_when_opened_again() -> String:
	var why: String = await _taken({ "left_wrong": 4660 }, func(scene: WalkAreaScene) -> String:
		var page: ElevatorMissingUI = await _card(scene)
		var want: String = _glued(ElevatorPage.line("desk_paid").format({ "height": ElevatorPage.m_text(4660),
			"hint": ElevatorCase.hint("left", { "slip": "have" }) }))
		return "" if page._paid["left"].text == want else "The card says '%s'." % page._paid["left"].text)
	if why != "":
		return why
	for seen: Array in [[], ["bell"], ["notch", "bell", "hook"]]:
		why = await _taken({ "stage": "counted", "left": 340, "why": true, "seen": seen }, func(scene: WalkAreaScene) -> String:
			var page: ElevatorMissingUI = await _card(scene)
			var want: String = _glued("\n".join(PackedStringArray(ElevatorMissing.closing_lines(GameState.elevator_state))))
			if not page._closing.is_visible_in_tree() or page._closing.text != want:
				return "Merritt says '%s'." % page._closing.text
			for clue: String in ElevatorCase.CLUES:
				if page._closing.text.contains(_glued(ElevatorMissing.line("clue_" + clue))) != (clue in seen):
					return "The line for '%s' is wrong with %s seen." % [clue, seen]
			GameState.elevator_state.stage = "top"
			GameState.elevator_changed.emit()
			await _t._world._frames(2)
			return "" if not page._closing.visible else "At the top she has said it.")
		if why != "":
			return why
	return ""


func test_the_page_fits_at_each_text_size() -> String:
	var books: Array = [
		{ "left_wrong": 4660 },
		{ "left": 340 },
		{ "left": 340, "why": true, "stop_wrong": 340 },
		{ "stage": "counted", "left": 340, "why": true, "seen": ["notch", "bell", "hook"], "stops": ["f1", "f2", "f3", "f4", "f5", "lobby"] },
	]
	for size: float in GameSettings.TEXT_SIZES:
		for more: Dictionary in books:
			var why: String = await _t._text._at(size, func() -> String:
				return await _taken(more, func(scene: WalkAreaScene) -> String:
					var page: ElevatorMissingUI = await _card(scene)
					page._say(ElevatorMissing.why_words("error"))
					await _t._world._frames(2)
					var problem: String = _t._text._outside(page)
					if problem != "":
						return problem
					for button: Button in page._buttons.values():
						if button.is_visible_in_tree() and button.get_minimum_size().x > button.size.x + 0.5:
							return "'%s' is cut." % button.text
					return ""))
			if why != "":
				return "%s at %s: %s" % [more, size, why]
	return ""


func test_the_cars_lamp_is_out_until_the_top_on_every_screen() -> String:
	for room: String in [CAR, LOBBY]:
		var why: String = await _t._in_room(room, "ordered", func(scene: WalkAreaScene) -> String:
			for guest: bool in [false, true]:
				if guest:
					_t._as_guest()
				for row: Array in [["agreed", true], ["counted", false], ["top", true]]:
					GameState.elevator_state = _t._books._state(row[0])
					GameState.elevator_state.car = ElevatorCase.clean().car
					GameState.elevator_changed.emit()
					await _t._world._frames(3)
					var lamps: Array[Node] = scene._elevator.car.find_children("Lamp*", "OmniLight3D", false, false)
					if lamps.is_empty() or lamps.any(func(lamp: Node) -> bool: return (lamp as OmniLight3D).visible != row[1]):
						return "At %s the lamps of %s should be %s (guest %s)." % [row[0], room, row[1], guest]
					# Only the car itself goes dark. The lobby keeps its own light.
					var lit: bool = row[1] or room != CAR
					var energy: float = (scene.get_node("Sky") as WorldEnvironment).environment.ambient_light_energy
					if lit == (energy < WalkAreaScene.LAMPS_OUT_ENERGY + 0.05) or lit != (scene._torch.omni_range == WalkAreaState.LIT_TORCH_M):
						return "At %s the light of %s is %s with a lamp of %s m (guest %s)." % [row[0], room, energy, scene._torch.omni_range, guest]
					if scene._torch.visible == lit:
						return "At %s the walker's own lamp in %s is %s (guest %s)." % [row[0], room, "lit" if scene._torch.visible else "out", guest]
			FarmCommands.guest = false
			return "")
		FarmCommands.guest = false
		if why != "":
			return why
	return ""


func test_the_levers_sixth_button_waits_for_the_top() -> String:
	for row: Array in [["agreed", "locked"], ["counted", "not_yet"], ["top", ""]]:
		var why: String = await _t._in_room(CAR, "ordered", func(scene: WalkAreaScene) -> String:
			GameState.elevator_state = _t._books._state(row[0])
			GameState.elevator_state.car = ElevatorCase.clean().car
			scene.walker.position = scene.area.cell_to_world(ElevatorRooms.CELLS[CAR]["lever"])
			await _t._world._frames(3)
			scene.use_nearest()
			await _t._world._frames(3)
			var page: ElevatorCarUI = null
			for child: Node in scene.get_children():
				if child is ElevatorCarUI:
					page = child
			if page == null:
				return "The lever's page did not open."
			var button: Button = page._buttons[ElevatorCase.TOP]
			if button.disabled != (row[0] == "agreed"):
				return "At %s the sixth button is wrong." % row[0]
			if row[1] != "" and page._message.text != PlayerText.glue(ElevatorCar.line(row[1])):
				return "At %s the page says '%s'." % [row[0], page._message.text]
			if row[0] == "counted":
				# Another refusal takes the line's place; the sixth button brings it back, by key and pad.
				for pad: bool in [false, true]:
					page._buttons[ElevatorCase.LOBBY].grab_focus()
					await _t._again(pad)
					await _t._world._frames(3)
					if page._message.text != PlayerText.glue(ElevatorCar.line("here")):
						return "The car is here already: '%s'." % page._message.text
					button.grab_focus()
					await _t._again(pad)
					await _t._world._frames(3)
					if page._message.text != PlayerText.glue(ElevatorCar.line("not_yet")) or _t._focus() != button or GameState.elevator_state.car.to != "lobby":
						return "The sixth button says '%s', focus %s." % [page._message.text, _t._focus()]
			return "")
		if why != "":
			return why
	return ""
