extends RefCounted
## The review plan (scripts/metrology/review_plan.gd): how many of a robot's calibrations come to
## a player, what moves that, what always comes, and that an absent player loses nothing by it.
## Everything runs through the robots' own tick and the players' own commands.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const JobsTest: GDScript = preload("res://tests/test_robot_jobs.gd")
const PanelTest: GDScript = preload("res://tests/test_robots_ui.gd")
const ROBOT: String = "TR-1"
const GRIP: String = "robot_grip_torque@TR-1"
const ENCODER: String = "robot_joint_encoder@TR-1"
const TARGET: String = "rover_tire_pressure"
const OTHER: String = "rover_steering_encoder"
const HOST: String = "player_1"
const GUEST: String = "player_2"


## The robot job fixture at day 8, 06:00: a released robot, exact instruments, and one CALIBRATE
## card for TARGET that signs `how`.
func _run(body: Callable, how: String = ReviewPlan.HOW_PLAN) -> String:
	return JobsTest.new()._run(func(gs: GameStateScript) -> String:
		for who: String in [HOST, GUEST]:
			gs.player_skill_xp[who] = { "robotics": gs.xp_for_level(15), "calibration": gs.xp_for_level(10) }
		for id: String in gs.unit_ids():
			gs.get_sensor(id).cal_due_day = 1000
		_exact(gs)
		gs.add_robot_calibrate_card(ROBOT, TARGET)
		var problem: String = gs.set_robot_card_signing(ROBOT, 0, how)
		return problem if problem != "" else body.call(gs))


func _exact(gs: GameStateScript) -> void:
	for id: Variant in gs.sensors:
		if not gs.is_interlock_overridden(ROBOT) or str(id) != GRIP:
			gs.get_sensor(str(id)).error = 0.0


func _tick(gs: GameStateScript, elapsed: float) -> void:
	GameClock.elapsed_days = elapsed
	gs._run_robot_cards()


func _said(gs: GameStateScript, needle: String) -> int:
	return gs.phone_log.filter(func(row: Variant) -> bool: return str(row).contains(needle)).size()


func _plan(gs: GameStateScript) -> Dictionary:
	return ReviewPlan.of(gs.robots[ROBOT])


## The next morning the card's unit comes due, `ratio` × MPE off, and the robot does its work.
func _job(gs: GameStateScript, ratio: float = 0.3) -> Dictionary:
	_exact(gs)
	var unit: DriftingSensor = gs.get_sensor(TARGET)
	unit.error = ratio * unit.mpe
	var morning: float = floorf(GameClock.elapsed_days) + 1.0
	unit.cal_due_day = int(morning) + 2
	_tick(gs, morning + 0.01)
	return gs.robot_proposals.get(ROBOT, {})


## Works on until a sample comes and gives it. A worn robot stops before the trace is level.
func _sample(gs: GameStateScript, worn: bool = false) -> Dictionary:
	gs.gear_condition["robot"] = 10.0 if worn else 100.0
	for i: int in 12:
		var proposal: Dictionary = _job(gs)
		if not proposal.is_empty():
			return proposal
	return {}


func _answer(gs: GameStateScript, accept: bool, who: String = HOST) -> String:
	return gs.answer_jig_proposal(ROBOT, int(gs.robot_proposals.get(ROBOT, {}).get("number", 0)), accept, who)


## One sample, answered. After a rejection the second reading comes and is accepted.
func _look(gs: GameStateScript, accept: bool, worn: bool = false) -> String:
	var proposal: Dictionary = _sample(gs, worn)
	if proposal.get("look", "") != ReviewPlan.LOOK_SAMPLE or JigProposal.tells(gs, proposal).is_empty() == worn:
		return "A %s sample should come: %s" % ["worn" if worn else "sound", proposal]
	var problem: String = _answer(gs, accept)
	if problem != "" or accept:
		return problem
	_tick(gs, GameClock.elapsed_days + 0.05)
	if gs.robot_proposals.get(ROBOT, {}).get("look", "") != ReviewPlan.LOOK_SECOND:
		return "A second reading should come: %s" % gs.robot_proposals
	return _answer(gs, true)


func _looks(gs: GameStateScript, count: int) -> String:
	for i: int in count:
		var problem: String = _look(gs, true)
		if problem != "":
			return problem
	return ""


func _set_level(gs: GameStateScript, level: String) -> void:
	gs.robots[ROBOT]["review"] = ReviewPlan.fresh()
	gs.robots[ROBOT]["review"]["level"] = level
	gs.robots[ROBOT]["review"]["lost_log"] = gs.cal_log.size() if level == ReviewPlan.ASKS else 0


# --- The count --------------------------------------------------------------------------

