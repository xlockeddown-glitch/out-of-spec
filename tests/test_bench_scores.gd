extends RefCounted
## Slice 168: bench mini-game difficulty tiers, hand-calibration score paths,
## threshold boundaries, and robot-score paths not covered by test_robots.gd.
## Restores GameClock.elapsed_days and MinigameSettings state (path and mode);
## frees all nodes even when a step stops early.

const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ZERO_SCENE: String = "res://ui/minigames/set_the_zero.tscn"
const HOLD_SCENE: String = "res://ui/minigames/hold_the_reading.tscn"
const FIXED_SCENE: String = "res://ui/minigames/fixed_points.tscn"
const PUMP_SCENE: String = "res://ui/minigames/pump_to_points.tscn"
const SETTINGS_PATH: String = "user://test_bench_scores_settings.cfg"
const STOPPED_EARLY: String = "The test stopped early or did not return a String."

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
	var problem: String = out if out is String else STOPPED_EARLY
	gs.free()
	GameClock.elapsed_days = saved_days
	return problem


## Points MinigameSettings at a throwaway file, runs `body(nodes)`, then frees every
## node it put in `nodes`, deletes the file, and puts back the path and the mode
## that were set before, even when the body stopped early.
func _with_settings(body: Callable) -> String:
	var kept_path: String = MinigameSettings.path
	var kept_mode: int = MinigameSettings.mode()
	var nodes: Array = []
	MinigameSettings.path = SETTINGS_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	MinigameSettings._file = null
	var out: Variant = body.call(nodes)
	var problem: String = out if out is String else STOPPED_EARLY
	for item: Variant in nodes:
		if is_instance_valid(item):
			var node: Node = item
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	MinigameSettings.path = kept_path
	MinigameSettings._file = null
	if MinigameSettings.mode() != kept_mode:
		MinigameSettings.set_mode(kept_mode)
	return problem


## Instantiates a game scene under the root and records it in `nodes` for _with_settings to free.
func _spawn(nodes: Array, scene_path: String) -> Node:
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		return null
	var node: Node = packed.instantiate()
	nodes.append(node)
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	return node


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
		var robot_sensor: DriftingSensor = gs.get_sensor(id)
		if robot_sensor == null:
			return "Missing robot sensor %s." % id
		robot_sensor.error = 0.0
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


## The grade a score has by the design's thresholds (95 / 80 / 60), written out
## here and not read from MinigameScore.GRADES.
func _grade_by_threshold(score: int) -> String:
	if score >= 95:
		return "Reference"
	if score >= 80:
		return "Fine"
	if score >= 60:
		return "Good"
	return "Standard"


## Calibration XP a traceable, in-service calibration record earns its performer:
## calibrate_player, plus calibrate_found_oot when the as-found was out of
## tolerance, each times the standard's tier scale and the score's xp factor.
func _want_cal_xp(gs: GameStateScript, rec: Dictionary, score: int) -> int:
	var scale: float = gs.calibration_xp_scale(str(rec.get("standard_id", ""))) * MinigameScore.xp_factor(score)
	var want: int = roundi(float(DataManager.get_record(&"skills", "calibrate_player", "xp_sources").get("xp", 0)) * scale)
	if not rec["as_found_in_tolerance"]:
		want += roundi(float(DataManager.get_record(&"skills", "calibrate_found_oot", "xp_sources").get("xp", 0)) * scale)
	return want


## Lab XP the same record earns: lab_calibration times the tier scale, the xp
## factor and the lab's size.
func _want_lab_xp(gs: GameStateScript, rec: Dictionary, score: int) -> int:
	var scale: float = gs.calibration_xp_scale(str(rec.get("standard_id", ""))) * MinigameScore.xp_factor(score)
	var base: float = float(DataManager.get_record(&"skills", "lab_calibration", "lab_xp_sources").get("xp", 0))
	return roundi(base * scale * gs.lab_xp_scale())


## Calibrates `id` with the sensor's random stream put back to `rng_state`, and
## returns the record plus "unit_as_left": |as_left| over the as_left_residual
## skill factor, so two calls compare the residual factor alone.
func _unit_as_left(gs: GameStateScript, id: String, performer: String, robot_id: String, rng_state: int) -> Dictionary:
	var sensor: DriftingSensor = gs.get_sensor(id)
	if sensor == null:
		return {"refused": true, "reason": "Missing sensor %s." % id}
	sensor._rng.state = rng_state
	sensor.error = 0.0
	sensor.last_cal_day = -1
	var skill: float = gs.skill_factor("as_left_residual", performer)
	var rec: Dictionary = gs.calibrate(id, performer, true, 0.0, robot_id)
	var out: Dictionary = rec.duplicate()
	if not rec.get("refused", false) and skill > 0.0:
		out["unit_as_left"] = absf(float(rec["as_left"])) / skill
	return out


## Difficulty tiers map to expected factors, and harder settings never give a
## better score or grade for the same play. Settings state is restored after.
func test_difficulty_tiers_and_monotonic_play() -> String:
	return _with_settings(_check_tiers)


