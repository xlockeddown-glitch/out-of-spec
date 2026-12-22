extends "res://tests/coop_net.gd"
## Slice 37 — Lending the trip starter's own farm rover into a zone.
## Guests lend rover_<id> while the host's rover_1 stays on the farm; returning
## and 02:00 rescue park the lent rover back; old saves default to rover_1;
## invalid rover_lent_from values are refused on load; a guest cannot lend
## someone else's rover.

const SyncScript: GDScript = preload("res://scripts/autoload/FarmSync.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const HOST: String = "player_1"
const GUEST: String = "player_2"
const HOME: Vector3 = Vector3(3.0, 0.0, 3.0)


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(373737)
	gs.local_player_id = HOST
	gs.ensure_player_rover(HOST)
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, HOME)
	return gs


func _at(hour: float, body: Callable) -> void:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = TunnelRecall.at_hour(1, hour)
	body.call()
	GameClock.elapsed_days = held


func test_guest_lends_own_rover_and_host_rover_stays_on_farm() -> String:
	var gs: GameStateScript = _state()
	var guest_rover: String = gs.ensure_player_rover(GUEST)
	gs.rover_transforms[guest_rover] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_PAD)
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	gs.credits = 500
	var problems: Array[String] = []

	_at(12.0, func() -> void:
		var err: String = gs.move_rover(true, GUEST)
		if err != "":
			problems.append("Guest lending own rover was refused: %s" % err))

	if not gs.rover_lent or gs.rover_lent_from != guest_rover or gs.rover_zone != ZoneDepth.ZONE:
		problems.append("Expected lent=%s from=%s zone=%s, got lent=%s from=%s zone=%s" % [
			true, guest_rover, ZoneDepth.ZONE, gs.rover_lent, gs.rover_lent_from, gs.rover_zone])
	if not gs.rover_is_away(guest_rover):
		problems.append("Guest's lent rover must be away on the farm.")
	if gs.rover_is_away(gs.ROVER):
		problems.append("Host's rover_1 must stay on the farm when guest lends %s." % guest_rover)
	if gs.rover_is_away(gs.TUNNEL_ROVER):
		problems.append("Shared zone rover must be active while in zone.")
	if (gs.rover_transforms[gs.ROVER] as Transform3D).origin != HOME:
		problems.append("Host's rover_1 transform must be untouched.")
	if not gs.can_drive_rover(HOST, gs.ROVER):
		problems.append("Host must still be able to drive rover_1.")
	if not gs.can_drive_rover(GUEST, gs.TUNNEL_ROVER) or not gs.can_drive_rover(HOST, gs.TUNNEL_ROVER):
		problems.append("Anyone in the zone must still be able to drive TUNNEL_ROVER.")

	# Hot rover check: heat applies to TUNNEL_ROVER and lent rover, not rover_1.
	gs.zone_heat_trip = true
	var before_host: float = gs.steering.error
	gs.add_rover_usage(10.0, HOST, gs.ROVER)
	var host_delta: float = absf(gs.steering.error - before_host)
	var before_zone: float = gs.steering.error
	gs.add_rover_usage(10.0, GUEST, gs.TUNNEL_ROVER)
	var zone_delta: float = absf(gs.steering.error - before_zone)
	if zone_delta <= host_delta * 1.1:
		problems.append("Expected zone rover heat wear > host farm rover wear (%f vs %f)." % [zone_delta, host_delta])
	var before_lent: float = gs.steering.error
	gs.add_rover_usage(10.0, GUEST, guest_rover)
	var lent_delta: float = absf(gs.steering.error - before_lent)
	if lent_delta <= host_delta * 1.1:
		problems.append("The lent guest rover must be hot too (%f vs host %f)." % [lent_delta, host_delta])

	# No one buys ice studs while a rover is lent; the guest is told their rover is away.
	var guest_studs: String = gs.buy_ice_studs(GUEST)
	if guest_studs != "The rover is in the tunnels. Bram's bay is up on the farm.":
		problems.append("Guest with lent rover must be refused ice studs for the rover, got: %s" % guest_studs)
	gs.player_places[HOST] = [ZonePresence.FARM, 0]
	var host_while_lent: String = gs.buy_ice_studs(HOST)
	if host_while_lent != "The rover is in the tunnels. Bram's bay is up on the farm.":
		problems.append("Studs are one farm flag: host must be refused while any rover is lent, got: %s" % host_while_lent)
	if gs.has_ice_studs:
		problems.append("No studs may be bought while a rover is lent.")
	gs.rover_zone = ""
	gs.rover_lent = false
	var host_studs: String = gs.buy_ice_studs(HOST)
	if host_studs != "":
		problems.append("Host on farm should be able to buy ice studs once nothing is lent: %s" % host_studs)

	gs.free()
	return "\n".join(problems)


