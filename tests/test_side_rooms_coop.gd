extends "res://tests/coop_net.gd"
## Slice 601: a guest and a host go through side doors: there and back, past each other, refused,
## with words lost or late, dropping out, and with a door that shuts.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const PeerSession = preload("res://tests/test_coop_any_peer.gd").FakeSession
const Rooms: GDScript = preload("res://tests/helpers/side_door_rooms.gd")

const HOST_ID: String = "player_1"
const A: String = Rooms.ROOM_A
const B: String = Rooms.ROOM_B
const LEFT: String = WalkersScript.SIDE_LEFT_TAG

var _made: Array[Node] = []
var _host_end: Node
var _hw: Node
var _gw: Node
var _gid: String = "player_2"  # a guest who comes back may get another one
var _now: int = 0


func _new_session() -> Node:
	return PeerSession.new()


func _guest(host: Node) -> Node:
	var session: Node = _session()
	session.to = host
	session.id = 100 + _sessions.size()
	session.join("side_rooms")
	_until(func() -> bool: return _got(session, "joined"))
	_gid = session.commands.state.local_player_id
	return session


func _walkers(session: Node) -> Node:
	var state: Node = session.commands.state
	var rovers: Node = RoversScript.new()
	rovers.start(session, state)
	var walkers: Node = WalkersScript.new()
	walkers.start(session, state, rovers)
	session.commands.walkers = walkers
	_made.append_array([walkers, rovers])
	return walkers


func _open(with_guest: bool = false) -> void:
	Rooms.add()
	_host_end = _host()
	_hw = _walkers(_host_end)
	_gid = "player_2"
	_hw.farm.sticks_state["step"] = 2  # B Shift's hatch is open
	_now = Time.get_ticks_msec()
	if with_guest:
		_gw = _walkers(_guest(_host_end))


func _done(problem: String) -> String:
	Rooms.remove()
	for node: Node in _made:
		node.free()
	_made.clear()
	CoopWalkers.forget()
	return _finish(problem)


func _pose(area: String, cell: Vector2i) -> Array:
	var at: Vector3 = WalkArea.get_area(area).cell_to_world(cell)
	return [at.x, at.y, at.z, 0.0, 0.0, area]


## The host hears the guest's word, `later` ms after the last one.
func _hear(pose: Array, later: int = 10) -> void:
	_now += later
	_hw._on_walked(_gid, pose, _now)


func _hear_left(room: String) -> void:
	_hear([0.0, 0.0, 0.0, 0.0, 0.0, LEFT + room])


## A guest down the hatch into B Shift, at `cell`. No older word or pass is left.
func _start(cell: Vector2i = Vector2i(5, 2)) -> void:
	_hw._on_player_left(_gid)
	_hw.farm.player_places[_gid] = [ZonePresence.FARM, 0]
	_hw.open_hatch(_gid)
	_hear(_pose(BShift.ID, cell))


func _in(area: String) -> bool:
	return _hw.is_in_area(_gid, area)


## The guest's own screen walks to `cell` and the word goes over the wire.
func _walk(area: String, cell: Vector2i) -> void:
	_now += WalkersScript.MOVING_MS + 1
	if _hw.is_in_area(_gid, area):
		_hw._area_at[_gid] = int(_hw._area_at[_gid]) - 10000  # time enough to have walked it
	_gw.area_moved(area, WalkArea.get_area(area).cell_to_world(cell), 0.0, 0.0, _now)
	_deliver()


func _deliver() -> void:
	for link: Dictionary in _host_end._links.values():
		link["tokens"] = float(SessionScript.BURST)
	_host_end.poll()


func _leave() -> void:
	_gw.leave_area(_gid)
	_deliver()


## The host tells everyone, and the guest hears it.
func _tell() -> void:
	_now += WalkersScript.STILL_MS + 1
	_hw.tick(_now)
	for session: Node in _sessions:
		session.poll()


func _kept_nothing(walkers: Node) -> bool:
	return [walkers._side_passes, walkers._side_ready, walkers._side_left].all(func(notes: Dictionary) -> bool: return not notes.has(_gid))


