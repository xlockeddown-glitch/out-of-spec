extends RefCounted
## Story leftovers (docs/design/quests_levels_story.md section 6): Kestrel's "First Flare Night"
## (Provisional beat) and AUD-1T's uncalibrated gauge (Trusted beat). The bias of AUD-1T's
## tire reading is derived from quest_state, so there is no saved field and no protocol change.
## GameClock.elapsed_days is saved and restored; every GameState is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const FLARE: String = "first_flare_night"
const GAUGE_QUEST: String = "aud1t_gauge"
const GAUGE: String = "reference_gauge"


func _run(body: Callable) -> String:
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var gs: GameStateScript = GameStateScript.new()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.build_registry()
	gs.set_world_seed(77)
	gs.local_player_id = HOST
	gs.reset_credibility()
	var out: Variant = body.call(gs)
	gs.free()
	FarmCommands.guest = false
	GameClock.elapsed_days = saved
	return out if out is String else "The test stopped early or did not return a String."


func _shipped(id: String) -> Dictionary:
	for quest: Dictionary in QuestEngine.quests():
		if str(quest["id"]) == id:
			return quest
	return {}


func _lines(gs: GameStateScript, part: String) -> int:
	var count: int = 0
	for line: String in gs.phone_log:
		if line.contains(part):
			count += 1
	return count


## A flare night's start as the clock reaches it on `day`.
func _flare_begins(gs: GameStateScript, day: int) -> void:
	GameClock.elapsed_days = gs._flare_start(day) + 0.001
	gs._note_flare_start(0.01)


func _own_gauge(gs: GameStateScript) -> void:
	gs.owned_standards[GAUGE] = 0
	gs.get_sensor(GAUGE).cal_due_day = 1000
	gs._issue_certificate(GAUGE, GameClock.get_day_index(), null, 0.0, false, "the maker", "MKR")


## Kestrel is at the dome, with the credits and a Tier 2 account to buy a standard.
func _stock_for_kestrel(gs: GameStateScript, day: int) -> String:
	GameClock.elapsed_days = gs._flare_start(day) + 0.01
	if not gs.kestrel_present():
		return "Test set-up: Kestrel is at the dome."
	gs.credits = 100000
	gs.tier1_unlocked = true
	gs.crystal_ore = 100
	for id: String in gs.sensors:
		gs.get_sensor(id).max_error = INF
	gs.buy_standard("field_meter_dc")
	gs.oirm_calibrate("field_meter_dc", GameClock.get_day_index())
	gs.send_to_oirm("field_meter_dc")
	gs.at_oirm.clear()
	return ""


## Two audits with the tire gauge in service and a tire error AUD-1T only fines when calibrated;
## returns the second audit's tire check.
func _tire_audit(calibrated: bool) -> Dictionary:
	var saved: float = GameClock.elapsed_days
	var gs: GameStateScript = GameStateScript.new()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.build_registry()
	gs.credits = 10000
	gs.crystal_ore = 10
	gs.tier1_unlocked = true
	for id: String in gs.sensors:
		gs.get_sensor(id).max_error = INF
	var out: Dictionary = {}
	if gs.buy_standard(GAUGE) == "":
		var cadence: int = int(DataManager.get_number(GameStateScript.DRIFT_TABLE, "audit_schedule/cadence_days", 7.0))
		var limit: float = DataManager.get_number(GameStateScript.DRIFT_TABLE, "compliance_fine/aud1t_tire_limit_kpa", 6.9)
		var bias: float = DataManager.get_number(GameStateScript.DRIFT_TABLE, "compliance_fine/aud1t_gauge_bias_kpa", 0.0)
		for id: String in gs.unit_ids():
			gs.get_sensor(id).error = 0.0
			gs.get_sensor(id).cal_due_day = 4 * cadence
		if calibrated:
			gs.quest_state[GAUGE_QUEST] = { "accepted": 1, "done": 3 }
		for n: int in [1, 2]:
			GameClock.elapsed_days = float(n * cadence - 1)
			gs.get_sensor(gs.TIRE_ID).error = limit + bias * 0.5
			gs.get_sensor(gs.TIRE_ID).cal_due_day = 4 * cadence
			gs._run_audit(n * cadence)
		out = (gs.audit_log[-1] as Dictionary).duplicate(true)
	GameClock.elapsed_days = saved
	gs.free()
	return out


