extends "res://tests/coop_net.gd"
## Polar Caps depths 2-3 co-op parity (slice 176): host versus guest for
## change_depth, airlock/presence gates, depth-3 skip prevention, and take_find
## with save/load round-trip.

const HOST := "player_1"
const GUEST := "player_2"
const SEED := 424242
const ZONE: String = PolarDepth.ZONE


func _with_polar_coop(elapsed: float, body: Callable) -> String:
	var held_clock: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	var held_farm_open: bool = SaveGame.farm_open
	var held_players: Array[String] = CoopSession.players.duplicate()
	var held_local: String = GameState.local_player_id
	GameClock.elapsed_days = elapsed
	var host: Node = _host()
	var farm: GameStateScript = host.commands.state
	farm.build_registry()
	farm.set_world_seed(SEED)
	farm.local_player_id = HOST
	var guest: Node = _guest(host)
	# ZonePresence checks the sender against CoopSession.players (report_place).
	CoopSession.players.assign(host.players)
	var guest_farm: GameStateScript = GameStateScript.new()
	guest_farm.build_registry()
	guest_farm.set_world_seed(SEED)
	guest_farm.local_player_id = GUEST
	var problem: String = str(body.call(host, guest, farm, guest_farm))
	guest_farm.free()
	GameClock.elapsed_days = held_clock
	FarmCommands.guest = held_guest
	SaveGame.farm_open = held_farm_open
	CoopSession.players.assign(held_players)
	GameState.local_player_id = held_local
	return _finish(problem)


func _sync_guest(farm: GameStateScript, guest_farm: GameStateScript, initial: bool) -> String:
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	var bytes: PackedByteArray = FarmSync.capture(farm)
	var problem: String = FarmSync.join(bytes, guest_farm) if initial else FarmSync.update(bytes, guest_farm)
	FarmCommands.guest = held_guest
	return problem


func _ask_guest(guest: Node, action: StringName, arguments: Array = []) -> Variant:
	var got: Array = _request(guest, action, arguments)
	if not _until(func() -> bool: return not got.is_empty()):
		return "__TIMEOUT__"
	return got[0]


func _enter_polar(farm: GameStateScript, depth: int) -> void:
	farm.rover_zone = ZONE
	farm.rover_lent = true
	farm.rover_depth = depth
	farm.player_places[HOST] = [ZONE, depth]
	farm.player_places[GUEST] = [ZONE, depth]
	farm.cold_since[HOST] = GameClock.elapsed_days
	farm.cold_since[GUEST] = GameClock.elapsed_days


func _pick_finds_day() -> Dictionary:
	for day: int in range(1, 45):
		var d2: Dictionary = PolarDepth.layout(SEED, 2, day)
		var d3: Dictionary = PolarDepth.layout(SEED, 3, day)
		var noncore_d2: Dictionary = {}
		var core_d3: Dictionary = {}
		var noncore_d3: Dictionary = {}
		for f: Dictionary in d2["finds"]:
			if noncore_d2.is_empty() and not PolarDepth.is_core(str(f["kind"])):
				noncore_d2 = f
		for f: Dictionary in d3["finds"]:
			if core_d3.is_empty() and PolarDepth.is_core(str(f["kind"])):
				core_d3 = f
			elif noncore_d3.is_empty() and not PolarDepth.is_core(str(f["kind"])):
				noncore_d3 = f
		if not noncore_d2.is_empty() and not core_d3.is_empty() and not noncore_d3.is_empty():
			return {
				"day": day,
				"d2": d2,
				"d3": d3,
				"noncore_d2": noncore_d2,
				"core_d3": core_d3,
				"noncore_d3": noncore_d3,
			}
	return {}


