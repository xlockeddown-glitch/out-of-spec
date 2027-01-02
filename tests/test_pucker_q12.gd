extends RefCounted
## Slice 483: Pucker Up and Ten Times Sourer, played by pucker_do. What the numbers should be is
## worked out here from the raw readings in data/pucker.json.

const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const Walkers: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const ME: String = GameState.HOST_PLAYER_ID
const UP: String = "pucker_up"
const TEN: String = "ten_times_sourer"
const ALL_BOTTLES: Array[String] = ["", "3", "7", "10", "3+7", "7+10", "3+10"]
## What a quest step may change in the farm's save, and nothing else.
const MAY_CHANGE: Array[String] = ["pucker_state", "quest_state", "quest_points", "lab_xp", "phone_log", "phone_count", "letters", "letter_log"]

var _spare: Array[Node] = []


func _farm(level: int = 9) -> State:
	var gs: State = State.new()
	gs._set_up_farm(483)
	gs.local_player_id = ME
	var walkers: Node = Walkers.new()
	walkers.farm = gs
	gs.walkers_node = walkers
	gs.lab_xp = gs.xp_for_level(level)
	_spare.append_array([walkers, gs])
	return gs


func _with(body: Callable) -> String:
	var held: Array = [GameClock.elapsed_days, GameClock.morning_waits, GameClock.paused, FarmCommands.guest, CoopSession.players.duplicate()]
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0)
	GameClock.morning_waits = false
	GameClock.paused = true
	FarmCommands.guest = false
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	var out: Variant = body.call()
	preload("res://tests/helpers/no_first_week.gd").back(week)
	for node: Node in _spare:
		node.free()
	_spare.clear()
	GameClock.elapsed_days = held[0]
	GameClock.morning_waits = held[1]
	GameClock.paused = held[2]
	FarmCommands.guest = held[3]
	CoopSession.players.assign(held[4])
	return out if out is String else "The test stopped early."


func _stand(gs: State, at: Vector2, who: String = ME) -> void:
	gs.walkers_node.stand(who, Vector3(at.x, 0.0, at.y))


func _spot(job: String, value: String) -> Vector2:
	match job:
		"flow", "ph":
			return {"rust": PuckerLake.GROOVES[0][2], "middling": PuckerLake.GROOVES[2][2], "clean": PuckerLake.GROOVES[1][2]}.get(value, PuckerLake.GROOVES[0][2])
		"pan":
			return PuckerLook.PAN_AT + Vector2(0.0, PuckerCase.PAN_CLEAR_M + 0.5)
	return PuckerCase.ODILE_AT


## Does the job from its own spot. "" or the refusal.
func _do(gs: State, job: String, value: String = "") -> String:
	_stand(gs, _spot(job, value))
	return gs.pucker_do(job, value, ME)


func _odd_fish() -> String:
	for id: StringName in Fishing.page_ids("pucker"):
		if Fishing.species(id).get("release", false):
			return String(id)
	return ""


func _sold_fish() -> String:
	for id: StringName in Fishing.page_ids("pucker"):
		if not Fishing.species(id).get("release", false):
			return String(id)
	return ""


func _log_fish(gs: State, id: String, who: String = ME) -> void:
	Fishing.record_catch(gs, who, {"species": id, "length_cm": 20.0, "weight_kg": 0.2, "stars": 1, "size_pos": 0.5})


## A farm at `mark` with its quests as they would be.
func _at(mark: String, extra: Dictionary = {}) -> State:
	var gs: State = _farm()
	gs.update_quests()
	gs.pucker_state = {"mark": mark, "day": 2}
	gs.pucker_state.merge(extra.duplicate(true))
	gs.update_quests()
	return gs


func _entry(gs: State, id: String) -> Dictionary:
	return gs.quest_state.get(id, {})


func _save(gs: State) -> Dictionary:
	return bytes_to_var(var_to_bytes(gs.farm_to_dict()))


func _load(saved: Dictionary) -> State:
	var gs: State = _farm()
	return gs if gs.farm_from_dict(saved) == "" else null


# --- The rule, worked out again here ---

func _raw(path: String) -> float:
	return DataManager.get_number(&"pucker", path, NAN)


func _reads(id: String) -> float:
	return _raw("meter/bottles/%s/reads" % id)


func _labelled(id: String) -> float:
	return _raw("meter/bottles/%s/label" % id)


## Reading `x` with the straight line through (reads, label) of the bottles used.
func _set_by(x: float, a: String, b: String = "") -> float:
	if a == "":
		return x
	if b == "":
		return x + _labelled(a) - _reads(a)
	return lerpf(_labelled(a), _labelled(b), inverse_lerp(_reads(a), _reads(b), x))


