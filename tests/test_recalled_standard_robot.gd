extends RefCounted
## Slice 169: recalled standards and robot bench calibration.
## Verifies standard selection, recalled-standard handling (hand vs robot),
## post-job recall/audit trail, and co-op shared standards.

const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const JobsTest: GDScript = preload("res://tests/test_robot_jobs.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ROBOT: String = "TR-1"
const TARGET: String = "rover_tire_pressure"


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


## Hand work calibrates untraceably with a recalled standard; robot cards refuse it
## (matching standard_problem() refusal for overdue/uncertified standards) and resume
## once the recall is cleared.
func test_recalled_standard_before_robot_job() -> String:
	return _run(_check_recalled_before)


func _check_recalled_before(gs: GameStateScript) -> String:
	var target_sensor: DriftingSensor = gs.get_sensor(TARGET)
	var std_id: String = target_sensor.calibrated_by
	var std_sensor: DriftingSensor = gs.get_sensor(std_id)
	std_sensor.error = 0.0
	target_sensor.cal_due_day = 20
	target_sensor.last_cal_day = 1

	# Mark the standard recalled (suspect).
	gs.suspect_units[std_id] = GameClock.get_day_index()
	if gs.standard_problem(std_id) != "suspect":
		return "Recalled standard must report 'suspect': %s" % gs.standard_problem(std_id)

	# 1. Hand calibration is NOT refused; it adjusts untraceably.
	var hand_record: Dictionary = gs.calibrate_at_bench(TARGET)
	if hand_record.get("refused", false):
		return "Hand calibration must not be refused for a recalled standard: %s" % [hand_record]
	if hand_record.get("traceable", true) or hand_record.get("standard_problem", "") != "suspect":
		return "Hand calibration with recalled standard must be untraceable/'suspect': %s" % [hand_record]
	if target_sensor.cal_due_day != 20:
		return "Untraceable hand calibration must not advance cal_due_day."

	# Clear _untraceable_since_cal for a clean robot check.
	gs._untraceable_since_cal.erase(TARGET)
	gs.add_robot_calibrate_card(ROBOT, TARGET, "clock", 12)
	var log_before: int = gs.cal_log.size()
	var posts_before: int = gs.phone_log.size()
	var xp_before: int = gs.skill_xp("robotics")

	# 2. Robot card refuses while the standard is recalled.
	_tick(gs, 7.26)
	if gs.cal_log.size() != log_before:
		return "Robot must not calibrate with a recalled standard."
	if gs.skill_xp("robotics") != xp_before:
		return "Refused robot calibration must not award XP."
	if gs.phone_log.size() != posts_before + 1 or not str(gs.phone_log.back()).contains("suspect"):
		return "Robot refusal must post 'suspect' to phone: %s" % [gs.phone_log.slice(posts_before)]

	# 3. Once the standard is cleared (e.g. OIRM calibration), the robot calibrates normally.
	gs.oirm_calibrate(std_id, GameClock.get_day_index())
	if gs.suspect_units.has(std_id):
		return "oirm_calibrate must clear suspect_units on the standard."
	_tick(gs, 8.26)
	if gs.cal_log.size() != log_before + 1:
		return "Robot must calibrate once the standard's recall is cleared."
	var robot_record: Dictionary = gs.cal_log.back()
	if robot_record.get("performed_by", "") != ROBOT or not robot_record.get("traceable", false):
		return "Cleared robot calibration must be traceable and attributed to robot: %s" % [robot_record]
	return ""


## When a standard is recalled AFTER a robot's calibration, the robot's record is
## flagged suspect, suspect_units is populated, traceability_chain breaks, and the
## next audit fines it just like hand work.
func test_standard_recalled_after_robot_job() -> String:
	return _run(_check_recalled_after)


func _check_recalled_after(gs: GameStateScript) -> String:
	var target_sensor: DriftingSensor = gs.get_sensor(TARGET)
	var std_id: String = target_sensor.calibrated_by
	var std_sensor: DriftingSensor = gs.get_sensor(std_id)
	std_sensor.error = 0.0
	# A recall only makes a record suspect when the standard's error would flip
	# its result, so the unit is found just inside its acceptance limit.
	target_sensor.error = target_sensor.mpe - 0.2
	target_sensor.cal_due_day = 8

	gs.add_robot_calibrate_card(ROBOT, TARGET, "due")
	_tick(gs, 7.26)
	var rec: Dictionary = gs.cal_log.back()
	if rec.get("performed_by", "") != ROBOT or not rec.get("traceable", false) or rec.get("standard_id", "") != std_id:
		return "Robot calibration must be traceable with %s: %s" % [std_id, rec]

	# Standard drifts out of tolerance and is found OOT at OIRM on day 8.
	# Error > target MPE ensures rejudging flips PASS -> FAIL.
	GameClock.elapsed_days = 8.0
	# The setter clamps a standard's error (0.375 for the reference gauge); that,
	# carried onto 3.25 kPa, pushes the record past its 3.45 kPa MPE.
	std_sensor.error = std_sensor.mpe * 3.0
	gs.oirm_calibrate(std_id, 8)

	if not rec.get("suspect", false) or rec.get("recalled_by", "") != std_id:
		return "Robot calibration record must be marked suspect by recall: %s" % [rec]
	if not gs.suspect_units.has(TARGET):
		return "suspect_units must contain %s after recall." % TARGET
	var chain: Dictionary = gs.traceability_chain(TARGET)
	if chain.get("traceable", true) or not str(chain.get("text", "")).contains("SUSPECT"):
		return "Traceability chain must break as SUSPECT: %s" % [chain]

	# Next audit (day 10 > recall day 8) fines the suspect unit.
	var credits_before: int = gs.credits
	gs._run_audit(10)
	var report: Dictionary = gs.audit_log.back()
	if report.get("passed", true) or int(report.get("suspect_units", 0)) < 1:
		return "Audit must fail with suspect_units after recall: %s" % [report]
	if gs.credits >= credits_before:
		return "Audit must charge a fine for the suspect unit."

	# Recalibrating with a valid standard clears suspect_units.
	var fix: Dictionary = gs.calibrate(TARGET)
	if not fix.get("traceable", false) or gs.suspect_units.has(TARGET):
		return "Valid recalibration must clear suspect_units."
	return ""


## In co-op, a guest's CALIBRATE card uses the farm's shared standards and respects
## the farm's shared suspect_units state.
func test_coop_guest_card_uses_shared_recalled_standard() -> String:
	return _run(_check_coop_shared)


func _check_coop_shared(gs: GameStateScript) -> String:
	var guest_id: String = "player_2"
	gs.player_skill_xp[guest_id] = gs.player_skill_xp[gs.local_player_id].duplicate()
	var commands: Node = CommandsScript.new()
	commands.state = gs
	var err: Variant = commands.execute(guest_id, &"add_robot_calibrate_card", [ROBOT, TARGET, "clock", 12, 1])
	commands.free()
	if err != "":
		return "Host refused guest CALIBRATE card: %s" % str(err)

	var std_id: String = gs.get_sensor(TARGET).calibrated_by
	gs.suspect_units[std_id] = GameClock.get_day_index()
	var log_before: int = gs.cal_log.size()
	var posts_before: int = gs.phone_log.size()

	_tick(gs, 7.26)
	if gs.cal_log.size() != log_before:
		return "Guest's robot card must respect the farm's recalled standard."
	if gs.phone_log.size() != posts_before + 1 or not str(gs.phone_log.back()).contains("suspect"):
		return "Guest's robot card refusal must report 'suspect': %s" % [gs.phone_log.slice(posts_before)]

	gs.suspect_units.erase(std_id)
	_tick(gs, 8.26)
	if gs.cal_log.size() != log_before + 1:
		return "Guest's robot card must run once the shared standard is cleared."
	if gs.cal_log.back().get("programmed_by", "") != guest_id:
		return "Record must attribute programmed_by to the guest: %s" % [gs.cal_log.back()]
	return ""
