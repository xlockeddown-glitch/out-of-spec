extends "res://tests/coop_net.gd"
## Slice 269: Vance's lab quest "Under the Cap" sends a player to the Polar Caps for an
## old-climate ice core (zones.md section 10.3; the slice 172 audit found no quest there).

const HOST: String = "player_1"
const QUEST: String = "under_the_cap"


func _state(level_ok: bool) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(269269)
	gs.local_player_id = HOST
	if level_ok:
		gs.lab_xp = gs.xp_for_level(60)
	return gs


func test_the_quest_is_data_that_passes() -> String:
	if not DataManager.has_record(&"quests", &"under_the_cap", "quests"):
		return "data/quests.json has no under_the_cap."
	var quest: Dictionary = DataManager.get_record(&"quests", &"under_the_cap", "quests")
	var problem: String = QuestEngine.data_problem(quest)
	if problem != "":
		return "Data problem: %s" % problem
	if str(quest.get("kind", "")) != "lab" or str(quest.get("giver", "")) != "vance" or str(quest.get("zone", "")) != "polar_caps":
		return "A Polar Caps lab quest from Vance."
	var steps: Array = quest.get("steps", [])
	if steps.size() != 1:
		return "One step."
	var step: Dictionary = steps[0]
	if str(step.get("check", "")) != "find_in_zone" or str(step.get("zone", "")) != PolarDepth.ZONE or str(step.get("find", "")) != "core":
		return "A find_in_zone step for a polar_caps core."
	if int((quest.get("gates", {}) as Dictionary).get("lab_level", 0)) != 60 or str((quest.get("offer", {}) as Dictionary).get("when", "")) != "always":
		return "Gated at lab level 60 and offered with no visit."
	var rewards: Dictionary = quest.get("rewards", {})
	if int(rewards.get("lab_xp", 0)) != 400:
		return "It pays 400 lab XP."
	for line: String in [str(quest.get("offer_line", "")), str(rewards.get("phone", ""))]:
		if line == "" or QuestEngine.phone_line(line) == line:
			return "The line '%s' is not in dialogue_dispatches.json." % line
	return ""


func test_an_ice_core_at_the_caps_finishes_it_once() -> String:
	var gs: GameStateScript = _state(true)
	var present: Array[String] = [HOST]
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	QuestEngine.update(gs, present)
	preload("res://tests/helpers/no_first_week.gd").back(week)
	var problem: String = ""
	if not gs.quest_state.has(QUEST):
		problem = "Offered at the gate with no visit needed (it sends the player there)."
	else:
		var before: int = gs.lab_xp
		gs.action_counts[HOST] = { "find:polar_caps:core": { "count": 1, "xp": 0 } }
		QuestEngine.update(gs, present)
		if not QuestEngine.is_done(gs, QUEST):
			problem = "A polar core finishes it."
		elif gs.lab_xp - before <= 0:
			problem = "It pays lab XP."
		else:
			var paid: int = gs.lab_xp - before
			QuestEngine.update(gs, present)
			if gs.lab_xp - before != paid:
				problem = "It is paid once."
	gs.free()
	return problem


func test_a_find_elsewhere_does_not_count() -> String:
	var gs: GameStateScript = _state(true)
	var present: Array[String] = [HOST]
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	QuestEngine.update(gs, present)
	preload("res://tests/helpers/no_first_week.gd").back(week)
	if not gs.quest_state.has(QUEST):
		gs.free()
		return "Offered at the gate."
	gs.action_counts[HOST] = { "find:ice_caves:core": { "count": 1, "xp": 0 }, "find:polar_caps:ice_block": { "count": 1, "xp": 0 } }
	QuestEngine.update(gs, present)
	var done: bool = QuestEngine.is_done(gs, QUEST)
	gs.free()
	return "Neither an Ice Caves core nor another Polar Caps find counts." if done else ""


func test_taking_a_real_polar_core_records_the_key_and_finishes_the_quest() -> String:
	var saved_days: float = GameClock.elapsed_days
	var problem: String = "No polar core on depth 1 within 60 days."
	for day_offset: int in range(1, 60):
		GameClock.elapsed_days = float(day_offset)
		var day: int = GameClock.get_day_index()
		var data: Dictionary = PolarDepth.layout(269269, 1, day)
		var core: Dictionary = {}
		for found: Dictionary in data.get("finds", []):
			if str(found["kind"]) == "core":
				core = found
				break
		if core.is_empty():
			continue
		var gs: GameStateScript = _state(true)
		gs.rover_zone = PolarDepth.ZONE
		gs.rover_lent = true
		gs.rover_depth = 1
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], core["cell"]))
		gs.player_places[HOST] = [PolarDepth.ZONE, 1]
		var present: Array[String] = [HOST]
		var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
		QuestEngine.update(gs, present)
		preload("res://tests/helpers/no_first_week.gd").back(week)
		var result: Dictionary = gs.take_find_result(str(core["id"]), day, HOST)
		QuestEngine.update(gs, present)
		if gs.action_count("find:polar_caps:core", HOST) != 1:
			problem = "The real take records find:polar_caps:core (reply: %s)." % str(result)
		elif not QuestEngine.is_done(gs, QUEST):
			problem = "The real take finishes the quest."
		else:
			problem = ""
		gs.free()
		break
	GameClock.elapsed_days = saved_days
	return problem


func test_a_second_players_core_counts_for_the_farm() -> String:
	var gs: GameStateScript = _state(true)
	var present: Array[String] = [HOST, "player_2"]
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	QuestEngine.update(gs, present)
	preload("res://tests/helpers/no_first_week.gd").back(week)
	gs.action_counts["player_2"] = { "find:polar_caps:core": { "count": 1, "xp": 0 } }
	QuestEngine.update(gs, present)
	var done: bool = QuestEngine.is_done(gs, QUEST)
	gs.free()
	return "" if done else "Any player's core finishes the farm quest."


func test_not_offered_below_lab_level_60() -> String:
	var gs: GameStateScript = _state(false)
	gs.lab_xp = gs.xp_for_level(60) - 1
	var present: Array[String] = [HOST]
	QuestEngine.update(gs, present)
	var offered: bool = gs.quest_state.has(QUEST)
	gs.free()
	return "Gated at lab level 60." if offered else ""
