extends RefCounted
## Slice 530: the rules under the Slowest Elevator. The air and its barometers, right and wrong
## answers, the car, the saved state. Expected values come from the formulas written out here.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")

const HEIGHTS: Dictionary[String, int] = { "lobby": 0, "f1": 800, "f2": 2600, "f3": 1900, "f4": 3700, "f5": 4660, "top": 5000 }
const RIGHT_ORDER: Array = ["f1", "f3", "f2", "f4", "f5"]
const STAGES: Array[String] = ["", "called", "running", "ordered", "measured", "agreed", "counted", "top"]
const ALL_KEYS: Array[String] = ["stage", "car", "weights", "readings", "matched", "second_at", "recorder_from", "sheet",
	"told", "swap", "molt_day", "seen", "miss", "front_from", "plates", "stops", "wrong", "up", "swap_wrong", "rested",
	"left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"]
## What the books of slices 538a, 537, 536b, 536a, 535 to 543, 534 and 530 to 533 don't have yet.
const MISSING: Array = ["left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"]
const NEWER: Array[Array] = [["seeds"],
	["tea_day", "seeds"],
	["left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"],
	["rested", "left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"],
	["rested", "up", "swap_wrong", "left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"],
	["rested", "up", "swap_wrong", "wrong", "left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"],
	["rested", "up", "swap_wrong", "wrong", "stops", "left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"]]
const NOON: int = 360  # Minutes after 06:00.
const DAY: int = 1440
const SEEDS: Array[int] = [1, 530, 987654321]
const ERASED: String = "<erased>"


# --- The sums, written out once more --------------------------------------------

func _tide(minute: int) -> float:
	var hour: float = 6.0 + minute / 60.0
	return 0.045 * cos(TAU * (hour - 6.0) / 24.0) + 0.012 * cos(2.0 * TAU * (hour - 8.0) / 24.0)


func _front(minute: int, from: int) -> float:
	if from < 0 or minute < from:
		return 0.0
	var h: float = ((minute - from) % 480) / 60.0
	return 0.015 * (h if h <= 4.0 else 8.0 - h)


func _pa(place: String, minute: int, from: int = -1) -> float:
	return 900.0 * (1.0 + _tide(minute) - _front(minute, from)) * exp(-HEIGHTS[place] / 11100.0)


func _up(bottom: float, top: float) -> float:
	return 11100.0 * log(bottom / top)


## A row as an outside tap shows it, but without the scatter.
func _row(place: String, meter: String, at: int, port: bool = true, more_pa: int = 0) -> Dictionary:
	var true_pa: float = _pa(place, at) if port else 70000.0
	return { "place": place, "meter": meter, "port": port, "pa": roundi(true_pa) + (20 if meter == "second" else 0) + more_pa, "at": at, "by": "p1" }


## A noon for each floor: read there with `top` and `late` minutes later in the lobby with `bottom`.
func _rows(top: String = "first", bottom: String = "second", late: int = 0) -> Array:
	var rows: Array = []
	for i: int in RIGHT_ORDER.size():
		rows.append(_row(RIGHT_ORDER[i], top, NOON + i * DAY))
		rows.append(_row("lobby", bottom, NOON + i * DAY + late))
	return rows


func _sheet() -> Dictionary:
	return { "f1": 800, "f2": 2600, "f3": 1900, "f4": 3700, "f5": 4660 }


func _sheet_with(place: String, value: Variant) -> Dictionary:
	var out: Dictionary = _sheet()
	out[place] = value
	return out


func _got(what: String, got: Variant, want: Variant) -> String:
	return "" if typeof(got) == typeof(want) and got == want else "%s: got %s, not %s." % [what, got, want]


func _about(what: String, got: float, want: float, give: float) -> String:
	return "" if absf(got - want) <= give else "%s: got %s, not %s." % [what, got, want]


func _first(problems: Array) -> String:
	for problem: String in problems:
		if problem != "":
			return problem
	return ""


# --- The air --------------------------------------------------------------------

func test_nominal_pressures_and_the_tide() -> String:
	var nominal: Dictionary[String, float] = { "lobby": 900.0, "f1": 837.0, "f2": 712.0, "f3": 758.0, "f4": 645.0, "f5": 591.0, "top": 574.0 }
	var problems: Array = []
	for place: String in nominal:
		var still: float = ElevatorCase.outside_pa(place, NOON, -1) / (1.0 + ElevatorCase.tide(12.0))
		problems.append(_about("Nominal pressure at " + place, still, nominal[place], 1.0))
		problems.append(_about("Height of " + place, ElevatorCase.height_of(place), HEIGHTS[place], 0.001))
	problems.append(_about("Tide at 07:00", ElevatorCase.tide(7.0), 0.054, 0.0005))
	problems.append(_about("Tide at 16:00", ElevatorCase.tide(16.0), -0.045, 0.0005))
	for hour: int in 24:
		if ElevatorCase.tide(hour) > ElevatorCase.tide(7.0) or ElevatorCase.tide(hour) < ElevatorCase.tide(16.0):
			problems.append("The tide is not highest at 07:00 and lowest at 16:00, but at %d:00." % hour)
	for quarter: int in 96:
		problems.append(_about("Tide after %d min" % (quarter * 15), ElevatorCase.tide(ElevatorCase.hour_of(quarter * 15)), _tide(quarter * 15), 1.0e-9))
	problems.append(_about("Hour of minute 0", ElevatorCase.hour_of(0), 6.0, 1.0e-9))
	problems.append(_about("Hour of 02:00", ElevatorCase.hour_of(DAY * 3 + 20 * 60), 2.0, 1.0e-9))
	return _first(problems)


func test_minutes_from_days() -> String:
	for minute: int in range(0, 200000, 77):
		if ElevatorCase.minute_at(minute / 1440.0) != minute:
			return "Minute %d came out as %d." % [minute, ElevatorCase.minute_at(minute / 1440.0)]
	return _got("Half a minute on", ElevatorCase.minute_at(10.5 / 1440.0), 10)


func test_front_goes_down_and_up() -> String:
	var problems: Array = []
	var by_hour: Dictionary[int, float] = { 0: 0.0, 2: 0.03, 4: 0.06, 6: 0.03, 8: 0.0, 12: 0.06, 16: 0.0 }
	for hour: int in by_hour:
		problems.append(_about("Front after %d h" % hour, ElevatorCase.front(100 + hour * 60, 100), by_hour[hour], 1.0e-9))
	problems.append(_about("Front before it began", ElevatorCase.front(99, 100), 0.0, 0.0))
	problems.append(_about("No front", ElevatorCase.front(240, -1), 0.0, 0.0))
	return _first(problems)


func test_one_minute_gives_the_true_height() -> String:
	for from: int in [-1, 0, 500]:
		for quarter: int in 96:
			var minute: int = quarter * 15
			for place: String in HEIGHTS:
				var top: float = ElevatorCase.outside_pa(place, minute, from)
				if absf(top - _pa(place, minute, from)) > 0.001:
					return "%s at minute %d has %s Pa outside, not %s." % [place, minute, top, _pa(place, minute, from)]
				var height: float = ElevatorCase.height_m(ElevatorCase.outside_pa("lobby", minute, from), top)
				if absf(height - HEIGHTS[place]) > 0.001:
					return "%s at minute %d (front %d) comes out at %s m." % [place, minute, from, height]
	return ""


func test_readings_are_close_and_steady() -> String:
	for world_seed: int in SEEDS:
		for place: String in HEIGHTS:
			for from: int in [-1, 30]:
				var shown: Dictionary = {}
				var rooms: Dictionary = {}
				for minute: int in range(600, 661):
					for meter: String in ["first", "second"]:
						var extra: float = 20.0 if meter == "second" else 0.0
						var pa: int = ElevatorCase.read_pa(world_seed, place, meter, true, minute, from)
						var room: int = ElevatorCase.read_pa(world_seed, place, meter, false, minute, from)
						if pa != ElevatorCase.read_pa(world_seed, place, meter, true, minute, from):
							return "Two looks in one minute differ."
						if absf(pa - extra - _pa(place, minute, from)) > 2.0 or absf(room - extra - 70000.0) > 2.0:
							return "The %s barometer at %s shows %d Pa outside and %d in the room." % [meter, place, pa, room]
						# Against the true value, so that the tide alone can't make them differ.
						shown[pa - roundi(_pa(place, minute, from) + extra)] = true
						rooms[room - roundi(extra)] = true
				if shown.size() < 2 or rooms.size() < 2:
					return "Every reading at %s in an hour has the same scatter." % place
	return ""


