extends RefCounted
## Zone step checks (slice 170): zone_visited, depth_reached, find_in_zone.
## Follows tests/test_quests.gd style: fixture quests swapped into DataManager,
## every GameState freed, and clock, session and guest flag restored.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"


func _run(body: Callable, fixtures: Array = []) -> String:
	var saved_day: float = GameClock.elapsed_days
	var saved_players: Array[String] = CoopSession.players.duplicate()
	var table: Dictionary = DataManager._records[&"quests"]
	var shipped: Dictionary = table["quests"]
	if not fixtures.is_empty():
		var mine: Dictionary = {}
		for quest: Dictionary in fixtures:
			mine[StringName(str(quest["id"]))] = quest
		table["quests"] = mine
	GameClock.elapsed_days = 0.0
	CoopSession.players.clear()
	var gs: GameStateScript = _farm()
	var out: Variant = body.call(gs)
	gs.free()
	table["quests"] = shipped
	FarmCommands.guest = false
	CoopSession.players.assign(saved_players)
	GameClock.elapsed_days = saved_day
	return out if out is String else "The test stopped early or did not return a String."


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.build_registry()
	gs.set_world_seed(77)
	gs.reset_credibility()
	return gs


func _quest(id: String, steps: Array, scope: String = "farm") -> Dictionary:
	return {
		"id": id,
		"kind": "personal" if scope == "player" else "story",
		"giver": "orin",
		"title": "Test " + id,
		"scope": scope,
		"gates": {},
		"offer": { "when": "always" },
		"steps": steps,
		"rewards": {},
	}


func _step(id: String, check: String, more: Dictionary = {}) -> Dictionary:
	var step: Dictionary = { "id": id, "text": "Do %s." % id, "check": check }
	step.merge(more, true)
	return step


const TUBES: String = "lava_tubes"


## Puts both players in the room (report_place refuses a sender who is not on the farm).
func _both(gs: GameStateScript) -> Array[String]:
	CoopSession.players.assign([HOST, GUEST])
	gs.local_player_id = HOST
	return [HOST, GUEST]


## `who` drives the tunnel rover in and parks it at the top hatch.
func _drive_in(gs: GameStateScript, who: String) -> String:
	gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, gs.TUNNEL_PAD))
	var err: String = gs.move_rover(true, who)
	if err != "":
		return "move_rover(%s) failed: %s" % [who, err]
	gs.park_rover(gs.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(0)))
	return ""


## `who` drives the rover down to `target` (one step at a time).
func _drive_down(gs: GameStateScript, who: String, target: int) -> String:
	for depth: int in range(1, target + 1):
		var err: String = gs.change_depth(depth, who)
		if err != "":
			return "change_depth(%d, %s) failed: %s" % [depth, who, err]
		gs.park_rover(gs.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(depth)))
	return ""


func test_zone_visited_check() -> String:
	var q: Dictionary = _quest("visit_tubes", [_step("visit", "zone_visited", { "zone": TUBES })])
	var q_own: Dictionary = _quest("own_visit_tubes", [_step("visit", "zone_visited", { "zone": TUBES })], "player")
	return _run(func(gs: GameStateScript) -> String:
		var both: Array[String] = _both(gs)
		gs.update_quests(both)
		if QuestEngine.is_done(gs, "visit_tubes") or QuestEngine.is_done(gs, "own_visit_tubes", HOST):
			return "zone_visited must be false before visiting."
		gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, gs.TUNNEL_PAD))
		var err: String = gs.move_rover(true, HOST)
		if err != "":
			return "move_rover failed: %s" % err
		if gs.action_count(gs.REACHED_PREFIX + TUBES, HOST) < 1:
			return "move_rover must write the host's own reached_lava_tubes record."
		if gs.action_count(gs.REACHED_PREFIX + TUBES, GUEST) != 0:
			return "The host's drive must not write a visit for the guest."
		gs.update_quests(both)
		if not QuestEngine.is_done(gs, "visit_tubes"):
			return "Farm-scope zone_visited must be true after entering Lava Tubes."
		if not QuestEngine.is_done(gs, "own_visit_tubes", HOST):
			return "Player-scope zone_visited must be true for the host who drove in."
		if QuestEngine.is_done(gs, "own_visit_tubes", GUEST):
			return "Player-scope zone_visited must stay open for a guest who has not arrived."
		# The guest walks in (a passenger reports the place): the visit is theirs too.
		err = gs.report_place(TUBES, 0, GUEST)
		if err != "":
			return "report_place(guest) failed: %s" % err
		gs.update_quests(both)
		if not QuestEngine.is_done(gs, "own_visit_tubes", GUEST):
			return "A guest's arrival report must complete their player-scope zone_visited."
		return "", [q, q_own])


