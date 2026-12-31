extends RefCounted
## Jig-2 proposes, you decide (scripts/metrology/jig_proposal.gd, scripts/ui/jig_card_ui.gd):
## the reading, the three ways it can be wrong and their tells, the answers, saves and co-op.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const JobsTest: GDScript = preload("res://tests/test_robot_jobs.gd")
const PanelTest: GDScript = preload("res://tests/test_robots_ui.gd")
const ROBOT: String = "TR-1"
const GRIP: String = "robot_grip_torque@TR-1"
const TARGET: String = "rover_tire_pressure"
const OTHER: String = "rover_steering_encoder"
const HOST: String = "player_1"
const GUEST: String = "player_2"


## A GameState with Tag Out's one check (slice 410).
class TaggingFarm:
	extends "res://scripts/autoload/GameState.gd"
	var tags: Array[String] = []

	func is_tagged(instrument_id: String) -> bool:
		return instrument_id in tags


## The robot job fixture at day 8, 06:00: a released robot with exact sensors, the CALIBRATE
## skills, exact standards and one ask-first card for TARGET, which is due.
func _run(body: Callable) -> String:
	return JobsTest.new()._run(func(gs: GameStateScript) -> String:
		_ready_robot(gs)
		return body.call(gs))


func _ready_robot(gs: GameStateScript) -> void:
	for id: String in gs.robot_sensor_ids(ROBOT):
		gs.get_sensor(id).error = 0.0
	for id: String in gs.standard_ids():
		gs.get_sensor(id).error = 0.0
	for who: String in [HOST, GUEST]:
		gs.player_skill_xp[who] = { "robotics": gs.xp_for_level(15), "calibration": gs.xp_for_level(10) }
	for id: String in gs.unit_ids():
		gs.get_sensor(id).cal_due_day = 1000
	gs.add_robot_calibrate_card(ROBOT, TARGET)
	gs.set_robot_card_signing(ROBOT, 0, "ask")
	gs.get_sensor(TARGET).cal_due_day = 8


func _tick(gs: GameStateScript, elapsed: float) -> void:
	GameClock.elapsed_days = elapsed
	gs._run_robot_cards()


## Runs the card with the unit `ratio` × MPE off and gives the proposal, or {}.
func _propose(gs: GameStateScript, ratio: float, at: float = 7.01) -> Dictionary:
	var sensor: DriftingSensor = gs.get_sensor(TARGET)
	sensor.error = ratio * sensor.mpe
	_tick(gs, at)
	return gs.robot_proposals.get(ROBOT, {})


func _answer(gs: GameStateScript, accept: bool, who: String = HOST) -> String:
	return gs.answer_jig_proposal(ROBOT, int(gs.robot_proposals.get(ROBOT, {}).get("number", 0)), accept, who)


func _said(gs: GameStateScript, needle: String) -> int:
	return gs.phone_log.filter(func(row: Variant) -> bool: return str(row).contains(needle)).size()


# --- The pure rules -----------------------------------------------------------------

func test_u_has_two_significant_digits() -> String:
	for row: Array in [[1.00499, 1], [0.61677, 2], [0.09215, 3], [0.0996, 2], [12.4, 0], [250.0, 0], [0.1, 2], [9.96, 0], [1.0, 1]]:
		if JigProposal.decimals_for(row[0]) != row[1]:
			return "U = %s should show %s decimals, not %s." % [row[0], row[1], JigProposal.decimals_for(row[0])]
	return ""


## Whatever the robot's condition and the unit's error, an early reading that would change the
## verdict always shows as a trace that has not gone level, and a careful one always is level.
func test_an_early_reading_that_matters_always_shows() -> String:
	var seen_wrong: int = 0
	# U has two digits and TUR is at least 4:1, so the MPE is at least 40 of the last digit shown.
	for mpe_steps: int in [40, 45, 100, 345, 450]:
		for off: int in range(-mpe_steps * 3, mpe_steps * 3 + 1):
			var settled: float = float(off)
			var careful: Array[float] = JigProposal.trace(settled, JigProposal.CAREFUL_DWELL, 0)
			if not JigProposal.has_settled(careful) or careful[-1] != settled:
				return "A careful reading of %s must settle on it: %s" % [settled, careful]
			for condition: int in range(0, int(JigProposal.WORN_AT), 3):
				var points: Array[float] = JigProposal.trace(settled, JigProposal.dwell(condition), 0)
				var early: String = CalUncertainty.classify(points[-1], mpe_steps, mpe_steps)
				if early == CalUncertainty.classify(settled, mpe_steps, mpe_steps):
					continue
				seen_wrong += 1
				if JigProposal.has_settled(points):
					return "Condition %d, %s of ±%d: called %s with a level trace %s." % [condition, settled, mpe_steps, early, points]
	return "" if seen_wrong > 100 else "The sweep must meet early readings that are wrong: %d" % seen_wrong


