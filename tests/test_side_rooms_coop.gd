extends "res://tests/coop_net.gd"
## Slice 601: co-op side-room traversal, simultaneous opposite-direction crossing,
## refusals, packet loss/reordering, late join/drop, door shutting mid-transit/inside.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const PeerSession = preload("res://tests/test_coop_any_peer.gd").FakeSession

const GUEST_ID: String = "player_2"
const ROOM_A: String = "test_coop_side_a"
const ROOM_B: String = "test_coop_side_b"
const DOOR_BSHIFT_A: String = "test_coop_bshift_a"
const DOOR_A_B: String = "test_coop_a_b"
const DOOR_B_FARM: String = "test_coop_b_farm"
const FARM_SPOT := Vector3(14.0, 0.0, -6.0)

var _made: Array[Node] = []
var _door_open: bool = true


func _new_session() -> Node:
	return PeerSession.new()


func _guest(host: Node) -> Node:
	var session: Node = _session()
	session.to = host
	session.id = 100 + _sessions.size()
	session.join("side_rooms")
	_until(func() -> bool: return _got(session, "joined"))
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


func _make_room(id: String) -> WalkArea:
	var area := WalkArea.new()
	area.id = id
	area.title = id.to_upper()
	area.rows = PackedStringArray(["#######", "#.....#", "#.....#", "#.....#", "#######"])
	area.spawn_cell = Vector2i(1, 2)
	area.hatch_cell = Vector2i(1, 2)
	area.no_hatch = true
	return area


func _setup_world() -> void:
	_door_open = true
	WalkArea.register(_make_room(ROOM_A))
	WalkArea.register(_make_room(ROOM_B))
	SideRooms.register({
		"id": DOOR_BSHIFT_A,
		"ends": [
			{ "area": BShift.ID, "cell": Vector2i(5, 2), "land": Vector2i(5, 2), "text": "Into A" },
			{ "area": ROOM_A, "cell": Vector2i(1, 2), "land": Vector2i(1, 2), "text": "Back to B Shift" },
		],
		"open": func(_farm: Node) -> bool: return _door_open,
	})
	SideRooms.register({
		"id": DOOR_A_B,
		"ends": [
			{ "area": ROOM_A, "cell": Vector2i(5, 2), "land": Vector2i(4, 2), "text": "Into B" },
			{ "area": ROOM_B, "cell": Vector2i(1, 2), "land": Vector2i(2, 2), "text": "Back to A" },
		],
	})
	SideRooms.register({
		"id": DOOR_B_FARM,
		"ends": [
			{ "area": ROOM_B, "cell": Vector2i(5, 2), "land": Vector2i(5, 2), "text": "To farm" },
			{ "area": "", "spot": func(_farm: Node) -> Vector3: return FARM_SPOT, "text": "Into B" },
		],
	})


func _teardown(problem: String) -> String:
	SideRooms.unregister(DOOR_BSHIFT_A)
	SideRooms.unregister(DOOR_A_B)
	SideRooms.unregister(DOOR_B_FARM)
	WalkArea._registry.erase(ROOM_A)
	WalkArea._registry.erase(ROOM_B)
	for node: Node in _made:
		node.free()
	_made.clear()
	CoopWalkers.forget()
	return _finish(problem)


func _put_guest_in_bshift(host_w: Node, now: int) -> void:
	host_w.farm.sticks_state["step"] = 2
	host_w.open_hatch(GUEST_ID)
	var bshift: WalkArea = WalkArea.get_area(BShift.ID)
	var at: Vector3 = bshift.cell_to_world(Vector2i(5, 2))
	host_w.area_walked(GUEST_ID, [at.x, at.y, at.z, 0.0, 0.0, BShift.ID], now)