func test_every_fifth_comes_to_you_and_the_panel_counts_down() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var count: int = gs.cal_log.size()
		for left: int in [5, 4, 3, 2]:
			if ReviewPlan.next_look(gs.robots[ROBOT]) != left or not "Next look in %d." % left in ReviewPlan.panel_lines(gs.robots[ROBOT])[0]:
				return "%d to go: %s" % [left, ReviewPlan.panel_lines(gs.robots[ROBOT])]
			if not _job(gs).is_empty() or gs.cal_log.back().has("signed_by"):
				return "It signs the first four alone."
		if gs.cal_log.size() != count + 4 or ReviewPlan.panel_lines(gs.robots[ROBOT]) != (["Review plan: normal, 1 in 5. Next look in 1."] as Array[String]):
			return "Four records, and the next is the look: %s" % [ReviewPlan.panel_lines(gs.robots[ROBOT])]
		var proposal: Dictionary = _job(gs)
		if proposal.get("look", "") != ReviewPlan.LOOK_SAMPLE or gs.cal_log.size() != count + 4:
			return "The fifth waits for a player: %s" % proposal
		if _said(gs, "JIG-3 (Trellis TR-1): My result for the Rover Tire Gauge is PASS. This is proposal 1, and it is this one's turn") != 1:
			return "The phone says why: %s" % [gs.phone_log.slice(-2)]
		if _answer(gs, true, GUEST) != "" or gs.cal_log.back()["signed_by"] != GUEST or ReviewPlan.next_look(gs.robots[ROBOT]) != 5:
			return "Signed by whoever looked, and the count starts again."
		return "" if _plan(gs)["last"] == [true] else "It remembers the look: %s" % _plan(gs))


# --- The switches ------------------------------------------------------------------------

func test_a_good_rejection_tightens_and_five_good_ones_loosen() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var problem: String = _look(gs, false, true)
		if problem != "":
			return problem
		if _plan(gs)["level"] != ReviewPlan.TIGHTENED or _plan(gs)["last"] != [false]:
			return "Normal to tightened, and the second reading is no sample: %s" % _plan(gs)
		if _said(gs, "My review plan is now tightened, 1 in 2. The reason is that you rejected proposal 1, and you were right to.") != 1:
			return "One line says so: %s" % [gs.phone_log.slice(-6)]
		problem = _looks(gs, 4)
		if problem != "" or _plan(gs)["level"] != ReviewPlan.TIGHTENED:
			return "Four are not enough: %s %s" % [problem, _plan(gs)]
		problem = _look(gs, true)
		if problem != "" or _plan(gs)["level"] != ReviewPlan.NORMAL:
			return "Five are: %s %s" % [problem, _plan(gs)]
		return "" if _said(gs, "My review plan is now normal, 1 in 5. The reason is that proposal") == 1 else "And it says so.")


func test_ten_good_ones_reduce_and_one_good_rejection_ends_that() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var problem: String = _looks(gs, 9)
		if problem != "" or _plan(gs)["level"] != ReviewPlan.NORMAL:
			return "Nine are not enough: %s %s" % [problem, _plan(gs)]
		problem = _look(gs, true)
		if problem != "" or _plan(gs)["level"] != ReviewPlan.REDUCED or ReviewPlan.next_look(gs.robots[ROBOT]) != 10:
			return "Ten are, and the next look is ten away: %s %s" % [problem, _plan(gs)]
		problem = _look(gs, false, true)
		if problem != "" or _plan(gs)["level"] != ReviewPlan.NORMAL or (_plan(gs)["last"] as Array).count(true) != 9:
			return "Any good rejection ends it: %s %s" % [problem, _plan(gs)]
		return "")


## A missed bad sample ends the run, and says nothing: the card never tells which ones are bad.
func test_a_bad_one_accepted_starts_the_run_again() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_set_level(gs, ReviewPlan.TIGHTENED)
		var problem: String = _looks(gs, 4)
		if problem == "":
			problem = _look(gs, true, true)
		if problem == "":
			problem = _looks(gs, 4)
		if problem != "" or _plan(gs)["level"] != ReviewPlan.TIGHTENED:
			return "A miss is no good look: %s %s" % [problem, _plan(gs)]
		problem = _look(gs, true)
		return "" if problem == "" and _plan(gs)["level"] == ReviewPlan.NORMAL else "Five after it are: %s %s" % [problem, _plan(gs)])


func test_a_needless_rejection_moves_nothing() -> String:
	return _run(func(gs: GameStateScript) -> String:
		for level: String in [ReviewPlan.NORMAL, ReviewPlan.TIGHTENED, ReviewPlan.REDUCED]:
			_set_level(gs, level)
			var problem: String = _looks(gs, 2) if level != ReviewPlan.REDUCED else ""
			var run: int = _plan(gs)["run"]
			var xp: int = gs.skill_xp("calibration")
			for i: int in 3:
				if problem == "":
					problem = _look(gs, false)
			if problem != "" or _plan(gs)["level"] != level or _plan(gs)["run"] != run or _plan(gs)["rejects"] != 0 or gs.skill_xp("calibration") != xp:
				return "%s: %s %s" % [level, problem, _plan(gs)]
		return "" if _said(gs, "My review plan is now") == 0 else "Nothing to say.")


