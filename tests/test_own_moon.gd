extends RefCounted
## The farm's own moon (OwnMoon): the jar, signing, the days it takes, where it is, the save and a guest.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const ME: String = "player_1"
const FRIEND: String = "player_2"


func _make() -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.local_player_id = ME
	gs.shuttle_licensed = true
	gs.credits = 100000
	return gs


## Runs `body` with a fresh farm on day 62, and puts the clock back.
func _with(body: Callable) -> String:
	var was: float = GameClock.elapsed_days
	GameClock.elapsed_days = 61.3
	var gs: Node = _make()
	var said: String = body.call(gs)
	gs.free()
	GameClock.elapsed_days = was
	return said


func _fill(gs: Node) -> void:
	while OwnMoon.next_in(gs.own_moon) > 0 and gs.put_in_moon_jar(ME) == "":
		pass


func test_the_table_has_what_the_page_needs() -> String:
	var problems: PackedStringArray = []
	if OwnMoon.rocks().size() != 3 or OwnMoon.price() % OwnMoon.step() != 0:
		problems.append("Three rocks, and a price in whole coins.")
	for id: String in OwnMoon.rocks():
		if not OwnMoonModel.LOOKS.has(id):
			problems.append("%s has no look." % id)
	for key: String in ["tab", "intro", "heard", "none", "signed_already", "short", "jar_full", "jar_empty", "not_full", "host_only", "no_name", "jar",
			"jar_note", "wait_host", "sign_hint", "last_word", "name_hint", "full", "sold", "deed_title", "deed_item", "deed_by", "deed_comes", "deed_here",
			"deed_when", "deed_wait", "post_wait", "post", "card"]:
		if OwnMoon.line(key) == "":
			problems.append("The line '%s' is missing." % key)
	if (DataManager.get_value(OwnMoon.TABLE, "on_its_way", []) as Array).size() != OwnMoon.days_to_come() - 1:
		problems.append("One line for each morning it is on its way.")
	return "\n".join(problems)


func test_the_jar_takes_and_gives_back_what_is_there() -> String:
	return _with(func(gs: Node) -> String:
		var step: int = OwnMoon.step()
		if gs.take_from_moon_jar(ME) == "" or not gs.own_moon.is_empty():
			return "Nothing comes out of an empty jar."
		gs.credits = step - 1
		if gs.put_in_moon_jar(ME) == "" or gs.credits != step - 1 or not gs.own_moon.is_empty():
			return "One credit short of a coin puts nothing in: %s." % gs.own_moon
		gs.credits = step + 7
		if gs.put_in_moon_jar(FRIEND) != "" or gs.credits != 7 or gs.own_moon != { "jar": step }:
			return "A friend puts one in from the shared wallet: %s, %d CR." % [gs.own_moon, gs.credits]
		if gs.take_from_moon_jar(ME) != "" or gs.credits != step + 7 or not gs.own_moon.is_empty():
			return "And anybody takes it out again: %s, %d CR." % [gs.own_moon, gs.credits]
		gs.credits = OwnMoon.price() + 5000
		_fill(gs)
		if OwnMoon.jar_of(gs.own_moon) != OwnMoon.price() or gs.credits != 5000:
			return "It fills to the price: %s, %d CR." % [gs.own_moon, gs.credits]
		if gs.put_in_moon_jar(ME) == "" or gs.credits != 5000:
			return "A full jar takes no more."
		# The last coin is what is left to go, and the last one out what is left in.
		gs.own_moon = { "jar": OwnMoon.price() - 300 }
		gs.credits = 300
		if gs.put_in_moon_jar(ME) != "" or gs.credits != 0 or OwnMoon.jar_of(gs.own_moon) != OwnMoon.price():
			return "300 to go takes 300: %s, %d CR." % [gs.own_moon, gs.credits]
		# It has been full three times by now with a coin out in between: Kestrel says so once.
		if gs.take_from_moon_jar(ME) != "" or gs.put_in_moon_jar(ME) != "":
			return "A coin out of the full jar and in again."
		if gs.phone_log.filter(func(said: String) -> bool: return said.contains(OwnMoon.line("full"))).size() != 1:
			return "The full jar is said once: %s" % [gs.phone_log]
		gs.own_moon = { "jar": 300 }
		return "" if gs.take_from_moon_jar(ME) == "" and gs.credits == 300 and gs.own_moon.is_empty() else "300 in it gives 300 back.")


