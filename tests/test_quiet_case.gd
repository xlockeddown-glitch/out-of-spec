extends RefCounted
## The Quiet House (slice 422): the sums, the steps, Hush, the pages, saves, guests, what a guest
## may not be told, the quests and the words.

const First: GDScript = preload("res://tests/test_barrel_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const VISIT: Array[String] = ["look", "meet", "eat", "count", "ask", "ask"]
const METER: Array[String] = ["watch", "m4", "m2", "m1", "dead", "most", "alarm"]
## The right answers, worked out by hand: 200 µs, 1 s/200 µs, and 20 000/(1 + 20 000 x 200 µs).
const RIGHT: Dictionary[String, int] = { "dead": 200, "most": 5000, "alarm": 4000 }
var _first: First = First.new()


func _entry(steps: Array, done: int) -> Dictionary:
	return { "accepted": GameClock.get_day_index(), "steps_done": steps, "base": {}, "shown": {}, "players": [], "done": done }


## A farm that has been invited, with `who` inside the house.
func _invited(farm: Node, walkers: Node, who: String = HOST) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 8.0)
	farm.quiet_state = {}
	farm.quest_state.erase(QuietCase.METER_QUEST)
	farm.quest_state[QuietCase.QUEST] = _entry([], -1)
	walkers.enter_area(who, QuietHouse.ID)


func _one(farm: Node, job: String) -> Dictionary:
	return farm.quiet_answer(job, RIGHT[job]) if RIGHT.has(job) else farm.quiet_step(job)


func _do(farm: Node, jobs: Array) -> String:
	for job: String in jobs:
		if job == "watch" and not farm.quest_state.has(QuietCase.METER_QUEST):
			farm.quest_state[QuietCase.METER_QUEST] = _entry([], -1)
		var answer: Dictionary = _one(farm, job)
		if not answer.ok or answer.line == "":
			return "%s was refused: %s" % [job, answer]
	return ""


# --- The sums -----------------------------------------------------------------

func test_the_readings_follow_the_deaf_time() -> String:
	# By hand: 1000/1.2, 4000/1.8 and 16 000/4.2 counts/s.
	var shown: Array = QuietCase.SPOTS.keys().map(func(spot: String) -> int: return QuietCase.reading(spot))
	if shown != [833, 2222, 3810]:
		return "The dial should say 833, 2222 and 3810: %s" % [shown]
	for pair: Array in [["m4", "m2"], ["m2", "m1"]]:
		if absf(QuietCase.ratio(pair[0], pair[1], 200.0) - 4.0) > 0.01:
			return "At 200 µs each halving gives four times: %s" % QuietCase.ratio(pair[0], pair[1], 200.0)
		if QuietCase.ratio(pair[0], pair[1], 0.0) > 2.7:
			return "Uncorrected the dial falls well short of four times."
	if QuietCase.ratio("m2", "m1", 190.0) > 3.7 or QuietCase.ratio("m2", "m1", 210.0) < 4.4:
		return "10 µs either way should be easy to see."
	if not is_equal_approx(QuietCase.shown_for(20000.0, 200.0), 4000.0) or QuietCase.shown_for(1.0e12, 200.0) > 5000.0:
		return "The shelter call shows as 4000, and nothing shows more than 5000."
	return "" if is_inf(QuietCase.corrected(5000.0, 200.0)) and is_equal_approx(QuietCase.corrected(4000.0, 200.0), 20000.0) else "Correcting should undo the loss, and stop at the top."


