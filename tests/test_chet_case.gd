extends RefCounted
## Give or Take, part 1: how it opens, Chet's eye, what each number can settle, the red lever,
## saves and the secret.

const First: GDScript = preload("res://tests/test_claim_case.gd")
const SEEDS: int = 500
## Every step, in an order that works. A command and its arguments.
const STEPS: Array = [["chet_hear", []], ["chet_guess", ["can"]], ["chet_guess", ["kettle"]], ["chet_guess", ["bucket"]],
	["chet_name", ["times"]], ["chet_use", ["liters"]], ["chet_judge", ["unsure"]], ["chet_measure", []], ["chet_notch", []],
	["chet_judge", ["yes"]]]

var _first: First = First.new()


## The two quests before it are done, as a farm that has played them has it.
static func open_call(farm: Node, ids: Array = ChetCase.AFTER) -> void:
	for id: String in ids:
		farm.quest_state[id] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": 1 }
	farm.chet_quests()


## Plays the first `count` steps: "" or what was refused.
static func play(farm: Node, count: int) -> String:
	for step: Array in STEPS.slice(0, count):
		var said: Dictionary = farm.callv(step[0], step[1])
		if not said.ok:
			return "%s: %s" % [step, said.line]
	return ""


func _with_farm(body: Callable) -> String:
	return _first._with_farm(func(farm: Node, _walkers: Node) -> String: return body.call(farm))


func _reload(farm: Node) -> String:
	return farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))


## A state with the guesses of one draw, corrected.
func _corrected(hidden: Dictionary) -> Dictionary:
	var state: Dictionary = ChetCase.clean().merged({ "heard": true, "named": true, "used": true }, true)
	for thing: String in ChetCase.SIZES:
		state.guesses[thing] = ChetCase.guess_for(thing, hidden)
	return state


# --- Opening ------------------------------------------------------------------------

func test_it_opens_after_both_quests() -> String:
	return _with_farm(func(farm: Node) -> String:
		for id: String in ChetCase.AFTER:
			farm.quest_state.clear()
			open_call(farm, [id])
			if farm.chet_stage != "" or farm.quest_state.has("calibrating_chet") or farm.chet_hear().ok:
				return "%s alone should not open it." % id
		open_call(farm)
		return "" if farm.chet_stage == "ready" and farm.quest_state.has("calibrating_chet") else "Both should open it.")


func test_an_older_farm_gets_the_quest_on_load() -> String:
	return _with_farm(func(farm: Node) -> String:
		open_call(farm)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.erase("chet_state")
		saved.erase("chet_secret")
		saved.quest_state.erase("calibrating_chet")
		saved.quests_known.erase("calibrating_chet")  # a save that never knew it: only then does a load offer it
		var why: String = farm.farm_from_dict(saved)
		farm.update_quests_on_load()
		return "" if why == "" and farm.quest_state.has("calibrating_chet") and farm.chet_state == ChetCase.clean() else "It should be offered on load. " + why)


# --- The measurement ----------------------------------------------------------------

## The heart of it: his corrected eye never settles it, at either heater setting. The can
## alone doesn't either. The can and the lower notch always do.
func test_only_the_measured_number_at_the_lower_notch_settles_it() -> String:
	var drums: Dictionary = {}
	for seed_value: int in SEEDS:
		var hidden: Dictionary = ChetCase.draw_secret(seed_value)
		if ChetCase.secret_problem(hidden) != "":
			return "Draw %d is not a valid secret." % seed_value
		var state: Dictionary = _corrected(hidden)
		for thing: String in ChetCase.SIZES:
			if state.guesses[thing] <= ChetCase.size_of(thing):
				return "Draw %d: his liters always read high." % seed_value
		for low: bool in [false, true]:
			state.notch = low
			state.measured = 0.0
			if ChetCase.outlook(state).verdict != ChetCase.UNSURE:
				return "Draw %d: his eye alone should not settle it (notch %s)." % [seed_value, low]
			state.measured = snappedf(hidden.fuel, ChetCase.num("CAN_STEP"))
			drums[state.measured] = true
			var found: Dictionary = ChetCase.outlook(state)
			if found.verdict != (ChetCase.YES if low else ChetCase.UNSURE):
				return "Draw %d: the can with notch %s says %s." % [seed_value, low, found]
			if absf(state.measured - hidden.fuel) > ChetCase.num("CAN_U"):
				return "Draw %d: the can's give or take should hold the truth." % seed_value
		if hidden.fuel / ChetCase.num("USE_LOW") <= ChetCase.num("STORM_MAX"):
			return "Draw %d: the drum itself must outlast the storm." % seed_value
	return "" if drums.size() > 2 else "The drum should differ between farms: %s" % drums


