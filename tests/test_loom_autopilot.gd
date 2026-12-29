extends RefCounted
## Multi-rover autopilot routes on the Loom (slice 69b).

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")


func test_protocol_and_command_registered() -> String:
	if not &"set_rover_route" in FarmCommands.ACTIONS:
		return "set_rover_route must be in FarmCommands.ACTIONS."
	if CoopSession.PROTOCOL != ProtocolPin.EXPECTED:
		return "CoopSession.PROTOCOL is %d, expected %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]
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
	elif RoverAutopilot.MAX_STOPS > CoopSession.MAX_PLAYERS:
		problem = "MAX_STOPS must not exceed the transport list limit (CoopSession.MAX_PLAYERS)."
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
	var saved_drivers: Dictionary = CoopRovers._drivers.duplicate()
	CoopRovers._drivers.clear()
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
		# The second rover first has to pull out through the east opening.
		var out: Vector3 = GameState.parked_rover_transform(r2).origin
		if out.x < stop_b.x + 2.0 or absf(out.z - stop_b.z) > 1.0:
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
	CoopRovers._drivers = saved_drivers
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_a_fence_across_a_loom_step_stops_the_route_before_spending_fuel() -> String:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	var saved_day := GameClock.elapsed_days
	GameClock.elapsed_days = 0.5
	var own: String = gs.ROVER
	var start := Transform3D(Basis.IDENTITY, Vector3(-11.0, 0.05, -4.0))
	gs.park_rover(own, start)
	gs.rover_routes[own] = { "stops": ["crop_fields", "bram_bay"], "index": 0 }
	var cell := Vector2i(-4, -2)
	gs.structures[cell] = { "kind": "fence", "rot": 0 }
	var fuel: float = gs.rover_fuel_liters(own)
	# Both ends are clear. The tractor crosses the fence between them.
	gs.step_autopilot(2.0)
	var problem := ""
	if gs.rover_routes.has(own) or gs.parked_rover_transform(own) != start or gs.rover_fuel_liters(own) != fuel:
		problem = "The Loom must drop the blocked route before moving or spending fuel."
	elif gs.phone_log.is_empty() or "Route stopped" not in gs.phone_log.back():
		problem = "The phone should say why the Loom stopped."
	else:
		gs.structures[cell].kind = "path"
		gs.rover_routes[own] = { "stops": ["crop_fields", "bram_bay"], "index": 0 }
		gs.step_autopilot(2.0)
		if not gs.rover_routes.has(own) or gs.parked_rover_transform(own) == start:
			problem = "A path should let the tractor through."
		else:
			gs.park_rover(own, start)
			gs.structures.clear()
			gs.stone_pieces[cell] = StonePieces.WALL
			gs.step_autopilot(2.0)
			if not gs.rover_routes.has(own) or gs.parked_rover_transform(own) != start:
				problem = "The Loom should wait at a stone wall."
			gs.step_autopilot(gs.ROUTE_WAIT_S)
			if gs.rover_routes.has(own) or gs.parked_rover_transform(own) != start:
				problem = "The Loom should give up on a stone wall, not drive through it."
	GameClock.elapsed_days = saved_day
	gs.free()
	return problem


func test_a_loom_turn_beside_a_fence_can_leave_but_not_drive_through_it() -> String:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	var saved_day := GameClock.elapsed_days
	GameClock.elapsed_days = 0.5
	var own: String = gs.ROVER
	var start := Transform3D(Basis.IDENTITY, Vector3(-11.0, 0.05, -4.0))
	gs.structures[Vector2i(-7, -3)] = { "kind": "fence", "rot": 0 }
	gs.park_rover(own, start)
	gs.rover_routes[own] = { "stops": ["crop_fields", "relay_dish"], "index": 0 }
	# Turning east puts the rear 0.12 m into the fence. The first step is shorter.
	gs.step_autopilot(0.01)
	var problem := ""
	if not gs.rover_routes.has(own) or gs.parked_rover_transform(own).origin.x <= start.origin.x:
		problem = "The Loom should pull away from the fence and keep its route."
	else:
		# From the same spot a long step toward the dish would cross the fence.
		gs.park_rover(own, start)
		gs.rover_routes[own]["index"] = 1
		var fuel: float = gs.rover_fuel_liters(own)
		gs.step_autopilot(2.0)
		if gs.rover_routes.has(own) or gs.parked_rover_transform(own) != start or gs.rover_fuel_liters(own) != fuel:
			problem = "Turning into the fence must stop the route before moving or spending fuel."
	GameClock.elapsed_days = saved_day
	gs.free()
	return problem


