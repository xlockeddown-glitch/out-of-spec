extends RefCounted
## Slice 168: bench mini-game difficulty tiers, hand-calibration score paths,
## threshold boundaries, and robot-score paths not covered by test_robots.gd.
## Restores GameClock.elapsed_days and MinigameSettings state; frees all nodes.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const ZERO_SCENE: String = "res://ui/minigames/set_the_zero.tscn"
const HOLD_SCENE: String = "res://ui/minigames/hold_the_reading.tscn"
const FIXED_SCENE: String = "res://ui/minigames/fixed_points.tscn"
const PUMP_SCENE: String = "res://ui/minigames/pump_to_points.tscn"
const SETTINGS_PATH: String = "user://test_bench_scores_settings.cfg"

const ROBOT_STANDARD: String = "torque_standard"
const ROBOT_SENSORS: Array[String] = [
	"robot_joint_encoder@TR-1",
	"robot_grip_torque@TR-1",
	"robot_tank_pressure@TR-1",
	"robot_soil_probe@TR-1",
]


func _run(body: Callable) -> String:
	var saved_days: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.0
	var gs: GameStateScript = GameStateScript.new()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.build_registry()
	gs.credits = 100000
	gs.crystal_ore = 100
	gs.optical_silk_spools = 3
	gs._spool_species.assign([&"a", &"b", &"c"])
	gs.tier1_unlocked = true
	var out: Variant = body.call(gs)
	var problem: String = out if out is String else "The test stopped early or did not return a String."
	gs.free()
	GameClock.elapsed_days = saved_days
	return problem


func _own_standard(gs: GameStateScript, id: String) -> void:
	gs.owned_standards[id] = 0
	var sensor: DriftingSensor = gs.get_sensor(id)
	if sensor != null:
		sensor.cal_due_day = 1000
		sensor.error = 0.0
	gs.certificates[id] = { "id": "TEST-" + id, "standard_id": id }


func _ready_robot(gs: GameStateScript) -> String:
	for std_id: String in [ROBOT_STANDARD, "rotary_table", "reference_gauge", "field_meter_dc", "pressure_controller", "humidity_generator"]:
		_own_standard(gs, std_id)
	var build_err: String = gs.build_robot("trellis")
	if build_err != "":
		return "build_robot failed: %s" % build_err
	GameClock.elapsed_days = 7.0
	gs._finish_robot_builds(8)
	for id: String in ROBOT_SENSORS:
		var rec: Dictionary = gs.calibrate(id)
		if rec.get("refused", false) or rec.get("result", "") != CalUncertainty.PASS or not rec.get("traceable", false):
			return "robot sensor %s failed commissioning cal: %s" % [id, rec]
	var rel_err: String = gs.release_robot("TR-1")
	if rel_err != "":
		return "release_robot failed: %s" % rel_err
	for id: String in ROBOT_SENSORS:
		gs.get_sensor(id).error = 0.0
	return ""


func _grade_rank(name: String) -> int:
	match name:
		"Reference":
			return 3
		"Fine":
			return 2
		"Good":
			return 1
		"Standard":
			return 0
	return -1


