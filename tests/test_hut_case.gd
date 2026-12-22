extends RefCounted
## Give or Take, part 2: the sums and their give or take against 500 draws, wrong answers, the seat,
## the red lever, saves and the secret.

const First: GDScript = preload("res://tests/test_claim_case.gd")
const SEEDS: int = 500
const TINY: float = 0.000001

var _first: First = First.new()


## Part 1 is done, and `players` (or whoever plays here) are in the dome.
static func open_hut(farm: Node, players: Array = []) -> void:
	farm.quest_state[HutCase.AFTER] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": 1 }
	for id: String in players if not players.is_empty() else [farm.local_player_id]:
		farm.player_places[id] = [ZonePresence.DOME, 0]
	farm.hut_quests()


## The turns from one angle to another.
static func turns(from: int, to: int) -> Array:
	var out: Array = []
	while from != to:
		var by: int = signi(to - from) * (5 if absi(to - from) >= 5 else 1)
		out.append(["hut_turn", [by]])
		from += by
	return out


## Every step, in an order that works, for this farm's draw. A command and its arguments.
static func steps(farm: Node) -> Array:
	var hidden: Dictionary = HutCase.ensure_secret(farm)
	var out: Array = [["hut_start", []], ["hut_scale", ["look"]], ["hut_scale", ["zero"]], ["hut_scale", ["tin"]], ["hut_scale", ["all"]]]
	for i: int in odd_tins(hidden):
		out.append(["hut_odd", [i]])
	out.append_array([["hut_sum", ["six"]], ["hut_bag", [1]], ["hut_bag", [5]], ["hut_fan", ["duct"]], ["hut_bag", [1]], ["hut_bag", [5]]])
	out.append_array(turns(hidden.start, hidden.peak - 12) + [["hut_mark", ["mark"]]])
	out.append_array(turns(hidden.peak - 12, hidden.peak + 12) + [["hut_mark", ["mark"]], ["hut_mark", ["half"]], ["hut_door", []]])
	return out


static func odd_tins(hidden: Dictionary) -> Array:
	return range(HutCase.TINS).filter(func(i: int) -> bool: return not HutCase.is_soup(hidden, i))


## Plays on until `stage`, past the steps that are done already: "" or that it never got there.
static func play_to(farm: Node, stage: String) -> String:
	for step: Array in steps(farm):
		if farm.hut_stage == stage:
			return ""
		farm.callv(step[0], step[1])
	return "" if farm.hut_stage == stage else "It never got to " + stage


func _with_farm(body: Callable) -> String:
	return _first._with_farm(func(farm: Node, _walkers: Node) -> String:
		open_hut(farm)
		return body.call(farm))


func _reload(farm: Node) -> String:
	var why: String = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
	farm.player_places[farm.local_player_id] = [ZonePresence.DOME, 0]
	return why


# --- Opening ------------------------------------------------------------------------

func test_it_opens_after_part_one() -> String:
	return _first._with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.player_places[farm.local_player_id] = [ZonePresence.DOME, 0]
		farm.hut_quests()
		if farm.hut_stage != "" or farm.hut_start().ok or farm.quest_state.has("three_shifts_as_chet"):
			return "Nothing should open before part 1 is done."
		open_hut(farm)
		return "" if farm.hut_stage == "ready" and farm.quest_state.has("three_shifts_as_chet") else "It should open after part 1.")


func test_an_older_farm_gets_the_quest_on_load() -> String:
	return _with_farm(func(farm: Node) -> String:
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.erase("hut_state")
		saved.erase("hut_secret")
		saved.quest_state.erase("three_shifts_as_chet")
		saved.quests_known.erase("three_shifts_as_chet")  # a save that never knew it: only then does a load offer it
		var why: String = farm.farm_from_dict(saved)
		farm.update_quests_on_load()
		return "" if why == "" and farm.quest_state.has("three_shifts_as_chet") and farm.hut_state == HutCase.clean() else "It should be offered on load. " + why)


# --- The sums -----------------------------------------------------------------------

func test_every_draw_is_a_good_one() -> String:
	for i: int in SEEDS:
		var hidden: Dictionary = HutCase.draw_secret(i)
		if HutCase.secret_problem(hidden) != "" or odd_tins(hidden).size() != 2:
			return "Draw %d is not valid: %s" % [i, hidden]
	return ""