func test_nothing_before_the_farm_can_fly() -> String:
	return _with(func(gs: Node) -> String:
		gs.shuttle_licensed = false
		if gs.put_in_moon_jar(ME) == "" or gs.credits != 100000:
			return "No license, no jar."
		var lines: int = gs.phone_log.size()
		gs.grant_shuttle_license()
		if not str(gs.phone_log[-1]).contains("LOTS") or gs.phone_log.size() - lines != 2:
			return "With the license Kestrel says where to look: %s" % [gs.phone_log]
		return "" if gs.put_in_moon_jar(ME) == "" else "And the jar is there.")


func test_only_the_host_signs_and_only_with_a_full_jar_and_a_name() -> String:
	return _with(func(gs: Node) -> String:
		gs.own_moon = { "jar": OwnMoon.price() - 1 }
		if gs.sign_moon("snowball", "Crumb", ME) == "" or OwnMoon.is_signed(gs.own_moon):
			return "One credit short must not sign."
		gs.own_moon = { "jar": OwnMoon.price() }
		for bad: Array in [["snowball", "Crumb", FRIEND], ["phobos", "Crumb", ME], ["snowball", "", ME], ["snowball", "  \n ", ME], ["snowball", "[[[", ME]]:
			if gs.sign_moon(bad[0], bad[1], bad[2]) == "" or gs.own_moon != { "jar": OwnMoon.price() }:
				return "%s must be refused and change nothing: %s" % [bad, gs.own_moon]
		var before: int = gs.credits
		if gs.sign_moon("potato", " [b]Crumb of the whole wide sky[/b]", ME) != "":
			return "A full jar, a rock and a name sign."
		var kept: Dictionary = gs.own_moon
		if kept["name"].contains("[") or kept["name"].length() > Loadout.MAX_NAME or not kept["name"].begins_with("b]Crumb"):
			return "The name is cleaned and cut: '%s'." % kept["name"]
		if kept["rock"] != "potato" or kept["by"] != ME or kept["signed_day"] != 62 or kept["arrives_day"] != 65 or kept["jar"] != 0 or gs.credits != before:
			return "It keeps which rock, who, and the days, and the jar is what it cost: %s, %d CR." % [kept, gs.credits - before]
		if gs.put_in_moon_jar(ME) == "" or gs.take_from_moon_jar(ME) == "" or gs.sign_moon("snowball", "Two", ME) == "" or gs.own_moon != kept or gs.credits != before:
			return "Signed is signed."
		return "")


## 25 presses and the signature through the commands, as a guest and a host send them at the same time.
func test_two_at_the_jar_never_pay_twice() -> String:
	return _with(func(gs: Node) -> String:
		var commands: Node = CommandsScript.new()
		commands.state = gs
		gs.own_moon = { "jar": OwnMoon.price() - OwnMoon.step() }
		var problem: String = ""
		if commands.execute(FRIEND, &"put_in_moon_jar", [1]) == "" or commands.execute(FRIEND, &"sign_moon", ["snowball", 5]) == "":
			problem = "Wrong arguments must be refused."
		elif commands.execute(FRIEND, &"put_in_moon_jar", []) != "" or commands.execute(ME, &"put_in_moon_jar", []) == "":
			problem = "One last coin fits, so the second one is refused."
		elif gs.credits + OwnMoon.jar_of(gs.own_moon) != 100000 + OwnMoon.price() - OwnMoon.step():
			problem = "No credit is made or lost: %d and %s." % [gs.credits, gs.own_moon]
		elif commands.execute(FRIEND, &"sign_moon", ["snowball", "Mine"]) != OwnMoon.line("host_only"):
			problem = "A guest can't sign."
		elif commands.execute(ME, &"sign_moon", ["snowball", "Ours"]) != "" or commands.execute(FRIEND, &"take_from_moon_jar", []) == "":
			problem = "Once the host has signed nothing comes out."
		commands.free()
		return problem)


func test_three_mornings_and_then_it_is_there() -> String:
	var problems: PackedStringArray = []
	var record: Dictionary = { "jar": 0, "rock": "snowball", "name": "Crumb", "by": ME, "signed_day": 62, "arrives_day": 65 }
	for day: int in [60, 62, 66, 90]:
		if OwnMoon.morning_line(record, day) != "":
			problems.append("Day %d has nothing to say: '%s'." % [day, OwnMoon.morning_line(record, day)])
	var said: Array[String] = []
	for day: int in [63, 64, 65]:
		var now: String = OwnMoon.morning_line(record, day)
		if not now.contains("Crumb") or now in said or now.contains("%s"):
			problems.append("Day %d: '%s'." % [day, now])
		said.append(now)
	if not said[2].contains("09:30") or OwnMoon.morning_line({ "jar": 5000 }, 63) != "" or OwnMoon.morning_line({}, 63) != "":
		problems.append("The last line says when to look up, and a jar says nothing: '%s'." % said[2])
	if OwnMoon.is_here(record, 64) or not OwnMoon.is_here(record, 65) or OwnMoon.is_here({ "jar": 5000 }, 900):
		problems.append("It is there from day 65.")
	return "\n".join(problems)


