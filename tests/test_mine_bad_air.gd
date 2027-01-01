extends RefCounted
## Slice 184: Abandoned Colony Mine "bad air" hazard:
## deterministic pockets, never in a rockfall room, air refusal & 15-min lockout,
## fan purchase & clearing (per depth, per day), save round-trip, FarmSync,
## guest command path, and combined MineAmbience lamp dimming.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const SessionScript: GDScript = preload("res://scripts/autoload/CoopSession.gd")
const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const ProfileScript: GDScript = preload("res://scripts/autoload/CoopProfile.gd")
const HOST := "player_1"
const GUEST := "player_2"
const SEED := 424242
const ZONE := "colony_mine"
const LOCAL := "127.0.0.1"


class _NoBeds:
	extends RefCounted
	var put_to_bed: Array[String] = []

	func recall_to_bed(player_id: String) -> void:
		put_to_bed.append(player_id)


func _state(level: int = 24, lift3: bool = true) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	gs.lab_xp = gs.xp_for_level(level)
	gs.credits = 500
	gs.crystal_ore = 20
	if lift3:
		gs.lifts_repaired = { ZONE: [3] }
	return gs


func _at(elapsed: float, body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = elapsed
	var out: Variant = body.call()
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


func _rover_at(gs: GameStateScript, depth: int, at: Vector3) -> void:
	gs.rover_zone = ZONE
	gs.rover_lent = true
	gs.rover_depth = depth
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	gs.player_places[HOST] = [ZONE, depth]


## First day >= `from_day` where `depth` has a bad-air pocket, or -1.
func _day_with_pocket(depth: int, from_day: int = 1) -> int:
	for day: int in range(from_day, from_day + 40):
		var data: Dictionary = MineDepth.layout(SEED, depth, day)
		if not (data.get("bad_air", {}) as Dictionary).is_empty() and not _pocket_find(data).is_empty() and not _clear_find(data).is_empty():
			return day
	return -1


## First find inside the pocket room, or {} if none.
func _pocket_find(data: Dictionary) -> Dictionary:
	var pocket: Dictionary = data.get("bad_air", {})
	if pocket.is_empty():
		return {}
	for find: Dictionary in data.get("finds", []):
		if int(find["room"]) == int(pocket["room"]):
			return find
	return {}


## First find outside the pocket room and outside any rockfall room, or {}.
func _clear_find(data: Dictionary) -> Dictionary:
	var pocket: Dictionary = data.get("bad_air", {})
	var air_room: int = int(pocket.get("room", -2))
	for find: Dictionary in data.get("finds", []):
		var room: int = int(find["room"])
		if room == air_room:
			continue
		var blocked: bool = false
		for fall: Dictionary in data.get("rockfalls", []):
			blocked = blocked or int(fall["room"]) == room
		if not blocked:
			return find
	return {}


func test_pocket_determinism_odds_and_never_in_rockfall_room() -> String:
	for depth: int in range(1, MineDepth.MAX_DEPTH + 1):
		var hits: int = 0
		var days: int = 40
		for day: int in range(1, days + 1):
			var a: Dictionary = MineDepth.layout(SEED, depth, day)
			var b: Dictionary = MineDepth.layout(SEED, depth, day)
			if var_to_str(a.get("bad_air")) != var_to_str(b.get("bad_air")):
				return "Depth %d day %d bad_air is not deterministic." % [depth, day]
			var pocket: Dictionary = a.get("bad_air", {})
			if depth == MineDepth.ALL_BLOCKED_AT:
				if not pocket.is_empty():
					return "Depth %d day %d placed bad air when every room is blocked." % [depth, day]
				continue
			if not pocket.is_empty():
				hits += 1
				var air_room: int = int(pocket["room"])
				for fall: Dictionary in a.get("rockfalls", []):
					if int(fall["room"]) == air_room:
						return "Depth %d day %d bad air landed in rockfall room %d." % [depth, day, air_room]
		if depth <= 2 and (hits == 0 or hits == days):
			return "Depth %d odds look wrong: %d/%d days had bad air." % [depth, hits, days]
		if depth >= MineDepth.AIR_DEEP_FROM and depth < MineDepth.ALL_BLOCKED_AT and hits != days:
			return "Depth %d should have bad air every day, got %d/%d." % [depth, hits, days]
	return ""


func test_air_refusal_sets_lockout_and_expires_after_fifteen_minutes() -> String:
	var day: int = _day_with_pocket(1)
	if day < 0:
		return "No bad-air pocket found at depth 1."
	var data: Dictionary = MineDepth.layout(SEED, 1, day)
	var p_find: Dictionary = _pocket_find(data)
	var c_find: Dictionary = _clear_find(data)
	if p_find.is_empty() or c_find.is_empty():
		return "Need both pocket and clear finds on day %d." % day
	var problems: Array[String] = []
	var start: float = float(day - 1) + 0.25
	var run: String = _at(start, func() -> String:
		var gs: GameStateScript = _state()
		_rover_at(gs, 1, TunnelRock.at_in(data["grid"], p_find["cell"]))
		var refused: String = gs.take_find(str(p_find["id"]), day, HOST)
		if refused != MineDepth.AIR_REFUSAL_TEXT:
			problems.append("Expected air refusal, got '%s'." % refused)
		if not gs.bad_air_until.has(HOST):
			problems.append("Air refusal did not set bad_air_until.")
		_rover_at(gs, 1, TunnelRock.at_in(data["grid"], c_find["cell"]))
		var locked: String = gs.take_find(str(c_find["id"]), day, HOST)
		if not locked.begins_with("Still catching your breath ("):
			problems.append("Clear find during lockout returned '%s'." % locked)
		# 14 minutes later: still locked out (1 minute left).
		GameClock.elapsed_days = start + 14.0 / 1440.0
		var almost: String = gs.take_find(str(c_find["id"]), day, HOST)
		if almost != "Still catching your breath (1 minute).":
			problems.append("At 14 min expected 1 minute left, got '%s'." % almost)
		# 15 minutes later: lockout expired, find succeeds.
		GameClock.elapsed_days = start + 15.0 / 1440.0
		var ok: String = gs.take_find(str(c_find["id"]), day, HOST)
		if ok != "":
			problems.append("After 15 min lockout should expire, got '%s'." % ok)
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_lockout_clears_on_leaving_mine_recall_and_morning() -> String:
	var day: int = _day_with_pocket(1)
	if day < 0:
		return "No bad-air day with both finds at depth 1."
	var data: Dictionary = MineDepth.layout(SEED, 1, day)
	var p_find: Dictionary = _pocket_find(data)
	var problems: Array[String] = []
	var start: float = float(day - 1) + 0.25
	var run: String = _at(start, func() -> String:
		# 1) Leaving the Mine clears lockout.
		var gs: GameStateScript = _state()
		_rover_at(gs, 1, TunnelRock.at_in(data["grid"], p_find["cell"]))
		gs.take_find(str(p_find["id"]), day, HOST)
		if not gs.bad_air_until.has(HOST):
			problems.append("Setup: lockout not set.")
		gs._set_place(HOST, ZonePresence.DOME, 0)
		if gs.bad_air_until.has(HOST):
			problems.append("Leaving the Mine did not clear bad_air_until.")
		# 2) 06:00 clears lockout.
		_rover_at(gs, 1, TunnelRock.at_in(data["grid"], p_find["cell"]))
		if gs.take_find(str(p_find["id"]), day, HOST) != MineDepth.AIR_REFUSAL_TEXT or not gs.bad_air_until.has(HOST):
			problems.append("Setup 2: lockout not set again.")
		gs._on_day_started(day + 1)
		if not gs.bad_air_until.is_empty():
			problems.append("06:00 did not clear bad_air_until.")
		# 3) 02:00 recall clears lockout.
		_rover_at(gs, 1, TunnelRock.at_in(data["grid"], p_find["cell"]))
		if gs.take_find(str(p_find["id"]), day, HOST) != MineDepth.AIR_REFUSAL_TEXT or not gs.bad_air_until.has(HOST):
			problems.append("Setup 3: lockout not set again.")
		gs.recall_beds = _NoBeds.new()
		gs.recall_in_tunnels = func() -> bool: return true
		GameClock.elapsed_days = TunnelRecall.at_hour(day, 2.0)
		gs._tick_recall()
		if not gs.bad_air_until.is_empty():
			problems.append("02:00 recall did not clear bad_air_until.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_fan_buy_wallet_place_and_refusals() -> String:
	var problems: Array[String] = []
	var run: String = _at(10.5, func() -> String:
		var gs: GameStateScript = _state()
		gs.credits = MineDepth.FAN_COST_CREDITS + 5
		_rover_at(gs, 0, MineDepth.crate_position())
		if gs.buy_mine_fan(HOST) != "" or gs.mine_fans != 1 or gs.credits != 5:
			problems.append("Valid fan buy failed (%d fans, %d CR)." % [gs.mine_fans, gs.credits])
		if gs.buy_mine_fan(HOST) == "" or gs.mine_fans != 1 or gs.credits != 5:
			problems.append("Fan sold with insufficient credits.")
		gs.credits = 500
		_rover_at(gs, 0, MineDepth.crate_position() + Vector3(30.0, 0.0, 0.0))
		if gs.buy_mine_fan(HOST) == "" or gs.mine_fans != 1:
			problems.append("Fan sold far from crate.")
		_rover_at(gs, 1, MineDepth.crate_position())
		if gs.buy_mine_fan(HOST) == "" or gs.mine_fans != 1:
			problems.append("Fan sold below hub.")
		_rover_at(gs, 0, MineDepth.crate_position())
		gs.mine_fans = MineDepth.MAX_FANS
		if gs.buy_mine_fan(HOST) == "":
			problems.append("Fan sold past MAX_FANS.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_clear_bad_air_refusals_and_per_depth_day_scope() -> String:
	var day: int = _day_with_pocket(1)
	var data1: Dictionary = MineDepth.layout(SEED, 1, day)
	var pocket1: Dictionary = data1["bad_air"]
	var p_find1: Dictionary = _pocket_find(data1)
	if p_find1.is_empty():
		return "No pocket find at depth 1."
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		var edge: Vector3 = MineDepth.pocket_position(pocket1)
		_rover_at(gs, 1, edge)
		if gs.clear_bad_air(str(pocket1["id"]), day, HOST) == "":
			problems.append("Cleared pocket with no fans.")
		gs.mine_fans = 2
		if gs.clear_bad_air(str(pocket1["id"]), day - 1, HOST) == "":
			problems.append("Cleared pocket with stale layout_day.")
		if gs.clear_bad_air("a9", day, HOST) == "":
			problems.append("Cleared non-existent pocket.")
		_rover_at(gs, 1, edge + Vector3(30.0, 0.0, 0.0))
		if gs.clear_bad_air(str(pocket1["id"]), day, HOST) == "" or gs.mine_fans != 2:
			problems.append("Cleared pocket from too far.")
		_rover_at(gs, 1, edge)
		if gs.clear_bad_air(str(pocket1["id"]), day, HOST) != "" or gs.mine_fans != 1:
			problems.append("Failed to clear pocket with fan in reach.")
		if gs.clear_bad_air(str(pocket1["id"]), day, HOST) == "" or gs.mine_fans != 1:
			problems.append("Cleared same pocket twice.")
		# Find in cleared pocket is now takeable today.
		_rover_at(gs, 1, TunnelRock.at_in(data1["grid"], p_find1["cell"]))
		if gs.take_find(str(p_find1["id"]), day, HOST) != "":
			problems.append("Find in cleared pocket was still refused.")
		# Depth 3 is still uncleared (per-depth storage).
		if not MineDepth.air_cleared_today(gs.air_cleared, day, 3).is_empty():
			problems.append("Clearing depth 1 also cleared depth 3.")
		# Next day resets.
		if not MineDepth.air_cleared_today(gs.air_cleared, day + 1, 1).is_empty():
			problems.append("Clearing persisted into next day.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_save_round_trip_and_bad_air_until_not_saved() -> String:
	var day: int = 4
	var problems: Array[String] = []
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		gs.mine_fans = 3
		gs.air_cleared = ZoneDepth.with_taken(gs.air_cleared, ZONE, day, MineDepth.storage_id(2, "a0"))
		gs.bad_air_until[HOST] = float(day - 1) + 0.5
		var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		if saved.has("bad_air_until"):
			problems.append("bad_air_until must NOT be in farm_to_dict().")
		var back: GameStateScript = _state()
		if back.farm_from_dict(saved) != "":
			problems.append("Saved farm was refused.")
		if back.mine_fans != 3 or MineDepth.air_cleared_today(back.air_cleared, day, 2) != ["a0"]:
			problems.append("mine_fans or air_cleared did not survive save round-trip.")
		if not back.bad_air_until.is_empty():
			problems.append("bad_air_until was not empty after load.")
		var bad_fans: Dictionary = gs.farm_to_dict()
		bad_fans["mine_fans"] = -1
		if gs.farm_dict_problem(bad_fans) == "":
			problems.append("Negative mine_fans was accepted.")
		var bad_air: Dictionary = gs.farm_to_dict()
		bad_air["air_cleared"] = { ZONE: { "day": day, "ids": ["a9"] } }
		if gs.farm_dict_problem(bad_air) == "":
			problems.append("Invalid air_cleared id was accepted.")
		back.free()
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_farmsync_and_guest_command_path() -> String:
	for action: StringName in [&"buy_mine_fan", &"clear_bad_air"]:
		if not action in FarmCommands.ACTIONS or not action in FarmCommands.BELOW_ONLY:
			return "%s missing from FarmCommands lists." % action
	for field: String in ["mine_fans", "air_cleared"]:
		if not field in FarmSync.SHOWN_BY[&"mine_changed"]:
			return "%s missing from FarmSync.SHOWN_BY[mine_changed]." % field
	var day: int = _day_with_pocket(1)
	var data: Dictionary = MineDepth.layout(SEED, 1, day)
	var pocket: Dictionary = data["bad_air"]
	var held_guest: bool = FarmCommands.guest
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var host: GameStateScript = _state()
		var guest: GameStateScript = _state()
		guest.local_player_id = GUEST
		var commands: Node = CommandsScript.new()
		commands.state = host
		host.credits = 100
		_rover_at(host, 0, MineDepth.crate_position())
		host.player_places[GUEST] = [ZONE, 0]
		if commands.execute(GUEST, &"buy_mine_fan", []) != "" or host.mine_fans != 1:
			problems.append("Guest buy_mine_fan failed.")
		_rover_at(host, 1, MineDepth.pocket_position(pocket))
		host.player_places[GUEST] = [ZONE, 1]
		if commands.execute(GUEST, &"clear_bad_air", [str(pocket["id"]), day]) != "" or host.mine_fans != 0:
			problems.append("Guest clear_bad_air failed.")
		host.bad_air_until[GUEST] = GameClock.elapsed_days + 0.01
		FarmCommands.guest = true
		if FarmSync.join(FarmSync.capture(host), guest) != "":
			problems.append("FarmSync.join failed.")
		if guest.mine_fans != 0 or MineDepth.air_cleared_today(guest.air_cleared, day, 1) != ["a0"] or not guest.bad_air_until.has(GUEST):
			problems.append("Late-joiner did not receive fans, air_cleared, or bad_air_until.")
		FarmCommands.guest = false
		host.mine_fans = 2
		var heard: Array[int] = [0]
		guest.mine_changed.connect(func() -> void: heard[0] += 1)
		FarmCommands.guest = true
		if FarmSync.update(FarmSync.capture(host), guest) != "" or guest.mine_fans != 2 or heard[0] < 1:
			problems.append("FarmSync.update did not sync mine_fans or emit mine_changed.")
		FarmCommands.guest = false
		commands.free()
		host.free()
		guest.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_scene_set_bad_air_changes_ambience() -> String:
	var day: int = _day_with_pocket(1)
	if day < 0:
		return "No bad-air pocket found at depth 1."
	var held_days: float = GameClock.elapsed_days
	var held_seed: int = GameState.world_seed
	var held_zone: String = GameState.rover_zone
	var held_depth: int = GameState.rover_depth
	var held_lent: bool = GameState.rover_lent
	var held_lights: bool = GameState.rover_lights
	var held_air: Dictionary = GameState.air_cleared.duplicate(true)
	var held_local_zone: String = ZoneDepth.local_zone
	var held_local_depth: int = ZoneDepth.local_depth
	var held_local_layout: Dictionary = ZoneDepth.local_layout.duplicate(true)
	var held_arrive: bool = ZoneDepth.arrive_pending

	GameClock.elapsed_days = float(day - 1) + 0.25
	GameState.set_world_seed(SEED)
	GameState.rover_zone = ZONE
	GameState.rover_depth = 1
	GameState.rover_lent = true
	GameState.rover_lights = true
	GameState.air_cleared = {}
	var layout: Dictionary = MineDepth.layout(SEED, 1, day)
	ZoneDepth.local_zone = ZONE
	ZoneDepth.local_depth = 1
	ZoneDepth.local_layout = layout
	ZoneDepth.arrive_pending = false

	var problem: String = ""
	var packed: PackedScene = load("res://scenes/colony_mine.tscn") as PackedScene
	var scene: ColonyMine = packed.instantiate() as ColonyMine if packed != null else null
	var world: Node3D = null
	if scene == null:
		problem = "Could not load or instantiate colony_mine.tscn."
	else:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		root.add_child(scene)
		world = scene.get_node_or_null("WorldView/WorldViewport/World") as Node3D
	var ambience: MineAmbience = world.get_node_or_null("MineAmbience") as MineAmbience if world != null else null
	var headlights: RoverLights = world.get_node_or_null("Rover/Headlights") as RoverLights if world != null else null
	var rover: RoverController = world.get_node_or_null("Rover") as RoverController if world != null else null
	if problem != "":
		pass
	elif ambience == null or headlights == null or rover == null:
		problem = "ColonyMine missing MineAmbience, Rover, or Headlights."
	else:
		var clear_mult: float = MineAmbience.combined_lamp_multiplier(1, false)
		var air_mult: float = MineAmbience.combined_lamp_multiplier(1, true)
		if is_equal_approx(clear_mult, air_mult):
			problem = "Precondition: bad-air and clear multipliers are equal at depth 1 (%f)." % clear_mult
		var pocket_rect: Rect2i = MineDepth.pocket_rect(ZoneDepth.local_layout)
		var pocket_cells: Array[Vector2i] = ZoneDepth._floor_cells(ZoneDepth.local_layout["grid"], pocket_rect)
		if problem != "":
			pass
		elif pocket_cells.is_empty():
			problem = "Pocket room has no floor cells."
		else:
			var clear_pos: Vector3 = TunnelRock.at_in(ZoneDepth.local_layout["grid"], ZoneDepth.START_CELL)
			var pocket_pos: Vector3 = TunnelRock.at_in(ZoneDepth.local_layout["grid"], pocket_cells[0])
			rover.global_position = clear_pos
			scene._process(0.016)
			if bool(ambience.get("_in_bad_air")):
				problem = "MineAmbience reported bad air outside the pocket."
			elif not is_equal_approx(headlights.depth_dim_multiplier, clear_mult):
				problem = "Outside pocket multiplier was %f, expected %f." % [headlights.depth_dim_multiplier, clear_mult]
			else:
				rover.global_position = pocket_pos
				scene._process(0.016)
				if not bool(ambience.get("_in_bad_air")):
					problem = "MineAmbience did not report bad air inside the pocket."
				elif not is_equal_approx(headlights.depth_dim_multiplier, air_mult):
					problem = "Inside pocket multiplier was %f, expected %f." % [headlights.depth_dim_multiplier, air_mult]
				else:
					var lights: int = 0
					for child: Node in headlights.get_children():
						if child is SpotLight3D:
							lights += 1
						if child is SpotLight3D and not is_equal_approx((child as SpotLight3D).light_energy, RoverLights.ENERGY * air_mult):
							problem = "SpotLight3D energy was %f, expected %f." % [(child as SpotLight3D).light_energy, RoverLights.ENERGY * air_mult]
							break
					if problem == "" and lights == 0:
						problem = "Headlights has no direct SpotLight3D children to check."
				if problem == "":
					rover.global_position = clear_pos
					scene._process(0.016)
					if bool(ambience.get("_in_bad_air")) or not is_equal_approx(headlights.depth_dim_multiplier, clear_mult):
						problem = "Leaving pocket did not restore multiplier to %f (got %f)." % [clear_mult, headlights.depth_dim_multiplier]

	if scene != null:
		if scene.get_parent() != null:
			scene.get_parent().remove_child(scene)
		scene.free()
	GameClock.elapsed_days = held_days
	GameState.set_world_seed(held_seed)
	GameState.rover_zone = held_zone
	GameState.rover_depth = held_depth
	GameState.rover_lent = held_lent
	GameState.rover_lights = held_lights
	GameState.air_cleared = held_air
	ZoneDepth.local_zone = held_local_zone
	ZoneDepth.local_depth = held_local_depth
	ZoneDepth.local_layout = held_local_layout
	ZoneDepth.arrive_pending = held_arrive
	return problem


func _new_loopback_session(sessions: Array[Node]) -> Node:
	var session: Node = SessionScript.new()
	session.commands = CommandsScript.new()
	session.commands.state = GameStateScript.new()
	session.commands.state.build_registry()
	session.profile = ProfileScript.new()
	session.profile.path = ""
	sessions.append(session)
	return session


func _pump_sessions(sessions: Array[Node], done: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < deadline:
		for session: Node in sessions:
			session.poll()
		if done.call():
			return true
		OS.delay_msec(1)
	return false


## The host sync's clock: kept across _pump_synced calls so it never runs backwards.
var _sync_now: int = 2000000


## Like _pump_sessions, but also ticks the host's state sync (monotonic clock) until `done`.
func _pump_synced(sessions: Array[Node], host_sync: Node, done: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < deadline:
		_sync_now += 1000000
		host_sync.tick(_sync_now)
		for session: Node in sessions:
			session.poll()
		if done.call():
			return true
		OS.delay_msec(1)
	return false


func test_wire_coop_loopback_bad_air_state() -> String:
	var day: int = _day_with_pocket(1)
	if day < 0:
		return "No bad-air pocket found at depth 1."
	var data: Dictionary = MineDepth.layout(SEED, 1, day)
	var pocket: Dictionary = data["bad_air"]
	var p_find: Dictionary = _pocket_find(data)
	if p_find.is_empty():
		return "No pocket find at depth 1."

	var held_days: float = GameClock.elapsed_days
	var held_speed: float = GameClock.seconds_per_day
	var held_paused: bool = GameClock.paused
	var held_open: bool = SaveGame.farm_open
	var held_guest: bool = FarmCommands.guest

	GameClock.elapsed_days = float(day - 1) + 0.25
	var sessions: Array[Node] = []
	var host: Node = _new_loopback_session(sessions)
	host.commands.state.set_world_seed(SEED)
	host.commands.state.credits = 500
	host.commands.state.lab_xp = host.commands.state.xp_for_level(24)
	var hosted: String = host.host(0, LOCAL)
	var host_sync: Node = SyncScript.new()
	host_sync.start(host, host.commands.state)

	FarmCommands.guest = true
	var guest: Node = _new_loopback_session(sessions)
	var guest_sync: Node = SyncScript.new()
	var ready_flag: Array[bool] = [false]
	guest_sync.farm_ready.connect(func() -> void: ready_flag[0] = true)
	guest_sync.start(guest, guest.commands.state)
	guest.join(LOCAL, host.port())

	var problem: String = ""
	if hosted != "":
		problem = "Host failed to bind loopback: %s." % hosted
	elif not _pump_sessions(sessions, func() -> bool: return ready_flag[0]):
		problem = "Guest failed to join host over loopback."
	else:
		var host_gs: GameStateScript = host.commands.state
		var guest_gs: GameStateScript = guest.commands.state
		var guest_id: String = guest_gs.local_player_id
		_rover_at(host_gs, 0, MineDepth.crate_position())
		host_gs.player_places[guest_id] = [ZONE, 0]
		var buy_reply: Array = []
		var ask_buy: Callable = func() -> void: buy_reply.append(await guest.commands.request(&"buy_mine_fan", []))
		ask_buy.call()
		if not _pump_sessions(sessions, func() -> bool: return not buy_reply.is_empty()) or buy_reply[0] != "":
			problem = "Guest buy_mine_fan over wire failed: %s." % str(buy_reply)
		elif not _pump_synced(sessions, host_sync, func() -> bool: return guest_gs.mine_fans == 1):
			problem = "Guest did not receive mine_fans == 1 over wire (got %d)." % guest_gs.mine_fans

		if problem == "":
			_rover_at(host_gs, 1, TunnelRock.at_in(data["grid"], p_find["cell"]))
			host_gs.player_places[guest_id] = [ZONE, 1]
			var take_reply: Array = []
			var ask_take: Callable = func() -> void: take_reply.append(await guest.commands.request(&"take_find", [str(p_find["id"]), day]))
			ask_take.call()
			if not _pump_sessions(sessions, func() -> bool: return not take_reply.is_empty()) or take_reply[0] != MineDepth.AIR_REFUSAL_TEXT:
				problem = "Guest take_find in bad air over wire returned %s." % str(take_reply)
			else:
				if not _pump_synced(sessions, host_sync, func() -> bool: return guest_gs.bad_air_until.has(guest_id)):
					problem = "Guest did not receive bad_air_until over wire."

		if problem == "":
			_rover_at(host_gs, 1, MineDepth.pocket_position(pocket))
			host_gs.player_places[guest_id] = [ZONE, 1]
			var clear_reply: Array = []
			var ask_clear: Callable = func() -> void: clear_reply.append(await guest.commands.request(&"clear_bad_air", [str(pocket["id"]), day]))
			ask_clear.call()
			if not _pump_sessions(sessions, func() -> bool: return not clear_reply.is_empty()) or clear_reply[0] != "":
				problem = "Guest clear_bad_air over wire failed: %s." % str(clear_reply)
			elif not _pump_synced(sessions, host_sync, func() -> bool: return guest_gs.mine_fans == 0 and MineDepth.air_cleared_today(guest_gs.air_cleared, day, 1) == [str(pocket["id"])]):
				problem = "Guest did not receive cleared air state over wire (fans=%d, cleared=%s)." % [
					guest_gs.mine_fans, str(MineDepth.air_cleared_today(guest_gs.air_cleared, day, 1))]

	host_sync.free()
	guest_sync.free()
	for session: Node in sessions:
		session.leave()
		session.profile.free()
		session.commands.state.free()
		session.commands.free()
		session.free()
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held_days
	GameClock.seconds_per_day = held_speed
	GameClock.paused = held_paused
	SaveGame.farm_open = held_open
	return problem


func test_mine_ambience_combined_lamp_multiplier() -> String:
	if not is_equal_approx(MineAmbience.combined_lamp_multiplier(0, false), 1.0):
		return "Hub un-pocketed should be 1.0."
	if not is_equal_approx(MineAmbience.combined_lamp_multiplier(0, true), MineAmbience.BAD_AIR_LAMP_MULT):
		return "Hub pocketed should be BAD_AIR_LAMP_MULT."
	for d: int in range(1, MineDepth.MAX_DEPTH + 1):
		var depth_only: float = MineAmbience.lamp_dim_multiplier(d)
		var combined: float = MineAmbience.combined_lamp_multiplier(d, true)
		if not is_equal_approx(combined, depth_only * MineAmbience.BAD_AIR_LAMP_MULT):
			return "Depth %d combined (%f) != depth_only (%f) * BAD_AIR_LAMP_MULT." % [d, combined, depth_only]
		if combined >= MineAmbience.LAMP_DIM_FLOOR:
			return "Depth %d combined (%f) should go below LAMP_DIM_FLOOR (%f)." % [d, combined, MineAmbience.LAMP_DIM_FLOOR]
	return ""


func test_fan_crate_anchor_is_shared_by_prompt_and_host() -> String:
	var fan: Vector3 = MineDepth.fan_crate_position()
	var prop: Vector3 = MineDepth.crate_position()
	if not fan.is_equal_approx(prop + MineDepth.FAN_CRATE_OFFSET):
		return "fan_crate_position is not the prop crate plus the offset."
	var reach: float = ZoneDepth.REACH_M
	var span: float = Vector2(prop.x - fan.x, prop.z - fan.z).length()
	var dir: Vector3 = (prop - fan).normalized()
	var mid: Vector3 = (fan + prop) * 0.5
	# Step off the midpoint into the overlap region (within reach of both crates, nearer one).
	var overlap_step: float = minf(span * 0.25, maxf(0.05, (reach - span * 0.5) * 0.5))
	var overlap_fan: Vector3 = mid - dir * overlap_step
	var overlap_prop: Vector3 = mid + dir * overlap_step
	var problems: Array[String] = []
	if not (MineDepth.near_fan_crate(overlap_fan) and MineDepth.near_crate(overlap_fan)):
		problems.append("Derived fan overlap point is not within REACH_M of both crates.")
	if not (MineDepth.near_fan_crate(overlap_prop) and MineDepth.near_crate(overlap_prop)):
		problems.append("Derived prop overlap point is not within REACH_M of both crates.")
	# The prompt's choice: each exclusive zone, the overlap on either side, the tie and out of reach.
	var cases: Array = [
		[fan - dir * (reach - 0.1), "fan"],  # only the fan crate reaches
		[prop + dir * (reach - 0.1), "prop"],  # only the prop crate reaches
		[overlap_fan, "fan"],  # overlap, nearer the fan crate
		[overlap_prop, "prop"],  # overlap, nearer the prop crate
		[mid, "prop"],  # exact tie goes to the prop crate
		[fan - dir * (reach + 1.0), ""],
	]
	for item: Array in cases:
		var got: String = MineDepth.crate_kind_near(item[0])
		if got != item[1]:
			problems.append("crate_kind_near at %s gave '%s', wanted '%s'." % [str(item[0]), got, item[1]])
	var run: String = _at(10.5, func() -> String:
		var gs: GameStateScript = _state()
		# Wherever the prompt offers the fan crate, the host sells.
		for item: Array in cases:
			if item[1] != "fan":
				continue
			gs.mine_fans = 0
			gs.credits = 100
			_rover_at(gs, 0, item[0])
			if gs.buy_mine_fan(HOST) != "" or gs.mine_fans != 1:
				problems.append("Host refused a fan where the prompt offers the fan crate (%s)." % str(item[0]))
		# Outside the fan crate's reach, even beside the prop crate, the host refuses.
		var far_side: Vector3 = prop + Vector3(reach - 0.1, 0.0, 0.0)
		if MineDepth.near_fan_crate(far_side):
			problems.append("Test point is unexpectedly within the fan crate's reach.")
		gs.credits = 100
		gs.mine_fans = 0
		_rover_at(gs, 0, far_side)
		if gs.buy_mine_fan(HOST) == "" or gs.mine_fans != 0:
			problems.append("Fan sold outside the fan crate's reach.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_take_find_order_lockout_then_rockfall_then_air() -> String:
	var found: Dictionary = {}
	for depth: int in [1, 2]:
		for day: int in range(1, 40):
			var data: Dictionary = MineDepth.layout(SEED, depth, day)
			for fall: Dictionary in data.get("rockfalls", []):
				for find: Dictionary in data.get("finds", []):
					if int(find["room"]) == int(fall["room"]) and found.is_empty():
						found = { "depth": depth, "day": day, "data": data, "find": find }
	if found.is_empty():
		return "No find inside a rockfall room in the first 40 days."
	var problems: Array[String] = []
	var depth: int = found["depth"]
	var day: int = found["day"]
	var fid: String = str(found["find"]["id"])
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		_rover_at(gs, depth, TunnelRock.at_in(found["data"]["grid"], found["find"]["cell"]))
		var buried: String = gs.take_find(fid, day, HOST)
		if buried == "" or buried != MineDepth.blocked_problem(found["data"], fid):
			problems.append("Rockfall-room find returned '%s'." % buried)
		if gs.bad_air_until.has(HOST):
			problems.append("A rockfall refusal set a lockout stamp.")
		# Lockout beats rockfall.
		gs.bad_air_until[HOST] = GameClock.elapsed_days + 0.01
		var locked: String = gs.take_find(fid, day, HOST)
		if not locked.begins_with("Still catching your breath ("):
			problems.append("Lockout did not beat the rockfall text: '%s'." % locked)
		gs.free()
		return "")
	# Rockfall beats air, on a hand-built layout where one room is both buried and polluted.
	var both: Dictionary = {
		"finds": [{ "id": "f0", "room": 2, "cell": Vector2i(1, 1) }],
		"rockfalls": [{ "room": 2, "shored": false }],
		"bad_air": { "id": "a0", "room": 2, "cleared": false },
	}
	var blocked: String = MineDepth.blocked_problem(both, "f0")
	if blocked == "" or MineDepth.air_problem(both, "f0") != MineDepth.AIR_REFUSAL_TEXT:
		problems.append("Hand-built overlap did not trip both checks.")
	if MineDepth.find_problem(both, "f0", 0.0, 1.0) != blocked:
		problems.append("Rockfall did not beat air in find_problem.")
	if not MineDepth.find_problem(both, "f0", 2.0, 1.0).begins_with("Still catching your breath ("):
		problems.append("Lockout did not beat rockfall in find_problem.")
	both["rockfalls"] = [{ "room": 2, "shored": true }]
	if MineDepth.find_problem(both, "f0", 0.0, 1.0) != MineDepth.AIR_REFUSAL_TEXT:
		problems.append("Shored room with bad air did not give the air refusal.")
	return run if run != "" else "\n".join(problems)


func test_air_wrong_depth_and_shored_depth_six() -> String:
	var day: int = -1
	for d: int in range(1, 60):
		var one: Dictionary = MineDepth.layout(SEED, 1, d)
		var three: Dictionary = MineDepth.layout(SEED, 3, d)
		if not _pocket_find(one).is_empty() and not _clear_find(one).is_empty() and not _pocket_find(three).is_empty():
			day = d
			break
	if day < 0:
		return "No day with pocket finds at depths 1 and 3."
	var data1: Dictionary = MineDepth.layout(SEED, 1, day)
	var data3: Dictionary = MineDepth.layout(SEED, 3, day)
	var pocket1: Dictionary = data1["bad_air"]
	var p_find1: Dictionary = _pocket_find(data1)
	var p_find3: Dictionary = _pocket_find(data3)
	if not (MineDepth.layout(SEED, MineDepth.ALL_BLOCKED_AT, day)["bad_air"] as Dictionary).is_empty():
		return "Depth 6 has a pocket although every room is blocked."
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		gs.mine_fans = 2
		# A guest at another depth from the rover is refused, on a pocket nobody has cleared.
		_rover_at(gs, 1, MineDepth.pocket_position(pocket1))
		gs.player_places[GUEST] = [ZONE, 2]
		if gs.clear_bad_air(str(pocket1["id"]), day, GUEST) == "" or gs.mine_fans != 2:
			problems.append("A guest at another depth cleared a pocket or spent a fan.")
		if not MineDepth.air_cleared_today(gs.air_cleared, day, 1).is_empty():
			problems.append("The refused guest clear was stored.")
		_rover_at(gs, 1, TunnelRock.at_in(data1["grid"], p_find1["cell"]))
		gs.player_places[GUEST] = [ZONE, 2]
		if gs.take_find(str(p_find1["id"]), day, GUEST) != "Finds lie where the rover is.":
			problems.append("A guest at another depth was not refused for depth.")
		if gs.bad_air_until.has(GUEST):
			problems.append("The depth refusal set a lockout stamp.")
		# Clearing depth 1 leaves depth 3 polluted.
		_rover_at(gs, 1, MineDepth.pocket_position(pocket1))
		if gs.clear_bad_air(str(pocket1["id"]), day, HOST) != "":
			problems.append("Setup: clear at depth 1 failed.")
		gs.bad_air_until.clear()
		_rover_at(gs, 3, TunnelRock.at_in(data3["grid"], p_find3["cell"]))
		if gs.take_find(str(p_find3["id"]), day, HOST) != MineDepth.AIR_REFUSAL_TEXT:
			problems.append("Depth-3 pocket find was not refused after clearing depth 1.")
		gs.bad_air_until.clear()
		# Depth 6 has no pocket: clearing is refused and spends no fan.
		var fans: int = gs.mine_fans
		_rover_at(gs, MineDepth.ALL_BLOCKED_AT, MineDepth.crate_position())
		if gs.clear_bad_air("a0", day, HOST) == "" or gs.mine_fans != fans:
			problems.append("clear_bad_air at depth 6 was accepted or spent a fan.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_save_prunes_past_days_and_old_saves_and_bad_fields() -> String:
	var day: int = 4
	var problems: Array[String] = []
	var run: String = _at(float(day - 1), func() -> String:
		var gs: GameStateScript = _state()
		# Only a past-day entry: saving must drop it.
		gs.air_cleared = ZoneDepth.with_taken({}, ZONE, day - 1, MineDepth.storage_id(1, "a0"))
		var saved: Dictionary = gs.farm_to_dict()
		if not ZoneDepth.taken_today(saved["air_cleared"], ZONE, day - 1).is_empty() or (saved["air_cleared"] as Dictionary).has(ZONE):
			problems.append("A past-day air_cleared entry was saved.")
		# Loading a save that holds one drops it from the live table.
		var back: GameStateScript = _state()
		var stale: Dictionary = gs.farm_to_dict()
		stale["air_cleared"] = ZoneDepth.with_taken({}, ZONE, day - 1, MineDepth.storage_id(1, "a0"))
		if back.farm_from_dict(stale) != "" or (back.air_cleared as Dictionary).has(ZONE):
			problems.append("A past-day air_cleared entry survived load.")
		# An old save without the fields resets both on a farm that had them.
		back.mine_fans = 5
		back.air_cleared = ZoneDepth.with_taken({}, ZONE, day, MineDepth.storage_id(2, "a0"))
		var old: Dictionary = gs.farm_to_dict()
		old.erase("mine_fans")
		old.erase("air_cleared")
		if back.farm_from_dict(old) != "" or back.mine_fans != 0 or not MineDepth.air_cleared_today(back.air_cleared, day, 2).is_empty():
			problems.append("An old save without the fields was refused or did not reset them.")
		for bad: Variant in [MineDepth.MAX_FANS + 1, 1.5, "3"]:
			var d: Dictionary = gs.farm_to_dict()
			d["mine_fans"] = bad
			if gs.farm_dict_problem(d) == "":
				problems.append("mine_fans %s was accepted." % str(bad))
		var wrong_zone: Dictionary = gs.farm_to_dict()
		wrong_zone["air_cleared"] = { "ice_caves": { "day": day, "ids": [MineDepth.storage_id(1, "a0")] } }
		if gs.farm_dict_problem(wrong_zone) == "":
			problems.append("A wrong-zone air_cleared key was accepted.")
		back.free()
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_guest_command_argument_shapes() -> String:
	var commands: Node = CommandsScript.new()
	var problems: Array[String] = []
	if commands.problem(&"buy_mine_fan", []) != "":
		problems.append("buy_mine_fan with no arguments was refused.")
	for bad: Array in [[1], ["a0"], [0, 0]]:
		if commands.problem(&"buy_mine_fan", bad) == "":
			problems.append("buy_mine_fan accepted %s." % str(bad))
	if commands.problem(&"clear_bad_air", ["a0", 3]) != "":
		problems.append("clear_bad_air with (id, day) was refused.")
	for bad: Array in [[], ["a0"], [3, "a0"], [3, 3], ["a0", "3"], ["a0", 3, 4], ["a0", 3.5]]:
		if commands.problem(&"clear_bad_air", bad) == "":
			problems.append("clear_bad_air accepted %s." % str(bad))
	commands.free()
	return "\n".join(problems)


func test_farmsync_update_keeps_stamps_and_clock_shapes() -> String:
	var held_guest: bool = FarmCommands.guest
	var problems: Array[String] = []
	var run: String = _at(10.25, func() -> String:
		var host: GameStateScript = _state()
		var guest: GameStateScript = _state()
		guest.local_player_id = GUEST
		host.bad_air_until[GUEST] = GameClock.elapsed_days + 0.01
		FarmCommands.guest = true
		if FarmSync.join(FarmSync.capture(host), guest) != "":
			problems.append("join failed.")
		var heard: Array[int] = [0]
		guest.mine_changed.connect(func() -> void: heard[0] += 1)
		if FarmSync.update(FarmSync.capture(host), guest) != "":
			problems.append("update failed.")
		if guest.bad_air_until != host.bad_air_until:
			problems.append("update lost or changed the host's stamps.")
		if heard[0] != 0:
			problems.append("update with unchanged stamps emitted mine_changed %d times." % heard[0])
		host.bad_air_until[GUEST] = GameClock.elapsed_days + 0.02
		FarmSync.update(FarmSync.capture(host), guest)
		if heard[0] != 1:
			problems.append("A stamp-only change emitted mine_changed %d times, wanted 1." % heard[0])
		var clock: Dictionary = FarmSync.clock(host)
		for bad: Variant in [5, { GUEST: -1.0 }, { GUEST: NAN }, { GUEST: "x" }, { 7: 1.0 }]:
			clock["bad_air_until"] = bad
			if FarmSync._clock_problem(clock) == "":
				problems.append("_clock_problem accepted bad_air_until %s." % str(bad))
		FarmCommands.guest = false
		host.free()
		guest.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)