## 1. The soup: the range holds the true days, and the short sums are visibly wrong.
func test_the_soup_for_every_draw() -> String:
	for i: int in SEEDS:
		var hidden: Dictionary = HutCase.draw_secret(i)
		var state: Dictionary = HutCase.clean().merged({ "begun": true, "scale": hidden.scale, "looked": true, "tin": hidden.tin, "tins": hidden.tins, "odd": odd_tins(hidden), "soup": true }, true)
		var found: Dictionary = HutCase.soup(state)
		var net: float = 0.0
		for j: int in HutCase.TINS:
			if j not in state.odd:
				net += hidden.tins[j] - hidden.tin
		if absf(net - found.kg) > 0.005 or found.days < 5.6 or found.days > 6.4:
			return "Draw %d: %s kg should be %s, %s" % [i, found.kg, net, found]
		# The worst case, from what is on the scale: every reading off by its 0.01 kg, the way that adds up.
		for zeroed: bool in [true, false]:
			state.zeroed = zeroed
			var u: float = HutCase.num("SCALE_U")
			var total: float = HutCase.soup_total(state)
			var worst: float = 0.0
			for signs: Array in [[1, 1, 1], [1, -1, 1], [1, -1, -1], [1, 1, -1]]:
				# The zero is one reading, and it comes off the total and off the tin.
				var zero: float = 0.0 if zeroed else signs[2] * u
				worst = maxf(worst, absf((total + signs[0] * u - zero) - 6.0 * (hidden.tin + signs[1] * u - zero) - HutCase.soup(state).kg))
			var said: Dictionary = HutCase.soup(state)
			if absf(worst - said.kg_u) > TINY or absf(said.kg_u - (0.07 if zeroed else 0.12)) > TINY or absf(said.days_u - said.kg_u / 0.4) > TINY:
				return "Draw %d, zeroed %s: the worst case is %s kg off, not %s." % [i, zeroed, worst, said.kg_u]
		if HutCase.pair(found.days, found.days_u)[1] != "0.30" or HutCase.pair(6.0, 0.175)[1] != "0.18":
			return "The days should say ± 0.30 with the reading taken off, and ± 0.18 zeroed."
		# The scale's own reading, forgotten, is worth more than the give or take: the sum can't be left as it is.
		if hidden.scale * 5.0 < found.kg_u * 2.0:
			return "Draw %d: the zero is too small to matter." % i
		if HutCase.soup_left(state.merged({ "air": true, "locked": true }, true)) < 3.0:
			return "Draw %d: he should have plenty left." % i
	return ""


## 2. The air: one bag never settles it, five always do, and each range holds the true flow.
func test_the_air_for_every_draw() -> String:
	var need: float = HutCase.num("AIR_NEED")
	for i: int in SEEDS:
		var hidden: Dictionary = HutCase.draw_secret(i)
		var state: Dictionary = HutCase.clean()
		for key: String in HutCase.TIMES:
			state.times[key] = HutCase.timed(hidden, key)
		var one: Dictionary = HutCase.flow(state, "one")
		if one.low >= need or one.high <= need:
			return "Draw %d: one bag should not settle it: %s" % [i, one]
		var five: Dictionary = HutCase.flow(state, "five")
		if five.high >= need or five.flow + five.u >= need:
			return "Draw %d: five bags should say it's too low: %s" % [i, five]
		var clear: Dictionary = HutCase.flow(state, "five_clear")
		if clear.low <= need or clear.flow - clear.u <= need:
			return "Draw %d: the clear duct should be plenty: %s" % [i, clear]
		for check: Array in [[one, hidden.blocked], [five, hidden.blocked], [clear, hidden.clear]]:
			if check[0].low > check[1] or check[0].high < check[1] or absf(check[0].flow - check[1]) > check[0].u:
				return "Draw %d: %s should hold %s." % [i, check[0], check[1]]
		# What the notebook says, rounded, still holds the truth, with nothing to spare it.
		for check: Array in [[five, hidden.blocked], [clear, hidden.clear]]:
			var said: Array = HutCase.flow_pair(check[0])
			if absf(float(said[0]) - check[1]) > float(said[1]) + TINY:
				return "Draw %d: (%s ± %s) should hold %s." % [i, said[0], said[1], check[1]]
	return ""