func test_a_guest_goes_through_the_rooms_and_back_and_out_to_the_farm() -> String:
	_open(true)
	_hw.open_hatch(_gid)
	_walk(BShift.ID, Vector2i(5, 2))
	# Each step: walk to the door in the room they are in, then land behind it. All of it runs
	# within a moment, so no leaving may be taken for a late word.
	for step: Array in [[BShift.ID, Vector2i(5, 2), A, Vector2i(1, 2)], [A, Vector2i(1, 2), BShift.ID, Vector2i(5, 2)],
			[BShift.ID, Vector2i(5, 2), A, Vector2i(1, 2)], [A, Vector2i(5, 2), B, Vector2i(2, 2)],
			[B, Vector2i(1, 2), A, Vector2i(4, 2)], [A, Vector2i(5, 2), B, Vector2i(2, 2)]]:
		_walk(step[0], step[1])
		_leave()
		if _in(step[0]):
			return _done("The host still has the guest in %s." % step[0])
		_walk(step[2], step[3])
		if not _in(step[2]) or not _hw._side_passes.get(_gid, []).is_empty():
			return _done("From %s to %s the guest was refused, or the pass was kept." % [step[0], step[2]])
	_walk(B, Vector2i(5, 2))
	_leave()
	if _hw.is_in_area(_gid) or not _hw.is_out_on_farm(_gid) or _hw.spot(_hw.out[_gid]) != Rooms.FARM_SPOT:
		return _done("Out by the farm door the guest stands at that door.")
	# In again from the farm.
	_hw.open_side_door(_gid, Rooms.B_FARM)
	_now += WalkersScript.STILL_MS  # the same spot as their last word is said again only then
	_walk(B, Vector2i(5, 2))
	if not _in(B) or _hw.is_out(_gid):
		return _done("The farm door did not let the guest in.")
	return _done("")


func test_a_stale_roster_between_rooms_keeps_the_side_door_pass() -> String:
	_open(true)
	_hw.open_hatch(_gid)
	_walk(BShift.ID, Vector2i(5, 2))
	_leave()
	_walk(A, Vector2i(1, 2))
	_walk(A, Vector2i(5, 2))
	if not _in(A):
		return _done("The guest did not reach room A.")
	var stale: Dictionary = {_gid: _pose(A, Vector2i(5, 2))}
	var heard: Array[String] = []
	_host_end.walked.connect(func(_who: String, pose: Array) -> void: heard.append(pose[5]))
	_leave()
	_gw._on_told(stale, _now)  # The guest repeats the exit before the first step in B.
	_deliver()
	if heard != [LEFT + A, LEFT + A] or _in(A):
		return _done("The host must hear both exits from A before the guest reaches B.")
	_walk(B, Vector2i(2, 2))
	return _done("" if _in(B) else "A repeated exit from A cost the guest the pass to B.")


func test_two_cross_the_same_door_in_opposite_directions() -> String:
	_open(true)
	_hw.open_hatch(_gid)
	_walk(BShift.ID, Vector2i(5, 2))
	var a: WalkArea = WalkArea.get_area(A)
	_hw.area_moved(A, a.cell_to_world(Vector2i(1, 2)), 0.0, 0.0)
	_gw.leave_area(_gid)
	_hw.leave_area(HOST_ID)
	_deliver()
	_hw.area_moved(BShift.ID, WalkArea.get_area(BShift.ID).cell_to_world(Vector2i(5, 2)), 0.0, 0.0)
	_walk(A, Vector2i(1, 2))
	_tell()
	if not _in(A) or _hw.is_in_area(HOST_ID, A) or not _hw.area_poses(BShift.ID).has(HOST_ID) or _hw.area_poses(BShift.ID).has(_gid):
		return _done("The host has the guest in the wrong room.")
	if not _gw.area_poses(BShift.ID).has(HOST_ID) or _gw.area_poses(A).has(HOST_ID):
		return _done("The guest sees the host in the wrong room.")
	return _done("" if _kept_nothing(_hw) or not _hw._side_passes.has(HOST_ID) else "The host needs no pass.")


