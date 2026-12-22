extends RefCounted
## Milestone 5, first slice: building and commissioning a robot.
## GameClock.elapsed_days is saved and restored; every GameState is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const STANDARD: String = "torque_standard"
const SENSORS: Array[String] = ["robot_joint_encoder@TR-1", "robot_grip_torque@TR-1",
	"robot_tank_pressure@TR-1", "robot_soil_probe@TR-1"]


func _run(body: Callable) -> String:
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.0
	var gs: GameStateScript = GameStateScript.new()
	gs.lab_gates_kept = gs.all_lab_gate_ids()  # these tests are not about the lab-level gates
	gs.build_registry()
	gs.credits = 100000
	gs.crystal_ore = 100
	gs.optical_silk_spools = 3
	gs._spool_species.assign([&"a", &"b", &"c"])
	gs.tier1_unlocked = true
	_own(gs, STANDARD)
	_own(gs, "rotary_table")
	_own(gs, "reference_gauge")
	_own(gs, "field_meter_dc")
	# A body that stops on a script error returns null, which must not pass.
	var out: Variant = body.call(gs)
	var problem: String = out if out is String else "The test stopped early or did not return a String."
	gs.free()
	GameClock.elapsed_days = saved
	return problem


## Gives the farm a standard with a certificate, in date for a long time.
func _own(gs: GameStateScript, id: String) -> void:
	gs.owned_standards[id] = 0
	gs.get_sensor(id).cal_due_day = 1000
	gs.certificates[id] = { "id": "TEST-" + id, "standard_id": id }
	for other: String in gs.standard_ids():
		gs.get_sensor(other).cal_due_day = 1000


func _xp(source: String) -> int:
	return int(DataManager.get_record(&"skills", source, "xp_sources").get("xp", 0))


func _built(gs: GameStateScript) -> void:
	gs.build_robot("trellis")
	GameClock.elapsed_days = 7.0
	gs._finish_robot_builds(8)


func _calibrate_all(gs: GameStateScript) -> String:
	for id: String in SENSORS:
		var record: Dictionary = gs.calibrate(id)
		if record.get("refused", false) or record.get("result", "") != CalUncertainty.PASS or not record.get("traceable", false):
			return "%s: %s" % [id, record]
	return ""


func test_build_gates() -> String:
	return _run(_check_gates)


func _check_gates(gs: GameStateScript) -> String:
	if gs.robot_build_problem("none") == "":
		return "An unknown robot can't be built."
	if gs.robot_build_problem("trellis") != "":
		return "Everything is met: " + gs.robot_build_problem("trellis")
	gs.optical_silk_spools = 0
	if gs.robot_build_problem("trellis") == "":
		return "It costs a spool."
	gs.optical_silk_spools = 3
	gs.crystal_ore = 0
	if gs.robot_build_problem("trellis") == "":
		return "It costs ore."
	gs.crystal_ore = 100
	gs.credits = 0
	if gs.robot_build_problem("trellis") == "":
		return "It costs credits."
	gs.credits = 100000
	gs.get_sensor(STANDARD).cal_due_day = 0
	if not "overdue" in gs.robot_build_problem("trellis"):
		return "The TW-6 must be in date."
	gs.get_sensor(STANDARD).cal_due_day = 1000
	gs.at_oirm[STANDARD] = 9
	if not "OIRM" in gs.robot_build_problem("trellis"):
		return "The TW-6 must be home."
	gs.at_oirm.erase(STANDARD)
	gs.owned_standards.erase(STANDARD)
	if gs.robot_build_problem("trellis") == "" or gs.build_robot("trellis") == "" or not gs.robots.is_empty():
		return "The TW-6 must be owned."
	gs.owned_standards[STANDARD] = 0
	gs.owned_standards.erase("reference_gauge")
	if not "Reference Gauge" in gs.robot_build_problem("trellis"):
		return "Every sensor's standard must be owned."
	gs.owned_standards["reference_gauge"] = 0
	_built(gs)
	if not "Robotics" in gs.robot_build_problem("trellis"):
		return "A second robot needs more Robotics."
	(gs.player_skill_xp.get_or_add("player_1", {}) as Dictionary)["robotics"] = gs.xp_for_level(10)
	return gs.robot_build_problem("trellis")


func test_a_guests_build_reads_the_guests_robotics() -> String:
	return _run(_check_guest_build)


