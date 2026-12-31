extends RefCounted
## What the Hygrometer Said: how it opens, the measuring, the verdict, saves and the secret.

const First: GDScript = preload("res://tests/test_claim_case.gd")
const SEEDS: int = 400
## Every job in one order that works, as [method, arguments].
const STEPS: Array = [["hygro_open", []], ["hygro_clue", ["lin"]], ["hygro_clue", ["paper"]],
	["hygro_check", ["75"]], ["hygro_check", ["30"]], ["hygro_check", ["50"]],
	["hygro_tie", ["door"]], ["hygro_fix", ["off"]], ["hygro_cause", ["high"]], ["hygro_catch", ["dry"]]]

var _first: First = First.new()


## Greenhouse Four done, as on a farm that moved in, with its humidity chamber in date.
static func moved_in(farm: Node) -> void:
	farm.quest_state["greenhouse_four"] = { "accepted": 1, "steps_done": ["grow", "move_in", "fit"], "base": {}, "shown": {}, "players": [farm.local_player_id], "done": 2 }
	in_date(farm)


static func in_date(farm: Node) -> void:
	var chamber: DriftingSensor = farm.get_sensor(HygrometerCase.STANDARD)
	chamber.cal_due_day = GameClock.get_day_index() + 20


## The first `count` of STEPS: "" or what was refused.
static func play(farm: Node, count: int = STEPS.size()) -> String:
	for step: Array in STEPS.slice(0, count):
		var said: Dictionary = farm.callv(step[0], step[1])
		if not said.ok:
			return "%s: %s" % [step, said.line]
	return ""


## The whole state as the evidence for one drawn secret leaves it, corrected.
static func state_from(secret: Dictionary) -> Dictionary:
	var state: Dictionary = HygrometerCase.clean()
	for key: String in ["opened", "lin", "paper", "tied", "fixed"]:
		state[key] = true
	for point: String in HygrometerCase.POINTS:
		state.points[point] = HygrometerCase.reads_now(secret, point)
	for hour: int in HygrometerCase.HOURS:
		state.log.append(HygrometerCase.reads_then(secret, hour))
	state.door = [roundi(secret.night[HygrometerCase.HOURS - 1] + secret.sling), state.log[HygrometerCase.HOURS - 1]]
	return state


func _with_farm(body: Callable) -> String:
	return _first._with_farm(func(farm: Node, _walkers: Node) -> String: return body.call(farm))


func _reload(farm: Node) -> String:
	return farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))


# --- Opening ------------------------------------------------------------------------

func test_it_opens_when_greenhouse_four_is_done_and_not_before() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.hygro_quests()
		if farm.hygro_stage != "" or farm.hygro_open().ok or farm.quest_state.has("what_the_hygrometer_said"):
			return "It should wait for Greenhouse Four."
		farm.quest_state["greenhouse_four"] = { "accepted": 1, "steps_done": ["grow"], "base": {}, "shown": {}, "players": [], "done": -1 }
		farm.hygro_quests()
		if farm.hygro_stage != "" or farm.quest_state.has("what_the_hygrometer_said"):
			return "Started is not done."
		moved_in(farm)
		farm.hygro_quests()
		var offer: String = "LIN: New quest, What the Hygrometer Said. I have stayed out of Greenhouse Four for two years. There is an old hygrometer behind the loose panel in there. Please go and read it. I will wait here."
		if not "\n".join(farm.phone_log).contains(offer):
			return "Missing Lin's offer."
		return "" if farm.hygro_stage == "ready" and farm.quest_state.has("what_the_hygrometer_said") else "Done should open it.")


func test_an_older_farm_gets_it_on_load() -> String:
	return _with_farm(func(farm: Node) -> String:
		for done: bool in [false, true]:
			if done:
				moved_in(farm)
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			for key: String in ["hygro_state", "hygro_secret"]:
				saved.erase(key)
			saved.quest_state.erase("what_the_hygrometer_said")
			saved.quests_known.erase("what_the_hygrometer_said")  # a save that never knew it: only then does a load offer it
			var why: String = farm.farm_from_dict(saved)
			farm.update_quests_on_load()
			if why != "" or farm.quest_state.has("what_the_hygrometer_said") != done or farm.hygro_state != HygrometerCase.clean():
				return "Done %s, but the quest says otherwise. %s" % [done, why]
		return "")


