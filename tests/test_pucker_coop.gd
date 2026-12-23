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


## As _ask, but with nothing looked at on the guest's side first.
func _send(end: Node, action: StringName, args: Array) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link["tokens"] = float(SessionScript.BURST)
	var got: Array = []
	var ask: Callable = func() -> void: got.append(await end.commands.remote.call(action, args))
	ask.call()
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
		if str(far_ans) != PuckerCase.line("too_far") or farm.pucker_state != clean:
			return "Guest too far should be refused at no cost: %s" % str(far_ans)
		# Walk up to Odile and meet.
		_host_end.commands.walkers.stand(gid, Vector3(PuckerCase.ODILE_AT.x, 0.0, PuckerCase.ODILE_AT.y))
		var meet_ans: Variant = _ask(guest, &"pucker_do", ["meet", ""])
		if str(meet_ans) != "" or farm.pucker_stage != "met":
			return "Guest could not meet Odile: %s" % str(meet_ans)
		var met: Dictionary = farm.pucker_state.duplicate()
		var odd: Dictionary[Array, String] = {
			["meet", ""]: PuckerCase.line("not_now"), ["meet", "q7"]: PuckerCase.line("not_now"),
			["drain", ""]: PuckerCase.line("bad_job"), ["", ""]: PuckerCase.line("bad_job"),
			[]: CommandsScript.BAD_REQUEST_REFUSAL, ["meet"]: CommandsScript.BAD_REQUEST_REFUSAL,
			["meet", "", ""]: CommandsScript.BAD_REQUEST_REFUSAL,
			[1, ""]: guest.commands.bad_argument_text("job"), ["meet", 7]: guest.commands.bad_argument_text("value"),
			["meet", ["q7"]]: guest.commands.bad_argument_text("value"),
		}
		for args: Array in odd:
			# As the game asks, then straight over the wire, past the guest's own check.
			for got: Variant in [_ask(guest, &"pucker_do", args), _send(guest, &"pucker_do", args)]:
				if odd[args] == "" or not got is String or got != odd[args]:
					return "%s was answered with '%s', not '%s'." % [args, got, odd[args]]
			if farm.pucker_state != met:
				return "%s changed the lake." % [args]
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


## A guest whose farm is the game's own, with the real lake in the tree: it is drawn as the
## host has it on joining, and again when the host's lake moves on.
func test_late_guest_draws_the_lake() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var held_id: String = GameState.local_player_id
	var held_walkers: Node = GameState.walkers_node
	var problem: String = _play(func(farm: GameStateScript, _guest: Node) -> String:
		farm.pucker_state = {"mark": "q5", "day": 3}
		GameState.pucker_state = PuckerCase.clean()
		var lake := PuckerLake.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(lake)
		var late: Node = _session()
		var spare: Node = late.commands.state
		late.commands.state = GameState
		var got: String = _late_lake(farm, late, lake)
		lake.free()
		late.leave()
		late.commands.state = spare
		return got)
	GameState.walkers_node = held_walkers
	GameState.local_player_id = held_id
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


## Who joins after How Much Lake finds it all there: the drum turning, the raft at its mooring
## and the five buoys on their squares, full size and with nothing playing.
func test_late_guest_finds_drum_raft_and_buoys() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var held_id: String = GameState.local_player_id
	var held_walkers: Node = GameState.walkers_node
	var problem: String = _play(func(farm: GameStateScript, _guest: Node) -> String:
		farm.pucker_state = {"mark": "q4", "day": 3}
		GameState.pucker_state = PuckerCase.clean()
		var lake := PuckerLake.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(lake)
		var late: Node = _session()
		var spare: Node = late.commands.state
		late.commands.state = GameState
		var sync: Node = _watch(late)
		late.join(LOCAL, _host_end.port())
		var got: String = "The late guest did not join: %s" % [_stopped]
		if _both(func() -> bool: return sync.has_farm()):
			got = _standing_after_q34(lake.view as PuckerLook.View)
		lake.free()
		late.leave()
		late.commands.state = spare
		return got)
	GameState.walkers_node = held_walkers
	GameState.local_player_id = held_id
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func _standing_after_q34(view: PuckerLook.View) -> String:
	for key: String in ["drum", "raft", "buoys"]:
		if not view._features.has(key):
			return "The late guest's lake has no %s: %s." % [key, view._features.keys()]
	var props: Dictionary[String, Array] = {}
	for key: String in ["drum", "raft", "buoys"]:
		props[key] = view._features[key].find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is PuckerProps)
		for prop: PuckerProps in props[key]:
			if not prop.scale.is_equal_approx(Vector3.ONE):
				return "The late guest's %s stands at %s of its size." % [key, prop.scale]
	if props["drum"].size() != 1 or not props["drum"][0].running:
		return "The late guest's drum should turn."
	var raft: Vector3 = (view._features["raft"].get_node("RaftSpot") as Node3D).position
	if props["raft"].size() != 1 or props["raft"][0].running or view._raft_s >= 0.0 or Vector2(raft.x, raft.z).distance_to(PuckerLook.RAFT_AT) > 0.01:
		return "The late guest's raft is at %s, not moored." % raft
	var at: Array = props["buoys"].map(func(prop: PuckerProps) -> Vector2:
		var spot: Vector3 = (prop.get_parent() as Node3D).position
		return Vector2(spot.x, spot.z))
	if at.size() != PuckerCase.SQUARES.size():
		return "The late guest sees %d buoys." % at.size()
	for i: int in at.size():
		if at[i].distance_to(PuckerLook.BUOYS_AT[i]) > 0.01:
			return "Buoy %d is at %s." % [i + 1, at[i]]
	return ""