func _check_guest_build(gs: GameStateScript) -> String:
	var guest: String = "player_2"
	var frame: Dictionary = gs.robot_frame("trellis")
	var needs: int = int(frame["robotics_level"]) + int(frame["extra_robot_levels"])
	_built(gs)
	# The host could build the second robot; the guest, at level 1, could not.
	gs.player_skill_xp = { "player_1": { "robotics": gs.xp_for_level(needs) }, guest: {} }
	if needs < 3 or gs.robot_build_problem("trellis") != "" or gs.skill_level("robotics", guest) != 1:
		return "The host must have the level a second robot needs: %s" % gs.robot_build_problem("trellis")
	var commands: Node = CommandsScript.new()
	commands.state = gs
	var refused: Variant = commands.execute(guest, &"build_robot", ["trellis"])
	var problem: String = ""
	if not refused is String or not "Robotics" in refused or gs.robots.size() != 1:
		problem = "The host's Robotics must not build for a guest at level 1: '%s'" % [refused]
	# The other way: the guest's level builds, whatever the host's is.
	gs.player_skill_xp = { "player_1": {}, guest: { "robotics": gs.xp_for_level(needs) } }
	if problem == "" and (commands.execute(guest, &"build_robot", ["trellis"]) != "" or gs.robots.size() != 2):
		problem = "A guest with the level builds, though the host has none."
	commands.free()
	return problem


func test_robotics_each_robot_needs() -> String:
	return _run(_check_robot_levels)


func _check_robot_levels(gs: GameStateScript) -> String:
	var frame: Dictionary = gs.robot_frame("trellis")
	gs.robots = {}
	# The fourth comes sooner than the nine-a-robot rule (28); the rest keep it.
	for needs: int in [1, 10, 19, 24, 37]:
		var number: int = gs.robots.size() + 1
		if gs.robot_level_needed(frame) != needs:
			return "Robot %d needs Robotics %d, not %d." % [number, needs, gs.robot_level_needed(frame)]
		gs.player_skill_xp = { "player_1": { "robotics": gs.xp_for_level(needs) } }
		if gs._robot_skill_problem(frame, "player_1") != "":
			return "Robotics %d is enough for robot %d." % [needs, number]
		if needs > 1:
			gs.player_skill_xp = { "player_1": { "robotics": gs.xp_for_level(needs - 1) } }
			if gs._robot_skill_problem(frame, "player_1") != "Needs Robotics level %d." % needs:
				return "Robot %d must name level %d: '%s'" % [number, needs, gs._robot_skill_problem(frame, "player_1")]
		gs.robots["TR-%d" % number] = {}
	return ""


func test_assembly() -> String:
	return _run(_check_assembly)


func _check_assembly(gs: GameStateScript) -> String:
	if gs.build_robot("trellis") != "" or gs.credits >= 100000 or gs.crystal_ore >= 100:
		return "Ordering must pay."
	if gs.optical_silk_spools != 2 or gs._spool_species != [&"b", &"c"]:
		return "The oldest spool goes in."
	if gs.robot_build_problem("trellis") == "" or gs.robot_release_problem("TR-1") == "":
		return "One build at a time, and none is released while assembling."
	gs._finish_robot_builds(7)
	if gs.get_sensor(SENSORS[0]) != null:
		return "Not ready on the order day."
	gs._finish_robot_builds(8)
	if gs.robot_sensor_ids("TR-1") != SENSORS:
		return "Sensors: %s" % [gs.robot_sensor_ids("TR-1")]
	for id: String in SENSORS:
		var sensor: DriftingSensor = gs.get_sensor(id)
		if sensor == null or sensor.mpe <= 0.0 or absf(sensor.error) > 0.5 * sensor.mpe or sensor.last_cal_day != -1:
			return "%s must start uncalibrated, within half its MPE." % id
		if not sensor.display_name.begins_with("TR-1 ") or not gs.calibration_budget(id)["tur"] >= 4.0:
			return "%s: name or TUR is wrong." % id
		if not id in gs.bench_unit_ids() or id in gs.unit_ids() or not gs.is_commissioning(id):
			return "%s is on the bench but not audited." % id
	return "" if gs.skill_xp("robotics") == 250 else "Building gives Robotics 250."


func test_release() -> String:
	return _run(_check_release)


