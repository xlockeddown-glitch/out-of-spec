extends RefCounted
## Form C-1 (FormC1): who Sora-7 is, the choice, the proficiency test, what each answer changes,
## suspension and the way back, saves, and what a guest may see.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const Plan: GDScript = preload("res://tests/test_review_plan.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
const ROBOT: String = "TR-1"
const GRIP: String = "robot_grip_torque@TR-1"
const TARGET: String = "rover_tire_pressure"
const OTHER: String = "rover_steering_encoder"

var _plan: Plan = Plan.new()


## The review plan's fixture at day 8. Its one robot is taken for the fourth, with Form C-1 up.
func _run(body: Callable, how: String = ReviewPlan.HOW_PLAN, stage: String = "posted") -> String:
	return _plan._run(func(gs: GameStateScript) -> String:
		var held: Array[String] = CoopSession.players.duplicate()
		CoopSession.players.clear()
		gs.player_places[HOST] = [ZonePresence.DOME, 0]
		gs.credential_state = FormC1.begin(ROBOT)
		gs.credential_state["stage"] = stage
		if stage == FormC1.SPONSORED:
			_give(gs)
		var out: String = body.call(gs)
		CoopSession.players.assign(held)
		return out, how)


## A credential as a passed test leaves it.
func _give(gs: GameStateScript) -> void:
	gs.credential_state.merge({ "stage": "sponsored", "round_day": 1000, "result": {
		"you": 40.2, "u_you": 1.2, "sora": 40.0, "u_sora": 0.5, "ref": 40.1, "u_ref": 0.1, "by": HOST, "day": 8, "u_choice": "whole" } }, true)


## The next morning, on a farm in good order unless a test sets `tier`.
func _morning(gs: GameStateScript, days: int = 1, tier: int = 0) -> Array[String]:
	gs.exposure_tier = tier
	GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + days, 8.0)
	return FormC1.dawn(gs, GameClock.get_day_index())


## Sponsored, and the capsule is here.
func _exam(gs: GameStateScript) -> String:
	var said: Dictionary = gs.credential_sponsor()
	if not said.ok or gs.credential_stage != "exam":
		return "Sponsoring starts the exam: %s" % said
	_plan._exact(gs)
	_morning(gs)
	return "" if FormC1.has_capsule(gs) and not gs.credential_secret.is_empty() else "The capsule comes the next morning."


## Whether the farm as it is now loads, on a farm of its own.
func _reload(gs: GameStateScript) -> String:
	var copy: GameStateScript = GameStateScript.new()
	copy.build_registry()
	var problem: String = copy.farm_from_dict(bytes_to_var(var_to_bytes(gs.farm_to_dict())))
	if problem == "" and (copy.credential_state != gs.credential_state or copy.credential_secret != gs.credential_secret):
		problem = "It loads as something else."
	copy.free()
	return problem


# --- Who it is ----------------------------------------------------------------

func test_an_old_save_with_four_robots_gets_sora_and_then_the_form() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.credential_state = {}
		if not _morning(gs).is_empty() or not gs.credential_state.is_empty():
			return "One robot isn't Sora-7."
		gs.credits = 1000000
		gs.optical_silk_spools = 50
		gs.crystal_ore = 1000
		for who: String in [HOST]:
			gs.player_skill_xp[who] = { "robotics": gs.xp_for_level(99), "calibration": gs.xp_for_level(99) }
		for n: int in [2, 3, 4]:
			var why: String = gs.build_robot("trellis")
			GameClock.elapsed_days += 3.0
			gs._finish_robot_builds(GameClock.get_day_index())
			for id: String in gs.robot_sensor_ids("TR-%d" % n):
				gs.get_sensor(id).error = 0.0
				gs.calibrate(id)
			if n == 4 and not _morning(gs).is_empty():
				return "Not before it is released."
			why += gs.release_robot("TR-%d" % n)
			if why != "":
				return "TR-%d: %s" % [n, why]
		var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		saved.erase("credential_state")
		saved.erase("credential_secret")
		var bad: String = gs.farm_from_dict(saved)
		if bad != "" or not gs.credential_state.is_empty():
			return "The old save loads: %s" % bad
		var hello: Array[String] = _morning(gs)
		if hello != ([FormC1.line("hello")] as Array[String]) or FormC1.robot_of(gs) != "TR-4" or not "Sora-7" in gs.robots["TR-4"]["name"]:
			return "The fourth is Sora-7: %s %s" % [hello, gs.robots["TR-4"]["name"]]
		if FormC1.panel_line(gs, "TR-3") != "" or FormC1.panel_line(gs, "TR-4") == "":
			return "Only the fourth."
		_morning(gs, 5)
		if gs.credential_state["worked"] != 0:
			return "A day without a card is no day's work."
		var set_card: String = gs.add_robot_calibrate_card("TR-4", TARGET)
		for day: int in 2:
			if not _morning(gs).is_empty() or gs.credential_stage != "":
				return "Not after %d d of work." % (day + 1)
		_morning(gs)
		if gs.credential_stage != "posted":
			return "The form hangs after 3 d of work: %s %s" % [set_card, gs.credential_state]
		for day: int in 40:
			if not _morning(gs).is_empty():
				return "It never nags."
		return "" if gs.credential_stage == "posted" and _reload(gs) == "" else "It never expires, and saves.")


