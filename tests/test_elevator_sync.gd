extends "res://tests/coop_net.gd"
## Slice 530: the elevator's state reaches a guest who is there, and one who joins late.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")

var _host_end: Node
var _host_sync: Node
var _syncs: Array[Node] = []
var _walkers: Array[Node] = []
var _stopped: Array[String] = []
var _now: int = 0


func _both(done: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + 3000
	var ok: bool = false
	while not ok and Time.get_ticks_msec() < deadline:
		FarmCommands.guest = false
		_host_end.poll()
		for end: Node in _sessions:
			if end != _host_end:
				FarmCommands.guest = true
				end.poll()
		FarmCommands.guest = false
		ok = done.call()
		OS.delay_msec(1)
	return ok


func _watch(end: Node) -> Node:
	var sync: Node = SyncScript.new()
	var farm: GameStateScript = end.commands.state
	sync.start(end, farm)
	sync.stopped.connect(func(msg: String) -> void: _stopped.append(msg))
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
	var held_paused: bool = GameClock.paused
	var held_waits: bool = GameClock.morning_waits
	var held_players: Array[String] = CoopSession.players.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 10.0)
	GameClock.morning_waits = false
	GameClock.paused = true
	FarmCommands.guest = false
	_host_end = _host()
	_host_sync = _watch(_host_end)
	var farm: GameStateScript = _host_end.commands.state
	farm.set_world_seed(530)
	farm.reset_credibility()
	var guest: Node = _join()
	var problem: String = "Guest failed to join: %s" % [_stopped]
	if guest != null:
		CoopSession.players.assign(_host_end.players)
		var res: Variant = body.call(farm, guest)
		problem = res if res is String else "Test stopped early."
	for node: Node in _walkers + _syncs:
		node.free()
	_walkers.clear()
	_syncs.clear()
	_stopped.clear()
	problem = _finish(problem)
	CoopSession.players.assign(held_players)
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held_day
	GameClock.paused = held_paused
	GameClock.morning_waits = held_waits
	return problem


func _reading(place: String, meter: String, pa: int, by: String) -> Dictionary:
	return { "place": place, "meter": meter, "port": true, "pa": pa, "at": 400, "by": by }


func test_guests_see_the_elevator() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		if copy.elevator_state != ElevatorCase.clean():
			return "The guest starts with %s." % copy.elevator_state
		var told: Array[String] = []
		copy.elevator_changed.connect(func() -> void: told.append(copy.elevator_stage))
		var state: Dictionary = ElevatorCase.clean()
		state["stage"] = "ordered"
		state["weights"] = 1200
		state["car"] = { "from": "lobby", "to": "f2", "left": 1.5 }
		state["second_at"] = "lobby"
		state["recorder_from"] = 380
		state["front_from"] = 390
		state["readings"] = [_reading("lobby", "second", 915, "recorder")]
		farm.elevator_state = state
		farm.elevator_changed.emit()
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.elevator_stage == "ordered"):
			return "The guest did not see the new stage."
		if copy.elevator_state != farm.elevator_state or ElevatorCase.problem(copy.elevator_state) != "":
			return "The guest has %s, the host %s." % [copy.elevator_state, farm.elevator_state]
		if not "ordered" in told:
			return "The guest's game was not told of it."
		# A change deep inside, with the dictionary itself the same one.
		ElevatorCase.add_reading(farm.elevator_state["readings"], _reading("f2", "first", 705, copy.local_player_id))
		farm.elevator_state["seen"].append("bell")
		farm.elevator_changed.emit()
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.elevator_state["seen"] == ["bell"]):
			return "The guest did not see the new reading."
		if copy.elevator_state != farm.elevator_state:
			return "The guest has %s, the host %s." % [copy.elevator_state, farm.elevator_state]
		var late: Node = _join()
		if late == null:
			return "The late guest did not join: %s" % [_stopped]
		var theirs: Dictionary = (late.commands.state as GameStateScript).elevator_state
		if theirs != farm.elevator_state or farm.elevator_state["readings"].size() != 2:
			return "The late guest has %s, the host %s." % [theirs, farm.elevator_state]
		return ""
	)