func test_change_depth_two_and_three_parity_between_host_and_guest() -> String:
	return _with_polar_coop(5.25, func(host: Node, guest: Node, farm: GameStateScript, guest_farm: GameStateScript) -> String:
		var join_err: String = _sync_guest(farm, guest_farm, true)
		if join_err != "":
			return "Initial FarmSync.join failed: %s" % join_err
		_enter_polar(farm, 1)
		farm.lab_xp = farm.xp_for_level(65)
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1))

		# Gate shut: host and guest get the exact same refusal and depth stays 1.
		var host_shut: String = str(host.commands.execute(HOST, &"change_depth", [2]))
		var guest_shut: String = str(_ask_guest(guest, &"change_depth", [2]))
		if host_shut == "" or host_shut != guest_shut or farm.rover_depth != 1:
			return "Gate refusal mismatch: host='%s' guest='%s' depth=%d." % [host_shut, guest_shut, farm.rover_depth]

		# Gate open, but rover too far from hatch: both refused identically.
		farm.lab_xp = farm.xp_for_level(66)
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1) + Vector3(60.0, 0.0, 0.0))
		var host_far: String = str(host.commands.execute(HOST, &"change_depth", [2]))
		var guest_far: String = str(_ask_guest(guest, &"change_depth", [2]))
		if host_far == "" or host_far != guest_far or farm.rover_depth != 1:
			return "Reach refusal mismatch: host='%s' guest='%s' depth=%d." % [host_far, guest_far, farm.rover_depth]

		# Guest not at the rover's depth cannot move it.
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1))
		farm.player_places[GUEST] = [ZONE, 0]
		var guest_away: String = str(_ask_guest(guest, &"change_depth", [2]))
		if guest_away == "" or farm.rover_depth != 1:
			return "Guest at depth 0 changed depth to %d ('%s')." % [farm.rover_depth, guest_away]

		# Guest descends 1 -> 2 -> 3 through FarmCommands and syncs to guest_farm.
		farm.player_places[GUEST] = [ZONE, 1]
		var g_d2: String = str(_ask_guest(guest, &"change_depth", [2]))
		if g_d2 != "" or farm.rover_depth != 2 or int(farm.deepest_depth.get(ZONE, 0)) != 2:
			return "Guest descent to depth 2 failed: '%s' depth=%d deepest=%s." % [g_d2, farm.rover_depth, farm.deepest_depth.get(ZONE, 0)]
		var sync2: String = _sync_guest(farm, guest_farm, false)
		if sync2 != "" or guest_farm.rover_depth != 2:
			return "Guest copy did not sync depth 2: '%s' depth=%d." % [sync2, guest_farm.rover_depth]

		farm.player_places[GUEST] = [ZONE, 2]
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(2))
		var g_d3: String = str(_ask_guest(guest, &"change_depth", [3]))
		if g_d3 != "" or farm.rover_depth != 3 or int(farm.deepest_depth.get(ZONE, 0)) != 3:
			return "Guest descent to depth 3 failed: '%s' depth=%d deepest=%s." % [g_d3, farm.rover_depth, farm.deepest_depth.get(ZONE, 0)]
		var sync3: String = _sync_guest(farm, guest_farm, false)
		if sync3 != "" or guest_farm.rover_depth != 3:
			return "Guest copy did not sync depth 3: '%s' depth=%d." % [sync3, guest_farm.rover_depth]

		# Way up 3 -> 2 -> 1 is never gated by lab level, for both guest and host.
		farm.lab_xp = farm.xp_for_level(65)
		farm.player_places[GUEST] = [ZONE, 3]
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.ascent_position())
		var g_up2: String = str(_ask_guest(guest, &"change_depth", [2]))
		if g_up2 != "" or farm.rover_depth != 2:
			return "Guest ascent to depth 2 failed: '%s' depth=%d." % [g_up2, farm.rover_depth]
		farm.player_places[HOST] = [ZONE, 2]
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.ascent_position())
		var h_up1: String = str(host.commands.execute(HOST, &"change_depth", [1]))
		if h_up1 != "" or farm.rover_depth != 1:
			return "Host ascent to depth 1 failed: '%s' depth=%d." % [h_up1, farm.rover_depth]

		# Host descends 1 -> 2 -> 3 with the same unlock.
		farm.lab_xp = farm.xp_for_level(66)
		farm.player_places[HOST] = [ZONE, 1]
		for target: int in [2, 3]:
			farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(target - 1))
			var h_down: String = str(host.commands.execute(HOST, &"change_depth", [target]))
			if h_down != "" or farm.rover_depth != target:
				return "Host descent to depth %d failed: '%s' depth=%d." % [target, h_down, farm.rover_depth]
			farm.player_places[HOST] = [ZONE, target]
		return ""
	)


