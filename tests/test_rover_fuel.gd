extends RefCounted
## Tractor tanks, driving, autopilot and tows.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(7)
	return gs


func test_the_autopilot_leaves_an_empty_rover_and_keeps_its_route() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	var rid: String = gs.rover_for(gs.HOST_PLAYER_ID)
	var from := Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("crop_fields"))
	gs.park_rover(rid, from)
	var problem: String = gs.set_rover_route(rid, ["bram_bay", "crop_fields"], gs.HOST_PLAYER_ID)
	gs.rover_fuel[rid] = 0.0
	gs.step_autopilot(1.0)
	if problem == "" and (gs.parked_rover_transform(rid) != from or not gs.rover_routes.has(rid) or gs.is_autopilot_moving(rid)):
		problem = "An empty rover must stay put and keep its route."
	gs._on_day_started(1)
	gs.step_autopilot(1.0)
	if problem == "" and gs.parked_rover_transform(rid) != from:
		problem = "A new day must not refuel a routed rover."
	gs.rover_fuel[rid] = 5.0
	gs.step_autopilot(1.0)
	if problem == "" and gs.parked_rover_transform(rid) == from:
		problem = "The route must resume after refuelling."
	FarmCommands.guest = held
	gs.free()
	return problem


func test_an_empty_rover_does_not_drive() -> String:
	var rover := RoverController.new()
	rover.rover_id = "rover_flat_test"
	var held_transforms: Dictionary = GameState.rover_transforms.duplicate()
	(Engine.get_main_loop() as SceneTree).root.add_child(rover)
	var held: Dictionary = GameState.rover_fuel.duplicate()
	var clues: Dictionary = GameState._fuel_clues.duplicate()
	var log_lines: Array[String] = GameState.phone_log.duplicate()
	var serial: int = GameState.phone_count
	var gauge: DriftingSensor = GameState.get_sensor(GameState.FUEL_GAUGE_ID)
	var saved_error: float = gauge.error
	gauge.error = 2.0
	GameState.rover_fuel[rover.rover_id] = 0.0
	rover._applied_throttle = 1.0
	rover._drive(0.1)
	var flat_speed: float = rover.speed_mps()
	gauge.error = -2.0
	GameState.rover_fuel[rover.rover_id] = 1.0
	var batteries: Dictionary = GameState.rover_battery.duplicate()
	GameState.rover_battery[rover.rover_id] = 0.0
	rover._drive(0.1)
	var full_speed: float = rover.speed_mps()
	gauge.error = saved_error
	GameState.rover_battery = batteries
	GameState.rover_fuel = held
	GameState._fuel_clues = clues
	GameState.phone_log = log_lines
	GameState.phone_count = serial
	(Engine.get_main_loop() as SceneTree).root.remove_child(rover)
	rover.free()
	GameState.rover_transforms = held_transforms
	if flat_speed != 0.0:
		return "An empty rover must not pick up speed, got %f." % flat_speed
	return "" if full_speed > 0.0 else "A fuelled rover must still drive."