func test_returning_parks_guest_rover_back_and_clears_lent_from() -> String:
	var gs: GameStateScript = _state()
	var guest_rover: String = gs.ensure_player_rover(GUEST)
	gs.rover_transforms[guest_rover] = Transform3D(Basis.IDENTITY, GameState.ICE_PAD)
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	var problems: Array[String] = []

	_at(12.0, func() -> void:
		var err_in: String = gs.move_rover_ice(true, GUEST)
		if err_in != "":
			problems.append("Enter ice caves failed: %s" % err_in)
			return
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_EXIT)
		var err_out: String = gs.move_rover_ice(false, GUEST)
		if err_out != "":
			problems.append("Return from ice caves failed: %s" % err_out))

	if gs.rover_lent or gs.rover_lent_from != "" or gs.rover_zone != "":
		problems.append("Returning must clear rover_lent, rover_lent_from, and rover_zone.")
	if gs.rover_is_away(guest_rover):
		problems.append("Returned guest rover must no longer be away.")
	var back_pos: Vector3 = (gs.rover_transforms[guest_rover] as Transform3D).origin
	if back_pos.distance_to(GameState.ICE_PAD) > GameState.TUNNEL_PAD_REACH_M:
		problems.append("Guest rover must still be at ICE_PAD after a normal return (bring_rover_home covers the move-then-park case): %s" % back_pos)

	# Also verify bring_rover_home() (rescue/recall path) parks the guest's rover back.
	gs.rover_transforms[guest_rover] = Transform3D(Basis.IDENTITY, GameState.AQUIFER_PAD)
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	_at(12.0, func() -> void:
		var err_aq: String = gs.move_rover_aquifer(true, GUEST)
		if err_aq != "":
			problems.append("Enter aquifer failed: %s" % err_aq))
	gs.rover_transforms[guest_rover] = Transform3D(Basis.IDENTITY, Vector3(40.0, 0.0, 40.0))
	gs.bring_rover_home()
	if gs.rover_lent or gs.rover_lent_from != "" or gs.rover_zone != "":
		problems.append("bring_rover_home must clear lent state.")
	var rescued_pos: Vector3 = (gs.rover_transforms[guest_rover] as Transform3D).origin
	if rescued_pos.distance_to(GameState.AQUIFER_PAD) > GameState.TUNNEL_PAD_REACH_M:
		problems.append("bring_rover_home did not return guest rover to AQUIFER_PAD: %s" % rescued_pos)
	if (gs.rover_transforms[gs.ROVER] as Transform3D).origin != HOME:
		problems.append("bring_rover_home must leave host rover_1 untouched.")

	gs.free()
	return "\n".join(problems)


