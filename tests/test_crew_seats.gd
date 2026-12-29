extends "res://tests/coop_net.gd"
## Slice 11: crew seats — passenger seats on every farm rover (Ryan, 2026-11-28).

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const KEY_A: String = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const KEY_B: String = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const KEY_C: String = "cccccccccccccccccccccccccccccccc"

var _made: Array[Node] = []


func _end(problem: String) -> String:
	for node: Node in _made:
		if is_instance_valid(node):
			node.free()
	_made.clear()
	CoopWalkers.forget()
	return _finish(problem)


func _setup_walkers(session: Node) -> Array:
	var gs: Node = session.commands.state
	gs.ensure_player_rover("player_1")
	var rovers: Node = RoversScript.new()
	rovers.start(session, gs)
	var walkers: Node = WalkersScript.new()
	walkers.start(session, gs, rovers)
	rovers.walkers = walkers
	gs.rovers_node = rovers
	gs.walkers_node = walkers
	session.commands.walkers = walkers
	session.commands.rovers = rovers
	_made.append_array([walkers, rovers])
	return [gs, rovers, walkers]


## [host, guest, host_gs, host_rovers, host_walkers, guest_gs, guest_rovers, guest_walkers].
func _pair() -> Array:
	var host: Node = _host()
	var h: Array = _setup_walkers(host)
	var guest: Node = _guest(host)
	var host_gs: Node = h[0]
	var guest_gs: Node = guest.commands.state
	guest_gs.rover_owners = host_gs.rover_owners.duplicate(true)
	guest_gs.rover_transforms = host_gs.rover_transforms.duplicate(true)
	var g: Array = _setup_walkers(guest)
	return [host, guest, h[0], h[1], h[2], g[0], g[1], g[2]]


func test_guest_on_foot_near_hosts_rover_can_ride_and_syncs() -> String:
	var all: Array = _pair()
	var host: Node = all[0]
	var guest: Node = all[1]
	var host_gs: Node = all[2]
	var host_walkers: Node = all[4]
	var guest_walkers: Node = all[7]

	var host_origin: Vector3 = host_gs.parked_rover_transform(host_gs.ROVER).origin
	var guest_origin: Vector3 = host_gs.parked_rover_transform(host_gs.rover_for("player_2")).origin
	# Guest steps out beside their own rover, walks right up to host's rover.
	if host_walkers.get_out("player_2", guest_origin.x + 1.5, guest_origin.z) != "":
		return _end("Setup: guest must get out beside their own rover.")
	host_walkers.out["player_2"] = [host_origin.x + 2.0, host_origin.y, host_origin.z, 0.0, 0.0]

	# Guest asks host via FarmCommands over ENet to ride rover_1.
	var got: Array = _request(guest, &"ride_rover", [host_gs.ROVER])
	if not _until(func() -> bool: return not got.is_empty()):
		return _end("Host did not answer ride_rover.")
	if got != [""]:
		return _end("Guest on foot near host's rover must be allowed to ride, got %s" % [got])
	if not host_walkers.is_riding("player_2") or host_walkers.riding_rover("player_2") != host_gs.ROVER:
		return _end("Host must record player_2 riding rover_1.")
	if host_walkers.is_out("player_2"):
		return _end("A riding passenger must no longer be in CoopWalkers.out.")
	if host_walkers.free_seats(host_gs.ROVER) != WalkersScript.CREW_SEATS - 1:
		return _end("Free seats must drop by 1 after boarding.")
	# Passenger's world position follows the rover with the seat offset.
	var moved := Transform3D(Basis.IDENTITY, Vector3(12.0, 0.05, -4.0))
	host_gs.park_rover(host_gs.ROVER, moved)
	var pos: Variant = host_walkers.rider_world_pos("player_2")
	if not pos is Vector3 or not (pos as Vector3).is_equal_approx(moved * host_walkers.seat_offset(0)):
		return _end("Passenger pose must follow the rover with seat offset, got %s" % [pos])
	var standing: Variant = host_gs.standing_at("player_2")
	if not standing is Vector3 or not (standing as Vector3).is_equal_approx(moved.origin):
		return _end("GameState.standing_at must follow the rover being ridden, got %s" % [standing])
	# Host broadcast reaches guest via CREW message.
	host_walkers.tick(Time.get_ticks_msec())
	if not _until(func() -> bool: return guest_walkers.is_riding("player_2") and guest_walkers.riding_rover("player_2") == host_gs.ROVER):
		return _end("Guest must receive the crew map showing player_2 riding rover_1.")
	# Sanity: host still owns rover_1.
	if host.players.size() != 2:
		return _end("Both players must stay connected.")
	return _end("")


