extends RefCounted
## MASA quests 6-10: data, phone lines, gates, chain, step progress, and ever check.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const AUDIT_EVE: String = "masa_audit_eve"
const TORQUE: String = "masa_torque_tires_tier1"
const BELOW: String = "masa_below_the_shelf"
const HENS: String = "masa_hens_goats_quiet_steps"
const GRAY: String = "masa_gray_frequency"
const CREDITS: Dictionary = {
	AUDIT_EVE: 100,
	TORQUE: 120,
	BELOW: 120,
	HENS: 120,
	GRAY: 150,
}
const LAB_XP: Dictionary = {
	AUDIT_EVE: 0,
	TORQUE: 10,
	BELOW: 10,
	HENS: 10,
	GRAY: 10,
}
const AUDIT_EVE_OFFER: String = "Heads-up. Inspector Vance and AUD-1T land the morning of day 5, and the pod leaves at 18:00. Every overdue instrument costs 50 CR and credibility. Check your Hanging Field Scale, azimuth, balance and dose badge. If you slip once, the Manager usually covers it. - Desk 4, MASA"
const GRAY_OFFER: String = "That wraps Desk 4's onboarding. Watch for solar flare nights, push your credibility to 30 for the Job Board, and aim for lab level 12 to open your OIRM account. Warmly, no, sorry. Regards. - Desk 4, MASA"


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


func _log_calibration(gs: GameStateScript, instrument: String, traceable: bool) -> void:
	gs.cal_log.append({ "instrument_id": instrument, "traceable": traceable, "day": GameClock.get_day_index() })
	gs.update_quests([HOST], false)


func _mark_done(gs: GameStateScript, id: String) -> void:
	var day: int = GameClock.get_day_index()
	gs.quest_state[id] = { "accepted": day, "steps_done": [], "base": {}, "shown": {}, "players": [HOST], "done": day }


func test_masa_part_b_data_and_phone_lines() -> String:
	for id: String in CREDITS:
		var quest: Dictionary = _quest(id)
		var problem: String = QuestEngine.data_problem(quest)
		if problem != "":
			return "%s has invalid data: %s" % [id, problem]
		if quest.get("giver") != "masa" or quest.get("scope") != "farm" or quest.get("kind") != "story":
			return "%s must be a MASA story quest for the farm." % id
		if quest.has("board") or QuestEngine.giver_name(quest) != "MASA":
			return "%s must be offered by MASA without a board key." % id
		var rewards: Dictionary = quest.get("rewards", {})
		if rewards.get("credits") != CREDITS[id] or rewards.get("lab_xp") != LAB_XP[id]:
			return "%s has the wrong credits or lab XP: %s" % [id, rewards]
		var path: String = "npcs/masa/quests/" + id
		if quest.get("offer_line") != path + "_offer" or rewards.get("phone") != path + "_done":
			return "%s must point to its own MASA offer and done lines." % id
		for key: String in [path + "_offer", path + "_done"]:
			var line: String = QuestEngine.phone_line(key)
			if line.strip_edges().is_empty() or line == key or line.contains("["):
				return "%s must resolve to phone text without key hints." % key
		if id == AUDIT_EVE and QuestEngine.phone_line(path + "_offer") != AUDIT_EVE_OFFER:
			return "Audit Eve offer must match the design's opening text exactly."
		if id == GRAY and QuestEngine.phone_line(path + "_offer") != GRAY_OFFER:
			return "The Gray Frequency offer must match the design's opening text exactly."
	var masa_quests: Variant = DataManager.get_value(&"dialogue_dispatches", "npcs/masa/quests")
	if not masa_quests is Dictionary:
		return "npcs/masa/quests must exist in dialogue_dispatches.json."
	for key: Variant in masa_quests:
		if str(masa_quests[key]).contains("["):
			return "MASA phone text %s must not contain key hints." % str(key)
	return ""


func test_audit_eve_day_gate_and_two_traceable_calibrations() -> String:
	return _run(3, _check_audit_eve)


