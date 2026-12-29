extends "res://tests/coop_net.gd"
## Slice 320: a friend in an on-foot area is shown there, not on the farm.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const GUEST_ID: String = "player_2"

# Use the in-memory transport with the production session encoder, decoder and rate limiter.
const PeerSession = preload("res://tests/test_coop_any_peer.gd").FakeSession

func _new_session() -> Node:
	return PeerSession.new()


func _guest(host: Node) -> Node:
	var session := _session()
	session.to = host
	session.id = 100 + _sessions.size()
	session.join("walk area")
	_until(func() -> bool: return _got(session, "joined"))
	return session


var _made: Array[Node] = []


func _walkers(session: Node) -> Node:
	var state: Node = session.commands.state
	var rovers: Node = RoversScript.new()
	rovers.start(session, state)
	var walkers: Node = WalkersScript.new()
	walkers.start(session, state, rovers)
	session.commands.walkers = walkers
	_made.append_array([walkers, rovers])
	return walkers


func _end_with(problem: String) -> String:
	for node: Node in _made:
		node.free()
	_made.clear()
	CoopWalkers.forget()
	return _finish(problem)


func test_a_player_in_an_area_has_a_pose_there_only() -> String:
	var walkers: Node = _walkers(_session())
	walkers.enter_area(GUEST_ID, MineCrawl.ID, [3.0, 0.0, 4.0, 0.5, 2.0])
	if not walkers.is_in_area(GUEST_ID):
		return _end_with("enter_area must mark the player.")
	if not walkers.area_poses(MineCrawl.ID).has(GUEST_ID) or walkers.area_poses("elsewhere").has(GUEST_ID):
		return _end_with("The pose belongs to its own area.")
	walkers._on_rover_place()
	if not walkers.is_in_area(GUEST_ID):
		return _end_with("A rover move must not pull a friend out of an area.")
	walkers.leave_area(GUEST_ID)
	if walkers.is_in_area(GUEST_ID) or not walkers.area_poses(MineCrawl.ID).is_empty():
		return _end_with("leave_area must clear it.")
	return _end_with("")


func test_a_borrower_enters_from_the_tractor_on_the_pad() -> String:
	var mine := _walkers(_session())
	var own: String = mine.farm.ensure_player_rover(GUEST_ID)
	var loan: String = mine.farm.ensure_player_rover(GameState.HOST_PLAYER_ID)
	mine.borrowed[GUEST_ID] = loan
	mine.farm.player_places[GUEST_ID] = [ZonePresence.FARM, 0]
	for id: String in [ColonyRuin.ID, MaybeShed.ID]:
		var area := WalkArea.get_area(id)
		var spawn := area.cell_to_world(area.spawn_cell)
		var pad: Vector2 = ColonyRuin.PARK_AT if id == ColonyRuin.ID else MaybeShed.PARK_AT
		for here: bool in [true, false]:
			mine.farm.park_rover(loan if here else own, Transform3D(Basis.IDENTITY, Vector3(pad.x, 0.0, pad.y)))
			mine.farm.park_rover(own if here else loan, Transform3D.IDENTITY)
			if mine._may_enter_area(GUEST_ID, area, spawn) != here:
				return _end_with("The host checked the wrong tractor at " + id)
	return _end_with("")