func test_real_pairs_give_the_height_and_rooms_none() -> String:
	for world_seed: int in SEEDS:
		for quarter: int in 96:
			var minute: int = quarter * 15
			for from: int in [-1, 0]:
				for place: String in HEIGHTS:
					var rows: Array[Dictionary] = []
					for spec: Array in [["lobby", "second", true], [place, "first", true], ["lobby", "second", false], [place, "first", false]]:
						rows.append({ "meter": spec[1], "pa": ElevatorCase.read_pa(world_seed, spec[0], spec[1], spec[2], minute, from) })
					var height: float = ElevatorCase.height_m(ElevatorCase.fair_pa(rows[0]), ElevatorCase.fair_pa(rows[1]))
					if absf(height - HEIGHTS[place]) > 120.0:
						return "A fair pair for %s gives %s m." % [place, height]
					# 2 Pa off at both ends, of 70 000.
					var room: float = ElevatorCase.height_m(ElevatorCase.fair_pa(rows[2]), ElevatorCase.fair_pa(rows[3]))
					if absf(room) > 11100.0 * 4.0 / 69990.0:
						return "The rooms give %s m for %s." % [room, place]
	return ""


func test_late_readings_go_this_wrong() -> String:
	var problems: Array = []
	var calm: Dictionary[int, float] = { 5: 16.0, 30: 98.0, 60: 195.0, 120: 384.0 }
	for late: int in calm:
		var worst: float = 0.0
		for quarter: int in 96:
			var got: float = ElevatorCase.height_m(ElevatorCase.outside_pa("lobby", quarter * 15 + late, -1), ElevatorCase.outside_pa("f4", quarter * 15, -1))
			worst = maxf(worst, absf(got - 3700.0))
		problems.append(_about("Worst for %d min" % late, worst, calm[late], 1.0))
	var stormy: Dictionary[int, float] = { 5: 30.0, 60: 364.0 }
	for late: int in stormy:
		var worst: float = 0.0
		for quarter: int in 96:
			var began: int = quarter * 15
			var got: float = ElevatorCase.height_m(ElevatorCase.outside_pa("lobby", began, began), ElevatorCase.outside_pa("f4", began + late, began))
			worst = maxf(worst, absf(got - 3700.0))
		problems.append(_about("Worst for %d min with a front" % late, worst, stormy[late], 1.0))
	return _first(problems)


func test_single_readings_and_wrong_sums() -> String:
	var bottom: float = ElevatorCase.outside_pa("lobby", NOON, -1)
	var f2: float = ElevatorCase.outside_pa("f2", NOON, -1)
	var below: float = ElevatorCase.height_m(bottom + 20.0, f2)
	var above: float = ElevatorCase.height_m(bottom, f2 + 20.0)
	return _first([
		_about("f2 at 07:00 against 900", ElevatorCase.height_m(900.0, ElevatorCase.outside_pa("f2", 60, -1)), 2018.0, 1.0),
		_about("f3 at 16:00 against 900", ElevatorCase.height_m(900.0, ElevatorCase.outside_pa("f3", 600, -1)), 2411.0, 1.0),
		_about("Second below", below, 2845.0, 1.0),
		_about("Second on top", above, 2291.0, 1.0),
		_about("The middle", (below + above) / 2.0, 2568.0, 1.0),
		_about("Earth's side, f4", ElevatorCase.height_m(bottom, ElevatorCase.outside_pa("f4", NOON, -1), ElevatorCase.EARTH_M), 2800.0, 1.0),
		_about("Earth's side, f5", ElevatorCase.height_m(bottom, ElevatorCase.outside_pa("f5", NOON, -1), ElevatorCase.EARTH_M), 3526.0, 1.0),
		_about("No bottom", ElevatorCase.height_m(0.0, 500.0), 0.0, 0.0),
		_about("Less than no top", ElevatorCase.height_m(900.0, -1.0), 0.0, 0.0),
		_about("The first's fair pressure", ElevatorCase.fair_pa({ "meter": "first", "pa": 700 }), 700.0, 0.0),
		_about("The second's fair pressure", ElevatorCase.fair_pa({ "meter": "second", "pa": 700 }), 680.0, 0.0),
	])


# --- The car --------------------------------------------------------------------

func test_the_car() -> String:
	var up: Dictionary = { "from": "lobby", "to": "top", "left": 2.0 }
	var down: Dictionary = { "from": "f4", "to": "f1", "left": 2.0 }
	var rest: Dictionary = { "from": "f3", "to": "f3", "left": 2.0 }
	var hour: float = 1.0 / 24.0
	var problems: Array = [
		_about("Ride to the top, min", ElevatorCase.ride_days("lobby", "top") * 1440.0, 60.0, 0.001),
		_about("Ride to f1, min", ElevatorCase.ride_days("lobby", "f1") * 1440.0, 9.6, 0.001),
		_about("Ride down, min", ElevatorCase.ride_days("f4", "f1") * 1440.0, 34.8, 0.001),
	]
	# Car, days, height, place.
	for row: Array in [
		[up, 2.0, 0.0, "lobby"], [up, 1.0, 0.0, "lobby"], [up, 2.0 + hour / 2.0, 2500.0, ""],
		[up, 2.0 + hour, 5000.0, "top"], [up, 9.0, 5000.0, "top"],
		[down, 1.5, 3700.0, "f4"], [down, 2.0 + 0.29 * hour, 2250.0, ""], [down, 2.0 + hour, 800.0, "f1"],
		[rest, 1.0, 1900.0, "f3"], [rest, 2.0, 1900.0, "f3"], [rest, 3.0, 1900.0, "f3"],
	]:
		problems.append(_about("Height of %s at %s" % [row[0], row[1]], ElevatorCase.car_height(row[0], row[1]), row[2], 0.01))
		problems.append(_got("Place of %s at %s" % [row[0], row[1]], ElevatorCase.car_place(row[0], row[1]), row[3]))
	# A clock moved on by one ride has arrived, whatever the rounding does.
	for i: int in 200:
		for to: String in ["f1", "f2", "f3", "f4", "f5", "top"]:
			var left: float = i * 7.123456789
			var car: Dictionary = { "from": "lobby", "to": to, "left": left }
			problems.append(_got("After one ride from %s" % left, ElevatorCase.car_place(car, left + ElevatorCase.ride_days("lobby", to)), to))
	return _first(problems)


# --- The readings ---------------------------------------------------------------

func test_pair_picks() -> String:
	var early: Dictionary = _row("f2", "second", 100)
	var newest: Dictionary = _row("f2", "first", 200)
	var twin: Dictionary = _row("f2", "first", 200, true, 1)
	var before: Dictionary = _row("lobby", "first", 190)
	var after: Dictionary = _row("lobby", "second", 210)
	var later: Dictionary = _row("lobby", "second", 230)
	var by_early: Dictionary = _row("lobby", "first", 97)
	var room: Dictionary = _row("f2", "first", 300, false)
	var lobby_room: Dictionary = _row("lobby", "first", 200, false)
	var rows: Array = [newest, twin, early, after, before, later, by_early, room, lobby_room, _row("f3", "first", 400)]
	var got: Dictionary = ElevatorCase.pair(rows, "f2", 10)
	if got.is_empty() or got["top"] != twin or got["bottom"] != after or got["apart"] != 10:
		return "The newest pair at f2 is %s." % got
	if not ElevatorCase.pair(rows, "f2", 9).is_empty():
		return "A pair 10 minutes apart was found within 9."
	got = ElevatorCase.pair(rows, "f2", 10, "second")
	if got.is_empty() or got["top"] != early or got["bottom"] != by_early or got["apart"] != 3:
		return "The pair with the second barometer on top is %s." % got
	# As old and as near as another: the later in the list.
	var same: Dictionary = _row("lobby", "first", 210)
	if ElevatorCase.pair(rows + [same], "f2", 10)["bottom"] != same:
		return "Of two lobby readings in one minute the later in the list should count."
	for none: Array in [[[], "f2"], [[newest], "f2"], [[before], "f2"], [[room, before], "f2"], [[newest, lobby_room], "f2"], [rows, "f5"], [rows, "attic"]]:
		if not ElevatorCase.pair(none[0], none[1], 100000).is_empty():
			return "There should be no pair at %s in %s." % [none[1], none[0]]
	return ""