func test_guest_over_the_wire_through_rooms_and_back_to_farm() -> String:
	_setup_world()
	var host: Node = _host()
	var host_w: Node = _walkers(host)
	var guest: Node = _guest(host)
	var guest_w: Node = _walkers(guest)
	var now: int = Time.get_ticks_msec()
	_put_guest_in_bshift(host_w, now)
	if not host_w.is_in_area(GUEST_ID, BShift.ID):
		return _teardown("Guest must start in B Shift.")

	# BShift -> Room A
	guest_w.enter_area(GUEST_ID, BShift.ID, [0.0, 0.0, 0.0, 0.0, 0.0])
	guest_w.leave_area(GUEST_ID)
	host.poll()
	var land_a: Vector3 = WalkArea.get_area(ROOM_A).cell_to_world(Vector2i(1, 2))
	guest_w.area_moved(ROOM_A, land_a, 0.0, 0.0, now + 100)
	host.poll()
	if not host_w.is_in_area(GUEST_ID, ROOM_A):
		return _teardown("Guest must enter Room A via side door.")

	# Back into B Shift without _hatch_pass
	guest_w.leave_area(GUEST_ID)
	host.poll()
	var land_bshift: Vector3 = WalkArea.get_area(BShift.ID).cell_to_world(Vector2i(5, 2))
	guest_w.area_moved(BShift.ID, land_bshift, 0.0, 0.0, now + 200)
	host.poll()
	if not host_w.is_in_area(GUEST_ID, BShift.ID):
		return _teardown("Guest must return to B Shift without _hatch_pass.")

	# BShift -> A -> B -> Farm
	guest_w.leave_area(GUEST_ID)
	host.poll()
	guest_w.area_moved(ROOM_A, land_a, 0.0, 0.0, now + 300)
	host.poll()
	host_w._area_at[GUEST_ID] -= 10000
	var door_ab: Vector3 = WalkArea.get_area(ROOM_A).cell_to_world(Vector2i(5, 2))
	guest_w.area_moved(ROOM_A, door_ab, 0.0, 2.0, now + 400)
	host.poll()
	guest_w.leave_area(GUEST_ID)
	host.poll()
	var land_b: Vector3 = WalkArea.get_area(ROOM_B).cell_to_world(Vector2i(2, 2))
	guest_w.area_moved(ROOM_B, land_b, 0.0, 0.0, now + 500)
	host.poll()
	if not host_w.is_in_area(GUEST_ID, ROOM_B):
		return _teardown("Guest must enter Room B.")
	host_w._area_at[GUEST_ID] -= 10000
	var door_bf: Vector3 = WalkArea.get_area(ROOM_B).cell_to_world(Vector2i(5, 2))
	guest_w.area_moved(ROOM_B, door_bf, 0.0, 2.0, now + 600)
	host.poll()
	guest_w.leave_area(GUEST_ID)
	host.poll()
	if host_w.is_in_area(GUEST_ID) or not host_w.is_out_on_farm(GUEST_ID) or host_w.spot(host_w.out[GUEST_ID]) != FARM_SPOT:
		return _teardown("Guest leaving by farm door must stand on host at FARM_SPOT.")
	return _teardown("")


func test_host_and_guest_cross_same_door_in_opposite_directions() -> String:
	_setup_world()
	var host: Node = _host()
	var host_w: Node = _walkers(host)
	var guest: Node = _guest(host)
	var guest_w: Node = _walkers(guest)
	var now: int = Time.get_ticks_msec()
	_put_guest_in_bshift(host_w, now)
	var door_in_a: Vector3 = WalkArea.get_area(ROOM_A).cell_to_world(Vector2i(1, 2))
	host_w.enter_area(host_w.farm.local_player_id, ROOM_A, [door_in_a.x, door_in_a.y, door_in_a.z, 0.0, 0.0])

	# Both leave at the same moment and enter the opposite rooms.
	host_w.leave_area(host_w.farm.local_player_id, now + 50)
	var land_bshift: Vector3 = WalkArea.get_area(BShift.ID).cell_to_world(Vector2i(5, 2))
	host_w.area_moved(BShift.ID, land_bshift, 0.0, 0.0, now + 100)
	guest_w.enter_area(GUEST_ID, BShift.ID, [0.0, 0.0, 0.0, 0.0, 0.0])
	guest_w.leave_area(GUEST_ID)
	host.poll()
	guest_w.area_moved(ROOM_A, door_in_a, 0.0, 0.0, now + 100)
	host.poll()
	host_w.tick(now + 2000)
	if not _until(func() -> bool: return guest_w.is_in_area(host_w.farm.local_player_id, BShift.ID)):
		return _teardown("Guest did not see host in B Shift.")
	if not host_w.is_in_area(GUEST_ID, ROOM_A) or host_w.is_in_area(host_w.farm.local_player_id, ROOM_A):
		return _teardown("Host/guest room mismatch after crossing.")
	if guest_w.area_poses(ROOM_A).has(host_w.farm.local_player_id):
		return _teardown("Guest still sees host in Room A.")
	return _teardown("")