func test_airlock_gates_depths_two_and_three_same_for_host_and_guest() -> String:
	return _with_polar_coop(5.25, func(host: Node, guest: Node, farm: GameStateScript, _guest_farm: GameStateScript) -> String:
		# No rover in Polar Caps: both refused identically.
		var h_none: String = str(host.commands.execute(HOST, &"use_airlock", [ZONE]))
		var g_none: String = str(_ask_guest(guest, &"use_airlock", [ZONE]))
		if h_none != GameStateScript.AIRLOCK_NO_ROVER or g_none != h_none:
			return "Airlock without rover mismatch: host='%s' guest='%s'." % [h_none, g_none]

		farm.rover_zone = ZONE
		farm.rover_lent = true
		farm.lab_xp = farm.xp_for_level(65)

		# Depth 1 is always open even at level 65.
		farm.rover_depth = 1
		var h_d1: String = str(host.commands.execute(HOST, &"use_airlock", [ZONE]))
		var g_d1: String = str(_ask_guest(guest, &"use_airlock", [ZONE]))
		if h_d1 != "" or g_d1 != "" or farm.in_transit_of(HOST) != [ZONE, 1] or farm.in_transit_of(GUEST) != [ZONE, 1]:
			return "Depth 1 airlock failed: host='%s' guest='%s'." % [h_d1, g_d1]

		# Depths 2 and 3 at level 65: both blocked with polar_depth_problem(depth).
		for depth: int in [2, 3]:
			farm._in_transit.clear()
			farm.rover_depth = depth
			var expected: String = farm.polar_depth_problem(depth)
			var h_shut: String = str(host.commands.execute(HOST, &"use_airlock", [ZONE]))
			var g_shut: String = str(_ask_guest(guest, &"use_airlock", [ZONE]))
			if expected == "" or h_shut != expected or g_shut != expected:
				return "Depth %d airlock shut mismatch: expected='%s' host='%s' guest='%s'." % [depth, expected, h_shut, g_shut]
			if not farm.in_transit_of(HOST).is_empty() or not farm.in_transit_of(GUEST).is_empty():
				return "Blocked airlock at depth %d still recorded in_transit." % depth

		# Depths 2 and 3 at level 66: both permitted and recorded in_transit.
		farm.lab_xp = farm.xp_for_level(66)
		for depth: int in [2, 3]:
			farm._in_transit.clear()
			farm.rover_depth = depth
			var h_open: String = str(host.commands.execute(HOST, &"use_airlock", [ZONE]))
			var g_open: String = str(_ask_guest(guest, &"use_airlock", [ZONE]))
			if h_open != "" or g_open != "":
				return "Depth %d airlock open failed: host='%s' guest='%s'." % [depth, h_open, g_open]
			if farm.in_transit_of(HOST) != [ZONE, depth] or farm.in_transit_of(GUEST) != [ZONE, depth]:
				return "Open airlock at depth %d did not record in_transit: host=%s guest=%s." % [depth, farm.in_transit_of(HOST), farm.in_transit_of(GUEST)]
		return ""
	)


func test_guest_cannot_skip_to_depth_three_without_host_unlock() -> String:
	return _with_polar_coop(5.25, func(host: Node, guest: Node, farm: GameStateScript, _guest_farm: GameStateScript) -> String:
		_enter_polar(farm, 1)
		farm.lab_xp = farm.xp_for_level(65)
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1))

		# Cannot jump from 1 to 3 via change_depth, even if unlocked later.
		var g_jump_shut: String = str(_ask_guest(guest, &"change_depth", [3]))
		var h_jump_shut: String = str(host.commands.execute(HOST, &"change_depth", [3]))
		if g_jump_shut == "" or g_jump_shut != h_jump_shut or farm.rover_depth != 1:
			return "Depth 1->3 skip via change_depth was not refused: host='%s' guest='%s' depth=%d." % [h_jump_shut, g_jump_shut, farm.rover_depth]

		# Cannot skip to depth 2 or 3 via report_place while lab gate is shut.
		for depth: int in [2, 3]:
			var expected: String = farm.polar_depth_problem(depth)
			var g_rep: String = str(_ask_guest(guest, &"report_place", [ZONE, depth]))
			var h_rep: String = str(host.commands.execute(HOST, &"report_place", [ZONE, depth]))
			if expected == "" or g_rep != expected or h_rep != expected:
				return "report_place skip to depth %d mismatch: expected='%s' host='%s' guest='%s'." % [depth, expected, h_rep, g_rep]
			if farm.depth_of(GUEST) != 1 or farm.depth_of(HOST) != 1:
				return "Refused report_place changed depth: host=%d guest=%d." % [farm.depth_of(HOST), farm.depth_of(GUEST)]

		# Even if rover/place were at depth 3, take_find is still gated by lab level 66.
		var day: int = GameClock.get_day_index()
		var d3: Dictionary = PolarDepth.layout(SEED, 3, day)
		var f3: Dictionary = (d3["finds"] as Array)[0]
		_enter_polar(farm, 3)
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(d3["grid"], f3["cell"]))
		var g_take_shut: String = str(_ask_guest(guest, &"take_find", [str(f3["id"]), day]))
		var h_take_shut: String = str(host.commands.execute(HOST, &"take_find", [str(f3["id"]), day]))
		if g_take_shut != farm.polar_depth_problem(3) or h_take_shut != g_take_shut:
			return "Depth 3 take_find gate mismatch: host='%s' guest='%s'." % [h_take_shut, g_take_shut]
		if not ZoneDepth.taken_today(farm.finds_taken, ZONE, day).is_empty():
			return "Locked depth 3 take_find recorded a find."

		# Once unlocked (lab level 66), change_depth still forbids 1->3 skip, while report_place permits depth 3.
		farm.lab_xp = farm.xp_for_level(66)
		_enter_polar(farm, 1)
		if str(_ask_guest(guest, &"change_depth", [3])) == "" or farm.rover_depth != 1:
			return "Unlocked guest skipped from depth 1 to 3 via change_depth."
		var g_open_rep: String = str(_ask_guest(guest, &"report_place", [ZONE, 3]))
		if g_open_rep != "" or farm.depth_of(GUEST) != 3:
			return "Unlocked guest report_place to depth 3 failed: '%s' depth=%d." % [g_open_rep, farm.depth_of(GUEST)]
		return ""
	)


