extends "res://tests/coop_net.gd"
## Returns Mountain and the Prove-It Bench over a real connection (slice 429): a guest takes and
## tests through the host, and its own game makes nothing.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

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
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 9.5)  # [PLACEHOLDER] test clock
	GameClock.morning_waits = false
	GameClock.paused = true
	SaveGame.farm_open = false
	FarmCommands.guest = false
	_host_end = _host()
	_host_sync = _watch(_host_end)
	var farm: GameStateScript = _host_end.commands.state
	farm.set_world_seed(429)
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


## The host hangs up on a guest that sends faster than a hand could (CoopSession.BURST, then RATE a
## second). These tests do, so each request starts from a full allowance.
func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link["tokens"] = float(SessionScript.BURST)
	var got: Array = _request(end, action, args)
	if not _both(func() -> bool: return not got.is_empty()):
		return "No answer to %s." % action
	return got[0]


func _same(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.curios == farm.curios and copy.boasts == farm.boasts \
			and copy.hullabaloo_finds_taken == farm.hullabaloo_finds_taken)


func _answer(world_seed: int, curio: String) -> float:
	var parts: Array = CurioCase.curio_parts(curio)
	var piece: Dictionary = CurioCase.find(world_seed, parts[0], parts[1])
	return CurioCase.solve(piece["kind"], piece["readings"], piece["claim"])["answer"]


func test_the_protocol_matches_its_pin() -> String:
	return "" if SessionScript.PROTOCOL == ProtocolPin.EXPECTED else "The protocol is %d and its pin %d." % [SessionScript.PROTOCOL, ProtocolPin.EXPECTED]


func test_a_guest_takes_and_tests_through_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		var hid: String = farm.local_player_id
		var day: int = GameClock.get_day_index()
		var credits: int = farm.credits
		var heard: Array[int] = [0]
		copy.curios_changed.connect(func() -> void: heard[0] += 1)
		# At home, the mountain is far away.
		var early: Variant = _ask(guest, &"take_hullabaloo_find", [CurioCase.find_id(0), day])
		if early is String and early == "" or not farm.curios.is_empty():
			return "A guest at the farm must not reach the mountain."
		farm.player_places[gid] = [Shuttle.HULLABALOO, 0]
		farm.player_places[hid] = [Shuttle.HULLABALOO, 0]
		if _ask(guest, &"take_hullabaloo_find", [CurioCase.find_id(0), day, hid]) is String and CurioCase.holder_of(farm.curios, CurioCase.curio_id(day, 0)) != "":
			return "A guest must not name who takes."
		var took: Variant = _ask(guest, &"take_hullabaloo_find", [CurioCase.find_id(0), day])
		var curio: String = CurioCase.curio_id(day, 0)
		if not took is String or took != "" or CurioCase.holder_of(farm.curios, curio) != gid:
			return "The guest couldn't take a find: %s" % [took]
		if not _same(guest) or heard[0] < 1 or CurioCase.carried_ids(copy.curios, gid) != [curio]:
			return "The guest must be sent what it carries."
		var again: Variant = _ask(guest, &"take_hullabaloo_find", [CurioCase.find_id(0), day])
		if again is String and again == "" or farm.take_hullabaloo_find(CurioCase.find_id(0), day, hid) == "":
			return "Host and guest must never get the same find."
		# The guest sees the same gadget as the host, from the seed alone.
		if copy.world_seed != farm.world_seed or str(CurioCase.shown(copy.world_seed, curio)) != str(CurioCase.shown(farm.world_seed, curio)):
			return "Host and guest must see the same readings."
		var all_sent: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync")
		for field: String in ["hullabaloo_finds_taken", "curios", "boasts"]:
			if not str(all_sent).contains(field):
				return "The sync must send '%s'." % field
		var sent: String = var_to_str([farm.farm_to_dict()["curios"], farm.farm_to_dict()["boasts"], farm.farm_to_dict()["hullabaloo_finds_taken"]])
		for hidden: String in ["lives_up", "readings", "answer", "verdict"]:
			if sent.contains(hidden):
				return "The sync must not send '%s'." % hidden
		var bench: Vector3 = HullabalooTown.spot(HullabalooHub.READ_AT.Bench)
		for who: String in [gid, hid]:
			farm.walkers_node.on_moon[who] = {"moon": Shuttle.HULLABALOO, "pose": [bench.x, bench.y, bench.z, 0.0, 0.0]}
		var test_id: String = CurioCase.shown(copy.world_seed, curio)["test"] + "@%d" % day
		var at: float = GameClock.elapsed_days
		var wrong: Variant = _ask(guest, &"test_curio", [curio, test_id, _answer(copy.world_seed, curio) + 31.0])
		if not wrong is Dictionary or wrong.get("right", true) or str(wrong.get("hint", "")) == "":
			return "A guest's wrong answer must come back with a hint: %s" % [wrong]
		if absf(GameClock.elapsed_days - at - 1.0 / 24.0) > 1e-9:
			return "A guest's wrong answer costs 1 hour on the host's clock."
		var done: Variant = _ask(guest, &"test_curio", [curio, test_id, _answer(copy.world_seed, curio)])
		if not done is Dictionary or not done.get("right", false) or done["boast"] != 1 or done["text"] == "":
			return "The guest couldn't prove a gadget: %s" % [done]
		if done["lives_up"] != CurioCase.verdict(copy.world_seed, curio)["lives_up"]:
			return "The host's verdict and the guest's own reading of it must agree."
		if not _same(guest):
			return "The Boast and the shelf come with the host's word."
		if CurioCase.boasts_total(copy.boasts) != 1 or CurioCase.shelf(copy.curios, copy.world_seed).size() != 1 or CurioCase.boasts_left(copy.boasts, GameClock.get_day_index()) != 5:
			return "The guest must see the shelf and the Boast: %s %s" % [copy.curios, copy.boasts]
		# The host proves a piece the guest carries.
		took = _ask(guest, &"take_hullabaloo_find", [CurioCase.find_id(1), day])
		var second: String = CurioCase.curio_id(day, 1)
		var by_host: Dictionary = farm.test_curio(second, CurioCase.shown(farm.world_seed, second)["test"], _answer(farm.world_seed, second), hid)
		if took != "" or not by_host.get("right", false) or not _same(guest) or CurioCase.boasts_total(copy.boasts) != 2:
			return "Anybody there may prove a friend's gadget: %s %s" % [took, by_host]
		if farm.credits != credits or copy.credits != credits:
			return "None of it is worth a CR."
		return "")


