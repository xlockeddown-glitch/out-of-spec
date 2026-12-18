extends "res://tests/coop_net.gd"
## One rover, driven by whoever got there first: real connections, this machine only.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const ID: String = "rover_1"
const GUEST_ID: String = "rover_player_2"
const FAR: int = 100000000

var _made: Array[Node] = []


func _rovers(session: Node) -> Node:
	var rovers: Node = RoversScript.new()
	rovers.start(session, session.commands.state)
	session.commands.state.rover_transforms[ID] = Transform3D.IDENTITY
	session.commands.state.rover_owners[ID] = "player_1"
	if session.commands.state.rover_owners.has(GUEST_ID):
		session.commands.state.rover_transforms[GUEST_ID] = Transform3D.IDENTITY
	_made.append(rovers)
	return rovers


func _end_with(problem: String) -> String:
	for rovers: Node in _made:
		rovers.free()
	_made.clear()
	return _finish(problem)


func _at(x: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0))


func _pose(x: float, los: bool = true) -> Array:
	return [x, 0.0, 0.0, 0.0, 0.0, los]


## [host, guest, the host's rovers, the guest's], told once where the rovers are.
func _pair() -> Array:
	var host: Node = _host()
	var mine: Node = _rovers(host)
	var guest: Node = _guest(host)
	host.commands.state.rover_transforms[GUEST_ID] = Transform3D.IDENTITY
	guest.commands.state.rover_owners[GUEST_ID] = "player_2"
	guest.commands.state.rover_transforms[GUEST_ID] = Transform3D.IDENTITY
	var theirs: Node = _rovers(guest)
	mine.tick(Time.get_ticks_msec())
	_until(func() -> bool: return theirs._told_driver.has(ID) and theirs._told_driver.has(GUEST_ID))
	return [host, guest, mine, theirs]


func test_the_host_does_not_move_an_empty_rover_for_a_guest() -> String:
	var all: Array = _pair()
	var host: Node = all[0]
	var mine: Node = all[2]
	var theirs: Node = all[3]
	var state: Node = host.commands.state
	var now: int = Time.get_ticks_msec()
	# Charged control: driving 4 m works normally.
	mine._on_driven("player_2", GUEST_ID, _pose(4.0), now)
	if state.rover_transforms[GUEST_ID].origin.x != 4.0:
		return _end_with("A charged rover must drive normally")
	# Going empty while holding the guest lease grants one coast budget.
	state.rover_battery[GUEST_ID] = RoverBattery.DRAIN_PER_M * 2.0
	mine._on_driven("player_2", GUEST_ID, _pose(8.0), now + 500)
	if not RoverBattery.is_empty(state.rover_charge(GUEST_ID)) or state.rover_transforms[GUEST_ID].origin.x != 8.0:
		return _end_with("The drive that drains the pack to 0 must be accepted")
	# Coasting within EMPTY_COAST_M is accepted.
	mine._on_driven("player_2", GUEST_ID, _pose(12.0), now + 1000)
	if state.rover_transforms[GUEST_ID].origin.x != 12.0:
		return _end_with("Coasting within the budget must be accepted")
	# Exceeding the remaining coast budget is refused, drops the lease, and re-tells the pose.
	mine._on_driven("player_2", GUEST_ID, _pose(20.0), now + 2000)
	if state.rover_transforms[GUEST_ID].origin.x != 12.0 or mine.driver(GUEST_ID) != "":
		return _end_with("Past the coast budget must be refused and drop the lease")
	mine.tick(now + 2100)
	if not _until(func() -> bool: return theirs.place(GUEST_ID).origin.x == 12.0 and theirs.driver(GUEST_ID) == ""):
		return _end_with("The guest must be re-told the stopped pose")
	# A rover that went empty without a guest lease gets no coast budget (0 m).
	mine._forget()
	mine._on_driven("player_2", GUEST_ID, _pose(13.0), now + 2200)
	if state.rover_transforms[GUEST_ID].origin.x != 12.0:
		return _end_with("An already-stopped rover must not be given a fresh coast budget")
	# Recharge restores driving.
	state.rover_battery.erase(GUEST_ID)
	mine._on_driven("player_2", GUEST_ID, _pose(14.0), now + 2300)
	return _end_with("" if state.rover_transforms[GUEST_ID].origin.x == 14.0 else "A recharge must restore driving")