## Difficulty tiers map to expected factors, thresholds are invariant across modes,
## and harder settings never give a better score or grade for the same play.
func test_difficulty_tiers_and_monotonic_play() -> String:
	var mode := MinigameSettings.Mode
	var kept_path: String = MinigameSettings.path
	MinigameSettings.path = SETTINGS_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	MinigameSettings._file = null

	var problem: String = ""
	var expected_sweet: Dictionary = {
		mode.RELAXED: 1.5,
		mode.STANDARD: 1.0,
		mode.SHARP: 0.75,
		mode.OFF: 1.0,
	}
	var expected_speed: Dictionary = {
		mode.RELAXED: 0.7,
		mode.STANDARD: 1.0,
		mode.SHARP: 1.2,
		mode.OFF: 1.0,
	}
	for m: int in mode.values():
		if not expected_sweet.has(m) or not expected_speed.has(m):
			problem = "Unhandled MinigameSettings.Mode %d." % m
			break
		if not is_equal_approx(MinigameSettings.sweet_factor(m), expected_sweet[m]):
			problem = "Mode %d sweet_factor: got %s, expected %s." % [m, MinigameSettings.sweet_factor(m), expected_sweet[m]]
			break
		if not is_equal_approx(MinigameSettings.speed_factor(m), expected_speed[m]):
			problem = "Mode %d speed_factor: got %s, expected %s." % [m, MinigameSettings.speed_factor(m), expected_speed[m]]
			break
		if str(MinigameSettings.MODE_NAMES.get(m, "")) == "":
			problem = "Mode %d missing from MODE_NAMES." % m
			break

	# Difficulty ordering: Relaxed is wider and slower than Standard, Sharp is narrower and faster.
	if problem == "":
		if MinigameSettings.sweet_factor(mode.RELAXED) <= MinigameSettings.sweet_factor(mode.STANDARD) \
				or MinigameSettings.sweet_factor(mode.STANDARD) <= MinigameSettings.sweet_factor(mode.SHARP):
			problem = "sweet_factor must decrease from Relaxed to Standard to Sharp."
		elif MinigameSettings.speed_factor(mode.RELAXED) >= MinigameSettings.speed_factor(mode.STANDARD) \
				or MinigameSettings.speed_factor(mode.STANDARD) >= MinigameSettings.speed_factor(mode.SHARP):
			problem = "speed_factor must increase from Relaxed to Standard to Sharp."

	# Grade thresholds do not shift with MinigameSettings.mode().
	if problem == "":
		for m: int in [mode.RELAXED, mode.STANDARD, mode.SHARP, mode.OFF]:
			MinigameSettings.set_mode(m)
			if MinigameSettings.mode() != m:
				problem = "set_mode(%d) did not persist." % m
				break
			if MinigameScore.grade_name(95) != "Reference" or MinigameScore.grade_name(80) != "Fine" \
					or MinigameScore.grade_name(60) != "Good" or MinigameScore.grade_name(59) != "Standard":
				problem = "Grade thresholds changed under mode %d." % m
				break

	# Same off-center play across Relaxed -> Standard -> Sharp: harder never gives a better score or grade.
	if problem == "":
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var zero: SetTheZero = (load(ZERO_SCENE) as PackedScene).instantiate()
		var fixed: FixedPoints = (load(FIXED_SCENE) as PackedScene).instantiate()
		var pump: PumpToPoints = (load(PUMP_SCENE) as PackedScene).instantiate()
		var hold: HoldTheReading = (load(HOLD_SCENE) as PackedScene).instantiate()
		root.add_child(zero)
		root.add_child(fixed)
		root.add_child(pump)
		root.add_child(hold)

		var zero_scores: Array[int] = []
		var fixed_scores: Array[int] = []
		var pump_bands: Array[float] = []
		var hold_bands: Array[float] = []
		for m: int in [mode.RELAXED, mode.STANDARD, mode.SHARP]:
			zero.play(0.0, m, 42)
			zero_scores.append(SetTheZero.score(0.3, 0.04, zero.sweet_half()))
			zero.skip()
			fixed.play(0.0, m, 42)
			fixed_scores.append(FixedPoints.read_score(0.06, fixed.sweet_half()))
			fixed.skip()
			pump.play(0.0, m, 42)
			pump_bands.append(pump.band())
			pump.skip()
			hold.play(0.0, m, 42)
			hold_bands.append(hold.band())
			hold.skip()

		for i: int in [0, 1]:
			if zero_scores[i] < zero_scores[i + 1] or _grade_rank(MinigameScore.grade_name(zero_scores[i])) < _grade_rank(MinigameScore.grade_name(zero_scores[i + 1])):
				problem = "SetTheZero harder mode scored better for same stop: %s." % [zero_scores]
				break
			if fixed_scores[i] < fixed_scores[i + 1] or _grade_rank(MinigameScore.grade_name(fixed_scores[i])) < _grade_rank(MinigameScore.grade_name(fixed_scores[i + 1])):
				problem = "FixedPoints harder mode scored better for same offset: %s." % [fixed_scores]
				break
			if pump_bands[i] <= pump_bands[i + 1]:
				problem = "PumpToPoints harder mode did not narrow band: %s." % [pump_bands]
				break
			if hold_bands[i] <= hold_bands[i + 1]:
				problem = "HoldTheReading harder mode did not narrow band: %s." % [hold_bands]
				break
		if problem == "" and (zero_scores[0] <= zero_scores[2] or fixed_scores[0] <= fixed_scores[2]):
			problem = "Relaxed must strictly beat Sharp on an off-center stop: zero=%s fixed=%s." % [zero_scores, fixed_scores]

		root.remove_child(zero)
		root.remove_child(fixed)
		root.remove_child(pump)
		root.remove_child(hold)
		zero.free()
		fixed.free()
		pump.free()
		hold.free()

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	MinigameSettings.path = kept_path
	MinigameSettings._file = null
	return problem