func test_each_way_in_that_is_refused() -> String:
	_open()
	var land := Vector2i(1, 2)
	# [what, cell they were last seen at, room they ask for, cell, ms on the way, place, door open, let in]
	for row: Array in [
		["the door they used", Vector2i(5, 2), A, land, 10, ZonePresence.FARM, true, true],
		["a door never used", Vector2i(5, 2), B, Vector2i(2, 2), 10, ZonePresence.FARM, true, false],
		["another cell", Vector2i(5, 2), A, Vector2i(5, 2), 10, ZonePresence.FARM, true, false],
		["a pass still good", Vector2i(5, 2), A, land, WalkersScript.ARRIVAL_MS, ZonePresence.FARM, true, true],
		["an old pass", Vector2i(5, 2), A, land, WalkersScript.ARRIVAL_MS + 1, ZonePresence.FARM, true, false],
		["seen far from the door", Vector2i(1, 4), A, land, 10, ZonePresence.FARM, true, false],
		["away from the farm", Vector2i(5, 2), A, land, 10, ZoneDepth.ZONE, true, false],
		["a shut door", Vector2i(5, 2), A, land, 10, ZonePresence.FARM, false, false],
	]:
		for lost: bool in [false, true]:  # the word that they left may get lost
			Rooms.set_open(row[6])
			_start(row[1])
			if not lost:
				_hear_left(BShift.ID)
			_hw.farm.player_places[_gid] = [row[5], 0]
			_hear(_pose(row[2], row[3]), row[4])
			if _in(row[2]) != row[7]:
				return _done("%s (left lost: %s): in %s" % [row[0], lost, _in(row[2])])
	# A used pass is gone.
	Rooms.set_open(true)
	_start()
	_hear_left(BShift.ID)
	_hear(_pose(A, land))
	_hw.in_area.erase(_gid)
	_hear(_pose(A, land))
	return _done("A pass worked twice." if _in(A) else "")


func test_words_lost_and_late() -> String:
	_open()
	_start()
	_hear_left(BShift.ID)
	# The first word from the new room is lost: the next is a step further in.
	var next: Array = _pose(A, Vector2i(1, 2))
	next[0] += 1.0
	_hear(next)
	if not _in(A):
		return _done("The second word from the room must do.")
	_start()
	_hear(_pose(A, Vector2i(1, 2)))
	_hear_left(BShift.ID)
	if not _in(A):
		return _done("A late word about B Shift threw the guest out of A.")
	_hear_left(A)
	if _hw.is_in_area(_gid):
		return _done("A real leaving straight after must count.")
	# Their screen could not open the next room: they are still where they stood.
	_start()
	_hear(_pose(A, Vector2i(1, 2)))
	_hw.leave_area(_gid, _now)
	_hear(_pose(A, Vector2i(5, 2)))
	if _in(A):
		return _done("Not a room's length from where they stood.")
	_hear(_pose(A, Vector2i(1, 2)))
	if not _in(A):
		return _done("Back where they stood must do.")
	# Once they walk on the farm, the room they left and its doors are behind them.
	_hear_left(A)
	var at := Vector3(6.0, 0.0, 6.0)
	at.y = Terrain.height(Vector2(at.x, at.z), _hw.farm.dug)
	_hw.stand(_gid, at, _now)
	_hear([at.x, at.y, at.z, 0.0, 0.0])
	_hear(_pose(BShift.ID, Vector2i(5, 2)))
	return _done("In by a door from the farm's ground." if _hw.is_in_area(_gid) else "")


func test_a_friend_sees_who_is_inside_and_a_dropout_leaves_nothing() -> String:
	_open(true)
	_hw.area_moved(A, WalkArea.get_area(A).cell_to_world(Vector2i(1, 2)), 0.0, 0.0)
	_tell()
	if not _gw.area_poses(A).has(HOST_ID):
		return _done("A friend who joins late sees the host inside.")
	for halfway: bool in [false, true]:
		_hw.open_hatch(_gid)
		_walk(BShift.ID, Vector2i(5, 2))
		if not _in(BShift.ID):
			return _done("The guest should be in B Shift.")
		if halfway:
			_leave()
			if _hw._side_passes.get(_gid, []).is_empty():
				return _done("The guest should be on the way through.")
		_gw.session.leave()
		if not _until(func() -> bool: return _host_end.players.size() == 1):
			return _done("The host did not notice.")
		if _hw.is_in_area(_gid) or _hw.is_out(_gid) or not _kept_nothing(_hw):
			return _done("Something of the guest was kept (halfway: %s)." % halfway)
		_gw = _walkers(_guest(_host_end))
		_walk(A, Vector2i(1, 2))
		if _hw.is_in_area(_gid) or _hw.farm.place_of(_gid) != ZonePresence.FARM:
			return _done("Back again they start on the farm, with no pass.")
		_gw.leave_area(_gid)
		_deliver()
	# The host's farm closes or another one opens.
	_start()
	_hear_left(BShift.ID)
	SideRooms.set_arrival(Rooms.B_FARM)
	_hw.forget()
	return _done("" if _kept_nothing(_hw) and SideRooms.take_arrival().is_empty() else "forget() kept something.")


