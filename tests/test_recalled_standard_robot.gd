extends RefCounted
## Slice 169: recalled standards and robot bench calibration.
## Verifies how hand work and robot cards treat a recalled standard, what a recall
## flags afterwards (only records whose result flips, only inside the certificate
## window, cascading through a standard, and the robot-sensor recall), the audit
## fine and the way back, and that a guest's card is attributed to the guest.
## Expected values come from the production code, not from magic numbers.

const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const JobsTest: GDScript = preload("res://tests/test_robot_jobs.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ROBOT: String = "TR-1"
const GRIP: String = "robot_grip_torque@TR-1"
const TARGET: String = "rover_tire_pressure"
const OTHER: String = "rover_steering_encoder"
const STD: String = "reference_gauge"  # TARGET's standard, itself calibrated against PARENT
const PARENT: String = "pressure_controller"
const DRIFT: StringName = &"sensor_drift_config"


## The robot job fixture (it saves and restores GameClock.elapsed_days) with an exact
## robot, the CALIBRATE skills and nothing due.
func _run(body: Callable) -> String:
	return JobsTest.new()._run(func(gs: GameStateScript) -> String:
		for id: String in gs.robot_sensor_ids(ROBOT):
			gs.get_sensor(id).error = 0.0
		gs.player_skill_xp[gs.local_player_id] = { "robotics": gs.xp_for_level(15), "calibration": gs.xp_for_level(10) }
		for id: String in gs.unit_ids():
			gs.get_sensor(id).cal_due_day = 1000
		gs.audit_grace_used = true
		return body.call(gs))


func _tick(gs: GameStateScript, elapsed: float) -> void:
	GameClock.elapsed_days = elapsed
	gs._run_robot_cards()


func _robot_errors(gs: GameStateScript) -> Dictionary:
	var errors: Dictionary = {}
	for id: String in gs.robot_sensor_ids(ROBOT):
		errors[id] = gs.get_sensor(id).error
	return errors


func _lines_by_id(report: Dictionary) -> Dictionary:
	var lines: Dictionary = {}
	for line: Dictionary in report["lines"]:
		lines[line["instrument_id"]] = line
	return lines


## A unit error whose record still passes by itself but flips once the standard's
## error (at its clamp) is carried into it: half that carried error under the limit.
func _near_limit(gs: GameStateScript, std: DriftingSensor, by_robot: bool) -> float:
	var limit: float = float(gs.calibration_budget(TARGET, "", by_robot)["acceptance_limit"])
	return limit - std.max_error * gs.get_sensor(TARGET).standard_sensitivity * 0.5


## Drifts the standard out of tolerance and has OIRM find it, as in play. The
## standard's error setter clamps, so the error that OIRM sees is max_error.
func _oirm_finds_out_of_tolerance(gs: GameStateScript, std_id: String) -> String:
	var std: DriftingSensor = gs.get_sensor(std_id)
	std.error = std.mpe * 10.0
	if not is_equal_approx(std.error, std.max_error) or std.max_error >= std.mpe * 10.0:
		return "The standard's error must clamp to max_error %s, got %s." % [std.max_error, std.error]
	if std.max_error <= std.mpe:
		return "Setup: the clamped error must still be out of tolerance (max %s, MPE %s)." % [std.max_error, std.mpe]
	var cert: Dictionary = gs.oirm_calibrate(std_id, GameClock.get_day_index())
	if cert["as_found_in_tolerance"]:
		return "Setup: OIRM must find the standard out of tolerance: %s" % [cert]
	return ""


## The one production route to a recalled standard: the pressure controller is found out of
## tolerance at OIRM, which recalls the reference gauge's calibration made against it, so the
## reference gauge itself is suspect; the tire gauge's records made with the reference gauge follow.
## Fills `out` with before / middle / after (tire gauge, reference gauge, tire gauge).
func _recall_std(gs: GameStateScript, out: Dictionary) -> String:
	var today: int = GameClock.get_day_index()
	for id: String in [STD, PARENT, TARGET]:
		gs.get_sensor(id).max_error = INF
	if not gs.owned_standards.has(STD):
		return "Setup: the fixture must own the reference gauge."
	gs.owned_standards[PARENT] = today
	gs.oirm_calibrate(PARENT, today)
	var std: DriftingSensor = gs.get_sensor(STD)
	var unit: DriftingSensor = gs.get_sensor(TARGET)
	unit.cal_due_day = 1000
	var before: Dictionary = gs.calibrate(TARGET)
	gs.get_sensor(PARENT).error = std.mpe * 40.0
	std.error = std.mpe * 40.0
	var middle: Dictionary = gs.calibrate(STD)
	unit.error = std.error * unit.standard_sensitivity
	var after: Dictionary = gs.calibrate(TARGET)
	for record: Dictionary in [before, middle, after]:
		if record.get("refused", false) or not record.get("traceable", false):
			return "Setup: a calibration was refused or untraceable: %s" % [record]
	gs.oirm_calibrate(PARENT, today)
	out["before"] = before
	out["middle"] = middle
	out["after"] = after
	if gs.standard_problem(STD) != "suspect":
		return "Setup: the recall must make the reference gauge suspect, got '%s'." % gs.standard_problem(STD)
	return ""


## Hand work calibrates untraceably with a recalled standard (no due day, no XP);
## a robot card refuses it, says so once per card day and touches nothing, and runs
## once the standard is redone. The recalled state comes from a real cascade.
func test_recalled_standard_before_robot_job() -> String:
	return _run(_check_recalled_before)


func _check_recalled_before(gs: GameStateScript) -> String:
	var out: Dictionary = {}
	var setup: String = _recall_std(gs, out)
	if setup != "":
		return setup
	var unit: DriftingSensor = gs.get_sensor(TARGET)
	if not gs.suspect_units.has(TARGET):
		return "Setup: the cascade must leave the tire gauge's own calibration suspect."
	unit.cal_due_day = 20
	var due_before: int = unit.cal_due_day
	var last_before: int = unit.last_cal_day
	var cal_xp: int = gs.skill_xp("calibration")

	# 1. Hand calibration is not refused; it adjusts untraceably.
	var hand: Dictionary = gs.calibrate_at_bench(TARGET)
	if hand.get("refused", false):
		return "Hand calibration must not be refused for a recalled standard: %s" % [hand]
	if hand.get("traceable", true) or hand.get("standard_problem", "") != "suspect":
		return "Hand calibration with a recalled standard must be untraceable/'suspect': %s" % [hand]
	if not gs._untraceable_since_cal.has(TARGET):
		return "An untraceable hand adjustment must set _untraceable_since_cal."
	if unit.cal_due_day != due_before or unit.last_cal_day != last_before:
		return "Untraceable hand calibration must not advance cal_due_day or last_cal_day."
	if gs.skill_xp("calibration") != cal_xp:
		return "Untraceable hand calibration must not award Calibration XP."

	# 2. The robot card: not due before noon, then refused once per card day.
	var added: String = gs.add_robot_calibrate_card(ROBOT, TARGET, "clock", 12)
	if added != "":
		return "Setup: the robot CALIBRATE card was refused: %s" % added
	var log_before: int = gs.cal_log.size()
	var posts_before: int = gs.phone_log.size()
	var robotics_xp: int = gs.skill_xp("robotics")
	var errors_before: Dictionary = _robot_errors(gs)
	_tick(gs, 7.24)
	if gs.phone_log.size() != posts_before or gs.cal_log.size() != log_before:
		return "A \"clock\", 12 card must not run before noon (06:00 + 0.25 day): %s" % [gs.phone_log.slice(posts_before)]
	_tick(gs, 7.26)
	if gs.cal_log.size() != log_before:
		return "Robot must not calibrate with a recalled standard."
	if gs.phone_log.size() != posts_before + 1 or not str(gs.phone_log.back()).contains("suspect"):
		return "Robot refusal must post 'suspect' to phone: %s" % [gs.phone_log.slice(posts_before)]
	_tick(gs, 7.3)
	if gs.phone_log.size() != posts_before + 1:
		return "A refusal is posted once per card day, not on every tick."
	if gs.skill_xp("robotics") != robotics_xp or gs.skill_xp("calibration") != cal_xp:
		return "A refused robot calibration must not award XP."
	if _robot_errors(gs) != errors_before:
		return "A refused robot calibration must not wear the robot's sensors."

	# 3. The reference gauge is redone by hand (pressure controller is good again); the robot then calibrates
	# the tire gauge, which mends its chain and clears the untraceable flag.
	# (Its drift is gone and so is the error the bad standard put into the unit.)
	gs.get_sensor(STD).error = 0.0
	gs.get_sensor(TARGET).error = 0.0
	var redo: Dictionary = gs.calibrate(STD)
	if not redo.get("traceable", false) or gs.standard_problem(STD) != "":
		return "Setup: redoing the reference gauge must clear its recall: %s" % [redo]
	if gs.traceability_chain(TARGET)["traceable"]:
		return "The tire gauge's chain stays broken until it is calibrated again."
	log_before = gs.cal_log.size()
	_tick(gs, 8.26)
	if gs.cal_log.size() != log_before + 1:
		return "Robot must calibrate once the standard's recall is cleared: %s" % [gs.phone_log.slice(posts_before)]
	var record: Dictionary = gs.cal_log.back()
	if record.get("performed_by", "") != ROBOT or record.get("programmed_by", "") != gs.local_player_id \
			or not record.get("traceable", false) or record.get("standard_id", "") != STD:
		return "Cleared robot calibration must be traceable, the robot's and the player's card: %s" % [record]
	if gs._untraceable_since_cal.has(TARGET) or gs.suspect_units.has(TARGET) or not gs.traceability_chain(TARGET)["traceable"]:
		return "The robot's traceable calibration must mend the chain: %s" % [gs.traceability_chain(TARGET)]
	return ""


## A recall flags only the records whose result flips (a far record stays clear),
## the robot's record included; the unit is suspect, its chain breaks, the next
## audit fines that finding, and redoing it mends the chain while the old record
## keeps suspect / recalled_by.
func test_standard_recalled_after_robot_job() -> String:
	return _run(_check_recalled_after)


func _check_recalled_after(gs: GameStateScript) -> String:
	var target: DriftingSensor = gs.get_sensor(TARGET)
	var std_id: String = target.calibrated_by
	var std: DriftingSensor = gs.get_sensor(std_id)
	var far_id: String = ""
	for id: String in gs.unit_ids():
		if id != TARGET and gs.get_sensor(id).calibrated_by == std_id:
			far_id = id
			break
	if far_id == "":
		return "Setup: another unit is calibrated by %s." % std_id
	std.error = 0.0
	target.error = _near_limit(gs, std, true)
	target.cal_due_day = 8

	var added: String = gs.add_robot_calibrate_card(ROBOT, TARGET, "due")
	if added != "":
		return "Setup: the robot CALIBRATE card was refused: %s" % added
	_tick(gs, 7.26)
	var rec: Dictionary = gs.cal_log.back()
	if rec.get("performed_by", "") != ROBOT or not rec.get("traceable", false) or rec.get("standard_id", "") != std_id:
		return "Robot calibration must be traceable with %s: %s" % [std_id, rec]
	var carried: float = std.max_error * target.standard_sensitivity
	if rec["result"] != CalUncertainty.PASS or absf(float(rec["as_found"])) + carried <= float(rec["acceptance_limit"]):
		return "Setup: the record must pass now and flip once %s is carried in: %s" % [carried, rec]
	# Negative control: a unit far from its limit, calibrated by the same standard.
	gs.get_sensor(far_id).error = 0.0
	var far: Dictionary = gs.calibrate(far_id)
	if far.get("refused", false) or not far.get("traceable", false) or far["result"] != CalUncertainty.PASS \
			or absf(float(far["as_found"])) + carried > float(far["acceptance_limit"]):
		return "Setup: the far record must pass whatever the standard carried: %s" % [far]

	GameClock.elapsed_days = 8.5
	var found: String = _oirm_finds_out_of_tolerance(gs, std_id)
	if found != "":
		return found
	if not rec.get("suspect", false) or rec.get("recalled_by", "") != std_id or rec.get("suspect_result", "") == CalUncertainty.PASS:
		return "Robot calibration record must be marked suspect by recall: %s" % [rec]
	if far.get("suspect", false) or gs.suspect_units.has(far_id):
		return "A record whose result does not flip must stay unflagged: %s" % [far]
	if gs.suspect_units.keys() != [TARGET]:
		return "Only the flipped unit is suspect: %s" % [gs.suspect_units]
	var chain: Dictionary = gs.traceability_chain(TARGET)
	if chain.get("traceable", true) or not str(chain.get("text", "")).contains("SUSPECT"):
		return "Traceability chain must break as SUSPECT: %s" % [chain]

	# The next audit (day 10 > recall day 9) fines the suspect finding, and only it.
	GameClock.elapsed_days = 9.5
	var credits_before: int = gs.credits
	gs._run_audit(10)
	var report: Dictionary = gs.audit_log.back()
	var lines: Dictionary = _lines_by_id(report)
	var suspect_fine: int = int(DataManager.get_number(DRIFT, "compliance_fine/suspect_cal_credits", 75.0))
	if report.get("passed", true) or int(report.get("suspect_units", 0)) != 1:
		return "Audit must fail with one suspect unit after the recall: %s" % [report]
	if not lines[TARGET]["suspect"] or int(lines[TARGET]["fine"]) < suspect_fine:
		return "The fine must be the suspect finding on %s: %s" % [TARGET, lines[TARGET]]
	if lines[far_id]["suspect"] or int(lines[far_id]["fine"]) != 0:
		return "The far unit must not be fined: %s" % [lines[far_id]]
	if credits_before - gs.credits != int(report["total_fine"]) or int(report["total_fine"]) < int(lines[TARGET]["fine"]):
		return "The credits charged must be the report's fine: %d vs %s" % [credits_before - gs.credits, report["total_fine"]]

	# Redoing it with the valid standard mends the chain; the old record is the audit trail.
	target.error = 0.0
	var fix: Dictionary = gs.calibrate(TARGET)
	if not fix.get("traceable", false) or gs.suspect_units.has(TARGET):
		return "Valid recalibration must clear suspect_units: %s" % [fix]
	if not gs.traceability_chain(TARGET)["traceable"]:
		return "The chain must be traceable again: %s" % [gs.traceability_chain(TARGET)]
	if not rec.get("suspect", false) or rec.get("recalled_by", "") != std_id:
		return "The old record keeps suspect / recalled_by after the fix: %s" % [rec]
	return ""


## The standard's flagging is bounded by the certificate window: nothing before
## `since_day`, nothing on another certificate (when one is given).
func test_recall_respects_since_day_and_certificate() -> String:
	return _run(_check_recall_window)


func _check_recall_window(gs: GameStateScript) -> String:
	var target: DriftingSensor = gs.get_sensor(TARGET)
	var std_id: String = target.calibrated_by
	var std: DriftingSensor = gs.get_sensor(std_id)
	std.error = 0.0
	target.error = _near_limit(gs, std, false)
	var rec: Dictionary = gs.calibrate(TARGET)
	if rec.get("refused", false) or not rec.get("traceable", false) or rec["result"] != CalUncertainty.PASS:
		return "Setup: a passing traceable record is needed: %s" % [rec]
	var day: int = int(rec["day"])
	var error: float = std.max_error
	if not gs.recall(std_id, error, day + 1).is_empty() or rec["suspect"]:
		return "A record from before the standard's certificate must not be recalled."
	if not gs.recall(std_id, error, day, "SOME-OTHER-CERTIFICATE").is_empty() or rec["suspect"]:
		return "A record made on another certificate must not be recalled."
	if gs.recall(std_id, error, day, str(rec["standard_certificate"])).size() != 1 or not rec["suspect"]:
		return "The record on that certificate, in the window, is recalled: %s" % [rec]
	return ""


## A robot sensor found out of tolerance by a traceable calibration recalls the
## robot's own jobs since that sensor's last good one, whether or not their result
## would change; hand work stays clear.
func test_robot_sensor_recall() -> String:
	return _run(_check_robot_sensor_recall)


func _check_robot_sensor_recall(gs: GameStateScript) -> String:
	var added: String = gs.add_robot_calibrate_card(ROBOT, TARGET, "due")
	if added != "":
		return "Setup: the robot CALIBRATE card was refused: %s" % added
	gs.get_sensor(TARGET).cal_due_day = 8
	gs.get_sensor(TARGET).error = 0.0
	_tick(gs, 7.26)
	var robot_rec: Dictionary = gs.cal_log.back()
	if robot_rec.get("performed_by", "") != ROBOT or not robot_rec.get("traceable", false) or robot_rec["result"] != CalUncertainty.PASS:
		return "Setup: the robot must make a passing, traceable record: %s" % [robot_rec]
	var hand_rec: Dictionary = gs.calibrate(OTHER)
	if hand_rec.get("refused", false) or not hand_rec.get("traceable", false):
		return "Setup: the hand record must be traceable: %s" % [hand_rec]
	gs.get_sensor(GRIP).error = 6.0
	var bad: Dictionary = gs.calibrate(GRIP)
	if bad.get("refused", false) or not bad.get("traceable", false) or bad["result"] != CalUncertainty.FAIL:
		return "Setup: the grip must be found out of tolerance by a traceable calibration: %s" % [bad]
	if not robot_rec.get("suspect", false) or robot_rec.get("recalled_by", "") != GRIP:
		return "The robot's job must be recalled by its failed sensor: %s" % [robot_rec]
	if hand_rec.get("suspect", false):
		return "Hand work is not the robot's, so it must not be recalled: %s" % [hand_rec]
	if gs.suspect_units.keys() != [TARGET] or not str(gs.phone_log.back()).contains("RECALL: 1 "):
		return "Only the robot's unit is suspect: %s / %s" % [gs.suspect_units, gs.phone_log.back()]
	if gs.traceability_chain(TARGET)["traceable"]:
		return "A recalled robot job must break the chain."
	return ""


## A recall cascades through a standard calibrated against a recalled one, but only
## for work done on the affected certificate (earlier work stands).
func test_recall_cascades_through_a_standard() -> String:
	return _run(_check_cascade)


func _check_cascade(gs: GameStateScript) -> String:
	var out: Dictionary = {}
	var setup: String = _recall_std(gs, out)
	if setup != "":
		return setup
	var before: Dictionary = out["before"]
	var middle: Dictionary = out["middle"]
	var after: Dictionary = out["after"]
	if not middle["suspect"] or middle.get("recalled_by", "") != PARENT:
		return "The pressure controller's recall must reach the reference gauge's calibration: %s" % [middle]
	if not after["suspect"] or after.get("recalled_by", "") != STD:
		return "The cascade must reach the tire gauge's calibration made with the reference gauge: %s" % [after]
	if before["suspect"]:
		return "Work done before that reference gauge certificate must not be recalled."
	if not gs.suspect_units.has(STD) or not gs.suspect_units.has(TARGET) or gs.suspect_units.has(PARENT):
		return "The reference gauge and the tire gauge are suspect, the pressure controller is not: %s" % [gs.suspect_units]
	if gs.traceability_chain(STD)["traceable"] or gs.traceability_chain(TARGET)["traceable"]:
		return "Both chains must be broken."
	return ""


## In co-op a guest's CALIBRATE card runs on the farm's standards but is the guest's:
## the record names the guest, the XP goes to the guest, and a later recall of the
## standard flags it like any other.
func test_coop_guest_card_is_attributed_to_guest() -> String:
	return _run(_check_coop_guest)


func _check_coop_guest(gs: GameStateScript) -> String:
	var guest_id: String = "player_2"
	gs.player_skill_xp[guest_id] = gs.player_skill_xp[gs.local_player_id].duplicate()
	var target: DriftingSensor = gs.get_sensor(TARGET)
	var std_id: String = target.calibrated_by
	var std: DriftingSensor = gs.get_sensor(std_id)
	std.error = 0.0
	target.error = _near_limit(gs, std, true)
	target.cal_due_day = 8
	target.last_cal_day = 1
	var commands: Node = CommandsScript.new()
	commands.state = gs
	var err: Variant = commands.execute(guest_id, &"add_robot_calibrate_card", [ROBOT, TARGET, "clock", 12, 1])
	commands.free()
	if err != "":
		return "Host refused guest CALIBRATE card: %s" % str(err)
	var guest_xp: int = gs.skill_xp("robotics", guest_id)
	var host_xp: int = gs.skill_xp("robotics")

	_tick(gs, 7.26)
	var rec: Dictionary = gs.cal_log.back()
	if rec.get("programmed_by", "") != guest_id or rec.get("performed_by", "") != ROBOT \
			or not rec.get("traceable", false) or rec.get("standard_id", "") != std_id:
		return "The record must be the robot's, the guest's card and traceable with %s: %s" % [std_id, rec]
	if gs.skill_xp("robotics", guest_id) <= guest_xp:
		return "The guest's card must earn the guest Robotics XP."
	if gs.skill_xp("robotics") != host_xp:
		return "The host must not earn XP for the guest's card."

	GameClock.elapsed_days = 8.5
	var found: String = _oirm_finds_out_of_tolerance(gs, std_id)
	if found != "":
		return found
	if not rec.get("suspect", false) or rec.get("recalled_by", "") != std_id or not gs.suspect_units.has(TARGET):
		return "A recall of the shared standard must flag the guest-programmed record: %s" % [rec]
	return ""
