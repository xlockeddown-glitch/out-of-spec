extends RefCounted
## Bad Air, Good Ground (slice 416): the sums, the rules, saves, guests and the quest.

const First: GDScript = preload("res://tests/test_barrel_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const QUEST: String = GroundfallCase.QUEST
var _first: First = First.new()


## A farm Odalys has called, with `who` at the hatch.
func _called(farm: Node, walkers: Node, who: String = HOST) -> void:
	farm.groundfall_state = {}
	farm.quest_state[QUEST] = _entry([], -1)
	_at_hatch(walkers, who)


func _entry(steps: Array, done: int) -> Dictionary:
	return { "accepted": GameClock.get_day_index(), "steps_done": steps, "base": {}, "shown": {}, "players": [], "done": done }


func _at_hatch(walkers: Node, who: String) -> void:
	walkers.stand(who, Vector3(GroundfallCase.HATCH_AT.x, 0, GroundfallCase.HATCH_AT.y))


func _reads(farm: Node, what: Array) -> String:
	for job: String in what:
		var answer: Dictionary = farm.groundfall_step(job)
		if not answer.ok:
			return "%s was refused: %s" % [job, answer.line]
	return ""


func _right() -> int:
	return roundi(GroundfallCase.as_gain().air)


# --- The sums -----------------------------------------------------------------

func test_the_monitor_reads_high_by_the_pressure_ratio() -> String:
	# By hand: set up at 70 kPa, read at 100 kPa, so every reading is 100/70 = 1.43 times high.
	if absf(GroundfallCase.gain() - 100.0 / 70.0) > 1e-9:
		return "The factor should be 100/70, got %s." % GroundfallCase.gain()
	for case: Array in [["shelter", 5710.0], ["span", 2860.0], ["zero", 0.0]]:
		if not is_equal_approx(GroundfallCase.shown_ppm(case[0]), case[1]):
			return "%s should show %s ppm, not %s." % [case[0], case[1], GroundfallCase.shown_ppm(case[0])]
	# CO2's share of the pressure at the limit and as it really is: 0.50 and 0.40 kPa.
	if not is_equal_approx(4000.0 * 1e-6 * 100.0, 0.4) or GroundfallCase.num("TRUE_PPM") >= GroundfallCase.num("LIMIT_PPM"):
		return "The air should be under the limit all along."
	return ""


func test_the_offset_answer_cannot_clear_the_limit_and_the_gain_answer_does() -> String:
	var limit: float = 5000.0
	var offset: Dictionary = GroundfallCase.as_offset()
	var gain: Dictionary = GroundfallCase.as_gain()
	# By hand, k = 2: readings +/- 120 ppm, bottle 2 %, zero +/- 30 ppm.
	var ratio: float = 2000.0 / 2860.0
	var offset_u: float = sqrt(120.0 * 120.0 * 2.0 + 40.0 * 40.0)
	var gain_u: float = sqrt(pow(120.0 * ratio, 2) + pow(5710.0 * ratio * 120.0 / 2860.0, 2) + pow(5710.0 * ratio * 0.02, 2) + pow(30.0 * ratio * (5710.0 / 2860.0 - 1.0), 2))
	if absf(offset.air - 4850.0) > 1e-6 or absf(offset.doubt - offset_u) > 1e-6:
		return "Offset: got %s, by hand 4850 and %s." % [offset, offset_u]
	if absf(gain.air - 5710.0 * ratio) > 1e-6 or absf(gain.doubt - gain_u) > 1e-6:
		return "Gain: got %s, by hand %s and %s." % [gain, 5710.0 * ratio, gain_u]
	if offset.air + offset.doubt < limit or GroundfallCase.clears(offset):
		return "The offset answer must not clear 5000 ppm: %s" % offset
	if gain.air + gain.doubt >= limit or not GroundfallCase.clears(gain):
		return "The gain answer must clear 5000 ppm: %s" % gain
	if absf(gain.air - GroundfallCase.num("TRUE_PPM")) > gain.doubt:
		return "The corrected reading should agree with the air as it is."
	return "" if GroundfallCase.band_text(gain) == "3990 ± 200" and GroundfallCase.band_text(offset) == "4850 ± 170" else "Bad rounding: %s, %s" % [GroundfallCase.band_text(gain), GroundfallCase.band_text(offset)]


# --- The rules ----------------------------------------------------------------

func test_readings_work_in_any_order() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var all: Array[String] = GroundfallCase.reads_all()
		var orders: Array[Array] = []
		for turn: int in all.size():  # Every reading gets to be first and last, both ways round.
			var order: Array = all.slice(turn) + all.slice(0, turn)
			orders.append(order)
			var back: Array = order.duplicate()
			back.reverse()
			orders.append(back)
		for order: Array in orders:
			_called(farm, walkers)
			var why: String = _reads(farm, ["meet"] + order)
			if why == "" and farm.groundfall_stage != "spanned":
				why = "the stage is %s" % farm.groundfall_stage
			if why == "" and farm.groundfall_step(order[0]).ok:
				why = "one reading was taken twice"
			if why == "" and GroundfallCase.problem(farm.groundfall_state) != "":
				why = GroundfallCase.problem(farm.groundfall_state)
			if why == "" and not farm.groundfall_answer("fit", "gain", _right()).ok:
				why = "the right answer was refused"
			if why == "" and not farm.groundfall_answer("why", "pressure").ok:
				why = "the right reason was refused"
			if why == "" and not farm.groundfall_step("sign").ok:
				why = "the card was not signed"
			if why != "":
				return "%s: %s" % [order, why]
		return ""
	)


