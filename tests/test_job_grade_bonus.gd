extends RefCounted
## The paid-job grade bonus (Ryan, 2026-11-28): a job pays a share more when the
## standard used carries a bench grade on its current certificate, from the
## calibration that gave it that certificate. Fine +10 %, Reference +20 %
## [PLACEHOLDER], Good and ungraded nothing. Only a traceable job gets it.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func _make_state(points: int = 30) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.lab_gates_kept = gs.all_lab_gate_ids()  # these tests are not about the lab-level gates
	# Nor about the extra board slots (tests/test_board_jobs.gd): the board stays at its base size.
	for slot: String in gs.BOARD_SLOT_GATES:
		gs.lab_gates_kept.erase(slot)
	gs.build_registry()
	gs.reset_credibility()
	gs.credibility = points
	gs.credits = 0
	# A large lab with a large area for every discipline, so the lab's own
	# limits (tests/test_lab.gd) stay out of these tests.
	gs.lab_size = gs.lab_sizes().size() - 1
	for discipline: Variant in gs.job_disciplines():
		gs.lab_areas[str(discipline)] = gs.lab_area_spaces_needed("large")
	gs.set_meta(&"saved_clock", GameClock.elapsed_days)
	GameClock.elapsed_days = 0.0
	return gs


func _done(gs: GameStateScript) -> void:
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	gs.free()


func _template(gs: GameStateScript, id: String) -> Dictionary:
	for template: Dictionary in gs._job_templates():
		if template["id"] == id:
			return template.duplicate(true)
	return {}


func _cfg(gs: GameStateScript, key: String) -> int:
	return int(gs._jobs_number(key, 0.0))


## Puts one job on the board and accepts it; returns its job id or "".
func _take(gs: GameStateScript, id: String) -> String:
	gs.job_board.clear()
	gs.job_board.append(_template(gs, id))
	if gs.accept_job(0) != "":
		return ""
	return str(gs.active_jobs[-1]["job_id"])



## Gives the standard for `job_id` a certificate with `grade` ("" removes it).
func _grade_standard(gs: GameStateScript, job_id: String, grade: String) -> String:
	var standard: String = gs.job_bench_standard(gs.active_job(job_id))
	var cert: Dictionary = gs.certificates.get(standard, {}).duplicate()
	cert.erase("grade")
	if grade != "":
		cert["grade"] = grade
	gs.certificates[standard] = cert
	return standard


func _pay_with(grade: String, job: String = "lin_soil_probe") -> Dictionary:
	var gs: GameStateScript = _make_state()
	var job_id: String = _take(gs, job)
	_grade_standard(gs, job_id, grade)
	var result: Dictionary = gs.complete_job(job_id)
	var out: Dictionary = {
		"result": result,
		"offered": int(_template(gs, job)["pay"]),
		"credits": gs.credits,
		"text": gs.job_result_text(result) if result.get("ok", false) else "",
	}
	_done(gs)
	return out


func test_a_graded_standard_adds_its_share_of_the_pay() -> String:
	for one: Array in [["Reference", 0.2], ["Fine", 0.1], ["Good", 0.0], ["", 0.0]]:
		var out: Dictionary = _pay_with(str(one[0]))
		var result: Dictionary = out["result"]
		var bonus: int = roundi(int(out["offered"]) * float(one[1]))
		if not result.get("ok", false) or not result["traceable"]:
			return "A clean job with a %s standard must finish traceable: %s" % [one[0], result]
		if int(result["pay"]) != int(out["offered"]) + bonus or int(out["credits"]) != int(result["pay"]):
			return "A %s standard pays %d + %d CR, got %s (credits %d)." % [one[0], out["offered"], bonus, result["pay"], out["credits"]]
		if (bonus > 0) != result.has("grade_bonus"):
			return "Only a job that earned a bonus has grade_bonus: %s with %s." % [result, one[0]]
		if bonus > 0 and (int(result["grade_bonus"]) != bonus or result.get("grade") != one[0]):
			return "The row says the bonus and the grade: %s" % [result]
		if bonus > 0 and str(out["text"]).find("for a %s standard" % one[0]) < 0:
			return "The phone line says the bonus, got '%s'." % out["text"]
		if bonus == 0 and str(out["text"]).find("standard)") >= 0:
			return "No bonus, no bonus words: '%s'." % out["text"]
	return ""


