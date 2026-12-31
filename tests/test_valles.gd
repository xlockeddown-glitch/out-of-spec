extends "res://tests/coop_net.gd"
## Valles Marineris (docs/design/zones.md section 11, slices 30 and 122): the canyon hub, four depths from the
## seed, wind, thin air, the long first drive, the layered-cores quest, the deep gate, the saved fields and
## the co-op sync. Every number is a [PLACEHOLDER].

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const HOST := "player_1"
const GUEST := "player_2"
const SEED := 424242
const ZONE: String = "valles_marineris"
const HOUR: float = 1.0 / 24.0


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	return gs


## Runs `body` with the global clock at `elapsed` days and restores it.
func _at(elapsed: float, body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = elapsed
	var out: Variant = body.call()
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


## A farm whose rover has driven into the canyon from the road (the host is in it, at the hub).
func _inside(gs: GameStateScript) -> String:
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, GameState.VALLES_PAD)
	return gs.move_rover_valles(true, HOST)


## Opens Layer by Layer for the farm: the players have reached the canyon and the lab is level 50.
func _open_quest(gs: GameStateScript, who: Array[String]) -> void:
	gs.lab_xp = gs.xp_for_level(50)
	for id: String in who:
		var counts: Dictionary = gs.action_counts.get_or_add(id, {}) as Dictionary
		counts["reached_valles_marineris"] = { "count": 1, "xp": 0 }
	QuestEngine.update(gs, who)


## The host's rover on depth 1 at a find of `data`, the host there.
func _at_find(gs: GameStateScript, data: Dictionary, find: Dictionary) -> void:
	gs.rover_depth = 1
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
	gs.player_places[HOST] = [ZONE, 1]


# --- The hub and the entrance --------------------------------------------------------

func test_the_hub_scene_loads_and_the_zone_row_points_to_it() -> String:
	var packed: PackedScene = load("res://scenes/valles_marineris.tscn")
	if packed == null or not packed.can_instantiate():
		return "scenes/valles_marineris.tscn does not load."
	if ZoneData.hub_scene(&"valles_marineris") != SceneSwitcher.VALLES_SCENE or not ZoneData.is_playable(&"valles_marineris"):
		return "The zones.json row does not point to the hub scene, or the zone is not playable."
	if SceneSwitcher.scene_for_zone(ZONE) != SceneSwitcher.VALLES_SCENE or not SceneSwitcher.is_zone_scene(SceneSwitcher.VALLES_SCENE):
		return "SceneSwitcher does not map Valles Marineris to its scene."
	if str(ZoneData.zone(&"valles_marineris").get("entrance", "")) != "A long drive east along the canyon road.":
		return "The entrance text is wrong."
	var holder := Node3D.new()
	var wall: Node3D = VallesLook.add_band_wall(holder, Vector3.ZERO, Vector2(6.0, 1.0))
	VallesLook.add_talus(holder, Vector3.ZERO, 4.0)
	var runs: int = wall.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Run")).size()
	var talus: bool = holder.get_node_or_null("Talus") != null
	holder.free()
	if runs < 2 or runs > 3 or not talus:
		return "The canyon wall or the talus did not build (%d runs, talus %s)." % [runs, talus]
	var seen: Array[Color] = []
	for color: Color in VallesLook.BANDS:
		if color in seen:
			return "Two wall bands share a colour."
		seen.append(color)
	return ""


func test_below_level_fifty_the_road_warns_and_still_lets_you_in() -> String:
	if ZoneData.warning_text(&"valles_marineris", 3) == "" or ZoneData.warning_text(&"valles_marineris", 49) == "":
		return "A lab level under 50 got no warning."
	if ZoneData.warning_text(&"valles_marineris", ZoneData.band(&"valles_marineris").x) != "":
		return "The band's first level is in the band: no warning."
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		var let_in: String = _inside(gs)  # the warning is the screen's; the host does not gate on level
		var ok: bool = let_in == "" and gs.rover_zone == ZONE and gs.rover_lent and gs.rover_depth == 0
		gs.free()
		return "" if ok else "The warned road kept the rover out: '%s'." % let_in)
	return run


func test_fast_travel_is_listed_only_after_the_first_visit() -> String:
	for row: Dictionary in FastTravel.destinations(50, []):
		if row["id"] == ZONE:
			return "Valles Marineris is listed before the first visit."
	for row: Dictionary in FastTravel.destinations(50, [ZONE]):
		if row["id"] == ZONE:
			return ""
	return "Valles Marineris is not listed after the first visit."


func test_the_command_is_on_the_list_and_the_protocol_moved() -> String:
	if not &"move_rover_valles" in FarmCommands.ACTIONS:
		return "move_rover_valles is not a farm command."
	return "" if SessionScript.PROTOCOL == ProtocolPin.EXPECTED else "The protocol is %d, not %d." % [SessionScript.PROTOCOL, ProtocolPin.EXPECTED]


# --- The depths ----------------------------------------------------------------------

func test_depths_are_the_same_for_the_same_seed_and_day_and_differ_by_depth_and_day() -> String:
	var a: Dictionary = VallesDepth.layout(SEED, 1, 5)
	var b: Dictionary = VallesDepth.layout(SEED, 1, 5)
	if a.is_empty() or var_to_bytes(a) != var_to_bytes(b):
		return "The same seed, depth and day gave two layouts."
	var by_day: bool = false
	for day: int in [6, 7, 8, 9]:
		by_day = by_day or var_to_bytes(VallesDepth.layout(SEED, 1, day)) != var_to_bytes(a)
	if not by_day:
		return "Four new days gave the same depth 1."
	var deeper: Dictionary = VallesDepth.layout(SEED, 2, 5)
	if deeper.is_empty() or var_to_bytes(deeper["finds"]) == var_to_bytes(a["finds"]):
		return "Depth 2 is empty or has depth 1's finds."
	if not VallesDepth.layout(SEED, 0, 5).is_empty() or ZoneDepth.max_depth_of(ZONE) != VallesDepth.MAX_DEPTH:
		return "Valles has a depth outside 1 to %d." % VallesDepth.MAX_DEPTH
	for find: Dictionary in a["finds"]:
		if not str(find["kind"]) in VallesDepth.KINDS or VallesDepth.reward(str(find["kind"])).is_empty():
			return "A find has no kind or no reward: %s" % [find]
		if str(find["kind"]) == "sediment" and int(find["band"]) not in range(VallesLook.BANDS.size()):
			return "A core has no wall band: %s" % [find]
	if (a["finds"] as Array).size() != VallesDepth.find_count():
		return "Depth 1 has %d finds (want %d)." % [(a["finds"] as Array).size(), VallesDepth.find_count()]
	return ""