func test_host_report_place_records_a_visit_and_depth() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_both(gs)
		# A real trip: the host drives in and down one level, then reports in as host and guest.
		var err: String = _drive_in(gs, HOST)
		if err != "":
			return err
		err = gs.report_place(TUBES, 0, GUEST)  # the guest walks in at the hub first
		if err != "":
			return "report_place(guest, 0) failed: %s" % err
		err = gs.change_depth(1, HOST)
		if err != "":
			return "change_depth(1) failed: %s" % err
		if not gs.zones_unlocked.has(TUBES) or int(gs.deepest_depth.get(TUBES, 0)) < 1:
			return "A real descent must leave the zone unlocked and deepest_depth at 1."
		err = gs.report_place(TUBES, 1, GUEST)
		if err != "":
			return "report_place(guest, 1) failed: %s" % err
		if gs.action_count(gs.REACHED_PREFIX + TUBES, GUEST) < 1 or gs.action_count(gs.DEPTH_PREFIX + TUBES, GUEST) != 1:
			return "A guest who followed a real trip must be credited a visit and depth 1."
		if gs.action_count(gs.REACHED_PREFIX + TUBES, HOST) < 1 or gs.action_count(gs.DEPTH_PREFIX + TUBES, HOST) != 1:
			return "The host's drive must record the host's visit and depth."
		return "")


func test_report_place_without_a_trip_credits_nothing() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_both(gs)
		# No rover moved and no zone opened: a depth-0 report may move the place, but no quest record.
		gs.report_place(TUBES, 0, GUEST)
		if gs.action_count(gs.REACHED_PREFIX + TUBES, GUEST) != 0:
			return "A depth-0 report for a locked zone must write no visit."
		gs.report_place(TUBES, 1, GUEST)
		if gs.action_count(gs.REACHED_PREFIX + TUBES, GUEST) != 0 or gs.action_count(gs.DEPTH_PREFIX + TUBES, GUEST) != 0:
			return "A report for a zone nobody drove to must write no visit and no depth."
		# Depth reached but the zone not unlocked: still nothing.
		gs.deepest_depth[TUBES] = 1
		gs.report_place(TUBES, 0, GUEST)
		if gs.action_count(gs.REACHED_PREFIX + TUBES, GUEST) != 0:
			return "A locked zone must write no visit even when a depth is recorded."
		# The zone is open but only to depth 1: a report of depth 3 gets no depth record.
		gs.zones_unlocked.append(TUBES)
		gs.report_place(TUBES, 3, GUEST)
		if gs.action_count(gs.DEPTH_PREFIX + TUBES, GUEST) != 0:
			return "A report deeper than the rover has been must write no depth."
		return "")


func test_shuttle_place_report_without_a_trip_is_refused() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_both(gs)
		# Nobody booked a shuttle: a bare report for a moon is refused and records nothing.
		for place: String in [Shuttle.PHOBOS, Shuttle.DEIMOS]:
			var err: String = gs.report_place(place, 1, GUEST)
			if err == "":
				return "A report for %s without a shuttle trip must be refused." % place
			if gs.action_count(gs.REACHED_PREFIX + place, GUEST) != 0 or gs.action_count(gs.DEPTH_PREFIX + place, GUEST) != 0:
				return "A refused shuttle report for %s must write no record." % place
		return "")


