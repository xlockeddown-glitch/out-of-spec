extends RefCounted
## Slice 536b: the page at the speaking tubes and at Mrs. Bell's case, worked in the real rooms by
## key, pad and mouse, as host and as guest; and what the rooms show: her pose, her lamp, the
## wreath and the hotel's sign.

const DeskUI: GDScript = preload("res://tests/test_elevator_desk_ui.gd")
const TapeUI: GDScript = preload("res://tests/test_elevator_tape_ui.gd")
const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const F3: String = "elevator_f3"
const HOTEL: String = ElevatorSwap.ROOM_ID
const LAST_MINUTE: float = 59.0 / 60.0
const TOLD: Dictionary = { "f1": 0, "f3": 1, "f4": 2 }
const LONG_MS: int = 600000

var _d: DeskUI = DeskUI.new()
var _t: TapeUI = _d._t


func _clock(day: int, hour: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)


## All is told and answered, and she turns over on day 7. The clock stands in her night.
func _night(more: Dictionary = {}) -> void:
	GameState.elevator_state.merge({ "told": TOLD.duplicate(), "swap": 2568, "molt_day": 7 }, true)
	GameState.elevator_state.merge(more, true)
	_clock(7, 20.0)


func _glued(said: String) -> String:
	return PlayerText.glue(said)


func _answer_of(what: String, choice: String) -> String:
	var said: String = ElevatorMeeting.line("%s/answer/%s" % [what, choice])
	if what == "bell" and choice != ElevatorMeeting.REST:
		said += "\n" + ElevatorMeeting.line("bell/tell")
	return said


## Opens what `what` is about, in its own room.
func _open(scene: WalkAreaScene, what: String) -> ElevatorChoiceUI:
	if what == "bell":
		_night()
	return await _t._open(scene, ElevatorMeeting.AT[what][1]) as ElevatorChoiceUI


func _choices(page: ElevatorChoiceUI) -> Array:
	return page._buttons.keys().filter(func(key: String) -> bool: return key != "close")


## "" when the page shows this answer, no choice any more, and the focus is on Close.
func _ended(page: ElevatorChoiceUI, said: String) -> String:
	if not page._answer.is_visible_in_tree() or page._answer.text != _glued(said):
		return "It should say '%s': '%s'." % [said, page._answer.text]
	for key: String in _choices(page):
		if page._buttons[key].is_visible_in_tree():
			return "'%s' is still there after the answer." % key
	return "" if _t._focus() == page._close else "After the answer the focus is on %s." % _t._focus()


# --- The page -------------------------------------------------------------------

func test_the_page_fits_at_each_text_size() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		for what: String in ElevatorMeeting.AT:
			var why: String = await _t._text._at(size, func() -> String:
				return await _d._in_room(ElevatorMeeting.AT[what][0], func(scene: WalkAreaScene) -> String:
					var page: ElevatorChoiceUI = await _open(scene, what)
					if page == null:
						return "Nothing opened."
					var problem: String = _t._text._outside(page)
					if problem != "":
						return problem
					for button: Button in page._buttons.values():
						if button.get_minimum_size().x > button.size.x + 0.5:
							return "'%s' is cut." % button.text
					for choice: String in _choices(page):
						page._end(_answer_of(what, choice))
						await _t._world._frames(2)
						problem = _t._text._outside(page)
						if problem != "":
							return "With the answer to '%s': %s" % [choice, problem]
					return ""
				)
			)
			if why != "":
				return "%s at %s: %s" % [what, size, why]
	return ""


## What the case says without a page fits at the bottom of the screen too.
func test_the_looks_fit_at_each_text_size() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		var why: String = await _t._text._at(size, func() -> String:
			return await _d._in_room(F3, func(scene: WalkAreaScene) -> String:
				for case: Array in [[7, 9.0, "look/before"], [8, 9.0, "look/soft"], [18, 9.0, "look/hard"], [18, 19.0, "look/eats"]]:
					_night()
					_clock(case[0], case[1])
					if await _t._open(scene, "case") != null or not scene._hint.text.ends_with(ElevatorMeeting.line(case[2])):
						return "Day %d: '%s'." % [case[0], scene._hint.text]
					await _t._world._frames(2)
					var problem: String = _t._text._outside(scene._hint)
					if problem != "":
						return problem
				return ""
			)
		)
		if why != "":
			return "At %s: %s" % [size, why]
	return ""