func test_wrong_answers_cost_an_hour_and_give_a_hint_and_never_a_dead_end() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_called(farm, walkers)
		var why: String = _reads(farm, ["meet", "shelter", "span"])
		if why != "":
			return why
		var no_zero: String = GroundfallCase.line("fit_no_zero") % [GroundfallCase.band_text(GroundfallCase.as_offset()), "5000"]
		for case: Array in [["fit", "gain", _right(), no_zero, ""], ["fit", "offset", 4850, no_zero, "zero"],
				["fit", "offset", 4850, GroundfallCase.line("fit_offset"), ""],
				["fit", "gain", _right() + 200, GroundfallCase.line("fit_sum") % ["2000", "2860"], ""],
				["fit", "gain", _right() - 200, GroundfallCase.line("fit_sum") % ["2000", "2860"], ""]]:
			var step: int = farm.groundfall_state.step
			var before: float = GameClock.elapsed_days
			var answer: Dictionary = farm.groundfall_answer(case[0], case[1], case[2])
			var spent_h: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
			if answer.ok or answer.line != case[3] or answer.get("sound") != "bad":
				return "%s should give its own hint: %s" % [case, answer]
			if absf(spent_h - 1.0) > 1e-4 or farm.groundfall_state.step != step + 1 or farm.groundfall_state.air != 0:
				return "A wrong answer costs 1 h and only moves the card's step on, not %s h." % spent_h
			if case[4] != "":
				why = _reads(farm, [case[4]])
				if why != "":
					return why
		if not farm.groundfall_answer("fit", "gain", 3990).ok or farm.groundfall_state.air != 3990:
			return "3990 ppm should be written on the card: %s" % farm.groundfall_state
		if farm.groundfall_answer("why", "pressure").line != GroundfallCase.line("why_no_pressures"):
			return "The reason needs both pressures first."
		why = _reads(farm, ["here", "card"])
		for wrong: String in ["battery", "ground"]:
			var answer: Dictionary = farm.groundfall_answer("why", wrong)
			if why == "" and (answer.ok or answer.line != GroundfallCase.line("why_" + wrong) or answer.get("sound") != "bad"):
				why = "%s should give its own hint: %s" % [wrong, answer]
		if why == "" and not farm.groundfall_answer("why", "pressure").ok:
			why = "Pressure is the reason."
		return why
	)