func test_ride_refusals_distance_away_full_not_on_foot_own_rover() -> String:
	var all: Array = _pair()
	var host_gs: Node = all[2]
	var host_walkers: Node = all[4]
	var host_origin: Vector3 = host_gs.parked_rover_transform(host_gs.ROVER).origin

	# 1. Not on foot -> refused.
	if host_walkers.ride("player_2", host_gs.ROVER) == "":
		return _end("Must refuse riding when not on foot.")

	# Put player_2 on foot far from rover_1 -> refused.
	host_walkers.stand("player_2", host_origin + Vector3(20.0, 0.0, 0.0))
	if host_walkers.ride("player_2", host_gs.ROVER) == "":
		return _end("Must refuse riding when not within reach of the rover.")

	# 2. Own rover -> refused (that is get in).
	var p2_rover: String = host_gs.rover_for("player_2")
	var p2_origin: Vector3 = host_gs.parked_rover_transform(p2_rover).origin
	host_walkers.stand("player_2", p2_origin + Vector3(1.5, 0.0, 0.0))
	if host_walkers.ride("player_2", p2_rover) == "":
		return _end("Must refuse riding your own rover (that is get in).")

	# 3. Rover is away -> refused.
	host_walkers.stand("player_2", host_origin + Vector3(1.5, 0.0, 0.0))
	host_gs.rover_in_tunnels = true
	if host_walkers.ride("player_2", host_gs.ROVER) == "":
		return _end("Must refuse riding when the rover is away.")
	host_gs.rover_in_tunnels = false

	# 4. Tunnel rover -> refused.
	if host_walkers.ride("player_2", host_gs.TUNNEL_ROVER) == "":
		return _end("Must refuse riding TUNNEL_ROVER.")

	# 5. Seats full (CREW_SEATS = 3) -> 4th passenger refused.
	for i: int in WalkersScript.CREW_SEATS:
		var pid: String = "rider_%d" % i
		host_walkers.stand(pid, host_origin + Vector3(1.5, 0.0, 0.0))
		var err: String = host_walkers.ride(pid, host_gs.ROVER)
		if err != "":
			return _end("Seat %d of %d should be free, got '%s'." % [i + 1, WalkersScript.CREW_SEATS, err])
	var full_err: String = host_walkers.ride("player_2", host_gs.ROVER)
	if full_err == "":
		return _end("Must refuse riding when all %d seats are full." % WalkersScript.CREW_SEATS)
	if not "seat" in full_err.to_lower():
		return _end("Full seat refusal should mention seat, got '%s'." % full_err)

	# 6. Already riding -> refused.
	if host_walkers.ride("rider_0", p2_rover) == "":
		return _end("Must refuse boarding another rover while already riding.")
	return _end("")


func test_passenger_cannot_drive_or_run_rover_farm_commands() -> String:
	var all: Array = _pair()
	var host: Node = all[0]
	var guest: Node = all[1]
	var host_gs: Node = all[2]
	var host_rovers: Node = all[3]
	var host_walkers: Node = all[4]
	var guest_rovers: Node = all[6]
	var guest_walkers: Node = all[7]

	var host_origin: Vector3 = host_gs.parked_rover_transform(host_gs.ROVER).origin
	host_walkers.stand("player_2", host_origin + Vector3(1.5, 0.0, 0.0))
	if host_walkers.ride("player_2", host_gs.ROVER) != "":
		return _end("Setup: player_2 must board rover_1.")
	guest_walkers.went_riding(host_gs.ROVER)

	# Local moves_here refuses both rover_1 and player_2's own rover while riding.
	var p2_rover: String = host_gs.rover_for("player_2")
	if guest_rovers.moves_here(host_gs.ROVER, true):
		return _end("Passenger must not drive the host's rover locally.")
	if guest_rovers.moves_here(p2_rover, true):
		return _end("Passenger must not drive their own parked rover while riding.")

	# Host-side _on_driven refuses both rover_1 and player_2's own rover while riding.
	var before_host: Transform3D = host_gs.rover_transforms[host_gs.ROVER]
	var before_guest: Transform3D = host_gs.rover_transforms[p2_rover]
	var forge_host: Array = [before_host.origin.x + 2.0, before_host.origin.y, before_host.origin.z, 0.0, 2.0, true]
	var forge_guest: Array = [before_guest.origin.x + 2.0, before_guest.origin.y, before_guest.origin.z, 0.0, 2.0, true]
	host_rovers._on_driven("player_2", host_gs.ROVER, forge_host, 2000)
	host_rovers._on_driven("player_2", p2_rover, forge_guest, 2050)
	if host_rovers.driver(host_gs.ROVER) == "player_2" or host_gs.rover_transforms[host_gs.ROVER] != before_host:
		return _end("Host must refuse DRIVE from a passenger on the ridden rover.")
	if host_rovers.driver(p2_rover) == "player_2" or host_gs.rover_transforms[p2_rover] != before_guest:
		return _end("Host must refuse DRIVE from a passenger on their own parked rover.")

	# Rover farm commands are refused while riding.
	var refused: Variant = host.commands.execute("player_2", &"accept_job", [0, "gone"])
	if refused != WalkersScript.RIDING_REFUSAL:
		return _end("Rover farm command while riding must return RIDING_REFUSAL, got %s" % [refused])
	# get_out / get_in are also refused while riding.
	if host_walkers.get_out("player_2", before_guest.origin.x + 1.5, before_guest.origin.z) == "":
		return _end("get_out must be refused while riding.")
	if host_walkers.get_in("player_2") == "":
		return _end("get_in must be refused while riding.")
	# Ensure guest session stayed intact.
	if not guest.is_guest():
		return _end("Guest connection should stay up.")
	return _end("")