func test_take_find_at_depths_two_and_three_coop_credit_no_double_take_and_save_load() -> String:
	var picked: Dictionary = _pick_finds_day()
	if picked.is_empty():
		return "No day in 1..44 had non-core at depth 2 plus core and non-core at depth 3."
	var day: int = int(picked["day"])
	return _with_polar_coop(float(day - 1) + 0.25, func(host: Node, guest: Node, farm: GameStateScript, guest_farm: GameStateScript) -> String:
		var join_err: String = _sync_guest(farm, guest_farm, true)
		if join_err != "":
			return "Initial FarmSync.join failed: %s" % join_err
		farm.lab_xp = farm.xp_for_level(66)

		# --- Depth 2: guest takes a non-core find; host cannot double-take ---
		var d2: Dictionary = picked["d2"]
		var noncore_d2: Dictionary = picked["noncore_d2"]
		var id_d2: String = str(noncore_d2["id"])
		var pay_d2: Dictionary = PolarDepth.reward(str(noncore_d2["kind"]), 2)
		_enter_polar(farm, 2)
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(d2["grid"], noncore_d2["cell"]))
		var cr0: int = farm.credits
		var ore0: int = farm.crystal_ore
		var g_take2: String = str(_ask_guest(guest, &"take_find", [id_d2, day]))
		if g_take2 != "":
			return "Guest depth 2 take_find failed: '%s'." % g_take2
		if farm.credits - cr0 != int(pay_d2.get("credits", 0)) or farm.crystal_ore - ore0 != int(pay_d2.get("crystal_ore", 0)):
			return "Depth 2 reward mismatch: got %d CR %d ore, expected %s." % [farm.credits - cr0, farm.crystal_ore - ore0, pay_d2]
		if not id_d2 in ZoneDepth.taken_today(farm.finds_taken, ZONE, day):
			return "Depth 2 find was not recorded."
		var h_double2: String = str(host.commands.execute(HOST, &"take_find", [id_d2, day]))
		if h_double2 == "" or farm.credits - cr0 != int(pay_d2.get("credits", 0)) or farm.crystal_ore - ore0 != int(pay_d2.get("crystal_ore", 0)):
			return "Host double-took guest's depth 2 find: '%s'." % h_double2

		# --- Depth 3: guest takes a core (credited to guest); host takes non-core; no double-take ---
		var d3: Dictionary = picked["d3"]
		var core_d3: Dictionary = picked["core_d3"]
		var noncore_d3: Dictionary = picked["noncore_d3"]
		var core_id_d3: String = str(core_d3["id"])
		var noncore_id_d3: String = str(noncore_d3["id"])
		_enter_polar(farm, 3)
		farm.ice_cores_held = 0
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(d3["grid"], core_d3["cell"]))
		var g_core: String = str(_ask_guest(guest, &"take_find", [core_id_d3, day]))
		if g_core != GameStateScript.ICE_CORE_TAKEN_REPLY:
			return "Guest depth 3 core failed: '%s'." % g_core
		if farm.ice_cores_held != 1:
			return "Guest depth 3 core did not enter cold box (%d)." % farm.ice_cores_held
		if farm.action_count(GameStateScript.ICE_CORE_TAKEN_COUNT, GUEST) != 1 or farm.action_count(GameStateScript.ICE_CORE_TAKEN_COUNT, HOST) != 0:
			return "Depth 3 core was not credited to guest alone: guest=%d host=%d." % [
				farm.action_count(GameStateScript.ICE_CORE_TAKEN_COUNT, GUEST),
				farm.action_count(GameStateScript.ICE_CORE_TAKEN_COUNT, HOST)]
		var h_double_core: String = str(host.commands.execute(HOST, &"take_find", [core_id_d3, day]))
		if h_double_core == "" or farm.ice_cores_held != 1:
			return "Host double-took guest's depth 3 core: '%s'." % h_double_core

		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(d3["grid"], noncore_d3["cell"]))
		var cr1: int = farm.credits
		var ore1: int = farm.crystal_ore
		var pay_d3: Dictionary = PolarDepth.reward(str(noncore_d3["kind"]), 3)
		var h_take3: String = str(host.commands.execute(HOST, &"take_find", [noncore_id_d3, day]))
		if h_take3 != "":
			return "Host depth 3 take_find failed: '%s'." % h_take3
		if farm.credits - cr1 != int(pay_d3.get("credits", 0)) or farm.crystal_ore - ore1 != int(pay_d3.get("crystal_ore", 0)):
			return "Depth 3 reward mismatch: got %d CR %d ore, expected %s." % [farm.credits - cr1, farm.crystal_ore - ore1, pay_d3]
		var g_double3: String = str(_ask_guest(guest, &"take_find", [noncore_id_d3, day]))
		if g_double3 == "" or farm.credits - cr1 != int(pay_d3.get("credits", 0)) or farm.crystal_ore - ore1 != int(pay_d3.get("crystal_ore", 0)):
			return "Guest double-took host's depth 3 find: '%s'." % g_double3

		# Sync check on guest_farm.
		var sync_err: String = _sync_guest(farm, guest_farm, false)
		if sync_err != "":
			return "FarmSync.update failed: %s" % sync_err
		for expected_id: String in [id_d2, core_id_d3, noncore_id_d3]:
			if not expected_id in ZoneDepth.taken_today(guest_farm.finds_taken, ZONE, day):
				return "Guest copy missing taken find %s." % expected_id

		# --- Save / load: farm_to_dict -> farm_dict_problem -> put_farm (binary, no JSON) ---
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var back: GameStateScript = GameStateScript.new()
		back.build_registry()
		var dict_err: String = back.farm_dict_problem(saved)
		if dict_err != "":
			back.free()
			return "farm_dict_problem refused saved state: %s" % dict_err
		back.put_farm(saved)
		var taken_after: Array = ZoneDepth.taken_today(back.finds_taken, ZONE, day)
		var ok_state: bool = (
			id_d2 in taken_after
			and core_id_d3 in taken_after
			and noncore_id_d3 in taken_after
			and back.ice_cores_held == farm.ice_cores_held
			and back.credits == farm.credits
			and back.crystal_ore == farm.crystal_ore
			and back.action_count(GameStateScript.ICE_CORE_TAKEN_COUNT, GUEST) == 1
		)
		if not ok_state:
			back.free()
			return "Saved state did not survive put_farm: taken=%s cores=%d cr=%d ore=%d guest_cores=%d." % [
				taken_after, back.ice_cores_held, back.credits, back.crystal_ore,
				back.action_count(GameStateScript.ICE_CORE_TAKEN_COUNT, GUEST)]
		_enter_polar(back, 3)
		back.rover_transforms[back.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(d3["grid"], core_d3["cell"]))
		var post_guest_core: String = back.take_find(core_id_d3, day, GUEST)
		var post_host_core: String = back.take_find(core_id_d3, day, HOST)
		back.free()
		if post_guest_core == "" or post_host_core == "":
			return "Loaded farm allowed double-take of depth 3 core: guest='%s' host='%s'." % [post_guest_core, post_host_core]
		return ""
	)