func _check_release(gs: GameStateScript) -> String:
	_built(gs)
	if not "not calibrated" in gs.release_robot("TR-1") or gs.release_robot("none") == "":
		return "It can't be released uncalibrated."
	gs.contract_state = "active"
	var robotics: int = gs.skill_xp("robotics")
	var calibration: int = gs.skill_xp("calibration")
	var problem: String = _calibrate_all(gs)
	if problem != "":
		return problem
	if gs.contract_run != 0:
		return "Commissioning isn't part of the contract run."
	# Each sensor gives the two robot sources, times its standard's tier scale.
	var each: int = 0
	for id: String in SENSORS:
		each += roundi(_xp("calibrate_robot") * gs.calibration_xp_scale(gs.last_cal_records[id]["standard_id"]))
	if _xp("calibrate_robot") != _xp("calibrate_robot_player") or _xp("calibrate_robot_player") >= _xp("calibrate_player"):
		return "A robot sensor gives the bench less than a unit does."
	if gs.skill_xp("robotics") != robotics + each:
		return "Each robot sensor gives the calibrate_robot XP: %d" % (gs.skill_xp("robotics") - robotics)
	if gs.skill_xp("calibration") != calibration + each:
		return "A robot sensor gives calibrate_robot_player in place of calibrate_player."
	gs.suspect_units[SENSORS[0]] = 6
	if not "suspect" in gs.robot_release_problem("TR-1"):
		return "A suspect sensor holds it back."
	gs.suspect_units.clear()
	gs.last_cal_records[SENSORS[1]]["result"] = CalUncertainty.FAIL
	if gs.robot_release_problem("TR-1") == "":
		return "A failing sensor holds it back."
	gs.last_cal_records[SENSORS[1]]["result"] = CalUncertainty.PASS
	gs.last_cal_records[SENSORS[2]]["traceable"] = false
	if gs.robot_release_problem("TR-1") == "":
		return "An untraceable calibration holds it back."
	gs.last_cal_records[SENSORS[2]]["traceable"] = true
	GameClock.elapsed_days = 40.0
	if not "overdue" in gs.robot_release_problem("TR-1"):
		return "An overdue sensor holds it back."
	GameClock.elapsed_days = 7.0
	if gs.release_robot("TR-1") != "" or gs.release_robot("TR-1") == "":
		return "Ready: it releases once."
	for id: String in SENSORS:
		if not id in gs.unit_ids():
			return "%s is audited after release." % id
	return "" if gs.skill_xp("robotics") == robotics + each + _xp("commission_robot") else "Releasing gives the commission_robot XP."


func test_unreleased_sensors_are_not_audited() -> String:
	return _run(_check_audit)


func _check_audit(gs: GameStateScript) -> String:
	_built(gs)
	GameClock.elapsed_days = 10.0
	gs.suspect_units[SENSORS[0]] = 7
	gs._run_audit(10)
	for line: Dictionary in gs.audit_log.back()["lines"]:
		if "@" in str(line["instrument_id"]):
			return "Audited before release."
	if gs.audit_log.back().get("suspect_units", 0) != 0:
		return "A suspect sensor of an unreleased robot isn't fined."
	gs.robots["TR-1"]["state"] = "released"
	return "" if SENSORS[0] in gs.unit_ids() else "Released sensors must enter service."


func test_drift_and_stable_seed() -> String:
	return _run(_check_drift)


func _check_drift(gs: GameStateScript) -> String:
	_built(gs)
	var before: float = gs.get_sensor(SENSORS[0]).error
	gs._on_time_advanced(1.0)
	if gs.get_sensor(SENSORS[0]).error == before:
		return "A robot's sensors drift."
	gs._put_units_in_service(STANDARD)
	return "" if gs.get_sensor(SENSORS[1]).last_cal_day == -1 else "Buying a standard must not put a robot's sensors in service."


func test_save_round_trip() -> String:
	return _run(_check_save)


func _check_save(gs: GameStateScript) -> String:
	_built(gs)
	var error: float = gs.get_sensor(SENSORS[3]).error
	var held: DriftingSensor = gs.get_sensor(SENSORS[3])
	var data: Dictionary = gs.farm_to_dict()
	var other: GameStateScript = GameStateScript.new()
	other.build_registry()
	var old: Dictionary = other.farm_to_dict()
	old.erase("robots")
	var problem: String = _check_loads(gs, other, data, old, held, error)
	other.free()
	return problem