func test_a_find_is_taken_host_run_once_a_day_and_only_by_a_player_in_the_zone() -> String:
	var problems: Array[String] = []
	var day: int = 6
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		var data: Dictionary = VallesDepth.layout(SEED, 1, day)
		var find: Dictionary = (data["finds"] as Array)[0]
		_at_find(gs, data, find)
		var pay: Dictionary = VallesDepth.reward(str(find["kind"]))
		var credits: int = gs.credits
		var ore: int = gs.crystal_ore
		gs.player_places[HOST] = [ZonePresence.FARM, 0]
		if gs.take_find(str(find["id"]), day, HOST) == "":
			problems.append("A player at the farm took a find in the canyon.")
		gs.player_places[HOST] = [ZONE, 1]
		var why: String = gs.take_find(str(find["id"]), day, HOST)
		if why != "":
			problems.append("A find was refused: '%s'" % why)
		if gs.credits != credits + int(pay.get("credits", 0)) or gs.crystal_ore != ore + int(pay.get("crystal_ore", 0)):
			problems.append("The reward is not Valles': %s" % [pay])
		if not str(find["id"]) in ZoneDepth.taken_today(gs.finds_taken, ZONE, day):
			problems.append("The find was not recorded under Valles Marineris.")
		if gs.take_find(str(find["id"]), day, HOST) == "":
			problems.append("A find was taken twice in a day.")
		if gs.take_find(str(find["id"]), day - 1, HOST) == "":
			problems.append("Yesterday's floor was accepted.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_a_guest_cannot_take_a_find_as_another_player() -> String:
	var held_clock: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = 5.25
	var host: Node = _host()
	var farm: GameStateScript = host.commands.state
	farm.rover_zone = ZONE
	farm.rover_lent = true
	farm.player_places[HOST] = [ZONE, 1]
	farm.player_places[GUEST] = [ZonePresence.FARM, 0]
	var guest: Node = _guest(host)
	var day: int = GameClock.get_day_index()
	var data: Dictionary = VallesDepth.layout(farm.world_seed, 1, day)
	var find: Dictionary = (data["finds"] as Array)[0]
	farm.rover_depth = 1
	farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
	var id: String = str(find["id"])
	var credits: int = farm.credits
	var problem: String = ""
	var off: Array = _request(guest, &"take_find", [id, day])
	_until(func() -> bool: return not off.is_empty())
	var spoof: Array = _request(guest, &"take_find", [id, day, HOST])
	_until(func() -> bool: return not spoof.is_empty())
	if off == [""] or spoof == [""] or farm.credits != credits or id in ZoneDepth.taken_today(farm.finds_taken, ZONE, day):
		problem = "A guest off the zone, or spoofing the host's id, took a find: %s %s" % [off, spoof]
	GameClock.elapsed_days = held_clock
	FarmCommands.guest = held_guest
	return _finish(problem)


# --- Wind ----------------------------------------------------------------------------

func test_wind_slows_only_the_open_floor_while_gusting() -> String:
	var seen: Dictionary = {}
	for world_seed: int in range(60):
		var variant: int = ZoneDepth.hub_variant(VallesDepth.ZONE, world_seed)
		if seen.has(variant):
			continue
		seen[variant] = true
		var problem: String = _wind_problem(VallesDepth.hub_grid_for(world_seed), VallesDepth.plan_for(world_seed))
		if problem != "":
			return "Outline %d: %s" % [variant, problem]
	return "" if seen.size() == ZoneDepth.HUB_PLANS else "Sixty seeds did not give every outline."


func _wind_problem(grid: PackedStringArray, spec: Dictionary) -> String:
	var open := Vector2i(11, (int(spec["top"]) + int(spec["bottom"])) / 2)  # mid-canyon, no wall within a cell
	var foot := Vector2i(11, int(spec["top"]))  # at the north wall's foot
	if VallesDepth.sheltered(grid, open) or not VallesDepth.sheltered(grid, foot):
		return "The open floor is sheltered, or the wall foot is not."
	var gust_at: float = -1.0
	var calm_at: float = -1.0
	for hour: int in 400:
		var t: float = (float(hour) + 0.5) * HOUR
		if VallesDepth.gusting(SEED, 0, t):
			gust_at = t if gust_at < 0.0 else gust_at
		else:
			calm_at = t if calm_at < 0.0 else calm_at
	if gust_at < 0.0 or calm_at < 0.0:
		return "No gust and no calm in 400 hours."
	if not is_equal_approx(VallesDepth.wind_factor(SEED, 0, gust_at, grid, open), VallesDepth.GUST_FACTOR):
		return "A gust does not slow the open floor."
	if VallesDepth.wind_factor(SEED, 0, gust_at, grid, foot) != 1.0:
		return "A gust slows the sheltered wall foot."
	if VallesDepth.wind_factor(SEED, 0, calm_at, grid, open) != 1.0:
		return "Calm air slows the open floor."
	if VallesDepth.gusting(SEED, 0, 3.4) != VallesDepth.gusting(SEED, 0, 3.4):
		return "The wind is not a pure function."
	if VallesDepth.wind_text(true, false) == VallesDepth.wind_text(true, true) or VallesDepth.wind_text(false, false) == "":
		return "The phone lines for the wind are not distinct."
	return ""


# --- Thin air ------------------------------------------------------------------------

func test_thin_air_drains_faster_than_the_base_rate_and_runs_out() -> String:
	var problems: Array[String] = []
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if gs.cold_of(HOST) != 0.0:
			problems.append("Air is used on a farm with nobody in the canyon.")
		if _inside(gs) != "":
			return "The rover did not go in."
		if not gs.cold_since.has(HOST):
			return "Driving in did not stamp the air."
		var start: float = float(gs.cold_since[HOST])  # stamped on entry, after the first drive moved the clock
		if not is_equal_approx(start, GameClock.elapsed_days):
			problems.append("The entry stamp is not the time of arrival.")
		GameClock.elapsed_days = start + 2.0 * HOUR
		var two: float = gs.cold_of(HOST)
		if not is_equal_approx(two, 2.0 * VallesDepth.AIR_PER_HOUR_BASE * VallesDepth.THIN_AIR_MULT):
			problems.append("The air does not drain at %.1f times the base rate: %f." % [VallesDepth.THIN_AIR_MULT, two])
		if not two > 2.0 * VallesDepth.AIR_PER_HOUR_BASE:
			problems.append("The thin air is no faster than the base rate.")
		GameClock.elapsed_days = start + 40.0 * HOUR
		if gs.cold_of(HOST) != VallesDepth.AIR_MAX or not VallesDepth.air_is_out(gs.cold_of(HOST)):
			problems.append("The air does not stop at %f." % VallesDepth.AIR_MAX)
		if VallesDepth.air_used(5.0, 4.0) != 0.0:
			problems.append("A stamp in the future uses air.")
		# With the air gone, the host takes no find.
		var data: Dictionary = VallesDepth.layout(SEED, 1, GameClock.get_day_index())
		var find: Dictionary = (data["finds"] as Array)[0]
		_at_find(gs, data, find)
		if gs.take_find(str(find["id"]), GameClock.get_day_index(), HOST) != VallesDepth.air_out_reply():
			problems.append("A find was taken with the suit out of air.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_thin_air_grace_is_the_zones_own_and_never_carries_between_zones() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var rate: float = VallesDepth.AIR_PER_HOUR_BASE * VallesDepth.THIN_AIR_MULT
	var run: String = _at(3.0, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		var start: float = float(gs.cold_since[HOST])
		# Out for half an hour: the air picks up where it was.
		GameClock.elapsed_days = start + 3.0 * HOUR
		gs._set_place(HOST, ZonePresence.FARM, 0)
		if gs.cold_since.has(HOST):
			problems.append("The air stamp stayed outside the canyon.")
		GameClock.elapsed_days = start + 3.5 * HOUR
		gs._set_place(HOST, ZONE, 0)
		if not is_equal_approx(gs.cold_of(HOST), 3.0 * rate):
			problems.append("A return within the grace did not keep the 3 h of air: %f." % gs.cold_of(HOST))
		# Out past the grace: a fresh suit.
		GameClock.elapsed_days = start + 5.0 * HOUR
		gs._set_place(HOST, ZonePresence.FARM, 0)
		GameClock.elapsed_days = start + 7.0 * HOUR
		gs._set_place(HOST, ZONE, 0)
		if gs.cold_of(HOST) != 0.0:
			problems.append("A return after the grace kept the air.")
		# Ice, then the canyon within the grace of leaving Ice: nothing carries over.
		GameClock.elapsed_days = start + 9.0 * HOUR
		gs._set_place(HOST, IceDepth.ZONE, 0)
		GameClock.elapsed_days = start + 11.0 * HOUR
		gs._set_place(HOST, ZonePresence.FARM, 0)
		GameClock.elapsed_days = start + 11.5 * HOUR
		gs._set_place(HOST, ZONE, 0)
		if gs.cold_of(HOST) != 0.0:
			problems.append("Time in the Ice Caves carried into the canyon: %f." % gs.cold_of(HOST))
		# And the other way round.
		GameClock.elapsed_days = start + 13.5 * HOUR
		gs._set_place(HOST, ZonePresence.FARM, 0)
		GameClock.elapsed_days = start + 14.0 * HOUR
		gs._set_place(HOST, IceDepth.ZONE, 0)
		if gs.cold_of(HOST) != 0.0:
			problems.append("Time in the canyon carried into the Ice Caves: %f." % gs.cold_of(HOST))
		# Straight from one to the other (no farm between): a new stamp.
		GameClock.elapsed_days = start + 16.0 * HOUR
		gs._set_place(HOST, ZONE, 0)
		if gs.cold_of(HOST) != 0.0:
			problems.append("A direct move between zones kept the stamp.")
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


# --- The long drive ------------------------------------------------------------------

func test_the_first_drive_costs_time_and_a_later_one_and_fast_travel_do_not() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var run: String = _at(3.25, func() -> String:
		var gs: GameStateScript = _state()
		var before: float = GameClock.elapsed_days
		if _inside(gs) != "":
			return "The rover did not go in."
		var spent: float = GameClock.elapsed_days - before
		if spent < VallesDepth.drive_hours(false) * HOUR - 0.0001:
			problems.append("The first drive cost %f days, not %f hours." % [spent, VallesDepth.drive_hours(false)])
		if not gs.zones_unlocked.has(ZONE):
			problems.append("The first visit did not open fast travel.")
		gs.rover_zone = ""
		gs.rover_lent = false
		gs.player_places[HOST] = [ZonePresence.FARM, 0]
		var again_at: float = GameClock.elapsed_days
		if _inside(gs) != "":
			return "The second drive did not go in."
		if GameClock.elapsed_days != again_at:
			problems.append("A later drive cost time.")
		if VallesDepth.drive_hours(true) != 0.0 or VallesDepth.drive_hours(false) <= 0.0:
			problems.append("drive_hours is not the first-trip cost.")
		# Fast travel from the dome is free.
		gs.rover_zone = ""
		gs.rover_lent = false
		gs.player_places[HOST] = [ZonePresence.DOME, 0]
		var travel_at: float = GameClock.elapsed_days
		var travelled: String = gs.fast_travel(ZONE, HOST)
		if travelled != "":
			problems.append("Fast travel was refused: %s" % travelled)
		if GameClock.elapsed_days != travel_at:
			problems.append("Fast travel cost time.")
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_a_first_drive_that_would_end_after_the_closing_hour_is_refused() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var one_before_close: float = TunnelRecall.at_hour(4, 2.0) - HOUR
	var run: String = _at(one_before_close, func() -> String:
		var gs: GameStateScript = _state()
		var before: float = GameClock.elapsed_days
		var refused: String = _inside(gs)
		if refused != VallesDepth.drive_too_late_text():
			problems.append("A first drive an hour before closing was not refused: %s" % refused)
		if GameClock.elapsed_days != before or gs.zones_unlocked.has(ZONE) or gs.rover_lent:
			problems.append("The refused drive still moved the clock, the unlock or the rover.")
		# Closed outright: the existing closing message, for a drive and for fast travel.
		GameClock.elapsed_days = TunnelRecall.at_hour(4, 2.0) + HOUR
		if _inside(gs) != TunnelRecall.text("closed_text"):
			problems.append("The mouth was open after the closing hour.")
		gs.zones_unlocked.append(ZONE)
		gs.player_places[HOST] = [ZonePresence.DOME, 0]
		if gs.fast_travel(ZONE, HOST) != TunnelRecall.text("closed_text"):
			problems.append("Fast travel was open after the closing hour.")
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


# --- The quest -----------------------------------------------------------------------

func test_layer_by_layer_counts_only_new_bands_completes_at_three_and_pays_once() -> String:
	var problems: Array[String] = []
	var quest: Dictionary = {}
	for entry: Dictionary in QuestEngine.quests():
		if str(entry.get("id", "")) == "layer_by_layer":
			quest = entry
	if quest.is_empty() or QuestEngine.data_problem(quest) != "":
		return "Layer by Layer is missing or has a data problem."
	var gs: GameStateScript = _state()
	_open_quest(gs, [HOST] as Array[String])
	if not gs.quest_state.has("layer_by_layer"):
		problems.append("The quest did not open.")
	var fresh: Callable = func() -> int:
		return int(((gs.action_counts[HOST] as Dictionary).get(VallesDepth.NEW_BAND, { "count": 0 }) as Dictionary)["count"])
	gs._note_valles_band(HOST, 2)
	gs._note_valles_band(HOST, 2)  # the same band again: not new
	gs._note_valles_band(HOST, 2)
	if fresh.call() != 1:
		problems.append("Three cores of one band counted %d, not 1." % fresh.call())
	gs._note_valles_band(HOST, 4)
	QuestEngine.update(gs, [HOST] as Array[String])
	if QuestEngine.is_done(gs, "layer_by_layer", HOST):
		problems.append("Two bands completed the quest.")
	gs._note_valles_band(HOST, 0)
	QuestEngine.update(gs, [HOST] as Array[String])
	if not QuestEngine.is_done(gs, "layer_by_layer", HOST):
		problems.append("Three bands did not complete the quest.")
	var xp: int = gs.lab_xp
	QuestEngine.update(gs, [HOST] as Array[String])
	if gs.lab_xp != xp:
		problems.append("The quest paid twice.")
	gs.free()
	return "\n".join(problems)


func test_layer_by_layer_counts_distinct_bands_across_all_players() -> String:
	var problems: Array[String] = []
	var both: Array[String] = [HOST, GUEST]
	var gs: GameStateScript = _state()
	_open_quest(gs, both)
	gs._note_valles_band(HOST, 2)
	gs._note_valles_band(GUEST, 2)  # the same band, by someone else: not new
	gs._note_valles_band(GUEST, 2)
	QuestEngine.update(gs, both)
	if QuestEngine.is_done(gs, "layer_by_layer"):
		problems.append("Two players coring one band completed the quest.")
	gs._note_valles_band(GUEST, 4)
	QuestEngine.update(gs, both)
	if QuestEngine.is_done(gs, "layer_by_layer"):
		problems.append("Two distinct bands completed the quest.")
	gs._note_valles_band(HOST, 0)
	QuestEngine.update(gs, both)
	if not QuestEngine.is_done(gs, "layer_by_layer"):
		problems.append("Three distinct bands between two players did not complete the quest.")
	gs.free()
	return "\n".join(problems)


func test_cores_taken_before_the_quest_opens_do_not_count_or_block() -> String:
	var problems: Array[String] = []
	var who: Array[String] = [HOST]
	var gs: GameStateScript = _state()
	gs._note_valles_band(HOST, 2)  # before the quest: leaves no mark
	gs._note_valles_band(HOST, 2)
	gs._note_valles_band(HOST, 0)
	if (gs.action_counts.get(HOST, {}) as Dictionary).has(VallesDepth.NEW_BAND):
		problems.append("Cores before the quest opened were counted.")
	_open_quest(gs, who)
	gs._note_valles_band(HOST, 2)  # the same band as before: it still counts, once
	gs._note_valles_band(HOST, 2)
	QuestEngine.update(gs, who)
	if QuestEngine.is_done(gs, "layer_by_layer"):
		problems.append("Early cores shifted the count: bands 2, 2, 0 completed the quest.")
	gs._note_valles_band(HOST, 0)
	gs._note_valles_band(HOST, 5)
	QuestEngine.update(gs, who)
	if not QuestEngine.is_done(gs, "layer_by_layer"):
		problems.append("Three bands cored after it opened did not complete it.")
	gs.free()
	return "\n".join(problems)


func test_a_sediment_find_counts_its_band_for_the_player_who_took_it() -> String:
	var problems: Array[String] = []
	var day: int = 7
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		day = GameClock.get_day_index()
		var data: Dictionary = VallesDepth.layout(SEED, 1, day)
		var core: Dictionary = {}
		for find: Dictionary in data["finds"]:
			if str(find["kind"]) == "sediment":
				core = find
				break
		if core.is_empty():
			return "Depth 1 has no sediment core today."
		_at_find(gs, data, core)
		_open_quest(gs, [HOST] as Array[String])
		var why: String = gs.take_find(str(core["id"]), day, HOST)
		if why != "":
			return "The core was refused: '%s'." % why
		var counts: Dictionary = gs.action_counts.get(HOST, {})
		if int((counts.get(VallesDepth.NEW_BAND, { "count": 0 }) as Dictionary)["count"]) != 1:
			problems.append("A sediment core did not count its band: %s" % [counts])
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


# --- Save and co-op ------------------------------------------------------------------

func test_the_fields_round_trip_sync_to_a_guest_and_a_late_joiner_and_an_old_save_loads() -> String:
	var problems: Array[String] = []
	var held_guest: bool = FarmCommands.guest
	var day: int = 6
	var run: String = _at(float(day - 1), func() -> String:
		var host: GameStateScript = _state()
		if _inside(host) != "":
			return "The rover did not go in."
		day = GameClock.get_day_index()
		var data: Dictionary = VallesDepth.layout(SEED, 1, day)
		var find: Dictionary = (data["finds"] as Array)[0]
		_at_find(host, data, find)
		host.cold_since[HOST] = GameClock.elapsed_days
		if host.take_find(str(find["id"]), day, HOST) != "":
			return "The find was refused."
		var saved: Dictionary = bytes_to_var(var_to_bytes(host.farm_to_dict()))
		var back: GameStateScript = _state()
		if back.farm_from_dict(saved) != "":
			problems.append("The save did not load.")
		if not str(find["id"]) in ZoneDepth.taken_today(back.finds_taken, ZONE, day):
			problems.append("The taken find was not saved.")
		if not back.zones_unlocked.has(ZONE):
			problems.append("The fast-travel unlock was not saved.")
		# Old saves load: no Valles anything.
		var old: Dictionary = host.farm_to_dict()
		old.erase("zones_unlocked")
		old.erase("finds_taken")
		var fresh: GameStateScript = _state()
		if fresh.farm_from_dict(old) != "" or not ZoneDepth.taken_today(fresh.finds_taken, ZONE, day).is_empty():
			problems.append("A save with no Valles state did not load clean.")
		fresh.free()
		var in_canyon: Dictionary = host.farm_to_dict()
		in_canyon["rover_zone"] = ZONE
		var there: GameStateScript = _state()
		if there.farm_from_dict(in_canyon) != "" or there.rover_zone != ZONE:
			problems.append("A save with the rover in the canyon did not load.")
		there.free()
		# A guest joining sees the taken find; an update tells it of the next.
		var guest: GameStateScript = _state()
		FarmCommands.guest = true
		guest.local_player_id = GUEST
		if FarmSync.join(FarmSync.capture(host), guest) != "":
			problems.append("The join was refused.")
		if not str(find["id"]) in ZoneDepth.taken_today(guest.finds_taken, ZONE, day):
			problems.append("A joining guest does not see the taken find.")
		FarmCommands.guest = false
		var next: Dictionary = (data["finds"] as Array)[1]
		_at_find(host, data, next)
		host.take_find(str(next["id"]), day, HOST)
		var heard: Array[int] = [0]
		guest.finds_changed.connect(func() -> void: heard[0] += 1)
		FarmCommands.guest = true
		if FarmSync.update(FarmSync.capture(host), guest) != "":
			problems.append("The update was refused.")
		FarmCommands.guest = false
		if not str(next["id"]) in ZoneDepth.taken_today(guest.finds_taken, ZONE, day) or heard[0] < 1:
			problems.append("The guest was not told of the next find (told %d)." % heard[0])
		host.free()
		back.free()
		guest.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


# --- Depths 3 and 4, deep gate and parity (slice 122) --------------------------------

func test_depths_one_and_two_are_unchanged() -> String:
	# Hashes of var_to_bytes(layout) taken from the code before slice 122 (main 982a76d).
	var pins: Dictionary = {
		Vector2i(1, 1): 3601425011, Vector2i(1, 5): 529395589, Vector2i(1, 33): 4138394275,
		Vector2i(2, 1): 2104102734, Vector2i(2, 5): 2850221771, Vector2i(2, 33): 1128168110,
	}
	for key: Vector2i in pins:
		var got: int = hash(var_to_bytes(VallesDepth.layout(SEED, key.x, key.y)))
		if got != int(pins[key]):
			return "Depth %d day %d layout changed: hash %d, pinned %d." % [key.x, key.y, got, int(pins[key])]
	if VallesDepth.ROOMS[1] != [Rect2i(2, 8, 7, 5), Rect2i(15, 8, 7, 5), Rect2i(8, 1, 7, 5)]:
		return "Depth 1's ROOMS changed."
	if VallesDepth.ROOMS[2] != [Rect2i(1, 7, 8, 7), Rect2i(14, 9, 8, 5), Rect2i(9, 1, 6, 6)]:
		return "Depth 2's ROOMS changed."
	for kind: String in VallesDepth.REWARDS:
		for depth: int in [1, 2]:
			if VallesDepth.reward(kind, depth) != VallesDepth.REWARDS[kind]:
				return "Depth %d reward for %s changed." % [depth, kind]
	for depth: int in [1, 2]:
		var a: Dictionary = VallesDepth.layout(SEED, depth, 5)
		var b: Dictionary = VallesDepth.layout(SEED, depth, 5)
		if a.is_empty() or var_to_bytes(a) != var_to_bytes(b):
			return "Depth %d layout is empty or not deterministic." % depth
		if (a["finds"] as Array).size() != VallesDepth.find_count():
			return "Depth %d find count changed." % depth
	return ""


func test_the_pay_pin_assumes_deep_depth_three() -> String:
	if VallesDepth.DEEP_DEPTH != 3:
		return "DEEP_DEPTH moved: the depth 1-2 pay pin and the gate text assume 3."
	for kind: String in VallesDepth.REWARDS:
		if VallesDepth.reward(kind, VallesDepth.DEEP_DEPTH - 1) != VallesDepth.REWARDS[kind]:
			return "The depth below DEEP_DEPTH pays more than the base for %s." % kind
	return ""


func test_depths_three_and_four_build_are_reachable_and_pay_more() -> String:
	if VallesDepth.MAX_DEPTH != 4 or not VallesDepth.layout(SEED, 5, 1).is_empty():
		return "Valles Marineris should have exactly four depths."
	var fixed: Array[Vector2i] = [ZoneDepth.HATCH_CELL, ZoneDepth.HATCH_CELL + Vector2i.DOWN, ZoneDepth.UP_CELL, ZoneDepth.START_CELL]
	for world_seed: int in [SEED, 7, 1234, 99001, 31337]:
		for day: int in range(1, 61 if world_seed == SEED else 13):
			for depth: int in range(1, VallesDepth.MAX_DEPTH + 1):
				var today: Dictionary = VallesDepth.layout(world_seed, depth, day)
				if today.is_empty() or var_to_bytes(today) != var_to_bytes(VallesDepth.layout(world_seed, depth, day)):
					return "Depth %d day %d is missing or differs for the same seed." % [depth, day]
				var reach: Array[Vector2i] = ZoneDepth.reachable(today["grid"], ZoneDepth.START_CELL)
				var needed: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL]
				if VallesDepth.has_way_down(depth):
					needed.append(ZoneDepth.HATCH_CELL)
					needed.append(ZoneDepth.HATCH_CELL + Vector2i.DOWN)
				for cell: Vector2i in needed:
					if not cell in reach:
						return "Depth %d day %d cuts off %s." % [depth, day, cell]
				var finds: Array = today["finds"]
				if finds.size() != VallesDepth.find_count():
					return "Depth %d day %d has the wrong number of finds." % [depth, day]
				for find: Dictionary in finds:
					if not find["cell"] in reach or not str(find["kind"]) in VallesDepth.KINDS:
						return "Depth %d day %d has a cut-off or unknown find: %s." % [depth, day, find]
					if find["cell"] in fixed:
						return "Seed %d depth %d day %d has a find on a fixed cell: %s." % [world_seed, depth, day, find]
					if str(find["kind"]) == "sediment" and int(find["band"]) not in range(VallesDepth.BAND_NAMES.size()):
						return "Depth %d day %d sediment find has bad band: %s." % [depth, day, find]
				var floor_cells: int = 0
				var grid: PackedStringArray = today["grid"]
				for line: String in grid:
					floor_cells += line.count(".")
				for x: int in grid[0].length():
					if grid[0][x] == "." or grid[grid.size() - 1][x] == ".":
						return "Seed %d depth %d day %d has floor on the top or bottom border." % [world_seed, depth, day]
				for line: String in grid:
					if line[0] == "." or line[line.length() - 1] == ".":
						return "Seed %d depth %d day %d has floor on the side border." % [world_seed, depth, day]
				if reach.size() != floor_cells:
					return "Depth %d day %d has disconnected floor cells." % [depth, day]
	for depth: int in [1, 2, 3, 4]:
		if VallesDepth.has_way_down(depth) != (depth < 4):
			return "Depth %d has the wrong hatch status." % depth
	for kind: String in VallesDepth.KINDS:
		for depth: int in [3, 4]:
			var pay: Dictionary = VallesDepth.reward(kind, depth)
			var previous: Dictionary = VallesDepth.reward(kind, depth - 1)
			for currency: String in previous:
				if int(pay.get(currency, 0)) <= int(previous[currency]):
					return "%s did not pay more %s at depth %d." % [kind, currency, depth]
	# Wind, thin air and BAND_NAMES work at depths 3 and 4.
	for depth: int in [3, 4]:
		var data: Dictionary = VallesDepth.layout(SEED, depth, 5)
		var factor: float = VallesDepth.wind_factor(SEED, depth, 0.5, data["grid"], ZoneDepth.START_CELL)
		if factor != 1.0 and not is_equal_approx(factor, VallesDepth.GUST_FACTOR):
			return "Bad wind_factor at depth %d: %f" % [depth, factor]
		if VallesDepth.air_used(1.0, 1.0 + HOUR) <= 0.0:
			return "Thin air did not drain."
		if not VallesDepth.reward_text("sediment", 0, depth).contains(VallesDepth.BAND_NAMES[0]):
			return "BAND_NAMES missing from reward_text at depth %d." % depth
	return ""


func test_the_rover_uses_hatches_and_the_lab_gate() -> String:
	var problems: Array[String] = []
	var run: String = _at(5.25, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, VallesDepth.hatch_position())
		if gs.change_depth(1, HOST) != "" or gs.rover_depth != 1:
			problems.append("The way down from the hub was refused.")
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1))
		if gs.change_depth(2, HOST) != "" or gs.rover_depth != 2:
			problems.append("The way down from depth 1 to 2 was refused.")
		gs.lab_xp = gs.xp_for_level(55)
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(2))
		var three: String = gs.change_depth(3, HOST)
		if three != "You can't go below depth 2 yet. Depth 3 needs lab level 56 (the lab is level 55)." or gs.rover_depth != 2:
			problems.append("Depth 3 should be shut at level 55: '%s' (depth %d)." % [three, gs.rover_depth])
		gs.lab_xp = gs.xp_for_level(56)
		for depth: int in [3, 4]:
			gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(depth - 1))
			var reply: String = gs.change_depth(depth, HOST)
			if reply != "" or gs.rover_depth != depth:
				problems.append("Depth %d should open at level 56: '%s'." % [depth, reply])
		if gs.change_depth(5, HOST) == "" or gs.use_lift(0, HOST) == "":
			problems.append("Depth 4 offered a way down or a lift.")
		gs.lab_xp = gs.xp_for_level(55)
		for depth: int in [3, 2, 1, 0]:
			gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.ascent_position())
			var up: String = gs.change_depth(depth, HOST)
			if up != "" or gs.rover_depth != depth:
				problems.append("The way back up was refused: '%s' (depth %d)." % [up, gs.rover_depth])
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_the_gate_blocks_on_foot_for_finds_and_on_save_load() -> String:
	var problems: Array[String] = []
	var run: String = _at(5.25, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		var day: int = GameClock.get_day_index()
		gs.lab_xp = gs.xp_for_level(55)
		var shut: String = gs.valles_deep_problem()
		# On foot: report_place and use_airlock refuse depth 3 below level 56.
		gs.player_places[HOST] = [ZONE, 2]
		if gs.report_place(ZONE, 3, HOST) != shut:
			problems.append("report_place allowed depth 3 below level 56.")
		gs.rover_depth = 3
		gs.player_places[HOST] = [ZonePresence.FARM, 0]
		if gs.use_airlock(ZONE, HOST) != shut:
			problems.append("use_airlock allowed depth 3 below level 56.")
		# Finds: take_find refuses depth 3 below level 56, opens and pays at 56.
		var data: Dictionary = VallesDepth.layout(SEED, 3, day)
		var find: Dictionary = (data["finds"] as Array)[0]
		gs.rover_depth = 3
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
		gs.player_places[HOST] = [ZONE, 3]
		if gs.take_find(str(find["id"]), day, HOST) != shut:
			problems.append("take_find allowed depth 3 below level 56.")
		gs.lab_xp = gs.xp_for_level(56)
		gs.player_places[HOST] = [ZONE, 2]
		if gs.report_place(ZONE, 3, HOST) != "":
			problems.append("report_place refused depth 3 at level 56.")
		gs.player_places[HOST] = [ZONE, 3]
		var credits_before: int = gs.credits
		var ore_before: int = gs.crystal_ore
		var took: String = gs.take_find(str(find["id"]), day, HOST)
		var pay: Dictionary = VallesDepth.reward(str(find["kind"]), 3)
		if took != "" or gs.credits - credits_before != int(pay.get("credits", 0)) or gs.crystal_ore - ore_before != int(pay.get("crystal_ore", 0)):
			problems.append("Depth 3 find failed or paid wrong at level 56: '%s'." % took)
		gs.free()
		# Save load: held at depth 2 below level 56, stays at 3 at level 56, depth 5 refused.
		var held_gs: GameStateScript = _state()
		var saved: Dictionary = held_gs.farm_to_dict()
		saved["rover_zone"] = ZONE
		saved["rover_in_tunnels"] = true
		saved["rover_depth"] = 3
		if held_gs.farm_from_dict(saved) != "" or held_gs.rover_depth != 2:
			problems.append("Loaded Valles rover was not held at depth 2 (got %d)." % held_gs.rover_depth)
		held_gs.lab_xp = held_gs.xp_for_level(56)
		saved["lab_xp"] = held_gs.lab_xp
		if held_gs.farm_from_dict(saved) != "" or held_gs.rover_depth != 3:
			problems.append("Loaded Valles rover was moved at level 56 (got %d)." % held_gs.rover_depth)
		saved["rover_depth"] = VallesDepth.MAX_DEPTH
		if held_gs.farm_dict_problem(saved) != "":
			problems.append("Save at Valles depth 4 was refused.")
		saved["rover_depth"] = VallesDepth.MAX_DEPTH + 1
		if held_gs.farm_dict_problem(saved) == "":
			problems.append("Save at Valles depth 5 was accepted.")
		held_gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_no_lift_at_valles_depth_three() -> String:
	if ZoneDepth.is_lift_depth(3, ZONE):
		return "ZoneDepth.is_lift_depth should be false for Valles depth 3."
	if ZoneDepth.lifts_problem({ ZONE: [3] }) == "":
		return "ZoneDepth.lifts_problem accepted a lift at Valles depth 3."
	var run: String = _at(5.25, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			gs.free()
			return "The rover did not go in."
		gs.lab_xp = gs.xp_for_level(56)
		gs.rover_depth = 3
		gs.player_places[HOST] = [ZONE, 3]
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.lift_position(3))
		gs.credits = 100000
		gs.crystal_ore = 1000
		var reply: String = gs.repair_lift(HOST)
		var repaired: bool = gs.lifts_repaired.has(ZONE)
		gs.free()
		return "" if reply != "" and not repaired else "Valles depth 3 let the lift be repaired."
	)
	return run


