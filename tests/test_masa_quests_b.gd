extends RefCounted
## MASA quests 6-10: data, phone lines, gates, chain, step progress, and ever check.
## Steps are driven by the real game actions (calibrate, buy_standard, mine_fissure,
## dig, weigh_animal, _run_audit). Only the quest-done gate between quests is set
## synthetically with _mark_done, so each test can start at one quest.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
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
const AUDIT_EVE_OFFER: String = "Vance lands on day 5. The first failed audit costs trust. After that, overdue tools can cost 50 CR each or more. - Desk 4, MASA"
const TORQUE_OFFER: String = "You survived an audit! Now visit Bram's bay. Rover wheels need re-torquing every 1500 m, and he sells Tier 1 standards. Watch your TUR improve. - Desk 4, MASA"
const BELOW_OFFER: String = "Field Ops memo: there are crystal-ore fissures and buried reference gauge blocks out past the shelf. Dig with care. - Desk 4, MASA"
const HENS_OFFER: String = "Two last items: the Hanging Field Scale weighs animals too, and robot cards can automate watering, spools and bench work. - Desk 4, MASA"
const GRAY_OFFER: String = "Onboarding done. Watch for solar flare nights. Jobs take 30 credibility and lab level 10. OIRM opens at level 12. Warmly, no, sorry. Regards. - Desk 4, MASA"
const OFFER_TEXT: Dictionary = {
	AUDIT_EVE: AUDIT_EVE_OFFER,
	TORQUE: TORQUE_OFFER,
	BELOW: BELOW_OFFER,
	HENS: HENS_OFFER,
	GRAY: GRAY_OFFER,
}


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


## A real bench (or remote zero) calibration. Returns "" or why it did not log a row
## of the wanted kind. The caller runs update_quests.
func _calibrate(gs: GameStateScript, instrument: String, traceable: bool, who: String = HOST) -> String:
	var before: int = gs.cal_log.size()
	var record: Dictionary = gs.calibrate(instrument, who, traceable)
	if record.is_empty() or record.get("refused", false) or gs.cal_log.size() != before + 1:
		return "The calibration of %s must log one row: %s" % [instrument, record]
	var row: Dictionary = gs.cal_log[gs.cal_log.size() - 1]
	if row.get("instrument_id") != instrument or bool(row.get("traceable")) != traceable:
		return "The %s row must be traceable=%s: %s" % [instrument, traceable, row]
	return ""


## Synthetic on purpose: the quest-done gate between two quests. Each test starts at
## one quest, and playing the earlier ones would only repeat the tests above.
func _mark_done(gs: GameStateScript, id: String) -> void:
	var day: int = GameClock.get_day_index()
	gs.quest_state[id] = { "accepted": day, "steps_done": [], "base": {}, "shown": {}, "players": [HOST], "done": day }


## Runs the quest update and checks the quest is done and paid exactly its reward.
## A real audit or calibration can finish an unrelated quest in the same update (the
## Manager's grace calibration finishes As-Found, say), so those rewards are added
## to what is expected. So is the day's ask of a player, if this update finished it.
func _settle(gs: GameStateScript, id: String, players: Array[String], offers: bool = false) -> String:
	var credits: int = gs.credits
	var lab_xp: int = gs.lab_xp
	var done_before: Dictionary = {}
	for key: Variant in gs.quest_state:
		done_before[key] = QuestEngine.is_done(gs, str(key))
	var asked: Array[String] = players.filter(func(who: String) -> bool: return not QuestEngine.daily_done(gs, who))
	gs.update_quests(players, offers)
	if not QuestEngine.is_done(gs, id):
		return "%s must be done: %s" % [id, gs.quest_state.get(id)]
	var want_credits: int = int(CREDITS[id])
	var want_xp: int = int(LAB_XP[id])
	for key: Variant in gs.quest_state:
		if key != id and QuestEngine.is_done(gs, str(key)) and not done_before.get(key, false):
			var rewards: Dictionary = _quest(str(key)).get("rewards", {})
			want_credits += int(rewards.get("credits", 0))
			want_xp += int(rewards.get("lab_xp", 0))
	for who: String in asked:
		if QuestEngine.daily_done(gs, who):
			want_credits += int(QuestEngine.daily_ask(gs, who)["rewards"]["credits"])
	if gs.credits - credits != want_credits or gs.lab_xp - lab_xp != want_xp:
		return "%s must pay %d CR and %d lab XP, paid %d and %d." % [
			id, want_credits, want_xp, gs.credits - credits, gs.lab_xp - lab_xp]
	return ""