func _check_tiers(nodes: Array) -> String:
	var mode := MinigameSettings.Mode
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
			return "Unhandled MinigameSettings.Mode %d." % m
		if not is_equal_approx(MinigameSettings.sweet_factor(m), expected_sweet[m]):
			return "Mode %d sweet_factor: got %s, expected %s." % [m, MinigameSettings.sweet_factor(m), expected_sweet[m]]
		if not is_equal_approx(MinigameSettings.speed_factor(m), expected_speed[m]):
			return "Mode %d speed_factor: got %s, expected %s." % [m, MinigameSettings.speed_factor(m), expected_speed[m]]
		if str(MinigameSettings.MODE_NAMES.get(m, "")) == "":
			return "Mode %d missing from MODE_NAMES." % m

	# Difficulty ordering: Relaxed is wider and slower than Standard, Sharp is narrower and faster.
	if MinigameSettings.sweet_factor(mode.RELAXED) <= MinigameSettings.sweet_factor(mode.STANDARD) \
			or MinigameSettings.sweet_factor(mode.STANDARD) <= MinigameSettings.sweet_factor(mode.SHARP):
		return "sweet_factor must decrease from Relaxed to Standard to Sharp."
	if MinigameSettings.speed_factor(mode.RELAXED) >= MinigameSettings.speed_factor(mode.STANDARD) \
			or MinigameSettings.speed_factor(mode.STANDARD) >= MinigameSettings.speed_factor(mode.SHARP):
		return "speed_factor must increase from Relaxed to Standard to Sharp."

	for m: int in [mode.RELAXED, mode.STANDARD, mode.SHARP, mode.OFF]:
		MinigameSettings.set_mode(m)
		if MinigameSettings.mode() != m:
			return "set_mode(%d) did not persist." % m

	var zero: SetTheZero = _spawn(nodes, ZERO_SCENE) as SetTheZero
	var fixed: FixedPoints = _spawn(nodes, FIXED_SCENE) as FixedPoints
	var pump: PumpToPoints = _spawn(nodes, PUMP_SCENE) as PumpToPoints
	var hold: HoldTheReading = _spawn(nodes, HOLD_SCENE) as HoldTheReading
	if zero == null or fixed == null or pump == null or hold == null:
		return "A mini-game scene did not load."

	# Same off-center play across Relaxed -> Standard -> Sharp, with each game started
	# from the mode the settings file holds: harder never gives a better score or grade.
	var zero_scores: Array[int] = []
	var fixed_scores: Array[int] = []
	var pump_bands: Array[float] = []
	var hold_bands: Array[float] = []
	for m: int in [mode.RELAXED, mode.STANDARD, mode.SHARP]:
		MinigameSettings.set_mode(m)
		var played_mode: int = MinigameSettings.mode()
		zero.play(0.0, played_mode, 42)
		zero_scores.append(SetTheZero.score(0.3, 0.04, zero.sweet_half()))
		zero.skip()
		fixed.play(0.0, played_mode, 42)
		fixed_scores.append(FixedPoints.read_score(0.06, fixed.sweet_half()))
		fixed.skip()
		pump.play(0.0, played_mode, 42)
		pump_bands.append(pump.band())
		pump.skip()
		hold.play(0.0, played_mode, 42)
		hold_bands.append(hold.band())
		hold.skip()

	for i: int in [0, 1]:
		if zero_scores[i] < zero_scores[i + 1] or _grade_rank(MinigameScore.grade_name(zero_scores[i])) < _grade_rank(MinigameScore.grade_name(zero_scores[i + 1])):
			return "SetTheZero harder mode scored better for same stop: %s." % [zero_scores]
		if fixed_scores[i] < fixed_scores[i + 1] or _grade_rank(MinigameScore.grade_name(fixed_scores[i])) < _grade_rank(MinigameScore.grade_name(fixed_scores[i + 1])):
			return "FixedPoints harder mode scored better for same offset: %s." % [fixed_scores]
		if pump_bands[i] <= pump_bands[i + 1]:
			return "PumpToPoints harder mode did not narrow band: %s." % [pump_bands]
		if hold_bands[i] <= hold_bands[i + 1]:
			return "HoldTheReading harder mode did not narrow band: %s." % [hold_bands]
	if zero_scores[0] <= zero_scores[2] or fixed_scores[0] <= fixed_scores[2]:
		return "Relaxed must strictly beat Sharp on an off-center stop: zero=%s fixed=%s." % [zero_scores, fixed_scores]
	# The grade a real play result gets does not depend on the mode it was played in.
	for score: int in zero_scores + fixed_scores:
		if MinigameScore.grade_name(score) != _grade_by_threshold(score):
			return "Score %d graded '%s', thresholds say '%s'." % [score, MinigameScore.grade_name(score), _grade_by_threshold(score)]

	# Offset sweep inside each mode: a bigger miss never scores higher.
	var multiples: Array[float] = [0.0, 0.5, 1.0, 1.001, 2.0, 4.0, 7.9, 8.0, 10.0]
	for m: int in [mode.RELAXED, mode.STANDARD, mode.SHARP]:
		MinigameSettings.set_mode(m)
		zero.play(0.0, MinigameSettings.mode(), 42)
		var zero_half: float = zero.sweet_half()
		zero.skip()
		fixed.play(0.0, MinigameSettings.mode(), 42)
		var fixed_half: float = fixed.sweet_half()
		fixed.skip()
		var last_zero: int = 101
		var last_fixed: int = 101
		for k: float in multiples:
			# Coarse stop 0.5 is the widest reach, so no stop in this sweep is clamped.
			var z: int = SetTheZero.score(0.5, zero_half * k, zero_half)
			var f: int = FixedPoints.read_score(fixed_half * k, fixed_half)
			if z > last_zero:
				return "SetTheZero in mode %d: score rose to %d at %s half-widths (was %d)." % [m, z, k, last_zero]
			if f > last_fixed:
				return "FixedPoints in mode %d: score rose to %d at %s half-widths (was %d)." % [m, f, k, last_fixed]
			last_zero = z
			last_fixed = f
		if SetTheZero.score(0.5, 0.0, zero_half) != 100 or SetTheZero.score(0.5, zero_half * 8.0, zero_half) != 0:
			return "SetTheZero in mode %d must run from 100 at center to 0 at MISS_AT." % m
		if FixedPoints.read_score(0.0, fixed_half) != 100 or FixedPoints.read_score(fixed_half * 8.0, fixed_half) != 0:
			return "FixedPoints in mode %d must run from 100 at center to 0 at MISS_AT." % m

	# Hold the Reading: more time inside the bracket never scores lower, end to end.
	var last_hold: int = -1
	for inside: float in [0.0, 3.0, 6.0, 9.0, 12.0]:
		var h: int = HoldTheReading.score(inside, HoldTheReading.RUN_S)
		if h < last_hold:
			return "HoldTheReading score fell to %d at %s s inside (was %d)." % [h, inside, last_hold]
		last_hold = h
	if HoldTheReading.score(0.0) != 0 or HoldTheReading.score(HoldTheReading.RUN_S) != MinigameScore.MAX_SCORE:
		return "HoldTheReading must score 0 with no time inside and %d with all of it." % MinigameScore.MAX_SCORE

	# Pump to Points: more time in the band for the same time out never scores lower.
	var last_pump: int = -1
	for inside: float in [0.0, 0.25, 0.5, 1.0, 1.5, 3.0]:
		var p: int = PumpToPoints.point_score(inside, 1.0)
		if p < last_pump:
			return "PumpToPoints score fell to %d at %s s inside (was %d)." % [p, inside, last_pump]
		last_pump = p
	if PumpToPoints.point_score(0.0, 1.0) != 0 or PumpToPoints.point_score(0.0, 0.0) != 0:
		return "PumpToPoints must score 0 with no time inside the band."
	if PumpToPoints.point_score(3.0, 1.0) <= PumpToPoints.point_score(0.0, 1.0) or PumpToPoints.point_score(3.0, 0.0) != MinigameScore.MAX_SCORE:
		return "PumpToPoints must rise with time inside and reach %d with no time outside." % MinigameScore.MAX_SCORE
	return ""