func _check_loads(gs: GameStateScript, other: GameStateScript, data: Dictionary, old: Dictionary,
		held: DriftingSensor, error: float) -> String:
	var problem: String = other.farm_from_dict(data)
	if problem != "":
		return problem
	if other.robots != gs.robots or other.get_sensor(SENSORS[3]).error != error \
			or other.get_sensor(SENSORS[3]).display_name != held.display_name:
		return "Robots and their sensors must load."
	other.get_sensor(SENSORS[3]).advance_days(1.0)
	held.advance_days(1.0)
	if other.get_sensor(SENSORS[3]).error != held.error:
		return "A loaded sensor must drift like the saved one."
	if gs.farm_from_dict(data) != "" or gs.get_sensor(SENSORS[3]) != held or held.error != error:
		return "A sensor the farm already has is restored in place."
	for change: Array in [["state", "flying"], ["state", 1], ["done_day", 1.5], ["frame", null], ["frame", "no_such_frame"], ["name", 3], ["ordered_by", 3]]:
		var bad: Dictionary = data.duplicate(true)
		bad["robots"]["TR-1"][change[0]] = change[1]
		if gs.farm_dict_problem(bad) == "":
			return "A bad %s must be refused." % change[0]
	for bad_robots: Dictionary in [{ "TR-1": 3 }, { 4: data["robots"]["TR-1"] }]:
		var bad: Dictionary = data.duplicate(true)
		bad["robots"] = bad_robots
		if gs.farm_dict_problem(bad) == "":
			return "Bad robots must be refused."
	var broken: Dictionary = data.duplicate(true)
	broken["sensors"][SENSORS[0]]["error"] = "x"
	if other.farm_dict_problem(broken) == "":
		return "A bad robot sensor must be refused."
	if other.farm_from_dict(old) != "" or not other.robots.is_empty() or other.get_sensor(SENSORS[0]) != null:
		return "A save without robots has none."
	# And a farm with no robots checks an incoming robot's sensors too.
	return "A bad robot sensor must be refused." if other.farm_dict_problem(broken) == "" else ""


func test_new_robot_keeps_existing_ids() -> String:
	return _run(_check_ids)


func _check_ids(gs: GameStateScript) -> String:
	_built(gs)
	gs.robots["TR-2"] = gs.robots["TR-1"]
	gs.robots.erase("TR-1")
	(gs.player_skill_xp.get_or_add("player_1", {}) as Dictionary)["robotics"] = 1000000.0
	var problem: String = gs.build_robot("trellis")
	if problem != "":
		return problem
	return "" if gs.robots.size() == 2 and gs.robots["TR-2"]["state"] == "commissioning" else "A new robot must not replace one."


func test_build_and_cards_wait_for_their_lab_level() -> String:
	return _run(_check_lab_level)


func _check_lab_level(gs: GameStateScript) -> String:
	gs.lab_gates_kept.clear()
	var level: int = gs.lab_gate_level("robot_1")
	if not gs.robot_build_problem("trellis").contains("lab level %d" % level):
		return "The first robot waits for its lab level: '%s'" % gs.robot_build_problem("trellis")
	var card: int = gs.lab_gate_level("collect_spool_card")
	if not gs.robot_job_gate("collect_spool").contains("lab level %d" % card):
		return "A COLLECT SPOOL card waits for its lab level: '%s'" % gs.robot_job_gate("collect_spool")
	gs.lab_xp = gs.xp_for_level(maxi(level, card))
	if gs.robot_build_problem("trellis").contains("lab level") or gs.robot_job_gate("collect_spool").contains("lab level"):
		return "At the level the gates are open."
	return ""


func _good_from() -> int:
	return int(MinigameScore.GRADES[MinigameScore.GRADES.size() - 1]["from"])