func test_old_save_with_rover_lent_true_loads_as_rover_1() -> String:
	var gs: GameStateScript = _state()
	var guest_rover: String = gs.ensure_player_rover(GUEST)
	gs.rover_zone = ZoneDepth.ZONE
	gs.rover_lent = true
	gs.rover_lent_from = gs.ROVER
	var saved_host: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var old_save: Dictionary = saved_host.duplicate(true)
	old_save.erase("rover_lent_from")

	gs.rover_lent_from = guest_rover
	var saved_guest: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))

	var back: GameStateScript = _state()
	var problems: Array[String] = []
	var err_old: String = back.farm_from_dict(old_save)
	if err_old != "":
		problems.append("Old save with rover_lent true must load: %s" % err_old)
	elif not back.rover_lent or back.rover_lent_from != back.ROVER or not back.rover_is_away(back.ROVER):
		problems.append("Old save must default rover_lent_from to ROVER: lent=%s from=%s" % [back.rover_lent, back.rover_lent_from])

	var err_guest: String = back.farm_from_dict(saved_guest)
	if err_guest != "":
		problems.append("Guest-lent save must load: %s" % err_guest)
	elif back.rover_lent_from != guest_rover or not back.rover_is_away(guest_rover) or back.rover_is_away(back.ROVER):
		problems.append("Guest-lent save did not preserve rover_lent_from: %s" % back.rover_lent_from)

	# An old save loaded after a guest-lent one must not keep the guest's id.
	var err_old2: String = back.farm_from_dict(old_save)
	if err_old2 != "":
		problems.append("Old save after a guest-lent save must load: %s" % err_old2)
	elif back.rover_lent_from != back.ROVER:
		problems.append("Old save after guest-lent save kept a stale rover_lent_from: %s" % back.rover_lent_from)
	# put_farm (the guest's way in): same rule.
	back.put_farm(saved_guest)
	back.put_farm(old_save)
	if back.rover_lent_from != back.ROVER:
		problems.append("put_farm of an old save after a guest-lent one kept a stale id: %s" % back.rover_lent_from)

	back.free()
	gs.free()
	return "\n".join(problems)


func test_lender_leaves_mid_trip_then_save_load_and_return() -> String:
	var gs: GameStateScript = _state()
	var guest_rover: String = gs.ensure_player_rover(GUEST)
	gs.guest_ids["hashed_guest"] = GUEST
	gs.rover_transforms[guest_rover] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_PAD)
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	var problems: Array[String] = []
	_at(12.0, func() -> void:
		var err: String = gs.move_rover(true, GUEST)
		if err != "":
			problems.append("Lend failed: %s" % err))
	gs.rover_fuel[guest_rover] = 3.5
	# The lender is forgotten mid-trip (evicted for room).
	var players: Array[String] = [HOST]
	gs._forget_a_guest(players)
	if not gs.rover_owners.has(guest_rover) or not gs.rover_transforms.has(guest_rover):
		problems.append("The lent rover must stay registered while the trip is on.")
	var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var back: GameStateScript = _state()
	var err_load: String = back.farm_from_dict(saved)
	if err_load != "" or back.rover_lent_from != guest_rover:
		problems.append("A save made mid-trip after the lender left must load: %s / %s" % [err_load, back.rover_lent_from])
	if back._orphaned_rover != guest_rover:
		problems.append("Loading that save must mark the departed lender's rover to drop.")
	if back.rover_fuel_liters(back.TUNNEL_ROVER) != 3.5:
		problems.append("The lent tank must survive a save after the lender leaves.")
	back.bring_rover_home()
	if back.rover_fuel.has(guest_rover):
		problems.append("A permanently dropped rover must release its tank.")
	if back.rover_lent or back.rover_lent_from != "":
		problems.append("Rescue after load must clear the lent state.")
	if back.rover_owners.has(guest_rover) or back.rover_transforms.has(guest_rover):
		problems.append("After load, the departed lender's rover must be dropped when the trip ends.")
	# Return the normal way, in the original session.
	gs.bring_rover_home()
	if gs.rover_lent or gs.rover_owners.has(guest_rover) or gs.rover_transforms.has(guest_rover):
		problems.append("When the trip ends the departed lender's rover is dropped.")
	if gs.farm_dict_problem(gs.farm_to_dict()) != "":
		problems.append("Save after the trip must validate: %s" % gs.farm_dict_problem(gs.farm_to_dict()))
	back.free()
	gs.free()
	return "\n".join(problems)