func test_two_good_rejections_while_tightened_lose_the_plan() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var problem: String = ""
		for worn: bool in [true, true, false, true]:
			if problem == "":
				problem = _look(gs, not worn, worn)
		if problem != "" or _plan(gs)["level"] != ReviewPlan.TIGHTENED or _plan(gs)["rejects"] != 1:
			return "A good look between them keeps the plan: %s %s" % [problem, _plan(gs)]
		problem = _look(gs, false, true)
		if problem != "" or _plan(gs)["level"] != ReviewPlan.ASKS:
			return "Two in a row lose it: %s %s" % [problem, _plan(gs)]
		if _said(gs, "Please calibrate my grip and my joint encoder") != 1:
			return "It says what to do, once: %s" % [gs.phone_log.slice(-5)]
		for i: int in 3:
			var proposal: Dictionary = _job(gs)
			if proposal.get("look", "") != ReviewPlan.LOOK_ASKS or _answer(gs, i != 1) != "":
				return "It asks every time: %s" % proposal
			if i == 1:
				_tick(gs, GameClock.elapsed_days + 0.05)
				_answer(gs, true)
		if _plan(gs)["level"] != ReviewPlan.ASKS or not "asks every time" in ReviewPlan.panel_lines(gs.robots[ROBOT])[0]:
			return "Answers do not give it back: %s" % _plan(gs)
		if gs.farm_dict_problem(gs.farm_to_dict()) != "":
			return "A lost plan loads: %s" % gs.farm_dict_problem(gs.farm_to_dict())
		gs.calibrate(GRIP)
		_tick(gs, GameClock.elapsed_days + 0.01)
		if _plan(gs)["level"] != ReviewPlan.ASKS:
			return "One of the two is not enough."
		gs.calibrate(ENCODER)
		_tick(gs, GameClock.elapsed_days + 0.01)
		if _plan(gs)["level"] != ReviewPlan.TIGHTENED or _said(gs, "Please calibrate my grip") != 1:
			return "Both give it back, tightened: %s" % _plan(gs)
		return "" if ReviewPlan.next_look(gs.robots[ROBOT]) == 2 else "And it counts again.")


# --- What always comes ----------------------------------------------------------------------

func test_a_guard_band_reading_comes_at_once_and_moves_nothing() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_job(gs)
		var proposal: Dictionary = _job(gs, 0.993)
		if proposal.get("look", "") != ReviewPlan.LOOK_GUARD_BAND or proposal["verdict"] != CalUncertainty.INDETERMINATE:
			return "Too close to call comes to you, and says so: %s" % proposal
		if not JigProposal.tells(gs, proposal).is_empty():
			return "Its word is right: %s" % [JigProposal.tells(gs, proposal)]
		var before: Dictionary = _plan(gs).duplicate(true)
		var xp: int = gs.skill_xp("calibration")
		if _answer(gs, false) != "" or gs.skill_xp("calibration") != xp:
			return "Rejecting what it flagged itself earns nothing."
		_tick(gs, GameClock.elapsed_days + 0.05)
		if gs.robot_proposals[ROBOT]["look"] != ReviewPlan.LOOK_SECOND or _answer(gs, true) != "":
			return "It reads again: %s" % gs.robot_proposals
		return "" if _plan(gs) == before else "No look, no count: %s, then %s" % [before, _plan(gs)])


## Out of tolerance, off the count: a person sees it before anything is adjusted. It moves the plan
## and the count no more than a guard band reading does, and on the counted turn it is still one look.
func test_a_fail_comes_to_you_before_anything_is_adjusted() -> String:
	for before_it: int in [1, 4]:
		var problem: String = _run(func(gs: GameStateScript) -> String:
			for i: int in before_it:
				_job(gs)
			var count: int = gs.cal_log.size()
			var before: Dictionary = _plan(gs).duplicate(true)
			var proposal: Dictionary = _job(gs, 1.5)
			var error: float = gs.get_sensor(TARGET).error
			if proposal.get("look", "") != ReviewPlan.LOOK_FAIL or proposal["verdict"] != CalUncertainty.FAIL or gs.cal_log.size() != count:
				return "A fail waits for a player: %s" % proposal
			if not is_equal_approx(error, 1.5 * gs.get_sensor(TARGET).mpe) or _said(gs, "It is out of tolerance, so I want you to see it before I adjust anything.") != 1:
				return "Nothing is adjusted yet, and it says why it came."
			if not "found it out of tolerance" in "\n".join(PackedStringArray(JigCardUI.lines(gs, proposal))):
				return "So does the card."
			if _answer(gs, true, GUEST) != "":
				return "It can be accepted."
			_tick(gs, GameClock.elapsed_days + 0.05)
			var record: Dictionary = gs.cal_log.back()
			if gs.cal_log.size() != count + 1 or record["signed_by"] != GUEST or record["result"] != CalUncertainty.FAIL or not gs.robot_proposals.is_empty():
				return "One look, signed as any other: %s" % record
			if _plan(gs) != before:
				return "It moves nothing: %s, then %s" % [before, _plan(gs)]
			if before_it == 4 and _job(gs).get("look", "") != ReviewPlan.LOOK_SAMPLE:
				return "The counted look is still to come."
			return "")
		if problem != "":
			return "After %d: %s" % [before_it, problem]
	return _run(func(gs: GameStateScript) -> String:
		_job(gs, 1.5)
		var count: int = gs.cal_log.size()
		_tick(gs, GameClock.elapsed_days + JigProposal.LAPSE_DAYS)
		return "" if gs.cal_log.size() == count + 1 and not gs.cal_log.back().has("signed_by") and _said(gs, "so I signed it") == 1 \
			else "Unanswered, it is signed like the rest.")


## The robot will not work against a bad standard, whatever the count, and tells you.
func test_a_bad_standard_comes_to_you_as_a_refusal() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var standard: String = gs.get_sensor(TARGET).calibrated_by
		for bad: String in ["overdue", "suspect"]:
			var count: int = gs.cal_log.size()
			if bad == "overdue":
				gs.get_sensor(standard).cal_due_day = 3
			else:
				gs.suspect_units[standard] = 3
			if not _job(gs).is_empty() or gs.cal_log.size() != count or _said(gs, "did not calibrate the Rover Tire Gauge. The ") == 0 or not bad in str(gs.phone_log.back()):
				return "%s: %s" % [bad, gs.phone_log.back()]
			if _plan(gs)["since"] != 0:
				return "A refusal is no calibration."
			gs.get_sensor(standard).cal_due_day = 1000
			gs.suspect_units.erase(standard)
		return "")


