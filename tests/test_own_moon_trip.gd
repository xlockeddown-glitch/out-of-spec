extends "res://tests/coop_net.gd"
## Flying to the farm's own moon (OwnMoon, part 2): the booking of its own, every refusal charging nothing,
## the way home, the save, a guest, the flag that is planted once, and every rule that asks "is this a moon?".
## The scene is in test_own_moon_hub.gd. Every node is freed; the clock and the walkers are put back.

const HOST: String = "player_1"
const GUEST: String = "player_2"
const THIRD: String = "player_3"
const HOUR: float = 1.0 / 24.0
const DAY: int = 66
const SIGNED: Dictionary = { "jar": 0, "rock": "potato", "name": "Crumb", "by": HOST, "signed_day": 62, "arrives_day": 65 }


func _state(credits: int = 500) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(515151)
	gs.local_player_id = HOST
	gs.credits = credits
	gs.shuttle_licensed = true
	gs.own_moon = SIGNED.duplicate()
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y))
	return gs


## Runs `body(gs, commands)` at 09:00 of day 66 with a farm whose moon is there and whose rover is at the pad.
func _with(body: Callable, credits: int = 500) -> String:
	var was: float = GameClock.elapsed_days
	var players: Array[String] = CoopSession.players.duplicate()
	GameClock.elapsed_days = DAY - 1 + 3.0 * HOUR
	var gs: GameStateScript = _state(credits)
	var commands: Node = CommandsScript.new()
	commands.state = gs
	var said: String = body.call(gs, commands)
	commands.free()
	gs.free()
	for who: String in [HOST, GUEST, THIRD]:
		CoopWalkers.out.erase(who)
	CoopSession.players.assign(players)
	GameClock.elapsed_days = was
	return said


func _at_the_pad(who: String) -> void:
	CoopWalkers.stand(who, Vector3(Shuttle.TERMINAL_AT.x, 0.0, Shuttle.TERMINAL_AT.y))


func _told(gs: GameStateScript, part: String) -> int:
	return gs.phone_log.filter(func(line: String) -> bool: return line.contains(part)).size()


# --- What it is -----------------------------------------------------------------

## The table of BRIEF-your-moon-2: which rule counts it as a moon and which must not.
func test_what_asks_for_a_moon_gets_the_right_answer() -> String:
	var own: String = Shuttle.OWN
	var problems: PackedStringArray = []
	if not Shuttle.is_away_place(own) or not ZonePresence.is_place(own) or ZoneData.hub_scene(StringName(own)) != SceneSwitcher.OWN_MOON_SCENE:
		problems.append("In: a place one is away at, with a scene.")
	if Shuttle.is_moon(own) or Shuttle.is_long_haul(own) or own in Shuttle.MOONS or own in Shuttle.HAULS:
		problems.append("Out: neither a moon of the timetable nor a long haul.")
	if Shuttle.is_open(own, 1.0) or not Shuttle.next_window(own, 1.0).is_empty() or Shuttle.next_bookable(own, 1.0) != -1.0 or Shuttle.trip_zone(own) != &"":
		problems.append("Out: it has no windows.")
	if FieldCalibration.can_record(own) or not FieldCalibration.can_record(Shuttle.PHOBOS) or FieldCalibration.can_record(Shuttle.BELT) \
			or not FieldCalibration.can_record(ZoneDepth.ZONE) or FieldCalibration.can_record(Shuttle.DEIMOS):
		problems.append("Out: no calibration ground, and the others as they were.")
	if ZonePresence.in_zone(SceneSwitcher.OWN_MOON_SCENE) or ZonePresence.for_scene(SceneSwitcher.OWN_MOON_SCENE) != [own, 0]:
		problems.append("The 02:00 crew does not fetch anybody from there.")
	if ZonePresence.place_problem(own, 1) == "":
		problems.append("It has no depths.")
	if own in ZoneTrailsOpen.MOONS or not own in CoopWalkers.MOON_DECKS or not MoonGravity.is_moon(own):
		problems.append("No painted path; friends see each other; it pulls like a moon.")
	if CoopWalkers.moon_of_tag(CoopWalkers.moon_tag(own)) != own:
		problems.append("A friend's place there comes over the line.")
	var asks: Array[Dictionary] = QuestEngine.daily_quests()
	if asks.size() != 33:
		problems.append("Expected all 27 farm asks and six landing asks.")
	for quest: Dictionary in asks:
		if DailyOffers.landing_zone(quest) == own:
			problems.append("Nobody lives there, so nobody asks for anything: %s." % quest["id"])
	return "\n".join(problems)


