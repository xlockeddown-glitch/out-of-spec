extends "res://tests/coop_net.gd"
## The Marmalade Patch drill rig over a real connection (slice 384).

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const WD1: String = "reference_gauge"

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
	farm.set_world_seed(384)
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


## "" when the host's answer was a success, else the line.
func _works(end: Node, action: StringName, args: Array = []) -> String:
	var answer: Variant = _ask(end, action, args)
	if answer is Dictionary and answer.get("ok", false):
		return ""
	return str(answer.get("line", answer)) if answer is Dictionary else str(answer)


func _same(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.well_state == farm.well_state and copy.claim_state == farm.claim_state)


func _walk(who: String, at: Vector2) -> void:
	_host_end.commands.walkers.stand(who, Vector3(at.x, 0.0, at.y))


func _stake(farm: GameStateScript) -> Vector2:
	var seam := Vector2(ClaimCase.ensure_secret(farm).seams[0][0], ClaimCase.ensure_secret(farm).seams[0][1])
	# A whole, valid staked claim: a guest refuses a farm whose claim_state fails ClaimCase.problem.
	var state: Dictionary = ClaimCase.clean()
	state.merge({ "met": true, "scooped": true, "weighed": true, "hook": ["empty", "tin"],
		"readings": { "empty": 0.2, "tin": 1.9 }, "tries": 1,
		"lines": [{ "from": [seam.x - 10.0, seam.y], "bearing": 90.0 }, { "from": [seam.x, seam.y + 17.0], "bearing": 0.0 }],
		"stake": { "at": [seam.x, seam.y], "miss": 0.0, "cause": "", "good": true, "seam": [seam.x, seam.y],
			"true_bearings": [90.0, 0.0] } }, true)
	if ClaimCase.problem(state) != "":
		push_error("The test's staked claim is not valid: " + ClaimCase.problem(state))
	farm.claim_state = state
	farm.claim_changed.emit()
	return seam


func _valve_near(farm: GameStateScript, target: float) -> int:
	var probe: Dictionary = farm.well_state.duplicate()
	var best: int = 0
	var gap: float = INF
	for notch: int in WellRig.whole("VALVE_MAX") + 1:
		probe.valve = notch
		if absf(WellRig.true_kpa(probe) - target) < gap:
			gap = absf(WellRig.true_kpa(probe) - target)
			best = notch
	return best