func test_owner_back_before_trip_ends_keeps_their_rover() -> String:
	var gs: GameStateScript = _state()
	var guest_rover: String = gs.ensure_player_rover(GUEST)
	gs.guest_ids["hashed_guest"] = GUEST
	gs.rover_transforms[guest_rover] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_PAD)
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	var problems: Array[String] = []
	_at(12.0, func() -> void:
		var err: String = gs.move_rover(true, GUEST)
		if err != "":
			problems.append("Lend failed: %s" % err))
	var players: Array[String] = [HOST]
	gs._forget_a_guest(players)
	if gs._orphaned_rover != guest_rover:
		problems.append("The forgotten lender's rover must be marked to drop.")
	gs.drain_rover_fuel(gs.TUNNEL_ROVER, 100.0, GUEST)
	var remaining: float = gs.rover_fuel_liters(gs.TUNNEL_ROVER)
	# The same player id is known again before the trip ends.
	gs.guest_ids["hashed_guest"] = GUEST
	gs.ensure_player_rover(GUEST)
	if gs._orphaned_rover != "":
		problems.append("A rover handed back to its owner must not be dropped.")
	gs.bring_rover_home()
	if not gs.rover_owners.has(guest_rover) or gs.rover_owners[guest_rover] != GUEST:
		problems.append("The returning owner keeps their rover when the trip ends.")
	if remaining >= RoverFuel.TANK_L or gs.rover_fuel_liters(guest_rover) != remaining:
		problems.append("The returning owner must keep the fuel used during the loan deducted.")
	gs.free()
	return "; ".join(problems)


func test_known_lender_save_load_keeps_their_rover() -> String:
	var gs: GameStateScript = _state()
	var guest_rover: String = gs.ensure_player_rover(GUEST)
	gs.guest_ids["hashed_guest"] = GUEST
	gs.next_player_number = 3  # player_2 is a real guest
	gs.rover_transforms[guest_rover] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_PAD)
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	var problems: Array[String] = []
	_at(12.0, func() -> void:
		var err: String = gs.move_rover(true, GUEST)
		if err != "":
			problems.append("Lend failed: %s" % err))
	var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var back: GameStateScript = _state()
	back._orphaned_rover = "rover_stale"  # a mark left from this session must not carry over
	var err_load: String = back.farm_from_dict(saved)
	if err_load != "":
		problems.append("Mid-trip save with the lender still known must load: %s" % err_load)
	if not back.rover_lent or back.lent_rover() != guest_rover:
		problems.append("The loaded farm must still have the guest's rover lent, got %s." % back.lent_rover())
	if back._orphaned_rover != "":
		problems.append("A lender still known to the farm is not orphaned, got %s." % back._orphaned_rover)
	back.bring_rover_home()
	if back.rover_lent:
		problems.append("The trip must end when the rover is brought home.")
	if back.rover_owners.get(guest_rover, "") != GUEST or not back.rover_transforms.has(guest_rover):
		problems.append("The known lender keeps their rover when the loaded trip ends.")
	back.free()
	gs.free()
	return "; ".join(problems)


