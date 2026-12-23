extends "res://tests/coop_net.gd"
## Slice 481: Pucker Lake co-op: guest meet Odile, too far refused, live sync, and late join.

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


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link["tokens"] = float(SessionScript.BURST)
	var got: Array = _request(end, action, args)
	if not _both(func() -> bool: return not got.is_empty()):
		return "No answer to %s." % action
	return got[0]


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
	farm.set_world_seed(481)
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


func test_guest_meets_odile_and_sees_stages() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		# Too far: refused at no cost.
		_host_end.commands.walkers.stand(gid, Vector3.ZERO)
		var far_ans: Variant = _ask(guest, &"pucker_do", ["meet", ""])
		var clean: Dictionary = {"mark": "none", "day": 0}
		if str(far_ans) == "" or farm.pucker_state != clean:
			return "Guest too far should be refused at no cost."
		# Walk up to Odile and meet.
		_host_end.commands.walkers.stand(gid, Vector3(PuckerCase.ODILE_AT.x, 0.0, PuckerCase.ODILE_AT.y))
		var meet_ans: Variant = _ask(guest, &"pucker_do", ["meet", ""])
		if str(meet_ans) != "" or farm.pucker_stage != "met":
			return "Guest could not meet Odile: %s" % str(meet_ans)
		var met: Dictionary = farm.pucker_state.duplicate()
		for args: Array in [["meet", ""], ["drain", ""], ["meet", "q7"], ["", ""]]:
			if str(_ask(guest, &"pucker_do", args)) == "" or farm.pucker_state != met:
				return "A second meeting or a job that isn't there was let through: %s" % [args]
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.pucker_stage == "met"):
			return "Guest did not sync 'met'."
		# Host advances stage -> guest sees it, and is told, so the lake is drawn again there.
		var told: Array[int] = []
		copy.pucker_changed.connect(func() -> void: told.append(PuckerCase.stage(copy.pucker_state)))
		farm.pucker_state = {"mark": "q5", "day": 3}
		farm.pucker_changed.emit()
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return PuckerCase.stage(copy.pucker_state) == 5):
			return "Guest did not see stage 5."
		if not 5 in told:
			return "The guest's lake was not told of stage 5: %s" % [told]
		# Late joiner sees the stage.
		var late: Node = _join()
		if late == null:
			return "Late joiner failed."
		var late_stage: int = PuckerCase.stage((late.commands.state as GameStateScript).pucker_state)
		return "" if late_stage == 5 else "Late joiner saw stage %d instead of 5." % late_stage
	)