func test_hop_off_only_when_stopped_and_puts_passenger_on_foot_near_rover() -> String:
	var all: Array = _pair()
	var guest: Node = all[1]
	var host_gs: Node = all[2]
	var host_rovers: Node = all[3]
	var host_walkers: Node = all[4]
	var host_origin: Vector3 = host_gs.parked_rover_transform(host_gs.ROVER).origin

	# Hop off while not riding -> refused.
	if host_walkers.hop_off("player_2", host_origin.x + 2.0, host_origin.z) == "":
		return _end("Hop off must refuse when not riding.")

	host_walkers.stand("player_2", host_origin + Vector3(1.5, 0.0, 0.0))
	if host_walkers.ride("player_2", host_gs.ROVER) != "":
		return _end("Setup: player_2 must board rover_1.")

	# While rover_1 is moving (>= STOPPED_MPS), hop off is refused.
	host_rovers.moves_here(host_gs.ROVER, true, 3000)
	host_rovers.moved(host_gs.ROVER, Transform3D(Basis.IDENTITY, host_origin), 2.5, true, 3000)
	if host_walkers.hop_off("player_2", host_origin.x + 2.0, host_origin.z, 3010) == "":
		return _end("Hop off must be refused while the rover is moving.")
	if not host_walkers.is_riding("player_2"):
		return _end("Refused hop off must keep player_2 riding.")

	# Stop the rover.
	host_rovers.moved(host_gs.ROVER, Transform3D(Basis.IDENTITY, host_origin), 0.0, true, 3100)

	# Invalid landing spots (far away, NAN, off map, deep water) are refused.
	if host_walkers.hop_off("player_2", host_origin.x + 20.0, host_origin.z, 3110) == "":
		return _end("Hop off far from the rover must be refused.")
	if host_walkers.hop_off("player_2", NAN, host_origin.z, 3110) == "":
		return _end("Hop off at NAN must be refused.")
	if host_walkers.hop_off("player_2", Terrain.HALF_M + 5.0, 0.0, 3110) == "":
		return _end("Hop off off-land must be refused.")

	# Valid hop off beside the stopped rover via FarmCommands over ENet.
	var drop_x: float = host_origin.x + 2.0
	var drop_z: float = host_origin.z
	var got: Array = _request(guest, &"hop_off_rover", [drop_x, drop_z])
	if not _until(func() -> bool: return not got.is_empty()):
		return _end("Host did not answer hop_off_rover.")
	if got != [""]:
		return _end("Hop off beside stopped rover must succeed, got %s" % [got])
	if host_walkers.is_riding("player_2"):
		return _end("Hopped-off passenger must no longer be in riding.")
	if not host_walkers.is_out("player_2"):
		return _end("Hopped-off passenger must be on foot in CoopWalkers.out.")
	var stood: Vector3 = host_walkers.spot(host_walkers.out["player_2"])
	if Vector2(stood.x, stood.z).distance_to(Vector2(drop_x, drop_z)) > 0.01:
		return _end("Hopped-off passenger must stand at requested side spot, got %s" % stood)
	return _end("")


func test_a_tractor_trip_leaves_a_cart_and_walker_on_the_farm() -> String:
	var all := _pair()
	var farm: Node = all[2]
	var walkers: Node = all[4]
	var guest: Node = all[7]
	var third := _guest(all[0])
	var rider: String = third.commands.state.local_player_id
	var fourth := _guest(all[0])
	var at := Vector3(15, 0, -8)
	var cart := "cart_player_2"
	farm.carts["player_2"] = {"at": Transform3D(Basis.IDENTITY, at), "used": 0.0}
	walkers.stand("player_2", at + Vector3.LEFT)
	walkers.stand(rider, at + Vector3.RIGHT)
	if walkers.drive_cart("player_2", cart, true) != "" or walkers.ride(rider, cart) != "":
		return _end("Could not seat both friends in the cart.")
	walkers.stand(fourth.commands.state.local_player_id, at + Vector3.BACK * 6)
	var before: Dictionary = walkers.out.duplicate(true)
	guest.farm.carts = farm.carts.duplicate(true)
	guest.out = before.duplicate(true)
	guest.driving["player_2"] = true
	guest.riding[rider] = cart
	farm.park_rover(farm.ROVER, Transform3D(Basis.IDENTITY, farm.AQUIFER_PAD))
	if farm.move_rover_aquifer(true, "player_1") != "":
		return _end("Could not drive into the aquifer.")
	for away: bool in [true, false]:
		if not away:
			farm.bring_rover_home()
		guest.farm.rover_zone = farm.rover_zone
		guest.farm.rover_lent = farm.rover_lent
		guest.farm.rover_place_changed.emit()
		for screen: Node in [walkers, guest]:
			if screen.out != before or not screen.driving.has("player_2") or screen.riding_rover(rider) != cart:
				return _end("A tractor crossing disturbed the cart or the walker.")
	return _end("")


func test_guest_leaves_the_departing_tractor_before_the_host_sends_the_drop() -> String:
	var all := _pair()
	var guest: Node = all[7]
	var farm: Node = guest.farm
	var third := _guest(all[0])
	var walker: String = third.commands.state.local_player_id
	guest.stand(walker, Vector3(15, 0, -8))
	guest.went_riding(farm.ROVER)
	guest._on_crew_told({"player_2": farm.ROVER}, {})
	if not guest.is_riding("player_2") or not guest._told_riding_own:
		return _end("The guest should have a confirmed seat on the tractor.")
	farm.rover_zone = farm.TUNNELS_ZONE
	farm.rover_lent = true
	farm.rover_place_changed.emit()
	if guest.is_riding("player_2") or guest.is_out("player_2") or not guest.out.has(walker):
		return _end("The guest should leave the seat and wait for the host's drop without moving the walker.")
	if guest._told_riding_own or guest._own_crew_changed_at != -WalkersScript.GRACE_MS:
		return _end("The departing tractor left the guest's seat change pending.")
	return _end("")


