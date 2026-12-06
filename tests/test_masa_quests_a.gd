extends RefCounted
## MASA's first five dispatches, morning offers, and ordered farm progress.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const ORIENTATION: String = "masa_public_lease"
const AS_FOUND: String = "masa_as_found"
const STEERING: String = "masa_pulling_to_starboard"
const CREDITS: Dictionary = {
	ORIENTATION: 40,
	AS_FOUND: 60,
	"masa_sticky_catch": 80,
	STEERING: 80,
	"masa_silk_in_the_uplink": 80,
}
const OFFER_DAYS: Dictionary = {
	ORIENTATION: 1,
	AS_FOUND: 2,
	"masa_sticky_catch": 2,
	STEERING: 3,
	"masa_silk_in_the_uplink": 3,
}
const ORIENTATION_OFFER: String = "Welcome to Pavonis Shelf. BNH's lease says you're 'self-orienting', so here is the cheat sheet. Start at the farm board. Dr. Lin left your first water and soil-probe notices there. - Desk 4, MASA"


func _quest(id: String) -> Dictionary:
	for quest: Dictionary in QuestEngine.quests():
		if quest["id"] == id:
			return quest
	return {}


func _run(day: int, body: Callable) -> String:
	var saved_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = float(day - 1)
	var gs: GameStateScript = GameStateScript.new()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.build_registry()
	gs.set_world_seed(77)
	gs.reset_credibility()
	var out: Variant = body.call(gs)
	gs.free()
	GameClock.elapsed_days = saved_day
	return out if out is String else "The test stopped before returning a result."


func test_masa_quest_data_and_phone_lines() -> String:
	for id: String in CREDITS:
		var quest: Dictionary = _quest(id)
		var problem: String = QuestEngine.data_problem(quest)
		if problem != "":
			return "%s has invalid data: %s" % [id, problem]
		if quest.get("giver") != "masa" or quest.get("scope") != "farm" or quest.get("kind") != "story":
			return "%s must be a MASA story quest for the farm." % id
		if quest.get("gates") != {} or quest.has("board") or QuestEngine.giver_name(quest) != "MASA":
			return "%s must be offered by MASA without board or extra gates." % id
		var rewards: Dictionary = quest.get("rewards", {})
		if rewards.get("credits") != CREDITS[id] or rewards.get("lab_xp") != 0:
			return "%s has the wrong credits or lab XP: %s" % [id, rewards]
		var path: String = "npcs/masa/quests/" + id
		if quest.get("offer_line") != path + "_offer" or rewards.get("phone") != path + "_done":
			return "%s must point to its own MASA offer and done lines." % id
		for key: String in [path + "_offer", path + "_done"]:
			var line: String = QuestEngine.phone_line(key)
			if line.strip_edges().is_empty() or line == key or line.contains("["):
				return "%s must resolve to phone text without key hints." % key
		if id == ORIENTATION and QuestEngine.phone_line(path + "_offer") != ORIENTATION_OFFER:
			return "The orientation offer must match the design's opening text exactly."
	return ""


func test_masa_offers_open_on_their_mornings() -> String:
	return _run(1, _check_offer_days)


func _check_offer_days(gs: GameStateScript) -> String:
	for day: int in range(1, 4):
		GameClock.elapsed_days = float(day - 1)
		gs.update_quests([HOST])
		for id: String in OFFER_DAYS:
			if gs.quest_state.has(id) != (day >= int(OFFER_DAYS[id])):
				return "%s has the wrong offer state on day %d." % [id, day]
	return ""


func test_as_found_needs_a_traceable_soil_probe_calibration_after_the_offer() -> String:
	return _run(2, _check_as_found)


func _check_as_found(gs: GameStateScript) -> String:
	gs.cal_log.append({ "instrument_id": "soil_probe", "traceable": true, "day": 1 })
	gs.update_quests([HOST])
	if gs.quest_state[AS_FOUND]["steps_done"] != []:
		return "As-Found must wait for a calibration after the offer."
	_log_calibration(gs, "soil_probe", false)
	if gs.quest_state[AS_FOUND]["steps_done"] != [] or QuestEngine.is_done(gs, AS_FOUND):
		return "An untraceable soil-probe record must leave As-Found open."
	_log_calibration(gs, "soil_probe", true)
	if gs.quest_state[AS_FOUND]["steps_done"] != ["calibrate"] or not QuestEngine.is_done(gs, AS_FOUND):
		return "A traceable soil-probe record must finish As-Found."
	return ""


func test_steering_needs_a_field_zero_then_a_traceable_calibration() -> String:
	return _run(3, _check_steering)


func _check_steering(gs: GameStateScript) -> String:
	gs.update_quests([HOST])
	_log_calibration(gs, "rover_steering_encoder", false)
	if gs.quest_state[STEERING]["steps_done"] != ["zero"] or QuestEngine.is_done(gs, STEERING):
		return "An untraceable steering record must finish only the zero step."
	_log_calibration(gs, "rover_steering_encoder", true)
	if gs.quest_state[STEERING]["steps_done"] != ["zero", "calibrate"] or not QuestEngine.is_done(gs, STEERING):
		return "The traceable steering record must finish the bench step and the quest."
	return ""


func _log_calibration(gs: GameStateScript, instrument: String, traceable: bool) -> void:
	gs.cal_log.append({ "instrument_id": instrument, "traceable": traceable, "day": GameClock.get_day_index() })
	gs.update_quests([HOST], false)


func test_orientation_advances_with_tilling_then_reading_the_probe() -> String:
	return _run(1, _check_orientation)


func _check_orientation(gs: GameStateScript) -> String:
	gs.update_quests([HOST])
	if not gs.till(Vector3i.ZERO, HOST):
		return "The rover must be able to till the test plot."
	gs.update_quests([HOST], false)
	if gs.quest_state[ORIENTATION]["steps_done"] != ["till"] or QuestEngine.is_done(gs, ORIENTATION):
		return "Tilling must finish only the till step."
	var problem: String = gs.read_probe(HOST)
	if problem != "":
		return "Could not read the soil probe: %s" % problem
	gs.update_quests([HOST], false)
	if gs.quest_state[ORIENTATION]["steps_done"] != ["till", "read"] or not QuestEngine.is_done(gs, ORIENTATION):
		return "Reading the probe must finish the orientation."
	return ""


func test_wrapped_quests_keep_their_rewards() -> String:
	var expected: Dictionary = {
		"first_water": { "credits": 25, "lab_xp": 25, "phone": "npcs/lin/quests/first_water_done" },
		"read_the_probe": { "credits": 25, "lab_xp": 25, "phone": "npcs/lin/quests/read_the_probe_done" },
		"first_calibration": { "credits": 50, "lab_xp": 50, "phone": "npcs/lin/quests/first_calibration_done" },
		"a_clean_line": { "credits": 60, "lab_xp": 100, "phone": "npcs/odalys/quests/a_clean_line_done" },
	}
	for id: String in expected:
		var rewards: Dictionary = _quest(id).get("rewards", {})
		var original: Dictionary = expected[id]
		if rewards.size() != original.size():
			return "%s must keep its original reward fields." % id
		for key: String in original:
			if rewards.get(key) != original[key]:
				return "%s must keep its original %s reward." % [id, key]
	return ""
