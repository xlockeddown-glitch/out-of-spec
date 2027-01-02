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


## The last record, or {} for an empty log (so a card that did not fire fails cleanly).
func _last(gs: GameStateScript) -> Dictionary:
	return {} if gs.cal_log.is_empty() else gs.cal_log.back()


## What the standard's error carries into a unit: its own error times the unit's sensitivity.
func _carried_into(gs: GameStateScript, unit_id: String, standard_error: float) -> float:
	return standard_error * gs.get_sensor(unit_id).standard_sensitivity


## A unit error whose record still passes by itself but flips once `carried` is added:
## half of it under the acceptance limit.
func _near_limit(gs: GameStateScript, unit_id: String, carried: float, by_robot: bool, player: String = "") -> float:
	var limit: float = float(gs.calibration_budget(unit_id, player, by_robot).get("acceptance_limit", 0.0))
	return limit - carried * 0.5


## True if the record passes as found and would fail that judgement once `carried` is added.
func _flips_with(record: Dictionary, carried: float) -> bool:
	return record.get("result", "") == CalUncertainty.PASS 			and CalUncertainty.classify(float(record.get("as_found", 0.0)) + carried, float(record.get("mpe", 0.0)),
				float(record.get("acceptance_limit", 0.0))) != CalUncertainty.PASS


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
	if cert.get("as_found_in_tolerance", true):
		return "Setup: OIRM must find the standard out of tolerance: %s" % [cert]
	return ""