## It cannot see its own worn hand. Only the looks catch that.
func test_a_worn_robot_does_not_flag_itself() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.gear_condition["robot"] = 10.0
		for i: int in 4:
			if not _job(gs).is_empty():
				return "It thinks its reading is finished."
		var proposal: Dictionary = _job(gs)
		return "" if JigProposal.tells(gs, proposal) == (["settling"] as Array[String]) and proposal["look"] == ReviewPlan.LOOK_SAMPLE \
			else "The look shows it: %s" % proposal)


## The Handbook promises no more than that: worn enough, it reads a unit that is out as a pass.
func test_the_handbook_does_not_promise_too_much() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.gear_condition["robot"] = 10.0
		if not _job(gs, 1.1).is_empty() or gs.cal_log.back()["result"] != CalUncertainty.FAIL:
			return "Read low, it looks fine to the robot: %s" % gs.robot_proposals
		var text: String = FileAccess.get_file_as_string("res://data/lab_handbook.json")
		return "" if text.contains("a badly worn robot stops early") and not text.contains("always comes to you") else "The Handbook should say so.")


# --- An absent player --------------------------------------------------------------------------

## Whole days through the real clock steps, nobody answering. Gives each day's records.
func _days_alone(gs: GameStateScript, days: int) -> Array:
	var overdue: int = 0
	for id: String in [TARGET, OTHER]:
		gs.get_sensor(id).cal_interval_days = 4
		gs.get_sensor(id).cal_due_day = 9
	for i: int in days:
		var day: float = floorf(GameClock.elapsed_days)
		for part: float in [0.0, 0.3, 0.6]:
			GameClock.elapsed_days = day + part
			gs._run_robot_cards()
			for id: Variant in gs.robot_sensor_ids(ROBOT):
				gs.get_sensor(id).error = 0.0
		gs._robots_before_morning(int(day) + 1)
		GameClock.elapsed_days = day + 1.0
		gs._run_robot_cards()
		for id: String in [TARGET, OTHER]:
			overdue += int(gs.get_sensor(id).is_overdue(GameClock.get_day_index()))
	var done: Array = gs.cal_log.filter(func(record: Dictionary) -> bool: return record["performed_by"] == ROBOT)
	return [overdue, done.size(), done.all(func(record: Dictionary) -> bool: return record["traceable"] and not record.has("signed_by") and record["day"] <= record["due_day"]),
		gs.credits, gs.credibility]


func test_an_absent_player_is_no_worse_off_than_with_signs_alone() -> String:
	var results: Dictionary = {}
	for how: String in [ReviewPlan.HOW_ALONE, ReviewPlan.HOW_PLAN, ReviewPlan.ASKS]:
		var problem: String = _run(func(gs: GameStateScript) -> String:
			gs.add_robot_calibrate_card(ROBOT, OTHER)
			gs.set_robot_card_signing(ROBOT, 1, ReviewPlan.HOW_ALONE if how == ReviewPlan.HOW_ALONE else ReviewPlan.HOW_PLAN)
			if how != ReviewPlan.HOW_ALONE:
				_set_level(gs, ReviewPlan.TIGHTENED if how == ReviewPlan.HOW_PLAN else ReviewPlan.ASKS)
			var before: Dictionary = _plan(gs).duplicate(true)
			results[how] = _days_alone(gs, 24)
			if how != ReviewPlan.HOW_ALONE:
				if _said(gs, "so I signed it like the rest.") < 2:
					return "Looks were offered: %s" % [gs.phone_log.slice(-4)]
				var after: Dictionary = _plan(gs)
				if after["level"] != before["level"] or after["last"] != [] or after["run"] != 0 or after["rejects"] != 0:
					return "An unanswered look says nothing about the work: %s" % after
			return "", ReviewPlan.HOW_ALONE)
		if problem != "":
			return "%s: %s" % [how, problem]
		if results[how][0] != 0 or results[how][2] != true or results[how].slice(3) != results[ReviewPlan.HOW_ALONE].slice(3):
			return "Nothing overdue, late or paid for: %s" % results
	# A unit that waits two days starts its interval two days later, so there may be a few fewer.
	return "" if results[ReviewPlan.HOW_PLAN][1] >= 6 else "The work goes on: %s" % results


