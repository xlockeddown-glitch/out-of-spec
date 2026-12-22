extends RefCounted
## The Wall Says 53 and How Many Can Stay (slice 417): the sums, the rules, saves, guests
## and the two quests.

const First: GDScript = preload("res://tests/test_barrel_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const QUEST: String = RingCase.QUEST
const STAY: String = RingCase.STAY_QUEST
const LANDED: Dictionary = { "step": 9, "reads": ["shelter", "zero", "span", "here", "card"], "air": 3990, "why": true, "day": 7 }
## Every press from the call to the end, and the stage each leads to.
const PLAY: Array[Array] = [[["answer"], "ring_read"], [["swap"], "swapped"], [["sort", "room_unit", 0, 0], "sorted"], [["span"], "wall_wrong"],
	[["days", "", 100, 4], "days_given"], [["scrub", "", 180, 0], "scrubber_known"], [["places", "", 170, 0], "places_known"], [["tell"], "told"]]
var _first: First = First.new()


func _entry(steps: Array, done: int) -> Dictionary:
	return { "accepted": GameClock.get_day_index(), "steps_done": steps, "base": {}, "shown": {}, "players": [], "done": done }


## A landed camp the ring has called, with `who` at the radio, played up to `stage`.
func _called(farm: Node, walkers: Node, stage: String = "called", who: String = HOST) -> String:
	farm.groundfall_state = LANDED.duplicate(true)
	farm.quest_state[QUEST] = _entry([], -1)
	walkers.stand(who, Vector3(RingCase.RADIO_AT.x, 0, RingCase.RADIO_AT.y))
	for press: Array in PLAY:
		if farm.ring_stage == stage:
			return ""
		var answer: Dictionary = _do(farm, press[0])
		if not answer.ok:
			return "%s was refused: %s" % [press[0], answer.line]
	return "" if farm.ring_stage == stage else "Never reached %s." % stage


func _do(farm: Node, job: Array) -> Dictionary:
	return farm.ring_step(job[0]) if job.size() == 1 else farm.callv("ring_answer", job)


# --- The sums -----------------------------------------------------------------

func test_swapping_is_the_only_request_that_tells_room_from_monitor() -> String:
	var helps: Array = RingCase.ASKS.filter(func(ask: String) -> bool: return RingCase.separates(RingCase.cells_after(ask)))
	if helps != ["swap"]:
		return "Only the swap should separate them, not %s." % [helps]
	# By hand: two readings fit any split of the 500 between room and monitor. Four don't.
	var wall_hall: float = RingCase.shown_ppm("hall", "wall")
	var carry_green: float = RingCase.shown_ppm("green", "portable")
	if wall_hall != 4700.0 or carry_green != 5200.0:
		return "Quade reads out 4700 and 5200, not %s and %s." % [wall_hall, carry_green]
	for unit: String in RingCase.UNITS:
		if RingCase.shown_ppm("hall", unit) - RingCase.shown_ppm("green", unit) != 1300.0:
			return "One monitor in both rooms gives the rooms: 1300 apart."
	for room: String in RingCase.ROOMS + ["span"]:
		if RingCase.shown_ppm(room, "portable") - RingCase.shown_ppm(room, "wall") != 1800.0:
			return "Two monitors in one place give the monitors: 1800 apart."
	return "" if RingCase.shown_ppm("span", "portable") == 2000.0 else "The portable should agree with the 2000 bottle."


func test_the_line_gives_35_days_and_the_wall_would_have_said_53() -> String:
	var log_read: Array[float] = RingCase.log_ppm()
	if log_read.size() != 20 or log_read[-1] != RingCase.shown_ppm("hall", "wall"):
		return "Twenty days of the wall unit's own log, ending on today's reading."
	var best: Dictionary = RingCase.fit()
	if absf(best.slope - 100.0) > 1.0 or absf(best.doubt - 10.0) > 1.0:
		return "The log should climb 100 ± 10 a day: %s" % best
	if roundi(RingCase.days_at(best.slope)) != 35 or roundi(RingCase.days_doubt()) != 4:
		return "From 6500 to 10 000 is 35 ± 4 days, not %s ± %s." % [RingCase.days_at(best.slope), RingCase.days_doubt()]
	return "" if floori((10000.0 - 4700.0) / 100.0) == 53 else "The wall's own sum should give 53."


func test_the_plot_and_the_people_agree_within_ten_percent() -> String:
	if absf(RingCase.scrub_kg() - 180.0) > 1e-6 or RingCase.breath_kg() != 240.0:
		return "36 000 m³ × (8.2 − 3.2) g/m³ is 180 kg, and 240 people breathe out 240 kg."
	# By hand: 60 kg a day into 475 000 m³ at 70 kPa and 20 °C, where pure CO2 weighs 1.264 kg/m³.
	var by_hand: float = 60.0 / (475000.0 * 1.264) * 1e6
	var climb: float = RingCase.climb_ppm(RingCase.breath_kg() - RingCase.scrub_kg())
	if absf(climb / by_hand - 1.0) > 0.01:
		return "60 kg a day should add %s, not %s." % [by_hand, climb]
	if absf(climb / RingCase.fit().slope - 1.0) > 0.1:
		return "The two ways should agree within 10 %%: %s and %s." % [climb, RingCase.fit().slope]
	return "" if RingCase.safe_places() == 170 else "The low end is 170 places, not %d." % RingCase.safe_places()


# --- The rules ----------------------------------------------------------------

func test_wrong_answers_cost_an_hour_and_give_a_hint_and_never_a_dead_end() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var line: Callable = RingCase.line
		for part: Array in [
				["swapped", [["sort", "room_room", 0, 0, line.call("sort_room_room") % "1800"], ["sort", "unit_unit", 0, 0, line.call("sort_unit_unit") % "1300"], ["sort", "unit_room", 0, 0, line.call("sort_unit_room")]]],
				["wall_wrong", [["days", "", 60, 4, line.call("slope_low")], ["days", "", 150, 4, line.call("slope_high")], ["days", "", 100, 0, line.call("doubt_narrow")],
					["days", "", 100, 3, line.call("doubt_narrow")], ["days", "", 100, 7, line.call("doubt_wide")]]],
				["days_given", [["scrub", "", 295, 0, line.call("scrub_in")], ["scrub", "", 115, 0, line.call("scrub_out")], ["scrub", "", 180000, 0, line.call("scrub_grams")], ["scrub", "", 0, 0, line.call("scrub_sum")]]],
				["scrubber_known", [["places", "", 240, 0, line.call("places_most")], ["places", "", 190, 0, line.call("places_best")], ["places", "", 180, 0, line.call("places_middle")],
					["places", "", 171, 0, line.call("places_middle")], ["places", "", 160, 0, line.call("places_few") % "10"]]]]:
			var why: String = _called(farm, walkers, part[0])
			if why != "":
				return why
			for case: Array in part[1]:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
				var before: float = GameClock.elapsed_days
				var held: Dictionary = farm.groundfall_state.ring.duplicate()
				var answer: Dictionary = farm.ring_answer(case[0], case[1], case[2], case[3])
				var spent_h: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
				if answer.ok or answer.line != case[4] or case[4] == "" or answer.get("sound") != "bad":
					return "%s should give its own hint: %s" % [case, answer]
				held.step += 1
				if absf(spent_h - 1.0) > 1e-4 or farm.groundfall_state.ring != held:
					return "A wrong answer costs 1 h and only moves the card's step on, not %s h." % spent_h
			why = _finish(farm)
			if why != "":
				return why
		return ""
	)