func test_grades_are_trust_not_robot_numbers() -> String:
	var ask: Dictionary = { "job": "calibrate", "ask": true }
	for row: Array in [[[], 1], [[{ "job": "water" }], 1], [[{ "job": "calibrate" }], 3], [[{ "job": "calibrate" }, ask], 2]]:
		if JigProposal.grade(row[0]) != row[1]:
			return "Cards %s work at grade %s." % [row[0], row[1]]
	for of_grade: int in [1, 2, 3]:
		if JigProposal.grade_name(of_grade) != "Jig-%d" % of_grade or JigProposal.grade_text(of_grade) == "":
			return "Grade %d needs its name and its line." % of_grade
	return ""


func test_lines_exist_and_never_judge_an_open_card() -> String:
	for key: String in ["how", "accepted", "differs", "rejected_well", "rejected", "lapsed", "withdrawn_unit", "withdrawn_standard",
			"withdrawn_tagged", "withdrawn_gone", "declined", "overridden", "closed"]:
		if JigProposal.line(key) == "":
			return "No line for %s." % key
	var values: Dictionary = { "number": 1, "unit": "X", "verdict": "PASS" }
	# The proposal's line depends on its number alone.
	for number: int in range(1, 9):
		values["number"] = number
		var said: String = JigProposal.line("proposed", values)
		if said.contains("{") or not said.contains("X") or not said.contains("PASS"):
			return "A proposal line is not filled in: %s" % said
		for word: String in ["guard", "worn", "settl", "overdue", "recall"]:
			if said.to_lower().contains(word):
				return "A proposal line hints: %s" % said
	return ""


# --- Cards ----------------------------------------------------------------------------

func test_cards_ask_only_when_told_to() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.set_robot_card_signing(ROBOT, 0, "alone")
		var count: int = gs.cal_log.size()
		_tick(gs, 7.01)
		if gs.cal_log.size() != count + 1 or not gs.robot_proposals.is_empty() or gs.cal_log.back().has("signed_by"):
			return "A card that does not ask calibrates by itself."
		# A card from an old save has no such key.
		gs.robots[ROBOT]["cards"][0].erase("ask")
		gs.get_sensor(TARGET).cal_due_day = 9
		_tick(gs, 8.01)
		if gs.cal_log.size() != count + 2 or not gs.robot_proposals.is_empty():
			return "An old card calibrates by itself."
		gs.robots[ROBOT]["cards"][0]["ask"] = "yes"
		if gs.farm_dict_problem(gs.farm_to_dict()) == "":
			return "A bad 'ask' must not load."
		gs.robots[ROBOT]["cards"][0]["ask"] = true
		if not gs.robot_card_text(gs.robot_cards(ROBOT)[0]).begins_with("PROPOSE A CALIBRATION OF "):
			return "An ask-first card says so: %s" % gs.robot_card_text(gs.robot_cards(ROBOT)[0])
		gs.robots[ROBOT]["cards"] = [{ "trigger": "clock", "job": "water", "hour": 6, "every_days": 1, "last_day": 8, "added_by": HOST }]
		return "" if gs.set_robot_card_signing(ROBOT, 0, "ask") != "" and gs.set_robot_card_signing(ROBOT, 5, "ask") != "" \
			and gs.set_robot_card_signing("TR-9", 0, "ask") != "" else "Only a CALIBRATE card can ask.")


func test_a_reading_adjusts_nothing_and_matches_the_record() -> String:
	return _run(func(gs: GameStateScript) -> String:
		# A standard and a robot that are off too: the reading sees the unit through both.
		var sensor: DriftingSensor = gs.get_sensor(TARGET)
		gs.get_sensor(sensor.calibrated_by).error = 0.1
		gs.get_sensor(GRIP).error = 2.0
		var count: int = gs.cal_log.size()
		var proposal: Dictionary = _propose(gs, 0.5)
		if proposal.is_empty() or gs.cal_log.size() != count or sensor.error != 0.5 * sensor.mpe or sensor.cal_due_day != 8:
			return "It must leave a proposal and touch nothing: %s" % [gs.phone_log.slice(-2)]
		var budget: Dictionary = gs.calibration_budget(TARGET, HOST, true)
		if absf(proposal["expanded_uncertainty"] - budget["expanded_uncertainty"]) > 0.005 or proposal["mpe"] != sensor.mpe:
			return "U and the MPE come from the robot's budget: %s" % proposal
		if proposal["verdict"] != CalUncertainty.PASS or not JigProposal.tells(gs, proposal).is_empty():
			return "A plain pass is right: %s" % proposal
		if _said(gs, "JIG-2 (Trellis TR-1): My result for the Rover Tire Gauge is PASS. This is proposal 1.") != 1:
			return "One phone line: %s" % [gs.phone_log.slice(-2)]
		_tick(gs, 7.02)
		if gs.robot_proposals[ROBOT]["number"] != 1:
			return "One open proposal a robot."
		# The encoder and the grip wear a little with the reading: put them back.
		for id: String in gs.robot_sensor_ids(ROBOT):
			gs.get_sensor(id).error = 0.0
		gs.get_sensor(GRIP).error = 2.0
		if _answer(gs, true) != "":
			return "Accepting a good one: %s" % [gs.phone_log.slice(-2)]
		var record: Dictionary = gs.cal_log.back()
		if gs.cal_log.size() != count + 1 or record["performed_by"] != ROBOT or record["signed_by"] != HOST or not record["traceable"]:
			return "One real record, by the robot, signed by the player: %s" % record
		if absf(record["as_found"] - proposal["as_found"]) > 0.0051 or record["result"] != proposal["verdict"]:
			return "The reading is what calibrate() finds: %s, %s" % [record["as_found"], proposal["as_found"]]
		if not gs.robot_proposals.is_empty():
			return "An accepted proposal is gone."
		# The signature is saved, so a farm must check it on load like its neighbours.
		var saved: Dictionary = gs.farm_to_dict()
		if gs.farm_dict_problem(saved) != "":
			return "A signed record must load: %s" % gs.farm_dict_problem(saved)
		var bad_one: Dictionary = gs.farm_to_dict()
		(bad_one["cal_log"] as Array)[-1]["signed_by"] = 7
		return "" if gs.farm_dict_problem(bad_one) != "" else "A signature that is not text must not load.")