func test_robot_score_pass_or_skip() -> String:
	var good: int = _good_from()
	if MinigameScore.robot_score(0) != MinigameScore.ROBOT_SCORE or MinigameScore.robot_score(0) < good:
		return "A robot with all sensors in tolerance must earn at least the lowest grade."
	if MinigameScore.grade_name(MinigameScore.robot_score(0)) != str(MinigameScore.GRADES[MinigameScore.GRADES.size() - 1]["name"]):
		return "A robot's score must be the lowest grade."
	for oot: int in [1, 2, 4, 100]:
		if MinigameScore.robot_score(oot) != MinigameScore.SKIPPED:
			return "A robot with %d out-of-tolerance sensors must be a skip." % oot
	if MinigameScore.robot_score(0) >= int(MinigameScore.GRADES[MinigameScore.GRADES.size() - 2]["from"]):
		return "A player's better grades must beat a robot."
	if not MinigameScore.counts_for("player_1", "") or MinigameScore.counts_for("player_1", "TR-1") \
			or MinigameScore.counts_for(MinigameScore.MANAGER, ""):
		return "counts_for must stay unchanged."
	return _run(_check_robot_calibration_score)


func _ready_robot(gs: GameStateScript) -> String:
	_built(gs)
	var problem: String = _calibrate_all(gs)
	if problem != "":
		return problem
	if gs.release_robot("TR-1") != "":
		return "TR-1 must release."
	_zero_robot_sensors(gs)
	return ""


func _zero_robot_sensors(gs: GameStateScript) -> void:
	for id: String in SENSORS:
		gs.get_sensor(id).error = 0.0


## The as-left of the instrument's next calibration, from the same random state.
func _as_left(gs: GameStateScript, rng_state: int, robot_id: String) -> Variant:
	var sensor: DriftingSensor = gs.get_sensor(gs.STEERING_ID)
	sensor.error = 0.0
	sensor._rng.state = rng_state
	# The player's skill (so its as-left factor) grows with each calibration's XP,
	# so as-lefts are compared per unit of that factor.
	var skill: float = gs.skill_factor("as_left_residual", "player_1")
	var record: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1", true, 0.0, robot_id)
	if record.get("refused", false):
		return null
	record["_unit"] = absf(float(record["as_left"])) / skill
	return record


func _check_robot_calibration_score(gs: GameStateScript) -> String:
	var problem: String = _ready_robot(gs)
	if problem != "":
		return problem
	var sensor: DriftingSensor = gs.get_sensor(gs.STEERING_ID)
	var rng_state: int = sensor._rng.state
	# A skip (a player who played nothing) is the baseline.
	var skipped: Variant = _as_left(gs, rng_state, "")
	var good: Variant = _as_left(gs, rng_state, "TR-1")
	if skipped == null or good == null:
		return "Both calibrations must go ahead: %s / %s" % [skipped, good]
	var lowest: Dictionary = MinigameScore.GRADES[MinigameScore.GRADES.size() - 1]
	if good.get("grade", "") != lowest["name"] or skipped.has("grade"):
		return "A robot with sensors in tolerance records the lowest grade, a skip none: %s / %s" % [good, skipped]
	if float(skipped["_unit"]) <= 0.0:
		return "The test needs an instrument with an as-left residual."
	if not is_equal_approx(float(good["_unit"]), float(skipped["_unit"]) * float(lowest["residual"])):
		return "The robot's residual must be the grade's share of a skip's: %s vs %s" % [good["as_left"], skipped["as_left"]]
	if not is_equal_approx(sensor.next_residual_scale, 1.0) or sensor.next_score != MinigameScore.SKIPPED \
			or not is_equal_approx(sensor.next_operator_scale, 1.0):
		return "The next_* fields must be neutral after the call."
	# The next player calibration is a plain skip: nothing leaked.
	var after: Variant = _as_left(gs, rng_state, "")
	if after == null or not is_equal_approx(float(after["_unit"]), float(skipped["_unit"])) or after.has("grade"):
		return "The next calibration must be unchanged by the robot's: %s" % [after]
	# A player's armed factor is not the robot's.
	MinigameScore.arm(gs, gs.STEERING_ID, 100)
	var armed: Variant = _as_left(gs, rng_state, "TR-1")
	if armed == null or not is_equal_approx(float(armed["_unit"]), float(good["_unit"])) or armed["grade"] != lowest["name"]:
		return "A robot ignores a player's armed score: %s" % [armed]
	if not is_equal_approx(sensor.next_residual_scale, 1.0):
		return "A robot calibration leaves next_residual_scale neutral."
	# The grade survives a save and a load.
	var data: Dictionary = gs.farm_to_dict()
	if gs.farm_dict_problem(data) != "":
		return "The farm must validate: %s" % gs.farm_dict_problem(data)
	var fresh: GameStateScript = GameStateScript.new()
	fresh.build_registry()
	var loaded: String = fresh.farm_from_dict(data)
	var kept: Array = fresh.cal_log.filter(func(row: Dictionary) -> bool:
		return row.get("performed_by", "") == "TR-1" and row.get("grade", "") == lowest["name"])
	fresh.free()
	if loaded != "":
		return "The farm must load: %s" % loaded
	if kept.is_empty():
		return "A robot row's grade must survive farm_to_dict and a load into a fresh farm."
	return ""