func test_steps_out_of_turn_are_refused_and_take_no_time() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		farm.quest_state.erase(QUEST)
		_at_hatch(walkers, HOST)
		if farm.groundfall_stage != "" or farm.groundfall_step("meet").line != GroundfallCase.line("not_yet"):
			return "Nobody is in the pod before Odalys calls."
		_called(farm, walkers)
		var before: float = GameClock.elapsed_days
		var cases: Array[Array] = [["shelter", "meet_first"], ["sign", "meet_first"], ["sing", "bad_job"], ["meet", ""], ["meet", "moved_on"], ["sign", "sign_early"]]
		for case: Array in cases:
			var answer: Dictionary = farm.groundfall_step(case[0])
			if answer.ok != (case[1] == "") or (case[1] != "" and answer.line != GroundfallCase.line(case[1])):
				return "%s should answer '%s': %s" % [case[0], case[1], answer]
		for case: Array in [["fit", "gain", "fit_early"], ["why", "pressure", "why_early"], ["fit", "pressure", "bad_job"], ["lunch", "gain", "bad_job"]]:
			var answer: Dictionary = farm.groundfall_answer(case[0], case[1], _right())
			if answer.ok or answer.line != GroundfallCase.line(case[2]):
				return "%s should answer '%s': %s" % [case, case[2], answer]
		walkers.stand(HOST, Vector3.ZERO)
		if farm.groundfall_step("shelter").line != GroundfallCase.line("too_far"):
			return "The hatch is out of reach from the farm."
		_at_hatch(walkers, HOST)
		for who: String in [farm.MANAGER_ID, "player_9"]:
			if farm.groundfall_step("shelter", 1, who).ok:
				return "%s can't read the monitor." % who
		if GameClock.elapsed_days != before:
			return "A refusal should take no time."
		# Late in the evening a wrong answer has no hour to cost, and the refusal must not judge it.
		var why: String = _reads(farm, ["shelter", "zero", "span"])
		if why != "":
			return why
		GameClock.morning_waits = true
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 0.9999
		if not GameClock.waits_within(1.0 / GameClock.HOURS_PER_DAY):
			return "This test needs the end of the day."
		var late: Array[String] = []
		for choice: String in GroundfallCase.FITS:
			late.append(farm.groundfall_answer("fit", choice, _right()).line)
		return "" if late == [GameState.NO_TIME_TONIGHT, GameState.NO_TIME_TONIGHT] else "At night both answers should hear the same: %s" % [late]
	)


# --- The quest ----------------------------------------------------------------

func test_odalys_calls_and_the_quest_ends_at_the_camp_for_no_credits() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		farm.update_quests_on_load()
		if farm.quest_state.has(QUEST):
			return "A new farm shouldn't get the call."
		farm.quest_state["first_calibration"] = _entry(["calibrate"], GameClock.get_day_index())
		farm.lab_xp = _xp_for(farm, 8) - 1
		farm.claim_quests()
		if farm.quest_state.has(QUEST):
			return "Under lab level 8 the call should wait."
		farm.lab_xp += 1
		farm.claim_quests()
		if not farm.quest_state.has(QUEST) or farm.groundfall_stage != "called":
			return "At lab level 8 Odalys should call, stage '%s'." % farm.groundfall_stage
		_at_hatch(walkers, HOST)
		var credits: int = farm.credits
		var xp: int = farm.lab_xp
		var steps: Array = []
		for job: Array in [["meet"], ["shelter"], ["span"], ["zero"], ["fit", "gain", _right()], ["here"], ["card"], ["why", "pressure"], ["sign"]]:
			var answer: Dictionary = farm.groundfall_step(job[0]) if job.size() == 1 else farm.callv("groundfall_answer", job)
			if not answer.ok:
				return "%s was refused: %s" % [job, answer.line]
			steps.append((farm.quest_state[QUEST].steps_done as Array).size())
		if steps != [1, 2, 2, 3, 4, 4, 4, 5, 6]:
			return "The steps tick off in order: %s" % [steps]
		if farm.groundfall_stage != "landed" or farm.quest_state[QUEST].done < 0:
			return "Signing should finish it: %s" % [farm.quest_state[QUEST]]
		if farm.credits != credits or farm.lab_xp != xp + 60:
			return "It pays 0 CR and 60 lab XP, not %d CR and %d XP." % [farm.credits - credits, farm.lab_xp - xp]
		farm.claim_quests()
		farm.update_quests_on_load()
		return "" if farm.credits == credits and farm.lab_xp == xp + 60 else "It should pay once."
	)