## A kept robot against a good standard, over many errors, robots' errors and standards: the
## only wrong verdict it can give is a pass inside the guard band, which its own figures show.
func test_a_kept_robot_is_wrong_only_in_the_guard_band() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261222
		var wrong: int = 0
		for i: int in 600:
			gs.robot_proposals.clear()
			gs.gear_condition["robot"] = rng.randf_range(JigProposal.WORN_AT, 100.0)
			var sensor: DriftingSensor = gs.get_sensor(TARGET)
			sensor.error = rng.randf_range(-1.5, 1.5) * sensor.mpe
			for id: String in gs.robot_sensor_ids(ROBOT):
				gs.get_sensor(id).error = rng.randf_range(-1.0, 1.0) * gs.get_sensor(id).mpe
			var problem: String = JigProposal.read(gs, ROBOT, TARGET, HOST)
			if problem != "":
				return problem
			var proposal: Dictionary = gs.robot_proposals[ROBOT]
			var limit: float = CalUncertainty.acceptance_limit(proposal["mpe"], proposal["expanded_uncertainty"])
			var inside: bool = absf(proposal["as_found"]) > limit and absf(proposal["as_found"]) <= proposal["mpe"]
			var found: Array[String] = JigProposal.tells(gs, proposal)
			if found != ((["guard_band"] if inside else []) as Array[String]) and not (found.is_empty() and not inside):
				return "Wrong for no visible cause: %s %s" % [found, proposal]
			if inside and (proposal["verdict"] != CalUncertainty.PASS or JigProposal.right_verdict(proposal) != CalUncertainty.INDETERMINATE):
				return "In the guard band it says pass and the rule says indeterminate: %s" % proposal
			wrong += int(inside)
		return "" if wrong > 0 and wrong < 60 else "Nearly always right, and not always: %d of 600" % wrong)


# --- The three causes -------------------------------------------------------------------

func test_guard_band_cause() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var proposal: Dictionary = _propose(gs, 0.993)
		if proposal["verdict"] != CalUncertainty.PASS or JigProposal.tells(gs, proposal) != (["guard_band"] as Array[String]):
			return "Between the limit and the MPE it calls a pass: %s" % proposal
		var xp: int = gs.skill_xp("calibration")
		var count: int = gs.cal_log.size()
		if _answer(gs, false) != "" or gs.cal_log.size() != count:
			return "A rejection writes no record."
		if gs.skill_xp("calibration") != xp + int(DataManager.get_record(&"skills", JigProposal.REJECTION_XP, "xp_sources")["xp"]):
			return "Catching it earns its XP."
		if _said(gs, "You were right to reject that one.") != 1 or gs.robot_proposals[ROBOT]["state"] != JigProposal.READING:
			return "It says so and reads again."
		_tick(gs, 7.02)
		if gs.robot_proposals[ROBOT]["state"] != JigProposal.READING:
			return "The second reading takes its time."
		_tick(gs, 7.04)
		var second: Dictionary = gs.robot_proposals[ROBOT]
		if second.get("verdict") != CalUncertainty.INDETERMINATE or second["number"] != 2 or not JigProposal.tells(gs, second).is_empty():
			return "The second reading uses the whole rule: %s" % second
		xp = gs.skill_xp("calibration")
		if _answer(gs, true) != "" or gs.cal_log.back()["result"] != CalUncertainty.INDETERMINATE or _said(gs, "We both agreed") != 0:
			return "Signed as indeterminate, and the record agrees: %s" % [gs.phone_log.slice(-3)]
		return "" if gs.skill_xp("calibration") == xp else "Accepting earns no Calibration XP.")


