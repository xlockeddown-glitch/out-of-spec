extends RefCounted
## The long hauls' rules (docs/design/belt_and_outer_moons.md sections 3 and 8, slice 47, the
## rules only): the belt and the outer moons as places, their windows out and home, the fare and
## supplies, the permit, the recovery flight, the loosened trip row check and a save round trip.
## Nothing is bookable yet: no hub scene, no command. Every GameState is freed and the clock is
## put back.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const STEP: float = 1.0 / 24.0
const SUPPLY: int = 30


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(474747)
	gs.local_player_id = HOST
	gs.credits = 500
	gs.set_meta(&"saved_clock", GameClock.elapsed_days)
	GameClock.elapsed_days = 0.0
	return gs


func _done(gs: GameStateScript) -> void:
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	gs.free()


## A haul that is allowed in every way but the one a test changes: lab 40, licensed, a rich
## wallet, one person, the permit held, the hub counted ready.
func _problem(place: String, t: float, credits: int = 5000, people: int = 1, held: int = 99, permitted: bool = true,
		hub_ready: bool = true, lab: int = 40) -> String:
	return Shuttle.haul_problem(place, lab, true, credits, people, t, hub_ready, 30, permitted, held)


# --- The places --------------------------------------------------------------------------

func test_the_belt_and_the_outer_moons_are_places_with_their_stays_and_the_belt_alone_has_a_hub() -> String:
	var problems: Array[String] = []
	if Shuttle.haul_nights(Shuttle.BELT) != 3 or Shuttle.haul_nights(Shuttle.OUTER_MOONS) != 4:
		problems.append("The belt is 3 nights and the outer moons 4: %d, %d" % [Shuttle.haul_nights(Shuttle.BELT), Shuttle.haul_nights(Shuttle.OUTER_MOONS)])
	for place: String in Shuttle.HAULS:
		if not ZoneData.has_zone(StringName(place)):
			problems.append("%s has no zone row" % place)
		if Shuttle.is_moon(place) or not Shuttle.is_long_haul(place):
			problems.append("%s is a long haul and not a moon (the day trips' and Deimos's list)" % place)
		if ZoneData.is_playable(StringName(place)) != (place == Shuttle.BELT):
			problems.append("%s: only the belt has a hub scene (slice 49)" % place)
		if Shuttle.haul_name(place) == "" or Shuttle.haul_name(place) == place:
			problems.append("%s has no name: '%s'" % [place, Shuttle.haul_name(place)])
	if Shuttle.is_long_haul(Shuttle.DEIMOS) or Shuttle.is_long_haul("nowhere"):
		problems.append("Deimos and a made-up name are no long haul")
	if Shuttle.data_problem() != "":
		problems.append("The shuttle's data: %s" % Shuttle.data_problem())
	return "\n".join(problems)


func test_nothing_is_bookable_without_a_hub_scene() -> String:
	var problems: Array[String] = []
	for place: String in Shuttle.HAULS:
		var open_at: float = float(Shuttle.haul_cycle(place)[2]) + 0.5
		if _problem(place, open_at) != "":
			problems.append("%s: with everything in order the haul is refused: %s" % [place, _problem(place, open_at)])
		var hub: String = _problem(place, open_at, 5000, 1, 99, true, ZoneData.is_playable(StringName(place)))
		var want: String = "" if place == Shuttle.BELT else Shuttle.text("no_hub_text") % Shuttle.haul_name(place)
		if hub != want:
			problems.append("%s: the last reason is the missing landing only with no hub scene (the belt has one since slice 49): '%s'" % [place, hub])
	return "\n".join(problems)


# --- Windows ------------------------------------------------------------------------------

func test_every_open_outbound_hour_comes_home_inside_a_return_window() -> String:
	var problems: Array[String] = []
	for place: String in Shuttle.HAULS:
		var open_hours: int = 0
		var t: float = 0.0
		while t < 90.0:
			if Shuttle.haul_open(place, t):
				open_hours += 1
				var back: float = Shuttle.haul_end(place, t)
				if not Shuttle.haul_return_open(place, back):
					problems.append("%s: leaving at %.4f lands at %.4f with no return window" % [place, t, back])
					break
				# The morning home is exactly the stay's nights on, and a whole day.
				if not is_equal_approx(back - floorf(t + 0.000001), float(Shuttle.haul_nights(place))):
					problems.append("%s: leaving at %.4f is home after %s nights, not %d" % [place, t, back - floorf(t), Shuttle.haul_nights(place)])
					break
			t += STEP
		if open_hours == 0:
			problems.append("%s never opens in 90 days" % place)
	return "\n".join(problems)