# --- The measuring ------------------------------------------------------------------

## Worked by hand: a hygrometer that reads high by 12 at 50 % says 62 when the room is at 50.
func test_the_signs() -> String:
	var secret: Dictionary = { "now": [20.0, 10.0, 5.0], "noise": [0.0, 0.0, 0.0], "shift": 0.0, "sling": 0.0, "night": [] }
	for hour: int in HygrometerCase.HOURS:
		secret.night.append(75.0 if hour < 4 else 50.0 if hour < 8 else 30.0)
	var state: Dictionary = state_from(secret)
	if state.points != { "30": 50.0, "50": 60.0, "75": 80.0 } or HygrometerCase.error_at_point(state, "30") != 20.0:
		return "Error is reading less true: %s" % state.points
	for row: Array in [[0, 80.0, 75.0], [4, 60.0, 50.0], [12, 50.0, 30.0]]:
		var found: Dictionary = HygrometerCase.room_at(state, row[0])
		if found.screen != row[1] or found.room != row[2]:
			return "At %s %% on the screen the room was at %s %%, not %s." % [row[1], row[2], found.room]
	var tried: Dictionary = HygrometerCase.sample(state)
	return "" if tried.off < tried.leave and tried.leave < tried.add and is_equal_approx(tried.leave - tried.off, tried.high_by) else "The correction is minus the error: %s" % tried


## The check's budget is the bench's own, and the log's is worked by hand from its parts.
func test_the_uncertainty() -> String:
	var u_check: float = sqrt(pow(0.5, 2.0) / 3.0 + pow(0.15, 2.0) + pow(0.05, 2.0) / 3.0 + pow(0.25, 2.0))
	var sums: Dictionary = HygrometerCase.budget()
	if sums.k != 2.0 or not is_equal_approx(sums.expanded_uncertainty, 2.0 * u_check) or not sums.clean:
		return "One check: U should be %s with TUR over 4, not %s." % [2.0 * u_check, sums]
	var state: Dictionary = state_from(HygrometerCase.draw_secret(7))
	var apart: float = absf((state.door[1] - state.door[0]) - HygrometerCase.error_at(state, state.door[0]))
	var step: float = pow(0.5, 2.0) / 3.0
	var line: float = pow(u_check, 2.0) + pow(0.6, 2.0) / 3.0 + step
	if not is_equal_approx(HygrometerCase.bridge(state).u, 2.0 * sqrt(line + 1.0)):
		return "The bridge's U is %s." % HygrometerCase.bridge(state).u
	for hour: int in HygrometerCase.HOURS:
		var found: Dictionary = HygrometerCase.room_at(state, hour)
		if found.u != ceilf(2.0 * found.stretch * sqrt(line + step + 1.0 + pow(apart, 2.0) / 3.0)):
			return "Hour %d: U is %s." % [hour, found.u]
	return "" if HygrometerCase.room_at(state, 12).u > HygrometerCase.room_at(state, 0).u else "The band is widest where it's dry."