func test_depth_four_works_at_level_fifty_six_and_a_guest_command_obeys_the_gate() -> String:
	var problems: Array[String] = []
	var run: String = _at(5.25, func() -> String:
		var gs: GameStateScript = _state()
		if _inside(gs) != "":
			return "The rover did not go in."
		var day: int = GameClock.get_day_index()
		gs.lab_xp = gs.xp_for_level(56)
		var saved: Dictionary = gs.farm_to_dict()
		saved["rover_zone"] = ZONE
		saved["rover_in_tunnels"] = true
		saved["rover_depth"] = 4
		if gs.farm_from_dict(saved) != "" or gs.rover_depth != 4:
			problems.append("A level 56 save with the rover at depth 4 was pulled to depth %d." % gs.rover_depth)
		gs.player_places[HOST] = [ZONE, 3]
		if gs.report_place(ZONE, 4, HOST) != "":
			problems.append("report_place refused depth 4 at level 56.")
		gs.player_places[HOST] = [ZonePresence.FARM, 0]
		if gs.use_airlock(ZONE, HOST) != "":
			problems.append("use_airlock refused the rover at depth 4 at level 56.")
		gs.player_places[HOST] = [ZONE, 4]
		var data: Dictionary = VallesDepth.layout(SEED, 4, day)
		var find: Dictionary = (data["finds"] as Array)[0]
		gs.rover_depth = 4
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
		var credits: int = gs.credits
		var ore: int = gs.crystal_ore
		var took: String = gs.take_find(str(find["id"]), day, HOST)
		var pay: Dictionary = VallesDepth.reward(str(find["kind"]), 4)
		if took != "" or gs.credits - credits != int(pay.get("credits", 0)) or gs.crystal_ore - ore != int(pay.get("crystal_ore", 0)):
			problems.append("Depth 4 find failed or paid wrong at level 56: '%s'." % took)
		# deepest_depth is per zone: Valles may record 4 beside rover_depth 4, never 5.
		var record: Dictionary = gs.farm_to_dict()
		record["rover_zone"] = ZONE
		record["rover_in_tunnels"] = true
		record["rover_depth"] = 4
		record["deepest_depth"] = { ZONE: 4 }
		if gs.farm_dict_problem(record) != "":
			problems.append("deepest_depth 4 was refused for Valles: '%s'." % gs.farm_dict_problem(record))
		record["deepest_depth"] = { ZONE: 5 }
		if gs.farm_dict_problem(record) == "":
			problems.append("deepest_depth 5 was accepted for Valles.")
		# At level 55 a save with the rover at depth 4 is held at depth 2.
		gs.lab_xp = gs.xp_for_level(55)
		var low: Dictionary = gs.farm_to_dict()
		low["rover_zone"] = ZONE
		low["rover_in_tunnels"] = true
		low["rover_depth"] = 4
		low["lab_xp"] = gs.lab_xp
		if gs.farm_from_dict(low) != "" or gs.rover_depth != 2:
			problems.append("A level 55 save at depth 4 landed at depth %d, not 2." % gs.rover_depth)
		gs.lab_xp = gs.xp_for_level(56)
		gs.free()
		return "")
	if run != "":
		return run
	# A guest's own take_find at depth 3 over the wire: refused at level 55, accepted at 56.
	var held_clock: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = 5.25
	var host: Node = _host()
	var farm: GameStateScript = host.commands.state
	farm.rover_zone = ZONE
	farm.rover_lent = true
	farm.player_places[HOST] = [ZonePresence.FARM, 0]
	farm.player_places[GUEST] = [ZONE, 3]
	var guest: Node = _guest(host)
	var day: int = GameClock.get_day_index()
	var layout: Dictionary = VallesDepth.layout(farm.world_seed, 3, day)
	var found: Dictionary = (layout["finds"] as Array)[0]
	var id: String = str(found["id"])
	farm.rover_depth = 3
	farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(layout["grid"], found["cell"]))
	farm.lab_xp = farm.xp_for_level(55)
	# A guest's change_depth(3): the rover waits at depth 2's hatch.
	farm.rover_depth = 2
	farm.player_places[GUEST] = [ZONE, 2]
	farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(2))
	var step_shut: Array = _request(guest, &"change_depth", [3])
	_until(func() -> bool: return not step_shut.is_empty())
	if step_shut == [""] or farm.rover_depth != 2:
		problems.append("A guest took the rover to depth 3 at level 55: %s" % [step_shut])
	farm.lab_xp = farm.xp_for_level(56)
	var step_open: Array = _request(guest, &"change_depth", [3])
	_until(func() -> bool: return not step_open.is_empty())
	if farm.rover_depth != 3:
		problems.append("A guest could not take the rover to depth 3 at level 56: %s" % [step_open])
	farm.player_places[GUEST] = [ZONE, 3]
	# After a snapshot to the guest, its own gate answer matches the host's.
	for level: int in [55, 56]:
		farm.lab_xp = farm.xp_for_level(level)
		var mirror: GameStateScript = _state()
		mirror.local_player_id = GUEST
		FarmCommands.guest = true
		var joined: String = FarmSync.join(FarmSync.capture(farm), mirror)
		FarmCommands.guest = false
		if joined != "" or mirror.valles_depth_problem(3) != farm.valles_depth_problem(3) or (mirror.valles_depth_problem(3) == "") != (level == 56):
			problems.append("The guest's depth 3 gate differs from the host's at level %d: '%s' '%s'." % [level, mirror.valles_depth_problem(3), farm.valles_depth_problem(3)])
		mirror.free()
	farm.lab_xp = farm.xp_for_level(55)
	farm.rover_depth = 3
	farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(layout["grid"], found["cell"]))
	var shut: Array = _request(guest, &"take_find", [id, day])
	_until(func() -> bool: return not shut.is_empty())
	if shut == [""] or id in ZoneDepth.taken_today(farm.finds_taken, ZONE, day):
		problems.append("A guest took a depth 3 find at level 55: %s" % [shut])
	farm.lab_xp = farm.xp_for_level(56)
	var open: Array = _request(guest, &"take_find", [id, day])
	_until(func() -> bool: return not open.is_empty())
	if not id in ZoneDepth.taken_today(farm.finds_taken, ZONE, day):
		problems.append("A guest was refused a depth 3 find at level 56: %s" % [open])
	GameClock.elapsed_days = held_clock
	FarmCommands.guest = held_guest
	return _finish("\n".join(problems))