## A waiting look holds its own unit alone: the other card's unit is done meanwhile, also when its
## own turn to be looked at has come.
func test_the_robot_works_on_while_a_look_waits() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.add_robot_calibrate_card(ROBOT, OTHER)
		gs.set_robot_card_signing(ROBOT, 1, ReviewPlan.HOW_PLAN)
		_set_level(gs, ReviewPlan.TIGHTENED)
		if _sample(gs).is_empty():
			return "A look first."
		var number: int = gs.robot_proposals[ROBOT]["number"]
		for i: int in 3:
			var count: int = gs.cal_log.size()
			gs.get_sensor(OTHER).cal_due_day = GameClock.get_day_index()
			gs.robots[ROBOT]["cards"][1]["last_day"] = 0
			_tick(gs, GameClock.elapsed_days + 0.01)
			if gs.cal_log.size() != count + 1 or gs.cal_log.back()["instrument_id"] != OTHER or gs.robot_proposals[ROBOT]["number"] != number:
				return "Its other card runs: %s" % [gs.phone_log.slice(-2)]
		if ReviewPlan.next_look(gs.robots[ROBOT]) != 1:
			return "The look it had no place for stays due: %s" % _plan(gs)
		# Too close to call has to come to a player, so that one waits for the place. Not for ever.
		var count: int = gs.cal_log.size()
		gs.get_sensor(OTHER).error = 0.993 * gs.get_sensor(OTHER).mpe
		gs.robots[ROBOT]["cards"][1]["last_day"] = 0
		_tick(gs, GameClock.elapsed_days + 0.01)
		if gs.cal_log.size() != count or gs.robots[ROBOT]["cards"][1]["last_day"] != 0:
			return "A flagged one is not signed alone, and its card is not used up."
		gs._robots_before_morning(GameClock.get_day_index())
		return "" if gs.cal_log.back()["instrument_id"] == OTHER else "Before it would be overdue it is signed.")


func test_the_first_overnight_card_can_stop_the_second() -> String:
	return _run(func(gs: GameStateScript) -> String:
		if gs.add_robot_calibrate_card(ROBOT, OTHER) != "" or gs.set_robot_card_signing(ROBOT, 1, ReviewPlan.HOW_PLAN) != "":
			return "Could not add a second card on the review plan."
		var today: int = GameClock.get_day_index()
		gs.get_sensor(TARGET).cal_due_day = today
		gs.get_sensor(OTHER).cal_due_day = today
		var encoder: DriftingSensor = gs.get_sensor(ENCODER)
		encoder.error = encoder.mpe * encoder._sign
		var last_day: int = gs.robot_cards(ROBOT)[1]["last_day"]
		var count: int = gs.cal_log.size()
		gs._robots_before_morning(today)
		if not gs.is_robot_holding(ROBOT) or gs.cal_log.size() != count + 1 or gs.cal_log.back()["instrument_id"] != TARGET:
			return "The first calibration should trip the interlock and be the last one signed."
		return "" if gs.robot_cards(ROBOT)[1]["last_day"] == last_day else "The second card lost its turn.")


func test_an_unanswered_look_is_signed_after_two_days() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var proposal: Dictionary = _sample(gs)
		gs.get_sensor(TARGET).cal_due_day = 1000
		var count: int = gs.cal_log.size()
		_tick(gs, proposal["read_at"] + JigProposal.LAPSE_DAYS - 0.01)
		if gs.cal_log.size() != count:
			return "Not a moment early."
		_tick(gs, proposal["read_at"] + JigProposal.LAPSE_DAYS)
		var record: Dictionary = gs.cal_log.back()
		if gs.cal_log.size() != count + 1 or record["performed_by"] != ROBOT or record.has("signed_by") or not gs.robot_proposals.is_empty():
			return "The robot signs it itself: %s" % record
		if _plan(gs)["last"] != [] or ReviewPlan.next_look(gs.robots[ROBOT]) != 5:
			return "Not looked at, and the count starts again: %s" % _plan(gs)
		return "" if _answer(gs, true) != "" else "There is nothing left to answer.")


## Nobody looked, and now the calibration would be refused. It does not say it signed, and the look
## is not used up. Both ways it can come to that: after two days, and in the last hour.
func test_a_look_it_may_not_sign_is_given_back() -> String:
	for what: String in ["tagged", "oirm", "recal"]:
		for at_night: bool in [false, true]:
			var problem: String = _run(func(gs: GameStateScript) -> String:
				var proposal: Dictionary = _sample(gs)
				var standard: String = gs.get_sensor(TARGET).calibrated_by
				match what:
					"tagged":
						gs.set_tag_out(standard, true)
					"oirm":
						gs.at_oirm[standard] = 100
					"recal":
						# The standard's own papers hold. What is above it does not.
						gs.recal_state["began"] = GameClock.get_day_index()
						gs.certificates[standard]["reference_id"] = "rotary_table"
						gs.suspect_units["rotary_table"] = 3
				if gs.standard_problem(standard) != "" or gs._calibration_refusal(TARGET, HOST, true).is_empty():
					return "Refused, and not for the standard's own papers: %s" % [gs._calibration_refusal(TARGET, HOST, true)]
				var count: int = gs.cal_log.size()
				if at_night:
					gs.get_sensor(TARGET).cal_due_day = GameClock.get_day_index()
					gs._robots_before_morning(GameClock.get_day_index() + 1)
				else:
					_tick(gs, proposal["read_at"] + JigProposal.LAPSE_DAYS)
				if _said(gs, "so I signed it") != 0 or _said(gs, "I have withdrawn proposal %d for the Rover Tire Gauge, and I did not sign it. " % proposal["number"]) != 1:
					return "It says what is true: %s" % [gs.phone_log.slice(-3)]
				if gs.cal_log.size() != count or not gs.robot_proposals.is_empty() or ReviewPlan.next_look(gs.robots[ROBOT]) != 1:
					return "Nothing signed, and the look stays due: %s" % _plan(gs)
				gs.set_tag_out(standard, false)
				gs.at_oirm.erase(standard)
				gs.suspect_units.clear()
				gs.recal_state["began"] = -1
				return "" if _job(gs).get("look", "") == ReviewPlan.LOOK_SAMPLE else "Then it is read again: %s" % [gs.phone_log.slice(-3)])
			if problem != "":
				return "%s, at night %s: %s" % [what, at_night, problem]
	return ""


