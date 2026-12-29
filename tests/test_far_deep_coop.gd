extends "res://tests/coop_net.gd"
## Real loopback sessions for far-zone commands and late-join farm snapshots.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const SEED: int = 424242


func _guest_command(guest: Node, action: StringName, arguments: Array) -> String:
	var replies: Array = _request(guest, action, arguments)
	if not _until(func() -> bool: return not replies.is_empty()):
		return "Timed out waiting for %s." % action
	return replies[0]


func _at_depth(gs: GameStateScript, zone: String, depth: int, at: Vector3) -> void:
	gs.rover_zone = zone
	gs.rover_depth = depth
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)


func test_ice_depth_two_level_gate_applies_to_host_and_guest() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	if not _got(guest, "joined"):
		return _finish("The guest could not join the Ice Caves farm.")
	var gs: GameStateScript = host.commands.state
	var gid: String = guest.commands.state.local_player_id
	var depth: int = IceDepth.DEEP_DEPTH
	_at_depth(gs, IceDepth.ZONE, depth - 1, ZoneDepth.descent_position(depth - 1))
	gs.player_places[gs.local_player_id] = [IceDepth.ZONE, depth - 1]
	gs.player_places[gid] = [IceDepth.ZONE, depth - 1]
	gs.zones_unlocked.append(IceDepth.ZONE)
	var level: int = gs.lab_gate_level(IceDepth.DEEP_GATE)
	gs.lab_xp = gs.xp_for_level(level - 1)
	var shut: String = gs.ice_deep_problem()
	var epoch: int = gs.rover_epoch
	var host_reply: String = host.commands.execute(gs.local_player_id, &"change_depth", [depth])
	var guest_reply: String = _guest_command(guest, &"change_depth", [depth])
	if shut.is_empty() or host_reply != shut or guest_reply != shut or gs.rover_depth != depth - 1 or gs.rover_epoch != epoch:
		return _finish("Expected the Ice hatch gate for both players (%s), got host %s and guest %s at depth %d." % [shut, host_reply, guest_reply, gs.rover_depth])
	gs.lab_xp = gs.xp_for_level(level)
	gs.player_places[gid] = [IceDepth.ZONE, 0]
	guest_reply = _guest_command(guest, &"change_depth", [depth])
	if guest_reply != "Only someone with the rover can take it up or down." or gs.rover_depth != depth - 1:
		return _finish("The Ice guest at the hub got the wrong result for a deeper hatch (%s)." % guest_reply)
	gs.player_places[gs.local_player_id] = [ZonePresence.DOME, 0]
	gs.player_places[gid] = [IceDepth.ZONE, depth - 1]
	guest_reply = _guest_command(guest, &"change_depth", [depth])
	if guest_reply != "" or gs.rover_depth != depth or gs.deepest_depth.get(IceDepth.ZONE) != depth:
		return _finish("The guest could not descend through the open Ice hatch (%s, depth %d)." % [guest_reply, gs.rover_depth])
	return _finish("")


func test_polar_deep_gate_applies_to_a_guest_at_the_hatch() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	if not _got(guest, "joined"):
		return _finish("The guest could not join the Polar Caps farm.")
	var gs: GameStateScript = host.commands.state
	var gid: String = guest.commands.state.local_player_id
	_at_depth(gs, PolarDepth.ZONE, 1, ZoneDepth.descent_position(1))
	gs.player_places[gid] = [PolarDepth.ZONE, 1]
	gs.lab_xp = gs.xp_for_level(65)
	var shut: String = gs.polar_deep_problem()
	var epoch: int = gs.rover_epoch
	var reply: String = _guest_command(guest, &"change_depth", [2])
	if shut.is_empty() or reply != shut or gs.rover_depth != 1 or gs.rover_epoch != epoch:
		return _finish("The guest got '%s' at the closed Polar Caps hatch." % reply)
	# Presence uses the live session roster, so supply the loopback host's roster for this report.
	var held_players: Array[String] = CoopSession.players
	CoopSession.players = host.players.duplicate()
	var foot_reply: String = _guest_command(guest, &"report_place", [PolarDepth.ZONE, 2])
	CoopSession.players = held_players
	if foot_reply != shut or gs.depth_of(gid) != 1:
		return _finish("The guest reporting depth 2 on foot got '%s'." % foot_reply)
	gs.lab_xp = gs.xp_for_level(66)
	reply = _guest_command(guest, &"change_depth", [2])
	if reply != "" or gs.rover_depth != 2:
		return _finish("The guest got '%s' at the open Polar Caps hatch." % reply)
	return _finish("")