func test_each_answer_has_its_window_and_its_hint() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_invited(farm, walkers)
		var why: String = _do(farm, VISIT + ["watch", "m4", "m2", "m1"])
		var last: String = "dead"
		for case: Array in [["dead", 0, "dead_short"], ["dead", 189, "dead_short"], ["dead", 211, "dead_long"], ["dead", 262, "dead_long"], ["dead", 263, "dead_wild"], ["dead", 400, "dead_wild"],
				["most", 3810, "most_seen"], ["most", 4749, "most_low"], ["most", 5251, "most_high"], ["most", 20000, "most_high"],
				["alarm", 0, "alarm_early"], ["alarm", 3899, "alarm_early"], ["alarm", 4001, "alarm_late"], ["alarm", 4999, "alarm_late"], ["alarm", 5000, "alarm_never"], ["alarm", 6000, "alarm_never"]]:
			if why == "" and case[0] != last:
				why = _do(farm, [last])
				last = case[0]
			if why != "":
				return why
			GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 8.0)
			var before: Dictionary = farm.quiet_state.duplicate(true)
			var from: float = GameClock.elapsed_days
			var answer: Dictionary = farm.quiet_answer(case[0], case[1])
			if answer.ok or not _is_line(answer.line, case[2]) or answer.get("sound", "") != "bad":
				return "%s %d should say '%s': %s" % [case[0], case[1], case[2], answer]
			if absf((GameClock.elapsed_days - from) * GameClock.HOURS_PER_DAY - 1.0) > 0.001:
				return "A wrong answer takes 1 h, not %s days." % (GameClock.elapsed_days - from)
			before.step += 1
			if farm.quiet_state != before:
				return "A wrong answer changes nothing else: %s" % farm.quiet_state
		if not str(farm.quiet_answer("alarm", 5000).line).contains("can’t show a number that high"):
			return "Hush should say why 5000 can't ring."
		# Both ends of every window are right.
		for case: Array in [["dead", 190], ["dead", 210], ["most", 4750], ["most", 5250], ["alarm", 3900], ["alarm", 4000]]:
			for key: String in RIGHT:
				farm.quiet_state[key] = 0 if RIGHT.keys().find(key) >= RIGHT.keys().find(case[0]) else RIGHT[key]
			GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 8.0)
			var from: float = GameClock.elapsed_days
			var answer: Dictionary = farm.quiet_answer(case[0], case[1])
			if not answer.ok or GameClock.elapsed_days != from or QuietCase.problem(farm.quiet_state) != "":
				return "%s %d should be right and free: %s" % [case[0], case[1], answer]
			var kept: int = farm.quiet_state[case[0]]
			if kept != (case[1] if case[0] == "alarm" else RIGHT[case[0]]):
				return "%s %d was kept as %d." % [case[0], case[1], kept]
		return ""
	)


## True when `said` is the line `key` with something in its gaps.
func _is_line(said: String, key: String) -> bool:
	var from: int = 0
	for part: String in QuietCase.line(key).split("%s"):
		var at: int = said.find(part, from)
		if at < 0:
			return false
		from = at + part.length()
	return true


func test_a_late_evening_refuses_before_it_judges() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_invited(farm, walkers)
		var why: String = _do(farm, VISIT + ["watch", "m4", "m2", "m1"])
		var waits: bool = GameClock.morning_waits
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(10, 5.9)
		if why == "" and not GameClock.waits_within(1.0 / GameClock.HOURS_PER_DAY):
			why = "This test needs a night with under 1 h left."
		for value: int in [200, 100]:
			var answer: Dictionary = farm.quiet_answer("dead", value)
			if why == "" and (answer.ok or answer.line != GameState.NO_TIME_TONIGHT or answer.has("sound")):
				why = "Right or wrong, tonight is full: %s" % answer
		GameClock.morning_waits = waits
		return why
	)


# --- The steps ----------------------------------------------------------------

