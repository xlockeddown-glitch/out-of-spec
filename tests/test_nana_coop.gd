extends "res://tests/coop_net.gd"
## Nana at Large over a real connection (slice 460). A guest answers the radio, chooses, listens,
## aims and looks through the host, and never holds where she really is, how fast she really
## goes or how long her rows are.

const SEED: int = 460
const Case: GDScript = preload("res://tests/test_nana_case.gd")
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
	Case._part_four_done(farm)
	if QuestEngine.update(farm, farm.players_present(), true, {}, NanaCase.QUESTS):
		farm.quests_changed.emit()


func _sent(farm: GameStateScript) -> String:
	return var_to_str(SaveGame.from_bytes(FarmSync.capture(farm), "sync"))


func _book(farm: Node) -> Dictionary:
	return NanaCase.of(farm.second_state)


## The guest holds no secret, knows no place before it is found and no row before she drives
## off, and the host sends the same farm wherever she really is.
func _secret_hidden(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	if not copy.second_secret.is_empty():
		return "The guest's copy holds the secret."
	if not farm.second_secret.has(NanaCase.KEY):
		return "The host should have drawn where she is by now."
	var sent: String = _sent(farm)
	if sent.contains("second_secret") or sent.contains("\"salt\"") or not sent.contains("second_state"):
		return "The sync sends the secret, or not what everybody may see."
	var real: Dictionary = farm.second_secret
	var mine: Dictionary = real[NanaCase.KEY]
	for shift: float in [-7.0, 9.0]:
		var places: Array = []
		for place: Variant in mine.places:
			places.append([float(place[0]) + shift, float(place[1]) - shift])
		var speeds: Array = []
		for speed: Variant in mine.speeds:
			speeds.append(float(speed) + shift * 0.1)
		farm.second_secret = real.merged({ NanaCase.KEY: mine.merged({ "places": places, "speeds": speeds, "row": int(mine.row) + 1, "salt": int(mine.salt) + 5 }, true) }, true)
		var other: String = _sent(farm)
		farm.second_secret = real
		if other != sent:
			return "What the host sends should be the same wherever she really is."
	var seen: Dictionary = _book(copy)
	var found: int = int(seen.fixes) + (1 if NanaCase.cave_shown(seen) else 0)
	if (seen.spots as Array).size() != found:
		return "The guest has a place before it was found: %s" % [seen.spots]
	if int(seen.left) != 0 and not (str(seen.road) == "park" and int(seen.left) == int(mine.row)):
		return "The guest should learn her row only when she drives off."
	if int(seen.left) == 0 and str(seen.road) == "park" and (seen.reads as Array).size() > int(mine.row):
		return "More pings than her row holds."
	return ""


## One step by `end`, the right one for where things are, from its own copy of the farm.
## "" when the host took it.
func _step(end: Node, farm: GameStateScript, road: String) -> String:
	var copy: GameStateScript = end.commands.state
	var seen: Dictionary = _book(copy)
	_walk(copy.local_player_id, NanaCase.here(seen))
	match NanaCase.step(seen):
		"call":
			return _does(end, &"nana_call")
		"choose":
			return _does(end, &"nana_choose", [road])
		"listen":
			if road == "park" and (seen.reads as Array).size() >= NanaCase.park_min():
				return _does(end, &"nana_fix")
			return _does(end, &"nana_listen")
		"aim":
			return _does(end, &"nana_aim", [NanaCase.right_ahead(int(seen.gone)), Case._circle(copy)])
		"look", "cave":
			return _does(end, &"nana_look")
	return "Nothing to do at '%s'." % NanaCase.step(seen)


## Plays it through with `ends` taking turns. Every end works from its own copy of the farm.
func _through(farm: GameStateScript, guest: Node, ends: Array, road: String) -> String:
	var copy: GameStateScript = guest.commands.state
	_ask_for_it(farm)
	if not _same(guest) or not NanaCase.open(copy):
		return "The guest should see Ondine ask."
	var turn: int = 0
	var doers: Dictionary = {}
	var day: float = GameClock.elapsed_days
	while not NanaCase.done(farm):
		var end: Node = ends[turn % ends.size()]
		var now: String = NanaCase.step(_book(farm))
		var why: String = _step(end, farm, road)
		if why != "":
			return "Turn %d at '%s': %s" % [turn, now, why]
		doers[end] = true
		turn += 1
		if not _same(guest):
			return "The guest fell behind at '%s'." % now
		if str(_book(farm).miss) != "" or int(_book(farm).tries) != 0 or GameClock.elapsed_days != day:
			return "Played right, nothing is missed and no time is lost: '%s' at '%s'." % [_book(farm).miss, now]
		why = _secret_hidden(farm, guest)
		if why != "":
			return "After '%s': %s" % [now, why]
		if turn > 40:
			return "It should not take forty turns."
	if doers.size() != ends.size():
		return "Everybody should have had a turn."
	var mine: Dictionary = _book(copy)
	if copy.nana_stage != "done" or str(mine.road) != road or (mine.spots as Array).size() != NanaCase.stops(road) + 1:
		return "The guest should see how it ended: %s" % [mine]
	if int(copy.quest_state[NanaCase.QUEST_ID].done) < 0 or NanaCase.problem(copy.second_state[NanaCase.KEY]) != "":
		return "The guest's quest should be done and sound."
	if NanaCase.view(copy) != NanaCase.view(farm) or NanaCase.stays_line(mine, 0) != NanaCase.stays_line(_book(farm), 0):
		return "Both should see the same radio and the same things left behind."
	if NanaCase.use_at(copy.second_state, NanaCase.spot(mine, 0)).get("nana", "") != "sign":
		return "What stays should be there for the guest to read."
	return ""


func test_guest_plays_it_all_and_asks_her_to_park() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [guest], "park"))