func test_pair_gives_copies() -> String:
	var rows: Array = [_row("f2", "first", 200), _row("lobby", "second", 201)]
	var held: Array = rows.duplicate(true)
	var got: Dictionary = ElevatorCase.pair(rows, "f2", 10)
	got["top"]["pa"] = 1
	got["bottom"]["at"] = 1
	return "" if rows == held else "Changing a pair changed the readings: %s." % [rows]


## Rows that say the same are still told apart, or a list full of them could never let one go.
func test_a_list_of_the_same_reading_stays_at_forty() -> String:
	var rows: Array = [_row("lobby", "first", 200)]
	for i: int in 50:
		ElevatorCase.add_reading(rows, _row("f2", "first", 200))
	return _got("Readings kept", rows.size(), 40)


func test_a_full_list_drops_what_no_pair_needs() -> String:
	var bottom: Dictionary = _row("lobby", "first", 10)
	var by_second: Dictionary = _row("f1", "second", 11)
	var by_first: Dictionary = _row("f1", "first", 12)
	var spare: Dictionary = _row("f2", "first", 50, false)
	var rows: Array = [_row("f3", "first", 60, false), bottom, by_second, by_first, spare]
	while rows.size() < 40:
		ElevatorCase.add_reading(rows, _row("f2", "first", 100 + rows.size(), false))
	if rows.size() != 40 or not is_same(rows[4], spare):
		return "Forty readings should all be kept."
	# The oldest of all, but only just written down.
	var added: Dictionary = _row("f4", "first", 5, false)
	ElevatorCase.add_reading(rows, added)
	var has: Callable = func(row: Dictionary) -> bool: return rows.any(func(kept: Dictionary) -> bool: return is_same(kept, row))
	if rows.size() != 40 or has.call(spare):
		return "The 41st should drop the oldest that no pair needs."
	for row: Dictionary in [bottom, by_second, by_first]:
		if not has.call(row):
			return "The needed reading %s was dropped." % row
	if not is_same(rows.back(), added):
		return "The new reading is not the last in the list."
	# The next one drops that one: it is the oldest and nothing needs it.
	ElevatorCase.add_reading(rows, _row("f2", "first", 900, false))
	if has.call(added) or rows.size() != 40:
		return "The oldest spare reading should go next."
	return ""


## Every floor and the top, read with either barometer an hour from its own lobby reading.
func test_a_list_full_of_pairs_keeps_them() -> String:
	var rows: Array = []
	var at: int = 0
	for place: String in HEIGHTS:
		for meter: String in ["first", "second"]:
			if place != "lobby":
				at += 200
				rows.append(_row(place, meter, at))
				rows.append(_row("lobby", "first", at + 60))
	var pairs: Array = rows.duplicate()
	for i: int in 60:
		ElevatorCase.add_reading(rows, _row("f1", "first", 5000 + i, false))
	if rows.size() != 40:
		return "There are %d readings, not 40." % rows.size()
	for row: Dictionary in pairs:
		if not row in rows:
			return "%s was dropped, and a pair needs it." % row
	return ""


# --- The judging ----------------------------------------------------------------

## `got` must be `want`, and have words of its own.
func _slip(what: String, got: Dictionary, want: Dictionary) -> String:
	if got != want:
		return "%s: got %s, not %s." % [what, got, want]
	var words: String = ElevatorCase.hint(what, got)
	if (words == "") != want.is_empty():
		return "%s: the words for %s are '%s'." % [what, got, words]
	if words.contains("{") or words.contains("[") or words.contains("%"):
		return "%s: '%s' isn't ready to be read." % [what, words]
	return ""


func test_weights() -> String:
	var problems: Array = []
	var cases: Dictionary = { 1200: "", 900: "no_load", 1500: "all_load", 450: "mars_weight", 1150: "light", 0: "light", 1250: "heavy", 2000: "heavy", INF: "light", "1200": "light" }
	for kg: Variant in cases:
		problems.append(_slip("weigh", ElevatorCase.weigh_slip(kg), {} if cases[kg] == "" else { "slip": cases[kg] }))
	return _first(problems)


func test_order() -> String:
	var problems: Array = [
		_slip("order", ElevatorCase.order_slip(_rows(), RIGHT_ORDER), {}),
		_slip("order", ElevatorCase.order_slip(_rows("first", "first", 60), RIGHT_ORDER), {}),
		# Right by luck.
		_slip("order", ElevatorCase.order_slip(_rows("first", "first", 61), RIGHT_ORDER), { "slip": "late", "place": "f1", "minutes": 61 }),
		_slip("order", ElevatorCase.order_slip([], RIGHT_ORDER), { "slip": "missing", "place": "f1" }),
		# From one barometer against a fixed 900 Pa: the morning's f2 under the afternoon's f3.
		_slip("order", ElevatorCase.order_slip(_rows(), ["f1", "f2", "f3", "f4", "f5"]), { "slip": "order", "place": "f2" }),
		_slip("order", ElevatorCase.order_slip(_rows(), ["f1", "f3", "f2", "f5", "f4"]), { "slip": "order", "place": "f5" }),
		_slip("order", ElevatorCase.order_slip(_rows(), []), { "slip": "order", "place": "f1" }),
		_slip("order", ElevatorCase.order_slip(_rows(), ["f1", "f3", "f2", "f4"]), { "slip": "order", "place": "f5" }),
		_slip("order", ElevatorCase.order_slip(_rows(), ["f1", "f3", "f2", "f4", "f4"]), { "slip": "order", "place": "f4" }),
		_slip("order", ElevatorCase.order_slip(_rows(), ["f1", "attic", 3, null, INF]), { "slip": "order", "place": "f2" }),
		_slip("order", ElevatorCase.order_slip(_rows(), RIGHT_ORDER + ["f1"]), { "slip": "order", "place": "f1" }),
		_slip("order", ElevatorCase.order_slip(_rows(), RIGHT_ORDER + ["attic"]), { "slip": "order", "place": "f1" }),
	]
	# Upward, f3 comes after f1: its readings are the next to be looked at.
	var rows: Array = _rows()
	rows[2] = _row("f3", "first", NOON + DAY, false)
	problems.append(_slip("order", ElevatorCase.order_slip(rows, RIGHT_ORDER), { "slip": "room", "place": "f3" }))
	rows.remove_at(2)
	problems.append(_slip("order", ElevatorCase.order_slip(rows, RIGHT_ORDER), { "slip": "missing", "place": "f3" }))
	# A room reading after an outside one is no harm.
	problems.append(_slip("order", ElevatorCase.order_slip(_rows() + [_row("f3", "first", 9 * DAY, false)], RIGHT_ORDER), {}))
	# Only room readings in the lobby: no floor has its other half.
	rows = _rows()
	for row: Dictionary in rows:
		if row["place"] == "lobby":
			row["port"] = false
	problems.append(_slip("order", ElevatorCase.order_slip(rows, RIGHT_ORDER), { "slip": "missing", "place": "f1" }))
	return _first(problems)


func _judged(readings: Array, heights: Dictionary, want: Dictionary, matched: bool = true) -> String:
	return _slip("sheet", ElevatorCase.sheet_slip({ "matched": matched, "readings": readings }, heights), want)


## How it was measured is judged first: these numbers are wrong too, and the slip is the reading's.
func test_sheet_looks_at_the_readings_first() -> String:
	var wrong: Dictionary = _sheet_with("f1", 5)
	var in_room: Array = _rows()
	in_room[0] = _row("f1", "first", NOON, false)
	var no_top: Array = _rows()
	no_top.remove_at(4)
	return _first([
		_judged([], wrong, { "slip": "unmatched" }, false),
		_judged(_rows(), _sheet(), { "slip": "unmatched" }, false),
		_judged(in_room, wrong, { "slip": "room", "place": "f1" }),
		_judged(no_top, wrong, { "slip": "missing", "place": "f2" }),
		_judged(_rows("first", "second", 6), wrong, { "slip": "late", "place": "f1", "minutes": 6 }),
		_judged(_rows("first", "second", 6), _sheet(), { "slip": "late", "place": "f1", "minutes": 6 }),
		_judged(_rows("first", "second", 5), _sheet(), {}),
	])