func test_depth_reached_check() -> String:
	var q: Dictionary = _quest("deep_tubes", [_step("depth", "depth_reached", { "zone": TUBES, "depth": 2 })])
	var q_own: Dictionary = _quest("own_deep_tubes", [_step("depth", "depth_reached", { "zone": TUBES, "depth": 2 })], "player")
	return _run(func(gs: GameStateScript) -> String:
		var both: Array[String] = _both(gs)
		var err: String = _drive_in(gs, HOST)
		if err != "":
			return err
		# The guest stands at depth 0 in the zone while the host drives down.
		err = gs.report_place(TUBES, 0, GUEST)
		if err != "":
			return "report_place(guest, 0) failed: %s" % err
		err = gs.change_depth(1, HOST)
		if err != "":
			return "change_depth(1) failed: %s" % err
		gs.update_quests(both)
		if QuestEngine.is_done(gs, "deep_tubes") or QuestEngine.is_done(gs, "own_deep_tubes", HOST):
			return "depth_reached(2) must be false at depth 1."
		gs.park_rover(gs.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1)))
		err = gs.change_depth(2, HOST)
		if err != "":
			return "change_depth(2) failed: %s" % err
		if gs.action_count(gs.DEPTH_PREFIX + TUBES, HOST) != 2:
			return "change_depth must write the host's depth_lava_tubes record (2)."
		if gs.action_count(gs.DEPTH_PREFIX + TUBES, GUEST) != 0:
			return "The host's descent must not credit a guest left at depth 0."
		gs.update_quests(both)
		if not QuestEngine.is_done(gs, "deep_tubes") or not QuestEngine.is_done(gs, "own_deep_tubes", HOST):
			return "depth_reached(2) must be true for the host at depth 2."
		if QuestEngine.is_done(gs, "own_deep_tubes", GUEST):
			return "Player-scope depth_reached must stay open for the guest at depth 0."
		# The guest arrives at depth 2 by their own report: now it is theirs.
		err = gs.report_place(TUBES, 2, GUEST)
		if err != "":
			return "report_place(guest, 2) failed: %s" % err
		gs.update_quests(both)
		if not QuestEngine.is_done(gs, "own_deep_tubes", GUEST):
			return "The guest's own arrival at depth 2 must complete their step."
		return "", [q, q_own])


func test_guest_commands_write_the_guests_records() -> String:
	var q_host: Dictionary = _quest("host_trip", [
		_step("visit", "zone_visited", { "zone": TUBES }),
		_step("depth", "depth_reached", { "zone": TUBES, "depth": 1 }),
	], "player")
	return _run(func(gs: GameStateScript) -> String:
		var both: Array[String] = _both(gs)
		var err: String = _drive_in(gs, GUEST)
		if err != "":
			return err
		err = _drive_down(gs, GUEST, 1)
		if err != "":
			return err
		if gs.action_count(gs.REACHED_PREFIX + TUBES, GUEST) < 1 or gs.action_count(gs.DEPTH_PREFIX + TUBES, GUEST) != 1:
			return "A guest-driven trip must be keyed to the guest."
		if gs.action_count(gs.REACHED_PREFIX + TUBES, HOST) != 0 or gs.action_count(gs.DEPTH_PREFIX + TUBES, HOST) != 0:
			return "A guest-driven trip must not be keyed to the host."
		gs.update_quests(both)
		var host_done: Array = gs.player_quest_state.get(HOST, {}).get("host_trip", {}).get("steps_done", [])
		if not host_done.is_empty():
			return "The host must have no steps done from the guest's trip: %s" % [host_done]
		if not QuestEngine.is_done(gs, "host_trip", GUEST):
			return "The guest's own trip must complete the guest's steps."
		return "", [q_host])