func test_guest_plays_it_all_and_chases_her() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [guest], "chase"))


func test_half_each_and_the_guest_asks_her_to_park() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [_host_end, guest], "park"))


func test_half_each_and_the_host_asks_her_to_park() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [guest, _host_end], "park"))


func test_half_each_and_the_guest_chooses_the_chase() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [_host_end, guest], "chase"))


func test_half_each_and_the_host_chooses_the_chase() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [guest, _host_end], "chase"))


func test_the_host_checks_a_guest_too() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ask_for_it(farm)
		var gid: String = (guest.commands.state as GameStateScript).local_player_id
		_walk(gid, NanaCase.RADIO_AT + Vector2(NanaCase.REACH_M + 2.0, 0.0))
		if _does(guest, &"nana_call") == "" or farm.nana_stage != "":
			return "A guest far from the radio answers nothing."
		_walk(gid, NanaCase.RADIO_AT)
		if _does(guest, &"nana_call") != "" or not _same(guest):
			return "A guest beside the radio should be able to answer it."
		var day: float = GameClock.elapsed_days
		for bad: Array in [[&"nana_choose", ["both"]], [&"nana_choose", [1]], [&"nana_choose", []], [&"nana_choose", ["park", "chase"]], [&"nana_listen", []], [&"nana_fix", []],
				[&"nana_aim", [11, 8]], [&"nana_look", []], [&"nana_call", []], [&"nana_call", [1]]]:
			if _does(guest, bad[0], bad[1]) == "" or farm.nana_stage != "talk" or int(_book(farm).tries) != 0 or GameClock.elapsed_days != day:
				return "This should be refused and cost nothing: %s" % [bad]
		if _does(guest, &"nana_choose", ["chase"]) != "" or _does(guest, &"nana_listen") != "" or not _same(guest):
			return "A guest should be able to choose and take a quick fix."
		var gone: int = int(_book(guest.commands.state).gone)
		var right: int = NanaCase.right_ahead(gone)
		for bad: Array in [[&"nana_aim", [right + 1, 8]], [&"nana_aim", [float(right) + 0.5, 8]], [&"nana_aim", ["far", 8]], [&"nana_aim", [right]], [&"nana_aim", []], [&"nana_aim", [-NanaCase.AHEAD_STEP_M, 8]],
				[&"nana_aim", [right, NanaCase.GIVE_MAX_M + 1]], [&"nana_aim", [right, 0]], [&"nana_aim", [right, 8.5]], [&"nana_aim", [right, 8, 1]], [&"nana_listen", []], [&"nana_fix", []],
				[&"nana_look", []], [&"nana_choose", ["park"]]]:
			if _does(guest, bad[0], bad[1]) == "" or int(_book(farm).fixes) != 0 or int(_book(farm).tries) != 0 or GameClock.elapsed_days != day or str(_book(farm).road) != "chase":
				return "This should be refused and cost nothing: %s" % [bad]
		var wrong: Variant = _ask(guest, &"nana_aim", [0, Case._circle(farm)])
		if not wrong is Dictionary or not wrong.ok or wrong.line != NanaCase.miss_line(_book(farm)) or str(_book(farm).miss) != "ahead_short" or GameClock.elapsed_days <= day:
			return "A guest's wrong aim should get the hint and cost the farm a little time: %s" % [wrong]
		if not _same(guest) or str(_book(guest.commands.state).miss) != "ahead_short":
			return "The guest should see the hint."
		if _does(guest, &"nana_aim", [right, Case._circle(farm)]) != "" or not _same(guest):
			return "Aimed right, the guest's search party should go."
		# The place is out on the ground now: nobody looks at it from the ship.
		if _does(guest, &"nana_look") == "" or int(_book(farm).seen) != 0:
			return "A guest by the ship should not be able to look at a place out there."
		return _secret_hidden(farm, guest)
	)