# --- The canyon walls (slice 296) ----------------------------------------------------

const _WALLS: Array = [
	[Vector3(0.0, 0.0, -18.6), Vector2(66.0, 1.2), 1, 1.0],
	[Vector3(-20.0, 0.0, 3.6), Vector2(26.0, 1.2), 2, -1.0],
	[Vector3(18.5, 0.0, 3.6), Vector2(29.0, 1.2), 3, -1.0],
]


## The drawn walls of a seed: every mesh's place, points and colors, fallen blocks too.
func _wall_signature(world_seed: int) -> String:
	var allow: Callable = VallesHub.wall_foot_allows(world_seed)
	var holder := Node3D.new()
	var parts: PackedStringArray = []
	for w: Array in _WALLS:
		var wall: Node3D = VallesLook.add_band_wall(holder, w[0], w[1], VallesLook.WALL_HEIGHT_M, world_seed, w[2], w[3], allow)
		for mi: MeshInstance3D in wall.find_children("*", "MeshInstance3D", true, false):
			var arrays: Array = mi.mesh.surface_get_arrays(0)
			parts.append("%s%s %d %d" % [mi.name, mi.position, hash(arrays[Mesh.ARRAY_VERTEX]), hash(arrays[Mesh.ARRAY_COLOR])])
	holder.free()
	return ",".join(parts)