## Exact threshold boundaries for grades, residual/operator/XP factors, bonuses, and SetTheZero.score.
func test_threshold_boundaries() -> String:
	var cases: Array[Array] = [
		# [score, grade_name, is_graded, residual, xp, quest_bonus, job_bonus, earns_line]
		[MinigameScore.SKIPPED, "Standard", false, 1.0, 1.0, 0.0, 0.0, false],
		[0, "Standard", false, 1.0, 1.0, 0.0, 0.0, false],
		[59, "Standard", false, 1.0, 1.0, 0.0, 0.0, false],
		[60, "Good", true, 0.8, 1.15, 0.0, 0.0, false],
		[79, "Good", true, 0.8, 1.15, 0.0, 0.0, false],
		[80, "Fine", true, 0.6, 1.3, 0.1, 0.1, false],
		[94, "Fine", true, 0.6, 1.3, 0.1, 0.1, false],
		[95, "Reference", true, 0.4, 1.5, 0.2, 0.2, true],
		[100, "Reference", true, 0.4, 1.5, 0.2, 0.2, true],
	]
	for row: Array in cases:
		var s: int = int(row[0])
		if MinigameScore.grade_name(s) != str(row[1]):
			return "Score %d grade_name: got '%s', expected '%s'." % [s, MinigameScore.grade_name(s), row[1]]
		if MinigameScore.is_graded(s) != bool(row[2]):
			return "Score %d is_graded: got %s, expected %s." % [s, MinigameScore.is_graded(s), row[2]]
		if not is_equal_approx(MinigameScore.residual_factor(s), float(row[3])):
			return "Score %d residual_factor: got %s, expected %s." % [s, MinigameScore.residual_factor(s), row[3]]
		if not is_equal_approx(MinigameScore.operator_factor(s), float(row[3])):
			return "Score %d operator_factor: got %s, expected %s." % [s, MinigameScore.operator_factor(s), row[3]]
		if not is_equal_approx(MinigameScore.xp_factor(s), float(row[4])):
			return "Score %d xp_factor: got %s, expected %s." % [s, MinigameScore.xp_factor(s), row[4]]
		if not is_equal_approx(MinigameScore.quest_bonus(s), float(row[5])):
			return "Score %d quest_bonus: got %s, expected %s." % [s, MinigameScore.quest_bonus(s), row[5]]
		if not is_equal_approx(MinigameScore.job_bonus(s), float(row[6])):
			return "Score %d job_bonus: got %s, expected %s." % [s, MinigameScore.job_bonus(s), row[6]]
		if MinigameScore.earns_line(s) != bool(row[7]):
			return "Score %d earns_line: got %s, expected %s." % [s, MinigameScore.earns_line(s), row[7]]

	# SetTheZero sweet-spot edge and miss-limit boundary.
	var sweet: float = 0.03
	if SetTheZero.score(0.3, sweet, sweet) != SetTheZero.SWEET_SCORE:
		return "Exact sweet-spot edge must score %d." % SetTheZero.SWEET_SCORE
	if SetTheZero.score(0.3, sweet * 1.001, sweet) >= SetTheZero.SWEET_SCORE:
		return "Just outside sweet-spot edge must score below %d." % SetTheZero.SWEET_SCORE
	if SetTheZero.score(0.3, sweet * SetTheZero.MISS_AT, sweet) != 0:
		return "At MISS_AT half-widths, score must be 0."
	return ""


## Hand calibration score paths (perfect, good, poor, skipped):
## checks record grade, residual scale / as_left, and Calibration + Lab XP scaling.
func test_hand_calibration_score_paths() -> String:
	return _run(_check_hand_score_paths)


