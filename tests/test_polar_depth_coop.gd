extends "res://tests/coop_net.gd"
## Polar Caps depths 2-3 co-op parity (slice 176): host versus guest for
## change_depth, airlock/presence gates, depth-3 skip prevention, and take_find
## with save/load round-trip.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")

const HOST := "player_1"
const GUEST := "player_2"
const SEED := 424242
const ZONE: String = PolarDepth.ZONE
# The exact refusals (pinned so a shared but wrong failure cannot pass).
const SKIP_TEXT: String = "There is no way there from here."
const REACH_TEXT: String = "The rover is too far from that."
const NOT_WITH_ROVER_TEXT: String = "Only someone with the rover can take it up or down."
const TAKEN_TEXT: String = "That has been taken already."

var _syncs: Array[Node] = []
var _hooks: Array = []  # [session, Callable] of each guest wrapper on state_received
var _sync_events: Array = []


## A CoopSync on `session`. A guest's copy is applied with FarmCommands.guest true only for that
## call (as in the game), so the host half of the test never runs under the guest flag.
func _sync(session: Node, tag: String) -> Node:
	var sync: Node = SyncScript.new()
	sync.start(session, session.commands.state)
	sync.stopped.connect(func(text: String) -> void: _sync_events.append("%s stopped: %s" % [tag, text]))
	if tag == "guest":
		sync.farm_ready.connect(func() -> void: _sync_events.append("guest ready"))
		if not session.state_received.is_connected(sync._on_state_received):
			_sync_events.append("guest hook: CoopSync.start no longer connects _on_state_received to state_received")
		else:
			session.state_received.disconnect(sync._on_state_received)
			var hook: Callable = func(data: Dictionary) -> void:
				if not is_instance_valid(sync):
					return
				var held: bool = FarmCommands.guest
				FarmCommands.guest = true
				sync._on_state_received(data)
				FarmCommands.guest = held
			session.state_received.connect(hook)
			_hooks.append([session, hook])
	_syncs.append(sync)
	return sync


func _with_polar_coop(elapsed: float, body: Callable) -> String:
	var held_clock: float = GameClock.elapsed_days
	var held_speed: float = GameClock.seconds_per_day
	var held_paused: bool = GameClock.paused
	var held_guest: bool = FarmCommands.guest
	var held_farm_open: bool = SaveGame.farm_open
	var held_players: Array[String] = CoopSession.players.duplicate()
	var held_local: String = GameState.local_player_id
	var held_seed: int = GameState.world_seed
	var held_rng: int = GameState.rng.state
	_sync_events.clear()
	GameClock.elapsed_days = elapsed
	GameState.set_world_seed(SEED)
	var host: Node = _host()
	_sync(host, "host")
	var farm: GameStateScript = host.commands.state
	farm.build_registry()
	farm.set_world_seed(SEED)
	farm.local_player_id = HOST
	var guest: Node = _session()
	_sync(guest, "guest")
	guest.join(LOCAL, host.port())
	var problem: String = ""
	if _until(func() -> bool: return _sync_events.has("guest ready")):
		# ZonePresence checks the sender against CoopSession.players (report_place).
		CoopSession.players.assign(host.players)
		var guest_farm: GameStateScript = guest.commands.state
		if guest_farm == farm or guest_farm == GameState:
			problem = "The guest's farm must be its own object, not the host's or the autoload."
		elif guest_farm.rover_depth != 0:
			problem = "Guest farm should start at rover depth 0, not %d." % guest_farm.rover_depth
		else:
			problem = str(body.call(host, guest, farm, guest_farm))
		if problem == "":
			for event: Variant in _sync_events:
				if str(event) != "guest ready":
					problem = "CoopSync reported: %s" % [_sync_events]
					break
	else:
		problem = "Initial CoopSync loopback join failed: %s" % [_sync_events]
	# Unhook the guest wrapper first (it belongs to this script, not the sync), then free the syncs.
	for entry: Array in _hooks:
		var hooked: Node = entry[0]
		if is_instance_valid(hooked) and hooked.state_received.is_connected(entry[1]):
			hooked.state_received.disconnect(entry[1])
	_hooks.clear()
	for sync: Node in _syncs:
		sync.free()
	_syncs.clear()
	_sync_events.clear()
	problem = _finish(problem)
	GameClock.elapsed_days = held_clock
	GameClock.seconds_per_day = held_speed
	GameClock.paused = held_paused
	FarmCommands.guest = held_guest
	SaveGame.farm_open = held_farm_open
	CoopSession.players.assign(held_players)
	GameState.local_player_id = held_local
	GameState.set_world_seed(held_seed)
	GameState.rng.state = held_rng
	return problem


func _ask_guest(guest: Node, action: StringName, arguments: Array = []) -> Variant:
	var got: Array = _request(guest, action, arguments)
	if not _until(func() -> bool: return not got.is_empty()):
		return "__TIMEOUT__"
	return got[0]