func test_the_same_seed_builds_the_same_walls_and_another_seed_differs() -> String:
	if _wall_signature(1210).count("FallenBlock") < 5:
		return "The walls to compare have no fallen blocks."
	if _wall_signature(1210) != _wall_signature(1210):
		return "The same seed drew two different canyon walls."
	if _wall_signature(1210) == _wall_signature(77):
		return "Two seeds drew the same canyon walls."
	return ""


func test_a_wall_stays_inside_its_old_footprint_and_is_not_a_flat_box() -> String:
	var problem: String = ""
	var holder := Node3D.new()
	for w: Array in _WALLS:
		var wall: Node3D = VallesLook.add_band_wall(holder, w[0], w[1], VallesLook.WALL_HEIGHT_M, 1210, w[2], w[3])
		for run: String in ["Run0", "Run1"]:
			if problem == "":
				problem = _run_problem(wall.get_node_or_null(run) as MeshInstance3D, w[1], w[3], run == "Run0" or w[3] < 0.0)
				problem = problem if problem == "" else "Wall %d, %s: %s" % [w[2], run, problem]
	holder.free()
	return problem


## One drawn side of a wall: inside the footprint, a stepped crest, and no salt white on top.
## `sculpted` is false for the flat back of a wall nobody sees from behind.
func _run_problem(run: MeshInstance3D, size: Vector2, side: float, sculpted: bool) -> String:
	if run == null or run.mesh.get_surface_count() == 0:
		return "A wall run is empty."
	var arrays: Array = run.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = run.transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var tops: Dictionary[int, int] = {}
	for i: int in points.size():
		var p: Vector3 = points[i]
		var out: float = p.z * side
		if absf(p.x) > size.x * 0.5 + 0.001 or out < -size.y * 0.5 - 0.001 or out > size.y * 0.5 + VallesLook.WALL_OFFSET_M + 0.001:
			return "It leaves the old footprint at %s." % p
		# The crest waves a little around the wall's height.
		if p.y < -0.001 or p.y > VallesLook.WALL_HEIGHT_M + 0.4:
			return "It is too tall or below the floor at %s." % p
		var column: int = roundi(p.x * 1000.0)
		if not tops.has(column) or p.y > points[tops[column]].y:
			tops[column] = i
	# Below the rim the crown is shaded, so compare the hue alone. The last deposit ends 0.39 m or more down.
	var crown: Vector3 = Vector3(0.60, 0.44, 0.32).normalized()
	var rows: int = 0
	for i: int in points.size():
		var down: float = points[tops[roundi(points[i].x * 1000.0)]].y - points[i].y
		if down > 0.35 or down < 0.01:
			continue
		rows += 1
		if Vector3(colors[i].r, colors[i].g, colors[i].b).normalized().distance_to(crown) > 0.022:
			return "The crown is %s, not the weathered rock tone, %.2f m below the rim at %s." % [colors[i], down, points[i]]
	if sculpted and rows < tops.size() * 2:
		return "Only %d crown points under %d rim points." % [rows, tops.size()]
	var heights: Dictionary[int, bool] = {}
	for i: int in tops.values():
		heights[roundi(points[i].y * 20.0)] = true
		var tone: Color = colors[i]
		if absf(tone.r - VallesLook.WALL_CAP.r) + absf(tone.g - VallesLook.WALL_CAP.g) + absf(tone.b - VallesLook.WALL_CAP.b) > 0.02:
			return "The crest is %s, not the weathered rock tone, at %s." % [tone, points[i]]
	return "" if heights.size() >= 5 else "It is a flat slab (%d distinct crest heights)." % heights.size()