func test_sheet_heights() -> String:
	var problems: Array = [_judged(_rows(), _sheet(), {})]
	for place: String in ["f1", "f2", "f3", "f4", "f5"]:
		var height: int = HEIGHTS[place]
		problems.append(_judged(_rows(), _sheet_with(place, height + 120), {}))
		problems.append(_judged(_rows(), _sheet_with(place, height - 120.0), {}))
		problems.append(_judged(_rows(), _sheet_with(place, height + 121), { "slip": "off", "place": place, "high": true }))
		problems.append(_judged(_rows(), _sheet_with(place, height - 121), { "slip": "off", "place": place, "high": false }))
		for odd: Variant in ["800", INF, NAN, null, true, []]:
			problems.append(_judged(_rows(), _sheet_with(place, odd), { "slip": "no_height", "place": place }))
		var short: Dictionary = _sheet()
		short.erase(place)
		problems.append(_judged(_rows(), short, { "slip": "no_height", "place": place }))
	problems.append(_judged(_rows(), {}, { "slip": "no_height", "place": "f1" }))
	# An answer for a place that isn't on the sheet is not looked at.
	problems.append(_judged(_rows(), _sheet_with("attic", "x"), {}))
	# The furthest out is named, not the first.
	var two: Dictionary = _sheet_with("f1", 1000)
	two["f3"] = 1500
	problems.append(_judged(_rows(), two, { "slip": "off", "place": "f3", "high": false }))
	# The Earth side of the strip at f1 alone is only "off".
	problems.append(_judged(_rows(), _sheet_with("f1", 605), { "slip": "off", "place": "f1", "high": false }))
	return _first(problems)


## The wrong sums, done with the readings as a player would.
func test_sheet_names_the_wrong_sum() -> String:
	var problems: Array = []
	var by_place: Dictionary[String, Dictionary] = {
		"f4": { "earth": 2800, "straight": 3150, "flipped": 4396, "wrong_way": 4186 },
		"f5": { "earth": 3526, "straight": 3809, "flipped": 5797, "wrong_way": 5146 },
	}
	for place: String in by_place:
		var low: float = _pa("lobby", NOON)
		var high: float = _pa(place, NOON)
		var sums: Dictionary[String, float] = {
			"earth": 8400.0 * log(low / high),
			"straight": (1.0 - high / low) / 0.09 * 1000.0,
			"flipped": (low / high - 1.0) / 0.09 * 1000.0,
			"wrong_way": _up(low + 40.0, high),
		}
		for key: String in sums:
			problems.append(_about("%s at %s" % [key, place], sums[key], by_place[place][key], 1.0))
			for value: int in [roundi(sums[key]), by_place[place][key]]:
				problems.append(_judged(_rows(), _sheet_with(place, value), { "slip": key, "place": place }))
	# At f4 4280 and 4305 are near both flipped and wrong_way: the nearer one is meant.
	problems.append(_judged(_rows(), _sheet_with("f4", 2910), { "slip": "earth", "place": "f4" }))
	problems.append(_judged(_rows(), _sheet_with("f4", 3040), { "slip": "straight", "place": "f4" }))
	problems.append(_judged(_rows(), _sheet_with("f4", 4280), { "slip": "wrong_way", "place": "f4" }))
	problems.append(_judged(_rows(), _sheet_with("f4", 4305), { "slip": "flipped", "place": "f4" }))
	# The whole sheet done on Earth: f5 is asked first, and f4 only when f5 is right.
	var earth: Dictionary = {}
	for place: String in _sheet():
		earth[place] = roundi(HEIGHTS[place] * 8400.0 / 11100.0)
	problems.append(_judged(_rows(), earth, { "slip": "earth", "place": "f5" }))
	var both: Dictionary = _sheet_with("f4", 2800)
	both["f5"] = 100
	problems.append(_judged(_rows(), both, { "slip": "off", "place": "f5", "high": false }))
	# The second barometer on top: adding its 20 Pa again puts the floor too low.
	var low_f4: int = roundi(_up(_pa("lobby", NOON), _pa("f4", NOON) + 40.0))
	problems.append(_judged(_rows("second", "first"), _sheet_with("f4", low_f4), { "slip": "wrong_way", "place": "f4" }))
	# The first at both ends has nothing to add, so just outside the window is only "off".
	var firsts: Array = _rows("first", "first")
	firsts[6]["pa"] -= 2
	problems.append(_judged(firsts, _sheet_with("f4", 3821), { "slip": "off", "place": "f4", "high": true }))
	return _first(problems)


func _swap_rows() -> Array:
	return [
		_row("f2", "first", NOON), _row("lobby", "second", NOON),
		_row("f2", "second", NOON + DAY), _row("lobby", "first", NOON + DAY + 5),
	]


func test_swap() -> String:
	var rows: Array = _swap_rows()
	var one_way: Dictionary = { "slip": "one_way" }
	var off: Dictionary = { "slip": "off" }
	var problems: Array = []
	var below: int = roundi(_up(_pa("lobby", NOON) + 20.0, _pa("f2", NOON)))
	var above: int = roundi(_up(_pa("lobby", NOON), _pa("f2", NOON) + 20.0))
	var cases: Dictionary = { 2568: {}, 2600: {}, 2440: {}, 2720: {}, 2439: off, 2721: one_way, below: one_way, above: one_way,
		INF: off, NAN: off, "2600": off }
	for value: Variant in cases:
		problems.append(_slip("swap", ElevatorCase.swap_slip(rows, value), cases[value]))
	# Newer pairs one way round don't hide the older one the other way round.
	var more: Array = rows + [_row("f2", "second", NOON + 2 * DAY), _row("lobby", "first", NOON + 2 * DAY)]
	problems.append(_slip("swap", ElevatorCase.swap_slip(more, 2600), {}))
	# One way only, the same barometer at both ends, too late, nothing: right numbers are no help.
	var late: Array = _swap_rows()
	late[3]["at"] += 1
	for bad: Array in [rows.slice(0, 2), rows.slice(2), [], late,
			[_row("f2", "first", NOON), _row("lobby", "first", NOON), _row("f2", "second", NOON + DAY), _row("lobby", "second", NOON + DAY)]]:
		problems.append(_slip("swap", ElevatorCase.swap_slip(bad, 2600), one_way))
	return _first(problems)


## The hotel's height as an honest player gets it: two real pairs, one each way round, the raw
## numbers, and the middle. It has to be right with 20 m to spare.
func test_the_honest_middle_is_right() -> String:
	var worlds: Array[int] = [1, 530, 987654321, 7, 42, 2026]
	# By the barometer on top: the lowest and the highest height a pair gave.
	var low: Dictionary[String, float] = { "first": INF, "second": INF }
	var high: Dictionary[String, float] = { "first": -INF, "second": -INF }
	for world_seed: int in worlds:
		for quarter: int in 96:
			for gap: int in [-5, 0, 5]:
				for from: int in [-1, 0]:
					for second_first: bool in [false, true]:
						var rows: Array = []
						var sum: float = 0.0
						for turn: int in 2:
							var top: String = "second" if (turn == 0) == second_first else "first"
							var bottom: String = "first" if top == "second" else "second"
							var at: int = (1 + turn * 2) * DAY + quarter * 15 + turn * 185
							var pas: Array[int] = []
							for spec: Array in [["f2", top, at], ["lobby", bottom, at + gap]]:
								pas.append(ElevatorCase.read_pa(world_seed, spec[0], spec[1], true, spec[2], from))
								rows.append({ "place": spec[0], "meter": spec[1], "port": true, "pa": pas.back(), "at": spec[2], "by": "p1" })
							var single: float = _up(pas[1], pas[0])
							low[top] = minf(low[top], single)
							high[top] = maxf(high[top], single)
							sum += single
						var middle: float = sum / 2.0
						if middle < ElevatorCase.SWAP_M.x + 20.0 or middle > ElevatorCase.SWAP_M.y - 20.0:
							return "Seed %d, minute %d, gap %d, front %d: the middle is %s m." % [world_seed, quarter * 15, gap, from, middle]
						var slip: Dictionary = ElevatorCase.swap_slip(rows, roundi(middle))
						if not slip.is_empty():
							return "The honest middle %s m gives %s." % [middle, slip]
	# The two pairs can be from any two days and hours: the worst of one way with the worst of the other.
	var least: float = (low["first"] + low["second"]) / 2.0
	var most: float = (high["first"] + high["second"]) / 2.0
	if least < ElevatorCase.SWAP_M.x + 20.0 or most > ElevatorCase.SWAP_M.y - 20.0:
		return "Honest middles go from %s to %s m, too near the edge." % [least, most]
	return ""