func test_find_in_zone_check_find_and_species() -> String:
	var q_find: Dictionary = _quest("find_ore", [_step("find", "find_in_zone", { "zone": TUBES, "find": "ore" })], "player")
	var q_species: Dictionary = _quest("find_stray", [_step("stray", "find_in_zone", { "zone": "phobos", "species": "banded_regolith_runner" })], "player")
	return _run(func(gs: GameStateScript) -> String:
		var both: Array[String] = _both(gs)
		# The layout is today's, computed after _run reset the clock.
		var today_layout: Dictionary = ZoneDepth.layout(77, ZoneDepth.ZONE, 1, GameClock.get_day_index())
		var first_find: Dictionary = today_layout["finds"][0]
		var find_kind: String = str(first_find["kind"])
		(q_find["steps"][0] as Dictionary)["find"] = find_kind
		gs.update_quests(both)
		if QuestEngine.is_done(gs, "find_ore", HOST) or QuestEngine.is_done(gs, "find_stray", HOST):
			return "find_in_zone must be false before finding."
		var err: String = _drive_in(gs, HOST)
		if err != "":
			return err
		err = gs.change_depth(1, HOST)
		if err != "":
			return "change_depth(1) failed: %s" % err
		err = gs.report_place(TUBES, 1, HOST)  # the real flow: the player's own report puts them at depth 1
		if err != "":
			return "report_place failed: %s" % err
		gs.park_rover(gs.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, TunnelRock.at_in(today_layout["grid"], first_find["cell"])))
		err = gs.take_find(str(first_find["id"]), GameClock.get_day_index(), HOST)
		if err != "":
			return "take_find failed: %s" % err
		if gs.action_count(gs.FIND_PREFIX + TUBES + ":" + find_kind, HOST) != 1:
			return "take_find must write find:lava_tubes:%s for the host." % find_kind
		if gs.action_count(gs.FIND_PREFIX + TUBES + ":" + find_kind, GUEST) != 0:
			return "The host's find must not be written for the guest."
		gs.update_quests(both)
		if not QuestEngine.is_done(gs, "find_ore", HOST):
			return "find_in_zone(lava_tubes, %s) must be true after take_find." % find_kind
		if QuestEngine.is_done(gs, "find_ore", GUEST):
			return "The host's find must not complete the guest's step."
		gs.shuttle_trips[HOST] = { "moon": Shuttle.PHOBOS, "ends_at": 1.0 }
		gs.player_places[HOST] = [Shuttle.PHOBOS, 0]
		var stray_idx: int = PhobosServiceTunnel.stray_indices_for_day(GameClock.get_day_index())[0]
		err = gs.catch_stray(stray_idx, GameClock.get_day_index(), HOST)
		if err != "":
			return "catch_stray failed: %s" % err
		if gs.action_count(gs.FIND_PREFIX + "phobos:banded_regolith_runner", HOST) != 1:
			return "catch_stray must write the host's find record."
		gs.update_quests(both)
		if not QuestEngine.is_done(gs, "find_stray", HOST):
			return "find_in_zone(phobos, banded_regolith_runner) must be true after catch_stray."
		if QuestEngine.is_done(gs, "find_stray", GUEST) or gs.action_count(gs.FIND_PREFIX + "phobos:banded_regolith_runner", GUEST) != 0:
			return "The host's catch must not count for the guest."
		return "", [q_find, q_species])


func test_farm_scope_species_needs_a_find_record() -> String:
	var q: Dictionary = _quest("farm_stray", [_step("stray", "find_in_zone", { "zone": "phobos", "species": "banded_regolith_runner" })])
	return _run(func(gs: GameStateScript) -> String:
		var both: Array[String] = _both(gs)
		gs.catch_species("banded_regolith_runner")  # caught some other way: no find record
		gs.update_quests(both)
		if QuestEngine.is_done(gs, "farm_stray"):
			return "A species caught elsewhere must not count as found in Phobos."
		gs._count_quest_action(GUEST, gs.FIND_PREFIX + "phobos:banded_regolith_runner")
		gs.update_quests(both)
		if not QuestEngine.is_done(gs, "farm_stray"):
			return "Any player's find record must complete a farm-scope step."
		return "", [q])


func test_fast_travel_records_the_travellers_visit() -> String:
	var q: Dictionary = _quest("travel_tubes", [_step("visit", "zone_visited", { "zone": TUBES })], "player")
	return _run(func(gs: GameStateScript) -> String:
		var both: Array[String] = _both(gs)
		GameClock.elapsed_days = TunnelRecall.at_hour(1, 12.0)
		gs.zones_unlocked.append(TUBES)
		gs.player_places[GUEST] = [ZonePresence.DOME, 0]
		var err: String = gs.fast_travel(TUBES, GUEST)
		if err != "":
			return "fast_travel failed: %s" % err
		if gs.action_count(gs.REACHED_PREFIX + TUBES, GUEST) != 0 or gs.report_place(TUBES, 0, GUEST) != "":
			return "The visit must wait for the arrival report."
		if gs.action_count(gs.REACHED_PREFIX + TUBES, GUEST) < 1 or gs.action_count(gs.REACHED_PREFIX + TUBES, HOST) != 0:
			return "fast_travel must record the visit for the traveller only."
		gs.update_quests(both)
		if not QuestEngine.is_done(gs, "travel_tubes", GUEST) or QuestEngine.is_done(gs, "travel_tubes", HOST):
			return "Only the traveller's player-scope zone_visited completes."
		return "", [q])


