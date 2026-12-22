extends "res://tests/coop_net.gd"
## The ping set over a real connection (slice 455). A guest borrows it, puts posts down, marks
## and looks through the host, and never holds the pod's place or its delay.

const SEED: int = 455
const Case: GDScript = preload("res://tests/test_ping_case.gd")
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
	Case._part_two_done(farm)
	if QuestEngine.update(farm, farm.players_present(), true, {}, PingCase.QUESTS):
		farm.quests_changed.emit()


func _sent(farm: GameStateScript) -> String:
	return var_to_str(SaveGame.from_bytes(FarmSync.capture(farm), "sync"))


## The guest holds no secret, and the host sends the same farm wherever the pod really is and
## however long it takes to answer.
func _secret_hidden(farm: GameStateScript, guest: Node) -> String:
	if not (guest.commands.state as GameStateScript).second_secret.is_empty():
		return "The guest's copy holds the pod's secret."
	if not farm.second_secret.has(PingCase.KEY):
		return "The host should have drawn the pod's place by now."
	var sent: String = _sent(farm)
	if sent.contains("second_secret") or sent.contains("\"salt\"") or not sent.contains("second_state"):
		return "The sync sends the secret, or not the rings."
	var real: Dictionary = farm.second_secret
	for at: Vector2 in [Vector2(60, 60), Vector2(-20, 70)]:
		farm.second_secret = real.merged({ PingCase.KEY: Case._secret(at, 0.21) }, true)
		var elsewhere: String = _sent(farm)
		farm.second_secret = real
		if elsewhere != sent:
			return "What the host sends should be the same wherever the pod is."
	return ""


func _rings(farm: Node) -> Dictionary:
	return PingCase.of(farm.second_state)


## Turns the knob and marks the crossing from what the guest's own copy shows.
func _solve(end: Node) -> String:
	var posts: Array = _rings(end.commands.state).posts
	var delay: float = Case._best_knob(posts)
	var why: String = _does(end, &"ping_knob", [delay])
	if why != "":
		return why
	var at: Vector2 = PingCase.crossing(posts, delay).at
	return _does(end, &"ping_mark", [at.x, at.y])


func test_guest_plays_it_all_through_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		_walk(gid, PingCase.CASE_AT)
		if _does(guest, &"ping_borrow") == "":
			return "The guest borrowed the set before Ondine asked."
		_ask_for_it(farm)
		if not _same(guest) or not PingCase.open(copy):
			return "The guest should see Ondine's ask."
		var said: String = _does(guest, &"ping_borrow")
		if said != "" or not _same(guest) or copy.ping_stage != "lent":
			return "The guest couldn't borrow the set: " + said
		for at: Vector2 in Case.CORNERS:
			_walk(gid, at)
			said = _does(guest, &"ping_post", [PingCase.NEXT])
			if said != "":
				return said
		if not _same(guest) or copy.ping_stage != "rings":
			return "The guest should see its rings."
		said = _secret_hidden(farm, guest)
		if said != "":
			return said
		said = _does(guest, &"ping_mark", [-100.0, -100.0])
		_walk(gid, Vector2(-100, -100))
		if said != "":
			return said
		said = _does(guest, &"ping_look")
		if not _same(guest) or _rings(copy).miss != "plate" or _rings(copy).sand.size() != 1:
			return "Sand should reach the guest with its hint: " + said
		said = _solve(guest)
		if said != "" or not _same(guest) or PingCase.view(copy) != PingCase.view(farm):
			return "Both should read the same map: " + said
		_walk(gid, PingCase._at(_rings(copy).mark))
		said = _does(guest, &"ping_look")
		if said != "" or not _same(guest) or copy.ping_stage != "found":
			return "The guest should find the pod: " + said
		_walk(gid, PingCase._at(_rings(copy).found))
		said = _does(guest, &"ping_note")
		if said != "" or not _same(guest) or copy.ping_stage != "done" or int(copy.quest_state[PingCase.QUEST_ID].done) < 0:
			return "The guest should end it for everyone: " + said
		return _secret_hidden(farm, guest)
	)


