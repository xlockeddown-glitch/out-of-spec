extends RefCounted
## Milestone 5: the robots' CALIBRATE card, u_robot and the recall of what a bad
## robot calibrated.

const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const JobsTest: GDScript = preload("res://tests/test_robot_jobs.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const ROBOT: String = "TR-1"
const GRIP: String = "robot_grip_torque@TR-1"
const ENCODER: String = "robot_joint_encoder@TR-1"
const TARGET: String = "rover_tire_pressure"
const OTHER: String = "rover_steering_encoder"


## The robot job fixture with an exact robot and the CALIBRATE skills.
func _run(body: Callable) -> String:
	return JobsTest.new()._run(func(gs: GameStateScript) -> String:
		for id: String in gs.robot_sensor_ids(ROBOT):
			gs.get_sensor(id).error = 0.0
		gs.player_skill_xp[gs.local_player_id] = { "robotics": gs.xp_for_level(15), "calibration": gs.xp_for_level(10) }
		for id: String in gs.unit_ids():
			gs.get_sensor(id).cal_due_day = 1000
		return body.call(gs))


func _tick(gs: GameStateScript, elapsed: float) -> void:
	GameClock.elapsed_days = elapsed
	gs._run_robot_cards()


func test_gates() -> String:
	return _run(_check_gates)


func _check_gates(gs: GameStateScript) -> String:
	if gs.add_robot_calibrate_card(ROBOT, gs.PUMP_METER_ID) != gs.PUMP_METER_BENCH_REFUSAL \
			or gs.PUMP_METER_ID in gs.robot_calibrate_targets(ROBOT) or not gs.robot_cards(ROBOT).is_empty():
		return "The pump meter needs a person at the pump."
	if gs.add_robot_calibrate_card(ROBOT, ENCODER) == "" or ENCODER in gs.robot_calibrate_targets(ROBOT):
		return "A robot never calibrates itself."
	if gs.add_robot_calibrate_card(ROBOT, "reference_gauge") == "" or gs.add_robot_calibrate_card(ROBOT, "nothing") == "":
		return "Only units are targets."
	if gs.add_robot_calibrate_card(ROBOT, TARGET, "soil") == "" or gs.add_robot_card(ROBOT, "due") == "":
		return "Each job has its own triggers."
	if gs.robot_calibrate_targets(ROBOT).is_empty():
		return "There must be something to calibrate."
	gs.player_skill_xp[gs.local_player_id]["robotics"] = gs.xp_for_level(15) - 1
	if not gs.add_robot_calibrate_card(ROBOT, TARGET).contains("Robotics level 15"):
		return "It needs Robotics 15: %s %d" % [gs.robot_job_gate(gs.JOB_CALIBRATE), gs.skill_level("robotics")]
	gs.player_skill_xp[gs.local_player_id]["robotics"] = gs.xp_for_level(15)
	gs.player_skill_xp[gs.local_player_id]["calibration"] = gs.xp_for_level(10) - 1
	if not gs.add_robot_calibrate_card(ROBOT, TARGET).contains("Calibration level 10"):
		return "It needs Calibration 10."
	gs.player_skill_xp[gs.local_player_id]["calibration"] = gs.xp_for_level(10)
	var sensor: DriftingSensor = gs.get_sensor(TARGET)
	var mpe: float = sensor.mpe
	sensor.mpe = float(gs.calibration_budget(TARGET)["u_res"])
	if not gs.add_robot_calibrate_card(ROBOT, TARGET).contains("needs at least 4:1"):
		return "It needs 4:1 with the robot's term."
	# Every unit in service is either offered or listed with its reason.
	var gaps: Dictionary = gs.robot_calibrate_gaps(ROBOT)
	var listed: Array = gs.robot_calibrate_targets(ROBOT)
	for reason: String in gaps:
		listed = listed + gaps[reason]
		if TARGET in gaps[reason] and not reason.contains("needs at least 4:1"):
			return "Wrong reason: %s" % gaps
	listed.sort()
	var units: Array = gs.bench_unit_ids()
	units.sort()
	if listed != units or not gaps.get("A robot never calibrates itself.", []).has(ENCODER):
		return "Each unit once, with its reason: %s" % gaps
	sensor.mpe = mpe
	gs.set_rover_uplink("rover_1", false)
	if gs.add_robot_calibrate_card(ROBOT, TARGET) == "":
		return "No line of sight, no card."
	gs.set_rover_uplink("rover_1", true)
	if gs.add_robot_calibrate_card(ROBOT, TARGET) != "" or gs.add_robot_calibrate_card(ROBOT, OTHER) != "" \
			or gs.add_robot_calibrate_card(ROBOT, OTHER) == "":
		return "Two slots, two cards."
	if not gs.robot_card_text(gs.robot_cards(ROBOT)[0]).begins_with("CALIBRATE "):
		return "The card must say its job."
	var data: Dictionary = gs.farm_to_dict()
	if gs.farm_dict_problem(data) != "":
		return "The card must save: %s" % gs.farm_dict_problem(data)
	data["robots"][ROBOT]["cards"][0].erase("target")
	return "" if gs.farm_dict_problem(data) != "" else "A card with no target must be refused."


func test_one_calibrate_card_per_target_even_with_a_free_slot() -> String:
	return _run(func(gs: GameStateScript) -> String:
		if gs.add_robot_calibrate_card(ROBOT, TARGET) != "" or gs.set_robot_card_signing(ROBOT, 0, "ask") != "":
			return "Could not put the first card on ask."
		if gs.add_robot_calibrate_card(ROBOT, TARGET, "amber") == "" or gs.robot_cards(ROBOT).size() != 1:
			return "A second trigger added a second card for the same unit."
		return gs.add_robot_calibrate_card(ROBOT, OTHER))


func test_old_card_buttons_cannot_change_the_next_card() -> String:
	return _run(func(gs: GameStateScript) -> String:
		if gs.add_robot_calibrate_card(ROBOT, TARGET) != "" or gs.add_robot_calibrate_card(ROBOT, OTHER) != "":
			return "Could not set up both cards."
		var first: String = gs.robot_card_kind(gs.robot_cards(ROBOT)[0])
		var second: String = gs.robot_card_kind(gs.robot_cards(ROBOT)[1])
		var commands: Node = CommandsScript.new()
		commands.state = gs
		var who: String = gs.local_player_id
		var removed: String = commands.execute(who, &"remove_robot_card", [ROBOT, 0, first])
		var kept: Array = gs.robot_cards(ROBOT).duplicate(true)
		var signing: String = commands.execute(who, &"set_robot_card_signing", [ROBOT, 0, "ask", first])
		var remove: String = commands.execute(who, &"remove_robot_card", [ROBOT, 0, first])
		var unchanged: bool = kept == gs.robot_cards(ROBOT)
		var fresh: String = commands.execute(who, &"set_robot_card_signing", [ROBOT, 0, "ask", second])
		commands.free()
		if removed != "" or kept.size() != 1 or kept[0].target != OTHER or signing == "" or remove == "" or not unchanged:
			return "A stale sign or remove reached the next card."
		return "" if fresh == "" and gs.robot_cards(ROBOT)[0].get("ask", false) else "The new row could not set signing.")


func test_due_card() -> String:
	return _run(_check_due)


func _check_due(gs: GameStateScript) -> String:
	gs.add_robot_calibrate_card(ROBOT, TARGET)
	var sensor: DriftingSensor = gs.get_sensor(TARGET)
	sensor.cal_due_day = GameClock.get_day_index() + 2
	var count: int = gs.cal_log.size()
	_tick(gs, 7.01)
	if gs.cal_log.size() != count:
		return "It waits until a day before."
	var human: Dictionary = gs.calibration_budget(TARGET)
	var robotic: Dictionary = gs.calibration_budget(TARGET, "", true)
	if absf(robotic["u_robot"] - 0.1 * sensor.mpe / sqrt(3.0)) > 1e-6 or robotic["tur"] >= human["tur"] or human["u_robot"] != 0.0:
		return "A robot's work has a lower TUR."
	# 2 MPE off: 0.2 MPE of the unit's goes in, whatever its interlock says.
	gs.get_sensor(GRIP).error = -8.0
	gs.set_interlock_override(ROBOT, true)
	sensor.error = 0.0
	sensor.cal_due_day = GameClock.get_day_index() + 1
	gs.get_sensor(sensor.calibrated_by).error = 0.0
	var xp: int = gs.skill_xp("calibration")
	var robotics: int = gs.skill_xp("robotics")
	var now: float = GameClock.elapsed_days
	_tick(gs, now + 0.01)
	if gs.cal_log.size() != count + 1 or GameClock.elapsed_days != now + 0.01:
		return "It must run once, with no bench time: %s" % [gs.phone_log.slice(-2)]
	var record: Dictionary = gs.cal_log.back()
	if record["performed_by"] != ROBOT or record["programmed_by"] != gs.local_player_id or not record["traceable"] \
			or absf(record["tur"] - robotic["tur"]) > 1e-6:
		return "The record must be the robot's: %s" % [record]
	if absf(record["as_found"] - 0.2 * sensor.mpe) > 1e-4:
		return "The robot's error must go into the reading: %s" % record["as_found"]
	if gs.skill_xp("calibration") != xp or gs.skill_xp("robotics") != robotics + int(DataManager.get_record(&"skills", "robot_job", "xp_sources")["xp"]) or gs.player_skill_xp.has(ROBOT):
		return "It earns the robot_job XP alone."
	if gs.get_sensor(ENCODER).error == 0.0:
		return "It wears the joint encoder."
	_tick(gs, now + 0.02)
	return "" if gs.cal_log.size() == count + 1 else "Once a day is enough."


func test_amber_projection() -> String:
	var ratio: float = DataManager.get_number(DriftingSensor.CONFIG_TABLE, "guardband/green/max_error_ratio_inclusive", 0.0)
	if ratio != 0.8:
		return "The green edge should be 0.8 MPE."
	var record: Dictionary = { "day": 3, "as_left": 7.0 }
	if GameStateScript.record_reaches_guard_band(record, 3, 2.0, 10.0, ratio):
		return "A record inside the guard band is not amber."
	record["as_left"] = -8.0
	if not GameStateScript.record_reaches_guard_band(record, 3, 2.0, 10.0, ratio):
		return "The guard-band edge itself is amber."
	record["as_left"] = -7.0
	if not GameStateScript.record_reaches_guard_band(record, 4, 2.0, 10.0, ratio):
		return "Daily drift pushes the negative record past the guard-band edge."
	record["as_left"] = 0.0
	if not GameStateScript.record_reaches_guard_band(record, 7, 2.0, 10.0, ratio):
		return "A zero record takes the magnitude of projected drift."
	return "" if GameStateScript.record_reaches_guard_band({}, 3, 2.0, 10.0, ratio) else "An unknown record calls for a check."


func test_amber_card() -> String:
	return _run(_check_amber)


func _check_amber(gs: GameStateScript) -> String:
	var sensor: DriftingSensor = gs.get_sensor(TARGET)
	var edge: float = sensor.acceptance_ratio * sensor.mpe
	var problem: String = gs.add_robot_calibrate_card(ROBOT, TARGET, "amber")
	if problem != "":
		return problem
	var card: Dictionary = gs.robot_cards(ROBOT)[0]
	if gs.robot_card_text(card) != "CALIBRATE Rover Tire Gauge when its record nears the guard band":
		return "Wrong amber card label: %s" % gs.robot_card_text(card)
	if not gs._card_is_due(ROBOT, card):
		return "A new amber card can check a unit with no record immediately."
	gs.get_sensor(sensor.calibrated_by).error = 0.0
	gs.calibrate(TARGET)
	var record: Dictionary = gs.last_cal_records[TARGET]
	record["as_left"] = edge - sensor.daily_drift_rate / 2.0
	sensor.error = (edge + sensor.mpe) / 2.0
	var count: int = gs.cal_log.size()
	_tick(gs, 7.3)
	if gs.cal_log.size() != count:
		return "Hidden amber error alone must not run the card."
	sensor.error = 0.0
	_tick(gs, 8.3)
	if gs.cal_log.size() != count + 1 or gs.last_cal_records[TARGET]["performed_by"] != ROBOT:
		return "The card should run once the record projects amber."
	gs.last_cal_records[TARGET]["as_left"] = edge
	_tick(gs, 8.4)
	if gs.cal_log.size() != count + 1:
		return "A still-amber record must wait until the next card day."
	_tick(gs, 9.3)
	return "" if gs.cal_log.size() == count + 2 else "An amber card is eligible again on the next day."


func test_amber_guest_and_save() -> String:
	return _run(_check_amber_guest_and_save)


func _check_amber_guest_and_save(gs: GameStateScript) -> String:
	var problem: String = gs.add_robot_calibrate_card(ROBOT, OTHER, "due")
	if problem != "":
		return problem
	problem = _check_card_save(gs)
	if problem != "":
		return problem
	var guest_id: String = "player_2"
	gs.player_skill_xp[guest_id] = gs.player_skill_xp[gs.local_player_id].duplicate()
	var commands: Node = CommandsScript.new()
	commands.state = gs
	var answer: Variant = commands.execute(guest_id, &"add_robot_calibrate_card", [ROBOT, TARGET, "amber", 6, 1])
	commands.free()
	if answer != "":
		return "The host refused the guest's amber card: %s" % str(answer)
	var card: Dictionary = gs.robot_cards(ROBOT).back()
	if not GameStateScript._is_card(card) or card["added_by"] != guest_id or card["trigger"] != "amber":
		return "The host must keep the guest and amber trigger on the card."
	return _check_card_save(gs)


func _check_card_save(gs: GameStateScript) -> String:
	var cards: Array = gs.robot_cards(ROBOT).duplicate(true)
	var result: Dictionary = SaveGame.from_bytes(SaveGame.to_bytes({
		"farm": gs.farm_to_dict(), "clock": { "elapsed_days": GameClock.elapsed_days },
	}), "robot cards")
	if not result.has("data"):
		return str(result.get("problem", "The card save could not be read."))
	var loaded: GameStateScript = GameStateScript.new()
	loaded.build_registry()
	var problem: String = loaded.farm_from_dict(result["data"]["farm"])
	if problem == "" and loaded.robot_cards(ROBOT) != cards:
		problem = "The robot cards changed after loading."
	loaded.free()
	return problem


func test_amber_protocol() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "Amber cards require co-op protocol %d." % ProtocolPin.EXPECTED


func test_refusals_are_reported_once() -> String:
	return _run(_check_refusals)


func _check_refusals(gs: GameStateScript) -> String:
	gs.add_robot_calibrate_card(ROBOT, TARGET, "clock", 12)
	var standard: String = gs.get_sensor(TARGET).calibrated_by
	gs.get_sensor(standard).cal_due_day = 1
	var count: int = gs.cal_log.size()
	var credibility: int = gs.credibility
	var posts: int = gs.phone_log.size()
	_tick(gs, 7.26)
	_tick(gs, 7.3)
	if gs.cal_log.size() != count or gs.credibility != credibility or gs.phone_log.size() != posts + 1 \
			or not str(gs.phone_log.back()).contains("overdue"):
		return "An overdue standard is refused, and said once: %s" % [gs.phone_log.slice(posts)]
	gs.get_sensor(standard).cal_due_day = 1000
	_tick(gs, 8.26)
	if gs.cal_log.size() != count + 1:
		return "The next day it tries again."
	# Redoing it the next day runs, but earns no XP.
	gs.robots[ROBOT]["cards"][0]["every_days"] = 1
	var robotics: int = gs.skill_xp("robotics")
	_tick(gs, 9.26)
	if gs.cal_log.size() != count + 2:
		return "A daily card runs daily: %s" % [gs.phone_log.slice(-2)]
	return "" if gs.skill_xp("robotics") == robotics else "A repeat can't be farmed for XP."


func test_recall() -> String:
	return _run(_check_recall)


func _check_recall(gs: GameStateScript) -> String:
	for id: String in [TARGET, OTHER]:
		gs.calibrate(id, "", true, 0.0, ROBOT)
	gs.calibrate(OTHER)  # redone by hand
	gs.get_sensor(ENCODER).error = 0.0
	gs.calibrate(ENCODER)
	if not gs.suspect_units.is_empty():
		return "A passing sensor recalls nothing."
	gs.get_sensor(GRIP).error = 6.0
	gs.calibrate(GRIP)
	if gs.suspect_units.keys() != [TARGET]:
		return "Only the one not redone is suspect now: %s" % gs.suspect_units
	var flagged: int = gs.cal_log.filter(func(r: Dictionary) -> bool: return r["suspect"]).size()
	var said: String = str(gs.phone_log.back())
	if flagged != 2 or not said.contains("was reading too far off, so 2 calibrations ") or not said.contains(" are suspect: ") or not said.ends_with(". Calibrate %s again before the next audit." % gs.instrument_name(TARGET)):
		return "Both records are flagged, %d were: %s" % [flagged, said]
	gs.calibrate(TARGET)
	if not gs.suspect_units.is_empty():
		return "Redone, it is good again."
	# Since the last good one: the first two must not be found again.
	gs.calibrate(TARGET, "", true, 0.0, ROBOT)
	gs.get_sensor(GRIP).error = 0.0
	gs.calibrate(GRIP)
	gs.get_sensor(GRIP).error = 6.0
	gs.calibrate(GRIP)
	return "" if gs.suspect_units.is_empty() else "Work before the last good calibration stands."


## Rows an old or damaged save could hold: no instrument, then no day.
func _append_partial_rows(gs: GameStateScript, whole: Dictionary) -> void:
	for key: String in ["day", "instrument_id"]:
		var partial: Dictionary = whole.duplicate()
		partial.erase(key)
		partial["suspect"] = false
		gs.cal_log.append(partial)


func test_recall_skips_partial_rows() -> String:
	return _run(_check_recall_partial)


func _check_recall_partial(gs: GameStateScript) -> String:
	var whole: Dictionary = gs.calibrate(TARGET, "", true, 0.0, ROBOT)
	_append_partial_rows(gs, whole)
	gs.get_sensor(GRIP).error = 6.0
	gs.calibrate(GRIP)
	if not whole["suspect"] or not gs.suspect_units.has(TARGET):
		return "The whole record behind the partial ones must be recalled."
	for row: Dictionary in gs.cal_log:
		if not row.has("day") and row.get("suspect", false):
			return "A row with no day must not be marked suspect: %s" % [row]
	var said: String = str(gs.phone_log.back())
	return "" if said.contains("was reading too far off, so 1 calibration ") and said.contains(" is suspect: ") and said.ends_with(". Calibrate it again before the next audit.") \
		else "Only the whole record counts, and it is one: %s" % said


func test_suspect_list_skips_partial_rows() -> String:
	return _run(_check_suspect_list_partial)


func _check_suspect_list_partial(gs: GameStateScript) -> String:
	var whole: Dictionary = gs.calibrate(TARGET, "", true, 0.0, ROBOT)
	_append_partial_rows(gs, whole)
	var names: Variant = gs._robot_suspect_cals_since_good(ROBOT, GRIP)
	if not names is PackedStringArray or names.size() != 1:
		return "Only the whole record must be listed: %s" % [names]
	return ""


## A partial row of the failed sensor itself is not its last good calibration.
func test_partial_sensor_row_does_not_end_the_recall_scan() -> String:
	return _run(_check_partial_sensor_row)


func _check_partial_sensor_row(gs: GameStateScript) -> String:
	var whole: Dictionary = gs.calibrate(TARGET, "", true, 0.0, ROBOT)
	var partial: Dictionary = whole.duplicate()
	partial["instrument_id"] = GRIP
	partial["result"] = CalUncertainty.PASS
	partial.erase("day")
	gs.cal_log.append(partial)
	var names: PackedStringArray = gs._robot_suspect_cals_since_good(ROBOT, GRIP)
	if names.size() != 1:
		return "The list must reach past the partial sensor row: %s" % [names]
	gs.get_sensor(GRIP).error = 6.0
	gs.calibrate(GRIP)
	return "" if whole["suspect"] and gs.suspect_units.has(TARGET) else "The recall must reach past the partial sensor row."


func test_amber_projection_uses_the_unit_grade() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var tire: DriftingSensor = gs.get_sensor(TARGET)
		var card: Dictionary = {"trigger": "amber", "hour": 0, "last_day": -1, "target": TARGET}
		var edge: float = tire.acceptance_ratio * tire.mpe
		gs.last_cal_records[TARGET] = {"as_left": edge - tire.daily_drift_rate * 0.92, "day": GameClock.get_day_index() - 1}
		if not gs._card_triggered(ROBOT, card):
			return "The base rate should take this record over the edge."
		tire.settle_grade(98, gs.local_player_id, "Bean")
		return "The robot projected too much drift." if gs._card_triggered(ROBOT, card) else "")