## A recalled standard with the real clamps: the pressure controller (the reference
## gauge's own standard) is found out of tolerance at OIRM at its clamped error. The
## gauge's bench calibration against it, and the tire gauge's calibrations made with
## the gauge on that certificate, were each made just inside their limits, so the
## carried error flips them; the tire gauge's earlier record (the gauge's previous
## certificate) would flip too, so only the certificate filter keeps it clear.
## Fills `out` with before / middle / after (tire gauge, gauge, tire gauge).
func _recall_std(gs: GameStateScript, out: Dictionary) -> String:
	var today: int = GameClock.get_day_index()
	if not gs.owned_standards.has(STD):
		return "Setup: the fixture must own the reference gauge."
	gs.owned_standards[PARENT] = today
	gs.oirm_calibrate(PARENT, today)
	var std: DriftingSensor = gs.get_sensor(STD)
	var parent: DriftingSensor = gs.get_sensor(PARENT)
	var unit: DriftingSensor = gs.get_sensor(TARGET)
	var carried_std: float = _carried_into(gs, STD, parent.max_error)
	var carried_unit: float = _carried_into(gs, TARGET, carried_std)
	var unit_near: float = _near_limit(gs, TARGET, carried_unit, false)
	std.error = _near_limit(gs, STD, carried_std, false)
	unit.error = unit_near + std.error * unit.standard_sensitivity
	var before: Dictionary = gs.calibrate(TARGET)
	var middle: Dictionary = gs.calibrate(STD)
	unit.error = unit_near + std.error * unit.standard_sensitivity
	var after: Dictionary = gs.calibrate(TARGET)
	for record: Dictionary in [before, middle, after]:
		if record.get("refused", false) or not record.get("traceable", false):
			return "Setup: a calibration was refused or untraceable: %s" % [record]
	if not _flips_with(middle, carried_std) or not _flips_with(before, carried_unit) or not _flips_with(after, carried_unit):
		return "Setup: each record must pass now and flip with the carried error: %s %s %s" % [before, middle, after]
	if before.get("standard_certificate", "") == middle.get("certificate", "x"):
		return "Setup: the first record must be on the gauge's earlier certificate."
	var found: String = _oirm_finds_out_of_tolerance(gs, PARENT)
	if found != "":
		return found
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
	var encoder: DriftingSensor = gs.get_sensor("robot_joint_encoder@" + ROBOT)
	if encoder.usage_drift_rate <= 0.0:
		return "Setup: the robot's encoder must wear with use, or the no-wear check proves nothing."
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
	var refusal: String = str(gs.phone_log.back()) if gs.phone_log.size() > posts_before else ""
	if gs.phone_log.size() != posts_before + 1 or not refusal.contains("suspect") \
			or not refusal.contains(gs.instrument_name(STD, true)):
		return "Robot refusal must post that the %s is suspect: %s" % [STD, gs.phone_log.slice(posts_before)]
	_tick(gs, 7.3)
	if gs.phone_log.size() != posts_before + 1:
		return "A refusal is posted once per card day, not on every tick."
	if gs.skill_xp("robotics") != robotics_xp or gs.skill_xp("calibration") != cal_xp:
		return "A refused robot calibration must not award XP."
	if _robot_errors(gs) != errors_before:
		return "A refused robot calibration must not wear the robot's sensors."

	# 3. The gauge is redone by hand (the controller is good again); the robot then
	# calibrates the tire gauge, which mends its chain and clears the untraceable flag.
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
	var record: Dictionary = _last(gs)
	if record.get("performed_by", "") != ROBOT or record.get("programmed_by", "") != gs.local_player_id \
			or not record.get("traceable", false) or record.get("standard_id", "") != STD:
		return "Cleared robot calibration must be traceable, the robot's and the player's card: %s" % [record]
	if _robot_errors(gs) == errors_before:
		return "A robot calibration wears its encoder (positive control for the refusal check)."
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
	var carried: float = _carried_into(gs, TARGET, std.max_error)
	target.error = _near_limit(gs, TARGET, carried, true)
	target.cal_due_day = 8

	var added: String = gs.add_robot_calibrate_card(ROBOT, TARGET, "due")
	if added != "":
		return "Setup: the robot CALIBRATE card was refused: %s" % added
	_tick(gs, 7.26)
	var rec: Dictionary = _last(gs)
	if rec.get("performed_by", "") != ROBOT or not rec.get("traceable", false) or rec.get("standard_id", "") != std_id:
		return "Robot calibration must be traceable with %s: %s" % [std_id, rec]
	if not _flips_with(rec, carried):
		return "Setup: the record must pass now and flip once %s is carried in: %s" % [carried, rec]
	# Negative control: a unit far from its limit, calibrated by the same standard.
	var carried_far: float = _carried_into(gs, far_id, std.max_error)
	gs.get_sensor(far_id).error = 0.0
	var far: Dictionary = gs.calibrate(far_id)
	if far.get("refused", false) or not far.get("traceable", false) or far.get("result", "") != CalUncertainty.PASS \
			or _flips_with(far, carried_far):
		return "Setup: the far record must pass whatever the standard carried: %s" % [far]

	GameClock.elapsed_days = 8.5
	var found: String = _oirm_finds_out_of_tolerance(gs, std_id)
	if found != "":
		return found
	var expected: String = CalUncertainty.classify(float(rec["as_found"]) + carried, float(rec["mpe"]), float(rec["acceptance_limit"]))
	if not rec.get("suspect", false) or rec.get("recalled_by", "") != std_id \
			or not rec.has("suspect_result") or rec["suspect_result"] != expected:
		return "Robot calibration record must be marked suspect (re-judged %s) by recall: %s" % [expected, rec]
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
	var report: Dictionary = gs.audit_log.back() if not gs.audit_log.is_empty() else {}
	var lines: Dictionary = _lines_by_id(report) if report.has("lines") else {}
	var suspect_fine: float = DataManager.get_number(DRIFT, "compliance_fine/suspect_cal_credits", -1.0)
	if suspect_fine <= 0.0:
		return "Setup: the suspect fine must be configured in %s." % DRIFT
	var target_line: Dictionary = lines.get(TARGET, {})
	var far_line: Dictionary = lines.get(far_id, {})
	if target_line.is_empty() or far_line.is_empty():
		return "The audit must report both units: %s" % [report]
	if report.get("passed", true) or int(report.get("suspect_units", 0)) != 1:
		return "Audit must fail with one suspect unit after the recall: %s" % [report]
	if not target_line.get("suspect", false) or int(target_line.get("fine", 0)) < int(suspect_fine):
		return "The fine must be the suspect finding on %s: %s" % [TARGET, target_line]
	if far_line.get("suspect", true) or int(far_line.get("fine", -1)) != 0:
		return "The far unit must not be fined: %s" % [far_line]
	if credits_before - gs.credits != int(report.get("total_fine", -1)) or int(report["total_fine"]) < int(target_line["fine"]):
		return "The credits charged must be the report's fine: %d vs %s" % [credits_before - gs.credits, report.get("total_fine")]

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


