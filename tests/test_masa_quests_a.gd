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
	"masa_sticky_catch": 4,
	STEERING: 3,
	"masa_silk_in_the_uplink": 3,
}
const ORIENTATION_OFFER: String = "Welcome to Pavonis Shelf. We are MASA, the space agency that built this station. Dr. Lin left your first jobs on the farm board. - Desk 4, MASA"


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


## Lin's own asks for the same acts are over, so MASA's may come (QuestQueue).
func _lin_first(gs: GameStateScript) -> void:
	for id: String in ["first_water", "read_the_probe", "first_calibration", "thirsty_probe"]:
		gs.quest_state[id] = { "accepted": 1, "steps_done": ["kit", "cal"] if id == "thirsty_probe" else [], "base": {}, "shown": {}, "players": [], "done": 1 }


## An offering look for `id` alone, so no other quest takes its turn.
func _offer(gs: GameStateScript, id: String, present: Array[String] = [HOST]) -> void:
	QuestEngine.update(gs, present, true, {}, [id] as Array[String])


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
	for id: String in OFFER_DAYS:
		_offer(gs, id)
	if not gs.quest_state.is_empty():
		return "Nothing may come before Lin has asked first: %s" % [gs.quest_state.keys()]
	_lin_first(gs)
	for day: int in range(1, 4):
		GameClock.elapsed_days = float(day - 1)
		for id: String in OFFER_DAYS:
			_offer(gs, id)
			if gs.quest_state.has(id) != (day >= int(OFFER_DAYS[id])):
				return "%s has the wrong offer state on day %d." % [id, day]
	return ""


func test_as_found_needs_a_traceable_soil_probe_calibration_by_a_player() -> String:
	return _run(2, _check_as_found)


func _check_as_found(gs: GameStateScript) -> String:
	_lin_first(gs)
	gs.cal_log.append({ "instrument_id": "soil_probe", "traceable": true, "day": 1, "performed_by": gs.MANAGER_ID })
	_offer(gs, AS_FOUND)
	if gs.quest_state[AS_FOUND]["steps_done"] != []:
		return "As-Found must not count the Manager's calibration."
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
	_offer(gs, STEERING)
	var before: int = gs.cal_log.size()
	var zeroed: Dictionary = gs.zero_steering(HOST)
	gs.update_quests([HOST], false)
	if zeroed.has("refused") or gs.cal_log.size() != before + 1:
		return "The real zero must log one steering record: %s" % [zeroed]
	var record: Dictionary = gs.cal_log[gs.cal_log.size() - 1]
	if record.get("instrument_id") != "rover_steering_encoder" or record.get("traceable") != false:
		return "The remote zero must log an untraceable steering record: %s" % [record]
	if gs.quest_state[STEERING]["steps_done"] != ["zero"] or QuestEngine.is_done(gs, STEERING):
		return "An untraceable steering record must finish only the zero step."
	_log_calibration(gs, "rover_steering_encoder", true)
	if gs.quest_state[STEERING]["steps_done"] != ["zero", "calibrate"] or not QuestEngine.is_done(gs, STEERING):
		return "The traceable steering record must finish the bench step and the quest."
	return ""


func _log_calibration(gs: GameStateScript, instrument: String, traceable: bool) -> void:
	gs.cal_log.append({ "instrument_id": instrument, "traceable": traceable, "day": GameClock.get_day_index() })
	gs.update_quests([HOST], false)


func test_sticky_catch_needs_a_traceable_hygrometer_calibration_then_the_catch() -> String:
	return _run(2, _check_sticky_catch)


func _check_sticky_catch(gs: GameStateScript) -> String:
	const QUEST: String = "masa_sticky_catch"
	_lin_first(gs)
	GameClock.elapsed_days = float(OFFER_DAYS[QUEST] - 1)
	_offer(gs, QUEST)
	if gs.quest_state[QUEST]["steps_done"] != []:
		return "The Sticky Catch must start with no steps done."
	_log_calibration(gs, "hygrometer", false)
	if gs.quest_state[QUEST]["steps_done"] != []:
		return "An untraceable hygrometer record must leave the first step open."
	_log_calibration(gs, "hygrometer", true)
	if gs.quest_state[QUEST]["steps_done"] != ["calibrate"] or QuestEngine.is_done(gs, QUEST):
		return "A traceable hygrometer record must finish only the calibrate step."
	if gs.is_caught("cobalt_sentinel"):
		return "The test farm must start with no Cobalt Sentinel."
	gs.sentinel_out = false
	gs.update_quests([HOST], false)
	var words: String = QuestEngine.current_step_text(_quest(QUEST), gs.quest_state[QUEST])
	if "When MASA calls about a Cobalt Sentinel, go to the tunnels" not in words:
		return "A quiet morning should explain when to look: " + words
	var quest: Dictionary = _quest(QUEST)
	for offer: String in [QuestEngine.phone_line(quest.offer_line) + " " + quest.steps[0].text, quest.offer_line_ahead]:
		if "some mornings" not in offer or "tunnels" not in offer:
			return "Both offers should say when and where to look: " + offer
	GameClock.elapsed_days += 1.0
	gs.sentinel_out = true
	if not gs.catch_species("cobalt_sentinel"):
		return "The Cobalt Sentinel must be catchable."
	gs.update_quests([HOST], false)
	if gs.quest_state[QUEST]["steps_done"] != ["calibrate", "catch"] or not QuestEngine.is_done(gs, QUEST):
		return "Catching the Cobalt Sentinel must finish the quest."
	return ""


