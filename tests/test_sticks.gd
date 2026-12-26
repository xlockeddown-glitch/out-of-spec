extends RefCounted
## Something Knocks Back (slice 420): the steps, the pages, saves, guests, the quest and the words.

const First: GDScript = preload("res://tests/test_barrel_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const QUEST: String = SticksCase.QUEST
const ALL: Array[String] = ["knock", "wipe", "meet", "read", "say_long"]
var _first: First = First.new()


func _entry(steps: Array, done: int) -> Dictionary:
	return { "accepted": GameClock.get_day_index(), "steps_done": steps, "base": {}, "shown": {}, "players": [], "done": done }


## A farm Odalys has called, with `who` on foot at the pipe.
func _called(farm: Node, walkers: Node, who: String = HOST) -> void:
	farm.sticks_state = {}
	farm.quest_state[QUEST] = _entry([], -1)
	_at_hatch(walkers, who)


func _at_hatch(walkers: Node, who: String) -> void:
	walkers.leave_area(who)
	walkers.stand(who, Vector3(SticksCase.HATCH_AT.x, 0, SticksCase.HATCH_AT.y))


func _down(walkers: Node, who: String = HOST) -> void:
	walkers.enter_area(who, BShift.ID)


## Does `jobs` in order as the host, down the ladder after the knock.
func _do(farm: Node, walkers: Node, jobs: Array) -> String:
	for job: String in jobs:
		var answer: Dictionary = farm.sticks_step(job)
		if not answer.ok or answer.line == "":
			return "%s was refused: %s" % [job, answer]
		if job == "knock":
			_down(walkers)
	return ""


# --- The steps ----------------------------------------------------------------

func test_every_greeting_leads_on() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var day: int = GameClock.get_day_index()
		for greeting: String in SticksCase.GREETINGS:
			_called(farm, walkers)
			var why: String = _do(farm, walkers, ["knock", "wipe", "meet", "read", "say_" + greeting])
			if why == "":
				why = SticksCase.problem(farm.sticks_state)
			if why != "":
				return "%s: %s" % [greeting, why]
			if farm.sticks_stage != "greeted" or farm.quest_state[QUEST].done < 0 or farm.sticks_state.said != greeting:
				return "'%s' should finish the quest: %s" % [greeting, farm.sticks_state]
			var today: Dictionary = SticksCase.page(farm, "wendell", day)
			if today.said != SticksCase.lines("scene/" + greeting) or not today.jobs.is_empty() or not str(today.said).contains("Form 12"):
				return "'%s' should have its own scene, with the form in it." % greeting
			if SticksCase.page(farm, "wendell", day + 1).said != SticksCase.daily_line("wendell", day + 1):
				return "The next day Wendell should just talk."
			for other: String in SticksCase.GREETINGS:
				if farm.sticks_step("say_" + other).ok:
					return "You only say a first thing once."
		return ""
	)


func test_steps_out_of_turn_get_a_friendly_line_and_change_nothing() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		farm.quest_state.erase(QUEST)
		_at_hatch(walkers, HOST)
		if farm.sticks_stage != "" or farm.sticks_step("knock").line != SticksCase.line("not_yet"):
			return "Nothing knocks before Odalys calls."
		_called(farm, walkers)
		var days: float = GameClock.elapsed_days
		for case: Array in [["enter", "knock_first"], ["wipe", "not_inside"], ["sing", "bad_job"]]:
			var answer: Dictionary = farm.sticks_step(case[0])
			if answer.ok or answer.line != SticksCase.line(case[1]) or not farm.sticks_state.is_empty():
				return "%s should answer '%s': %s" % [case[0], case[1], answer]
		walkers.stand(HOST, Vector3.ZERO)
		if farm.sticks_step("knock").line != SticksCase.line("too_far"):
			return "The pipe is out of reach from the farm."
		walkers.out.erase(HOST)
		if farm.sticks_step("knock").line != SticksCase.line("on_foot"):
			return "Knocking is done on foot."
		_down(walkers)
		if farm.sticks_step("wipe").line != SticksCase.line("knock_first"):
			return "Nobody can be useful below before the hatch opens."
		_at_hatch(walkers, HOST)
		# What each step answers to every other job, after 0, 1, 2 ... steps.
		var order: Array[String] = ["wipe", "meet", "read", "say_who"]
		var early: Dictionary = { "meet": "boots_first", "read": "meet_first", "say_who": "" }
		var why: String = _do(farm, walkers, ["knock"])
		for done: int in order.size():
			for job: String in order:
				var index: int = order.find(job)
				if index == done or why != "":
					continue
				var before: Dictionary = farm.sticks_state.duplicate(true)
				var answer: Dictionary = farm.sticks_step(job)
				var key: String = "moved_on" if index < done else str(early[job])
				if job == "say_who" and index > done:
					key = "read_first" if done >= 2 else "meet_first"
				if answer.ok or answer.line != SticksCase.line(key) or farm.sticks_state != before:
					why = "%s after %d steps should answer '%s': %s" % [job, done, key, answer]
			if why == "":
				why = _do(farm, walkers, [order[done]])
		if why == "" and GameClock.elapsed_days != days:
			why = "None of this takes any time."
		for who: String in [farm.MANAGER_ID, "player_9"]:
			walkers.enter_area(who, BShift.ID)
			if why == "" and farm.sticks_step("wipe", 5, who).line != SticksCase.line("players_only"):
				why = "%s is no player here." % who
		return why
	)