## The callers pass the right window: through OIRM and through the bench, a standard
## found out of tolerance recalls the work done on its latest certificate and leaves
## what was done before that certificate alone.
func test_recall_window_through_oirm() -> String:
	return _run(func(gs: GameStateScript) -> String: return _check_window(gs, false))


func test_recall_window_through_bench() -> String:
	return _run(func(gs: GameStateScript) -> String: return _check_window(gs, true))


func _check_window(gs: GameStateScript, bench: bool) -> String:
	var target: DriftingSensor = gs.get_sensor(TARGET)
	var std_id: String = target.calibrated_by
	var std: DriftingSensor = gs.get_sensor(std_id)
	var parent_id: String = std.calibrated_by
	if bench:
		gs.owned_standards[parent_id] = 8
		gs.oirm_calibrate(parent_id, 8)
	std.error = 0.0
	var carried: float = _carried_into(gs, TARGET, std.max_error)
	var near: float = _near_limit(gs, TARGET, carried, false)
	# Day 8, on the certificate the standard starts with.
	target.error = near
	var old: Dictionary = gs.calibrate(TARGET)
	# Day 9: the standard gets a new certificate, in tolerance.
	GameClock.elapsed_days = 8.0
	var renewed: Dictionary = gs.calibrate(std_id) if bench else gs.oirm_calibrate(std_id, 9)
	if renewed.get("refused", false) or not renewed.get("traceable", not bench) \
			or not gs.certificates.get(std_id, {}).get("as_found_in_tolerance", true):
		return "Setup: the standard's new certificate must be traceable and in tolerance: %s" % [renewed]
	# Day 10: work on the new certificate.
	GameClock.elapsed_days = 9.0
	target.error = near + std.error * target.standard_sensitivity
	var fresh: Dictionary = gs.calibrate(TARGET)
	if old.get("refused", false) or fresh.get("refused", false) or not _flips_with(old, carried) or not _flips_with(fresh, carried) \
			or old.get("standard_certificate", "") == fresh.get("standard_certificate", ""):
		return "Setup: two flipping records on different certificates: %s / %s" % [old, fresh]
	# Day 11: found out of tolerance.
	GameClock.elapsed_days = 10.0
	if bench:
		std.error = std.mpe * 10.0
		var found: Dictionary = gs.calibrate(std_id)
		if found.get("refused", false) or found.get("as_found_in_tolerance", true):
			return "Setup: the bench must find the standard out of tolerance: %s" % [found]
	else:
		var problem: String = _oirm_finds_out_of_tolerance(gs, std_id)
		if problem != "":
			return problem
	if not fresh.get("suspect", false) or fresh.get("recalled_by", "") != std_id:
		return "Work on the latest certificate must be recalled: %s" % [fresh]
	if old.get("suspect", false):
		return "Work from before the latest certificate must stand: %s" % [old]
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
	var carried: float = _carried_into(gs, TARGET, std.max_error)
	target.error = _near_limit(gs, TARGET, carried, false)
	var rec: Dictionary = gs.calibrate(TARGET)
	if rec.get("refused", false) or not rec.get("traceable", false) or not _flips_with(rec, carried):
		return "Setup: a passing, traceable record that flips is needed: %s" % [rec]
	var day: int = int(rec["day"])
	var error: float = std.max_error
	if not gs.recall(std_id, error, day + 1).is_empty() or rec.get("suspect", false):
		return "A record from before the standard's certificate must not be recalled."
	if not gs.recall(std_id, error, day, "SOME-OTHER-CERTIFICATE").is_empty() or rec.get("suspect", false):
		return "A record made on another certificate must not be recalled."
	if gs.recall(std_id, error, day, str(rec.get("standard_certificate", ""))).size() != 1 or not rec.get("suspect", false):
		return "The record on that certificate, in the window, is recalled: %s" % [rec]
	return ""