## The SKIPPED path the bench takes when no game was played (also what it passes under
## Mode.OFF, whose gate lives in cal_bench_ui.gd and main_farm.gd and needs their scenes):
## no grade, no residual scaling and the plain XP.
func test_skipped_score_calibration_path() -> String:
	return _run(_check_skipped_path)


func _check_skipped_path(gs: GameStateScript) -> String:
	var id: String = gs.STEERING_ID
	var sensor: DriftingSensor = gs.get_sensor(id)
	if sensor == null:
		return "Missing steering encoder."
	_own_standard(gs, sensor.calibrated_by)
	MinigameScore.arm(gs, id, MinigameScore.SKIPPED)
	if not is_equal_approx(sensor.next_residual_scale, 1.0) or sensor.next_score != MinigameScore.SKIPPED:
		return "arm(SKIPPED) must leave the sensor neutral."
	var cal_before: int = gs.skill_xp("calibration", "player_1")
	var lab_before: int = gs.lab_xp
	sensor.last_cal_day = -1
	var rec: Dictionary = gs.calibrate(id, "player_1")
	if rec.get("refused", false) or not rec.get("traceable", false):
		return "SKIPPED calibration must go through and be traceable: %s" % [rec]
	if rec.has("grade"):
		return "A SKIPPED score must not record a grade: %s" % [rec]
	var cal_gain: int = gs.skill_xp("calibration", "player_1") - cal_before
	if cal_gain != _want_cal_xp(gs, rec, MinigameScore.SKIPPED):
		return "SKIPPED calibration XP gain %d, expected %d." % [cal_gain, _want_cal_xp(gs, rec, MinigameScore.SKIPPED)]
	if gs.lab_xp - lab_before != _want_lab_xp(gs, rec, MinigameScore.SKIPPED):
		return "SKIPPED lab XP gain %d, expected %d." % [gs.lab_xp - lab_before, _want_lab_xp(gs, rec, MinigameScore.SKIPPED)]
	return ""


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

	# SetTheZero sweet-spot edge and miss-limit boundary. SWEET_SCORE is 95 and MISS_AT 8
	# half-widths; the line falls from 95 at 1 half-width to 0 at MISS_AT, floored.
	var sweet: float = 0.03
	var sweet_score: int = SetTheZero.SWEET_SCORE
	if SetTheZero.score(0.3, sweet, sweet) != sweet_score:
		return "Exact sweet-spot edge must score %d." % sweet_score
	# 1.001 half-widths: floor(95 - 0.001 * 95 / 7) = 94, one under the edge.
	if SetTheZero.score(0.3, sweet * 1.001, sweet) != sweet_score - 1:
		return "Just outside the sweet-spot edge must score %d, got %d." % [sweet_score - 1, SetTheZero.score(0.3, sweet * 1.001, sweet)]
	if SetTheZero.score(0.3, sweet * SetTheZero.MISS_AT, sweet) != 0:
		return "At MISS_AT half-widths, score must be 0."
	# 7.9 half-widths: floor(95 - 6.9 * 95 / 7) = floor(1.357) = 1, just inside the cut-off.
	var inside: int = SetTheZero.score(0.3, sweet * (SetTheZero.MISS_AT - 0.1), sweet)
	if inside != 1:
		return "Just inside MISS_AT (7.9 half-widths) must score 1, got %d." % inside
	var fixed_inside: int = FixedPoints.read_score(sweet * (SetTheZero.MISS_AT - 0.1), sweet)
	if fixed_inside != 1 or FixedPoints.read_score(sweet * SetTheZero.MISS_AT, sweet) != 0:
		return "FixedPoints must score 1 at 7.9 half-widths and 0 at MISS_AT, got %d." % fixed_inside
	return ""


## Hand calibration score paths (perfect, good, poor, skipped):
## checks record grade, residual scale / as_left, and Calibration + Lab XP scaling.
func test_hand_calibration_score_paths() -> String:
	return _run(_check_hand_score_paths)


func _check_hand_score_paths(gs: GameStateScript) -> String:
	var id: String = gs.STEERING_ID
	var sensor: DriftingSensor = gs.get_sensor(id)
	if sensor == null:
		return "Missing steering encoder."
	var std_sensor: DriftingSensor = gs.get_sensor(sensor.calibrated_by)
	if std_sensor == null:
		return "Missing steering encoder standard."
	_own_standard(gs, sensor.calibrated_by)
	var base_rng_state: int = sensor._rng.state

	var base_player_xp: int = int(DataManager.get_record(&"skills", "calibrate_player", "xp_sources").get("xp", 0))
	var base_lab_xp: int = int(DataManager.get_record(&"skills", "lab_calibration", "lab_xp_sources").get("xp", 0))
	if base_player_xp <= 0 or base_lab_xp <= 0:
		return "Expected positive base XP for calibrate_player and lab_calibration."

	var paths: Array[Array] = [
		[MinigameScore.SKIPPED, "", 1.0],
		[59, "", 1.0],
		[60, "Good", 0.8],
		[100, "Reference", 0.4],
	]
	var skip_unit_as_left: float = -1.0

	for entry: Array in paths:
		var score: int = int(entry[0])
		var want_grade: String = str(entry[1])
		var want_res: float = float(entry[2])

		# Reset sensor service & XP between paths so each path is isolated.
		sensor.error = 0.0
		std_sensor.error = 0.0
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
		if not rec.get("traceable", false):
			return "Hand calibration for score %d must be traceable to earn XP: %s" % [score, rec]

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
		if cal_gain != _want_cal_xp(gs, rec, score):
			return "Score %d calibration XP gain %d != expected %d." % [score, cal_gain, _want_cal_xp(gs, rec, score)]
		if lab_gain != _want_lab_xp(gs, rec, score):
			return "Score %d lab XP gain %d != expected %d." % [score, lab_gain, _want_lab_xp(gs, rec, score)]
		# The scale really moves the XP: base 50 at no grade, more at Good and Reference.
		if score == 100 and cal_gain <= roundi(base_player_xp * gs.calibration_xp_scale(str(rec["standard_id"]))):
			return "A Reference score must earn more Calibration XP than a skip (%d)." % cal_gain

	# Hold the Reading unit (hygrometer): arm() scales next_operator_scale, not next_residual_scale.
	var hygro: DriftingSensor = gs.get_sensor(gs.HYGROMETER_ID)
	if hygro == null:
		return "Missing hygrometer."
	for h_score: int in [MinigameScore.SKIPPED, 59, 60, 100]:
		MinigameScore.arm(gs, gs.HYGROMETER_ID, h_score)
		if not is_equal_approx(hygro.next_residual_scale, 1.0):
			return "Hygrometer arm(%d) must keep next_residual_scale at 1.0." % h_score
		if not is_equal_approx(hygro.next_operator_scale, MinigameScore.operator_factor(h_score)):
			return "Hygrometer arm(%d) operator scale mismatch." % h_score
		MinigameScore.disarm(gs, gs.HYGROMETER_ID)

	return ""