func test_guest_returns_to_the_loan_at_the_ruin_but_walks_out_of_the_yard() -> String:
	var host := _host()
	var mine := _walkers(host)
	var guest := _guest(host)
	var theirs := _walkers(guest)
	var farm: Node = mine.farm
	farm.walkers_node = mine
	farm.tractor_job = GameState.TRACTOR_JOB_DONE
	farm.rover_zone = ZoneDepth.ZONE
	farm.trip_on_foot = true
	farm.player_places[GameState.HOST_PLAYER_ID] = [ZoneDepth.ZONE, 0]
	mine._put_in_zone(GameState.HOST_PLAYER_ID, ZoneDepth.ZONE, 0, [0.0, 0.0, 0.0, 0.0, 0.0])
	farm.park_rover(farm.ensure_player_rover(GUEST_ID), Transform3D.IDENTITY)
	var now := Time.get_ticks_msec()
	for room: String in [ColonyRuin.ID, MaybeShed.ID]:
		var area := WalkArea.get_area(room)
		var pad := ColonyRuin.PARK_AT if room == ColonyRuin.ID else MaybeShed.PARK_AT
		var at := Vector3(pad.x, Terrain.height(pad, farm.dug), pad.y)
		farm.park_rover(farm.ROVER, Transform3D(Basis.IDENTITY, at))
		mine.stand(GUEST_ID, at + Vector3.LEFT)
		var loan := _request(guest, &"borrow_tractor", [farm.ROVER])
		if not _until(func() -> bool: return not loan.is_empty()) or loan != [""]:
			return _end_with("The guest could not borrow the tractor at " + room)
		theirs.area_moved(room, area.cell_to_world(area.spawn_cell), 0.0, 0.0, now)
		host.poll()
		if not mine.is_in_area(GUEST_ID, room):
			return _end_with("The host missed the borrower entering " + room)
		mine._area_at[GUEST_ID] -= 20000
		now += 100
		if room == ColonyRuin.ID:
			theirs.area_moved(room, area.cell_to_world(area.breaker_in("hab").cell), 0.0, 0.0, now)
			host.poll()
			var thrown := _request(guest, &"throw_walk_breaker", [room, "hab"])
			if not _until(func() -> bool: return not thrown.is_empty()) or thrown != [""] or not farm.walk_area_state(room).is_thrown("hab"):
				return _end_with("The borrower could not throw the hab breaker.")
			theirs.leave_area(GUEST_ID)
			host.poll()
			if mine.is_in_area(GUEST_ID) or mine.is_out(GUEST_ID) or mine.borrowed.get(GUEST_ID) != farm.ROVER or theirs.borrowed != mine.borrowed:
				return _end_with("The airlock must return the guest to the borrowed seat.")
			var out := _request(guest, &"get_out_of_rover", [pad.x - 1.0, pad.y])
			if not _until(func() -> bool: return not out.is_empty()) or out != [""] or not mine.is_out_on_farm(GUEST_ID):
				return _end_with("The guest could not get out beside the borrowed tractor.")
			now += 100
		else:
			farm.maybe_state.solved.append(MaybeYard.OPENED_BY)
			theirs.area_moved(room, area.cell_to_world(MaybeYard.SHED_CELL), 0.0, 0.0, now)
			host.poll()
			theirs.leave_area(GUEST_ID)
			host.poll()
	var yard := WalkArea.get_area(MaybeYard.ID)
	theirs.area_moved(yard.id, yard.cell_to_world(MaybeYard.DOOR_LAND), 0.0, 0.0, now + 100)
	host.poll()
	if not mine.is_in_area(GUEST_ID, yard.id):
		return _end_with("The borrower could not reach the yard.")
	mine._area_at[GUEST_ID] -= 20000
	theirs.area_moved(yard.id, yard.cell_to_world(MaybeYard.GATE_CELL), 0.0, 0.0, now + 200)
	host.poll()
	theirs.leave_area(GUEST_ID)
	host.poll()
	var gate := MaybeShed.gate_spot()
	theirs.went_out(gate.x, gate.z)
	if not mine.is_out_on_farm(GUEST_ID) or mine.borrowed.has(GUEST_ID) or theirs.borrowed.has(GUEST_ID):
		return _end_with("Walking through the yard gate must return the tractor on both screens.")
	return _end_with("")


func test_yard_gate_binds_the_guests_own_tractor_without_moving_it() -> String:
	var held := SaveGame.snapshot()
	var local := GameState.local_player_id
	var guest := FarmCommands.guest
	var arrival := [ZoneDepth.arrive_at, ZoneDepth.arrive_from, ZoneDepth.arrive_pending]
	GameState.local_player_id = GUEST_ID
	FarmCommands.guest = false
	var own := GameState.ensure_player_rover(GUEST_ID)
	var pad := MaybeShed.PARK_AT
	var parked := Transform3D(Basis.IDENTITY, Vector3(pad.x, 0.0, pad.y))
	GameState.park_rover(own, Transform3D.IDENTITY)
	GameState.park_rover(GameState.ensure_player_rover(GameState.HOST_PLAYER_ID), parked)
	FarmCommands.guest = true
	CoopSession.late_answer.emit(&"borrow_tractor", [GameState.ROVER], "")
	ZoneDepth.arrive_at = parked
	SideRooms.set_arrival(MaybeYard.GATE)
	var live: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(live)
	var problem := ""
	if not CoopWalkers.is_out_on_farm(GUEST_ID) or live._rover.rover_id != own or not GameState.can_drive_rover(GUEST_ID, own):
		problem = "Walking out of the yard left the guest bound to the loan."
	elif live._rover.global_position.distance_to(parked.origin) < CoopWalkers.REACH_M:
		problem = "The guest's own tractor moved to the yard."
	live.free()
	ZoneDepth.arrive_at = arrival[0]
	ZoneDepth.arrive_from = arrival[1]
	ZoneDepth.arrive_pending = arrival[2]
	FarmCommands.guest = guest
	GameState.local_player_id = local
	var back := SaveGame.restore(held)
	return problem if problem != "" else back