func test_accepting_a_guard_band_pass_records_what_is_true() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_propose(gs, 0.993)
		var fines: int = gs.credits
		if _answer(gs, true) != "" or gs.cal_log.back()["result"] != CalUncertainty.INDETERMINATE or gs.credits != fines:
			return "The record has the real result, and nothing else is charged: %s" % gs.cal_log.back()
		return "" if _said(gs, "The record says INDETERMINATE, but my card said PASS,") == 1 else "It says so: %s" % [gs.phone_log.slice(-3)])


func test_a_worn_robot_reads_too_early() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.gear_condition["robot"] = 10.0
		var proposal: Dictionary = _propose(gs, 1.2)
		if proposal["verdict"] != CalUncertainty.PASS or JigProposal.tells(gs, proposal) != (["settling"] as Array[String]):
			return "It stops early and calls a failed unit a pass: %s" % proposal
		if absf(proposal["trace"][-1]) <= absf(proposal["trace"][-2]) or proposal["trace"][-1] != proposal["as_found"]:
			return "The trace still climbs to the reading: %s" % [proposal["trace"]]
		_answer(gs, false)
		_tick(gs, 7.04)
		var second: Dictionary = gs.robot_proposals[ROBOT]
		if second["verdict"] != CalUncertainty.FAIL or not JigProposal.tells(gs, second).is_empty():
			return "Read again, it waits it out: %s" % second
		# The same card, accepted instead.
		gs.robot_proposals.clear()
		if JigProposal.read(gs, ROBOT, TARGET, HOST) != "" or _answer(gs, true) != "" or gs.cal_log.back()["result"] != CalUncertainty.FAIL:
			return "Accepted, the record is the real fail: %s" % gs.cal_log.back()
		return "" if gs.get_sensor(TARGET).cal_interval_days < 5 else "And it counts as one.")


func test_a_standard_that_lapsed_after_the_reading() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var standard: DriftingSensor = gs.get_sensor(gs.get_sensor(TARGET).calibrated_by)
		standard.cal_due_day = 8
		var proposal: Dictionary = _propose(gs, 0.3, 7.9)
		if not JigProposal.tells(gs, proposal).is_empty():
			return "In date on the day of the reading."
		_tick(gs, 8.1)
		var shown: String = JigProposal.standard_text(gs, proposal)
		if JigProposal.tells(gs, proposal) != (["standard"] as Array[String]) or not shown.contains("due day 8. Today is day 9."):
			return "The day after, the card's own dates say so: %s" % shown
		_answer(gs, false)
		var count: int = gs.cal_log.size()
		_tick(gs, 8.2)
		if not gs.robot_proposals.is_empty() or gs.cal_log.size() != count or _said(gs, "I will not make a proposal.") != 1:
			return "Rejected, it declines to read against it: %s" % [gs.phone_log.slice(-3)]
		return "")


func test_accepting_against_a_lapsed_standard_breaks_the_chain() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var standard: DriftingSensor = gs.get_sensor(gs.get_sensor(TARGET).calibrated_by)
		standard.cal_due_day = 8
		_propose(gs, 0.3, 7.9)
		_tick(gs, 8.1)
		var due: int = gs.get_sensor(TARGET).cal_due_day
		if _answer(gs, true) != "" or gs.cal_log.back()["traceable"] or not gs.cal_log.back()["standard_overdue"]:
			return "Accepted, the record is real and not traceable: %s" % gs.cal_log.back()
		return "" if gs.get_sensor(TARGET).cal_due_day == due else "So the unit is still due.")


func test_a_standard_recalled_after_the_reading() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var proposal: Dictionary = _propose(gs, 0.3)
		gs.suspect_units[proposal["standard_id"]] = 8
		if JigProposal.tells(gs, proposal) != (["standard"] as Array[String]) \
				or not JigProposal.standard_text(gs, proposal).contains("Recall notice, day 8."):
			return "A recall shows on the card: %s" % JigProposal.standard_text(gs, proposal)
		return "")


# --- Answers ------------------------------------------------------------------------------

func test_two_answers_at_once_make_one_record() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var commands: Node = CommandsScript.new()
		commands.state = gs
		var number: int = _propose(gs, 0.4)["number"]
		var count: int = gs.cal_log.size()
		var first: Variant = commands.execute(GUEST, &"answer_jig_proposal", [ROBOT, number, true])
		var second: Variant = commands.execute(HOST, &"answer_jig_proposal", [ROBOT, number, true])
		var late: Variant = commands.execute(HOST, &"answer_jig_proposal", [ROBOT, number, false])
		commands.free()
		if str(first) != "" or str(second) == "" or str(late) == "":
			return "The first answer counts: '%s' '%s' '%s'" % [first, second, late]
		if gs.cal_log.size() != count + 1 or gs.cal_log.back()["signed_by"] != GUEST or gs.cal_log.back()["programmed_by"] != HOST:
			return "One record, signed by the guest, to the host's program: %s" % gs.cal_log.back()
		return "" if gs.robot_proposals.is_empty() else "And nothing is left open.")