## Hold the Reading through calibrate(): the operator scale shrinks the stated U
## (and so raises the stated TUR) and not the as-left residual, the plain TUR
## stays the plain budget's, the grade and XP follow the score, and the arm is used up.
func test_hold_the_reading_calibrate() -> String:
	return _run(_check_hold_calibrate)


func _check_hold_calibrate(gs: GameStateScript) -> String:
	var id: String = gs.HYGROMETER_ID
	var hygro: DriftingSensor = gs.get_sensor(id)
	if hygro == null:
		return "Missing hygrometer."
	_own_standard(gs, hygro.calibrated_by)
	var std_sensor: DriftingSensor = gs.get_sensor(hygro.calibrated_by)
	if std_sensor == null:
		return "Missing hygrometer standard."
	if MinigameScore.game_for(gs, id) != MinigameScore.HOLD_THE_READING:
		return "The hygrometer must play Hold the Reading against %s." % hygro.calibrated_by
	var base_rng_state: int = hygro._rng.state
	var skip_tur: float = -1.0
	var skip_unit_as_left: float = -1.0

	for score: int in [MinigameScore.SKIPPED, 59, 60, 100]:
		hygro.error = 0.0
		std_sensor.error = 0.0
		hygro._rng.state = base_rng_state
		hygro.last_cal_day = -1
		gs.player_skill_xp.clear()
		gs.lab_xp = 0

		var plain: Dictionary = gs.calibration_budget(id, "player_1")
		MinigameScore.arm(gs, id, score)
		var want_scale: float = MinigameScore.operator_factor(score)
		var stated: Dictionary = CalUncertainty.budget(hygro, std_sensor, float(plain["u_op"]) * want_scale, float(plain["u_robot"]))
		var skill_before: float = gs.skill_factor("as_left_residual", "player_1")
		var cal_before: int = gs.skill_xp("calibration", "player_1")
		var lab_before: int = gs.lab_xp
		var rec: Dictionary = gs.calibrate(id, "player_1")
		if rec.get("refused", false) or not rec.get("traceable", false):
			return "Hold the Reading calibration for score %d must go through and be traceable: %s" % [score, rec]

		if not is_equal_approx(float(rec["tur"]), float(stated["tur"])):
			return "Score %d stated TUR %s, expected %s." % [score, rec["tur"], stated["tur"]]
		if not is_equal_approx(float(rec["standard_uncertainty"]), float(stated["expanded_uncertainty"])):
			return "Score %d stated U %s, expected %s." % [score, rec["standard_uncertainty"], stated["expanded_uncertainty"]]
		if not is_equal_approx(float(rec["plain_tur"]), float(plain["tur"])):
			return "Score %d plain_tur %s must stay the plain budget's %s." % [score, rec["plain_tur"], plain["tur"]]
		if score == MinigameScore.SKIPPED:
			skip_tur = float(rec["tur"])
		elif score == 100 and not float(rec["tur"]) > skip_tur:
			return "A Reference hold must raise the stated TUR over a skip (%s vs %s)." % [rec["tur"], skip_tur]

		var want_grade: String = _grade_by_threshold(score) if score >= 60 else ""
		if str(rec.get("grade", "")) != want_grade:
			return "Score %d recorded grade '%s', expected '%s'." % [score, rec.get("grade", ""), want_grade]

		# Hold the Reading does not touch the as-left residual.
		var unit_as_left: float = absf(float(rec["as_left"])) / skill_before
		if score == MinigameScore.SKIPPED:
			skip_unit_as_left = unit_as_left
			if skip_unit_as_left <= 0.0:
				return "Test needs a non-zero as_left residual on skip."
		elif not is_equal_approx(unit_as_left, skip_unit_as_left):
			return "Score %d must not scale the as-left residual: %s vs %s." % [score, unit_as_left, skip_unit_as_left]

		if not is_equal_approx(hygro.next_operator_scale, 1.0) or not is_equal_approx(hygro.next_residual_scale, 1.0) \
				or hygro.next_score != MinigameScore.SKIPPED:
			return "Score %d did not disarm the hygrometer after calibrate()." % score
		if gs.skill_xp("calibration", "player_1") - cal_before != _want_cal_xp(gs, rec, score):
			return "Score %d calibration XP gain %d != expected %d." % [score, gs.skill_xp("calibration", "player_1") - cal_before, _want_cal_xp(gs, rec, score)]
		if gs.lab_xp - lab_before != _want_lab_xp(gs, rec, score):
			return "Score %d lab XP gain %d != expected %d." % [score, gs.lab_xp - lab_before, _want_lab_xp(gs, rec, score)]
	return ""


## A refused calibration with a score armed uses the score up and records, pays
## and grades nothing; a failed (out of tolerance) one still takes the grade and
## the scaled XP, found-out-of-tolerance bonus included.
func test_refused_and_failed_calibration_with_score_armed() -> String:
	return _run(_check_refused_and_failed)


