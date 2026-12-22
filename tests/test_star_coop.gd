extends "res://tests/coop_net.gd"
## The star scope over a real connection (slice 453). A guest borrows it, sights and answers
## through the host, and never holds the level's error or the sights to come.

const SEED: int = 453
const BEFORE: String = "wrong_address"
const Case: GDScript = preload("res://tests/test_star_case.gd")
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
	GameClock.elapsed_days = Case._night(farm)  # after dark, on a clear day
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


## The clock is checked, so Orin asks for the stars.
func _ask_for_it(farm: GameStateScript) -> void:
	Case._part_one_done(farm)
	if QuestEngine.update(farm, farm.players_present(), true, {}, StarCase.QUESTS):
		farm.quests_changed.emit()


func _sent(farm: GameStateScript) -> String:
	return var_to_str(SaveGame.from_bytes(FarmSync.capture(farm), "sync"))


## The guest holds no secret, and the host sends the same farm whatever the level's error and
## the sights to come really are: only what the scope has already shown is shared.
func _secret_hidden(farm: GameStateScript, guest: Node) -> String:
	if not (guest.commands.state as GameStateScript).second_secret.is_empty():
		return "The guest's copy holds the scope's secret."
	if not farm.second_secret.has(StarCase.KEY):
		return "The host should have drawn the scope's level by now."
	var sent: String = _sent(farm)
	if sent.contains("second_secret") or sent.contains("\"level\"") or not sent.contains("second_state") or not sent.contains("sights"):
		return "The sync sends the secret, or not the sights."
	var real: Dictionary = farm.second_secret
	var moved: bool = false
	for other: int in [SEED + 1, SEED + 2, SEED + 3]:
		farm.second_secret = real.merged({ StarCase.KEY: StarCase.draw_secret(other) }, true)
		moved = moved or farm.second_secret != real
		var elsewhere: String = _sent(farm)
		farm.second_secret = real
		if elsewhere != sent:
			return "What the host sends should be the same whatever the scope's level really is."
	return "" if moved else "Another seed should draw another level."


func _to(who: String, spot: String) -> void:
	_walk(who, StarCase.stand(spot) + Vector2(-0.6, 1.0))


func _sights(end: Node, who: String, rows: Array) -> String:
	for row: Array in rows:
		_to(who, row[0])
		var why: String = _does(end, &"star_sight", [row[1]])
		if why != "":
			return why
	return ""


func test_guest_plays_it_all_through_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		_to(gid, "ship")
		if _does(guest, &"star_borrow") == "":
			return "The guest borrowed the scope before Orin asked."
		_ask_for_it(farm)
		if not _same(guest) or not StarCase.open(copy):
			return "The guest should see Orin's ask."
		var said: String = _does(guest, &"star_borrow")
		if said != "" or not _same(guest) or copy.star_stage != "lent":
			return "The guest couldn't borrow the scope: " + said
		said = _sights(guest, gid, Case.ALL)
		if said != "" or not _same(guest) or copy.star_stage != "sighted" or copy.second_state[StarCase.KEY].sights.size() != Case.ALL.size():
			return "The guest couldn't take the sights: " + said
		var hidden: String = _secret_hidden(farm, guest)
		if hidden != "":
			return hidden
		var before: float = GameClock.elapsed_days
		said = _does(guest, &"star_answer", ["east"])
		if said != "" or not _same(guest) or copy.second_state[StarCase.KEY].miss != "east" or copy.second_state[StarCase.KEY].done or GameClock.elapsed_days <= before:
			return "East stars only should cost the farm a little time and end nothing: " + said
		said = _does(guest, &"star_answer", [StarCase.RIGHT_PICK])
		if said != "" or not _same(guest) or copy.star_stage != "done" or int(copy.quest_state[StarCase.QUEST_ID].done) < 0:
			return "The guest should end it for everyone: " + said
		if StarCase.view(copy) != StarCase.view(farm) or StarCase.read_sign(copy.second_state) != StarCase.read_sign(farm.second_state):
			return "Both should read the same screen and the same sign."
		return _secret_hidden(farm, guest)
	)