func test_an_old_number_never_answers_a_new_card() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_propose(gs, 0.4)
		_answer(gs, false, GUEST)
		if _said(gs, "My feelings are not hurt") != 1:
			return "A needless rejection costs time and no more: %s" % [gs.phone_log.slice(-2)]
		_tick(gs, 7.05)
		if gs.answer_jig_proposal(ROBOT, 1, true, HOST) == "" or gs.robot_proposals[ROBOT]["number"] != 2:
			return "An answer to card 1 must not sign card 2."
		gs.set_rover_uplink("rover_1", false)
		var problem: String = _answer(gs, true)
		gs.set_rover_uplink("rover_1", true)
		return "" if problem.contains("line of sight") and not gs.robot_proposals.is_empty() else "No line of sight, no answer yet.")


func test_a_needless_rejection_earns_nothing() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_propose(gs, 0.4)
		var xp: int = gs.skill_xp("calibration")
		_answer(gs, false)
		if gs.skill_xp("calibration") != xp:
			return "No XP for rejecting a good one."
		# Nor for a bad one on a unit calibrated yesterday.
		gs.robot_proposals.clear()
		gs.get_sensor(TARGET).last_cal_day = 8
		gs.get_sensor(TARGET).error = 0.993 * gs.get_sensor(TARGET).mpe
		JigProposal.read(gs, ROBOT, TARGET, HOST)
		_answer(gs, false)
		return "" if gs.skill_xp("calibration") == xp else "It can't be farmed.")


func test_it_is_withdrawn_when_it_no_longer_stands() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_propose(gs, 0.4)
		gs.calibrate(TARGET, GUEST)
		if not JigProposal.open_one(gs, ROBOT).is_empty() or _answer(gs, true) == "" or _said(gs, "a human calibrated the Rover Tire Gauge first.") != 1:
			return "Calibrated by hand, the proposal goes, and says so once: %s" % [gs.phone_log.slice(-3)]
		_tick(gs, 7.03)
		if _said(gs, "a human calibrated") != 1 or not gs.robot_proposals.is_empty():
			return "Once."
		JigProposal.read(gs, ROBOT, TARGET, HOST)
		var standard_id: String = gs.get_sensor(TARGET).calibrated_by
		gs.certificates[standard_id] = { "id": "NEW-1", "standard_id": standard_id }
		_tick(gs, 7.04)
		if not gs.robot_proposals.is_empty() or _said(gs, "has a new certificate") != 1:
			return "A standard with a new certificate makes the reading history."
		# Nobody taps.
		JigProposal.read(gs, ROBOT, TARGET, HOST)
		gs.robots[ROBOT]["cards"] = []
		var count: int = gs.cal_log.size()
		_tick(gs, 8.9)
		if gs.robot_proposals.is_empty():
			return "It waits two days."
		_tick(gs, 9.1)
		_tick(gs, 9.2)
		return "" if gs.robot_proposals.is_empty() and _said(gs, "so I have stopped waiting.") == 1 and gs.cal_log.size() == count else "Then it lapses, and says so once.")


func test_the_interlock() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_propose(gs, 0.4)
		var count: int = gs.cal_log.size()
		var number: int = gs.robot_proposals[ROBOT]["number"]
		gs.get_sensor(GRIP).error = 1.5 * gs.get_sensor(GRIP).mpe
		if not _answer(gs, true).contains("it has stopped work") or gs.cal_log.size() != count or gs.robot_proposals[ROBOT]["number"] != number:
			return "A holding robot calibrates nothing, and the card stays."
		_answer(gs, false)
		_tick(gs, 7.2)
		if gs.robot_proposals[ROBOT]["state"] != JigProposal.READING:
			return "Nor does it read again."
		gs.robot_proposals.clear()
		gs.get_sensor(GRIP).error = 0.0
		JigProposal.read(gs, ROBOT, TARGET, HOST)
		gs.get_sensor(GRIP).error = 1.5 * gs.get_sensor(GRIP).mpe
		gs.set_interlock_override(ROBOT, true, GUEST)
		_tick(gs, 7.21)
		if gs.cal_log.size() != count + 1 or gs.cal_log.back()["signed_by"] != GUEST or not gs.robot_proposals.is_empty():
			return "Overridden, it signs for whoever did that: %s" % [gs.phone_log.slice(-3)]
		gs.get_sensor(TARGET).cal_due_day = 9
		_tick(gs, 8.1)
		return "" if gs.cal_log.size() == count + 2 and gs.robot_proposals.is_empty() else "And its cards no longer ask.")