func _check_audit_eve(gs: GameStateScript) -> String:
	gs.update_quests([HOST])
	if gs.quest_state.has(AUDIT_EVE):
		return "Audit Eve must not be offered on day 3."
	GameClock.elapsed_days = 3.0
	gs.update_quests([HOST])
	if not gs.quest_state.has(AUDIT_EVE):
		return "Audit Eve must be offered on day 4."
	_log_calibration(gs, "soil_probe", false)
	if gs.quest_state[AUDIT_EVE]["steps_done"] != [] or QuestEngine.is_done(gs, AUDIT_EVE):
		return "An untraceable calibration must leave Audit Eve open."
	_log_calibration(gs, "soil_probe", true)
	if gs.quest_state[AUDIT_EVE]["steps_done"] != [] or QuestEngine.is_done(gs, AUDIT_EVE):
		return "One traceable calibration must leave Audit Eve open."
	_log_calibration(gs, "hygrometer", true)
	if gs.quest_state[AUDIT_EVE]["steps_done"] != ["calibrate"] or not QuestEngine.is_done(gs, AUDIT_EVE):
		return "Two traceable calibrations must complete Audit Eve."
	return ""


func test_torque_tires_tier1_gates_and_steps() -> String:
	return _run(4, _check_torque)


func _check_torque(gs: GameStateScript) -> String:
	# tier1_unlocked true without masa_audit_eve done -> not offered.
	gs.tier1_unlocked = true
	gs.update_quests([HOST])
	if gs.quest_state.has(TORQUE):
		return "Torque must not be offered before masa_audit_eve is done."
	# masa_audit_eve done without tier1_unlocked -> not offered.
	gs.tier1_unlocked = false
	_mark_done(gs, AUDIT_EVE)
	gs.update_quests([HOST])
	if gs.quest_state.has(TORQUE):
		return "Torque must not be offered while tier1_unlocked is false."
	# Both hold -> offered.
	gs.tier1_unlocked = true
	gs.update_quests([HOST])
	if not gs.quest_state.has(TORQUE):
		return "Torque must be offered once masa_audit_eve is done and tier1_unlocked is true."
	gs.owned_standards["reference_gauge"] = 4
	gs.update_quests([HOST], false)
	if gs.quest_state[TORQUE]["steps_done"] != ["standard"] or QuestEngine.is_done(gs, TORQUE):
		return "Owning reference_gauge must complete only step 1 of Torque."
	_log_calibration(gs, "rover_tire_pressure", true)
	if gs.quest_state[TORQUE]["steps_done"] != ["standard", "calibrate"] or not QuestEngine.is_done(gs, TORQUE):
		return "A traceable rover_tire_pressure calibration must complete Torque."
	return ""


func test_chain_and_step_progress_for_below_and_hens() -> String:
	return _run(4, _check_chain_and_steps)


func _check_chain_and_steps(gs: GameStateScript) -> String:
	gs.tier1_unlocked = true
	_mark_done(gs, AUDIT_EVE)
	gs.update_quests([HOST])
	if gs.quest_state.has(BELOW) or gs.quest_state.has(HENS) or gs.quest_state.has(GRAY):
		return "Below, Hens, and Gray must wait for Torque."
	_mark_done(gs, TORQUE)
	gs.update_quests([HOST])
	if not gs.quest_state.has(BELOW) or gs.quest_state.has(HENS) or gs.quest_state.has(GRAY):
		return "Below must open after Torque while Hens and Gray wait."
	gs._count_quest_action(HOST, "mine_fissure")
	gs.update_quests([HOST], false)
	if gs.quest_state[BELOW]["steps_done"] != ["mine"] or QuestEngine.is_done(gs, BELOW):
		return "Mining a fissure must finish step 1 of Below."
	gs._count_quest_action(HOST, "dig")
	gs.update_quests([HOST], false)
	if gs.quest_state[BELOW]["steps_done"] != ["mine", "dig"] or QuestEngine.is_done(gs, BELOW):
		return "Digging must finish step 2 of Below."
	gs.found_blocks[Vector2i(1, 1)] = true
	gs.update_quests([HOST], false)
	if gs.quest_state[BELOW]["steps_done"] != ["mine", "dig", "block"] or not QuestEngine.is_done(gs, BELOW):
		return "Finding a block must finish Below."
	gs.update_quests([HOST])
	if not gs.quest_state.has(HENS) or gs.quest_state.has(GRAY):
		return "Hens must open after Below while Gray waits."
	var scale: DriftingSensor = gs.get_sensor(gs.HANGING_SCALE_ID)
	scale.error = 0.0
	scale.cal_due_day = GameClock.get_day_index() + 5
	gs.animal_groups["dome_hen"] = { "trust": 1, "fed_today": false, "unfed_streak": 0, "gifts": 0, "find_pending": false }
	var weighed: Dictionary = gs.weigh_animal("dome_hen", HOST)
	if not weighed.get("ok", false) or not weighed.get("accepted", false):
		return "Weighing a hen with a calibrated scale must succeed: %s" % [weighed]
	gs.update_quests([HOST], false)
	if gs.quest_state[HENS]["steps_done"] != ["weigh"] or not QuestEngine.is_done(gs, HENS):
		return "Weighing an animal must finish Hens."
	gs.update_quests([HOST])
	if not gs.quest_state.has(GRAY):
		return "Gray must open after Hens is done."
	return ""