func test_the_windows_are_separate_open_a_set_share_of_each_period_and_the_edges_hold() -> String:
	var problems: Array[String] = []
	for place: String in Shuttle.HAULS:
		var c: Array[float] = Shuttle.haul_cycle(place)
		var back_start: float = c[2] + float(Shuttle.haul_nights(place))
		if Shuttle.haul_open(place, c[2] - STEP) and c[2] >= 1.0:
			problems.append("%s is open an hour before its window" % place)
		if not Shuttle.haul_open(place, c[2]) or not Shuttle.haul_open(place, c[2] + c[1] - STEP):
			problems.append("%s: the first and last hour of the window are open" % place)
		if Shuttle.haul_open(place, c[2] + c[1]):
			problems.append("%s: the window is shut at its end" % place)
		if Shuttle.haul_closes_at(place, c[2] + 0.1) != c[2] + c[1]:
			problems.append("%s: closes_at says %s" % [place, Shuttle.haul_closes_at(place, c[2] + 0.1)])
		if Shuttle.haul_closes_at(place, c[2] + c[1] + 0.1) != -1.0:
			problems.append("%s: a shut window has an end" % place)
		if not Shuttle.haul_open(place, c[2] + c[0]) or Shuttle.haul_open(place, c[2] + c[0] - STEP) and c[1] < c[0]:
			problems.append("%s: the window does not come round each period" % place)
		var nxt: Dictionary = Shuttle.haul_next_window(place, c[2] + 0.1)
		if float(nxt["start"]) != c[2] + c[0] or float(nxt["end"]) != c[2] + c[0] + c[1]:
			problems.append("%s: the next window after the first is %s" % [place, nxt])
		# Outbound and return are separate: the return window is the outbound one moved on by the stay.
		if Shuttle.haul_return_open(place, back_start - STEP) and back_start >= 1.0 + 0.0 and not Shuttle.haul_open(place, back_start - STEP):
			problems.append("%s: the return window opens early" % place)
		if not Shuttle.haul_return_open(place, back_start) or Shuttle.haul_return_open(place, back_start + c[1]):
			problems.append("%s: the return window is %s days from day %s" % [place, c[1], back_start])
	if Shuttle.haul_open("phobos", 0.5) or Shuttle.haul_return_open("nowhere", 0.5) or not Shuttle.haul_next_window("phobos", 0.0).is_empty():
		problems.append("A name that is no long haul has no window")
	return "\n".join(problems)


func test_the_window_line_says_open_or_when_next_and_the_plan_says_the_return() -> String:
	var problems: Array[String] = []
	var place: String = Shuttle.BELT
	var c: Array[float] = Shuttle.haul_cycle(place)
	var open: String = Shuttle.haul_window_line(place, c[2] + 0.25)
	if not open.contains("open") or not open.contains(Shuttle.haul_name(place)):
		problems.append("The open line: %s" % open)
	var shut: String = Shuttle.haul_window_line(place, c[2] + c[1] + 0.25)
	if not shut.contains("opens in") or not shut.contains("day %d" % (floori(c[2] + c[0]) + 1)):
		problems.append("The shut line says when it opens: %s" % shut)
	var plan: String = Shuttle.haul_plan_line(place, 1.25)
	if not plan.contains("3 nights") or not plan.contains("day 5 at 06:00"):
		problems.append("The plan shows the nights and the return morning (booked on day 2, home on day 5): %s" % plan)
	return "\n".join(problems)


# --- Fare, supplies, permit, the level ----------------------------------------------------

