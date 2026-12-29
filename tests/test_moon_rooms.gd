extends "res://tests/coop_net.gd"
## Friends in the rooms off the moons' decks: the Phobos ledge, tunnel and station decks, the
## Deimos stores, the outer moon's caves and the Belt's claims. What the host takes from whom,
## who sees whom, and what each scene draws. The decks are in test_moon_friends.gd. The
## autoloads are put back.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
const THIRD: String = "player_3"
const LEDGE: String = UmbraLedge.ROOM
const TUNNEL: String = WalkersScript.MOON_TUNNEL
const DECK_1: String = WalkersScript.MOON_DECK_1
const DECK_2: String = WalkersScript.MOON_DECK_2
const STORES: String = WalkersScript.MOON_STORES
## Room -> the scene that shows it. One cave and one claim stand for the others.
const SCENES: Dictionary[String, String] = {
	LEDGE: WalkAreaScene.SCENE_PATH,
	TUNNEL: PhobosServiceTunnel.SCENE_PATH, DECK_1: PhobosDeep.SCENE_PATH, DECK_2: PhobosDeep2.SCENE_PATH,
	STORES: DeimosDeep.SCENE_PATH, "outer_moons:2": MoonCave.SCENE_PATH, "asteroid_belt:2": BeltClaim.SCENE_PATH }

var _made: Array[Node] = []


func _walkers(session: Node) -> Node:
	var state: Node = session.commands.state
	var rovers: Node = RoversScript.new()
	rovers.start(session, state)
	var walkers: Node = WalkersScript.new()
	walkers.start(session, state, rovers)
	state.walkers_node = walkers
	_made.append_array([walkers, rovers])
	return walkers


func _end_with(problem: String) -> String:
	for node: Node in _made:
		node.free()
	_made.clear()
	return _finish(problem)


## The rooms off the decks.
func _rooms() -> Array[String]:
	var found: Array[String] = []
	for room: String in WalkersScript.moon_rooms():
		if not room in WalkersScript.MOON_DECKS:
			found.append(room)
	return found


## Puts a player where the host has whoever is in `room`.
func _put_in(farm: Node, player_id: String, room: String) -> void:
	var facts: Dictionary = WalkersScript.moon_rooms()[room]
	farm.player_places[player_id] = [facts["moon"], facts["depth"]]
	for flag: String in ["_on_phobos_deck", "_on_deimos_deck"]:
		farm.get(flag).erase(player_id)
	if room in [DECK_1, DECK_2]:
		farm._on_phobos_deck[player_id] = PhobosDepth.DEPTH
		if player_id != HOST:
			# Give a guest already below time to have walked from the hatch.
			farm.walkers_node.station_entered(player_id, -1000)
	elif room == STORES:
		farm._on_deimos_deck[player_id] = true


## The walkers of a host and two guests, everyone in `room`.
func _three(room: String) -> Array[Node]:
	var host: Node = _host()
	var all: Array[Node] = [_walkers(host)]
	for i: int in 2:
		all.append(_walkers(_guest(host)))
	for player_id: String in [HOST, GUEST, THIRD]:
		_put_in(all[0].farm, player_id, room)
	return all


func _said(room: String, x: float, z: float, y: float = 0.0, speed: float = 4.0) -> Array:
	return [x, y, z, 0.0, speed, WalkersScript.moon_tag(room)]


func _landing_z(room: String) -> float:
	return WalkersScript.moon_rooms()[room].start.z if room in [DECK_1, DECK_2] else 0.0


func _x(walkers: Node, player_id: String) -> float:
	return walkers.on_moon[player_id]["pose"][0] if walkers.on_moon.has(player_id) else INF


## True once `walkers` has `player_id` at `x` (INF: nowhere), with the host's word going out.
func _hears(host: Node, walkers: Node, player_id: String, x: float) -> bool:
	return _until(func() -> bool:
		host.tick(Time.get_ticks_msec())
		return is_equal_approx(_x(walkers, player_id), x) or _x(walkers, player_id) == x)


# --- What the host takes and tells ------------------------------------------------------

func test_the_rooms_are_all_there_and_as_big_as_their_scenes() -> String:
	var rooms: Dictionary = WalkersScript.moon_rooms()
	if _rooms().size() != 5 + MoonDepth.MAX_DEPTH + BeltDepth.MAX_DEPTH:
		return "Every room off the decks has a row: %s" % [rooms.keys()]
	var ledge: Dictionary = rooms[LEDGE]
	if ledge["moon"] != Shuttle.PHOBOS or ledge["depth"] != 0 or WalkersScript.moon_tag(LEDGE) != "zone:phobos:umbra_ledge":
		return "The ledge has its own tag on the Phobos trip"
	var tags: Dictionary = {}
	for room: String in rooms:
		tags[WalkersScript.moon_tag(room)] = room
	if tags.size() != rooms.size():
		return "Each has a tag of its own: %s" % [tags]
	var grids: Dictionary = {
		DECK_1: func(seed_: int, day: int) -> Array: return [PhobosDepth.layout(seed_, day)["grid"], PhobosDepth.cell_to_world],
		DECK_2: func(seed_: int, day: int) -> Array: return [PhobosDepth2.layout(seed_, day)["grid"], PhobosDepth2.cell_to_world],
		STORES: func(seed_: int, day: int) -> Array: return [DeimosDepth.layout(seed_, day)["grid"], DeimosDepth.cell_to_world] }
	for seed_: int in [1, 357, 90210]:
		for day: int in 5:
			for room: String in grids:
				var got: Array = grids[room].call(seed_, day)
				for y: int in got[0].size():
					for x: int in got[0][y].length():
						if got[0][y][x] == "." and not WalkersScript._in_moon_walls(got[1].call(Vector2i(x, y)), rooms[room]):
							return "%s: floor at %s is outside" % [room, Vector2i(x, y)]
			for depth: int in range(1, BeltDepth.MAX_DEPTH + 1):
				var facts: Dictionary = rooms[WalkersScript.moon_room(BeltDepth.ZONE, depth)]
				var holds: Array = BeltDepth.layout(seed_, depth, day)["holds"]
				if holds[0].distance_to(facts["start"]) > WalkersScript.MOON_START_M:
					return "Claim %d: a new day's first hold is the start" % depth
				for hold: Vector3 in holds:
					for turn: int in 16:
						var out: Vector3 = hold + Vector3(DriftMotion.TETHER_LEN_M, 0.0, 0.0).rotated(Vector3.UP, TAU * turn / 16.0)
						if not WalkersScript._in_moon_walls(out, facts):
							return "Claim %d: the tether's end %s is outside" % [depth, out]
	return ""