## A player who checks the sum on screen gets the number on screen.
func test_the_sum_on_screen_adds_up() -> String:
	for seed_value: int in SEEDS:
		var state: Dictionary = _corrected(ChetCase.draw_secret(seed_value))
		var by_hand: float = ChetCase.fuel_guess() / ChetCase.say_factor(state).to_float()
		if ChetCase.fuel_guess() != 40.0 or not ChetCase.notebook(state)[-2].contains("(%s ± 4) L" % SP811.number(by_hand, 0)):
			return "Draw %d: %s" % [seed_value, ChetCase.notebook(state)]
	return ""


func test_wrong_answers_cost_time_and_can_be_put_right() -> String:
	return _with_farm(func(farm: Node) -> String:
		open_call(farm)
		play(farm, 4)
		for part: Array in [["chet_name", ["plus", "random"], "times"], ["chet_use", ["kilos", "both"], "liters"], ["chet_judge", ["yes", "no", "probably"], "unsure"]]:
			for wrong: String in part[1]:
				var state: Dictionary = farm.chet_state.duplicate(true)
				var before: float = GameClock.elapsed_days
				var said: Dictionary = farm.call(part[0], wrong)
				var spent: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
				if said.ok or said.line == "" or said.line.contains("%s") or absf(spent - 0.25) > 0.01 or farm.chet_state != state:
					return "%s %s: %s, %s h." % [part[0], wrong, said, spent]
			if not farm.call(part[0], part[2]).ok:
				return "The right one should do: %s" % [part]
		farm.chet_measure()
		for wrong: String in ["yes", "no", "probably"]:
			if farm.chet_judge(wrong).ok:
				return "The can alone doesn't clear the storm: %s" % wrong
		farm.chet_notch()
		for wrong: String in ["no", "probably", "unsure"]:
			if farm.chet_judge(wrong).ok or farm.chet_stage == "done":
				return "Now it can be a yes, not %s." % wrong
		return "" if farm.chet_judge("yes").ok and farm.chet_stage == "done" else "Yes should settle it.")


## The heater and the can go in either order, and neither before his eye has been judged.
func test_steps_wait_for_the_one_before() -> String:
	return _with_farm(func(farm: Node) -> String:
		open_call(farm)
		for i: int in STEPS.size() - 1:
			for later: Array in STEPS.slice(i + 1):
				if later[0] == STEPS[i][0] or (i == 7 and later[0] == "chet_notch"):
					continue
				if farm.callv(later[0], later[1]).ok:
					return "%s should wait for %s." % [later, STEPS[i]]
			farm.callv(STEPS[i][0], STEPS[i][1])
		farm.chet_state.measured = 0.0
		if farm.chet_judge("yes").ok:
			return "The notch alone is not enough."
		return "" if farm.chet_measure().ok and farm.chet_judge("yes").ok else "The notch may come first.")


func test_a_second_press_does_nothing_twice() -> String:
	return _with_farm(func(farm: Node) -> String:
		open_call(farm)
		for step: Array in STEPS:
			var said: Dictionary = farm.callv(step[0], step[1])
			var state: Dictionary = farm.chet_state.duplicate(true)
			var at: float = GameClock.elapsed_days
			var xp: float = farm.lab_xp
			var again: Dictionary = farm.callv(step[0], step[1])
			if not said.ok or not again.ok or farm.chet_state != state or GameClock.elapsed_days != at or farm.lab_xp != xp:
				return "%s twice: %s, %s" % [step, said, again]
		return "")


func test_all_the_way_with_the_quest_and_no_credits() -> String:
	return _with_farm(func(farm: Node) -> String:
		open_call(farm)
		var credits: int = farm.credits
		var xp: float = farm.lab_xp
		var why: String = play(farm, STEPS.size())
		var entry: Dictionary = farm.quest_state.calibrating_chet
		if why != "" or entry.done < 0 or entry.steps_done.size() != 6:
			return "The quest should be done: %s %s" % [why, entry]
		var book: String = "\n".join(ChetCase.notebook(farm.chet_state))
		if not book.contains("Guess: 40 L. Real: (") or not book.contains("± 0.5) L"):
			return "The guess stands beside the measurement: " + book
		return "" if farm.credits == credits and farm.lab_xp > xp else "It pays lab XP and no credits.")