## Two plain cells and one block cell that can be dug now.
func _dig_cells(gs: GameStateScript) -> Dictionary:
	var plain: Array[Vector2i] = []
	var block: Vector2i = Vector2i(9999, 9999)
	for x: int in range(-60, 60):
		for z: int in range(-60, 60):
			var cell := Vector2i(x, z)
			if gs.dig_problem(cell) != "":
				continue
			if ReferenceBlock.at(gs.world_seed, cell).is_empty():
				if plain.size() < 2 and not (cell in OrePocket.cells(gs.world_seed)):
					plain.append(cell)
			elif block.x == 9999:
				block = cell
			if plain.size() == 2 and block.x != 9999:
				return { "plain": plain, "block": block }
	return {}


func _dig(gs: GameStateScript, cell: Vector2i, who: String) -> String:
	var problem: String = gs.dig(Vector3i(cell.x, 0, cell.y), who)
	return "" if problem == "" else "Digging %s failed: %s" % [cell, problem]


func _seed_hen(gs: GameStateScript) -> void:
	var scale: DriftingSensor = gs.get_sensor(gs.HANGING_SCALE_ID)
	scale.error = 0.0
	scale.cal_due_day = GameClock.get_day_index() + 20
	gs.animal_groups["dome_hen"] = { "trust": 1, "fed_today": false, "unfed_streak": 0, "gifts": 0, "find_pending": false }