func test_late_guest_sees_the_fix_and_never_the_secret() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ask_for_it(farm)
		var hid: String = farm.local_player_id
		_walk(hid, NanaCase.RADIO_AT)
		farm.nana_call(hid)
		farm.nana_choose("chase", hid)
		farm.nana_listen(hid)
		var late: Node = _join()
		if late == null:
			return "The late guest got no farm."
		CoopSession.players.assign(_host_end.players)
		var copy: GameStateScript = late.commands.state
		if copy.second_state != farm.second_state or (_book(copy).reads as Array).size() != NanaCase.QUICK_PINGS or NanaCase.step(_book(copy)) != "aim":
			return "The late guest should see the quick fix as it is."
		var why: String = _step(late, farm, "chase")
		if why != "" or not _same(late) or not _same(guest) or int(_book(guest.commands.state).fixes) != 1:
			return "The late guest's aim should reach everyone: " + why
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
			_walk((end.commands.state as GameStateScript).local_player_id, NanaCase.RADIO_AT)
		var won: Callable = func(said: Dictionary) -> bool: return said.ok
		var hello: String = PlayerText.clean(NanaCase.line("nana_hello"))
		if _race(one, two, &"nana_call").filter(won).size() != 1 or farm.phone_log.filter(func(text: Variant) -> bool: return str(text).contains(hello)).size() != 1:
			return "One of two should answer the radio, and Nana says hello once."
		if not _same(one) or not _same(two):
			return "A guest fell behind."
		var said: Array = _race(one, two, &"nana_choose", ["park"], ["chase"])
		if said.filter(won).size() != 1 or not said[0].ok or str(_book(farm).road) != "park" or farm.nana_stage != "park":
			return "The first choice to reach the host stands, and only that one: %s" % [said]
		if not _same(one) or not _same(two) or str(_book(two.commands.state).road) != "park":
			return "Both should see the one choice."
		for _turn: int in NanaCase.park_min() / NanaCase.STITCH_PINGS / 2:
			if _race(one, two, &"nana_listen").filter(won).size() != 2:
				return "Both may listen: each is three stitches more."
		if (_book(farm).reads as Array).size() != NanaCase.park_min() or NanaCase.problem(farm.second_state[NanaCase.KEY]) != "":
			return "Two listeners should hear every stitch once: %d" % (_book(farm).reads as Array).size()
		if _race(one, two, &"nana_fix").filter(won).size() != 1 or int(_book(farm).fixes) != 1 or (_book(farm).spots as Array).size() != 1 or int(_book(farm).tries) != 0:
			return "Two fixes called at once should be one fix."
		if not _same(one) or not _same(two):
			return "A guest fell behind on the fix."
		for end: Node in [one, two]:
			_walk((end.commands.state as GameStateScript).local_player_id, NanaCase.here(_book(farm)))
		if _race(one, two, &"nana_look").filter(won).size() != 1 or int(_book(farm).seen) != 1 or (_book(farm).spots as Array).size() != 2 or NanaCase.done(farm):
			return "Two looks at once at the post are one look: the cave is somewhere else."
		if not _same(one) or not _same(two):
			return "A guest fell behind on the look."
		return _secret_hidden(farm, two)
	)


func test_the_new_commands_are_on_foot_and_listed() -> String:
	for action: StringName in [&"nana_call", &"nana_choose", &"nana_listen", &"nana_fix", &"nana_aim", &"nana_look"]:
		if action not in FarmCommands.ACTIONS or action not in CoopWalkers.ON_FOOT:
			return "%s should be a command, and one for players on foot." % action
	return ""