# --- The choice ---------------------------------------------------------------

func test_the_choice_alone() -> String:
	return _run(func(gs: GameStateScript) -> String:
		if not gs.credential_lock().ok or gs.credential_stage != "locked":
			return "The lock stays."
		if FormC1.signs_own(gs, ROBOT) or gs.credential_keep().ok or gs.credential_measure(80).ok or gs.credential_retake().ok:
			return "Nothing of the other answer works."
		if not gs.credential_sponsor().ok or gs.credential_stage != "exam":
			return "A lock can become a sponsorship any day."
		if gs.credential_lock().ok or gs.credential_sponsor().ok:
			return "But not the other way: there is no revoking."
		return "")


func test_everybody_here_signs_and_a_leaver_blocks_nothing() -> String:
	for count: int in [2, 3, 4]:
		var problem: String = _run(func(gs: GameStateScript) -> String:
			var here: Array[String] = [HOST]
			for n: int in range(2, count + 1):
				here.append("player_%d" % n)
			CoopSession.players.assign(here)
			for who: String in here.slice(0, count - 1):
				if not gs.credential_sponsor(who).ok or gs.credential_stage != "posted":
					return "%s signs and it still waits." % who
			FormC1.tick(gs)
			if gs.credential_stage != "posted" or FormC1.unsigned(gs) != ([here.back()] as Array[String]):
				return "It waits for the last: %s" % [FormC1.unsigned(gs)]
			if gs.credential_sponsor("player_9").ok or gs.credential_sponsor(ROBOT).ok or gs.credential_sponsor(gs.MANAGER_ID).ok:
				return "Only a player here signs."
			if _reload(gs) != "":
				return "Half signed it saves."
			CoopSession.players.assign(here.slice(0, count - 1))
			FormC1.tick(gs)
			return "" if gs.credential_stage == "exam" else "The last one left, so it goes in.")
		if problem != "":
			return "%d players: %s" % [count, problem]
	return _run(func(gs: GameStateScript) -> String:
		CoopSession.players.assign([HOST, GUEST])
		gs.credential_sponsor(HOST)
		gs.credential_lock(GUEST)
		return "" if gs.credential_stage == "locked" and gs.credential_state["signed"] == [] else "A no takes the signatures off.")


# --- The exam -----------------------------------------------------------------

func test_an_honest_player_and_a_sound_robot_always_agree() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var why: String = _exam(gs)
		if why != "":
			return why
		var small_fails: int = 0
		for i: int in 60:
			for score: int in [MinigameScore.SKIPPED, 100]:
				_give(gs)
				gs.credential_state.merge({ "stage": "exam", "reading": {}, "arrive_day": GameClock.get_day_index() }, true)
				FormC1._draw_capsule(gs)
				gs.credential_measure(score)
				var honest: Dictionary = gs.credential_state.duplicate(true)
				var secret: Dictionary = gs.credential_secret.duplicate()
				if score == MinigameScore.SKIPPED:
					gs.credential_submit("small")
					small_fails += int(gs.credential_stage == "exam")
					gs.credential_state = honest.duplicate(true)
					gs.credential_secret = secret
				gs.credential_submit("whole")
				if gs.credential_stage != "sponsored" or FormC1.note_of(gs.credential_state["result"]) != "note_good":
					return "Draw %d, score %d: %s" % [i, score, gs.credential_state["result"]]
		return "" if small_fails >= 40 else "Counting only the display should mostly fail: %d of 60." % small_fails)