func test_not_lent_save_over_a_marked_rover_keeps_it() -> String:
	# The saved farm has the guest's rover at home, owner known; this session had marked
	# that same rover to drop. Loading must neither drop it nor carry the mark over.
	var gs: GameStateScript = _state()
	var guest_rover: String = gs.ensure_player_rover(GUEST)
	gs.guest_ids["hashed_guest"] = GUEST
	gs.next_player_number = 3
	gs.rover_transforms[guest_rover] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_PAD)
	var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var back: GameStateScript = _state()
	back.ensure_player_rover(GUEST)
	back.rover_zone = GameState.TUNNELS_ZONE
	back.rover_lent_from = guest_rover
	back.rover_lent = true
	back._orphaned_rover = guest_rover
	var problems: Array[String] = []
	var err_load: String = back.farm_from_dict(saved)
	if err_load != "":
		problems.append("The not-lent save must load: %s" % err_load)
	if back._orphaned_rover != "":
		problems.append("The session's mark must not survive the load, got %s." % back._orphaned_rover)
	if back.rover_owners.get(guest_rover, "") != GUEST or not back.rover_transforms.has(guest_rover):
		problems.append("Loading must not drop the saved farm's guest rover.")
	# A real later trip end, with the owner no longer known: only a mark that had survived
	# the load could drop the rover now.
	back.guest_ids.erase("hashed_guest")
	back.rover_zone = GameState.TUNNELS_ZONE
	back.rover_lent_from = guest_rover
	back.rover_lent = true
	back.rover_lent = false
	if back.rover_owners.get(guest_rover, "") != GUEST or not back.rover_transforms.has(guest_rover):
		problems.append("A later trip end must not drop it either.")
	back.free()
	gs.free()
	return "; ".join(problems)


func test_orphan_dropped_on_every_way_a_trip_ends() -> String:
	var problems: Array[String] = []
	for way: String in ["drive_back", "bring_home", "continue_on_farm"]:
		var gs: GameStateScript = _state()
		var guest_rover: String = gs.ensure_player_rover(GUEST)
		gs.guest_ids["hashed_guest"] = GUEST
		gs.next_player_number = 3
		gs.rover_transforms[guest_rover] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_PAD)
		gs.player_places[GUEST] = [ZonePresence.FARM, 0]
		_at(12.0, func() -> void:
			var err: String = gs.move_rover(true, GUEST)
			if err != "":
				problems.append("%s: lend failed: %s" % [way, err]))
		var players: Array[String] = [HOST]
		gs._forget_a_guest(players)
		if gs._orphaned_rover != guest_rover:
			problems.append("%s: the forgotten lender's rover must be marked." % way)
		var target: GameStateScript = gs
		if way == "drive_back":
			gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_EXIT)
			gs.player_places[HOST] = [GameState.TUNNELS_ZONE, 0]
			_at(12.0, func() -> void:
				var err_out: String = gs.move_rover(false, HOST)
				if err_out != "":
					problems.append("drive_back: return failed: %s" % err_out))
		elif way == "bring_home":
			gs.bring_rover_home()
		else:
			# The real path: a save made mid-trip after the forget, loaded fresh, then the
			# continue-on-the-farm step (SaveGame.continue_farm) puts the rover home.
			var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
			target = _state()
			var err_load: String = target.farm_from_dict(saved)
			if err_load != "":
				problems.append("continue_on_farm: the mid-trip save must load: %s" % err_load)
			if target._putting_farm:
				problems.append("continue_on_farm: a load must leave _putting_farm false.")
			if not target.rover_lent or target._orphaned_rover != guest_rover:
				problems.append("continue_on_farm: the load must re-derive the mark, got lent=%s mark=%s." % [target.rover_lent, target._orphaned_rover])
			target.rover_in_tunnels = false  # what continuing a farm save on the farm does
		if target.rover_lent:
			problems.append("%s: the trip must be over." % way)
		if target.rover_owners.has(guest_rover) or target.rover_transforms.has(guest_rover) or target._orphaned_rover != "":
			problems.append("%s: the forgotten lender's rover must go when the trip ends." % way)
		if target != gs:
			target.free()
		gs.free()
	return "; ".join(problems)