## Rejected on the unit's last good day, and the night comes before the second reading.
func test_a_night_before_the_second_reading_says_so() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_sample(gs)
		gs.get_sensor(TARGET).cal_due_day = GameClock.get_day_index()
		_answer(gs, false)
		var before: Dictionary = _plan(gs).duplicate(true)
		var count: int = gs.cal_log.size()
		# Set to ask meanwhile, the second reading simply comes in the morning.
		gs.set_robot_card_signing(ROBOT, 0, ReviewPlan.HOW_ASK)
		gs._robots_before_morning(GameClock.get_day_index() + 1)
		if gs.robot_proposals.get(ROBOT, {}).get("state", "") != JigProposal.READING or _said(gs, "Nobody answered") != 0:
			return "Somebody did tap: %s" % [gs.phone_log.slice(-2)]
		gs.set_robot_card_signing(ROBOT, 0, ReviewPlan.HOW_PLAN)
		gs._robots_before_morning(GameClock.get_day_index() + 1)
		if _said(gs, "Nobody looked at") != 0 or _said(gs, "the day ended before anyone could see my second reading.") != 1:
			return "Somebody did look: %s" % [gs.phone_log.slice(-3)]
		if gs.cal_log.size() != count + 1 or gs.cal_log.back().has("signed_by") or not gs.robot_proposals.is_empty() or _plan(gs) != before:
			return "Signed by the robot, and the plan stays: %s" % _plan(gs)
		return "")


# --- What can happen to a waiting look -----------------------------------------------------------

func test_a_waiting_look_ends_cleanly() -> String:
	for what: String in ["tagged", "calibrated", "robot", "certificate", "recalled", "overdue"]:
		var problem: String = _run(func(gs: GameStateScript) -> String:
			if _sample(gs).is_empty():
				return "A look first."
			var standard: String = gs.get_sensor(TARGET).calibrated_by
			match what:
				"tagged":
					gs.set_tag_out(TARGET, true)
				"calibrated":
					gs.calibrate(TARGET)
				"robot":
					gs.calibrate(TARGET, HOST, true, 0.0, ROBOT)
				"certificate":
					gs.certificates[standard] = { "id": "NEW-1", "standard_id": standard }
				"recalled":
					gs.suspect_units[standard] = GameClock.get_day_index()
				"overdue":
					gs.get_sensor(standard).cal_due_day = 3
			var count: int = gs.cal_log.size()
			var number: int = gs.robot_proposals[ROBOT]["number"]
			_tick(gs, GameClock.elapsed_days + 0.01)
			if gs.robot_proposals.get(ROBOT, {}).get("number", 0) == number or _said(gs, "I have withdrawn proposal %d" % number) != 1:
				return "It is taken back with one line: %s" % [gs.phone_log.slice(-2)]
			if gs.cal_log.size() != count or _plan(gs)["last"] != []:
				return "Nothing signed, nothing judged."
			if what == "certificate":
				return "" if gs.robot_proposals[ROBOT]["look"] == ReviewPlan.LOOK_SAMPLE else "Read again against the new certificate."
			if ReviewPlan.next_look(gs.robots[ROBOT]) != 1:
				return "The next one is the look instead: %s" % _plan(gs)
			if what in ["calibrated", "robot"]:
				return "" if _said(gs, "because another robot" if what == "robot" else "because a human") == 1 else "It says who."
			# The trouble over, the card still has its turn.
			gs.set_tag_out(TARGET, false)
			gs.suspect_units.erase(standard)
			gs.get_sensor(standard).cal_due_day = 1000
			_tick(gs, GameClock.elapsed_days + 1.0)
			return "" if gs.robot_proposals.get(ROBOT, {}).get("look", "") == ReviewPlan.LOOK_SAMPLE else "Then it is read again: %s" % [gs.phone_log.slice(-3)])
		if problem != "":
			return "%s: %s" % [what, problem]
	return ""


func test_a_unit_that_leaves_service_takes_its_look_along() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_sample(gs)
		gs.robot_proposals[ROBOT]["target"] = "rover_tire_pressure@gone"
		_tick(gs, GameClock.elapsed_days + 0.01)
		return "" if gs.robot_proposals.is_empty() and _said(gs, "no longer in use") == 1 else "Taken back: %s" % [gs.phone_log.slice(-2)])


func test_two_robots_never_offer_the_same_unit_twice() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var second: Dictionary = (gs.robots[ROBOT] as Dictionary).duplicate(true)
		second["name"] = "Trellis TR-2"
		_set_level(gs, ReviewPlan.ASKS)
		second["review"] = _plan(gs).duplicate(true)
		gs.robots["TR-2"] = second
		gs._sync_robot_sensors(gs.robots)
		for id: String in gs.robot_sensor_ids("TR-2"):
			gs.get_sensor(id).cal_due_day = 1000
		_exact(gs)
		var unit: DriftingSensor = gs.get_sensor(TARGET)
		unit.cal_due_day = 9
		for at: float in [7.01, 7.02, 7.03]:
			_tick(gs, at)
		if gs.robot_proposals.size() != 1 or int(gs.robots["TR-2"]["cards"][0]["last_day"]) == 8:
			return "The other robot waits, and its card is not used up: %s" % gs.robot_proposals
		if _answer(gs, true) != "":
			return "Signed."
		_tick(gs, 7.04)
		return "" if gs.robot_proposals.is_empty() else "And then there is nothing left to do.")


