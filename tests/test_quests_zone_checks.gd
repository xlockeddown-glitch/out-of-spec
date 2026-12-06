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


func test_zone_visited_check() -> String:
	var q: Dictionary = _quest("visit_tubes", [_step("visit", "zone_visited", { "zone": "lava_tubes" })])
	return _run(func(gs: GameStateScript) -> String:
		gs.update_quests([HOST])
		if QuestEngine.is_done(gs, "visit_tubes"):
			return "zone_visited must be false before visiting."
		gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, gs.TUNNEL_PAD))
		var err: String = gs.move_rover(true, HOST)
		if err != "":
			return "move_rover failed: %s" % err
		gs.update_quests([HOST])
		if not QuestEngine.is_done(gs, "visit_tubes"):
			return "zone_visited must be true after entering Lava Tubes."
		return "", [q])


func test_depth_reached_check() -> String:
	var q: Dictionary = _quest("deep_tubes", [_step("depth", "depth_reached", { "zone": "lava_tubes", "depth": 2 })])
	return _run(func(gs: GameStateScript) -> String:
		gs.update_quests([HOST])
		if QuestEngine.is_done(gs, "deep_tubes"):
			return "depth_reached must be false before reaching depth 2."
		gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, gs.TUNNEL_PAD))
		var err: String = gs.move_rover(true, HOST)
		if err != "":
			return "move_rover failed: %s" % err
		gs.park_rover(gs.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(0)))
		err = gs.change_depth(1, HOST)
		if err != "":
			return "change_depth(1) failed: %s" % err
		gs.update_quests([HOST])
		if QuestEngine.is_done(gs, "deep_tubes"):
			return "depth_reached(2) must still be false at depth 1."
		gs.park_rover(gs.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1)))
		err = gs.change_depth(2, HOST)
		if err != "":
			return "change_depth(2) failed: %s" % err
		gs.update_quests([HOST])
		if not QuestEngine.is_done(gs, "deep_tubes"):
			return "depth_reached(2) must be true at depth 2."
		return "", [q])


func test_find_in_zone_check_find_and_species() -> String:
	var today_layout: Dictionary = ZoneDepth.layout(77, ZoneDepth.ZONE, 1, GameClock.get_day_index())
	var first_find: Dictionary = today_layout["finds"][0]
	var find_kind: String = str(first_find["kind"])
	var q_find: Dictionary = _quest("find_ore", [_step("find", "find_in_zone", { "zone": "lava_tubes", "find": find_kind })])
	var q_species: Dictionary = _quest("find_stray", [_step("stray", "find_in_zone", { "zone": "phobos", "species": "banded_regolith_runner" })])
	return _run(func(gs: GameStateScript) -> String:
		gs.update_quests([HOST])
		if QuestEngine.is_done(gs, "find_ore") or QuestEngine.is_done(gs, "find_stray"):
			return "find_in_zone must be false before finding."
		gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, gs.TUNNEL_PAD))
		var err: String = gs.move_rover(true, HOST)
		if err != "":
			return "move_rover failed: %s" % err
		gs.park_rover(gs.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(0)))
		err = gs.change_depth(1, HOST)
		if err != "":
			return "change_depth(1) failed: %s" % err
		gs.park_rover(gs.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, TunnelRock.at_in(today_layout["grid"], first_find["cell"])))
		# The player rides down with the rover: finds lie where the rover is.
		gs.player_places[HOST] = [ZoneDepth.ZONE, 1]
		err = gs.take_find(str(first_find["id"]), GameClock.get_day_index(), HOST)
		if err != "":
			return "take_find failed: %s" % err
		gs.update_quests([HOST])
		if not QuestEngine.is_done(gs, "find_ore"):
			return "find_in_zone(lava_tubes, %s) must be true after take_find." % find_kind
		gs.shuttle_trips[HOST] = { "moon": Shuttle.PHOBOS, "ends_at": 1.0 }
		gs.player_places[HOST] = [Shuttle.PHOBOS, 0]
		var stray_idx: int = PhobosServiceTunnel.stray_indices_for_day(GameClock.get_day_index())[0]
		err = gs.catch_stray(stray_idx, GameClock.get_day_index(), HOST)
		if err != "":
			return "catch_stray failed: %s" % err
		gs.update_quests([HOST])
		if not QuestEngine.is_done(gs, "find_stray"):
			return "find_in_zone(phobos, banded_regolith_runner) must be true after catch_stray."
		return "", [q_find, q_species])


func test_player_scope_uses_owners_records() -> String:
	var q: Dictionary = _quest("own_zone_trip", [
		_step("visit", "zone_visited", { "zone": "lava_tubes" }),
		_step("depth", "depth_reached", { "zone": "lava_tubes", "depth": 2 }),
		_step("find", "find_in_zone", { "zone": "lava_tubes", "find": "ore" }),
	], "player")
	return _run(func(gs: GameStateScript) -> String:
		var both: Array[String] = [HOST, GUEST]
		gs.update_quests(both)
		# Guest visits, reaches depth 2, and finds ore in Lava Tubes.
		gs._count_quest_action(GUEST, gs.REACHED_PREFIX + "lava_tubes")
		gs._note_player_depth(GUEST, "lava_tubes", 2)
		gs._count_quest_action(GUEST, gs.FIND_PREFIX + "lava_tubes:ore")
		gs.update_quests(both)
		if not QuestEngine.is_done(gs, "own_zone_trip", GUEST):
			return "Guest's own records must complete guest's player-scope quest."
		if QuestEngine.is_done(gs, "own_zone_trip", HOST):
			return "Guest's visit/depth/find must not complete host's player-scope quest."
		var host_done: Array = gs.player_quest_state.get(HOST, {}).get("own_zone_trip", {}).get("steps_done", [])
		if not host_done.is_empty():
			return "Host must have no steps done from guest's actions: %s" % [host_done]
		return "", [q])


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
	for bad: Dictionary in [bad_zone, bad_depth, missing_find, bad_species]:
		if QuestEngine.data_problem(bad) == "":
			return "Expected data_problem for %s" % bad["id"]
	if QuestEngine.data_problem(good) != "":
		return "Valid zone check quest failed data_problem: %s" % QuestEngine.data_problem(good)
	return ""


func test_progress_text_is_sp811_clean() -> String:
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