## The least lab XP at `level`.
func _xp_for(farm: Node, level: int) -> int:
	var held: int = farm.lab_xp
	farm.lab_xp = 0
	while farm.lab_level() < level:
		farm.lab_xp += 1
	var xp: int = farm.lab_xp
	farm.lab_xp = held
	return xp


## Every farm that finished the calibration keeps it: the call must not hang on a later lapse.
func test_a_lapsed_calibration_does_not_block_the_call() -> String:
	return _first._with_farm(func(farm: Node, _walkers: Node) -> String:
		var day: int = GameClock.get_day_index()
		farm.quest_state["first_calibration"] = _entry(["calibrate"], day)
		farm.lab_xp = _xp_for(farm, 8)
		for unit: String in farm.sensors:
			farm.get_sensor(unit).cal_due_day = day - 3
		farm.claim_quests()
		return "" if farm.quest_state.has(QUEST) else "The call should come with every instrument out of date."
	)


# --- Saves and guests ---------------------------------------------------------

func test_saves_keep_the_camp_and_refuse_nonsense() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_called(farm, walkers)
		var why: String = _reads(farm, ["meet", "zero", "shelter"])
		var half: Dictionary = farm.groundfall_state.duplicate(true)
		if why == "":
			why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		if why != "" or farm.groundfall_state != half or farm.groundfall_stage != "read":
			return "Half a card should come back: %s %s" % [why, farm.groundfall_state]
		_at_hatch(walkers, HOST)
		why = _reads(farm, ["span", "here", "card"])
		if why != "" or not farm.groundfall_answer("fit", "gain", _right()).ok or not farm.groundfall_answer("why", "pressure").ok or not farm.groundfall_step("sign").ok:
			return "The card could not be finished after a load. " + why
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var state: Dictionary = farm.groundfall_state.duplicate(true)
		farm.groundfall_state = {}
		why = farm.farm_from_dict(saved.duplicate(true))
		if why != "" or farm.groundfall_state != state or farm.groundfall_stage != "landed":
			return "The camp should come back: %s %s" % [why, farm.groundfall_state]
		for bad: Variant in [4, { "step": 1 }, state.merged({ "step": 0 }, true), state.merged({ "step": 1.5 }, true),
				state.merged({ "extra": 1 }), state.merged({ "reads": "zero" }, true), state.merged({ "reads": ["zero", "zero"] }, true),
				state.merged({ "reads": ["lunch"] }, true), state.merged({ "reads": ["shelter", "span"] }, true),
				state.merged({ "reads": ["shelter", "zero", "span"] }, true), state.merged({ "air": 0 }, true),
				state.merged({ "air": -10 }, true), state.merged({ "air": 1000001 }, true), state.merged({ "why": false }, true), state.merged({ "day": -2 }, true),
				state.merged({ "day": NAN }, true)]:
			var data: Dictionary = saved.duplicate(true)
			data["groundfall_state"] = bad
			if farm.farm_from_dict(data) == "":
				return "Loaded a bad state: %s" % [bad]
		var tuned: Dictionary = saved.duplicate(true)
		tuned["groundfall_state"] = state.merged({ "air": 4850 }, true)
		why = farm.farm_from_dict(tuned)
		return "" if why == "" and farm.groundfall_stage == "landed" else "Tuning the numbers later must not lose a farm: " + why
	)


func test_an_old_save_loads_and_gets_the_call_once() -> String:
	return _first._with_farm(func(farm: Node, _walkers: Node) -> String:
		var day: int = GameClock.get_day_index()
		farm.quest_state["first_calibration"] = _entry(["calibrate"], day)
		farm.lab_xp = _xp_for(farm, 8)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if not saved.erase("groundfall_state"):
			return "A save should hold the pod."
		saved.quest_state.erase(QUEST)
		saved.quests_known.erase(QUEST)
		var why: String = farm.farm_from_dict(saved)
		if why != "" or not farm.groundfall_state.is_empty():
			return "A save from before the pod should load: " + why
		farm.update_quests_on_load()
		farm.claim_quests()
		if not farm.quest_state.has(QUEST) or farm.groundfall_stage != "called":
			return "The older farm should get the call."
		var given: Dictionary = farm.quest_state[QUEST].duplicate(true)
		why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		farm.update_quests_on_load()
		return "" if why == "" and farm.quest_state[QUEST] == given else "The quest should not start over: " + why
	)