func test_an_empty_rover_in_pit_water_may_only_move_to_the_clear_spot() -> String:
	var all: Array = _pair()
	var host: Node = all[0]
	var mine: Node = all[2]
	var state: Node = host.commands.state
	var dug: Dictionary[Vector2i, int] = { Vector2i(-1, 11): Terrain.MAX_DIG_STEPS }
	var pieces: Dictionary[Vector2i, int] = {}
	PitWater.use(PitWater.work_out(dug, pieces), dug)
	var in_water := Vector2(-1.5, 22.5)  # inside pit water cell (-1, 11) and ZoneDepth.START_CELL (11, 18)
	var clear: Vector2 = RoverController.clear_of_pit_water(in_water, Vector2.UP, Terrain.HALF_M)
	if clear == in_water:
		PitWater.clear()
		return _end_with("Precondition: pit water must require clearing")
	var start := Transform3D(Basis.IDENTITY, Vector3(in_water.x, 0.0, in_water.y))
	var now: int = Time.get_ticks_msec()
	var wrong: Vector2 = in_water + (in_water - clear).normalized() * 3.0
	# Charged control: moving to `wrong` is within bounds and reach.
	state.rover_transforms[GUEST_ID] = start
	mine._poses.erase(GUEST_ID)
	mine._reach.erase(GUEST_ID)
	mine._on_driven("player_2", GUEST_ID, [wrong.x, 0.0, wrong.y, 0.0, 0.0, true], now)
	if Vector2(state.rover_transforms[GUEST_ID].origin.x, state.rover_transforms[GUEST_ID].origin.z) != wrong:
		PitWater.clear()
		return _end_with("Precondition: wrong-direction pose must be valid when charged")
	# Moving in another direction (not to clear) is refused when empty, even from water.
	state.rover_transforms[GUEST_ID] = start
	state.rover_battery[GUEST_ID] = 0.0
	mine._poses.erase(GUEST_ID)
	mine._reach.erase(GUEST_ID)
	mine._on_driven("player_2", GUEST_ID, [wrong.x, 0.0, wrong.y, 0.0, 0.0, true], now + 500)
	if state.rover_transforms[GUEST_ID].origin != start.origin:
		PitWater.clear()
		return _end_with("An empty rover in water must not move away from the clear spot")
	# Moving to the clear spot is accepted.
	mine._on_driven("player_2", GUEST_ID, [clear.x, 0.0, clear.y, 0.0, 0.0, true], now + 1000)
	if Vector2(state.rover_transforms[GUEST_ID].origin.x, state.rover_transforms[GUEST_ID].origin.z) != clear:
		PitWater.clear()
		return _end_with("An empty rover in farm water must be allowed onto the clear spot")
	# TUNNEL_ROVER at a valid zone-grid pose (charged control succeeds) is never exempted by farm water.
	var shared: String = state.TUNNEL_ROVER
	state.rover_zone = state.TUNNELS_ZONE
	state.rover_depth = 1
	state.rover_transforms[shared] = start
	state.player_places["player_2"] = [state.TUNNELS_ZONE, 1]
	mine._on_driven("player_2", shared, [clear.x, 0.0, clear.y, 0.0, 0.0, true, state.rover_epoch], now + 1500)
	if Vector2(state.rover_transforms[shared].origin.x, state.rover_transforms[shared].origin.z) != clear:
		PitWater.clear()
		return _end_with("Precondition: clear pose must be valid in the zone grid when charged")
	state.rover_transforms[shared] = start
	state.rover_battery[shared] = 0.0
	mine._poses.erase(shared)
	mine._reach.erase(shared)
	mine._on_driven("player_2", shared, [clear.x, 0.0, clear.y, 0.0, 0.0, true, state.rover_epoch], now + 2000)
	PitWater.clear()
	return _end_with("" if state.rover_transforms[shared].origin == start.origin else "Farm pit water must not exempt TUNNEL_ROVER")