func _finish(farm: Node) -> String:
	for press: Array in PLAY:
		if farm.ring_stage != "told":
			var from: int = PLAY.find_custom(func(row: Array) -> bool: return row[1] == farm.ring_stage)
			if not _do(farm, PLAY[from + 1][0]).ok:
				return "Stuck at %s." % farm.ring_stage
	return "" if farm.ring_stage == "told" else "It should still finish."


func test_the_useless_requests_are_free_and_change_nothing() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var why: String = _called(farm, walkers, "ring_read")
		var before: Dictionary = farm.groundfall_state.duplicate(true)
		var now: float = GameClock.elapsed_days
		for ask: String in ["again", "photo", "again"]:
			var answer: Dictionary = farm.ring_step(ask)
			if why == "" and (not answer.ok or answer.line == "" or answer.line.contains("%s")):
				why = "%s should get a reply: %s" % [ask, answer]
		if why == "" and (farm.groundfall_state != before or GameClock.elapsed_days != now):
			why = "Asking for those changes nothing and costs nothing."
		return why
	)


func test_steps_out_of_order_and_nonsense_are_refused_for_free() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		for at: int in PLAY.size() + 1:
			var why: String = _called(farm, walkers, "called" if at == 0 else PLAY[at - 1][1])
			if why != "":
				return why
			var before: Dictionary = farm.groundfall_state.duplicate(true)
			var now: float = GameClock.elapsed_days
			for other: int in PLAY.size():
				if other != at and _do(farm, PLAY[other][0]).ok:
					return "%s shouldn't work at '%s'." % [PLAY[other][0], farm.ring_stage]
			for bad: Array in [["lunch"], ["vote", "", 1, 1], ["sort", "both", 0, 0], ["sort", "", 0, 0], ["days", "room_unit", 100, 4], ["days", "", -100, 4], ["days", "", 100, -4], ["scrub", "", 2000000, 0]]:
				if _do(farm, bad).ok:
					return "%s should be refused." % [bad]
			if farm.groundfall_state != before or GameClock.elapsed_days != now:
				return "A refused press changes nothing and is free, at '%s'." % farm.ring_stage
		return ""
	)


