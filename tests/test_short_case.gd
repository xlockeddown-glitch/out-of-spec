extends RefCounted
## Short Measure (slice 407): the readings, the proof, both endings, saves and bad states.

const First: GDScript = preload("res://tests/test_barrel_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
var _first: First = First.new()


## A run just after the drum of `round_no` was sold, as the farm saves it.
static func sold_run(round_no: int) -> Dictionary:
	return { "phase": "rest", "round": round_no, "valve": 0, "trim": 0.0, "dial": 0.0, "ref": -1.0, "last": "sold", "drum_at": "",
		"stamp": 0.0, "rest_day": 9, "sheet": MarmaladeRun.sheet_for(400.0, 400.0, 0.05) }


func _with_farm(body: Callable) -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		farm.marmalade_state = sold_run(2)
		_stand(walkers, ShortCase.SPOT)
		return body.call(farm, walkers))


func _stand(walkers: Node, at: Vector2) -> void:
	walkers.stand(HOST, Vector3(at.x, 0.0, at.y))


## All of it up to naming the fault.
func _prove(farm: Node) -> String:
	for answer: Dictionary in [farm.short_hear(), farm.short_weigh("own", "check"), farm.short_weigh("own", "half"), farm.short_weigh("bnh", "half"),
			farm.short_weigh("own", "full"), farm.short_weigh("bnh", "full"), farm.short_read()]:
		if not answer.ok:
			return answer.line
	return ""


func test_the_readings_and_what_the_gaps_are_worth() -> String:
	for row: Array in [["bnh", 20, 20], ["bnh", 50, 50], ["bnh", 200, 190], ["bnh", 400, 385], ["own", 50, 50], ["own", 200, 200], ["own", 400, 400]]:
		if ShortCase.reads(row[0], row[1]) != float(row[2]):
			return "%s kg on %s should read %s, not %s." % [row[1], row[0], row[2], ShortCase.reads(row[0], row[1])]
	if ShortCase.gap("half") != 10.0 or ShortCase.gap("full") != 15.0 or absf(ShortCase.gap_u() - 2.944) > 0.001:
		return "Wrong gaps or uncertainty."
	if ShortCase.gap("half") <= ShortCase.gap_u() or ShortCase.gap("full") <= ShortCase.gap("half"):
		return "Both gaps must be more than their uncertainty, and grow with the load."
	return "" if ShortCase.gap("check") == 0.0 else "The stamped weight must show no gap."


## The first tank went to Roz. A drum on the pad or in the tank is not sold yet.
func test_two_drums_sold_opens_it() -> String:
	return _with_farm(func(farm: Node, _walkers: Node) -> String:
		for row: Array in [["fill", 1, 0], ["rest", 1, 1], ["fill", 2, 1], ["drum", 2, 1], ["rest", 2, 2], ["fill", 3, 2]]:
			farm.marmalade_state = { "phase": row[0], "round": row[1] }
			if ShortCase.drums_sold(farm) != row[2] or (farm.short_stage == "ready") != (row[2] >= 2) or farm.short_hear().ok != (row[2] >= 2):
				return "Wrong count or gate at %s." % [row]
			farm.short_state = ShortCase.clean()
		farm.marmalade_state = {}
		return "" if farm.short_stage == "" and not farm.short_hear().ok else "Nothing sold, nothing to ask.")


func test_the_50_kg_check_never_counts_as_proof() -> String:
	return _with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.short_hear()
		farm.short_read()
		farm.short_weigh("own", "check")
		var said: String = farm.short_weigh("bnh", "check").line
		if said != "The meter agrees at 50 kg. An error of 4 % would be 2 kg here, and it reads in steps of 5 kg. This check can't show it either way.":
			return "The check should say why it settles nothing: " + said
		if farm.short_stage != "scale" or farm.short_name("percent").ok or farm.short_name("percent").line != said:
			return "The 50 kg check alone named the fault."
		# One real load and the check are still not two loads.
		farm.short_weigh("own", "full")
		farm.short_weigh("bnh", "full")
		if farm.short_stage != "scale" or farm.short_name("percent").line != ShortCase.line("need_two"):
			return "The check must not stand in for the second load."
		farm.short_weigh("own", "half")
		farm.short_weigh("bnh", "half")
		return "" if farm.short_stage == "weighed" and farm.short_name("percent").ok else "Two loads and the print should prove it.")