func test_a_door_that_shuts_on_the_way_or_while_inside() -> String:
	_open(true)
	for when: int in 3:  # before they pressed left, on the way, and with the word lost
		Rooms.set_open(true)
		_start()
		if when != 1:
			Rooms.set_open(false)
		if when != 2:
			_hear_left(BShift.ID)
		Rooms.set_open(false)
		_hear(_pose(A, Vector2i(1, 2)))
		if not _in(A):
			return _done("The door shut on them on the way (%d)." % when)
		_hear_left(A)
		_hear(_pose(BShift.ID, Vector2i(5, 2)))
		if not _in(BShift.ID):
			return _done("A shut door must still let them out (%d)." % when)
	# From the farm: shut, the wrong door, then the right one.
	_hw._on_player_left(_gid)
	_hw.open_side_door(_gid, Rooms.B_FARM, _now)
	Rooms.set_open(true)
	_hw.open_side_door(_gid, Rooms.A_B, _now)
	_hear(_pose(B, Vector2i(5, 2)))
	if _in(B):
		return _done("A shut farm door, or a door between rooms, let them in from the farm.")
	_hw.open_side_door(_gid, Rooms.B_FARM, _now)
	_hear(_pose(B, Vector2i(5, 2)))
	if not _in(B):
		return _done("The farm door should let them in.")
	# Out of air in the middle of the room: they come out at its farm door.
	_hw.enter_area(_gid, B, _pose(B, Vector2i(3, 1)).slice(0, 5))
	_hear_left(B)
	return _done("" if _hw.is_out_on_farm(_gid) and _hw.spot(_hw.out[_gid]) == Rooms.FARM_SPOT else "Out of air they stand at the farm door.")


func test_a_guest_who_was_sent_back_is_on_the_farm_for_everyone() -> String:
	_open(true)
	var at: Vector3 = Rooms.FARM_SPOT
	var on_farm: Array = [at.x, Terrain.height(Vector2(at.x, at.z), _hw.farm.dug), at.z, 0.0, 0.0]
	for when: int in 3:  # the host has them in the room before, gave that up too, or never had them in one
		_start()
		if when == 2:
			_hear_left(BShift.ID)
			_hw._go_in(_gid)
		_hear(_pose(B, Vector2i(1, 2)))
		_hear_left(B)
		if when == 1:
			_hw.leave_area(_gid, _now)
			_hw._go_in(_gid)
		if _in(B) or _in(BShift.ID) != (when == 0) or _hw.is_out_on_farm(_gid):
			return _done("The start is wrong (%d)." % when)
		_hear([on_farm[0] + 20.0, on_farm[1], on_farm[2], 0.0, 0.0])
		if _hw.is_out_on_farm(_gid):
			return _done("Far from the room's door a pose puts nobody out (%d)." % when)
		_hear(on_farm)
		if not _hw.is_out_on_farm(_gid) or _in(BShift.ID):
			return _done("Refused and back on the farm, the host must have them there (%d)." % when)
		_hear([on_farm[0] + 0.5, on_farm[1], on_farm[2], 0.0, 1.0], 1000)
		if not is_equal_approx(_hw.spot(_hw.out[_gid]).x, at.x + 0.5):
			return _done("Their next steps must count (%d)." % when)
	# One the host let in, or refused long ago, isn't put out by a pose.
	_start()
	_hear(on_farm)
	if _hw.is_out_on_farm(_gid):
		return _done("A pose put a guest out who was never refused.")
	_hear(_pose(B, Vector2i(1, 2)))
	_hear(on_farm, WalkersScript.ARRIVAL_MS + 1)
	return _done("" if not _hw.is_out_on_farm(_gid) else "An old refusal still put them out.")