func test_fare_and_supplies_add_up_and_the_wallet_is_checked() -> String:
	var problems: Array[String] = []
	var belt: Dictionary = Shuttle.haul_cost(Shuttle.BELT, 2, 0)
	if int(belt["fare"]) != 2 * Shuttle.haul_fare(Shuttle.BELT) or int(belt["needed"]) != 6 or int(belt["buy"]) != 6 \
			or int(belt["supplies"]) != 6 * SUPPLY or int(belt["total"]) != int(belt["fare"]) + int(belt["supplies"]):
		problems.append("Belt for two with nothing held: %s" % belt)
	var held: Dictionary = Shuttle.haul_cost(Shuttle.BELT, 2, 4)
	if int(held["buy"]) != 2 or int(held["supplies"]) != 2 * SUPPLY:
		problems.append("Four nights held leave two to buy: %s" % held)
	var plenty: Dictionary = Shuttle.haul_cost(Shuttle.OUTER_MOONS, 1, 99)
	if int(plenty["buy"]) != 0 or int(plenty["supplies"]) != 0 or int(plenty["total"]) != Shuttle.haul_fare(Shuttle.OUTER_MOONS):
		problems.append("Supplies enough: fare only: %s" % plenty)
	if Shuttle.haul_fare(Shuttle.OUTER_MOONS) <= Shuttle.haul_fare(Shuttle.BELT):
		problems.append("The outer moons cost more than the belt")
	var t: float = float(Shuttle.haul_cycle(Shuttle.BELT)[2]) + 0.5
	var total: int = int(belt["total"])
	if _problem(Shuttle.BELT, t, total, 2, 0) != "":
		problems.append("The exact total is enough: %s" % _problem(Shuttle.BELT, t, total, 2, 0))
	var short: String = _problem(Shuttle.BELT, t, total - 1, 2, 0)
	if short == "" or not short.contains(str(total)):
		problems.append("One credit short is refused with the price: %s" % short)
	return "\n".join(problems)


func test_the_permit_is_needed_and_the_level_only_warns() -> String:
	var problems: Array[String] = []
	var t: float = float(Shuttle.haul_cycle(Shuttle.OUTER_MOONS)[2]) + 0.5
	var no_permit: String = _problem(Shuttle.OUTER_MOONS, t, 5000, 1, 99, false)
	if no_permit == "" or not no_permit.contains("permit"):
		problems.append("No permit is refused: %s" % no_permit)
	# The level never walls: a low lab level with the permit flag set goes through.
	if Shuttle.haul_problem(Shuttle.BELT, 25, true, 5000, 1, t, true, 30, true, 99) != "":
		problems.append("A level below the zone's band is not a wall")
	for place: String in Shuttle.HAULS:
		var start: int = ZoneData.band(StringName(place)).x
		var warn: String = Shuttle.haul_warning(place, 1)
		if start > 1 and (warn == "" or not warn.contains("Recommended lab level")):
			problems.append("%s: lab 1 gets a warning: '%s'" % [place, warn])
		if Shuttle.haul_warning(place, maxi(start, 1)) != "":
			problems.append("%s: the band's own level is not warned" % place)
		if Shuttle.text(place + "/warn_extra") != "" and start > 1 and not warn.contains(Shuttle.text(place + "/warn_extra")):
			problems.append("%s: the warning has no zone words" % place)
	if Shuttle.haul_warning("phobos", 1) != "":
		problems.append("A moon has no long haul warning")
	return "\n".join(problems)


func test_the_other_reasons_come_in_order() -> String:
	var problems: Array[String] = []
	var place: String = Shuttle.BELT
	var open_at: float = float(Shuttle.haul_cycle(place)[2]) + 0.5
	var shut_at: float = open_at + float(Shuttle.haul_cycle(place)[1])
	if _problem("phobos", open_at) != Shuttle.text("no_moon_text"):
		problems.append("A place that is no haul")
	if _problem(place, open_at, 5000, 99) == "" or _problem(place, open_at, 5000, 0) == "":
		problems.append("A bad party is refused")
	if Shuttle.haul_problem(place, 5, false, 5000, 1, open_at, true, 30, true, 99) == "":
		problems.append("No license is refused")
	if _problem(place, shut_at) == "" or not _problem(place, shut_at).contains("opens in"):
		problems.append("A shut window is refused with the next one: %s" % _problem(place, shut_at))
	# 02:00 to 06:00 books nothing: the last fraction of the day.
	var late: float = floorf(open_at) + 0.9
	if not Shuttle.haul_open(place, late) or _problem(place, late) != Shuttle.text("expedition_closed_text"):
		problems.append("Booking hours are shut from 02:00: %s" % _problem(place, late))
	return "\n".join(problems)


# --- The recovery flight ------------------------------------------------------------------