## A robot sensor found out of tolerance by a traceable calibration recalls the
## robot's own jobs since that sensor's last good one, whether or not their result
## would change; older jobs and hand work stay clear.
func test_robot_sensor_recall() -> String:
	return _run(_check_robot_sensor_recall)


func _check_robot_sensor_recall(gs: GameStateScript) -> String:
	var grip: DriftingSensor = gs.get_sensor(GRIP)
	var added: String = gs.add_robot_calibrate_card(ROBOT, TARGET, "clock", 12)
	if added != "":
		return "Setup: the robot CALIBRATE card was refused: %s" % added
	gs.get_sensor(TARGET).error = 0.0
	_tick(gs, 7.26)
	var old_job: Dictionary = _last(gs)
	if old_job.get("performed_by", "") != ROBOT or not old_job.get("traceable", false):
		return "Setup: the robot must make a traceable record: %s" % [old_job]
	# The grip is found good; only jobs after this one can be recalled.
	grip.error = 0.0
	var good: Dictionary = gs.calibrate(GRIP)
	if good.get("refused", false) or not good.get("traceable", false) or good.get("result", "") == CalUncertainty.FAIL:
		return "Setup: the grip must pass: %s" % [good]
	var logged: int = gs.cal_log.size()
	_tick(gs, 8.26)
	var new_job: Dictionary = _last(gs)
	if gs.cal_log.size() != logged + 1 or new_job.get("performed_by", "") != ROBOT or new_job.get("result", "") != CalUncertainty.PASS:
		return "Setup: the robot must make a second, passing record: %s" % [new_job]
	var hand_rec: Dictionary = gs.calibrate(OTHER)
	if hand_rec.get("refused", false) or not hand_rec.get("traceable", false):
		return "Setup: the hand record must be traceable: %s" % [hand_rec]
	grip.error = minf(grip.mpe * 2.0, grip.max_error)
	if grip.error <= grip.mpe:
		return "Setup: the grip must be set out of tolerance (error %s, MPE %s)." % [grip.error, grip.mpe]
	var bad: Dictionary = gs.calibrate(GRIP)
	if bad.get("refused", false) or not bad.get("traceable", false) or bad.get("result", "") != CalUncertainty.FAIL:
		return "Setup: the grip must be found out of tolerance by a traceable calibration: %s" % [bad]
	if not new_job.get("suspect", false) or new_job.get("recalled_by", "") != GRIP:
		return "The robot's job since the grip's last good one must be recalled: %s" % [new_job]
	if old_job.get("suspect", false):
		return "A job from before the grip's last good calibration must stand: %s" % [old_job]
	if hand_rec.get("suspect", false):
		return "Hand work is not the robot's, so it must not be recalled: %s" % [hand_rec]
	var post: String = str(gs.phone_log.back())
	if gs.suspect_units.keys() != [TARGET] or not post.contains("was reading too far off") or not post.contains(gs.instrument_name(TARGET)):
		return "Only the robot's unit is suspect and named in the recall: %s / %s" % [gs.suspect_units, post]
	if gs.traceability_chain(TARGET)["traceable"]:
		return "A recalled robot job must break the chain."
	return ""


## A recall cascades through a standard calibrated against a recalled one, but only
## for work done on the affected certificate (earlier work stands, though it would
## have flipped; _recall_std asserts that).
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
	if not middle.get("suspect", false) or middle.get("recalled_by", "") != PARENT or not middle.has("suspect_result"):
		return "The controller's recall must reach the gauge's calibration: %s" % [middle]
	if not after.get("suspect", false) or after.get("recalled_by", "") != STD or not after.has("suspect_result"):
		return "The cascade must reach the tire gauge's calibration made with the gauge: %s" % [after]
	if before.get("suspect", false):
		return "Work done before that gauge certificate must not be recalled (it would have flipped): %s" % [before]
	if not gs.suspect_units.has(STD) or not gs.suspect_units.has(TARGET) or gs.suspect_units.has(PARENT):
		return "The gauge and the tire gauge are suspect, the controller is not: %s" % [gs.suspect_units]
	if gs.traceability_chain(STD)["traceable"] or gs.traceability_chain(TARGET)["traceable"]:
		return "Both chains must be broken."
	return ""