func _check_refused_and_failed(gs: GameStateScript) -> String:
	var id: String = gs.STEERING_ID
	var sensor: DriftingSensor = gs.get_sensor(id)
	if sensor == null:
		return "Missing steering encoder."
	var std_id: String = sensor.calibrated_by
	_own_standard(gs, std_id)

	# Refused: the standard is not on the colony.
	sensor.error = 0.0
	sensor.last_cal_day = -1
	gs.owned_standards.erase(std_id)
	var log_before: int = gs.cal_log.size()
	var cal_before: int = gs.skill_xp("calibration", "player_1")
	var lab_before: int = gs.lab_xp
	MinigameScore.arm(gs, id, 100)
	var refused: Dictionary = gs.calibrate(id, "player_1")
	if not refused.get("refused", false):
		return "Calibration with the standard off the colony must be refused: %s" % [refused]
	if refused.has("grade"):
		return "A refusal must not carry a grade: %s" % [refused]
	if gs.cal_log.size() != log_before:
		return "A refusal must not add to the cal log."
	if gs.skill_xp("calibration", "player_1") != cal_before or gs.lab_xp != lab_before:
		return "A refusal must award no XP."
	if sensor.next_score != MinigameScore.SKIPPED or not is_equal_approx(sensor.next_operator_scale, 1.0) \
			or not is_equal_approx(sensor.next_residual_scale, 1.0):
		return "A refusal must use up the armed score and reset both scales (got residual=%s)." % sensor.next_residual_scale

	# After the standard is back, the next calibration carries nothing over from the refused one.
	gs.owned_standards[std_id] = 0
	sensor.last_cal_day = -1
	var plain: Dictionary = gs.calibrate(id, "player_1")
	if plain.get("refused", false) or not plain.get("traceable", false):
		return "Calibration with the standard back must go through and be traceable: %s" % [plain]
	if plain.has("grade"):
		return "The refused try's armed score must not grade the next calibration: %s" % [plain]
	if gs.skill_xp("calibration", "player_1") - cal_before != _want_cal_xp(gs, plain, MinigameScore.SKIPPED):
		return "Calibration after a refusal earned %d XP, expected %d." % [gs.skill_xp("calibration", "player_1") - cal_before, _want_cal_xp(gs, plain, MinigameScore.SKIPPED)]

	# Failed: as-found over the MPE with 100 armed.
	sensor.error = sensor.mpe * 1.5
	if absf(sensor.error) <= sensor.mpe:
		return "Test could not put the steering encoder out of tolerance (max_error clamp)."
	sensor.last_cal_day = -1
	var xp_before: int = gs.skill_xp("calibration", "player_1")
	MinigameScore.arm(gs, id, 100)
	var failed: Dictionary = gs.calibrate(id, "player_1")
	if failed.get("refused", false) or not failed.get("traceable", false):
		return "Out-of-tolerance calibration must go through and be traceable: %s" % [failed]
	if failed.get("result", "") != CalUncertainty.FAIL or failed["as_found_in_tolerance"]:
		return "Test needs a FAIL as-found: %s" % [failed]
	if failed.get("grade", "") != "Reference":
		return "A failed calibration played to Reference still records the grade, got '%s'." % failed.get("grade", "")
	var gain: int = gs.skill_xp("calibration", "player_1") - xp_before
	if gain != _want_cal_xp(gs, failed, 100):
		return "Failed calibration XP gain %d, expected %d (with the found-out-of-tolerance source)." % [gain, _want_cal_xp(gs, failed, 100)]
	if sensor.next_score != MinigameScore.SKIPPED or not is_equal_approx(sensor.next_residual_scale, 1.0):
		return "A failed calibration must use up the armed score."
	return ""


func test_a_guest_score_cannot_pay_above_reference() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var id: String = gs.STEERING_ID
		_own_standard(gs, gs.steering.calibrated_by)
		gs.steering.last_cal_day = -1
		var commands: Node = CommandsScript.new()
		commands.state = gs
		gs.player_places["player_2"] = [ZonePresence.DOME, 0]
		var answer: Dictionary = commands.execute("player_2", &"calibrate_at_bench", [id, 1000])
		commands.state = null
		commands.free()
		if answer.get(MinigameScore.RECORD_KEY) != 100 or answer.get("grade") != "Reference":
			return "The host must cap an eligible guest score at Reference."
		if gs.skill_xp("calibration", "player_2") != _want_cal_xp(gs, answer, 100) or gs.lab_xp != _want_lab_xp(gs, answer, 100):
			return "The host should pay only the Reference share of eligible player and lab XP."
		return "")


## A second player's armed score gives the grade and the XP to that player only,
## and the manager's calibration never counts a score.
func test_second_player_gets_own_xp_and_grade() -> String:
	return _run(_check_second_player)


func _check_second_player(gs: GameStateScript) -> String:
	var id: String = gs.STEERING_ID
	var sensor: DriftingSensor = gs.get_sensor(id)
	if sensor == null:
		return "Missing steering encoder."
	_own_standard(gs, sensor.calibrated_by)
	sensor.error = 0.0
	sensor.last_cal_day = -1
	var p1_before: int = gs.skill_xp("calibration", "player_1")
	var p2_before: int = gs.skill_xp("calibration", "player_2")
	var lab_before: int = gs.lab_xp
	MinigameScore.arm(gs, id, 100)
	var rec: Dictionary = gs.calibrate(id, "player_2")
	if rec.get("refused", false) or not rec.get("traceable", false):
		return "player_2 calibration must go through and be traceable: %s" % [rec]
	if rec.get("performed_by", "") != "player_2" or rec.get("grade", "") != "Reference":
		return "The record must be player_2's, graded Reference: %s" % [rec]
	if gs.skill_xp("calibration", "player_2") - p2_before != _want_cal_xp(gs, rec, 100):
		return "player_2 Calibration XP gain %d, expected %d." % [gs.skill_xp("calibration", "player_2") - p2_before, _want_cal_xp(gs, rec, 100)]
	if gs.skill_xp("calibration", "player_1") != p1_before:
		return "player_1 must get no Calibration XP for player_2's calibration."
	if gs.lab_xp - lab_before != _want_lab_xp(gs, rec, 100):
		return "Lab XP gain %d for player_2's Reference calibration, expected %d." % [gs.lab_xp - lab_before, _want_lab_xp(gs, rec, 100)]
	if gs.cal_log.back().get("performed_by", "") != "player_2":
		return "The last cal log row must be player_2's."

	# The manager's calibration with a score armed counts none of it.
	sensor.error = 0.0
	sensor.last_cal_day = -1
	var p2_mid: int = gs.skill_xp("calibration", "player_2")
	MinigameScore.arm(gs, id, 100)
	var manager_rec: Dictionary = gs.calibrate(id, MinigameScore.MANAGER)
	if manager_rec.get("refused", false):
		return "Manager calibration was refused: %s" % [manager_rec]
	if manager_rec.has("grade"):
		return "The manager's calibration must not take a grade: %s" % [manager_rec]
	if not is_equal_approx(sensor.next_residual_scale, 1.0) or sensor.next_score != MinigameScore.SKIPPED:
		return "The manager's calibration must take the armed score back."
	if gs.skill_xp("calibration", "player_1") != p1_before or gs.skill_xp("calibration", "player_2") != p2_mid:
		return "The manager's calibration must give no player Calibration XP."
	return ""


