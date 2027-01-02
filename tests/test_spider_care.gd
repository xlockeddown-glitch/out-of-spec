extends RefCounted
## Food and water for the dome's tarantulas (SpiderCare, SpiderDish, FeederBox): who eats, who says no,
## what being late costs, the sitter, saves, two players, and that everything stays inside the glass.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const FitTest: GDScript = preload("res://tests/test_tarantula_fit.gd")
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
const HOST: String = GameState.HOST_PLAYER_ID
const GUEST: String = "player_2"
const COBALT: String = "cobalt_sentinel"
const REDKNEE: String = "mexican_redknee"
## Day 21, 20:24: they eat at once.
const NIGHT: float = 20.6
## Day 21, 13:12.
const NOON: float = 20.3


# --- Setup -------------------------------------------------------------------------

func _farm() -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(515151)
	farm.local_player_id = HOST
	farm.credits = 100
	return farm


## A farm at `at` elapsed days, everyone fed and watered then.
func _with_farm(body: Callable, at: float = NIGHT, caught: Array = [COBALT]) -> String:
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = at
	FarmCommands.guest = false
	var farm: GameStateScript = _farm()
	for id: String in caught:
		farm.catch_species(id)
	farm.player_places[HOST] = [ZonePresence.DOME, 0]
	SpiderCare.settle(farm)
	var out: Variant = body.call(farm)
	farm.free()
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


## `days` go by in one jump, dawns included, as GameClock.advance() does it.
func _pass(farm: GameStateScript, days: float) -> void:
	var end: float = GameClock.elapsed_days + days
	while floorf(end) > floorf(GameClock.elapsed_days):
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
		SpiderCare.tick(farm)
		SpiderCare.dawn(farm, GameClock.get_day_index())
	GameClock.elapsed_days = end
	SpiderCare.tick(farm)


func _days(key: String) -> int:
	return int(SpiderCare.num(key))


## The phone lines of the spider round among the newest `since`.
func _round_lines(farm: GameStateScript, since: int) -> Array:
	return farm.phone_log.slice(maxi(farm.phone_log.size() - (farm.phone_count - since), 0)).filter(
		func(text: String) -> bool: return text.begins_with(SpiderCare.line("phone")))


# --- Food --------------------------------------------------------------------------

func test_a_hungry_one_takes_a_roach_for_its_price_and_only_one() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_pass(farm, _days("feed_days"))
		if not SpiderCare.is_hungry(farm, COBALT):
			return "She should be hungry after %d d." % _days("feed_days")
		if farm.feed_spider(COBALT) != "" or farm.credits != 100 - _days("feed_credits"):
			return "She takes it for its price: %d CR left." % farm.credits
		if SpiderCare.is_hungry(farm, COBALT) or not SpiderCare.has_meal(farm, COBALT):
			return "Fed, she isn't hungry, and the roach is in there."
		# The second player's press in the same second.
		if farm.feed_spider(COBALT) != SpiderCare.line("one_already") or farm.credits != 100 - _days("feed_credits"):
			return "Two presses feed her once."
		_pass(farm, SpiderCare.num("stalk_days") + 0.001)
		return "" if not SpiderCare.has_meal(farm, COBALT) and (farm.spider_care["eats"] as Dictionary).is_empty() else "She has eaten it by now.")


func test_the_edges_of_hungry_willing_and_full() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		for case: Array in [[_days("willing_days") - 1, false, false], [_days("willing_days"), false, true], [_days("feed_days") - 1, false, true], [_days("feed_days"), true, true]]:
			farm.spider_care["fed"][COBALT] = GameClock.elapsed_days - case[0]
			farm.spider_care["eats"].clear()
			farm.spider_care["loose"].clear()
			if SpiderCare.is_hungry(farm, COBALT) != case[1]:
				return "%d d after a meal, hungry must be %s." % [case[0], case[1]]
			var before: int = farm.credits
			var took: bool = farm.feed_spider(COBALT) == ""
			if took != case[2] or (farm.credits < before) != case[2]:
				return "%d d after a meal she %s it, %d CR paid." % [case[0], "took" if took else "refused", before - farm.credits]
		return "")


func test_a_full_one_lets_it_walk_and_it_is_gone_in_the_morning() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var said: String = farm.feed_spider(REDKNEE)
		if said != SpiderCare.line("full") % "Mexican Redknee" or farm.credits != 100:
			return "Full, she lets it walk and nothing is paid: %s." % said
		if not SpiderCare.has_loose(farm, REDKNEE) or farm.feed_spider(REDKNEE) != SpiderCare.line("one_already"):
			return "It is in there, and a second one isn't put in."
		_pass(farm, 0.3)
		if not SpiderCare.has_loose(farm, REDKNEE):
			return "It walks about all night."
		_pass(farm, 0.2)
		return "" if not SpiderCare.has_loose(farm, REDKNEE) and (farm.spider_care["loose"] as Dictionary).is_empty() else "In the morning it is back in the box.")