## It hardly pulls, but a jump stays in the picture and among what the host takes from a friend.
func test_a_jump_is_high_and_slow_and_not_too_high() -> String:
	var own: String = Shuttle.OWN
	var high: float = pow(MoonGravity.jump_mps(own), 2.0) / (2.0 * MoonGravity.fall_mps2(own))
	if MoonGravity.fall_mps2(own) >= MoonGravity.fall_mps2(Shuttle.PHOBOS) or high < 1.3 or high > 2.5:
		return "It pulls less than Phobos, and a jump goes %.2f m up." % high
	if OwnMoonGround.TOP_M + high + 0.3 > CoopWalkers.MOON_HIGH_M:
		return "A jump from the top is higher than the host takes: %.2f m." % (OwnMoonGround.TOP_M + high)
	return "" if MoonGravity.hop_offset_m(own, MoonGravity.hop_s(own) * 0.5, false) > 0.0 else "Steps hop."


# --- Booking --------------------------------------------------------------------

func test_a_flight_is_free_and_ends_with_the_night() -> String:
	return _with(func(gs: GameStateScript, commands: Node) -> String:
		var xp: int = gs.lab_xp
		var said: Variant = commands.execute(HOST, &"book_own_moon", [[HOST]])
		if said != "" or gs.credits != 500 or gs.lab_xp != xp:
			return "Nothing is paid and nothing is earned: '%s', %d CR, %d XP." % [said, gs.credits, gs.lab_xp - xp]
		var trip: Dictionary = gs.shuttle_trips.get(HOST, {})
		if trip.get("moon") != Shuttle.OWN or not is_equal_approx(trip.get("ends_at", 0.0), DAY - 1 + 20.0 * HOUR) or Shuttle.trip_shape_problem(trip) != "":
			return "The trip runs until 02:00: %s." % trip
		if gs.place_of(HOST) != Shuttle.OWN or CoopWalkers.is_out(HOST) or _told(gs, "Off to Crumb at 09:00") != 1:
			return "The traveller is there, and the phone says it once: %s, %s." % [gs.place_of(HOST), gs.phone_log]
		if commands.execute(HOST, &"book_own_moon", [[HOST]]) == "" or gs.credits != 500:
			return "Nobody books from up there."
		return "")


func test_every_refusal_charges_nothing_and_says_why() -> String:
	var name_of: Callable = func(key: String) -> String: return OwnMoon.line(key).get_slice("%", 0)
	var cases: Dictionary[String, Array] = {
		"no moon": [func(gs: GameStateScript) -> void: gs.own_moon = {}, name_of.call("trip_none")],
		"a jar": [func(gs: GameStateScript) -> void: gs.own_moon = { "jar": 24000 }, name_of.call("trip_none")],
		"still on the rope": [func(_gs: GameStateScript) -> void: GameClock.elapsed_days = 64.0 - 0.01, "The tug is still bringing Crumb. It is here from day 65."],
		"no license": [func(gs: GameStateScript) -> void: gs.shuttle_licensed = false, Shuttle.text("not_yet_text").get_slice("%", 0)],
		"01:10": [func(_gs: GameStateScript) -> void: GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 1.0 + 10.0 / 60.0), name_of.call("trip_late")],
		"03:00": [func(_gs: GameStateScript) -> void: GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 3.0), name_of.call("trip_late")],
		"far from the terminal": [func(gs: GameStateScript) -> void: gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 20.0)), Shuttle.text("far_text")],
	}
	for label: String in cases:
		var problem: String = _with(func(gs: GameStateScript, _commands: Node) -> String:
			cases[label][0].call(gs)
			var wallet: int = gs.credits
			var said: String = gs.book_own_moon([HOST], HOST)
			if not said.begins_with(cases[label][1]) or said == "" or said.contains("%s"):
				return "'%s' is not why." % said
			if gs.credits != wallet or not gs.shuttle_trips.is_empty() or gs.place_of(HOST) != ZonePresence.FARM:
				return "%d CR, %s." % [gs.credits, gs.shuttle_trips]
			return "")
		if problem != "":
			return "%s: %s" % [label, problem]
	# From 06:00 of the day the tug brings it, and from one hour before the last call back, it goes.
	for at: float in [64.0, GameClock.elapsed_at_hour(DAY, 1.0)]:
		var problem: String = _with(func(gs: GameStateScript, _commands: Node) -> String:
			GameClock.elapsed_days = at
			return gs.book_own_moon([HOST], HOST))
		if problem != "":
			return "At %s it goes: %s" % [at, problem]
	return ""


