extends RefCounted
## Slice 535: Quest 3 (Someone Stays Down), holding the bottom, matching, the recorder tape,
## the dust front, and the persistent paid hint, solo and with up to four players.

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const Books: GDScript = preload("res://tests/test_elevator_case.gd")
const Car: GDScript = preload("res://tests/test_elevator_car.gd")
const Quests: GDScript = preload("res://tests/test_elevator_quests.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const LOBBY: String = ElevatorRooms.LOBBY_ID
const CAR: String = ElevatorRooms.CAR_ID
const HOST: String = GameState.HOST_PLAYER_ID
const Q3: String = ElevatorBottom.QUEST_ID
const MINUTE: float = 1.0 / 1440.0
const HOUR: float = 1.0 / 24.0

var _net: Net = Net.new()
var _books: Books = Books.new()
var _car: Car = Car.new()
var _quests: Quests = Quests.new()


func _with(level: int, check: Callable) -> String:
	return _car._with_farm(func() -> Variant:
		var fresh: Node = GameStateScript.new()
		fresh._set_up_farm(535)
		var why: String = _quests._load(fresh.farm_to_dict())
		fresh.free()
		if why != "":
			return why
		GameState.set_world_seed(535)
		GameState.elevator_state = ElevatorCase.clean()
		GameState.elevator_state.merge({ "stage": "ordered", "weights": ElevatorCase.WEIGHT_RIGHT }, true)
		GameState.quest_state[ElevatorQuests.QUEST_ID] = { "accepted": 1, "steps_done": ["door", "weight", "ride", "told"], "base": {}, "shown": {}, "players": [HOST], "done": 1 }
		GameState.quest_state["floor_by_floor"] = { "accepted": 1, "steps_done": ["read", "order"], "base": {}, "shown": {}, "players": [HOST], "done": 1 }
		GameState.lab_xp = GameState.xp_for_level(level)
		return check.call())


func _at(room: String, station: String, who: String = HOST) -> void:
	var pos: Vector3 = WalkArea.get_area(room).cell_to_world(ElevatorRooms.CELLS[room][station])
	CoopWalkers.enter_area(who, room, [pos.x, pos.y, pos.z, 0.0, 0.0])


func _do(action: StringName, args: Array) -> Dictionary:
	return FarmCommands.execute(HOST, action, args)


func _morning() -> void:
	GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
	GameState._on_day_started(GameClock.get_day_index())
	GameClock.elapsed_days += 2.0 * HOUR


func _taken(id: String) -> bool:
	return GameState.quest_state.has(id)


func _done(id: String) -> bool:
	return _taken(id) and int(GameState.quest_state[id]["done"]) >= 0


func _steps(id: String) -> Array:
	return GameState.quest_state[id]["steps_done"] if _taken(id) else []


func _points(id: String) -> int:
	return int((GameState.quest_points.get(HOST, {}) as Dictionary).get(id, 0))


func _fair_sheet() -> Dictionary:
	var out: Dictionary = {}
	for place: String in ElevatorCase.FLOORS:
		var found: Dictionary = ElevatorCase.pair(GameState.elevator_state.readings, place, ElevatorCase.SHEET_MIN)
		var b_pa: float = ElevatorCase.fair_pa(found["bottom"])
		var t_pa: float = ElevatorCase.fair_pa(found["top"])
		out[place] = roundi(ElevatorCase.height_m(b_pa, t_pa))
	return out


func test_quest_at_lab_20_alone_with_recorder_and_paid_once() -> String:
	return _with(19, func() -> String:
		_morning()
		if _taken(Q3):
			return "Lab 19 should not get Someone Stays Down."
		_at(LOBBY, "rack")
		if _do(&"elevator_leave", ["fetch", ""]).ok:
			return "Cannot fetch before the quest is taken."
		GameState.lab_xp = GameState.xp_for_level(20)
		for _day: int in 30:  # It takes its turn with the other quests of a new farm.
			_morning()
			if _taken(Q3):
				break
		if not _taken(Q3) or _done(Q3):
			return "Lab 20 should offer Someone Stays Down."
		# Fetch starts the front and sets second_at = "lobby" in one write.
		var now_min: int = ElevatorCase.minute_at(GameClock.elapsed_days)
		var got: Dictionary = _do(&"elevator_leave", ["fetch", ""])
		var st: Dictionary = GameState.elevator_state
		if not got.ok or st.second_at != "lobby" or st.front_from != now_min or GameState.elevator_second != "fetched":
			return "Fetch failed: %s, %s." % [got, st]
		if "fetch" not in _steps(Q3):
			return "Fetch step should be done: %s." % [_steps(Q3)]
		# Match side by side at the lobby port.
		_at(LOBBY, "port")
		var r1: Dictionary = _do(&"elevator_read", ["first", true])
		var r2: Dictionary = _do(&"elevator_read", ["second", true])
		if not r1.ok or not r2.ok:
			return "Could not read both at lobby port."
		var diff: int = int(r2.row.pa) - int(r1.row.pa)
		got = _do(&"elevator_match", [diff])
		if not got.ok or not st.matched or GameState.elevator_second != "met" or "match" not in _steps(Q3):
			return "Match failed: %s, %s." % [got, _steps(Q3)]
		# Start the recorder, then ride to each floor and pick the tape line.
		got = _do(&"elevator_leave", ["record", "lobby"])
		if not got.ok or st.recorder_from != now_min:
			return "Record failed: %s." % got
		for place: String in ElevatorCase.FLOORS:
			GameClock.elapsed_days += 10.0 * MINUTE
			_at("elevator_" + place, "port")
			var top: Dictionary = _do(&"elevator_read", ["first", true])
			if not top.ok:
				return "Read at %s failed: %s." % [place, top]
			var top_at: int = int(top.row.at)
			var tape: Dictionary = _do(&"elevator_tape", [place, top_at, -1])
			if not tape.ok:
				return "Tape list at %s failed: %s." % [place, tape]
			var picked_min: int = -1
			for part: String in str(tape.tape).split(","):
				var m: int = part.split("=")[0].to_int()
				if absi(m - top_at) <= 2:
					picked_min = m
					break
			if picked_min < 0 or not _do(&"elevator_tape", [place, top_at, picked_min]).ok:
				return "Tape pick at %s failed." % place
		if GameState.elevator_five != "read" or "ports" not in _steps(Q3):
			return "Ports step should be done: %s, %s." % [GameState.elevator_five, _steps(Q3)]
		var xp: int = GameState.lab_xp
		var cr: int = GameState.credits
		_at(LOBBY, "card")
		got = _do(&"elevator_answer", ["sheet", ElevatorSheet.packed(_fair_sheet())])
		if not got.ok or not _done(Q3) or st.stage != "measured" or st.front_from != -1 or st.recorder_from != -1 or st.second_at != "lobby":
			return "Sheet filing failed: %s, %s." % [got, st]
		if GameState.credits != cr or GameState.lab_xp - xp != 110 or _points(Q3) != 1:
			return "Reward wrong: cr %d, xp %d, pt %d." % [GameState.credits - cr, GameState.lab_xp - xp, _points(Q3)]
		if not GameState.phone_log.any(func(l: String) -> bool: return l.contains("some people will need time to get used to it")):
			return "Phone line missing."
		# The front is over: from now on the air is the same as without one.
		_at(LOBBY, "port")
		GameClock.elapsed_days += 4.0 * HOUR
		var after: Dictionary = _do(&"elevator_read", ["first", true])
		var calm: int = ElevatorCase.read_pa(535, "lobby", "first", true, ElevatorCase.minute_at(GameClock.elapsed_days), -1)
		if not after.ok or after.row.pa != calm:
			return "After 'measured' the front should be over: %s, not %d." % [after, calm]
		# Nothing pays again: not the same sheet, not a change, not a load, not a morning.
		var paid: String = var_to_str([GameState.quest_state[Q3], GameState.quest_points])
		var quest: String = var_to_str(GameState.quest_state[Q3])
		xp = GameState.lab_xp
		_at(LOBBY, "card")
		_do(&"elevator_answer", ["sheet", ElevatorSheet.packed(_fair_sheet())])
		GameState.elevator_changed.emit()
		if GameState.lab_xp != xp or var_to_str([GameState.quest_state[Q3], GameState.quest_points]) != paid:
			return "Paid more than once."
		var why: String = _quests._load(GameState.farm_to_dict())
		if why != "":
			return why
		GameState.update_quests_on_load()
		if GameState.lab_xp != xp:
			return "Paid again after a load: %d." % (GameState.lab_xp - xp)
		_morning()
		_morning()
		# The mornings bring lab XP of their own; the quest's day, points and phone line stay as they were.
		var lines: int = GameState.phone_log.filter(func(l: String) -> bool: return l.contains("some people will need time to get used to it")).size()
		if var_to_str(GameState.quest_state[Q3]) != quest or _points(Q3) != 1 or lines != 1:
			return "Paid again in the morning: %d lines, %s." % [lines, GameState.quest_state[Q3]]
		return ""
	)


func test_matching_and_unmatched_sheet() -> String:
	return _with(20, func() -> String:
		var st: Dictionary = GameState.elevator_state
		st.second_at = "lobby"
		_at(LOBBY, "port")
		# No pair yet.
		var got: Dictionary = _do(&"elevator_match", [20])
		if got.ok or got.line != ElevatorBottom.line("match_missing"):
			return "No pair should refuse: %s." % got
		# 6 minutes apart: too far.
		st.readings = [_books._row("lobby", "first", 100), _books._row("lobby", "second", 106)]
		if _do(&"elevator_match", [20]).ok:
			return "6 minutes apart should not match."
		# Unmatched sheet is free.
		st.readings = _books._rows()
		_at(LOBBY, "card")
		var now: float = GameClock.elapsed_days
		got = _do(&"elevator_answer", ["sheet", ElevatorSheet.packed(_books._sheet())])
		if got.ok or got.has("cost") or got.line != ElevatorCase.hint("sheet", { "slip": "unmatched" }) or GameClock.elapsed_days != now:
			return "Unmatched sheet should be free: %s." % got
		# Wrong match: free, clears choice.
		_at(LOBBY, "port")
		st.readings.append_array([_books._row("lobby", "first", 500), _books._row("lobby", "second", 505)])
		got = _do(&"elevator_match", [5])
		if got.ok or got.line != "Look at the two again. Which one is higher?" or st.matched or GameClock.elapsed_days != now:
			return "Wrong match: %s." % got
		# Right within 1, and twice.
		got = _do(&"elevator_match", [19])
		if not got.ok or not st.matched:
			return "Right within 1 should match: %s." % got
		var again: Dictionary = _do(&"elevator_match", [0])
		# Numbers no page would send.
		st.matched = false
		for wild: int in [-9223372036854775807 - 1, 9223372036854775807, -20, 0, 18, 22]:
			if _do(&"elevator_match", [wild]).ok or st.matched:
				return "%d should not match." % wild
		st.matched = true
		return "" if again.ok and again.line == "You've compared the two barometers." else "Second match: %s." % again
	)


func test_tape_edges_and_errors() -> String:
	return _with(20, func() -> String:
		var st: Dictionary = GameState.elevator_state
		st.second_at = "lobby"
		GameClock.elapsed_days = 100.0 * MINUTE
		st.recorder_from = 100
		# Old reading before tape.
		_at("elevator_f1", "port")
		st.readings = [_books._row("f1", "first", 97)]
		var got: Dictionary = _do(&"elevator_tape", ["f1", 97, -1])
		if got.ok or got.line != ElevatorBottom.line("older_than_tape"):
			return "Old reading should be refused: %s." % got
		# Nearest line not written yet (top_at = 103, now = 103, nearest = 105).
		GameClock.elapsed_days = 103.0 * MINUTE
		st.readings = [_books._row("f1", "first", 103)]
		got = _do(&"elevator_tape", ["f1", 103, -1])
		if got.ok or got.line != "The recorder's pen hasn't got that far yet. Try again in a little while.":
			return "Line to come: %s." % got
		# Advance to 120: 2 minutes off succeeds once, 3 minutes off refused free.
		GameClock.elapsed_days = 120.0 * MINUTE
		st.readings = [_books._row("f1", "first", 108)]
		got = _do(&"elevator_tape", ["f1", 108, 105])
		if got.ok or got.line != "That line is 3 minutes off.":
			return "3 minutes off: %s." % got
		var signals: Array[int] = [0]
		var count: Callable = func() -> void: signals[0] += 1
		GameState.elevator_changed.connect(count)
		got = _do(&"elevator_tape", ["f1", 108, 110])
		var again: Dictionary = _do(&"elevator_tape", ["f1", 108, 110])
		GameState.elevator_changed.disconnect(count)
		if not got.ok or not again.ok or signals[0] != 1 or st.readings.size() != 2:
			return "2 minutes off once: %s, %s, signals %d." % [got, again, signals[0]]
		return ""
	)


func _id(end: Node) -> String:
	return end.commands.state.local_player_id


func _stand_at(who: String, room: String, station: String) -> void:
	var pos: Vector3 = WalkArea.get_area(room).cell_to_world(ElevatorRooms.CELLS[room][station])
	_net._host_end.commands.walkers.enter_area(who, room, [pos.x, pos.y, pos.z, 0.0, 0.0])


func test_four_players_holding_and_simultaneous_actions() -> String:
	return _net._play(func(farm: GameStateScript, p2: Node) -> String:
		var p3: Node = _net._join()
		var p4: Node = _net._join()
		if p3 == null or p4 == null:
			return "Could not join 4 players."
		CoopSession.players.assign(_net._host_end.players)
		farm.set_world_seed(535)
		farm.elevator_state = ElevatorCase.clean()
		farm.elevator_state.merge({ "stage": "ordered", "weights": ElevatorCase.WEIGHT_RIGHT, "second_at": "lobby", "front_from": 100 }, true)
		for who: String in farm.players_present():
			farm._set_place(who, VallesDepth.ZONE, 0)
			farm._walkers().out.erase(who)
		# Two friends press hold at once with seen = "lobby".
		_stand_at(_id(p2), LOBBY, "port")
		_stand_at(_id(p3), LOBBY, "port")
		var r1: Array = _net._request(p2, &"elevator_leave", ["hold", "lobby"])
		var r2: Array = _net._request(p3, &"elevator_leave", ["hold", "lobby"])
		if not _net._both(func() -> bool: return r1.size() == 1 and r2.size() == 1):
			return "Both should hear back."
		if r1[0].ok == r2[0].ok:
			return "Only one should win hold: %s, %s." % [r1, r2]
		var holder: Node = p2 if r1[0].ok else p3
		var holder_id: String = _id(holder)
		# Upstairs read stamps the same minute for the holder, in one signal.
		_stand_at(_id(p4), "elevator_f2", "port")
		var signals: Array[int] = [0]
		var fn: Callable = func() -> void: signals[0] += 1
		farm.elevator_changed.connect(fn)
		var up: Variant = _net._ask(p4, &"elevator_read", ["first", true])
		farm.elevator_changed.disconnect(fn)
		if not up.ok or not up.has("bottom") or up.bottom.by != holder_id or up.bottom.at != up.row.at or signals[0] != 1:
			return "Upstairs read while held: %s, signals %d." % [up, signals[0]]
		# If upstairs row was already there, add only lobby's.
		farm.elevator_state.readings.pop_back()  # remove lobby row
		var up2: Variant = _net._ask(p4, &"elevator_read", ["first", true])
		if not up2.ok or not up2.has("bottom") or farm.elevator_state.readings.size() != 2:
			return "Should add only missing lobby row: %s." % up2
		# Stepping away releases hold.
		var lobby: WalkArea = WalkArea.get_area(LOBBY)
		var away: Vector3 = lobby.cell_to_world(ElevatorRooms.CELLS[LOBBY]["rack"])
		farm._walkers()._area_at[holder_id] = 1000
		farm._walkers().area_walked(holder_id, [away.x, away.y, away.z, 0.0, 0.0, LOBBY], 61000)
		if farm.elevator_state.second_at != "lobby":
			return "Stepping away should release hold."
		# Hold again, then leave area releases.
		_stand_at(holder_id, LOBBY, "port")
		if not _net._ask(holder, &"elevator_leave", ["hold", "lobby"]).ok:
			return "Could not hold again."
		farm._walkers().leave_area(holder_id)
		if farm.elevator_state.second_at != "lobby":
			return "Leaving area should release hold."
		# Hold again, then drop out releases.
		_stand_at(holder_id, LOBBY, "port")
		if not _net._ask(holder, &"elevator_leave", ["hold", "lobby"]).ok:
			return "Could not hold third time."
		holder.leave()
		if not _net._both(func() -> bool: return holder_id not in _net._host_end.players):
			return "Holder never left."
		if farm.elevator_state.second_at != "lobby":
			return "Dropping out should release hold."
		# Paid hint: two friends send the same wrong sheet -> costs 1 hour, late friend sees it.
		farm.elevator_state.matched = true
		farm.elevator_state.readings = _books._rows()
		_stand_at(_id(p4), LOBBY, "card")
		_stand_at(farm.local_player_id, LOBBY, "card")
		var wrong_sheet: Dictionary = _books._sheet_with("f1", 930)
		var packed: String = ElevatorSheet.packed(wrong_sheet)
		var now: float = GameClock.elapsed_days
		var a1: Array = _net._request(p4, &"elevator_answer", ["sheet", packed])
		var a2: Array = _net._request(_net._host_end, &"elevator_answer", ["sheet", packed])
		if not _net._both(func() -> bool: return a1.size() == 1 and a2.size() == 1):
			return "Both sheet answers should return."
		if farm.elevator_state.miss != 1 or absf(GameClock.elapsed_days - now - HOUR) > 1.0e-6 or farm.elevator_state.wrong != wrong_sheet:
			return "Same wrong sheet twice should cost 1 hour: miss %d, wrong %s." % [farm.elevator_state.miss, farm.elevator_state.wrong]
		var late: Node = _net._join()
		if late == null or late.commands.state.elevator_state.wrong != wrong_sheet:
			return "Late friend should see wrong sheet."
		return ""
	)


func _bottom_farm(farm: GameStateScript, stage: Dictionary = {}) -> void:
	CoopSession.players.assign(_net._host_end.players)
	farm.set_world_seed(535)
	farm.elevator_state = ElevatorCase.clean()
	farm.elevator_state.merge({ "stage": "ordered", "weights": ElevatorCase.WEIGHT_RIGHT, "second_at": "lobby", "front_from": 100 }, true)
	farm.elevator_state.merge(stage, true)
	for who: String in farm.players_present():
		farm._set_place(who, VallesDepth.ZONE, 0)
		farm._walkers().out.erase(who)


func test_a_friend_takes_over_and_nobody_absent_stamps() -> String:
	return _net._play(func(farm: GameStateScript, p2: Node) -> String:
		var p3: Node = _net._join()
		if p3 == null:
			return "Could not join."
		_bottom_farm(farm)
		var st: Dictionary = farm.elevator_state
		for end: Node in [p2, p3]:
			_stand_at(_id(end), LOBBY, "port")
		if not _net._ask(p2, &"elevator_leave", ["hold", "lobby"]).ok:
			return "Could not hold."
		# Takes over from the holder that the page showed, not from another.
		var late: Variant = _net._ask(p3, &"elevator_leave", ["hold", "lobby"])
		if late.ok or late.line != ElevatorBottom.line("changed") or st.second_at != _id(p2):
			return "An old page should not take over: %s." % late
		if not _net._ask(p3, &"elevator_leave", ["hold", _id(p2)]).ok or st.second_at != _id(p3):
			return "A friend at the port should take over."
		# The page of the one before closes only now.
		if _net._ask(p2, &"elevator_leave", ["let_go", _id(p2)]).ok or st.second_at != _id(p3):
			return "The holder before let go of somebody else's hold."
		if _net._ask(p2, &"elevator_leave", ["record", _id(p3)]).ok or st.recorder_from != -1:
			return "The recorder can't run while somebody holds."
		# Two friends at two ports in one minute: three rows, one of them the lobby's.
		_stand_at(_id(p2), "elevator_f1", "port")
		_stand_at(farm.local_player_id, "elevator_f3", "port")
		for link: Dictionary in _net._host_end._links.values():
			link["tokens"] = float(_net.SessionScript.BURST)
		var one: Array = _net._request(p2, &"elevator_read", ["first", true])
		var two: Array = _net._request(_net._host_end, &"elevator_read", ["first", true])
		if not _net._both(func() -> bool: return one.size() == 1 and two.size() == 1):
			return "Both should hear back."
		var at_bottom: Array = st.readings.filter(func(row: Dictionary) -> bool: return row.place == "lobby")
		if not one[0].ok or not two[0].ok or st.readings.size() != 3 or at_bottom.size() != 1 \
				or at_bottom[0].by != _id(p3) or at_bottom[0].at != one[0].row.at:
			return "Two ports in one minute: %s." % [st.readings]
		# Each way of being gone, with nobody told: the next reading finds out.
		var walkers: Node = farm._walkers()
		for gone: Callable in [
			func() -> void: walkers.in_area.erase(_id(p3)),
			func() -> void: _stand_at(_id(p3), LOBBY, "rack"),
			func() -> void: _stand_at(_id(p3), CAR, "port"),
			func() -> void: _stand_at(_id(p3), "elevator_f2", "port"),
		]:
			_stand_at(_id(p3), LOBBY, "port")
			if st.second_at != _id(p3) and not _net._ask(p3, &"elevator_leave", ["hold", "lobby"]).ok:
				return "Could not hold again."
			GameClock.elapsed_days += 10.0 * MINUTE
			_stand_at(_id(p2), "elevator_f1", "port")
			var count: int = st.readings.size()
			gone.call()
			var up: Variant = _net._ask(p2, &"elevator_read", ["first", true])
			if not up.ok or up.has("bottom") or st.readings.size() != count + 1 or st.second_at != "lobby":
				return "Somebody who had gone still stamped: %s, held by '%s'." % [up, st.second_at]
		return ""
	)


func test_a_hold_does_not_outlive_the_farm_being_closed() -> String:
	return _with(20, func() -> String:
		GameState.elevator_state.merge({ "second_at": "lobby", "front_from": 8700, "matched": true }, true)
		GameState.elevator_state.wrong = _books._sheet_with("f1", 930)
		_at(LOBBY, "port")
		if not _do(&"elevator_leave", ["hold", "lobby"]).ok or GameState.elevator_state.second_at != HOST:
			return "Could not hold."
		var pressure: Callable = func() -> int:
			return ElevatorCase.read_pa(535, "f2", "first", true, 8900, GameState.elevator_state.front_from)
		var before: int = pressure.call()
		var why: String = _quests._load(GameState.farm_to_dict())
		if why != "":
			return why
		if GameState.elevator_state.front_from != 8700 or pressure.call() != before:
			return "The front changed with the load: %s." % GameState.elevator_state.front_from
		if GameState.elevator_state.wrong != _books._sheet_with("f1", 930):
			return "The paid sheet is lost."
		CoopWalkers.forget()
		_at("elevator_f2", "port")
		var up: Dictionary = _do(&"elevator_read", ["first", true])
		if not up.ok or up.has("bottom") or GameState.elevator_state.second_at != "lobby":
			return "After a load nobody holds: %s, '%s'." % [up, GameState.elevator_state.second_at]
		return ""
	)


func test_a_paid_sheet_is_free_again_on_a_full_evening() -> String:
	return _with(20, func() -> String:
		var st: Dictionary = GameState.elevator_state
		st.merge({ "second_at": "lobby", "front_from": 100, "matched": true, "readings": _books._rows() }, true)
		_at(LOBBY, "card")
		var wrong: String = ElevatorSheet.packed(_books._sheet_with("f1", 930))
		var first: Dictionary = _do(&"elevator_answer", ["sheet", wrong])
		if first.ok or not first.get("cost", false) or st.miss != 1:
			return "The wrong sheet should cost an hour: %s." % first
		GameClock.morning_waits = true
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0 - GameClock.BEFORE_MORNING_DAYS - HOUR / 2.0
		var now: float = GameClock.elapsed_days
		# Somebody reads the floor again and has no bottom for it: the hint is still the paid one.
		st.readings.append(_books._row("f1", "first", 8 * 1440))
		var again: Dictionary = _do(&"elevator_answer", ["sheet", wrong])
		if again.ok or again.has("cost") or again.line != first.line or st.miss != 1 or GameClock.elapsed_days != now:
			return "The same sheet again should be free: %s, not %s." % [again, first]
		st.readings.pop_back()
		for other: Dictionary in [_books._sheet_with("f1", 931), _books._sheet()]:
			var got: Dictionary = _do(&"elevator_answer", ["sheet", ElevatorSheet.packed(other)])
			if got.ok or got.line != GameState.NO_TIME_TONIGHT or st.miss != 1 or st.stage != "ordered":
				return "A full evening gives nothing away: %s." % got
		return ""
	)


func test_the_tape_goes_through_the_wire_and_names_no_line() -> String:
	return _with(20, func() -> String:
		var st: Dictionary = GameState.elevator_state
		st.merge({ "second_at": "lobby", "front_from": 100, "recorder_from": 100, "matched": true }, true)
		GameClock.elapsed_days = 400.5 * MINUTE
		_at("elevator_f1", "port")
		var spots: Dictionary = {}
		for top_at: int in range(200, 260):
			st.readings = [_books._row("f1", "first", top_at)]
			var args: Array = ["f1", top_at, -1]
			var got: Dictionary = _do(&"elevator_tape", args)
			var again: Dictionary = _do(&"elevator_tape", args)
			if not CoopSession.plain_arguments(args) or not got.ok or got != again or got.keys() != ["ok", "line", "tape"] or got.line != "":
				return "The tape says more than its lines: %s." % got
			var near: Array = []
			var parts: PackedStringArray = str(got.tape).split(",")
			for i: int in parts.size():
				if absi(parts[i].split("=")[0].to_int() - top_at) <= ElevatorBottom.TAPE_MAX_GAP:
					near.append(i)
			if near.size() != 1:
				return "At %d one line should fit: %s." % [top_at, got.tape]
			spots[near[0]] = true
		return "" if spots.size() == ElevatorBottom.TAPE_LINES else "The right line is always in the same place: %s." % [spots.keys()]
	)


## Midnight falls inside a farm day, and at 06:00 the next one begins.
func test_readings_pair_across_midnight_and_the_day_change() -> String:
	for turn: Array in [["midnight", 1080], ["06:00", 1440]]:
		var why: String = _with(20, func() -> String:
			var st: Dictionary = GameState.elevator_state
			var edge: int = 6 * 1440 + int(turn[1])
			st.merge({ "second_at": "lobby", "front_from": edge - 300, "matched": true }, true)
			GameClock.elapsed_days = (edge - 1.5) * MINUTE  # In the minute that is 2 before.
			_at(LOBBY, "port")
			if not _do(&"elevator_read", ["second", true]).ok:
				return "Could not read at the bottom."
			for late: int in [2, 4]:
				GameClock.elapsed_days = (edge + late + 0.5) * MINUTE
				st.readings = st.readings.slice(0, 1)
				for place: String in ElevatorCase.FLOORS:
					_at("elevator_" + place, "port")
					if not _do(&"elevator_read", ["first", true]).ok:
						return "Could not read at %s." % place
				var found: Dictionary = ElevatorCase.pair(st.readings, "f5", ElevatorCase.SHEET_MIN)
				_at(LOBBY, "card")
				if late == 4:  # 6 minutes apart.
					if not found.is_empty() or GameState.elevator_five != "" or not _do(&"elevator_answer", ["sheet", ElevatorSheet.packed(_books._sheet())]).line.contains("6 minutes"):
						return "6 minutes apart should be too far."
					continue
				if found.get("apart", -1) != 4 or GameState.elevator_five != "read":
					return "4 minutes apart: %s." % found
				var clocks: Array = [found.bottom, found.top].map(func(row: Dictionary) -> String: return ElevatorPage.when_text(row.at).get_slice(", ", 1))
				if clocks != (["23:58", "00:02"] if turn[1] == 1080 else ["05:58", "06:02"]):
					return "Read at %s." % [clocks]
				var slip: Dictionary = ElevatorCase.sheet_slip(st, _fair_sheet())
				if not slip.is_empty():
					return "A fair sheet slips: %s." % slip
			return ""
		)
		if why != "":
			return "%s: %s" % [turn[0], why]
	return ""


## What a careful player writes: the pair as read, 20 Pa off the second, the strip's Mars side,
## rounded to 10 m by the sheet itself.
func _careful_sheet(page: ElevatorSheetUI) -> Dictionary:
	var out: Dictionary = {}
	for place: String in ElevatorCase.FLOORS:
		var found: Dictionary = ElevatorCase.pair(GameState.elevator_state.readings, place, ElevatorCase.SHEET_MIN)
		page._draft = { "mars": true, "bottom": roundi(ElevatorCase.fair_pa(found.bottom)), "top": roundi(ElevatorCase.fair_pa(found.top)) }
		out[place] = page._strip_m()
	return out


## 5 minutes apart, in either order, at the worst hour and front for each. At the very worst
## scatter a sheet is 100 m off, of the 120 m allowed.
func test_a_careful_sheet_is_always_accepted() -> String:
	return _with(20, func() -> String:
		var page := ElevatorSheetUI.new()
		var why: String = _careful_everywhere(page)
		page._strip.free()
		page.free()
		return why
	)


func _careful_everywhere(page: ElevatorSheetUI) -> String:
	var st: Dictionary = GameState.elevator_state
	var long: int = roundi(ElevatorCase.num("air/front_h") * 60.0)
	var give: float = ElevatorCase.num("air/scatter_pa")
	for too_high: bool in [true, false]:
		for bottom_first: bool in [true, false]:
			# The minute and the front that lead furthest astray on the top floor, with scatter as bad
			# as it can be.
			var low: float = give if too_high else -give
			var from: int = -1
			var front_from: int = -1
			var furthest: float = 0.0
			for minute: int in range(8 * 1440, 9 * 1440, 5):
				for since: int in range(5, long, 10):
					var bottom: float = ElevatorCase.outside_pa("lobby", minute if bottom_first else minute + 5, minute - since) + low
					var top: float = ElevatorCase.outside_pa("f5", minute + 5 if bottom_first else minute, minute - since) - low
					var off: float = (ElevatorCase.height_m(bottom, top) - ElevatorCase.height_of("f5")) * (1.0 if too_high else -1.0)
					if off > furthest:
						furthest = off
						from = minute
						front_from = minute - since
			if from < 0:
				return "Nothing leads astray."
			var bottom_at: int = from if bottom_first else from + 5
			var top_at: int = from + 5 if bottom_first else from
			for place: String in ElevatorCase.FLOORS:
				page._draft = { "mars": true, "bottom": roundi(ElevatorCase.outside_pa("lobby", bottom_at, front_from) + low),
					"top": roundi(ElevatorCase.outside_pa(place, top_at, front_from) - low) }
				if absf(page._strip_m() - ElevatorCase.height_of(place)) > ElevatorCase.GIVE_M:
					return "%s can come to %d m at %d." % [place, page._strip_m(), from]
			# Real readings, through the host, of 12 farms.
			for world_seed: int in range(1, 13):
				GameState.set_world_seed(world_seed)
				GameState.elevator_state.merge({ "stage": "ordered", "readings": [], "matched": true, "sheet": {}, "wrong": {},
					"second_at": "lobby", "front_from": front_from, "miss": 0 }, true)
				st = GameState.elevator_state
				for at: int in [from, from + 5]:
					GameClock.elapsed_days = (at + 0.5) * MINUTE
					var rooms: Array = [LOBBY]
					if at == top_at:
						rooms = ElevatorCase.FLOORS.map(func(place: String) -> String: return "elevator_" + place)
					for room: String in rooms:
						_at(room, "port")
						var got: Dictionary = _do(&"elevator_read", ["second" if room == LOBBY else "first", true])
						if not got.ok:
							return "Could not read in %s: %s." % [room, got]
				var sheet: Dictionary = _careful_sheet(page)
				GameClock.morning_waits = false
				_at(LOBBY, "card")
				var said: Dictionary = _do(&"elevator_answer", ["sheet", ElevatorSheet.packed(sheet)])
				if not said.ok or st.miss != 0:
					return "Farm %d refused %s at %d: %s" % [world_seed, sheet, from, said]
	return ""


func test_the_recorder_and_its_tape_outlive_a_load() -> String:
	return _with(20, func() -> String:
		var st: Dictionary = GameState.elevator_state
		st.merge({ "second_at": "lobby", "front_from": 8700, "matched": true }, true)
		GameClock.elapsed_days = 8900.5 * MINUTE
		_at(LOBBY, "port")
		if not _do(&"elevator_leave", ["record", "lobby"]).ok:
			return "Could not start the recorder."
		GameClock.elapsed_days = 8932.5 * MINUTE
		_at("elevator_f2", "port")
		if not _do(&"elevator_read", ["first", true]).ok:
			return "Could not read."
		GameClock.elapsed_days = 8960.5 * MINUTE
		var before: Dictionary = _do(&"elevator_tape", ["f2", 8932, -1])
		var why: String = _quests._load(GameState.farm_to_dict())
		if why != "":
			return why
		ElevatorCase.mend(GameState)
		st = GameState.elevator_state
		if st.recorder_from != 8900 or st.second_at != "lobby":
			return "The recorder stopped with the load: %d, '%s'." % [st.recorder_from, st.second_at]
		CoopWalkers.forget()
		_at("elevator_f2", "port")
		var after: Dictionary = _do(&"elevator_tape", ["f2", 8932, -1])
		if not before.ok or after != before:
			return "Another tape after the load: %s, not %s." % [after, before]
		var got: Dictionary = _do(&"elevator_tape", ["f2", 8932, 8930])
		if not got.ok or got.row.at != 8930 or not str(after.tape).split(",").has("8930=%d" % got.row.pa):
			return "The line from before the save: %s of %s." % [got, after.tape]
		return "" if ElevatorCase.pair(st.readings, "f2", ElevatorCase.SHEET_MIN).get("apart", -1) == 2 else "It should pair with the reading upstairs."
	)