func _check_hand_score_paths(gs: GameStateScript) -> String:
	var id: String = gs.STEERING_ID
	var sensor: DriftingSensor = gs.get_sensor(id)
	var std_sensor: DriftingSensor = gs.get_sensor(sensor.calibrated_by)
	if sensor == null or std_sensor == null:
		return "Missing steering encoder or standard."
	std_sensor.error = 0.0
	var base_rng_state: int = sensor._rng.state

	var base_player_xp: int = int(DataManager.get_record(&"skills", "calibrate_player", "xp_sources").get("xp", 0))
	var base_lab_xp: int = int(DataManager.get_record(&"skills", "lab_calibration", "lab_xp_sources").get("xp", 0))
	if base_player_xp <= 0 or base_lab_xp <= 0:
		return "Expected positive base XP for calibrate_player and lab_calibration."

	var paths: Array[Array] = [
		[MinigameScore.SKIPPED, "", 1.0, 1.0],
		[59, "", 1.0, 1.0],
		[60, "Good", 0.8, 1.15],
		[100, "Reference", 0.4, 1.5],
	]
	var skip_unit_as_left: float = -1.0

	for entry: Array in paths:
		var score: int = int(entry[0])
		var want_grade: String = str(entry[1])
		var want_res: float = float(entry[2])
		var want_xp_scale: float = float(entry[3])

		# Reset sensor service & XP between paths so each path is isolated.
		sensor.error = 0.0
		sensor._rng.state = base_rng_state
		sensor.last_cal_day = -1
		gs.player_skill_xp.clear()
		gs.lab_xp = 0

		MinigameScore.arm(gs, id, score)
		if not is_equal_approx(sensor.next_residual_scale, want_res):
			return "Armed score %d: next_residual_scale was %s, expected %s." % [score, sensor.next_residual_scale, want_res]
		if not is_equal_approx(sensor.next_operator_scale, 1.0):
			return "SetTheZero arm(%d) must keep next_operator_scale at 1.0, got %s." % [score, sensor.next_operator_scale]

		var skill_before: float = gs.skill_factor("as_left_residual", "player_1")
		var cal_before: int = gs.skill_xp("calibration", "player_1")
		var lab_before: int = gs.lab_xp
		var rec: Dictionary = gs.calibrate(id, "player_1")
		if rec.get("refused", false):
			return "Hand calibration for score %d was refused: %s" % [score, rec]

		if want_grade == "":
			if rec.has("grade"):
				return "Score %d must not record a grade, got '%s'." % [score, rec.get("grade")]
		else:
			if rec.get("grade", "") != want_grade:
				return "Score %d recorded grade '%s', expected '%s'." % [score, rec.get("grade", ""), want_grade]

		var unit_as_left: float = absf(float(rec["as_left"])) / skill_before
		if score == MinigameScore.SKIPPED:
			skip_unit_as_left = unit_as_left
			if skip_unit_as_left <= 0.0:
				return "Test needs non-zero as_left residual on skip."
		elif not is_equal_approx(unit_as_left, skip_unit_as_left * want_res):
			return "Score %d as_left unit %s, expected %s * %s." % [score, unit_as_left, skip_unit_as_left, want_res]

		if not is_equal_approx(sensor.next_residual_scale, 1.0) or sensor.next_score != MinigameScore.SKIPPED:
			return "Score %d did not disarm sensor after calibrate()." % score

		var cal_gain: int = gs.skill_xp("calibration", "player_1") - cal_before
		var lab_gain: int = gs.lab_xp - lab_before
		var want_cal_min: int = roundi(base_player_xp * want_xp_scale)
		var want_lab: int = roundi(base_lab_xp * want_xp_scale)
		if cal_gain < want_cal_min:
			return "Score %d calibration XP gain %d < expected %d." % [score, cal_gain, want_cal_min]
		if lab_gain != want_lab:
			return "Score %d lab XP gain %d != expected %d." % [score, lab_gain, want_lab]

	# Hold the Reading unit (hygrometer): arm() scales next_operator_scale, not next_residual_scale.
	var hygro: DriftingSensor = gs.get_sensor(gs.HYGROMETER_ID)
	for h_score: int in [MinigameScore.SKIPPED, 59, 60, 100]:
		MinigameScore.arm(gs, gs.HYGROMETER_ID, h_score)
		if not is_equal_approx(hygro.next_residual_scale, 1.0):
			return "Hygrometer arm(%d) must keep next_residual_scale at 1.0." % h_score
		if not is_equal_approx(hygro.next_operator_scale, MinigameScore.operator_factor(h_score)):
			return "Hygrometer arm(%d) operator scale mismatch." % h_score
		MinigameScore.disarm(gs, gs.HYGROMETER_ID)

	return ""


## Robot-score paths not covered by test_robots.gd:
## - each instrument role (external unit, Hold-the-Reading unit, robot's own sensor, bench-calibratable standard)
## - with vs without residual effect (and Hold-the-Reading operator scale forced to 1.0)
## - robot never gives a grade above Good even if higher player score was armed.
func test_robot_roles_and_residual_effect() -> String:
	return _run(_check_robot_roles)