func _lake(a: String, b: String = "") -> String:
	return "%.2f" % _set_by(_raw("meter/lake"), a, b)


func _step(gs: State, quest: String, job: String, value: String, mark: String) -> String:
	var why: String = _do(gs, job, value)
	if why != "":
		return "%s '%s' was refused: %s" % [job, value, why]
	if gs.pucker_stage != mark:
		return "%s '%s' left the mark at %s, not %s." % [job, value, gs.pucker_stage, mark]
	if quest != "" and not mark in _entry(gs, quest).get("steps_done", []):
		return "%s did not tick off at once: %s." % [mark, _entry(gs, quest)]
	return ""


func test_the_raw_readings_give_the_story() -> String:
	if [_lake(""), _lake("7"), _lake("7", "10"), _lake("3", "7")] != ["4.08", "3.78", "3.10", "3.50"]:
		return "The lake reads %s." % [[_lake(""), _lake("7"), _lake("7", "10"), _lake("3", "7")]]
	for pair: Array in [["", "", ""], ["7", "7", ""], ["7+10", "7", "10"], ["3+7", "3", "7"], ["3+10", "3", "10"]]:
		if PuckerCase.lake_value(pair[0]) != _lake(pair[1], pair[2]):
			return "With '%s' the game reads the lake as %s." % [pair[0], PuckerCase.lake_value(pair[0])]
	var acid: Array[float] = []
	for id: String in ["rust", "middling", "clean"]:
		var flow: float = _raw("bucket_l") / _raw("streams/%s/bucket_min" % id)
		if not is_equal_approx(PuckerCase.flow_of(id), flow):
			return "%s runs at %f, not %f." % [id, PuckerCase.flow_of(id), flow]
		acid.append(flow * pow(10.0, -_raw("streams/%s/ph" % id)))
	if roundi(acid[0] / acid[1]) != 100 or roundi(100.0 * acid[0] / (acid[0] + acid[1] + acid[2])) != 99:
		return "The Rust does not carry 100 times the Middling and 99 %% of all: %s." % [acid]
	return "" if roundi(PuckerCase.acid_ratio()) == 100 else "The game's own ratio is %f." % PuckerCase.acid_ratio()


func test_both_quests_play_through() -> String:
	return _with(func() -> String:
		var gs: State = _farm()
		gs.update_quests()
		if _entry(gs, UP).is_empty() or gs.quest_state.has(TEN):
			return "At level 9 only Pucker Up should be open."
		var before: Dictionary = _save(gs)
		var now: float = GameClock.elapsed_days
		var xp: int = gs.lab_xp
		var points: Callable = func(id: String) -> int: return int((gs.quest_points.get(ME, {}) as Dictionary).get(id, 0))
		var why: String = _step(gs, UP, "meet", "", "met")
		if why != "":
			return why
		_log_fish(gs, _odd_fish())
		PuckerCase.landed(gs)
		if gs.pucker_stage != "fished" or not "fished" in _entry(gs, UP)["steps_done"]:
			return "The fish did not count at once."
		for row: Array in [["bottles", "3+7", "set"], ["lake_ph", _lake("3", "7"), "q1"]]:
			why = _step(gs, UP, row[0], row[1], row[2])
			if why != "":
				return why
		if int(_entry(gs, UP)["done"]) < 0 or gs.lab_xp - xp != 40:
			return "Pucker Up should be done for 40 lab XP, not %d." % (gs.lab_xp - xp)
		if not gs.quest_state.has(TEN):
			return "Ten Times Sourer should open the same moment."
		if PuckerCase.stage(gs.pucker_state) != 1:
			return "The lake is not at stage 1."
		for job: String in ["flow", "ph"]:
			var order: Array = ["clean", "rust", "middling"] if job == "flow" else ["middling", "clean", "rust"]
			var from: String = "q1" if job == "flow" else "flows"
			var to: String = "flows" if job == "flow" else "sours"
			for i: int in 3:
				why = _step(gs, "", job, order[i], to if i == 2 else from)
				if why != "":
					return why
				if gs.pucker_state.get(to, []) != ([] if i == 2 else order.slice(0, i + 1)):
					return "After %s the farm holds %s." % [order[i], gs.pucker_state]
			if not to in _entry(gs, TEN)["steps_done"]:
				return "%s did not tick off at once." % to
		for row: Array in [["culprit", "rust:100", "culprit"], ["pan", "", "q2"]]:
			why = _step(gs, TEN, row[0], row[1], row[2])
			if why != "":
				return why
		if int(_entry(gs, TEN)["done"]) < 0 or gs.lab_xp - xp != 100 or points.call(UP) != 1 or points.call(TEN) != 1:
			return "Ten Times Sourer should add 60 lab XP; both gave %d, with %d and %d points." % [gs.lab_xp - xp, points.call(UP), points.call(TEN)]
		if PuckerCase.stage(gs.pucker_state) != 2 or gs.pucker_state.keys() != ["mark", "day"]:
			return "The lake ended as %s." % gs.pucker_state
		if GameClock.elapsed_days != now:
			return "Right answers cost time."
		var after: Dictionary = _save(gs)
		# A quest that is done lifts its giver's mood, as every quest does; nobody else's here.
		if (after["npc_moods"] as Dictionary).keys() != ["odile"]:
			return "The quests changed the moods of %s." % [after["npc_moods"].keys()]
		for key: String in after:
			if not key in MAY_CHANGE + ["fish_log", "npc_moods"] and after[key] != before.get(key):
				return "The quests changed %s from %s to %s." % [key, before.get(key), after[key]]
		return "")