func test_fallen_blocks_stay_within_the_wall_ends_and_inside_the_nominal_face() -> String:
	var placed: int = 0
	for seed_v: int in [1210, 77]:
		var allow: Callable = VallesHub.wall_foot_allows(seed_v)
		for w: Array in _WALLS:
			var size: Vector2 = w[1]
			for block: Dictionary in VallesLook.fallen_plan(w[0], size, seed_v, w[2], w[3], allow):
				var dims: Vector3 = Vector3(block["cells"]) * VallesLook.WALL_VOXEL_M
				var at: Vector3 = block["at"]
				placed += 1
				if at.z * w[3] <= 0.0:
					return "A fallen block is not on the open-floor side of its wall."
				if absf(at.x) + dims.x * 0.5 > size.x * 0.5 + 0.001:
					return "A fallen block overhangs the wall's end at x %.2f." % at.x
				if absf(at.z) + dims.z * 0.5 > size.y * 0.5 + 0.001:
					return "A fallen block leaves the wall's nominal face at z %.2f." % at.z
	if placed < 8:
		return "Only %d fallen blocks were placed to check." % placed
	return ""


func test_a_notch_never_cuts_the_rearmost_layer_of_a_wall_run() -> String:
	# One block over the whole wall's foot, so every cross section is notched as deep as it goes.
	var size := Vector2(14.0, 1.2)
	var everything: Array[Dictionary] = [{"cells": Vector3i(40, 12, 2), "colour": VallesLook.CLAY_RED, "salt": 1, "at": Vector3(0.0, 2.4, 0.0)}]
	for side: float in [1.0, -1.0]:
		var wall := Node3D.new()
		VallesStrata.build(wall, size, VallesLook.WALL_HEIGHT_M, 1210, 2, side, everything)
		var face := wall.get_node("Run0") as MeshInstance3D
		var points: PackedVector3Array = face.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var solid := TriangleMesh.new()
		solid.create_from_faces(face.mesh.get_faces())
		wall.free()
		var foot: int = 0
		for p: Vector3 in points:
			if p.y > 0.81:  # the notch ends at the lowest shelf
				continue
			foot += 1
			var left: float = p.z * side + size.y * 0.5
			if left > 0.3:
				return "A fully carved wall kept a front layer %.2f meters thick at %s." % [left, p]
			if left < 0.1:
				return "A notch cut into the rearmost layer at %s (floor side %.0f)." % [p, side]
		if foot == 0:
			return "A fully carved wall lost its foot (floor side %.0f)." % side
		for step: int in 70:
			var x: float = -6.9 + step * 0.2
			for y: float in [0.1, 0.5, 0.9]:
				if solid.intersect_segment(Vector3(x, y, side * 3.0), Vector3(x, y, side * -3.0)).is_empty():
					return "A notch cut a hole through the wall at %.1f, %.1f (floor side %.0f)." % [x, y, side]
	return ""


