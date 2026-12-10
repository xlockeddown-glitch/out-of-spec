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
	if steps.size() != 1 or str((steps[0] as Dictionary).get("check", "")) != "find_in_zone":
		return "One find_in_zone step."
	var rewards: Dictionary = quest.get("rewards", {})
	if int(rewards.get("lab_xp", 0)) <= 0:
		return "It pays lab XP."
	for line: String in [str(quest.get("offer_line", "")), str(rewards.get("phone", ""))]:
		if line == "" or QuestEngine.phone_line(line) == line:
			return "The line '%s' is not in dialogue_dispatches.json." % line
	return ""


func test_an_ice_core_at_the_caps_finishes_it_once() -> String:
	var gs: GameStateScript = _state(true)
	var present: Array[String] = [HOST]
	QuestEngine.update(gs, present)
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
	QuestEngine.update(gs, present)
	gs.action_counts[HOST] = { "find:ice_caves:core": { "count": 1, "xp": 0 } }
	QuestEngine.update(gs, present)
	var done: bool = QuestEngine.is_done(gs, QUEST)
	gs.free()
	return "An Ice Caves core is not a Polar Caps core." if done else ""


func test_not_offered_below_lab_level_60() -> String:
	var gs: GameStateScript = _state(false)
	var present: Array[String] = [HOST]
	QuestEngine.update(gs, present)
	var offered: bool = gs.quest_state.has(QUEST)
	gs.free()
	return "Gated at lab level 60." if offered else ""