func test_refusals_each_by_itself() -> String:
	_setup_world()
	var host: Node = _host()
	var host_w: Node = _walkers(host)
	var now: int = Time.get_ticks_msec()
	var land_a: Vector3 = WalkArea.get_area(ROOM_A).cell_to_world(Vector2i(1, 2))
	var far_a: Vector3 = WalkArea.get_area(ROOM_A).cell_to_world(Vector2i(5, 2))

	# 1. Room whose door was never used.
	host_w.area_walked(GUEST_ID, [land_a.x, land_a.y, land_a.z, 0.0, 0.0, ROOM_A], now)
	if host_w.is_in_area(GUEST_ID):
		return _teardown("Refusal 1: entered without using door.")

	# 2. Right door, wrong landing cell.
	_put_guest_in_bshift(host_w, now)
	host_w.area_walked(GUEST_ID, [0.0, 0.0, 0.0, 0.0, 0.0, ""], now + 10)
	host_w.area_walked(GUEST_ID, [far_a.x, far_a.y, far_a.z, 0.0, 0.0, ROOM_A], now + 20)
	if host_w.is_in_area(GUEST_ID):
		return _teardown("Refusal 2: entered at wrong cell.")

	# 3. Pass older than ARRIVAL_MS.
	_put_guest_in_bshift(host_w, now + 30)
	host_w.area_walked(GUEST_ID, [0.0, 0.0, 0.0, 0.0, 0.0, ""], now + 40)
	host_w.area_walked(GUEST_ID, [land_a.x, land_a.y, land_a.z, 0.0, 0.0, ROOM_A], now + 40 + WalkersScript.ARRIVAL_MS + 1)
	if host_w.is_in_area(GUEST_ID):
		return _teardown("Refusal 3: expired pass accepted.")

	# 4. Last seen far from door.
	_put_guest_in_bshift(host_w, now + 50)
	var far_bshift: Vector3 = WalkArea.get_area(BShift.ID).cell_to_world(Vector2i(1, 1))
	host_w.enter_area(GUEST_ID, BShift.ID, [far_bshift.x, far_bshift.y, far_bshift.z, 0.0, 0.0])
	host_w.area_walked(GUEST_ID, [0.0, 0.0, 0.0, 0.0, 0.0, ""], now + 60)
	host_w.area_walked(GUEST_ID, [land_a.x, land_a.y, land_a.z, 0.0, 0.0, ROOM_A], now + 70)
	if host_w.is_in_area(GUEST_ID):
		return _teardown("Refusal 4: entered when last seen far from door.")

	# 5. Second entry on a used pass.
	_put_guest_in_bshift(host_w, now + 80)
	host_w.area_walked(GUEST_ID, [0.0, 0.0, 0.0, 0.0, 0.0, ""], now + 90)
	host_w.area_walked(GUEST_ID, [land_a.x, land_a.y, land_a.z, 0.0, 0.0, ROOM_A], now + 100)
	host_w.in_area.erase(GUEST_ID)
	host_w.area_walked(GUEST_ID, [land_a.x, land_a.y, land_a.z, 0.0, 0.0, ROOM_A], now + 110)
	if host_w.is_in_area(GUEST_ID):
		return _teardown("Refusal 5: used pass worked twice.")

	# 6. Player on another place than the farm.
	_put_guest_in_bshift(host_w, now + 120)
	host_w.area_walked(GUEST_ID, [0.0, 0.0, 0.0, 0.0, 0.0, ""], now + 130)
	host_w.farm.player_places[GUEST_ID] = [ZoneDepth.ZONE, 1]
	host_w.area_walked(GUEST_ID, [land_a.x, land_a.y, land_a.z, 0.0, 0.0, ROOM_A], now + 140)
	if host_w.is_in_area(GUEST_ID):
		return _teardown("Refusal 6: entered while not on farm.")
	host_w.farm.player_places[GUEST_ID] = [ZonePresence.FARM, 0]

	# 7. Shut door.
	_door_open = false
	_put_guest_in_bshift(host_w, now + 150)
	host_w.area_walked(GUEST_ID, [0.0, 0.0, 0.0, 0.0, 0.0, ""], now + 160)
	host_w.area_walked(GUEST_ID, [land_a.x, land_a.y, land_a.z, 0.0, 0.0, ROOM_A], now + 170)
	if host_w.is_in_area(GUEST_ID):
		return _teardown("Refusal 7: entered through shut door.")
	return _teardown("")