## A live roach can hurt one near her molt, so it never goes in, however hungry the count makes her.
func test_near_a_molt_no_roach_goes_in() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_pass(farm, _days("feed_days"))
		for tank: String in [COBALT, SpiderCare.MAIN]:
			var id: String = SpiderCare.species_of(farm, tank)
			# Near it, on her back, and soft after it.
			for ago: float in [Molts.length(id) - 1.0, Molts.length(id) - 0.05, 0.4]:
				farm.last_molts[id] = GameClock.elapsed_days - ago
				if farm.feed_spider(tank) != SpiderCare.line("off_food") % SpiderCare.name_of(farm, tank):
					return "%s must be off her food %.2f d after a molt." % [tank, ago]
				if SpiderCare.has_loose(farm, tank) or SpiderCare.has_meal(farm, tank) or farm.credits != 100:
					return "No roach goes in with %s, and nothing is paid." % tank
				if tank in SpiderCare.hungry(farm):
					return "%s wouldn't eat, so she is on nobody's round." % tank
		farm.last_molts[COBALT] = GameClock.elapsed_days - 3.0
		return "" if farm.feed_spider(COBALT) == "" else "After it she eats.")


func test_nobody_else_is_fed() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		for tank: String in ["nobody", "", "crystal_weaver", "curlyhair"]:
			if farm.feed_spider(tank) != SpiderCare.line("nobody"):
				return "'%s' is no tank with somebody in it." % tank
		_pass(farm, _days("feed_days"))
		farm.credits = _days("feed_credits") - 1
		if not farm.feed_spider(COBALT).begins_with("A feed costs") or farm.credits < 0 or SpiderCare.has_meal(farm, COBALT):
			return "A short wallet buys no roach."
		return "")


## She hunts at dusk or in the night. By day most wait, and the same one gives one answer all day.
func test_by_day_most_wait_for_dusk() -> String:
	var waited: int = 0
	var tanks: Array = [SpiderCare.MAIN] + SpiderCare.ON_SHOW + GameState.CATCHABLE.map(func(id: StringName) -> String: return String(id))
	for day: int in range(1, 31):
		for tank: String in tanks:
			var noon: float = GameClock.elapsed_at_hour(day, 13.0)
			var at: float = SpiderCare.eats_at(tank, noon)
			var dusk: float = GameClock.elapsed_at_hour(day, SpiderCare.num("dusk_hour"))
			if at >= dusk:
				waited += 1
				if at > dusk + SpiderCare.num("dusk_spread_hours") / 24.0 + 0.0001:
					return "%s would eat at %.3f, dusk is %.3f." % [tank, at, dusk]
			elif not is_equal_approx(at, noon + SpiderCare.num("stalk_days")):
				return "%s eats now or at dusk, not at %.3f." % [tank, at]
			if (at >= dusk) != SpiderCare.waits_for_dusk(tank, day, 9.0):
				return "%s must give one answer all day." % tank
			for night: float in [18.0, 23.0, 3.0]:
				var then: float = GameClock.elapsed_at_hour(day, night)
				if not is_equal_approx(SpiderCare.eats_at(tank, then), then + SpiderCare.num("stalk_days")):
					return "At %d h %s eats at once." % [night, tank]
	var part: float = float(waited) / (30 * tanks.size())
	return "" if absf(part - SpiderCare.num("waits_by_day")) < 0.1 else "%.2f of them waited." % part


# --- Water -------------------------------------------------------------------------

func test_one_press_fills_every_dish_and_they_go_down() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		if SpiderCare.water_level(farm) != 1.0 or farm.fill_dishes() != SpiderCare.line("dishes_full"):
			return "Filled today, they are full."
		var last: float = 1.0
		for day: int in _days("water_days") * _days("overdue_times"):
			if SpiderCare.water_is_due(farm) != (day >= _days("water_days")):
				return "On day %d after filling, due must be %s." % [day, day >= _days("water_days")]
			_pass(farm, 1.0)
			if SpiderCare.water_level(farm) >= last:
				return "The level must go down."
			last = SpiderCare.water_level(farm)
		if not is_zero_approx(last):
			return "Twice the time and they are dry: %.2f." % last
		var before: int = farm.credits
		return "" if farm.fill_dishes() == "" and SpiderCare.water_level(farm) == 1.0 and farm.credits == before else "One press fills them, free.")


# --- What being late costs -----------------------------------------------------------