func test_fallen_wall_blocks_keep_off_every_keep_clear_cell_and_the_stem() -> String:
	var seed_v: int = 1210
	var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(VallesDepth.ZONE, 0, {}, seed_v, 0)
	var grid: PackedStringArray = VallesDepth.hub_grid()
	var allow: Callable = VallesHub.wall_foot_allows(seed_v)
	var placed: int = 0
	for w: Array in _WALLS:
		for block: Dictionary in VallesLook.fallen_plan(w[0], w[1], seed_v, w[2], w[3], allow):
			placed += 1
			var dims: Vector3 = Vector3(block["cells"]) * VallesLook.WALL_VOXEL_M
			var at: Vector3 = block["at"]
			for dx: float in [-0.5, 0.5]:
				for dz: float in [-0.5, 0.5]:
					var xz := Vector2(w[0].x + at.x + dx * dims.x, w[0].z + at.z + dz * dims.z)
					var cell: Vector2i = AquiferDepth.cell_in(grid, Vector3(xz.x, 0.0, xz.y))
					var is_rock: bool = cell.y >= 0 and cell.y < grid.size() and cell.x >= 0 and cell.x < grid[cell.y].length() and grid[cell.y][cell.x] == "#"
					if keep.has(cell) and not is_rock:
						return "A fallen block lies on a keep-clear cell at %s." % xz
					if xz.x > VallesHub.STEM_X.x and xz.x < VallesHub.STEM_X.y:
						return "A fallen block lies in the stem at %s." % xz
	if placed < 5:
		return "Only %d fallen blocks were placed." % placed
	return ""


