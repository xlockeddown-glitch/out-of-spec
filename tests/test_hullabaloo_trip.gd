extends "res://tests/coop_net.gd"
## The trip to Hullabaloo: the leaflet that comes the morning after, its voucher that pays once for a whole
## party, the timetable, the way home, the save, and a guest. The town is in test_hullabaloo_town.gd.

const HOST: String = "player_1"
const GUEST: String = "player_2"
const THIRD: String = "player_3"
const FOURTH: String = "player_4"
const ALL: Array[String] = [HOST, GUEST, THIRD, FOURTH]
const HOUR: float = 1.0 / 24.0
const DAY: int = 66


func _state(credits: int = 500, voucher: String = Hullabaloo.NONE) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(515151)
	gs.local_player_id = HOST
	gs.credits = credits
	gs.shuttle_licensed = true
	gs.hullabaloo_voucher = voucher
	gs._count_quest_action(HOST, gs.REACHED_PREFIX + Shuttle.PHOBOS)
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y))
	return gs


## Runs `body(gs, commands)` at 10:00 of day 66, in the window, with four at the pad.
func _with(body: Callable, credits: int = 500, voucher: String = Hullabaloo.NONE) -> String:
	var was: float = GameClock.elapsed_days
	var players: Array[String] = CoopSession.players.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 10.0)
	CoopSession.players.assign(ALL)
	for who: String in ALL:
		CoopWalkers.stand(who, Vector3(Shuttle.TERMINAL_AT.x, 0.0, Shuttle.TERMINAL_AT.y))
	var gs: GameStateScript = _state(credits, voucher)
	var commands: Node = CommandsScript.new()
	commands.state = gs
	var said: Variant = body.call(gs, commands)
	commands.free()
	gs.free()
	for who: String in ALL:
		CoopWalkers.out.erase(who)
	CoopSession.players.assign(players)
	GameClock.elapsed_days = was
	return said if said is String else "The check did not finish."


func _told(gs: GameStateScript, part: String) -> int:
	return gs.phone_log.filter(func(line: String) -> bool: return line.contains(part)).size()


# --- What it is -----------------------------------------------------------------------------

func test_it_is_a_moon_like_the_near_two() -> String:
	var moon: String = Shuttle.HULLABALOO
	var problems: PackedStringArray = []
	if not Shuttle.is_moon(moon) or Shuttle.is_long_haul(moon) or not Shuttle.is_away_place(moon) or not ZonePresence.is_place(moon):
		problems.append("A moon of the timetable, and a place one is away at.")
	if ZoneData.hub_scene(StringName(moon)) != SceneSwitcher.HULLABALOO_SCENE or ZonePresence.for_scene(SceneSwitcher.HULLABALOO_SCENE) != [moon, 0]:
		problems.append("It has its scene.")
	if not moon in CoopWalkers.MOON_DECKS or CoopWalkers.moon_of_tag(CoopWalkers.moon_tag(moon)) != moon or not MoonGravity.is_moon(moon):
		problems.append("Friends see each other there, and it pulls like a moon.")
	if not is_equal_approx(MoonGravity.fall_mps2(moon), 1.8) or not is_equal_approx(MoonGravity.jump_mps(moon), 2.0):
		problems.append("It falls at 1.8 and jumps at 2.0.")
	if FieldCalibration.can_record(moon) or ZonePresence.place_problem(moon, 1) == "":
		problems.append("No calibration ground and no depths.")
	if not SceneSwitcher.is_flight(SceneSwitcher.FARM_SCENE, SceneSwitcher.HULLABALOO_SCENE):
		problems.append("The way there is a flight.")
	var box_at_home: bool = false
	for quest: Dictionary in QuestEngine.daily_quests():
		if quest["id"] == "daily_tibby_box":
			box_at_home = DailyOffers.landing_zone(quest) == ""
		if DailyOffers.landing_zone(quest) == moon:
			problems.append("Nobody asks for anything there yet: %s." % quest["id"])
	if not box_at_home:
		problems.append("Tibby's box must be a daily ask at the farm.")
	return "\n".join(problems)