func test_host_and_guest_take_half_each() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		var hid: String = farm.local_player_id
		_ask_for_it(farm)
		_to(hid, "ship")
		_to(gid, "datum")
		if not farm.star_borrow(hid).ok or not _same(guest):
			return "The host couldn't borrow the scope."
		# The host by the ship and the guest on the datum, turn about; then they swap stands.
		for turn: int in 4:
			var mine: Array = [["ship", "east"], ["ship", "west"], ["datum", "east"], ["datum", "west"]][turn]
			var theirs: Array = [["datum", "east"], ["datum", "west"], ["ship", "east"], ["ship", "west"]][turn]
			_to(hid, mine[0])
			_to(gid, theirs[0])
			var said: Dictionary = farm.star_sight(mine[1], hid)
			var why: String = _does(guest, &"star_sight", [theirs[1]])
			if not said.ok or why != "" or not _same(guest):
				return "Turn %d: %s %s" % [turn, said.line, why]
		if copy.star_stage != "sighted" or StarCase.problem(farm.second_state[StarCase.KEY]) != "":
			return "Four sights each should be all eight: '%s'." % copy.star_stage
		var hidden: String = _secret_hidden(farm, guest)
		if hidden != "":
			return hidden
		if not farm.star_answer("west", hid).ok or not _same(guest) or copy.second_state[StarCase.KEY].miss != "west":
			return "The guest should see the host's wrong working and its hint."
		var why: String = _does(guest, &"star_answer", [StarCase.RIGHT_PICK])
		if why != "" or not _same(guest) or not StarCase.done(copy) or not StarCase.done(farm):
			return "The guest should finish what the host began: " + why
		if copy.phone_log.filter(func(text: String) -> bool: return text.contains("smidge")).is_empty():
			return "The guest should get the last words on the phone too."
		return _secret_hidden(farm, guest)
	)


func test_late_guest_sees_the_sights_and_never_the_secret() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ask_for_it(farm)
		var hid: String = farm.local_player_id
		_to(hid, "ship")
		if not farm.star_borrow(hid).ok or not farm.star_sight("east", hid).ok or not farm.star_sight("west", hid).ok:
			return "The host couldn't start."
		var late: Node = _join()
		if late == null:
			return "The late guest got no farm."
		CoopSession.players.assign(_host_end.players)
		var copy: GameStateScript = late.commands.state
		if copy.second_state != farm.second_state or copy.second_state[StarCase.KEY].sights.size() != 2 or not StarCase.open(copy):
			return "The late guest should see the sights as they are."
		_to(copy.local_player_id, "datum")
		var why: String = _does(late, &"star_sight", ["east"])
		if why != "" or not _same(late) or not _same(guest) or copy.second_state[StarCase.KEY].sights.size() != 3:
			return "The late guest's sight should reach everyone: " + why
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
		for id: String in ids:
			_to(id, "ship")
		var lent: Array = _race(one, two, &"star_borrow")
		if lent.filter(func(said: Dictionary) -> bool: return said.ok).size() != 1:
			return "One of two asks should get the scope: %s" % [lent]
		for spot: String in StarCase.SPOTS:
			for id: String in ids:
				_to(id, spot)
			for side: String in StarCase.SIDES:
				for i: int in StarCase.SIGHTS_EACH:
					_race(one, two, &"star_sight", [side])
		if farm.second_state[StarCase.KEY].sights.size() != Case.ALL.size() or StarCase.problem(farm.second_state[StarCase.KEY]) != "":
			return "Sixteen asks should take eight sights: %s" % [farm.second_state[StarCase.KEY].sights.size()]
		var answers: Array = _race(one, two, &"star_answer", [StarCase.RIGHT_PICK])
		var won: int = answers.filter(func(said: Dictionary) -> bool: return said.ok).size()
		if won != 1 or not StarCase.done(farm) or int(farm.second_state[StarCase.KEY].tries) != 1 or SecondCase.problem(farm.second_state) != "":
			return "One of two right answers should end it once: %s" % [answers]
		return _secret_hidden(farm, one)
	)


func test_the_new_commands_are_on_foot_and_listed() -> String:
	for action: StringName in [&"star_borrow", &"star_sight", &"star_answer"]:
		if action not in FarmCommands.ACTIONS or action not in CoopWalkers.ON_FOOT:
			return "%s should be a command, and one for players on foot." % action
	for changed: StringName in FarmSync.SHOWN_BY:
		if (FarmSync.SHOWN_BY[changed] as Array).has("second_secret"):
			return "%s sends the secret." % changed
	return "" if FarmSync.SHOWN_BY[&"second_changed"] == ["second_state"] else "second_changed should show second_state alone."
