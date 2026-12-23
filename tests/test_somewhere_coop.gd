extends "res://tests/coop_net.gd"
## Somewhere to Be over a real connection (slice 473): guests do any step through the host, which
## checks and keeps it.

const SEED: int = 473
const Case: GDScript = preload("res://tests/test_somewhere_case.gd")
const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")

var _host_end: Node
var _host_sync: Node
var _syncs: Array[Node] = []
var _walkers: Array[Node] = []
var _stopped: Array[String] = []
var _days: Dictionary = {}
var _now: int = 0


func _both(done: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + 3000
	var ok: bool = false
	while not ok and Time.get_ticks_msec() < deadline:
		FarmCommands.guest = false
		_host_end.poll()
		var host_day: float = GameClock.elapsed_days
		FarmCommands.guest = true
		for end: Node in _sessions:
			if end != _host_end:
				GameClock.elapsed_days = _days.get(end, host_day)
				end.poll()
				_days[end] = GameClock.elapsed_days
		FarmCommands.guest = false
		GameClock.elapsed_days = host_day
		ok = done.call()
		OS.delay_msec(1)
	return ok


func _watch(end: Node) -> Node:
	var sync: Node = SyncScript.new()
	var farm: GameStateScript = end.commands.state
	sync.start(end, farm)
	sync.stopped.connect(func(message: String) -> void: _stopped.append(message))
	_syncs.append(sync)
	var walkers: Node = WalkersScript.new()
	walkers.start(end, farm, null)
	farm.walkers_node = walkers
	end.commands.walkers = walkers
	_walkers.append(walkers)
	return sync


func _join() -> Node:
	var end: Node = _session()
	var sync: Node = _watch(end)
	end.join(LOCAL, _host_end.port())
	return end if _both(func() -> bool: return sync.has_farm()) else null


func _play(body: Callable) -> String:
	var held_guest: bool = FarmCommands.guest
	var held_day: float = GameClock.elapsed_days
	var held_speed: float = GameClock.seconds_per_day
	var held_paused: bool = GameClock.paused
	var held_waits: bool = GameClock.morning_waits
	var held_open: bool = SaveGame.farm_open
	var held_players: Array[String] = CoopSession.players.duplicate()
	var held_beds: Array[String] = CoopBeds.in_bed.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)  # [PLACEHOLDER] test clock
	GameClock.morning_waits = false
	GameClock.paused = true
	SaveGame.farm_open = false
	FarmCommands.guest = false
	_host_end = _host()
	_host_sync = _watch(_host_end)
	var farm: GameStateScript = _host_end.commands.state
	farm.set_world_seed(SEED)
	farm.reset_credibility()
	farm.steering.error = 0.0
	var guest: Node = _join()
	var problem: String = "The guest got no farm: %s" % [_stopped]
	if guest != null:
		CoopSession.players.assign(_host_end.players)
		var result: Variant = body.call(farm, guest)
		problem = result if result is String else "The test stopped early."
	if problem == "" and not _stopped.is_empty():
		problem = "A guest dropped: %s" % [_stopped]
	for node: Node in _walkers + _syncs:
		node.free()
	_walkers.clear()
	_syncs.clear()
	_days.clear()
	_stopped.clear()
	problem = _finish(problem)
	CoopSession.players.assign(held_players)
	CoopBeds.in_bed.assign(held_beds)
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held_day
	GameClock.seconds_per_day = held_speed
	GameClock.paused = held_paused
	GameClock.morning_waits = held_waits
	SaveGame.farm_open = held_open
	return problem


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	var got: Array = _request(end, action, args)
	if not _both(func() -> bool: return not got.is_empty()):
		return "No answer to %s." % action
	return got[0]


## "" when the host took it, else what it said.
func _does(end: Node, action: StringName, args: Array = []) -> String:
	var answer: Variant = _ask(end, action, args)
	if not answer is Dictionary or not answer.has("ok"):
		return "%s answered %s." % [action, answer]
	var keys: Array = answer.keys()
	keys.sort()
	if keys != ["line", "ok"]:
		return "%s answered more than a line: %s" % [action, keys]
	return "" if answer.ok else "%s: %s" % [action, answer.line]


func _same(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.second_state == farm.second_state and copy.quest_state == farm.quest_state)


func _walk(end: Node, at: Vector2) -> void:
	_host_end.commands.walkers.stand((end.commands.state as GameStateScript).local_player_id, Vector3(at.x, 0.0, at.y))