func test_a_recovery_flight_costs_twice_the_fare_lands_next_morning_and_a_short_wallet_is_waived() -> String:
	var problems: Array[String] = []
	for place: String in Shuttle.HAULS:
		var fare: int = Shuttle.haul_fare(place)
		if Shuttle.recovery_price(place, 1) != 2 * fare or Shuttle.recovery_price(place, 3) != 6 * fare:
			problems.append("%s: twice the fare each: %d, %d" % [place, Shuttle.recovery_price(place, 1), Shuttle.recovery_price(place, 3)])
		var price: int = Shuttle.recovery_price(place, 2)
		for wallet: int in [0, 1, price - 1, price, price + 1, 100000]:
			var cost: Dictionary = Shuttle.recovery_cost(place, 2, wallet)
			var charged: int = int(cost["charged"])
			if charged < 0 or charged > wallet or charged > price or charged + int(cost["waived"]) != price:
				problems.append("%s: wallet %d: %s" % [place, wallet, cost])
			if wallet - charged < 0:
				problems.append("%s: wallet %d goes below 0" % [place, wallet])
			if wallet >= price and (charged != price or int(cost["waived"]) != 0):
				problems.append("%s: a wallet that covers it pays in full: %s" % [place, cost])
			if wallet < price and charged != wallet:
				problems.append("%s: a short wallet gives what it has: %s" % [place, cost])
		if int(Shuttle.recovery_cost(place, 2, 0)["charged"]) != 0:
			problems.append("%s: an empty wallet pays nothing" % place)
		if int(Shuttle.recovery_cost(place, 0, 50)["price"]) != 0:
			problems.append("%s: no one going costs nothing" % place)
	# Landing: 06:00 next morning, or the return morning if that is sooner.
	if not is_equal_approx(Shuttle.recovery_landing(1.4, 4.0), 2.0) or not is_equal_approx(Shuttle.recovery_landing(3.4, 4.0), 4.0) \
			or not is_equal_approx(Shuttle.recovery_landing(3.9, 4.0), 4.0):
		problems.append("Landing: %s %s %s" % [Shuttle.recovery_landing(1.4, 4.0), Shuttle.recovery_landing(3.4, 4.0), Shuttle.recovery_landing(3.9, 4.0)])
	var place: String = Shuttle.BELT
	var price: int = Shuttle.recovery_price(place, 1)
	var paid: String = Shuttle.recovery_line(place, 1, 5000, 1.4, 4.0)
	if not paid.contains(str(price)) or paid.contains("waives"):
		problems.append("The line for a full wallet: %s" % paid)
	var waived: String = Shuttle.recovery_line(place, 1, 100, 1.4, 4.0)
	if not waived.contains("waives") or not waived.contains(str(price - 100)):
		problems.append("The line for a short wallet says the waived part: %s" % waived)
	return "\n".join(problems)


# --- The check on a trip row --------------------------------------------------------------

func test_the_validator_accepts_the_new_rows_and_rejects_a_malformed_one() -> String:
	var problems: Array[String] = []
	for place: String in Shuttle.HAULS:
		if Shuttle.trip_shape_problem({ "moon": place, "ends_at": 4.0, "expedition": true }) != "":
			problems.append("%s: a haul row is refused: %s" % [place, Shuttle.trip_shape_problem({ "moon": place, "ends_at": 4.0, "expedition": true })])
		var bad: Array = [
			{ "moon": place, "ends_at": 4.0 },
			{ "moon": place, "ends_at": 4.0, "expedition": false },
			{ "moon": place, "ends_at": 4.0, "expedition": true, "extra": 1 },
			{ "moon": place, "expedition": true },
			{ "moon": place, "ends_at": -1.0, "expedition": true },
			{ "moon": place, "ends_at": NAN, "expedition": true },
			{ "moon": place, "ends_at": INF, "expedition": true },
			{ "moon": place, "ends_at": "4", "expedition": true },
			{ "moon": place, "ends_at": 4, "expedition": true },
			{ "moon": 5, "ends_at": 4.0, "expedition": true },
		]
		for row: Dictionary in bad:
			if Shuttle.trip_shape_problem(row) == "":
				problems.append("%s: a bad row is accepted: %s" % [place, row])
	for row: Variant in [
			{ "moon": "mars_core", "ends_at": 4.0, "expedition": true },
			{ "moon": "", "ends_at": 4.0, "expedition": true },
			{ "moon": Shuttle.PHOBOS, "ends_at": 4.0, "expedition": true },
			"asteroid_belt", null, [], 3]:
		if Shuttle.trip_shape_problem(row) == "":
			problems.append("A row that is no trip is accepted: %s" % [row])
	# What was well-formed before still is.
	if Shuttle.trip_shape_problem({ "moon": Shuttle.PHOBOS, "ends_at": 6.0 }) != "" \
			or Shuttle.trip_shape_problem({ "moon": Shuttle.DEIMOS, "ends_at": 6.0, "expedition": true }) != "":
		problems.append("A Phobos day trip and a Deimos expedition stay well-formed")
	return "\n".join(problems)