func test_a_small_u_fails_a_good_robot_and_the_retake_is_free() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var why: String = _exam(gs)
		if why != "":
			return why
		gs.credential_secret = { "value": 40.0, "hand": 1.3, "sora": -1.0 }
		if gs.credential_submit("whole").ok:
			return "Nothing to send in before it is measured."
		var before: float = GameClock.elapsed_days
		if not gs.credential_measure(MinigameScore.SKIPPED).ok or GameClock.elapsed_days <= before:
			return "Measuring takes time."
		if gs.credential_measure(100, HOST).ok:
			return "One reading only."
		var x: float = gs.credential_state["reading"]["x"]
		var refused: Dictionary = gs.credential_submit("guess")
		if refused.ok or gs.credential_stage != "exam" or gs.credential_state["reading"].get("x") != x or not "over our limit" in refused.line:
			return "A U over the limit is refused, and the reading stays: %s" % refused
		if gs.credential_submit("nonsense").ok:
			return "Only what is on the form."
		var credits: int = gs.credits
		gs.credential_submit("small")
		var result: Dictionary = gs.credential_state["result"]
		if gs.credential_stage != "exam" or EnScore.passes(FormC1.en_of(result)) or FormC1.note_of(result) != "note_you":
			return "A small U fails, and OIRM says whose it was: %s" % result
		var day: int = GameClock.get_day_index()
		if gs.credential_state["arrive_day"] != day + 2 or gs.credential_measure(80).ok or not gs.credential_secret.is_empty() or _reload(gs) != "":
			return "A new capsule comes after 2 d."
		_morning(gs)
		if FormC1.has_capsule(gs):
			return "Not after 1 d."
		_morning(gs)
		var again: Dictionary = gs.credential_measure(80)
		if not again.ok:
			return "The new capsule: %s" % again
		gs.credential_submit("whole")
		return "" if gs.credential_stage == "sponsored" and gs.credits == credits and _reload(gs) == "" else "The retake passes and costs nothing: %s" % gs.credential_state)


func test_a_worn_robot_fails_and_a_bad_standard_stops_the_test() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var why: String = _exam(gs)
		if why != "":
			return why
		gs.credential_secret = { "value": 40.0, "hand": 0.9, "sora": 0.0 }
		gs.get_sensor("torque_standard").cal_due_day = 1
		var out: Dictionary = gs.credential_measure(80)
		if out.ok or not "torque" in out.line.to_lower():
			return "Not against an overdue standard: %s" % out
		gs.get_sensor("torque_standard").cal_due_day = 1000
		gs.get_sensor(GRIP).error = -6.0 * gs.get_sensor(GRIP).mpe
		gs.credential_measure(100)
		gs.credential_submit("whole")
		return "" if gs.credential_stage == "exam" and FormC1.note_of(gs.credential_state["result"]) == "note_sora" else "Its own worn hand counts: %s" % gs.credential_state["result"])


# --- Sponsored ----------------------------------------------------------------

func test_it_signs_its_own_and_never_brings_a_sample() -> String:
	for how: String in [ReviewPlan.HOW_PLAN, ReviewPlan.HOW_ASK, ReviewPlan.HOW_ALONE]:
		var problem: String = _run(func(gs: GameStateScript) -> String:
			for i: int in 12:
				var size: int = gs.cal_log.size()
				if not _plan._job(gs).is_empty() or gs.cal_log.size() != size + 1:
					return "Job %d signs and leaves no proposal: %s" % [i, gs.phone_log.slice(-1)]
				if gs.cal_log.back()["cal_initials"] != "SORA-7" or gs.cal_log.back()["performed_by"] != ROBOT:
					return "Under its own name: %s" % gs.cal_log.back()
			return _reload(gs), how, "sponsored")
		if problem != "":
			return "%s: %s" % [how, problem]
	return ""


## Through the card's own turn: it asked today, and signs the same unit today once it has passed.
func test_a_pass_hands_back_the_proposal_it_had_out() -> String:
	for how: String in [ReviewPlan.HOW_ASK, ReviewPlan.HOW_PLAN]:
		var problem: String = _run(func(gs: GameStateScript) -> String:
			var why: String = _exam(gs)
			var open: Dictionary = _plan._sample(gs) if how == ReviewPlan.HOW_PLAN else _plan._job(gs)
			var card: Dictionary = gs.robot_cards(ROBOT)[0]
			if why != "" or open.is_empty() or gs._card_triggered(ROBOT, card):
				return "It asks, and that was its turn: %s" % why
			var size: int = gs.cal_log.size()
			gs.credential_measure(80)
			gs.credential_submit("whole")
			if gs.credential_stage != "sponsored" or gs.robot_proposals.has(ROBOT):
				return "The open proposal goes: %s" % gs.robot_proposals
			_plan._tick(gs, GameClock.elapsed_days + 0.01)
			if gs.cal_log.size() != size + 1 or gs.cal_log.back()["cal_initials"] != "SORA-7" or gs.cal_log.back()["instrument_id"] != TARGET:
				return "The card has its turn again, and signs."
			_plan._tick(gs, GameClock.elapsed_days + 0.01)
			return "" if gs.cal_log.size() == size + 1 else "Once.", how)
		if problem != "":
			return "%s: %s" % [how, problem]
	return ""