func test_the_best_paying_pressure_standard_needs_no_tag() -> String:
	var gs: GameStateScript = _make_state()
	for id: String in ["pressure_controller", "reference_gauge"]:
		gs.owned_standards[id] = 0
		gs.get_sensor(id).cal_due_day = 10
		gs._issue_certificate(id, 1, null, 0.0, false)
	gs.certificates.reference_gauge["grade"] = "Reference"
	var job_id: String = _take(gs, "kestrel_tire_gauge")
	var job: Dictionary = gs.active_job(job_id)
	var shown: String = gs.job_bench_standard(job)
	var result: Dictionary = gs.complete_job(job_id)
	_done(gs)
	if shown != "reference_gauge" or result.get("standard_id") != shown or result.get("pay") != 180:
		return "The Reference WD-1 should earn the full bonus with both standards available: %s." % [result]
	return ""


func test_an_untraceable_job_gets_no_grade_bonus() -> String:
	var gs: GameStateScript = _make_state()
	var job_id: String = _take(gs, "relay_inclinometer")
	var standard: String = _grade_standard(gs, job_id, "Reference")
	gs.get_sensor(standard).cal_due_day = GameClock.get_day_index() - 1
	var result: Dictionary = gs.complete_job(job_id)
	var pay: int = int(_template(gs, "relay_inclinometer")["pay"])
	var cut: int = _cfg(gs, "untraceable_pay_cut_pct")
	_done(gs)
	if result.get("traceable", true) or result.has("grade_bonus"):
		return "An overdue standard's grade vouches for nothing: %s" % [result]
	if int(result["pay"]) != roundi(pay * (100 - cut) / 100.0):
		return "Untraceable pay is only cut, got %s." % result["pay"]
	return ""


func test_a_late_job_gets_the_bonus_on_the_offered_pay() -> String:
	var gs: GameStateScript = _make_state()
	var job_id: String = _take(gs, "lin_soil_probe")
	_grade_standard(gs, job_id, "Fine")
	var job: Dictionary = gs.active_job(job_id)
	job["due_day"] = GameClock.get_day_index() - 1
	var cut: int = _cfg(gs, "late_pay_cut_pct")
	var result: Dictionary = gs.complete_job(job_id)
	var offered: int = int(_template(gs, "lin_soil_probe")["pay"])
	_done(gs)
	var want: int = roundi(offered * (100 - cut) / 100.0 + roundi(offered * 0.1))
	if not result.get("ok", false) or result["on_time"]:
		return "The job must finish late: %s" % [result]
	if int(result["pay"]) != want or int(result.get("grade_bonus", 0)) != roundi(offered * 0.1):
		return "A late job pays its cut pay plus 10 %% of the offer: want %d, got %s." % [want, result["pay"]]
	return ""


func test_an_oirm_certificate_has_no_grade() -> String:
	var gs: GameStateScript = _make_state()
	var job_id: String = _take(gs, "lin_soil_probe")
	var standard: String = _grade_standard(gs, job_id, "Reference")
	var graded: String = gs.job_standard_grade(standard)
	# OIRM sends the standard back with a new certificate, and it has no grade.
	gs.certificates[standard] = { "id": "OIRM-TEST", "day": GameClock.get_day_index() }
	var after: String = gs.job_standard_grade(standard)
	_done(gs)
	if graded != "Reference" or after != "":
		return "The grade is the current certificate's: %s then '%s'." % [graded, after]
	if not is_equal_approx(MinigameScore.job_bonus_for_grade("Standard"), 0.0) or not is_equal_approx(MinigameScore.job_bonus_for_grade("Reference"), 0.2):
		return "job_bonus_for_grade reads the GRADES rows."
	return ""
