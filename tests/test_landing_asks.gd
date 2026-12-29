extends RefCounted
## Landing asks: whoever lands on Phobos, Deimos or at the belt outpost is asked one small
## thing by the people there, which can be done there that day (QuestEngine.landed, DailyOffers).
## One ask a day all the same. The clock, the session's players, the guest flag and
## SaveGame.farm_open are put back; every farm is freed.

const PhobosTests := preload("res://tests/test_phobos_deep.gd")

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ProfileScript: GDScript = preload("res://scripts/autoload/CoopProfile.gd")
const HOST: String = "player_1"
const KEY: String = "abcdef0123456789abcdef0123456789"
const PHOBOS: String = Shuttle.PHOBOS
const DEIMOS: String = Shuttle.DEIMOS
const BELT: String = Shuttle.BELT
const STRAY: String = "daily_phobos_stray"
const DATA: String = "daily_phobos_data"
const CRATE: String = "daily_deimos_crate"
const CACHE: String = "daily_deimos_cache"
const SAMPLE: String = "daily_belt_sample"
const PAIR: String = "daily_belt_pair"
const ASKS: Dictionary = { PHOBOS: [STRAY, DATA], DEIMOS: [CRATE, CACHE], BELT: [SAMPLE, PAIR] }
const ROW: String = "daily_orin_row"
const ASK: String = "Today's ask:"

var _farms: Array[Node] = []


func _run(body: Callable) -> String:
	var days: float = GameClock.elapsed_days
	var players: Array[String] = CoopSession.players.duplicate()
	var open: bool = SaveGame.farm_open
	GameClock.elapsed_days = 0.3
	var none: Array[String] = []
	CoopSession.players = none
	# A body that stops on a script error returns null, which must not pass.
	var out: Variant = body.call()
	for farm: Node in _farms:
		farm.free()
	_farms.clear()
	CoopWalkers.out.clear()
	FarmCommands.guest = false
	CoopSession.players = players
	SaveGame.farm_open = open
	GameClock.elapsed_days = days
	return out if out is String else "The test stopped early or did not return a String."


func _farm(level: int = 60, world_seed: int = 77) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(world_seed)
	gs.reset_credibility()
	gs.local_player_id = HOST
	gs.lab_xp = gs.xp_for_level(level)
	_farms.append(gs)
	return gs


func _shipped(id: String) -> Dictionary:
	return DataManager.get_record(&"quests", id, "quests")


func _give_proof(gs: Node, player: String = HOST) -> void:
	(gs.player_quest_state.get_or_add(player, {}) as Dictionary)[gs.CACHE_QUEST] = { "accepted": 1, "steps_done": ["open"], "base": {}, "shown": {}, "players": [player], "done": 1, "carried": {} }


## `player` flies to `place`, and their screen says they are there. "" or why not.
func _land(gs: Node, place: String, player: String = HOST) -> String:
	var trip: Dictionary = { "moon": place, "ends_at": GameClock.elapsed_days + 0.25 }
	if place == BELT:
		trip = { "moon": place, "ends_at": Shuttle.haul_end(place, GameClock.elapsed_days), "expedition": true }
	gs.shuttle_trips[player] = trip
	return gs.report_place(place, 0, player)


func _go_home(gs: Node, player: String = HOST) -> void:
	gs.shuttle_trips.erase(player)
	gs.report_place(ZonePresence.FARM, 0, player)


## The daily asks `player` holds, of any day.
func _held(gs: Node, player: String = HOST) -> Array[String]:
	var out: Array[String] = []
	for id: Variant in (gs.player_quest_state.get(player, {}) as Dictionary):
		if QuestEngine.is_daily_id(str(id)):
			out.append(str(id))
	return out


func _entry(gs: Node, id: String, player: String = HOST) -> Dictionary:
	return (gs.player_quest_state.get(player, {}) as Dictionary).get(id, {})


func _lines(gs: Node, part: String) -> int:
	return gs.phone_log.filter(func(line: String) -> bool: return line.contains(part)).size()


func _morning(gs: Node, day: int, present: Array[String] = [HOST]) -> void:
	GameClock.elapsed_days = float(day - 1)
	gs.update_quests(present)


## The look after a command: nothing new is offered.
func _after(gs: Node, present: Array[String] = [HOST]) -> void:
	gs.update_quests(present, false)