func test_a_tagged_unit_gets_no_proposal() -> String:
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = 7.0
	var gs := TaggingFarm.new()
	gs.build_registry()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	for id: String in ["torque_standard", "rotary_table", "reference_gauge", "field_meter_dc"]:
		gs.owned_standards[id] = 0
		gs.certificates[id] = { "id": "TEST-" + id, "standard_id": id }
		gs.get_sensor(id).cal_due_day = 1000
	gs.robots = { ROBOT: { "frame": "trellis", "name": ROBOT, "state": "released", "done_day": 1, "ordered_by": HOST } }
	gs._sync_robot_sensors(gs.robots)
	_ready_robot(gs)
	gs.tags = [TARGET]
	var problem: String = ""
	_tick(gs, 7.01)
	if not gs.robot_proposals.is_empty():
		problem = "A tagged unit gets no proposal."
	gs.tags = []
	_tick(gs, 7.02)
	if problem == "" and gs.robot_proposals.is_empty():
		problem = "With the tag off, the same card proposes the same day: %s" % [gs.phone_log.slice(-2)]
	# The robot's own encoder tagged: it signs nothing until that is off.
	gs.tags = ["robot_joint_encoder@TR-1"]
	if problem == "" and (not _answer(gs, true).contains("tagged DO NOT USE") or gs.robot_proposals.is_empty() or not gs.cal_log.is_empty()):
		problem = "A robot with its encoder tagged calibrates nothing, and the card stays."
	gs.tags = [TARGET]
	if problem == "" and (not JigProposal.open_one(gs, ROBOT).is_empty() or _answer(gs, true) == "" or _said(gs, "is tagged DO NOT USE") != 1):
		problem = "Tagged later, the proposal goes."
	gs.free()
	GameClock.elapsed_days = saved
	return problem


# --- Saves and co-op -------------------------------------------------------------------------

func test_saves() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_propose(gs, 0.4)
		for state: String in [JigProposal.OPEN, JigProposal.READING]:
			var result: Dictionary = SaveGame.from_bytes(SaveGame.to_bytes({
				"farm": gs.farm_to_dict(), "clock": { "elapsed_days": GameClock.elapsed_days } }), "proposals")
			if not result.has("data"):
				return str(result.get("problem", "No save."))
			var loaded: GameStateScript = GameStateScript.new()
			loaded.build_registry()
			var problem: String = loaded.farm_from_dict(result["data"]["farm"])
			var same: bool = loaded.robot_proposals == gs.robot_proposals and gs.robot_proposals[ROBOT]["state"] == state
			loaded.free()
			if problem != "" or not same:
				return "A proposal (%s) must come back from a save: %s" % [state, problem]
			_answer(gs, false)
		var old: Dictionary = gs.farm_to_dict()
		old.erase("robot_proposals")
		old["robots"][ROBOT].erase("proposals_made")
		if gs.farm_dict_problem(old) != "":
			return "An old save loads: %s" % gs.farm_dict_problem(old)
		gs.put_farm(old)
		return "" if gs.robot_proposals.is_empty() else "With no proposals.")


func test_bad_saves_are_refused() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_propose(gs, 0.4)
		var good: Dictionary = gs.farm_to_dict()
		var bad: Array[Callable] = [
			func(d: Dictionary) -> void: d["robot_proposals"]["TR-9"] = d["robot_proposals"][ROBOT],
			func(d: Dictionary) -> void: d["robot_proposals"][ROBOT] = 3,
			func(d: Dictionary) -> void: d["robot_proposals"][ROBOT]["state"] = "maybe",
			func(d: Dictionary) -> void: d["robot_proposals"][ROBOT]["state"] = 1,
			func(d: Dictionary) -> void: d["robot_proposals"][ROBOT]["as_found"] = "0",
			func(d: Dictionary) -> void: d["robot_proposals"][ROBOT]["mpe"] = INF,
			func(d: Dictionary) -> void: d["robot_proposals"][ROBOT]["log_size"] = -1,
			func(d: Dictionary) -> void: d["robot_proposals"][ROBOT]["decimals"] = 400,
			func(d: Dictionary) -> void: d["robot_proposals"][ROBOT]["verdict"] = "fine",
			func(d: Dictionary) -> void: d["robot_proposals"][ROBOT]["trace"] = [1.0],
			func(d: Dictionary) -> void: (d["robot_proposals"][ROBOT]["trace"] as Array)[2] = "x",
			func(d: Dictionary) -> void: d["robot_proposals"][ROBOT].erase("certificate"),
			func(d: Dictionary) -> void: d["robots"][ROBOT]["proposals_made"] = -1,
		]
		for i: int in bad.size():
			var data: Dictionary = good.duplicate(true)
			bad[i].call(data)
			if gs.farm_dict_problem(data) == "":
				return "Bad save %d must be refused." % i
		return gs.farm_dict_problem(good))