func test_only_a_player_on_foot_at_the_radio_can_do_it() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var why: String = _called(farm, walkers)
		walkers.stand(HOST, Vector3(RingCase.RADIO_AT.x + 30.0, 0, RingCase.RADIO_AT.y))
		if why == "" and farm.ring_step("answer").line != RingCase.line("too_far"):
			why = "Thirty meters is too far."
		walkers.stand(HOST, Vector3(RingCase.RADIO_AT.x, 0, RingCase.RADIO_AT.y))
		if why == "" and farm.ring_step("answer", -1, farm.MANAGER_ID).line != RingCase.line("players_only"):
			why = "The farm manager doesn't take the ring's calls."
		farm.groundfall_state = {}
		if why == "" and (farm.ring_stage != "" or farm.ring_step("answer").line != RingCase.line("not_yet")):
			why = "No camp, no radio."
		return why
	)


# --- The quests ---------------------------------------------------------------

func test_the_ring_calls_after_bad_air_and_both_quests_end_for_no_credits() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		farm.groundfall_state = LANDED.duplicate(true)
		farm.claim_quests()
		if farm.quest_state.has(QUEST) or farm.ring_stage != "":
			return "The ring waits until Bad Air, Good Ground is done."
		farm.quest_state["bad_air_good_ground"] = _entry(["meet", "read", "span", "air", "why", "sign"], GameClock.get_day_index())
		farm.claim_quests()
		if not farm.quest_state.has(QUEST) or farm.quest_state.has(STAY) or farm.ring_stage != "called":
			return "Then it calls, one quest at a time: '%s'." % farm.ring_stage
		walkers.stand(HOST, Vector3(RingCase.RADIO_AT.x, 0, RingCase.RADIO_AT.y))
		var credits: int = farm.credits
		var steps: Array = []
		for press: Array in PLAY:
			var answer: Dictionary = _do(farm, press[0])
			if not answer.ok or farm.ring_stage != press[1]:
				return "%s led to '%s': %s" % [press[0], farm.ring_stage, answer]
			steps.append([farm.quest_state[QUEST].steps_done.size(), farm.quest_state[STAY].steps_done.size() if farm.quest_state.has(STAY) else -1])
		if steps != [[1, -1], [2, -1], [2, -1], [3, -1], [4, 0], [4, 1], [4, 2], [4, 3]]:
			return "The steps tick off in order: %s" % [steps]
		if farm.quest_state[QUEST].done < 0 or farm.quest_state[STAY].done < 0:
			return "Telling the ring should finish it."
		return "" if farm.credits == credits else "They pay 0 CR, not %d." % (farm.credits - credits)
	)


## The 35 days are a number somebody has to say, not a clock.
func test_the_days_never_tick() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var why: String = _called(farm, walkers, "days_given")
		var before: Dictionary = farm.groundfall_state.duplicate(true)
		GameClock.elapsed_days += 60.0
		farm.claim_quests()
		if why == "" and (farm.groundfall_state != before or farm.ring_stage != "days_given" or not farm.ring_answer("scrub", "", 180).ok):
			why = "Sixty days later the card should be just as it was."
		return why
	)


# --- Saves --------------------------------------------------------------------

func test_saves_keep_the_ring_at_every_stage_and_refuse_nonsense() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		for press: Array in PLAY:
			var why: String = _called(farm, walkers, press[1])
			var held: Dictionary = farm.groundfall_state.duplicate(true)
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			farm.groundfall_state = {}
			if why == "":
				why = farm.farm_from_dict(saved)
			if why != "" or farm.groundfall_state != held or farm.ring_stage != press[1]:
				return "'%s' should come back: %s" % [press[1], why]
		var whole: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var ring: Dictionary = farm.groundfall_state.ring.duplicate()
		var short: Dictionary = ring.duplicate()
		short.erase("told")
		for bad: Variant in [4, {}, short, ring.merged({ "extra": 1 }), ring.merged({ "step": 0 }, true), ring.merged({ "step": 1.5 }, true), ring.merged({ "swapped": 1 }, true),
				ring.merged({ "swapped": false }, true), ring.merged({ "span": false }, true), ring.merged({ "days": 0 }, true), ring.merged({ "doubt": 0 }, true),
				ring.merged({ "places": -1 }, true), ring.merged({ "scrub": 1000001 }, true), ring.merged({ "told": -2 }, true), ring.merged({ "told": NAN }, true)]:
			var data: Dictionary = whole.duplicate(true)
			data.groundfall_state["ring"] = bad
			if farm.farm_from_dict(data) == "":
				return "Loaded a bad card: %s" % [bad]
		var early: Dictionary = whole.duplicate(true)
		early.groundfall_state["day"] = -1
		if farm.farm_from_dict(early) == "":
			return "The ring can't call before the camp has landed."
		var tuned: Dictionary = whole.duplicate(true)
		tuned.groundfall_state.ring["places"] = 165
		return farm.farm_from_dict(tuned)
	)