func test_the_silk_is_as_before_when_cared_for_and_a_tenth_slower_only_when_well_overdue() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			farm.get_sensor(id).error = 0.0
		var step: float = 0.001
		var plain: float = step / farm.tank_molt_days(COBALT)
		var twice_food: int = _days("feed_days") * _days("overdue_times")
		var twice_water: int = _days("water_days") * _days("overdue_times")
		for case: Array in [[0, 0, 1.0], [twice_food - 1, twice_water - 1, 1.0], [twice_food, 0, 0.9], [0, twice_water, 0.9], [twice_food, twice_water, 0.9], [60, 60, 0.9]]:
			farm.spider_care["water"] = maxf(GameClock.elapsed_days - case[1], 0.0)
			for tank: String in [COBALT, SpiderCare.MAIN]:
				farm.spider_care["fed"][tank] = maxf(GameClock.elapsed_days - case[0], 0.0)
			farm.molt_progress = 0.0
			farm.enclosures[COBALT]["molt_progress"] = 0.0
			farm._tick_molt(step)
			for got: float in [farm.enclosures[COBALT]["molt_progress"] / plain, farm.molt_progress / (step / farm.tank_molt_days("main"))]:
				if not is_equal_approx(got, case[2]):
					return "Food %d d and water %d d ago: %.3f of the pace, want %.1f." % [case[0], case[1], got, case[2]]
			if farm.substrate_line("main") != "":
				return "The bed's line says nothing of it."
		return "", 80.6)


func test_off_her_food_she_is_not_late_for_it() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		farm.spider_care["fed"][COBALT] = GameClock.elapsed_days - 15.0
		if SpiderCare.pace(farm, COBALT) >= 1.0:
			return "Late, she is slower."
		farm.last_molts[COBALT] = GameClock.elapsed_days - Molts.length(COBALT) + 1.0
		if SpiderCare.pace(farm, COBALT) != 1.0:
			return "She won't eat now, so nobody is late."
		if SpiderCare.is_hungry(farm, COBALT) or COBALT in SpiderCare.hungry(farm):
			return "Near a molt she is off her food, so no sign may call her hungry."
		farm.last_molts[COBALT] = GameClock.elapsed_days - 3.0
		return "" if SpiderCare.is_hungry(farm, COBALT) else "Hard again, she is hungry.")


## One who was off her food on the morning she fell due is named on the first one she would eat.
func test_the_round_names_her_once_she_eats_again() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var since: int = farm.phone_count
		farm.spider_care["fed"][COBALT] = GameClock.elapsed_days - 5.0
		farm.last_molts[COBALT] = GameClock.elapsed_days - Molts.length(COBALT) + 0.5
		_pass(farm, 1.4)
		if _round_lines(farm, since).any(func(text: String) -> bool: return text.contains("Cobalt")):
			return "Soft, she isn't hungry yet: %s" % [_round_lines(farm, since)]
		for day: int in 4:
			_pass(farm, 1.0)
		var named: Array = _round_lines(farm, since).filter(func(text: String) -> bool: return text.contains("Cobalt"))
		return "" if named.size() == 1 else "Hard again, she is named once: %s" % [named])


## A dry dish moves nobody who is on her back or soft.
func test_in_a_molt_she_does_not_go_to_her_dish() -> String:
	return await _with_dome(func(dome: Node) -> String:
		var dish: SpiderDish = dome.get_node("SentinelTank/SpiderDish")
		GameClock.elapsed_days = NIGHT + _days("water_days") * _days("overdue_times")
		var home: Transform3D = dish._body.transform
		for ago: float in [Molts.length(COBALT) - 0.05, 0.4]:
			GameState.last_molts[COBALT] = GameClock.elapsed_days - ago
			for i: int in 30:
				dish._process(0.1)
			if SpiderCare.is_waiting_by_dish(GameState, COBALT) or not dish._body.transform.is_equal_approx(home):
				return "%.2f d after a molt she got up for a drink." % ago
		GameState.last_molts[COBALT] = GameClock.elapsed_days - 3.0
		return "" if SpiderCare.is_waiting_by_dish(GameState, COBALT) else "Hard again, she waits by it.")


# --- The phone and the sitter ---------------------------------------------------------

func test_each_round_is_said_once() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var since: int = farm.phone_count
		_pass(farm, 30.0)
		var lines: Array = _round_lines(farm, since)
		var of_water: Array = lines.filter(func(text: String) -> bool: return text.contains("dishes"))
		var of_cobalt: Array = lines.filter(func(text: String) -> bool: return text.contains("Cobalt"))
		if lines.size() != 2 or of_water.size() != 1 or of_cobalt.size() != 1:
			return "In 30 days with no care: one line for the dishes, one for the food. Got %s." % [lines]
		return "" if (of_cobalt[0] as String).contains("The Curlyhair, the Mexican Redknee, the Brazilian Black and the Cobalt Sentinel are hungry.") else of_cobalt[0])