## Holds Orin's row as this morning's ask, `tilled` cells of it done.
func _hold_row(gs: Node, tilled: int = 0) -> void:
	var own: Dictionary = gs.player_quest_state.get_or_add(HOST, {})
	QuestEngine._update_one(gs, _shipped(ROW), own, [HOST] as Array[String], true, HOST)
	_till(gs, tilled)
	_after(gs)


func _till(gs: Node, count: int) -> void:
	var plot: Rect2i = gs.FIELD
	for x: int in range(plot.position.x, plot.end.x):
		for z: int in range(plot.position.y, plot.end.y):
			if count > 0 and gs.till(Vector3i(x, 0, z), HOST):
				count -= 1


## `player` takes up to `count` samples from the claims, as they are walked. How many they got.
func _take_samples(gs: Node, count: int, player: String = HOST) -> int:
	var day: int = GameClock.get_day_index()
	var got: int = 0
	for depth: int in range(1, BeltDepth.MAX_DEPTH + 1):
		if got >= count or gs.change_belt_depth(depth, player) != "":
			break
		for find: Dictionary in BeltDepth.layout(gs.world_seed, depth, day)["finds"]:
			if got < count and gs.take_belt_find(str(find["id"]), day, player) == "":
				got += 1
	while gs.depth_of(player) > 0:
		gs.change_belt_depth(gs.depth_of(player) - 1, player)
	return got


## `player` does what `ask` asks for, with the game's own actions, from the hub they landed at.
func _do(gs: Node, ask: String, player: String = HOST) -> void:
	var day: int = GameClock.get_day_index()
	match ask:
		STRAY:
			for index: int in PhobosServiceTunnel.stray_indices_for_day(day):
				if gs.catch_stray(index, day, player) == "":
					return
		DATA:
			gs.enter_phobos_deep(player)
			for deck: Dictionary in [PhobosDepth.layout(gs.world_seed, day), PhobosDepth2.layout(gs.world_seed, day)]:
				for find: Dictionary in deck["finds"]:
					if str(find["kind"]) == "station_data" and PhobosTests.take_at_case(gs, str(find["id"]), day, player) == "":
						return
		CRATE:
			gs.enter_deimos_deep(player)
			for crate: Dictionary in DeimosDepth.layout(gs.world_seed, day)["crates"]:
				if gs.open_deimos_crate(str(crate["id"]), day, player) == "":
					return
		CACHE:
			gs.open_cache(player)
		SAMPLE:
			_take_samples(gs, 1, player)
		PAIR:
			_take_samples(gs, 2, player)


# --- The data -----------------------------------------------------------------------

func test_two_asks_for_each_landing_and_none_pays_for_its_flight() -> String:
	var problems: PackedStringArray = []
	var shipped: Array[String] = []
	var farm_count: int = 0
	for quest: Dictionary in QuestEngine.daily_quests():
		if DailyOffers.landing_zone(quest) != "":
			shipped.append(str(quest["id"]))
		else:
			farm_count += 1
	if farm_count != 27:
		problems.append("Expected 27 farm asks, got %d." % farm_count)
	if shipped != [STRAY, DATA, CRATE, CACHE, SAMPLE, PAIR]:
		problems.append("Six landing asks whose data is right: %s" % [shipped])
	for place: String in ASKS:
		var givers: Array[String] = []
		var most: int = 0
		for id: String in ASKS[place]:
			var quest: Dictionary = _shipped(id)
			var rewards: Dictionary = quest["rewards"]
			if str(quest["zone"]) != place or int(rewards["credits"]) > 60 or int(rewards["xp_certificate"]) != 25:
				problems.append("%s is %s's and pays no more than a farm ask: %s" % [id, place, rewards])
			for path: String in [str(quest["offer_line"]), str(rewards["phone"])]:
				if QuestEngine.phone_line(path) == path:
					problems.append("%s: no text at '%s'." % [id, path])
			if QuestEngine.giver_name(quest).contains("_"):
				problems.append("%s: its giver has no name for the phone." % id)
			givers.append(str(quest["giver"]))
			most = maxi(most, int(rewards["credits"]))
		if givers[0] == givers[1]:
			problems.append("%s: two people, so two days running need not be the same one." % place)
		# The best asks of a whole stay against the fare alone, without the camp's supplies.
		var stay: int = Shuttle.haul_nights(place) if Shuttle.is_long_haul(place) else 1
		var fare: int = Shuttle.haul_fare(place) if Shuttle.is_long_haul(place) else Shuttle.fare()
		if most * stay > fare:
			problems.append("%s: %d CR over %d days is more than the fare of %d CR." % [place, most * stay, stay, fare])
	return "\n".join(problems)