func test_the_host_hears_a_guest_walking_in_an_area() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	var guest: Node = _guest(host)
	var theirs: Node = _walkers(guest)
	var observer := _walkers(_guest(host))
	var area := WalkArea.get_area(MineCrawl.ID)
	var cache := area.cell_to_world(area.caches[0].cell)
	var lever := area.cell_to_world(area.levers[0].cell)
	var commands: Node = host.commands
	for action: StringName in [&"pull_walk_lever", &"loot_walk_cache"]:
		var target := "l0" if action == &"pull_walk_lever" else "c0"
		if commands.execute(GUEST_ID, action, [area.id, target]) != "You are outside that area.":
			return _end_with("A guest outside the area used " + target)
	var now := Time.get_ticks_msec()
	var spawn := area.cell_to_world(area.spawn_cell)
	theirs.area_moved("unregistered", cache, 0.0, 0.0, now)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("The host accepted an unknown area.")
	# Not at the mine, or entering away from the start: refused.
	theirs.area_moved(area.id, spawn, 0.0, 6.4, now)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("The host let a guest not at the mine hatch into the area.")
	mine.farm.player_places[GUEST_ID] = ["colony_mine", 0]
	mine.rovers._poses[GameState.TUNNEL_ROVER] = [[0.0, 0.0, 0.0, 0.0, 0.0, true], now]
	theirs.area_moved(area.id, spawn, 0.0, 6.4, now)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("The host let a guest with the rover far from the hatch in.")
	var hatch := MineCrawl.hub_position()
	mine.rovers._poses[GameState.TUNNEL_ROVER] = [[hatch.x, hatch.y, hatch.z, 0.0, 0.0, true], now]
	theirs.area_moved(area.id, cache, 0.0, 6.4, now + 25)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("The host let a guest enter the area at the cache.")
	theirs.area_moved(area.id, spawn, 0.0, 6.4, now + 50)
	host.poll()
	if not mine.is_in_area(GUEST_ID, area.id):
		return _end_with("The host missed a running guest entering the area.")
	if commands.execute(GUEST_ID, &"loot_walk_cache", [area.id, "c0"]) != "The path is blocked.":
		return _end_with("The guest looted a fresh cache through the closed door.")
	if commands.execute(GUEST_ID, &"pull_walk_lever", [area.id, "l0"]) != "Too far.":
		return _end_with("The guest pulled a distant lever.")
	# The host counts real time between packets: a jump to the cache at once is refused.
	theirs.area_moved(area.id, cache, 0.0, 6.4, now + 100)
	host.poll()
	if mine.spot(mine.in_area[GUEST_ID].pose) != spawn:
		return _end_with("The host took an area jump faster than the limit.")
	mine._area_at[GUEST_ID] -= 10000
	theirs.area_moved(area.id, lever, 0.0, 6.4, now + 150)
	host.poll()
	if commands.execute(GUEST_ID, &"pull_walk_lever", [area.id, "l0"]) != "":
		return _end_with("The guest could not pull the nearby lever.")
	mine._area_at[GUEST_ID] -= 10000
	theirs.area_moved(area.id, cache, 0.0, 6.4, now + 200)
	host.poll()
	if commands.execute(GUEST_ID, &"loot_walk_cache", [area.id, "c0"]) != "":
		return _end_with("The guest could not loot the accessible cache.")
	mine.area_moved(area.id, lever, 0.0, 0.0)
	mine.tick(now + 150)
	if not _until(func() -> bool: return observer.is_in_area(GUEST_ID) and observer.is_in_area(mine.farm.local_player_id)):
		return _end_with("Another guest missed the host or guest area pose.")
	if observer.spot(observer.area_poses(area.id)[GUEST_ID]) != cache or observer.is_out(GUEST_ID):
		return _end_with("The observer put the guest in the wrong place.")
	var before: int = guest._peer.sent_modes.size()
	for frame: int in 600:
		theirs.area_moved(area.id, cache + Vector3.RIGHT * sin(frame * 0.01), 0.0, 1.0, now + 200 + frame * 5)
	var count: int = guest._peer.sent_modes.size() - before
	if count != 59:
		return _end_with("Expected 59 movement packets in three seconds, got %d." % count)
	host.poll()
	theirs.leave_area(theirs.farm.local_player_id)
	host.poll()
	mine.tick(now + 3200)
	if not _until(func() -> bool: return not observer.is_in_area(GUEST_ID) and not mine.is_in_area(GUEST_ID)):
		return _end_with("The exit did not propagate.")
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now + 3300)
	host.poll()
	if not mine.is_in_area(GUEST_ID):
		return _end_with("The guest could not re-enter.")
	mine.tick(Time.get_ticks_msec() + mine.SILENT_MS + 1)
	return _end_with("" if not mine.is_in_area(GUEST_ID) else "A silent guest stayed in the area.")


## Slice 323: the Olympus hatch lets a guest in only from the Olympus caves with the rover at the vent
## hatch; then two players, one at each switch, open the two-switch door through the host command path.
func test_the_olympus_hatch_gates_entry_and_two_players_hold_the_switches() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	var guest: Node = _guest(host)
	var theirs: Node = _walkers(guest)
	var area := WalkArea.get_area(OlympusCrawl.ID)
	var held: Dictionary = mine.farm.walk_areas.duplicate(true)
	var problem: String = _olympus_case(host, mine, theirs, area)
	mine.farm.walk_areas = held
	WalkPuzzles.forget(area.id)
	return _end_with(problem)