func test_a_guest_the_host_never_lets_in_is_sent_back() -> String:
	_open(true)
	_walk(A, Vector2i(1, 2))
	_tell()
	if _in(A) or _gw._side_unseen_at < 0 or _gw.is_shut_out():
		return _done("Refused, the guest's own screen waits a moment first.")
	_gw._side_unseen_at -= WalkersScript.SILENT_MS + 1
	_tell()
	if not _gw.is_shut_out():
		return _done("The guest's screen must learn that the host refuses it.")
	_leave()
	if _gw.is_shut_out():
		return _done("Out of the room it is over.")
	# One who is let in is never sent back.
	_hw.open_hatch(_gid)
	_walk(BShift.ID, Vector2i(5, 2))
	_gw._side_unseen_at = 0
	_tell()
	return _done("" if _in(BShift.ID) and _gw._side_unseen_at < 0 and not _gw.is_shut_out() else "Let in, but still counted as refused.")


## The trip is in the aquifer and the guest is in its crawl, `on_foot` or from the tractor. The host is on the farm.
func _start_below(on_foot: bool = true, cell: Vector2i = Vector2i(2, 1)) -> bool:
	var farm: Node = _hw.farm
	var hatch: Vector3 = AquiferCrawl.hub_position()
	farm.walkers_node = _hw
	farm.rovers_node = _hw.rovers
	for walkers: Node in [_hw, _gw]:
		if walkers == null:
			continue
		walkers.farm.rover_zone = AquiferDepth.ZONE
		walkers.farm.rover_depth = 0
		walkers.farm.player_places[_gid] = [AquiferDepth.ZONE, 0]
		walkers.farm.player_places[HOST_ID] = [ZonePresence.FARM, 0]
		walkers.farm.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, hatch)
		for table: Dictionary in [walkers.in_area, walkers.in_zone, walkers.out, walkers._by_hatch, walkers._side_passes, walkers._side_left]:
			table.erase(_gid)
		if on_foot:
			walkers._put_in_zone(_gid, AquiferDepth.ZONE, 0, [hatch.x, 0.0, hatch.z, 0.0, 0.0])
	_hear(_pose(AquiferCrawl.ID, Vector2i(2, 1)))
	if cell != Vector2i(2, 1):
		_hear(_pose(AquiferCrawl.ID, cell), 20000)
	return _in(AquiferCrawl.ID)


func test_a_guest_goes_from_the_crawl_to_the_brick_town_and_back_up_the_hatch() -> String:
	_open(true)
	for on_foot: bool in [true, false]:
		if not _start_below(on_foot):
			return _done("The guest did not get into the crawl (on foot: %s)." % on_foot)
		_walk(AquiferCrawl.ID, Hairbreadth.ARCH_LAND)
		_leave()
		_walk(Hairbreadth.ID, Hairbreadth.INSIDE_LAND)
		if not _in(Hairbreadth.ID) or _hw.farm.place_of(_gid) != AquiferDepth.ZONE:
			return _done("The host does not have the guest in the town (on foot: %s)." % on_foot)
		var row: Dictionary = WalkArea.get_area(Hairbreadth.ID).nodes[0 if on_foot else 1]
		_walk(Hairbreadth.ID, row["cell"])
		var had: int = _hw.farm.colony_item_count(Hairbreadth.BRICK)
		var answer: Array = _request(_gw.session, &"walk_mine_node", [Hairbreadth.ID, row["id"]])
		_until(func() -> bool: return not answer.is_empty())
		if answer != [""] or _hw.farm.colony_item_count(Hairbreadth.BRICK) != had + int(row["count"]):
			return _done("The guest could not pick up a brick: %s" % [answer])
		if on_foot:
			# The tortoise that lives there (slice 1055) plays with somebody who never was on the farm.
			var made := MoonMeetings.plan(_hw.farm.world_seed, "brick_tortoise", GameClock.get_day_index(), 0)
			var said: Array = _request(_gw.session, &"meet_moon_animal", ["brick_tortoise", GameClock.get_day_index(), 0, made.answer])
			_until(func() -> bool: return not said.is_empty())
			if said.is_empty() or not str(said[0]).begins_with(made.line) or not _hw.farm.met_today("brick_tortoise", _gid):
				return _done("The tortoise does not know the guest: %s" % [said])
		_walk(Hairbreadth.ID, Hairbreadth.INSIDE_LAND)
		_leave()
		_walk(AquiferCrawl.ID, Hairbreadth.ARCH_LAND)
		if not _in(AquiferCrawl.ID):
			return _done("The arch did not let the guest back into the crawl (on foot: %s)." % on_foot)
		_walk(AquiferCrawl.ID, Vector2i(2, 1))
		_leave()
		if _hw.is_in_area(_gid) or _hw.farm.place_of(_gid) != AquiferDepth.ZONE or _hw.beside_rover(_gid) != on_foot:
			return _done("Up the hatch the guest is in the hub (on foot: %s)." % on_foot)
		if on_foot and _hw.spot(_hw.pose_of(_gid)).distance_to(AquiferCrawl.hub_position()) > 0.1:
			return _done("The guest does not stand at the hatch.")
	return _done("")