## 3. The dish: wherever the two marks agree, the middle is within the 1° it says. Every reading that
## can be marked on one side can be found on the other.
func test_the_dish_for_every_peak() -> String:
	for peak: int in range(int(HutCase.num("PEAK_MIN")), int(HutCase.num("PEAK_MAX")) + 1):
		var level: Dictionary = {}
		for at: int in range(0, 91):
			level[at] = HutCase.signal_at(at, peak)
		if range(peak - 2, peak + 3).any(func(at: int) -> bool: return level[at] != 100):
			return "The top should be flat at %d°." % peak
		for low: int in range(0, peak):
			if level[low] == 100 or level[low] < int(HutCase.num("SIGNAL_LOW")):
				continue
			var found: bool = false
			for high: int in range(peak + 1, 91):
				if level[high] == level[low]:
					found = true
					if absf((low + high) / 2.0 - peak) > HutCase.num("DISH_U"):
						return "Marks at %d° and %d° miss %d°." % [low, high, peak]
			if not found:
				return "Nothing matches %d° for a dish at %d°." % [low, peak]
	return ""


## The worst thumb there can be, either way, still lands inside what is written down. And a value and
## its give or take always have the same decimals.
func test_what_is_written_down_holds_the_worst_case() -> String:
	var thumb: float = HutCase.num("THUMB_FIVE")
	for key: String in ["five", "five_clear"]:
		var rates: Array = ["CLEAR_MIN", "CLEAR_MAX"] if key == "five_clear" else ["BLOCKED_MIN", "BLOCKED_MAX"]
		for i: int in 201:
			var rate: float = lerpf(HutCase.num(rates[0]), HutCase.num(rates[1]), i / 200.0)
			for off: float in [-thumb, thumb]:
				var state: Dictionary = HutCase.clean()
				state.times[key] = HutCase.timed({ "blocked": rate, "clear": rate, "thumb": { key: off } }, key)
				var said: Array = HutCase.flow_pair(HutCase.flow(state, key))
				if absf(float(said[0]) - rate) > float(said[1]) + TINY or _decimals(said[0]) != _decimals(said[1]):
					return "(%s ± %s) L/s should hold %s." % [said[0], said[1], rate]
	for marks: Array in [[[32, 60], [57, 60]], [[33, 60], [57, 60]]]:
		var state: Dictionary = HutCase.clean().merged({ "marks": marks }, true)
		var said: Array = HutCase.dish_pair(state)
		if _decimals(said[0]) != _decimals(said[1]) or not HutCase.dish_work(state).contains("(%s ± %s)°" % said):
			return "The dish says %s: %s" % [said, HutCase.dish_work(state)]
	return ""


static func _decimals(text: String) -> int:
	return text.get_slice(".", 1).length() if text.contains(".") else 0


func test_the_numbers_hold_together() -> String:
	if HutCase.hours_for("job") <= 0.0 or HutCase.hours_for("wrong") <= HutCase.hours_for("job"):
		return "A wrong answer should cost more than a reading."
	for text: String in [HutCase.line("dish_done"), HutCase.line("ui_note"), HutCase.line("door_done")]:
		if text == "":
			return "A line is missing."
	return ""


# --- Playing it ---------------------------------------------------------------------

func test_the_whole_quest_for_many_farms() -> String:
	for i: int in 40:
		var why: String = _with_farm(func(farm: Node) -> String:
			farm.set_world_seed(1000 + i)
			var xp: float = farm.lab_xp
			var credits: int = farm.credits
			var said: String = play_to(farm, "done")
			var entry: Dictionary = farm.quest_state.three_shifts_as_chet
			if said != "" or entry.done < 0 or entry.steps_done.size() != 5 or farm.hut_holder != "":
				return "Farm %d should finish: %s %s" % [i, said, entry]
			var book: String = "\n".join(HutCase.notebook(farm.hut_state))
			if book.count("Guess: ") != 4 or book.count("Real: (") != 4 or not book.contains(") days") or not book.contains(") L/s") or not book.contains(" ± 1.0)°"):
				return "Every line needs a guess, a number, a unit and a give or take: " + book
			if HutCase.KEEPSAKE not in QuestEngine.keepsakes_of(farm, farm.local_player_id):
				return "The notebook page is a keepsake."
			return "" if farm.credits == credits and farm.lab_xp > xp and not farm.hut_start().ok else "It pays lab XP, no credits, and is over.")
		if why != "":
			return why
	return ""