func test_an_empty_zone_rover_tows_through_rescue_and_resets_state() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	gs.credits = 500
	gs.rover_zone = gs.TUNNELS_ZONE
	gs.rover_depth = 1
	gs._set_place(gs.local_player_id, gs.TUNNELS_ZONE, 1)
	gs._trip_players[gs.local_player_id] = true
	gs._console_arrivals[gs.local_player_id] = true
	var problem: String = ""
	if gs.leave_zone(gs.local_player_id) == "":
		problem = "A fuelled rover must still go home by the hub."
	if problem == "" and gs.move_rover(false, gs.local_player_id) == "":
		problem = "A fuelled rover must still require the pad and hub."
	gs.rover_fuel[gs.TUNNEL_ROVER] = 0.0
	var expected_cost: Dictionary = TunnelRecall.cost(gs.credits, 0)
	var left: String = gs.leave_zone(gs.local_player_id)
	if problem == "" and left != "":
		problem = "An empty rover must allow a tow: %s" % left
	if problem == "" and (gs.place_of(gs.local_player_id) != ZonePresence.FARM or gs.depth_of(gs.local_player_id) != 0):
		problem = "Tow must return the player to the farm."
	if problem == "" and (gs.rover_depth != 0 or gs.rover_zone != ""):
		problem = "Tow must reset rover_depth and release the field rover."
	if problem == "" and (not gs._trip_players.is_empty() or not gs._console_arrivals.is_empty()):
		problem = "Tow must clear trip state."
	if problem == "" and gs.credits != 500 - int(expected_cost["credits"]):
		problem = "Tow must charge the existing rescue cost."
	# Only the next field trip restores the reserve.
	gs._on_day_started(1)
	if problem == "" and gs.rover_fuel_liters(gs.TUNNEL_ROVER) != 0.0:
		problem = "Next day must leave the tank empty."
	gs._set_place(gs.local_player_id, ZonePresence.DOME, 0)
	# A fresh trip to the Lava Tubes is on foot (slice 762), with no rover to fuel; the aquifer's
	# trip is still by field rover, and that is the one that restarts with the reserve.
	for zone: String in [gs.TUNNELS_ZONE, AquiferDepth.ZONE]:
		if not gs.zones_unlocked.has(zone):
			gs.zones_unlocked.append(zone)
	var travel: String = gs.fast_travel(AquiferDepth.ZONE, gs.local_player_id)
	if problem == "" and gs.rover_fuel_liters(gs.TUNNEL_ROVER) != gs.FIELD_RESERVE_L:
		problem = "The next trip needs its reserve."
	if problem == "" and travel != "":
		problem = "Next day fast travel must not soft-lock: %s" % travel
	FarmCommands.guest = held
	gs.free()
	return problem


func test_an_empty_lent_rover_tows_home_and_keeps_crew_consistent() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	gs.credits = 500
	gs.crystal_ore = 10
	gs.rover_zone = gs.TUNNELS_ZONE
	gs.rover_lent = true
	gs.rover_lent_from = gs.ROVER
	gs.rover_depth = 2
	gs._ore_at_entry = 6
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Vector3(99.0, 0.0, 99.0))
	gs._set_place(gs.local_player_id, gs.TUNNELS_ZONE, 2)
	gs._set_place("player_2", gs.TUNNELS_ZONE, 2)
	gs._trip_players[gs.local_player_id] = true
	gs._trip_players["player_2"] = true
	gs.rover_fuel[gs.ROVER] = 0.0
	var problem: String = ""
	# _move_rover never bypasses pad/depth for free.
	if gs.move_rover(false, gs.local_player_id) == "":
		problem = "move_rover(false) must not bypass pad and depth for an empty rover."
	# One guest towing out leaves the rover in the zone for the rest of the crew.
	if problem == "" and gs.leave_zone("player_2") != "":
		problem = "Guest tow must succeed."
	if problem == "" and (gs.place_of("player_2") != ZonePresence.FARM or not gs.rover_lent or gs.rover_depth != 2):
		problem = "Guest tow must leave the rover at depth for remaining crew."
	# Last crew member towing out brings the lent rover back to the mouth pad and resets depth.
	if problem == "" and gs.leave_zone(gs.local_player_id) != "":
		problem = "Host tow must succeed."
	var parked: Vector3 = gs.parked_rover_transform(gs.ROVER).origin
	if problem == "" and (gs.rover_lent or gs.rover_zone != "" or gs.rover_depth != 0 or parked.distance_to(gs.TUNNEL_PAD) > gs.TUNNEL_PAD_REACH_M):
		problem = "Last tow must park the lent rover at the mouth pad and reset depth."
	if problem == "" and (not gs._trip_players.is_empty() or gs._ore_at_entry != -1 or gs.crystal_ore >= 10):
		problem = "Last tow must clear trip state and charge rescue ore."
	FarmCommands.guest = held
	gs.free()
	return problem