func _olympus_case(host: Node, mine: Node, theirs: Node, area: WalkArea) -> String:
	var spawn := area.cell_to_world(area.spawn_cell)
	var hatch := OlympusCrawl.hub_position()
	var now := Time.get_ticks_msec()
	mine.farm.player_places[GUEST_ID] = [MineDepth.ZONE, 0]
	mine.rovers._poses[GameState.TUNNEL_ROVER] = [[hatch.x, hatch.y, hatch.z, 0.0, 0.0, true], now]
	theirs.area_moved(area.id, spawn, 0.0, 6.4, now)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return "A guest in the mine must not enter the Olympus crawl."
	mine.farm.player_places[GUEST_ID] = [OlympusDepth.ZONE, 0]
	mine.rovers._poses[GameState.TUNNEL_ROVER] = [[0.0, 0.0, 0.0, 0.0, 0.0, true], now]
	# An unchanged pose is sent only every STILL_MS, so leave real gaps between the tries.
	theirs.area_moved(area.id, spawn, 0.0, 6.4, now + 20000)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return "A guest with the rover far from the vent hatch must not enter."
	mine.rovers._poses[GameState.TUNNEL_ROVER] = [[hatch.x, hatch.y, hatch.z, 0.0, 0.0, true], now]
	theirs.area_moved(area.id, spawn, 0.0, 6.4, now + 40000)
	host.poll()
	if not mine.is_in_area(GUEST_ID, area.id):
		return "A guest in the Olympus caves with the rover at the vent hatch must enter."
	# Every other door is open, so both switches can be reached.
	var open := WalkAreaState.new(area)
	open.pull_lever("l0")
	open.solved.append_array(["d_steam", "d_plate"])
	mine.farm.walk_areas[area.id] = open.to_dict()
	var s1 := area.cell_to_world(area.switch_in("s1")["cell"])
	var s2 := area.cell_to_world(area.switch_in("s2")["cell"])
	mine._area_at[GUEST_ID] -= 60000
	theirs.area_moved(area.id, s1, 0.0, 6.4, now + 60000)
	host.poll()
	mine.area_moved(area.id, s2, 0.0, 0.0)
	mine.tick(Time.get_ticks_msec())
	var commands: Node = host.commands
	var host_id: String = mine.farm.local_player_id
	WalkPuzzles.forget(area.id)
	if commands.execute(GUEST_ID, &"pull_walk_switch", [area.id, "s2"]) == "":
		return "A guest far from a switch pulled it."
	var pulled: String = commands.execute(GUEST_ID, &"pull_walk_switch", [area.id, "s1"])
	if pulled != "":
		return "The guest could not pull the switch beside them: " + pulled
	if mine.farm.walk_area_state(area.id).door_open("d_pair"):
		return "One switch must not open the door."
	if commands.execute(host_id, &"pull_walk_switch", [area.id, "s2"]) != "":
		return "The host could not pull the other switch."
	if not mine.farm.walk_area_state(area.id).door_open("d_pair"):
		return "Two players at the two switches must open the door."
	return ""


## Slice 323 review: a guest may press E on a ladder from anywhere in WalkArea.REACH_M, so the
## host takes that climb (from ~2.4 m off the ladder) but still refuses a far teleport.
func test_the_host_takes_a_ladder_climb_from_reach_but_not_a_teleport() -> String:
	var mine: Node = _walkers(_host())
	var area := WalkArea.get_area(OlympusCrawl.ID)
	var ladder: Dictionary = area.ladders[0]
	var foot := area.cell_to_world(ladder["cell"])
	var top := area.cell_to_world(ladder["to_cell"])
	var now := Time.get_ticks_msec()
	var near := foot + Vector3(2.4, 0.0, 0.0)
	mine.enter_area(GUEST_ID, area.id, [near.x, near.y, near.z, 0.0, 0.0])
	mine._area_at[GUEST_ID] = now
	mine.area_walked(GUEST_ID, [top.x, top.y, top.z, 0.0, 0.0, area.id], now + 50)
	if mine.spot(mine.in_area[GUEST_ID].pose) != top:
		return _end_with("The host refused a ladder climb pressed from 2.4 m off the ladder.")
	var far := top + Vector3(30.0, 0.0, 0.0)
	if area.is_ladder_jump(top, far):
		return _end_with("The far spot must not be a ladder end.")
	mine._area_at[GUEST_ID] = now + 50
	mine.area_walked(GUEST_ID, [far.x, far.y, far.z, 0.0, 0.0, area.id], now + 100)
	if mine.spot(mine.in_area[GUEST_ID].pose) != top:
		return _end_with("The host took a 30 m teleport in 50 ms.")
	return _end_with("")


func test_a_guest_can_run_with_last_light_stew() -> String:
	var mine := _walkers(_host())
	var area := WalkArea.get_area(MineCrawl.ID)
	var start := area.cell_to_world(area.spawn_cell)
	var now := Time.get_ticks_msec()
	mine.enter_area(GUEST_ID, area.id, [start.x, start.y, start.z, 0.0, 0.0])
	mine._area_at[GUEST_ID] = now
	for step: int in range(1, 4):
		var at := start + Vector3.RIGHT * 7.36 * step * 0.05
		mine.area_walked(GUEST_ID, [at.x, at.y, at.z, 0.0, 7.36, area.id], now + step * 50)
		if mine.spot(mine.in_area[GUEST_ID].pose) != at:
			return _end_with("The host missed a step at full running speed with a meal.")
	mine.area_walked(GUEST_ID, [start.x, start.y, start.z, 0.0, 7.4, area.id], now + 200)
	if mine.spot(mine.in_area[GUEST_ID].pose) == start:
		return _end_with("The host took a step faster than the best meal allows.")
	return _end_with("")