## Whatever the host draws: the evidence hangs together and the verdict stands at both ends.
func test_every_draw_tells_the_same_story() -> String:
	var limit: float = HygrometerCase.num("limit")
	var vent: int = HygrometerCase.vent_hour()
	for seed_value: int in range(1, SEEDS + 1):
		var secret: Dictionary = HygrometerCase.draw_secret(seed_value)
		if HygrometerCase.secret_problem(secret) != "" or secret != HygrometerCase.draw_secret(seed_value):
			return "Seed %d drew a bad secret." % seed_value
		var state: Dictionary = state_from(secret)
		if HygrometerCase.problem(state) != "":
			return "Seed %d can't be saved." % seed_value
		var errors: Array = HygrometerCase.POINTS.map(func(point: String) -> float: return HygrometerCase.error_at_point(state, point))
		var u: float = HygrometerCase.budget().expanded_uncertainty
		if errors[0] <= errors[1] or errors[1] <= errors[2] or errors[2] <= 0.0:
			return "Seed %d: it reads high, and worse where it's dry: %s" % [seed_value, errors]
		if errors[0] - u <= limit or errors[1] - u <= limit or errors[2] + u >= limit:
			return "Seed %d: out at 30 and 50, in at 75, with no doubt left: %s" % [seed_value, errors]
		var found: Dictionary = HygrometerCase.bridge(state)
		if found.apart > found.u:
			return "Seed %d: then and now should agree: %s" % [seed_value, found]
		for hour: int in HygrometerCase.HOURS:
			var room: Dictionary = HygrometerCase.room_at(state, hour)
			if absf(room.room - secret.night[hour]) > room.u:
				return "Seed %d, hour %d: %s misses the true %s." % [seed_value, hour, room, secret.night[hour]]
			var gap: float = absf(HygrometerCase.true_error(secret.now, secret.night[hour]) - HygrometerCase.error_at(
				{ "points": { "30": 30.0 + secret.now[0], "50": 50.0 + secret.now[1], "75": 75.0 + secret.now[2] } }, secret.night[hour]))
			if gap > HygrometerCase.num("between"):
				return "Seed %d: a straight line misses by %s." % [seed_value, gap]
		var low: Dictionary = HygrometerCase.room_at(state, vent)
		if not HygrometerCase.holds(state) or low.room + low.u >= 50.0 or low.room - low.u <= 0.0 or state.log.min() < 50:
			return "Seed %d: the verdict should stand at both ends: %s, screen %s" % [seed_value, low, state.log.min()]
	return ""


## The old record shows the dry end moving most, which is what lets one door reading speak for all.
func test_the_old_record_was_in_limits_and_moves_most_at_the_dry_end() -> String:
	var was: Array = HygrometerCase.nums("was")
	var now: Array = HygrometerCase.nums("now")
	for i: int in 3:
		if not HygrometerCase.inside(was[i]) or now[i] <= was[i]:
			return "It passed then and it reads higher now."
	return "" if now[0] - was[0] > now[1] - was[1] and now[1] - was[1] > now[2] - was[2] else "The dry end moved most."


# --- Playing it ---------------------------------------------------------------------

func test_the_clues_come_in_any_order() -> String:
	var jobs: Array = STEPS.slice(1, 6)
	for turn: int in jobs.size() * 2:
		var order: Array = jobs.duplicate()
		if turn >= jobs.size():
			order.reverse()
		for i: int in turn % jobs.size():
			order.append(order.pop_front())
		var why: String = _with_farm(func(farm: Node) -> String:
			moved_in(farm)
			if farm.hygro_clue("lin").ok or farm.hygro_check("30").ok:
				return "The panel comes off first."
			farm.hygro_open()
			for job: Array in order:
				if farm.hygro_stage != "open" or farm.hygro_tie("door").ok or not farm.hygro_state.door.is_empty():
					return "It should wait for all three."
				if not farm.callv(job[0], job[1]).ok:
					return "%s was refused." % [job]
			return "" if farm.hygro_stage == "clues" and farm.hygro_state.door.size() == 2 else "All three found should turn the refusal over.")
		if why != "":
			return "%s: %s" % [order, why]
	return ""