## What the words of a hint say about the answer: each of these must be true of every answer that
## gets a line with these words in it, and every line for a named sum must say one of them.
func _untrue(words: String, value: float, sums: Dictionary[String, float], floor_m: float) -> String:
	var top: float = ElevatorCase.height_of("top")
	var last: float = ElevatorCase.height_of("f5")
	# Words, and the number they speak of.
	var about: Dictionary[String, float] = {
		"twice the canyon": 2.0 * top,
		"You added the two together": top + last,
		"That's how high the car goes now": last,
		"That's how far it is above Floor 5": top - last,
		"the last stretch to the whole length": top + (top - last),
	}
	if not sums.is_empty():
		about.merge({ "You used the Earth side": sums["earth"], "You took nine percent of what you started with": sums["straight"],
			"the wrong way round": sums["flipped"], "You added it on": sums["wrong_way"] })
	var said: int = 0
	for phrase: String in about:
		if words.contains(phrase):
			said += 1
			# The window, and a little for whole pascals.
			if absf(value - about[phrase]) > 135.0:
				return "'%s' is not about %s m." % [words, value]
	if words.contains("Higher than the canyon") and value <= top or words.contains("never been so high") and value <= floor_m:
		return "'%s' is not true of %s m." % [words, value]
	return "" if said > 0 else "'%s' names no sum this test knows: add what it says." % words


func test_named_hints_are_true_of_the_answer() -> String:
	var seen: Dictionary[String, bool] = {}
	var readings: Array = _rows()
	for value: int in range(0, 12001, 5):
		var slips: Array = [["left", ElevatorCase.left_slip(value), {}, 0.0], ["stop", ElevatorCase.stop_slip(value), {}, 0.0]]
		for place: String in ["f4", "f5"]:
			var height: float = ElevatorCase.height_of(place)
			var ratio: float = exp(-height / 11100.0)
			var sums: Dictionary[String, float] = {
				"earth": height * 8400.0 / 11100.0,
				"straight": (1.0 - ratio) / 0.09 * 1000.0,
				"flipped": (1.0 / ratio - 1.0) / 0.09 * 1000.0,
				"wrong_way": height + _up(_pa("lobby", NOON) + 40.0, _pa("lobby", NOON)),
			}
			slips.append(["sheet", ElevatorCase.sheet_slip({ "matched": true, "readings": readings }, _sheet_with(place, value)), sums, height])
		for row: Array in slips:
			var slip: String = row[1].get("slip", "off")
			if slip == "off":
				continue
			seen[row[0] + "/" + slip] = true
			var sums: Dictionary[String, float] = {}
			sums.assign(row[2])
			var why: String = _untrue(ElevatorCase.hint(row[0], row[1]), value, sums, row[3])
			if why != "":
				return "%s/%s: %s" % [row[0], slip, why]
	return _got("Named slips met", seen.size(), 8)


func test_left_and_stop() -> String:
	var problems: Array = []
	var left: Dictionary = { 340: "", 220: "", 460: "", 219: "off", 461: "off", 4660: "have", 4540: "have", 4780: "have", 4539: "off",
		9660: "added", 9540: "added", 9780: "added", 9781: "off", INF: "off", "340": "off" }
	for value: Variant in left:
		problems.append(_slip("left", ElevatorCase.left_slip(value), {} if left[value] == "" else { "slip": left[value] }))
	var stop: Dictionary = { 5000: "", 4880: "", 5120: "", 4879: "off", 5121: "off", 340: "above_what", 220: "above_what", 460: "above_what",
		461: "off", 5340: "added_top", 5220: "added_top", 5460: "added_top", 5461: "off", 4660: "off", NAN: "off", "top": "off" }
	for value: Variant in stop:
		problems.append(_slip("stop", ElevatorCase.stop_slip(value), {} if stop[value] == "" else { "slip": stop[value] }))
	problems.append(_got("All excuses", ElevatorCase.excuse_total(), 8 + 5 + 25 + 65 + 45))
	return _first(problems)


func test_hints_name_the_floor() -> String:
	var high: String = ElevatorCase.hint("sheet", { "slip": "off", "place": "f3", "high": true })
	var low: String = ElevatorCase.hint("sheet", { "slip": "off", "place": "f3", "high": false })
	if not high.contains("Floor 3 is too high") or not low.contains("Floor 3 is too low"):
		return "The words for a wrong height are '%s' and '%s'." % [high, low]
	for what: String in ["order", "sheet"]:
		var late: String = ElevatorCase.hint(what, { "slip": "late", "place": "f1", "minutes": 73 })
		if late != "Your bottom reading and your top one are 73 minutes apart. The air outside changed in between. Take them closer together.":
			return "The words for a late reading are '%s'." % late
		if not ElevatorCase.hint(what, { "slip": "missing", "place": "f2" }).contains("Floor 2"):
			return "The words for a missing reading don't name the floor."
	if not ElevatorCase.hint("order", { "slip": "order", "place": "f5" }).contains("Floor 5"):
		return "The words for a wrong order don't name the floor."
	return "" if ElevatorCase.hint("order", {}) == "" and ElevatorCase.hint("tea", { "slip": "cold" }) == "" else "There are words for no slip."


# --- The save -------------------------------------------------------------------

func _guarded(body: Callable) -> String:
	var held_guest: bool = FarmCommands.guest
	var held_days: float = GameClock.elapsed_days
	FarmCommands.guest = false
	var got: Variant = body.call()
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held_days
	return got if got is String else "The test stopped early."


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(530)
	gs.local_player_id = GameStateScript.HOST_PLAYER_ID
	return gs


## A state that play leads to, at each stage. All of it before noon of day 6.
func _state(stage: String) -> Dictionary:
	var at: int = STAGES.find(stage)
	var state: Dictionary = {
		"stage": stage, "car": { "from": "lobby", "to": "lobby", "left": 0.0 }, "weights": 900, "readings": [],
		"matched": false, "second_at": "", "recorder_from": -1, "sheet": {}, "told": {}, "swap": 0,
		"molt_day": 0, "seen": [], "miss": 0, "front_from": -1, "plates": [], "stops": [], "wrong": {},
		"up": "first", "swap_wrong": 0, "rested": false, "left": 0, "left_wrong": 0, "why": false, "stop_wrong": 0, "tea_day": 0,
		"seeds": -1,
	}
	if at >= 1:
		state["weights"] = 1000
		state["miss"] = 2
	if at >= 2:
		state["weights"] = 1200
		state["seen"] = ["notch", "hook"]
		state["car"] = { "from": "f2", "to": "f1", "left": 1.25 }
		state["readings"] = [_row("f1", "first", NOON, false)]
	if at >= 3:
		state["readings"].append_array(_rows())
		state["readings"].back()["by"] = "recorder"
		state["second_at"] = "lobby"
		state["recorder_from"] = 300
		state["front_from"] = 320 if at == 3 else -1
		if at == 3:
			state["wrong"] = _sheet_with("f1", 930)
	if at >= 4:
		state["matched"] = true
		state["sheet"] = _sheet_with("f2", 2560)
		state["told"] = { "f1": 0 }
		state["plates"] = ["f1"]
	if at >= 5:
		state["told"] = { "f1": 0, "f3": 1, "f4": 2 }
		state["swap"] = 2570
		state["molt_day"] = 4
		state["rested"] = true
	if at >= 6:
		state["car"]["to"] = "top"
		state["readings"].append(_row("top", "first", NOON + 4 * DAY + 5))
	if at >= 7:
		state["plates"] = ["f5", "top", "lobby", "f1", "f2", "f3", "f4"]
	return state


## _state(stage) with the value at `path` replaced (or added, or erased).
func _with(stage: String, path: Array, value: Variant) -> Dictionary:
	var state: Dictionary = _state(stage)
	var node: Variant = state
	for key: Variant in path.slice(0, -1):
		node = node[key]
	if value is String and value == ERASED:
		node.erase(path.back())
	else:
		node[path.back()] = value
	return state


func _without(state: Dictionary, keys: Array) -> Dictionary:
	for key: String in keys:
		state.erase(key)
	return state


## A book of slices 530 to 533: neither `stops` nor `wrong`, nor anything later.
func _oldest(stage: String) -> Dictionary:
	return _without(_state(stage), NEWER[6])