func test_the_box_ask_survives_the_flight() -> String:
	return _with(func(gs: GameStateScript, commands: Node) -> String:
		gs.lab_xp = gs.xp_for_level(3)
		var box: Dictionary = DataManager.get_record(&"quests", "daily_tibby_box", "quests")
		QuestEngine._update_dailies(gs, [box], [HOST], true)
		if QuestEngine.daily_ask(gs, HOST) != box:
			return "A first flight paid by voucher should be enough."
		if commands.execute(HOST, &"book_shuttle", [Shuttle.HULLABALOO, ALL]) != "" or gs.report_place(Shuttle.HULLABALOO, 0, HOST) != "":
			return "Could not reach Ta-Dah."
		if QuestEngine.daily_ask(gs, HOST) != box or not QuestEngine.is_offered(gs, box, [HOST], HOST):
			return "Landing or spending the voucher lost Tibby's ask."
		return "", 0, Hullabaloo.HELD)


func test_the_window_is_nine_to_one_every_day() -> String:
	for day: int in [1, 2, 7, 66, 67]:
		for hour: float in [6.5, 8.9, 9.1, 12.9, 13.1, 23.0]:
			if Shuttle.is_open(Shuttle.HULLABALOO, GameClock.elapsed_at_hour(day, hour)) != (hour > 9.0 and hour < 13.0):
				return "Day %d at %s." % [day, hour]
	return ""


# --- The leaflet ------------------------------------------------------------------------------

func test_the_leaflet_comes_once_and_only_to_who_has_been_to_phobos_with_a_license() -> String:
	return _with(func(gs: GameStateScript, _commands: Node) -> String:
		gs.shuttle_licensed = false
		gs._deliver_leaflet()
		if gs.hullabaloo_voucher != Hullabaloo.NONE:
			return "Not without the license."
		gs.shuttle_licensed = true
		gs.action_counts.clear()
		gs._deliver_leaflet()
		if gs.hullabaloo_voucher != Hullabaloo.NONE:
			return "Not before somebody has been to Phobos."
		gs._count_quest_action(THIRD, gs.REACHED_PREFIX + Shuttle.PHOBOS)
		for morning: int in 3:
			gs._deliver_leaflet()
		if gs.hullabaloo_voucher != Hullabaloo.HELD or _told(gs, "VISIT HULLABALOO") != 1:
			return "One leaflet, ever: %s." % gs.phone_log
		gs.hullabaloo_voucher = Hullabaloo.USED
		gs._deliver_leaflet()
		return "" if gs.hullabaloo_voucher == Hullabaloo.USED and _told(gs, "VISIT HULLABALOO") == 1 else "A used one does not come back.")


## The morning itself brings it, also to a farm saved long before there was a leaflet.
func test_an_old_farm_gets_it_the_next_morning() -> String:
	return _with(func(gs: GameStateScript, _commands: Node) -> String:
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		data.erase("hullabaloo_voucher")
		var next: GameStateScript = _state(500, Hullabaloo.USED)
		var problem: String = next.farm_dict_problem(data)
		if problem == "":
			next.farm_from_dict(data)
			if next.hullabaloo_voucher != Hullabaloo.NONE:
				problem = "An old save has no leaflet yet: '%s'." % next.hullabaloo_voucher
		if problem == "":
			GameClock.elapsed_days = float(DAY)
			next._on_day_started(DAY + 1)
			if next.hullabaloo_voucher != Hullabaloo.HELD or _told(next, "VISIT HULLABALOO") != 1:
				problem = "The next morning brings it: '%s'." % next.hullabaloo_voucher
		next.free()
		return problem)