## The farm's own mornings post them, once each, also with a save in between.
func test_the_mornings_come_over_a_save() -> String:
	return _with(func(gs: Node) -> String:
		gs.own_moon = { "jar": OwnMoon.price() }
		gs.sign_moon("thimble", "Crumb", ME)
		var next: Node = _make()
		var problem: String = ""
		for day: int in [63, 64, 65, 66]:
			var data: Dictionary = gs.farm_to_dict()
			problem = next.farm_dict_problem(data) if problem == "" else problem
			if problem != "":
				break
			next.farm_from_dict(data)
			if next.own_moon != gs.own_moon:
				problem = "Day %d: the save keeps it: %s." % [day, next.own_moon]
			GameClock.elapsed_days = float(day) - 1.0
			next.phone_log.clear()
			next._on_day_started(day)
			var told: int = next.phone_log.filter(func(line: String) -> bool: return line.contains("Crumb")).size()
			if told != (1 if day <= 65 else 0):
				problem = "Day %d: %d lines about it." % [day, told]
			gs.farm_from_dict(next.farm_to_dict())
		next.free()
		return problem)


func test_every_step_goes_through_a_save_and_an_old_one_has_none() -> String:
	return _with(func(gs: Node) -> String:
		var next: Node = _make()
		var problem: String = ""
		for step: Dictionary in [{}, { "jar": 11000 }, { "jar": OwnMoon.price() },
				{ "jar": 0, "rock": "potato", "name": "Crumb", "by": FRIEND, "signed_day": 62, "arrives_day": 65 }]:
			gs.own_moon = step
			var data: Dictionary = gs.farm_to_dict()
			if problem == "":
				problem = next.farm_dict_problem(data)
			if problem == "":
				next.farm_from_dict(data)
				if next.own_moon != step or next.credits != gs.credits:
					problem = "Wanted %s, got %s and %d CR." % [step, next.own_moon, next.credits]
		var old: Dictionary = gs.farm_to_dict()
		old.erase("own_moon")
		if problem == "":
			problem = next.farm_dict_problem(old)
		if problem == "":
			next.farm_from_dict(old)
			problem = "" if next.own_moon.is_empty() else "An old save has none: %s." % next.own_moon
		next.free()
		return problem)


func test_a_damaged_moon_is_refused_and_a_newer_one_is_not() -> String:
	var good: Dictionary = { "jar": 0, "rock": "snowball", "name": "Crumb", "by": ME, "signed_day": 62, "arrives_day": 65 }
	var problems: PackedStringArray = []
	for bad: Variant in [[], "x", { "jar": -1 }, { "jar": 2.5 }, { "jar": "1000" }, { "arrives_day": 3 }, good.merged({ "name": 4 }, true),
			good.merged({ "signed_day": "a" }, true), good.merged({ "arrives_day": -1 }, true), good.merged({ "by": null }, true)]:
		if OwnMoon.saved_problem(bad) == "":
			problems.append("Must be refused: %s." % [bad])
	# What parts 2 and 3 will add, a rock that has left the list, a name with a mark in it.
	var newer: Dictionary = good.merged({ "stages": ["pad"], "first_landing": { "day": 70 }, "rock": "gone", "name": "[Crumb" }, true)
	if OwnMoon.saved_problem(newer) != "" or OwnMoon.clean(newer) != good:
		problems.append("Keys it doesn't know are dropped, and a rock that is gone is the first one: %s." % OwnMoon.clean(newer))
	return "\n".join(problems)


## The price may come down between two versions. What was over goes back to the wallet, once.
func test_a_jar_over_the_price_gives_the_rest_back() -> String:
	return _with(func(gs: Node) -> String:
		var next: Node = _make()
		gs.own_moon = { "jar": OwnMoon.price() + 4000 }
		var data: Dictionary = gs.farm_to_dict()
		var problem: String = next.farm_dict_problem(data)
		if problem == "":
			next.farm_from_dict(data)
			next.farm_from_dict(next.farm_to_dict())
			if next.own_moon != { "jar": OwnMoon.price() } or next.credits != gs.credits + 4000:
				problem = "%s and %d CR." % [next.own_moon, next.credits]
		next.free()
		return problem)