func test_silk_counts_spools_collected_and_seated_before_the_offer() -> String:
	return _run(1, _check_silk)


func _take_and_seat(gs: GameStateScript, seat: bool) -> String:
	gs.molt_stage = GameStateScript.MoltStage.MOLTED
	if not gs.collect_spool(HOST):
		return "A molted tank must give a spool."
	if seat:
		gs.relay_slotted = false
		if not gs.slot_spool_into_relay(HOST):
			return "A held spool must seat in an empty relay."
	gs.update_quests([HOST], false)
	return ""


func _check_silk(gs: GameStateScript) -> String:
	const QUEST: String = "masa_silk_in_the_uplink"
	gs.update_quests([HOST])
	var problem: String = _take_and_seat(gs, true)
	if problem != "":
		return problem
	GameClock.elapsed_days = 1.0
	gs.update_quests([HOST])
	problem = _take_and_seat(gs, true)
	if problem != "":
		return problem
	if gs.quest_state.has(QUEST):
		return "Silk must not be offered before day 3."
	GameClock.elapsed_days = 2.0
	# The relay refuses a second spool while a sound one is in it, so the silk seated before the
	# offer has to count: a farm that did both is paid when the quest comes.
	if gs.can_slot_spool():
		return "The test needs a relay that takes no more silk."
	_offer(gs, QUEST)
	if gs.quest_state[QUEST]["steps_done"] != ["collect", "seat"] or not QuestEngine.is_done(gs, QUEST):
		return "Silk collected and seated on days 1 and 2 must count once Silk is offered."
	return ""


func test_silk_thanks_the_right_spider_with_two_tanks() -> String:
	return _run(2, _sentinel_silk)


func _sentinel_silk(gs: GameStateScript) -> String:
	const QUEST: String = "masa_silk_in_the_uplink"
	if not gs.catch_species("cobalt_sentinel"):
		return "The second tank needs the Sentinel."
	gs.enclosures["cobalt_sentinel"].molt_stage = GameStateScript.MoltStage.MOLTED
	gs.relay_slotted = false
	if not gs.collect_enclosure_spool("cobalt_sentinel", HOST) or not gs.slot_spool_into_relay(HOST) or not gs.has_relay_spool(&"cobalt_sentinel"):
		return "Only the Sentinel should have supplied silk."
	GameClock.elapsed_days = 2.0
	_offer(gs, QUEST)
	if gs.quest_state[QUEST]["steps_done"] != ["collect", "seat"] or not QuestEngine.is_done(gs, QUEST):
		return "Silk from the Sentinel must count once Silk is offered."
	var quest: Dictionary = _quest(QUEST)
	var thanks: String = QuestEngine.phone_line(quest.rewards.phone)
	for words: String in [QuestEngine.phone_line(quest.offer_line), quest.offer_line_ahead, quest.steps[0].text, thanks]:
		if "Curlyhair" in words or "tarantula" not in words:
			return "The Sentinel can supply the silk too: " + words
	if thanks not in "\n".join(gs.phone_log):
		return "Missing thanks for the Sentinel's silk."
	return ""


func test_silk_in_the_uplink_counts_one_step_at_a_time() -> String:
	return _run(3, _check_silk_in_order)


func _check_silk_in_order(gs: GameStateScript) -> String:
	const QUEST: String = "masa_silk_in_the_uplink"
	_offer(gs, QUEST)
	if gs.quest_state[QUEST]["steps_done"] != []:
		return "A farm with no silk must have both steps to do."
	var problem: String = _take_and_seat(gs, false)
	if problem != "":
		return problem
	if gs.quest_state[QUEST]["steps_done"] != ["collect"] or QuestEngine.is_done(gs, QUEST):
		return "Collecting after the offer must finish only the collect step."
	if not gs.slot_spool_into_relay(HOST):
		return "The collected spool must seat in an empty relay."
	gs.update_quests([HOST], false)
	if gs.quest_state[QUEST]["steps_done"] != ["collect", "seat"] or not QuestEngine.is_done(gs, QUEST):
		return "Seating a spool after collecting must finish the quest."
	return ""


func test_a_guest_finishes_a_farm_scope_masa_step_for_the_farm() -> String:
	return _run(1, _check_guest_till)


func _check_guest_till(gs: GameStateScript) -> String:
	const GUEST: String = "player_2"
	var both: Array[String] = [HOST, GUEST]
	_lin_first(gs)
	_offer(gs, ORIENTATION, both)
	if not gs.till(Vector3i.ZERO, GUEST):
		return "The guest must be able to till the test plot."
	gs.update_quests(both, false)
	if gs.action_count("till", GUEST) != 1 or gs.action_count("till", HOST) != 0:
		return "Only the guest may have tilled."
	if gs.quest_state[ORIENTATION]["steps_done"] != ["till"] or QuestEngine.is_done(gs, ORIENTATION):
		return "A guest's tilling must finish the till step for the farm."
	return ""


func test_orientation_advances_with_tilling_then_reading_the_probe() -> String:
	return _run(1, _check_orientation)


func _check_orientation(gs: GameStateScript) -> String:
	_lin_first(gs)
	_offer(gs, ORIENTATION)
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