func test_the_sitter_does_both_rounds_at_the_players_price() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_pass(farm, _days("feed_days"))
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
		var day: int = GameClock.get_day_index()
		farm.lab_sitter = LabSitter.new_booking(day)
		var since: int = farm.phone_count
		farm._open_lab_sitter(day)
		if not SpiderCare.hungry(farm).is_empty() or SpiderCare.water_level(farm) != 1.0 or farm.credits != 100 - 4 * _days("feed_credits"):
			return "Four fed and the dishes filled: %s, %d CR." % [SpiderCare.hungry(farm), farm.credits]
		SpiderCare.dawn(farm, day)
		if not _round_lines(farm, since).is_empty():
			return "What she has done isn't asked for."
		var said: Callable = func() -> Array: return farm.phone_log.filter(func(text: String) -> bool: return text.contains("the spider round"))
		if said.call().size() != 1 or not str(said.call()[0]).contains("a roach each for the Curlyhair, the Mexican Redknee"):
			return "One line says what she did: %s." % [said.call()]
		farm._open_lab_sitter(day)
		if said.call().size() != 1:
			return "A second look finds nothing to do."
		farm.credits = _days("feed_credits")
		for tank: String in SpiderCare.tanks(farm):
			farm.spider_care["fed"][tank] = GameClock.elapsed_days - 8.0
			farm.spider_care["eats"].erase(tank)
		farm._open_lab_sitter(day)
		return "" if farm.credits == 0 and SpiderCare.hungry(farm).size() == 3 and str(farm.phone_log[-1]).contains("too short") else "A short wallet feeds one: %s." % farm.phone_log[-1])


# --- Saves and other tanks -------------------------------------------------------------

func test_an_old_save_opens_with_nobody_waiting() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		farm.spider_care = {}
		var save: Dictionary = farm.farm_to_dict()
		save.erase("spider_care")
		var other: GameStateScript = _farm()
		var problem: String = other.farm_from_dict(save)
		if problem == "" and (not SpiderCare.hungry(other).is_empty() or SpiderCare.water_level(other) != 1.0):
			problem = "Before the first look nobody is hungry either."
		SpiderCare.tick(other)
		if problem == "" and (not SpiderCare.hungry(other).is_empty() or SpiderCare.water_level(other) != 1.0 or not (other.spider_care["eats"] as Dictionary).is_empty()):
			problem = "An old save opens fed and watered: %s." % other.spider_care
		if problem == "" and SpiderCare.tanks(other).any(func(tank: String) -> bool: return SpiderCare.days_since_fed(other, tank) >= _days("willing_days")):
			problem = "Nobody even wants a snack today."
		# Not all of fourteen on one morning.
		var most: int = 0
		for day: int in 8:
			var now: int = SpiderCare.tanks(other).filter(func(tank: String) -> bool: return SpiderCare.days_since_fed(other, tank) + day == _days("feed_days")).size()
			most = maxi(most, now)
		if problem == "" and (SpiderCare.tanks(other).size() != 14 or most > 6):
			problem = "%d of %d are hungry on one day." % [most, SpiderCare.tanks(other).size()]
		other.free()
		return problem, 60.6, GameState.CATCHABLE.map(func(id: StringName) -> String: return String(id)))


func test_a_save_in_the_middle_of_a_meal_keeps_it_and_bad_ones_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_pass(farm, _days("feed_days"))
		farm.feed_spider(COBALT)
		farm.spider_care["loose"][REDKNEE] = GameClock.get_day_index()
		var save: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var other: GameStateScript = _farm()
		var problem: String = other.farm_from_dict(save)
		if problem == "" and (other.spider_care != farm.spider_care or not SpiderCare.has_meal(other, COBALT) or not SpiderCare.has_loose(other, REDKNEE)):
			problem = "The roaches must still be there: %s." % other.spider_care
		other.free()
		for change: Array in [["water", -1.0], ["water", NAN], ["water", 3], ["fed", []], ["fed", { "nobody": 1.0 }], ["fed", { COBALT: "x" }], ["eats", { COBALT: INF }],
				["loose", { COBALT: 0 }], ["loose", { COBALT: 1.5 }], ["away", ["nobody"]], ["away", {}]]:
			var bad: Dictionary = save.duplicate(true)
			bad["spider_care"][change[0]] = change[1]
			if problem == "" and farm.farm_dict_problem(bad) == "":
				problem = "A save with %s = %s must be refused." % change
		var short: Dictionary = save.duplicate(true)
		short["spider_care"].erase("away")
		if problem == "" and farm.farm_dict_problem(short) == "":
			problem = "A missing part must be refused."
		return problem)