func test_both_quests_ship_with_their_lines() -> String:
	for id: String in [FLARE, GAUGE_QUEST]:
		var quest: Dictionary = _shipped(id)
		if quest.is_empty() or QuestEngine.data_problem(quest) != "":
			return "%s must ship without a data problem: %s" % [id, QuestEngine.data_problem(quest)]
		if quest["kind"] != "story" or quest["scope"] != "farm":
			return "%s is a farm story quest." % id
		for key: String in ["offer_line"]:
			if QuestEngine.phone_line(str(quest[key])) == str(quest[key]):
				return "%s: %s must be a line in the dialogue data." % [id, key]
		if QuestEngine.phone_line(str(quest["rewards"]["phone"])) == str(quest["rewards"]["phone"]):
			return "%s needs its done line." % id
	if _shipped(FLARE)["gates"].get("band") != "Provisional" or _shipped(GAUGE_QUEST)["gates"].get("band") != "Trusted":
		return "The flare quest is a Provisional beat and AUD-1T's gauge a Trusted one."
	if QuestEngine.giver_name(_shipped(GAUGE_QUEST)) != "AUD-1T":
		return "AUD-1T's phone name is AUD-1T."
	if QuestEngine.phone_line("npcs/aud1t/quests/aud1t_gauge_offer").find("calibrat") < 0:
		return "AUD-1T's chime asks to be calibrated."
	return ""


func test_first_flare_start_counts_and_posts_the_green_sky_line() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var first: int = int(DataManager.get_number(GameStateScript.DRIFT_TABLE, "flares/first_day", 10.0))
		var period: int = int(DataManager.get_number(GameStateScript.DRIFT_TABLE, "flares/period_days", 7.0))
		_flare_begins(gs, first)
		if gs.action_count(GameStateScript.FLARE_NIGHT_COUNT, HOST) != 1:
			return "The first flare night counts once for the host."
		if _lines(gs, GameStateScript.FIRST_FLARE_LINE) != 1:
			return "The first flare night posts the green sky line: %s" % [gs.phone_log]
		_flare_begins(gs, first + period)
		if gs.action_count(GameStateScript.FLARE_NIGHT_COUNT, HOST) != 2 or _lines(gs, GameStateScript.FIRST_FLARE_LINE) != 1:
			return "A later flare counts but does not repeat the first-night line."
		# Not a flare day: nothing.
		GameClock.elapsed_days = GameClock.elapsed_at_hour(first + 1, 21.0)
		gs._note_flare_start(0.01)
		if gs.action_count(GameStateScript.FLARE_NIGHT_COUNT, HOST) != 2:
			return "A night with no flare counts nothing."
		return "")


func test_flare_quest_offers_after_a_flare_and_is_done_by_a_kestrel_purchase() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.update_quests()
		if gs.quest_state.has(FLARE):
			return "Not offered before a flare night."
		var day: int = int(DataManager.get_number(GameStateScript.DRIFT_TABLE, "flares/first_day", 10.0))
		_flare_begins(gs, day)
		gs.update_quests()
		if not gs.quest_state.has(FLARE) or _lines(gs, "KESTREL: New quest, First Flare Night.") != 1:
			return "Offered once a flare night began, in Kestrel's voice: %s" % [gs.phone_log]
		GameClock.elapsed_days = gs._flare_start(day) + 0.01
		if not gs.kestrel_present():
			return "Test set-up: Kestrel is at the dome."
		gs.credits = 100000
		gs.tier1_unlocked = true
		# Open Tier 2 the way test_kestrel does: an OIRM account from a bought standard.
		gs.crystal_ore = 100
		for id: String in gs.sensors:
			gs.get_sensor(id).max_error = INF
		gs.buy_standard("field_meter_dc")
		gs.oirm_calibrate("field_meter_dc", GameClock.get_day_index())
		gs.send_to_oirm("field_meter_dc")
		gs.at_oirm.clear()
		var standard: String = "multi_source_calibrator"
		var reply: String = gs.buy_from_kestrel(standard, HOST)
		if reply != "" or gs.action_count(GameStateScript.FLARE_BUY_COUNT, HOST) != 1:
			return "A purchase from Kestrel counts under its own source id: '%s'" % reply
		gs.update_quests([], false)
		if not QuestEngine.is_done(gs, FLARE) or QuestEngine.points_of(gs, HOST) != 1:
			return "The purchase finishes the quest for 1 quest point."
		if _lines(gs, "KESTREL: " + QuestEngine.phone_line("npcs/kestrel/quests/first_flare_night_done")) != 1:
			return "Kestrel says the done line once."
		return "")