## True when `who` is recorded in transit to [ZONE, depth] (compared element by element:
## the zone may be stored as a StringName).
func _transit_is(farm: GameStateScript, who: String, depth: int) -> bool:
	var transit: Array = farm.in_transit_of(who)
	return transit.size() == 2 and str(transit[0]) == ZONE and int(transit[1]) == depth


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
		_enter_polar(farm, 1)
		farm.lab_xp = farm.xp_for_level(65)
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1))

		# Gate shut: host and guest get the exact same refusal and depth stays 1.
		var host_shut: String = str(host.commands.execute(HOST, &"change_depth", [2]))
		var guest_shut: String = str(_ask_guest(guest, &"change_depth", [2]))
		var shut_text: String = farm.polar_depth_problem(2)
		if shut_text == "" or host_shut != shut_text or guest_shut != shut_text or farm.rover_depth != 1:
			return "Gate refusal mismatch: expected='%s' host='%s' guest='%s' depth=%d." % [shut_text, host_shut, guest_shut, farm.rover_depth]

		# Gate open, but rover too far from hatch: both refused identically.
		farm.lab_xp = farm.xp_for_level(66)
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1) + Vector3(60.0, 0.0, 0.0))
		var host_far: String = str(host.commands.execute(HOST, &"change_depth", [2]))
		var guest_far: String = str(_ask_guest(guest, &"change_depth", [2]))
		if host_far != REACH_TEXT or guest_far != REACH_TEXT or farm.rover_depth != 1:
			return "Reach refusal mismatch: host='%s' guest='%s' depth=%d (want '%s')." % [host_far, guest_far, farm.rover_depth, REACH_TEXT]

		# Guest not at the rover's depth cannot move it.
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1))
		farm.player_places[GUEST] = [ZONE, 0]
		var guest_away: String = str(_ask_guest(guest, &"change_depth", [2]))
		if guest_away != NOT_WITH_ROVER_TEXT or farm.rover_depth != 1:
			return "Guest at depth 0 got '%s' (want '%s'), rover depth=%d." % [guest_away, NOT_WITH_ROVER_TEXT, farm.rover_depth]

		# Guest descends 1 -> 2 -> 3 through FarmCommands and syncs to guest_farm.
		farm.player_places[GUEST] = [ZONE, 1]
		var g_d2: String = str(_ask_guest(guest, &"change_depth", [2]))
		if g_d2 != "" or farm.rover_depth != 2 or int(farm.deepest_depth.get(ZONE, 0)) != 2:
			return "Guest descent to depth 2 failed: '%s' depth=%d deepest=%s." % [g_d2, farm.rover_depth, farm.deepest_depth.get(ZONE, 0)]
		# change_depth moves the rover only: each player's own place follows by their report_place.
		if farm.depth_of(GUEST) != 1:
			return "change_depth moved the guest's own place to %d." % farm.depth_of(GUEST)
		if not _until(func() -> bool: return guest_farm.rover_depth == 2):
			return "Guest copy did not sync depth 2 over loopback: depth=%d." % guest_farm.rover_depth

		farm.player_places[GUEST] = [ZONE, 2]
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(2))
		var g_d3: String = str(_ask_guest(guest, &"change_depth", [3]))
		if g_d3 != "" or farm.rover_depth != 3 or int(farm.deepest_depth.get(ZONE, 0)) != 3:
			return "Guest descent to depth 3 failed: '%s' depth=%d deepest=%s." % [g_d3, farm.rover_depth, farm.deepest_depth.get(ZONE, 0)]
		if not _until(func() -> bool: return guest_farm.rover_depth == 3):
			return "Guest copy did not sync depth 3 over loopback: depth=%d." % guest_farm.rover_depth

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
		if h_d1 != "" or g_d1 != "" or not _transit_is(farm, HOST, 1) or not _transit_is(farm, GUEST, 1):
			return "Depth 1 airlock failed: host='%s' guest='%s' transit host=%s guest=%s." % [h_d1, g_d1, farm.in_transit_of(HOST), farm.in_transit_of(GUEST)]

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
			if not _transit_is(farm, HOST, depth) or not _transit_is(farm, GUEST, depth):
				return "Open airlock at depth %d did not record in_transit: host=%s guest=%s." % [depth, farm.in_transit_of(HOST), farm.in_transit_of(GUEST)]
		return ""
	)


func _pick_depth3_find_day() -> int:
	for day: int in range(1, 45):
		if not (PolarDepth.layout(SEED, 3, day)["finds"] as Array).is_empty():
			return day
	return 0