func test_a_look_says_what_is_in_there() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		if SpiderCare.look_text(farm, REDKNEE) != "":
			return "With all well a look adds nothing."
		farm.feed_spider(REDKNEE)
		if SpiderCare.look_text(farm, REDKNEE) != SpiderCare.line("look_ignored"):
			return SpiderCare.look_text(farm, REDKNEE)
		farm.spider_care["loose"].clear()
		farm.spider_care["eats"][REDKNEE] = GameClock.elapsed_days + 0.01
		if SpiderCare.look_text(farm, REDKNEE) != SpiderCare.line("look_meal"):
			return "At night she isn't waiting for dusk: " + SpiderCare.look_text(farm, REDKNEE)
		for day: int in range(30, 60):
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
			farm.spider_care["fed"][REDKNEE] = GameClock.elapsed_days
			farm.spider_care["eats"][REDKNEE] = SpiderCare.eats_at(REDKNEE, GameClock.elapsed_days)
			var waits: bool = float(farm.spider_care["eats"][REDKNEE]) > GameClock.elapsed_days + 0.1
			if SpiderCare.look_text(farm, REDKNEE).begins_with(SpiderCare.line("look_waiting")) != waits:
				return "Day %d, waiting %s: %s" % [day, waits, SpiderCare.look_text(farm, REDKNEE)]
		return "")


## The pairing tank has its own rules. Home again, she is hungry, but nobody has been late.
func test_one_in_the_pairing_tank_is_left_alone_and_comes_home_hungry() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_pass(farm, _days("feed_days"))
		farm.feed_spider(COBALT)
		farm.pairing_state["parents"] = [COBALT]
		_pass(farm, 0.001)
		if SpiderCare.has_meal(farm, COBALT) or farm.feed_spider(COBALT) != SpiderCare.line("away") % "Cobalt Sentinel":
			return "Her own tank is empty."
		_pass(farm, 20.0)
		if SpiderCare.is_hungry(farm, COBALT) or COBALT in SpiderCare.hungry(farm):
			return "Away, she is not on the round."
		farm.pairing_state["parents"] = []
		_pass(farm, 0.001)
		if not SpiderCare.is_hungry(farm, COBALT):
			return "She comes home hungry."
		farm.fill_dishes()
		return "" if SpiderCare.pace(farm, COBALT) == 1.0 and farm.feed_spider(COBALT) == "" else "She isn't late, and she eats.")


func test_a_new_catch_comes_fed() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_pass(farm, 5.0)
		farm.catch_species("crystal_weaver")
		if SpiderCare.days_since_fed(farm, "crystal_weaver") != 0:
			return "Before the clock's next step too."
		SpiderCare.tick(farm)
		return "" if SpiderCare.days_since_fed(farm, "crystal_weaver") == 0 and SpiderCare.days_since_fed(farm, COBALT) == 5 else "Only the new one is fed today.")


# --- Two players -----------------------------------------------------------------------

func test_a_guest_feeds_and_waters_through_the_host_and_everyone_sees_it() -> String:
	var held_guest: bool = FarmCommands.guest
	var box: Array = ["The coroutine did not finish."]
	var problem: String = _with_farm(func(host: GameStateScript) -> String:
		var run: Callable = func() -> void: box[0] = await _guest_round(host)
		run.call()
		return "")
	FarmCommands.guest = held_guest
	return problem if problem != "" else box[0]


func _guest_round(host: GameStateScript) -> String:
	_pass(host, _days("feed_days"))
	var server: Node = CommandsScript.new()
	server.state = host
	var guest: GameStateScript = _farm()
	guest.local_player_id = GUEST
	var client: Node = CommandsScript.new()
	client.state = guest
	client.guest = true
	client.remote = func(action: StringName, arguments: Array) -> Variant:
		FarmCommands.guest = false
		var answer: Variant = server.execute(GUEST, action, arguments)
		FarmCommands.guest = true
		return answer
	FarmCommands.guest = true
	var problem: String = FarmSync.join(FarmSync.capture(host), guest)
	var heard: Array[int] = [0]
	guest.spider_care_changed.connect(func() -> void: heard[0] += 1)
	host.player_places[GUEST] = [ZonePresence.FARM, 0]
	for ask: Array in [[&"feed_spider", [COBALT]], [&"fill_dishes", []]]:
		if problem == "" and await client.request(ask[0], ask[1]) != SpiderCare.line("not_here"):
			problem = "%s is done in the dome." % ask[0]
	host.player_places[GUEST] = [ZonePresence.DOME, 0]
	if problem == "" and (guest.feed_spider(COBALT) == "" or guest.fill_dishes() == ""):
		problem = "A guest's own copy decides nothing."
	if problem == "" and (await client.request(&"feed_spider", [COBALT]) != "" or host.credits != 100 - _days("feed_credits") or not SpiderCare.has_meal(host, COBALT)):
		problem = "The guest's feed is the host's, from the farm's wallet."
	# The host, in the same second.
	FarmCommands.guest = false
	if problem == "" and server.execute(HOST, &"feed_spider", [COBALT]) != SpiderCare.line("one_already"):
		problem = "Two players feed her once."
	FarmCommands.guest = true
	if problem == "" and (await client.request(&"fill_dishes") != "" or SpiderCare.water_level(host) != 1.0):
		problem = "The guest's round fills every dish."
	if problem == "":
		problem = FarmSync.update(FarmSync.capture(host), guest)
	if problem == "" and (guest.spider_care != host.spider_care or heard[0] != 1 or guest.credits != host.credits):
		problem = "The guest sees the host's tanks (%d told): %s." % [heard[0], guest.spider_care]
	FarmCommands.guest = false
	for node: Node in [client, server, guest]:
		node.free()
	return problem