func test_an_offer_for_a_landing_with_no_finds_is_refused() -> String:
	for wrong: Dictionary in [{ "when": "landing_finds", "zone": Shuttle.OUTER_MOONS }, { "when": "landing_finds" }, { "when": "landing_finds", "zone": PHOBOS, "kind": "cheese" }]:
		var quest: Dictionary = _shipped(DATA).duplicate(true)
		quest["offer"] = wrong
		if QuestEngine.data_problem(quest) == "":
			return "This offer must be refused: %s" % wrong
	return ""


# --- Given, and always doable ---------------------------------------------------------

func test_the_surface_cache_does_not_count_as_deep_stores() -> String:
	return _run(func() -> String:
		var gs: GameStateScript = _farm()
		if _land(gs, DEIMOS) != "" or _held(gs) != [CRATE]:
			return "The landing must give One Crate Short."
		_give_proof(gs)
		if gs.open_cache(HOST) != "":
			return "The cache should hold a new species."
		_after(gs)
		if QuestEngine.daily_done(gs, HOST) or not gs.held_xp_certificates(HOST).is_empty():
			return "The surface cache paid for a Deep stores crate."
		_do(gs, CRATE)
		_after(gs)
		return "" if QuestEngine.daily_done(gs, HOST) else "A crate down the hatch should count.")


## 40 farms, each landing at each place, on a day and at a lab level of their own.
func test_on_forty_farms_what_is_asked_can_be_done_there_that_day() -> String:
	return _run(func() -> String:
		var seen: Dictionary = {}
		for world_seed: int in range(1, 41):
			var level: int = [20, 44, 45, 80][world_seed % 4]
			@warning_ignore("integer_division")
			var proof: bool = (world_seed / 4) % 2 == 0
			for place: String in ASKS:
				GameClock.elapsed_days = float(world_seed % 13) + 0.3
				var gs: GameStateScript = _farm(level, world_seed)
				if proof:
					_give_proof(gs)
				var name: String = "Farm %d (lab level %d, proof %s), %s" % [world_seed, level, proof, place]
				var reason: String = _land(gs, place)
				if reason != "":
					return "%s: the landing: %s" % [name, reason]
				var held: Array[String] = _held(gs)
				if place == DEIMOS and level < 45 and not proof:
					if not held.is_empty():
						return "%s: everything is shut to them, and they are asked %s." % [name, held]
					continue
				if held.size() != 1 or not held[0] in ASKS[place] or _lines(gs, ASK) != 1:
					return "%s: one ask of the people there, got %s." % [name, held]
				if QuestEngine.daily_done(gs, HOST):
					return "%s: %s is done before anything is." % [name, held[0]]
				seen[held[0]] = true
				_do(gs, held[0])
				_after(gs)
				if not QuestEngine.daily_done(gs, HOST):
					return "%s: %s can't be done there." % [name, held[0]]
				if gs.held_xp_certificates(HOST).size() != 1 or _lines(gs, QuestEngine.phone_line(str(_shipped(held[0])["rewards"]["phone"]))) != 1:
					return "%s: %s pays once, with a line from its giver." % [name, held[0]]
		return "" if seen.size() == 6 else "All six come up: %s" % [seen.keys()])


func test_what_friends_have_used_up_is_not_asked_for() -> String:
	return _run(func() -> String:
		var day: int = GameClock.get_day_index()
		var gs: GameStateScript = _farm(60)
		_hold_row(gs)
		var ids: Array[String] = []
		for depth: int in range(1, 4):
			for find: Dictionary in BeltDepth.layout(gs.world_seed, depth, day)["finds"]:
				ids.append(str(find["id"]))
		gs.belt_finds_taken = { "day": day, "ids": ids }
		_land(gs, BELT)
		if _held(gs) != [ROW]:
			return "Every sample they can reach is gone: the morning's ask stays, got %s." % [_held(gs)]
		for world_seed: int in range(1, 13):
			var one: GameStateScript = _farm(60, world_seed)
			var most: Array[String] = ids.slice(1)
			one.belt_finds_taken = { "day": day, "ids": most }
			_land(one, BELT)
			if _held(one) != [SAMPLE]:
				return "With one sample left nobody asks for two: %s" % [_held(one)]
		# Phobos: the strays all caught, and the decks shut to this lab.
		var low: GameStateScript = _farm(20)
		low.strays_caught = { "day": day, "ids": PhobosServiceTunnel.stray_indices_for_day(day) }
		_land(low, PHOBOS)
		if not _held(low).is_empty():
			return "Nothing left on Phobos: %s" % [_held(low)]
		# Deimos: every crate but the locked ones open, and no proof.
		var crates: GameStateScript = _farm(60)
		var opened: Array[String] = []
		for crate: Dictionary in DeimosDepth.layout(crates.world_seed, day)["crates"]:
			if not bool(crate["locked"]):
				opened.append(str(crate["id"]))
		crates.deimos_crates_opened = { "day": day, "ids": opened }
		_land(crates, DEIMOS)
		if not _held(crates).is_empty():
			return "Only locked crates are left: %s" % [_held(crates)]
		_give_proof(crates)
		crates.deimos_cache = { "day": day, "opened": true }
		_land(crates, DEIMOS)
		return "" if _held(crates) == [CRATE] else "With the proof the locked ones will do: %s" % [_held(crates)])