## The rock need not be over the farm, no window and no level is asked for, and a name is only a name.
func test_any_hour_any_level_any_name() -> String:
	for named: String in ["phobos", "own_moon", "100 %s", "%d%%", "WWWWWWWWWWWWWWWW"]:
		for hour: float in [6.0, 10.5, 17.0, 23.5]:
			var problem: String = _with(func(gs: GameStateScript, _commands: Node) -> String:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, hour)
				gs.own_moon["name"] = named
				var said: String = gs.book_own_moon([HOST], HOST)
				if said != "" or gs.place_of(HOST) != Shuttle.OWN or _told(gs, named) != 1:
					return "'%s', %s." % [said, gs.phone_log]
				if gs.plant_moon_flag(HOST) != "" or not OwnMoon.plaque_text(gs.own_moon).contains(named):
					return "The plaque has its name: '%s'." % OwnMoon.plaque_text(gs.own_moon)
				gs.shuttle_home(HOST)
				return "" if str(gs.phone_log[-1]).contains(named) else "Home from it by name: '%s'." % gs.phone_log[-1])
			if problem != "":
				return "'%s' at %s: %s" % [named, hour, problem]
	return ""


func test_a_friend_at_the_pad_comes_along_and_one_who_walked_off_does_not() -> String:
	return _with(func(gs: GameStateScript, commands: Node) -> String:
		CoopSession.players.assign([HOST, GUEST, THIRD])
		_at_the_pad(HOST)
		_at_the_pad(GUEST)
		CoopWalkers.stand(THIRD, Vector3(0.0, 0.0, 30.0))
		if commands.execute(HOST, &"book_own_moon", [[HOST, GUEST, THIRD]]) != Shuttle.text("party_changed_text") or gs.credits != 500:
			return "One who walked off is a changed party, and nothing is paid."
		if commands.execute(HOST, &"book_own_moon", [[HOST]]) != Shuttle.text("party_changed_text") or commands.execute(HOST, &"book_own_moon", [[HOST, 5]]) == "":
			return "Nobody is left behind unasked, and an id is a word."
		if commands.execute(GUEST, &"book_own_moon", [[GUEST, HOST]]) != "" or gs.credits != 500:
			return "A friend may book for both, and it is free for them too: %d CR." % gs.credits
		if gs.place_of(HOST) != Shuttle.OWN or gs.place_of(GUEST) != Shuttle.OWN or gs.place_of(THIRD) != ZonePresence.FARM or gs.shuttle_trips.size() != 2:
			return "Both are there and the third is at home: %s." % gs.shuttle_trips
		return "")


## An empty wallet takes a full shuttle, and the phone line names no price.
func test_an_empty_wallet_can_fly() -> String:
	var problem: String = _with(func(gs: GameStateScript, commands: Node) -> String:
		gs.credits = 0
		if commands.execute(HOST, &"book_own_moon", [[HOST]]) != "" or gs.credits != 0 or gs.place_of(HOST) != Shuttle.OWN:
			return "The owner flies without a credit: %d CR, %s." % [gs.credits, gs.place_of(HOST)]
		return "" if not OwnMoon.line("booked").contains("CR") else "The line names a price: '%s'." % OwnMoon.line("booked"))
	if problem != "":
		return problem
	var record: Dictionary = SIGNED
	var now: float = DAY - 1 + 0.2
	if OwnMoon.trip_problem(record, 20, true, 4, now) != "":
		return "Four may go."
	return "" if OwnMoon.trip_problem(record, 20, true, 5, now) != "" and OwnMoon.trip_problem(record, 20, true, 0, now) != "" else "Five are too many, none are too few."


# --- Up there, and home ------------------------------------------------------------