func test_fuel_refused_emits_on_empty_and_resets_on_foot() -> String:
	var held_transforms: Dictionary = GameState.rover_transforms.duplicate()
	var rover := RoverController.new()
	rover.rover_id = GameState.ROVER
	(Engine.get_main_loop() as SceneTree).root.add_child(rover)
	var held_fuel: Dictionary = GameState.rover_fuel.duplicate()
	var held_out: Dictionary = CoopWalkers.out.duplicate()
	var heard: Array[String] = []
	rover.fuel_refused.connect(func(reason: String) -> void: heard.append(reason))
	GameState.rover_fuel[rover.rover_id] = 0.0
	CoopWalkers.out.erase(GameState.local_player_id)
	rover._physics_process(0.016)
	rover._physics_process(0.016)
	var while_in: int = heard.size()
	CoopWalkers.out[GameState.local_player_id] = [0.0, 0.0, 0.0, 0.0, 0.0]
	rover._physics_process(0.016)
	var on_foot_count: int = heard.size()
	CoopWalkers.out.erase(GameState.local_player_id)
	rover._physics_process(0.016)
	var reboarded_count: int = heard.size()
	GameState.rover_fuel = held_fuel
	CoopWalkers.out = held_out
	(Engine.get_main_loop() as SceneTree).root.remove_child(rover)
	rover.free()
	GameState.rover_transforms = held_transforms
	if while_in != 1 or on_foot_count != 1:
		return "fuel_refused must emit once on becoming flat and stay quiet on foot, got %d/%d." % [while_in, on_foot_count]
	return "" if reboarded_count == 2 and heard[0] == RoverController.flat_line() else "Re-boarding a flat rover must emit again, got %d." % reboarded_count


func test_flat_text_for_driver_passenger_and_on_foot() -> String:
	var MainFarmScript: GDScript = preload("res://scripts/main_farm.gd")
	var farm: Node = MainFarmScript.new()
	var rover := RoverController.new()
	rover.rover_id = GameState.ROVER
	farm._rover = rover
	var held_fuel: Dictionary = GameState.rover_fuel.duplicate()
	var held_out: Dictionary = CoopWalkers.out.duplicate()
	var held_riding: Dictionary = CoopWalkers.riding.duplicate()
	GameState.rover_fuel[GameState.ROVER] = 0.0
	GameState.rover_fuel["rover_player_2"] = 0.0
	CoopWalkers.out.erase(GameState.local_player_id)
	CoopWalkers.riding.erase(GameState.local_player_id)
	var driver_text: String = farm._flat_text()
	CoopWalkers.out[GameState.local_player_id] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var foot_text: String = farm._flat_text()
	CoopWalkers.out.erase(GameState.local_player_id)
	CoopWalkers.riding[GameState.local_player_id] = "rover_player_2"
	var passenger_text: String = farm._flat_text()
	GameState.rover_fuel = held_fuel
	CoopWalkers.out = held_out
	CoopWalkers.riding = held_riding
	rover.free()
	farm.free()
	if driver_text != RoverController.flat_line() or passenger_text != RoverController.flat_line():
		return "Driver and passenger on a flat rover must see the out-of-fuel line."
	return "" if foot_text == "" else "A player on foot must not see the out-of-fuel line, got '%s'." % foot_text


func test_driving_a_lent_rover_drains_tunnel_rover_and_triggers_zone_empty() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	gs.credits = 500
	gs.rover_zone = gs.TUNNELS_ZONE
	gs.rover_lent = true
	gs.rover_lent_from = gs.ROVER
	gs.rover_depth = 1
	gs.rover_transforms[gs.TUNNEL_ROVER] = gs.TUNNEL_START
	gs._set_place(gs.local_player_id, gs.TUNNELS_ZONE, 1)
	gs.add_rover_usage(6000.0, gs.local_player_id, gs.TUNNEL_ROVER)
	var problem: String = ""
	if not gs._zone_rover_empty() or gs.rover_fuel_liters(gs.TUNNEL_ROVER) != 0.0:
		problem = "Driving a lent rover to 0 must drain TUNNEL_ROVER and trigger _zone_rover_empty()."
	if problem == "" and (gs.rover_fuel_liters(gs.ROVER) != 0.0 or gs.rover_fuel.has(gs.TUNNEL_ROVER)):
		problem = "Driving a lent rover must drain only the farm tank."
	if problem == "" and gs.leave_zone(gs.local_player_id) != "":
		problem = "Drained lent rover must allow tow through leave_zone."
	FarmCommands.guest = held
	gs.free()
	return problem


func _check_tow(zone: Node, where: String, tow: String) -> String:
	var target: Dictionary = zone.verb_target()
	var verb: String = str(target.get("verb", ""))
	if target.get("action") != &"interact" or not verb.begins_with(tow) or not "50 CR" in verb or not "2 ore" in verb:
		return "%s must offer '%s' with cost when flat, got %s." % [where, tow, target]
	var ev := InputEventAction.new()
	ev.action = &"interact"
	ev.pressed = true
	zone._hud._log_lines.clear()
	zone._unhandled_input(ev)
	if zone._moving or not ("TOW: You are not in a zone." in zone._hud._log_lines):
		return "%s E handler must call _tow_out when flat." % where
	return ""