func test_robot_out_of_tolerance_is_a_skip() -> String:
	return _run(_check_robot_oot)


func _check_robot_oot(gs: GameStateScript) -> String:
	var problem: String = _ready_robot(gs)
	if problem != "":
		return problem
	var sensor: DriftingSensor = gs.get_sensor(gs.STEERING_ID)
	var rng_state: int = sensor._rng.state
	var bad: DriftingSensor = gs.get_sensor(SENSORS[0])
	bad.error = bad.mpe * 1.5
	var skipped: Variant = _as_left(gs, rng_state, "")
	var robot: Variant = _as_left(gs, rng_state, "TR-1")
	if skipped == null or robot == null:
		return "Both calibrations must go ahead: %s / %s" % [skipped, robot]
	if robot.has("grade") or MinigameScore.is_graded(MinigameScore.robot_score(1)):
		return "A robot with an out-of-tolerance sensor carries no grade: %s" % [robot]
	if not is_equal_approx(float(robot["_unit"]), float(skipped["_unit"])):
		return "A degraded robot must equal a skip, no worse: %s vs %s" % [robot["as_left"], skipped["as_left"]]
	# The instrument being calibrated is not counted against the robot.
	var own: Variant = _as_left_of(gs, SENSORS[0], "TR-1")
	if own == null:
		return "The robot's own sensor must calibrate."
	if own.get("grade", "") == "":
		return "The robot's own out-of-tolerance sensor must not count against it: %s" % [own]
	return ""


func _as_left_of(gs: GameStateScript, id: String, robot_id: String) -> Variant:
	var sensor: DriftingSensor = gs.get_sensor(id)
	sensor.error = sensor.mpe * 1.5
	var record: Dictionary = gs.calibrate(id, "player_1", true, 0.0, robot_id)
	return null if record.get("refused", false) else record


func test_robot_grade_needs_the_residual_effect() -> String:
	return _run(_check_robot_no_effect)


## |as_left| per unit of the performer's skill factor, from a given random
## state, with a player's try armed first or not.
func _unit_of(gs: GameStateScript, rng_state: int, performed_by: String, robot_id: String, arm_first: bool) -> float:
	var sensor: DriftingSensor = gs.get_sensor(gs.STEERING_ID)
	sensor.error = 0.0
	sensor._rng.state = rng_state
	if arm_first:
		MinigameScore.arm(gs, gs.STEERING_ID, 100)
	var skill: float = gs.skill_factor("as_left_residual", performed_by)
	var record: Dictionary = gs.calibrate(gs.STEERING_ID, performed_by, true, 0.0, robot_id)
	if record.get("refused", false):
		return -1.0
	return absf(float(record["as_left"])) / skill


