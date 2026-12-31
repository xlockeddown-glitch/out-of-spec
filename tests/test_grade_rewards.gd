extends RefCounted
## What a bench grade earns besides the residual (docs/decisions.md, 2026-11-28):
## XP times MinigameScore.xp_factor on a scored calibration, the job bonus
## helper, and the grade on the cal record and the certificate.

const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
const BENCH: StringName = &"calibrate_at_bench"
const SOURCE: String = "calibrate_player"


func _make() -> Node:
	var commands: Node = CommandsScript.new()
	commands.state = GameStateScript.new()
	commands.state.build_registry()
	commands.state.set_world_seed(77)
	# A guest calibrates at the dome bench.
	commands.state.player_places[GUEST] = [ZonePresence.DOME, 0]
	return commands


func _free(commands: Node) -> void:
	commands.state.free()
	commands.free()


## One first-of-kind bench calibration of the hygrometer by a guest, with the
## score sent (none for MinigameScore.SKIPPED). Returns the farm, the answer and
## the guest's XP in the calibration source and the lab's XP. The caller frees.
func _bench(score: int) -> Dictionary:
	var saved: float = GameClock.elapsed_days
	var commands: Node = _make()
	var gs: Node = commands.state
	var id: String = gs.HYGROMETER_ID
	var tail: Array = [] if score == MinigameScore.SKIPPED else [score]
	var answer: Variant = commands.execute(GUEST, BENCH, [id] + tail)
	var out: Dictionary = {
		"commands": commands,
		"answer": answer,
		"xp": gs.action_xp(SOURCE, GUEST),
		"lab": gs.lab_xp,
		"row": gs.cal_log[-1].duplicate(true) if not gs.cal_log.is_empty() else {},
	}
	GameClock.elapsed_days = saved
	return out


func test_xp_is_times_the_grade_on_a_scored_calibration() -> String:
	var base: Dictionary = _bench(MinigameScore.SKIPPED)
	var base_xp: int = base["xp"]
	var base_lab: int = base["lab"]
	_free(base["commands"])
	if base_xp <= 0 or base_lab <= 0:
		return "A plain first calibration gives XP and lab XP to compare with: %d, %d." % [base_xp, base_lab]
	var problem: String = ""
	for one: Array in [[100, 1.5], [95, 1.5], [85, 1.3], [80, 1.3], [70, 1.15], [60, 1.15], [59, 1.0], [0, 1.0]]:
		var got: Dictionary = _bench(one[0])
		var want: int = roundi(base_xp * float(one[1]))
		if not got["answer"] is Dictionary or int(got["answer"].get(MinigameScore.RECORD_KEY, -9)) != one[0]:
			problem = "Score %d was not counted: %s" % [one[0], got["answer"]]
		elif got["xp"] != want:
			problem = "Score %d: the player's XP is %d, not %d (x%s of %d)." % [one[0], got["xp"], want, one[1], base_xp]
		elif (one[1] > 1.0) != (got["lab"] > base_lab) or got["lab"] < base_lab:
			problem = "Score %d: the lab's XP is %d against %d plain." % [one[0], got["lab"], base_lab]
		_free(got["commands"])
		if problem != "":
			return problem
	return ""


func test_a_skip_a_poor_try_and_the_manager_stay_as_they_were() -> String:
	var plain: Dictionary = _bench(MinigameScore.SKIPPED)
	var poor: Dictionary = _bench(59)
	var problem: String = ""
	if plain["row"].has("grade") or poor["row"].has("grade"):
		problem = "A skip and a 59 have no grade key."
	elif var_to_str(plain["row"]) != var_to_str(poor["row"]) or plain["xp"] != poor["xp"] or plain["lab"] != poor["lab"]:
		problem = "A 59 changes nothing from a skip."
	_free(plain["commands"])
	_free(poor["commands"])
	if problem != "":
		return problem
	# The manager's calibration, and a robot's, never use a waiting score.
	var commands: Node = _make()
	var gs: Node = commands.state
	var sensor: DriftingSensor = gs.get_sensor(gs.HYGROMETER_ID)
	sensor.next_score = 100
	var row: Dictionary = gs.calibrate(gs.HYGROMETER_ID, gs.MANAGER_ID)
	if row.has("grade") or sensor.next_score != MinigameScore.SKIPPED:
		problem = "A manager's calibration is ungraded and uses the score up: %s" % [row]
	if problem == "" and (MinigameScore.counts_for("robot_1", "robot_1") or MinigameScore.counts_for(MinigameScore.MANAGER, "")):
		problem = "A robot's and the manager's calibration are not scored."
	_free(commands)
	return problem


func test_job_bonus_by_grade() -> String:
	for one: Array in [[100, 0.2], [95, 0.2], [94, 0.1], [80, 0.1], [79, 0.0], [60, 0.0], [59, 0.0], [-1, 0.0]]:
		if not is_equal_approx(MinigameScore.job_bonus(one[0]), float(one[1])):
			return "job_bonus(%d) is %s, not %s." % [one[0], MinigameScore.job_bonus(one[0]), one[1]]
	for grade: Dictionary in MinigameScore.GRADES:
		if not grade.has("job_bonus"):
			return "Every grade row has a job_bonus."
	return ""