func test_zone_tow_verb_and_subclasses_inherit_empty_handler() -> String:
	var BasaltScript: GDScript = preload("res://scripts/basalt_tunnels.gd")
	if BasaltScript.VERB_TOW == "Walk out":
		return "Tow verb must not say Walk out."
	var held_fuel: Dictionary = GameState.rover_fuel.duplicate()
	var held_transforms: Dictionary = GameState.rover_transforms.duplicate()
	var held_zone: String = GameState.rover_zone
	var held_lent: bool = GameState.rover_lent
	var held_credits: int = GameState.credits
	var held_ore: int = GameState.crystal_ore
	var held_entry_ore: int = GameState._ore_at_entry
	var held_places: Dictionary = GameState.player_places.duplicate(true)
	var held_arrivals: Dictionary = GameState._console_arrivals.duplicate()
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	GameState.credits = 500
	GameState.crystal_ore = 10
	GameState._ore_at_entry = 4
	GameState._console_arrivals.erase(GameState.local_player_id)
	GameState.rover_zone = GameState.TUNNELS_ZONE
	GameState.rover_fuel[GameState.TUNNEL_ROVER] = 0.0
	GameState._set_place(GameState.local_player_id, ZonePresence.FARM, 0)
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var problem: String = ""
	for scene_path: String in [
		SceneSwitcher.TUNNELS_SCENE,
		SceneSwitcher.AQUIFER_SCENE,
		SceneSwitcher.MINE_SCENE,
		SceneSwitcher.ICE_SCENE,
		SceneSwitcher.VALLES_SCENE,
		SceneSwitcher.OLYMPUS_SCENE,
		SceneSwitcher.POLAR_SCENE,
	]:
		var packed: PackedScene = load(scene_path) as PackedScene
		var zone: Node = packed.instantiate()
		# The rover is only here to tow when it is in this zone (B4).
		GameState.rover_zone = zone._zone_id()
		root.add_child(zone)
		zone.set_process(false)
		if scene_path in [SceneSwitcher.TUNNELS_SCENE, SceneSwitcher.POLAR_SCENE]:
			var lava: bool = scene_path == SceneSwitcher.TUNNELS_SCENE
			if lava:
				GameState.rover_lent = true  # Old saves can still have the farm rover here.
			var tank: String = GameState._tank_id(GameState.TUNNEL_ROVER)
			zone._rover.global_position = LavaHub.board_position() if lava else PolarDepth.sign_position()
			GameState.rover_fuel[tank] = 1.0
			zone._process(0.016)
			var expected: String = BasaltScript.VERB_BOARD if lava else BasaltScript.VERB_SIGN
			if zone.verb_target().get("verb") != expected:
				problem = "%s notice board should still be readable with fuel." % scene_path
			GameState.rover_fuel[tank] = 0.0
			zone._process(0.016)
		if problem == "":
			problem = _check_tow(zone, scene_path, BasaltScript.VERB_TOW)
		if problem == "" and scene_path == SceneSwitcher.MINE_SCENE:
			# Slice 886: a rockfall in shoring reach must not hide the tow.
			var fall: Dictionary = { "id": "r0", "cell": Vector2i(1, 1), "room": 0, "shored": false }
			ZoneDepth.set_local(1, { "rockfalls": [fall], "finds": [] }, MineDepth.ZONE)
			zone._below = true
			zone._built_depth = 1
			zone._rover.global_position = MineDepth.rockfall_position(fall)
			GameState.rover_fuel[zone._rover.rover_id] = 5.0
			var fueled: Dictionary = zone._mine_near()
			GameState.rover_fuel[zone._rover.rover_id] = 0.0
			zone._hub_near = zone._mine_near()
			if fueled.get("kind") != "rockfall" or fueled.get("id") != "r0":
				problem = "Test setup: a fueled rover must see the rockfall."
			elif not zone._hub_near.is_empty():
				problem = "A flat rover beside a rockfall must still be offered the tow, got %s." % zone._hub_near
			else:
				problem = _check_tow(zone, "Beside the rockfall", BasaltScript.VERB_TOW)
		root.remove_child(zone)
		zone.free()
		if scene_path == SceneSwitcher.TUNNELS_SCENE:
			GameState.rover_lent = held_lent
		if problem != "":
			break
	FarmCommands.guest = held_guest
	GameState._console_arrivals = held_arrivals
	GameState.player_places = held_places
	GameState._ore_at_entry = held_entry_ore
	GameState.crystal_ore = held_ore
	GameState.credits = held_credits
	GameState.rover_zone = held_zone
	GameState.rover_transforms = held_transforms
	GameState.rover_fuel = held_fuel
	ZoneDepth.set_local(0, {})  # the zone scenes leave their own map in use
	return problem