func test_what_opens_and_where_the_focus_starts() -> String:
	for what: String in ElevatorMeeting.AT:
		var why: String = await _d._in_room(ElevatorMeeting.AT[what][0], func(scene: WalkAreaScene) -> String:
			var page: ElevatorChoiceUI = await _open(scene, what)
			if page == null or page.what != what:
				return "It opened %s." % page
			if _t._focus() != page._close:
				return "The focus starts on %s." % _t._focus()
			var wanted: Array = ["rest", "turn", "cricket", "tap"] if what == "bell" else ["0", "1", "2"]
			var on_page: Array = page._box.get_children().filter(func(child: Node) -> bool: return child is Button).map(func(button: Button) -> String: return page._buttons.find_key(button))
			if on_page != wanted:
				return "The choices are %s." % [on_page]
			page.queue_free()
			return ""
		)
		if why != "":
			return "%s: %s" % [what, why]
	return ""


## Each choice, and then the same spot, key and button again: no second answer, and it isn't wiped.
func test_an_answer_and_a_second_press() -> String:
	for case: Array in [["f1", "0"], ["f4", "2"], ["f3", "1"], ["bell", "rest"], ["bell", "turn"], ["bell", "cricket"], ["bell", "tap"]]:
		var what: String = case[0]
		var choice: String = case[1]
		var why: String = await _d._each_way(ElevatorMeeting.AT[what][0], func(scene: WalkAreaScene, guest: bool, by: String) -> String:
			var page: ElevatorChoiceUI = await _open(scene, what)
			if page == null:
				return "Nothing opened."
			if guest:
				_t._as_guest()
			var state: Dictionary = GameState.elevator_state
			var wanted: Dictionary = state.duplicate(true)
			if what != "bell":
				wanted.told[what] = choice.to_int()
			elif choice == ElevatorMeeting.REST:
				wanted.rested = true
			var spot: Vector2 = page._buttons[choice].get_global_rect().get_center()
			var close_at: Vector2 = page._close.global_position
			var started: int = Time.get_ticks_msec()
			var problem: String = await _d._press(page, choice, by)
			if problem == "":
				problem = _ended(page, _answer_of(what, choice))
			if problem != "":
				return problem
			if state != wanted:
				return "It wrote %s." % state
			if not page._close.global_position.is_equal_approx(close_at):
				return "Close moved from %s to %s." % [close_at, page._close.global_position]
			if page._hold_until < started + ElevatorChoiceUI.HOLD_MS:
				return "Close should wait after an answer."
			# However long these frames take, the second press comes within the wait.
			page._hold_until = Time.get_ticks_msec() + LONG_MS
			problem = await _d._second_press(page, spot)
			if problem == "" and is_instance_valid(page):
				await _t._click_at(page._close.get_global_rect().get_center())
				await _t._world._frames(3)
				problem = "Close didn't wait." if _t._page(scene) != page else _ended(page, _answer_of(what, choice))
			if problem != "":
				return problem
			if state != wanted:
				return "The second press wrote %s." % state
			page._hold_until = 0
			problem = await _d._press(page, "close", by)
			if problem != "":
				return problem
			return "" if _t._page(scene) == null else "Close should close it."
		)
		if why != "":
			return "%s, '%s': %s" % [what, choice, why]
	return ""