func test_up_there_only_a_travellers_things_can_be_done() -> String:
	return _with(func(gs: GameStateScript, commands: Node) -> String:
		if commands.execute(HOST, &"plant_moon_flag", []) != OwnMoon.line("flag_not_here") or gs.own_moon.has("first_landing"):
			return "From the farm nobody plants a flag."
		gs.book_own_moon([HOST], HOST)
		if commands.execute(HOST, &"till", [Vector3i(0, 0, 0)]) != false or commands.execute(HOST, &"buy_showpiece", ["sign"]) == "":
			return "The farm's work waits at the farm."
		if gs.bench_problem(gs.sensors.keys()[0], HOST) != FarmCommands.MOON_REFUSAL:
			return "There is no bench: '%s'." % gs.bench_problem(gs.sensors.keys()[0], HOST)
		if gs.use_airlock(ZonePresence.DOME, HOST) != Shuttle.text("home_by_console_text") or gs.report_place(ZonePresence.FARM, 0, HOST) != Shuttle.text("home_by_console_text") \
				or gs.leave_zone(HOST) != Shuttle.text("home_by_console_text") or gs.fast_travel(Shuttle.OWN, HOST) != Shuttle.text("by_shuttle_text"):
			return "The only way home is the shuttle, and the only way there."
		if gs.report_place(Shuttle.OWN, 0, HOST) != "" or gs.report_place(Shuttle.OWN, 1, HOST) == "" or gs.place_of(HOST) != Shuttle.OWN:
			return "Saying that one is there is fine; it has no depth."
		if gs.go_to_bed(HOST) == "":
			return "There is no bed yet."
		if FieldCalibration.note({}, HOST, Shuttle.OWN, 0, 1.0):
			return "Nothing is calibrated in this field."
		return "" if gs.camps_open.is_empty() and not gs.zones_unlocked.has(Shuttle.OWN) else "No camp, and no zone for a rover.")


func test_the_console_and_the_night_bring_everybody_home_free() -> String:
	return _with(func(gs: GameStateScript, commands: Node) -> String:
		gs.book_own_moon([HOST], HOST)
		var wallet: int = gs.credits
		if commands.execute(HOST, &"shuttle_home", []) != "" or gs.place_of(HOST) != ZonePresence.FARM or not gs.shuttle_trips.is_empty() or gs.credits != wallet:
			return "The console brings one home, free: %s, %d CR." % [gs.shuttle_trips, gs.credits - wallet]
		if not str(gs.phone_log[-1]).contains("from Crumb") or not CoopWalkers.is_out(HOST):
			return "Home from Crumb, on foot at the pad: '%s'." % gs.phone_log[-1]
		if commands.execute(HOST, &"shuttle_home", []) != Shuttle.text("not_away_text"):
			return "Once home there is no more way home."
		if gs.book_own_moon([HOST], HOST) != "":
			return "A second trip the same day is fine."
		wallet = gs.credits
		GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 1.9)
		gs._end_due_trips()
		if gs.place_of(HOST) != Shuttle.OWN:
			return "At 01:54 one may still be there."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 2.0)
		gs._end_due_trips()
		gs._tick_recall()
		if gs.place_of(HOST) != ZonePresence.FARM or gs.credits != wallet or not str(gs.phone_log[-1]).contains("today on Crumb"):
			return "02:00 brings one home, free: %s, %d CR, '%s'." % [gs.place_of(HOST), gs.credits - wallet, gs.phone_log[-1]]
		return "")


## A night that ends in one jump of the clock (everybody else in bed) leaves nobody up there.
func test_a_new_day_finds_nobody_up_there() -> String:
	return _with(func(gs: GameStateScript, _commands: Node) -> String:
		gs.book_own_moon([HOST], HOST)
		GameClock.elapsed_days = float(DAY) + 0.01
		gs._end_due_trips()
		return "" if gs.shuttle_trips.is_empty() and gs.place_of(HOST) == ZonePresence.FARM else "The trip is over: %s." % gs.shuttle_trips)


# --- The flag -----------------------------------------------------------------------