func test_the_grade_is_on_the_row_only_for_good_or_better() -> String:
	for one: Array in [[100, "Reference"], [85, "Fine"], [60, "Good"]]:
		var got: Dictionary = _bench(one[0])
		var row: Dictionary = got["row"]
		var problem: String = "" if row.get("grade") == one[1] else "Score %d gives grade %s, not %s." % [one[0], row.get("grade"), one[1]]
		_free(got["commands"])
		if problem != "":
			return problem
	var skip: Dictionary = _bench(MinigameScore.SKIPPED)
	var has: bool = skip["row"].has("grade")
	_free(skip["commands"])
	return "A skipped row has no grade key." if has else ""


func test_a_bad_grade_is_refused_and_an_old_save_loads() -> String:
	var got: Dictionary = _bench(85)
	var gs: Node = got["commands"].state
	var data: Dictionary = gs.farm_to_dict()
	var problem: String = gs.farm_dict_problem(data)
	if problem != "":
		return "A graded row saves: %s" % problem
	for bad: Variant in ["Excellent", "Standard", "", 3, null]:
		var copy: Dictionary = data.duplicate(true)
		copy["cal_log"][-1]["grade"] = bad
		if gs.farm_dict_problem(copy) == "":
			return "A row with grade %s is refused." % [bad]
	var loaded: Node = GameStateScript.new()
	loaded.build_registry()
	var load_problem: String = loaded.farm_from_dict(data.duplicate(true))
	if load_problem != "" or loaded.cal_log[-1].get("grade") != "Fine":
		problem = "A graded save loads and keeps its grade: %s" % load_problem
	loaded.free()
	# An old save has no grade key at all.
	var old: Dictionary = data.duplicate(true)
	for row: Dictionary in old["cal_log"]:
		row.erase("grade")
	var older: Node = GameStateScript.new()
	older.build_registry()
	var old_problem: String = older.farm_dict_problem(old)
	if old_problem == "":
		old_problem = older.farm_from_dict(old)
	if problem == "" and (old_problem != "" or older.cal_log[-1].has("grade")):
		problem = "An old save with no grade key loads: %s" % old_problem
	older.free()
	_free(got["commands"])
	return problem


func test_the_certificate_text_shows_the_grade() -> String:
	if MinigameScore.grade_line({ "grade": "Fine" }) != "Grade: Fine" or MinigameScore.grade_line({}) != "":
		return "grade_line says the grade, and nothing for a record with none."
	var id: String = GameState.HYGROMETER_ID
	var standard_id: String = GameState.get_sensor(id).calibrated_by
	var kept: Dictionary = GameState.certificates.get(standard_id, {}).duplicate(true)
	var had: bool = GameState.certificates.has(standard_id)
	var cert: Dictionary = {
		"id": "IH-0001", "standard_id": standard_id, "issuer": "IH", "day": 3, "due_day": 9,
		"as_found": 0.0, "as_left": 0.0, "as_found_in_tolerance": true,
		"expanded_uncertainty": 0.01, "k": 2.0, "founding": false,
	}
	var bench: CalBenchUI = (load("res://ui/cal_bench_ui.tscn") as PackedScene).instantiate()
	GameState.certificates[standard_id] = cert
	var plain: String = bench._certificate_text(standard_id)
	cert["grade"] = "Reference"
	var graded: String = bench._certificate_text(standard_id)
	if had:
		GameState.certificates[standard_id] = kept
	else:
		GameState.certificates.erase(standard_id)
	bench.free()
	if plain.contains("Grade") or not graded.contains("Grade: Reference"):
		return "The certificate line shows the grade only when there is one: '%s' / '%s'" % [plain, graded]
	return ""


func test_a_graded_standard_calibration_puts_the_grade_on_its_certificate() -> String:
	var commands: Node = _make()
	var gs: Node = commands.state
	var standard: String = "field_meter_dc"
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.0
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.credits = 100000
	gs.crystal_ore = 100
	gs.tier1_unlocked = true
	var reference: String = "multi_source_calibrator"
	gs.buy_standard(standard)
	gs.owned_standards[reference] = 7
	gs.oirm_calibrate(reference, 7)
	var problem: String = ""
	gs.get_sensor(standard).next_score = 97
	var row: Dictionary = gs.calibrate(standard, GUEST)
	if row.get("grade") != "Reference" or not row.get("traceable", false):
		problem = "A graded calibration of a standard has the grade on its row: %s" % [row]
	elif str(gs.certificates.get(standard, {}).get("grade", "")) != "Reference":
		problem = "And on the in-house certificate it gets: %s" % [gs.certificates.get(standard)]
	elif gs.farm_dict_problem(gs.farm_to_dict()) != "":
		problem = "The farm saves: %s" % gs.farm_dict_problem(gs.farm_to_dict())
	GameClock.elapsed_days = saved
	_free(commands)
	return problem