func test_alone_the_rover_moves_here_and_nothing_is_kept() -> String:
	var rovers: Node = _rovers(_session())
	var moves: bool = rovers.moves_here(ID, false) and rovers.moves_here(ID, true)
	rovers.moved(ID, _at(3.0), 1.0, true)
	var kept: bool = not rovers._poses.is_empty() or rovers.driver(ID) != ""
	return _end_with("" if moves and not kept else "Alone, the rover is the player's and nothing is shared")


func test_a_guest_drives_their_own_rover_and_not_the_hosts() -> String:
	var all: Array = _pair()
	var host: Node = all[0]
	var mine: Node = all[2]
	var theirs: Node = all[3]
	if theirs.moves_here(ID, true) or mine.moves_here(GUEST_ID, true):
		return _end_with("Neither player may drive the other's farm rover")
	if theirs.moves_here(GUEST_ID, false) or not mine.moves_here(ID, false):
		return _end_with("A parked rover only moves on the host for the host's own rover")
	if not theirs.moves_here(GUEST_ID, true):
		return _end_with("A guest may drive their own rover")
	var error: float = host.commands.state.steering.error
	theirs.moved(GUEST_ID, _at(2.0), 3.0, true)
	if not _until(func() -> bool: return mine.driver(GUEST_ID) == "player_2"):
		return _end_with("The host must see who drives")
	if host.commands.state.rover_transforms[GUEST_ID] != _at(2.0) or mine.place(GUEST_ID) != _at(2.0):
		return _end_with("The host must know where it is, got %s" % host.commands.state.rover_transforms[GUEST_ID])
	if host.commands.state.steering.error == error:
		return _end_with("Driving must wear the host's steering")
	if mine.moves_here(GUEST_ID, true):
		return _end_with("The host must not drive the guest's rover")
	mine.tick(FAR * 2)
	return _end_with("" if mine.driver(GUEST_ID) == "" else "A driver who is gone quiet is done")


func test_the_first_to_drive_drives() -> String:
	var all: Array = _pair()
	var host: Node = all[0]
	var guest: Node = all[1]
	var mine: Node = all[2]
	var theirs: Node = all[3]
	# Shared lease contention applies to the shared zone trip rover (TUNNEL_ROVER).
	var shared: String = host.commands.state.TUNNEL_ROVER
	for state: Node in [host.commands.state, guest.commands.state]:
		state.rover_zone = "lava_tubes"
		state.rover_transforms[shared] = Transform3D.IDENTITY
	host.commands.state.player_places["player_2"] = ["lava_tubes", 0]
	mine.tick(Time.get_ticks_msec())
	_until(func() -> bool: return theirs._told_driver.has(shared))
	if not mine.moves_here(shared, true):
		return _end_with("The host may drive")
	# Both at once: the guest learns that the host was first.
	theirs.moves_here(shared, true)
	theirs.moved(shared, _at(1.0), 1.0, true)
	mine.moved(shared, _at(-1.0), 1.0, true)
	mine.tick(Time.get_ticks_msec() + RoversScript.MOVING_MS)
	if not _until(func() -> bool: return theirs.driver(shared) == "player_1"):
		return _end_with("The guest must be told, got %s" % theirs.driver(shared))
	if theirs.moves_here(shared, true) or theirs.place(shared) != _at(-1.0) or theirs.speed(shared) != 1.0:
		return _end_with("The guest must follow the host's rover, got %s" % theirs.place(shared))
	if mine.driver(shared) != "player_1":
		return _end_with("The guest must not take it")
	var later: int = Time.get_ticks_msec() + RoversScript.MOVING_MS
	mine.tick(later)
	mine.tick(later + RoversScript.HOLD_MS + 1)
	_until(func() -> bool: return theirs.driver(shared) == "")
	return _end_with("" if theirs.moves_here(shared, true) else "The guest must hear at once that the host stopped")