func test_clean_is_new_each_time() -> String:
	var one: Dictionary = ElevatorCase.clean()
	if one != _state("") or one.keys() != ALL_KEYS or ElevatorCase.problem(one) != "":
		return "clean() is %s." % one
	one["car"]["to"] = "f1"
	for key: String in ["readings", "seen", "plates", "stops"]:
		one[key].append(1)
	one["sheet"]["f1"] = 1
	one["told"]["f1"] = 1
	return _got("The next clean()", ElevatorCase.clean(), _state(""))


func test_round_trip_in_every_stage() -> String:
	var gs: GameStateScript = _farm()
	var other: GameStateScript = _farm()
	var got: String = _guarded(func() -> String:
		GameClock.elapsed_days = 5.25
		if gs.elevator_state != _state("") or gs.elevator_stage != "":
			return "A new farm has %s." % gs.elevator_state
		if ElevatorCase.ORDER != STAGES:
			return "The stages were renamed or moved."
		var told: Array[int] = []
		other.elevator_changed.connect(func() -> void: told.append(1))
		for i: int in STAGES.size():
			gs.elevator_state = _state(STAGES[i])
			var saved: Dictionary = gs.farm_to_dict()
			var why: String = other.farm_from_dict(saved)
			if why != "" or other.elevator_state != _state(STAGES[i]) or other.elevator_stage != STAGES[i]:
				return "'%s' came back as %s (%s)." % [STAGES[i], other.elevator_state, why]
			if ElevatorCase.problem(other.elevator_state) != "":
				return "'%s' came back with other types." % STAGES[i]
			if told.size() != i + 1:
				return "A load should tell once, not %d times in %d loads." % [told.size(), i + 1]
			# The saved one is a copy, all the way in.
			var copy: Dictionary = saved["elevator_state"]
			copy["car"]["left"] = 99.0
			copy["seen"].append("bell")
			copy["plates"].clear()
			copy["sheet"]["f1"] = 1
			copy["told"]["f1"] = 2
			if not copy["readings"].is_empty():
				copy["readings"][0]["pa"] = 1
			copy["readings"].append({})
			if gs.elevator_state != _state(STAGES[i]):
				return "Changing the saved copy changed the farm at '%s'." % STAGES[i]
		var old: Dictionary = gs.farm_to_dict()
		old.erase("elevator_state")
		var refused: String = other.farm_from_dict(old)
		return "" if refused == "" and other.elevator_state == _state("") else "An old save gives %s (%s)." % [other.elevator_state, refused])
	gs.free()
	other.free()
	return got


func _bad_states() -> Array:
	var row: Array = ["readings", 0]
	var bad: Array = [
		null, [], "top", 7, {},
		_with("called", ["extra"], 1),
		_with("", ["stage"], "broken"), _with("", ["stage"], 0), _with("", ["stage"], null),
		_with("", ["car"], []), _with("", ["car"], {}), _with("", ["car", "left"], ERASED), _with("", ["car", "speed"], 1.0),
		_with("", ["car", "from"], "attic"), _with("", ["car", "to"], ""), _with("", ["car", "to"], 1),
		_with("", ["car", "left"], 0), _with("", ["car", "left"], -0.5), _with("", ["car", "left"], INF), _with("", ["car", "left"], NAN),
		_with("", ["car", "left"], 1000000.5), _with("", ["car", "left"], "0"),
		_with("called", ["weights"], 910), _with("called", ["weights"], -50), _with("called", ["weights"], 2050),
		_with("called", ["weights"], 900.0), _with("called", ["weights"], true), _with("called", ["weights"], null),
		_with("ordered", ["readings"], {}), _with("ordered", ["readings"], "none"), _with("ordered", row, 5), _with("ordered", row, {}),
		_with("ordered", row + ["place"], "attic"), _with("ordered", row + ["place"], 1),
		_with("ordered", row + ["meter"], "third"), _with("ordered", row + ["meter"], null),
		_with("ordered", row + ["port"], 1), _with("ordered", row + ["note"], ""), _with("ordered", row + ["by"], ERASED),
		_with("ordered", row + ["pa"], 59999), _with("ordered", row + ["pa"], 80001), _with("ordered", row + ["pa"], 700),
		_with("ordered", row + ["pa"], true), _with("ordered", row + ["pa"], "70000"),
		_with("ordered", ["readings", 1, "pa"], 700.0), _with("ordered", ["readings", 1, "pa"], 399), _with("ordered", ["readings", 1, "pa"], 1101),
		_with("ordered", ["readings", 1, "pa"], 70000),
		_with("ordered", row + ["at"], -1), _with("ordered", row + ["at"], 1440000001), _with("ordered", row + ["at"], 5.0),
		_with("ordered", row + ["by"], ""), _with("ordered", row + ["by"], "x".repeat(65)), _with("ordered", row + ["by"], 1),
		_with("called", ["matched"], 0), _with("called", ["matched"], "false"),
		_with("called", ["second_at"], "x".repeat(65)), _with("called", ["second_at"], null),
		_with("ordered", ["recorder_from"], -2), _with("ordered", ["recorder_from"], 5.0), _with("ordered", ["recorder_from"], false),
		_with("ordered", ["front_from"], -2), _with("ordered", ["front_from"], 5.0), _with("ordered", ["front_from"], "now"),
		_with("measured", ["sheet"], []), _with("measured", ["told"], []),
		_with("measured", ["told", "f2"], 1), _with("measured", ["told", "f1"], 3), _with("measured", ["told", "f1"], -1),
		_with("measured", ["told", "f1"], 1.0), _with("measured", ["told", "f1"], true),
		_with("measured", ["swap"], -1), _with("measured", ["swap"], "2600"), _with("agreed", ["swap"], 2600.0),
		_with("agreed", ["molt_day"], -1), _with("agreed", ["molt_day"], 4.0), _with("agreed", ["molt_day"], 1000001),
		_with("called", ["seen"], {}), _with("called", ["seen"], ["spoon"]), _with("called", ["seen"], ["bell", "bell"]), _with("called", ["seen"], [1]),
		_with("measured", ["plates"], "f1"), _with("measured", ["plates"], ["attic"]), _with("measured", ["plates"], ["f1", "f1"]),
		_with("called", ["miss"], -1), _with("called", ["miss"], 1000001), _with("called", ["miss"], 1.0), _with("called", ["miss"], false),
		# What play can't reach.
		_with("ordered", ["recorder_from"], 5).merged({ "second_at": "p2" }, true), _with("ordered", ["second_at"], ""),
		_with("called", ["sheet"], _sheet()), _with("ordered", ["sheet"], { "f1": 800 }),
		_with("measured", ["sheet"], {}), _with("measured", ["sheet", "f5"], ERASED), _with("measured", ["sheet", "top"], 5000),
		_with("measured", ["sheet", "f1"], 921), _with("measured", ["sheet", "f1"], 679), _with("measured", ["sheet", "f1"], 800.0),
		_with("ordered", ["told"], { "f1": 1 }), _with("ordered", ["swap"], 2600), _with("ordered", ["molt_day"], 2), _with("ordered", ["plates"], ["f1"]),
		_with("agreed", ["told", "f3"], ERASED), _with("agreed", ["swap"], 0), _with("agreed", ["swap"], 2439), _with("agreed", ["swap"], 2721),
		_with("agreed", ["molt_day"], 0), _with("top", ["swap"], 0),
		_with("agreed", ["car", "to"], "top"), _with("agreed", ["car", "from"], "top"),
		_with("agreed", ["readings", 1], _row("top", "first", NOON)), _with("agreed", row, _row("top", "first", NOON, false)),
		_with("counted", ["plates"], ["f1", "top"]),
	]
	for key: String in ALL_KEYS:
		# Without one of the NEWER lists it is an older book; nothing between.
		if [key] not in NEWER:
			bad.append(_with("top", [key], ERASED))
		for i: int in NEWER.size():
			var left: Array = NEWER[i] + [key]
			if key not in NEWER[i] and (i + 1 == NEWER.size() or key not in NEWER[i + 1]):
				bad.append(_without(_state("top"), left))
	bad.append(_without(_state("top"), ["up", "swap_wrong", "stops"]))
	bad.append(_without(_state("top"), ["wrong", "stops"]))
	for between: Array in [["up", "swap_wrong"], ["up", "swap_wrong", "wrong"], ["up", "swap_wrong", "wrong", "stops"],
			["rested", "up"], ["rested", "swap_wrong"], ["rested", "up", "swap_wrong", "stops"]]:
		bad.append(_without(_state("top"), between))
		bad.append(_without(_state("top"), between + MISSING))
	# Slice 537: the leftover, the excuses and the last stop.
	var found: Dictionary = { "left": 340, "why": true }
	for wrong_type: Variant in [-1, 10000, 340.0, 1e300, INF, NAN, true, "340", null, []]:
		for key: String in ["left", "left_wrong", "stop_wrong"]:
			bad.append(_state("agreed").merged(found, true).merged({ key: wrong_type }, true))
	for wrong_type: Variant in [0, 1, 1.0, "true", "", null, [], {}, NAN, INF]:
		bad.append(_state("agreed").merged(found, true).merged({ "why": wrong_type }, true))
	for stage: String in STAGES:
		if STAGES.find(stage) < STAGES.find("agreed"):
			bad.append(_with(stage, ["left"], 340))
		if stage != "agreed":
			bad.append(_with(stage, ["left_wrong"], 100))
			bad.append(_state(stage).merged(found, true).merged({ "stop_wrong": 340 }, true))
	for far: int in [1, 219, 461, 5000, 9999]:
		bad.append(_with("agreed", ["left"], far))
	for right: int in [220, 340, 460]:
		bad.append(_with("agreed", ["left_wrong"], right))
	for right: int in [4880, 5000, 5120]:
		bad.append(_state("agreed").merged(found, true).merged({ "stop_wrong": right }, true))
	bad.append(_with("agreed", ["why"], true))
	bad.append(_with("counted", ["why"], true))
	bad.append(_state("agreed").merged({ "left": 340, "left_wrong": 100 }, true))
	bad.append(_state("agreed").merged({ "left": 340, "stop_wrong": 340 }, true))
	# Slice 538b: Ansel's trunk.
	for seeds: Variant in [-2, 13, 1000000, 12.0, -1.0, 1e300, INF, NAN, true, false, "12", "", null, [], {}]:
		bad.append(_with("top", ["seeds"], seeds))
	for stage: String in STAGES:
		if stage != "top":
			bad.append(_with(stage, ["seeds"], 0))
			bad.append(_with(stage, ["seeds"], 12))
	# Slice 536b: whether Mrs. Bell was left in peace, and nobody molts before everybody is told.
	for rested: Variant in [0, 1, 1.0, "true", "", null, [], {}, NAN, INF]:
		bad.append(_with("top", ["rested"], rested))
	for stage: String in ["", "called", "running", "ordered", "measured"]:
		bad.append(_with(stage, ["rested"], true))
	var all_said: Dictionary = { "told": { "f1": 0, "f3": 1, "f4": 2 }, "swap": 2570, "molt_day": 4 }
	for left_out: Dictionary in [{ "swap": 0 }, { "told": { "f1": 0, "f4": 2 } }, { "told": {} }, { "swap": 0, "told": {} },
			{ "molt_day": 0, "rested": true }, { "molt_day": 1e300 }, { "molt_day": INF }, { "molt_day": NAN }, { "molt_day": true },
			{ "molt_day": 1000001 }, { "molt_day": -1 }, { "molt_day": 4.0 }, { "molt_day": "4" }, { "molt_day": null }]:
		bad.append(_state("measured").merged(all_said, true).merged(left_out, true))
	for newer: Array in NEWER:
		bad.append(_without(_with("top", ["extra"], 1), newer))
	# Which one is upstairs, and the last wrong number.
	for up: Variant in ["", "third", "First", 1, 0.0, true, null, NAN, []]:
		bad.append(_with("measured", ["up"], up))
	for wrong_number: Variant in [-1, 10000, 2000.0, 1e300, INF, NAN, true, false, "2000", null, []]:
		bad.append(_with("measured", ["swap_wrong"], wrong_number))
	for stage: String in STAGES:
		if stage != "measured":
			bad.append(_with(stage, ["up"], "second"))
			bad.append(_with(stage, ["swap_wrong"], 2000))
	bad.append(_with("measured", ["up"], "second").merged({ "second_at": "" }, true))
	bad.append(_with("measured", ["up"], "second").merged({ "matched": false }, true))
	bad.append(_with("measured", ["swap_wrong"], 2000).merged({ "swap": 2570 }, true))
	for bad_wrong: Variant in [null, [], "f1", 1, { "f1": 800 }, _sheet_with("top", 5000),
			_sheet_with("f1", -1), _sheet_with("f1", 10000), _sheet_with("f1", 1e300),
			_sheet_with("f1", INF), _sheet_with("f1", NAN), _sheet_with("f1", 800.0), _sheet_with("f1", true)]:
		bad.append(_with("ordered", ["wrong"], bad_wrong))
	for stage: String in STAGES:
		if stage != "ordered":
			bad.append(_with(stage, ["wrong"], _sheet()))
	var huge: Array = []
	huge.resize(100000)
	huge.fill("f1")
	for stops: Variant in [["f1", "f1"], ["top"], ["f1", "f2", "f3", "f4", "lobby"], ["lobby"], [1], [1e300], [NAN], [true], 3, "f1", {}, null, huge]:
		bad.append(_with("running", ["stops"], stops))
	bad.append(_with("called", ["stops"], ["f1"]))
	for stage: String in ["running", "ordered", "measured", "agreed", "counted", "top"]:
		bad.append(_with(stage, ["weights"], 1150))
	for stage: String in ["measured", "agreed", "counted", "top"]:
		bad.append(_with(stage, ["matched"], false))
	for stage: String in STAGES:
		if stage != "ordered":
			bad.append(_with(stage, ["front_from"], 0))
	var many: Array = []
	for i: int in 41:
		many.append(_row("f1", "first", i, false))
	bad.append(_with("ordered", ["readings"], many))
	return bad