# --- The dome ----------------------------------------------------------------------------

## A dome with every spider home, everyone fed and watered at `at`.
func _with_dome(body: Callable, at: float = NIGHT) -> String:
	var kept: Dictionary = SaveGame.snapshot()
	var held_guest: bool = FarmCommands.guest
	var held_place: Dictionary = GameState.player_places.duplicate(true)
	FarmCommands.guest = false
	GameState.new_farm()
	GameClock.elapsed_days = at
	for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
		GameState.get_sensor(id).error = 0.0
	for species: StringName in GameState.CATCHABLE:
		GameState.catch_species(String(species))
	SpiderCare.settle(GameState)
	GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
	var dome: Node = DOME.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var out: Variant = await body.call(dome)
	dome.free()
	Clickable.hovered = null
	FarmCommands.guest = held_guest
	var back: String = SaveGame.restore(kept)
	GameState.player_places = held_place
	var problem: String = out if out is String else "The test stopped early."
	return problem if problem != "" else back


func _dishes(dome: Node) -> Array[Node]:
	return dome.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is SpiderDish)


## Every place the roach walks, the dish, and the spider at each moment of the pounce, the meal and the
## way back, and by her dish: all inside the glass, at every tank size, in this run's look.
func test_dish_roach_and_pounce_stay_inside_every_tank() -> String:
	return await _with_dome(func(dome: Node) -> String:
		var fit: RefCounted = FitTest.new()
		var bad: Array[String] = []
		var dishes: Array[Node] = _dishes(dome)
		if dishes.size() != 14:
			return "%d of 14 tanks have a dish." % dishes.size()
		var measure: Callable = func(dish: SpiderDish, what: String, part: Node3D) -> void:
			var out: float = fit._outside_mm(part, dish._glass)
			if out > fit.SLACK_MM:
				# The engine's point-in-polygon can miss a point whose line meets a corner of the outline
				# exactly. A hair to the side it doesn't, and a leg that is really outside still is.
				part.position.x += 0.0003
				out = minf(out, fit._outside_mm(part, dish._glass))
				part.position.x -= 0.0003
			if out > fit.SLACK_MM:
				bad.append("%s, %s: %.0f mm" % [dish.tank, what, out])
		for dish: SpiderDish in dishes:
			dish._show_level(1.0)
			measure.call(dish, "dish", dish._bowl)
			for step: int in 9:
				GameState.spider_care["eats"][dish.tank] = NIGHT + SpiderDish.WALK_DAYS * maxf(step / 8.0, 0.001)
				dish._follow_meal()
				dish._move_roach()
				if not dish._roach.visible:
					return "%s has no roach to see." % dish.tank
				measure.call(dish, "roach at %d/8" % step, dish._roach)
			dish._eats = -1.0
			for t: float in [0.0, 0.1, 0.2, 0.31, 1.0, 3.6, 4.2, 5.0]:
				dish._strike = maxf(t, 0.0001)
				dish._move_her(0.0)
				measure.call(dish, "%.1f s into the pounce" % t, dish._body)
			dish._strike = -1.0
			dish._by_dish = true
			dish._dish_way = 1.0
			dish._move_her(0.0)
			measure.call(dish, "by the dish", dish._body)
			dish._by_dish = false
			dish._dish_way = 0.0
			dish._move_her(0.0)
		return "" if bad.is_empty() else "Outside the glass: " + ", ".join(bad.slice(0, 12)))


func test_she_turns_pounces_eats_and_goes_back_to_her_spot() -> String:
	return await _with_dome(func(dome: Node) -> String:
		var dish: SpiderDish = dome.get_node("RedkneeTank/SpiderDish")
		var home: Transform3D = dish._body.transform
		GameState.spider_care["fed"][REDKNEE] = NIGHT - 8.0
		if GameState.feed_spider(REDKNEE) != "":
			return "Setup: she must take it."
		dish._process(0.01)
		if not dish._roach.visible or dish._body.transform != home:
			return "The roach goes in and she stays still."
		var eats: float = GameState.spider_care["eats"][REDKNEE]
		GameClock.elapsed_days = eats - SpiderDish.TURN_DAYS * 0.1
		dish._process(0.01)
		var prey: Vector3 = dish._roach.global_position
		var facing: float = -dish._body.global_basis.z.normalized().dot(dish._body.global_position.direction_to(prey))
		if dish._body.position != home.origin or facing < 0.9:
			return "She turns to it on the spot (%.2f)." % facing
		GameClock.elapsed_days = eats + 0.0001
		SpiderCare.tick(GameState)
		dish._process(0.01)
		if dish._strike < 0.0:
			return "She pounces when the hour comes, though the farm has already dropped the meal."
		dish._process(SpiderDish.POUNCE_S / 2.0)
		if dish._body.position.y <= home.origin.y + 0.01:
			return "She jumps."
		dish._process(SpiderDish.POUNCE_S)
		dish._process(0.01)
		if dish._roach.visible or dish._body.global_position.distance_to(prey) > dish._span * 0.6:
			return "She lands on it, and it is gone."
		for i: int in 60:
			dish._process(0.1)
		return "" if dish._body.transform.is_equal_approx(home) and dish._strike < 0.0 else "She goes back to her own spot.")