func test_a_rover_goes_no_farther_than_it_can() -> String:
	var all: Array = _pair()
	var state: Node = all[0].commands.state
	var mine: Node = all[2]
	mine._on_driven("player_2", GUEST_ID, _pose(14.0), 1000)
	mine._on_driven("player_2", GUEST_ID, _pose(0.0), 1100)
	if state.rover_transforms[GUEST_ID] != _at(14.0) or mine.driver(GUEST_ID) != "":
		return _end_with("Too far must be refused and end the drive")
	mine._on_driven("player_2", GUEST_ID, _pose(0.0), 3100)
	if state.rover_transforms[GUEST_ID] != _at(0.0):
		return _end_with("It may go as far as its speed allows")
	mine._on_driven("player_2", "rover_9", _pose(0.0), 9000)
	return _end_with("" if not state.rover_transforms.has("rover_9") else "A guest makes no rovers")


func test_a_guest_the_host_never_answers_stops() -> String:
	var all: Array = _pair()
	var theirs: Node = all[3]
	theirs.moves_here(GUEST_ID, true, 1000)
	theirs._on_told(GUEST_ID, "", _pose(5.0), 1400)
	if not theirs.moves_here(GUEST_ID, true, 1400):
		return _end_with("An old word must not stop a guest who just began")
	theirs._on_told(GUEST_ID, "", _pose(5.0), 2501)
	return _end_with("" if theirs.driver(GUEST_ID) == "" and theirs.place(GUEST_ID) == _at(5.0) else "The host's word must win")


func test_a_guest_taking_the_wheel_clears_the_rovers_route() -> String:
	var all: Array = _pair()
	var state: Node = all[0].commands.state
	var mine: Node = all[2]
	state.rover_routes[GUEST_ID] = { "stops": ["dome_door", "bram_bay"], "index": 0 }
	mine._on_driven("player_2", GUEST_ID, _pose(1.0), 5000)
	return _end_with("" if mine.driver(GUEST_ID) == "player_2" and not state.rover_routes.has(GUEST_ID) else "A guest taking the wheel must clear the route")


func test_the_relay_is_seen_from_a_guest_s_rover_only_if_the_host_has_none_here() -> String:
	var all: Array = _pair()
	var state: Node = all[0].commands.state
	var mine: Node = all[2]
	mine._on_driven("player_2", GUEST_ID, _pose(1.0, false), 5000)
	if state.rover_uplinks.get(GUEST_ID) != false:
		return _end_with("With the host in the dome the driver says")
	mine.moves_here(GUEST_ID, false, 5100)
	mine._on_driven("player_2", GUEST_ID, _pose(1.0, true), 5200)
	return _end_with("" if state.rover_uplinks[GUEST_ID] == false else "The host's own rover looks for itself")


func test_leaving_frees_the_rover() -> String:
	var all: Array = _pair()
	var guest: Node = all[1]
	var mine: Node = all[2]
	mine._on_driven("player_2", GUEST_ID, _pose(1.0), FAR)
	guest.leave()
	_until(func() -> bool: return all[0].players.size() == 1)
	return _end_with("" if not mine._drivers.has(GUEST_ID) else "A player who left drives nothing")


func test_bad_poses_end_the_connection() -> String:
	# Not a pose at all. Numbers that are not real or not here are only refused.
	var bad: Array = [[], [0.0, 0.0, 0.0, 0.0, 0.0], [0, 0.0, 0.0, 0.0, 0.0, true], [0.0, 0.0, 0.0, 0.0, 0.0, 1]]
	for pose: Array in bad:
		var host: Node = _host()
		_rovers(host)
		var peer: ENetMultiplayerPeer = _stranger(host, true)
		peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
		peer.put_packet(var_to_bytes([SessionScript.DRIVE, ID, pose]))
		if not _until(func() -> bool: return host.players.size() == 1):
			return _end_with("%s must end the connection" % [pose])
		_end_with("")
	return ""