func test_each_room_sees_its_own_and_not_the_ones_beside_it() -> String:
	for room: String in _rooms():
		var all: Array[Node] = _three(room)
		var y: float = 0.0 if room.begins_with(BeltDepth.ZONE) else 1.2
		all[1].moon_moved(room, Vector3(2.0, y, _landing_z(room)), 0.5, 4.0)
		all[0].moon_moved(room, Vector3(-1.0, 0.0, 1.0), 0.0, 0.0)
		all[2].moon_moved(room, Vector3(-2.0, 0.0, _landing_z(room)), 0.0, 0.0)
		if not _hears(all[0], all[0], GUEST, 2.0) or not _hears(all[0], all[2], GUEST, 2.0) or not _hears(all[0], all[1], HOST, -1.0) or not _hears(all[0], all[1], THIRD, -2.0):
			return _end_with("%s: everyone hears the others" % room)
		for walkers: Node in all:
			for other: String in WalkersScript.moon_rooms():
				if other != room and not walkers.moon_poses(other).is_empty():
					return _end_with("%s: nobody shows in %s" % [room, other])
			if not walkers.out.is_empty() or not walkers.in_zone.is_empty() or not walkers.in_area.is_empty() or walkers.is_out(GUEST):
				return _end_with("%s: a moon walker is in no other table" % room)
		if not is_equal_approx(all[2].moon_poses(room)[GUEST][1], y):
			return _end_with("%s: as they stand, off the floor too" % room)
		_end_with("")
	return ""


func test_guest_must_enter_the_station_and_walk_around_bulkheads() -> String:
	var held := GameClock.elapsed_days
	GameClock.elapsed_days = 0.25
	var host: Node = _three(DECK_1)[0]
	host.farm.set_world_seed(865)
	var find: Dictionary = PhobosDepth.layout(865, 1).finds[0]
	var problems: Array[String] = []
	var walk := func(room: String, cell: Vector2i, now: int) -> void:
		var at := PhobosDepth.cell_to_world(cell)
		host._on_walked(GUEST, _said(room, at.x, at.z), now)
	walk.call(DECK_1, find.cell, 1000)
	if host.on_moon.has(GUEST):
		problems.append("A first pose at a case skipped the hatch.")
	walk.call(DECK_1, PhobosDepth.START_CELL, 2000)
	walk.call(DECK_1, Vector2i(7, 5), 4000)
	walk.call(DECK_1, Vector2i(11, 5), 6000)
	walk.call(DECK_1, Vector2i(11, 4), 6200)
	walk.call(DECK_1, find.cell, 6500)
	if host.spot(host.on_moon[GUEST].pose) != PhobosDepth.cell_to_world(Vector2i(11, 5)) or host.farm.take_phobos_find(find.id, 1, GUEST) == "":
		problems.append("A guest walked into or through the wall at (11, 4).")
	walk.call(DECK_1, Vector2i(10, 5), 11000)
	walk.call(DECK_1, Vector2i(10, 3), 12000)
	if host.farm.take_phobos_find(find.id, 1, GUEST) != "":
		problems.append("The open way around the bulkhead must work.")
	walk.call(DECK_2, Vector2i(5, 6), 14000)
	if host.moon_poses(DECK_2).has(GUEST):
		problems.append("A room change skipped the lift landing.")
	GameClock.elapsed_days = held
	return _end_with("\n".join(problems))


func test_dropped_station_poses_charge_the_walk_around_the_bulkhead() -> String:
	var host: Node = _three(DECK_2)[0]
	var before := PhobosDepth2.cell_to_world(Vector2i(5, 4))
	var after := PhobosDepth2.cell_to_world(Vector2i(5, 6))
	host._on_walked(GUEST, _said(DECK_2, 0.0, _landing_z(DECK_2)), 1000)
	host._on_walked(GUEST, _said(DECK_2, before.x, before.z), 3000)
	# The steps around (5, 5) were lost. Across the wall is 6 m, around it is 12 m.
	host._on_walked(GUEST, _said(DECK_2, after.x, after.z), 3500)
	if host.spot(host.on_moon[GUEST].pose) != before:
		return _end_with("Deck 2 must stop a shortcut through the wall.")
	host._on_walked(GUEST, _said(DECK_2, after.x, after.z), 4400)
	if host.spot(host.on_moon[GUEST].pose) != after:
		return _end_with("A guest who had time to round the bulkhead stayed stuck.")
	host._on_walked(GUEST, _said(DECK_2, after.x + PhobosDepth2.CELL_M, after.z), 4400)
	return _end_with("" if _x(host, GUEST) == after.x else "The walk around the bulkhead must spend the burst too.")


func test_a_silent_station_guest_resumes_away_from_the_landing() -> String:
	for room: String in [DECK_1, DECK_2]:
		var host: Node = _three(room)[0]
		var z := _landing_z(room)
		host._on_walked(GUEST, _said(room, 0.0, z), 1000)
		host._on_walked(GUEST, _said(room, 4.0, z), 2000)
		var now := 2000 + WalkersScript.MOON_SILENT_MS + 1
		host.tick(now)
		if host.moon_poses(room).has(GUEST):
			return _end_with("%s: a silent guest must be hidden" % room)
		host._on_walked(GUEST, _said(room, 6.0, z), now)
		if _x(host, GUEST) != 6.0:
			return _end_with("%s: a pause must not send the guest back to the landing" % room)
		now += WalkersScript.MOON_SILENT_MS + 1
		host._on_walked(GUEST, _said(room, NAN, z), now)
		host.tick(now)
		if host.moon_poses(room).has(GUEST):
			return _end_with("%s: a refused pose kept the old one visible" % room)
		host._on_walked(GUEST, _said(WalkersScript.MOON_GONE, 0.0, 0.0), now + 1)
		host._on_walked(GUEST, _said(room, 6.0, z), now + 2)
		if _x(host, GUEST) != 6.0:
			return _end_with("%s: a late goodbye must not strand a silent guest" % room)
		_end_with("")
	return ""