## The phone and the bench say who signed, for Sora-7 and for its supervisor.
func test_the_phone_and_the_bench_name_the_signer() -> String:
	return _run(func(gs: GameStateScript) -> String:
		_plan._job(gs)
		if _plan._said(gs, "Signed by") != 0 or FormC1.signed_text(gs, gs.last_cal_records[TARGET], "bench_signed") != "":
			return "Nobody signs for a robot on the plan."
		_give(gs)
		_plan._job(gs)
		if not str(gs.phone_log.back()).contains("Signed by SORA-7."):
			return "The phone names Sora-7: %s" % gs.phone_log.back()
		if FormC1.signed_text(gs, gs.last_cal_records[TARGET], "bench_signed") != ", signed by SORA-7":
			return "So does the unit's last calibration."
		gs.credential_state = FormC1.begin(ROBOT)
		gs.credential_state["stage"] = "posted"
		gs.credential_lock()
		gs.robots[ROBOT]["review"] = ReviewPlan.fresh()
		_plan._sample(gs)
		var why: String = _plan._answer(gs, true)
		var name: String = "%s, Supervising signatory" % Cosmetics.player_initials(gs, HOST)
		if why != "" or _plan._said(gs, "Signed by %s." % name) != 1:
			return "The phone names the supervisor: %s %s" % [why, gs.phone_log.slice(-3)]
		if FormC1.signed_text(gs, gs.last_cal_records[TARGET], "bench_signed") != ", signed by " + name:
			return "And the unit's last calibration does."
		return "" if not FormC1.line("ui_lock_means").to_lower().contains("certificate") else "No certificate is printed, so none is promised.")


func test_it_refuses_a_bad_standard_and_a_tagged_unit_like_any_robot() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var standard: DriftingSensor = gs.get_sensor(gs.get_sensor(TARGET).calibrated_by)
		standard.cal_due_day = 1
		var size: int = gs.cal_log.size()
		_plan._job(gs)
		if gs.cal_log.size() != size:
			return "Not against an overdue standard."
		standard.cal_due_day = 1000
		gs.get_sensor(GRIP).error = 2.0 * gs.get_sensor(GRIP).mpe
		gs.robots[ROBOT]["override"] = true
		_plan._job(gs)
		if gs.cal_log.size() != size + 1 or gs.cal_log.back().has("cal_initials"):
			return "Overridden, it works but does not put its own name to it: %s %s" % [gs.cal_log.size() - size, gs.phone_log.slice(-2)]
		return "", ReviewPlan.HOW_PLAN, "sponsored")


func test_the_look_the_other_way_is_true_and_capped() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var unit: DriftingSensor = gs.get_sensor(OTHER)
		var standard: DriftingSensor = gs.get_sensor(unit.calibrated_by)
		for i: int in 30:
			unit.error = 0.0
			gs.calibrate(OTHER)
			if not gs.credential_state["concern"].is_empty():
				return "A sound one gets no concern: %s" % gs.cal_log.back()
		if gs.credential_state["bench"] != 30:
			return "It counts a player's calibrations: %s" % gs.credential_state["bench"]
		standard.cal_due_day = 1
		for i: int in 9:
			gs.calibrate(OTHER)
			if not gs.credential_state["concern"].is_empty():
				return "Only 1 in 10."
		var credits: int = gs.credits
		gs.calibrate(OTHER)
		if gs.credential_state["concern"] != { "unit": OTHER, "tell": "standard" } or _plan._said(gs, "a mild concern") != 1 or gs.credits != credits:
			return "The tenth had an overdue standard: %s" % gs.credential_state["concern"]
		if _reload(gs) != "":
			return "It saves."
		if not gs.credential_keep().ok or not gs.credential_state["concern"].is_empty() or gs.credential_keep().ok:
			return "Kept, once."
		for i: int in 20:
			gs.calibrate(OTHER)
		if _plan._said(gs, "a mild concern") != 1:
			return "At most one a day."
		_morning(gs)
		for i: int in 10:
			gs.calibrate(OTHER)
		if _plan._said(gs, "a mild concern") != 2:
			return "Another day, another look."
		gs.get_sensor(gs.get_sensor(OTHER).calibrated_by).cal_due_day = 1000
		gs.calibrate(OTHER)
		if not gs.credential_state["concern"].is_empty() or _plan._said(gs, "Thank you for repeating") != 1:
			return "Repeating it answers it."
		gs.calibrate(GRIP)
		return "" if gs.credential_state["bench"] == 71 else "It never looks at its own calibration.", ReviewPlan.HOW_PLAN, "sponsored")