## Weighed without zeroing: the scale's own reading has to come off as well.
func test_the_scale_can_be_subtracted_instead() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.hut_start()
		farm.hut_scale("tin")
		farm.hut_scale("all")
		for i: int in odd_tins(farm.hut_secret):
			farm.hut_odd(i)
		var unseen: Dictionary = farm.hut_sum("six")
		if unseen.ok or unseen.line != HutCase.line("sum_six_unseen") or farm.hut_sum("scale").ok:
			return "Nobody has looked at the empty scale yet: %s" % unseen
		farm.hut_scale("look")
		if farm.hut_sum("six").ok or farm.hut_sum("none").ok or farm.hut_sum("one").ok or not farm.hut_sum("scale").ok:
			return "Only the full sum should do."
		var work: Array[String] = HutCase.soup_work(farm.hut_state)
		var right: String = SP811.number(HutCase.soup(farm.hut_state).kg, 2)
		return "" if work[0].contains(") = %s kg" % right) and _reload(farm) == "" else "The worked line is off: %s" % work[0])


func test_wrong_answers_cost_a_little_time_and_teach() -> String:
	return _with_farm(func(farm: Node) -> String:
		var hidden: Dictionary = HutCase.ensure_secret(farm)
		var soup_tin: int = 0
		while not HutCase.is_soup(hidden, soup_tin):
			soup_tin += 1
		var tries: Array = [["soup", [["hut_scale", ["all"]]], [["hut_odd", [soup_tin]]]],
			["air", [["hut_bag", [5]]], [["hut_fan", ["fine"]], ["hut_fan", ["up"]]]],
			["dish", turns(hidden.start, hidden.peak), [["hut_mark", ["top"]]]]]
		for shift: Array in tries:
			var why: String = play_to(farm, shift[0])
			if shift[0] == "soup":
				farm.hut_start()
			for step: Array in shift[1]:
				farm.callv(step[0], step[1])
			for step: Array in shift[2]:
				var state: Dictionary = farm.hut_state.duplicate(true)
				var before: float = GameClock.elapsed_days
				var said: Dictionary = farm.callv(step[0], step[1])
				var spent: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
				if why != "" or said.ok or said.line.length() < 40 or farm.hut_state != state or absf(spent - HutCase.hours_for("wrong")) > 0.01:
					return "%s should cost a little and teach: %s %s %s h" % [step, why, said, spent]
			# Back to where play_to expects the dish.
			for step: Array in turns(hidden.peak, hidden.start) if shift[0] == "dish" else []:
				farm.callv(step[0], step[1])
		return play_to(farm, "done"))


func test_marks_are_refused_with_a_reason() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = play_to(farm, "dish")
		var hidden: Dictionary = farm.hut_secret
		var at: int = hidden.start
		for check: Array in [[hidden.peak, "dish_mark_top"], [hidden.peak + 30, "dish_low"]]:
			for step: Array in turns(at, check[0]):
				farm.callv(step[0], step[1])
			at = check[0]
			var said: Dictionary = farm.hut_mark("mark")
			if why != "" or said.ok or said.line != HutCase.line(check[1]):
				return "%s: %s %s" % [check, why, said]
		if farm.hut_mark("half").ok:
			return "There are no marks yet."
		for step: Array in turns(at, hidden.peak + 12) + [["hut_mark", ["mark"]]]:
			farm.callv(step[0], step[1])
		if farm.hut_mark("mark").line != HutCase.line("dish_same_side"):
			return "Twice on one side is one side."
		for step: Array in turns(hidden.peak + 12, hidden.peak - 8):
			farm.callv(step[0], step[1])
		if farm.hut_mark("mark").ok or farm.hut_state.marks.size() != 1:
			return "Both sides must have dropped by the same."
		for step: Array in turns(hidden.peak - 8, hidden.peak - 12):
			farm.callv(step[0], step[1])
		if not farm.hut_mark("mark").ok or farm.hut_mark("mark").ok or not farm.hut_mark("clear").ok or not farm.hut_state.marks.is_empty():
			return "Marks can be rubbed out."
		return "" if _reload(farm) == "" else "It should load.")