func test_the_flag_is_planted_once_with_everybody_on_it() -> String:
	return _with(func(gs: GameStateScript, commands: Node) -> String:
		CoopSession.players.assign([HOST, GUEST, THIRD])
		gs.player_loadouts[HOST] = { "name": "Ada" }
		gs.player_loadouts[GUEST] = { "name": "Bo" }
		_at_the_pad(GUEST)
		_at_the_pad(THIRD)
		if gs.book_own_moon([HOST, GUEST, THIRD], HOST) != "":
			return "Three fly."
		gs.shuttle_home(THIRD)  # was there, and went home before the flag was up
		var before: Dictionary = gs.own_moon
		var told: Array[int] = [0]
		gs.own_moon_changed.connect(func() -> void: told[0] += 1)
		if commands.execute(GUEST, &"plant_moon_flag", []) != "":
			return "Whoever presses first plants it."
		var first: Dictionary = OwnMoon.first_landing(gs.own_moon)
		if first != { "day": DAY, "who": ["Bo", "Ada", "PLAYER 3"] }:
			return "The day and all three, the one who planted it first: %s." % first
		if before.has("first_landing") or told[0] != 1 or _told(gs, "flag on Crumb") != 1:
			return "A new record, told once: %s, %d, %s." % [before, told[0], gs.phone_log]
		if not commands.execute(HOST, &"plant_moon_flag", []).contains("66") or OwnMoon.first_landing(gs.own_moon) != first or told[0] != 1:
			return "The second press at the same moment changes nothing."
		if commands.execute(THIRD, &"plant_moon_flag", []) == "" or gs.plant_moon_flag(THIRD) != OwnMoon.line("flag_not_here"):
			return "And nobody plants it from the farm."
		return "" if OwnMoon.plaque_text(gs.own_moon).contains("Bo, Ada and PLAYER 3") and OwnMoon.plaque_text(SIGNED) == "" else OwnMoon.plaque_text(gs.own_moon))


func test_the_first_landing_goes_through_a_save_and_a_damaged_one_only_loses_the_flag() -> String:
	return _with(func(gs: GameStateScript, _commands: Node) -> String:
		gs.book_own_moon([HOST], HOST)
		gs.plant_moon_flag(HOST)
		var next: GameStateScript = _state()
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var problem: String = next.farm_dict_problem(data)
		if problem == "":
			next.farm_from_dict(data)
			if next.own_moon != gs.own_moon or next.place_of(HOST) != Shuttle.OWN or not next.shuttle_trips.has(HOST):
				problem = "Saved up there, one is up there again with the flag up: %s, %s." % [next.own_moon, next.shuttle_trips]
		for bad: Variant in [7, {}, { "day": 70 }, { "day": "x", "who": ["Ada"] }, { "day": 70, "who": [] }, { "day": 70, "who": [3, "[", ""] }, { "day": -2, "who": ["Ada"] }]:
			data["own_moon"] = SIGNED.merged({ "first_landing": bad })
			if problem == "" and next.farm_dict_problem(data) != "":
				problem = "%s must not cost the farm: %s" % [bad, next.farm_dict_problem(data)]
			next.farm_from_dict(data)
			if problem == "" and next.own_moon != SIGNED:
				problem = "%s is no landing: %s." % [bad, next.own_moon]
		data["own_moon"] = SIGNED.merged({ "first_landing": { "day": 70, "who": ["[b]Ada\n", "Ada", "x".repeat(90), 4, "Bo (2)"], "more": 1 } })
		next.farm_from_dict(data)
		if problem == "" and next.own_moon.get("first_landing") != { "day": 70, "who": ["b]Ada", "Ada", "x".repeat(OwnMoon.NAME_LONG), "Bo (2)"] }:
			problem = "Names are cleaned and cut: %s." % next.own_moon
		next.free()
		return problem)


## The host's own trip goes on over a save, one that is over does not, and the farm opens in the right scene.
func test_a_save_up_there_opens_up_there() -> String:
	var me: String = GameState.local_player_id
	var held: Dictionary = bytes_to_var(var_to_bytes(SaveGame.snapshot()))
	var held_open: bool = SaveGame.farm_open
	GameClock.elapsed_days = DAY - 1 + 0.2
	GameState.own_moon = SIGNED.duplicate()
	GameState.shuttle_trips = { me: { "moon": Shuttle.OWN, "ends_at": OwnMoon.trip_end(GameClock.elapsed_days) } }
	GameState.player_places[me] = [Shuttle.OWN, 0]
	var data: Dictionary = bytes_to_var(var_to_bytes(SaveGame.snapshot()))
	var problem: String = SaveGame.restore(data)
	if problem == "" and (SaveGame.open_scene != SceneSwitcher.OWN_MOON_SCENE or GameState.place_of(me) != Shuttle.OWN):
		problem = "It opens on the moon: %s." % SaveGame.open_scene
	data["clock"]["elapsed_days"] = GameClock.elapsed_at_hour(DAY, 2.5)
	if problem == "":
		problem = SaveGame.restore(data)
	if problem == "" and (SaveGame.open_scene != SceneSwitcher.FARM_SCENE or not GameState.shuttle_trips.is_empty() or not str(GameState.phone_log[-1]).contains("today on Crumb")):
		problem = "After 02:00 it opens at the farm: %s, %s." % [SaveGame.open_scene, GameState.phone_log[-1]]
	SaveGame.restore(held)
	SaveGame.farm_open = held_open
	return problem