func _late_lake(farm: GameStateScript, late: Node, lake: PuckerLake) -> String:
	var view := lake.view as PuckerLook.View
	if view.current_stage != 0:
		return "The guest's lake should start at stage 0."
	var sync: Node = _watch(late)
	late.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm()):
		return "The late guest did not join: %s" % [_stopped]
	if view.current_stage != 5 or not view._features.has("refuge") or view._old_water.visible:
		return "The late guest's lake shows stage %d, not 5 as loaded." % view.current_stage
	late.commands.walkers.stand(GameState.local_player_id, Vector3(PuckerCase.ODILE_AT.x, 0.0, PuckerCase.ODILE_AT.y))
	farm.pucker_state = {"mark": "q6", "day": 4}
	farm.pucker_changed.emit()
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return view.current_stage == 6):
		return "The guest's lake was not drawn again at stage 6."
	if not view._features.has("lilies") or view._board_label.text != str(PuckerCase.stage_row(6)["board"]):
		return "The guest's lake says stage 6 and does not show it."
	return "" if view._old_water.visible else "The guest stood by the lake and the change was not played."


## Host runs do_job (never emit or set_stage) and the guest's live PuckerLake updates via sync.
func test_guest_lake_follows_host_do_job() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var held_id: String = GameState.local_player_id
	var held_walkers: Node = GameState.walkers_node
	var problem: String = _play(func(farm: GameStateScript, _guest: Node) -> String:
		farm.pucker_state = {"mark": "drum", "day": GameClock.get_day_index() - 1}
		farm.quest_state["the_stone_that_quit"] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		farm.quest_state["how_much_lake"] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		GameState.pucker_state = PuckerCase.clean()
		var lake := PuckerLake.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(lake)
		var guest_end: Node = _session()
		var spare: Node = guest_end.commands.state
		guest_end.commands.state = GameState
		var sync: Node = _watch(guest_end)
		guest_end.join(LOCAL, _host_end.port())
		var view := lake.view as PuckerLook.View
		var err: String = ""
		if not _both(func() -> bool: return sync.has_farm()):
			err = "Guest did not join."
		if err == "":
			_host_end.commands.walkers.stand(farm.local_player_id, PuckerLook.on_ground(PuckerLook.DRUM_AT + Vector2(0.0, PuckerCase.PAN_CLEAR_M + 0.5)))
			FarmCommands.guest = false
			if farm.pucker_do("weigh", "", farm.local_player_id) != "":
				err = "Host weigh failed."
		if err == "":
			_now += 1000000
			_host_sync.tick(_now)
			if not _both(func() -> bool: return view.current_stage == 3):
				err = "Guest's lake did not reach stage 3."
		if err == "":
			farm.pucker_state = {"mark": "drops", "day": GameClock.get_day_index()}
			_host_end.commands.walkers.stand(farm.local_player_id, PuckerLook.on_ground(PuckerCase.ODILE_AT))
			FarmCommands.guest = false
			if farm.pucker_do("volume", "339", farm.local_player_id) != "":
				err = "Host volume failed."
		if err == "":
			_now += 1000000
			_host_sync.tick(_now)
			if not _both(func() -> bool: return view.current_stage == 4):
				err = "Guest's lake did not reach stage 4."
			elif view._volume_label.text != PuckerCase.volume_label():
				err = "Guest's hut label is '%s'." % view._volume_label.text
		lake.free()
		guest_end.leave()
		guest_end.commands.state = spare
		return err)
	GameState.walkers_node = held_walkers
	GameState.local_player_id = held_id
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back