func test_gray_frequency_ever_step_with_one_vs_two_audits() -> String:
	var one_result: String = _run(4, _check_gray_one_audit)
	if one_result != "":
		return one_result
	return _run(4, _check_gray_two_audits)


func _prepare_for_gray(gs: GameStateScript) -> void:
	gs.tier1_unlocked = true
	_mark_done(gs, AUDIT_EVE)
	_mark_done(gs, TORQUE)
	_mark_done(gs, BELOW)
	_mark_done(gs, HENS)


func _check_gray_one_audit(gs: GameStateScript) -> String:
	_prepare_for_gray(gs)
	gs.audit_log.append({ "day": 5, "passed": true })
	gs.update_quests([HOST])
	if not gs.quest_state.has(GRAY) or gs.quest_state[GRAY]["steps_done"] != [] or QuestEngine.is_done(gs, GRAY):
		return "With one audit on file, Gray Frequency must stay open."
	gs.audit_log.append({ "day": 10, "passed": true })
	gs.update_quests([HOST], false)
	if gs.quest_state[GRAY]["steps_done"] != ["second_audit"] or not QuestEngine.is_done(gs, GRAY):
		return "A second audit must finish Gray Frequency."
	return ""


func _check_gray_two_audits(gs: GameStateScript) -> String:
	_prepare_for_gray(gs)
	gs.audit_log.append({ "day": 5, "passed": true })
	gs.audit_log.append({ "day": 10, "passed": true })
	gs.update_quests([HOST])
	if not gs.quest_state.has(GRAY) or gs.quest_state[GRAY]["steps_done"] != ["second_audit"] or not QuestEngine.is_done(gs, GRAY):
		return "With two audits already on file, Gray Frequency must complete right after offer."
	return ""


func test_slice_a_and_audit_quests_unchanged() -> String:
	var slice_a: Dictionary = {
		"masa_public_lease": 40,
		"masa_as_found": 60,
		"masa_sticky_catch": 80,
		"masa_pulling_to_starboard": 80,
		"masa_silk_in_the_uplink": 80,
	}
	for id: String in slice_a:
		var rewards: Dictionary = _quest(id).get("rewards", {})
		if rewards.get("credits") != slice_a[id] or rewards.get("lab_xp") != 0:
			return "%s must keep its slice A rewards: %s" % [id, rewards]
	var every: Dictionary = _quest("every_sticker_counts").get("rewards", {})
	if every.size() != 2 or int(every.get("lab_xp", -1)) != 0 or str(every.get("phone", "")) != "npcs/vance/quests/every_sticker_counts_done":
		return "every_sticker_counts rewards must remain unchanged: %s" % [every]
	var warmly: Dictionary = _quest("warmly_dispatch").get("rewards", {})
	if warmly.size() != 2 or int(warmly.get("lab_xp", -1)) != 100 or int(warmly.get("quest_points", -1)) != 1:
		return "warmly_dispatch rewards must remain unchanged: %s" % [warmly]
	return ""