## The area pose (six values) must not open a way around the farm's own checks.
func test_farm_ground_and_distance_checks_still_hold() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	var guest: Node = _guest(host)
	_walkers(guest)
	var dug: Dictionary = mine.farm.dug
	var at := Vector2(4.0, 4.0)
	var start: Array = [at.x, Terrain.height(at, dug), at.y, 0.0, 0.0]
	mine.out[GUEST_ID] = start
	var now: int = Time.get_ticks_msec()
	var far := Vector2(at.x + CoopWalkers.BURST_M + 10.0, at.y)
	mine._on_walked(GUEST_ID, [far.x, Terrain.height(far, dug), far.y, 0.0, 1.0], now)
	if mine.out[GUEST_ID] != start:
		return _end_with("A farm pose past the burst distance must be refused.")
	var near := Vector2(at.x + 1.0, at.y)
	mine._on_walked(GUEST_ID, [near.x, Terrain.height(near, dug) + CoopWalkers.HEIGHT_M + 1.0, near.y, 0.0, 1.0], now + 100)
	if mine.out[GUEST_ID] != start:
		return _end_with("A farm pose off the ground must be refused.")
	mine._on_walked(GUEST_ID, [near.x, Terrain.height(near, dug), near.y, 0.0, CoopWalkers.BURST_MPS + 1.0], now + 200)
	if mine.out[GUEST_ID] != start:
		return _end_with("A farm pose faster than the farm limit must be refused.")
	mine._on_walked(GUEST_ID, [near.x, Terrain.height(near, dug), near.y, 0.0, 1.0], now + 300)
	if mine.spot(mine.out[GUEST_ID]).distance_to(Vector3(near.x, Terrain.height(near, dug), near.y)) > 0.01:
		return _end_with("A good farm pose must still be taken.")
	if mine.is_sane(mine.out[GUEST_ID] + [MineCrawl.ID]):
		return _end_with("is_sane must not pass an area pose as a farm pose.")
	mine._on_walked(GUEST_ID, [1.0, 0.0, 1.0, 0.0, CoopWalkers.AREA_MAX_MPS + 1.0, MineCrawl.ID], now + 400)
	if mine.is_in_area(GUEST_ID):
		return _end_with("An area pose faster than the area limit must be refused.")
	var spawn: Vector3 = WalkArea.get_area(MineCrawl.ID).cell_to_world(WalkArea.get_area(MineCrawl.ID).spawn_cell)
	var before: Array = mine.out[GUEST_ID]
	mine._on_walked(GUEST_ID, [spawn.x, spawn.y, spawn.z, 0.0, 1.0, MineCrawl.ID], now + 450)
	if mine.is_in_area(GUEST_ID) or not mine.is_out(GUEST_ID) or mine.out[GUEST_ID] != before:
		return _end_with("A farm walker's area pose far from the hatch must not clear its on-foot state.")
	mine.out.erase(GUEST_ID)
	mine._on_walked(GUEST_ID, [near.x, Terrain.height(near, dug), near.y, 0.0, 1.0], now + 500)
	if mine.is_out(GUEST_ID):
		return _end_with("A farm pose from a guest that is not out must be ignored.")
	return _end_with("")


## Slice 343: a guest who leaves an on-foot area is judged by their rover again (not a stale pose),
## and a guest whose rover is away can't build.
func test_a_guest_who_leaves_an_area_builds_by_their_rover() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	var farm: Node = mine.farm
	var area := WalkArea.get_area(MineCrawl.ID)
	var spawn := area.cell_to_world(area.spawn_cell)
	var rover := Vector3(40.0, 0.0, 40.0)
	farm.rover_transforms[farm.rover_for(GUEST_ID)] = Transform3D(Basis.IDENTITY, rover)
	var near := Vector3i(int(rover.x / Terrain.CELL_M), 0, int(rover.z / Terrain.CELL_M))
	var far := near + Vector3i(40, 0, 0)
	var commands: Node = host.commands
	mine.enter_area(GUEST_ID, area.id, [spawn.x, spawn.y, spawn.z, 0.0, 0.0])
	mine.leave_area(GUEST_ID)
	var problem: String = ""
	if mine.is_in_area(GUEST_ID) or mine.is_out(GUEST_ID):
		problem = "A guest who left the area is neither in it nor out on foot."
	elif not commands.is_within_reach(&"place_structure", [near, "fence", 0], GUEST_ID):
		problem = "After leaving, the guest must reach the cells by their parked rover."
	elif commands.is_within_reach(&"place_structure", [far, "fence", 0], GUEST_ID):
		problem = "After leaving, a cell far from the rover must be out of reach."
	else:
		farm.rover_zone = MineDepth.ZONE
		farm.rover_lent = true
		farm.rover_lent_from = farm.rover_for(GUEST_ID)
		if commands.is_within_reach(&"place_structure", [near, "fence", 0], GUEST_ID):
			problem = "A guest whose rover is away must not place."
		farm.rover_lent = false
		farm.rover_zone = ""
	return _end_with(problem)