func _guest_descent(zone: String, from_depth: int, hatch: Vector3) -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	if not _got(guest, "joined"):
		return _finish("The guest could not join the %s farm." % zone)
	var gs: GameStateScript = host.commands.state
	var gid: String = guest.commands.state.local_player_id
	var target: int = from_depth + 1
	_at_depth(gs, zone, from_depth, hatch)
	gs.player_places[gs.local_player_id] = [zone, from_depth]
	for elsewhere: Array in [[ZonePresence.DOME, 0], [zone, target]]:
		gs.player_places[gid] = elsewhere
		var refused: String = _guest_command(guest, &"change_depth", [target])
		if refused != "Only someone with the rover can take it up or down." or gs.rover_depth != from_depth:
			return _finish("%s let the host's place stand in for the guest's %s (%s, depth %d)." % [zone, elsewhere, refused, gs.rover_depth])

	gs.player_places[gs.local_player_id] = [ZonePresence.DOME, 0]
	gs.player_places[gid] = [zone, from_depth]
	_at_depth(gs, zone, from_depth, hatch + Vector3(20.0, 0.0, 0.0))
	var far: String = _guest_command(guest, &"change_depth", [target])
	if far != "The rover is too far from that." or gs.rover_depth != from_depth:
		return _finish("%s guest got the wrong result from beyond hatch reach (%s, depth %d)." % [zone, far, gs.rover_depth])

	_at_depth(gs, zone, from_depth, hatch)
	var reply: String = _guest_command(guest, &"change_depth", [target])
	var pose: Transform3D = ZoneDepth.arrival_pose(target, true, false)
	if reply != "" or gs.rover_depth != target or not gs.parked_rover_transform(gs.TUNNEL_ROVER).is_equal_approx(pose):
		return _finish("%s guest at the hatch could not descend to %d (%s, depth %d)." % [zone, target, reply, gs.rover_depth])
	return _finish("")


func test_polar_caps_guest_descends_from_the_hub_using_their_own_place() -> String:
	return _guest_descent(PolarDepth.ZONE, 0, PolarDepth.hatch_position())


func test_valles_guest_descends_to_depth_two_using_their_own_place() -> String:
	return _guest_descent(VallesDepth.ZONE, 1, ZoneDepth.descent_position(1))


func test_olympus_guest_descends_to_depth_two_using_their_own_place() -> String:
	return _guest_descent(OlympusDepth.ZONE, 1, ZoneDepth.descent_position(1))


func test_far_zone_fast_travel_requires_the_same_unlock_for_host_and_guest() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	if not _got(guest, "joined"):
		return _finish("The guest could not join the farm with the fast-travel console.")
	var gs: GameStateScript = host.commands.state
	var gid: String = guest.commands.state.local_player_id
	gs.player_places[gs.local_player_id] = [ZonePresence.DOME, 0]
	gs.player_places[gid] = [ZonePresence.DOME, 0]
	var elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.25
	var problem: String = ""
	for zone: String in [PolarDepth.ZONE, VallesDepth.ZONE, OlympusDepth.ZONE]:
		var host_reply: String = host.commands.execute(gs.local_player_id, &"fast_travel", [zone])
		var guest_reply: String = _guest_command(guest, &"fast_travel", [zone])
		if host_reply != FastTravel.text("no_zone") or guest_reply != host_reply or gs.rover_zone != "" or gs.place_of(gid) != ZonePresence.DOME:
			problem = "%s fast travel should be locked for both players (host %s, guest %s)." % [zone, host_reply, guest_reply]
			break
		gs.zones_unlocked.append(zone)
		guest_reply = _guest_command(guest, &"fast_travel", [zone])
		if guest_reply != "" or gs.in_transit_of(gid) != [zone, 0] or gs.rover_zone != zone or gs.rover_depth != 0:
			problem = "The guest could not fast-travel to %s after unlocking it (%s)." % [zone, guest_reply]
			break
		var held := CoopSession.players.duplicate()
		CoopSession.players.assign(host.players)
		guest_reply = _guest_command(guest, &"report_place", [zone, 0])
		CoopSession.players.assign(held)
		if guest_reply != "" or gs.place_of(gid) != zone:
			problem = "The guest could not arrive at %s (%s)." % [zone, guest_reply]
			break
		gs.rover_zone = ""
		gs.player_places[gid] = [ZonePresence.DOME, 0]
	GameClock.elapsed_days = elapsed
	return _finish(problem)