func test_bad_saves_change_nothing() -> String:
	var gs: GameStateScript = _farm()
	var got: String = _guarded(func() -> String:
		gs.elevator_state = _state("measured")
		var told: Array[int] = []
		gs.elevator_changed.connect(func() -> void: told.append(1))
		var good: Dictionary = gs.farm_to_dict()
		for bad: Variant in _bad_states():
			if ElevatorCase.problem(bad) == "":
				return "This was let through: %s" % [bad]
			var data: Dictionary = good.duplicate()
			data["world_seed"] = 531
			data["elevator_state"] = bad
			if not gs.farm_from_dict(data).contains("elevator_state"):
				return "The farm was loaded, or refused for another reason, with %s" % [bad]
			if gs.elevator_state != _state("measured") or gs.world_seed != 530 or not told.is_empty():
				return "A refused farm changed something, with %s" % [bad]
		return "")
	gs.free()
	return got


func test_the_edges_are_let_through() -> String:
	var many: Array = []
	for i: int in 40:
		many.append(_row("f1", "first", i, false))
	for state: Dictionary in [
		_with("called", ["weights"], 0), _with("called", ["weights"], 2000), _with("", ["car", "left"], 1000000.0),
		_with("ordered", ["readings"], many), _with("ordered", ["readings", 0, "pa"], 60000), _with("ordered", ["readings", 0, "pa"], 80000),
		_with("ordered", ["readings", 1, "pa"], 400), _with("ordered", ["readings", 1, "pa"], 1100),
		_with("ordered", ["readings", 0, "at"], 0), _with("ordered", ["readings", 0, "at"], 1440000000), _with("ordered", ["readings", 0, "by"], "x".repeat(64)),
		_with("called", ["second_at"], "x".repeat(64)), _with("called", ["miss"], 1000000), _with("agreed", ["molt_day"], 1000000),
		_with("measured", ["sheet", "f1"], 680), _with("measured", ["sheet", "f1"], 920), _with("agreed", ["swap"], 2440), _with("agreed", ["swap"], 2720),
		_with("ordered", ["front_from"], 0), _with("ordered", ["recorder_from"], 0), _with("called", ["matched"], true),
		_oldest(""), _oldest("running"), _oldest("top"),
		_without(_state(""), NEWER[5]), _without(_state("running"), NEWER[5]), _without(_state("top"), NEWER[5]),
		_without(_state(""), NEWER[4]), _without(_state("ordered"), NEWER[4]), _without(_state("measured"), NEWER[4]), _without(_state("top"), NEWER[4]),
		_without(_state(""), NEWER[3]), _without(_state("ordered"), NEWER[3]), _without(_state("measured"), NEWER[3]), _without(_state("top"), NEWER[3]),
		_without(_state(""), NEWER[0]), _without(_state("counted"), NEWER[0]), _without(_state("top"), NEWER[0]),
		_without(_state(""), NEWER[1]), _without(_state("counted"), NEWER[1]), _without(_state("top"), NEWER[1]),
		_without(_state(""), NEWER[2]), _without(_state("agreed"), NEWER[2]), _without(_state("counted"), NEWER[2]), _without(_state("top"), NEWER[2]),
		_with("top", ["seeds"], 0), _with("top", ["seeds"], 7), _with("top", ["seeds"], 12),
		_with("agreed", ["left"], 220), _with("agreed", ["left"], 460), _with("agreed", ["left_wrong"], 1),
		_with("agreed", ["left_wrong"], 219), _with("agreed", ["left_wrong"], 461), _with("agreed", ["left_wrong"], 9999),
		_state("agreed").merged({ "left": 340, "why": true, "stop_wrong": 4879 }, true),
		_state("agreed").merged({ "left": 340, "why": true, "stop_wrong": 5121 }, true),
		_state("counted").merged({ "left": 340, "why": true }, true), _state("top").merged({ "left": 340, "why": true }, true),
		_state("measured").merged({ "told": { "f1": 0, "f3": 1, "f4": 2 }, "swap": 2570, "molt_day": 4 }, true),
		_state("measured").merged({ "told": { "f1": 0, "f3": 1, "f4": 2 }, "swap": 2570, "molt_day": 4, "rested": true }, true),
		_with("top", ["rested"], false),
		_with("measured", ["up"], "second"), _with("measured", ["swap_wrong"], 1), _with("measured", ["swap_wrong"], 9999),
		_with("measured", ["up"], "second").merged({ "swap_wrong": 2000, "recorder_from": 5 }, true),
		_with("measured", ["swap"], 2570),
		_with("ordered", ["wrong"], { "f1": 0, "f2": 0, "f3": 0, "f4": 0, "f5": 0 }),
		_with("ordered", ["wrong"], { "f1": 9999, "f2": 9999, "f3": 9999, "f4": 9999, "f5": 9999 }),
		_with("running", ["stops"], ["f3"]), _with("running", ["stops"], ["f5", "f4", "f3", "f2", "f1", "lobby"]),
	]:
		if ElevatorCase.problem(state) != "":
			return "%s Refused: %s" % [ElevatorCase.problem(state), state]
	return ""


