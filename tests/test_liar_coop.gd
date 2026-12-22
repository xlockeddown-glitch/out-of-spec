extends "res://tests/coop_net.gd"
## The Kindest Liar over a real connection (slice 456). A guest reads the page, takes readings,
## asks and chooses through the host, and never holds the number Ballast divides by.

const SEED: int = 456
const Case: GDScript = preload("res://tests/test_liar_case.gd")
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


func _walk(who: String, at: Vector2) -> void:
	_host_end.commands.walkers.stand(who, Vector3(at.x, 0.0, at.y))



func _ask_for_it(farm: GameStateScript) -> void:
	Case._part_three_done(farm)
	if QuestEngine.update(farm, farm.players_present(), true, {}, LiarCase.QUESTS):
		farm.quests_changed.emit()


func _sent(farm: GameStateScript) -> String:
	return var_to_str(SaveGame.from_bytes(FarmSync.capture(farm), "sync"))


## The guest holds no secret, and until Ballast owns up the host sends the same farm whatever
## number Ballast really divides by.
func _secret_hidden(farm: GameStateScript, guest: Node, owned: bool = false) -> String:
	if not (guest.commands.state as GameStateScript).second_secret.is_empty():
		return "The guest's copy holds Ballast's secret."
	if not farm.second_secret.has(LiarCase.KEY):
		return "The host should have drawn Ballast's number by now."
	var sent: String = _sent(farm)
	if sent.contains("second_secret") or sent.contains("\"salt\"") or not sent.contains("second_state"):
		return "The sync sends the secret, or not the page."
	var real: Dictionary = farm.second_secret
	var mine: Dictionary = real[LiarCase.KEY]
	for factor: float in [LiarCase.FACTOR_MIN, LiarCase.FACTOR_MAX]:
		farm.second_secret = real.merged({ LiarCase.KEY: mine.merged({ "factor": factor, "page": int(mine.page) + 7, "reads": int(mine.reads) + 3 }, true) }, true)
		var other: String = _sent(farm)
		farm.second_secret = real
		if other != sent:
			return "What the host sends should be the same whatever Ballast's number is."
	if not owned and float((guest.commands.state as GameStateScript).second_state[LiarCase.KEY].factor) != 0.0:
		return "The guest has the number before Ballast said it."
	return ""


func _book(farm: Node) -> Dictionary:
	return LiarCase.of(farm.second_state)


## One step by `end`, the right one for where the log is. "" when the host took it.
func _step(end: Node, farm: GameStateScript, choice: String) -> String:
	match farm.liar_stage:
		"":
			return _does(end, &"liar_take")
		"page":
			return _does(end, &"liar_count", [Case._counted(end.commands.state)])
		"readings":
			if (_book(farm).reads as Array).size() < LiarCase.READS_MIN + 1:
				return _does(end, &"liar_read")
			return _does(end, &"liar_factor", [Case._dialled(end.commands.state)])
		"found":
			return _does(end, &"liar_ask")
		"owned":
			return _does(end, &"liar_choose", [choice])
	return "Nothing to do at '%s'." % farm.liar_stage


## Plays it through with `ends` taking turns. Every end works from its own copy of the farm.
func _through(farm: GameStateScript, guest: Node, ends: Array, choice: String) -> String:
	var copy: GameStateScript = guest.commands.state
	_ask_for_it(farm)
	if not _same(guest) or not LiarCase.open(copy):
		return "The guest should see Ondine ask."
	for end: Node in [_host_end, guest]:
		_walk((end.commands.state as GameStateScript).local_player_id, LiarCase.AT + Vector2(0.6, -0.4))
	var turn: int = 0
	var doers: Dictionary = {}
	while farm.liar_stage not in ["waiting", "done"]:
		var end: Node = ends[turn % ends.size()]
		var stage: String = farm.liar_stage
		var why: String = _step(end, farm, choice)
		if why != "":
			return "Turn %d at '%s': %s" % [turn, stage, why]
		doers[end] = true
		turn += 1
		if not _same(guest):
			return "The guest fell behind at '%s'." % stage
		if stage in ["", "page", "readings"]:
			why = _secret_hidden(farm, guest)
			if why != "":
				return "At '%s': %s" % [stage, why]
		if turn > 40:
			return "It should not take forty turns."
	if doers.size() != ends.size():
		return "Everybody should have had a turn."
	if choice == "morning":
		if copy.liar_stage != "waiting" or LiarCase.done(farm):
			return "Both should be waiting for the morning."
		GameClock.elapsed_days += 1.0
		if not LiarCase.dawn(farm, GameClock.get_day_index()) or not _same(guest):
			return "The morning should come for both."
	var mine: Dictionary = _book(copy)
	if copy.liar_stage != "done" or str(mine.choice) != choice or float(mine.factor) != float(farm.second_secret[LiarCase.KEY].factor):
		return "The guest should see how it ended: %s" % [mine]
	if int(copy.quest_state[LiarCase.QUEST_ID].done) < 0 or LiarCase.problem(copy.second_state[LiarCase.KEY]) != "":
		return "The guest's quest should be done and sound."
	if LiarCase.view(copy) != LiarCase.view(farm) or LiarCase.board_line(mine) != LiarCase.board_line(_book(farm)):
		return "Both should see the same log and the same board."
	return _secret_hidden(farm, guest, true)


func test_guest_plays_it_all_and_tells_the_captain() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [guest], "now"))


func test_guest_plays_it_all_and_lets_ballast_tell_her() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [guest], "morning"))


func test_half_each_and_the_host_tells_the_captain() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [guest, _host_end], "now"))