## What each job answers after 0, 1, 2 ... steps: only the next one moves anything.
func test_steps_out_of_turn_get_a_friendly_line_and_change_nothing() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_invited(farm, walkers)
		farm.quest_state.erase(QuietCase.QUEST)
		if farm.quiet_stage != "" or QuietCase.reach_problem(farm, HOST) != QuietCase.line("not_yet"):
			return "The house isn't there before the invitation."
		_invited(farm, walkers)
		var order: Array[String] = ["look", "meet", "eat", "count"]
		order.append_array(METER)
		for done: int in order.size() + 1:
			for job: String in order:
				if done < order.size() and (job == order[done] or (done == 1 and job == "eat") or (order[done] in ["m4", "m2", "m1"] and QuietCase.SPOTS.has(job))):
					continue  # Philippa and Bertram, and the three spots, go in any order.
				var before: Dictionary = farm.quiet_state.duplicate(true)
				var from: float = GameClock.elapsed_days
				var answer: Dictionary = _one(farm, job)
				if answer.ok or answer.line == "" or answer.has("sound") or farm.quiet_state != before or GameClock.elapsed_days != from:
					return "%s after %d steps should do nothing: %s" % [job, done, answer]
			if done == order.size():
				break
			if order[done] == "watch":
				if farm.quiet_step("watch").line != QuietCase.line("early"):
					return "The meter waits until Hush has been asked twice."
				var asked: String = _do(farm, ["ask", "ask"])
				farm.quest_state.erase(QuietCase.METER_QUEST)  # The visit's end offers it at once.
				if asked != "" or farm.quiet_step("watch").line != QuietCase.line("early"):
					return "The meter waits for the storm watch. " + asked
			var why: String = _do(farm, [order[done]])
			if why != "":
				return why
		for case: Array in [["sing", "bad_job"], ["", "bad_job"]]:
			if farm.quiet_step(case[0]).line != QuietCase.line(case[1]):
				return "'%s' is no job." % case[0]
		for case: Array in [["sing", 5], ["alarm", -1], ["alarm", QuietCase.MOST + 1]]:
			if farm.quiet_answer(case[0], case[1]).line != QuietCase.line("bad_job"):
				return "%s is no answer." % [case]
		walkers.leave_area(HOST)
		if farm.quiet_step("ask").line != QuietCase.line("not_inside") or farm.quiet_answer("alarm", 4000).line != QuietCase.line("not_inside"):
			return "It is all done inside the house."
		walkers.stand(HOST, Vector3.ZERO)
		if farm.quiet_step("enter").line != QuietCase.line("too_far"):
			return "The front door is out of reach from the farm."
		walkers.out.erase(HOST)
		if farm.quiet_step("enter").line != QuietCase.line("on_foot"):
			return "Nobody drives into the house."
		for who: String in [farm.MANAGER_ID, "player_9"]:
			walkers.enter_area(who, QuietHouse.ID)
			if farm.quiet_step("ask", farm.quiet_state.step, who).line != QuietCase.line("players_only"):
				return "%s is no player here." % who
		return ""
	)


func test_the_three_spots_go_in_any_order() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		for order: Array in [["m1", "m2", "m4"], ["m2", "m4", "m1"]]:
			_invited(farm, walkers)
			var why: String = _do(farm, VISIT + ["watch"] + order + ["dead", "most", "alarm"])
			if why != "" or farm.quiet_stage != "alarm_set":
				return "%s: %s" % [order, why]
		return ""
	)


## Hush gives the true numbers whenever it has been asked twice, by anybody, at any stage.
func test_hush_answers_when_asked_twice() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var other: String = "player_2"
		CoopSession.players.assign([HOST, other])
		_invited(farm, walkers)
		walkers.enter_area(other, QuietHouse.ID)
		var real: Array = [SP811.number(0.24, 2), SP811.number(21.37, 2), SP811.number(0.21, 2)]
		var why: String = _do(farm, ["look"])
		var first: Dictionary = farm.quiet_step("ask")
		if why != "" or not first.ok or first.line != QuietCase.line("did_ask_once") or _has_any(QuietCase.page(farm, "board", 0).said, real):
			return "The first time Hush changes the subject: %s %s" % [why, first]
		var second: Dictionary = farm.quiet_step("ask", farm.quiet_state.step, other)
		if not second.ok or not real.all(func(part: String) -> bool: return str(second.line).contains(part)):
			return "The second time it says the numbers, whoever asks: %s" % second
		var board: String = QuietCase.page(farm, "board", 0).said
		if not real.all(func(part: String) -> bool: return board.contains(part)) or not board.contains("212"):
			return "The wall should then show them too: %s" % board
		var step: int = farm.quiet_state.step
		for job: String in ["", "meet", "eat", "count"] + METER:
			if job != "":
				why = _do(farm, [job])
				step = farm.quiet_state.step
			var again: Dictionary = farm.quiet_step("ask")
			if why != "" or again.line != second.line or farm.quiet_state.step != step or "ask" not in QuietCase.page(farm, "hush", 0).jobs:
				return "After '%s' Hush should still give them: %s %s" % [job, why, again]
		return ""
	)