func _check_robot_no_effect(gs: GameStateScript) -> String:
	var problem: String = _ready_robot(gs)
	if problem != "":
		return problem
	var without: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1", false, 0.0, "TR-1")
	if without.get("refused", false) or without.has("grade"):
		return "No standard, no grade: %s" % [without]
	if not gs.get_sensor(gs.STEERING_ID).next_residual_scale == 1.0:
		return "next_residual_scale must stay neutral."
	var unknown: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1", true, 0.0, "TR-99")
	# A refusal would pass the no-grade check without testing the guard, so a
	# refused call is reported (and the case would need another route).
	if unknown.get("refused", false) or unknown.has("grade"):
		return "An unknown robot earns no grade and must not be refused: %s" % [unknown]
	# A standard is calibrated only at OIRM (the bench refuses it), so the
	# robot-on-a-standard guard in calibrate() cannot be reached from here.
	var standard: Dictionary = gs.calibrate(STANDARD, "player_1", true, 0.0, "TR-1")
	if standard.has("grade"):
		return "A robot calibrating a standard earns no grade (refused or not): %s" % [standard]
	var manager: Dictionary = gs.calibrate(gs.STEERING_ID, GameStateScript.MANAGER_ID)
	if manager.get("refused", false) or manager.has("grade"):
		return "The player path is unchanged: the manager earns no grade."
	# A player's armed residual is not spent by a manager's or an unknown
	# robot's calibration: same random state, with and without arm(..., 100).
	var state: int = gs.get_sensor(gs.STEERING_ID)._rng.state
	for who: Array in [[GameStateScript.MANAGER_ID, ""], ["player_1", "TR-99"]]:
		var plain: float = _unit_of(gs, state, who[0], who[1], false)
		var armed: float = _unit_of(gs, state, who[0], who[1], true)
		if plain <= 0.0 or not is_equal_approx(plain, armed):
			return "A player's armed residual leaked into %s's calibration: %s vs %s" % [who, plain, armed]
	MinigameScore.arm(gs, gs.STEERING_ID, 100)
	var player: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1")
	if player.get("grade", "") != MinigameScore.grade_name(100):
		return "A player's graded try keeps its grade: %s" % [player]
	MinigameScore.arm(gs, gs.STEERING_ID, _good_from() - 1)
	var poor: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1")
	if poor.get("refused", false) or poor.has("grade"):
		return "A player's poor try is still a skip: %s" % [poor]
	return ""


func test_robot_calibration_pay_and_xp() -> String:
	return _run(_check_robot_pay_xp)


func _check_robot_pay_xp(gs: GameStateScript) -> String:
	var problem: String = _ready_robot(gs)
	if problem != "":
		return problem
	var lowest: Dictionary = MinigameScore.GRADES[MinigameScore.GRADES.size() - 1]
	# A job's bonus is read from its standard's certificate. Give the unit's
	# standard a real Fine grade, then compare the bonus after a skipped hand
	# calibration and after a Good robot one: neither may change it.
	var standard_id: String = gs.get_sensor(gs.STEERING_ID).calibrated_by
	var cert: Dictionary = gs.certificates.get(standard_id, {}).duplicate()
	cert["grade"] = "Fine"
	gs.certificates[standard_id] = cert
	var offered: int = 1000
	var expected: int = roundi(offered * MinigameScore.job_bonus_for_grade("Fine"))
	if expected <= 0:
		return "The test needs a grade that pays a bonus."
	var hand: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1")
	var after_hand: int = roundi(offered * MinigameScore.job_bonus_for_grade(gs.job_standard_grade(standard_id)))
	var robot: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1", true, 0.0, "TR-1")
	var after_robot: int = roundi(offered * MinigameScore.job_bonus_for_grade(gs.job_standard_grade(standard_id)))
	if hand.get("refused", false) or robot.get("refused", false) or robot.get("grade", "") != lowest["name"]:
		return "Both calibrations must go ahead, the robot's graded: %s / %s" % [hand, robot]
	if after_hand != expected or after_robot != expected:
		return "A robot calibration must leave a job's bonus as a skip does: %d / %d, wanted %d." % [after_hand, after_robot, expected]
	# XP: player_1's lab XP for the robot's work, Good robot vs a robot that is a skip.
	var good: int = _robot_lab_xp(false)
	var skip: int = _robot_lab_xp(true)
	if skip <= 0 or good <= skip:
		return "A Good robot calibration must earn player_1 more XP than a skipped one: %d vs %d." % [good, skip]
	if good > ceili(skip * MinigameScore.xp_factor(MinigameScore.ROBOT_SCORE)) + 1:
		return "The robot's XP must be the grade's factor times a skip's: %d vs %d." % [good, skip]
	return ""


## The lab XP one robot calibration of the steering encoder earns, on a fresh
## farm; with `degraded` one of the robot's other sensors is out of tolerance, so
## the work is a skip.
func _robot_lab_xp(degraded: bool) -> int:
	var out: Dictionary = { "xp": -1 }
	_run(func(gs: GameStateScript) -> String:
		if _ready_robot(gs) != "":
			return "setup"
		if degraded:
			var bad: DriftingSensor = gs.get_sensor(SENSORS[0])
			bad.error = bad.mpe * 1.5
		var before: int = gs.lab_xp
		var record: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1", true, 0.0, "TR-1")
		out["xp"] = -1 if record.get("refused", false) else gs.lab_xp - before
		return "")
	return int(out["xp"])