func test_belt_depth_records_the_walkers_depth() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_both(gs)
		gs.player_places[GUEST] = [BeltDepth.ZONE, 0]
		gs.shuttle_trips[GUEST] = { "moon": BeltDepth.ZONE, "ends_at": 1.0 }
		var err: String = gs.change_belt_depth(1, GUEST)
		if err != "":
			return "change_belt_depth failed: %s" % err
		if gs.action_count(gs.DEPTH_PREFIX + BeltDepth.ZONE, GUEST) != 1 or gs.action_count(gs.REACHED_PREFIX + BeltDepth.ZONE, GUEST) < 1:
			return "change_belt_depth must record the guest's visit and depth."
		if gs.action_count(gs.DEPTH_PREFIX + BeltDepth.ZONE, HOST) != 0:
			return "change_belt_depth must not record anything for the host."
		return "")


func test_record_zone_ids_are_zone_data_ids() -> String:
	for zone: String in [Shuttle.PHOBOS, Shuttle.DEIMOS, MoonDepth.ZONE, BeltDepth.ZONE, IceDepth.ZONE, ZoneDepth.ZONE, GameStateScript.TUNNELS_ZONE]:
		if not ZoneData.has_zone(StringName(zone)):
			return "'%s' is written into quest records but is not a ZoneData id." % zone
	return ""


func test_moon_and_belt_finds_have_a_kind_for_the_find_key() -> String:
	# take_moon_find / take_belt_find write find:<zone>:<kind>; an empty kind would never match a step.
	for entry: Array in [[MoonDepth.ZONE, MoonDepth.MAX_DEPTH], [BeltDepth.ZONE, BeltDepth.MAX_DEPTH]]:
		var seen: int = 0
		for depth: int in range(1, int(entry[1]) + 1):
			for day: int in range(1, 6):
				var layout: Dictionary = MoonDepth.layout(77, depth, day) if entry[0] == MoonDepth.ZONE else BeltDepth.layout(77, depth, day)
				for find: Dictionary in layout.get("finds", []):
					seen += 1
					if str(find.get("kind", "")) == "":
						return "A %s find at depth %d has no kind." % [entry[0], depth]
		if seen == 0:
			return "No finds were found in any %s layout, so the kind check did not run." % entry[0]
	if not ZoneData.has_zone(StringName(MoonDepth.ZONE)) or not ZoneData.has_zone(StringName(BeltDepth.ZONE)):
		return "The moon and belt find keys must name ZoneData zones."
	return ""


func test_zone_records_survive_the_real_save_and_load() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_both(gs)
		gs._count_quest_action(GUEST, gs.REACHED_PREFIX + TUBES)
		gs._note_player_depth(GUEST, TUBES, 2)
		gs._count_quest_action(GUEST, gs.FIND_PREFIX + TUBES + ":ore")
		var data: Dictionary = gs.farm_to_dict()
		var back: GameStateScript = GameStateScript.new()
		back.build_registry()
		var problem: String = back.farm_dict_problem(data)
		if problem != "":
			back.free()
			return "The saved farm was refused: %s" % problem
		back.put_farm(data)
		var lost: String = ""
		for key: String in [gs.REACHED_PREFIX + TUBES, gs.DEPTH_PREFIX + TUBES, gs.FIND_PREFIX + TUBES + ":ore"]:
			if back.action_count(key, GUEST) < 1:
				lost = key
		back.free()
		return "" if lost == "" else "'%s' did not survive save and load." % lost)