## A refused calibration by a second player disarms next_residual_scale (and the
## other armed fields) so the next calibration gets the plain residual: directly
## on GameState.calibrate() (the part that fails without the slice 194 line), and
## through the host's FarmCommands.execute() (a regression guard: execute() already
## disarmed on a refusal). Also: a standard-less and a robot calibration use the
## armed factor up. The guest client never arms anything itself; arming happens
## only in the host's execute(), so no guest-local copy exists to clear.
func test_guest_refusal_disarms_residual_scale() -> String:
	return _run(_check_guest_refusal)


func _check_guest_refusal(gs: GameStateScript) -> String:
	gs.set_world_seed(77)  # a local instance: no global to restore
	var id: String = gs.STEERING_ID
	var sensor: DriftingSensor = gs.get_sensor(id)
	if sensor == null:
		return "Missing steering encoder."
	var std_id: String = sensor.calibrated_by
	_own_standard(gs, std_id)

	# Baseline plain as_left for comparison.
	gs.player_skill_xp.clear()
	sensor.error = 0.0
	sensor.last_cal_day = -1
	sensor._rng.seed = 811
	var baseline: Dictionary = gs.calibrate(id, "player_2")
	if baseline.get("refused", false):
		return "Baseline guest calibration was refused: %s" % [baseline]
	var baseline_as_left: float = float(baseline["as_left"])
	if is_zero_approx(baseline_as_left):
		return "Test needs a non-zero baseline as_left residual."

	# 1. Direct GameState.calibrate() refusal for a guest with an armed score.
	gs.owned_standards.erase(std_id)
	MinigameScore.arm(gs, id, 100)
	if is_equal_approx(sensor.next_residual_scale, 1.0):
		return "arm(100) must arm next_residual_scale before the refusal check."
	var refused: Dictionary = gs.calibrate(id, "player_2")
	if not refused.get("refused", false):
		return "Guest calibration with standard off colony must be refused: %s" % [refused]
	if not is_equal_approx(sensor.next_residual_scale, 1.0) or not is_equal_approx(sensor.next_operator_scale, 1.0) \
			or sensor.next_score != MinigameScore.SKIPPED:
		return "Refused guest calibrate() must disarm all fields (residual=%s)." % sensor.next_residual_scale

	# Next calibration with the standard back must be unscaled.
	_own_standard(gs, std_id)
	gs.player_skill_xp.clear()
	sensor.error = 0.0
	sensor.last_cal_day = -1
	sensor._rng.seed = 811
	var after_direct: Dictionary = gs.calibrate(id, "player_2")
	if after_direct.get("refused", false) or not is_equal_approx(float(after_direct["as_left"]), baseline_as_left):
		return "Calibration after refused guest calibrate() must be plain (%s vs %s)." % [after_direct.get("as_left"), baseline_as_left]

	# Armed, then a calibration without a standard, and a robot's: both use it up.
	MinigameScore.arm(gs, id, 100)
	gs.calibrate(id, "player_2", false)
	if not is_equal_approx(sensor.next_residual_scale, 1.0) or sensor.next_score != MinigameScore.SKIPPED:
		return "A calibration without a standard must use up the armed factor (residual=%s)." % sensor.next_residual_scale
	# With a standard the armed factor shrinks that calibration's residual, once.
	var as_lefts: Array[float] = []
	var graded: Array[bool] = []
	MinigameScore.arm(gs, id, 100)
	for i: int in 2:
		gs.player_skill_xp.clear()
		sensor.error = 0.0
		sensor.last_cal_day = -1
		sensor._rng.seed = 811
		var with_standard: Dictionary = gs.calibrate(id, "player_2")
		if with_standard.get("refused", false):
			return "A calibration with the standard was refused: %s" % [with_standard]
		as_lefts.append(float(with_standard["as_left"]))
		graded.append(with_standard.has("grade"))
	var carried: float = gs.get_sensor(std_id).error * sensor.standard_sensitivity
	var expected: float = carried + (baseline_as_left - carried) * MinigameScore.residual_factor(100)
	if not is_equal_approx(as_lefts[0], expected) or is_equal_approx(expected, baseline_as_left) or not graded[0]:
		return "An armed calibration with a standard must use the factor (as_left %s, want %s)." % [as_lefts[0], expected]
	if not is_equal_approx(as_lefts[1], baseline_as_left) or graded[1]:
		return "The next calibration with the standard must be plain (%s vs %s, graded %s)." % [as_lefts[1], baseline_as_left, graded[1]]
	# zero() uses the factor up whoever calibrates, so only the as-left shows
	# whether a robot's calibration took it back first.
	var robot_as_left: Array[float] = []
	for armed: bool in [false, true]:
		gs.player_skill_xp.clear()
		sensor.error = 0.0
		sensor.last_cal_day = -1
		sensor._rng.seed = 811
		if armed:
			MinigameScore.arm(gs, id, 100)
		var by_robot: Dictionary = gs.calibrate(id, "player_2", true, 0.0, "no_such_robot")
		if by_robot.get("refused", false):
			return "A robot's calibration was refused: %s" % [by_robot]
		robot_as_left.append(float(by_robot["as_left"]))
	if is_zero_approx(robot_as_left[0]) or not is_equal_approx(robot_as_left[0], robot_as_left[1]):
		return "A robot's calibration must take back the armed factor (as_left %s)." % [robot_as_left]
	if sensor.next_score != MinigameScore.SKIPPED:
		return "A robot's calibration must use up the armed score."
	sensor.last_cal_day = -1

	# 2. Host FarmCommands.execute() path for a guest's calibrate_at_bench request.
	var commands: Node = CommandsScript.new()
	commands.state = gs
	gs.owned_standards.erase(std_id)
	gs.player_places["player_2"] = [ZonePresence.DOME, 0]
	var cmd_refused: Variant = commands.execute("player_2", &"calibrate_at_bench", [id, 100])
	commands.state = null
	commands.free()
	if not cmd_refused is Dictionary or not (cmd_refused as Dictionary).get("refused", false):
		return "Guest calibrate_at_bench with standard off colony must be refused: %s" % [cmd_refused]
	if (cmd_refused as Dictionary).has(MinigameScore.RECORD_KEY):
		return "Refused guest calibrate_at_bench must not carry a score: %s" % [cmd_refused]
	if not is_equal_approx(sensor.next_residual_scale, 1.0) or not is_equal_approx(sensor.next_operator_scale, 1.0) \
			or sensor.next_score != MinigameScore.SKIPPED:
		return "Refused guest FarmCommands.execute() must disarm all fields (residual=%s)." % sensor.next_residual_scale

	_own_standard(gs, std_id)
	gs.player_skill_xp.clear()
	sensor.error = 0.0
	sensor.last_cal_day = -1
	sensor._rng.seed = 811
	var after_cmd: Dictionary = gs.calibrate(id, "player_2")
	if after_cmd.get("refused", false) or not is_equal_approx(float(after_cmd["as_left"]), baseline_as_left):
		return "Calibration after refused guest FarmCommands.execute() must be plain (%s vs %s)." % [after_cmd.get("as_left"), baseline_as_left]
	return ""