func test_each_tell_has_its_cause() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var hold: String = ""
		for id: String in gs.unit_ids():
			if MinigameScore.game_for(gs, id) == MinigameScore.HOLD_THE_READING:
				hold = id
		if hold == "" or MinigameScore.game_for(gs, OTHER) == MinigameScore.HOLD_THE_READING:
			return "The fixture needs one unit of each game."
		var good: Dictionary = { "instrument_id": hold, "standard_problem": "", "result": CalUncertainty.PASS }
		for row: Array in [[good, 80, []], [good, MinigameScore.SKIPPED, []], [good, 10, ["unsteady"]], [good.merged({ "instrument_id": OTHER }, true), 10, []],
				[good.merged({ "result": CalUncertainty.INDETERMINATE }, true), 80, ["guard_band"]], [good.merged({ "standard_problem": "overdue" }, true), 80, ["standard"]]]:
			if FormC1.tells_of(gs, row[0], row[1]) != Array(row[2], TYPE_STRING, &"", null):
				return "%s: %s" % [row, FormC1.tells_of(gs, row[0], row[1])]
		for tell: String in FormC1.TELLS:
			if FormC1.line("concern_" + tell).count("%s") != 1 or FormC1.line("ui_tell_" + tell) == "":
				return "No words for %s." % tell
		# Its run has one length, so nobody can stop a reading early.
		var words: String = (FormC1.line("concern_unsteady") + FormC1.line("ui_tell_unsteady")).to_lower()
		if words.contains("early") or words.contains("before it") or words.count("bracket") != 2:
			return "It says what the game scored: %s" % words
		return "", ReviewPlan.HOW_PLAN, "sponsored")


# --- Locked -------------------------------------------------------------------

func test_the_lock_keeps_the_plan_and_names_the_supervisor() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.credential_lock()
		var xp: int = gs.lab_xp
		var credits: int = gs.credits
		if _plan._sample(gs).get("look", "") != ReviewPlan.LOOK_SAMPLE:
			return "The samples still come."
		if gs.credential_state["looks"] != 0:
			return "None looked at yet."
		gs.get_sensor(TARGET).last_cal_day = -1
		var before: int = gs.lab_xp
		var why: String = _plan._answer(gs, true)
		if why != "" or gs.credential_state["looks"] != 1 or gs.lab_xp < before + int(FormC1.num("LOOK_XP")) or before < xp:
			return "A look gives lab XP: %s %s" % [why, gs.lab_xp - before]
		if not str(gs.cal_log.back().get("cal_initials", "")).ends_with("Supervising signatory") or gs.credits != credits:
			return "The title stands on it, and no CR: %s" % gs.cal_log.back()
		return _reload(gs))


## As for a calibration: nothing before half the interval has run, and once per unit until its next.
func test_a_look_pays_after_half_the_interval_and_once() -> String:
	for accept: bool in [true, false]:
		for row: Array in [[-1, 1], [0, 0], [1, 1]]:
			var problem: String = _run(func(gs: GameStateScript) -> String:
				gs.credential_lock()
				if _plan._sample(gs).get("look", "") != ReviewPlan.LOOK_SAMPLE:
					return "A sample comes."
				var unit: DriftingSensor = gs.get_sensor(TARGET)
				var half: int = ceili(unit.cal_interval_days / 2.0)
				unit.last_cal_day = -1 if row[0] < 0 else GameClock.get_day_index() - half + 1 - int(row[0])
				# The robot's own XP goes to a skill: only the look gives lab XP here.
				var look: int = int(FormC1.num("LOOK_XP"))
				var before: int = gs.lab_xp
				var open: Dictionary = gs.robot_proposals[ROBOT].duplicate(true)
				var why: String = _plan._answer(gs, accept)
				var gained: int = gs.lab_xp - before
				if why != "" or gs.credential_state["looks"] != 1 or (gained >= look) != (row[1] == 1):
					return "%s gave %d lab XP: %s" % [row, gained, why]
				if accept:
					# Half an interval on, the next look pays again.
					if row[1] == 1 and gs.cal_log.back()["traceable"]:
						GameClock.elapsed_days += ceili(unit.cal_interval_days / 2.0)
						open["log_size"] = gs.cal_log.size()
						gs.robot_proposals[ROBOT] = open
						before = gs.lab_xp
						why = _plan._answer(gs, false)
						return "" if why == "" and gs.lab_xp >= before + look else "The next interval's look pays too: %s" % why
					return ""
				# The same unit read once more, not calibrated between.
				gs.robot_proposals[ROBOT] = open
				before = gs.lab_xp
				_plan._answer(gs, false)
				return "" if gs.lab_xp == before else "A unit pays once until its next calibration.")
			if problem != "":
				return "accept %s, %s" % [accept, problem]
	return ""