func test_wrong_answers_cost_an_hour_and_each_has_its_hint() -> String:
	return _with(func() -> String:
		var hints: Dictionary = {}
		var asked: Array = []
		for value: String in ALL_BOTTLES:
			asked.append(["fished", "bottles", value, value == "3+7"])
		for with: Array in [["", ""], ["7", ""], ["7", "10"], ["3", "7"]]:
			asked.append(["set", "lake_ph", _lake(with[0], with[1]), with[0] == "3"])
		for id: String in ["rust", "middling", "clean"]:
			for times: String in ["2", "1.8", "20", "100"]:
				asked.append(["sours", "culprit", "%s:%s" % [id, times], id == "rust" and times == "100"])
		var right: int = 0
		for row: Array in asked:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0)
			var gs: State = _at(row[0])
			var before: Dictionary = _save(gs)
			var hour: float = GameClock.elapsed_days
			var why: String = _do(gs, row[1], row[2])
			if why != "":
				return "%s %s was refused: %s" % [row[1], row[2], why]
			var took: float = (GameClock.elapsed_days - hour) * 24.0
			if row[3]:
				right += 1
				if gs.pucker_stage == row[0] or gs.pucker_state.has("miss") or took != 0.0:
					return "%s %s is right and gave %s after %f h." % [row[1], row[2], gs.pucker_state, took]
				continue
			if gs.pucker_stage != row[0] or not is_equal_approx(took, 1.0):
				return "%s %s is wrong and gave %s after %f h." % [row[1], row[2], gs.pucker_state, took]
			var after: Dictionary = _save(gs)
			for key: String in after:
				if key != "pucker_state" and after[key] != before.get(key):
					return "A wrong %s changed %s." % [row[1], key]
			var said: String = PuckerCase.view(gs.pucker_state)["hint"]
			var miss: String = gs.pucker_state["miss"]
			if said == "" or "{" in said or hints.get(miss, said) != said:
				return "The hint for %s is '%s'." % [miss, said]
			hints[miss] = said
			# The next right one drops it.
			why = _do(gs, row[1], {"bottles": "3+7", "lake_ph": _lake("3", "7"), "culprit": "rust:100"}[row[1]])
			if why != "" or gs.pucker_state.has("miss"):
				return "After a wrong %s the right one gave '%s', %s." % [row[1], why, gs.pucker_state]
		if right != 3:
			return "%d answers passed, not one for each question." % right
		var words: Array = []
		for miss: String in hints:
			if hints[miss] in words:
				return "Two mistakes share the hint '%s'." % hints[miss]
			words.append(hints[miss])
		if hints.size() != 11:
			return "There should be 11 mistakes: %s." % [hints.keys()]
		# The numbers in them are the rule's.
		for row: Array in [["only_7", _set_by(_reads("3"), "7")], ["only_3", _set_by(_reads("7"), "3")],
				["only_10", _set_by(_reads("7"), "10")], ["3_10", _set_by(_reads("7"), "3", "10")]]:
			if not "%.2f" % row[1] in hints[row[0]]:
				return "The hint for %s should say %.2f: '%s'." % [row[0], row[1], hints[row[0]]]
		return "")