func test_data_problem_validates_zone_checks() -> String:
	var bad_zone := _quest("bz", [_step("s", "zone_visited", { "zone": "atlantis" })])
	var bad_depth := _quest("bd", [_step("s", "depth_reached", { "zone": "lava_tubes", "depth": 0 })])
	var missing_find := _quest("mf", [_step("s", "find_in_zone", { "zone": "lava_tubes" })])
	var bad_species := _quest("bs", [_step("s", "find_in_zone", { "zone": "phobos", "species": "no_such_spider" })])
	var good := _quest("ok", [
		_step("a", "zone_visited", { "zone": "lava_tubes" }),
		_step("b", "depth_reached", { "zone": "lava_tubes", "depth": 2 }),
		_step("c", "find_in_zone", { "zone": "phobos", "species": "banded_regolith_runner" }),
	])
	var both_find := _quest("bf", [_step("s", "find_in_zone", { "zone": "phobos", "find": "x", "species": "banded_regolith_runner" })])
	var frac_depth := _quest("fd", [_step("s", "depth_reached", { "zone": "lava_tubes", "depth": 2.5 })])
	var deep_depth := _quest("dd", [_step("s", "depth_reached", { "zone": "lava_tubes", "depth": ZoneDepth.max_depth_of("lava_tubes") + 1 })])
	var shallow_zone := _quest("sz", [_step("s", "depth_reached", { "zone": "deimos", "depth": ZoneDepth.max_depth_of("deimos") + 1 })])
	var whole_float := _quest("wf", [_step("s", "depth_reached", { "zone": "lava_tubes", "depth": 2.0 })])
	if QuestEngine.data_problem(whole_float) != "":
		return "A whole float depth (what JSON gives) must be accepted: %s" % QuestEngine.data_problem(whole_float)
	for bad: Dictionary in [bad_zone, bad_depth, missing_find, bad_species, both_find, frac_depth, deep_depth, shallow_zone]:
		if QuestEngine.data_problem(bad) == "":
			return "Expected data_problem for %s" % bad["id"]
	if QuestEngine.data_problem(good) != "":
		return "Valid zone check quest failed data_problem: %s" % QuestEngine.data_problem(good)
	return ""


func test_progress_text_reads_the_records() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var s_visit: Dictionary = _step("v", "zone_visited", { "zone": "lava_tubes" })
		var s_depth: Dictionary = _step("d", "depth_reached", { "zone": "lava_tubes", "depth": 3 })
		var s_find: Dictionary = _step("f", "find_in_zone", { "zone": "phobos", "species": "banded_regolith_runner" })
		if QuestEngine.progress_text(gs, s_visit, HOST) != "Visit Lava Tubes":
			return "Unexpected visit text: %s" % QuestEngine.progress_text(gs, s_visit, HOST)
		if QuestEngine.progress_text(gs, s_depth, HOST) != "Lava Tubes: depth 0 of 3":
			return "Unexpected depth text: %s" % QuestEngine.progress_text(gs, s_depth, HOST)
		if QuestEngine.progress_text(gs, s_find, HOST) != "Find Banded Regolith Runner in Phobos":
			return "Unexpected find text: %s" % QuestEngine.progress_text(gs, s_find, HOST)
		gs._count_quest_action(HOST, gs.REACHED_PREFIX + "lava_tubes")
		gs._note_player_depth(HOST, "lava_tubes", 2)
		gs._count_quest_action(HOST, gs.FIND_PREFIX + "phobos:banded_regolith_runner")
		if QuestEngine.progress_text(gs, s_visit, HOST) != "Visited Lava Tubes":
			return "Unexpected visited text: %s" % QuestEngine.progress_text(gs, s_visit, HOST)
		if QuestEngine.progress_text(gs, s_depth, HOST) != "Lava Tubes: depth 2 of 3":
			return "Unexpected depth 2 text: %s" % QuestEngine.progress_text(gs, s_depth, HOST)
		if QuestEngine.progress_text(gs, s_find, HOST) != "Found Banded Regolith Runner in Phobos":
			return "Unexpected found text: %s" % QuestEngine.progress_text(gs, s_find, HOST)
		return "")


func test_shipped_quests_still_validate() -> String:
	for quest: Dictionary in QuestEngine.quests():
		var problem: String = QuestEngine.data_problem(quest)
		if problem != "":
			return "%s: %s" % [quest.get("id", "?"), problem]
	return ""