## A needless rejection costs the second reading and nothing more: a right one still earns its XP.
func test_a_paid_look_leaves_the_rejection_xp() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.credential_lock()
		if _plan._sample(gs).get("look", "") != ReviewPlan.LOOK_SAMPLE:
			return "A sample comes."
		gs.get_sensor(TARGET).last_cal_day = -1
		var worn: Dictionary = gs.robot_proposals[ROBOT].duplicate(true)
		_plan._answer(gs, false)
		if gs.credential_state["look_paid"] != { TARGET: -1 } or gs.rejection_paid.has(TARGET):
			return "The look has a marker of its own: %s %s" % [gs.credential_state["look_paid"], gs.rejection_paid]
		if _reload(gs) != "":
			return "It saves: %s" % _reload(gs)
		worn["verdict"] = CalUncertainty.FAIL if worn["verdict"] == CalUncertainty.PASS else CalUncertainty.PASS
		worn["look"] = ReviewPlan.LOOK_SECOND
		gs.robot_proposals[ROBOT] = worn
		_plan._answer(gs, false)
		return "" if gs.rejection_paid.get(TARGET, -2) == -1 else "The right rejection after it is paid.")


## Nobody accepted what an override signs, so nobody is named as its supervisor.
func test_an_override_names_no_supervisor() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.credential_lock()
		if _plan._sample(gs).is_empty():
			return "A sample comes."
		var size: int = gs.cal_log.size()
		gs.robots[ROBOT]["override"] = true
		gs.robots[ROBOT]["override_by"] = HOST
		JigProposal.tick(gs, ROBOT)
		if gs.cal_log.size() != size + 1 or gs.robot_proposals.has(ROBOT):
			return "Overridden, it signs what was open: %s" % gs.phone_log.slice(-2)
		return "" if not gs.cal_log.back().has("cal_initials") and _plan._said(gs, "Signed by") == 0 else "It names somebody: %s" % gs.cal_log.back()["cal_initials"])


func test_without_an_answer_nothing_changes() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var why: String = _plan._look(gs, true)
		if why != "" or gs.cal_log.back().has("cal_initials") or gs.credential_state["looks"] != 0:
			return "Posted, the plan is as it was: %s" % why
		return "" if not FormC1.signs_own(gs, ROBOT) else "It signs nothing yet.")


# --- Suspension ---------------------------------------------------------------

func test_its_own_overdue_instrument_suspends_it_and_the_way_back() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.get_sensor(GRIP).cal_due_day = 1
		_plan._job(gs)
		if gs.credential_stage != "suspended" or gs.credential_state["why"] != "overdue" or gs.cal_log.back().get("cal_initials", "") == "SORA-7":
			return "It worked overdue: %s" % gs.credential_state
		if not ReviewPlan.on_plan(gs.robot_cards(ROBOT)[0]):
			return "Its cards fall back to the review plan."
		if _reload(gs) != "":
			return "Suspended, it saves."
		if gs.credential_retake().ok:
			return "Not before its own instruments are done."
		for id: String in gs.robot_sensor_ids(ROBOT):
			gs.get_sensor(id).error = 0.0
			gs.calibrate(id)
		CoopSession.players.assign([HOST, GUEST])
		gs.exposure_tier = 0
		var back: Dictionary = gs.credential_retake(GUEST)
		if not back.ok or gs.credential_stage != "exam":
			return "Then anybody asks, with no new signatures: %s" % back
		_morning(gs)
		gs.credential_measure(80)
		gs.credential_submit("whole")
		return "" if gs.credential_stage == "sponsored" and gs.credential_state["why"] == "" and _reload(gs) == "" else "And it signs again.", ReviewPlan.HOW_ALONE, "sponsored")


## The check just before 06:00 asks the same question as the card's turn by day.
func test_overdue_before_morning_it_does_not_sign_as_itself() -> String:
	for late: bool in [false, true]:
		var problem: String = _run(func(gs: GameStateScript) -> String:
			var today: int = GameClock.get_day_index()
			gs.get_sensor(TARGET).cal_due_day = today
			gs.robot_cards(ROBOT)[0]["last_day"] = today - 1
			GameClock.elapsed_days = today + 0.99
			if late:
				gs.get_sensor(GRIP).cal_due_day = 1
			var size: int = gs.cal_log.size()
			gs._robots_before_morning(today + 1)
			var signer: String = str(gs.cal_log.back().get("cal_initials", "")) if gs.cal_log.size() > size else "nobody"
			if not late:
				return "" if signer == "SORA-7" and gs.credential_stage == "sponsored" else "In date, it signs: %s" % signer
			return "" if signer != "SORA-7" and gs.credential_stage == "suspended" and gs.credential_state["why"] == "overdue" else "Overdue, it is suspended: %s %s" % [signer, gs.credential_stage],
			ReviewPlan.HOW_PLAN, "sponsored")
		if problem != "":
			return "%s: %s" % [late, problem]
	return ""