func test_hiding_on_the_same_deck_keeps_the_walk_and_the_spent_burst() -> String:
	var host: Node = _three(DECK_1)[0]
	var z := _landing_z(DECK_1)
	var lift := PhobosDepth.cell_to_world(PhobosDepth.LIFT_DOWN_CELL) + PhobosDeep.LIFT_ARRIVE_OFFSET
	host._on_walked(GUEST, _said(DECK_1, 0.0, z), 1000)
	host._on_walked(GUEST, _said(DECK_1, 3.0, z), 1000)  # spend the burst
	host._on_walked(GUEST, _said(WalkersScript.MOON_GONE, 0.0, 0.0), 1001)
	if host.moon_poses(DECK_1).has(GUEST):
		return _end_with("A goodbye must hide the guest at once.")
	host._on_walked(GUEST, _said(DECK_1, lift.x, lift.z), 1002)
	if host.on_moon.has(GUEST):
		return _end_with("Hiding must not give a free trip to the lift.")
	# A late tunnel pose does not tell the host that the hatch was used.
	host._on_walked(GUEST, _said(TUNNEL, 0.0, 0.0), 1003)
	host._on_walked(GUEST, _said(DECK_1, 0.0, z), 1004)
	if host.moon_poses(DECK_1).has(GUEST):
		return _end_with("The burst was already spent walking away from the hatch.")
	host._on_walked(GUEST, _said(DECK_1, 4.0, z), 1200)
	return _end_with("" if _x(host, GUEST) == 4.0 else "The guest must be able to keep walking from the last step.")


func test_the_hatch_starts_the_lift_clock_before_the_first_pose() -> String:
	var host: Node = _three(TUNNEL)[0]
	host.farm.lab_gates_kept.assign([PhobosDepth.DEEP_GATE])
	if host.farm.enter_phobos_deep(GUEST) != "":
		return _end_with("The hatch did not open.")
	var now := Time.get_ticks_msec()
	var below := _said(DECK_2, 0.0, _landing_z(DECK_2))
	host._on_walked(GUEST, below, now)
	if host.on_moon.has(GUEST):
		return _end_with("The first pose skipped the walk to the lift.")
	host._on_walked(GUEST, below, now + 500)
	return _end_with("" if host.moon_poses(DECK_2).has(GUEST) else "Losing every deck 1 pose stranded the guest.")


func test_the_lift_up_can_cross_dawn() -> String:
	var held := GameClock.elapsed_days
	GameClock.elapsed_days = 0.99999
	var host: Node = _three(DECK_2)[0]
	host.farm.shuttle_trips[GUEST] = { "moon": Shuttle.PHOBOS, "ends_at": 5.0 }
	host._on_walked(GUEST, _said(DECK_2, 0.0, _landing_z(DECK_2)), 1000)
	var below: bool = host.moon_poses(DECK_2).has(GUEST)
	host._on_walked(GUEST, _said(WalkersScript.MOON_GONE, 0.0, 0.0), 1001)
	GameClock.elapsed_days = 1.0
	host.farm._on_day_started(GameClock.get_day_index())
	host.tick(1050)
	host._on_walked(GUEST, _said(DECK_1, 0.0, _landing_z(DECK_1)), 1100)
	var at_hatch: bool = host.on_moon.has(GUEST)
	var lift := PhobosDepth.cell_to_world(PhobosDepth.LIFT_DOWN_CELL) + PhobosDeep.LIFT_ARRIVE_OFFSET
	host._on_walked(GUEST, _said(DECK_1, lift.x, lift.z), 1101)
	var above: bool = host.moon_poses(DECK_1).has(GUEST)
	GameClock.elapsed_days = held
	return _end_with("" if below and not at_hatch and above else "A ride across dawn must end at the upper lift.")


func test_late_lift_updates_still_count_after_spending_the_burst() -> String:
	var host: Node = _three(DECK_1)[0]
	var z := _landing_z(DECK_1)
	host._on_walked(GUEST, _said(DECK_1, 0.0, z), 1000)
	host._on_walked(GUEST, _said(DECK_1, 3.0, z), 1000)
	if _x(host, GUEST) != 3.0 or host.on_moon[GUEST].left != 0.0:
		return _end_with("The step sideways must spend the burst.")
	# 3.49 m to reach the button. With three late updates, 400 ms covers it but 300 ms does not.
	var below := _said(DECK_2, 0.0, _landing_z(DECK_2))
	host._on_walked(GUEST, below, 1300)
	if host.moon_poses(DECK_2).has(GUEST):
		return _end_with("The lift allowed too much time for lost steps.")
	host._on_walked(GUEST, below, 1400)
	return _end_with("" if host.moon_poses(DECK_2).has(GUEST) else "The lift charged the late updates twice.")


func test_a_lift_trip_costs_the_walk_on_the_deck_left_behind() -> String:
	var host: Node = _three(DECK_1)[0]
	var hatch := _said(DECK_1, 0.0, _landing_z(DECK_1))
	var below := _said(DECK_2, 0.0, _landing_z(DECK_2))
	var lift := PhobosDepth.cell_to_world(PhobosDepth.LIFT_DOWN_CELL) + PhobosDeep.LIFT_ARRIVE_OFFSET
	var above := _said(DECK_1, lift.x, lift.z)
	host._on_walked(GUEST, above, 900)
	if host.on_moon.has(GUEST):
		return _end_with("Only a return from deck 2 can start at the upper lift.")
	host._on_walked(GUEST, hatch, 1000)
	host._on_walked(GUEST, _said(WalkersScript.MOON_GONE, 0.0, 0.0), 1001)
	host._on_walked(GUEST, below, 1002)
	if host.on_moon.has(GUEST):
		return _end_with("The goodbye skipped the walk from the hatch to the lift.")
	# Three meters to get within reach. With lag, 350 ms is close enough.
	host._on_walked(GUEST, below, 1350)
	if not host.moon_poses(DECK_2).has(GUEST):
		return _end_with("Lost steps on the way to the lift stranded a guest.")
	host._on_walked(GUEST, _said(DECK_2, 6.0, _landing_z(DECK_2) + 3.0), 3000)
	if _x(host, GUEST) != 6.0:
		return _end_with("Could not walk away from the lower lift.")
	host._on_walked(GUEST, above, 3001)
	if not host.moon_poses(DECK_2).has(GUEST):
		return _end_with("The return skipped the walk to the lower lift.")
	host._on_walked(GUEST, hatch, 5000)
	if not host.moon_poses(DECK_2).has(GUEST):
		return _end_with("The lift returned straight to the hatch.")
	host._on_walked(GUEST, above, 5001)
	return _end_with("" if host.moon_poses(DECK_1).has(GUEST) else "The return landing was refused.")