## Both ways are a flight on the screen, with a landing at the end, as to the other moons.
func test_the_way_there_and_back_is_a_flight() -> String:
	if not SceneSwitcher.is_flight(SceneSwitcher.FARM_SCENE, SceneSwitcher.OWN_MOON_SCENE) or not SceneSwitcher.is_flight(SceneSwitcher.OWN_MOON_SCENE, SceneSwitcher.FARM_SCENE):
		return "The shuttle lands at both ends."
	return ""


func test_a_wrong_row_is_no_trip() -> String:
	for bad: Dictionary in [{ "moon": Shuttle.OWN, "ends_at": 9.0, "expedition": true }, { "moon": Shuttle.OWN }, { "moon": Shuttle.OWN, "ends_at": -1.0 }]:
		if Shuttle.trip_shape_problem(bad) == "":
			return "%s must be refused." % bad
	return Shuttle.trip_shape_problem({ "moon": Shuttle.OWN, "ends_at": 9.0 })


func test_a_guest_sees_the_trip_and_the_flag() -> String:
	return _with(func(gs: GameStateScript, _commands: Node) -> String:
		var guest: GameStateScript = _state()
		var was_guest: bool = FarmCommands.guest
		var open: bool = SaveGame.farm_open
		var problem: String = ""
		FarmCommands.guest = true
		problem = FarmSync.join(FarmSync.capture(gs), guest)
		FarmCommands.guest = false
		if problem == "":
			problem = gs.book_own_moon([HOST], HOST) + gs.plant_moon_flag(HOST)
		FarmCommands.guest = true
		var told: Array[int] = [0, 0]
		guest.own_moon_changed.connect(func() -> void: told[0] += 1)
		guest.shuttle_trips_changed.connect(func() -> void: told[1] += 1)
		if problem == "":
			problem = FarmSync.update(FarmSync.capture(gs), guest)
		if problem == "" and (guest.own_moon != gs.own_moon or guest.shuttle_trips != gs.shuttle_trips or told != [1, 1]):
			problem = "Told %s: %s, %s." % [told, guest.own_moon, guest.shuttle_trips]
		if problem == "" and Shuttle.hub_to_join(guest.shuttle_trips[HOST], SceneSwitcher.FARM_SCENE) != SceneSwitcher.OWN_MOON_SCENE:
			problem = "Whose trip it is goes to the moon's scene."
		FarmCommands.guest = was_guest
		SaveGame.farm_open = open
		guest.free()
		return problem)


func test_every_line_is_there_and_takes_what_it_is_given() -> String:
	var wants: Dictionary[String, int] = { "trip_title": 1, "trip_chip": 0, "trip_chip_late": 0, "trip_near": 1, "trip_first": 0, "trip_book": 1, "trip_none": 0,
		"trip_not_yet": 2, "trip_late": 1, "trip_price": 0, "booked": 4, "trip_over": 1, "flag_sign": 0, "flag_hint": 0, "flag_verb": 0, "flag_not_here": 0,
		"flag_already": 1, "plaque_paint": 1, "plaque_hint": 0, "plaque": 3, "planted": 1, "deed_landing": 1, "pebble_hint": 0, "pebble_verb": 0, "pebble_far": 0 }
	for key: String in wants:
		if OwnMoon.line(key) == "" or OwnMoon.line(key).count("%s") != wants[key]:
			return "'%s' takes %d: '%s'." % [key, wants[key], OwnMoon.line(key)]
	var said: Array = DataManager.get_value(OwnMoon.TABLE, "pebble", [])
	if said.size() < 3 or said.any(func(line: String) -> bool: return line.count("%s") != 1):
		return "The pebble's lines each take a time."
	return "" if DataManager.get_value(OwnMoon.TABLE, "fare", null) == null else "A trip to your own moon has no fare."