func _secret_hidden(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	if not copy.well_secret.is_empty():
		return "The guest's copy holds the well gauge's offset."
	var sent: String = var_to_str(SaveGame.from_bytes(FarmSync.capture(farm), "sync"))
	if sent.contains("well_secret") or not sent.contains("well_state"):
		return "The sync sends the offset, or not the rig."
	# Every update is the same payload as the join (CoopSync.tick calls FarmSync.capture).
	var got: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync")
	if (got.data.farm as Dictionary).has("well_secret"):
		return "A sync payload carries well_secret."
	return ""


func test_protocol_and_sync_lists() -> String:
	if CoopSession.PROTOCOL != 140:
		return "The protocol should be 140 after slice 385, got %d." % CoopSession.PROTOCOL
	for changed: StringName in FarmSync.SHOWN_BY:
		if (FarmSync.SHOWN_BY[changed] as Array).has("well_secret"):
			return "%s sends the well's secret." % changed
	if FarmSync.SHOWN_BY.get(&"well_changed") != ["well_state"]:
		return "well_changed should show well_state alone."
	for action: StringName in [&"well_setup", &"well_bolt", &"well_check", &"well_trim", &"well_valve", &"well_listen",
			&"well_push", &"well_pipe", &"well_reset"]:
		if not FarmCommands.ACTIONS.has(action):
			return "%s is not a command a screen may ask for." % action
	return ""


func test_guest_works_the_rig_through_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		var seam: Vector2 = _stake(farm)
		farm.owned_standards[WD1] = 0
		if not _same(guest):
			return "The guest should see the stake."
		var why: String = _works(guest, &"well_setup")
		if why == "":
			return "The guest set the rig up without standing at the seam."
		_walk(gid, seam)
		why = _works(guest, &"well_setup")
		if why != "" or not _same(guest) or copy.well_state.stage != "set":
			return "The guest couldn't set up, or didn't see it: " + why
		if not copy.well_secret.is_empty() or farm.well_secret.is_empty():
			return "Only the host should hold the offset."
		farm.well_secret = { "offset": 18.0 }
		WellRig._redial(farm)
		var site := Vector2(farm.well_state.site[0], farm.well_state.site[1])
		_walk(gid, site + Vector2(WellRig.REACH_M + 3.0, 0.0))
		why = _works(guest, &"well_bolt")
		if why != WellRig.line("too_far"):
			return "A guest too far from the rig should be told: " + why
		_walk(gid, site)
		why = _works(guest, &"well_bolt")
		if why != "" or not _same(guest) or copy.well_state.stage != "bolted":
			return "The guest couldn't bolt: " + why
		for step: Array in [[&"well_valve", [_valve_near(farm, 120.0)]], [&"well_listen", []], [&"well_check", []],
				[&"well_trim", []], [&"well_push", [_valve_near(farm, 120.0), 0, 0]], [&"well_pipe", []]]:
			why = _works(guest, step[0], step[1])
			if why != "":
				return "The guest's %s failed: %s" % [step[0], why]
		if not _same(guest):
			return "The guest should see the same rig as the host."
		# A stale press is refused by the host; a malformed `seen` never leaves the guest's own check.
		var state_now: Dictionary = farm.well_state.duplicate(true)
		why = _works(guest, &"well_push", [0, 0, 0])
		if why != WellRig.line("moved_on") or farm.well_state != state_now:
			return "A stale push from a guest should be refused by moved_on: %s" % why
		for bad: Array in [["1", 0, 0], [1.5, 0, 0], [null, 0, 0], [[1], 0, 0]]:
			for action: StringName in [&"well_push", &"well_reset"]:
				var answer: String = _works(guest, action, bad)
				if answer == "" or farm.well_state != state_now:
					return "A malformed seen %s should be rejected for %s: %s" % [bad, action, answer]
		if not _same(guest):
			return "The guest should see the same rig as the host."
		var state: Dictionary = copy.well_state
		if state.pipes != 1 or state.depth != 1 or state.last != "ok" or float(state.dial) != float(farm.well_state.dial):
			return "The guest should see the drilled and piped section and the host's dial: %s" % [state]
		var view: Dictionary = WellRig.view(copy)
		if view.pipes != 1 or not view.rig or view.dial != float(state.dial):
			return "The guest's view should come from the shared state."
		return _secret_hidden(farm, guest)
	)


func test_the_guests_own_call_is_refused_and_a_late_guest_sees_the_rig() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var seam: Vector2 = _stake(farm)
		var hid: String = farm.local_player_id
		_walk(hid, seam)
		var setup: Dictionary = farm.well_setup(hid)
		if not setup.ok:
			return "The host couldn't set up: %s" % setup.line
		farm.well_secret = { "offset": -17.0 }
		farm.well_bolt(hid)
		var before: Dictionary = farm.well_state.duplicate(true)
		_walk(copy.local_player_id, Vector2(farm.well_state.site[0], farm.well_state.site[1]))
		if not _same(guest):
			return "The guest should catch up."
		FarmCommands.guest = true
		var refused: Dictionary = copy.well_push(-1, -1, -1, copy.local_player_id)
		FarmCommands.guest = false
		if refused.ok or refused.line != WellRig.line("not_host") or copy.well_state != before:
			return "A guest's own direct call should be refused with the not_host line: %s" % [refused.line]
		var late: Node = _join()
		if late == null:
			return "The late guest got no farm."
		var seen: GameStateScript = late.commands.state
		if seen.well_state != farm.well_state or seen.well_state.stage != "bolted":
			return "A late guest should see the rig as it is."
		if not seen.well_secret.is_empty():
			return "A late guest got the offset."
		return _secret_hidden(farm, late)
	)