func test_only_poses_come_unreliably_and_not_too_many() -> String:
	for sent: Array in [[false, 1, [SessionScript.COMMAND, 1, "till", []]], [true, 1, [SessionScript.DRIVE, ID, _pose(0.0)]],
			[false, 160, [SessionScript.DRIVE, ID, _pose(0.0)]]]:
		var host: Node = _host()
		_rovers(host)
		var peer: ENetMultiplayerPeer = _stranger(host, true)
		peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if sent[0] else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
		for i: int in sent[1]:
			peer.put_packet(var_to_bytes(sent[2]))
		if not _until(func() -> bool: return host.players.size() == 1):
			return _end_with("%s must end the connection" % [sent])
		_end_with("")
	return ""


func test_driving_spends_none_of_the_commands_rate() -> String:
	var all: Array = _pair()
	var host: Node = all[0]
	var guest: Node = all[1]
	for i: int in 60:
		guest.drive(ID, _pose(0.0))
	var answer: Array = _request(guest, &"till", [Vector3i(0, 0, 0)])
	_until(func() -> bool: return not answer.is_empty())
	return _end_with("" if host.players.size() == 2 and not answer.is_empty() else "60 poses at once must not drop a guest")


func test_a_friend_who_comes_later_is_told_where_it_is_now() -> String:
	var all: Array = _pair()
	var host: Node = all[0]
	var guest: Node = all[1]
	var mine: Node = all[2]
	mine.moves_here(ID, true)
	mine.moved(ID, _at(5.0), 0.0, true)
	guest.leave()
	if not _until(func() -> bool: return host.players.size() == 1):
		return _end_with("The guest must be gone")
	mine.tick(FAR)
	host.commands.state.rover_transforms[ID] = _at(40.0)
	var late: Node = _guest(host)
	var theirs: Node = _rovers(late)
	# The farm scene has it, but has not said where yet.
	mine.moves_here(ID, false, FAR)
	mine.tick(FAR)
	if mine._poses.has(ID):
		return _end_with("The farm's place must wait for the scene's own")
	mine.moved(ID, _at(42.0), 0.0, true, FAR)
	mine.tick(FAR)
	_until(func() -> bool: return theirs._told_driver.has(ID))
	return _end_with("" if theirs.place(ID) == _at(42.0) else "Told %s" % theirs.place(ID))


func test_a_guest_on_a_shuttle_trip_cannot_lease_the_rover_with_a_late_drive() -> String:
	var all: Array = _pair()
	var state: Node = all[0].commands.state
	var mine: Node = all[2]
	state.shuttle_trips["player_2"] = { "moon": "phobos", "ends_at": 1.0e9 }
	mine._on_driven("player_2", GUEST_ID, _pose(1.0), 1000)
	if mine.driver(GUEST_ID) != "" or state.rover_transforms[GUEST_ID] != _at(0.0):
		return _end_with("A flown guest must not drive the rover: driver '%s'" % mine.driver(GUEST_ID))
	state.shuttle_trips.erase("player_2")
	mine._on_driven("player_2", GUEST_ID, _pose(1.0), 1100)
	return _end_with("" if mine.driver(GUEST_ID) == "player_2" else "Home again, the guest drives as before")