func test_rover_leaving_farm_drops_passengers_on_foot() -> String:
	# 1. Zone trip (move_rover into tunnels): passenger on rover_1 is dropped on foot beside it.
	var all: Array = _pair()
	var host: Node = all[0]
	var host_gs: Node = all[2]
	var host_walkers: Node = all[4]
	host_gs.park_rover(host_gs.ROVER, Transform3D(Basis.IDENTITY, host_gs.TUNNEL_PAD))
	host_walkers.stand("player_2", host_gs.TUNNEL_PAD + Vector3(1.5, 0.0, 0.0))
	if host_walkers.ride("player_2", host_gs.ROVER) != "":
		return _end("Setup: player_2 must board rover_1 at tunnel pad.")
	var move_err: String = host_gs.move_rover(true, "player_1")
	if move_err != "":
		return _end("Setup: move_rover(true) failed: '%s'." % move_err)
	if host_walkers.is_riding("player_2") or not host_walkers.is_out("player_2"):
		return _end("Zone trip must drop rover_1's passenger on foot.")
	var dropped_at: Vector3 = host_walkers.spot(host_walkers.out["player_2"])
	if dropped_at.distance_to(host_gs.TUNNEL_PAD) > WalkersScript.REACH_M:
		return _end("Dropped passenger must be near where rover_1 left, got %s" % dropped_at)
	host_gs.bring_rover_home()

	# 2. Shuttle flight: owner flies without passenger -> passenger dropped on foot beside owner's rover.
	var host_pos := Vector3(Shuttle.TERMINAL_AT.x, 0.05, Shuttle.TERMINAL_AT.y)
	host_gs.park_rover(host_gs.ROVER, Transform3D(Basis.IDENTITY, host_pos))
	host_walkers.stand("player_2", host_pos + Vector3(1.5, 0.0, 0.0))
	if host_walkers.ride("player_2", host_gs.ROVER) != "":
		return _end("Setup: player_2 must board rover_1 before shuttle.")
	host_gs._fly_party(["player_1"] as Array[String], "phobos", GameClock.elapsed_days + 0.5, false)
	if host_walkers.is_riding("player_2") or not host_walkers.is_out("player_2"):
		return _end("Shuttle flight by owner must drop remaining passenger on foot.")
	host_gs.shuttle_trips.clear()

	# 3. Day end (_on_day_started): passenger dropped on foot beside the rover.
	host_walkers.stand("player_2", host_pos + Vector3(1.5, 0.0, 0.0))
	if host_walkers.ride("player_2", host_gs.ROVER) != "":
		return _end("Setup: player_2 must board rover_1 before day end.")
	host_gs._on_day_started(2)
	if host_walkers.is_riding("player_2") or not host_walkers.is_out("player_2"):
		return _end("Day end must drop riding passengers on foot.")

	# 4. 02:00 recall (_tick_recall during closed hours): passenger dropped on foot.
	var saved_elapsed: float = GameClock.elapsed_days
	host_walkers.stand("player_2", host_pos + Vector3(1.5, 0.0, 0.0))
	if host_walkers.ride("player_2", host_gs.ROVER) != "":
		return _end("Setup: player_2 must board rover_1 before 02:00 recall.")
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 2.5)
	host_gs._tick_recall()
	GameClock.elapsed_days = saved_elapsed
	if host_walkers.is_riding("player_2") or not host_walkers.is_out("player_2"):
		return _end("02:00 recall must drop riding passengers on foot.")

	# 5. Owner leaves the session: host riding guest's rover is dropped on foot when guest leaves.
	var p2_rover: String = host_gs.rover_for("player_2")
	var p2_origin: Vector3 = host_gs.parked_rover_transform(p2_rover).origin
	host_walkers.stand("player_1", p2_origin + Vector3(1.5, 0.0, 0.0))
	if host_walkers.ride("player_1", p2_rover) != "":
		return _end("Setup: host must board guest's rover.")
	host.player_left.emit("player_2")
	if host_walkers.is_riding("player_1") or not host_walkers.is_out("player_1"):
		return _end("Owner leaving session must drop passengers of their rover on foot.")
	return _end("")


func test_only_the_borrowers_disconnect_ends_the_ride() -> String:
	var all := _pair()
	var host: Node = all[0]
	var walkers: Node = all[4]
	var driver: String = _guest(host).commands.state.local_player_id
	var loan: String = walkers.farm.rover_for("player_2")
	walkers.borrowed[driver] = loan
	walkers.riding["player_1"] = loan
	host.players.erase("player_2")
	host.player_left.emit("player_2")
	walkers.tick(Time.get_ticks_msec())
	if walkers.riding_rover("player_1") != loan or walkers.driver_of(loan) != driver:
		return _end("The owner left while a friend was driving. The ride should continue.")
	host.players.erase(driver)
	host.player_left.emit(driver)
	if walkers.is_riding("player_1"):
		return _end("The borrower leaving should end the ride before the next tick.")
	walkers.tick(Time.get_ticks_msec())
	if walkers.is_riding("player_1") or not walkers.is_out_on_farm("player_1") or walkers.borrowed.has(driver):
		return _end("The borrower left. The rider should be on foot and the loan over.")
	return _end("")