## In co-op a guest's CALIBRATE card runs on the farm's standards but is the guest's:
## the guest's skill (not the host's) gates it, the record names the guest, the XP
## goes to the guest, and a later recall of the standard flags it like any other.
func test_coop_guest_card_is_attributed_to_guest() -> String:
	return _run(_check_coop_guest)


func _check_coop_guest(gs: GameStateScript) -> String:
	var guest_id: String = "player_2"
	gs.player_skill_xp[guest_id] = { "robotics": gs.xp_for_level(15), "calibration": gs.xp_for_level(10) }
	gs.player_skill_xp[gs.local_player_id] = { "robotics": 0, "calibration": 0 }
	if gs.robot_job_gate(gs.JOB_CALIBRATE, gs.local_player_id) == "":
		return "Setup: the host must lack the skill the card needs."
	var target: DriftingSensor = gs.get_sensor(TARGET)
	var std_id: String = target.calibrated_by
	var std: DriftingSensor = gs.get_sensor(std_id)
	std.error = 0.0
	var carried: float = _carried_into(gs, TARGET, std.max_error)
	target.error = _near_limit(gs, TARGET, carried, true, guest_id)
	target.cal_due_day = 8
	# Long enough in service that the job earns XP (half the interval has run).
	target.last_cal_day = 1
	var commands: Node = CommandsScript.new()
	commands.state = gs
	var err: Variant = commands.execute(guest_id, &"add_robot_calibrate_card", [ROBOT, TARGET, "clock", 12, 1])
	commands.free()
	if err != "":
		return "Host refused guest CALIBRATE card: %s" % str(err)
	var guest_xp: int = gs.skill_xp("robotics", guest_id)
	var guest_cal: int = gs.skill_xp("calibration", guest_id)

	_tick(gs, 7.26)
	var rec: Dictionary = _last(gs)
	if rec.get("programmed_by", "") != guest_id or rec.get("performed_by", "") != ROBOT \
			or not rec.get("traceable", false) or rec.get("standard_id", "") != std_id:
		return "The record must be the robot's, the guest's card and traceable with %s: %s" % [std_id, rec]
	if gs.skill_xp("robotics", guest_id) <= guest_xp or gs.skill_xp("calibration", guest_id) < guest_cal:
		return "The guest's card must earn the guest Robotics XP."
	if gs.skill_xp("robotics") != 0 or gs.skill_xp("calibration") != 0:
		return "The host must not earn XP for the guest's card."

	GameClock.elapsed_days = 8.5
	var found: String = _oirm_finds_out_of_tolerance(gs, std_id)
	if found != "":
		return found
	if not rec.get("suspect", false) or rec.get("recalled_by", "") != std_id or not gs.suspect_units.has(TARGET):
		return "A recall of the shared standard must flag the guest-programmed record: %s" % [rec]
	return ""


## A standard's max_error clamp cannot be bypassed by direct assignment, negative
## error, apply_dict(), or long drift.
func test_standard_error_clamp_cannot_be_bypassed() -> String:
	return _run(_check_clamp_bypass)