# --- No hurry, and the red lever ----------------------------------------------------

func test_waiting_costs_chet_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		open_call(farm)
		for i: int in STEPS.size():
			var state: Dictionary = farm.chet_state.duplicate(true)
			var said: Dictionary = ChetCase.outlook(state)
			GameClock.elapsed_days += 40.0
			if farm.chet_state != state or ChetCase.outlook(farm.chet_state) != said:
				return "Forty days changed something before step %d." % i
			var answer: Dictionary = farm.callv(STEPS[i][0], STEPS[i][1])
			if not answer.ok:
				return "Step %d closed while nobody called: %s" % [i, answer.line]
		return "")


func test_the_lever_at_every_step_and_back() -> String:
	return _with_farm(func(farm: Node) -> String:
		open_call(farm)
		if farm.chet_lever().ok:
			return "Nobody has called him yet."
		for i: int in STEPS.size() - 1:
			farm.callv(STEPS[i][0], STEPS[i][1])
			var kept: Dictionary = farm.chet_state.duplicate(true)
			var steps_done: Array = farm.quest_state.calibrating_chet.steps_done.duplicate()
			var at: float = GameClock.elapsed_days
			if not farm.chet_lever().ok or farm.chet_stage != "home" or not farm.chet_lever().ok:
				return "The lever should work after step %d." % i
			if farm.callv(STEPS[i + 1][0], STEPS[i + 1][1]).ok or farm.quest_state.calibrating_chet.done >= 0:
				return "He is home after step %d, so nothing goes on." % i
			if _reload(farm) != "" or farm.chet_stage != "home":
				return "The lever should be saved."
			if not farm.chet_hear().ok or farm.chet_state != kept or GameClock.elapsed_days != at:
				return "It should pick up where it was after step %d." % i
			if farm.quest_state.calibrating_chet.steps_done != steps_done:
				return "The quest should keep its steps."
		return "" if farm.chet_judge("yes").ok and farm.quest_state.calibrating_chet.done >= 0 and not farm.chet_lever().ok else "It should still finish.")


func test_it_waits_when_the_night_is_too_short() -> String:
	return _with_farm(func(farm: Node) -> String:
		open_call(farm)
		farm.chet_hear()
		GameClock.elapsed_days = 7.0 - 0.001
		GameClock.morning_waits = true
		var said: Dictionary = farm.chet_guess("can")
		return "" if not said.ok and said.line == farm.NO_TIME_TONIGHT and farm.chet_state.guesses.is_empty() else "A guess can't run past 06:00.")


# --- Saves and the secret -----------------------------------------------------------

func test_save_and_load_at_every_step() -> String:
	return _with_farm(func(farm: Node) -> String:
		open_call(farm)
		for step: Array in STEPS:
			var said: Dictionary = farm.callv(step[0], step[1])
			var state: Dictionary = farm.chet_state.duplicate(true)
			var secret: Dictionary = farm.chet_secret.duplicate(true)
			var why: String = _reload(farm)
			if not said.ok or why != "" or farm.chet_state != state or farm.chet_secret != secret:
				return "%s didn't last: %s %s" % [step, said, why]
		return "" if farm.quest_state.calibrating_chet.done >= 0 else "The quest should be done.")


func test_bad_states_are_refused() -> String:
	return _with_farm(func(farm: Node) -> String:
		open_call(farm)
		play(farm, 8)
		var good: Dictionary = farm.farm_to_dict()
		if farm.farm_dict_problem(good) != "":
			return "The good one should load."
		for bad: Dictionary in [{ "heard": false }, { "heard": 1 }, { "guesses": {} }, { "guesses": [] }, { "guesses": { "can": 13.0 } },
				{ "guesses": { "can": NAN, "kettle": 2.5, "bucket": 6.5 } }, { "guesses": { "can": 19.0, "kettle": 4.0, "bucket": 10.0 } },
				{ "guesses": { "can": "13", "kettle": 2.5, "bucket": 6.5 } }, { "guesses": { "cup": 13.0, "kettle": 2.5, "bucket": 6.5 } },
				{ "named": false }, { "used": false }, { "judged": false }, { "measured": 90.0 }, { "measured": NAN }, { "measured": 31 }, { "measured": -1.0 },
				{ "notch": 1 }, { "lever": "up" }, { "done": 3 }, { "by": "host" }, { "done": 3, "by": "host" }, { "done": -2 }, { "extra": 1 }]:
			var saved: Dictionary = good.duplicate(true)
			saved.chet_state.merge(bad, true)
			if farm.farm_dict_problem(saved) == "":
				return "Should be refused: %s" % bad
		for bad: Variant in [[], { "bias": 1.3 }, { "bias": 2.0, "spread": { "can": 0.0, "kettle": 0.0, "bucket": 0.0 }, "fuel": 31.0 },
				{ "bias": 1.3, "spread": { "can": 0.5, "kettle": 0.0, "bucket": 0.0 }, "fuel": 31.0 },
				{ "bias": 1.3, "spread": { "can": 0.0, "kettle": 0.0, "bucket": 0.0 }, "fuel": 3.0 }]:
			var saved: Dictionary = good.duplicate(true)
			saved.chet_secret = bad
			if farm.farm_dict_problem(saved) == "":
				return "A bad secret should be refused."
		return "")