func test_all_the_way_with_wrong_answers() -> String:
	return _with_farm(func(farm: Node) -> String:
		moved_in(farm)
		farm.hygro_quests()
		var credits: int = farm.credits
		var xp: float = farm.lab_xp
		var trust: int = NpcMoods.bond(farm, "lin", farm.local_player_id).friendship
		if play(farm, 6) != "":
			return play(farm, 6)
		for row: Array in [["hygro_tie", HygrometerCase.TIES, "door"], ["hygro_fix", HygrometerCase.FIXES, "off"],
				["hygro_cause", HygrometerCase.CAUSES, "high"], ["hygro_catch", HygrometerCase.CATCHES, "dry"]]:
			for answer: String in row[1]:
				if answer == row[2]:
					continue
				var before: Dictionary = farm.hygro_state.duplicate(true)
				var start: float = GameClock.elapsed_days
				var said: Dictionary = farm.call(row[0], answer)
				if said.ok or said.line == "" or said.line.contains("%s") or farm.hygro_state != before:
					return "%s %s is wrong and should say why: %s" % [row[0], answer, said]
				if absf((GameClock.elapsed_days - start) * 24.0 - HygrometerCase.hours_for("wrong")) > 1e-6:
					return "%s %s should cost a little time." % [row[0], answer]
			if farm.call(row[0], "nonsense").ok or not farm.call(row[0], row[2]).ok or farm.call(row[0], row[2]).ok:
				return "%s: the right answer holds, once." % row[0]
		if farm.hygro_stage != "done" or farm.hygro_state.by != farm.local_player_id:
			return "It should end signed: %s" % farm.hygro_state
		var quest: Dictionary = farm.quest_state.what_the_hygrometer_said
		if quest.done < 0 or quest.steps_done.size() != 5:
			return "The quest should be done: %s" % quest
		if HygrometerCase.line("kestrel_phone") not in farm.phone_log:
			return "Kestrel gets a copy."
		if not farm.phone_log.has("LIN: I read it twice, and the second time I was sitting in the greenhouse. I owe several apologies. Some of them are to spiders."):
			return "Missing Lin's verdict."
		if NpcMoods.bond(farm, "lin", farm.local_player_id).friendship <= trust:
			return "Dr. Lin trusts you more."
		return "" if farm.credits == credits and farm.lab_xp > xp else "It pays lab XP and no credits.")


func test_later_steps_wait_for_earlier_ones() -> String:
	return _with_farm(func(farm: Node) -> String:
		moved_in(farm)
		for i: int in STEPS.size():
			for late: Array in STEPS.slice(maxi(i + 1, 6)):
				var before: Dictionary = farm.hygro_state.duplicate(true)
				if farm.callv(late[0], late[1]).ok or farm.hygro_state != before:
					return "%s should wait at step %d." % [late, i]
			var why: String = "" if farm.callv(STEPS[i][0], STEPS[i][1]).ok else "%s was refused." % [STEPS[i]]
			if why != "":
				return why
		return "")


func test_asking_twice_costs_nothing_and_changes_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		moved_in(farm)
		for step: Array in STEPS.slice(0, 6):
			var first: Dictionary = farm.callv(step[0], step[1])
			var state: Dictionary = farm.hygro_state.duplicate(true)
			var at: float = GameClock.elapsed_days
			var again: Dictionary = farm.callv(step[0], step[1])
			if not first.ok or not again.ok or farm.hygro_state != state or GameClock.elapsed_days != at:
				return "%s twice: %s" % [step, again]
		return "")


## An overdue chamber is how the story started, so it won't do here.
func test_the_chamber_has_to_be_in_date() -> String:
	return _with_farm(func(farm: Node) -> String:
		moved_in(farm)
		farm.hygro_open()
		var chamber: DriftingSensor = farm.get_sensor(HygrometerCase.STANDARD)
		chamber.cal_due_day = GameClock.get_day_index() - 1
		var said: Dictionary = farm.hygro_check("30")
		if said.ok or not said.line.contains("overdue") or not farm.hygro_state.points.is_empty():
			return "An overdue chamber: %s" % said
		in_date(farm)
		farm.at_oirm[HygrometerCase.STANDARD] = GameClock.get_day_index() + 1
		if farm.hygro_check("30").line != HygrometerCase.line("gen_away"):
			return "A chamber at OIRM can't be used."
		farm.at_oirm.erase(HygrometerCase.STANDARD)
		farm.set_tag_out(HygrometerCase.STANDARD, true)
		var tagged: bool = farm.is_tagged(HygrometerCase.STANDARD)
		if tagged and farm.hygro_check("30").ok:
			return "A tagged chamber can't be used."
		if tagged:
			farm.set_tag_out(HygrometerCase.STANDARD, false)
			in_date(farm)
		return "" if farm.hygro_check("30").ok else "In date it should do.")