func test_a_guest_goes_up_the_brick_tower_once_it_is_finished() -> String:
	_open(true)
	for done: bool in [false, true]:
		if not _start_below(true):
			return _done("The guest did not get into the crawl.")
		for walkers: Node in [_hw, _gw]:
			walkers.farm.walk_areas[Hairbreadth.ID] = {"tower": {"laid": BrickTower.wanted() - (0 if done else 1), "day": 1, "today": 1}}
		_walk(AquiferCrawl.ID, Hairbreadth.ARCH_LAND)
		_leave()
		_walk(Hairbreadth.ID, Hairbreadth.INSIDE_LAND)
		_walk(Hairbreadth.ID, TowerTop.FOOT_LAND)
		_leave()
		_walk(TowerTop.ID, TowerTop.LAND)
		if _in(TowerTop.ID) != done:
			return _done("The guest is in the top room: %s (finished: %s)." % [_in(TowerTop.ID), done])
		if done and _hw.farm.place_of(_gid) != AquiferDepth.ZONE:
			return _done("The host has the guest in the wrong place.")
		_leave()
	_walk(Hairbreadth.ID, TowerTop.FOOT_LAND)
	return _done("" if _in(Hairbreadth.ID) else "The guest could not get back down to the town.")


func test_a_guest_refused_in_the_town_is_in_the_hub_for_everyone() -> String:
	_open(true)
	for on_foot: bool in [true, false]:
		for lost: bool in [true, false]:  # the word that they left the crawl
			var what: String = "(on foot: %s, left lost: %s)" % [on_foot, lost]
			if not _start_below(on_foot):
				return _done("The guest did not get into the crawl %s." % what)
			_gw.in_area[_gid] = {"area": AquiferCrawl.ID, "pose": _pose(AquiferCrawl.ID, Vector2i(2, 1)).slice(0, 5)}
			_gw.note_hatch(_gid, AquiferCrawl.ID)
			_gw.in_zone.erase(_gid)
			if not lost:
				_leave()
			_walk(Hairbreadth.ID, Hairbreadth.INSIDE_LAND)  # nowhere near the arch
			_tell()
			if _in(Hairbreadth.ID) or _in(AquiferCrawl.ID) != lost:
				return _done("The start is wrong %s." % what)
			_gw._side_unseen_at -= WalkersScript.SILENT_MS + 1
			_tell()
			if not _gw.is_shut_out():
				return _done("The guest's screen must learn that the host refuses it %s." % what)
			_leave()
			_gw.back_from_hatch(_gid)  # BasaltTunnels, once the hub is there
			_tell()
			_tell()
			for walkers: Node in [_hw, _gw]:
				if walkers.is_in_area(_gid) or walkers.is_out_on_farm(_gid) or walkers.is_in_zone(_gid, AquiferDepth.ZONE) != on_foot \
						or walkers.farm.place_of(_gid) != AquiferDepth.ZONE:
					return _done("%s does not have the guest in the hub %s." % ["The host" if walkers == _hw else "The guest", what])
	return _done("")


func test_nobody_gets_into_the_brick_town_from_elsewhere() -> String:
	_open()
	var town: Array = _pose(Hairbreadth.ID, Hairbreadth.INSIDE_LAND)
	_hw.farm.player_places[_gid] = [ZonePresence.FARM, 0]
	_hw.open_side_door(_gid, Hairbreadth.GATE, _now)
	_hear(town)
	if _in(Hairbreadth.ID):
		return _done("Straight in from the farm.")
	for how: String in ["farm", "hub", "arch"]:
		if not _start_below(true, Hairbreadth.ARCH_LAND):
			return _done("The guest did not get to the arch.")
		_hear_left(AquiferCrawl.ID)
		if how == "farm":
			_hw.farm.player_places[_gid] = [ZonePresence.FARM, 0]
		elif how == "hub":
			var hatch: Vector3 = AquiferCrawl.hub_position()
			_hear([hatch.x, 0.0, hatch.z, 0.0, 0.0, WalkersScript.zone_tag(AquiferDepth.ZONE, 0)])
		_hear(town)
		if _in(Hairbreadth.ID) != (how == "arch"):
			return _done("In from the %s: %s." % [how, _in(Hairbreadth.ID)])
	return _done("")