func _has_any(said: String, parts: Array) -> bool:
	return parts.any(func(part: String) -> bool: return said.contains(part))


# --- What each spot says ------------------------------------------------------

## At every stage each station has something to say, and the way on is always offered somewhere.
func test_no_stage_is_a_dead_end() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_invited(farm, walkers)
		var all: Array = VISIT + METER
		for done: int in all.size() + 1:
			if done == VISIT.size():
				farm.quest_state[QuietCase.METER_QUEST] = _entry([], -1)
			var offered: Array = []
			for station: String in QuietHouse.CELLS:
				for day: int in 4:
					var page: Dictionary = QuietCase.page(farm, station, day)
					offered.append_array(page.jobs)
					var said: String = page.said
					if said == "" or said.contains("%s") or said.contains("PLACEHOLDER"):
						return "After %d steps the %s says '%s'." % [done, station, said]
			if QuietUI.DIAL_STAGES.has(farm.quiet_stage):
				var question: String = QuietUI.DIAL_STAGES[farm.quiet_stage]
				offered.append_array([question] if question != "" else QuietCase.SPOTS.keys())
			if done < all.size():
				if all[done] not in offered:
					return "After %d steps nobody offers '%s': %s" % [done, all[done], offered]
				var why: String = _do(farm, [all[done]])
				if why != "":
					return why
			elif offered.any(func(job: String) -> bool: return job not in ["ask", "beds"]):  # "beds" opens Forty-Eight Beds, which this offers at once.
				return "At the end only Hush is left to ask: %s" % [offered]
		return ""
	)


## The dials can be brought onto every right answer, and don't start on one.
func test_the_dials_reach_the_answers_and_give_none_away() -> String:
	var screen := QuietUI.new()
	var starts: Dictionary = screen._dial.duplicate()
	screen.free()
	for question: String in RIGHT:
		if QuietCase._hint(question, starts[question]) == "":
			return "The %s dial starts on the answer." % question
		var finest: int = QuietUI.NUDGES[question].map(func(by: int) -> int: return absi(by)).min()
		if RIGHT[question] > QuietUI.DIAL_MOST[question] or (RIGHT[question] - int(starts[question])) % finest != 0:
			return "The %s dial can't reach %d." % [question, RIGHT[question]]
	return ""


# --- The quests ---------------------------------------------------------------

func test_both_quests_wait_their_turn_and_pay_once() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var visit: Dictionary = _def(QuietCase.QUEST)
		var meter: Dictionary = _def(QuietCase.METER_QUEST)
		if visit.is_empty() or visit.gates.is_empty() or meter.is_empty() or meter.gates != { "quest_done": QuietCase.QUEST }:
			return "The visit has gates, and the meter waits for the visit."
		farm.quiet_state = {}
		farm.update_quests_on_load()
		if farm.quest_state.has(QuietCase.QUEST) or farm.quest_state.has(QuietCase.METER_QUEST):
			return "A new farm isn't invited yet."
		_invited(farm, walkers)
		var credits: int = farm.credits
		var xp: int = farm.lab_xp
		var ticks: Array = []
		for job: String in VISIT + METER:
			if job == "watch":
				if farm.quest_state[QuietCase.QUEST].done < 0 or farm.lab_xp != xp + 60 or farm.credits != credits:
					return "The visit pays 0 CR and 60 lab XP."
				farm.quest_state[QuietCase.METER_QUEST] = _entry([], -1)
			var why: String = _do(farm, [job])
			if why != "":
				return why
			ticks.append((farm.quest_state[QuietCase.METER_QUEST if job in METER else QuietCase.QUEST].steps_done as Array).size())
		if ticks != [1, 1, 1, 2, 2, 3, 1, 1, 1, 2, 3, 4, 5]:
			return "The steps tick off in order: %s" % [ticks]
		farm.claim_quests()
		farm.update_quests_on_load()
		if farm.quest_state[QuietCase.METER_QUEST].done < 0 or farm.credits != credits or farm.lab_xp != xp + 120:
			return "Both pay once, 0 CR and 120 lab XP in all, not %d CR and %d XP." % [farm.credits - credits, farm.lab_xp - xp]
		return ""
	)