# --- What each spot says ------------------------------------------------------

## At every stage each station has something to say, and the way on is always offered somewhere.
func test_no_stage_is_a_dead_end() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_called(farm, walkers)
		var day: int = GameClock.get_day_index()
		for done: int in ALL.size() + 1:
			var offered: Array[String] = []
			for station: String in BShift.CELLS.keys() + ["hatch"]:
				var page: Dictionary = SticksCase.page(farm, station, day)
				if ("log" in page.jobs) != (station == "book" and done == ALL.size()):
					return "The daily reading belongs in the book after the greeting."
				offered.append_array(page.jobs)
				var said: String = page.said
				if said == "" and station == "book" and not SticksCase.log_pages().is_empty():
					continue  # The open log.
				if (said == "" and done > 0) or said.contains("%s") or said.contains("PLACEHOLDER"):
					return "After %d steps the %s says '%s'." % [done, station, said]
			if done < ALL.size():
				if ALL[done] not in offered:
					return "After %d steps nobody offers '%s': %s" % [done, ALL[done], offered]
				var why: String = _do(farm, walkers, [ALL[done]])
				if why != "":
					return why
			elif offered != ["log", "enter"]:
				return "Expected the daily reading and the ladder: %s" % [offered]
		return ""
	)


# --- The quest ----------------------------------------------------------------

func test_the_call_waits_for_the_beacon_run_and_pays_once() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var def: Dictionary = _def()
		if def.gates.size() != 3 or def.gates.quest_done != "beacon_run" or int(def.gates.lab_level) != 12 or def.gates.band != "Trusted":
			return "The gates changed: %s" % [def.gates]
		farm.update_quests_on_load()
		if farm.quest_state.has(QUEST):
			return "A new farm shouldn't get the call."
		_called(farm, walkers)
		if farm.sticks_stage != "called":
			return "After the call something knocks."
		var credits: int = farm.credits
		var xp: int = farm.lab_xp
		var ticks: Array = []
		for job: String in ALL:
			var why: String = _do(farm, walkers, [job])
			if why != "":
				return why
			ticks.append((farm.quest_state[QUEST].steps_done as Array).size())
		if ticks != [1, 1, 2, 2, 3]:
			return "The steps tick off in order: %s" % [ticks]
		if farm.quest_state[QUEST].done < 0 or farm.credits != credits or farm.lab_xp != xp + 60:
			return "It pays 0 CR and 60 lab XP, not %d CR and %d XP." % [farm.credits - credits, farm.lab_xp - xp]
		farm.claim_quests()
		farm.update_quests_on_load()
		return "" if farm.credits == credits and farm.lab_xp == xp + 60 else "It should pay once."
	)


func _def() -> Dictionary:
	for def: Dictionary in DataManager.get_value(&"quests", "quests", []):
		if def.id == QUEST:
			return def
	return {}


# --- Saves and guests ---------------------------------------------------------

func test_saves_keep_b_shift_and_refuse_nonsense() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_called(farm, walkers)
		for done: int in ALL.size():
			var why: String = _do(farm, walkers, [ALL[done]])
			var half: Dictionary = farm.sticks_state.duplicate(true)
			var stage: String = farm.sticks_stage
			if why == "":
				why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			if why != "" or farm.sticks_state != half or farm.sticks_stage != stage:
				return "After %s the state should come back: %s %s" % [ALL[done], why, farm.sticks_state]
			_down(walkers)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var state: Dictionary = farm.sticks_state.duplicate(true)
		for bad: Variant in [4, { "step": 1 }, state.merged({ "step": 0 }, true), state.merged({ "step": 1.5 }, true), state.merged({ "extra": 1 }),
				state.merged({ "boots": false }, true), state.merged({ "met": false }, true), state.merged({ "read": false }, true),
				state.merged({ "read": 1 }, true), state.merged({ "said": "boo" }, true), state.merged({ "said": "" }, true), state.merged({ "said": 3 }, true),
				state.merged({ "day": -1 }, true), state.merged({ "day": -2 }, true), state.merged({ "day": NAN }, true)]:
			var data: Dictionary = saved.duplicate(true)
			data["sticks_state"] = bad
			if farm.farm_from_dict(data) == "":
				return "Loaded a bad state: %s" % [bad]
		var old: Dictionary = saved.duplicate(true)
		if not old.erase("sticks_state"):
			return "A save should hold B Shift."
		old.quest_state.erase(QUEST)
		old.quests_known.erase(QUEST)
		var why: String = farm.farm_from_dict(old)
		return "" if why == "" and farm.sticks_state.is_empty() and farm.sticks_stage == "" else "A save from before B Shift should load: " + why
	)