func _ask_for_it(farm: GameStateScript) -> void:
	Case._cave_done(farm)
	if QuestEngine.update(farm, farm.players_present(), true, {}, SomewhereCase.QUESTS):
		farm.quests_changed.emit()


func _book(farm: Node) -> Dictionary:
	return SomewhereCase.of(farm.second_state)


## One step by `end`, the right one for where the story is. "" when the host took it.
func _step(end: Node, farm: GameStateScript, choice: String) -> String:
	_walk(end, SomewhereCase.spot_at("ondine"))
	match farm.somewhere_stage:
		"":
			return _does(end, &"somewhere_talk")
		"talked":
			var part: String = Case._missing(farm)
			_walk(end, SomewhereCase.spot_at(SomewhereCase.WHO[part]))
			return _does(end, &"somewhere_collect", [part])
		"budget":
			return _does(end, &"somewhere_total", [Case._answer()])
		"answered":
			return _does(end, &"somewhere_improve", ["stars"])
		"stone":
			_walk(end, SomewhereCase.STONE_AT)
			return _does(end, &"somewhere_stone")
		"choice":
			return _does(end, &"somewhere_choose", [choice])
	return "Nothing to do at '%s'." % farm.somewhere_stage


## Plays it through with `ends` taking turns, then the morning and a line by phone.
func _through(farm: GameStateScript, guest: Node, ends: Array, choice: String) -> String:
	var copy: GameStateScript = guest.commands.state
	_ask_for_it(farm)
	if not _same(guest) or not SomewhereCase.open(copy):
		return "The guest should see Ondine ask."
	var turn: int = 0
	while farm.somewhere_stage != "waiting":
		var stage: String = farm.somewhere_stage
		var why: String = _step(ends[turn % ends.size()], farm, choice)
		if why != "":
			return "Turn %d at '%s': %s" % [turn, stage, why]
		turn += 1
		if not _same(guest):
			return "The guest fell behind at '%s'." % stage
		if turn > 20:
			return "It should not take twenty turns."
	if copy.somewhere_stage != "waiting":
		return "Both should be waiting for the morning."
	var start: float = GameClock.elapsed_days
	GameClock.elapsed_days = start + 1.0
	if not SomewhereCase.dawn(farm, GameClock.get_day_index()) or not _same(guest):
		return "The morning should come for both."
	GameClock.elapsed_days = start + 3.0
	SomewhereCase.dawn(farm, GameClock.get_day_index())
	if not _same(guest):
		return "The guest missed the first line."
	if copy.somewhere_stage != "done" or str(_book(copy).choice) != choice or int(copy.quest_state[SomewhereCase.QUEST_ID].done) < 0:
		return "The guest should see how it ended: %s" % [_book(copy)]
	if SomewhereCase.kept_lines(copy.second_state).size() != 1 or copy.phone_log != farm.phone_log:
		return "The guest should have the line too."
	return SomewhereCase.problem(copy.second_state[SomewhereCase.KEY])


func test_guest_plays_it_all_and_goes() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [guest], "go"))


func test_guest_plays_it_all_and_stays() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [guest], "stay"))


func test_turns_with_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [guest, _host_end], "go"))


func test_turns_the_other_way() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [_host_end, guest], "stay"))


func test_the_host_checks_a_guest_too() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ask_for_it(farm)
		_walk(guest, SomewhereCase.spot_at("ondine") + Vector2(30.0, 30.0))
		var before: float = GameClock.elapsed_days
		if _does(guest, &"somewhere_talk") == "" or farm.somewhere_stage != "" or GameClock.elapsed_days != before:
			return "A guest far from Ondine is refused, and it costs nothing."
		_walk(guest, SomewhereCase.spot_at("ondine"))
		if _does(guest, &"somewhere_talk") != "":
			return "A guest beside Ondine may talk."
		for part: String in SomewhereCase.PARTS:
			_walk(guest, SomewhereCase.spot_at(SomewhereCase.WHO[part]))
			if _does(guest, &"somewhere_collect", [part]) != "":
				return "A guest may collect " + part
		_walk(guest, SomewhereCase.spot_at("ondine"))
		var state: Dictionary = farm.second_state.duplicate(true)
		for bad: Array in [[&"somewhere_total", ["5.6"]], [&"somewhere_total", []], [&"somewhere_total", [-1.0]], [&"somewhere_total", [999.0]],
				[&"somewhere_improve", ["stars"]], [&"somewhere_stone", []], [&"somewhere_choose", ["go"]], [&"somewhere_choose", [1]],
				[&"somewhere_collect", [1]], [&"somewhere_collect", ["stars"]], [&"somewhere_talk", [1]]]:
			if _does(guest, bad[0], bad[1]) == "" or farm.second_state != state or GameClock.elapsed_days != before:
				return "This should be refused and cost nothing: %s" % [bad]
		var wrong: Variant = _ask(guest, &"somewhere_total", [8.1])
		if not wrong is Dictionary or not wrong.ok or wrong.line != SomewhereCase.wrong_hint(8.1) or GameClock.elapsed_days <= before:
			return "A guest's wrong total should get the hint and cost the farm a little time: %s" % [wrong]
		return ""
	)