## The same for the canyon and its crawl, which has the way into Nearly (slice 1265).
func _start_in_valles(on_foot: bool = true, cell: Vector2i = Vector2i(1, 8)) -> bool:
	var farm: Node = _hw.farm
	var hatch: Vector3 = VallesCrawl.hub_position()
	farm.walkers_node = _hw
	farm.rovers_node = _hw.rovers
	for walkers: Node in [_hw, _gw]:
		if walkers == null:
			continue
		walkers.farm.rover_zone = VallesDepth.ZONE
		walkers.farm.rover_depth = 0
		walkers.farm.player_places[_gid] = [VallesDepth.ZONE, 0]
		walkers.farm.player_places[HOST_ID] = [ZonePresence.FARM, 0]
		walkers.farm.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, hatch)
		for table: Dictionary in [walkers.in_area, walkers.in_zone, walkers.out, walkers._by_hatch, walkers._side_passes, walkers._side_left]:
			table.erase(_gid)
		if on_foot:
			walkers._put_in_zone(_gid, VallesDepth.ZONE, 0, [hatch.x, 0.0, hatch.z, 0.0, 0.0])
	_hear(_pose(VallesCrawl.ID, Vector2i(1, 8)))
	if cell != Vector2i(1, 8):
		_hear(_pose(VallesCrawl.ID, cell), 20000)
	return _in(VallesCrawl.ID)


func test_a_guest_goes_from_the_canyon_crawl_to_nearly_and_back_up_the_hatch() -> String:
	_open(true)
	for on_foot: bool in [true, false]:
		if not _start_in_valles(on_foot):
			return _done("The guest did not get into the crawl (on foot: %s)." % on_foot)
		_walk(VallesCrawl.ID, Nearly.ARCH_LAND)
		_leave()
		_walk(Nearly.ID, Nearly.INSIDE_LAND)
		if not _in(Nearly.ID) or _hw.farm.place_of(_gid) != VallesDepth.ZONE:
			return _done("The host does not have the guest in the village (on foot: %s)." % on_foot)
		_walk(Nearly.ID, Nearly.CELLS.trolley)
		_walk(Nearly.ID, Nearly.INSIDE_LAND)
		_leave()
		_walk(VallesCrawl.ID, Nearly.ARCH_LAND)
		if not _in(VallesCrawl.ID):
			return _done("The arch did not let the guest back into the crawl (on foot: %s)." % on_foot)
		_walk(VallesCrawl.ID, Vector2i(1, 8))
		_leave()
		if _hw.is_in_area(_gid) or _hw.farm.place_of(_gid) != VallesDepth.ZONE or _hw.beside_rover(_gid) != on_foot:
			return _done("Up the hatch the guest is in the hub (on foot: %s)." % on_foot)
		if on_foot and _hw.spot(_hw.pose_of(_gid)).distance_to(VallesCrawl.hub_position()) > 0.1:
			return _done("The guest does not stand at the hatch.")
	return _done("")


func test_nobody_gets_into_nearly_from_elsewhere() -> String:
	_open()
	var town: Array = _pose(Nearly.ID, Nearly.INSIDE_LAND)
	_hw.farm.player_places[_gid] = [ZonePresence.FARM, 0]
	_hw.open_side_door(_gid, Nearly.GATE, _now)
	_hear(town)
	if _in(Nearly.ID):
		return _done("Straight in from the farm.")
	for how: String in ["farm", "hub", "arch"]:
		if not _start_in_valles(true, Nearly.ARCH_LAND):
			return _done("The guest did not get to the arch.")
		_hear_left(VallesCrawl.ID)
		if how == "farm":
			_hw.farm.player_places[_gid] = [ZonePresence.FARM, 0]
		elif how == "hub":
			var hatch: Vector3 = VallesCrawl.hub_position()
			_hear([hatch.x, 0.0, hatch.z, 0.0, 0.0, WalkersScript.zone_tag(VallesDepth.ZONE, 0)])
		_hear(town)
		if _in(Nearly.ID) != (how == "arch"):
			return _done("In from the %s: %s." % [how, _in(Nearly.ID)])
	return _done("")