func test_a_friend_or_the_morning_comes_first() -> String:
	var why: String = await _d._in_room("elevator_f1", func(scene: WalkAreaScene) -> String:
		var page: ElevatorChoiceUI = await _open(scene, "f1")
		if page == null:
			return "Nothing opened."
		GameState.elevator_state.told["f1"] = 2
		GameState.elevator_changed.emit()
		await _t._world._frames(2)
		var problem: String = _ended(page, _answer_of("f1", "2"))
		if problem != "":
			return "A friend told Floor 1: " + problem
		page.queue_free()
		await _t._world._frames(2)
		# From now on the tube only says it again.
		if await _t._open(scene, "tube") != null or scene._hint.text != _answer_of("f1", "2"):
			return "A told floor says '%s'." % scene._hint.text
		return ""
	)
	if why != "":
		return why
	return await _d._in_room(F3, func(scene: WalkAreaScene) -> String:
		var page: ElevatorChoiceUI = await _open(scene, "bell")
		if page == null:
			return "Nothing opened."
		# A friend who leaves her be changes nothing on this page.
		GameState.elevator_state.rested = true
		GameState.elevator_changed.emit()
		await _t._world._frames(2)
		if page._answered:
			return "A friend's choice took this player's away."
		_clock(8, 6.0)
		await _t._world._frames(2)
		var problem: String = _ended(page, ElevatorMeeting.line("morning"))
		return "" if problem == "" else "At 06:00: " + problem
	)


func test_what_e_does_at_the_case() -> String:
	return await _d._in_room(F3, func(scene: WalkAreaScene) -> String:
		var state: Dictionary = GameState.elevator_state
		# Told, and still waiting for the hotel, then for the evening: a look.
		state.told = TOLD.duplicate()
		if await _t._open(scene, "case") != null or scene._hint.text != ElevatorMeeting.line("look/before"):
			return "Once it is told: '%s'." % scene._hint.text
		_night()
		_clock(7, 17.0 + LAST_MINUTE)
		if await _t._open(scene, "case") != null or scene._hint.text != ElevatorMeeting.line("look/before"):
			return "At 17:59: '%s'." % scene._hint.text
		_clock(7, 18.0)
		var page := await _t._open(scene, "case") as ElevatorChoiceUI
		if page == null or page.what != "bell" or state.stage != "measured":
			return "At 18:00 the four choices should open."
		page.queue_free()
		await _t._world._frames(2)
		_clock(8, 6.0)
		if await _t._open(scene, "case") != null or not scene._hint.text.begins_with(ElevatorMeeting.line("look/two")) or state.stage != "agreed":
			return "In the morning: '%s', %s." % [scene._hint.text, state.stage]
		# Without the quest it is the room's own line.
		GameState.quest_state.erase(ElevatorSwap.QUEST_ID)
		state.merge({ "stage": "measured", "told": {}, "swap": 0, "molt_day": 0 }, true)
		if await _t._open(scene, "case") != null or scene._hint.text != ElevatorRoom.say("case"):
			return "Without the quest: '%s'." % scene._hint.text
		return ""
	)


# --- The rooms ------------------------------------------------------------------

## `check` in both looks, for the host and for a guest, in the one room.
func _both_looks(room: String, check: Callable) -> String:
	var was: int = CuteLook._forced
	var why: String = ""
	for look: int in [1, 0]:
		CuteLook._forced = look
		LookHelper.forget_models()
		for guest: bool in [false, true]:
			if why == "":
				why = await _d._in_room(room, func(scene: WalkAreaScene) -> String:
					FarmCommands.guest = guest
					return await check.call(scene))
				if why != "":
					why = "%s, %s: %s" % ["Cute" if look == 1 else "Plain", "a guest" if guest else "the host", why]
	CuteLook._forced = was
	LookHelper.forget_models()
	return why