func test_the_scene_shows_a_friend_in_the_area() -> String:
	WalkAreaScene.begin(MineCrawl.ID, Transform3D.IDENTITY)
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	CoopWalkers.enter_area(GUEST_ID, MineCrawl.ID, [3.0, 0.0, 4.0, 0.0, 0.0])
	scene._show_friends(0.1)
	var problem: String = ""
	if not scene.friends.has(GUEST_ID):
		problem = "A friend in the area must be shown."
	elif (scene.friends[GUEST_ID] as Node3D).position.distance_to(Vector3(3.0, 0.0, 4.0)) > 0.1:
		problem = "The friend must stand at their pose."
	elif (scene.friends[GUEST_ID] as WalkerModel).name_tag_text() != Cosmetics.name_tag_text(GameState, GUEST_ID) or GUEST_ID in (scene.friends[GUEST_ID] as WalkerModel).name_tag_text():
		problem = "The tag must name the friend as the farm does, not by id: %s" % (scene.friends[GUEST_ID] as WalkerModel).name_tag_text()
	if problem == "":
		CoopWalkers.leave_area(GUEST_ID)
		scene._show_friends(0.1)
		if not scene.friends.is_empty():
			problem = "A friend who left must go."
	scene.free()
	CoopWalkers.forget()
	return problem


func test_a_friends_tag_follows_their_new_name_in_the_area() -> String:
	WalkAreaScene.begin(MineCrawl.ID, Transform3D.IDENTITY)
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var loadouts: Dictionary = GameState.player_loadouts.duplicate(true)
	CoopWalkers.enter_area(GUEST_ID, MineCrawl.ID, [3.0, 0.0, 4.0, 0.0, 0.0])
	scene._show_friends(0.1)
	GameState.player_loadouts[GUEST_ID] = { "name": "Zed", "parts": {} }
	GameState.loadouts_changed.emit()
	scene._show_friends(0.1)
	var tag: String = (scene.friends[GUEST_ID] as WalkerModel).name_tag_text()
	scene.free()
	GameState.player_loadouts = loadouts
	CoopWalkers.forget()
	return "" if tag.begins_with("Zed") else "The tag still says %s" % tag


func test_guest_enters_both_service_hatches_and_operates_nearby_pieces() -> String:
	var host: Node = _host()
	var mine := _walkers(host)
	var guest := _guest(host)
	var theirs := _walkers(guest)
	var now := Time.get_ticks_msec()
	for factory in [LavaCrawl, AquiferCrawl]:
		var area: WalkArea = factory.build()
		var hatch: Vector3 = factory.hub_position()
		mine.farm.player_places[GUEST_ID] = [area.hub_place, 0]
		mine.rovers._poses[GameState.TUNNEL_ROVER] = [[hatch.x, hatch.y, hatch.z, 0.0, 0.0, true], now]
		theirs.area_moved(area.id, area.cell_to_world(area.spawn_cell), 0.0, 0.0, now)
		host.poll()
		if not mine.is_in_area(GUEST_ID, area.id):
			return _end_with("Host refused the guest at " + area.hub_place)
		if host.commands.execute(GUEST_ID, &"use_walk_piece", [area.id, area.pieces[0].id, ""]) != "Too far.":
			return _end_with("Guest operated a distant mechanism.")
		if area.id == AquiferCrawl.ID:
			mine._area_at[GUEST_ID] -= 10000
			theirs.area_moved(area.id, area.cell_to_world(area.pieces[0].cell), 0, 0, now + 100)
			host.poll()
			if host.commands.execute(GUEST_ID, &"use_walk_piece", [area.id, "inlet", ""]) != "":
				return _end_with("Guest could not turn the nearby inlet.")
		theirs.leave_area(theirs.farm.local_player_id)
		host.poll()
		now += 1000
	return _end_with("")


func _hatch_ready(mine: Node, area: WalkArea, now: int) -> void:
	var hatch: Vector3 = AquiferCrawl.hub_position() if area.id == AquiferCrawl.ID else LavaCrawl.hub_position()
	mine.farm.player_places[GUEST_ID] = [area.hub_place, 0]
	mine.rovers._poses[GameState.TUNNEL_ROVER] = [[hatch.x, hatch.y, hatch.z, 0.0, 0.0, true], now]


func test_guest_entry_is_refused_unless_every_condition_holds() -> String:
	var host: Node = _host()
	var mine := _walkers(host)
	var theirs := _walkers(_guest(host))
	var area: WalkArea = AquiferCrawl.build()
	var spawn := area.cell_to_world(area.spawn_cell)
	var now := Time.get_ticks_msec()
	_hatch_ready(mine, area, now)
	mine.farm.player_places[GUEST_ID] = ["colony_mine", 0]  # wrong zone
	theirs._sent_at = -100000
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("A guest in the wrong zone got in.")
	mine.farm.player_places[GUEST_ID] = [area.hub_place, 1]  # below the hub
	theirs._sent_at = -100000
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now + 200)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("A guest below the hub got in.")
	_hatch_ready(mine, area, now)
	mine.rovers._poses[GameState.TUNNEL_ROVER] = [[0.0, 0.0, 0.0, 0.0, 0.0, true], now]  # rover away
	theirs._sent_at = -100000
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now + 400)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("A guest with the rover away from the hatch got in.")
	_hatch_ready(mine, area, now)
	theirs._sent_at = -100000
	theirs.area_moved(area.id, area.cell_to_world(Vector2i(10, 3)), 0.0, 0.0, now + 600)  # not at the spawn
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("A guest entering away from the spawn got in.")
	theirs._sent_at = -100000
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now + 800)
	host.poll()
	return _end_with("" if mine.is_in_area(GUEST_ID, area.id) else "A guest meeting every condition was refused.")