func test_jobs_out_of_order_and_nonsense_are_refused() -> String:
	return _with_farm(func(farm: Node) -> String:
		if farm.hut_scale("look").ok or farm.hut_lever().ok or farm.hut_leave().ok:
			return "Nobody is on shift."
		farm.hut_start()
		for step: Array in [["hut_bag", [5]], ["hut_fan", ["duct"]], ["hut_turn", [1]], ["hut_mark", ["half"]], ["hut_door", []], ["hut_odd", [0]], ["hut_scale", ["lick"]],
				["hut_scale", ["zero"]], ["hut_sum", ["six"]], ["hut_sum", [""]], ["hut_odd", [-1]], ["hut_odd", [8]]]:
			var state: Dictionary = farm.hut_state.duplicate(true)
			if farm.callv(step[0], step[1]).ok or farm.hut_state != state:
				return "%s should be refused." % [step]
		var why: String = play_to(farm, "air")
		if why != "" or farm.hut_bag(2).ok or farm.hut_bag(0).ok or farm.hut_fan("duct").ok:
			return "One bag or five, and five before the duct. " + why
		why = play_to_dish(farm)
		return why if why != "" else "" if not farm.hut_turn(2).ok and not farm.hut_turn(90).ok and not farm.hut_mark("x").ok else "Only the crank's steps.")


static func play_to_dish(farm: Node) -> String:
	for step: Array in [["hut_bag", [5]], ["hut_fan", ["duct"]], ["hut_bag", [5]]]:
		farm.callv(step[0], step[1])
	return "" if farm.hut_stage == "dish" else "It should be the dish."


func test_it_waits_when_the_night_is_too_short() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.hut_start()
		GameClock.elapsed_days = 7.0 - 0.001
		GameClock.morning_waits = true
		var said: Dictionary = farm.hut_scale("all")
		return "" if not said.ok and said.line == farm.NO_TIME_TONIGHT and farm.hut_state.tins.is_empty() and farm.hut_leave().ok else "A job can't run past 06:00.")


# --- The seat and the red lever -----------------------------------------------------

func test_the_lever_and_leaving_work_at_every_step() -> String:
	return _with_farm(func(farm: Node) -> String:
		for step: Array in steps(farm):
			if step[0] == "hut_door":
				break
			farm.callv(step[0], step[1])
			var kept: Dictionary = farm.hut_state.duplicate(true)
			var done: Array = farm.quest_state.three_shifts_as_chet.steps_done.duplicate()
			if not farm.hut_lever().ok or farm.hut_holder != "" or not farm.hut_state.home or farm.hut_scale("look").ok:
				return "The lever should work after %s." % [step]
			if _reload(farm) != "" or not farm.hut_state.home:
				return "The lever should be saved."
			if not farm.hut_start().ok or farm.hut_state != kept or farm.quest_state.three_shifts_as_chet.steps_done != done:
				return "It should pick up where it was after %s." % [step]
			if not farm.hut_leave().ok or farm.hut_holder != "" or farm.hut_state != kept or not farm.hut_start().ok:
				return "Leaving keeps everything after %s." % [step]
		return "" if farm.hut_door().ok and farm.hut_stage == "done" and not farm.hut_lever().ok else "It should still finish.")


func test_waiting_costs_chet_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		for step: Array in steps(farm):
			var state: Dictionary = farm.hut_state.duplicate(true)
			GameClock.elapsed_days += 40.0
			if farm.hut_state != state or not farm.callv(step[0], step[1]).ok:
				return "Forty days closed %s." % [step]
		return "")


func test_the_seat_never_locks() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.hut_start()
		if _reload(farm) != "" or farm.hut_holder != "":
			return "A load should free the seat."
		if farm.farm_to_dict().has("hut_holder"):
			return "Who is on shift is never saved."
		farm.hut_holder = "gone"
		if not farm.hut_start().ok or farm.hut_holder != farm.local_player_id:
			return "A player who isn't here can't hold it."
		farm._set_place(farm.local_player_id, ZonePresence.FARM, 0)
		if farm.hut_holder != "" or farm.hut_start().ok:
			return "Leaving the dome frees it."
		farm._set_place(farm.local_player_id, ZonePresence.DOME, 0)
		farm.hut_start()
		farm._on_day_started(8)
		return "" if farm.hut_holder == "" and farm.hut_start().ok else "A new day frees it.")