## The misses come from data/pucker.json, the list of allowed ones from the code: every answer the
## pages offer must give a state that saves and loads.
func test_every_wrong_answer_in_the_data_can_be_saved() -> String:
	return _with(func() -> String:
		for mark: String in PuckerCase.MISSES:
			var state: Dictionary = {"mark": mark, "day": 2}
			if mark == "jars":
				state["most"] = true
			var view: Dictionary = PuckerCase.view(state)
			# The two tubes have a continuous run of stops instead of answer cards.
			if mark in ["q4", "jars"]:
				var problem: String = _every_jar_stop(view.jar, state)
				if problem != "":
					return problem
				continue
			var answers: Array[String] = [""]
			for at: int in view.picks.size():
				var pick: Dictionary = view.picks[at]
				var more: Array[String] = []
				for before: String in answers:
					for some: String in _choices(pick):
						more.append(before + (str(view.send.join) if at > 0 else "") + some)
				answers = more
			var wrong: int = 0
			for value: String in answers:
				var gs: State = _at(mark)
				# The later pages belong to quests this farm's level doesn't open yet.
				var quest: String = PuckerCase._quest_at(mark)
				if not quest in [UP, TEN]:
					gs.quest_state[quest] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
				var why: String = _do(gs, view.send.job, value)
				if why != "":
					return "%s '%s' is on the page and was refused: %s" % [view.send.job, value, why]
				if mark == "refuge":
					if gs.pucker_stage != mark or gs.pucker_state.get("guess") != value or gs.pucker_state.has("miss"):
						return "Guess '%s' left %s." % [value, gs.pucker_state]
				elif gs.pucker_stage == mark:
					wrong += 1
					if not gs.pucker_state.get("miss", "") in PuckerCase.MISSES[mark]:
						return "%s '%s' gives the miss '%s', which MISSES lacks." % [view.send.job, value, gs.pucker_state.get("miss", "")]
				if PuckerCase.problem(gs.pucker_state) != "":
					return "%s '%s' gives a state that won't load: %s" % [view.send.job, value, PuckerCase.problem(gs.pucker_state)]
			var counts: Dictionary = {"titrated": [15, 13], "dosed": [2, 0], "refuge": [3, 0], "q5": [3, 2], "drains": [3, 2], "q6": [4, 3], "poured": [3, 2]}
			if counts.has(mark):
				if [answers.size(), wrong] != counts[mark]:
					return "%s: unexpected answer and miss counts %d, %d." % [mark, answers.size(), wrong]
			elif answers.size() < 4 or wrong != answers.size() - 1:
				return "%s: %d of %d answers are wrong; all but one should be." % [mark, wrong, answers.size()]
		return "")


func _every_jar_stop(jar: Dictionary, before: Dictionary) -> String:
	var again: bool = before.mark == "jars"
	var start: float = 0.0 if again else _raw("tube_start_ml")
	var neutral: int = 11 if again else 100
	if jar.get("job") != ("retitrate" if again else "titrate") or jar.start != start or jar.step != _raw("tap_ml") or jar.most != (1.6 if again else 11.0):
		return "The jar has the wrong stops: %s." % jar
	var gs: State = _at(before.mark)
	gs.quest_state[PuckerCase.QUEST_OPENING if again else PuckerCase.QUEST_DROP] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
	for taps: int in roundi(jar.most / jar.step) + 1:
		gs.pucker_state = before.duplicate()
		var value: String = "%.1f" % (jar.start + taps * jar.step)
		var why: String = _do(gs, jar.job, value)
		var expected: String = "" if absi(taps - neutral) <= 1 else PuckerCase.line("titrate_short" if taps < neutral else "titrate_over")
		if why != expected or PuckerCase.problem(gs.pucker_state) != "":
			return "Stop %s gave '%s' and %s." % [value, why, gs.pucker_state]
		if (why == "" and gs.pucker_stage != ("poured" if again else "titrated")) or (why != "" and gs.pucker_state != before):
			return "Stop %s left %s." % [value, gs.pucker_state]
	return ""