func test_a_hatch_exit_and_a_lift_trip_start_fresh() -> String:
	var host: Node = _three(DECK_1)[0]
	var z := _landing_z(DECK_1)
	host._on_walked(GUEST, _said(DECK_1, 0.0, z), 1000)
	host._on_walked(GUEST, _said(DECK_1, 6.0, z), 2000)
	host._on_walked(GUEST, _said(WalkersScript.MOON_GONE, 0.0, 0.0), 2001)
	_put_in(host.farm, GUEST, TUNNEL)
	host.tick(2002)
	_put_in(host.farm, GUEST, DECK_1)
	host._on_walked(GUEST, _said(DECK_1, 6.0, z), 2003)
	if host.on_moon.has(GUEST):
		return _end_with("A new trip must start at a landing.")
	host._on_walked(GUEST, _said(DECK_1, 0.0, z), 2004)
	if _x(host, GUEST) != 0.0:
		return _end_with("The hatch must admit a returning guest.")
	host._on_walked(GUEST, _said(DECK_2, 0.0, _landing_z(DECK_2)), 4000)
	if not host.moon_poses(DECK_2).has(GUEST):
		return _end_with("The lift down must work even if the goodbye was lost.")
	host._on_walked(GUEST, _said(WalkersScript.MOON_GONE, 0.0, 0.0), 4001)
	var lift := PhobosDepth.cell_to_world(PhobosDepth.LIFT_DOWN_CELL) + PhobosDeep.LIFT_ARRIVE_OFFSET
	host._on_walked(GUEST, _said(DECK_1, lift.x, lift.z), 4002)
	return _end_with("" if host.moon_poses(DECK_1).has(GUEST) else "The lift must bring the guest back to deck 1.")


func test_two_rooms_at_once_stay_apart() -> String:
	var pairs: Array = [[Shuttle.PHOBOS, LEDGE], [LEDGE, TUNNEL], [Shuttle.PHOBOS, TUNNEL], [TUNNEL, DECK_1], [DECK_1, DECK_2], [Shuttle.DEIMOS, STORES],
		[Shuttle.OUTER_MOONS, "outer_moons:1"], ["outer_moons:3", "outer_moons:4"], ["asteroid_belt:1", "asteroid_belt:2"]]
	for pair: Array in pairs:
		var all: Array[Node] = _three(pair[0])
		_put_in(all[0].farm, THIRD, pair[1])
		all[1].moon_moved(pair[0], Vector3(2.0, 0.0, _landing_z(pair[0])), 0.0, 0.0)
		all[2].moon_moved(pair[1], Vector3(2.0, 0.0, _landing_z(pair[1])), 0.0, 0.0)
		if not _hears(all[0], all[2], GUEST, 2.0) or not _hears(all[0], all[1], THIRD, 2.0):
			return _end_with("%s: both are told of" % [pair])
		for walkers: Node in [all[0], all[1]]:
			if walkers.moon_poses(pair[0]).has(THIRD) or not walkers.moon_poses(pair[1]).has(THIRD):
				return _end_with("%s: each in their own room" % [pair])
		_end_with("")
	return ""


func test_two_walk_from_the_phobos_deck_to_the_ledge_and_back() -> String:
	var all: Array[Node] = _three(Shuttle.PHOBOS)
	var host: Node = all[0]
	var guest: Node = all[1]
	for place: String in [ZonePresence.FARM, Shuttle.PHOBOS]:
		host.farm.player_places[GUEST] = [place, 0]
		host.area_walked(GUEST, [0.0, 0.0, 4.0, 0.0, 0.0, UmbraLedge.ID], 1000)
		if host.is_in_area(GUEST):
			return _end_with("A bare area pose entered the ledge")
	all[2].moon_moved(Shuttle.PHOBOS, Vector3.ZERO, 0.0, 0.0)
	for room: String in [Shuttle.PHOBOS, LEDGE, Shuttle.PHOBOS]:
		var at: Vector3 = UmbraLedge.START if room == LEDGE else Vector3(5.0, 0.0, 0.0)
		host.moon_moved(room, at, 0.0, 0.0)
		guest.moon_moved(room, at + Vector3.RIGHT, 0.0, 0.0)
		if not _hears(host, host, GUEST, at.x + 1.0) or not _hears(host, guest, HOST, at.x) or not _hears(host, guest, THIRD, 0.0):
			return _end_with("%s: both friends hear each other and the one who stayed" % room)
		if not host.moon_poses(room).has(GUEST) or not guest.moon_poses(room).has(HOST):
			return _end_with("%s: together in the new room" % room)
		if guest.moon_poses(room).has(THIRD) != (room == Shuttle.PHOBOS):
			return _end_with("The third friend stays on the deck")
		host.moon_left()
		guest.moon_left()
		if not _hears(host, host, GUEST, INF) or not _hears(host, guest, HOST, INF):
			return _end_with("%s: both friends leave" % room)
	return _end_with("")


func test_a_room_the_host_knows_you_are_not_in_is_refused_without_a_fault() -> String:
	# [where the host has them, where they say they are, whether it is taken]
	var asks: Array = [
		["outer_moons:2", "outer_moons:1", false], ["outer_moons:2", Shuttle.OUTER_MOONS, false], [Shuttle.OUTER_MOONS, "outer_moons:1", false],
		["asteroid_belt:1", "asteroid_belt:2", false], [Shuttle.BELT, "asteroid_belt:1", false],
		[TUNNEL, DECK_1, false], [Shuttle.DEIMOS, STORES, false],
		# A guest's word that it climbed up can be lost. A station pose still needs the hatch.
		[DECK_1, TUNNEL, true], [DECK_1, Shuttle.PHOBOS, true], [STORES, Shuttle.DEIMOS, true], [TUNNEL, DECK_2, false],
	]
	for ask: Array in asks:
		var all: Array[Node] = _three(ask[0])
		var host: Node = all[0]
		host.session._noted_at.erase(GUEST)
		host._on_walked(GUEST, _said(ask[1], 1.0, 1.0))
		host.tick(Time.get_ticks_msec())
		if host.moon_poses(ask[1]).has(GUEST) != ask[2] or host.session._noted_at.has(GUEST):
			return _end_with("%s: got %s" % [ask, host.on_moon])
		_end_with("")
	return ""