## Everything changes while somebody stands there.
func test_her_pose_lamp_and_wreath() -> String:
	return await _both_looks(F3, func(scene: WalkAreaScene) -> String:
		var room: ElevatorRoom = scene._elevator
		var bell_case: ElevatorFloorProps = room.furniture.piece("bell_case")
		# [molt day, day, hour, rested, stage, pose, dim lamp and wreath]
		var cases: Array = [
			[0, 7, 9.0, false, "measured", "bark", false], [0, 7, 22.0, false, "measured", "bark", false],
			[7, 7, 9.0, false, "measured", "bark", false], [7, 7, 17.0 + LAST_MINUTE, false, "measured", "bark", false],
			[7, 7, 18.0, false, "measured", "molting", false], [7, 7, 23.0, true, "measured", "molting", true],
			[7, 7, 5.0 + LAST_MINUTE, true, "measured", "molting", true], [7, 8, 6.0, true, "measured", "bright", true],
			[7, 8, 22.0, true, "agreed", "bright", true], [7, 8, 9.0, false, "agreed", "bright", false],
			[7, 17, 22.0, true, "agreed", "bright", true], [7, 18, 9.0, true, "agreed", "bark", false],
			[7, 18, 17.0 + LAST_MINUTE, true, "agreed", "bark", false], [7, 18, 18.0, true, "agreed", "out", false], [7, 18, 3.0, false, "agreed", "out", false],
		]
		for case: Array in cases:
			var known: bool = case[0] != 0
			GameState.elevator_state.merge({ "stage": case[4], "told": TOLD.duplicate() if known else {}, "swap": 2568 if known else 0, "molt_day": case[0], "rested": case[3] }, true)
			_clock(case[1], case[2])
			await _t._world._frames(2)
			var at: String = "Molt day %d, day %d, %s h, rested %s" % [case[0], case[1], case[2], case[3]]
			var tenants: Array = scene.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is MrsBell)
			if tenants.size() != 1:
				return "%s: there are %d of her." % [at, tenants.size()]
			var her: MrsBell = tenants[0]
			if her.name != "CaseTenant" or her.pose_id != case[5] or her._skin.visible != (case[5] == "bright") or her._silk.visible != (case[5] == "molting"):
				return "%s: her pose is '%s'." % [at, her.pose_id]
			if bell_case.opened != 0.0:
				return "%s: the lid is open." % at
			if room.wreath.visible != case[6] or not is_equal_approx(bell_case.lighted, ElevatorRoom.LAMP_LOW if case[6] else 1.0):
				return "%s: wreath %s, lamp %s." % [at, room.wreath.visible, bell_case.lighted]
		return ""
	)


func test_the_hotels_sign() -> String:
	var halfway: Array = [ElevatorRooms.word("halfway"), ElevatorRooms.word("halfway_under")]
	if halfway != ["THE HALFWAY HOTEL", "Nearly Everything Is Up From Here."]:
		return "The words are %s." % [halfway]
	return await _both_looks(HOTEL, func(scene: WalkAreaScene) -> String:
		var words: Node = scene._elevator.furniture.piece("hotel_sign").get_node(^"Words")
		var shown: Callable = func() -> Array:
			return words.get_children().filter(func(node: Node) -> bool: return node is Label3D and (node as Label3D).visible).map(func(node: Node) -> String: return (node as Label3D).text)
		# There, and back again as when another book is loaded.
		for case: Array in [["measured", 9.0], ["measured", 20.0], ["agreed", 9.0], ["top", 9.0], ["measured", 9.0], ["agreed", 9.0]]:
			_night()
			GameState.elevator_state.stage = case[0]
			_clock(7, case[1])
			await _t._world._frames(2)
			var wanted: Array = ["THE SUMMIT HOTEL"] if case[0] == "measured" else halfway
			if shown.call() != wanted:
				return "At '%s' the sign reads %s." % [case[0], shown.call()]
		return ""
	)


## The people's own lines for the new stage were there before (slice 539): they show by the stage.
func test_what_the_people_say_once_it_is_agreed() -> String:
	var state: Dictionary = ElevatorCase.clean()
	for id: String in ["merritt", "aurelia"]:
		state.stage = "measured"
		var before: String = ElevatorTalk.now_line(state, id, 7)
		state.stage = "agreed"
		var said: String = ElevatorTalk.now_line(state, id, 7)
		if said == "" or said == before or said != ElevatorRooms.word("people/%s/agreed" % id):
			return "%s says '%s'." % [id, said]
	return ""