func _weigh(gs: GameStateScript, who: String) -> String:
	var weighed: Dictionary = gs.weigh_animal("dome_hen", who)
	if not weighed.get("ok", false) or not weighed.get("accepted", false):
		return "Weighing a hen with a calibrated scale must succeed: %s" % [weighed]
	return ""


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
		# JSON numbers load as float, so compare as int.
		if int(rewards.get("credits", -1)) != int(CREDITS[id]) or int(rewards.get("lab_xp", -1)) != int(LAB_XP[id]):
			return "%s has the wrong credits or lab XP: %s" % [id, rewards]
		var path: String = "npcs/masa/quests/" + id
		if quest.get("offer_line") != path + "_offer" or rewards.get("phone") != path + "_done":
			return "%s must point to its own MASA offer and done lines." % id
		for key: String in [path + "_offer", path + "_done"]:
			var line: String = QuestEngine.phone_line(key)
			if line.strip_edges().is_empty() or line == key or line.contains("["):
				return "%s must resolve to phone text without key hints." % key
		# The opening text as the player gets it,
		# both through the engine and straight from dialogue_dispatches.json.
		var raw: String = str(DataManager.get_value(&"dialogue_dispatches", path + "_offer"))
		if QuestEngine.phone_line(path + "_offer") != OFFER_TEXT[id] or raw != OFFER_TEXT[id]:
			return "%s offer must match its opening text exactly." % id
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
	# Two real traceable bench calibrations before the offer must not count.
	var problem: String = _calibrate(gs, gs.HYGROMETER_ID, true)
	if problem == "":
		problem = _calibrate(gs, gs.STEERING_ID, true)
	if problem != "":
		return problem
	gs.update_quests([HOST])
	GameClock.elapsed_days = 3.0
	gs.update_quests([HOST])
	if not gs.quest_state.has(AUDIT_EVE):
		return "Audit Eve must be offered on day 4."
	gs.update_quests([HOST], false)
	if gs.quest_state[AUDIT_EVE]["steps_done"] != [] or QuestEngine.is_done(gs, AUDIT_EVE):
		return "Calibrations from before the offer must not count for Audit Eve."
	var step: Dictionary = _quest(AUDIT_EVE).steps[0]
	if step.text != "Log traceable calibrations of two different tools by hand.":
		return "Audit Eve needs the traceability and repeat rules."
	GameClock.elapsed_days = 4.0
	gs._run_audit(5)
	GameClock.elapsed_days = 5.0
	gs.get_sensor("gravimetric_kit").cal_due_day = 100
	problem = _calibrate(gs, gs.SOIL_PROBE_ID, true, gs.MANAGER_ID)
	if problem != "":
		return problem
	var robot: Dictionary = gs.cal_log.back().duplicate(true)
	robot.performed_by = "TR-1"
	robot.programmed_by = HOST
	gs.cal_log.append(robot)
	gs.update_quests([HOST], false)
	gs.cal_log.pop_back()
	if not gs.quest_state[AUDIT_EVE].shown.is_empty():
		return "A Manager or robot advanced Audit Eve."
	problem = _calibrate(gs, gs.SOIL_PROBE_ID, false)
	if problem != "":
		return problem
	gs.update_quests([HOST], false)
	if gs.quest_state[AUDIT_EVE]["steps_done"] != [] or QuestEngine.is_done(gs, AUDIT_EVE):
		return "An untraceable calibration must leave Audit Eve open."
	problem = _calibrate(gs, gs.SOIL_PROBE_ID, true)
	if problem != "":
		return problem
	gs.update_quests([HOST], false)
	if gs.quest_state[AUDIT_EVE].shown.get("calibrate") != 1 or QuestEngine.is_done(gs, AUDIT_EVE):
		return "One traceable calibration must leave Audit Eve at one."
	problem = _calibrate(gs, gs.SOIL_PROBE_ID, true, GUEST)
	if problem != "":
		return problem
	gs.update_quests([HOST], false)
	if gs.quest_state[AUDIT_EVE]["shown"].get("calibrate") != 1 or QuestEngine.is_done(gs, AUDIT_EVE):
		return "Calibrating the same soil probe twice is still one instrument."
	problem = _calibrate(gs, gs.STEERING_ID, true)
	if problem != "":
		return problem
	if gs.quest_state[AUDIT_EVE]["steps_done"] != []:
		return "Nothing may finish before the quest update runs."
	problem = _settle(gs, AUDIT_EVE, [HOST, GUEST])
	if problem != "":
		return problem
	if gs.quest_state[AUDIT_EVE]["steps_done"] != ["calibrate"]:
		return "Two traceable calibrations must finish the calibrate step."
	var wallet: int = gs.credits
	if gs.farm_from_dict(gs.farm_to_dict().duplicate(true)) != "" or not QuestEngine.is_done(gs, AUDIT_EVE):
		return "Audit Eve lost its completion on reload."
	gs.update_quests([HOST, GUEST], false)
	if gs.credits != wallet:
		return "Audit Eve paid again."
	return ""


func test_torque_tires_tier1_gates_and_steps() -> String:
	return _run(4, _check_torque)