func _check_clamp_bypass(gs: GameStateScript) -> String:
	gs.set_world_seed(424242)
	for std_id: String in [STD, PARENT]:
		var std: DriftingSensor = gs.get_sensor(std_id)
		if not is_finite(std.max_error) or std.max_error <= std.mpe or std.max_error >= std.mpe * 100.0:
			return "Setup: %s must have a finite max_error between 1x and 100x MPE (%s vs %s)." % [std_id, std.max_error, std.mpe]
		if std.daily_drift_rate <= 0.0:
			return "Setup: %s must drift over time for the advance_days check (rate %s)." % [std_id, std.daily_drift_rate]
		std.error = 0.0
		std.advance_days(100000.0)
		if not is_finite(std.error) or absf(std.error) > std.max_error or not is_equal_approx(absf(std.error), std.max_error):
			return "%s advance_days must end exactly at the clamp: %s vs %s." % [std_id, std.error, std.max_error]
		std.error = INF
		if not is_equal_approx(std.error, std.max_error):
			return "%s INF error bypassed clamp: %s vs %s." % [std_id, std.error, std.max_error]
		std.error = -INF
		if not is_equal_approx(std.error, -std.max_error):
			return "%s -INF error bypassed clamp: %s vs -%s." % [std_id, std.error, std.max_error]
		if std.apply_dict({ "instrument_id": std_id, "error": INF }) or not is_equal_approx(std.error, -std.max_error):
			return "%s apply_dict must refuse INF and keep %s, got %s." % [std_id, -std.max_error, std.error]
		std.error = std.mpe * 100.0
		if not is_equal_approx(std.error, std.max_error):
			return "%s positive error bypassed clamp: %s vs %s." % [std_id, std.error, std.max_error]
		std.error = -std.mpe * 100.0
		if not is_equal_approx(std.error, -std.max_error):
			return "%s negative error bypassed clamp: %s vs -%s." % [std_id, std.error, std.max_error]
		if not std.apply_dict({ "instrument_id": std_id, "error": std.mpe * 100.0 }) or not is_equal_approx(std.error, std.max_error):
			return "%s apply_dict bypassed positive clamp: %s vs %s." % [std_id, std.error, std.max_error]
		if not std.apply_dict({ "instrument_id": std_id, "error": -std.mpe * 100.0 }) or not is_equal_approx(std.error, -std.max_error):
			return "%s apply_dict bypassed negative clamp: %s vs -%s." % [std_id, std.error, std.max_error]
		std.advance_days(100000.0)
		if not is_finite(std.error) or absf(std.error) > std.max_error:
			return "%s advance_days from the clamp bypassed it: %s vs %s." % [std_id, std.error, std.max_error]
	return ""


## Missing keys in job cards, cal_log entries, and certificates are guarded cleanly.
func test_missing_key_guards_in_recall_and_cards() -> String:
	return _run(_check_missing_keys)


func _check_missing_keys(gs: GameStateScript) -> String:
	gs.set_world_seed(424242)
	if GameStateScript._is_card("not a dictionary"):
		return "Non-dictionary must not pass _is_card."
	var full_card: Dictionary = {
		"trigger": "clock",
		"job": GameStateScript.JOB_CALIBRATE,
		"hour": 12,
		"every_days": 1,
		"last_day": 0,
		"added_by": gs.local_player_id,
		"target": TARGET,
	}
	if not GameStateScript._is_card(full_card):
		return "Setup: the complete card must pass _is_card (positive control)."
	for key: String in full_card.keys():
		var partial: Dictionary = full_card.duplicate()
		partial.erase(key)
		if GameStateScript._is_card(partial):
			return "Card missing '%s' must be rejected by _is_card." % key

	# A standard with no certificate: the robot card is refused for exactly that reason
	# (nothing is recalled yet, so the standard is not suspect).
	var held_cert: Dictionary = gs.certificates.get(STD, {})
	var cert_id: String = str(held_cert.get("id", ""))
	if cert_id == "":
		return "Setup: the standard must start with a certificate: %s" % [held_cert]
	gs.certificates.erase(STD)
	var refused: String = _check_no_certificate(gs)
	gs.certificates[STD] = held_cert
	if refused != "":
		return refused

	# Partial cal_log entries (the certificate filter or traceable flag is absent) are
	# skipped, while a complete matching entry is flagged (positive control).
	var unit: DriftingSensor = gs.get_sensor(TARGET)
	var std: DriftingSensor = gs.get_sensor(STD)
	var carried: float = _carried_into(gs, TARGET, std.max_error)
	var full_entry: Dictionary = {
		"instrument_id": TARGET, "standard_id": STD, "day": 7, "traceable": true,
		"standard_certificate": cert_id, "result": CalUncertainty.PASS,
		"as_found": _near_limit(gs, TARGET, carried, false), "mpe": unit.mpe,
		"acceptance_limit": float(gs.calibration_budget(TARGET, "", false).get("acceptance_limit", 0.0)),
	}
	if not _flips_with(full_entry, carried):
		return "Setup: the complete entry must flip with the standard's carried error."
	gs.cal_log.append({})
	gs.cal_log.append({ "standard_id": STD, "day": 7 })
	gs.cal_log.append({ "standard_id": STD, "day": 7, "traceable": true })
	gs.cal_log.append(full_entry)
	var flagged: Array[Dictionary] = gs.recall(STD, std.max_error, 1, cert_id)
	if flagged.size() != 1 or not is_same(flagged[0], full_entry) or not full_entry.get("suspect", false):
		return "Only the complete matching entry may be recalled, not the partial ones: %s" % [flagged]
	return ""