func _late_join(zone: String, depth: int) -> String:
	var elapsed: float = GameClock.elapsed_days
	var speed: float = GameClock.seconds_per_day
	var paused: bool = GameClock.paused
	var open: bool = SaveGame.farm_open
	var was_guest: bool = FarmCommands.guest
	var host: Node = _host()
	var gs: GameStateScript = host.commands.state
	gs.set_world_seed(SEED)
	gs.zones_unlocked.append(zone)
	var gate: String = PolarDepth.DEEP_GATE if zone == PolarDepth.ZONE else IceDepth.DEEP_GATE
	gs.lab_xp = gs.xp_for_level(gs.lab_gate_level(gate))
	gs.deepest_depth[zone] = depth
	gs.rover_in_tunnels = true
	_at_depth(gs, zone, depth, ZoneDepth.ascent_position() + Vector3(0.25, 0.0, 0.5))
	gs.player_places[gs.local_player_id] = [zone, depth]
	GameClock.elapsed_days = 7.25
	var day: int = GameClock.get_day_index()

	var host_sync: Node = SyncScript.new()
	host_sync.start(host, gs)
	var guest: Node = _session()
	guest.commands.state.set_world_seed(SEED + 1)
	var guest_sync: Node = SyncScript.new()
	guest_sync.start(guest, guest.commands.state)
	FarmCommands.guest = true  # FarmSync follows the clock on this process.
	guest.join(LOCAL, host.port())
	var problem: String = "The %s farm snapshot did not reach the late guest." % zone
	if _until(func() -> bool: return guest_sync.has_farm()):
		problem = _check_snapshot(gs, guest.commands.state, zone, depth, day)

	host_sync.free()
	guest_sync.free()
	problem = _finish(problem)
	FarmCommands.guest = was_guest
	GameClock.elapsed_days = elapsed
	GameClock.seconds_per_day = speed
	GameClock.paused = paused
	SaveGame.farm_open = open
	return problem


func _check_snapshot(host: GameStateScript, guest: GameStateScript, zone: String, depth: int, day: int) -> String:
	if guest.rover_zone != zone or guest.rover_depth != depth:
		return "The late guest got rover zone %s depth %d, expected %s depth %d." % [guest.rover_zone, guest.rover_depth, zone, depth]
	if not guest.parked_rover_transform(guest.TUNNEL_ROVER).is_equal_approx(host.parked_rover_transform(host.TUNNEL_ROVER)):
		return "The late guest got the wrong rover pose in %s." % zone
	if guest.place_of(host.local_player_id) != zone or guest.depth_of(host.local_player_id) != depth:
		return "The late guest got the wrong host place in %s." % zone
	if guest.deepest_depth.get(zone) != depth or not guest.zones_unlocked.has(zone):
		return "The late guest lost the unlock or depth record for %s." % zone
	if zone == IceDepth.ZONE:
		return _check_ice_layout(host, guest, day)
	if zone == PolarDepth.ZONE:
		var ours: Dictionary = PolarDepth.layout(host.world_seed, depth, day)
		var theirs: Dictionary = PolarDepth.layout(guest.world_seed, guest.rover_depth, GameClock.get_day_index())
		if ours.is_empty() or ours != theirs:
			return "The late guest got a different Polar Caps layout."
	return ""


func _check_ice_layout(host: GameStateScript, guest: GameStateScript, day: int) -> String:
	if guest.world_seed != host.world_seed or GameClock.get_day_index() != day:
		return "The late guest got the wrong Ice Caves seed or day."
	var ours: Dictionary = IceDepth.layout(host.world_seed, host.rover_depth, day)
	var theirs: Dictionary = IceDepth.layout(guest.world_seed, guest.rover_depth, GameClock.get_day_index())
	if ours != theirs or IcePlans.plan_of(theirs).is_empty():
		return "The late guest's Ice layout differs from the host's depth 2 plan."
	var grid: PackedStringArray = theirs["grid"]
	var open: int = 0
	for row: String in grid:
		open += row.count(".")
	if open < 100:
		return "The Ice layout has only %d open cells." % open
	return ""


func test_late_guest_gets_ice_depth_two_rover_and_wide_caverns() -> String:
	return _late_join(IceDepth.ZONE, IceDepth.DEEP_DEPTH)


func test_late_guest_gets_polar_caps_depth_three_and_rover_pose() -> String:
	return _late_join(PolarDepth.ZONE, 3)


func test_late_guest_gets_valles_depth_two_and_rover_pose() -> String:
	return _late_join(VallesDepth.ZONE, 2)


func test_late_guest_gets_olympus_depth_two_and_rover_pose() -> String:
	return _late_join(OlympusDepth.ZONE, 2)