func test_lost_and_reordered_messages() -> String:
	_setup_world()
	var host: Node = _host()
	var host_w: Node = _walkers(host)
	var now: int = Time.get_ticks_msec()
	var land_a: Vector3 = WalkArea.get_area(ROOM_A).cell_to_world(Vector2i(1, 2))

	# 1. "left" word lost.
	_put_guest_in_bshift(host_w, now)
	host_w.area_walked(GUEST_ID, [land_a.x, land_a.y, land_a.z, 0.0, 0.0, ROOM_A], now + 50)
	if not host_w.is_in_area(GUEST_ID, ROOM_A):
		return _teardown("Lost left word must still enter Room A.")

	# 2. First word from new room lost (second word within AREA_ENTRY_M).
	host_w.in_area.erase(GUEST_ID)
	_put_guest_in_bshift(host_w, now + 100)
	host_w.area_walked(GUEST_ID, [0.0, 0.0, 0.0, 0.0, 0.0, ""], now + 110)
	var near_land_a: Vector3 = land_a + Vector3(1.0, 0.0, 0.0)
	host_w.area_walked(GUEST_ID, [near_land_a.x, near_land_a.y, near_land_a.z, 0.0, 0.0, ROOM_A], now + 150)
	if not host_w.is_in_area(GUEST_ID, ROOM_A):
		return _teardown("Lost first word must still enter Room A on second pose.")

	# 3. Wrong order: new room word arrives before delayed "" word.
	host_w.in_area.erase(GUEST_ID)
	_put_guest_in_bshift(host_w, now + 200)
	host_w.area_walked(GUEST_ID, [land_a.x, land_a.y, land_a.z, 0.0, 0.0, ROOM_A], now + 210)
	host_w.area_walked(GUEST_ID, [0.0, 0.0, 0.0, 0.0, 0.0, ""], now + 240)
	if not host_w.is_in_area(GUEST_ID, ROOM_A):
		return _teardown("Out-of-order left word must not kick guest out of Room A.")
	return _teardown("")


func test_late_join_and_dropout_cleanup() -> String:
	_setup_world()
	var host: Node = _host()
	var host_w: Node = _walkers(host)
	var now: int = Time.get_ticks_msec()
	var land_a: Vector3 = WalkArea.get_area(ROOM_A).cell_to_world(Vector2i(1, 2))
	host_w.area_moved(ROOM_A, land_a, 0.0, 0.0, now)

	var guest: Node = _guest(host)
	var guest_w: Node = _walkers(guest)
	host_w.tick(now + 2000)
	if not _until(func() -> bool: return guest_w.is_in_area(host_w.farm.local_player_id, ROOM_A)):
		return _teardown("Late-joining friend must see host inside Room A.")

	# Guest gets a pass halfway, then drops out: no pass remains on rejoin.
	_put_guest_in_bshift(host_w, now + 2100)
	host_w.area_walked(GUEST_ID, [0.0, 0.0, 0.0, 0.0, 0.0, ""], now + 2110)
	host_w._on_player_left(GUEST_ID)
	host_w.area_walked(GUEST_ID, [land_a.x, land_a.y, land_a.z, 0.0, 0.0, ROOM_A], now + 2120)
	if host_w.is_in_area(GUEST_ID):
		return _teardown("Dropped guest must not keep a side-room pass.")
	return _teardown("")


func test_door_shuts_mid_transit_and_while_inside() -> String:
	_setup_world()
	var host: Node = _host()
	var host_w: Node = _walkers(host)
	var now: int = Time.get_ticks_msec()
	var land_a: Vector3 = WalkArea.get_area(ROOM_A).cell_to_world(Vector2i(1, 2))
	var land_bshift: Vector3 = WalkArea.get_area(BShift.ID).cell_to_world(Vector2i(5, 2))

	_put_guest_in_bshift(host_w, now)
	host_w.area_walked(GUEST_ID, [0.0, 0.0, 0.0, 0.0, 0.0, ""], now + 10)
	_door_open = false  # shuts while guest is on the way through
	host_w.area_walked(GUEST_ID, [land_a.x, land_a.y, land_a.z, 0.0, 0.0, ROOM_A], now + 20)
	if not host_w.is_in_area(GUEST_ID, ROOM_A):
		return _teardown("Guest must still arrive when door shuts mid-transit.")

	# Door is still shut while guest is inside Room A: they still get out to B Shift.
	host_w.area_walked(GUEST_ID, [0.0, 0.0, 0.0, 0.0, 0.0, ""], now + 30)
	host_w.area_walked(GUEST_ID, [land_bshift.x, land_bshift.y, land_bshift.z, 0.0, 0.0, BShift.ID], now + 40)
	if not host_w.is_in_area(GUEST_ID, BShift.ID):
		return _teardown("Guest must still get out when door is shut.")
	return _teardown("")