func _def(id: String) -> Dictionary:
	for def: Dictionary in DataManager.get_value(&"quests", "quests", []):
		if def.id == id:
			return def
	return {}


# --- Saves and guests ---------------------------------------------------------

func test_saves_keep_the_house_and_refuse_nonsense() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_invited(farm, walkers)
		for job: String in VISIT + METER:
			var why: String = _do(farm, [job])
			var half: Dictionary = farm.quiet_state.duplicate(true)
			var stage: String = farm.quiet_stage
			if why == "":
				why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			if why != "" or farm.quiet_state != half or farm.quiet_stage != stage:
				return "After %s the state should come back: %s %s" % [job, why, farm.quiet_state]
			walkers.enter_area(HOST, QuietHouse.ID)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var state: Dictionary = farm.quiet_state.duplicate(true)
		var bad_states: Array = [4, { "step": 1 }, state.merged({ "extra": 1 })]
		for change: Dictionary in [{ "step": 0 }, { "step": 1.5 }, { "asks": 3 }, { "asks": -1 }, { "asks": 1 }, { "met": 1 }, { "met": false }, { "fed": false }, { "letters": false },
				{ "watch": false }, { "m2": false }, { "dead": 0 }, { "dead": -5 }, { "dead": NAN }, { "most": 0 }, { "alarm": -1 }, { "alarm": QuietCase.MOST + 1 }, { "alarm": "4000" }]:
			bad_states.append(state.merged(change, true))
		for bad: Variant in bad_states:
			var data: Dictionary = saved.duplicate(true)
			data["quiet_state"] = bad
			if farm.farm_from_dict(data) == "":
				return "Loaded a bad state: %s" % [bad]
		var old: Dictionary = saved.duplicate(true)
		if not old.erase("quiet_state"):
			return "A save should hold the Quiet House."
		for quest: String in [QuietCase.QUEST, QuietCase.METER_QUEST]:
			old.quest_state.erase(quest)
			old.quests_known.erase(quest)
		var why: String = farm.farm_from_dict(old)
		return "" if why == "" and farm.quiet_state.is_empty() and farm.quiet_stage == "" else "A save from before the Quiet House should load: " + why
	)