func test_a_guests_own_game_makes_nothing() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		var day: int = GameClock.get_day_index()
		farm.player_places[gid] = [Shuttle.HULLABALOO, 0]
		if _ask(guest, &"take_hullabaloo_find", [CurioCase.find_id(2), day]) != "" or not _same(guest):
			return "The guest couldn't take a find."
		var curio: String = CurioCase.curio_id(day, 2)
		var before: String = var_to_str([copy.curios, copy.boasts, copy.hullabaloo_finds_taken])
		var at: float = GameClock.elapsed_days
		copy.player_places[gid] = [Shuttle.HULLABALOO, 0]
		FarmCommands.guest = true
		var took: String = copy.take_hullabaloo_find(CurioCase.find_id(3), day, gid)
		var right: Dictionary = copy.test_curio(curio, CurioCase.shown(copy.world_seed, curio)["test"], _answer(copy.world_seed, curio), gid)
		var wrong: Dictionary = copy.test_curio(curio, CurioCase.shown(copy.world_seed, curio)["test"], 1.0e6, gid)
		FarmCommands.guest = false
		if took == "" or right.get("ok", true) or wrong.get("ok", true):
			return "A guest's own game must refuse to take and to judge."
		if var_to_str([copy.curios, copy.boasts, copy.hullabaloo_finds_taken]) != before or GameClock.elapsed_days != at:
			return "A guest's own game made a piece, a Boast or an hour."
		# Nonsense from a guest is refused and changes nothing on the host.
		var host_before: String = var_to_str([farm.curios, farm.boasts, farm.hullabaloo_finds_taken])
		for args: Array in [[curio, "two_baths"], [curio, "two_baths", "20.0"], [curio, "two_baths", 20], [7, "two_baths", 20.0], [curio, "guess", 20.0], ["h0_0", "two_baths", 20.0]]:
			var answer: Variant = _ask(guest, &"test_curio", args)
			if answer is Dictionary and answer.get("ok", false):
				return "The host must refuse %s." % [args]
		for args: Array in [[CurioCase.find_id(4)], [CurioCase.find_id(4), "today"], [CurioCase.find_id(4), day - 1], ["rm_f9", day]]:
			var answer: Variant = _ask(guest, &"take_hullabaloo_find", args)
			if answer is String and answer == "":
				return "The host must refuse %s." % [args]
		if var_to_str([farm.curios, farm.boasts, farm.hullabaloo_finds_taken]) != host_before:
			return "A refused request changed the host's farm."
		return "")