func test_half_each_and_the_guest_lets_ballast_tell_her() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [_host_end, guest], "morning"))


func test_the_host_checks_a_guest_too() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ask_for_it(farm)
		var gid: String = (guest.commands.state as GameStateScript).local_player_id
		_walk(gid, LiarCase.AT + Vector2(LiarCase.REACH_M + 2.0, 0.0))
		if _does(guest, &"liar_take") == "" or farm.liar_stage != "":
			return "A guest far from Ballast gets no page."
		_walk(gid, LiarCase.AT)
		if _does(guest, &"liar_take") != "" or not _same(guest):
			return "A guest beside Ballast should get the page."
		for bad: Array in [[&"liar_count", [-3]], [&"liar_count", [2.5]], [&"liar_count", ["ten"]], [&"liar_count", []], [&"liar_factor", [3.0]],
				[&"liar_read", []], [&"liar_ask", []], [&"liar_choose", ["now"]], [&"liar_choose", [1]], [&"liar_take", [1]]]:
			if _does(guest, bad[0], bad[1]) == "" or farm.liar_stage != "page" or int(_book(farm).tries) != 0:
				return "This should be refused and cost nothing: %s" % [bad]
		var before: float = GameClock.elapsed_days
		var wrong: Variant = _ask(guest, &"liar_count", [LiarCase.LINES])
		if not wrong is Dictionary or not wrong.ok or wrong.line != LiarCase.line("miss_count_high") or GameClock.elapsed_days <= before:
			return "A guest's wrong count should get the hint and cost the farm a little time: %s" % [wrong]
		if not _same(guest) or str(_book(guest.commands.state).miss) != "count_high":
			return "The guest should see the hint."
		return _secret_hidden(farm, guest)
	)


func test_late_guest_sees_the_page_and_never_the_secret() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ask_for_it(farm)
		var hid: String = farm.local_player_id
		_walk(hid, LiarCase.AT)
		farm.liar_take(hid)
		farm.liar_count(Case._counted(farm), hid)
		for i: int in 3:
			farm.liar_read(hid)
		var late: Node = _join()
		if late == null:
			return "The late guest got no farm."
		CoopSession.players.assign(_host_end.players)
		var copy: GameStateScript = late.commands.state
		if copy.second_state != farm.second_state or (_book(copy).reads as Array).size() != 3 or copy.liar_stage != "readings":
			return "The late guest should see the page and the readings as they are."
		_walk(copy.local_player_id, LiarCase.AT)
		var why: String = _does(late, &"liar_read")
		if why != "" or not _same(late) or not _same(guest) or (_book(guest.commands.state).reads as Array).size() != 4:
			return "The late guest's reading should reach everyone: " + why
		why = _secret_hidden(farm, late)
		return why if why != "" else _secret_hidden(farm, guest)
	)


## Both ends' requests are on the wire before the host reads either. Their answers, or [] if one is lost.
func _race(one: Node, two: Node, action: StringName, first_args: Array = [], second_args: Array = []) -> Array:
	var first: Array = _request(one, action, first_args)
	var second: Array = _request(two, action, second_args)
	if not _both(func() -> bool: return not first.is_empty() and not second.is_empty()):
		return []
	return [first[0], second[0]]


func test_two_guests_choose_at_once_and_it_is_chosen_once() -> String:
	return _play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_host_end.players)
		_ask_for_it(farm)
		for end: Node in [one, two]:
			_walk((end.commands.state as GameStateScript).local_player_id, LiarCase.AT)
		var won: Callable = func(said: Dictionary) -> bool: return said.ok
		if _race(one, two, &"liar_take").filter(won).size() != 1:
			return "One of two asks should get the page."
		if not _same(one) or not _same(two):
			return "A guest fell behind."
		var count: int = Case._counted(one.commands.state)
		if _race(one, two, &"liar_count", [count], [count]).filter(won).size() != 1 or int(_book(farm).tries) != 0 or farm.liar_stage != "readings":
			return "Two right counts at once should count once."
		for turn: int in LiarCase.READS_MAX:
			_race(one, two, &"liar_read")
		if (_book(farm).reads as Array).size() != LiarCase.READS_MAX or LiarCase.problem(farm.second_state[LiarCase.KEY]) != "":
			return "Two readers should fill the page and no more: %d" % (_book(farm).reads as Array).size()
		if not _same(one) or not _same(two):
			return "A guest fell behind on the readings."
		var times: float = Case._dialled(two.commands.state)
		if _race(one, two, &"liar_factor", [times], [times]).filter(won).size() != 1:
			return "Two right answers at once should be taken once."
		if _race(one, two, &"liar_ask").filter(won).size() != 1 or farm.phone_log.filter(func(text: Variant) -> bool: return str(text).contains(PlayerText.clean(LiarCase.line("ballast_why")))).size() != 1:
			return "Ballast should own up once."
		var said: Array = _race(one, two, &"liar_choose", ["morning"], ["now"])
		if said.filter(won).size() != 1 or not said[0].ok or str(_book(farm).choice) != "morning" or farm.liar_stage != "waiting":
			return "The first choice to reach the host stands, and only that one: %s" % [said]
		if not _same(one) or not _same(two) or str(_book(two.commands.state).choice) != "morning":
			return "Both should see the one choice."
		return _secret_hidden(farm, two, true)
	)


func test_the_new_commands_are_on_foot_and_listed() -> String:
	for action: StringName in [&"liar_take", &"liar_count", &"liar_read", &"liar_factor", &"liar_ask", &"liar_choose"]:
		if action not in FarmCommands.ACTIONS or action not in CoopWalkers.ON_FOOT:
			return "%s should be a command, and one for players on foot." % action
	return ""