func _check_torque(gs: GameStateScript) -> String:
	# tier1_unlocked true without masa_audit_eve done -> not offered.
	gs.tier1_unlocked = true
	gs.update_quests([HOST])
	if gs.quest_state.has(TORQUE):
		return "Torque must not be offered before masa_audit_eve is done."
	# The real purchase from Bram, and a real traceable tire calibration against it,
	# both before the offer. The standard is owned state, so step 1 counts; the
	# calibration is an action, so it must not.
	gs.add_credits(5000)
	gs.crystal_ore = 50
	var bought: String = gs.buy_standard("reference_gauge", HOST)
	if bought != "" or not gs.owned_standards.has("reference_gauge"):
		return "Buying the reference gauge from Bram must work: %s" % bought
	var problem: String = _calibrate(gs, gs.TIRE_ID, true)
	if problem != "":
		return problem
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
	gs.update_quests([HOST], false)
	if gs.quest_state[TORQUE]["steps_done"] != ["standard"] or QuestEngine.is_done(gs, TORQUE):
		return "Owning reference_gauge must complete only step 1, not the pre-offer calibration: %s" % [gs.quest_state[TORQUE]]
	# An untraceable tire zero is not a calibration.
	problem = _calibrate(gs, gs.TIRE_ID, false)
	if problem != "":
		return problem
	gs.update_quests([HOST], false)
	if gs.quest_state[TORQUE]["steps_done"] != ["standard"] or QuestEngine.is_done(gs, TORQUE):
		return "An untraceable rover_tire_pressure calibration must not finish step 2."
	# A traceable calibration of another instrument is not the tire gauge.
	problem = _calibrate(gs, gs.HYGROMETER_ID, true)
	if problem != "":
		return problem
	gs.update_quests([HOST], false)
	if gs.quest_state[TORQUE]["steps_done"] != ["standard"] or QuestEngine.is_done(gs, TORQUE):
		return "A traceable calibration of another instrument must not finish step 2."
	problem = _calibrate(gs, gs.TIRE_ID, true)
	if problem != "":
		return problem
	problem = _settle(gs, TORQUE, [HOST])
	if problem != "":
		return problem
	if gs.quest_state[TORQUE]["steps_done"] != ["standard", "calibrate"]:
		return "A traceable rover_tire_pressure calibration must finish both steps."
	return ""


func test_chain_and_step_progress_for_below_and_hens() -> String:
	return _run(4, _check_chain_and_steps)


func _check_chain_and_steps(gs: GameStateScript) -> String:
	gs.tier1_unlocked = true
	_mark_done(gs, AUDIT_EVE)
	gs.update_quests([HOST])
	if gs.quest_state.has(BELOW) or gs.quest_state.has(HENS) or gs.quest_state.has(GRAY):
		return "Below, Hens, and Gray must wait for Torque."
	var cells: Dictionary = _dig_cells(gs)
	if cells.is_empty():
		return "The test farm must have two plain diggable cells and a block cell."
	var plain: Array = cells["plain"]
	# A real fissure mining and dig before Below is offered must not count.
	if not gs.mine_fissure(&"FissureA", HOST):
		return "Mining fissure A must work."
	var problem: String = _dig(gs, plain[0], HOST)
	if problem != "":
		return problem
	_seed_hen(gs)
	problem = _weigh(gs, HOST)  # before Hens is offered: must not count either
	if problem != "":
		return problem
	_mark_done(gs, TORQUE)
	gs.update_quests([HOST])
	if not gs.quest_state.has(BELOW) or gs.quest_state.has(HENS) or gs.quest_state.has(GRAY):
		return "Below must open after Torque while Hens and Gray wait."
	gs.update_quests([HOST], false)
	if gs.quest_state[BELOW]["steps_done"] != [] or QuestEngine.is_done(gs, BELOW):
		return "Mining and digging from before the offer must not count for Below: %s" % [gs.quest_state[BELOW]]
	if not gs.mine_fissure(&"FissureB", HOST):
		return "Mining fissure B must work."
	gs.update_quests([HOST], false)
	if gs.quest_state[BELOW]["steps_done"] != ["mine"] or QuestEngine.is_done(gs, BELOW):
		return "Mining a fissure must finish step 1 of Below."
	problem = _dig(gs, plain[1], HOST)
	if problem != "":
		return problem
	gs.update_quests([HOST], false)
	if gs.quest_state[BELOW]["steps_done"] != ["mine", "dig"] or QuestEngine.is_done(gs, BELOW):
		return "Digging must finish step 2 of Below."
	# Digging a buried block is the real path that fills found_blocks.
	problem = _dig(gs, cells["block"], HOST)
	if problem != "" or not gs.found_blocks.has(cells["block"]):
		return "Digging the block cell must find a block. %s" % problem
	problem = _settle(gs, BELOW, [HOST])
	if problem != "":
		return problem
	if gs.quest_state[BELOW]["steps_done"] != ["mine", "dig", "block"]:
		return "Finding a block must finish Below."
	gs.update_quests([HOST])
	if not gs.quest_state.has(HENS) or gs.quest_state.has(GRAY):
		return "Hens must open after Below while Gray waits."
	gs.update_quests([HOST], false)
	if gs.quest_state[HENS]["steps_done"] != [] or QuestEngine.is_done(gs, HENS):
		return "The weighing from before the offer must not count for Hens."
	# One weighing a day: the next morning, with the scale still in date.
	GameClock.elapsed_days += 1.0
	problem = _weigh(gs, HOST)
	if problem != "":
		return problem
	problem = _settle(gs, HENS, [HOST])
	if problem != "":
		return problem
	if gs.quest_state[HENS]["steps_done"] != ["weigh"]:
		return "Weighing an animal must finish Hens."
	gs.update_quests([HOST])
	if not gs.quest_state.has(GRAY):
		return "Gray must open after Hens is done."
	return ""