## The first flight to Phobos brings nothing that day, not on the way home either: the next morning does.
func test_the_leaflet_comes_the_morning_after_the_first_phobos_visit() -> String:
	return _with(func(gs: GameStateScript, _commands: Node) -> String:
		gs.action_counts.clear()
		while not (Shuttle.is_open(Shuttle.PHOBOS, GameClock.elapsed_days) and Shuttle.recall_problem(Shuttle.PHOBOS, GameClock.elapsed_days) == ""):
			GameClock.elapsed_days += 0.5 * HOUR
			if GameClock.get_day_index() > DAY + 14:
				return "No window to Phobos in two weeks."
		var day: int = GameClock.get_day_index()
		gs._on_day_started(day)
		if gs.hullabaloo_voucher != Hullabaloo.NONE:
			return "Nobody has been to Phobos on the morning of the trip."
		var said: String = gs.book_shuttle(Shuttle.PHOBOS, ALL, HOST)
		if said != "" or not gs.has_reached(Shuttle.PHOBOS):
			return "They fly to Phobos: '%s'." % said
		for who: String in ALL:
			gs.shuttle_home(who)
		gs._end_due_trips()
		if gs.hullabaloo_voucher != Hullabaloo.NONE or _told(gs, "VISIT HULLABALOO") != 0:
			return "Not the same day: '%s'." % gs.hullabaloo_voucher
		GameClock.elapsed_days = float(floori(GameClock.elapsed_days) + 1)
		gs._on_day_started(day + 1)
		return "" if gs.hullabaloo_voucher == Hullabaloo.HELD and _told(gs, "VISIT HULLABALOO") == 1 else "The next morning brings it: '%s'." % gs.hullabaloo_voucher)


## The host alone hands it out: a guest's clock runs no morning, and one that ran anyway changes nothing.
func test_a_guests_morning_leaves_the_voucher_and_the_phone_alone() -> String:
	return _with(func(gs: GameStateScript, _commands: Node) -> String:
		var was_guest: bool = FarmCommands.guest
		var mornings: Array[int] = [0]
		var count: Callable = func(_day: int) -> void: mornings[0] += 1
		var told: Array[int] = [0]
		gs.hullabaloo_voucher_changed.connect(func() -> void: told[0] += 1)
		GameClock.day_started.connect(count)
		FarmCommands.guest = true
		GameClock.advance(1.0)
		gs._on_day_started(DAY + 1)
		FarmCommands.guest = was_guest
		GameClock.day_started.disconnect(count)
		if mornings[0] != 0:
			return "A guest's clock runs no morning."
		if gs.hullabaloo_voucher != Hullabaloo.NONE or told[0] != 0 or _told(gs, "VISIT HULLABALOO") != 0:
			return "A guest's morning brings nothing: '%s', %s." % [gs.hullabaloo_voucher, gs.phone_log]
		gs._on_day_started(DAY + 1)
		return "" if gs.hullabaloo_voucher == Hullabaloo.HELD and told[0] == 1 else "The host's does.")


# --- Booking ------------------------------------------------------------------------------------

func test_the_voucher_pays_for_four_and_only_once() -> String:
	return _with(func(gs: GameStateScript, commands: Node) -> String:
		var told: Array[int] = [0]
		gs.hullabaloo_voucher_changed.connect(func() -> void: told[0] += 1)
		var said: Variant = commands.execute(THIRD, &"book_shuttle", [Shuttle.HULLABALOO, [THIRD, HOST, GUEST, FOURTH]])
		if said != "" or gs.credits != 0 or gs.hullabaloo_voucher != Hullabaloo.USED or told[0] != 1:
			return "With an empty wallet all four fly on it: '%s', %d CR, '%s'." % [said, gs.credits, gs.hullabaloo_voucher]
		for who: String in ALL:
			var trip: Dictionary = gs.shuttle_trips.get(who, {})
			if gs.place_of(who) != Shuttle.HULLABALOO or trip.get("moon") != Shuttle.HULLABALOO \
					or not is_equal_approx(trip.get("ends_at", 0.0), GameClock.elapsed_days + 6.0 * HOUR):
				return "%s is there for six hours: %s." % [who, trip]
		# The friend who pressed at the same moment.
		if commands.execute(FOURTH, &"book_shuttle", [Shuttle.HULLABALOO, [FOURTH, HOST, GUEST, THIRD]]) == "" or gs.credits != 0 or told[0] != 1:
			return "The second press finds them gone and pays nothing."
		for who: String in ALL:
			gs.shuttle_home(who)
		if commands.execute(HOST, &"book_shuttle", [Shuttle.HULLABALOO, ALL]) == "" or not gs.shuttle_trips.is_empty():
			return "The voucher is gone, and the wallet is empty."
		gs.credits = 4 * Shuttle.fare() + 1
		said = commands.execute(HOST, &"book_shuttle", [Shuttle.HULLABALOO, ALL])
		return "" if said == "" and gs.credits == 1 else "The next trip costs four fares: '%s', %d CR." % [said, gs.credits], 0, Hullabaloo.HELD)