func test_host_and_guest_do_half_each() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		var hid: String = farm.local_player_id
		_ask_for_it(farm)
		_walk(hid, PingCase.CASE_AT)
		if not farm.ping_borrow(hid).ok or not _same(guest):
			return "The host couldn't borrow the set."
		# One stays at a post while the other goes on to the next.
		for turn: int in 2:
			_walk(hid, Case.CORNERS[turn * 2])
			_walk(gid, Case.CORNERS[turn * 2 + 1])
			var why: String = _does(guest, &"ping_post", [PingCase.NEXT])
			if not farm.ping_post(PingCase.NEXT, hid).ok or why != "" or not _same(guest):
				return "Turn %d: %s" % [turn, why]
		var why: String = _solve(guest)
		if why != "" or not _same(guest) or copy.ping_stage != "marked":
			return "The guest should mark what both measured: " + why
		_walk(hid, PingCase._at(_rings(farm).mark))
		if not farm.ping_look(hid).ok or not _same(guest) or copy.ping_stage != "found":
			return "The host should find the pod at the guest's mark."
		_walk(gid, PingCase._at(_rings(copy).found))
		why = _does(guest, &"ping_note")
		if why != "" or not _same(guest) or not PingCase.done(copy) or not PingCase.done(farm):
			return "The guest should finish it: " + why
		if copy.phone_log.filter(func(text: String) -> bool: return text.contains("smidge")).is_empty():
			return "The guest should get the last words on the phone too."
		return _secret_hidden(farm, guest)
	)


func test_late_guest_sees_the_rings_and_never_the_secret() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ask_for_it(farm)
		var hid: String = farm.local_player_id
		_walk(hid, PingCase.CASE_AT)
		farm.ping_borrow(hid)
		for at: Vector2 in Case.CORNERS.slice(0, 2):
			_walk(hid, at)
			farm.ping_post(PingCase.NEXT, hid)
		var late: Node = _join()
		if late == null:
			return "The late guest got no farm."
		CoopSession.players.assign(_host_end.players)
		var copy: GameStateScript = late.commands.state
		if copy.second_state != farm.second_state or _rings(copy).posts.size() != 2 or not PingCase.open(copy):
			return "The late guest should see the rings as they are."
		_walk(copy.local_player_id, Case.CORNERS[2])
		var why: String = _does(late, &"ping_post", [PingCase.NEXT])
		if why != "" or not _same(late) or not _same(guest) or _rings(guest.commands.state).posts.size() != 3:
			return "The late guest's post should reach everyone: " + why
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
			_walk(ids[-1], PingCase.CASE_AT)
		var won: Callable = func(said: Dictionary) -> bool: return said.ok
		if _race(one, two, &"ping_borrow").filter(won).size() != 1:
			return "One of two asks should get the set."
		for turn: int in 3:
			for i: int in 2:
				_walk(ids[i], Case.CORNERS[(turn * 2 + i) % 4])
			_race(one, two, &"ping_post", [PingCase.NEXT])
		if _rings(farm).posts.size() != PingCase.POSTS or PingCase.problem(farm.second_state[PingCase.KEY]) != "":
			return "Six asks should put four posts down: %d" % _rings(farm).posts.size()
		if not _same(one):
			return "The first guest fell behind."
		var why: String = _solve(one)
		if why != "":
			return why
		for id: String in ids:
			_walk(id, PingCase._at(_rings(farm).mark))
		if _race(one, two, &"ping_look").filter(won).size() != 1 or int(_rings(farm).tries) != 1:
			return "Two looks at once should find it once."
		for id: String in ids:
			_walk(id, PingCase._at(_rings(farm).found))
		_race(one, two, &"ping_note")
		if not PingCase.done(farm) or farm.phone_log.filter(func(text: Variant) -> bool: return str(text).contains("smidge")).size() != 1:
			return "Two readers should end it once."
		return _secret_hidden(farm, two)
	)


func test_the_new_commands_are_on_foot_and_listed() -> String:
	for action: StringName in [&"ping_borrow", &"ping_post", &"ping_knob", &"ping_mark", &"ping_look", &"ping_note"]:
		if action not in FarmCommands.ACTIONS or action not in CoopWalkers.ON_FOOT:
			return "%s should be a command, and one for players on foot." % action
	return ""