## Suspended as it starts, an ask-first card with no place for its question waits. Its turn is not used up.
func test_a_card_that_waits_after_the_suspension_keeps_its_turn() -> String:
	return _run(func(gs: GameStateScript) -> String:
		for i: int in JigProposal.MAX_ON_FARM:
			gs.robot_proposals["X-%d" % i] = { "target": "none", "state": JigProposal.READING }
		gs.get_sensor(GRIP).cal_due_day = 1
		var card: Dictionary = gs.robot_cards(ROBOT)[0]
		var size: int = gs.cal_log.size()
		_plan._job(gs)
		if gs.credential_stage != "suspended" or gs.cal_log.size() != size:
			return "It is suspended, and the card waits: %s" % gs.credential_stage
		if not gs._card_triggered(ROBOT, card):
			return "It lost its turn."
		gs.robot_proposals.clear()
		_plan._tick(gs, GameClock.elapsed_days + 0.01)
		return "" if gs.robot_proposals.get(ROBOT, {}).get("target", "") == TARGET else "It asks as soon as there is a place, the same day.", ReviewPlan.HOW_ASK, "sponsored")


func test_a_proficiency_round_every_28_d() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var day: int = GameClock.get_day_index()
		gs.credential_state["round_day"] = day + 2
		if not _morning(gs).is_empty():
			return "Not yet."
		if _morning(gs).size() != 1 or gs.credential_stage != "sponsored" or gs.credential_state["round_day"] != day + 30:
			return "A sound robot passes its round: %s" % gs.credential_state
		gs.get_sensor(GRIP).error = 8.0 * gs.get_sensor(GRIP).mpe
		var said: Array[String] = _morning(gs, 28)
		return "" if gs.credential_stage == "suspended" and gs.credential_state["why"] == "round" and said.size() == 2 else "A worn one doesn't: %s" % [said], ReviewPlan.HOW_PLAN, "sponsored")


func test_it_hands_it_back_at_wonky() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var said: Array[String] = _morning(gs, 1, 2)
		if gs.credential_stage != "suspended" or not "I should not be signing in this building while the drift is so high." in said[0]:
			return "It hands it back: %s" % [said]
		if gs.credential_retake().line != FormC1.line("back_wonky"):
			return "Not back while the farm is WONKY."
		gs.exposure_tier = 0
		gs.recal_state = RecoveryChain.clean()
		gs.recal_state["stamps"] = [GameClock.get_day_index()]
		return "" if gs.credential_retake().ok else "After The Long Recal it can be tested again: %s" % FormC1.back_problem(gs), ReviewPlan.HOW_PLAN, "sponsored")


# --- What never changes -------------------------------------------------------

func test_it_never_calibrates_itself() -> String:
	for stage: String in ["posted", "locked", "sponsored"]:
		var problem: String = _run(func(gs: GameStateScript) -> String:
			for id: String in gs.robot_sensor_ids(ROBOT):
				if gs._robot_target_problem(ROBOT, id, HOST) != "A robot never calibrates itself.":
					return "The rule holds for %s." % id
				var size: int = gs.cal_log.size()
				for how: Dictionary in [{}, { "ask": true }, { "plan": true }]:
					gs._robot_calibrate(ROBOT, { "job": gs.JOB_CALIBRATE, "target": id, "added_by": HOST }.merged(how))
				if gs.cal_log.size() != size or gs.robot_proposals.has(ROBOT):
					return "No kind of card gets round it."
			return "", ReviewPlan.HOW_PLAN, stage)
		if problem != "":
			return "%s: %s" % [stage, problem]
	return ""


# --- Friends and saves --------------------------------------------------------

func test_a_guest_never_sees_the_secret() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var why: String = _exam(gs)
		if why != "":
			return why
		gs.credential_secret["value"] = 40.123456789
		var bytes: PackedByteArray = FarmSync.capture(gs)
		var got: Dictionary = SaveGame.from_bytes(bytes, "host")["data"]["farm"]
		if got.has("credential_secret") or not got.has("credential_state") or "40.123456789" in str(got):
			return "The join holds no secret."
		for signal_name: Variant in FarmSync.SHOWN_BY:
			if "credential_secret" in FarmSync.SHOWN_BY[signal_name]:
				return "Nor does any update."
		if gs.credential_state.values().has(gs.credential_secret["value"]):
			return "Nor the state."
		var was: bool = FarmCommands.guest
		FarmCommands.guest = true
		var refused: Dictionary = gs.credential_measure(80)
		var dawn: Array[String] = FormC1.dawn(gs, 99)
		FarmCommands.guest = was
		return "" if not refused.ok and dawn.is_empty() else "A guest's farm decides nothing.")