func test_tow_out_handles_success_failure_and_guest() -> String:
	var held_fuel: Dictionary = GameState.rover_fuel.duplicate()
	var held_transforms: Dictionary = GameState.rover_transforms.duplicate()
	var held_zone: String = GameState.rover_zone
	var held_depth: int = GameState.rover_depth
	var held_credits: int = GameState.credits
	var held_places: Dictionary = GameState.player_places.duplicate(true)
	var held_trips: Dictionary = GameState._trip_players.duplicate()
	var held_arrivals: Dictionary = GameState._console_arrivals.duplicate()
	var held_entry_ore: int = GameState._ore_at_entry
	var held_guest: bool = FarmCommands.guest
	var held_remote: Callable = FarmCommands.remote
	var held_hook: Callable = SceneSwitcher.swap_hook
	var held_outside: String = SceneSwitcher.outside
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var packed: PackedScene = load(SceneSwitcher.TUNNELS_SCENE) as PackedScene
	var zone: Node = packed.instantiate()
	root.add_child(zone)
	zone.set_process(false)
	var swapped: Array[String] = []
	SceneSwitcher.swap_hook = func(path: String) -> void: swapped.append(path)
	var problem: String = ""
	# 1. Failure path: resets _moving and logs TOW refusal.
	FarmCommands.guest = false
	GameState._set_place(GameState.local_player_id, ZonePresence.FARM, 0)
	zone._tow_out()
	if zone._moving or not swapped.is_empty() or not ("TOW: You are not in a zone." in zone._hud._log_lines):
		problem = "Failed _tow_out must reset _moving and log the refusal."
	# 2. Success path: charges rescue cost, moves player to farm, and switches to FARM_SCENE.
	if problem == "":
		GameState.credits = 500
		GameState.rover_zone = GameState.TUNNELS_ZONE
		GameState.rover_depth = 1
		GameState._set_place(GameState.local_player_id, GameState.TUNNELS_ZONE, 1)
		GameState._trip_players[GameState.local_player_id] = true
		GameState._console_arrivals[GameState.local_player_id] = true
		GameState.rover_fuel[GameState.TUNNEL_ROVER] = 0.0
		var expected_cr: int = int(TunnelRecall.cost(500, 0)["credits"])
		zone._moving = false
		zone._tow_out()
		if swapped != [SceneSwitcher.FARM_SCENE] or SceneSwitcher.outside != SceneSwitcher.FARM_SCENE:
			problem = "Successful _tow_out must switch to FARM_SCENE, got %s." % [swapped]
		elif GameState.place_of(GameState.local_player_id) != ZonePresence.FARM or GameState.credits != 500 - expected_cr:
			problem = "Successful _tow_out must run rescue_from_tunnels."
	# 3. Guest path: sends leave_zone to host and switches on "" (and resets _moving on error).
	if problem == "":
		swapped.clear()
		var sent: Array = []
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			sent.append([action, args])
			return "Denied"
		zone._moving = false
		zone._tow_out()
		if zone._moving or not swapped.is_empty() or not ("TOW: Denied" in zone._hud._log_lines):
			problem = "Guest _tow_out refusal must reset _moving and log the refusal."
		elif sent != [[&"leave_zone", []]]:
			problem = "Guest _tow_out must request leave_zone, got %s." % [sent]
	if problem == "":
		swapped.clear()
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return ""
		zone._moving = false
		zone._tow_out()
		if swapped != [SceneSwitcher.FARM_SCENE]:
			problem = "Guest _tow_out success must switch to FARM_SCENE, got %s." % [swapped]
	root.remove_child(zone)
	zone.free()
	SceneSwitcher.outside = held_outside
	SceneSwitcher.swap_hook = held_hook
	FarmCommands.remote = held_remote
	FarmCommands.guest = held_guest
	GameState._ore_at_entry = held_entry_ore
	GameState._console_arrivals = held_arrivals
	GameState._trip_players = held_trips
	GameState.player_places = held_places
	GameState.credits = held_credits
	GameState.rover_depth = held_depth
	GameState.rover_zone = held_zone
	GameState.rover_transforms = held_transforms
	GameState.rover_fuel = held_fuel
	ZoneDepth.set_local(0, {})  # the zone scenes leave their own map in use
	return problem