func test_a_friend_who_does_it_first_moves_the_ask_on() -> String:
	return _run(func() -> String:
		for place: String in ASKS:
			for world_seed: int in range(1, 9):
				var gs: GameStateScript = _farm(60, world_seed)
				var id: String = gs.let_in_guest(KEY, {}, [HOST] as Array[String], ProfileScript.no_record())
				var both: Array[String] = [HOST, id]
				CoopSession.players = both
				_give_proof(gs)
				_give_proof(gs, id)
				_land(gs, place)
				_land(gs, place, id)
				var held: String = _held(gs)[0]
				_do(gs, held, id)
				_after(gs, both)
				if not QuestEngine.daily_done(gs, HOST):
					return "The friend used it up and the host's %s is stuck." % held
		return "")


# --- One a day ------------------------------------------------------------------------

func test_a_farm_ask_makes_room_only_while_nothing_of_it_is_done() -> String:
	return _run(func() -> String:
		var fresh: GameStateScript = _farm()
		_hold_row(fresh)
		_land(fresh, PHOBOS)
		if _held(fresh).size() != 1 or not _held(fresh)[0] in ASKS[PHOBOS]:
			return "A row nobody can till from Phobos makes room: %s" % [_held(fresh)]
		var begun: GameStateScript = _farm()
		_hold_row(begun, 4)
		_land(begun, PHOBOS)
		if _held(begun) != [ROW] or int(_entry(begun, ROW)["shown"].get("till", 0)) != 4:
			return "Four cells tilled are not thrown away: %s" % [begun.player_quest_state]
		var done: GameStateScript = _farm()
		_hold_row(done, 6)
		if not QuestEngine.daily_done(done, HOST):
			return "The test needs the row done."
		var lines: int = done.phone_log.size()
		_land(done, PHOBOS)
		return "" if _held(done) == [ROW] and done.phone_log.size() == lines else "Today's ask is done: no second one, got %s." % [_held(done)])


func test_out_home_and_out_again_is_one_ask() -> String:
	return _run(func() -> String:
		var gs: GameStateScript = _farm()
		_land(gs, PHOBOS)
		var held: Array[String] = _held(gs)
		var given: Dictionary = _entry(gs, held[0]).duplicate(true)
		_go_home(gs)
		_land(gs, PHOBOS)
		gs.report_place(PHOBOS, 0, HOST)
		if _held(gs) != held or _entry(gs, held[0]) != given or _lines(gs, ASK) != 1:
			return "The same ask, said once: %s, was %s" % [gs.player_quest_state, held]
		# Another moon, with the first ask not done: its own takes over, and there is still one.
		_go_home(gs)
		_land(gs, DEIMOS)
		if _held(gs) != [CRATE] or QuestEngine.daily_done(gs, HOST):
			return "Deimos asks in Phobos's place: %s" % [_held(gs)]
		_do(gs, CRATE)
		_after(gs)
		var credits: int = gs.credits
		for place: String in [DEIMOS, PHOBOS, BELT]:
			_go_home(gs)
			_land(gs, place)
			_after(gs)
			if _held(gs) != [CRATE] or gs.credits != credits or _lines(gs, ASK) != 2:
				return "Done for today, wherever they fly: %s" % [_held(gs)]
		return "")