## Overridden, a robot signs everything. That is no work to judge a plan by, so it does not count.
func test_an_overridden_interlock_signs_everything_and_counts_nothing() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_sample(gs)
		var before: Dictionary = _plan(gs).duplicate(true)
		gs.get_sensor(GRIP).error = 1.5 * gs.get_sensor(GRIP).mpe
		gs.set_interlock_override(ROBOT, true, GUEST)
		_tick(gs, GameClock.elapsed_days + 0.01)
		if not gs.robot_proposals.is_empty() or gs.cal_log.back().get("signed_by", "") != GUEST:
			return "The waiting look is signed by who overrode it: %s" % gs.cal_log.back()
		var count: int = gs.cal_log.size()
		for i: int in 6:
			if not _job(gs, 0.993 if i == 2 else 0.3).is_empty():
				return "Overridden, nothing comes to you."
		return "" if gs.cal_log.size() == count + 6 and _plan(gs) == before else "And the plan stands still: %s, then %s" % [before, _plan(gs)])


func test_changing_the_card_does_not_wash_the_plan() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var problem: String = _look(gs, false, true)
		for how: String in ReviewPlan.HOWS:
			if problem == "":
				problem = gs.set_robot_card_signing(ROBOT, 0, how)
			if ReviewPlan.how_of(gs.robot_cards(ROBOT)[0]) != how:
				return "The card signs %s: %s" % [how, gs.robot_cards(ROBOT)]
		gs.remove_robot_card(ROBOT, 0)
		gs.add_robot_calibrate_card(ROBOT, TARGET)
		gs.set_robot_card_signing(ROBOT, 0, ReviewPlan.HOW_PLAN)
		if problem != "" or _plan(gs)["level"] != ReviewPlan.TIGHTENED:
			return "The plan is the robot's, not the card's: %s %s" % [problem, _plan(gs)]
		return "" if gs.set_robot_card_signing(ROBOT, 0, "dice") != "" and gs.set_robot_card_signing(ROBOT, 3, "plan") != "" else "There are three ways.")


# --- Saves and guests --------------------------------------------------------------------------------

func test_old_cards_and_saves_stay_as_they_were() -> String:
	return _run(func(gs: GameStateScript) -> String:
		for how: String in [ReviewPlan.HOW_ALONE, ReviewPlan.HOW_ASK]:
			gs.set_robot_card_signing(ROBOT, 0, how)
			for i: int in 6:
				var proposal: Dictionary = _job(gs)
				if proposal.is_empty() != (how == ReviewPlan.HOW_ALONE) or proposal.has("look"):
					return "%s as before: %s" % [how, proposal]
				if how == ReviewPlan.HOW_ASK:
					_answer(gs, true)
			if gs.robots[ROBOT].has("review") or gs.robot_cards(ROBOT)[0].has("plan"):
				return "Nothing new in the save: %s" % gs.robots[ROBOT]
		gs.robots[ROBOT]["cards"][0].erase("ask")
		return gs.farm_dict_problem(gs.farm_to_dict()))


func test_the_count_survives_a_save_and_a_bad_one_does_not_load() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_look(gs, false, true)
		_job(gs)
		_job(gs)
		if gs.robot_proposals.is_empty():
			return "A look is waiting."
		var saved: Dictionary = gs.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var problem: String = other.farm_from_dict(bytes_to_var(var_to_bytes(saved)))
		if problem == "" and (other.robots[ROBOT]["review"] != _plan(gs) or other.robot_proposals != gs.robot_proposals):
			problem = "The plan and its look are kept."
		other.free()
		if problem != "":
			return problem
		for bad: Array in [["level", "loose"], ["level", 1], ["since", -1], ["since", 1.0], ["run", "2"], ["rejects", -1], ["why", "dice"], ["why_number", null],
				["last", [1]], ["last", [true, true, true, true, true, true, true, true, true, true, true]], ["lost_log", 100000], ["extra", 1]]:
			var broken: Dictionary = gs.farm_to_dict().duplicate(true)
			broken["robots"][ROBOT]["review"][bad[0]] = bad[1]
			if gs.farm_dict_problem(broken) == "":
				return "%s must not load." % [bad]
		var both: Dictionary = gs.farm_to_dict().duplicate(true)
		both["robots"][ROBOT]["cards"][0]["ask"] = true
		var look: Dictionary = gs.farm_to_dict().duplicate(true)
		look["robot_proposals"][ROBOT]["look"] = "whim"
		var plan: Dictionary = gs.farm_to_dict().duplicate(true)
		plan["robots"][ROBOT]["cards"][0]["plan"] = 1
		for broken: Dictionary in [both, look, plan]:
			if gs.farm_dict_problem(broken) == "":
				return "A bad card or look must not load."
		return "")