func test_tank_rules() -> String:
	if RoverFuel.drained(20.0, 5000.0) != 0.0 or RoverFuel.drained(20.0, 1250.0) != 15.0:
		return "A tank should last 5 km."
	if RoverFuel.liters_for(10000.0, 1.25) != 32.0 or RoverFuel.drained(20.0, 1000.0, 0.8) != 15.0:
		return "Range must scale without capping loop costs."
	for bad: float in [0.0, -1.0, NAN, INF, -INF]:
		if RoverFuel.drained(8.0, bad) != 8.0 or RoverFuel.drained(8.0, 1000.0, bad) != 4.0:
			return "Bad distance or capacity mishandled."
	if RoverFuel.text(RoverFuel.shown_liters(12.6)) != "12.5 L":
		return "Phone should show half liters."
	if RoverFuel.band(5.0) != RoverFuel.OK or RoverFuel.band(4.99) != RoverFuel.WARN or RoverFuel.band(2.0) != RoverFuel.WARN or RoverFuel.band(1.99) != RoverFuel.FAIL:
		return "Low and critical thresholds must be strict."
	return ""


func test_fuel_save_validation_and_reset() -> String:
	var gs: GameStateScript = _state()
	gs.rover_fuel[gs.ROVER] = 12.345
	var data: Dictionary = gs.farm_to_dict()
	var loaded: GameStateScript = _state()
	var problem: String = loaded.farm_from_dict(data)
	if problem == "" and loaded.rover_fuel_liters(gs.ROVER) != 12.345:
		problem = "Save must keep unsnapped liters."
	data.erase("rover_fuel")
	if problem == "" and (loaded.farm_from_dict(data) != "" or loaded.rover_fuel_liters(gs.ROVER) != 20.0):
		problem = "Old saves must load full."
	var crowd: Dictionary = {}
	for i: int in gs.MAX_KNOWN_GUESTS + 3:
		crowd[str(i)] = 1
	var long_id: String = "r".repeat(CoopSession.MAX_TEXT + 1)
	for bad: Variant in [[], 5, { "": 1 }, { 3: 1 }, { long_id: 1 }, { "r": true }, { "r": "3" }, { "r": INF }, { "r": -INF }, { "r": NAN }, crowd]:
		data["rover_fuel"] = bad
		if problem == "" and loaded.farm_dict_problem(data) == "":
			problem = "Invalid fuel accepted: %s" % [bad]
	data["rover_fuel"] = { "r": -2, "s": 28.1 }
	if problem == "" and (loaded.farm_from_dict(data) != "" or loaded.rover_fuel != { "r": 0.0, "s": 20.0 }):
		problem = "Out-of-range fuel must clamp on load."
	loaded.new_farm()
	if problem == "" and not loaded.rover_fuel.is_empty():
		problem = "New farm inherited old tanks."
	for bad: float in [NAN, INF, -INF]:
		gs.rover_fuel[gs.ROVER] = bad
		if gs.rover_fuel_liters(gs.ROVER) != RoverFuel.TANK_L:
			problem = "Non-finite runtime level must read full."
	gs.free()
	loaded.free()
	return problem