func test_it_is_gone_the_next_morning_and_the_farm_never_asks_it() -> String:
	return _run(func() -> String:
		var gs: GameStateScript = _farm()
		_land(gs, PHOBOS)
		_go_home(gs)
		var credits: int = gs.credits
		for day: int in range(2, 40):
			_morning(gs, day)
			var held: Array[String] = _held(gs)
			if held.size() != 1 or DailyOffers.landing_zone(_shipped(held[0])) != "":
				return "Day %d at home: one ask of the farm's, got %s" % [day, held]
			if day == 2 and gs.credits != credits:
				return "A missed ask costs nothing."
		return "")


# --- Nights at the belt -----------------------------------------------------------------

func test_each_morning_at_the_belt_has_an_ask_of_the_belt_s() -> String:
	return _run(func() -> String:
		for world_seed: int in range(1, 13):
			GameClock.elapsed_days = 0.3
			var gs: GameStateScript = _farm(60, world_seed)
			_land(gs, BELT)
			var before: String = ""
			for day: int in range(1, 4):
				if day > 1:
					_morning(gs, day)
				var held: Array[String] = _held(gs)
				if held.size() != 1 or not held[0] in ASKS[BELT] or int(_entry(gs, held[0])["accepted"]) != day:
					return "Farm %d day %d: a new ask of the belt's, got %s" % [world_seed, day, gs.player_quest_state]
				if held[0] == before:
					return "Farm %d day %d: the kitchen and the dock take turns." % [world_seed, day]
				before = held[0]
				_do(gs, held[0])
				_after(gs)
				if not QuestEngine.daily_done(gs, HOST):
					return "Farm %d day %d: %s can't be done." % [world_seed, day, held[0]]
			# The flight home lands with day 4's first light.
			_morning(gs, 4)
			var home: Array[String] = _held(gs)
			if home.size() != 1 or DailyOffers.landing_zone(_shipped(home[0])) != "":
				return "Farm %d: on the return morning the farm asks: %s" % [world_seed, home]
		return "")


# --- Saves and guests ---------------------------------------------------------------------

func test_a_save_loaded_on_a_moon_gives_no_second_ask() -> String:
	return _run(func() -> String:
		for finished: bool in [false, true]:
			var gs: GameStateScript = _farm()
			_land(gs, PHOBOS)
			var held: Array[String] = _held(gs)
			if finished:
				_do(gs, held[0])
				_after(gs)
			gs.quests_known.assign(QuestEngine.all_ids())
			var back: GameStateScript = _farm(1)
			var problem: String = back.farm_from_dict(str_to_var(var_to_str(gs.farm_to_dict())))
			if problem != "":
				return "The save must load: %s" % problem
			var lines: int = back.phone_log.size()
			back.update_quests_on_load()
			back.report_place(PHOBOS, 0, HOST)
			if _held(back) != held or _entry(back, held[0]) != _entry(gs, held[0]) or back.phone_log.size() != lines:
				return "The ask is as it was saved (done: %s): %s" % [finished, back.player_quest_state]
			if not finished:
				_do(back, held[0])
				_after(back)
				if not QuestEngine.daily_done(back, HOST):
					return "And it can still be done after the load."
		return "")


func test_a_guest_who_lands_is_asked_by_the_host() -> String:
	return _run(func() -> String:
		var gs: GameStateScript = _farm()
		var id: String = gs.let_in_guest(KEY, {}, [HOST] as Array[String], ProfileScript.no_record())
		var both: Array[String] = [HOST, id]
		CoopSession.players = both
		_morning(gs, 1, both)
		GameClock.elapsed_days = 0.3
		var hosts: Array[String] = _held(gs)
		if gs.report_place(BELT, 0, id) == "" or not DailyOffers.landing_zone(QuestEngine.daily_ask(gs, id)) == "":
			return "A report with no trip is refused and gives nothing."
		_land(gs, BELT, id)
		if _held(gs, id).size() != 1 or not _held(gs, id)[0] in ASKS[BELT] or _held(gs) != hosts:
			return "The guest alone is asked: %s" % [gs.player_quest_state]
		_do(gs, _held(gs, id)[0], id)
		_after(gs, both)
		if not QuestEngine.daily_done(gs, id):
			return "And can do it: %s" % [gs.player_quest_state]
		# A guest's own copy of the farm hands out nothing.
		var copy: GameStateScript = _farm()
		FarmCommands.guest = true
		QuestEngine.landed(copy, HOST, PHOBOS)
		FarmCommands.guest = false
		return "" if copy.player_quest_state.is_empty() else "Only the host asks.")