func test_with_reduced_effects_she_walks_over() -> String:
	return await _with_dome(func(dome: Node) -> String:
		var held: bool = GameSettings.reduced_effects()
		GameSettings.set_reduced_effects(true)
		var dish: SpiderDish = dome.get_node("RedkneeTank/SpiderDish")
		var floor_y: float = dish._body.position.y
		dish._strike = 0.001
		var highest: float = 0.0
		for i: int in 11:
			dish._process(0.1)
			highest = maxf(highest, dish._body.position.y - floor_y)
		GameSettings.set_reduced_effects(held)
		return "" if highest < 0.001 else "She left the floor by %.3f m." % highest)


func test_a_meal_missed_in_a_skip_plays_nothing() -> String:
	return await _with_dome(func(dome: Node) -> String:
		var dish: SpiderDish = dome.get_node("RedkneeTank/SpiderDish")
		GameState.spider_care["eats"][REDKNEE] = NIGHT + 0.1
		dish._process(0.01)
		GameClock.elapsed_days = NIGHT + 0.4
		SpiderCare.tick(GameState)
		dish._process(0.01)
		return "" if dish._strike < 0.0 and not dish._roach.visible else "She ate it hours ago.")


func test_one_left_dry_sits_by_her_dish_until_it_is_filled() -> String:
	return await _with_dome(func(dome: Node) -> String:
		var bad: Array[String] = []
		GameClock.elapsed_days = NIGHT + _days("water_days") * _days("overdue_times")
		for dish: SpiderDish in _dishes(dome):
			var home: Vector3 = dish._body.global_position
			for i: int in 30:
				dish._process(0.1)
			var bowl: Vector3 = dish._bowl.global_position
			var way: Vector3 = (bowl - dish._body.global_position) * Vector3(1.0, 0.0, 1.0)
			# A burrower sits in the mouth of her burrow, right beside it, and turns half to it.
			var near: bool = dish._body.global_position.is_equal_approx(home) if TankRoom.is_deep(dish._glass) else way.length() < (bowl - home).length() - 0.01
			var faces: Vector3 = -dish._body.global_basis.z.normalized()
			if not near or faces.dot(way.normalized()) < (0.5 if TankRoom.is_deep(dish._glass) else 0.9):
				bad.append(dish.tank)
			# She is half turned to the front glass too, so a closer look sees her face.
			var front: Vector3 = (dish._at(Vector2(0.0, 1.0)) - dish._at(Vector2.ZERO)).normalized()
			if TankRoom.is_deep(dish._glass) and faces.dot(front) < 0.5:
				bad.append(dish.tank + " turned her back")
			GameState.spider_care["water"] = GameClock.elapsed_days
			for i: int in 30:
				dish._process(0.1)
			if not dish._body.global_position.is_equal_approx(home):
				bad.append(dish.tank + " did not go back")
			GameState.spider_care["water"] = NIGHT
		return "" if bad.is_empty() else "By her dish and back: " + ", ".join(bad))


func test_a_dry_burrower_stays_in_bed_by_day() -> String:
	return await _with_dome(func(dome: Node) -> String:
		var bad: Array[String] = []
		var deep: int = 0
		for dish: SpiderDish in _dishes(dome):
			if not TankRoom.is_deep(dish._glass):
				continue
			deep += 1
			var up: Transform3D = dish._body.transform
			dish._body.global_position.y -= dish._span
			var bed: Transform3D = dish._body.transform
			GameState.spider_care["water"] = GameClock.elapsed_days - _days("water_days") * _days("overdue_times")
			for i: int in 30:
				dish._process(0.1)
			if not dish._by_dish or not dish._body.transform.is_equal_approx(bed):
				bad.append(dish.tank)
			dish._body.transform = up
			GameState.spider_care["water"] = GameClock.elapsed_days
			dish._process(0.1)
		return "" if bad.is_empty() and deep > 0 else "Still in bed, of %d: %s" % [deep, ", ".join(bad)])


# --- The box and the tap --------------------------------------------------------------------