func test_a_guest_advances_a_farm_scope_quest_and_the_reward_is_paid_once() -> String:
	return _run(4, _check_guest_below)


func _check_guest_below(gs: GameStateScript) -> String:
	var both: Array[String] = [HOST, GUEST]
	gs.tier1_unlocked = true
	_mark_done(gs, AUDIT_EVE)
	_mark_done(gs, TORQUE)
	gs.update_quests(both)
	if not gs.quest_state.has(BELOW):
		return "Below must be offered to the farm."
	var cells: Dictionary = _dig_cells(gs)
	if cells.is_empty():
		return "The test farm must have a plain diggable cell and a block cell."
	if not gs.mine_fissure(&"FissureA", GUEST):
		return "The guest must be able to mine a fissure."
	gs.update_quests(both, false)
	var problem: String = _dig(gs, cells["plain"][0], GUEST)
	if problem != "":
		return problem
	gs.update_quests(both, false)
	if gs.action_count("mine_fissure", GUEST) != 1 or gs.action_count("mine_fissure", HOST) != 0:
		return "Only the guest may have mined."
	if gs.quest_state[BELOW]["steps_done"] != ["mine", "dig"] or QuestEngine.is_done(gs, BELOW):
		return "A guest's mining and digging must finish the first two steps for the farm."
	problem = _dig(gs, cells["block"], GUEST)
	if problem != "":
		return problem
	problem = _settle(gs, BELOW, both)
	if problem != "":
		return problem
	var credits: int = gs.credits
	var lab_xp: int = gs.lab_xp
	gs.update_quests(both)
	gs.update_quests(both, false)
	if gs.credits != credits or gs.lab_xp != lab_xp:
		return "A farm quest finished by a guest must pay only once."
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


## A real audit by Vance: _run_audit is what appends to audit_log in play.
func _audit(gs: GameStateScript, day: int) -> String:
	var before: int = gs.audit_log.size()
	gs._run_audit(day)
	if gs.audit_log.size() != before + 1:
		return "A real audit must add one report to the audit log."
	return ""


func _check_gray_one_audit(gs: GameStateScript) -> String:
	_prepare_for_gray(gs)
	var problem: String = _audit(gs, 5)
	if problem != "":
		return problem
	gs.update_quests([HOST])
	if not gs.quest_state.has(GRAY) or gs.quest_state[GRAY]["steps_done"] != [] or QuestEngine.is_done(gs, GRAY):
		return "With one audit on file, Gray Frequency must stay open."
	problem = _audit(gs, 10)
	if problem != "":
		return problem
	problem = _settle(gs, GRAY, [HOST])
	if problem != "":
		return problem
	if gs.quest_state[GRAY]["steps_done"] != ["second_audit"]:
		return "A second audit must finish Gray Frequency."
	return ""


func _check_gray_two_audits(gs: GameStateScript) -> String:
	_prepare_for_gray(gs)
	var problem: String = _audit(gs, 5)
	if problem == "":
		problem = _audit(gs, 10)
	if problem != "":
		return problem
	problem = _settle(gs, GRAY, [HOST], true)
	if problem != "":
		return "With two audits already on file, Gray Frequency must complete right after offer. %s" % problem
	if not gs.quest_state.has(GRAY) or gs.quest_state[GRAY]["steps_done"] != ["second_audit"]:
		return "With two audits already on file, Gray Frequency must finish its step."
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