func _check_no_certificate(gs: GameStateScript) -> String:
	if gs.standard_problem(STD) != "without a certificate":
		return "Missing certificate must report 'without a certificate', got '%s'." % gs.standard_problem(STD)
	var added: String = gs.add_robot_calibrate_card(ROBOT, TARGET, "clock", 12)
	if added != "":
		return "Setup: the robot CALIBRATE card was refused: %s" % added
	var log_before: int = gs.cal_log.size()
	var posts_before: int = gs.phone_log.size()
	_tick(gs, 7.26)
	var post: String = str(gs.phone_log.back()) if gs.phone_log.size() > posts_before else ""
	if gs.cal_log.size() != log_before or gs.phone_log.size() != posts_before + 1 			or not post.contains("without a certificate") or post.contains("suspect"):
		return "Missing certificate must refuse the robot card once, naming the certificate: %s" % [gs.phone_log.slice(posts_before)]
	return ""


## A refused robot CALIBRATE card stays quiet for the rest of that card day, then
## retries and posts again once the next card day rolls over.
func test_refused_robot_card_retries_on_day_rollover() -> String:
	return _run(_check_day_rollover)


func _check_day_rollover(gs: GameStateScript) -> String:
	gs.set_world_seed(424242)
	var out: Dictionary = {}
	var setup: String = _recall_std(gs, out)
	if setup != "":
		return setup
	var added: String = gs.add_robot_calibrate_card(ROBOT, TARGET, "clock", 12)
	if added != "":
		return "Setup: the robot CALIBRATE card was refused: %s" % added
	var log_before: int = gs.cal_log.size()
	var posts_before: int = gs.phone_log.size()
	var xp_before: int = gs.skill_xp("robotics")
	var errors_before: Dictionary = _robot_errors(gs)

	var title: String = gs.instrument_name(STD, true)
	_tick(gs, 7.26)
	if gs.phone_log.size() != posts_before + 1 or gs.cal_log.size() != log_before:
		return "Day 7 refusal must post once without calibrating: %s" % [gs.phone_log.slice(posts_before)]
	var first_post: String = gs.phone_log[posts_before]
	if not first_post.contains("suspect") or not first_post.contains(title):
		return "Day 7 post must be the suspect-standard refusal: %s" % first_post
	_tick(gs, 7.30)
	if gs.phone_log.size() != posts_before + 1:
		return "Same-day tick must not repeat the refusal."

	# Day rollover with the standard still suspect: retries once on day 8.
	_tick(gs, 8.26)
	if gs.phone_log.size() != posts_before + 2 or gs.cal_log.size() != log_before:
		return "Day 8 rollover must retry and post a second refusal: %s" % [gs.phone_log.slice(posts_before)]
	var second_post: String = gs.phone_log[posts_before + 1]
	if not second_post.contains("suspect") or not second_post.contains(title):
		return "Day 8 post must be the suspect-standard refusal again: %s" % second_post
	_tick(gs, 8.30)
	if gs.phone_log.size() != posts_before + 2:
		return "Same-day tick on day 8 must not repeat the refusal."
	if gs.skill_xp("robotics") != xp_before or _robot_errors(gs) != errors_before:
		return "Repeated day-rollover refusals must not award XP or wear the robot."

	# End control: once the standard is redone the same card runs on the next card day.
	gs.get_sensor(TARGET).error = 0.0
	var redo: Dictionary = gs.calibrate(STD)
	if not redo.get("traceable", false) or gs.standard_problem(STD) != "":
		return "Setup: redoing the reference gauge must clear its recall: %s" % [redo]
	log_before = gs.cal_log.size()
	_tick(gs, 9.26)
	if gs.cal_log.size() != log_before + 1 or _last(gs).get("performed_by", "") != ROBOT:
		return "The card must run on day 9 once the standard is good: %s" % [_last(gs)]
	return ""