func test_flare_quest_waits_for_a_purchase_it_does_not_take_a_visit() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_flare_begins(gs, 10)
		gs.update_quests()
		gs.update_quests([], false)
		return "" if not QuestEngine.is_done(gs, FLARE) else "A flare night alone must not finish it.")


func test_aud1t_bias_follows_the_quest_state_only() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var configured: float = DataManager.get_number(GameStateScript.DRIFT_TABLE, "compliance_fine/aud1t_gauge_bias_kpa", 0.0)
		if configured <= 0.0:
			return "The config needs a positive aud1t_gauge_bias_kpa."
		if gs.aud1t_gauge_calibrated() or not is_equal_approx(gs.aud1t_gauge_bias_kpa(), configured):
			return "Uncalibrated AUD-1T carries the configured bias."
		gs.quest_state[GAUGE_QUEST] = { "accepted": 1, "done": 3 }
		if not gs.aud1t_gauge_calibrated() or gs.aud1t_gauge_bias_kpa() != 0.0:
			return "A done quest means no bias, from quest_state alone."
		return "")


func test_tire_fine_with_and_without_the_bias() -> String:
	var limit: float = DataManager.get_number(GameStateScript.DRIFT_TABLE, "compliance_fine/aud1t_tire_limit_kpa", 6.9)
	var bias: float = DataManager.get_number(GameStateScript.DRIFT_TABLE, "compliance_fine/aud1t_gauge_bias_kpa", 0.0)
	var error: float = limit + bias * 0.5  # past the limit when true, inside it when read with the bias
	var calibrated: Dictionary = AuditEngine.tire_check(error, 0.0)
	var uncalibrated: Dictionary = AuditEngine.tire_check(error, bias)
	if not calibrated["violation"] or calibrated["fine"] <= 0:
		return "A calibrated AUD-1T fines the true error: %s" % calibrated
	if uncalibrated["violation"] or uncalibrated["fine"] != 0:
		return "The biased AUD-1T lets the same error pass: %s" % uncalibrated
	if absf(uncalibrated["offset_kpa"]) >= absf(calibrated["offset_kpa"]):
		return "The biased offset reads nearer the set point: %s vs %s" % [uncalibrated, calibrated]
	if absf(AuditEngine.tire_check(-error, bias)["offset_kpa"]) >= absf(AuditEngine.tire_check(-error, 0.0)["offset_kpa"]):
		return "A gauge reading low is biased toward the set point too."
	if not is_zero_approx(AuditEngine.tire_check(bias * 0.5, bias)["offset_kpa"]):
		return "A small error under the bias reads as at the set point."
	return ""


func test_gauge_quest_is_a_trusted_beat_with_its_own_job() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.credibility = 10
		gs.update_quests()
		if gs.quest_state.has(GAUGE_QUEST) or not gs.quest_job(GAUGE_QUEST).is_empty():
			return "Not offered below Trusted."
		gs.credibility = 40
		gs.update_quests()
		if gs.quest_state.has(GAUGE_QUEST):
			return "AUD-1T asks only once the farm has been audited twice."
		gs.audit_log.append({})
		gs.audit_log.append({})
		gs.update_quests()
		var job: Dictionary = gs.quest_job(GAUGE_QUEST)
		if job.is_empty() or job.get("customer") != "AUD-1T" or job.get("discipline") != "pressure":
			return "AUD-1T's job is handed out at Trusted: %s" % [job]
		if _lines(gs, "AUD-1T: New quest, AUD-1T's Gauge.") != 1:
			return "AUD-1T asks in its own voice: %s" % [gs.phone_log]
		for board: Dictionary in gs.job_board:
			if board.has("quest"):
				return "A quest's job is never on the board."
		if gs.aud1t_gauge_calibrated():
			return "Still uncalibrated while the job is open."
		_own_gauge(gs)
		var result: Dictionary = gs.complete_job(str(job["job_id"]))
		if not result.get("ok", false):
			return "The bench does AUD-1T's job: %s" % [result]
		gs.update_quests([], false)
		if not gs.aud1t_gauge_calibrated() or gs.aud1t_gauge_bias_kpa() != 0.0:
			return "Delivering the job calibrates AUD-1T."
		if _lines(gs, "AUD-1T: " + QuestEngine.phone_line("npcs/aud1t/quests/aud1t_gauge_done")) != 1:
			return "AUD-1T chimes its done line once: %s" % [gs.phone_log]
		return "")