func test_an_old_save_loads_and_gets_the_call_once() -> String:
	return _first._with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.groundfall_state = LANDED.duplicate(true)
		farm.quest_state["bad_air_good_ground"] = _entry(["meet", "read", "span", "air", "why", "sign"], GameClock.get_day_index())
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		for id: String in [QUEST, STAY]:
			saved.quest_state.erase(id)
			saved.quests_known.erase(id)
		var why: String = farm.farm_from_dict(saved)
		if why != "" or farm.groundfall_state != LANDED or farm.ring_stage != "":
			return "A save from before the ring should load: " + why
		farm.update_quests_on_load()
		farm.claim_quests()
		if not farm.quest_state.has(QUEST) or farm.ring_stage != "called":
			return "The older farm should get the call."
		var given: Dictionary = farm.quest_state[QUEST].duplicate(true)
		why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		farm.update_quests_on_load()
		return "" if why == "" and farm.quest_state[QUEST] == given else "The quest should not start over: " + why
	)


# --- Guests -------------------------------------------------------------------

func test_a_guest_does_every_step_and_is_sent_only_what_was_found() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var who: String = "player_2"
		CoopSession.players.assign([HOST, who])
		var why: String = _called(farm, walkers, "called", who)
		if why != "":
			return why
		var step: int = 0
		for press: Array in PLAY:
			var job: Array = press[0]
			var action: StringName = &"ring_step" if job.size() == 1 else &"ring_answer"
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
			var got: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync")
			if got.has("problem"):
				return got.problem
			if got.data.farm.groundfall_state != farm.groundfall_state:
				return "A guest should get the card as it is."
			# Nothing on the wire says an answer before somebody has given it.
			var sent: Dictionary = got.data.farm.groundfall_state.ring
			var at: int = PLAY.find(press)
			if sent.size() != RingCase.KEYS.size() or not sent.has_all(RingCase.KEYS):
				return "The card holds only its own keys: %s" % [sent.keys()]
			if (at < 4 and (sent.days != 0 or sent.doubt != 0)) or (at < 5 and sent.scrub != 0) or (at < 6 and sent.places != 0) or (at < 7 and sent.told != -1):
				return "After %s the guest was sent an answer nobody has given: %s" % [job, sent]
		if farm.ring_stage != "told":
			return "The guest should have finished it."
		farm.groundfall_state = LANDED.duplicate(true)
		walkers.stand(HOST, Vector3(RingCase.RADIO_AT.x, 0, RingCase.RADIO_AT.y))
		FarmCommands.guest = true
		var direct: Array = [farm.ring_step("answer"), farm.ring_answer("scrub", "", 180)]
		FarmCommands.guest = false
		for answer: Dictionary in direct:
			if answer.ok or answer.line != RingCase.line("not_host"):
				return "A guest's own copy decides nothing: %s" % answer
		return ""
	)


# --- The words ----------------------------------------------------------------

func test_every_line_is_there() -> String:
	for path: String in ["res://scripts/quest/ring_case.gd", "res://scripts/ui/ring_ui.gd"]:
		var find: RegEx = RegEx.create_from_string("line\\(\"([a-z_]+)\"")
		for hit: RegExMatch in find.search_all(FileAccess.get_file_as_string(path)):
			var key: String = hit.get_string(1)
			if not key.ends_with("_") and RingCase.line(key) == "":
				return "data/ring.json has no '%s'." % key
	for day: int in 3:
		if RingCase.after_line(day) == "" or RingCase.after_line(day) == RingCase.after_line(day + 1):
			return "The radio should have more than one thing to say afterwards."
	for id: String in [QUEST, STAY]:
		for end: String in ["_offer", "_done"]:
			if str(DataManager.get_value(&"dialogue_dispatches", "npcs/odalys/quests/" + id + end, "")) == "":
				return "Odalys has no %s." % (id + end)
	# The next slice's business, and names that aren't ours.
	var words: String = FileAccess.get_file_as_string("res://data/ring.json").to_lower()
	for secret: String in ["vote", "culling", "grounder", "skaikru", "the 100"]:
		if words.contains(secret):
			return "The words give away or borrow '%s'." % secret
	return ""