## A guest gets exactly the host's proposal, sent with robots_changed, and nothing in it names
## the flaw or holds the unit's true error.
func test_a_guest_sees_the_same_card_and_no_more() -> String:
	return _run(func(gs: GameStateScript) -> String:
		if not "robot_proposals" in FarmSync.SHOWN_BY[&"robots_changed"]:
			return "A new proposal must refresh a guest's panel."
		gs.gear_condition["robot"] = 10.0
		var proposal: Dictionary = _propose(gs, 1.2)
		var allowed: Array[String] = ["state", "number", "target", "programmed_by", "as_found", "mpe", "expanded_uncertainty", "k",
			"decimals", "trace", "verdict", "standard_id", "certificate", "read_at", "log_size"]
		for key: Variant in proposal:
			if not str(key) in allowed:
				return "'%s' is not on the card." % key
		var sensor: DriftingSensor = gs.get_sensor(TARGET)
		var host_card: Array[String] = JigCardUI.lines(gs, proposal)
		for value: Variant in [sensor.error, snappedf(sensor.error, 0.01)]:
			if value in proposal.values() or value in proposal["trace"]:
				return "The settled error is not sent: %s" % proposal
		for shown: String in host_card:
			for word: String in ["guard", "worn", "early", "wrong", "limit", "overdue"]:
				if shown.to_lower().contains(word):
					return "The card names the flaw: %s" % shown
		if str(host_card).contains(SP811.number(CalUncertainty.acceptance_limit(proposal["mpe"], proposal["expanded_uncertainty"]), 2)):
			return "The acceptance limit is not printed."
		var bytes: PackedByteArray = FarmSync.capture(gs)
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		var was: bool = FarmCommands.guest
		FarmCommands.guest = true
		var got: Dictionary = SaveGame.from_bytes(bytes, "host")
		var problem: String = str(got.get("problem", ""))
		if problem == "":
			problem = guest.farm_from_dict(got["data"]["farm"])
		if problem == "" and (guest.robot_proposals != gs.robot_proposals or JigCardUI.lines(guest, guest.robot_proposals[ROBOT]) != host_card):
			problem = "The guest's card differs."
		FarmCommands.guest = was
		guest.free()
		return problem)


# --- The panel ---------------------------------------------------------------------------------

func test_the_card_on_the_robots_panel() -> String:
	var panel: RefCounted = PanelTest.new()
	# The whole farm goes back: a signed calibration also earns lab XP, which can send Odalys's mug.
	var kept: Dictionary = SaveGame.snapshot()
	var held: Dictionary = panel._globals()
	var problem: String = panel._make_released_robot()
	var ui: RobotsUI = null
	if problem == "":
		for id: String in GameState.robot_sensor_ids(ROBOT) + GameState.standard_ids():
			GameState.get_sensor(id).error = 0.0
		panel._set_skill("robotics", 15)
		panel._set_skill("calibration", 10)
		GameState.get_sensor(TARGET).error = 0.4 * GameState.get_sensor(TARGET).mpe
		problem = GameState.add_robot_calibrate_card(ROBOT, TARGET)
		ui = panel._open_ui(true)
	if problem == "" and not panel._has_text(ui, "Works as Jig-3"):
		problem = "A card that does not ask works as Jig-3: %s" % [panel._row_texts(ui)]
	if problem == "":
		await panel._press(panel._find_button(ui._rows, "CARD 1, CHANGE TO: ASKS EVERY TIME"))
		if not GameState.robot_cards(ROBOT)[0]["ask"] or not panel._has_text(ui, "Works as Jig-2") or not panel._has_text(ui, "CHANGE TO: SIGNS ALONE"):
			problem = "The card is switched to ask: %s" % [panel._row_texts(ui)]
	if problem == "":
		problem = JigProposal.read(GameState, ROBOT, TARGET, HOST)
		await panel._frame()
		var texts: Array[String] = panel._all_texts(ui)
		var expected: Array[String] = JigCardUI.lines(GameState, GameState.robot_proposals[ROBOT])
		for line: String in expected:
			if problem == "" and not line in texts:
				problem = "The card is missing '%s': %s" % [line, texts]
		var focused: Button = ui.get_viewport().gui_get_focus_owner() as Button
		if problem == "" and (focused == null or focused.text == "ACCEPT AND SIGN"):
			problem = "A card that arrives must not put the focus on ACCEPT: %s" % focused
	if problem == "":
		if panel._has_text(ui, "guard band, where"):
			problem = "HOW? starts shut."
		await panel._press(panel._find_button(ui._rows, "HOW?"))
		if problem == "" and not panel._has_text(ui, "√(MPE² − U²)"):
			problem = "HOW? gives the rule."
	if problem == "":
		var count: int = GameState.cal_log.size()
		await panel._press(panel._find_button(ui._rows, "REJECT AND READ AGAIN"))
		if GameState.cal_log.size() != count or not panel._has_text(ui, "It is reading the Rover Tire Gauge again."):
			problem = "Rejected, it says it reads again: %s" % [panel._row_texts(ui)]
		GameState.robot_proposals.clear()
		JigProposal.read(GameState, ROBOT, TARGET, HOST)
		await panel._press(panel._find_button(ui._rows, "ACCEPT AND SIGN"))
		if problem == "" and (GameState.cal_log.size() != count + 1 or GameState.cal_log.back().get("signed_by") != HOST
				or panel._find_button(ui._rows, "ACCEPT AND SIGN") != null or not "Signed" in ui._result.text):
			problem = "Accepted, it is signed and gone: %s" % ui._result.text
	if ui != null:
		panel._close_ui(ui)
	panel._put_back(held)
	var back: String = SaveGame.restore(kept)
	return problem if problem != "" else back