func test_a_loom_turn_cannot_clip_a_fence_ahead_and_to_the_side() -> String:
	var here := Vector2.ONE - Vector2(1.75, 1.42)
	var fences := { Vector2i.ZERO: { "kind": "fence", "rot": 0 } }
	if not Structures.blocks_route(here, here + Vector2.RIGHT * 4.0, fences, {}):
		return "The Loom drove through a fence corner after turning east."
	return ""


func test_a_loom_step_can_leave_a_wall_or_shed() -> String:
	var here := Vector2.ONE
	var step := Vector2.RIGHT * 0.02
	var walls := { Vector2i(-1, 0): StonePieces.WALL }
	var sheds := { Vector2i(-2, 0): { "kind": "shed", "rot": 0 } }
	if Structures.blocks_route(here, here + step, {}, walls) or Structures.blocks_route(here, here + step, sheds, {}):
		return "The Loom should let the tractor pull away from a wall or shed."
	if not Structures.blocks_route(here, here - step, {}, walls) or not Structures.blocks_route(here, here - step, sheds, {}):
		return "Even a short step deeper into a wall or shed must stop the route."
	return ""


func test_driving_and_lent_clear_route() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	var saved_drivers: Dictionary = CoopRovers._drivers.duplicate()
	GameClock.elapsed_days = 0.5
	var own: String = GameState.rover_for(GameState.HOST_PLAYER_ID)
	var problem: String = ""
	CoopRovers._drivers.clear()
	if GameState.set_rover_route(own, ["dome_door", "bram_bay"], GameState.HOST_PLAYER_ID) != "" or not GameState.rover_routes.has(own):
		problem = "Precondition: the route should be set."
	elif CoopRovers.moves_here(own, false, Time.get_ticks_msec()) or not GameState.rover_routes.has(own):
		problem = "A routed rover is not simulated by the scene (wants=false), and keeps its route."
	else:
		CoopRovers.moves_here(own, true, Time.get_ticks_msec())
		if GameState.rover_routes.has(own):
			problem = "Taking the wheel (moves_here with wants=true) should clear the route."
	if problem == "":
		if GameState.set_rover_route(own, ["dome_door", "bram_bay"], GameState.HOST_PLAYER_ID) != "" or not GameState.rover_routes.has(own):
			problem = "Precondition: the route should be set again."
		else:
			GameState.rover_zone = GameState.TUNNELS_ZONE
			GameState.rover_lent_from = own
			GameState.rover_lent = true
			if GameState.rover_routes.has(own):
				problem = "Becoming lent/away should clear the route."
	if problem == "":
		# Lent set before lent_from: the late rover_lent_from must still clear its route.
		GameState.rover_lent = false
		GameState.rover_zone = GameState.TUNNELS_ZONE
		var other: String = GameState.ensure_player_rover("player_2")
		GameState.rover_routes[other] = { "stops": ["dome_door", "bram_bay"], "index": 0 }
		GameState.rover_lent = true
		GameState.rover_lent_from = other
		if GameState.rover_routes.has(other):
			problem = "Setting rover_lent_from after rover_lent should clear that rover's route."
	if problem == "":
		# A route that survives on an away rover goes at the next tick, flare day or not, and can be cleared.
		var third: String = GameState.ensure_player_rover("player_3")
		GameState.rover_lent = false
		GameState.rover_zone = ""
		GameState.rover_routes[third] = { "stops": ["dome_door", "bram_bay"], "index": 0 }
		GameState.rover_lent_from = third
		GameState.rover_zone = GameState.TUNNELS_ZONE
		GameState.rover_lent = true
		GameState.rover_routes[third] = { "stops": ["dome_door", "bram_bay"], "index": 0 }
		GameClock.elapsed_days = 9.5
		GameState.relay_slotted = false
		GameState.slotted_spool_species = &""
		GameState.slotted_spool_damaged = false
		GameState.step_autopilot(0.1)
		if not GameState.autopilot_holding():
			problem = "Precondition: day 10 with no spool should be a holding day."
		elif GameState.rover_routes.has(third):
			problem = "step_autopilot should clear an away rover's route even on a flare day."
		else:
			GameState.rover_routes[third] = { "stops": ["dome_door", "bram_bay"], "index": 0 }
			if GameState.set_rover_route(third, [], "player_3") != "" or GameState.rover_routes.has(third):
				problem = "An away rover's route must be clearable."
	if problem == "":
		# A route on a rover someone is driving goes at the next tick.
		GameClock.elapsed_days = 0.5
		GameState.rover_lent = false
		GameState.rover_zone = ""
		GameState.rover_routes[own] = { "stops": ["dome_door", "bram_bay"], "index": 0 }
		CoopRovers._drivers[own] = ["player_2", Time.get_ticks_msec() + 5000]
		GameState.step_autopilot(0.1)
		if GameState.rover_routes.has(own):
			problem = "step_autopilot should clear a driven rover's route."
	CoopRovers._drivers = saved_drivers
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_flare_day_holds_and_silk_spinner_lifts_hold() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	var saved_drivers: Dictionary = CoopRovers._drivers.duplicate()
	CoopRovers._drivers.clear()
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
	elif GameState.is_autopilot_moving(own):
		problem = "A held rover is not autopilot-moving."
	if problem == "":
		GameState.step_autopilot(2.0)
		if GameState.parked_rover_transform(own).origin != start_pos or not GameState.rover_routes.has(own):
			problem = "Held rover should not move, and its route should stay set."
	if problem == "":
		# A damaged Silk-Spinner spool and a whole spool of another species both keep the hold.
		var spools: Array = [[&"orbital_silk_spinner", true, "damaged Silk-Spinner"], [&"some_other_species", false, "other-species"]]
		for spool: Array in spools:
			GameState.relay_slotted = true
			GameState.slotted_spool_species = spool[0]
			GameState.slotted_spool_damaged = spool[1]
			if not GameState.autopilot_holding() or GameState.autopilot_flare_reason() != "Flare: autopilot holding" or GameState.is_autopilot_moving(own):
				problem = "A %s spool must not lift the flare hold." % spool[2]
				break
			GameState.step_autopilot(2.0)
			if GameState.parked_rover_transform(own).origin != start_pos:
				problem = "A %s spool must not let the rover move." % spool[2]
				break
	if problem == "":
		GameState.relay_slotted = true
		GameState.slotted_spool_species = &"orbital_silk_spinner"
		GameState.slotted_spool_damaged = false
		if GameState.autopilot_holding() or GameState.autopilot_flare_reason() != "Silk-Spinner link: autopilot on" or not GameState.is_autopilot_moving(own):
			problem = "Whole Orbital Silk-Spinner spool in relay should lift flare hold."
		else:
			GameState.step_autopilot(2.0)
			if GameState.parked_rover_transform(own).origin == start_pos:
				problem = "Rover should move once Silk-Spinner spool lifts the flare hold."
	CoopRovers._drivers = saved_drivers
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func _bad_routes_refused(data: Dictionary) -> String:
	var own: String = GameState.rover_for(GameState.HOST_PLAYER_ID)
	var good: Dictionary = { "stops": ["dome_door", "bram_bay"], "index": 0 }
	var cases: Dictionary = {
		"a bad index": { own: { "stops": ["dome_door", "bram_bay"], "index": 2 } },
		"a negative index": { own: { "stops": ["dome_door", "bram_bay"], "index": -1 } },
		"one stop": { own: { "stops": ["dome_door"], "index": 0 } },
		"five stops": { own: { "stops": ["dome_door", "bram_bay", "crop_fields", "relay_dish", "tunnel_mouth"], "index": 0 } },
		"an unknown stop": { own: { "stops": ["dome_door", "nowhere"], "index": 0 } },
		"the tunnel rover": { GameState.TUNNEL_ROVER: good },
		"one repeated stop": { own: { "stops": ["dome_door", "dome_door"], "index": 0 } },
		"an extra key": { own: { "stops": ["dome_door", "bram_bay"], "index": 0, "x": 1 } },
		"a non-dictionary entry": { own: [1, 2] },
	}
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	var out: String = ""
	for label: String in cases:
		var bad: Dictionary = data.duplicate(true)
		bad["rover_routes"] = cases[label]
		if gs.farm_dict_problem(bad) == "":
			out = "A save with %s must be refused." % label
			break
	if out == "":
		var not_dict: Dictionary = data.duplicate(true)
		not_dict["rover_routes"] = [1]
		if gs.farm_dict_problem(not_dict) == "":
			out = "A save whose rover_routes is not a dictionary must be refused."
	gs.free()
	return out