## Every way to answer one question: from `least` to `most` of its choices, in the order shown.
func _choices(pick: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for bits: int in 1 << (pick.choices as Array).size():
		var some: PackedStringArray = []
		for i: int in (pick.choices as Array).size():
			if bits & (1 << i):
				some.append(pick.choices[i].id)
		if some.size() >= int(pick.least) and some.size() <= int(pick.most):
			out.append(str(pick.join).join(some))
	return out


func test_the_same_mistake_can_be_made_again_and_again() -> String:
	return _with(func() -> String:
		var gs: State = _at("fished")
		var start: float = GameClock.elapsed_days
		for i: int in 5:
			if _do(gs, "bottles", ["7", "10", "7", "", "3+10"][i]) != "":
				return "Try %d was refused." % i
		return "" if is_equal_approx((GameClock.elapsed_days - start) * 24.0, 5.0) else "Five tries took %f h." % ((GameClock.elapsed_days - start) * 24.0))


## [state, job, value, where, whose words, what else is odd]
func test_every_refusal_is_free() -> String:
	return _with(func() -> String:
		var chair: Vector2 = PuckerCase.ODILE_AT
		var west: Vector2 = PuckerLake.GROOVES[0][2]
		var pan: Vector2 = _spot("pan", "")
		var far_pan: Vector2 = PuckerLook.PAN_AT + Vector2(0.0, PuckerCase.PAN_M + 0.1)
		var rows: Array = [
			["fished", "bottles", "3+7", chair, "not_host", "guest"], ["q1", "flow", "rust", west, "not_host", "guest"],
			["fished", "bottles", "3+7", chair, "players_only", "manager"], ["q1", "flow", "rust", west, "players_only", "manager"],
			["culprit", "pan", "", pan, "players_only", "manager"],
			["fished", "bottles", "3+7", chair + Vector2(3.1, 0.0), "too_far"], ["set", "lake_ph", "3.50", west, "too_far"],
			["sours", "culprit", "rust:100", west, "too_far"],
			["q1", "flow", "rust", west + Vector2(-3.1, 0.0), "stream_far"], ["q1", "flow", "clean", west, "stream_far"],
			["flows", "ph", "rust", chair, "stream_far"], ["culprit", "pan", "", far_pan, "pan_far"],
			["q1", "flow", "rust", west, "on_foot", "rover"], ["flows", "ph", "rust", west, "on_foot", "rover"],
			["culprit", "pan", "", pan, "on_foot", "rover"],
			["met", "bottles", "3+7", chair, "not_yet"], ["fished", "lake_ph", "3.50", chair, "not_yet"],
			["set", "flow", "rust", west, "not_asked", "closed"], ["q1", "ph", "rust", west, "not_yet"],
			["flows", "culprit", "rust:100", chair, "not_yet"], ["sours", "pan", "", pan, "not_yet"],
			["set", "bottles", "3+7", chair, "done_already"], ["q1", "lake_ph", "3.50", chair, "done_already"],
			["flows", "flow", "rust", west, "done_already"], ["q2", "pan", "", pan, "done_already"], ["q7", "culprit", "rust:100", chair, "done_already"],
			["fished", "bottles", "3+7+10", chair, "two_most"], ["fished", "bottles", "7+3", chair, "bad_value"], ["fished", "bottles", "4", chair, "bad_value"],
			["set", "lake_ph", "3.5", chair, "bad_value"], ["set", "lake_ph", "", chair, "bad_value"],
			["q1", "flow", "west", west, "bad_value"], ["q1", "flow", "", west, "bad_value"], ["culprit", "pan", "down", pan, "bad_value"],
			["sours", "culprit", "rust", chair, "bad_value"], ["sours", "culprit", "rust:99", chair, "bad_value"], ["sours", "culprit", "lake:100", chair, "bad_value"],
			["q1", "flow", "rust", west, "stream_twice", "", {"flows": ["rust"]}], ["flows", "ph", "rust", west, "stream_twice", "", {"sours": ["clean", "rust"]}],
			["fished", "bottles", "3+7", chair, "not_asked", "closed"], ["fished", "bottles", "7", chair, "not_asked", "closed"],
			["sours", "culprit", "rust:2", chair, "not_asked", "closed"], ["culprit", "pan", "", pan, "not_asked", "closed"],
			["culprit", "pan", "", PuckerLook.PAN_AT + Vector2(0.0, 1.9), "step_back"], ["culprit", "pan", "", pan, "step_back", "friend"],
			["fished", "drain", "", chair, "bad_job"], ["fished", "fished", "", chair, "bad_job"],
		]
		for row: Array in rows:
			var odd: String = row[5] if row.size() > 5 else ""
			var gs: State = _at(row[0], row[6] if row.size() > 6 else {})
			if odd == "closed":
				gs.quest_state.erase(UP)
				gs.quest_state.erase(TEN)
			_stand(gs, row[3])
			if odd == "rover":
				gs.walkers_node.out.erase(ME)
			elif odd == "friend":
				_stand(gs, PuckerLook.PAN_AT, "player_2")
			var told: Array[int] = []
			gs.pucker_changed.connect(func() -> void: told.append(1))
			var before: Dictionary = _save(gs)
			var now: float = GameClock.elapsed_days
			FarmCommands.guest = odd == "guest"
			var got: String = gs.pucker_do(row[1], row[2], State.MANAGER_ID if odd == "manager" else ME)
			FarmCommands.guest = false
			if got == "" or got != PuckerCase.line(row[4]):
				return "%s: got '%s', not '%s'." % [row, got, PuckerCase.line(row[4])]
			if _save(gs) != before or GameClock.elapsed_days != now or not told.is_empty():
				return "%s was refused and changed something." % [row]
		return "")


func test_the_pan_goes_down_once_the_place_is_clear() -> String:
	return _with(func() -> String:
		var gs: State = _at("culprit")
		_stand(gs, PuckerLook.PAN_AT, "player_2")
		if _do(gs, "pan") == "":
			return "The pan came down on somebody."
		_stand(gs, PuckerLook.PAN_AT + Vector2(PuckerCase.PAN_CLEAR_M + 0.1, 0.0), "player_2")
		return _step(gs, TEN, "pan", "", "q2"))


func test_which_fish_counts_and_when() -> String:
	return _with(func() -> String:
		# Before the quest and before meeting her: meeting her is enough, told once.
		var early: State = _farm(1)
		_log_fish(early, _odd_fish(), "player_2")
		early.update_quests()
		if early.pucker_stage != "none" or early.quest_state.has(UP):
			return "The fish alone moved the lake, or level 1 has the quest."
		var told: Array[int] = []
		early.pucker_changed.connect(func() -> void: told.append(1))
		if _do(early, "meet") != "" or early.pucker_stage != "fished" or told.size() != 1:
			return "Meeting her with a fish in a friend's log gave %s, told %d times." % [early.pucker_state, told.size()]
		if _do(early, "bottles", "3+7") != PuckerCase.line("not_asked"):
			return "The meter is there before the quest."
		early.lab_xp = early.xp_for_level(4)
		early.update_quests()
		if _entry(early, UP).get("steps_done") != ["met", "fished"]:
			return "The quest does not know what was done: %s." % _entry(early, UP)
		# A sold kind does not count; an odd one does, in the look and on a load.
		var gs: State = _farm()
		_do(gs, "meet")
		_log_fish(gs, _sold_fish())
		PuckerCase.landed(gs)
		gs.update_quests()
		if gs.pucker_stage != "met":
			return "A fish that is sold counted."
		_log_fish(gs, _odd_fish())
		var saved: Dictionary = _save(gs)
		var loaded: State = _load(saved)
		loaded.update_quests_on_load()
		gs.update_quests()
		return "" if gs.pucker_stage == "fished" and loaded.pucker_stage == "fished" else "The look gave %s and the load %s." % [gs.pucker_stage, loaded.pucker_stage])


func test_a_reeled_fish_counts_the_same_moment() -> String:
	return _with(func() -> String:
		var gs: State = _farm()
		gs.update_quests()
		_do(gs, "meet")
		_stand(gs, PuckerLook.DOCK_AT)
		gs._fish_bites[ME] = {"ok": true, "spot": "pucker_lake", "species": _odd_fish(), "name": "", "difficulty": 0.5, "level": 1,
			"t": Time.get_ticks_msec() - Fishing.MIN_REEL_MSEC - 1}
		var got: Dictionary = gs.fish_reel(700, ME)
		return "" if got.get("ok", false) and gs.pucker_stage == "fished" and "fished" in _entry(gs, UP)["steps_done"] else "The catch %s left %s." % [got, gs.pucker_state])


func test_the_gates() -> String:
	return _with(func() -> String:
		for row: Array in [[3, "none", false, false], [4, "none", true, false], [8, "q1", true, false], [9, "none", true, false], [9, "q1", true, true]]:
			var gs: State = _farm(row[0])
			gs.pucker_state = {"mark": row[1], "day": 1}
			gs.update_quests()
			if gs.quest_state.has(UP) != row[2] or gs.quest_state.has(TEN) != row[3]:
				return "Level %d at %s opened %s." % [row[0], row[1], gs.quest_state.keys().filter(func(id: String) -> bool: return id in [UP, TEN])]
		return "")


func test_old_saves_get_the_quest_on_load() -> String:
	return _with(func() -> String:
		for level: int in [3, 4]:
			var gs: State = _farm(level)
			gs.quests_known.assign(QuestEngine.all_ids())
			var saved: Dictionary = _save(gs)
			(saved["quests_known"] as Array).erase(UP)
			var loaded: State = _load(saved)
			loaded.update_quests_on_load()
			if loaded.quest_state.has(UP) != (level == 4):
				return "At level %d the load gave %s." % [level, loaded.quest_state.has(UP)]
		# Far along with neither quest known: both are done as soon as they are looked at.
		var far: State = _farm(9)
		far.pucker_state = {"mark": "q2", "day": 5}
		far.quests_known.assign(QuestEngine.all_ids())
		var old: Dictionary = _save(far)
		(old["quests_known"] as Array).erase(UP)
		(old["quests_known"] as Array).erase(TEN)
		var ahead: State = _load(old)
		ahead.update_quests_on_load()
		for id: String in [UP, TEN]:
			if int(_entry(ahead, id).get("done", -1)) < 0:
				return "%s is still to do on a farm at q2: %s." % [id, _entry(ahead, id)]
		return "" if PuckerCase.view(ahead.pucker_state)["page"] == "" else "The bench has a page at q2.")


func test_a_reload_in_the_middle_goes_on_from_there() -> String:
	return _with(func() -> String:
		var rows: Array = [
			["fished", [["bottles", "7"]], [["bottles", "3+7"]], "set"],
			["set", [["lake_ph", _lake("7", "10")]], [["lake_ph", _lake("3", "7")]], "q1"],
			["q1", [["flow", "clean"], ["flow", "rust"]], [["flow", "middling"]], "flows"],
			["flows", [["ph", "middling"]], [["ph", "rust"], ["ph", "clean"]], "sours"],
			["sours", [["culprit", "rust:20"]], [["culprit", "rust:100"]], "culprit"],
		]
		for row: Array in rows:
			var gs: State = _at(row[0])
			for step: Array in row[1]:
				if _do(gs, step[0], step[1]) != "":
					return "%s was refused before the save." % [step]
			var loaded: State = _load(_save(gs))
			if loaded == null:
				return "A farm at %s would not load." % gs.pucker_state
			loaded.update_quests_on_load()
			if loaded.pucker_state != gs.pucker_state or PuckerCase.view(loaded.pucker_state) != PuckerCase.view(gs.pucker_state):
				return "Saved %s, loaded %s." % [gs.pucker_state, loaded.pucker_state]
			if row[1][0][0] in ["flow", "ph"]:
				if _do(loaded, row[1][0][0], row[1][0][1]) != PuckerCase.line("stream_twice"):
					return "The loaded farm forgot a stream."
			elif PuckerCase.view(loaded.pucker_state)["hint"] == "":
				return "The hint was lost at %s." % row[0]
			# The save is a copy: going on with one leaves the other alone.
			var kept: Dictionary = gs.pucker_state.duplicate(true)
			for step: Array in row[2]:
				if _do(loaded, step[0], step[1]) != "":
					return "%s was refused after the load." % [step]
			if loaded.pucker_stage != row[3] or gs.pucker_state != kept:
				return "After the load %s became %s." % [row[0], loaded.pucker_state]
		return "")


func test_saves_that_cannot_be_are_refused() -> String:
	return _with(func() -> String:
		var bads: Array = [
			{"mark": "q1", "flows": ["rust", "rust"]}, {"mark": "q1", "flows": ["west"]}, {"mark": "q1", "flows": []}, {"mark": "q1", "flows": [1]},
			{"mark": "q1", "flows": "rust"}, {"mark": "q1", "flows": ["rust", "clean", "middling"]},
			{"mark": "flows", "flows": ["rust"]}, {"mark": "set", "flows": ["rust"]}, {"mark": "q1", "sours": ["rust"]},
			{"mark": "flows", "sours": ["rust", "clean", "middling"]}, {"mark": "sours", "sours": ["rust"]},
			{"mark": "fished", "miss": "all"}, {"mark": "fished", "miss": ""}, {"mark": "fished", "miss": 7}, {"mark": "fished", "miss": "rust_2"},
			{"mark": "set", "miss": "only_3"}, {"mark": "sours", "miss": "rust_100"}, {"mark": "met", "miss": "none"}, {"mark": "q1", "miss": "none"},
			{"mark": "q1", 3: "x"},
		]
		var good: Dictionary = _save(_farm())
		var gs: State = _farm()
		for bad: Dictionary in bads:
			bad["day"] = 2
			good["pucker_state"] = bad
			if gs.farm_from_dict(good.duplicate(true)) == "":
				return "%s was loaded." % bad
		for mark: String in PuckerCase.ORDER:
			if PuckerCase.problem({"mark": mark, "day": 2}) != "":
				return "An old save at %s is refused." % mark
			for miss: String in PuckerCase.MISSES.get(mark, []):
				if PuckerCase.problem({"mark": mark, "day": 2, "miss": miss}) != "":
					return "%s at %s is refused." % [miss, mark]
		return "")


func test_the_pages_give_nothing_away() -> String:
	return _with(func() -> String:
		var first: Dictionary = PuckerCase.view({"mark": "fished", "day": 1})
		var shown: Array = (first["rows"] as Array).map(func(row: Dictionary) -> String: return row["value"])
		if shown != ["%.2f" % _reads("3"), "%.2f" % _reads("7"), "%.2f" % _reads("10"), "%.2f" % _raw("meter/lake")] or not first["after"].is_empty():
			return "The first page should show the four raw readings only: %s." % [first]
		for with: Array in [["7", ""], ["3", "10"]]:
			var text: String = str(first)
			if _lake(with[0], with[1]) in text:
				return "The first page gives %s away." % _lake(with[0], with[1])
		if "%.2f" % _set_by(_reads("10"), "3", "7") in str(first):
			return "What the old bottle really is shows too early."
		var wrong: Dictionary = PuckerCase.view({"mark": "fished", "day": 1, "miss": "only_7"})
		var after: Array = (wrong["after"]["rows"] as Array).map(func(row: Dictionary) -> String: return row["value"])
		if after != ["3", "7", "10"].map(func(id: String) -> String: return "%.2f" % _set_by(_reads(id), "7")):
			return "After setting with the 7.00 the bottles read %s." % [after]
		var second: Dictionary = PuckerCase.view({"mark": "set", "day": 1})
		var now: Array = (second["rows"] as Array).map(func(row: Dictionary) -> String: return row["value"])
		if now != ["3", "7", "10"].map(func(id: String) -> String: return "%.2f" % _set_by(_reads(id), "3", "7")):
			return "The set meter reads the bottles as %s." % [now]
		var pages: Array[String] = ["fished", "set", "sours", "basket", "drops", "q4", "titrated", "dosed", "refuge", "q5", "drains", "q6", "poured"]
		if PuckerCase.view({"mark": "jars", "day": 1, "most": true}).page != "jars":
			return "Missing second jar after the pour."
		for mark: String in PuckerCase.ORDER:
			if PuckerCase.view({"mark": mark, "day": 1})["page"] != (mark if mark in pages else ""):
				return "The bench has the wrong page at %s." % mark
		return "" if (PuckerCase.view({"mark": "sours", "day": 1})["jars"] as Array).filter(func(jar: Dictionary) -> bool: return jar["mark"] != "").size() == 3 else "The three streams are not on the jars.")


func test_the_shore_offers_only_what_is_left() -> String:
	return _with(func() -> String:
		var gs: State = _at("q1", {"flows": ["rust"]})
		if not PuckerCase.use_at(gs, _spot("flow", "rust")).is_empty() or PuckerCase.use_at(gs, _spot("flow", "clean")).get("value") != "clean":
			return "At q1 the shore offers the wrong streams."
		if not PuckerCase.use_at(gs, PuckerCase.ODILE_AT).is_empty() or not PuckerCase.use_at(gs, _spot("pan", "")).is_empty():
			return "Something is offered by the chair or at the pan's place at q1."
		var ready: State = _at("culprit")
		# The pan's place reaches as far as the Rust, so there E is the pan too, never the bucket.
		if PuckerCase.use_at(ready, _spot("pan", "")).get("job") != "pan" or PuckerCase.use_at(ready, _spot("flow", "rust")).get("job", "pan") != "pan":
			return "At culprit the pan should be offered."
		if not PuckerCase.use_at(ready, _spot("flow", "clean")).is_empty() or not PuckerCase.use_at(ready, _spot("flow", "middling")).is_empty():
			return "At culprit only the pan should be offered."
		ready.quest_state.erase(TEN)
		return "" if PuckerCase.use_at(ready, _spot("pan", "")).is_empty() else "The pan is offered with no quest.")


## The steps send you to the mouths, so the bucket and the meter go in there and all the way up
## to the middle of the stream. No spot belongs to two streams.
func test_a_stream_can_be_read_from_its_mouth_up() -> String:
	return _with(func() -> String:
		for at: Array in [["rust", 0], ["clean", 1], ["middling", 2]]:
			var groove: Array = PuckerLake.GROOVES[at[1]]
			for stand: Vector2 in [groove[0], groove[0].lerp(groove[1], 0.5), groove[1], groove[1].lerp(groove[2], 0.5), groove[2]]:
				for job: String in ["flow", "ph"]:
					var gs: State = _at("q1" if job == "flow" else "flows")
					if PuckerCase.use_at(gs, stand).get("value") != at[0]:
						return "The %s stream is not offered for %s at %s." % [at[0], job, stand]
					_stand(gs, stand)
					if not gs.pucker_do(job, at[0], ME) in ["", null]:
						return "The %s stream refused %s at %s." % [at[0], job, stand]
		return "")