func test_late_guest_joins_in_the_middle() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ask_for_it(farm)
		for i: int in 3:
			var why: String = _step(guest, farm, "go")
			if why != "":
				return why
		var late: Node = _join()
		if late == null:
			return "The late guest got no farm."
		CoopSession.players.assign(_host_end.players)
		var copy: GameStateScript = late.commands.state
		if copy.second_state != farm.second_state or copy.somewhere_stage != "talked" or (_book(copy).heard as Array).size() != 2:
			return "The late guest should see what has been gathered."
		var why: String = _step(late, farm, "go")
		if why != "" or not _same(late) or not _same(guest) or guest.commands.state.somewhere_stage != "budget":
			return "The late guest's step should reach everyone: " + why
		return ""
	)


## Both ends' requests are on the wire before the host reads either. Their answers, or [] if one is lost.
func _race(one: Node, two: Node, action: StringName, first_args: Array = [], second_args: Array = []) -> Array:
	var first: Array = _request(one, action, first_args)
	var second: Array = _request(two, action, second_args)
	if not _both(func() -> bool: return not first.is_empty() and not second.is_empty()):
		return []
	return [first[0], second[0]]


func test_two_guests_at_once_and_each_step_counts_once() -> String:
	return _play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_host_end.players)
		_ask_for_it(farm)
		var won: Callable = func(said: Dictionary) -> bool: return said.ok
		var both_at: Callable = func(at: Vector2) -> void:
			_walk(one, at)
			_walk(two, at)
		both_at.call(SomewhereCase.spot_at("ondine"))
		if _race(one, two, &"somewhere_talk").filter(won).size() != 1:
			return "One of two asks should start it."
		for part: String in SomewhereCase.PARTS:
			both_at.call(SomewhereCase.spot_at(SomewhereCase.WHO[part]))
			if _race(one, two, &"somewhere_collect", [part], [part]).filter(won).size() != 1:
				return "Each give or take is collected once: " + part
		both_at.call(SomewhereCase.spot_at("ondine"))
		var total: Array = [Case._answer()]
		if _race(one, two, &"somewhere_total", total, total).filter(won).size() != 1:
			return "Two right totals at once should count once."
		if _race(one, two, &"somewhere_improve", ["stars"], ["stars"]).filter(won).size() != 1:
			return "Two right picks at once should count once."
		both_at.call(SomewhereCase.STONE_AT)
		if _race(one, two, &"somewhere_stone").filter(won).size() != 1:
			return "The stone is set once."
		both_at.call(SomewhereCase.spot_at("ondine"))
		var said: Array = _race(one, two, &"somewhere_choose", ["stay"], ["go"])
		if said.filter(won).size() != 1 or not said[0].ok or str(_book(farm).choice) != "stay" or farm.somewhere_stage != "waiting":
			return "The first choice to reach the host stands, and only that one: %s" % [said]
		if not _same(one) or not _same(two) or str(_book(two.commands.state).choice) != "stay":
			return "Both should see the one choice."
		return SomewhereCase.problem(farm.second_state[SomewhereCase.KEY])
	)


func test_the_new_commands_are_on_foot_and_listed() -> String:
	for action: StringName in [&"somewhere_talk", &"somewhere_collect", &"somewhere_total", &"somewhere_improve", &"somewhere_stone", &"somewhere_choose"]:
		if action not in FarmCommands.ACTIONS or action not in CoopWalkers.ON_FOOT:
			return "%s should be a command, and one for players on foot." % action
	return ""