func test_a_guest_does_not_count_the_flare_night() -> String:
	return _run(func(gs: GameStateScript) -> String:
		FarmCommands.guest = true
		var day: int = int(DataManager.get_number(GameStateScript.DRIFT_TABLE, "flares/first_day", 10.0))
		_flare_begins(gs, day)
		FarmCommands.guest = false
		if gs.action_count(GameStateScript.FLARE_NIGHT_COUNT, HOST) != 0 or gs._flare_nights_counted() != 0:
			return "A guest counts nothing locally: the host's count is the farm's."
		if _lines(gs, "Solar flare tonight.") != 1:
			return "A guest still gets the flare notice: %s" % [gs.phone_log]
		return "")


func test_first_experienced_flare_gets_the_green_sky_on_any_day() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var first: int = int(DataManager.get_number(GameStateScript.DRIFT_TABLE, "flares/first_day", 10.0))
		var period: int = int(DataManager.get_number(GameStateScript.DRIFT_TABLE, "flares/period_days", 7.0))
		# Slept past day 10's flare (or loaded a save past it): the next flare is the first seen.
		_flare_begins(gs, first + period)
		if _lines(gs, GameStateScript.FIRST_FLARE_LINE) != 1:
			return "The first flare the farm experiences posts the green sky line: %s" % [gs.phone_log]
		_flare_begins(gs, first + 2 * period)
		if _lines(gs, GameStateScript.FIRST_FLARE_LINE) != 1 or _lines(gs, "Solar flare tonight.") != 2:
			return "Later flares post the plain notice once each."
		return "")


func test_second_players_purchase_finishes_the_farm_quest() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var day: int = int(DataManager.get_number(GameStateScript.DRIFT_TABLE, "flares/first_day", 10.0))
		_flare_begins(gs, day)
		gs.update_quests()
		var problem: String = _stock_for_kestrel(gs, day)
		if problem != "":
			return problem
		var reply: String = gs.buy_from_kestrel("multi_source_calibrator", "player_2")
		if reply != "" or gs.action_count(GameStateScript.FLARE_BUY_COUNT, "player_2") != 1:
			return "The second player's purchase counts for that player: '%s'" % reply
		gs.update_quests([], false)
		if not QuestEngine.is_done(gs, FLARE):
			return "A farm quest is finished by any player's purchase."
		return "")


func test_a_purchase_before_the_offer_still_counts() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var day: int = int(DataManager.get_number(GameStateScript.DRIFT_TABLE, "flares/first_day", 10.0))
		_flare_begins(gs, day)
		var problem: String = _stock_for_kestrel(gs, day)
		if problem != "":
			return problem
		var reply: String = gs.buy_from_kestrel("multi_source_calibrator", HOST)
		if reply != "" or gs.quest_state.has(FLARE):
			return "Bought before any update_quests offered the quest: '%s'" % reply
		gs.update_quests()
		if not gs.quest_state.has(FLARE):
			return "Offered after the flare night."
		gs.update_quests([], false)
		if not QuestEngine.is_done(gs, FLARE):
			return "The step is ever: the earlier purchase finishes it."
		return "")


func test_audit_fine_differs_by_the_gauge_bias() -> String:
	var uncalibrated: Dictionary = _tire_audit(false)
	var calibrated: Dictionary = _tire_audit(true)
	if uncalibrated.is_empty() or calibrated.is_empty():
		return "Test set-up: could not buy the WD-1 or run the audits."
	var before: Dictionary = uncalibrated.get("tire_check", {})
	var after: Dictionary = calibrated.get("tire_check", {})
	if before.is_empty() or after.is_empty():
		return "The audit checks the tires: %s / %s" % [before, after]
	if before["violation"] or not after["violation"] or int(after["fine"]) <= 0:
		return "Uncalibrated AUD-1T lets the error pass, calibrated fines it: %s / %s" % [before, after]
	if int(calibrated["total_fine"]) <= int(uncalibrated["total_fine"]):
		return "The audit's total fine is larger once calibrated: %s vs %s" % [uncalibrated["total_fine"], calibrated["total_fine"]]
	return ""


func test_gauge_quest_again_line_resolves() -> String:
	var line: String = str(_shipped(GAUGE_QUEST)["job_again_line"])
	if QuestEngine.phone_line(line) == line:
		return "job_again_line %s must be a line in the dialogue data." % line
	return ""