func test_a_guest_sees_the_plan_and_the_first_answer_counts() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_look(gs, false, true)
		_job(gs)
		var number: int = _job(gs)["number"]
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		var was: bool = FarmCommands.guest
		FarmCommands.guest = true
		var got: Dictionary = SaveGame.from_bytes(FarmSync.capture(gs), "host")
		var problem: String = str(got.get("problem", ""))
		if problem == "":
			problem = guest.farm_from_dict(got["data"]["farm"])
		if problem == "" and (ReviewPlan.panel_lines(guest.robots[ROBOT]) != ReviewPlan.panel_lines(gs.robots[ROBOT])
				or JigCardUI.lines(guest, guest.robot_proposals[ROBOT]) != JigCardUI.lines(gs, gs.robot_proposals[ROBOT])):
			problem = "The guest's panel differs."
		FarmCommands.guest = was
		guest.free()
		if problem != "":
			return problem
		var commands: Node = CommandsScript.new()
		commands.state = gs
		var answers: Array = [commands.execute(GUEST, &"answer_jig_proposal", [ROBOT, number, true]), commands.execute(HOST, &"answer_jig_proposal", [ROBOT, number, false])]
		var set_by_guest: String = str(commands.execute(GUEST, &"set_robot_card_signing", [ROBOT, 0, "alone"]))
		var bad: String = str(commands.execute(GUEST, &"set_robot_card_signing", [ROBOT, 0, true]))
		commands.free()
		if str(answers[0]) != "" or str(answers[1]) == "" or _plan(gs)["last"] != [false, true] or gs.cal_log.back()["signed_by"] != GUEST:
			return "The first answer counts, once: %s %s" % [answers, _plan(gs)]
		return "" if set_by_guest == "" and bad != "" and gs.robot_cards(ROBOT)[0].get("plan", false) == false else "Any player may set the card: '%s' '%s'" % [set_by_guest, bad])


# --- The audit ---------------------------------------------------------------------------------------------

func test_the_master_audit_notes_the_plan_and_finds_nothing() -> String:
	return _run(func(gs: GameStateScript) -> String:
		if ReviewPlan.audit_note(gs) != "Review plan in force (credited, not a finding). Trellis TR-1: normal, 1 in 5. No samples looked at yet.":
			return ReviewPlan.audit_note(gs)
		_looks(gs, 2)
		_look(gs, false)
		var credits: int = gs.credits
		var day: int = GameClock.get_day_index()
		gs.master_audit = { "status": "booked", "start_day": day, "days_done": 0, "cooldown_until": 0, "passed_day": -1 }
		for id: String in gs.standard_ids():
			gs.certificates.get_or_add(id, { "id": "TEST-" + id, "standard_id": id })["due_day"] = 1000
		gs._run_master_audit(day)
		if _said(gs, "Trellis TR-1: normal, 1 in 5. 2 of the last 3 samples accepted.") != 1 or _said(gs, "Finding: Review") != 0:
			return "One credited note: %s" % [gs.phone_log.slice(-6)]
		gs.set_robot_card_signing(ROBOT, 0, "alone")
		return "" if ReviewPlan.audit_note(gs) == "" and gs.credits <= credits else "No plan, no note, and never money.")


# --- The panel ---------------------------------------------------------------------------------------------

func test_the_robots_panel_shows_the_choices_and_the_plan() -> String:
	var panel: RefCounted = PanelTest.new()
	var kept: Dictionary = SaveGame.snapshot()
	var held: Dictionary = panel._globals()
	var problem: String = panel._make_released_robot()
	var ui: RobotsUI = null
	if problem == "":
		for id: String in GameState.robot_sensor_ids(ROBOT) + GameState.standard_ids():
			GameState.get_sensor(id).error = 0.0
		GameState.get_sensor(TARGET).cal_due_day = 1000
		panel._set_skill("robotics", 15)
		panel._set_skill("calibration", 10)
		problem = GameState.add_robot_calibrate_card(ROBOT, TARGET)
		ui = panel._open_ui(true)
	if problem == "" and not GameClock.night_passing.is_connected(GameState._robots_before_morning):
		problem = "The last hour before 06:00 is when a waiting look is signed."
	if problem == "" and (not panel._has_text(ui, "Card 1 now: SIGNS ALONE") or not panel._has_text(ui, "without a review plan") or panel._has_text(ui, "Next look")):
		problem = "A new card signs alone: %s" % [panel._all_texts(ui)]
	if problem == "":
		await panel._press(panel._find_button(ui._rows, "CARD 1, CHANGE TO: REVIEW PLAN"))
		if not panel._has_text(ui, "Card 1 now: REVIEW PLAN") or not panel._has_text(ui, "Review plan: normal, 1 in 5. Next look in 5."):
			problem = "It shows the plan: %s" % [panel._all_texts(ui)]
		var focused: Button = ui.get_viewport().gui_get_focus_owner() as Button
		if problem == "" and (focused == null or not focused.text.begins_with("CARD 1, CHANGE TO")):
			problem = "The focus stays at the card's choices: %s" % focused
	if problem == "":
		JigProposal.read(GameState, ROBOT, TARGET, HOST, false, ReviewPlan.LOOK_SAMPLE)
		await panel._frame()
		var texts: String = "\n".join(PackedStringArray(panel._all_texts(ui)))
		if not "Why you see it: it is this one's turn in the review plan" in texts or not "Jig-3 says: PASS" in texts:
			problem = "The card says why it came: %s" % [panel._all_texts(ui)]
	if problem == "":
		await panel._press(panel._find_button(ui._rows, "ACCEPT AND SIGN"))
		if ReviewPlan.of(GameState.robots[ROBOT])["last"] != [true]:
			problem = "The panel's answer is the plan's look."
	if ui != null:
		panel._close_ui(ui)
	panel._put_back(held)
	var back: String = SaveGame.restore(kept)
	return problem if problem != "" else back