## A guest plays all of it, wrong answers too. No reply, refusal or snapshot says a number that
## nobody has worked out yet.
func test_a_guest_does_every_step_and_is_told_no_secret() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var who: String = "player_2"
		CoopSession.players.assign([HOST, who])
		_invited(farm, walkers, who)
		farm.quest_state[QuietCase.METER_QUEST] = _entry([], -1)
		if &"quiet_step" not in CoopWalkers.ON_FOOT or &"quiet_answer" not in CoopWalkers.ON_FOOT:
			return "All of it is done on foot."
		# Each number, and the job after which it is no secret any more.
		var secrets: Dictionary = { "200": "dead", "16000": "dead", "5000": "most", "0.24": "ask", "21.37": "ask", "0.21": "ask" }
		var said: Array[String] = []
		var play: Array = VISIT + ["watch", "m4", "m2", "m1", "dead 150", "dead 250", "dead 400", "dead", "most 4000", "most 9000", "most", "alarm 6000", "alarm 4500", "alarm 3000", "alarm"]
		var step: int = 0
		for index: int in play.size():
			var job: String = play[index].get_slice(" ", 0)
			var wrong: bool = play[index].contains(" ")
			var asks: bool = RIGHT.has(job)
			var action: StringName = &"quiet_answer" if asks else &"quiet_step"
			var args: Array = [job, int(play[index].get_slice(" ", 1)) if wrong else RIGHT[job], step] if asks else [job, step]
			GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 8.0)
			if not CoopSession.plain_arguments(args) or _first._commands.problem(action, args) != "":
				return "A guest can't ask for %s." % [args]
			var unseen: Array = args.duplicate()
			unseen[-1] = -1
			if _first._commands.execute(who, action, unseen).ok or farm.quiet_state.get("step", 0) != step:
				return "A guest can't skip the screen check: %s" % job
			# Every other question asked too early is refused without a number.
			for early: String in RIGHT:
				if early != job:
					said.append(str(_first._commands.execute(who, &"quiet_answer", [early, 1, step]).line))
			var answer: Dictionary = _first._commands.execute(who, action, args)
			if answer.ok == wrong or not CoopSession.is_plain([answer]) or answer.keys() != ["ok", "line", "step", "sound"] or answer.step != step + 1:
				return "Bad reply to %s: %s" % [args, answer]
			if not QuietUI.SOUNDS.has(answer.sound):
				return "%s has no sound '%s'." % [job, answer.sound]
			if _first._commands.execute(who, action, args).ok or farm.quiet_state.step != step + 1:
				return "A double send should do nothing twice: %s" % job
			step = answer.step
			var got: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync")
			if got.has("problem"):
				return got.problem
			var sent: Dictionary = got.data.farm.quiet_state
			if sent != farm.quiet_state or sent.keys() != QuietCase.KEYS:
				return "A guest should get the state as it is, and only that: %s" % sent
			said.append(answer.line)
			for station: String in QuietHouse.CELLS:
				said.append(QuietCase.page(farm, station, 0).said)
			for row: String in QuietCase.SPOTS:
				if not sent[row] and _has_number(said, str(QuietCase.reading(row))):
					return "The reading at %s was told before anybody took it." % row
			for secret: String in secrets:
				var known: bool = secrets[secret] in play.slice(0, index + 1) and (secrets[secret] != "ask" or int(sent.asks) == 2)
				if not known and (_has_number(said, secret) or sent.values().any(func(value: Variant) -> bool: return value is int and str(value) == secret)):
					return "After %s a guest was told %s." % [play[index], secret]
		if farm.quiet_stage != "alarm_set" or not _has_number(said, "5000") or not _has_number(said, "16000"):
			return "The guest should have finished it, and this test should see the numbers come out."
		farm.quiet_state = {}
		walkers.enter_area(HOST, QuietHouse.ID)
		FarmCommands.guest = true
		var direct: Array = [farm.quiet_step("look"), farm.quiet_answer("dead", 200)]
		FarmCommands.guest = false
		return "" if direct.all(func(answer: Dictionary) -> bool: return not answer.ok and answer.line == QuietCase.line("not_host")) else "A guest's own copy decides nothing: %s" % [direct]
	)


## True when one of `lines` says `number` as a whole number, however its digits are spaced.
func _has_number(lines: Array[String], number: String) -> bool:
	var digits := RegEx.create_from_string("\\d(?:[\\d.]|[ \\x{00a0}\\x{202f}\\x{2009}](?=\\d{3}))*")
	for text: String in lines:
		for found: RegExMatch in digits.search_all(text):
			var bare: String = found.get_string()
			for space: String in [" ", "\u00a0", "\u202f", "\u2009"]:
				bare = bare.replace(space, "")
			if bare.trim_suffix(".") == number:
				return true
	return false


func test_the_commands_refuse_bad_arguments() -> String:
	return _first._with_farm(func(_farm: Node, _walkers: Node) -> String:
		for case: Array in [[&"quiet_step", []], [&"quiet_step", ["look"]], [&"quiet_step", [3, 0]], [&"quiet_step", ["look", 0, "player_1"]], [&"quiet_step", ["look", 0.5]],
				[&"quiet_answer", ["dead", 200]], [&"quiet_answer", ["dead", 200.0, 3]], [&"quiet_answer", ["dead", 200, 3, "player_1"]], [&"quiet_answer", [&"dead", "200", 3]]]:
			if _first._commands.problem(case[0], case[1]) == "":
				return "%s took %s." % case
		return ""
	)