## In co-op, a guest without the CALIBRATE skills is refused even when the host has them.
func test_low_skill_guest_refused_calibrate_card() -> String:
	return _run(_check_low_skill_guest)


func _check_low_skill_guest(gs: GameStateScript) -> String:
	gs.set_world_seed(424242)
	var guest_id: String = "player_2"
	gs.player_skill_xp[gs.local_player_id] = { "robotics": gs.xp_for_level(15), "calibration": gs.xp_for_level(10) }
	gs.player_skill_xp[guest_id] = { "robotics": 0, "calibration": 0 }
	if gs.robot_job_gate(gs.JOB_CALIBRATE, gs.local_player_id) != "":
		return "Setup: host must meet the CALIBRATE skill gate."
	if gs.robot_job_gate(gs.JOB_CALIBRATE, guest_id) == "":
		return "Setup: guest must fail the CALIBRATE skill gate."
	var commands: Node = CommandsScript.new()
	commands.state = gs
	# Host control: the same command from the skilled host goes through.
	var host_err: Variant = commands.execute(gs.local_player_id, &"add_robot_calibrate_card", [ROBOT, TARGET, "clock", 12, 1])
	if host_err != "" or gs.robot_cards(ROBOT).size() != 1:
		commands.state = null
		commands.free()
		return "Setup: the skilled host must be allowed this command: %s %s" % [host_err, gs.robot_cards(ROBOT)]
	gs.robots[ROBOT]["cards"] = []
	var err: Variant = commands.execute(guest_id, &"add_robot_calibrate_card", [ROBOT, TARGET, "clock", 12, 1])
	commands.state = null
	commands.free()
	var gate: String = gs.robot_job_gate(gs.JOB_CALIBRATE, guest_id)
	if not err is String or (err as String).is_empty() or not (err as String).contains(gate):
		return "Low-skill guest must be refused with the CALIBRATE skill gate '%s', got %s." % [gate, err]
	if not gs.robot_cards(ROBOT).is_empty():
		return "Refused guest card must not be added to the robot: %s" % [gs.robot_cards(ROBOT)]
	return ""


func test_a_recall_keeps_history_without_ordering_redone_work_again() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var robot: Dictionary = gs.calibrate(TARGET, "", true, 0.0, ROBOT)
		var hand: Dictionary = gs.calibrate(TARGET)
		gs.get_sensor(GRIP).error = gs.get_sensor(GRIP).mpe * 2.0
		gs.calibrate(GRIP)
		var notice: String = gs.phone_log.back()
		if not robot.get("suspect", false) or hand.get("suspect", false) or gs.suspect_units.has(TARGET) \
				or not notice.contains("calibrated again since") or notice.contains("Calibrate "):
			return "The robot job was already redone: " + notice
		# The same rule applies when only the older result flips on a standard recall.
		var standard: String = gs.get_sensor(OTHER).calibrated_by
		gs.get_sensor(standard).error = 0.0
		var drift: float = gs.get_sensor(standard).max_error
		gs.get_sensor(OTHER).error = _near_limit(gs, OTHER, _carried_into(gs, OTHER, drift), false)
		var near: Dictionary = gs.calibrate(OTHER)
		gs.get_sensor(OTHER).error = 0.0
		var latest: Dictionary = gs.calibrate(OTHER)
		gs._recall_and_post(standard, drift, near["day"])
		notice = gs.phone_log.back()
		if not near["suspect"] or latest["suspect"] or gs.suspect_units.has(OTHER) or not notice.ends_with("calibrated again since."):
			return "The standard recall asked for a second redo: " + notice
		return "")