func test_it_waits_when_the_night_is_too_short() -> String:
	return _with_farm(func(farm: Node) -> String:
		GameClock.elapsed_days = 7.0 - 0.001
		GameClock.morning_waits = true
		moved_in(farm)
		farm.hygro_open()
		for said: Dictionary in [farm.hygro_check("30"), farm.hygro_clue("paper")]:
			if said.ok or said.line != farm.NO_TIME_TONIGHT:
				return "It can't run past 06:00: %s" % said
		return "" if farm.hygro_state.points.is_empty() and not farm.hygro_state.paper else "Nothing was done.")


## Lin still talks, buys and gives quests; afterwards she and Kestrel have a line a day.
func test_what_they_say_afterwards() -> String:
	return _with_farm(func(farm: Node) -> String:
		moved_in(farm)
		play(farm, STEPS.size() - 1)
		if HygrometerCase.after_line(farm, "lin") != "" or HygrometerCase.after_line(farm, "kestrel") != "":
			return "Not before it is settled."
		play(farm)
		farm.hygro_catch("dry")
		for npc_id: String in ["lin", "kestrel"]:
			var heard: Dictionary = {}
			for day: int in 6:
				heard[HygrometerCase.after_line(farm, npc_id)] = true
				GameClock.elapsed_days += 1.0
			if heard.size() != 3 or heard.has(""):
				return "%s should have three lines: %s" % [npc_id, heard]
		return "" if HygrometerCase.after_line(farm, "bram") == "" else "Bram has nothing to add.")


# --- Saves and the secret -----------------------------------------------------------

func test_save_and_load_at_every_step() -> String:
	return _with_farm(func(farm: Node) -> String:
		moved_in(farm)
		farm.hygro_quests()
		for step: Array in STEPS:
			var said: Dictionary = farm.callv(step[0], step[1])
			var state: Dictionary = farm.hygro_state.duplicate(true)
			var secret: Dictionary = farm.hygro_secret.duplicate(true)
			var why: String = _reload(farm)
			if not said.ok or why != "" or farm.hygro_state != state or farm.hygro_secret != secret:
				return "%s didn't last: %s %s" % [step, said, why]
		return "" if farm.quest_state.what_the_hygrometer_said.done >= 0 else "The quest should be done.")


func test_bad_states_are_refused() -> String:
	return _with_farm(func(farm: Node) -> String:
		moved_in(farm)
		if play(farm, 6) != "" or farm.farm_dict_problem(farm.farm_to_dict()) != "":
			return "The good one should load."
		var good: Dictionary = farm.farm_to_dict()
		for bad: Dictionary in [{ "opened": false }, { "opened": 1 }, { "lin": false }, { "paper": false }, { "log": [] }, { "door": [] }, { "door": [30] },
				{ "door": [30, 52.5] }, { "tied": 1 }, { "fixed": true }, { "cause": "high" }, { "tied": true, "fixed": true, "cause": "spiders" },
				{ "filed": 3 }, { "by": "host" }, { "filed": 3, "by": "host" }, { "extra": 1 }, { "points": { "30": 52.0 } },
				{ "points": { "30": 52.0, "50": 52.0, "75": 78.0 } }, { "points": { "30": NAN, "50": 62.0, "75": 78.0 } },
				{ "points": { "30": "x", "50": 62.0, "75": 78.0 } }, { "points": { "31": 52.0, "50": 62.0, "75": 78.0 } }]:
			var saved: Dictionary = good.duplicate(true)
			saved.hygro_state.merge(bad, true)
			if farm.farm_dict_problem(saved) == "":
				return "Should be refused: %s" % bad
		for bad: Variant in [[], { "now": [] }, { "now": [1.0, 2.0, 3.0], "noise": [0.0, 0.0, 0.0], "shift": "x", "sling": 0.0, "night": [] }]:
			var saved: Dictionary = good.duplicate(true)
			saved.hygro_secret = bad
			if farm.farm_dict_problem(saved) == "":
				return "A bad secret should be refused: %s" % [bad]
		return "")


