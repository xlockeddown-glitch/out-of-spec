extends "res://tests/coop_net.gd"
## The Quills' clock over a real connection (slice 408). The guest says hello, reads the
## console and answers through the host, and never holds the ticks to come or the true error.

const SEED: int = 408
const BEFORE: String = "everybodys_map_is_wrong"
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


## Orin's survey is done, so he passes the ship's call on.
func _ask_for_it(farm: GameStateScript) -> void:
	farm.quest_state[BEFORE] = { "accepted": 5, "steps_done": ["sight", "mark", "dig", "tell"], "base": {}, "shown": {}, "players": [], "done": 5 }
	if QuestEngine.update(farm, farm.players_present(), true, {}, SecondCase.QUESTS):
		farm.quests_changed.emit()


func _sent(farm: GameStateScript) -> String:
	return var_to_str(SaveGame.from_bytes(FarmSync.capture(farm), "sync"))


## The guest holds no secret, and the host sends the same farm whatever the clock really is:
## only what the console has already shown is shared.
func _secret_hidden(farm: GameStateScript, guest: Node) -> String:
	if not (guest.commands.state as GameStateScript).second_secret.is_empty():
		return "The guest's copy holds the clock's secret."
	if farm.second_secret.is_empty():
		return "The host should have drawn the clock by now."
	var sent: String = _sent(farm)
	if sent.contains("second_secret") or not sent.contains("second_state"):
		return "The sync sends the secret, or not the case."
	var real: Dictionary = farm.second_secret
	var moved: bool = false
	for other: int in [SEED + 1, SEED + 2, SEED + 3]:
		farm.second_secret = SecondCase.draw_secret(other)
		moved = moved or farm.second_secret != real
		var elsewhere: String = _sent(farm)
		farm.second_secret = real
		if elsewhere != sent:
			return "What the host sends should be the same whatever the clock really is."
	return "" if moved else "Another seed should draw another clock."


func _to(who: String, crew: String) -> void:
	_walk(who, SecondCase.spot(crew) + Vector2(0.0, 1.0))


func _meet_all(end: Node, who: String) -> String:
	for crew: String in SecondCase.CREW:
		_to(who, crew)
		var why: String = _does(end, &"second_meet", [crew])
		if why != "":
			return why
	_to(who, SecondCase.CLOCK_KEEPER)
	return ""


func test_guest_plays_the_case_through_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		_to(gid, "ondine")
		if _does(guest, &"second_meet", ["ondine"]) == "":
			return "The guest said hello before anyone landed."
		_ask_for_it(farm)
		if not _same(guest) or not SecondCase.open(copy):
			return "The guest should see the ship's call."
		var said: String = _meet_all(guest, gid)
		if said != "" or not _same(guest) or copy.second_stage != "met":
			return "The guest couldn't meet the three: " + said
		said = _does(guest, &"second_ask", ["summary"])
		for i: int in SecondCase.TICKS:
			if said == "":
				said = _does(guest, &"second_ask", ["tick"])
		if said != "" or not _same(guest) or copy.second_stage != "ticked" or copy.second_state.ticks.size() != SecondCase.TICKS:
			return "The guest couldn't read the ticks: " + said
		var hidden: String = _secret_hidden(farm, guest)
		if hidden != "":
			return hidden
		if _does(guest, &"second_answer", [SecondCase.RIGHT_PICK]) == "":
			return "Half the ping came off before any ping."
		var before: float = GameClock.elapsed_days
		said = _does(guest, &"second_answer", ["none"])
		if said != "" or not _same(guest) or copy.second_state.miss != "none" or copy.second_state.done or GameClock.elapsed_days <= before:
			return "Skipping the travel time should cost the farm a little time and end nothing: " + said
		hidden = _secret_hidden(farm, guest)
		if hidden != "":
			return hidden
		said = _does(guest, &"second_ask", ["ping"])
		if said == "":
			said = _does(guest, &"second_answer", [SecondCase.RIGHT_PICK])
		if said != "" or not _same(guest) or copy.second_stage != "done" or int(copy.quest_state[SecondCase.QUEST_ID].done) < 0:
			return "The guest should close the case for everyone: " + said
		if SecondCase.view(copy) != SecondCase.view(farm):
			return "Both should read the same console."
		return _secret_hidden(farm, guest)
	)