func test_a_driver_disconnect_drops_the_passenger_clear_of_a_wall() -> String:
	return _drop_beside(Vector3(31, 0, 31), "wall")


func test_a_driver_disconnect_drops_the_passenger_clear_of_brams_front_post() -> String:
	# FrontL in the rotated bay frame is at (17.2, 0.1). Approach along the bay.
	return _drop_beside(Vector3(17.2, 0, 0.1), "post")


func test_off_farm_drops_avoid_buildings_and_parked_vehicles() -> String:
	for obstacle: String in ["fence", "cart", "rover"]:
		var problem := _drop_beside(Vector3(31, 0, 31), obstacle)
		if problem != "":
			return obstacle + ": " + problem
	return ""


func _drop_beside(blocked: Vector3, obstacle: String) -> String:
	var all := _pair()
	var host: Node = all[0]
	var gs: Node = all[2]
	var walkers: Node = all[4]
	var rid: String = gs.rover_for("player_2")
	var slot: int = walkers.passenger_slot("player_1", rid)
	var turn := Basis(Vector3.UP, -PI / 2.0) if obstacle == "post" else Basis.IDENTITY
	var middle := blocked - turn * FarmWalkers.seat_spots(slot)[0]
	middle.y = Terrain.height(GolfCart.flat(middle), gs.dug)
	gs.park_rover(rid, Transform3D(turn, middle))
	walkers.stand("player_1", middle - turn.x * 2.0)
	if walkers.ride("player_1", rid) != "":
		return _end("The host could not board the guest tractor.")
	var cell := Terrain.cell_at(GolfCart.flat(blocked))
	var half := Vector2.ONE * Terrain.CELL_M * 0.5
	match obstacle:
		"wall":
			gs.stone_pieces[cell] = StonePieces.WALL
		"post":
			half = Vector2.ONE * 0.3
		"fence":
			gs.structures[cell] = { "kind": "fence", "rot": 0 }
			half *= 0.92
		"cart":
			gs.carts["player_1"] = { "at": Transform3D(Basis.IDENTITY, blocked), "used": 0.0 }
			half = GolfCart.flat(GolfCart.SIZE) * 0.5
		"rover":
			blocked.x += 0.5
			gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, blocked))
			half = GolfCart.ROVER_HALF
	host.player_left.emit("player_2")
	if not walkers.out.has("player_1"):
		return _end("The passenger did not get out.")
	var at: Vector3 = walkers.spot(walkers.out["player_1"])
	var gap := (GolfCart.flat(at - blocked).abs() - half).max(Vector2.ZERO)
	if gap.length() < Walker.RADIUS_M or at.distance_to(middle) > WalkersScript.REACH_M:
		return _end("Dropped at %s beside the obstacle at %s." % [at, blocked])
	return _end("")


func test_disconnecting_passenger_frees_seat() -> String:
	var all: Array = _pair()
	var host: Node = all[0]
	var guest: Node = all[1]
	var host_gs: Node = all[2]
	var host_walkers: Node = all[4]
	var host_origin: Vector3 = host_gs.parked_rover_transform(host_gs.ROVER).origin

	host_walkers.stand("player_2", host_origin + Vector3(1.5, 0.0, 0.0))
	if host_walkers.ride("player_2", host_gs.ROVER) != "":
		return _end("Setup: player_2 must board rover_1.")
	if host_walkers.free_seats(host_gs.ROVER) != WalkersScript.CREW_SEATS - 1:
		return _end("Seat must be occupied before disconnect.")

	guest.leave()
	if not _until(func() -> bool: return host.players.size() == 1):
		return _end("Host did not notice guest disconnect.")
	if host_walkers.is_riding("player_2") or host_walkers.is_out("player_2"):
		return _end("Disconnecting passenger must be removed from riding and not put on foot.")
	if host_walkers.free_seats(host_gs.ROVER) != WalkersScript.CREW_SEATS:
		return _end("Disconnecting passenger must free their seat.")
	return _end("")


func test_riding_is_not_saved_and_load_starts_clean() -> String:
	var all: Array = _pair()
	var host_gs: Node = all[2]
	var host_walkers: Node = all[4]
	var host_origin: Vector3 = host_gs.parked_rover_transform(host_gs.ROVER).origin

	host_walkers.stand("player_2", host_origin + Vector3(1.5, 0.0, 0.0))
	if host_walkers.ride("player_2", host_gs.ROVER) != "":
		return _end("Setup: player_2 must board rover_1.")

	var data: Dictionary = host_gs.farm_to_dict()
	for bad_key: String in ["riding", "crew", "passengers", "crew_seats"]:
		if data.has(bad_key):
			return _end("Riding state must NOT be saved in farm_to_dict (found '%s')." % bad_key)
	var bytes: PackedByteArray = SaveGame.to_bytes({ "clock": { "elapsed_days": 0.25 }, "farm": data })
	var unpacked: Dictionary = SaveGame.from_bytes(bytes, "memory")
	if unpacked.has("problem"):
		return _end("Save round-trip failed: %s" % unpacked["problem"])

	# Loading a farm emits farm_loaded -> CoopWalkers forgets riding and out.
	var problem: String = host_gs.farm_from_dict(unpacked["data"]["farm"])
	if problem != "":
		return _end("farm_from_dict failed: %s" % problem)
	if not host_walkers.riding.is_empty() or not host_walkers.out.is_empty():
		return _end("On load, everyone must start in their own rover (riding=%s, out=%s)." % [host_walkers.riding, host_walkers.out])
	return _end("")