func test_a_pose_that_is_not_real_is_refused_and_the_guest_stays() -> String:
	var all: Array = _pair()
	var state: Node = all[0].commands.state
	var mine: Node = all[2]
	mine._on_driven("player_2", GUEST_ID, _pose(1.0), 1000)
	for bad: Array in [[NAN, 0.0, 0.0, 0.0, 0.0, true], [INF, 0.0, 0.0, 0.0, 0.0, true], [501.0, 0.0, 0.0, 0.0, 0.0, true],
			[0.0, 0.0, 0.0, 0.0, 12.0, true], [Terrain.HALF_M + 20.0, 0.0, 0.0, 0.0, 0.0, true]]:
		mine._on_driven("player_2", GUEST_ID, bad, 1000)
		if state.rover_transforms[GUEST_ID] != _at(1.0):
			return _end_with("%s must be refused" % [bad])
	# Near the edge, the distance allowed is not what refuses it: the edge is.
	state.park_rover(GUEST_ID, _at(Terrain.HALF_M - 1.0))
	mine._reach.erase(GUEST_ID)
	mine._poses.erase(GUEST_ID)
	mine._on_driven("player_2", GUEST_ID, _pose(Terrain.HALF_M + 3.0), 5000)
	if state.rover_transforms[GUEST_ID] != _at(Terrain.HALF_M - 1.0):
		return _end_with("A rover 3 m past the edge must be refused")
	mine._on_driven("player_2", GUEST_ID, _pose(Terrain.HALF_M + 1.0), 5100)
	if state.rover_transforms[GUEST_ID] != _at(Terrain.HALF_M + 1.0):
		return _end_with("A rover 1 m past the edge is still on the land")
	if mine.is_sane([0.0, 0.0, 0.0, 0.0, 9.6, true]) or not mine.is_sane([0.0, 0.0, 0.0, 0.0, 9.0, true]):
		return _end_with("A rover goes 9 m/s (top speed with the best parts) and no more than 9.5")
	# One packet of nonsense does not end the connection.
	all[1]._put(1, var_to_bytes([SessionScript.DRIVE, GUEST_ID, [NAN, 0.0, 0.0, 0.0, 0.0, true]]), false)
	var polls: Array = [0]
	_until(func() -> bool:
		polls[0] += 1
		return polls[0] > 100 or all[0].players.size() < 2)
	return _end_with("" if all[0].players.size() == 2 else "A refused pose must not drop its sender")


func test_walking_speed_is_accepted_and_a_rover_jump_after_a_dig_or_the_tunnel_too() -> String:
	var all: Array = _pair()
	var state: Node = all[0].commands.state
	var mine: Node = all[2]
	# A rover at its own top speed, 50 ms apart.
	for i: int in 20:
		mine._on_driven("player_2", GUEST_ID, _pose(0.3 * (i + 1)), 1000 + 50 * i)
	if state.rover_transforms[GUEST_ID] != _at(6.0):
		return _end_with("Driving at 6 m/s must be taken")
	# A dig floods its place and it is put up to 16 m away.
	mine._on_driven("player_2", GUEST_ID, _pose(22.0), 2000)
	if state.rover_transforms[GUEST_ID] != _at(22.0):
		return _end_with("The pit rescue (16 m) must be taken")
	# Into the tunnels, out again somewhere else: the host says where, and who knows it.
	state.rover_transforms[GUEST_ID] = _at(-40.0)
	state.rover_place_changed.emit()
	mine._on_driven("player_2", GUEST_ID, _pose(-39.0), 2100)
	return _end_with("" if state.rover_transforms[GUEST_ID] == _at(-39.0) else "The rover must go on from its new place")