func test_save_load_and_guest_snapshot() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.5
	var own: String = GameState.rover_for(GameState.HOST_PLAYER_ID)
	var set_problem: String = GameState.set_rover_route(own, ["dome_door", "relay_dish", "crop_fields"], GameState.HOST_PLAYER_ID)
	if set_problem == "" and GameState.rover_routes.has(own):
		GameState.rover_routes[own]["index"] = 2
	var data: Dictionary = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
	var fresh: GameStateScript = GameStateScript.new()
	fresh.build_registry()
	var problem: String = set_problem
	if problem == "" and (GameState.rover_routes.is_empty() or int(GameState.rover_routes[own]["index"]) != 2):
		problem = "Precondition: a route at index 2 must be stored."
	if problem == "":
		problem = fresh.farm_from_dict(data)
	if problem == "" and (fresh.rover_routes.is_empty() or fresh.rover_routes != GameState.rover_routes):
		problem = "Save/load round trip should preserve a non-empty rover_routes, mid-route index included."
	if problem == "":
		problem = _bad_routes_refused(data)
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
		elif guest.rover_routes.is_empty() or guest.rover_routes != GameState.rover_routes:
			problem = "Guest should see a non-empty rover_routes via farm snapshot."
		guest.free()
	if problem == "":
		# An old save has no rover_routes at all and must still load, with no routes.
		# The live GameState holds a route for a known rover; loading an old save with no
		# rover_routes must reset it, not keep it. (Restored by SaveGame.restore(held) below.)
		var old: Dictionary = data.duplicate(true)
		old.erase("rover_routes")
		if GameState.farm_dict_problem(old) != "":
			problem = "A save without rover_routes should be loadable."
		else:
			GameState.rover_routes[own] = { "stops": ["dome_door", "bram_bay"], "index": 0 }
			var load_problem: String = GameState.farm_from_dict(old)
			if load_problem != "":
				problem = "Loading an old save failed: " + load_problem
			elif not GameState.rover_routes.is_empty():
				problem = "A save without rover_routes should load with no routes, not keep the live ones."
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
	if not loom._drive_buttons.has(GameState.TUNNEL_ROVER):
		problem = "Precondition: the Loom should list the field rover."
	elif loom._route_start_buttons.has(GameState.TUNNEL_ROVER):
		problem = "TUNNEL_ROVER must not have route controls."
	elif not loom._route_start_buttons[own].disabled:
		problem = "Start route should be disabled with fewer than 2 stops picked."
	if problem == "":
		loom._stop_buttons[own]["dome_door"].pressed.emit()
		loom._stop_buttons[own]["bram_bay"].pressed.emit()
		loom._stop_buttons[own]["crop_fields"].pressed.emit()
		loom._stop_buttons[own]["relay_dish"].pressed.emit()
		loom._stop_buttons[own]["tunnel_mouth"].pressed.emit()
		if (loom._draft_stops[own] as Array).size() != RoverAutopilot.MAX_STOPS or not (loom._stop_buttons[own]["dome_door"] as Button).disabled:
			problem = "The draft should stop at 4 stops and disable the stop buttons."
		loom._draft_stops[own] = ["dome_door", "bram_bay"]
		loom._refresh()
		if problem == "" and loom._route_start_buttons[own].disabled:
			problem = "Start route should enable once 2 stops are picked."
		loom._route_start_buttons[own].pressed.emit()
		if problem != "":
			pass
		elif not GameState.rover_routes.has(own):
			problem = "Pressing Start should set the rover route."
		elif not loom._status_labels[own].text.contains("Dome door") or not loom._status_labels[own].text.contains("Flare: autopilot holding"):
			problem = "Loom status should show current stop and flare holding reason."
	if problem == "":
		GameState.relay_slotted = true
		GameState.slotted_spool_species = &"orbital_silk_spinner"
		loom._refresh()
		if not loom._status_labels[own].text.contains("Silk-Spinner link: autopilot on"):
			problem = "Loom status should show Silk-Spinner link reason when slotted."
		# A route change on the host refreshes the open Loom without a poll.
		GameState.rover_routes[own]["index"] = 1
		GameState.routes_changed.emit()
		if not loom._status_labels[own].text.contains("(2/2)"):
			problem = "The Loom should refresh on routes_changed."
		loom._route_clear_buttons[own].pressed.emit()
		if GameState.rover_routes.has(own):
			problem = "Pressing Clear should clear the rover route."
		elif not loom._route_clear_buttons[own].disabled:
			problem = "CLEAR should be disabled with no draft and no route."
		elif LoomUI._note_of(false) != "" or LoomUI._note_of(null) != "" or LoomUI._note_of("Nope.") != "Nope.":
			problem = "The route note should show only a String answer."
	if problem == "":
		# Focus on the fourth stop pick goes to this rover's START, not PROGRAM ROBOTS.
		loom._draft_stops[own] = ["dome_door", "bram_bay", "crop_fields"]
		loom._refresh()
		var last: Button = loom._stop_buttons[own]["relay_dish"]
		last.grab_focus()
		if not last.has_focus():
			problem = "Precondition: the 4th stop button should take focus."
		else:
			last.pressed.emit()
			if not (loom._route_start_buttons[own] as Button).has_focus():
				problem = "After the 4th stop, focus should move to START."
	if problem == "":
		# START is off while someone drives: the full row's focus goes to CLEAR.
		CoopRovers._drivers[own] = ["player_2", Time.get_ticks_msec() + 5000]
		loom._draft_stops[own] = ["dome_door", "bram_bay", "crop_fields"]
		loom._refresh()
		var pick: Button = loom._stop_buttons[own]["relay_dish"]
		pick.grab_focus()
		if not pick.has_focus():
			problem = "Precondition: a stop button should take focus."
		else:
			pick.pressed.emit()
			if not (loom._route_start_buttons[own] as Button).disabled or not (loom._route_clear_buttons[own] as Button).has_focus():
				problem = "With START off, focus should fall back to CLEAR."
		CoopRovers._drivers.clear()
	if problem == "":
		# Nothing to start or clear: focus goes to a stop still open.
		loom._draft_stops[own] = ["dome_door", "bram_bay"]
		loom._refresh()
		var start: Button = loom._route_start_buttons[own]
		start.grab_focus()
		if not start.has_focus():
			problem = "Precondition: START should take focus."
		else:
			loom._draft_stops[own] = []
			loom._refresh()
			var open_has_focus: bool = false
			for open_btn: Button in (loom._stop_buttons[own] as Dictionary).values():
				open_has_focus = open_has_focus or open_btn.has_focus()
			if not start.disabled or not open_has_focus:
				problem = "With START and CLEAR off, focus should go to an open stop."
	loom.free()
	GameState.rover_zone = saved_zone
	CoopRovers._drivers = saved_drivers
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_arrival_emits_routes_changed_and_guest_shows_it() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	var saved_drivers: Dictionary = CoopRovers._drivers.duplicate()
	CoopRovers._drivers.clear()
	GameClock.elapsed_days = 0.5
	var own: String = GameState.rover_for(GameState.HOST_PLAYER_ID)
	var problem: String = ""
	var counts: Array[int] = [0]
	var count_one: Callable = func() -> void: counts[0] += 1
	if not "rover_routes" in FarmSync.SHOWN_BY[&"routes_changed"]:
		problem = "FarmSync.SHOWN_BY[routes_changed] must list rover_routes."
	GameState.routes_changed.connect(count_one)
	if problem == "":
		GameState.park_rover(own, Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("crop_fields")))
		if GameState.set_rover_route(own, ["bram_bay", "crop_fields"], GameState.HOST_PLAYER_ID) != "" or counts[0] != 1:
			problem = "Setting a route should emit routes_changed once."
	if problem == "":
		GameState.step_autopilot(0.1)  # on the way: no arrival, no emit
		if counts[0] != 1 or int(GameState.rover_routes[own]["index"]) != 0:
			problem = "A tick on the way should not emit routes_changed."
	if problem == "":
		for _i: int in 40:
			if int(GameState.rover_routes[own]["index"]) == 1:
				break
			GameState.step_autopilot(1.0)
		if int(GameState.rover_routes[own]["index"]) != 1 or counts[0] != 2:
			problem = "Arrival should advance the index and emit routes_changed exactly once (emits: %d)." % counts[0]
	if problem == "":
		# A guest applying the host's next farm update sees the new index, and its own signal fires.
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		var saved_guest: bool = FarmCommands.guest
		FarmCommands.guest = true
		var seen: Array[int] = [0]
		var see_one: Callable = func() -> void: seen[0] += 1
		guest.routes_changed.connect(see_one)
		var join_problem: String = FarmSync.join(FarmSync.capture(GameState), guest)
		seen[0] = 0
		GameState.rover_routes[own]["index"] = 0
		var update_problem: String = FarmSync.update(FarmSync.capture(GameState), guest)
		FarmCommands.guest = saved_guest
		if join_problem != "" or update_problem != "":
			problem = "Guest sync failed: %s %s" % [join_problem, update_problem]
		elif int(guest.rover_routes[own]["index"]) != 0 or seen[0] < 1:
			problem = "A guest should see an index change and get routes_changed."
		guest.free()
	GameState.routes_changed.disconnect(count_one)
	CoopRovers._drivers = saved_drivers
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_command_path_shape_and_refusals() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_drivers: Dictionary = CoopRovers._drivers.duplicate()
	CoopRovers._drivers.clear()
	var own: String = GameState.rover_for(GameState.HOST_PLAYER_ID)
	var problem: String = ""
	var ok_args: Array = [own, ["dome_door", "bram_bay"]]
	if FarmCommands.problem(&"set_rover_route", ok_args) != "":
		problem = "[String, Array] should be a well-shaped set_rover_route."
	elif FarmCommands.problem(&"set_rover_route", [own, ["dome_door", "bram_bay"], "player_2"]) == "":
		problem = "A client must not supply the player_id argument."
	elif FarmCommands.problem(&"set_rover_route", [own, "dome_door"]) == "":
		problem = "A non-Array stops must be refused before the call."
	elif FarmCommands.problem(&"set_rover_route", [own]) == "":
		problem = "A missing stops argument must be refused."
	elif CoopSession.plain_arguments([own, ["a", "b", "c", "d", "e"]]):
		problem = "plain_arguments should refuse a list over its size limit (MAX_PLAYERS)."
	elif CoopSession.plain_arguments([own, [1, 2]]):
		problem = "plain_arguments should refuse non-String stops."
	elif CoopSession.plain_arguments([own, ["x".repeat(CoopSession.MAX_TEXT + 1), "y"]]):
		problem = "plain_arguments should refuse an over-long stop id."
	if problem == "":
		var before: Dictionary = GameState.rover_routes.duplicate(true)
		var answers: Array = [
			FarmCommands.execute(GameState.HOST_PLAYER_ID, &"set_rover_route", [own, [1, 2]]),
			FarmCommands.execute(GameState.HOST_PLAYER_ID, &"set_rover_route", ["rover_nobody", ["dome_door", "bram_bay"]]),
			FarmCommands.execute(GameState.HOST_PLAYER_ID, &"set_rover_route", [GameState.TUNNEL_ROVER, ["dome_door", "bram_bay"]]),
			FarmCommands.execute(GameState.HOST_PLAYER_ID, &"set_rover_route", [own, ["dome_door", "dome_door"]]),
		]
		for answer: Variant in answers:
			if not answer is String or answer == "":
				problem = "Each bad route must be refused with a reason, got %s." % str(answer)
		if problem == "" and GameState.rover_routes != before:
			problem = "A refused route must leave rover_routes unchanged."
	if problem == "":
		CoopRovers._drivers[own] = ["player_2", Time.get_ticks_msec() + 5000]
		var driven_answer: Variant = FarmCommands.execute(GameState.HOST_PLAYER_ID, &"set_rover_route", [own, ["dome_door", "bram_bay"]])
		CoopRovers._drivers.clear()
		if not driven_answer is String or driven_answer == "" or GameState.rover_routes.has(own):
			problem = "A rover someone is driving must refuse a route."
	if problem == "":
		var lent_rover: String = GameState.ensure_player_rover("player_2")
		GameState.rover_zone = GameState.TUNNELS_ZONE
		GameState.rover_lent_from = lent_rover
		GameState.rover_lent = true
		var away_answer: String = GameState.set_rover_route(lent_rover, ["dome_door", "bram_bay"], "player_2")
		if away_answer == "" or GameState.rover_routes.has(lent_rover):
			problem = "An away rover must refuse a route."
	if problem == "":
		# A present, idle rover: only the owner check can refuse here.
		GameState.rover_lent = false
		GameState.rover_zone = ""
		var theirs: String = GameState.ensure_player_rover("player_2")
		if GameState.rover_is_away(own) or GameState.rover_is_away(theirs):
			problem = "Precondition: both rovers should be present."
		else:
			var stolen: Variant = FarmCommands.execute("player_2", &"set_rover_route", [own, ["dome_door", "bram_bay"]])
			var host_on_guest: Variant = FarmCommands.execute(GameState.HOST_PLAYER_ID, &"set_rover_route", [theirs, ["dome_door", "bram_bay"]])
			if not stolen is String or stolen == "" or GameState.rover_routes.has(own):
				problem = "A guest must not route the host's present rover."
			elif not host_on_guest is String or host_on_guest == "" or GameState.rover_routes.has(theirs):
				problem = "The host must not route a guest's present rover."
			elif FarmCommands.execute("player_2", &"set_rover_route", [theirs, ["dome_door", "bram_bay"]]) != "" or not GameState.rover_routes.has(theirs):
				problem = "A guest should route its own rover through FarmCommands.execute."
			GameState.rover_routes.erase(theirs)
	if problem == "":
		var good: Variant = FarmCommands.execute(GameState.HOST_PLAYER_ID, &"set_rover_route", ok_args)
		if good != "" or not GameState.rover_routes.has(own):
			problem = "The host should be able to route its own rover through FarmCommands.execute."
	CoopRovers._drivers = saved_drivers
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_unknown_rover_route_is_dropped_not_parked() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.5
	var problem: String = ""
	GameState.rover_routes["rover_ghost"] = { "stops": ["dome_door", "bram_bay"], "index": 0 }
	GameState.step_autopilot(1.0)
	if GameState.rover_routes.has("rover_ghost"):
		problem = "A route for a rover that does not exist should be dropped."
	elif GameState.rover_transforms.has("rover_ghost"):
		problem = "A phantom rover must not be parked."
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_solo_route_prices_and_leaves_from_the_live_tractor() -> String:
	var held: Dictionary = SaveGame.snapshot()
	GameClock.elapsed_days = 0.5
	var rover := RoverController.new()
	var own: String = GameState.rover_for()
	rover.rover_id = own
	GameState.park_rover(own, Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("crop_fields")))
	(Engine.get_main_loop() as SceneTree).root.add_child(rover)
	var start := Vector3(-110.0, 0.05, -4.0)
	rover.global_position = start
	var stops: Array[String] = ["crop_fields", "bram_bay"]
	GameState.get_sensor(GameState.FUEL_GAUGE_ID).error = 0.0
	GameState.rover_fuel[own] = RoverFuel.DISPLAY_STEP_L  # enough for the loop alone
	var problem := ""
	if not GameState.set_rover_route(own, stops).contains("Not enough fuel") or GameState.rover_routes.has(own):
		problem = "The quote must include the drive back to the field."
	GameState.rover_fuel[own] = RoverFuel.TANK_L
	if GameState.set_rover_route(own, stops) != "":
		problem = "A full tank should cover the approach and the loop."
	else:
		rover._physics_process(0.016)
		GameState.step_autopilot(0.25)
		var at := GameState.parked_rover_transform(own).origin
		if not at.is_equal_approx(start + Vector3.RIGHT * RoverAutopilot.SPEED_MPS * 0.25) or GameState.rover_fuel_liters(own) >= RoverFuel.TANK_L:
			problem = "The route must take a paid first step from the live tractor."
	rover.free()
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_guest_does_not_step_and_dt_is_clamped() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	var saved_guest: bool = FarmCommands.guest
	var saved_drivers: Dictionary = CoopRovers._drivers.duplicate()
	var saved_ms: int = CoopRovers._last_autopilot_ms
	CoopRovers._drivers.clear()
	GameClock.elapsed_days = 0.5
	var own: String = GameState.rover_for(GameState.HOST_PLAYER_ID)
	var start: Vector3 = RoverAutopilot.stop_position("crop_fields")
	GameState.park_rover(own, Transform3D(Basis.IDENTITY, start))
	var problem: String = ""
	if GameState.set_rover_route(own, ["bram_bay", "crop_fields"], GameState.HOST_PLAYER_ID) != "":
		problem = "Precondition: the route should be set."
	else:
		FarmCommands.guest = true
		GameState.step_autopilot(1.0)
		FarmCommands.guest = saved_guest
		if GameState.parked_rover_transform(own).origin != start:
			problem = "A guest must not step autopilot."
	if problem == "":
		# A long gap between ticks moves the rover by at most 0.25 s of travel.
		CoopRovers._last_autopilot_ms = 1000
		CoopRovers.tick(61000)  # fake clock; _drivers and _last_autopilot_ms are restored below
		var moved: float = GameState.parked_rover_transform(own).origin.distance_to(start)
		if moved <= 0.0 or moved > RoverAutopilot.SPEED_MPS * 0.25 + 0.01:
			problem = "CoopRovers.tick should clamp dt to 0.25 s (moved %.2f m)." % moved
		elif CoopRovers.speed(own) != 0.0:
			problem = "Solo, a routed rover reports no pose speed."
	if problem == "":
		var rover := RoverController.new()
		rover.rover_id = own
		var at := GameState.parked_rover_transform(own).origin
		var refusal := CoopWalkers.get_out(GameState.HOST_PLAYER_ID, at.x + 2.0, at.z)
		if rover.is_stopped() or refusal != RoverController.STOP_FIRST or CoopWalkers.is_out(GameState.HOST_PLAYER_ID):
			problem = "Both driver and host must refuse to get out during autopilot."
		rover.free()
	if problem == "":
		var tree := Engine.get_main_loop() as SceneTree
		var paused := tree.paused
		var pose := GameState.parked_rover_transform(own)
		var fuel := GameState.rover_fuel_liters(own)
		var charge := GameState.rover_charge(own)
		tree.paused = true
		CoopRovers.tick(62000)
		CoopRovers.tick(63000)
		tree.paused = false
		CoopRovers.tick(70000)
		if GameState.parked_rover_transform(own) != pose or GameState.rover_fuel_liters(own) != fuel or GameState.rover_charge(own) != charge:
			problem = "A pause must cost no fuel or charge and leave no time to catch up."
		CoopRovers.tick(70100)
		tree.paused = paused
		if GameState.parked_rover_transform(own) == pose:
			problem = "The route should move again after the pause."
	CoopRovers._last_autopilot_ms = saved_ms
	CoopRovers._drivers = saved_drivers
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back