func _check_robot_roles(gs: GameStateScript) -> String:
	var setup_err: String = _ready_robot(gs)
	if setup_err != "":
		return setup_err

	# 1. External Set-the-Zero unit (STEERING_ID): even with 100 armed, robot caps at Good (ROBOT_SCORE).
	MinigameScore.arm(gs, gs.STEERING_ID, 100)
	var unit_rec: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1", true, 0.0, "TR-1")
	if unit_rec.get("refused", false) or unit_rec.get("grade", "") != "Good":
		return "Robot on external unit must grade Good (never Reference): %s" % [unit_rec]

	# 2. Hold-the-Reading unit (HYGROMETER_ID): robot gets Good residual factor, operator_scale is NOT applied.
	var hygro: DriftingSensor = gs.get_sensor(gs.HYGROMETER_ID)
	hygro.error = 0.0
	var plain_budget: Dictionary = gs.calibration_budget(gs.HYGROMETER_ID, "player_1", true)
	MinigameScore.arm(gs, gs.HYGROMETER_ID, 100)
	var hygro_rec: Dictionary = gs.calibrate(gs.HYGROMETER_ID, "player_1", true, 0.0, "TR-1")
	if hygro_rec.get("refused", false) or hygro_rec.get("grade", "") != "Good":
		return "Robot on hygrometer must grade Good: %s" % [hygro_rec]
	if not is_equal_approx(float(hygro_rec["tur"]), float(plain_budget["tur"])):
		return "Robot on hygrometer must not use player's operator_scale: tur=%s vs plain=%s." % [hygro_rec["tur"], plain_budget["tur"]]
	if not is_equal_approx(hygro.next_operator_scale, 1.0) or not is_equal_approx(hygro.next_residual_scale, 1.0):
		return "Hygrometer next_* scales must be neutral after robot calibrate()."

	# 3. Robot's own sensor (robot_joint_encoder@TR-1): role is unit, gets Good grade.
	var own_id: String = ROBOT_SENSORS[0]
	var own_rec: Dictionary = gs.calibrate(own_id, "player_1", true, 0.0, "TR-1")
	if own_rec.get("refused", false) or own_rec.get("grade", "") != "Good":
		return "Robot calibrating its own sensor must grade Good: %s" % [own_rec]

	# 4. Bench-calibratable standard (reference_gauge against pressure_controller):
	#    NOT refused, but sensor.role == "standard" disables robot_score/residual -> no grade, unscaled as_left, no cert grade.
	var ref_id: String = "reference_gauge"
	var ref_sensor: DriftingSensor = gs.get_sensor(ref_id)
	var rng_state: int = ref_sensor._rng.state
	ref_sensor.error = 0.0
	var ref_skip: Dictionary = gs.calibrate(ref_id, "player_1", true, 0.0, "")
	ref_sensor._rng.state = rng_state
	ref_sensor.error = 0.0
	var ref_robot: Dictionary = gs.calibrate(ref_id, "player_1", true, 0.0, "TR-1")
	if ref_skip.get("refused", false) or ref_robot.get("refused", false):
		return "Bench-calibratable standard must not be refused: %s / %s" % [ref_skip, ref_robot]
	if ref_robot.has("grade"):
		return "Robot on a standard must never record a grade: %s" % [ref_robot]
	if gs.certificates.get(ref_id, {}).has("grade"):
		return "Robot on a standard must not put a grade on its certificate: %s" % [gs.certificates.get(ref_id, {})]
	if not is_equal_approx(float(ref_robot["as_left"]), float(ref_skip["as_left"])):
		return "Robot on a standard must not apply residual scale: %s vs %s" % [ref_robot["as_left"], ref_skip["as_left"]]

	# 5. Robot calibration never awards personal Calibration XP.
	var cal_xp_before: int = gs.skill_xp("calibration", "player_1")
	var rob_xp_before: int = gs.skill_xp("robotics", "player_1")
	gs.get_sensor(gs.STEERING_ID).last_cal_day = -1
	var xp_rec: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1", true, 0.0, "TR-1")
	if xp_rec.get("refused", false):
		return "Steering cal refused: %s" % [xp_rec]
	if gs.skill_xp("calibration", "player_1") != cal_xp_before:
		return "Robot calibration must not award personal Calibration XP."
	# Robotics XP goes only for an instrument that is itself a robot's part
	# (GameState._xp_after_calibration); the steering sensor is not.
	if gs.robot_of(gs.STEERING_ID) == "" and gs.skill_xp("robotics", "player_1") != rob_xp_before:
		return "Robot work on a non-robot instrument must not award Robotics XP."

	# 6. MinigameScore.robot_score never exceeds ROBOT_SCORE (Good) for any input.
	for oot: int in [-5, -1, 0, 1, 2, 100]:
		var rs: int = MinigameScore.robot_score(oot)
		if rs > MinigameScore.ROBOT_SCORE or _grade_rank(MinigameScore.grade_name(rs)) > _grade_rank("Good"):
			return "robot_score(%d) exceeded Good: %d (%s)" % [oot, rs, MinigameScore.grade_name(rs)]

	return ""