## The steepest ground a rover drives is about 45 degrees (the dug pit's corner is 44,
## the pad's edge 42, the rover's own floor limit 45): one metre up per metre along.
func test_the_fastest_loadout_climbs_the_steepest_real_grade_without_being_refused() -> String:
	var all: Array = _pair()
	var state: Node = all[0].commands.state
	var mine: Node = all[2]
	var probe := RoverController.new()
	var speed: float = probe.max_speed_mps * Loadout.MAX_SPEED_FACTOR
	probe.free()
	var step_m: float = speed * 0.05
	# Poses stamped in the past, as the host reads its own clock for where a rover is now.
	var base: int = Time.get_ticks_msec() - 60000
	if not mine.is_sane([0.0, 0.0, 0.0, 0.0, speed, true]):
		return _end_with("The fastest loadout's speed must pass is_sane")
	if Vector2(step_m, step_m).length() / 0.05 <= mine.REACH_MPS:
		return _end_with("The 3D speed on this grade is meant to be past the budget, or this test proves nothing")
	# 10 s straight up a 45 degree grade (the 3D budget would be gone in about 6), a pose every 50 ms.
	for i: int in 200:
		var x: float = step_m * (i + 1)
		mine._on_driven("player_2", GUEST_ID, [x, x, 0.0, 0.0, speed, true], base + 50 * i)
		if state.rover_transforms[GUEST_ID].origin != Vector3(x, x, 0.0):
			return _end_with("The climb was refused at pose %d" % i)
	# And back down it.
	for i: int in 200:
		var x: float = step_m * 200 - step_m * (i + 1)
		mine._on_driven("player_2", GUEST_ID, [x, x, 0.0, 0.0, speed, true], base + 10000 + 50 * i)
		if state.rover_transforms[GUEST_ID].origin != Vector3(x, x, 0.0):
			return _end_with("The descent was refused at pose %d" % i)
	# A rise with no run to explain it is still a jump.
	mine._on_driven("player_2", GUEST_ID, [0.0, 17.0, 0.0, 0.0, 0.0, true], base + 20000)
	mine._on_driven("player_2", GUEST_ID, [0.0, 34.0, 0.0, 0.0, 0.0, true], base + 20050)
	return _end_with("" if state.rover_transforms[GUEST_ID].origin.y < 30.0 else "A rise without a run must still be charged")


## Drives a rover through `moved` along the farm to Lab Quarter line, 1 m a step.
func _drive_to_lab(rovers: Node, rover_id: String) -> void:
	var from: Vector2 = BiomeData.centre(BiomeData.FARM)
	var to: Vector2 = BiomeData.centre(&"lab_quarter")
	var steps: int = ceili(from.distance_to(to))
	for i: int in range(steps + 1):
		var at: Vector2 = from.lerp(to, float(i) / steps)
		rovers.moved(rover_id, Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, at.y)), 3.0, true)


func test_a_driven_surface_rover_posts_its_crossing() -> String:
	var rovers: Node = _rovers(_session())
	var state: Node = rovers.farm
	_drive_to_lab(rovers, ID)
	return _end_with("" if state.phone_log == ["Entering Lab Quarter."] else "Expected one crossing line, got %s" % [state.phone_log])


func test_the_tunnel_rover_and_unknown_rovers_never_post_a_surface_biome() -> String:
	var rovers: Node = _rovers(_session())
	var state: Node = rovers.farm
	state.rover_transforms[state.TUNNEL_ROVER] = Transform3D.IDENTITY
	# A zone trip is on: the zone rover is not "away", yet tunnel coordinates are no surface map.
	state.rover_zone = "lava_tubes"
	_drive_to_lab(rovers, state.TUNNEL_ROVER)
	_drive_to_lab(rovers, "rover_not_on_the_farm")
	return _end_with("" if state.phone_log.is_empty() else "Off the surface posted %s" % [state.phone_log])


func test_a_guest_never_posts_a_crossing() -> String:
	var all: Array = _pair()
	var theirs: Node = all[3]
	_drive_to_lab(theirs, GUEST_ID)
	return _end_with("" if theirs.farm.phone_log.is_empty() else "A guest posted %s" % [theirs.farm.phone_log])


func test_forgetting_one_rover_reseeds_only_that_rover() -> String:
	var rovers: Node = _rovers(_session())
	var state: Node = rovers.farm
	rovers.moved(ID, _at(0.0), 3.0, true)
	state.rover_transforms[GUEST_ID] = Transform3D.IDENTITY
	rovers.moved(GUEST_ID, _at(0.0), 3.0, true)
	state.rover_place_scope = ID
	rovers._forget()
	var cleared: bool = not rovers._biome_crossings.has(ID) and rovers._biome_crossings.has(GUEST_ID)
	state.rover_place_scope = ""
	rovers._forget()
	return _end_with("" if cleared and rovers._biome_crossings.is_empty() else "Forget must clear the named rover, then all")