func test_putting_farm_flag_stops_a_load_settling() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var guest_rover: String = gs.ensure_player_rover(GUEST)
	gs.rover_zone = GameState.TUNNELS_ZONE
	gs.rover_lent_from = guest_rover
	gs.rover_lent = true
	# While a load runs, ending the lend is no trip ending: the mark and the rover stay.
	gs._orphaned_rover = guest_rover
	gs.rover_owners.erase(guest_rover)
	gs.rover_transforms[guest_rover] = Transform3D(Basis.IDENTITY, HOME)
	gs._putting_farm = true
	gs.rover_lent = false
	if gs._orphaned_rover != guest_rover or not gs.rover_transforms.has(guest_rover):
		problems.append("With _putting_farm set, clearing rover_lent must not settle the orphan.")
	# The same write outside a load is a trip ending.
	gs._putting_farm = false
	gs.rover_zone = GameState.TUNNELS_ZONE
	gs.rover_lent_from = guest_rover
	gs.rover_lent = true
	gs.rover_lent = false
	if gs._orphaned_rover != "" or gs.rover_transforms.has(guest_rover):
		problems.append("Outside a load, clearing rover_lent must settle the orphan.")
	# And a load puts the flag back down.
	var fresh: GameStateScript = _state()
	var err: String = gs.farm_from_dict(fresh.farm_to_dict())
	if err != "":
		problems.append("A new farm must load: %s" % err)
	if gs._putting_farm:
		problems.append("farm_from_dict must leave _putting_farm false.")
	fresh.free()
	gs.free()
	return "; ".join(problems)


func test_new_farm_and_load_clear_a_stale_orphan_mark_first() -> String:
	# Every reset or new-farm path ends in put_farm, which clears the mark before anything
	# can clear rover_lent: a stale mark must not erase a rover of the farm that replaces it.
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var guest_rover: String = gs.ensure_player_rover(GUEST)
	gs.rover_zone = GameState.TUNNELS_ZONE
	gs.rover_lent_from = guest_rover
	gs.rover_lent = true
	gs._orphaned_rover = guest_rover
	gs.new_farm()
	if gs._orphaned_rover != "":
		problems.append("new_farm must clear the session's mark, got %s." % gs._orphaned_rover)
	if gs.rover_lent or gs.rover_zone != "":
		problems.append("A new farm starts with its rover home.")
	# The new farm gets the same guest id back, lends it, and ends the trip.
	var again: String = gs.ensure_player_rover(GUEST)
	gs.guest_ids["hashed_guest"] = GUEST
	gs.next_player_number = 3
	gs.rover_zone = GameState.TUNNELS_ZONE
	gs.rover_lent_from = again
	gs.rover_lent = true
	gs.rover_lent = false
	if gs.rover_owners.get(again, "") != GUEST:
		problems.append("A stale mark from the old farm must not drop the new farm's rover.")
	gs.free()
	return "; ".join(problems)


func test_rover_place_phrase_names_the_zone() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	gs.rover_zone = GameState.TUNNELS_ZONE
	if gs.rover_place_phrase() != "in the tunnels":
		problems.append("The Lava Tubes are the tunnels: %s" % gs.rover_place_phrase())
	gs.rover_zone = IceDepth.ZONE
	if gs.rover_place_phrase() != "in Polar Ice Caves":
		problems.append("Ice Caves are not the tunnels: %s" % gs.rover_place_phrase())
	gs.free()
	return "; ".join(problems)