## A refused booking leaves the voucher in the drawer, and Phobos is never flown on it.
func test_nothing_else_spends_the_voucher() -> String:
	var cases: Dictionary[String, Callable] = {
		"out of the window": func(_gs: GameStateScript) -> void: GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 14.0),
		"no license": func(gs: GameStateScript) -> void: gs.shuttle_licensed = false,
		"nobody has been to Phobos": func(gs: GameStateScript) -> void: gs.action_counts.clear(),
		"far from the pad": func(_gs: GameStateScript) -> void: CoopWalkers.stand(HOST, Vector3(0.0, 0.0, 30.0)),
	}
	for label: String in cases:
		var problem: String = _with(func(gs: GameStateScript, commands: Node) -> String:
			cases[label].call(gs)
			var said: Variant = commands.execute(HOST, &"book_shuttle", [Shuttle.HULLABALOO, ALL])
			if said is not String or said == "" or gs.hullabaloo_voucher != Hullabaloo.HELD or gs.credits != 500 or not gs.shuttle_trips.is_empty():
				return "'%s', '%s', %d CR." % [said, gs.hullabaloo_voucher, gs.credits]
			return "", 500, Hullabaloo.HELD)
		if problem != "":
			return "%s: %s" % [label, problem]
	return _with(func(gs: GameStateScript, _commands: Node) -> String:
		for step: int in 600:
			if Shuttle.is_open(Shuttle.PHOBOS, GameClock.elapsed_days):
				break
			GameClock.elapsed_days += 0.5 * HOUR
		var said: String = gs.book_shuttle(Shuttle.PHOBOS, ALL, HOST)
		if said != "" or gs.credits != 500 - 4 * Shuttle.fare() or gs.hullabaloo_voucher != Hullabaloo.HELD:
			return "Phobos costs what it always did: '%s', %d CR." % [said, gs.credits]
		return "", 500, Hullabaloo.HELD)


# --- Up there and home ----------------------------------------------------------------------------

func test_a_late_traveler_is_brought_home() -> String:
	return _with(func(gs: GameStateScript, _commands: Node) -> String:
		gs.book_shuttle(Shuttle.HULLABALOO, ALL, HOST)
		gs.shuttle_home(FOURTH)
		var wallet: int = gs.credits
		GameClock.elapsed_days += 5.9 * HOUR
		gs._end_due_trips()
		if gs.place_of(FOURTH) != ZonePresence.FARM or gs.place_of(HOST) != Shuttle.HULLABALOO or gs.shuttle_trips.size() != 3:
			return "One went home by the console, three are still there: %s." % gs.shuttle_trips
		GameClock.elapsed_days += 0.2 * HOUR
		gs._end_due_trips()
		for who: String in ALL:
			if gs.place_of(who) != ZonePresence.FARM or not CoopWalkers.is_out(who):
				return "%s is home, at the pad." % who
		return "" if gs.shuttle_trips.is_empty() and gs.credits == wallet else "The recall is free, as on Phobos.")


