extends RefCounted
## Slice 536a: the two barometers change places, both ways round in the hold, the tape and the
## reading, and the hotel's answer at its desk. By commands only, alone and with friends.

const Bottom: GDScript = preload("res://tests/test_elevator_bottom.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const LOBBY: String = ElevatorRooms.LOBBY_ID
const HOTEL: String = ElevatorSwap.ROOM_ID
const HOST: String = GameState.HOST_PLAYER_ID
const FIRST: String = ElevatorCase.FIRST
const SECOND: String = ElevatorCase.SECOND
const MINUTE: float = 1.0 / 1440.0
const HOUR: float = 1.0 / 24.0
const NOON: int = 360
const DAY: int = 1440
## The keys that books from before this slice don't have: its own two, and what came after it.
const NEW_KEYS: Array[String] = ["up", "swap_wrong", "rested", "left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"]

var _b: Bottom = Bottom.new()


func _quest() -> Dictionary:
	return { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [HOST], "done": -1 }


## Everything is measured, the second one hangs in the lobby and Aurelia has asked.
func _stage(more: Dictionary = {}) -> Dictionary:
	var state: Dictionary = { "stage": "measured", "matched": true, "sheet": _b._books._sheet(), "second_at": "lobby",
		"front_from": -1, "recorder_from": -1, "readings": [], "up": FIRST, "swap": 0, "swap_wrong": 0, "miss": 0 }
	state.merge(more, true)
	return state


func _measured(check: Callable) -> String:
	return _b._with(20, func() -> String:
		GameState.elevator_state.merge(_stage(), true)
		GameState.quest_state[ElevatorSwap.QUEST_ID] = _quest()
		return check.call())


## "" when it was refused with these words, free, and nothing was written.
func _refused(action: StringName, args: Array, words: String) -> String:
	var before: String = var_to_str([GameState.elevator_state, GameClock.elapsed_days])
	var got: Dictionary = _b._do(action, args)
	if got.ok or got.has("cost") or got.line != words:
		return "%s %s should say '%s': %s." % [action, args, words, got]
	return "" if var_to_str([GameState.elevator_state, GameClock.elapsed_days]) == before else "%s %s was refused and wrote something." % [action, args]


func _hint(slip: String) -> String:
	return ElevatorCase.hint("swap", { "slip": slip })


func _give(text: String) -> Dictionary:
	return _b._do(&"elevator_answer", ["swap", text])


## Record, up, read, take the tape's line, down, stop: what one player does without a friend.
func _climb(up: String) -> String:
	_b._at(LOBBY, "port")
	var got: Dictionary = _b._do(&"elevator_leave", ["record", "lobby"])
	if not got.ok:
		return "Could not record: %s." % got
	GameClock.elapsed_days += 31.2 * MINUTE
	_b._at(HOTEL, "port")
	got = _b._do(&"elevator_read", [up, true])
	if not got.ok or got.row.meter != up:
		return "Could not read the %s one upstairs: %s." % [up, got]
	var top_at: int = int(got.row.at)
	GameClock.elapsed_days += 5.0 * MINUTE
	var tape: Dictionary = _b._do(&"elevator_tape", ["f2", top_at, -1])
	if not tape.ok:
		return "No tape: %s." % tape
	var picked: int = -1
	for part: String in str(tape.tape).split(","):
		var minute: int = part.get_slice("=", 0).to_int()
		if absi(minute - top_at) <= ElevatorBottom.TAPE_MAX_GAP:
			picked = minute
	got = _b._do(&"elevator_tape", ["f2", top_at, picked])
	if not got.ok or got.row.meter != ElevatorSwap.other(up):
		return "The tape with the %s one upstairs: %s." % [up, got]
	GameClock.elapsed_days += 31.0 * MINUTE
	_b._at(LOBBY, "port")
	got = _b._do(&"elevator_leave", ["stop", "lobby"])
	return "" if got.ok else "Could not stop the recorder: %s." % got


func test_alone_from_the_first_ride_to_the_answer() -> String:
	return _measured(func() -> String:
		var why: String = _climb(FIRST)
		if why != "":
			return why
		var got: Dictionary = _b._do(&"elevator_leave", ["swap", "lobby,first"])
		if not got.ok or got.line != ElevatorSwap.line("swapped_second") or GameState.elevator_state.up != SECOND:
			return "Could not change places: %s." % got
		why = _climb(SECOND)
		if why != "":
			return why
		var heights: Array[float] = ElevatorSwap.heights(GameState.elevator_state.readings)
		if heights.size() != 2 or absf(heights[0] - 2845.0) > 40.0 or absf(heights[1] - 2291.0) > 40.0:
			return "The heights are %s." % [heights]
		_b._at(HOTEL, "desk")
		var now: float = GameClock.elapsed_days
		got = _give("2570")
		var state: Dictionary = GameState.elevator_state
		if not got.ok or got.has("cost") or got.line != ElevatorSwap.line("swap_right") or GameClock.elapsed_days != now:
			return "2570 should be right and free: %s." % got
		if state.swap != 2570 or state.swap_wrong != 0 or state.up != FIRST or state.recorder_from != -1 or state.second_at != "lobby" or state.miss != 0:
			return "After the answer: %s." % state
		return ElevatorCase.problem(state)
	)


func test_one_way_alone_is_refused_free() -> String:
	return _measured(func() -> String:
		var state: Dictionary = GameState.elevator_state
		var rows: Array = _b._books._swap_rows()
		_b._at(HOTEL, "desk")
		var one_way: Array = [
			[], rows.slice(0, 2), rows.slice(2),
			# The second time by the same barometer at both ends.
			rows.slice(0, 2) + [_b._books._row("f2", SECOND, NOON + DAY), _b._books._row("lobby", SECOND, NOON + DAY)],
			rows.slice(2) + [_b._books._row("f2", FIRST, NOON), _b._books._row("lobby", FIRST, NOON)],
		]
		for i: int in one_way.size():
			state.readings = one_way[i]
			for text: String in ["2568", "2845", "1"]:
				var why: String = _refused(&"elevator_answer", ["swap", text], _hint("one_way"))
				if why != "":
					return "Case %d: %s" % [i, why]
		# A lobby reading by the same barometer, nearer in time, hides neither of the right ones.
		state.readings = [
			_b._books._row("f2", FIRST, NOON), _b._books._row("lobby", SECOND, NOON + 5), _b._books._row("lobby", FIRST, NOON + 1),
			_b._books._row("f2", SECOND, NOON + DAY), _b._books._row("lobby", FIRST, NOON + DAY - 5), _b._books._row("lobby", SECOND, NOON + DAY)]
		for top: String in ElevatorCase.METERS:
			var found: Dictionary = ElevatorSwap.pair_for(state.readings, top)
			if found.is_empty() or found.top.meter != top or found.bottom.meter != ElevatorSwap.other(top) or found.apart != 5:
				return "The pair with the %s one upstairs: %s." % [top, found]
		var got: Dictionary = _give("2568")
		return "" if got.ok else "Both ways are there: %s." % got
	)


func test_each_refusal_to_change_places() -> String:
	return _measured(func() -> String:
		var state: Dictionary = GameState.elevator_state
		var why: String = ""
		for spot: Array in [[LOBBY, "card", "near_port"], [HOTEL, "port", "wrong_room"]]:
			_b._at(spot[0], spot[1])
			why = _refused(&"elevator_leave", ["swap", "lobby,first"], ElevatorSwap.line(spot[2]))
			if why != "":
				return why
		_b._at(LOBBY, "port")
		var cases: Array = [
			[{ "stage": "ordered", "sheet": {} }, "not_yet"],
			[{ "swap": 2568 }, "swap_filed"],
			[{ "recorder_from": 100 }, "recorder_first"],
			[{ "matched": false }, "not_yet"],
		]
		for case: Array in cases:
			state.merge(_stage(case[0]), true)
			why = _refused(&"elevator_leave", ["swap", "lobby,first"], ElevatorSwap.line(case[1]))
			if why != "":
				return "%s: %s" % [case[0], why]
		state.merge(_stage(), true)
		GameState.quest_state.erase(ElevatorSwap.QUEST_ID)
		why = _refused(&"elevator_leave", ["swap", "lobby,first"], ElevatorSwap.line("not_yet"))
		if why != "":
			return "Without the quest: " + why
		GameState.quest_state[ElevatorSwap.QUEST_ID] = _quest()
		# What the page showed is not what is.
		for seen: String in ["lobby,second", "lobby", "", ",first", "friend,first", "first"]:
			why = _refused(&"elevator_leave", ["swap", seen], ElevatorSwap.line("changed"))
			if why != "":
				return why
		for turn: Array in [["lobby,first", SECOND], ["lobby,second", FIRST]]:
			var got: Dictionary = _b._do(&"elevator_leave", ["swap", turn[0]])
			if not got.ok or got.line != ElevatorSwap.line("swapped_" + turn[1]) or state.up != turn[1]:
				return "%s: %s, %s goes up." % [turn, got, state.up]
			# The same page once more is an old one now.
			why = _refused(&"elevator_leave", ["swap", turn[0]], ElevatorSwap.line("changed"))
			if why != "":
				return why
		return ""
	)


func _refill() -> void:
	for link: Dictionary in _b._net._host_end._links.values():
		link["tokens"] = float(_b._net.SessionScript.BURST)


## Two friends send the same at once. Both answers, or [] when one is missing.
func _together(one: Node, two: Node, action: StringName, args: Array) -> Array:
	_refill()
	var a: Array = _b._net._request(one, action, args)
	var b: Array = _b._net._request(two, action, args)
	if not _b._net._both(func() -> bool: return a.size() == 1 and b.size() == 1):
		return []
	return [a[0], b[0]]


func _meeting(farm: GameStateScript, more: Dictionary = {}) -> void:
	_b._bottom_farm(farm, _stage(more))
	farm.quest_state[ElevatorSwap.QUEST_ID] = _quest()


func test_two_friends_at_once_turn_them_round_once() -> String:
	return _b._net._play(func(farm: GameStateScript, p2: Node) -> String:
		var p3: Node = _b._net._join()
		if p3 == null:
			return "Could not join."
		_meeting(farm)
		var state: Dictionary = farm.elevator_state
		for end: Node in [p2, p3]:
			_b._stand_at(_b._id(end), LOBBY, "port")
		for turn: Array in [["lobby,first", SECOND], ["lobby,second", FIRST]]:
			var said: Array = _together(p2, p3, &"elevator_leave", ["swap", turn[0]])
			if said.size() != 2 or not said.all(func(got: Variant) -> bool: return got is Dictionary):
				return "Both should hear back: %s." % [said]
			if said[0].ok == said[1].ok or state.up != turn[1]:
				return "One of the two should turn them round: %s, %s goes up." % [said, state.up]
			var late: Dictionary = said[1] if said[0].ok else said[0]
			if late.line != ElevatorSwap.line("changed"):
				return "The later one hears: %s." % late
		# While somebody holds the bottom nothing changes places.
		if not _b._net._ask(p2, &"elevator_leave", ["hold", "lobby"]).ok:
			return "Could not hold."
		var got: Variant = _b._net._ask(p3, &"elevator_leave", ["swap", "%s,first" % _b._id(p2)])
		var words: String = ElevatorSwap.line("swap_held").format({ "who": CoopUI.player_name(_b._id(p2), farm) })
		if got.ok or got.line != words or state.up != FIRST or state.second_at != _b._id(p2):
			return "While it is held: %s." % got
		return ""
	)


func test_the_hold_stamps_the_one_that_stays_down() -> String:
	return _b._net._play(func(farm: GameStateScript, p2: Node) -> String:
		_meeting(farm)
		var state: Dictionary = farm.elevator_state
		for up: String in ElevatorCase.METERS:
			state.merge(_stage({ "up": up }), true)
			var down: String = ElevatorSwap.other(up)
			_b._stand_at(_b._id(p2), LOBBY, "port")
			_b._stand_at(farm.local_player_id, HOTEL, "port")
			if not _b._net._ask(p2, &"elevator_leave", ["hold", "lobby"]).ok:
				return "Could not hold."
			var wrong: Variant = _b._net._ask(_b._net._host_end, &"elevator_read", [down, true])
			if wrong.ok or not state.readings.is_empty():
				return "The %s one is not upstairs: %s." % [down, wrong]
			var got: Variant = _b._net._ask(_b._net._host_end, &"elevator_read", [up, true])
			if not got.ok or got.row.meter != up or not got.has("bottom") or got.bottom.meter != down or got.bottom.by != _b._id(p2) \
					or got.bottom.at != got.row.at or state.readings.size() != 2:
				return "With the %s one upstairs: %s." % [up, got]
			if got.bottom.pa != ElevatorCase.read_pa(farm.world_seed, "lobby", down, true, got.bottom.at, -1):
				return "The bottom's number is the other barometer's: %s." % got.bottom
			# Again in the same minute adds nothing.
			got = _b._net._ask(_b._net._host_end, &"elevator_read", [up, true])
			if not got.ok or got.bottom.meter != down or state.readings.size() != 2:
				return "The same minute again: %s." % [state.readings]
		return ""
	)


func test_the_tape_and_the_reading_both_ways_round() -> String:
	return _measured(func() -> String:
		var state: Dictionary = GameState.elevator_state
		var top_at: int = 8 * DAY + 108
		var line_at: int = top_at + 2
		for up: String in ElevatorCase.METERS:
			var down: String = ElevatorSwap.other(up)
			# The one upstairs was read in the lobby in the line's own minute: that is not the line.
			state.merge(_stage({ "up": up, "recorder_from": 8 * DAY + 100,
				"readings": [_b._books._row("lobby", up, line_at), _b._books._row("f2", up, top_at)] }), true)
			GameClock.elapsed_days = (8 * DAY + 130.5) * MINUTE
			_b._at(HOTEL, "port")
			var why: String = _refused(&"elevator_read", [down, true], ElevatorSwap.line(down + "_lobby"))
			if why != "":
				return why
			var pa: int = ElevatorCase.read_pa(535, "lobby", down, true, line_at, -1)
			var tape: Dictionary = _b._do(&"elevator_tape", ["f2", top_at, -1])
			if not tape.ok or not str(tape.tape).split(",").has("%d=%d" % [line_at, pa]):
				return "The tape should be the %s one's: %s." % [down, tape]
			var got: Dictionary = _b._do(&"elevator_tape", ["f2", top_at, line_at])
			if not got.ok or got.row.meter != down or got.row.pa != pa or got.row.by != "recorder" or state.readings.size() != 3:
				return "The line should be the %s one's: %s." % [down, got]
			got = _b._do(&"elevator_tape", ["f2", top_at, line_at])
			if not got.ok or got.row.meter != down or state.readings.size() != 3:
				return "The same line again: %s." % got
			if ElevatorSwap.pair_for(state.readings, up).get("apart", -1) != 2:
				return "The line should go with the %s one upstairs." % up
			# In the lobby both are at hand.
			_b._at(LOBBY, "port")
			for meter: String in ElevatorCase.METERS:
				if not _b._do(&"elevator_read", [meter, true]).ok:
					return "In the lobby the %s one can be read." % meter
		return ""
	)


func test_an_older_book_reads_and_records_as_before() -> String:
	return _b._with(20, func() -> String:
		GameState.elevator_state.merge({ "second_at": "lobby", "front_from": 8700, "matched": true }, true)
		var saved: Dictionary = GameState.farm_to_dict().duplicate(true)
		for key: String in NEW_KEYS:
			saved["elevator_state"].erase(key)
		var why: String = _b._quests._load(saved)
		if why != "":
			return why
		var state: Dictionary = GameState.elevator_state
		if state.up != FIRST or state.swap_wrong != 0 or ElevatorSwap.bottom_meter(state) != SECOND:
			return "What an older book lacks: %s." % state
		CoopWalkers.forget()
		why = _climb(FIRST)
		if why != "":
			return why
		var pair: Dictionary = ElevatorCase.pair(state.readings, "f2", ElevatorCase.SHEET_MIN)
		return "" if pair.get("bottom", {}).get("meter", "") == SECOND else "The sheet's pair: %s." % pair
	)


func test_the_numbers_that_are_right() -> String:
	return _measured(func() -> String:
		var state: Dictionary = GameState.elevator_state
		var rows: Array = _b._books._swap_rows()
		var singles: Array[float] = ElevatorSwap.heights(rows)
		var start: float = GameClock.elapsed_days
		_b._at(HOTEL, "desk")
		var cases: Dictionary = { 2440: "", 2568: "", 2720: "", 2439: "off", 2721: "one_way", 1: "one_way", 9999: "one_way",
			roundi(singles[0]): "one_way", roundi(singles[1]): "one_way" }
		for value: int in cases:
			GameClock.elapsed_days = start
			state.merge(_stage({ "readings": rows.duplicate(true), "up": SECOND, "recorder_from": 100 }), true)
			var got: Dictionary = _give(str(value))
			if cases[value] == "":
				if not got.ok or got.has("cost") or state.swap != value or state.swap_wrong != 0 or state.up != FIRST \
						or state.recorder_from != -1 or state.miss != 0 or GameClock.elapsed_days != start:
					return "%d should be right: %s, %s." % [value, got, state]
				# Once more, and another number: it has been said.
				var before: String = var_to_str(state)
				for text: String in [str(value), "2291"]:
					got = _give(text)
					if not got.ok or got.has("cost") or got.line != ElevatorSwap.line("swap_filed") or var_to_str(state) != before or GameClock.elapsed_days != start:
						return "After the right answer: %s." % got
				continue
			if got.ok or not got.get("cost", false) or got.line != _hint(cases[value]) or state.swap != 0 or state.swap_wrong != value \
					or state.miss != 1 or absf(GameClock.elapsed_days - start - HOUR) > 1.0e-6:
				return "%d should be wrong: %s, %s." % [value, got, state]
			if state.up != SECOND or state.recorder_from != 100:
				return "A wrong number moves nothing: %s." % state
			var why: String = _refused(&"elevator_answer", ["swap", str(value)], _hint(cases[value]))
			if why != "":
				return "Paid already: " + why
		return ""
	)


func test_what_the_desk_does_not_take() -> String:
	return _measured(func() -> String:
		var state: Dictionary = GameState.elevator_state
		state.readings = _b._books._swap_rows()
		_b._at(HOTEL, "desk")
		var why: String = ""
		for text: String in ["", "abc", "1e300", "nan", "-5", "99999", "0", "0000", "2568.0", " 2568", "+2568", "2568\n"]:
			why = _refused(&"elevator_answer", ["swap", text], ElevatorSwap.line("bad_number"))
			if why != "":
				return why
		for what: Array in [["order", "f1,f3,f2,f4,f5"], ["sheet", ElevatorSheet.packed(_b._books._sheet())]]:
			why = _refused(&"elevator_answer", what, ElevatorSwap.line("card_only"))
			if why != "":
				return why
		_b._at(HOTEL, "port")
		why = _refused(&"elevator_answer", ["swap", "2568"], ElevatorSwap.line("near_desk"))
		if why != "":
			return why
		_b._at(LOBBY, "card")
		why = _refused(&"elevator_answer", ["swap", "2568"], ElevatorSwap.line("not_yet"))
		if why != "":
			return "At the card: " + why
		_b._at(HOTEL, "desk")
		GameState.quest_state.erase(ElevatorSwap.QUEST_ID)
		why = _refused(&"elevator_answer", ["swap", "2568"], ElevatorSwap.line("not_yet"))
		if why != "":
			return "Without the quest: " + why
		GameState.quest_state[ElevatorSwap.QUEST_ID] = _quest()
		state.stage = "ordered"
		return _refused(&"elevator_answer", ["swap", "2568"], ElevatorSwap.line("not_yet"))
	)


func test_a_full_evening_gives_nothing_away() -> String:
	return _measured(func() -> String:
		var state: Dictionary = GameState.elevator_state
		state.readings = _b._books._swap_rows()
		state.swap_wrong = 2291
		GameClock.morning_waits = true
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0 - GameClock.BEFORE_MORNING_DAYS - HOUR / 2.0
		_b._at(HOTEL, "desk")
		for text: String in ["2568", "2440", "2439", "2845"]:
			var why: String = _refused(&"elevator_answer", ["swap", text], GameState.NO_TIME_TONIGHT)
			if why != "":
				return why
		# What is free stays free: the number that was paid for, one way, and no number.
		for free: Array in [["2291", _hint("one_way")], ["abc", ElevatorSwap.line("bad_number")]]:
			var why: String = _refused(&"elevator_answer", ["swap", free[0]], free[1])
			if why != "":
				return why
		state.readings = state.readings.slice(0, 2)
		return _refused(&"elevator_answer", ["swap", "2568"], _hint("one_way"))
	)


func test_two_friends_pay_one_hour_and_a_late_one_sees_the_hint() -> String:
	return _b._net._play(func(farm: GameStateScript, p2: Node) -> String:
		var p3: Node = _b._net._join()
		if p3 == null:
			return "Could not join."
		_meeting(farm, { "readings": _b._books._swap_rows() })
		var state: Dictionary = farm.elevator_state
		for end: Node in [p2, p3]:
			_b._stand_at(_b._id(end), HOTEL, "desk")
		var now: float = GameClock.elapsed_days
		var said: Array = _together(p2, p3, &"elevator_answer", ["swap", "2300"])
		if said.size() != 2 or not said.all(func(got: Variant) -> bool: return got is Dictionary and not got.ok and got.line == _hint("one_way")):
			return "Both should hear the hint: %s." % [said]
		if said[0].has("cost") == said[1].has("cost") or state.miss != 1 or state.swap_wrong != 2300 or absf(GameClock.elapsed_days - now - HOUR) > 1.0e-6:
			return "One hour for the two of them: %s, miss %d." % [said, state.miss]
		var late: Node = _b._net._join()
		if late == null:
			return "The late friend could not join."
		var copy: Dictionary = late.commands.state.elevator_state
		if copy.swap_wrong != 2300 or ElevatorSwap.paid_hint(copy) != _hint("one_way"):
			return "The late friend sees: %s." % ElevatorSwap.paid_hint(copy)
		# The right one from both at once: filed once, and the other hears so.
		now = GameClock.elapsed_days
		said = _together(p2, p3, &"elevator_answer", ["swap", "2568"])
		if said.size() != 2 or not said.all(func(got: Variant) -> bool: return got is Dictionary and got.ok and not got.has("cost")):
			return "Both should be told it is right: %s." % [said]
		var lines: Array = said.map(func(got: Dictionary) -> String: return got.line)
		if ElevatorSwap.line("swap_right") not in lines or ElevatorSwap.line("swap_filed") not in lines or state.swap != 2568 or GameClock.elapsed_days != now:
			return "Filed once: %s, %d." % [lines, state.swap]
		return ""
	)


func test_the_hint_is_the_saved_books() -> String:
	return _measured(func() -> String:
		if ElevatorSwap.paid_hint(GameState.elevator_state) != "":
			return "Nothing is paid for yet."
		# With the pairs there, and with none: then the fair heights stand in.
		for rows: Array in [_b._books._swap_rows(), _b._books._swap_rows().slice(0, 1), []]:
			for paid: Array in [[2850, "one_way"], [2290, "one_way"], [2439, "off"], [2436, "off"]]:
				GameState.elevator_state.merge(_stage({ "readings": rows.duplicate(true), "up": SECOND, "swap_wrong": paid[0], "miss": 1 }), true)
				var why: String = _b._quests._load(GameState.farm_to_dict())
				if why != "":
					return why
				var state: Dictionary = GameState.elevator_state
				if state.swap_wrong != paid[0] or state.up != SECOND or ElevatorSwap.paid_hint(state) != _hint(paid[1]):
					return "%s with %d readings, after a load: '%s'." % [paid, rows.size(), ElevatorSwap.paid_hint(state)]
				if rows.size() != 4:
					continue
				CoopWalkers.forget()
				_b._at(HOTEL, "desk")
				why = _refused(&"elevator_answer", ["swap", str(paid[0])], _hint(paid[1]))
				if why != "":
					return "After a load: " + why
		return ""
	)


func test_a_book_that_breaks_a_rule_is_turned_away() -> String:
	return _measured(func() -> String:
		GameState.elevator_state.merge(_stage({ "up": SECOND, "swap_wrong": 9999, "miss": 1 }), true)
		var good: Dictionary = GameState.farm_to_dict().duplicate(true)
		var why: String = _b._quests._load(good)
		if why != "":
			return "A good book is turned away: " + why
		for bad: Dictionary in [
			{ "up": "third" }, { "up": 1 }, { "up": true }, { "up": null },
			{ "swap_wrong": -1 }, { "swap_wrong": 10000 }, { "swap_wrong": 5.0 }, { "swap_wrong": true }, { "swap_wrong": 1e300 },
			{ "swap_wrong": INF }, { "swap_wrong": NAN }, { "swap_wrong": "5" },
			{ "matched": false }, { "second_at": "" }, { "swap": 2568 },
		]:
			var book: Dictionary = good.duplicate(true)
			(book["elevator_state"] as Dictionary).merge(bad, true)
			if ElevatorCase.problem(book["elevator_state"]) == "":
				return "%s should be turned away." % bad
		return ""
	)


func test_a_long_list_keeps_both_pairs() -> String:
	var row: Callable = _b._books._row
	var readings: Array = []
	# In each pair a reading by the same barometer is nearer in time: only this slice needs the farther.
	for one: Dictionary in [
		row.call("f2", FIRST, NOON), row.call("lobby", SECOND, NOON + 5), row.call("lobby", FIRST, NOON + 1),
		row.call("f2", SECOND, NOON + DAY), row.call("lobby", FIRST, NOON + DAY + 5), row.call("lobby", SECOND, NOON + DAY + 1),
	]:
		ElevatorCase.add_reading(readings, one)
	var before: Array = ElevatorCase.METERS.map(func(meter: String) -> Dictionary: return ElevatorSwap.pair_for(readings, meter))
	if before.any(func(found: Dictionary) -> bool: return found.is_empty()):
		return "The pairs are not there to begin with."
	var floors: Array[String] = ["f1", "f3", "f4", "f5"]
	for i: int in 39:
		ElevatorCase.add_reading(readings, row.call(floors[i % 4], ElevatorCase.METERS[(i / 4) % 2], NOON + 2 * DAY + i))
	if readings.size() != ElevatorCase.MAX_READINGS:
		return "45 readings should leave %d, not %d." % [ElevatorCase.MAX_READINGS, readings.size()]
	for i: int in ElevatorCase.METERS.size():
		var found: Dictionary = ElevatorSwap.pair_for(readings, ElevatorCase.METERS[i])
		if found != before[i]:
			return "The pair with the %s one upstairs: %s, not %s." % [ElevatorCase.METERS[i], found, before[i]]
	return ""