## A standard calibrated by hand on the bench carries its grade onto the new
## in-house certificate; a skip or a poor try leaves no grade on it.
func test_certificate_grade_positive() -> String:
	return _run(_check_certificate_grade)


func _check_certificate_grade(gs: GameStateScript) -> String:
	var ref_id: String = "reference_gauge"
	var ref_sensor: DriftingSensor = gs.get_sensor(ref_id)
	if ref_sensor == null or ref_sensor.role != "standard":
		return "reference_gauge must be a standard."
	_own_standard(gs, ref_id)
	_own_standard(gs, ref_sensor.calibrated_by)
	var cases: Array[Array] = [
		[MinigameScore.SKIPPED, ""],
		[59, ""],
		[60, "Good"],
		[80, "Fine"],
		[100, "Reference"],
	]
	for entry: Array in cases:
		var score: int = int(entry[0])
		var want_grade: String = str(entry[1])
		ref_sensor.error = 0.0
		gs.get_sensor(ref_sensor.calibrated_by).error = 0.0
		MinigameScore.arm(gs, ref_id, score)
		var rec: Dictionary = gs.calibrate(ref_id, "player_1")
		if rec.get("refused", false) or not rec.get("traceable", false):
			return "Bench calibration of the reference gauge (score %d) must go through and be traceable: %s" % [score, rec]
		var cert: Dictionary = gs.certificates.get(ref_id, {})
		if str(cert.get("id", "")) != str(rec.get("certificate", "")) or str(rec.get("certificate", "")) == "":
			return "Score %d: the record must name the new certificate: %s vs %s" % [score, rec.get("certificate", ""), cert.get("id", "")]
		if str(rec.get("grade", "")) != want_grade:
			return "Score %d: record grade '%s', expected '%s'." % [score, rec.get("grade", ""), want_grade]
		if str(cert.get("grade", "")) != want_grade or cert.has("grade") != (want_grade != ""):
			return "Score %d: certificate grade '%s', expected '%s'." % [score, cert.get("grade", ""), want_grade]
	return ""


## Robot-score paths not covered by test_robots.gd:
## - each instrument role (external unit, Hold-the-Reading unit, robot's own sensor, bench-calibratable standard)
## - with vs without residual effect (and Hold-the-Reading operator scale forced to 1.0)
## - robot never gives a grade above Good even if higher player score was armed.
func test_robot_roles_and_residual_effect() -> String:
	return _run(_check_robot_roles)