## The voucher went on the trip, and a trip that ends in the recall does not bring it back.
func test_a_recalled_trip_keeps_the_voucher_spent() -> String:
	return _with(func(gs: GameStateScript, _commands: Node) -> String:
		var said: String = gs.book_shuttle(Shuttle.HULLABALOO, ALL, HOST)
		if said != "" or gs.hullabaloo_voucher != Hullabaloo.USED:
			return "They fly on it: '%s'." % said
		GameClock.elapsed_days += 6.1 * HOUR
		gs._end_due_trips()
		if not gs.shuttle_trips.is_empty() or gs.place_of(HOST) != ZonePresence.FARM:
			return "The recall brings them home."
		GameClock.elapsed_days = float(floori(GameClock.elapsed_days) + 1)
		gs._on_day_started(DAY + 1)
		if gs.hullabaloo_voucher != Hullabaloo.USED or gs.credits != 500 or _told(gs, "VISIT HULLABALOO") != 0:
			return "Spent stays spent, the next morning too: '%s', %d CR." % [gs.hullabaloo_voucher, gs.credits]
		return "", 500, Hullabaloo.HELD)


## From the town one talks to who lives there and to nobody else, and the farm's work waits.
func test_bunting_is_talked_to_in_town_only() -> String:
	return _with(func(gs: GameStateScript, commands: Node) -> String:
		var said: Variant = commands.execute(GUEST, &"talk_to_npc", [Hullabaloo.BUNTING])
		if not is_same(said, Hullabaloo.line("bunting_far")) or gs.talked_today(Hullabaloo.BUNTING, GUEST):
			return "Not from the farm: '%s'." % [said]
		gs.book_shuttle(Shuttle.HULLABALOO, ALL, HOST)
		for who: String in [HOST, GUEST]:
			said = commands.execute(who, &"talk_to_npc", [Hullabaloo.BUNTING])
			if not is_same(said, "") or not gs.talked_today(Hullabaloo.BUNTING, who):
				return "%s talks to them in town: '%s'." % [who, said]
			for person: String in [Hullabaloo.FIZZ, Hullabaloo.OTTO]:
				said = commands.execute(who, &"talk_to_npc", [person])
				if not is_same(said, "") or not gs.talked_today(person, who):
					return "%s talks to %s in town: '%s'." % [who, person, said]
			for other: String in NpcMoods.IDS:
				if other in Hullabaloo.PEOPLE:
					continue
				said = commands.execute(who, &"talk_to_npc", [other])
				if is_same(said, "") or gs.talked_today(other, who):
					return "%s is not up there for %s: '%s'." % [other, who, said]
		gs.shuttle_home(GUEST)
		for person: String in Hullabaloo.PEOPLE:
			if gs.npc_reach_problem(person, GUEST) != Hullabaloo.line(person + "_far"):
				return "Home again, %s is out of earshot." % person
		for person: String in [Hullabaloo.FIZZ, Hullabaloo.OTTO]:
			if not is_same(commands.execute(GUEST, &"talk_to_npc", [person]), Hullabaloo.line(person + "_far")):
				return "%s is not for the farm." % person
		return "")


func test_the_farms_work_waits_for_who_is_in_town() -> String:
	return _with(func(gs: GameStateScript, commands: Node) -> String:
		gs.book_shuttle(Shuttle.HULLABALOO, ALL, HOST)
		var said: Variant = commands.execute(HOST, &"book_shuttle", [Shuttle.HULLABALOO, ALL])
		return "" if is_same(said, CommandsScript.MOON_REFUSAL) and commands.execute(HOST, &"till", [Vector3i.ZERO]) == false else "The terminal and the beds are at home: '%s'." % [said])


# --- The save and the guest -------------------------------------------------------------------------

func test_a_damaged_voucher_is_refused_and_a_good_one_is_kept() -> String:
	return _with(func(gs: GameStateScript, _commands: Node) -> String:
		var next: GameStateScript = _state()
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var problem: String = ""
		for bad: Variant in ["twice", 1, null, true, ["held"], {}]:
			data["hullabaloo_voucher"] = bad
			if problem == "" and not next.farm_dict_problem(data).contains("hullabaloo_voucher"):
				problem = "%s is no voucher." % [bad]
		for good: String in Hullabaloo.VOUCHERS:
			data["hullabaloo_voucher"] = good
			if problem == "":
				problem = next.farm_dict_problem(data)
			next.farm_from_dict(data)
			if problem == "" and next.hullabaloo_voucher != good:
				problem = "'%s' became '%s'." % [good, next.hullabaloo_voucher]
		next.free()
		return problem)