func test_guest_cannot_skip_to_depth_three_without_host_unlock() -> String:
	var find_day: int = _pick_depth3_find_day()
	if find_day == 0:
		return "No day in 1..44 had a find at depth 3."
	return _with_polar_coop(float(find_day - 1) + 0.25, func(host: Node, guest: Node, farm: GameStateScript, _guest_farm: GameStateScript) -> String:
		if GameClock.get_day_index() != find_day:
			return "Clock is on day %d, expected %d." % [GameClock.get_day_index(), find_day]
		_enter_polar(farm, 1)
		farm.lab_xp = farm.xp_for_level(65)
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1))

		# Cannot jump from 1 to 3 via change_depth (the step check comes before the lab gate).
		var g_jump_shut: String = str(_ask_guest(guest, &"change_depth", [3]))
		var h_jump_shut: String = str(host.commands.execute(HOST, &"change_depth", [3]))
		if g_jump_shut != SKIP_TEXT or h_jump_shut != SKIP_TEXT or farm.rover_depth != 1:
			return "Depth 1->3 skip via change_depth was not refused with '%s': host='%s' guest='%s' depth=%d." % [SKIP_TEXT, h_jump_shut, g_jump_shut, farm.rover_depth]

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
		var day: int = find_day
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

		# Once unlocked (lab level 66), host and guest are still refused the 1->3 skip. The rover is
		# put back at the depth 1 hatch, so the step rule (not the hatch reach or the lab gate) is what refuses.
		farm.lab_xp = farm.xp_for_level(66)
		_enter_polar(farm, 1)
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ZoneDepth.descent_position(1))
		var g_jump_open: String = str(_ask_guest(guest, &"change_depth", [3]))
		var h_jump_open: String = str(host.commands.execute(HOST, &"change_depth", [3]))
		if g_jump_open != SKIP_TEXT or h_jump_open != SKIP_TEXT or farm.rover_depth != 1:
			return "Unlocked 1->3 skip was not refused with '%s': host='%s' guest='%s' depth=%d." % [SKIP_TEXT, h_jump_open, g_jump_open, farm.rover_depth]
		# And the one-step descent is open to both from the same spot (the refusal above is the skip, not a shut gate).
		var g_step: String = str(_ask_guest(guest, &"change_depth", [2]))
		if g_step != "" or farm.rover_depth != 2:
			return "Unlocked guest step 1->2 failed: '%s' depth=%d." % [g_step, farm.rover_depth]
		# A place report is only a presence claim: it never moves the rover or the deepest depth.
		var deepest_before: int = int(farm.deepest_depth.get(ZONE, 0))
		_enter_polar(farm, 1)
		var g_open_rep: String = str(_ask_guest(guest, &"report_place", [ZONE, 3]))
		if g_open_rep == "__TIMEOUT__":
			return "Unlocked report_place never reached the host."
		if farm.rover_depth != 1 or int(farm.deepest_depth.get(ZONE, 0)) != deepest_before:
			return "report_place ('%s') moved the rover to %d or deepest to %s." % [g_open_rep, farm.rover_depth, farm.deepest_depth.get(ZONE, 0)]
		return ""
	)


func test_take_find_at_depths_two_and_three_coop_credit_no_double_take_and_save_load() -> String:
	var picked: Dictionary = _pick_finds_day()
	if picked.is_empty():
		return "No day in 1..44 had non-core at depth 2 plus core and non-core at depth 3."
	var day: int = int(picked["day"])
	return _with_polar_coop(float(day - 1) + 0.25, func(host: Node, guest: Node, farm: GameStateScript, guest_farm: GameStateScript) -> String:
		if GameClock.get_day_index() != day:
			return "Clock is on day %d, expected %d." % [GameClock.get_day_index(), day]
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
		if h_double2 != TAKEN_TEXT or farm.credits - cr0 != int(pay_d2.get("credits", 0)) or farm.crystal_ore - ore0 != int(pay_d2.get("crystal_ore", 0)):
			return "Host double-take of guest's depth 2 find got '%s' (want '%s')." % [h_double2, TAKEN_TEXT]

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
		if h_double_core != TAKEN_TEXT or farm.ice_cores_held != 1 or farm.action_count(GameStateScript.ICE_CORE_TAKEN_COUNT, HOST) != 0:
			return "Host double-take of guest's depth 3 core got '%s' (want '%s'), cores=%d." % [h_double_core, TAKEN_TEXT, farm.ice_cores_held]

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
		if g_double3 != TAKEN_TEXT or farm.credits - cr1 != int(pay_d3.get("credits", 0)) or farm.crystal_ore - ore1 != int(pay_d3.get("crystal_ore", 0)):
			return "Guest double-take of host's depth 3 find got '%s' (want '%s')." % [g_double3, TAKEN_TEXT]

		# Loopback sync check on guest_farm, polled: the last command may have been a refusal.
		for expected_id: String in [id_d2, core_id_d3, noncore_id_d3]:
			if not _until(func() -> bool: return expected_id in ZoneDepth.taken_today(guest_farm.finds_taken, ZONE, day)):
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
		var back_cores: int = back.ice_cores_held
		var back_host_count: int = back.action_count(GameStateScript.ICE_CORE_TAKEN_COUNT, HOST)
		var back_guest_count: int = back.action_count(GameStateScript.ICE_CORE_TAKEN_COUNT, GUEST)
		back.free()
		if post_guest_core != TAKEN_TEXT or post_host_core != TAKEN_TEXT or back_cores != 1 or back_host_count != 0 or back_guest_count != 1:
			return "Loaded farm double-take of depth 3 core: guest='%s' host='%s' (want '%s') cores=%d host_count=%d guest_count=%d." % [post_guest_core, post_host_core, TAKEN_TEXT, back_cores, back_host_count, back_guest_count]
		return ""
	)