func test_late_guest_sees_the_case_and_never_the_secret() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ask_for_it(farm)
		var hid: String = farm.local_player_id
		for crew: String in SecondCase.CREW:
			_to(hid, crew)
			if not farm.second_meet(crew, hid).ok:
				return "The host couldn't meet %s." % crew
		_to(hid, SecondCase.CLOCK_KEEPER)
		for i: int in 3:
			if not farm.second_ask("tick", hid).ok:
				return "The host couldn't take a tick."
		var late: Node = _join()
		if late == null:
			return "The late guest got no farm."
		CoopSession.players.assign(_host_end.players)
		var copy: GameStateScript = late.commands.state
		if copy.second_state != farm.second_state or copy.second_state.ticks.size() != 3 or not SecondCase.open(copy):
			return "The late guest should see the case as it is."
		_to(copy.local_player_id, SecondCase.CLOCK_KEEPER)
		var why: String = _does(late, &"second_ask", ["tick"])
		if why != "" or not _same(late) or not _same(guest) or copy.second_state.ticks.size() != 4:
			return "The late guest's tick should reach everyone: " + why
		why = _secret_hidden(farm, late)
		return why if why != "" else _secret_hidden(farm, guest)
	)


## Both ends' requests are on the wire before the host reads either. Their answers, or [] if one is lost.
func _race(one: Node, two: Node, action: StringName, args: Array = []) -> Array:
	var first: Array = _request(one, action, args)
	var second: Array = _request(two, action, args)
	if not _both(func() -> bool: return not first.is_empty() and not second.is_empty()):
		return []
	return [first[0], second[0]]


func test_two_guests_at_once() -> String:
	return _play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_host_end.players)
		_ask_for_it(farm)
		var ids: Array[String] = []
		for end: Node in [one, two]:
			ids.append((end.commands.state as GameStateScript).local_player_id)
		for crew: String in SecondCase.CREW:
			for id: String in ids:
				_to(id, crew)
			if _race(one, two, &"second_meet", [crew]).size() != 2:
				return "A hello was lost."
		if farm.second_state.met.size() != SecondCase.CREW.size() or SecondCase.problem(farm.second_state) != "":
			return "Two hellos at once should meet each of the three once: %s" % [farm.second_state.met]
		for id: String in ids:
			_to(id, SecondCase.CLOCK_KEEPER)
		for i: int in SecondCase.TICKS:
			_race(one, two, &"second_ask", ["tick"])
		if farm.second_state.ticks.size() != SecondCase.TICKS or SecondCase.problem(farm.second_state) != "":
			return "Ten asks should take five ticks: %s" % [farm.second_state.ticks.size()]
		_race(one, two, &"second_ask", ["ping"])
		var answers: Array = _race(one, two, &"second_answer", [SecondCase.RIGHT_PICK])
		var won: int = answers.filter(func(said: Dictionary) -> bool: return said.ok).size()
		if won != 1 or not farm.second_state.done or int(farm.second_state.tries) != 1 or SecondCase.problem(farm.second_state) != "":
			return "One of two right answers should close the case once: %s" % [answers]
		return _secret_hidden(farm, one)
	)


func test_no_synced_field_list_names_the_secret() -> String:
	for changed: StringName in FarmSync.SHOWN_BY:
		if (FarmSync.SHOWN_BY[changed] as Array).has("second_secret"):
			return "%s sends the clock's secret." % changed
	return "" if FarmSync.SHOWN_BY[&"second_changed"] == ["second_state"] else "second_changed should show second_state alone."