func test_a_guest_does_every_step() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var who: String = "player_2"
		CoopSession.players.assign([HOST, who])
		_called(farm, walkers, who)
		var step: int = 0
		var sounds: Array[String] = []
		for job: Array in [["meet"], ["span"], ["card"], ["shelter"], ["zero"], ["here"], ["fit", "gain", 3990], ["why", "pressure", 0], ["sign"]]:
			var action: StringName = &"groundfall_step" if job.size() == 1 else &"groundfall_answer"
			var args: Array = job + [step]
			if not CoopSession.plain_arguments(args) or _first._commands.problem(action, args) != "" or action not in CoopWalkers.ON_FOOT:
				return "A guest can't ask for %s." % [job]
			if _first._commands.execute(who, action, job + [-1]).ok:
				return "A guest can't skip the screen check: %s" % [job]
			var answer: Dictionary = _first._commands.execute(who, action, args)
			if not answer.ok or not CoopSession.is_plain([answer]) or answer.keys() != ["ok", "line", "step", "sound"]:
				return "Bad reply to %s: %s" % [job, answer]
			if _first._commands.execute(who, action, args).ok:
				return "A second press on an old screen should do nothing: %s" % [job]
			step = answer.step
			sounds.append(answer.sound)
			var got: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync")
			if got.has("problem"):
				return got.problem
			if got.data.farm.groundfall_state != farm.groundfall_state:
				return "A guest should get the card as it is."
		if farm.groundfall_stage != "landed" or sounds != ["page", "read", "read", "read", "read", "read", "good", "good", "good"]:
			return "The guest should have finished it: %s %s" % [farm.groundfall_stage, sounds]
		farm.groundfall_state = {}
		FarmCommands.guest = true
		_at_hatch(walkers, HOST)
		var direct: Array = [farm.groundfall_step("meet"), farm.groundfall_answer("fit", "gain", 3990)]
		FarmCommands.guest = false
		for answer: Dictionary in direct:
			if answer.ok or answer.line != GroundfallCase.line("not_host"):
				return "A guest's own copy decides nothing: %s" % answer
		return ""
	)


# --- The words ----------------------------------------------------------------

func test_every_line_is_there_and_keeps_the_rings_secrets() -> String:
	for key: String in ["not_yet", "on_foot", "too_far", "not_host", "players_only", "moved_on", "landed_already", "meet_first", "sign_early", "fit_early",
			"fit_no_zero", "fit_offset", "fit_sum", "fit_good", "why_no_pressures", "why_early", "why_battery", "why_ground", "why_good", "met", "signed", "bad_job"]:
		if GroundfallCase.line(key) == "":
			return "data/groundfall.json has no '%s'." % key
	for what: String in GroundfallCase.reads_all():
		if GroundfallCase.read_line(what) == "" or GroundfallCase.read_line(what).contains("%s"):
			return "Reading '%s' has no line." % what
	for who: String in GroundfallCase.PEOPLE:
		if GroundfallCase.daily_line(who, 0) == "" or GroundfallCase.daily_line(who, 0) == GroundfallCase.daily_line(who, 1):
			return "%s should have more than one thing to say." % who
		if NpcFigure.NAMES.get(who, "") == "":
			return "%s has no name tag." % who
	# The first quest says only that the ring is old. The rest is for later slices.
	var words: String = FileAccess.get_file_as_string("res://data/groundfall.json").to_lower()
	for called: String in ["bad_air_good_ground_offer", "bad_air_good_ground_done"]:
		if str(DataManager.get_value(&"dialogue_dispatches", "npcs/odalys/quests/" + called, "")) == "":
			return "Odalys has no %s." % called
		words += str(DataManager.get_value(&"dialogue_dispatches", "npcs/odalys/quests/" + called, "")).to_lower()
	for secret: String in ["53", "fifty-three", "vote", "culling", "scrubber", "grounder", "skaikru", "the 100"]:
		if words.contains(secret):
			return "The words give away or borrow '%s'." % secret
	return ""