func test_the_data_check_rejects_a_bad_window_and_puts_the_data_back() -> String:
	var problems: Array[String] = []
	var table: Dictionary = DataManager._raw[&"economy"]["shuttle"]
	var belt: Dictionary = table[Shuttle.BELT]
	var cases: Array = [["window_days", 0], ["period_days", 3], ["stay_nights", 0], ["stay_nights", 9], ["window_days", 2.5],
		["offset_days", -1], ["fare_credits", 0], ["fare_credits", "150"], ["period_days", null]]
	for case: Array in cases:
		var was: Variant = belt[case[0]]
		belt[case[0]] = case[1]
		if Shuttle.haul_data_problem() == "":
			problems.append("%s = %s is accepted" % [case[0], case[1]])
		belt[case[0]] = was
	var times: Variant = table["recovery_times"]
	table["recovery_times"] = 0
	if Shuttle.haul_data_problem() == "":
		problems.append("A recovery flight cheaper than the fare is accepted")
	table["recovery_times"] = times
	if Shuttle.data_problem() != "":
		problems.append("The data was not put back: %s" % Shuttle.data_problem())
	return "\n".join(problems)


# --- The save -----------------------------------------------------------------------------

func test_a_long_haul_row_survives_a_save_and_an_old_save_loads() -> String:
	var gs: GameStateScript = _state()
	gs.shuttle_trips[HOST] = { "moon": Shuttle.BELT, "ends_at": 4.0, "expedition": true }
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var problems: Array[String] = []
	if gs.farm_dict_problem(data) != "":
		problems.append("The farm with a belt row is refused: %s" % gs.farm_dict_problem(data))
	var back: GameStateScript = _state()
	GameClock.elapsed_days = 2.0
	if back.farm_from_dict(data) != "" or not Shuttle.is_expedition(back.shuttle_trips.get(HOST)) \
			or str(back.shuttle_trips[HOST]["moon"]) != Shuttle.BELT or float(back.shuttle_trips[HOST]["ends_at"]) != 4.0:
		problems.append("A save keeps the belt row: %s" % [back.shuttle_trips])
	var again: Dictionary = bytes_to_var(var_to_bytes(back.farm_to_dict()))
	if again.get("shuttle_trips") != data.get("shuttle_trips"):
		problems.append("The row changed on a second save: %s vs %s" % [again.get("shuttle_trips"), data.get("shuttle_trips")])
	# An outer moons row is the same.
	data["shuttle_trips"] = { HOST: { "moon": Shuttle.OUTER_MOONS, "ends_at": 5.0, "expedition": true } }
	var outer: GameStateScript = _state()
	if outer.farm_from_dict(data) != "":
		problems.append("An outer moons row is refused: %s" % outer.farm_dict_problem(data))
	# No new field in the save: its keys are the old ones.
	if data.has("haul_trips") or data.has("long_hauls") or data.has("recovery_flights"):
		problems.append("The save grew a field")
	# A malformed haul row stops the load.
	data["shuttle_trips"] = { HOST: { "moon": Shuttle.BELT, "ends_at": -3.0, "expedition": true } }
	if gs.farm_dict_problem(data) == "":
		problems.append("A belt row with a bad end loads")
	data["shuttle_trips"] = { HOST: { "moon": Shuttle.BELT, "ends_at": 4.0 } }
	if gs.farm_dict_problem(data) == "":
		problems.append("A belt day trip row loads")
	# The protocol is untouched.
	if CoopSession.PROTOCOL != 64:
		problems.append("The protocol is %d, not 64." % CoopSession.PROTOCOL)
	back.free()
	outer.free()
	_done(gs)
	return "\n".join(problems)