func test_a_save_in_town_opens_in_town() -> String:
	var me: String = GameState.local_player_id
	var held: Dictionary = bytes_to_var(var_to_bytes(SaveGame.snapshot()))
	var held_open: bool = SaveGame.farm_open
	GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 10.0)
	GameState.shuttle_trips = { me: { "moon": Shuttle.HULLABALOO, "ends_at": GameClock.elapsed_days + 6.0 * HOUR } }
	GameState.player_places[me] = [Shuttle.HULLABALOO, 0]
	GameState.hullabaloo_voucher = Hullabaloo.USED
	var data: Dictionary = bytes_to_var(var_to_bytes(SaveGame.snapshot()))
	var problem: String = SaveGame.restore(data)
	if problem == "" and (SaveGame.open_scene != SceneSwitcher.HULLABALOO_SCENE or GameState.place_of(me) != Shuttle.HULLABALOO or GameState.hullabaloo_voucher != Hullabaloo.USED):
		problem = "It opens in town: %s." % SaveGame.open_scene
	data["clock"]["elapsed_days"] = GameClock.elapsed_at_hour(DAY, 16.5)
	if problem == "":
		problem = SaveGame.restore(data)
	if problem == "" and (SaveGame.open_scene != SceneSwitcher.FARM_SCENE or not GameState.shuttle_trips.is_empty()):
		problem = "After the trip it opens at the farm: %s." % SaveGame.open_scene
	SaveGame.restore(held)
	SaveGame.farm_open = held_open
	return problem


## A guest who joins late has the leaflet and sees the trip; one who stays home stays on the farm.
func test_a_guest_has_the_same_leaflet_and_the_same_trip() -> String:
	return _with(func(gs: GameStateScript, _commands: Node) -> String:
		var guest: GameStateScript = _state()
		var was_guest: bool = FarmCommands.guest
		var open: bool = SaveGame.farm_open
		FarmCommands.guest = true
		var problem: String = FarmSync.join(FarmSync.capture(gs), guest)
		if problem == "" and guest.hullabaloo_voucher != Hullabaloo.HELD:
			problem = "Who joins late has the leaflet."
		FarmCommands.guest = false
		CoopWalkers.stand(FOURTH, Vector3(0.0, 0.0, 30.0))
		var three: Array[String] = [HOST, GUEST, THIRD]
		if problem == "":
			problem = gs.book_shuttle(Shuttle.HULLABALOO, three, HOST)
		FarmCommands.guest = true
		var told: Array[int] = [0]
		guest.hullabaloo_voucher_changed.connect(func() -> void: told[0] += 1)
		if problem == "":
			problem = FarmSync.update(FarmSync.capture(gs), guest)
		if problem == "" and (guest.hullabaloo_voucher != Hullabaloo.USED or told[0] != 1 or guest.shuttle_trips != gs.shuttle_trips):
			problem = "Told %s: '%s', %s." % [told, guest.hullabaloo_voucher, guest.shuttle_trips]
		if problem == "" and Shuttle.hub_to_join(guest.shuttle_trips[GUEST], SceneSwitcher.FARM_SCENE) != SceneSwitcher.HULLABALOO_SCENE:
			problem = "Who flies goes to the town."
		if problem == "" and (guest.shuttle_trips.has(FOURTH) or guest.place_of(FOURTH) != ZonePresence.FARM):
			problem = "Who stayed home is home."
		FarmCommands.guest = was_guest
		SaveGame.farm_open = open
		guest.free()
		return problem, 500, Hullabaloo.HELD)


## The look is each player's own: no file that saves, sends or decides knows of it.
func test_the_look_is_never_saved_and_never_sent() -> String:
	var files: Array[String] = ["GameState", "SaveGame", "CoopSync", "FarmSync", "FarmCommands", "CoopSession", "CoopWalkers"]
	for file: String in files:
		var path: String = "res://scripts/autoload/%s.gd" % file
		if not FileAccess.file_exists(path):
			return "%s is gone: look where it went." % path
		if FileAccess.get_file_as_string(path).to_lower().contains("comic"):
			return "%s names the comic look." % path
	return ""
