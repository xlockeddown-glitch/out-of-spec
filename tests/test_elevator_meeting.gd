extends RefCounted
## Slice 536b: the Tenants' Meeting by commands only, alone and with friends: three floors are told,
## Mrs. Bell molts, nobody can hurt her, and nobody can miss the end.

const Swap: GDScript = preload("res://tests/test_elevator_swap.gd")
const Bottom: GDScript = preload("res://tests/test_elevator_bottom.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const HOTEL: String = ElevatorSwap.ROOM_ID
const F3: String = "elevator_f3"
const Q4: String = ElevatorSwap.QUEST_ID
const WAITS: String = "waiting"
const ON_BACK: String = "on_back"
const LAST_MINUTE: float = 59.0 / 60.0
const HARMFUL: Array[String] = ["turn", "cricket", "tap"]

var _s: Swap = Swap.new()
var _b: Bottom = _s._b


## The clean book, everything measured, and the hotel's question read both ways round.
func _book(more: Dictionary = {}) -> Dictionary:
	var state: Dictionary = ElevatorCase.clean()
	state.merge({ "weights": ElevatorCase.WEIGHT_RIGHT }, true)
	state.merge(_s._stage({ "readings": _b._books._swap_rows() }), true)
	state.merge(more, true)
	return state


## Told and answered: what a book holds from then on.
func _all(molt_day: int, more: Dictionary = {}) -> Dictionary:
	var state: Dictionary = _book({ "told": { "f1": 0, "f3": 1, "f4": 2 }, "swap": 2568, "molt_day": molt_day })
	state.merge(more, true)
	return state


func _alone(check: Callable) -> String:
	return _b._with(26, func() -> String:
		GameState.elevator_state = _book()
		GameState.quest_state[Q4] = _s._quest()
		return check.call())


func _clock(day: int, hour: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)


func _line(key: String) -> String:
	return ElevatorMeeting.line(key)


func _stopped_line(choice: String) -> String:
	return "%s\n%s" % [_line("bell/answer/" + choice), _line("bell/tell")]


## The names of what differs between two saves of the farm.
func _differs(before: Dictionary, after: Dictionary) -> Array:
	return (before.keys() + after.keys()).filter(func(key: Variant) -> bool: return not before.has(key) or not after.has(key) or before[key] != after[key])


func _tell(what: String, choice: String, seen: String = "") -> Dictionary:
	_b._at(ElevatorMeeting.AT[what][0], ElevatorMeeting.AT[what][1])
	return _b._do(&"elevator_do", [what, choice, seen])


func _give() -> Dictionary:
	_b._at(HOTEL, "desk")
	return _b._do(&"elevator_answer", ["swap", "2568"])


func _look() -> Dictionary:
	_b._at(F3, "case")
	return _b._do(&"elevator_look", ["case"])


## Saves and loads the farm. "" when the elevator's book came back as it was.
func _reload() -> String:
	var before: Dictionary = GameState.elevator_state.duplicate(true)
	var why: String = _b._quests._load(GameState.farm_to_dict())
	if why != "":
		return "It can't be loaded: " + why
	CoopWalkers.forget()
	GameState.update_quests_on_load()
	return "" if GameState.elevator_state == before else "The load made %s of %s." % [GameState.elevator_state, before]


# --- The quest ------------------------------------------------------------------

func _through(tell_first: bool) -> String:
	return _b._with(25, func() -> String:
		GameState.elevator_state = _book()
		GameState.quest_state[_b.Q3] = { "accepted": 1, "steps_done": ["fetch", "match", "ports", "sheet"], "base": {}, "shown": {}, "players": [HOST], "done": 1 }
		GameState.lab_xp = GameState.xp_for_level(25)
		_b._morning()
		if _b._taken(Q4):
			return "Lab 25 should not get the Tenants' Meeting."
		_b._at("elevator_f1", "tube")
		var why: String = _s._refused(&"elevator_do", ["f1", "0", ""], ElevatorSheet.line("not_yet"))
		if why != "":
			return why
		GameState.lab_xp = GameState.xp_for_level(26)
		_b._morning()
		if not _b._taken(Q4) or _b._done(Q4):
			return "Lab 26 should get the Tenants' Meeting."
		var today: int = GameClock.get_day_index()
		var got: Dictionary = {}
		if not tell_first:
			got = _give()
			if not got.ok or "swap" not in _b._steps(Q4):
				return "The hotel's height: %s, %s." % [got, _b._steps(Q4)]
		for what: String in ElevatorCase.TOLD:
			if GameState.elevator_state.molt_day != 0:
				return "The molt was set before all was done."
			got = _tell(what, "1")
			if not got.ok:
				return "Could not tell %s: %s." % [what, got]
		if "told" not in _b._steps(Q4):
			return "All are told: %s." % [_b._steps(Q4)]
		if tell_first:
			if GameState.elevator_state.molt_day != 0:
				return "The molt was set before the hotel had its height."
			got = _give()
		if not got.ok or "swap" not in _b._steps(Q4) or GameState.elevator_state.molt_day != today:
			return "Both are done at 08:00 of day %d: %s, %s." % [today, got, GameState.elevator_state]
		got = _look()
		if not got.ok or got.line != _line("look/before") or "vigil" in _b._steps(Q4):
			return "By day: %s, %s." % [got, _b._steps(Q4)]
		_clock(today, 19.0)
		got = _look()
		if not got.ok or got.line != _line("look/on_back") or "vigil" in _b._steps(Q4):
			return "In the evening: %s, %s." % [got, _b._steps(Q4)]
		got = _b._do(&"elevator_do", ["bell", "rest", ON_BACK])
		if not got.ok or got.line != _line("bell/answer/rest") or "vigil" not in _b._steps(Q4) or _b._done(Q4):
			return "Left in peace: %s, %s." % [got, _b._steps(Q4)]
		_b._morning()
		var xp: int = GameState.lab_xp
		var credits: int = GameState.credits
		got = _look()
		var two: String = "%s\n%s" % [_line("look/two"), _line("look/soft")]
		if not got.ok or got.line != two or GameState.elevator_state.stage != "agreed" or not _b._done(Q4):
			return "In the morning: %s, %s." % [got, GameState.elevator_state]
		if GameState.lab_xp - xp != 130 or GameState.credits != credits or _b._points(Q4) != 1:
			return "It paid %d XP, %d CR and %d points." % [GameState.lab_xp - xp, GameState.credits - credits, _b._points(Q4)]
		# Nothing pays twice: not a second look, not a change, not a load.
		xp = GameState.lab_xp
		got = _look()
		GameState.elevator_changed.emit()
		why = _reload()
		if why != "":
			return why
		if got.line != two or GameState.lab_xp != xp or GameState.credits != credits or _b._points(Q4) != 1:
			return "Paid again, or other words: %s, %d XP." % [got, GameState.lab_xp - xp]
		return ElevatorCase.problem(GameState.elevator_state)
	)


func test_alone_telling_first() -> String:
	return _through(true)


func test_alone_the_hotel_first() -> String:
	return _through(false)


## The lab's level alone is not enough: the third quest has to be done.
func test_it_waits_for_the_quest_before() -> String:
	return _b._with(30, func() -> String:
		_b._morning()
		if _b._done(_b.Q3) or _b._taken(Q4):
			return "It came before the third quest was done."
		GameState.quest_state[_b.Q3] = { "accepted": 1, "steps_done": ["fetch", "match", "ports", "sheet"], "base": {}, "shown": {}, "players": [HOST], "done": 1 }
		_b._morning()
		return "" if _b._taken(Q4) else "The third quest is done, and it did not come."
	)


func test_four_players_play_it_through() -> String:
	for tell_first: bool in [true, false]:
		var why: String = _b._net._play(func(farm: GameStateScript, p2: Node) -> String:
			var p3: Node = _b._net._join()
			var p4: Node = _b._net._join()
			if p3 == null or p4 == null:
				return "Could not join."
			var host: Node = _b._net._host_end
			_s._meeting(farm, { "readings": _b._books._swap_rows() })
			farm.quest_state[Q4]["players"] = farm.players_present().duplicate()
			var tellers: Dictionary = { "f1": p2, "f3": p3, "f4": p4 }
			for what: String in (["f1", "f3", "f4", "swap"] if tell_first else ["swap", "f4", "f3", "f1"]):
				if farm.elevator_state.molt_day != 0:
					return "The molt was set before all was done."
				var said: Variant = null
				if what == "swap":
					_b._stand_at(farm.local_player_id, HOTEL, "desk")
					said = _b._net._ask(host, &"elevator_answer", ["swap", "2568"])
				else:
					_b._stand_at(_b._id(tellers[what]), ElevatorMeeting.AT[what][0], ElevatorMeeting.AT[what][1])
					said = _b._net._ask(tellers[what], &"elevator_do", [what, "2", ""])
				if not said is Dictionary or not said.ok:
					return "%s: %s." % [what, said]
			if farm.elevator_state.molt_day != 7:
				return "All was done on day 7: %s." % farm.elevator_state
			for end: Node in [host, p2, p3, p4]:
				_b._stand_at(_b._id(end), F3, "case")
			_clock(7, 21.0)
			var rest: Variant = _b._net._ask(p4, &"elevator_do", ["bell", "rest", ON_BACK])
			if not rest is Dictionary or not rest.ok or not farm.elevator_state.rested:
				return "Left in peace: %s." % rest
			farm.update_quests([], false)
			_clock(8, 7.0)
			var xp: int = farm.lab_xp
			var credits: int = farm.credits
			var two: String = "%s\n%s" % [_line("look/two"), _line("look/soft")]
			for end: Node in [p3, p2, host, p4]:
				var got: Variant = _b._net._ask(end, &"elevator_look", ["case"])
				if not got is Dictionary or not got.ok or got.line != two or farm.elevator_state.stage != "agreed":
					return "%s looks: %s." % [_b._id(end), got]
				farm.update_quests([], false)
			if int(farm.quest_state[Q4]["done"]) != 8 or farm.lab_xp - xp != 130 or farm.credits != credits:
				return "Done: %s, %d XP, %d CR." % [farm.quest_state[Q4], farm.lab_xp - xp, farm.credits - credits]
			for who: String in farm.players_present():
				if int((farm.quest_points.get(who, {}) as Dictionary).get(Q4, 0)) != 1:
					return "%s should have one point: %s." % [who, farm.quest_points]
			return ""
		)
		if why != "":
			return "%s: %s" % ["Telling first" if tell_first else "The hotel first", why]
	return ""


# --- Telling --------------------------------------------------------------------

func test_all_nine_ways_and_each_floor_once() -> String:
	return _alone(func() -> String:
		for what: String in ElevatorCase.TOLD:
			var heard: Array[String] = []
			for way: String in ElevatorMeeting.WAYS:
				GameState.elevator_state = _book()
				var now: float = GameClock.elapsed_days
				# A page that showed an answer nobody gave.
				_b._at(ElevatorMeeting.AT[what][0], ElevatorMeeting.AT[what][1])
				var why: String = _s._refused(&"elevator_do", [what, way, "1"], ElevatorSheet.line("changed"))
				if why != "":
					return why
				var got: Dictionary = _tell(what, way)
				var told: Dictionary = GameState.elevator_state.told
				var answer: String = _line("%s/answer/%s" % [what, way])
				if not got.ok or got.has("cost") or got.line != answer or GameClock.elapsed_days != now:
					return "%s by %s: %s." % [what, way, got]
				if told.size() != 1 or typeof(told.get(what)) != TYPE_INT or told[what] != way.to_int():
					return "%s by %s wrote %s." % [what, way, told]
				if answer in heard or answer == "":
					return "%s says the same twice: %s" % [what, answer]
				heard.append(answer)
				# Told once: every other way hears what was answered the first time.
				var before: Dictionary = GameState.elevator_state.duplicate(true)
				for other: String in ElevatorMeeting.WAYS:
					for seen: String in ["", way]:
						got = _tell(what, other, seen)
						if not got.ok or got.line != answer or GameState.elevator_state != before:
							return "%s told again by %s: %s." % [what, other, got]
				why = _s._refused(&"elevator_do", [what, way, str((way.to_int() + 1) % 3)], ElevatorSheet.line("changed"))
				if why == "":
					why = ElevatorCase.problem(GameState.elevator_state)
				if why != "":
					return why
		return ""
	)


func test_the_wrong_floor_and_choices_nobody_has() -> String:
	return _alone(func() -> String:
		var wrong_room: String = ElevatorQuests.line("wrong_room")
		var cases: Array = [
			["elevator_f1", "tube", ["f4", "0", ""], wrong_room], ["elevator_f4", "tube", ["f1", "0", ""], wrong_room],
			["elevator_f1", "tube", ["f3", "0", ""], wrong_room], [F3, "case", ["f1", "0", ""], wrong_room],
			["elevator_f1", "tube", ["f2", "0", ""], wrong_room], ["elevator_f1", "tube", ["", "", ""], wrong_room],
			["elevator_f1", "port", ["f1", "0", ""], ElevatorQuests.line("near")],
			["elevator_f1", "tube", ["f1", "3", ""], _line("no_choice")], ["elevator_f1", "tube", ["f1", "rest", ""], _line("no_choice")],
			["elevator_f1", "tube", ["f1", "", ""], _line("no_choice")], [F3, "case", ["bell", "0", ""], _line("no_choice")],
		]
		for case: Array in cases:
			_b._at(case[0], case[1])
			var why: String = _s._refused(&"elevator_do", case[2], case[3])
			if why != "":
				return "At %s's %s: %s" % [case[0], case[1], why]
		return ""
	)


func test_two_friends_at_once_say_it_differently() -> String:
	return _b._net._play(func(farm: GameStateScript, p2: Node) -> String:
		var p3: Node = _b._net._join()
		if p3 == null:
			return "Could not join."
		_s._meeting(farm)
		for what: String in ElevatorCase.TOLD:
			for end: Node in [p2, p3]:
				_b._stand_at(_b._id(end), ElevatorMeeting.AT[what][0], ElevatorMeeting.AT[what][1])
			_s._refill()
			var one: Array = _b._net._request(p2, &"elevator_do", [what, "0", ""])
			var two: Array = _b._net._request(p3, &"elevator_do", [what, "2", ""])
			if not _b._net._both(func() -> bool: return one.size() == 1 and two.size() == 1):
				return "Both should hear back: %s, %s." % [one, two]
			var kept: Variant = farm.elevator_state.told.get(what)
			if typeof(kept) != TYPE_INT or kept not in [0, 2]:
				return "One of the two ways is kept: %s." % farm.elevator_state.told
			var answer: String = _line("%s/answer/%d" % [what, kept])
			for got: Variant in [one[0], two[0]]:
				if not got is Dictionary or not got.ok or got.line != answer:
					return "Both should hear '%s': %s." % [answer, got]
		return ""
	)


# --- The night ------------------------------------------------------------------

func test_phase_by_the_clock() -> String:
	return _alone(func() -> String:
		var cases: Array = [
			[7, 8.0, WAITS], [7, 17.0 + LAST_MINUTE, WAITS], [7, 18.0, ON_BACK], [7, 23.0 + LAST_MINUTE, ON_BACK], [7, 0.0, ON_BACK],
			[7, 5.0 + LAST_MINUTE, ON_BACK], [8, 6.0, "over"], [8, 20.0, "over"], [8, 2.0, "over"], [37, 12.0, "over"], [37, 23.0, "over"],
			[6, 20.0, WAITS], [6, 5.0 + LAST_MINUTE, WAITS],
		]
		for case: Array in cases:
			if ElevatorMeeting.phase(7, case[0], case[1]) != case[2] or ElevatorMeeting.phase(0, case[0], case[1]) != "":
				return "Day %d, %s h: '%s'." % [case[0], case[1], ElevatorMeeting.phase(7, case[0], case[1])]
			# The same by the game's own clock, and after a save and a load.
			_clock(case[0], case[1])
			GameState.elevator_state = _all(7)
			for loaded: bool in [false, true]:
				if ElevatorMeeting.phase_now(GameState.elevator_state) != case[2]:
					return "The clock at day %d, %s h: '%s'." % [case[0], case[1], ElevatorMeeting.phase_now(GameState.elevator_state)]
				var why: String = "" if loaded else _reload()
				if why != "":
					return why
		return ""
	)


## The night it is already is not hers: she turns over the next evening.
func test_the_day_she_turns_over() -> String:
	return _alone(func() -> String:
		for case: Array in [[6.0, 9], [17.0 + LAST_MINUTE, 9], [18.0, 10], [23.0, 10], [2.0, 10], [5.0 + LAST_MINUTE, 10]]:
			for tell_last: bool in [true, false]:
				_clock(9, case[0])
				var told: Dictionary = { "f1": 0, "f4": 1 } if tell_last else { "f1": 0, "f3": 2, "f4": 1 }
				GameState.elevator_state = _book({ "told": told, "swap": 2568 if tell_last else 0 })
				var signals: Array[int] = []
				# In the one call that completes both: whoever listens already sees the day.
				var seen: Callable = func() -> void: signals.append(int(GameState.elevator_state.molt_day))
				GameState.elevator_changed.connect(seen)
				var got: Dictionary = _tell("f3", "2") if tell_last else _give()
				GameState.elevator_changed.disconnect(seen)
				var state: Dictionary = GameState.elevator_state
				# The hotel's number takes time, and no time is left before 06:00: refused, nothing written.
				if not tell_last and case[0] == 5.0 + LAST_MINUTE:
					if got.ok or state.swap != 0 or state.molt_day != 0 or signals != []:
						return "The hotel's number in the last minute: %s, %s." % [got, state]
					continue
				if not got.ok or typeof(state.molt_day) != TYPE_INT or state.molt_day != case[1] or signals != [case[1]]:
					return "All done at %s h of day 9, telling %s: day %s, heard %s, %s." % [case[0], "last" if tell_last else "first", state.molt_day, signals, got]
				if ElevatorMeeting.phase_now(state) != WAITS:
					return "She turned over under somebody's hand at %s h." % case[0]
				var why: String = _reload()
				if why != "":
					return why
				# Once: nothing later moves it.
				_clock(9, 3.0)
				_tell("f3", "0")
				if GameState.elevator_state.molt_day != case[1]:
					return "The day was written twice."
		# A book from a clock that was turned back: tomorrow at most.
		_clock(9, 8.0)
		GameState.elevator_state = _all(30)
		GameState.update_quests_on_load()
		return "" if GameState.elevator_state.molt_day == 10 else "Mended to day %d." % GameState.elevator_state.molt_day
	)


# --- Nothing harms her ----------------------------------------------------------

func test_no_choice_harms_her_alone() -> String:
	return _alone(func() -> String:
		GameState.elevator_state = _all(7)
		for hour: float in [18.0, 0.0, 5.0 + LAST_MINUTE]:
			_clock(7, hour)
			# A look first, as in the game: then the quest already knows how the book stands.
			_look()
			var before: Dictionary = GameState.farm_to_dict().duplicate(true)
			for choice: String in HARMFUL + HARMFUL:
				var why: String = _s._refused(&"elevator_do", ["bell", choice, ON_BACK], _stopped_line(choice))
				if why != "":
					return why
				if GameState.farm_to_dict() != before:
					return "'%s' changed the farm: %s." % [choice, _differs(before, GameState.farm_to_dict())]
		# "rest" writes one thing, and again nothing.
		var credits: int = GameState.credits
		for _time: int in 2:
			var now: float = GameClock.elapsed_days
			var got: Dictionary = _b._do(&"elevator_do", ["bell", "rest", ON_BACK])
			if not got.ok or got.has("cost") or got.line != _line("bell/answer/rest") or GameClock.elapsed_days != now:
				return "Left in peace: %s." % got
			if GameState.elevator_state != _all(7, { "rested": true }):
				return "'rest' wrote %s." % GameState.elevator_state
		if GameState.credits != credits:
			return "'rest' costs nothing."
		# And after it the others are stopped as before.
		for choice: String in HARMFUL:
			var after: String = _s._refused(&"elevator_do", ["bell", choice, ON_BACK], _stopped_line(choice))
			if after != "":
				return after
		return _reload()
	)


func test_no_choice_of_any_friend_harms_her() -> String:
	return _b._net._play(func(farm: GameStateScript, p2: Node) -> String:
		var p3: Node = _b._net._join()
		var p4: Node = _b._net._join()
		if p3 == null or p4 == null:
			return "Could not join."
		_s._meeting(farm, _all(7))
		_clock(7, 22.0)
		var ends: Array[Node] = [_b._net._host_end, p2, p3, p4]
		for end: Node in ends:
			_b._stand_at(_b._id(end), F3, "case")
		# A look first, as in the game: then the quest already knows how the book stands.
		_b._net._ask(p2, &"elevator_look", ["case"])
		var before: Dictionary = farm.farm_to_dict().duplicate(true)
		for end: Node in ends:
			for choice: String in HARMFUL + HARMFUL:
				var got: Variant = _b._net._ask(end, &"elevator_do", ["bell", choice, ON_BACK])
				if not got is Dictionary or got.ok or got.has("cost") or got.line != _stopped_line(choice):
					return "%s, '%s': %s." % [_b._id(end), choice, got]
				if farm.farm_to_dict() != before:
					return "%s changed the farm with '%s': %s." % [_b._id(end), choice, _differs(before, farm.farm_to_dict())]
		for end: Node in ends:
			var got: Variant = _b._net._ask(end, &"elevator_do", ["bell", "rest", ON_BACK])
			if not got is Dictionary or not got.ok or got.line != _line("bell/answer/rest") or farm.elevator_state != _all(7, { "rested": true }):
				return "%s leaves her be: %s, %s." % [_b._id(end), got, farm.elevator_state]
		return ""
	)


func test_outside_her_night_every_choice_is_refused_free() -> String:
	return _alone(func() -> String:
		var cases: Array = [
			[_book(), 8.0, 7, ""], [_book(), 20.0, 7, ""], [_all(7), 17.0 + LAST_MINUTE, 7, WAITS], [_all(8), 20.0, 7, WAITS],
			[_all(7), 6.0, 8, "over"], [_all(7), 20.0, 8, "over"], [_all(7, { "stage": "agreed" }), 20.0, 8, "over"],
		]
		for case: Array in cases:
			GameState.elevator_state = case[0]
			_clock(case[2], case[1])
			_b._at(F3, "case")
			for choice: String in ElevatorMeeting.CHOICES:
				var why: String = _s._refused(&"elevator_do", ["bell", choice, case[3]], _line("not_now"))
				if why == "":
					# The page was opened in the night, and now it is over, or it never was.
					why = _s._refused(&"elevator_do", ["bell", choice, ON_BACK], ElevatorSheet.line("changed"))
				if why != "":
					return "Day %d, %s h: %s" % [case[2], case[1], why]
		GameState.elevator_state = _all(7)
		_clock(7, 19.0)
		_b._at(F3, "case")
		return _s._refused(&"elevator_do", ["bell", "rest", WAITS], ElevatorSheet.line("changed"))
	)


# --- The morning ----------------------------------------------------------------

## Asleep through the night, nobody there in the evening, or away for a month: it goes on.
func test_nobody_misses_the_end() -> String:
	return _alone(func() -> String:
		for case: Array in [[8, 6.0, false], [8, 6.0, true], [8, 23.0, false], [37, 12.0, false], [37, 2.0, true]]:
			GameState.quest_state[Q4] = _s._quest()
			GameState.elevator_state = _all(7)
			_clock(case[0], case[1])
			if case[2]:
				var why: String = _reload()
				if why != "":
					return why
			var got: Dictionary = _look()
			if not got.ok or not str(got.line).begins_with(_line("look/two")) or GameState.elevator_state.stage != "agreed" or GameState.elevator_state.rested:
				return "Day %d, %s h: %s, %s." % [case[0], case[1], got, GameState.elevator_state]
			if not _b._done(Q4) or "vigil" not in _b._steps(Q4):
				return "Day %d, %s h: the quest is not done: %s." % [case[0], case[1], GameState.quest_state[Q4]]
		# The game's own mornings, one after the other, with nobody at the case.
		GameState.quest_state[Q4] = _s._quest()
		GameState.elevator_state = _all(7)
		_clock(7, 8.0)
		_b._morning()
		_b._morning()
		_look()
		return "" if _b._done(Q4) else "After two mornings: %s." % GameState.quest_state[Q4]
	)


func test_when_she_may_eat() -> String:
	for case: Array in [[0, 1, false], [0, 50, false], [7, 6, false], [7, 7, false], [7, 8, false], [7, 17, false], [7, 18, true], [7, 90, true]]:
		if ElevatorMeeting.may_eat(case[0], case[1]) != case[2]:
			return "Molt day %d, on day %d: %s." % [case[0], case[1], not case[2]]
	return _alone(func() -> String:
		for case: Array in [[7, 12.0, "look/before"], [8, 9.0, "look/soft"], [17, 20.0, "look/soft"],
				[18, 6.0, "look/hard"], [18, 17.0 + LAST_MINUTE, "look/hard"], [18, 18.0, "look/eats"], [18, 3.0, "look/eats"], [19, 9.0, "look/eats"]]:
			GameState.elevator_state = _all(7)
			_clock(case[0], case[1])
			var got: Dictionary = _look()
			if not got.ok or not str(got.line).ends_with(_line(case[2])):
				return "Day %d, %s h: %s." % [case[0], case[1], got]
		return ""
	)


func test_agreed_is_not_written_too_soon() -> String:
	return _alone(func() -> String:
		# In her night and before it.
		for hour: float in [8.0, 17.0 + LAST_MINUTE, 18.0, 0.0, 5.0 + LAST_MINUTE]:
			for rested: bool in [false, true]:
				GameState.elevator_state = _all(7, { "rested": rested })
				_clock(7, hour)
				var got: Dictionary = _look()
				if not got.ok or GameState.elevator_state.stage != "measured" or _b._done(Q4):
					return "At %s h it was agreed already: %s." % [hour, got]
		# Without the hotel's height, or without a floor, however long it takes.
		var short: Array[Dictionary] = [_book(), _book({ "told": { "f1": 0, "f3": 1, "f4": 2 } })]
		for what: String in ElevatorCase.TOLD:
			var state: Dictionary = _book({ "told": { "f1": 0, "f3": 1, "f4": 2 }, "swap": 2568 })
			state.told.erase(what)
			short.append(state)
			# A broken book too: with her day, and not all of the rest.
			state = _all(7)
			state.told.erase(what)
			short.append(state)
		short.append(_all(7, { "swap": 0 }))
		for state: Dictionary in short:
			GameState.elevator_state = state
			_clock(20, 12.0)
			_look()
			if GameState.elevator_state.stage != "measured":
				return "Agreed with %s, %s." % [state.told, state.swap]
		return ""
	)


# --- The saves ------------------------------------------------------------------

func test_older_books_load_and_go_on() -> String:
	return _alone(func() -> String:
		var missing: Array = ["left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"]
		for older: Array in [[], ["rested"], ["rested", "up", "swap_wrong"], ["rested", "up", "swap_wrong", "wrong"], ["rested", "up", "swap_wrong", "wrong", "stops"]]:
			var keys: Array = older + missing
			_clock(9, 8.0)
			GameState.quest_state[Q4] = _s._quest()
			GameState.elevator_state = _book({ "readings": [] })
			var saved: Dictionary = GameState.farm_to_dict().duplicate(true)
			for key: String in keys:
				saved["elevator_state"].erase(key)
			var why: String = _b._quests._load(saved)
			if why != "":
				return "Without %s: %s" % [keys, why]
			CoopWalkers.forget()
			var state: Dictionary = GameState.elevator_state
			if typeof(state.rested) != TYPE_BOOL or state.rested or state.molt_day != 0:
				return "Without %s it became %s." % [keys, state]
			state.readings = _b._books._swap_rows()
			for what: String in ElevatorCase.TOLD:
				_tell(what, "0")
			_give()
			_clock(10, 7.0)
			_look()
			if GameState.elevator_state.stage != "agreed" or not _b._done(Q4):
				return "Without %s it can't be finished: %s." % [keys, GameState.elevator_state]
		return ""
	)


## All is told and turned and no day is written: the load writes it, or she would never turn over.
func test_a_book_without_her_day_gets_one() -> String:
	return _alone(func() -> String:
		for case: Array in [[8.0, 9], [20.0, 10]]:
			_clock(9, case[0])
			GameState.quest_state[Q4] = _s._quest()
			GameState.elevator_state = _all(0)
			var why: String = _b._quests._load(GameState.farm_to_dict().duplicate(true))
			if why != "":
				return why
			CoopWalkers.forget()
			GameState.update_quests_on_load()
			if GameState.elevator_state != _all(case[1]):
				return "At %s h the load made %s." % [case[0], GameState.elevator_state]
			_clock(11, 8.0)
			_look()
			if GameState.elevator_state.stage != "agreed" or not _b._done(Q4):
				return "It can't be finished: %s." % GameState.elevator_state
		# Without all of it, nothing is written.
		GameState.elevator_state = _book({ "told": { "f1": 0, "f3": 1, "f4": 2 } })
		GameState.update_quests_on_load()
		return "" if GameState.elevator_state.molt_day == 0 else "A day without the hotel's height."
	)


func test_each_rule_broken_once() -> String:
	return _alone(func() -> String:
		for good: Dictionary in [_book(), _all(7), _all(8), _all(7, { "rested": true }), _all(7, { "stage": "agreed" }), _all(7, { "stage": "agreed", "rested": true })]:
			var why: String = ElevatorCase.problem(good)
			if why != "":
				return "This one is good: %s" % why
		var bad: Array[Dictionary] = [
			_book({ "rested": true }), _book({ "molt_day": 7 }), _all(7, { "swap": 0 }), _all(0, { "stage": "agreed" }),
			_all(7, { "told": { "f1": 0, "f3": 1 } }), _all(7, { "told": { "f1": 0, "f3": 1 }, "stage": "agreed" }),
			_all(7, { "swap": 0, "stage": "agreed" }), _all(7, { "told": { "f1": 0, "f3": 1, "f4": 3 } }),
			_all(7, { "told": { "f1": 0, "f3": 1, "f4": 2.0 } }),
		]
		for value: Variant in [1, 0, 1.0, "true", null, [], NAN]:
			bad.append(_all(7, { "rested": value }))
		for value: Variant in [7.0, 1.0e300, INF, -INF, NAN, -1, ElevatorCase.MAX_DAY + 1, true, "7", null]:
			bad.append(_all(7, { "molt_day": value }))
		for state: Dictionary in bad:
			if ElevatorCase.problem(state) == "":
				return "This should be turned away: told %s, swap %s, molt_day %s, rested %s." % [state.told, state.swap, state.molt_day, state.rested]
		# And the whole farm is turned away with it.
		var saved: Dictionary = GameState.farm_to_dict().duplicate(true)
		saved["elevator_state"] = _book({ "rested": true })
		return "" if _b._quests._load(saved) != "" else "A farm with a broken book was loaded."
	)