func test_each_job_waits_its_turn() -> String:
	return _with_farm(func(farm: Node, walkers: Node) -> String:
		if farm.short_weigh("own", "check").ok or farm.short_read().ok or farm.short_name("percent").ok or farm.short_settle("quiet").ok:
			return "Bram has to be asked first."
		_stand(walkers, ShortCase.SPOT + Vector2.RIGHT * (ShortCase.REACH_M + 0.5))
		if farm.short_hear().ok:
			return "Too far away to ask."
		_stand(walkers, ShortCase.SPOT)
		farm.short_hear()
		if farm.short_weigh("own", "full").ok or farm.short_weigh("own", "nothing").ok or farm.short_weigh("roz", "full").ok:
			return "Bram's scale needs its check, and only real scales and loads count."
		_prove(farm)
		if farm.short_settle("quiet").ok or farm.short_name("magic").ok:
			return "Name a real fault before settling."
		farm.short_name("percent")
		if farm.short_settle("loudly").ok or not farm.short_settle("quiet").ok or farm.short_settle("vance").ok:
			return "One real ending, once."
		return "")


func test_wrong_answers_cost_time_and_help() -> String:
	return _with_farm(func(farm: Node, _walkers: Node) -> String:
		_prove(farm)
		var hints: Array[String] = []
		for fault: String in ShortCase.FAULTS.filter(func(id: String) -> bool: return id != "percent"):
			var before: float = GameClock.elapsed_days
			var answer: Dictionary = farm.short_name(fault)
			var spent: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
			if answer.ok or farm.short_state.fault or absf(spent - ShortCase.hours_for("wrong")) > 0.001 or answer.line == "" or answer.line in hints:
				return "%s should cost a little time and give its own hint: %s" % [fault, answer.line]
			hints.append(answer.line)
		return "" if farm.short_name("percent").ok else "A wrong answer must never close the right one.")


func test_a_repeat_costs_no_time() -> String:
	return _with_farm(func(farm: Node, _walkers: Node) -> String:
		_prove(farm)
		var before: float = GameClock.elapsed_days
		var state: Dictionary = farm.short_state.duplicate(true)
		if _prove(farm) != "" or GameClock.elapsed_days != before or farm.short_state != state:
			return "Doing it again should read the same and take no time."
		return "")


func test_too_late_costs_nothing_and_shuts_nothing() -> String:
	return _with_farm(func(farm: Node, _walkers: Node) -> String:
		var why: String = ""
		farm.short_hear()
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 5.9)
		var late: float = GameClock.elapsed_days
		var heard: Dictionary = farm.short_state.duplicate(true)
		if farm.short_weigh("own", "check").line != GameState.NO_TIME_TONIGHT or farm.short_state != heard or GameClock.elapsed_days != late:
			why = "Weighing too late should do nothing and say why."
		GameClock.morning_waits = false
		_prove(farm)
		GameClock.morning_waits = true
		GameClock.elapsed_days = late
		if why == "" and (farm.short_name("fixed").line != GameState.NO_TIME_TONIGHT or GameClock.elapsed_days != late):
			why = "A wrong name too late should do nothing and say why."
		if why == "" and not farm.short_name("percent").ok:
			why = "The right name takes no time, so it is never too late."
		GameClock.morning_waits = false
		return why)


## Bram is paid, not the player.
func test_neither_ending_pays_the_player() -> String:
	for way: String in ShortCase.ENDINGS:
		var why: String = _with_farm(func(farm: Node, _walkers: Node) -> String:
			var credits: Variant = farm.credits
			var said: String = _prove(farm)
			if said != "":
				return said
			farm.short_name("percent")
			if not farm.short_settle(way).ok or farm.short_stage != way or farm.credits != credits:
				return "%s should settle it and leave the player's credits alone." % way
			if not QuestEngine.is_done(farm, "short_measure") or farm.credits != credits:
				return "The quest should be done, for 0 CR."
			var today: int = GameClock.get_day_index()
			var wait: int = 1 if way == "quiet" else 3
			if ShortCase.bench_here(farm.short_state, today + wait - 1) or not ShortCase.bench_here(farm.short_state, today + wait):
				return "The bench should come %d days on." % wait
			return "")
		if why != "":
			return why
	return ""