func _in_farm_scene(check: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_local: String = GameState.local_player_id
	var saved_guest: bool = FarmCommands.guest

	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	GameState.ensure_player_rover("player_1")
	var guest_id: String = GameState.let_in_guest(KEY_A, {}, ["player_1"] as Array[String], ProfileScript.no_record())
	var guest_rover_id: String = GameState.rover_for(guest_id)
	GameState.park_rover(GameState.ROVER, Transform3D(Basis.IDENTITY, Vector3(-20.0, 0.05, 0.0)))
	GameState.park_rover(guest_rover_id, Transform3D(Basis.IDENTITY, Vector3(3.0, 0.05, 0.0)))

	var farm: Node = FarmScene.instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(farm)
	var guest_rover: RoverController = farm.call(&"rover_node_for_id", guest_rover_id) as RoverController

	var problem: String = await check.call(farm, guest_id, guest_rover)
	CoopWalkers.forget()
	tree.root.remove_child(farm)
	farm.free()
	FarmCommands.guest = saved_guest
	GameState.local_player_id = saved_local
	var restored := SaveGame.restore(held)
	return _end(problem if problem != "" else restored)


func test_prompts_and_seated_visual_in_farm_scene() -> String:
	return await _in_farm_scene(_check_seats)


func _check_seats(farm: Node, guest_id: String, guest_rover: RoverController) -> String:
	var problem := ""
	var guest_rover_id := guest_rover.rover_id
	var walkers: FarmWalkers = farm._walkers
	# Put local player on foot beside guest's rover (far from own rover).
	CoopWalkers.out["player_1"] = [4.5, 0.05, 0.0, 0.0, 0.0]
	walkers._physics_process(0.016)
	var ride_hint: String = walkers.hint()
	var ride_verb: Dictionary = farm.call(&"verb_target")
	if not "Ride with PLAYER 2" in ride_hint:
		problem = "Near peer rover with free seat, hint must say 'Ride with PLAYER 2', got '%s'." % ride_hint
	elif ride_verb.get("verb", "") != "Ride with PLAYER 2" or ride_verb.get("action", &"") != &"get_out_in":
		problem = "Near peer rover with free seat, verb_target must offer Ride with PLAYER 2, got %s." % [ride_verb]

	# Fill all seats on guest's rover -> prompt says No free seat, no actionable Ride verb.
	if problem == "":
		for i: int in CoopWalkers.CREW_SEATS:
			CoopWalkers.riding["dummy_%d" % i] = guest_rover_id
		var full_hint: String = walkers.hint()
		var full_verb: Dictionary = farm.call(&"verb_target")
		if not "No free seat" in full_hint:
			problem = "Near full peer rover, hint must say 'No free seat', got '%s'." % full_hint
		elif not full_verb.is_empty() and not full_verb.has("npc"):
			problem = "Near full peer rover, verb_target may only offer a talk (Bram stands by here), got %s." % [full_verb]
		CoopWalkers.riding.clear()

	# Board guest's rover -> prompt says Hop off, camera tracks seated rider, Rider model sits at offset.
	if problem == "":
		CoopWalkers.out.erase("player_1")
		CoopWalkers.riding["player_1"] = guest_rover_id
		CoopWalkers.out[guest_id] = [12.0, 0.05, 0.0, 0.0, 0.0]
		walkers._physics_process(0.016)
		walkers._process(0.016)
		var hop_hint: String = walkers.hint()
		var hop_verb: Dictionary = farm.call(&"verb_target")
		var rider_model: WalkerModel = walkers._riders.get("player_1") as WalkerModel
		var friend_model: WalkerModel = walkers._friends.get(guest_id) as WalkerModel
		var expected_pos: Vector3 = guest_rover.global_transform * CoopWalkers.seat_offset(0)
		if not "Hop off" in hop_hint:
			problem = "While riding, hint must say 'Hop off', got '%s'." % hop_hint
		elif hop_verb.get("verb", "") != "Hop off" or hop_verb.get("action", &"") != &"get_out_in":
			problem = "While riding, verb_target must offer Hop off, got %s." % [hop_verb]
		elif rider_model == null or not rider_model.global_position.is_equal_approx(expected_pos):
			problem = "Seated rider model must sit at rover transform * seat offset."
		elif not rider_model.is_seated():
			problem = "The passenger must use the seated pose."
		elif friend_model == null or friend_model.is_seated():
			problem = "The friend on foot must use the standing pose."
		elif walkers.camera.target != rider_model:
			problem = "Camera must follow the seated rider on the rover."
	return problem


func test_driver_disconnect_in_the_live_farm_scene() -> String:
	return await _in_farm_scene(_live_drops)


func _live_drops(farm: Node, driver: String, rover: RoverController) -> String:
	var walkers: FarmWalkers = farm._walkers
	if CoopWalkers.farm_walkers != walkers:
		return "The host must use the live farm for passenger drops."
	var world := farm.get_node("WorldView/WorldViewport/World")
	var post: CollisionShape3D = world.get_node("BramBay/Visual/Frame/FrontL")
	var pieces: StonePiecesView = world.get_node("StonePieces")
	var cell := Vector2i(15, 15)
	GameState.stone_pieces[cell] = StonePieces.WALL
	GameState.stone_changed.emit()
	var wall: CollisionShape3D = pieces._pieces[cell].get_child(0)
	for obstacle: CollisionShape3D in [wall, post]:
		CoopWalkers.out.erase("player_1")
		var turn := Basis(Vector3.UP, -PI / 2.0) if obstacle == post else Basis.IDENTITY
		var first := FarmWalkers.seat_spots(CoopWalkers.passenger_slot("player_1", rover.rover_id))[0]
		var middle := obstacle.global_position - turn * first
		middle.y = Terrain.height(GolfCart.flat(middle), GameState.dug)
		rover.global_transform = Transform3D(turn, middle)
		GameState.park_rover(rover.rover_id, rover.global_transform)
		await farm.get_tree().physics_frame
		await farm.get_tree().physics_frame
		# Board after physics has the bodies. A tick without the driver would drop us early.
		CoopWalkers.stand("player_1", middle - turn.x * 2.0)
		if CoopWalkers.ride("player_1", rover.rover_id) != "":
			return "The passenger could not board the guest tractor."
		var expected := walkers._ground_spot(rover, "player_1")
		CoopSession.player_left.emit(driver)
		if not CoopWalkers.out.has("player_1") or CoopWalkers.is_riding("player_1"):
			return "The driver left the passenger in the seat."
		var at := CoopWalkers.spot(CoopWalkers.out["player_1"])
		var half := GolfCart.flat((obstacle.shape as BoxShape3D).size) * 0.5
		var gap := (GolfCart.flat(obstacle.to_local(at)).abs() - half).max(Vector2.ZERO)
		if gap.length() < Walker.RADIUS_M or not at.is_equal_approx(expected) or at.distance_to(middle) > CoopWalkers.REACH_M:
			return "Expected the clear hop off at %s beside %s, got %s." % [expected, obstacle.get_path(), at]
	return ""


func test_crew_reports_a_stopped_loan_to_the_third_player() -> String:
	var all := _pair()
	var host: Node = all[0]
	var mine: Node = all[4]
	var guest := _guest(host)
	var observer: Node = _setup_walkers(guest)[2]
	var now := Time.get_ticks_msec()
	var id := "borrow:" + "a".repeat(CoopSession.MAX_TEXT - "borrow:".length())
	mine.borrowed["player_2"] = id
	mine.riding["player_1"] = id
	mine.tick(now)
	if not _until(func() -> bool: return observer.borrowed == mine.borrowed and observer.riding == mine.riding):
		return _end("The third player did not see the driver of the parked tractor.")
	mine.borrowed.clear()
	mine.tick(now + CoopWalkers.MOVING_MS)
	if not _until(func() -> bool: return observer.borrowed.is_empty()):
		return _end("The third player still sees the loan.")
	return _end("")


func test_get_in_before_the_third_player_hears_about_the_loan() -> String:
	var all := _pair()
	var third := _guest(all[0])
	var mine: Node = all[4]
	var rider: String = third.commands.state.local_player_id
	var owner := "player_2"
	var driver := "player_1"
	var at := Vector3(3.0, 0.05, 0.0)
	var id: String = mine.farm.ensure_player_rover(owner)
	mine.farm.park_rover(id, Transform3D(Basis.IDENTITY, at))
	mine.farm.rover_zone = ZoneDepth.ZONE
	mine.farm.trip_on_foot = true
	mine.farm.player_places[owner] = [ZoneDepth.ZONE, 0]
	mine._put_in_zone(owner, ZoneDepth.ZONE, 0, [0.0, 0.0, 0.0, 0.0, 0.0])
	mine.stand(driver, at + Vector3.LEFT)
	mine.stand(rider, at + Vector3.RIGHT)
	if mine.farm.borrow_tractor(id, driver) != "":
		return _end("The first friend could not borrow the tractor.")
	var remote := FarmCommands.remote
	var errand: RefCounted = preload("res://tests/test_earn_tractor.gd").new()
	var problem: String = errand._on_the_farm(GameState.TRACTOR_JOB_DONE, func(live: Node) -> String:
		GameState.local_player_id = rider
		GameState.park_rover(GameState.ensure_player_rover(rider), Transform3D(Basis.IDENTITY, Vector3.LEFT * 30.0))
		GameState.ensure_player_rover(owner)
		live._bind_driven_rover()
		live.rover_node_for_id(id).global_position = at
		GameState.rover_zone = ZoneDepth.ZONE
		GameState.trip_on_foot = true
		GameState.player_places[owner] = [ZoneDepth.ZONE, 0]
		CoopWalkers._put_in_zone(owner, ZoneDepth.ZONE, 0, [0.0, 0.0, 0.0, 0.0, 0.0])
		CoopWalkers.stand(rider, at + Vector3.RIGHT)
		live._walkers._physics_process(0.016)
		if live.verb_target().get("verb") != "Borrow tractor":
			return "Before the crew update the guest should still see Borrow."
		FarmCommands.guest = true
		FarmCommands.remote = third._ask
		third.crew_told.connect(CoopWalkers._on_crew_told)
		var key := InputEventAction.new()
		key.action = &"get_out_in"
		key.pressed = true
		third.answer_timeout_ms = -1
		live._unhandled_input(key)
		third.poll()
		third.answer_timeout_ms = 3000
		if third._last_number != 1 or third._pressed == 0 or CoopWalkers.asking or not CoopWalkers.is_out(rider):
			return "A timeout must leave just the borrow pending."
		# The next press waits on that same borrow. Only the occupied reply should request a ride.
		live._unhandled_input(key)
		if not _until(func() -> bool: return not CoopWalkers.asking) or third._last_number != 2:
			return "An occupied answer must try the passenger seat on the same press."
		if mine.riding_rover(rider) != id or CoopWalkers.riding_rover(rider) != id or CoopWalkers.borrowed.get(driver) != id:
			return "The third player should ride with the borrower on both screens."
		return "")
	FarmCommands.remote = remote
	return _end(problem)


func test_a_third_player_rides_with_the_borrower() -> String:
	var errand: RefCounted = preload("res://tests/test_earn_tractor.gd").new()
	return errand._on_the_farm(GameState.TRACTOR_JOB_DONE, func(live: Node) -> String:
		var owner := "player_2"
		var driver := "player_3"
		var id := GameState.ensure_player_rover(owner)
		var empty := GameState.ensure_player_rover(driver)
		live.rover_node_for_id(empty).global_position = Vector3(-30.0, 0.05, 0.0)
		var at := Vector3(3.0, 0.05, 0.0)
		GameState.park_rover(id, Transform3D(Basis.IDENTITY, at))
		live.rover_node_for_id(id).global_position = at
		GameState.trip_on_foot = true
		GameState.rover_zone = ZoneDepth.ZONE
		GameState.player_places[owner] = [ZoneDepth.ZONE, 0]
		CoopWalkers._put_in_zone(owner, ZoneDepth.ZONE, 0, [0.0, 0.0, 0.0, 0.0, 0.0])
		CoopWalkers.stand(driver, at + Vector3.LEFT)
		if GameState.borrow_tractor(id, driver) != "":
			return "The first friend could not borrow the tractor."
		errand._stand(live, at + Vector3.RIGHT * 1.5)
		if live.verb_target().get("verb") != "Ride with " + CoopUI.player_name(driver):
			return "The third player should see a ride with the driver."
		live._get_out_or_in()
		if CoopWalkers.riding_rover(GameState.local_player_id) != id or CoopWalkers.borrowed.get(driver) != id:
			return "Get in must take a passenger seat and leave the loan alone."
		return "")


func test_protocol_commands_and_bad_crew_packet() -> String:
	if SessionScript.PROTOCOL != ProtocolPin.EXPECTED:
		return "Expected CoopSession.PROTOCOL == %d, got %d." % [ProtocolPin.EXPECTED, SessionScript.PROTOCOL]
	if not &"ride_rover" in FarmCommands.ACTIONS or not &"hop_off_rover" in FarmCommands.ACTIONS:
		return "ride_rover and hop_off_rover must be registered in FarmCommands.ACTIONS."
	if not &"ride_rover" in WalkersScript.ON_FOOT:
		return "ride_rover must be in CoopWalkers.ON_FOOT."
	if not &"hop_off_rover" in WalkersScript.WHILE_RIDING:
		return "hop_off_rover must be in CoopWalkers.WHILE_RIDING."
	if WalkersScript.CREW_SEATS != 3:
		return "Expected CREW_SEATS == 3 [PLACEHOLDER], got %d." % WalkersScript.CREW_SEATS
	# Guest rejects malformed CREW packets from a bad host.
	var crowd: Dictionary = {}
	for i: int in CoopSession.MAX_PLAYERS + 1:
		crowd["player_%d" % i] = "rover_1"
	for bad: Dictionary in [crowd, { 7: "rover_1" }, { "player_2": "" }, { "player_2": GameState.TUNNEL_ROVER }, { "player_2": 42 }, {"player_2": "x".repeat(CoopSession.MAX_TEXT + 1)}]:
		var all: Array = _pair()
		var told: Array = []
		all[1].crew_told.connect(func(r: Dictionary, loans: Dictionary) -> void: told.append([r, loans]))
		if all[1]._guest_read(var_to_bytes([SessionScript.CREW, {}, bad])) or not told.is_empty():
			return _end("Guest accepted bad loans: %s" % [bad])
		all[0].tell_crew(bad, {})
		if not _until(func() -> bool: return _got(all[1], "lost")) or not told.is_empty():
			return _end("Guest must drop a host that sends bad CREW: %s" % [bad])
		_end("")
	var guest := _guest(_host())
	var loan := {"player_2": GameState.ROVER}
	for packet: Array in [[SessionScript.CREW, {}], [SessionScript.CREW, {}, 1], [SessionScript.CREW, loan, loan],
			[SessionScript.CREW, {}, {"player_2": GameState.ROVER, "player_3": GameState.ROVER}]]:
		if guest._guest_read(var_to_bytes(packet)):
			return _end("Guest accepted conflicting crew: %s" % [packet])
	return _end("")