func test_the_fall_back_to_spawn_does_not_count_as_walking() -> String:
	var host := _host()
	var mine := _walkers(host)
	var area := VallesCrawl.build()
	var spawn := area.cell_to_world(area.spawn_cell)
	var ledge := area.cell_to_world(Vector2i(8, 8))
	var me: String = mine.farm.local_player_id
	for who: String in [me, GUEST_ID]:
		mine.enter_area(who, area.id, [ledge.x, ledge.y, ledge.z, 0.0, 2.0])
		mine._area_at[who] = 1000
		for at: Vector3 in [spawn, spawn + Vector3.RIGHT]:
			if who == me:
				mine.area_moved(area.id, at, 0.0, 2.0)
			else:
				mine.area_walked(who, [at.x, at.y, at.z, 0.0, 2.0, area.id], 1100 if at == spawn else 1600)
		if mine.spot(mine.in_area[who].pose) != spawn + Vector3.RIGHT or mine.farm._walk_m_left.get(who) != 1.0:
			return _end_with("Only the meter walked after the fall should count for " + who)
	return _end_with("")


func test_dropped_ledge_pose_does_not_turn_a_reset_into_a_walk() -> String:
	var mine := _walkers(_host())
	var area := VallesCrawl.build()
	var last := area.cell_to_world(Vector2i(7, 8))
	var spawn := area.cell_to_world(area.spawn_cell)
	mine.enter_area(GUEST_ID, area.id, [last.x, last.y, last.z, 0.0, 2.0])
	mine._area_at[GUEST_ID] = 1000
	# Miss the last step and the landing. Even the speed check would allow this by now.
	var back := spawn + Vector3.RIGHT * 0.25
	mine.area_walked(GUEST_ID, [back.x, back.y, back.z, 0.0, 2.0, area.id], 11000)
	if mine.spot(mine.in_area[GUEST_ID].pose) != back or mine.farm._walk_m_left.get(GUEST_ID, 0.0) != 0.0:
		return _end_with("The first pose back should reset the walk without earning distance.")
	mine.area_walked(GUEST_ID, [back.x + 1.0, back.y, back.z, 0.0, 2.0, area.id], 11500)
	return _end_with("" if mine.farm._walk_m_left.get(GUEST_ID) == 1.0 else "Walking must resume after the reset.")


func test_the_falls_exemption_holds_only_near_the_spawn() -> String:
	var host: Node = _host()
	var mine := _walkers(host)
	var theirs := _walkers(_guest(host))
	var area: WalkArea = AquiferCrawl.build()
	var spawn := area.cell_to_world(area.spawn_cell)
	var ledge := area.cell_to_world(Vector2i(6, 2))
	var now := Time.get_ticks_msec()
	_hatch_ready(mine, area, now)
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now)
	host.poll()
	if not mine.is_in_area(GUEST_ID, area.id):
		return _end_with("The guest could not enter.")
	mine.in_area[GUEST_ID].pose = [ledge.x, ledge.y, ledge.z, 0.0, 0.0]
	mine._area_at[GUEST_ID] = now + 200
	theirs._sent_at = -100000
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now + 250)
	host.poll()
	if mine.spot(mine.in_area[GUEST_ID].pose).distance_to(spawn) > 0.01:
		return _end_with("A fall from the ledge back to the spawn was refused.")
	mine.in_area[GUEST_ID].pose = [ledge.x, ledge.y, ledge.z, 0.0, 0.0]
	mine._area_at[GUEST_ID] = now + 400
	theirs._sent_at = -100000
	theirs.area_moved(area.id, area.cell_to_world(Vector2i(10, 3)), 0.0, 0.0, now + 450)
	host.poll()
	if mine.spot(mine.in_area[GUEST_ID].pose).distance_to(ledge) > 0.01:
		return _end_with("A jump from the ledge to somewhere else was taken.")
	return _end_with("")


func test_a_guest_enters_each_crawl_only_from_its_own_hatch() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	var now := Time.get_ticks_msec()
	for entry: Array in [[MineCrawl.ID, MineCrawl.hub_position()], [IceCrawl.ID, IceCrawl.hub_position()], [VallesCrawl.ID, VallesCrawl.hub_position()]]:
		var area := WalkArea.get_area(entry[0])
		var spawn := area.cell_to_world(area.spawn_cell)
		var hatch: Vector3 = entry[1]
		mine.farm.player_places[GUEST_ID] = [area.hub_place, 0]
		mine.rovers._poses[GameState.TUNNEL_ROVER] = [[hatch.x, hatch.y, hatch.z, 0.0, 0.0, true], now]
		if not mine._may_enter_area(GUEST_ID, area, spawn):
			return _end_with("%s: the right zone with the rover at the hatch may enter." % area.id)
		if mine._may_enter_area(GUEST_ID, area, spawn + Vector3(40.0, 0.0, 0.0)):
			return _end_with("%s: only the area's own start may be entered." % area.id)
		mine.farm.player_places[GUEST_ID] = [IceDepth.ZONE if area.hub_place != IceDepth.ZONE else VallesDepth.ZONE, 0]
		if mine._may_enter_area(GUEST_ID, area, spawn):
			return _end_with("%s: the wrong zone may not enter." % area.id)
		mine.farm.player_places[GUEST_ID] = [area.hub_place, 0]
		mine.rovers._poses[GameState.TUNNEL_ROVER] = [[hatch.x + 80.0, hatch.y, hatch.z, 0.0, 0.0, true], now]
		if mine._may_enter_area(GUEST_ID, area, spawn):
			return _end_with("%s: a rover away from the hatch may not enter." % area.id)
	return _end_with("")