func test_a_guest_does_every_step() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var who: String = "player_2"
		CoopSession.players.assign([HOST, who])
		_called(farm, walkers, who)
		var step: int = 0
		if &"sticks_step" not in CoopWalkers.ON_FOOT:
			return "The steps are done on foot."
		for job: String in ALL:
			var args: Array = [job, step]
			if not CoopSession.plain_arguments(args) or _first._commands.problem(&"sticks_step", args) != "":
				return "A guest can't ask for %s." % job
			if _first._commands.execute(who, &"sticks_step", [job, -1]).ok:
				return "A guest can't skip the screen check: %s" % job
			var answer: Dictionary = _first._commands.execute(who, &"sticks_step", args)
			if not answer.ok or not CoopSession.is_plain([answer]) or answer.keys() != ["ok", "line", "step", "sound"] or answer.step != step + 1:
				return "Bad reply to %s: %s" % [job, answer]
			if not SticksUI.SOUNDS.has(answer.sound):
				return "%s has no sound '%s'." % [job, answer.sound]
			if _first._commands.execute(who, &"sticks_step", args).ok or farm.sticks_state.step != step + 1:
				return "A double send should do nothing twice: %s" % job
			step = answer.step
			var got: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync")
			if got.has("problem"):
				return got.problem
			if got.data.farm.sticks_state != farm.sticks_state:
				return "A guest should get the state as it is."
			if job == "knock":
				_down(walkers, who)
		if farm.sticks_stage != "greeted":
			return "The guest should have finished it."
		farm.sticks_state = {}
		_at_hatch(walkers, HOST)
		FarmCommands.guest = true
		var direct: Dictionary = farm.sticks_step("knock")
		FarmCommands.guest = false
		return "" if not direct.ok and direct.line == SticksCase.line("not_host") else "A guest's own copy decides nothing: %s" % direct
	)


# --- The words ----------------------------------------------------------------

func test_every_line_is_there() -> String:
	var missing: Array[String] = []
	for key: String in ["map_label", "map_label_open", "verb_called", "verb_open", "not_yet", "not_host", "players_only", "on_foot", "too_far", "not_inside", "moved_on",
			"bad_job", "knock_first", "boots_first", "meet_first", "read_first", "did_knock", "did_wipe", "did_meet", "did_read", "did_say", "ui_prev", "ui_next",
			"ui_page", "ui_close", "sign_wall", "sign_wall_small", "sign_boots", "sign_relief", "sign_urn", "sign_juniper", "sign_hatch", "log_year"]:
		if SticksCase.line(key) == "":
			missing.append(key)
	for job: String in SticksCase.JOBS:
		if SticksCase.line("ui_job/" + job) == "":
			missing.append("ui_job/" + job)
	for station: String in BShift.CELLS:
		if SticksCase.line("stations/" + station) == "" or SticksCase.line("ui_title/" + station) == "":
			missing.append(station)
	for who: String in SticksCase.PEOPLE:
		if SticksCase.daily_line(who, 0) == SticksCase.daily_line(who, 1) or NpcFigure.NAMES.get(who, "") == "":
			missing.append(who)
	if not missing.is_empty():
		return "data/sticks.json is missing %s." % [missing]
	var names: Array = DataManager.get_value(SticksCase.TABLE, "locker_names", [])
	var listed: String = SticksCase.lines("lockers").to_upper()
	if names.size() != int(SticksCase.num("CREW")) or names.any(func(called: String) -> bool: return not listed.contains(called)):
		return "Fourteen lockers, and the panel should read out the same names: %s" % [names]
	# By hand: 14 people x 26 years x 52 weeks.
	if SticksCase.card_count() != 18928.0 or not SticksCase.page(GameState, "cards", 0).said.contains(SP811.number(18928, 0)):
		return "The wall should hold 18928 cards."
	var years: Array = SticksCase.log_pages().map(func(entry: Dictionary) -> int: return int(entry.year))
	var sorted: Array = years.duplicate()
	sorted.sort()
	return "" if years == sorted and years[0] == 1 and years[-1] == int(SticksCase.num("YEARS")) else "The log should run from year 1 to now: %s" % [years]


## B Shift came later and know nothing of the first crew. Hollis is the only one the game names.
func test_the_log_names_nobody_from_the_first_crew() -> String:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sticks.json"))
	table.erase("_note")
	var words: String = JSON.stringify(table).to_lower()
	for called: String in [QUEST + "_offer", QUEST + "_done"]:
		var said: String = str(DataManager.get_value(&"dialogue_dispatches", "npcs/odalys/quests/" + called, ""))
		if said == "":
			return "Odalys has no %s." % called
		words += said.to_lower()
	for name_or_secret: String in ["hollis", "colony one", "first crew", "night shift"]:
		if words.contains(name_or_secret):
			return "The words should not say '%s'." % name_or_secret
	return ""
