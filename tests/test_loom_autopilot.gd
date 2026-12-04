extends RefCounted
## Multi-rover autopilot routes on the Loom (slice 69b).

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func test_protocol_and_command_registered() -> String:
	if not &"set_rover_route" in FarmCommands.ACTIONS:
		return "set_rover_route must be in FarmCommands.ACTIONS."
	if CoopSession.PROTOCOL != 79:
		return "CoopSession.PROTOCOL is %d, expected 79." % CoopSession.PROTOCOL
	return ""


func test_command_validation() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var own: String = GameState.rover_for(GameState.HOST_PLAYER_ID)
	var guest_rover: String = GameState.ensure_player_rover("player_2")
	var problem: String = ""
	if GameState.set_rover_route(GameState.TUNNEL_ROVER, ["dome_door", "bram_bay"], GameState.HOST_PLAYER_ID) == "":
		problem = "TUNNEL_ROVER must be refused."
	elif GameState.set_rover_route(own, ["no_such_stop", "bram_bay"], GameState.HOST_PLAYER_ID) == "":
		problem = "An unknown stop must be refused."
	elif GameState.set_rover_route(own, ["dome_door"], GameState.HOST_PLAYER_ID) == "":
		problem = "Fewer than 2 stops must be refused."
	elif GameState.set_rover_route(own, ["dome_door", "bram_bay", "crop_fields", "relay_dish", "tunnel_mouth"], GameState.HOST_PLAYER_ID) == "":
		problem = "More than 4 stops must be refused."
	elif GameState.set_rover_route(guest_rover, ["dome_door", "bram_bay"], GameState.HOST_PLAYER_ID) == "":
		problem = "Routing another player's rover must be refused."
	elif not CoopSession.plain_arguments([own, ["dome_door", "bram_bay", "crop_fields", "relay_dish"]]):
		problem = "A 4-stop route must pass CoopSession.plain_arguments."
	elif GameState.set_rover_route(own, ["dome_door", "bram_bay"], GameState.HOST_PLAYER_ID) != "":
		problem = "A valid 2-stop route for own rover should succeed."
	elif not GameState.rover_routes.has(own):
		problem = "The valid route should be stored."
	elif GameState.set_rover_route(own, [], GameState.HOST_PLAYER_ID) != "" or GameState.rover_routes.has(own):
		problem = "An empty stop list should clear the route."
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_multi_rover_advances_and_loops() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.5  # Day 1, not a flare day.
	var r1: String = GameState.rover_for(GameState.HOST_PLAYER_ID)
	var r2: String = GameState.ensure_player_rover("player_2")
	var start_a: Vector3 = RoverAutopilot.stop_position("crop_fields")
	var stop_b: Vector3 = RoverAutopilot.stop_position("bram_bay")
	GameState.park_rover(r1, Transform3D(Basis.IDENTITY, start_a))
	GameState.park_rover(r2, Transform3D(Basis.IDENTITY, stop_b))
	var problem: String = ""
	if GameState.set_rover_route(r1, ["bram_bay", "crop_fields"], GameState.HOST_PLAYER_ID) != "":
		problem = "Should set route for host rover."
	elif GameState.set_rover_route(r2, ["crop_fields", "dome_door"], "player_2") != "":
		problem = "Should set route for second rover."
	if problem == "":
		var dist_before: float = GameState.parked_rover_transform(r1).origin.distance_to(stop_b)
		GameState.step_autopilot(1.0)
		var dist_after: float = GameState.parked_rover_transform(r1).origin.distance_to(stop_b)
		if dist_after >= dist_before:
			problem = "Host tick should advance routed rover toward its next stop."
		if GameState.parked_rover_transform(r2).origin.distance_to(start_a) >= stop_b.distance_to(start_a):
			problem = "Second routed rover should advance simultaneously."
	if problem == "":
		# Leg is ~16 m at SPEED_MPS; step until each arrival rather than a fixed count.
		for _i: int in 40:
			if int(GameState.rover_routes[r1]["index"]) == 1:
				break
			GameState.step_autopilot(1.0)
		if int(GameState.rover_routes[r1]["index"]) != 1:
			problem = "Arriving at stop 0 should advance index to 1."
		elif GameState.parked_rover_transform(r1).origin.distance_to(stop_b) > RoverAutopilot.ARRIVE_M + 0.1:
			problem = "Rover should sit at stop 0 when the index advances."
		else:
			for _i: int in 40:
				if int(GameState.rover_routes[r1]["index"]) == 0:
					break
				GameState.step_autopilot(1.0)
			if int(GameState.rover_routes[r1]["index"]) != 0:
				problem = "Arriving at last stop should loop back to index 0."
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_driving_and_lent_clear_route() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	var saved_drivers: Dictionary = CoopRovers._drivers.duplicate()
	GameClock.elapsed_days = 0.5
	var own: String = GameState.rover_for(GameState.HOST_PLAYER_ID)
	var problem: String = ""
	GameState.set_rover_route(own, ["dome_door", "bram_bay"], GameState.HOST_PLAYER_ID)
	CoopRovers.moves_here(own, true, Time.get_ticks_msec())
	if GameState.rover_routes.has(own):
		problem = "Taking the wheel (moves_here with wants=true) should clear the route."
	if problem == "":
		GameState.set_rover_route(own, ["dome_door", "bram_bay"], GameState.HOST_PLAYER_ID)
		GameState.rover_zone = GameState.TUNNELS_ZONE
		GameState.rover_lent_from = own
		GameState.rover_lent = true
		if GameState.rover_routes.has(own):
			problem = "Becoming lent/away should clear the route."
	CoopRovers._drivers = saved_drivers
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_flare_day_holds_and_silk_spinner_lifts_hold() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 9.5  # Day 10 (first flare day in sensor_drift_config.json).
	var own: String = GameState.rover_for(GameState.HOST_PLAYER_ID)
	var start_pos: Vector3 = RoverAutopilot.stop_position("crop_fields")
	GameState.park_rover(own, Transform3D(Basis.IDENTITY, start_pos))
	GameState.relay_slotted = false
	GameState.slotted_spool_species = &""
	GameState.slotted_spool_damaged = false
	GameState.set_rover_route(own, ["bram_bay", "crop_fields"], GameState.HOST_PLAYER_ID)
	var problem: String = ""
	if not GameState.is_flare_day(GameClock.get_day_index()):
		problem = "Precondition: day 10 should be a flare day."
	elif not GameState.autopilot_holding() or GameState.autopilot_flare_reason() != "Flare: autopilot holding":
		problem = "Flare day without Silk-Spinner spool should hold autopilot."
	if problem == "":
		GameState.step_autopilot(2.0)
		if GameState.parked_rover_transform(own).origin != start_pos or not GameState.rover_routes.has(own):
			problem = "Held rover should not move, and its route should stay set."
	if problem == "":
		GameState.relay_slotted = true
		GameState.slotted_spool_species = &"orbital_silk_spinner"
		GameState.slotted_spool_damaged = false
		if GameState.autopilot_holding() or GameState.autopilot_flare_reason() != "Silk-Spinner link: autopilot on":
			problem = "Whole Orbital Silk-Spinner spool in relay should lift flare hold."
		else:
			GameState.step_autopilot(2.0)
			if GameState.parked_rover_transform(own).origin == start_pos:
				problem = "Rover should move once Silk-Spinner spool lifts the flare hold."
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_save_load_and_guest_snapshot() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.5
	var own: String = GameState.rover_for(GameState.HOST_PLAYER_ID)
	GameState.set_rover_route(own, ["dome_door", "relay_dish", "crop_fields"], GameState.HOST_PLAYER_ID)
	var data: Dictionary = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
	var fresh: GameStateScript = GameStateScript.new()
	fresh.build_registry()
	var problem: String = fresh.farm_from_dict(data)
	if problem == "" and fresh.rover_routes != GameState.rover_routes:
		problem = "Save/load round trip should preserve rover_routes."
	if problem == "":
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		var bytes: PackedByteArray = FarmSync.capture(GameState)
		var saved_guest: bool = FarmCommands.guest
		FarmCommands.guest = true
		var join_problem: String = FarmSync.join(bytes, guest)
		FarmCommands.guest = saved_guest
		if join_problem != "":
			problem = "Guest FarmSync.join failed: " + join_problem
		elif guest.rover_routes != GameState.rover_routes:
			problem = "Guest should see rover_routes via farm snapshot."
		guest.free()
	fresh.free()
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_loom_ui_route_controls_and_status() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	var saved_drivers: Dictionary = CoopRovers._drivers.duplicate()
	var saved_zone: String = GameState.rover_zone
	GameClock.elapsed_days = 9.5  # Flare day.
	CoopRovers._drivers.clear()
	GameState.rover_zone = GameState.TUNNELS_ZONE
	GameState.relay_slotted = false
	GameState.slotted_spool_species = &""
	GameState.slotted_spool_damaged = false
	var own: String = GameState.rover_for(GameState.local_player_id)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var loom := LoomUI.new()
	tree.root.add_child(loom)
	loom.open()
	var problem: String = ""
	if loom._route_start_buttons.has(GameState.TUNNEL_ROVER):
		problem = "TUNNEL_ROVER must not have route controls."
	elif not loom._route_start_buttons[own].disabled:
		problem = "Start route should be disabled with fewer than 2 stops picked."
	if problem == "":
		loom._stop_buttons[own]["dome_door"].pressed.emit()
		loom._stop_buttons[own]["bram_bay"].pressed.emit()
		if loom._route_start_buttons[own].disabled:
			problem = "Start route should enable once 2 stops are picked."
		loom._route_start_buttons[own].pressed.emit()
		if not GameState.rover_routes.has(own):
			problem = "Pressing Start should set the rover route."
		elif not loom._status_labels[own].text.contains("Dome door") or not loom._status_labels[own].text.contains("Flare: autopilot holding"):
			problem = "Loom status should show current stop and flare holding reason."
	if problem == "":
		GameState.relay_slotted = true
		GameState.slotted_spool_species = &"orbital_silk_spinner"
		loom._refresh()
		if not loom._status_labels[own].text.contains("Silk-Spinner link: autopilot on"):
			problem = "Loom status should show Silk-Spinner link reason when slotted."
		loom._route_clear_buttons[own].pressed.emit()
		if GameState.rover_routes.has(own):
			problem = "Pressing Clear should clear the rover route."
	loom.free()
	GameState.rover_zone = saved_zone
	CoopRovers._drivers = saved_drivers
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back