func test_the_host_refuses_a_ladder_before_the_bridge_is_crossed() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	var area := WalkArea.get_area(VallesCrawl.ID)
	var start := area.cell_to_world(area.spawn_cell)
	mine.enter_area(GUEST_ID, area.id, [start.x, 0.0, start.z, 0.0, 0.0])
	var answer: Variant = host.commands.execute(GUEST_ID, &"pull_walk_lever", [area.id, "ladder"])
	if str(answer) == "" or host.commands.state.walk_area_state(area.id).solved.has("ladder"):
		return _end_with("A walker at the start cannot let the far ladder down: %s" % [answer])
	return _end_with("")


func test_pacing_in_an_area_counts_only_what_time_allows() -> String:
	var mine := _walkers(_host())
	var area := WalkArea.get_area(MineCrawl.ID)
	var start := area.cell_to_world(area.spawn_cell)
	mine.enter_area(GUEST_ID, area.id, [start.x, start.y, start.z, 0.0, 2.0])
	mine._area_at[GUEST_ID] = 1000
	# A metre back and forth twenty times a second, for five seconds, saying 2 m/s.
	for step: int in 100:
		var at: Vector3 = start + Vector3.RIGHT if step % 2 == 0 else start
		mine.area_walked(GUEST_ID, [at.x, at.y, at.z, 0.0, 2.0, area.id], 1050 + step * 50)
	var walked: float = float(mine.farm._walk_m_left.get(GUEST_ID, 0.0))
	if mine.farm.skill_xp("stamina", GUEST_ID) != 0 or walked <= 0.0 or walked > 16.0:
		return _end_with("Five seconds at 2 m/s counted %.1f m and %d XP." % [walked, mine.farm.skill_xp("stamina", GUEST_ID)])
	return _end_with("")


func test_steps_that_bunch_after_a_late_one_count_in_full() -> String:
	var mine := _walkers(_host())
	var area := WalkArea.get_area(MineCrawl.ID)
	var start := area.cell_to_world(area.spawn_cell)
	mine.enter_area(GUEST_ID, area.id, [start.x, start.y, start.z, 0.0, 2.0])
	mine._area_at[GUEST_ID] = 1000
	# 0.2 m a message at 2 m/s: the first is late, the next three arrive all but together.
	var times: Array[int] = [1400, 1401, 1402, 1403]
	for step: int in times.size():
		var at: Vector3 = start + Vector3.RIGHT * 0.2 * (step + 1)
		mine.area_walked(GUEST_ID, [at.x, at.y, at.z, 0.0, 2.0, area.id], times[step])
	var walked: float = float(mine.farm._walk_m_left.get(GUEST_ID, 0.0))
	if absf(walked - 0.8) > 0.02:
		return _end_with("0.8 m walked counted %.2f m." % walked)
	return _end_with("")


func test_messages_with_no_time_between_them_bank_nothing() -> String:
	var mine := _walkers(_host())
	var area := WalkArea.get_area(MineCrawl.ID)
	var start := area.cell_to_world(area.spawn_cell)
	mine.enter_area(GUEST_ID, area.id, [start.x, start.y, start.z, 0.0, 2.0])
	mine._area_at[GUEST_ID] = 1000
	# Standing still, claiming 2 m/s, all in one instant.
	for step: int in 40:
		mine.area_walked(GUEST_ID, [start.x, start.y, start.z, 0.0, 2.0, area.id], 1000)
	var spare: float = float(mine._walk_spare.get(GUEST_ID, 0.0))
	if spare > 0.001:
		return _end_with("The tolerance was banked: %.2f m." % spare)
	return _end_with("")


func test_a_reset_in_a_falls_area_discards_the_walk_bank() -> String:
	var mine := _walkers(_host())
	var area := WalkArea.get_area(AquiferCrawl.ID)
	var spawn := area.cell_to_world(area.spawn_cell)
	var away: Vector3 = spawn + Vector3.RIGHT * 4.0
	mine.enter_area(GUEST_ID, area.id, [away.x, away.y, away.z, 0.0, 2.0])
	mine._area_at[GUEST_ID] = 1000
	mine._walk_spare[GUEST_ID] = 4.0
	mine.area_walked(GUEST_ID, [spawn.x, spawn.y, spawn.z, 0.0, 2.0, area.id], 11000)
	if mine.spot(mine.in_area[GUEST_ID].pose).distance_to(spawn) > 0.01:
		return _end_with("The return to the spawn was refused.")
	if mine._walk_spare.has(GUEST_ID):
		return _end_with("The bank survived the reset.")
	return _end_with("")
