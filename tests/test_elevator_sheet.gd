extends RefCounted
## Slice 533: the strip's sums, reading the air and answering at the card, through the real
## commands. The pages are in test_elevator_ui, two players in test_elevator_coop.

const Books: GDScript = preload("res://tests/test_elevator_case.gd")
const Car: GDScript = preload("res://tests/test_elevator_car.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const CAR: String = ElevatorRooms.CAR_ID
const LOBBY: String = ElevatorRooms.LOBBY_ID
const MINUTE: float = 1.0 / 1440.0
const HOUR: float = 1.0 / 24.0
const NOON: int = Books.NOON
const DAY: int = Books.DAY

var _books: Books = Books.new()
var _car: Car = Car.new()


func _with(check: Callable) -> String:
	return _car._with_farm(func() -> Variant:
		GameState.set_world_seed(533)
		return check.call())


func _at(room: String, station: String) -> void:
	_car._stand(room, ElevatorRooms.CELLS[room][station])


func _read(meter: Variant = "first", port: bool = true) -> Dictionary:
	return FarmCommands.execute(HOST, &"elevator_read", [meter, port])


func _answer(what: String, values: Variant) -> Dictionary:
	return FarmCommands.execute(HOST, &"elevator_answer", [what, ElevatorSheet.packed(values)])


## Book and clock as text, to see that something was free.
func _all() -> String:
	return var_to_str([GameState.elevator_state, GameClock.elapsed_days])


func test_strip_values_on_both_sides() -> String:
	var shares: Array[float] = [0.930, 0.843, 0.791, 0.717, 0.657]
	var mars: Array[int] = [806, 1896, 2602, 3693, 4663]
	var earth: Array[int] = [610, 1435, 1969, 2795, 3529]
	for i: int in shares.size():
		var top: float = 1000.0 * shares[i]
		if roundi(ElevatorCase.height_m(1000.0, top, ElevatorCase.SCALE_M)) != mars[i]:
			return "Mars strip sum %d was %d." % [i, roundi(ElevatorCase.height_m(1000.0, top, ElevatorCase.SCALE_M))]
		if roundi(ElevatorCase.height_m(1000.0, top, ElevatorCase.EARTH_M)) != earth[i]:
			return "Earth strip sum %d was %d." % [i, roundi(ElevatorCase.height_m(1000.0, top, ElevatorCase.EARTH_M))]
	return ""


func test_a_reading_is_the_air_of_that_place_and_minute() -> String:
	return _with(func() -> String:
		for case: Array in [[LOBBY, "lobby", true], ["elevator_f1", "f1", true], ["elevator_f1", "f1", false], ["elevator_f5", "f5", true]]:
			_at(case[0], "port" if case[2] else "gauge")
			var minute: int = floori(GameClock.elapsed_days / MINUTE + 0.001)
			var now: float = GameClock.elapsed_days
			var got: Dictionary = _read("first", case[2])
			var pa: int = ElevatorCase.read_pa(533, case[1], "first", case[2], minute, -1)
			var row: Dictionary = { "place": case[1], "meter": "first", "port": case[2], "pa": pa, "at": minute, "by": HOST }
			if not got.ok or got.row != row or GameState.elevator_state.readings[-1] != row:
				return "%s gave %s, not %s." % [case, got, row]
			if GameClock.elapsed_days != now or (pa > 60000) == case[2]:
				return "A reading is free, and rooms have thick air: %s." % row
			GameClock.elapsed_days += 3.0 * MINUTE
		return "" if ElevatorCase.problem(GameState.elevator_state) == "" else ElevatorCase.problem(GameState.elevator_state)
	)


func test_refused_readings_are_free() -> String:
	return _with(func() -> String:
		var state: Dictionary = GameState.elevator_state
		var problems: Array[String] = []
		var refuse: Callable = func(name: String, words: String, meter: String = "first", port: bool = true) -> void:
			var before: String = _all()
			var got: Dictionary = _read(meter, port)
			if got.ok or got.line != words or words == "" or _all() != before:
				problems.append("%s: %s, expected '%s'" % [name, got, words])
		CoopWalkers.leave_area(HOST)
		refuse.call("hub", ElevatorSheet.line("wrong_room"))
		_at("elevator_f1", "call")
		refuse.call("too far from the port", ElevatorSheet.line("near_port"))
		_at("elevator_f1", "port")
		refuse.call("too far from the gauge", ElevatorSheet.line("near_gauge"), "first", false)
		refuse.call("second", ElevatorSheet.line("second"), "second")
		refuse.call("unknown meter", ElevatorSheet.line("no_meter"), "third")
		refuse.call("huge meter", ElevatorSheet.line("no_meter"), "x".repeat(100000))
		for early: String in ["", "called"]:
			state.stage = early
			refuse.call("stage '%s'" % early, ElevatorRoom.say("port"))
		state.stage = "running"
		for room: String in [LOBBY, CAR]:
			_at(room, "port")
			refuse.call("gauge in " + room, ElevatorSheet.line("no_gauge"), "first", false)
		state.car = { "from": "lobby", "to": "f3", "left": GameClock.elapsed_days }
		refuse.call("moving", ElevatorCar.line("moving"))
		_at("elevator_top", "port")
		refuse.call("top", ElevatorSheet.line("top"))
		return "; ".join(PackedStringArray(problems))
	)


func test_the_car_reads_where_it_stands() -> String:
	return _with(func() -> String:
		_at(CAR, "port")
		var ride: float = ElevatorCase.ride_days("lobby", "f3")
		GameState.elevator_state.car = { "from": "lobby", "to": "f3", "left": GameClock.elapsed_days }
		GameClock.elapsed_days += ride * 0.99
		if _read().ok or not GameState.elevator_state.readings.is_empty():
			return "The car was still moving."
		GameClock.elapsed_days += ride * 0.02
		var got: Dictionary = _read()
		return "" if got.ok and got.row.place == "f3" else "In the car at f3: %s." % got
	)


func test_one_row_a_minute_whoever_reads() -> String:
	return _with(func() -> String:
		_at("elevator_f1", "port")
		GameClock.elapsed_days = 6.0 + 100.25 * MINUTE
		var signals: Array[int] = [0]
		var count: Callable = func() -> void: signals[0] += 1
		GameState.elevator_changed.connect(count)
		var one: Dictionary = _read()
		GameClock.elapsed_days += 0.5 * MINUTE
		var two: Dictionary = _read()
		# The other player's name is on neither the row nor the number.
		GameState.elevator_state.readings[0].by = "player_2"
		var three: Dictionary = _read()
		GameClock.elapsed_days += 0.5 * MINUTE
		var next: Dictionary = _read()
		GameState.elevator_changed.disconnect(count)
		if not two.ok or two.row.pa != one.row.pa or three.row.pa != one.row.pa or three.row.by != "player_2":
			return "One minute, one number: %s, %s, %s." % [one, two, three]
		if GameState.elevator_state.readings.size() != 2 or next.row.at != one.row.at + 1 or signals[0] != 2:
			return "Two minutes are two rows and two signals: %s, %d." % [GameState.elevator_state.readings, signals[0]]
		return ""
	)


func test_forty_five_readings_leave_forty_and_every_pair() -> String:
	return _with(func() -> String:
		for place: String in ElevatorCase.UPWARD:
			_at("elevator_" + place, "port")
			_read()
			GameClock.elapsed_days += 2.0 * MINUTE
			_at(LOBBY, "port")
			_read()
			GameClock.elapsed_days += 90.0 * MINUTE
		var before: Dictionary = {}
		for place: String in ElevatorCase.FLOORS:
			before[place] = ElevatorCase.pair(GameState.elevator_state.readings, place, 5)
		_at("elevator_f1", "gauge")
		for i: int in 35:
			GameClock.elapsed_days += MINUTE
			if not _read("first", false).ok:
				return "Reading %d was refused." % i
		if GameState.elevator_state.readings.size() != 40:
			return "There are %d rows." % GameState.elevator_state.readings.size()
		for place: String in ElevatorCase.FLOORS:
			if before[place].is_empty() or before[place] != ElevatorCase.pair(GameState.elevator_state.readings, place, 5):
				return "The pair of %s was lost." % place
		return ""
	)


func test_what_is_handed_out_is_a_copy() -> String:
	return _with(func() -> String:
		_at("elevator_f1", "port")
		var first: Dictionary = _read()
		_at(LOBBY, "port")
		_read()
		var before: String = _all()
		_at("elevator_f1", "port")
		var again: Dictionary = _read()
		var pair: Dictionary = ElevatorSheetUI.pair_now("f1")
		for row: Dictionary in [first.row, again.row, pair.top, pair.bottom] + ElevatorPortUI.newest(GameState.elevator_state.readings):
			row.pa = 1
			row.place = "top"
		if _all() != before:
			return "Changing a copy changed the book."
		GameState.elevator_state.readings.clear()
		GameState.elevator_state.readings.append_array(_books._rows())
		GameState.elevator_state.stage = "ordered"
		GameState.elevator_state.matched = true
		var sheet: Dictionary = _books._sheet()
		_at(LOBBY, "card")
		if not _answer("sheet", sheet).ok:
			return "The sheet should be right."
		sheet.f1 = 5
		return "" if GameState.elevator_state.sheet.f1 == 800 else "The filed sheet is the caller's own."
	)


func test_the_right_order_is_free_and_moves_the_stage() -> String:
	return _with(func() -> String:
		var state: Dictionary = GameState.elevator_state
		state.readings.append_array(_books._rows("first", "first", 60))
		_at(LOBBY, "card")
		var now: float = GameClock.elapsed_days
		var got: Dictionary = _answer("order", ["f1", "f3", "f2", "f4", "f5"])
		if not got.ok or got.line == "" or state.stage != "ordered" or state.miss != 0 or GameClock.elapsed_days != now:
			return "The right order: %s, %s." % [got, state.stage]
		var before: String = _all()
		got = _answer("order", ["f2", "f3", "f1", "f4", "f5"])
		return "" if not got.ok and got.line == ElevatorSheet.line("filed") and _all() == before else "It is filed already: %s." % got
	)


func test_a_wrong_order_costs_an_hour_and_a_miss_once() -> String:
	return _with(func() -> String:
		var state: Dictionary = GameState.elevator_state
		state.readings.append_array(_books._rows("first", "first"))
		_at(LOBBY, "card")
		var now: float = GameClock.elapsed_days
		# The signal comes while the clock still shows the old hour, with the miss written.
		var seen: Array = []
		var watch: Callable = func() -> void: seen.append([state.miss, GameClock.elapsed_days])
		GameState.elevator_changed.connect(watch)
		var got: Dictionary = _answer("order", ["f1", "f2", "f3", "f4", "f5"])
		GameState.elevator_changed.disconnect(watch)
		if got.ok or not got.get("cost", false) or got.line != "Floor 2 is on the wrong hook, dear. The thinner the air, the higher the floor.":
			return "The wrong order said %s." % got
		if state.miss != 1 or state.stage != "running" or not is_equal_approx(GameClock.elapsed_days, now + HOUR) or seen != [[1, now]]:
			return "One miss and one hour: %s, %s h, %s." % [state.miss, (GameClock.elapsed_days - now) * 24.0, seen]
		state.miss = ElevatorCase.MAX_MISS
		_answer("order", ["f1", "f2", "f3", "f4", "f5"])
		return "" if state.miss == ElevatorCase.MAX_MISS and ElevatorCase.problem(state) == "" else "The count ran out of its range."
	)


func test_slips_in_how_it_was_read_are_free() -> String:
	return _with(func() -> String:
		var state: Dictionary = GameState.elevator_state
		_at(LOBBY, "card")
		var full: Array = _books._rows("first", "first")
		var room: Array = full.duplicate(true)
		room[0] = _books._row("f1", "first", NOON, false)
		for case: Array in [
			["order", full.slice(2), "Floor 1 isn't finished."], ["order", [], "Floor 1 isn't finished."],
			["order", room, "Use the tap by the door."], ["order", _books._rows("first", "first", 61), "61 minutes apart"],
			["sheet", full.slice(2), "Floor 1 isn't finished."], ["sheet", room, "Use the tap by the door."],
			["sheet", _books._rows("first", "first", 6), "6 minutes apart"], ["unmatched", full, "Put the two barometers side by side first"],
		]:
			state.stage = "running" if case[0] == "order" else "ordered"
			state.matched = case[0] == "sheet"
			state.readings = case[1].duplicate(true)
			var before: String = _all()
			# Right or wrong makes no difference before it was read well.
			for right: bool in [true, false]:
				var got: Dictionary = _answer("order", ["f1", "f3", "f2", "f4", "f5"] if right else ["f5", "f3", "f2", "f4", "f1"]) if case[0] == "order" \
					else _answer("sheet", _books._sheet() if right else { "f1": 1, "f2": 1, "f3": 1, "f4": 1, "f5": 1 })
				if got.ok or got.has("cost") or not got.line.contains(case[2]) or _all() != before:
					return "%s said %s." % [case[2], got]
		return ""
	)


func test_a_full_evening_gives_nothing_away() -> String:
	return _with(func() -> String:
		var state: Dictionary = GameState.elevator_state
		state.readings.append_array(_books._rows())
		state.matched = true
		_at(LOBBY, "card")
		GameClock.elapsed_days = 8.0 - 0.5 * HOUR
		for case: Array in [["order", ["f1", "f3", "f2", "f4", "f5"], ["f5", "f3", "f2", "f4", "f1"]],
				["sheet", _books._sheet(), { "f1": 1, "f2": 1, "f3": 1, "f4": 1, "f5": 1 }]]:
			state.stage = "running" if case[0] == "order" else "ordered"
			var before: String = _all()
			for values: Variant in [case[1], case[2]]:
				var got: Dictionary = _answer(case[0], values)
				if got != { "ok": false, "line": GameState.NO_TIME_TONIGHT } or _all() != before:
					return "Late in the evening %s gave %s." % [values, got]
			# A malformed one is still told what is wrong with it.
			if _answer(case[0], []).line != ElevatorSheet.line("bad_" + case[0]):
				return "Free refusals come before the evening."
		return ""
	)


func _ready_for_the_sheet(front: bool = false) -> void:
	var state: Dictionary = GameState.elevator_state
	state.stage = "ordered"
	state.matched = true
	state.miss = 0
	state.sheet = {}
	state.readings = _books._rows()
	state.front_from = 5 * DAY if front else -1
	_at(LOBBY, "card")


func test_the_right_sheet_is_filed_and_survives_a_save() -> String:
	return _with(func() -> String:
		for front: bool in [false, true]:
			_ready_for_the_sheet(front)
			if ElevatorCase.problem(GameState.elevator_state) != "":
				return "The test's own book is bad: " + ElevatorCase.problem(GameState.elevator_state)
			var now: float = GameClock.elapsed_days
			# Any key order, and 120 m off is right.
			var got: Dictionary = _answer("sheet", { "f5": 4540, "f4": 3820, "f3": 1900, "f2": 2600, "f1": 800 })
			var state: Dictionary = GameState.elevator_state
			if not got.ok or state.stage != "measured" or state.miss != 0 or GameClock.elapsed_days != now or state.front_from != -1:
				return "The right sheet (front %s): %s, %s." % [front, got, state]
			if state.sheet != { "f1": 800, "f2": 2600, "f3": 1900, "f4": 3820, "f5": 4540 } or ElevatorCase.problem(state) != "":
				return "The book after it: %s %s." % [state.sheet, ElevatorCase.problem(state)]
			var kept: Dictionary = state.duplicate(true)
			var why: String = SaveGame.restore(str_to_var(var_to_str(SaveGame.snapshot())))
			if why != "" or GameState.elevator_state != kept:
				return "The save: %s." % why
		return ""
	)


## Heights from the wrong sum, by hand, for noon of each floor's day.
func _wrong_sheet(sum: Callable) -> Dictionary:
	var out: Dictionary = {}
	for i: int in Books.RIGHT_ORDER.size():
		var minute: int = NOON + i * DAY
		out[Books.RIGHT_ORDER[i]] = roundi(sum.call(_books._pa("lobby", minute), _books._pa(Books.RIGHT_ORDER[i], minute)))
	return out


func test_each_wrong_sum_gets_its_own_hint() -> String:
	return _with(func() -> String:
		var off: Dictionary = _books._sheet()
		off.f1 = 930
		var low: Dictionary = _books._sheet()
		low.f3 = 1770
		for case: Array in [
			[_wrong_sheet(func(b: float, t: float) -> float: return 8400.0 * log(b / t)), "You used the Earth side of the strip."],
			[_wrong_sheet(func(b: float, t: float) -> float: return (1.0 - t / b) / 0.09 * 1000.0), "You took nine percent of what you started with"],
			[_wrong_sheet(func(b: float, t: float) -> float: return (b / t - 1.0) / 0.09 * 1000.0), "That floor has never been so high."],
			[_wrong_sheet(func(b: float, t: float) -> float: return 11100.0 * log((b + 40.0) / t)), "The second barometer reads high, so take the difference off. You added it on."],
			[off, "Floor 1 is "], [low, "Floor 3 is "],
		]:
			_ready_for_the_sheet()
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
			var got: Dictionary = _answer("sheet", case[0])
			if got.ok or not got.line.begins_with(case[1]) or not got.get("cost", false):
				return "%s said %s, not '%s'." % [case[0], got, case[1]]
			if GameState.elevator_state.miss != 1 or GameState.elevator_state.stage != "ordered" or not GameState.elevator_state.sheet.is_empty():
				return "A wrong sheet should count once and write nothing."
			if not is_equal_approx(GameClock.elapsed_days, GameClock.elapsed_at_hour(7, 8.0) + HOUR):
				return "A wrong sheet costs an hour."
		return ""
	)


func test_answers_only_at_the_card() -> String:
	return _with(func() -> String:
		GameState.elevator_state.readings.append_array(_books._rows())
		for spot: Array in [[LOBBY, "tubes"], ["elevator_f1", "port"], [CAR, "port"]]:
			_at(spot[0], spot[1])
			var before: String = _all()
			var got: Dictionary = _answer("order", ["f5", "f3", "f2", "f4", "f1"])
			if got.ok or got.line != ElevatorSheet.line("card_only") or _all() != before:
				return "At %s: %s." % [spot, got]
		_at(LOBBY, "card")
		# Quest 5 is taken, so "left", "why" and "stop" say what comes before them.
		GameState.quest_state[ElevatorMissing.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [HOST], "done": -1 }
		var before: String = _all()
		var tenants: String = ElevatorMissing.line("first_tenants")
		for case: Array in [["sheet", ElevatorSheet.line("order_first")], ["swap", ElevatorSheet.line("not_yet")],
				["left", tenants], ["why", tenants], ["stop", tenants], ["", ElevatorSheet.line("no_answer")]]:
			var got: Dictionary = _answer(case[0], _books._sheet())
			if got.ok or got.line != case[1] or got.line == "" or _all() != before:
				return "%s said %s." % [case, got]
		return ""
	)


const BAD_TEXTS: Array[String] = ["", ",", ",,,,", "=", "f1,f3,f2,f4", "f1,f1,f2,f4,f5", "f1,f3,f2,f4,f5,", "f1, f3,f2,f4,f5", "f1,f3,f2,f4,top",
	"f1=800,f2=2600,f3=1900,f4=3700", "f1=800,f2=2600,f3=1900,f4=3700,f5=", "f1=800,f2=2600,f3=1900,f4=3700,f5=-1", "f1=800,f2=2600,f3=1900,f4=3700,f5=99999",
	"f1=800,f2=2600,f3=1900,f4=3700,f5=4e3", "f1=800,f1=800,f3=1900,f4=3700,f5=4660", "f1=800,f2=2600,f3=1900,f4=3700,top=1", "f1=8=0,f2=1,f3=1,f4=1,f5=1"]


func test_answers_are_packed_small_enough_for_the_session() -> String:
	var highest: Dictionary = { "f1": 9999, "f2": 9999, "f3": 9999, "f4": 9999, "f5": 9999 }
	for values: Variant in [["f1", "f3", "f2", "f4", "f5"], _books._sheet(), { "f1": 0, "f2": 0, "f3": 0, "f4": 0, "f5": 0 }, highest]:
		var text: String = ElevatorSheet.packed(values)
		if ElevatorSheet.unpacked(text) != values or not CoopSession.plain_arguments(["order", text]):
			return "%s became '%s'." % [values, text]
	return ""


static func bad_values() -> Array:
	var nested: Array = [[["f1"]], ["f2"], "f3", "f4", "f5"]
	var huge: Dictionary = {}
	for i: int in 5000:
		huge["f%d" % i] = i
	var out: Array = [null, "top", 3, 3.5, NAN, INF, true, [], {}, nested, huge, Vector2.ONE, &"f1",
		["f1", "f3", "f2", "f4"], ["f1", "f1", "f2", "f4", "f5"], ["f1", "f3", "f2", "f4", "top"], ["f1", "f3", "f2", "f4", "f5", "f5"],
		["f1", "f3", "f2", "f4", 5], ["f1", "f3", "f2", "f4", NAN], ["f1", "f3", "f2", "f4", null], ["f1", "f3", "f2", "f4", { "f5": 1 }]]
	for value: Variant in [4660.0, NAN, "4660", null, [4660], { "f5": 1 }, true, -1, 10000, 9223372036854775807]:
		out.append({ "f1": 800, "f2": 2600, "f3": 1900, "f4": 3700, "f5": value })
	out.append({ "f1": 800, "f2": 2600, "f3": 1900, "f4": 3700 })
	out.append({ "f1": 800, "f2": 2600, "f3": 1900, "f4": 3700, "top": 4660 })
	out.append({ "f1": 800, "f2": 2600, "f3": 1900, "f4": 3700, 5: 4660 })
	out.append({ "f1": 800, "f2": 2600, "f3": 1900, "f4": 3700, "f5": 4660, "top": 5000 })
	return out


func test_malformed_answers_are_free() -> String:
	return _with(func() -> String:
		var state: Dictionary = GameState.elevator_state
		state.readings.append_array(_books._rows())
		state.matched = true
		_at(LOBBY, "card")
		for what: String in ["order", "sheet"]:
			state.stage = "running" if what == "order" else "ordered"
			var before: String = _all()
			for value: Variant in bad_values() + BAD_TEXTS + ["f1,".repeat(100000)]:
				var got: Variant = FarmCommands.execute(HOST, &"elevator_answer", [what, value])
				if not value is String:
					# The command takes a text only, and the rules know a bad list or sheet as well.
					if not got is Dictionary or got.get("ok", true) or _all() != before or ElevatorSheet.order_ok(value) or ElevatorSheet.sheet_ok(value):
						return "%s with %s said %s." % [what, str(value).left(80), got]
				elif got != { "ok": false, "line": ElevatorSheet.line("bad_" + what) } or _all() != before:
					return "%s with %s said %s." % [what, str(value).left(80), got]
		return ""
	)


## One player alone: up, a reading in the car, down the stairs, a reading in the lobby.
func test_alone_every_floor_is_paired_in_time() -> String:
	return _with(func() -> String:
		for hour: float in [7.0, 16.0]:
			for farm_seed: int in Books.SEEDS:
				GameState.set_world_seed(farm_seed)
				GameState.elevator_state = _books._state("running")
				GameState.elevator_state.readings.clear()
				GameClock.elapsed_days = GameClock.elapsed_at_hour(7, hour)
				for place: String in ElevatorCase.FLOORS:
					_at(LOBBY, "gate")
					if GameState.elevator_state.car.to != "lobby":
						if not FarmCommands.execute(HOST, &"elevator_call", ["lobby"]).ok:
							return "The car would not come down from before %s." % place
						GameClock.advance(ElevatorCase.ride_days(GameState.elevator_state.car.from, "lobby") + 0.01 * MINUTE)
					_at(CAR, "lever")
					if not FarmCommands.execute(HOST, &"elevator_go", [place]).ok:
						return "The car would not go to %s." % place
					GameClock.advance(ElevatorCase.ride_days("lobby", place) + 0.01 * MINUTE)
					_at(CAR, "port")
					var up: Dictionary = _read()
					_at(LOBBY, "port")
					var down: Dictionary = _read()
					if not up.ok or up.row.place != place or not down.ok:
						return "At %s: %s, %s." % [place, up, down]
				var shares: Dictionary[String, float] = {}
				for place: String in ElevatorCase.FLOORS:
					var pair: Dictionary = ElevatorCase.pair(GameState.elevator_state.readings, place, 60)
					if pair.is_empty():
						return "From %s:00 the pair of %s is too far apart." % [hour, place]
					shares[place] = float(pair.top.pa) / pair.bottom.pa
				var order: Array = ElevatorCase.FLOORS.duplicate()
				order.sort_custom(func(a: String, b: String) -> bool: return shares[a] > shares[b])
				if order != ["f1", "f3", "f2", "f4", "f5"]:
					return "From %s:00 the strip gave %s: %s." % [hour, order, shares]
				_at(LOBBY, "card")
				if not _answer("order", order).ok:
					return "That order should be right."
		return ""
	)