func test_a_bad_pose_is_refused_and_the_guest_stays() -> String:
	for room: String in _rooms():
		var facts: Dictionary = WalkersScript.moon_rooms()[room]
		var half: Vector2 = facts["half"]
		var all: Array[Node] = _three(room)
		var host: Node = all[0]
		host._on_walked(GUEST, _said(room, 0.0, _landing_z(room)), 1000)
		var bad: Dictionary = {
			"past the end": _said(room, half.x + 1.0, 0.0), "past the side": _said(room, 0.0, -half.y - 1.0),
			"over the walls": _said(room, 0.5, 0.0, facts["high"] + 0.1), "under the floor": _said(room, 0.5, 0.0, -1.0),
			"too fast": _said(room, 0.5, 0.0, 0.0, facts["mps"] + 0.5), "NaN": _said(room, NAN, 0.0),
			"another moon": _said("outer_moons:1" if facts["moon"] != Shuttle.OUTER_MOONS else TUNNEL, 0.5, 0.0),
		}
		for what: String in bad:
			host.session._noted_at.erase(GUEST)
			host._on_walked(GUEST, bad[what], 100000)
			if _x(host, GUEST) != 0.0 or not host.session._noted_at.has(GUEST):
				return _end_with("%s: refused and noted: %s, got %s" % [room, what, host.on_moon])
		var tag: String = WalkersScript.moon_tag(room)
		for junk: String in [tag + ":0", tag + " ", tag.to_upper(), tag.trim_prefix("zone:"), tag + "9", "zone:phobos:", "zone:asteroid_belt:7", "zone:outer_moons:-1", "zone:outer_moons:01", "zone:"]:
			if host.moon_of_tag(junk) != "":
				return _end_with("Junk: '%s'" % junk)
			host._on_walked(GUEST, [0.5, 0.0, 0.0, 0.0, 4.0, junk], 100000)
		if _x(host, GUEST) != 0.0 or not host.in_area.is_empty() or not host.in_zone.is_empty() or not host.out.is_empty():
			return _end_with("%s: junk changes nothing anywhere" % room)
		# From the farm, whatever room it names.
		host.farm.player_places[THIRD] = [ZonePresence.FARM, 0]
		host._on_walked(THIRD, _said(room, 0.5, 0.0), 1000)
		if host.on_moon.has(THIRD):
			return _end_with("%s: not from the farm" % room)
		# Over the link nobody is dropped for any of them.
		for what: String in bad:
			all[1].session.walk(bad[what])
		all[1].session.walk(_said(room, 0.25, _landing_z(room)))
		if not _until(func() -> bool: return _x(host, GUEST) == 0.25) or host.session.players.size() != 3 or not all[1].session.is_guest():
			return _end_with("%s: a good one after them is taken, and nobody is dropped" % room)
		_end_with("")
	return ""


## Up and down the room at a full run with the best meal, jumping wherever one can.
func test_an_honest_walk_and_jump_is_taken_in_every_room() -> String:
	for room: String in _rooms():
		if room.begins_with(BeltDepth.ZONE):
			continue
		var facts: Dictionary = WalkersScript.moon_rooms()[room]
		var host: Node = _three(room)[0]
		var pace: float = MoonGravity.speed_mps(facts["moon"]) * 1.15
		var jump: float = MoonGravity.jump_mps(facts["moon"])
		var ground: float = 1.5 if room == LEDGE else 0.0
		var station := room in [DECK_1, DECK_2]
		var limit: float = 6.5 if station else facts["half"].x - 0.4
		var at := Vector3(0.0 if station else -facts["half"].x + 1.0, 0.0, _landing_z(room))
		var rise: float = jump
		for step: int in 400:
			at.x += pace * 0.05
			at.y = maxf(at.y + rise * 0.05, 0.0)
			rise = jump if at.y == 0.0 else rise - MoonGravity.fall_mps2(facts["moon"]) * 0.05
			if absf(at.x) > limit:
				pace = -pace
			host._on_walked(GUEST, _said(room, at.x, at.z, ground + at.y + MoonGravity.hop_m(facts["moon"]), absf(pace)), 1000 + step * WalkersScript.MOVING_MS)
			if not is_equal_approx(_x(host, GUEST), at.x):
				return _end_with("%s: refused at %s after %d steps" % [room, at, step])
		_end_with("")
	return ""


## Both ways along the row at the hardest push, then out to the end of the tether.
func test_an_honest_drift_is_taken_in_every_claim() -> String:
	for depth: int in range(1, BeltDepth.MAX_DEPTH + 1):
		var room: String = WalkersScript.moon_room(BeltDepth.ZONE, depth)
		var host: Node = _three(room)[0]
		var drift := DriftWalker.new()
		_made.append(drift)
		drift.depth = depth
		drift.holds.assign(BeltDepth.layout(357, depth, 3)["holds"])
		drift.hold_on(0)
		var ways: Array[Vector3] = [drift.holds[-1], drift.holds[0]]
		for step: int in 600:
			if drift.mode == DriftWalker.Mode.HELD and not drift.push_off(ways[0] - drift.position, 1.0):
				ways.reverse()
			drift.tick(Vector3(1.0, 0.0, 0.0) if step < 300 else Vector3(-0.7, 0.0, 0.7), 0.05)
			host._on_walked(GUEST, _said(room, drift.position.x, drift.position.z, drift.position.y, 0.0), 1000 + step * WalkersScript.MOVING_MS)
			if not is_equal_approx(_x(host, GUEST), drift.position.x):
				return _end_with("%s: refused at %s after %d steps, %s" % [room, drift.position, step, host.on_moon])
		if drift.misses == 0:
			return _end_with("%s: the tether was tried too" % room)
		_end_with("")
	return ""


func test_a_new_day_puts_them_back_at_the_start_at_once() -> String:
	for room: String in _rooms():
		var facts: Dictionary = WalkersScript.moon_rooms()[room]
		var start: Vector3 = facts["start"]
		if not start.is_finite():
			if room == TUNNEL or room.begins_with(MoonDepth.ZONE):
				continue
			return "%s is redrawn at 06:00, so it has a start" % room
		var host: Node = _three(room)[0]
		var far: float = -signf(start.z) * (facts["half"].y - 1.0)
		host._on_walked(GUEST, _said(room, 0.0, start.z if room in [DECK_1, DECK_2] else far), 1000)
		host._on_walked(GUEST, _said(room, 0.5, 0.0), 1010)
		if _x(host, GUEST) != 0.0:
			return _end_with("%s: no leap to the middle" % room)
		if room in [DECK_1, DECK_2]:
			host.on_moon[GUEST].day -= 1
			if host.moon_poses(room).has(GUEST):
				return _end_with("Yesterday's station pose survived the redraw.")
		host._on_walked(GUEST, _said(room, MoonWalkers.APART_M, start.z), 1020)
		if not is_equal_approx(_x(host, GUEST), MoonWalkers.APART_M):
			return _end_with("%s: back at the start, a step beside it" % room)
		_end_with("")
	return ""