func test_the_hub_map_is_unchanged_by_the_walls() -> String:
	var before: PackedStringArray = VallesDepth.hub_grid().duplicate()
	var holder := Node3D.new()
	VallesLook.add_band_wall(holder, Vector3.ZERO, Vector2(20.0, 1.2), VallesLook.WALL_HEIGHT_M, 5, 1)
	holder.free()
	return "" if before == VallesDepth.hub_grid() else "Drawing a wall changed the hub's blocked cells."


## Godot's front faces are clockwise: each triangle's winding normal must point against its stored normal.
func test_the_wall_and_fallen_block_meshes_are_wound_clockwise() -> String:
	var holder := Node3D.new()
	var wall: Node3D = VallesLook.add_band_wall(holder, Vector3.ZERO, Vector2(14.0, 1.2), VallesLook.WALL_HEIGHT_M, 1210, 1, 1.0)
	var err: String = ""
	var meshes: int = 0
	var runs: int = 0
	var blocks: int = 0
	var all: Array[Node] = wall.get_children()
	for n: Node in wall.get_node("Fallen").get_children():
		all.append(n)
	for n: Node in all:
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		meshes += 1
		if String(mi.name).begins_with("Run"):
			runs += 1
		elif String(mi.name).begins_with("FallenBlock"):
			blocks += 1
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			err = "A wall mesh has no triangles."
			break
		for t: int in indices.size() / 3:
			var a: int = indices[t * 3]
			var winding: Vector3 = (verts[indices[t * 3 + 1]] - verts[a]).cross(verts[indices[t * 3 + 2]] - verts[a])
			if winding.dot(normals[a]) >= 0.0:
				err = "A wall mesh has a triangle wound counter-clockwise (inside out)."
				break
	holder.free()
	if err == "" and (runs < 2 or blocks < 1):
		return "The wall built %d runs and %d fallen blocks." % [runs, blocks]
	return err


func test_the_walls_have_no_collision_and_the_hub_draws_them_without_the_global_rng() -> String:
	var holder := Node3D.new()
	var allow: Callable = VallesHub.wall_foot_allows(1210)
	var wall: Node3D = VallesLook.add_band_wall(holder, Vector3(0.0, 0.0, -18.6), Vector2(66.0, 1.2), VallesLook.WALL_HEIGHT_M, 1210, 1, 1.0, allow)
	var bodies: int = 0
	var stack: Array[Node] = [wall]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CollisionObject3D or n is CollisionShape3D:
			bodies += 1
		stack.append_array(n.get_children())
	# Drawing must not depend on (or move) the global random stream.
	seed(4242)
	var first: int = randi()
	seed(4242)
	var holder2 := Node3D.new()
	VallesLook.add_band_wall(holder2, Vector3(0.0, 0.0, -18.6), Vector2(66.0, 1.2), VallesLook.WALL_HEIGHT_M, 1210, 1, 1.0, allow)
	var second: int = randi()
	holder.free()
	holder2.free()
	if bodies > 0:
		return "A canyon wall has %d collision nodes." % bodies
	if first != second:
		return "Drawing a wall used the global random stream."
	return ""


func test_the_hub_draws_three_walls_from_the_world_seed() -> String:
	var src: String = FileAccess.get_file_as_string("res://scripts/world/valles_hub.gd")
	if src.count("VallesLook.add_band_wall(") != 3 or src.count("GameState.world_seed") < 3:
		return "The hub no longer draws its three walls from the world seed."
	return ""