func test_the_quest_pays_no_credits() -> String:
	for quest: Dictionary in QuestEngine.quests():
		if quest["id"] == "short_measure":
			if QuestEngine.data_problem(quest) != "" or (quest["rewards"] as Dictionary).has("credits"):
				return "The quest is not valid or pays credits: " + QuestEngine.data_problem(quest)
			return ""
	return "The quest is not in the book."


func test_save_load_and_older_saves() -> String:
	return _with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.marmalade_state = {}  # The runs have their own save tests.
		for way: String in ShortCase.ENDINGS:
			farm.short_state = _settled(way)
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			farm.short_state = ShortCase.clean()
			var why: String = farm.farm_from_dict(saved)
			if why != "" or farm.short_state != _settled(way) or farm.short_stage != way:
				return "It should load as it was saved: " + why
			saved.erase("short_state")
			why = farm.farm_from_dict(saved)
			if why != "" or farm.short_state != ShortCase.clean():
				return "A save from before this must load clean: " + why
		return "")


## The farm may be saved after any step, and the job goes on from there.
func test_every_step_saves_and_goes_on() -> String:
	return _with_farm(func(farm: Node, walkers: Node) -> String:
		var steps: Array[Callable] = [farm.short_hear, farm.short_weigh.bind("own", "check"), farm.short_weigh.bind("own", "half"),
			farm.short_weigh.bind("bnh", "half"), farm.short_weigh.bind("own", "full"), farm.short_weigh.bind("bnh", "full"),
			farm.short_read, farm.short_name.bind("percent"), farm.short_settle.bind("vance")]
		for i: int in steps.size():
			if not steps[i].call().ok:
				return "Step %d should work after a load." % i
			var state: Dictionary = farm.short_state.duplicate(true)
			var stage: String = farm.short_stage
			farm.marmalade_state = {}  # The runs have their own save tests.
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			farm.short_state = ShortCase.clean()
			var why: String = farm.farm_from_dict(saved)
			if why != "" or farm.short_state != state or farm.short_stage != stage:
				return "Step %d should load as it was saved: %s" % [i, why]
			_stand(walkers, ShortCase.SPOT)
		return "")


static func _settled(way: String) -> Dictionary:
	return { "heard": true, "own": ["check", "half", "full"], "bnh": ["full", "half"], "read": true, "fault": true, "ending": way, "bench_day": 9 }


func test_bad_states_are_refused() -> String:
	var good: Dictionary = _settled("quiet")
	if ShortCase.problem(good) != "" or ShortCase.problem(ShortCase.clean()) != "":
		return "The good states must pass."
	var bad: Array = [null, [], {}, "x", good.merged({ "more": 1 })]
	for key: String in good:
		var less: Dictionary = good.duplicate(true)
		less.erase(key)
		bad.append(less)
		bad.append(good.merged({ key: 1.5 }, true))
	for change: Dictionary in [{ "own": ["half", "check", "full"] }, { "own": ["check", "check", "full"] }, { "own": ["check", "half", "tin"] }, { "bnh": ["check", 1] },
			{ "bnh": ["check", "full"] }, { "heard": false }, { "read": false }, { "fault": false }, { "ending": "loud" }, { "ending": "" },
			{ "bench_day": -1 }, { "bench_day": ShortCase.DAY_MAX + 1 }]:
		bad.append(good.merged(change, true))
	bad.append(ShortCase.clean().merged({ "read": true }, true))
	for raw: Variant in bad:
		if ShortCase.problem(raw) == "":
			return "Accepted: %s" % [raw]
	return _with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.marmalade_state = {}
		var saved: Dictionary = farm.farm_to_dict()
		for raw: Variant in bad:
			if farm.farm_from_dict(saved.merged({ "short_state": raw }, true)) == "" or farm.short_state != ShortCase.clean():
				return "Loaded: %s" % [raw]
		return "")


func test_only_plain_actions_may_be_asked() -> String:
	for row: Array in [[&"short_hear", []], [&"short_weigh", ["bnh", "half"]], [&"short_read", []], [&"short_name", ["percent"]], [&"short_settle", ["vance"]]]:
		if FarmCommands.problem(row[0], row[1]) != "" or row[0] not in CoopWalkers.ON_FOOT:
			return "%s should be allowed, on foot." % row[0]
		if FarmCommands.problem(row[0], row[1] + [HOST]) == "":
			return "%s must refuse a player named by the asker." % row[0]
	return ""