func test_the_cup_feeds_with_one_press_a_tank_and_goes_back_by_itself() -> String:
	return await _with_dome(func(dome: Node) -> String:
		var box: FeederBox = dome.get_node("FeederBox")
		var hint: Label = dome.get_node("%HintLabel")
		var redknee: Clickable = dome.get_node("RedkneeTank/Inspect")
		var usual: Array = [redknee.hint, redknee.verb]
		for tank: String in [REDKNEE, SpiderCare.MAIN]:
			GameState.spider_care["fed"][tank] = NIGHT - 8.0
		if box.clicks.size() != 14:
			return "The cup reaches %d of 14 tanks." % box.clicks.size()
		redknee.activate()
		if not hint.text.contains(SpiderCare.line("look_hungry").get_slice("%", 0)):
			return "A look at her says she's hungry: %s" % hint.text
		box.box_click.activate()
		if not box.carrying or redknee.verb != SpiderCare.line("feed_verb") or not redknee.hint.contains("hungry"):
			return "With the cup in hand the tank says Feed: %s." % redknee.hint
		var before: int = GameState.credits
		redknee.activate()
		if not SpiderCare.has_meal(GameState, REDKNEE) or GameState.credits != before - _days("feed_credits") or not box.carrying:
			return "One press feeds her."
		if not hint.text.contains("Mexican Redknee"):
			return "It is said: %s" % hint.text
		(dome.get_node("%TerrariumClick") as Clickable).activate()
		if box.carrying or not hint.text.contains(SpiderCare.line("nobody_left")):
			return "After the last hungry one the cup goes back: %s" % hint.text
		if [redknee.hint, redknee.verb] != usual or redknee.instead.is_valid():
			return "The tank is as it was: %s." % [[redknee.hint, redknee.verb]]
		box.box_click.activate()
		redknee.activate()
		if not hint.text.contains(SpiderCare.line("one_already")) or not box.carrying:
			return "Offered again: %s" % hint.text
		# One that is out of sight is not there to watch.
		GameState.spider_care["fed"][COBALT] = NIGHT - 8.0
		(dome.get_node("%SentinelTank") as Terrarium).tarantula.visible = false
		(dome.get_node("%SentinelClick") as Clickable).activate()
		if not hint.text.contains(SpiderCare.line("hides") % "Cobalt Sentinel") or not SpiderCare.has_meal(GameState, COBALT):
			return "Out of sight she is fed too: %s" % hint.text
		if box.carrying:
			box.box_click.activate()
		return "" if not box.carrying and not redknee.instead.is_valid() else "The box takes the cup back.")


func test_the_tap_and_the_signs() -> String:
	return await _with_dome(func(dome: Node) -> String:
		var box: FeederBox = dome.get_node("FeederBox")
		box._show()
		if box._box_sign.text != SpiderCare.line("box_sign") or box._tap_sign.text != SpiderCare.line("tap_sign"):
			return "With nothing to do the signs only name the things: %s." % box._box_sign.text
		GameState.spider_care["water"] = NIGHT - _days("water_days")
		GameState.spider_care["fed"][REDKNEE] = NIGHT - 8.0
		box._show()
		if not box._box_sign.text.ends_with("1 hungry") or not box._tap_sign.text.ends_with("low"):
			return "They count: %s, %s." % [box._box_sign.text, box._tap_sign.text]
		box.tap_click.activate()
		return "" if SpiderCare.water_level(GameState) == 1.0 and not box._tap_sign.text.contains("low") else "One press fills them.")


# --- The handbook ------------------------------------------------------------------------------

func test_the_four_pages_say_how_this_farm_stands() -> String:
	return await _with_dome(func(_dome: Node) -> String:
		var line_of: Callable = func(page: String) -> String:
			return HandbookUI.farm_line(DataManager.get_record(HandbookUI.TABLE, StringName(page), "entries"))
		if not line_of.call("tarantula_feeding").begins_with("Nobody is hungry. The next is the ") or not line_of.call("tarantula_feeding").ends_with("on day 24."):
			return line_of.call("tarantula_feeding")
		GameState.spider_care["fed"][REDKNEE] = NIGHT - 8.0
		if line_of.call("tarantula_feeding") != "Hungry now: the Mexican Redknee.":
			return line_of.call("tarantula_feeding")
		if line_of.call("tarantula_water") != "The dishes were filled on day 21. They want filling again on day 24.":
			return line_of.call("tarantula_water")
		if line_of.call("tarantula_molting") != SpiderCare.line("book_molting_none") or not line_of.call("tarantula_handling").begins_with("14 tarantulas"):
			return "%s | %s" % [line_of.call("tarantula_molting"), line_of.call("tarantula_handling")]
		GameState.last_molts[COBALT] = GameClock.elapsed_days - 0.4
		return "" if line_of.call("tarantula_molting") == "Off her food around a molt: the Cobalt Sentinel." else line_of.call("tarantula_molting"))