func test_a_guest_sees_the_same_jar_and_the_same_moon() -> String:
	return _with(func(gs: Node) -> String:
		var guest: Node = _make()
		var was_guest: bool = FarmCommands.guest
		var open: bool = SaveGame.farm_open
		FarmCommands.guest = true
		gs.own_moon = { "jar": 11000 }
		var problem: String = FarmSync.join(FarmSync.capture(gs), guest)
		if problem == "" and guest.own_moon != gs.own_moon:
			problem = "Joining brings the jar: %s." % guest.own_moon
		var told: Array[int] = [0]
		guest.own_moon_changed.connect(func() -> void: told[0] += 1)
		gs.own_moon = { "jar": OwnMoon.price() }
		gs.sign_moon("potato", "Crumb", ME)
		if problem == "":
			problem = FarmSync.update(FarmSync.capture(gs), guest)
		if problem == "" and (guest.own_moon != gs.own_moon or told[0] != 1):
			problem = "Signing reaches the guest and shows once, told %d times: %s." % [told[0], guest.own_moon]
		for hour: float in [6.1, 9.0, 21.0, 23.4, 1.0]:
			var at: float = GameClock.elapsed_at_hour(65, hour)
			if OwnMoon.pass_share(guest.own_moon, at) != OwnMoon.pass_share(gs.own_moon, at):
				problem = "Both see it in the same place at %s." % hour
		FarmCommands.guest = was_guest
		SaveGame.farm_open = open
		guest.free()
		return problem)


func test_it_goes_over_once_a_night_and_once_behind_the_tug() -> String:
	var record: Dictionary = { "jar": 0, "rock": "snowball", "name": "Crumb", "by": ME, "signed_day": 62, "arrives_day": 65 }
	var problems: PackedStringArray = []
	for day: int in [64, 65, 66, 300]:
		var passes: int = 0
		var towed: int = 0
		var last: float = -1.0
		for minute: int in 1440:
			var at: float = float(day) - 1.0 + minute / 1440.0
			var share: float = OwnMoon.pass_share(record, at)
			if share >= 0.0 and last < 0.0:
				passes += 1
				towed += 1 if OwnMoon.is_towed(record, at) else 0
			if share > 1.0 or (last >= 0.0 and share >= 0.0 and share < last):
				problems.append("Day %d: from %f to %f." % [day, last, share])
				break
			last = share
		var wanted: Array = { 64: [0, 0], 65: [2, 1] }.get(day, [1, 0])
		if [passes, towed] != wanted:
			problems.append("Day %d: %d passes, %d behind the tug." % [day, passes, towed])
	# Halfway it is over the plot's own side, and it goes slower there than at the edges.
	var middle: Vector2 = OwnMoon.ground_at(0.5)
	if not middle.is_equal_approx(OwnMoon.WAY[1]) or absf(middle.x) > BiomeData.PLOT_HALF_M or absf(middle.y) > BiomeData.PLOT_HALF_M:
		problems.append("Halfway it is over the plot: %s." % middle)
	if not is_equal_approx(OwnMoon.pass_share(record, GameClock.elapsed_at_hour(66, OwnMoon.overhead_hour(false))), 0.5):
		problems.append("The hour it says is the hour it is there.")
	for edge: float in [0.0, 1.0]:
		var at: Vector2 = OwnMoon.ground_at(edge)
		if maxf(absf(at.x), absf(at.y)) < Terrain.HALF_M + 8.0:
			problems.append("It comes in and leaves off the land: %s." % at)
	var slow: float = OwnMoon.ground_at(0.5).distance_to(OwnMoon.ground_at(0.51))
	if slow <= 0.1 or slow * 2.0 > OwnMoon.ground_at(0.0).distance_to(OwnMoon.ground_at(0.01)):
		problems.append("It takes its time over the plot: %f m in a hundredth." % slow)
	return "\n".join(problems)


## It is no moon of the timetable: nothing that asks about those may ever hear of it. That it can be flown
## to all the same is in test_own_moon_trip.gd.
func test_it_is_no_moon_of_the_timetable() -> String:
	for id: String in OwnMoon.rocks():
		if Shuttle.is_away_place(id) or ZoneData.has_zone(StringName(id)):
			return "%s is a rock, not a place." % id
	if Shuttle.is_moon(Shuttle.OWN) or Shuttle.is_long_haul(Shuttle.OWN):
		return "%s must not be one of the timetable's." % Shuttle.OWN
	return "" if Shuttle.MOONS == ([Shuttle.PHOBOS, Shuttle.DEIMOS, Shuttle.HULLABALOO] as Array[String]) else "Shuttle.MOONS is Phobos, Deimos and Hullabaloo."