func test_leaving_a_room_is_heard_at_once() -> String:
	for room: String in [Shuttle.PHOBOS, TUNNEL, DECK_1, "outer_moons:2", "asteroid_belt:2"]:
		var all: Array[Node] = _three(room)
		all[0].moon_moved(room, Vector3(1.0, 0.0, 1.0), 0.0, 0.0)
		all[1].moon_moved(room, Vector3(2.0, 0.0, _landing_z(room)), 0.0, 0.0)
		if not _hears(all[0], all[2], GUEST, 2.0) or not _hears(all[0], all[2], HOST, 1.0):
			return _end_with("%s: seen first" % room)
		var from: int = Time.get_ticks_msec()
		all[0].session._noted_at.erase(GUEST)
		all[1].moon_left()
		if not _hears(all[0], all[2], GUEST, INF) or Time.get_ticks_msec() - from > WalkersScript.MOON_SILENT_MS / 2:
			return _end_with("%s: the guest is gone well before the silence" % room)
		all[0].moon_left()
		if not _hears(all[0], all[2], HOST, INF) or all[0].session._noted_at.has(GUEST):
			return _end_with("%s: so is the host, and no fault is noted" % room)
		all[1].moon_moved(room, Vector3(2.0, 0.0, _landing_z(room)), 0.0, 0.0)
		if not _hears(all[0], all[2], GUEST, 2.0):
			return _end_with("%s: and whoever comes back is there again" % room)
		_end_with("")
	return ""


func test_up_down_home_and_a_dropped_link_take_them_off() -> String:
	var ways: Array = [
		["asteroid_belt:2", func(farm: Node) -> void: farm.player_places[GUEST] = [Shuttle.BELT, 1]],
		["outer_moons:1", func(farm: Node) -> void: farm.player_places[GUEST] = [Shuttle.OUTER_MOONS, 0]],
		[DECK_1, func(farm: Node) -> void: farm._on_phobos_deck.erase(GUEST)],
		[STORES, func(farm: Node) -> void: farm._on_deimos_deck.erase(GUEST)],
		[TUNNEL, func(farm: Node) -> void: farm.player_places[GUEST] = [ZonePresence.FARM, 0]],
	]
	for way: Array in ways:
		var all: Array[Node] = _three(way[0])
		all[1].moon_moved(way[0], Vector3(2.0, 0.0, _landing_z(way[0])), 0.0, 0.0)
		if not _hears(all[0], all[2], GUEST, 2.0):
			return _end_with("%s: seen first" % way[0])
		(way[1] as Callable).call(all[0].farm)
		if not _hears(all[0], all[2], GUEST, INF):
			return _end_with("%s: gone once the host knows" % way[0])
		all[0]._on_walked(GUEST, _said(way[0], 2.0, _landing_z(way[0])))
		if all[0].on_moon.has(GUEST):
			return _end_with("%s: a late pose does not put them back" % way[0])
		_put_in(all[0].farm, GUEST, way[0])
		all[0]._on_walked(GUEST, _said(way[0], 2.0, _landing_z(way[0])), 5000)
		all[0].tick(5000 + WalkersScript.MOON_SILENT_MS + 1)
		if all[0].on_moon.has(GUEST):
			return _end_with("%s: so does silence" % way[0])
		_end_with("")
	var three: Array[Node] = _three(TUNNEL)
	three[1].moon_moved(TUNNEL, Vector3(2.0, 0.0, 1.0), 0.0, 0.0)
	if not _hears(three[0], three[2], GUEST, 2.0):
		return _end_with("Seen before the link drops")
	three[1].session.leave()
	return _end_with("" if _hears(three[0], three[2], GUEST, INF) else "A dropped link takes them off")


## The host still answers whoever is drawn down there: they are not `out`.
func test_seen_or_not_the_finds_and_hatches_answer() -> String:
	var asks: Dictionary = {
		TUNNEL: [[&"catch_stray", [0, 0]], [&"enter_phobos_deep", []]],
		DECK_1: [[&"take_phobos_find", ["d1_f0", 0]], [&"wipe_phobos_dust", []], [&"leave_phobos_deep", []]],
		STORES: [[&"open_deimos_crate", ["d1_c0", 0]], [&"leave_deimos_deep", []]],
		"outer_moons:2": [[&"take_moon_find", ["d2_f0", 0]], [&"report_place", [Shuttle.OUTER_MOONS, 1]]],
		"asteroid_belt:2": [[&"take_belt_find", ["d2_f0", 0]], [&"change_belt_depth", [1]]],
	}
	for room: String in asks:
		for ask: Array in asks[room]:
			var said: Array[String] = []
			for seen: bool in [false, true]:
				var all: Array[Node] = _three(room)
				var host: Node = all[0]
				host.session.commands.walkers = host
				host.farm.shuttle_trips[GUEST] = { "moon": WalkersScript.moon_rooms()[room]["moon"], "ends_at": GameClock.elapsed_days + 5.0 }
				if seen:
					host._on_walked(GUEST, _said(room, 0.0, _landing_z(room)))
				if host.on_moon.has(GUEST) != seen:
					return _end_with("%s: drawn or not" % room)
				said.append("%s, %s CR" % [host.session.commands.execute(GUEST, ask[0], ask[1]), host.farm.credits])
				_end_with("")
			if said[0] != said[1] or said[1].contains(WalkersScript.REFUSAL):
				return "%s: %s: the answer is the same: %s" % [room, ask[0], said]
	return ""


## The rules of a build from before are still here for the zones (see test_moon_friends.gd).
func test_a_build_from_before_drops_the_tags_and_the_protocol_is_the_same() -> String:
	if SessionScript.PROTOCOL != ProtocolPin.EXPECTED:
		return "The room rides in a pose's sixth place: no new protocol"
	var host: Node = _three(TUNNEL)[0]
	for room: String in _rooms() + [WalkersScript.MOON_GONE]:
		var tag: String = WalkersScript.moon_tag(room)
		if host.moon_of_tag(tag) != room or tag.length() > SessionScript.MAX_TEXT:
			return _end_with("%s: the tag is read" % tag)
		if not host.is_zone_tag(tag) or not host.zone_of_tag(tag).is_empty() or WalkArea.get_area(tag) != null:
			return _end_with("%s: before, it is a zone tag that names no walkable zone, and no area" % tag)
		host.session._noted_at.erase(GUEST)
		host._zone_walked(GUEST, [1.0, 0.0, 1.0, 0.0, 4.0, tag], 1000)
		if not (host.out.is_empty() and host.in_zone.is_empty() and host.in_area.is_empty()) or host.session._noted_at.has(GUEST):
			return _end_with("%s: a host from before does nothing with it, and notes no fault" % tag)
	return _end_with("")


# --- The scenes -------------------------------------------------------------------------