func test_the_draw_is_salted_and_a_lost_one_is_done_again() -> String:
	return _with_farm(func(farm: Node) -> String:
		var seen: Dictionary = {}
		for i: int in 8:
			farm.hygro_secret = {}
			seen[var_to_str(HygrometerCase.ensure_secret(farm))] = true
		if seen.size() != 8:
			return "The world seed goes to guests, so it can't be the whole draw."
		moved_in(farm)
		farm.hygro_open()
		for step: Array in STEPS.slice(2, 6):
			farm.callv(step[0], step[1])
		farm.hygro_secret = {}
		if not farm.hygro_clue("lin").ok or farm.hygro_stage != "open" or not farm.hygro_state.points.is_empty() or farm.hygro_state.paper:
			return "A lost draw reads the file and the points again: %s" % farm.hygro_state
		if HygrometerCase.problem(farm.hygro_state) != "" or play(farm) != "":
			return "And then it goes on. " + play(farm)
		farm.hygro_secret = {}
		var why: String = _reload(farm)
		return why if why != "" else "" if farm.hygro_stage == "done" else "A finished case needs no secret.")


func test_a_guest_is_sent_nothing_of_the_secret() -> String:
	return _with_farm(func(farm: Node) -> String:
		moved_in(farm)
		play(farm, 8)
		if farm.hygro_state.cause != "" or "high" in farm.hygro_state.values():
			return "The state must not name the cause before the host has judged."
		var first: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		farm.hygro_secret = HygrometerCase.draw_secret(12345)
		var second: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		if first.has("hygro_secret") or var_to_bytes(first) != var_to_bytes(second):
			return "What a guest gets should not depend on the secret."
		for field: Array in FarmSync.SHOWN_BY.values():
			if "hygro_secret" in field:
				return "No sync list names the secret."
		FarmCommands.guest = true
		farm.hygro_secret = {}
		var drawn: Dictionary = HygrometerCase.ensure_secret(farm)
		var said: Dictionary = farm.hygro_cause("high")
		FarmCommands.guest = false
		return "" if drawn.is_empty() and farm.hygro_secret.is_empty() and not said.ok else "A guest must not draw or judge alone.")


func test_lins_quest_speech_has_no_contractions() -> String:
	var contraction := RegEx.new()
	contraction.compile("(?i)(n['’]t|['’](m|re|ve|ll|d)|(?:it|that|there|here|he|she|what|who|how|let)['’]s)\\b")
	for quest: Dictionary in QuestEngine.quests():
		if quest.get("giver") != "lin":
			continue
		var speech: Array = [quest.get("offer_line", ""), quest.get(QuestEngine.OFFER_LINE_AHEAD, ""),
			quest.get("rewards", {}).get("phone", ""), quest.get(QuestEngine.JOB_AGAIN_LINE, "")]
		for ending: Dictionary in quest.get("endings", []):
			speech.append(ending.get("phone", ""))
		for step: Dictionary in quest.steps:
			speech.append(step.get(QuestEngine.MINIGAME_LINE, ""))
		for path: String in speech:
			var line: String = QuestEngine.phone_line(path)
			if contraction.search(line) != null:
				return "Lin used a contraction in %s: %s" % [quest.id, line]
	return ""


func test_every_line_is_there() -> String:
	var needed: Array[String] = ["lin_reply", "lin_again", "paper", "paper_again", "caught", "cause_said", "fixed"]
	for row: Array in [["tie", HygrometerCase.TIES, "door"], ["fix", HygrometerCase.FIXES, "off"], ["cause", HygrometerCase.CAUSES, "high"], ["catch", HygrometerCase.CATCHES, "dry"]]:
		for id: String in row[1]:
			needed.append("%s_%s" % [row[0], id])
			if id != row[2]:
				needed.append("%s_hint_%s" % [row[0], id])
	for key: String in needed:
		if HygrometerCase.line(key).strip_edges() == "":
			return "There is no '%s' line." % key
	return "" if HygrometerCase.lines("lin").size() == 4 else "Dr. Lin's memory is missing."