func test_a_guest_plays_through_the_commands() -> String:
	return _run(func(gs: GameStateScript) -> String:
		CoopSession.players.assign([HOST, GUEST])
		var commands: Node = CommandsScript.new()
		commands.state = gs
		gs.player_places[GUEST] = [ZonePresence.DOME, 0]
		var first: Variant = commands.execute(GUEST, &"credential_sponsor", [])
		var bad: Variant = commands.execute(GUEST, &"credential_measure", ["80"])
		commands.execute(HOST, &"credential_sponsor", [])
		_morning(gs)
		gs.player_places[GUEST] = [ZonePresence.FARM, 0]
		var outside: Variant = commands.execute(GUEST, &"credential_measure", [80])
		gs.player_places[GUEST] = [ZonePresence.DOME, 0]
		var measured: Variant = commands.execute(GUEST, &"credential_measure", [80])
		var sent: Variant = commands.execute(HOST, &"credential_submit", ["whole"])
		commands.free()
		if not first.ok or (bad is Dictionary and bad.get("ok", false)) or (outside is Dictionary and outside.get("ok", false)):
			return "Signs, no text for a number, not from outside: %s %s %s" % [first, bad, outside]
		return "" if measured.ok and sent.ok and gs.credential_stage == "sponsored" and gs.credential_state["result"]["by"] == GUEST else "%s %s" % [measured, sent])


func test_a_broken_save_is_refused() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var robots: Dictionary = gs.robots
		var good: Dictionary = gs.credential_state
		if FormC1.problem(good, robots) != "" or FormC1.problem({}, robots) != "" or FormC1.secret_problem({}) != "":
			return "The good one loads: %s" % FormC1.problem(good, robots)
		for change: Dictionary in [{ "robot": "TR-9" }, { "robot": 4 }, { "stage": "revoked" }, { "stage": 3 }, { "stage": "posted", "concern": { "unit": OTHER, "tell": "standard" } },
				{ "signed": [1] }, { "signed": "x" }, { "arrive_day": 1.5 }, { "round_day": -1 }, { "worked": -1 }, { "looks": "1" }, { "last_round": NAN }, { "last_round": -0.5 },
				{ "why": "whim" }, { "why": "round" }, { "stage": "suspended" }, { "reading": 3 }, { "reading": { "by": HOST, "x": 40.0, "u_hand": 0.5 } }, { "result": {} }, { "result": "x" },
				{ "result": good["result"].merged({ "u_you": 0.0 }, true) }, { "result": good["result"].merged({ "you": 90.0 }, true) }, { "result": good["result"].merged({ "sora": INF }, true) },
				{ "result": good["result"].merged({ "u_choice": 1 }, true) }, { "concern": { "unit": OTHER, "tell": "dislike" } }, { "concern": { "unit": OTHER, "tell": 1 } }, { "concern": [] },
				{ "stage": "exam" }, { "extra": 1 }, { "look_paid": 1 }, { "look_paid": { TARGET: "3" } }, { "look_paid": { TARGET: 1.5 } }, { "look_paid": { 4: 3 } }, { "look_paid": { TARGET: -2 } }]:
			if FormC1.problem(good.merged(change, true), robots) == "":
				return "This should be refused: %s" % change
		var old: Dictionary = good.duplicate(true)
		old.erase("look_paid")
		if FormC1.problem(old, robots) != "":
			return "A save from before look_paid loads: %s" % FormC1.problem(old, robots)
		for secret: Variant in [3, { "value": 40.0 }, { "value": NAN, "hand": 1.0, "sora": 0.0 }, { "value": 40, "hand": 1.0, "sora": 0.0 }]:
			if FormC1.secret_problem(secret) == "":
				return "This secret should be refused: %s" % [secret]
		gs.credential_state["stage"] = "revoked"
		var why: String = _reload(gs)
		return "" if why != "" else "The farm's own check asks.", ReviewPlan.HOW_PLAN, "sponsored")


func test_the_words_and_numbers_are_there() -> String:
	for key: String in FormC1.DEFAULTS:
		if not is_equal_approx(FormC1.num(key), float(FormC1.DEFAULTS[key])):
			return "%s differs between the file and the code." % key
	var source: String = FileAccess.get_file_as_string("res://scripts/quest/form_c1.gd") + FileAccess.get_file_as_string("res://scripts/ui/form_c1_ui.gd") + FileAccess.get_file_as_string("res://scripts/dome/cork_board.gd")
	var find := RegEx.create_from_string("line\\(\"([a-z0-9_]+)\"\\)")
	for hit: RegExMatch in find.search_all(source):
		if FormC1.line(hit.get_string(1)) == "":
			return "No words for %s." % hit.get_string(1)
	if not "can’t take a credential back" in FormC1.line("ui_no_revoke"):
		return "The form says so before the signature."
	return ""