# --- The words ----------------------------------------------------------------

## Every key the code asks for has its line, with a gap for each number it is given.
func test_every_line_is_there() -> String:
	var gaps: Dictionary = { "map_label": 0, "verb": 0, "not_yet": 0, "not_host": 0, "players_only": 0, "on_foot": 0, "too_far": 0, "not_inside": 0, "moved_on": 0, "bad_job": 0,
		"look_first": 0, "post_first": 0, "early": 0, "board_head": 0, "board_head_real": 0, "board_post": 0, "board_post_real": 1, "board_post_given": 1, "philippa_letters": 1, "post_counted": 3, "did_look": 0, "did_meet": 0, "did_eat": 0,
		"did_count": 1, "did_ask_once": 0, "did_ask_twice": 1, "did_watch": 0, "did_source": 2, "did_last": 0, "dead_good": 3, "dead_short": 1, "dead_long": 1, "dead_wild": 0,
		"most_good": 2, "most_seen": 1, "most_low": 0, "most_high": 0, "alarm_good": 1, "alarm_never": 0, "alarm_late": 3, "alarm_early": 1, "ui_ask_again": 0, "ui_close": 0, "ui_bench": 0,
		"ui_row_none": 1, "ui_row": 2, "ui_row_corrected": 3, "ui_row_ratio": 1, "ui_beyond": 0, "ui_dead": 1, "ui_dead_ask": 0, "ui_dead_send": 0, "ui_most": 1, "ui_most_ask": 1,
		"ui_most_send": 0, "ui_alarm": 1, "ui_alarm_ask": 0, "ui_alarm_truth": 1, "ui_alarm_unknown": 0, "ui_alarm_send": 0, "ui_cost": 1, "ui_plot_axis": 0, "ui_plot_y": 0,
		"ui_plot_guide": 0, "ui_plot_key": 0, "sign_door": 0, "sign_door_small": 0, "sign_wall": 0, "sign_post": 0, "sign_post_small": 0, "sign_shelter": 0, "sign_places": 1, "sign_meter": 0 }
	for job: String in QuietCase.JOBS:
		if job != "enter":
			gaps["ui_job/" + job] = 0
	for station: String in QuietHouse.CELLS:
		gaps["stations/" + station] = 0
		gaps["ui_title/" + station] = 0
	for key: String in gaps:
		var text: String = QuietCase.line(key)
		if text == "" or text.count("%s") != gaps[key]:
			return "data/quiet_house.json has a bad '%s': '%s'" % [key, text]
	for who: String in QuietCase.PEOPLE + ["hush"]:
		if QuietCase.daily_line(who, 0) == QuietCase.daily_line(who, 1) or (who != "hush" and NpcFigure.NAMES.get(who, "") == ""):
			return "%s has no daily talk or no name." % who
	for quest: String in [QuietCase.QUEST, QuietCase.METER_QUEST]:
		for end: String in ["_offer", "_done"]:
			if str(DataManager.get_value(&"dialogue_dispatches", "npcs/odalys/quests/" + quest + end, "")) == "":
				return "Odalys has no %s." % (quest + end)
	return ""


## Hush sells nothing and keeps its hands off the player's own instruments, and nothing here
## gives away a later quest.
func test_the_words_keep_to_the_story() -> String:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quiet_house.json"))
	table.erase("_note")
	var words: String = JSON.stringify(table).to_lower()
	for banned: String in ["presumed in tolerance", "in tolerance", "sticker", "certainty plus", "subscribe", " cr ", "upgrade", "your meter", "your instrument", "greenhouse four", "sunsetting", "jig-3", "sora-7", "larder", "kestrel"]:
		if words.contains(banned):
			return "The words should not say '%s'." % banned
	return ""