func test_guest_sync_and_host_authority() -> String:
	var host: GameStateScript = _state()
	var guest: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	var elapsed: float = GameClock.elapsed_days
	var open: bool = SaveGame.farm_open
	FarmCommands.guest = false
	host.add_rover_usage(1000.0, "", host.ROVER)
	host.add_rover_usage(500.0, "", "rover_2")
	var bytes: PackedByteArray = FarmSync.capture(host)
	FarmCommands.guest = true
	var problem: String = FarmSync.update(bytes, guest)
	guest.drain_rover_fuel(host.ROVER, 400.0)
	guest.add_rover_usage(500.0, "", "rover_2")
	if problem == "" and (guest.rover_fuel_liters(host.ROVER) != 16.0 or guest.rover_fuel_liters("rover_2") != 18.0):
		problem = "Only the host may drain each rover's own tank."
	if problem == "" and guest.get_sensor(host.FUEL_GAUGE_ID).error != host.get_sensor(host.FUEL_GAUGE_ID).error:
		problem = "Guests must keep the host's gauge error."
	if not "rover_fuel" in FarmSync.SHOWN_BY.get(&"fuel_changed", []):
		problem = "Missing fuel sync."
	FarmCommands.guest = held
	GameClock.elapsed_days = elapsed
	SaveGame.farm_open = open
	host.free()
	guest.free()
	return problem


func test_reconnect_and_permanent_removal() -> String:
	var gs: GameStateScript = _state()
	var players: Array[String] = [gs.HOST_PLAYER_ID]
	var who: String = gs.let_in_guest("fuel_guest", {}, players)
	var rid: String = gs.rover_for(who)
	gs.drain_rover_fuel(rid, 1000.0)
	gs.forget_place(who)
	var back: String = gs.let_in_guest("fuel_guest", {}, players)
	var problem: String = ""
	if who != back or gs.rover_fuel_liters(gs.rover_for(back)) != 16.0:
		problem = "Disconnecting must not fill the tank."
	gs.rover_fuel[gs.TUNNEL_ROVER] = 1.0
	gs.rover_zone = gs.TUNNELS_ZONE
	gs.rover_lent_from = rid
	gs.rover_lent = true
	gs.drain_rover_fuel(gs.TUNNEL_ROVER, 500.0)
	gs.rover_zone = ""
	if gs.rover_fuel_liters(rid) != 14.0 or gs.rover_fuel_liters(gs.TUNNEL_ROVER) != 1.0:
		problem = "A returned loan must keep the burn and leave the field tank untouched."
	gs._forget_a_guest(players)
	if gs.rover_fuel.has(rid):
		problem = "Permanently forgotten rovers must lose their tank records."
	gs.free()
	return problem


func test_fuel_signals_and_warnings_per_tank() -> String:
	var gs: GameStateScript = _state()
	var heard: Array[int] = [0]
	var lines: Array[String] = []
	gs.fuel_changed.connect(func() -> void: heard[0] += 1)
	gs.phone_message.connect(func(line: String) -> void: lines.append(line))
	var problem: String = ""
	for rid: String in [gs.ROVER, "rover_2"]:
		heard[0] = 0
		gs.rover_fuel[rid] = 4.76
		gs.drain_rover_fuel(rid, 1.0)
		gs.drain_rover_fuel(rid, 2.0)
		gs.drain_rover_fuel(rid, 1.0)
		if heard[0] != 1:
			problem = "Crossing from 5.0 L to 4.5 L must signal once."
		gs.drain_rover_fuel(rid, 150.0)
		gs.rover_fuel[rid] = 1.76
		gs.drain_rover_fuel(rid, 5.0)
		gs.drain_rover_fuel(rid, 1.0)
		gs.rover_fuel[rid] = 0.001
		gs.drain_rover_fuel(rid, 1.0)
		gs.drain_rover_fuel(rid, 1.0)
		if heard[0] != 4:
			problem = "Expected amber, display step, red and empty signals."
	if lines.size() != 4 or lines[0] == lines[1]:
		problem = "Each tank must warn once per band, got %s." % [lines]
	gs.free()
	return problem


