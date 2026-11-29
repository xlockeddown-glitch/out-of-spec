extends "res://tests/coop_net.gd"
## Slice 37 — Lending the trip starter's own farm rover into a zone.
## Guests lend rover_<id> while the host's rover_1 stays on the farm; returning
## and 02:00 rescue park the lent rover back; old saves default to rover_1;
## invalid rover_lent_from values are refused on load; a guest cannot lend
## someone else's rover.

const SyncScript: GDScript = preload("res://scripts/autoload/FarmSync.gd")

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

	# Host can still buy ice studs on the farm; guest cannot while their rover is lent.
	if gs.buy_ice_studs(GUEST) == "":
		problems.append("Guest with lent rover must be refused ice studs.")
	var host_studs: String = gs.buy_ice_studs(HOST)
	if host_studs != "":
		problems.append("Host on farm should be able to buy ice studs: %s" % host_studs)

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
		problems.append("Guest rover did not park back at ICE_PAD: %s" % back_pos)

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

	back.free()
	gs.free()
	return "\n".join(problems)


func test_bad_rover_lent_from_values_are_refused_on_load() -> String:
	var gs: GameStateScript = _state()
	gs.rover_zone = ZoneDepth.ZONE
	gs.rover_lent = true
	gs.rover_lent_from = gs.ROVER
	var valid_lent: Dictionary = gs.farm_to_dict()
	gs.rover_in_tunnels = false
	var valid_home: Dictionary = gs.farm_to_dict()
	var problems: Array[String] = []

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
	if got.is_empty() or got[0] == "":
		problems.append("Guest must be refused when only host rover is on the pad: %s" % [got])
	if host_gs.rover_lent or host_gs.rover_lent_from != "" or host_gs.rover_zone != "":
		problems.append("Refused lend must leave farm unchanged: lent=%s from=%s zone=%s" % [
			host_gs.rover_lent, host_gs.rover_lent_from, host_gs.rover_zone])
	return _finish("\n".join(problems))


func test_sync_and_protocol_include_rover_lent_from() -> String:
	var problems: Array[String] = []
	if SessionScript.PROTOCOL != 61:
		problems.append("Expected PROTOCOL 61, got %d" % SessionScript.PROTOCOL)
	if not "rover_lent_from" in SyncScript.SHOWN_BY[&"rover_place_changed"]:
		problems.append("FarmSync.SHOWN_BY[rover_place_changed] must include rover_lent_from.")
	return "\n".join(problems)