## Signing a card read against a bad standard is on the player, and pays no robot XP.
func test_signing_against_a_bad_standard_pays_no_robot_xp() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var standard: DriftingSensor = gs.get_sensor(gs.get_sensor(TARGET).calibrated_by)
		standard.cal_due_day = 8
		_propose(gs, 0.3, 7.9)
		_tick(gs, 8.1)
		var xp: int = gs.skill_xp("robotics")
		if _answer(gs, true) != "" or gs.cal_log.back()["traceable"]:
			return "Signed against the lapsed standard: %s" % gs.cal_log.back()
		return "" if gs.skill_xp("robotics") == xp else "A record that is not traceable pays no robot XP.")


## A correct rejection pays once per unit until it is next calibrated, and that survives a save.
func test_a_correct_rejection_pays_once_per_calibration() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var unit: DriftingSensor = gs.get_sensor(TARGET)
		unit.last_cal_day = 0
		_propose(gs, 0.993, 7.01)
		var xp: int = gs.skill_xp("calibration")
		_answer(gs, false)
		var paid: int = gs.skill_xp("calibration")
		if paid <= xp:
			return "The first correct rejection pays."
		gs.robot_proposals.clear()
		if JigProposal.read(gs, ROBOT, TARGET, HOST) != "" or JigProposal.tells(gs, gs.robot_proposals[ROBOT]).is_empty():
			return "It reads the same flawed card again: %s" % gs.robot_proposals
		_answer(gs, false)
		if gs.skill_xp("calibration") != paid:
			return "The same unit pays once."
		var old: Dictionary = gs.farm_to_dict()
		if not old.has("rejection_paid") or gs.farm_dict_problem(old) != "":
			return "The payment is saved: %s" % gs.farm_dict_problem(old)
		old.erase("rejection_paid")
		if gs.farm_dict_problem(old) != "":
			return "An old save loads: %s" % gs.farm_dict_problem(old)
		unit.last_cal_day = 1
		gs.robot_proposals.clear()
		if JigProposal.read(gs, ROBOT, TARGET, HOST) != "":
			return "A new reading."
		_answer(gs, false)
		return "" if gs.skill_xp("calibration") > paid else "Calibrated since, it pays again.")


func test_a_standard_with_no_certificate_says_so() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var standard_id: String = gs.get_sensor(TARGET).calibrated_by
		gs.certificates.erase(standard_id)
		gs.get_sensor(TARGET).error = 0.3 * gs.get_sensor(TARGET).mpe
		if JigProposal.read(gs, ROBOT, TARGET, HOST) != "":
			return "A proposal is made."
		var proposal: Dictionary = gs.robot_proposals[ROBOT]
		var shown: String = JigProposal.standard_text(gs, proposal)
		if not shown.contains("No certificate on file") or shown.contains("certificate ,"):
			return "The card says so plainly: %s" % shown
		return "" if "standard" in JigProposal.tells(gs, proposal) else "And it is a tell.")


func test_a_save_naming_a_unit_that_does_not_exist_is_refused() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_propose(gs, 0.4)
		for key: String in ["target", "standard_id"]:
			var data: Dictionary = gs.farm_to_dict()
			data["robot_proposals"][ROBOT][key] = "no_such_unit"
			if gs.farm_dict_problem(data) == "":
				return "A proposal with a %s that does not exist must be refused." % key
		return "")


func test_a_proposal_naming_a_standard_the_unit_no_longer_uses_is_withdrawn() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_propose(gs, 0.4)
		var named: String = str(gs.robot_proposals[ROBOT]["standard_id"])
		var other: String = ""
		for id: String in gs.standard_ids():
			if id != named:
				other = id
				break
		if other == "":
			return "The test needs a second standard."
		gs.get_sensor(TARGET).calibrated_by = other  # as a save from before the standards changed loads
		if not JigProposal.open_one(gs, ROBOT).is_empty() or JigProposal.withdrawn_by(gs, gs.robot_proposals[ROBOT]) != "withdrawn_changed":
			return "A card naming the old kit must not stand."
		_tick(gs, 7.04)
		return "" if gs.robot_proposals.is_empty() else "It is dropped, not signed against the new standard.")