## Runs `body(scene)` on the scene of `room`, hosted by player 1 with players 2 and 3 in.
func _in_scene(room: String, body: Callable) -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var facts: Dictionary = CoopWalkers.moon_rooms()[room]
	var held: Dictionary = {}
	for field: String in ["player_places", "shuttle_trips", "player_loadouts", "_on_phobos_deck", "_on_deimos_deck", "_phobos_wiped", "_deimos_wiped", "cold_since"]:
		held[field] = GameState.get(field).duplicate(true)
	var players: Array[String] = CoopSession.players.duplicate()
	var depths: Array[int] = [MoonCave.local_depth, BeltClaim.local_depth]
	var old_area: String = WalkAreaScene.area_id
	var old_cell: Vector2i = WalkAreaScene.arrive_cell
	if room == LEDGE:
		WalkAreaScene.area_id = UmbraLedge.ID
		WalkAreaScene.arrive_cell = UmbraLedge.LAND
	CoopSession.players.assign([HOST, GUEST, THIRD])
	_put_in(GameState, HOST, room)
	GameState.shuttle_trips[HOST] = { "moon": facts["moon"], "ends_at": GameClock.elapsed_days + 5.0 }
	GameState.player_loadouts[GUEST] = { "name": "Sam" }
	MoonCave.local_depth = maxi(facts["depth"], 1)
	BeltClaim.local_depth = maxi(facts["depth"], 1)
	CoopWalkers.set_process(false)
	var scene: Node3D = (load(SCENES[room]) as PackedScene).instantiate() as Node3D
	scene.change_scene = func(_path: String) -> void: pass
	tree.root.add_child(scene)
	var problem: String = await body.call(scene)
	tree.root.remove_child(scene)
	scene.free()
	if problem == "" and CoopWalkers.on_moon.has(HOST):
		problem = "The scene's walker leaves with it"
	CoopWalkers.on_moon.clear()
	CoopWalkers.set_process(true)
	CoopPing.forget()
	CoopSession.players.assign(players)
	MoonCave.local_depth = depths[0]
	BeltClaim.local_depth = depths[1]
	WalkAreaScene.area_id = old_area
	WalkAreaScene.arrive_cell = old_cell
	for field: String in held:
		GameState.set(field, held[field])
	return "" if problem == "" else "%s: %s" % [room, problem]


func _friend_in(room: String, player_id: String, at: Vector3) -> void:
	CoopWalkers.on_moon[player_id] = { "moon": room, "pose": [at.x, at.y, at.z, 0.5, 0.0], "heard": Time.get_ticks_msec() }


func test_every_room_draws_its_friends_says_so_once_and_shows_their_signals() -> String:
	for room: String in SCENES:
		var facts: Dictionary = CoopWalkers.moon_rooms()[room]
		var problem: String = await _in_scene(room, func(scene: Node3D) -> String:
			var friends: MoonWalkers = scene.get_node_or_null(^"MoonWalkers")
			var markers: PingMarkers = scene.get_node_or_null(^"PingMarkers")
			if friends == null or markers == null or scene.find_children("*", "MoonWalkers", true, false).size() != 1 or scene.find_children("*", "PingMarkers", true, false).size() != 1:
				return "The room has its friends and their signals, once"
			var own: Node3D = friends.walker
			if room == LEDGE:
				var ledge: WalkAreaScene = scene as WalkAreaScene
				if ledge == null or ledge.area.id != UmbraLedge.ID or friends.room != LEDGE or own != ledge.walker:
					return "The ledge shares its own walker in the ledge room"
				var half: Vector2 = Vector2(ledge.area.width() - 2, ledge.area.height() - 2) * WalkArea.CELL_M * 0.5
				if facts["half"] != half or facts["start"] != ledge.area.cell_to_world(UmbraLedge.LAND) or own.position != facts["start"]:
					return "The room matches the ledge walls and landing"
			if not own.is_inside_tree() or (own is DriftWalker) != (scene is BeltClaim):
				return "The scene's own walker"
			friends._physics_process(0.02)
			if not CoopWalkers.moon_poses(room).has(HOST) or not CoopWalkers.spot(CoopWalkers.moon_poses(room)[HOST]).is_equal_approx(own.global_position):
				return "It says where it is: %s" % [CoopWalkers.on_moon]
			_friend_in(room, GUEST, Vector3(2.0, 0.0, 1.0))
			_friend_in(facts["moon"], THIRD, Vector3(1.0, 0.0, 1.0))
			scene._toast("A line that is up")
			friends._process(0.02)
			var model: WalkerModel = friends.shown_as(GUEST) as WalkerModel
			var beside: float = MoonWalkers.BESIDE_M if scene is BeltClaim else 0.0
			if model == null or not is_equal_approx(model.position.distance_to(Vector3(2.0, 0.0, 1.0)), beside) or not model.is_visible_in_tree():
				return "The friend stands where they are"
			if friends.shown_as(THIRD) != null or friends.shown_as(HOST) != own:
				return "One on the deck above is not here, and this screen's own is the walker"
			if not model.find_children("*", "CollisionObject3D", true, false).is_empty():
				return "Friends do not collide"
			if scene._hint.text != "A line that is up":
				return "A line that is up is not cut short"
			scene._toast_left = 0.0
			friends._process(0.02)
			if scene._hint.text != MoonWalkers.HERE_TEXT % "Sam":
				return "Then the hint names the friend, got '%s'" % scene._hint.text
			scene._hint.text = ""
			scene._toast_left = 0.0
			CoopWalkers.on_moon.erase(GUEST)
			friends._process(0.02)
			if friends.shown_as(GUEST) != null:
				return "Gone from the room is gone from the view"
			_friend_in(room, GUEST, Vector3(2.0, 0.0, 1.0))
			friends._process(0.02)
			if scene._hint.text != "":
				return "It is said once"
			var now: int = Time.get_ticks_msec()
			for player_id: String in [GUEST, HOST, THIRD]:
				CoopPing._keep(player_id, [CoopPing.HELP, facts["moon"], facts["depth"], 0.0, 0.0], now)
			markers.show_marks(now, true)
			for player_id: String in [GUEST, HOST]:
				var mark: Node3D = markers._shown.get(player_id)
				if mark == null or not mark.visible or not mark.global_position.is_equal_approx(friends.shown_as(player_id).global_position + Vector3.UP * PingMarkers.HEAD_M):
					return "A signal shows over %s" % player_id
			if markers._shown.has(THIRD) and markers._shown[THIRD].visible:
				return "None over one who is not in the room"
			var menus: Array[Node] = scene.find_children("*", "ActionsMenuUI", true, false)
			if menus.size() != 1:
				return "One menu to signal from, got %d" % menus.size()
			var rows: Array = (menus[0] as ActionsMenuUI).rows().map(func(row: Dictionary) -> StringName: return row["action"])
			for action: StringName in ActionsMenuUI.SIGNAL_ACTIONS:
				if not rows.has(action):
					return "The menu has %s" % action
			return "")
		if problem != "":
			return problem
	return ""