func test_the_draw_is_salted_and_a_lost_one_is_done_again() -> String:
	return _with_farm(func(farm: Node) -> String:
		var seen: Dictionary = {}
		for i: int in 8:
			farm.chet_secret = {}
			seen[var_to_str(ChetCase.ensure_secret(farm))] = true
		if seen.size() != 8:
			return "The world seed goes to guests, so it can't be the whole draw."
		open_call(farm)
		play(farm, 3)
		farm.chet_secret = {}
		if not farm.chet_guess("bucket").ok or farm.chet_state.guesses.size() != 1:
			return "Guesses from a lost draw are asked again."
		for thing: String in ["can", "kettle"]:
			farm.chet_guess(thing)
		if not farm.chet_name("times").ok:
			return "It should go on."
		farm.chet_secret = {}
		for step: Array in STEPS.slice(5):
			if not farm.callv(step[0], step[1]).ok:
				return "Once his eye is judged, a lost draw changes nothing: %s" % [step]
		return "")


func test_a_guest_is_sent_nothing_of_the_secret() -> String:
	return _with_farm(func(farm: Node) -> String:
		open_call(farm)
		play(farm, 2)
		var first: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		farm.chet_secret = ChetCase.draw_secret(12345)
		var second: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		if first.has("chet_secret") or not first.has("chet_state") or var_to_bytes(first) != var_to_bytes(second):
			return "What a guest gets should not depend on the secret."
		for field: Array in FarmSync.SHOWN_BY.values():
			if "chet_secret" in field:
				return "No sync list names the secret."
		FarmCommands.guest = true
		farm.chet_secret = {}
		var drawn: Dictionary = ChetCase.ensure_secret(farm)
		var said: Dictionary = farm.chet_guess("kettle")
		FarmCommands.guest = false
		return "" if drawn.is_empty() and farm.chet_secret.is_empty() and not said.ok else "A guest must not draw or ask alone.")


## Every line the rules, the screen and the radio ask for by name.
func test_every_line_is_there() -> String:
	var keys: RegEx = RegEx.create_from_string("line\\(\"([a-z_/]+)\"( if .* else \"([a-z_]+)\")?\\)")
	for path: String in ["res://scripts/quest/chet_case.gd", "res://scripts/ui/chet_radio_ui.gd", "res://scripts/dome/chet_radio.gd"]:
		for found: RegExMatch in keys.search_all(FileAccess.get_file_as_string(path)):
			for key: String in [found.get_string(1), found.get_string(3)]:
				if key != "" and not key.ends_with("_") and not key.ends_with("/") and ChetCase.line(key) == "":
					return "%s asks for '%s'." % [path, key]
	for key: String in ChetCase.SIZES.map(func(thing: String) -> String: return "guess_" + thing) \
			+ ["hint_plus", "hint_random", "hint_kilos", "hint_both", "hint_yes", "hint_probably", "ui_times", "ui_plus", "ui_random", "ui_yes", "ui_no", "ui_probably", "ui_unsure"]:
		if ChetCase.line(key) == "":
			return "No '%s' line." % key
	for half: int in range(roundi((ChetCase.num("FUEL_MIN") - 0.25) * 2.0), roundi((ChetCase.num("FUEL_MAX") + 0.25) * 2.0) + 1):
		if ChetCase.line("words/" + SP811.number(half / 2.0, 1)) == "":
			return "No word for %s L." % (half / 2.0)
	return ""