# --- Saves and the secret -----------------------------------------------------------

func test_save_and_load_at_every_step() -> String:
	return _with_farm(func(farm: Node) -> String:
		for step: Array in steps(farm):
			if farm.hut_holder == "":
				farm.hut_start()
			var said: Dictionary = farm.callv(step[0], step[1])
			var state: Dictionary = farm.hut_state.duplicate(true)
			var secret: Dictionary = farm.hut_secret.duplicate(true)
			var why: String = _reload(farm)
			if not said.ok or why != "" or farm.hut_state != state or farm.hut_secret != secret:
				return "%s didn't last: %s %s" % [step, said, why]
		return "" if farm.quest_state.three_shifts_as_chet.done >= 0 else "The quest should be done.")


func test_a_lost_secret_never_locks_it() -> String:
	return _with_farm(func(farm: Node) -> String:
		for stage: String in ["soup", "air", "dish", "door"]:
			if stage == "soup":
				farm.hut_start()
				farm.hut_scale("all")
			else:
				for step: Array in steps(farm):
					if farm.hut_stage == stage:
						break
					farm.callv(step[0], step[1])
				if stage == "air":
					farm.hut_bag(5)
			farm.hut_secret = {}
			farm.hut_start()
			if farm.hut_stage != stage or HutCase.problem(farm.hut_state) != "":
				return "It should start the %s again: %s" % [stage, farm.hut_state]
		return play_to(farm, "done"))


func test_bad_states_are_refused() -> String:
	return _with_farm(func(farm: Node) -> String:
		play_to(farm, "door")
		var good: Dictionary = farm.farm_to_dict()
		if farm.farm_dict_problem(good) != "":
			return "The good one should load."
		for bad: Dictionary in [{ "begun": false }, { "begun": 1 }, { "home": "no" }, { "scale": -1.0 }, { "scale": NAN }, { "scale": 9.0 }, { "looked": false },
				{ "tin": -1.0 }, { "tin": 1 }, { "tins": [] }, { "tins": [0.5] }, { "tins": [1, 2, 3, 4, 5, 6, 7, 8] }, { "odd": [] }, { "odd": [0, 0] }, { "odd": [0, 9] },
				{ "soup": false }, { "times": {} }, { "times": { "five": NAN } }, { "times": { "ten": 4.0 } }, { "times": [] }, { "duct": false }, { "air": false },
				{ "dish": -1 }, { "dish": 91 }, { "signal": 52 }, { "signal": 101 }, { "marks": [] }, { "marks": [[30, 70]] }, { "marks": [[30, 70], [50, 60]] },
				{ "marks": [[30, 70], [30, 70]] }, { "marks": [30, 50] }, { "locked": 1 }, { "done": 3 }, { "by": "host" }, { "done": -2 }, { "done": 3, "by": "host", "home": true }, { "extra": 1 }]:
			var saved: Dictionary = good.duplicate(true)
			saved.hut_state.merge(bad, true)
			if farm.farm_dict_problem(saved) == "":
				return "%s should be refused." % bad
		for bad: Dictionary in [{ "scale": 0.0 }, { "tins": [] }, { "blocked": INF }, { "clear": 1.0 }, { "thumb": {} }, { "peak": 80 }, { "peak": 40.0 }, { "start": 0 }, { "extra": 1 }]:
			var saved: Dictionary = good.duplicate(true)
			saved.hut_secret.merge(bad, true)
			if farm.farm_dict_problem(saved) == "":
				return "Secret %s should be refused." % bad
		return "")


func test_the_secret_stays_with_the_host() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.hut_start()
		var sent: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		if not farm.farm_to_dict().has("hut_secret") or farm.hut_secret.is_empty():
			return "The host should save it."
		return "" if not sent.has("hut_secret") and sent.hut_holder == farm.hut_holder else "A guest should never get it.")