func test_the_next_cave_or_claim_is_another_room() -> String:
	for moon: String in [Shuttle.OUTER_MOONS, Shuttle.BELT]:
		var room: String = CoopWalkers.moon_room(moon, 2)
		var next: String = CoopWalkers.moon_room(moon, 3)
		var problem: String = await _in_scene(room, func(scene: Node3D) -> String:
			var friends: MoonWalkers = scene.get_node(^"MoonWalkers")
			_friend_in(room, GUEST, Vector3(2.0, 0.0, 1.0))
			_friend_in(next, THIRD, Vector3(2.0, 0.0, 1.0))
			scene._toast_left = 0.0
			friends._process(0.02)
			if friends.shown_as(GUEST) == null or friends.shown_as(THIRD) != null:
				return "The friend at this depth"
			friends._physics_process(0.02)
			# The scene goes down in place, once the host has moved the player.
			GameState.player_places[HOST] = [moon, 3]
			if scene is MoonCave:
				MoonCave.local_depth = 3
				scene._build_depth()
			else:
				BeltClaim.local_depth = 3
				scene._build_claim(false)
			friends._physics_process(0.02)
			friends._process(0.02)
			if friends.shown_as(GUEST) != null or friends.shown_as(THIRD) == null:
				return "Then the one a hatch down"
			if CoopWalkers.moon_poses(room).has(HOST) or not CoopWalkers.moon_poses(next).has(HOST):
				return "And this screen's own is told there"
			if scene.get_node(^"PingMarkers").depth != 3:
				return "With the signals of that depth"
			scene._hint.text = ""
			scene._toast_left = 0.0
			CoopWalkers.on_moon.erase(THIRD)
			_friend_in(next, GUEST, Vector3(2.0, 0.0, 1.0))
			friends._process(0.02)
			return "" if scene._hint.text == MoonWalkers.HERE_TEXT % "Sam" else "A friend met again in another room is said again")
		if problem != "":
			return problem
	return ""


func test_in_a_claim_friends_float_beside_the_grip() -> String:
	return await _in_scene("asteroid_belt:2", func(scene: Node3D) -> String:
		var friends: MoonWalkers = scene.get_node(^"MoonWalkers")
		var claim: BeltClaim = scene as BeltClaim
		var grip: Vector3 = claim.drift.position
		CoopSession.players.append("player_4")
		friends._physics_process(0.02)
		friends._physics_process(0.02)
		if claim.drift.position != grip or claim.drift.mode != DriftWalker.Mode.HELD:
			return "Nobody is moved off a grip to make room"
		var at: Array[Vector3] = [grip]
		for player_id: String in [GUEST, THIRD, "player_4"]:
			_friend_in(friends.room, player_id, grip)
		friends._process(0.02)
		for player_id: String in [GUEST, THIRD, "player_4"]:
			at.append(friends.shown_as(player_id).global_position)
		for i: int in at.size():
			for j: int in i:
				if at[i].distance_to(at[j]) < 2.0 * Walker.RADIUS_M:
					return "Four on one grip are not in each other: %s" % [at]
		# Drifting, as BeltClaim moves it: the suit's place and yaw go out, and no walking pace.
		claim.drift.push_off(claim.drift.holds[1] - grip, 0.5)
		claim.drift.tick(Vector3.ZERO, 0.1)
		friends._physics_process(0.02)
		var pose: Array = CoopWalkers.moon_poses(friends.room)[HOST]
		if claim.drift.position == grip or not CoopWalkers.spot(pose).is_equal_approx(claim.drift.position):
			return "A drift is told"
		return "" if pose[4] == 0.0 and is_equal_approx(pose[3], claim._suit.global_rotation.y) else "With still legs: %s" % [pose])


func test_two_through_one_hatch_do_not_stand_in_each_other() -> String:
	var own: String = GameState.local_player_id
	for room: String in SCENES:
		if room.begins_with(BeltDepth.ZONE):
			continue
		var problem: String = await _in_scene(room, func(scene: Node3D) -> String:
			var tree: SceneTree = Engine.get_main_loop() as SceneTree
			var friends: MoonWalkers = scene.get_node(^"MoonWalkers")
			var walker: PhobosWalker = scene.walker
			friends.set_physics_process(false)
			var spot: Vector3 = walker.position
			for i: int in 3:
				await tree.physics_frame
			walker.set_physics_process(false)
			var stood: Array[Vector3] = []
			for player_id: String in [HOST, GUEST, THIRD]:
				# As the scene does it on a new day: put there from somewhere else.
				walker.global_position = spot + Vector3(0.0, 0.0, 5.0)
				friends._physics_process(0.02)
				friends._physics_process(0.02)
				walker.global_position = spot
				GameState.local_player_id = player_id
				friends._physics_process(0.02)
				friends._physics_process(0.02)
				stood.append(walker.global_position)
				var there: Vector3 = walker.global_position
				friends._physics_process(0.02)
				friends._physics_process(0.02)
				if walker.global_position != there:
					return "Moved once, not again and again"
			GameState.local_player_id = own
			if stood[0] != spot:
				return "The first keeps the landing spot"
			for pair: Array in [[0, 1], [0, 2], [1, 2]]:
				if stood[pair[0]].distance_to(stood[pair[1]]) < 2.0 * Walker.RADIUS_M:
					return "Apart, got %s" % [stood]
			# Boxed in on every side, they stay.
			var box := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3(6.0, 3.0, 6.0)
			box.add_child(shape)
			box.position = spot + Vector3.UP * 1.5
			scene.add_child(box)
			await tree.physics_frame
			await tree.physics_frame
			walker.global_position = spot
			GameState.local_player_id = GUEST
			friends._stand_apart()
			GameState.local_player_id = own
			return "" if walker.global_position == spot else "With no clear place they stay")
		GameState.local_player_id = own
		if problem != "":
			return problem
	return ""


func test_on_the_way_out_the_others_are_told_before_the_next_place_loads() -> String:
	return await _in_scene(TUNNEL, func(scene: Node3D) -> String:
		var friends: MoonWalkers = scene.get_node(^"MoonWalkers")
		friends._physics_process(0.02)
		if not CoopWalkers.on_moon.has(HOST):
			return "There first"
		SceneSwitcher._busy = true
		friends._physics_process(0.02)
		var gone: bool = not CoopWalkers.on_moon.has(HOST)
		SceneSwitcher._busy = false
		if not gone:
			return "Off the moment the swap starts"
		friends._physics_process(0.02)
		return "" if CoopWalkers.on_moon.has(HOST) else "A swap that came to nothing leaves them there")