func test_bad_rover_lent_from_values_are_refused_on_load() -> String:
	var gs: GameStateScript = _state()
	gs.rover_zone = ZoneDepth.ZONE
	gs.rover_lent = true
	gs.rover_lent_from = gs.ROVER
	var valid_lent: Dictionary = gs.farm_to_dict()
	gs.rover_in_tunnels = false
	var valid_home: Dictionary = gs.farm_to_dict()
	var problems: Array[String] = []

	if gs.farm_dict_problem(valid_lent) != "":
		problems.append("Control: valid lent save must pass: %s" % gs.farm_dict_problem(valid_lent))
	var no_key: Dictionary = valid_lent.duplicate(true)
	no_key.erase("rover_lent_from")
	if gs.farm_dict_problem(no_key) != "":
		problems.append("A lent save without rover_lent_from must pass (derived from rover_zone): %s" % gs.farm_dict_problem(no_key))
	var no_lent: Dictionary = no_key.duplicate(true)
	no_lent.erase("rover_lent")
	if gs.farm_dict_problem(no_lent) != "":
		problems.append("A save without rover_lent and rover_lent_from must pass: %s" % gs.farm_dict_problem(no_lent))
	for bad_shape: String in ["rover_owners", "rover_transforms"]:
		var broken: Dictionary = valid_lent.duplicate(true)
		broken[bad_shape] = 5
		if gs.farm_dict_problem(broken) == "":
			problems.append("%s that is not a dictionary must be refused, not crash." % bad_shape)

	for bad_val: Variant in [gs.TUNNEL_ROVER, "", "rover_unknown_99", 42]:
		var bad: Dictionary = valid_lent.duplicate(true)
		bad["rover_lent_from"] = bad_val
		if gs.farm_dict_problem(bad) == "":
			problems.append("Must refuse rover_lent_from=%s when rover_lent is true." % [bad_val])

	var bad_home: Dictionary = valid_home.duplicate(true)
	bad_home["rover_lent_from"] = gs.ROVER
	if gs.farm_dict_problem(bad_home) == "":
		problems.append("Must refuse non-empty rover_lent_from when rover_lent is false.")

	gs.free()
	return "\n".join(problems)


func test_guest_cannot_lend_someone_elses_rover() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	var host_gs: GameStateScript = host.commands.state
	var guest_rover: String = host_gs.ensure_player_rover(GUEST)
	# Host's rover_1 is on the pad; guest's own rover is parked at HOME.
	host_gs.rover_transforms[host_gs.ROVER] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_PAD)
	host_gs.rover_transforms[guest_rover] = Transform3D(Basis.IDENTITY, HOME)
	host_gs.player_places[GUEST] = [ZonePresence.FARM, 0]

	var box: Array = [[]]  # a lambda cannot reassign a captured local
	_at(12.0, func() -> void:
		box[0] = _request(guest, &"move_rover", [true])
		_until(func() -> bool: return not (box[0] as Array).is_empty()))
	var got: Array = box[0]

	var problems: Array[String] = []
	if got.is_empty() or got[0] != "The rover is not on the pad.":
		problems.append("Guest must be refused with the pad message when only host rover is on the pad: %s" % [got])
	if host_gs.rover_lent or host_gs.rover_lent_from != "" or host_gs.rover_zone != "":
		problems.append("Refused lend must leave farm unchanged: lent=%s from=%s zone=%s" % [
			host_gs.rover_lent, host_gs.rover_lent_from, host_gs.rover_zone])
	return _finish("\n".join(problems))


func test_sync_and_protocol_include_rover_lent_from() -> String:
	var problems: Array[String] = []
	if SessionScript.PROTOCOL != ProtocolPin.EXPECTED:
		problems.append("Expected PROTOCOL %d, got %d" % [ProtocolPin.EXPECTED, SessionScript.PROTOCOL])
	if not "rover_lent_from" in SyncScript.SHOWN_BY[&"rover_place_changed"]:
		problems.append("FarmSync.SHOWN_BY[rover_place_changed] must include rover_lent_from.")

	# A guest-side state really receives it.
	var host_gs: GameStateScript = _state()
	var guest_rover: String = host_gs.ensure_player_rover(GUEST)
	host_gs.rover_zone = ZoneDepth.ZONE
	host_gs.rover_lent = true
	host_gs.rover_lent_from = guest_rover
	var bytes: PackedByteArray = SyncScript.capture(host_gs)
	var guest_gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = true
	var err: String = SyncScript.update(bytes, guest_gs)
	FarmCommands.guest = held
	if err != "":
		problems.append("Guest could not take the update: %s" % err)
	elif guest_gs.rover_lent_from != guest_rover or not guest_gs.rover_is_away(guest_rover) or guest_gs.rover_is_away(guest_gs.ROVER):
		problems.append("Guest side did not receive rover_lent_from: %s" % guest_gs.rover_lent_from)
	host_gs.free()
	guest_gs.free()
	return "\n".join(problems)