## A height changed in the data later on must not turn away a farm that was saved before.
func test_a_saved_sheet_is_not_held_against_the_data() -> String:
	var problems: Array = []
	var places: Dictionary = DataManager._raw[&"elevator"]["places"]
	var held: Dictionary = places.duplicate()
	for moved: int in [0, 1000]:
		for place: String in _sheet():
			places[place] = held[place] + moved
		for place: String in _sheet():
			for by: int in [-121, -120, 120, 121]:
				var why: String = ElevatorCase.problem(_with("measured", ["sheet", place], HEIGHTS[place] + by))
				if (why == "") != (absi(by) == 120):
					problems.append("%s saved %d m out, with the data moved by %d: '%s'." % [place, by, moved, why])
	places.merge(held, true)
	return _first(problems)


func test_mend_brings_the_future_back() -> String:
	var gs: GameStateScript = _farm()
	var got: String = _guarded(func() -> String:
		GameClock.elapsed_days = 2.25  # Noon of day 3.
		var now: int = 2 * DAY + NOON
		var told: Array[int] = []
		gs.elevator_changed.connect(func() -> void: told.append(1))
		var past: Dictionary = _state("ordered")
		past["readings"] = [_row("f1", "first", 5), _row("f1", "first", now)]
		var state: Callable = func(key: String, value: Variant) -> Dictionary:
			var out: Dictionary = past.duplicate(true)
			out[key] = value
			return out
		var agreed: Dictionary = _state("agreed")
		agreed["readings"] = []
		var agreed_now: Dictionary = agreed.duplicate(true)
		# Tomorrow is the latest it can be: she turns over then when all was said after 18:00.
		agreed["molt_day"] = 5
		agreed_now["molt_day"] = 4
		var late_rows: Array = [_row("f1", "first", 5), _row("lobby", "first", now + 1), _row("f1", "first", now)]
		var ahead: Dictionary = past.duplicate(true)
		ahead["readings"] = late_rows.duplicate(true)
		ahead["front_from"] = now + 9
		ahead["car"]["left"] = 7.0
		var behind: Dictionary = past.duplicate(true)
		behind["front_from"] = now
		behind["car"]["left"] = 2.25
		for case: Array in [
			[past, past], [_state(""), _state("")],
			[state.call("readings", late_rows.duplicate(true)), past],
			[state.call("recorder_from", now + 1), state.call("recorder_from", now)],
			[state.call("front_from", now + 1), state.call("front_from", now)],
			[state.call("second_at", "p2"), past],
			[state.call("car", { "from": "f1", "to": "f2", "left": 2.26 }), state.call("car", { "from": "f1", "to": "f2", "left": 2.25 })],
			[agreed, agreed_now], [agreed_now, agreed_now],
			[ahead, behind],
		]:
			told.clear()
			gs.elevator_state = (case[0] as Dictionary).duplicate(true)
			FarmCommands.guest = true
			var as_guest: bool = ElevatorCase.mend(gs)
			FarmCommands.guest = false
			if as_guest or gs.elevator_state != case[0] or not told.is_empty():
				return "A guest mended %s." % case[0]
			var changes: bool = case[0] != case[1]
			if ElevatorCase.mend(gs) != changes or gs.elevator_state != case[1]:
				return "%s was mended to %s." % [case[0], gs.elevator_state]
			if told.size() != (1 if changes else 0):
				return "Mending %s told %d times." % [case[0], told.size()]
			if ElevatorCase.problem(gs.elevator_state) != "":
				return "The mended state can't be saved: %s" % ElevatorCase.problem(gs.elevator_state)
			if ElevatorCase.mend(gs) or gs.elevator_state != case[1] or told.size() != (1 if changes else 0):
				return "Mending %s a second time did something." % case[1]
		return "")
	gs.free()
	return got


## The clock comes from the save, so the farm in memory can be weeks ahead of it.
func test_a_save_from_an_earlier_day_loads() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var got: String = _guarded(func() -> String:
		GameClock.elapsed_days = 5.25
		GameState.elevator_state = _state("agreed")
		var early: Dictionary = SaveGame.snapshot()
		GameState.elevator_state = _with("ordered", ["front_from"], 6 * DAY)
		var ahead: Dictionary = SaveGame.snapshot()
		GameClock.elapsed_days = 50.0
		GameState.elevator_state = _with("counted", ["car", "left"], 50.0)
		var why: String = SaveGame.restore(early)
		GameState.update_quests_on_load()
		if why != "" or GameState.elevator_state != _state("agreed"):
			return "The earlier save gives %s (%s)." % [GameState.elevator_state, why]
		# One with a time still to come loads too, and is put right, with or without known quests.
		for known: bool in [true, false]:
			GameClock.elapsed_days = 50.0
			why = SaveGame.restore(ahead)
			if why != "":
				return "A save with a front still to come was refused: %s" % why
			if not known:
				GameState.quests_known.clear()
			GameState.update_quests_on_load()
			if GameState.elevator_state != _with("ordered", ["front_from"], 5 * DAY + NOON):
				return "Opening the farm left %s." % GameState.elevator_state
		return "")
	var back: String = SaveGame.restore(held)
	return got if got != "" else back


func test_every_place_stays_inside_port_pa_through_a_front_and_day() -> String:
	for world_seed: int in SEEDS:
		# The front comes over again, so its low point has to meet every hour of the day.
		for front_from: int in [-1, 0, 60, 120, 180, 240, 300, 360, 420, 480]:
			for minute: int in range(0, 2 * DAY, 15):
				for place: String in HEIGHTS:
					for meter: String in ["first", "second"]:
						var pa: int = ElevatorCase.read_pa(world_seed, place, meter, true, minute, front_from)
						if pa < ElevatorCase.PORT_PA.x or pa > ElevatorCase.PORT_PA.y:
							return "%s (%s) at min %d, front %d: %d Pa outside PORT_PA %s." % [place, meter, minute, front_from, pa, ElevatorCase.PORT_PA]
	return ""
