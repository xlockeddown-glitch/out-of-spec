extends RefCounted
## Slice 537: "The Missing Floor" through the real commands, alone and with friends: the three
## answers, the paid hints, the free refusals, Merritt's lines and the top that stays closed.

const Bottom: GDScript = preload("res://tests/test_elevator_bottom.gd")
const Swap: GDScript = preload("res://tests/test_elevator_swap.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const LOBBY: String = ElevatorRooms.LOBBY_ID
const HOST: String = GameState.HOST_PLAYER_ID
const Q: String = ElevatorMissing.QUEST_ID
const MINUTE: float = 1.0 / 1440.0
const HOUR: float = 1.0 / 24.0

var _b: Bottom = Bottom.new()


func _quest(players: Array, done: int = -1) -> Dictionary:
	return { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": players, "done": done }


## The book quest 4 leaves behind, with no clue looked at.
func _agreed(more: Dictionary = {}) -> Dictionary:
	var state: Dictionary = _b._books._state("agreed")
	state["seen"] = []
	state.merge(more, true)
	return state


## The host at the card with the quest taken.
func _alone(check: Callable, more: Dictionary = {}) -> String:
	return _b._with(32, func() -> String:
		GameState.elevator_state = _agreed(more)
		GameState.quest_state[Q] = _quest([HOST])
		_b._at(LOBBY, "card")
		return check.call())


func _say(what: String, sent: String) -> Dictionary:
	return _b._do(&"elevator_answer", [what, sent])


func _all() -> String:
	return var_to_str([GameState.elevator_state, GameClock.elapsed_days, GameState.credits])


## "" when the answer is `words`, costs nothing and writes nothing.
func _free(what: String, sent: String, words: String, ok: bool = false) -> String:
	var before: String = _all()
	var got: Dictionary = _say(what, sent)
	if got.get("ok") != ok or got.get("line", "") != words or words == "" or got.has("cost") or _all() != before:
		return "%s '%s' should say '%s' for free, got %s." % [what, sent, words, got]
	return ""


## "" when the answer is wrong, keeps the number, counts a miss and costs one hour.
func _paid(what: String, sent: String, slip: String) -> String:
	var now: float = GameClock.elapsed_days
	var miss: int = GameState.elevator_state.miss
	var stage: String = GameState.elevator_state.stage
	var words: String = ElevatorCase.hint(what, { "slip": slip })
	var got: Dictionary = _say(what, sent)
	var state: Dictionary = GameState.elevator_state
	if got.ok or not got.get("cost", false) or words == "" or got.line != words:
		return "%s '%s' should be a paid '%s', got %s." % [what, sent, slip, got]
	if state[what + "_wrong"] != sent.to_int() or state.miss != miss + 1 or state.stage != stage or (what == "left" and state.left != 0):
		return "%s '%s' wrote %s." % [what, sent, state]
	if absf(GameClock.elapsed_days - now - HOUR) > 1.0e-6:
		return "%s '%s' should cost one hour, took %s days." % [what, sent, GameClock.elapsed_days - now]
	return ""


func _full_evening() -> void:
	GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0 - GameClock.BEFORE_MORNING_DAYS - MINUTE


func _first(problems: Array) -> String:
	for problem: String in problems:
		if problem != "":
			return problem
	return ""


# --- The quest ------------------------------------------------------------------

func test_offered_at_lab_32_and_paid_once_alone() -> String:
	return _b._with(31, func() -> String:
		GameState.elevator_state = _agreed()
		GameState.quest_state[ElevatorSwap.QUEST_ID] = _quest([HOST], 1)
		_b._morning()
		if _b._taken(Q):
			return "Lab 31 should not get The Missing Floor."
		GameState.lab_xp = GameState.xp_for_level(32)
		_b._morning()
		if not _b._taken(Q) or _b._done(Q):
			return "Lab 32 should offer The Missing Floor."
		_b._at(LOBBY, "card")
		var xp: int = GameState.lab_xp
		var credits: int = GameState.credits
		var now: float = GameClock.elapsed_days
		for row: Array in [["left", "340"], ["why", "error"], ["stop", "5000"]]:
			var got: Dictionary = _say(row[0], row[1])
			if not got.ok or row[0] not in _b._steps(Q):
				return "%s: %s, steps %s." % [row[0], got, _b._steps(Q)]
		if GameClock.elapsed_days != now:
			return "Right answers cost no time."
		GameState.update_quests([], false)
		GameState.update_quests([], false)
		if not _b._done(Q) or _b._points(Q) != 1 or GameState.lab_xp - xp != 150 or GameState.credits != credits:
			return "Paid %d points, %d XP, %d CR." % [_b._points(Q), GameState.lab_xp - xp, GameState.credits - credits]
		return "")


func test_four_friends_play_it_through_and_are_paid_once() -> String:
	return _b._net._play(func(farm: GameStateScript, p2: Node) -> String:
		var p3: Node = _b._net._join()
		var p4: Node = _b._net._join()
		if p3 == null or p4 == null:
			return "Could not join."
		_b._bottom_farm(farm, _agreed())
		farm.quest_state[Q] = _quest(farm.players_present().duplicate())
		var xp: int = farm.lab_xp
		var credits: int = farm.credits
		for row: Array in [[p2, "left", "340"], [p3, "why", "most"], [p4, "stop", "5000"]]:
			_b._stand_at(_b._id(row[0]), LOBBY, "card")
			var got: Variant = _b._net._ask(row[0], &"elevator_answer", [row[1], row[2]])
			if not got is Dictionary or not got.ok:
				return "%s: %s." % [row[1], got]
		farm.update_quests([], false)
		farm.update_quests([], false)
		if farm.quest_state[Q]["done"] < 0 or farm.lab_xp - xp != 150 or farm.credits != credits:
			return "Done %s, %d XP, %d CR." % [farm.quest_state[Q], farm.lab_xp - xp, farm.credits - credits]
		for who: String in farm.players_present():
			if (farm.quest_points.get(who, {}) as Dictionary).get(Q, 0) != 1:
				return "%s should have one point: %s." % [who, farm.quest_points]
		return "")


# --- The numbers ------------------------------------------------------------------

func test_left_over_within_120_and_its_slips() -> String:
	return _alone(func() -> String:
		for sent: String in ["220", "340", "460"]:
			GameState.elevator_state = _agreed({ "left_wrong": 4660 })
			var now: float = GameClock.elapsed_days
			var got: Dictionary = _say("left", sent)
			var state: Dictionary = GameState.elevator_state
			if not got.ok or got.line != ElevatorMissing.line("right_left") or state.left != sent.to_int() or state.left_wrong != 0 or now != GameClock.elapsed_days:
				return "%s is right: %s, %s." % [sent, got, state]
		var problems: Array = []
		for row: Array in [["219", "off"], ["461", "off"], ["4660", "have"], ["9660", "added"]]:
			GameState.elevator_state = _agreed()
			problems.append(_paid("left", row[0], row[1]))
		return _first(problems))


func test_last_stop_and_its_slips() -> String:
	return _alone(func() -> String:
		var problems: Array = []
		for row: Array in [["340", "above_what"], ["5340", "added_top"]]:
			GameState.elevator_state = _agreed({ "left": 340, "why": true })
			problems.append(_paid("stop", row[0], row[1]))
		var problem: String = _first(problems)
		if problem != "":
			return problem
		var got: Dictionary = _say("stop", "5000")
		var state: Dictionary = GameState.elevator_state
		if not got.ok or got.line != ElevatorMissing.line("right_stop") or state.stage != "counted" or state.stop_wrong != 0:
			return "5000 is right: %s, %s." % [got, state]
		return "")


func test_a_wrong_number_is_paid_for_once() -> String:
	return _alone(func() -> String:
		for row: Array in [["left", "4660", "have", "340"], ["stop", "340", "above_what", "5000"]]:
			var what: String = row[0]
			var sent: String = row[1]
			_b._at(LOBBY, "card")
			var words: String = ElevatorCase.hint(what, { "slip": row[2] })
			var problem: String = _paid(what, sent, row[2])
			if problem == "":
				problem = _free(what, sent, words)
			if problem != "":
				return problem
			var morning: float = GameClock.elapsed_days
			_full_evening()
			problem = _free(what, sent, words)
			GameClock.elapsed_days = morning
			if problem != "":
				return problem
			var why: String = _b._quests._load(GameState.farm_to_dict())
			CoopWalkers.forget()
			if why != "":
				return why
			_b._at(LOBBY, "card")
			if ElevatorMissing.paid_hint(GameState.elevator_state, what) != words:
				return "The words should still be on the card after a load: %s." % GameState.elevator_state
			problem = _free(what, sent, words)
			if problem != "":
				return problem
			if not _say(what, row[3]).ok or ElevatorMissing.paid_hint(GameState.elevator_state, what) != "":
				return "A right %s should clear its wrong one: %s." % [what, GameState.elevator_state]
			if what == "left" and not _say("why", "most").ok:
				return "Why should pass."
		return "")


func test_a_friend_hears_the_paid_words_for_free() -> String:
	return _b._net._play(func(farm: GameStateScript, p2: Node) -> String:
		var p3: Node = _b._net._join()
		if p3 == null:
			return "Could not join."
		_b._bottom_farm(farm, _agreed())
		farm.quest_state[Q] = _quest(farm.players_present().duplicate())
		for end: Node in [p2, p3]:
			_b._stand_at(_b._id(end), LOBBY, "card")
		var first: Variant = _b._net._ask(p2, &"elevator_answer", ["left", "4660"])
		var now: float = GameClock.elapsed_days
		var second: Variant = _b._net._ask(p3, &"elevator_answer", ["left", "4660"])
		if not first is Dictionary or not second is Dictionary or not first.get("cost", false) or second.has("cost") or first.line != second.line or GameClock.elapsed_days != now or farm.elevator_state.miss != 3:
			return "Paid once: %s, %s, miss %s." % [first, second, farm.elevator_state.miss]
		var found: Variant = _b._net._ask(p2, &"elevator_answer", ["left", "340"])
		var late: Variant = _b._net._ask(p3, &"elevator_answer", ["left", "9660"])
		if not found is Dictionary or not late is Dictionary or not late.ok or late.line != ElevatorMissing.line("done_left") or farm.elevator_state.left != 340 or GameClock.elapsed_days != now:
			return "The slower one hears it is done: %s, %s." % [found, late]
		var changed: Array = []
		var count: Callable = func() -> void: changed.append(1)
		farm.elevator_changed.connect(count)
		var error: Variant = _b._net._ask(p2, &"elevator_answer", ["why", "error"])
		var most: Variant = _b._net._ask(p3, &"elevator_answer", ["why", "most"])
		var again: Variant = _b._net._ask(p3, &"elevator_answer", ["why", "error"])
		farm.elevator_changed.disconnect(count)
		if not error is Dictionary or not most is Dictionary or not again is Dictionary:
			return "No answer: %s, %s, %s." % [error, most, again]
		if not error.ok or not most.ok or error.line != ElevatorMissing.why_words("error") or most.line != ElevatorMissing.why_words("most") or again.line != error.line:
			return "Why: %s, %s, %s." % [error, most, again]
		if changed.size() != 1 or not farm.elevator_state.why or GameClock.elapsed_days != now:
			return "Why is written once and free: %d writes." % changed.size()
		for sent: Variant in ["", "3.4", "-340", "0340x", "9".repeat(64), 340]:
			var before: Dictionary = farm.elevator_state.duplicate(true)
			var got: Variant = _b._net._ask(p2, &"elevator_answer", ["stop", sent])
			if got is Dictionary and got.get("ok", false):
				return "'%s' should be refused: %s." % [sent, got]
			if before != farm.elevator_state or GameClock.elapsed_days != now:
				return "'%s' should be free." % [sent]
		var still: Variant = _b._net._ask(p2, &"elevator_answer", ["stop", "5000"])
		return "" if still is Dictionary and still.ok else "The guest should still be there: %s." % [still])


func test_two_friends_at_once_pay_one_hour() -> String:
	return _b._net._play(func(farm: GameStateScript, p2: Node) -> String:
		var p3: Node = _b._net._join()
		if p3 == null:
			return "Could not join."
		_b._bottom_farm(farm, _agreed())
		farm.quest_state[Q] = _quest(farm.players_present().duplicate())
		for end: Node in [p2, p3]:
			_b._stand_at(_b._id(end), LOBBY, "card")
		var start: float = GameClock.elapsed_days
		for sent: Array in [["4660", "4660"], ["340", "9660"]]:
			for link: Dictionary in _b._net._host_end._links.values():
				link["tokens"] = float(_b._net.SessionScript.BURST)
			var one: Array = _b._net._request(p2, &"elevator_answer", ["left", sent[0]])
			var two: Array = _b._net._request(p3, &"elevator_answer", ["left", sent[1]])
			if not _b._net._both(func() -> bool: return not one.is_empty() and not two.is_empty()):
				return "No answer to %s." % [sent]
			if not one[0] is Dictionary or not two[0] is Dictionary:
				return "%s: %s, %s." % [sent, one, two]
			if sent[0] == "4660" and (one[0].line != two[0].line or int(one[0].has("cost")) + int(two[0].has("cost")) != 1):
				return "The same wrong number at once is paid once: %s, %s." % [one, two]
		if farm.elevator_state.left != 340 or farm.elevator_state.left_wrong != 0:
			return "The right one stands: %s." % farm.elevator_state
		# Whichever came first, 9660 may have cost an hour of its own.
		var hours: int = roundi((GameClock.elapsed_days - start) / HOUR)
		return "" if hours in [1, 2] and farm.elevator_state.miss == 2 + hours else "%d hours, miss %d." % [hours, farm.elevator_state.miss])


func test_a_full_evening_gives_nothing_away() -> String:
	return _alone(func() -> String:
		var changed: Array = []
		var count: Callable = func() -> void: changed.append(1)
		GameState.elevator_changed.connect(count)
		_full_evening()
		var problems: Array = []
		for sent: String in ["340", "4660"]:
			problems.append(_free("left", sent, GameState.NO_TIME_TONIGHT))
		GameState.elevator_state = _agreed({ "left": 340, "why": true })
		for sent: String in ["5000", "340"]:
			problems.append(_free("stop", sent, GameState.NO_TIME_TONIGHT))
		GameState.elevator_changed.disconnect(count)
		if not changed.is_empty():
			return "A full evening should send no signal."
		return _first(problems))


# --- Refusals ---------------------------------------------------------------------

func test_out_of_turn_out_of_place_and_not_taken_are_free() -> String:
	return _alone(func() -> String:
		var problems: Array = [
			_free("why", "most", ElevatorMissing.line("first_left")),
			_free("stop", "5000", ElevatorMissing.line("first_left")),
		]
		GameState.elevator_state = _agreed({ "left": 340 })
		problems.append(_free("stop", "5000", ElevatorMissing.line("first_why")))
		problems.append(_free("left", "4660", ElevatorMissing.line("done_left"), true))
		for stage: String in ["running", "ordered"]:
			GameState.elevator_state = _b._books._state(stage)
			for what: String in ElevatorMissing.WHATS:
				problems.append(_free(what, "340", ElevatorMissing.line("first_tenants")))
		GameState.elevator_state = _b._books._state("counted")
		for what: String in ElevatorMissing.WHATS:
			problems.append(_free(what, "4660", ElevatorMissing.line("done_" + what), true))
		GameState.elevator_state = _agreed()
		_b._at(LOBBY, "tubes")
		for what: String in ElevatorMissing.WHATS:
			problems.append(_free(what, "340", ElevatorSheet.line("card_only")))
		_b._at(LOBBY, "card")
		GameState.quest_state.erase(Q)
		for what: String in ElevatorMissing.WHATS:
			problems.append(_free(what, "340", ElevatorSheet.line("not_yet")))
		return _first(problems))


func test_bad_texts_and_types_are_free() -> String:
	return _alone(func() -> String:
		var problems: Array = []
		for sent: String in ["", "3.4", "-340", "0340x", "0", "10000", "nan", "1e300"]:
			problems.append(_free("left", sent, ElevatorSheet.line("bad_number")))
		for sent: String in ["", "maybe", "340"]:
			GameState.elevator_state = _agreed({ "left": 340 })
			problems.append(_free("why", sent, ElevatorMissing.line("bad_why")))
		GameState.elevator_state = _agreed()
		for args: Array in [["left", 340], ["left", 340.0], ["left", NAN], ["left", null], ["left", ["340"]], [340, "340"], ["left", "3".repeat(65)]]:
			var before: String = _all()
			var got: Variant = FarmCommands.execute(HOST, &"elevator_answer", args)
			if (got is Dictionary and got.get("ok", false)) or _all() != before:
				problems.append("%s should be refused free: %s." % [args, got])
		return _first(problems))


# --- The excuses and Merritt ------------------------------------------------------

func test_the_five_excuses_come_to_148() -> String:
	var excuses: Dictionary = DataManager.get_value(ElevatorCase.TABLE, "excuses", {})
	var want: Dictionary = { "stretch": 8, "warm_cable": 5, "wheel": 25, "air": 65, "barometers": 45 }
	for key: String in want:
		if int(excuses.get(key, 0)) != want[key] or ElevatorMissing.line("excuse/" + key) == "":
			return "The excuse '%s' should be %d with its reason: %s." % [key, want[key], excuses]
	if excuses.size() != 5 or ElevatorCase.excuse_total() != 148:
		return "The excuses should be five and come to 148: %s." % excuses
	return ""


func test_one_line_for_each_clue_seen_and_none_for_a_missed_one() -> String:
	for seen: Array in [[], ["notch"], ["bell"], ["hook"], ["hook", "notch"], ["hook", "bell", "notch"]]:
		var want: Array[String] = [ElevatorMissing.line("five")]
		for clue: String in ["notch", "bell", "hook"]:
			if clue in seen:
				want.append(ElevatorMissing.line("clue_" + clue))
		if seen.size() == 3:
			want.append(ElevatorMissing.line("clue_all"))
		var state: Dictionary = _agreed({ "seen": seen, "stops": ["f1", "f2", "f3", "f4"] })
		var got: Array[String] = ElevatorMissing.closing_lines(state)
		if got != want or "" in got:
			return "With %s Merritt says %s." % [seen, got]
		state["stops"] = ["f5", "f1", "f2", "f3", "f4"]
		want.append(ElevatorMissing.line("dates"))
		if ElevatorMissing.closing_lines(state) != want:
			return "All five plates should add the dates: %s." % [ElevatorMissing.closing_lines(state)]
	return ""


func test_reading_all_five_plates_earns_the_dates() -> String:
	return _alone(func() -> String:
		var dates: String = ElevatorMissing.line("dates")
		for place: String in ElevatorCase.FLOORS:
			if dates == "" or dates in ElevatorMissing.closing_lines(GameState.elevator_state):
				return "The dates come after all five plates, not before %s." % place
			_b._at(ElevatorRooms.PREFIX + place, "plate")
			if not _b._do(&"elevator_look", ["plate"]).ok:
				return "The plate on %s can't be read." % place
		return "" if ElevatorMissing.closing_lines(GameState.elevator_state)[-1] == dates else "All five plates were read, and she says nothing of the dates."
	, { "stops": [] })


func test_a_book_from_before_this_quest_plays_it_to_the_end() -> String:
	return _alone(func() -> String:
		var saved: Dictionary = GameState.farm_to_dict()
		for key: String in ["left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"]:
			saved["elevator_state"].erase(key)
		var why: String = _b._quests._load(saved)
		CoopWalkers.forget()
		if why != "":
			return why
		_b._at(LOBBY, "card")
		for row: Array in [["left", "340"], ["why", "most"], ["stop", "5000"]]:
			var got: Dictionary = _say(row[0], row[1])
			if not got.ok:
				return "%s: %s." % [row[0], got]
		GameState.update_quests([], false)
		return "" if _b._done(Q) else "An older book should finish it: %s." % _b._steps(Q))


func test_a_book_past_the_sums_counts_them_as_done() -> String:
	return _alone(func() -> String:
		for stage: String in ["agreed", "counted", "top"]:
			GameState.elevator_state = ElevatorCase.clean()
			GameState.elevator_state.stage = stage
			GameState.elevator_state.left = 0
			GameState.elevator_state.why = false
			var want: String = "" if stage == "agreed" else "done"
			if GameState.elevator_left != want or GameState.elevator_why != want:
				return "At %s: left '%s', why '%s'." % [stage, GameState.elevator_left, GameState.elevator_why]
		return "")


# --- The top ----------------------------------------------------------------------

func test_the_top_opens_only_at_top() -> String:
	return _b._car._with_farm(func() -> String:
		for row: Array in [["agreed", ElevatorCar.line("locked")], ["counted", ElevatorCar.line("not_yet")], ["top", ""]]:
			for calling: bool in [false, true]:
				GameState.elevator_state = _b._books._state(row[0])
				GameState.elevator_state.car = ElevatorCase.clean().car
				_b._car._by_control(calling, "top")
				if ElevatorCar.top_open(GameState.elevator_state) != (row[0] == "top"):
					return "top_open is wrong at %s." % row[0]
				if row[0] == "top":
					var got: Dictionary = _b._car._press(calling, "top")
					if not got.ok:
						return "The top should work at top: %s." % got
				else:
					var problem: String = _b._car._refused(calling, "top", row[1])
					if problem != "":
						return "%s: %s" % [row[0], problem]
		return "")


func test_a_car_already_at_the_top_can_come_down() -> String:
	return _b._car._with_farm(func() -> String:
		for calling: bool in [false, true]:
			GameState.elevator_state = _b._books._state("counted")
			GameState.elevator_state.car = { "from": "lobby", "to": "top", "left": 0.0 }
			_b._car._by_control(calling, "f5")
			var got: Dictionary = _b._car._press(calling, "f5")
			if not got.ok or GameState.elevator_state.car.to != "f5":
				return "The car should come down (%s): %s." % [calling, got]
		return "")