func _check_robot_roles(gs: GameStateScript) -> String:
	if MinigameScore.ROBOT_SCORE != 60:
		return "ROBOT_SCORE must be 60 (Good), got %d." % MinigameScore.ROBOT_SCORE
	var setup_err: String = _ready_robot(gs)
	if setup_err != "":
		return setup_err
	if gs.robot_of(gs.STEERING_ID) != "":
		return "The steering sensor must not be a robot's part."
	if gs.robot_of(ROBOT_SENSORS[0]) != "TR-1":
		return "%s must be on TR-1." % ROBOT_SENSORS[0]

	# 1. External Set-the-Zero unit (STEERING_ID): even with 100 armed, robot caps at Good (ROBOT_SCORE).
	MinigameScore.arm(gs, gs.STEERING_ID, 100)
	var unit_rec: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1", true, 0.0, "TR-1")
	if unit_rec.get("refused", false) or unit_rec.get("grade", "") != "Good":
		return "Robot on external unit must grade Good (never Reference): %s" % [unit_rec]
	var steer: DriftingSensor = gs.get_sensor(gs.STEERING_ID)
	if steer == null:
		return "Missing steering encoder."
	if not is_equal_approx(steer.next_residual_scale, 1.0) or steer.next_score != MinigameScore.SKIPPED:
		return "Robot calibration must take the armed score back."

	# 1b. Residual effect on a unit: the robot's as-left is 0.8 (Good) of a skip's, same random draw.
	var steer_rng: int = steer._rng.state
	var robot_unit: Dictionary = _unit_as_left(gs, gs.STEERING_ID, "player_1", "TR-1", steer_rng)
	var hand_unit: Dictionary = _unit_as_left(gs, gs.STEERING_ID, "player_1", "", steer_rng)
	if hand_unit.get("refused", false) or robot_unit.get("refused", false):
		return "Steering calibrations refused: %s / %s" % [hand_unit, robot_unit]
	if not hand_unit.has("unit_as_left") or float(hand_unit["unit_as_left"]) <= 0.0:
		return "Test needs a non-zero as_left residual on a hand skip."
	var want_robot_res: float = MinigameScore.residual_factor(MinigameScore.ROBOT_SCORE)
	if not is_equal_approx(float(robot_unit["unit_as_left"]), float(hand_unit["unit_as_left"]) * want_robot_res):
		return "Robot on a unit must scale the as-left by %s: robot %s vs hand skip %s." % [want_robot_res, robot_unit["unit_as_left"], hand_unit["unit_as_left"]]

	# 2. Hold-the-Reading unit (HYGROMETER_ID). Positive control first: a hand
	#    calibration with 100 armed does change the stated TUR.
	var hygro: DriftingSensor = gs.get_sensor(gs.HYGROMETER_ID)
	if hygro == null:
		return "Missing hygrometer."
	hygro.error = 0.0
	var plain_hand: Dictionary = gs.calibration_budget(gs.HYGROMETER_ID, "player_1", false)
	MinigameScore.arm(gs, gs.HYGROMETER_ID, 100)
	var hand_hygro: Dictionary = gs.calibrate(gs.HYGROMETER_ID, "player_1")
	if hand_hygro.get("refused", false):
		return "Hand calibration of the hygrometer was refused: %s" % [hand_hygro]
	if is_equal_approx(float(hand_hygro["tur"]), float(plain_hand["tur"])):
		return "Control: an armed hand hold must change the stated TUR (%s vs plain %s)." % [hand_hygro["tur"], plain_hand["tur"]]

	#    The robot gets the Good residual factor and the operator scale is NOT applied.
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

	# 3. Robot's own sensor (robot_joint_encoder@TR-1): role is unit, gets Good grade,
	#    and its programmer earns Robotics XP (GameState._xp_after_calibration).
	var own_id: String = ROBOT_SENSORS[0]
	var own_sensor: DriftingSensor = gs.get_sensor(own_id)
	if own_sensor == null:
		return "Missing robot sensor %s." % own_id
	own_sensor.error = 0.0
	own_sensor.last_cal_day = -1
	var rob_own_before: int = gs.skill_xp("robotics", "player_1")
	var cal_own_before: int = gs.skill_xp("calibration", "player_1")
	var own_rec: Dictionary = gs.calibrate(own_id, "player_1", true, 0.0, "TR-1")
	if own_rec.get("refused", false) or own_rec.get("grade", "") != "Good":
		return "Robot calibrating its own sensor must grade Good: %s" % [own_rec]
	if not own_rec.get("traceable", false):
		return "Robot's own sensor calibration must be traceable to earn XP: %s" % [own_rec]
	var rob_source_xp: float = float(DataManager.get_record(&"skills", "calibrate_robot", "xp_sources").get("xp", 0))
	var want_rob: int = roundi(rob_source_xp * gs.calibration_xp_scale(str(own_rec["standard_id"])) * MinigameScore.xp_factor(MinigameScore.ROBOT_SCORE))
	if want_rob <= 0:
		return "Test needs a positive Robotics XP source."
	if gs.skill_xp("robotics", "player_1") - rob_own_before != want_rob:
		return "Robot calibrating its own sensor must earn %d Robotics XP, got %d." % [want_rob, gs.skill_xp("robotics", "player_1") - rob_own_before]
	if gs.skill_xp("calibration", "player_1") != cal_own_before:
		return "A robot's own-sensor calibration must not award personal Calibration XP."

	# 4. Bench-calibratable standard (reference_gauge against pressure_controller):
	#    NOT refused, but sensor.role == "standard" disables robot_score/residual -> no grade, unscaled as_left, no cert grade.
	var ref_id: String = "reference_gauge"
	var ref_sensor: DriftingSensor = gs.get_sensor(ref_id)
	if ref_sensor == null:
		return "Missing reference gauge."
	_own_standard(gs, ref_id)
	_own_standard(gs, ref_sensor.calibrated_by)
	# The reference gauge has no as_left_residual in its data (0), which would make the
	# comparison below trivially equal. Give it one for this check only.
	var ref_residual: float = ref_sensor.as_left_residual
	ref_sensor.as_left_residual = 0.01
	var ref_rng: int = ref_sensor._rng.state
	var ref_robot: Dictionary = _unit_as_left(gs, ref_id, "player_1", "TR-1", ref_rng)
	var ref_skip: Dictionary = _unit_as_left(gs, ref_id, "player_1", "", ref_rng)
	ref_sensor.as_left_residual = ref_residual
	if ref_skip.get("refused", false) or ref_robot.get("refused", false):
		return "Bench-calibratable standard must not be refused: %s / %s" % [ref_skip, ref_robot]
	if not ref_robot.get("traceable", false):
		return "The robot's calibration of the standard must be traceable, or the grade checks prove nothing: %s" % [ref_robot]
	if ref_robot.has("grade"):
		return "Robot on a standard must never record a grade: %s" % [ref_robot]
	if gs.certificates.get(ref_id, {}).has("grade"):
		return "Robot on a standard must not put a grade on its certificate: %s" % [gs.certificates.get(ref_id, {})]
	if not ref_skip.has("unit_as_left") or float(ref_skip["unit_as_left"]) <= 0.0:
		return "Test needs a non-zero as_left residual on the standard."
	if not is_equal_approx(float(ref_robot["unit_as_left"]), float(ref_skip["unit_as_left"])):
		return "Robot on a standard must not apply residual scale: %s vs %s" % [ref_robot["unit_as_left"], ref_skip["unit_as_left"]]

	# 5. Robot calibration of a non-robot instrument awards no personal Calibration XP and no Robotics XP.
	var cal_xp_before: int = gs.skill_xp("calibration", "player_1")
	var rob_xp_before: int = gs.skill_xp("robotics", "player_1")
	steer.last_cal_day = -1
	var xp_rec: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1", true, 0.0, "TR-1")
	if xp_rec.get("refused", false):
		return "Steering cal refused: %s" % [xp_rec]
	if gs.skill_xp("calibration", "player_1") != cal_xp_before:
		return "Robot calibration must not award personal Calibration XP."
	if gs.skill_xp("robotics", "player_1") != rob_xp_before:
		return "Robot work on a non-robot instrument must not award Robotics XP."

	# 6. MinigameScore.robot_score is exactly ROBOT_SCORE with no other sensor out of tolerance, else SKIPPED.
	for oot: int in [-5, -1, 0]:
		if MinigameScore.robot_score(oot) != MinigameScore.ROBOT_SCORE:
			return "robot_score(%d) must be ROBOT_SCORE, got %d." % [oot, MinigameScore.robot_score(oot)]
	for oot: int in [1, 2, 100]:
		if MinigameScore.robot_score(oot) != MinigameScore.SKIPPED:
			return "robot_score(%d) must be SKIPPED, got %d." % [oot, MinigameScore.robot_score(oot)]
	if MinigameScore.grade_name(MinigameScore.robot_score(0)) != "Good":
		return "A robot with nothing out of tolerance must score Good."

	return ""


func test_unit_due_even_after_its_kind_and_robot() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var problem: String = _ready_robot(gs)
		if problem != "":
			return problem
		var id: String = gs.THERMOMETER_ID
		var unit: DriftingSensor = gs.get_sensor(id)
		MinigameScore.arm(gs, id, 100)
		var row: Dictionary = gs.calibrate(id, "player_1", true, 0.0, "TR-1")
		if not row.get("traceable", false) or row.get("grade") != "Good" or not unit.grade_due():
			return "A robot earns a record grade only: %s" % row
		gs.cal_log.append({"instrument_id": id + "@other", "standard_id": unit.calibrated_by, "performed_by": "player_2"})
		if MinigameScore.is_first_of_type(gs.cal_log, id) or not MinigameScore.is_due(gs, id, "player_1", false) \
				or MinigameScore.allowed(gs, id, "player_1", 99) != 99:
			return "An ungraded unit needs its own game on both bench and host."
		return "")