func test_route_prices_approach_and_return_and_announces_dry_once() -> String:
	var gs: GameStateScript = _state()
	var rid: String = gs.ROVER
	var stops: Array = ["relay_dish", "crop_fields"]
	var start: Vector3 = RoverAutopilot.stop_position(stops[1])
	var first: Vector3 = RoverAutopilot.stop_position(stops[0])
	first.y = start.y
	gs.park_rover(rid, Transform3D(Basis.IDENTITY, start))
	var need: float = RoverFuel.liters_for(3.0 * start.distance_to(first), gs.rover_capacity(rid))
	gs.rover_fuel[rid] = floorf(need / RoverFuel.DISPLAY_STEP_L) * RoverFuel.DISPLAY_STEP_L
	var reason: String = gs.set_rover_route(rid, stops)
	var problem: String = ""
	if not reason.contains(RoverFuel.text(need)) or not reason.contains(RoverFuel.text(gs.rover_fuel_reading(rid))) or gs.rover_routes.has(rid):
		problem = "Loop refusal must include the approach, return and gauge, got " + reason
	gs.rover_fuel[rid] += RoverFuel.DISPLAY_STEP_L
	if gs.set_rover_route(rid, stops) != "":
		problem = "The first gauge mark above the cost should allow a loop."
	gs.rover_fuel[rid] = 0.001
	gs.rover_battery[rid] = 0.0
	var lines: Array[String] = []
	gs.phone_message.connect(func(line: String) -> void: lines.append(line))
	gs.step_autopilot(0.1)
	var stopped: Transform3D = gs.parked_rover_transform(rid)
	gs.step_autopilot(1.0)
	gs.step_autopilot(1.0)
	if stopped.origin == start or gs.parked_rover_transform(rid) != stopped or gs.is_autopilot_moving(rid) or not gs.rover_routes.has(rid):
		problem = "Autopilot must drive on zero charge then wait on zero fuel."
	if lines.size() != 1 or not lines[0].contains("AUTOPILOT"):
		problem = "Expected one dry route notice, got %s." % [lines]
	gs.free()
	return problem


func test_storm_and_power_unit_scale_fuel_only() -> String:
	var gs: GameStateScript = _state()
	var held: float = GameClock.elapsed_days
	for day: int in range(1, 401):
		if Weather.storm_on(7, day):
			GameClock.elapsed_days = float(day - 1) + 0.5
			break
	gs.set_loadout("", Loadout.encode({ Loadout.POWER: &"twin_cell_battery_pack" }))
	gs.add_rover_usage(1050.0, gs.HOST_PLAYER_ID, gs.ROVER)
	var liters: float = gs.rover_fuel_liters(gs.ROVER)
	var charge: float = gs.rover_charge(gs.ROVER)
	GameClock.elapsed_days = held
	gs.free()
	if not is_equal_approx(liters, 16.0) or not is_equal_approx(charge, 0.79):
		return "Storm and twin cell must scale only fuel, got %f L and charge %f." % [liters, charge]
	return ""


func test_full_save_prunes_only_missing_rovers() -> String:
	var gs: GameStateScript = _state()
	gs.rover_fuel[gs.TUNNEL_ROVER] = 2.0
	var guest: String = gs.ensure_player_rover("player_2")
	gs.rover_fuel[guest] = 4.0
	for i: int in gs.MAX_KNOWN_GUESTS:
		gs.rover_fuel["stale_%d" % i] = 0.0
	gs.drain_rover_fuel(gs.ROVER, 1000.0)
	var problem: String = gs.farm_dict_problem(gs.farm_to_dict())
	if gs.rover_fuel_liters(gs.ROVER) != 16.0 or gs.rover_fuel_liters(guest) != 4.0 or gs.rover_fuel_liters(gs.TUNNEL_ROVER) != 2.0:
		problem = "Pruning must preserve all active tanks and allow the new burn."
	gs.free()
	return problem


func test_reserve_never_tops_up_a_join_or_a_loan() -> String:
	var gs: GameStateScript = _state()
	gs.zones_unlocked.append(gs.TUNNELS_ZONE)
	gs.rover_zone = gs.TUNNELS_ZONE
	gs.rover_fuel[gs.TUNNEL_ROVER] = 1.0
	gs._set_place(gs.local_player_id, ZonePresence.DOME, 0)
	var problem: String = gs.fast_travel(gs.TUNNELS_ZONE, gs.local_player_id)
	if problem == "" and gs.rover_fuel_liters(gs.TUNNEL_ROVER) != 1.0:
		problem = "Joining a trip must not refill the field rover."
	gs.rover_lent = true
	gs.rover_fuel[gs.ROVER] = 2.0
	gs.rover_depth = 1
	gs._set_place(gs.local_player_id, ZonePresence.DOME, 0)
	if problem == "":
		problem = gs.fast_travel(gs.TUNNELS_ZONE, gs.local_player_id)
	if problem == "" and (gs.rover_depth != 0 or gs.rover_fuel_liters(gs.TUNNEL_ROVER) != 2.0 or gs.rover_fuel[gs.TUNNEL_ROVER] != 1.0):
		problem = "Re-parking a loan at the hub must leave both tanks alone."
	gs.free()
	return problem
