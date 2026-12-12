extends RefCounted
## Slice 219: the rover battery sensor. Pure rules, the host's drain and recharge, the
## save, the guest's copy and the phone row.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(7)
	return gs


func test_voltage_runs_from_empty_to_full_and_clamps() -> String:
	if not is_equal_approx(RoverBattery.voltage(0.0), 21.0) or not is_equal_approx(RoverBattery.voltage(1.0), 25.2):
		return "The pack must read 21.0 V empty and 25.2 V full."
	if not is_equal_approx(RoverBattery.voltage(2.0), 25.2) or not is_equal_approx(RoverBattery.voltage(-1.0), 21.0):
		return "A charge outside 0..1 must clamp."
	if not is_equal_approx(RoverBattery.voltage(0.5), 23.1):
		return "Half a charge must read 23.1 V."
	return ""


func test_driving_drains_in_proportion_and_stops_at_empty() -> String:
	var one: float = RoverBattery.drained(1.0, 1000.0)
	var two: float = RoverBattery.drained(1.0, 2000.0)
	if not is_equal_approx(1.0 - two, 2.0 * (1.0 - one)):
		return "Twice the distance must take twice the charge."
	if RoverBattery.drained(0.01, 1.0e6) != 0.0:
		return "The charge must stop at 0."
	if RoverBattery.drained(0.5, -5.0) != 0.5 or RoverBattery.drained(0.5, NAN) != 0.5:
		return "A bad distance must take nothing."
	return ""


func test_the_reading_text_is_sp811_clean_and_banded() -> String:
	if RoverBattery.text(24.6) != "24.6 V":
		return "The reading must be a number, a space and V, got '%s'." % RoverBattery.text(24.6)
	if RoverBattery.band(1.0) != RoverBattery.OK or RoverBattery.band(0.2) != RoverBattery.WARN or RoverBattery.band(0.05) != RoverBattery.FAIL:
		return "The bands must be OK, WARN and FAIL by charge."
	if RoverBattery.band(0.25) != RoverBattery.OK or RoverBattery.band(0.10) != RoverBattery.WARN:
		return "The band edges belong to the better band: 0.25 is OK, 0.10 is WARN."
	if RoverBattery.band(0.2499) != RoverBattery.WARN or RoverBattery.band(0.0999) != RoverBattery.FAIL:
		return "Just under an edge must be the worse band."
	return ""


func test_the_protocol_is_pinned_and_the_host_alone_owns_the_charge() -> String:
	if CoopSession.PROTOCOL != 112:
		return "Slice 219 pins the protocol at 112, got %d." % CoopSession.PROTOCOL
	for action: StringName in FarmCommands.ACTIONS:
		if "battery" in str(action) and action != &"check_rover_battery":
			return "No command may set the battery: '%s'." % action
	return ""


func test_a_band_change_is_announced_even_inside_one_display_step() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	var heard: Array[int] = [0]
	gs.battery_changed.connect(func() -> void: heard[0] += 1)
	# 21.42 V (charge 0.10) sits inside the 21.4 V display step; 0.1071 shows 21.4 V too.
	gs.rover_battery["rover_1"] = 0.1071
	gs.drain_rover_battery("rover_1", 10.0)  # 0.1071 -> 0.1051: same 21.4 V, same band
	var same: int = heard[0]
	gs.rover_battery["rover_1"] = 0.1005
	gs.drain_rover_battery("rover_1", 5.0)  # 0.1005 -> 0.0995: same 21.4 V, WARN -> FAIL
	var crossed: int = heard[0]
	var same_volts: bool = is_equal_approx(RoverBattery.shown_voltage(0.1005), RoverBattery.shown_voltage(0.0995))
	FarmCommands.guest = held
	gs.free()
	if not same_volts:
		return "Precondition: both charges must show the same voltage."
	if same != 0:
		return "A move inside one step and one band must stay quiet."
	return "" if crossed == 1 else "Crossing into red must be announced, heard %d." % crossed


func test_the_host_drains_driven_rovers_and_a_new_day_recharges() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	var problem: String = ""
	if gs.rover_charge("rover_1") != 1.0:
		problem = "A rover with no entry must be full."
	gs.add_rover_usage(1000.0, "", "rover_1")
	gs.add_rover_usage(500.0, "", "rover_2")
	if problem == "" and (not is_equal_approx(gs.rover_charge("rover_1"), 0.8) or not is_equal_approx(gs.rover_charge("rover_2"), 0.9)):
		problem = "Driving must drain each rover by its own metres, got %s." % gs.rover_battery
	gs.add_rover_usage(1000.0)
	if problem == "" and gs.rover_battery.size() != 2:
		problem = "Wear with no rover must not make an entry."
	var heard: Array[int] = [0]
	gs.battery_changed.connect(func() -> void: heard[0] += 1)
	gs._on_day_started(1)
	if problem == "" and (not gs.rover_battery.is_empty() or gs.rover_charge("rover_1") != 1.0):
		problem = "A new day must recharge every rover."
	if problem == "" and heard[0] != 1:
		problem = "The host must announce the overnight recharge once, heard %d." % heard[0]
	FarmCommands.guest = held
	gs.free()
	return problem


func test_the_farm_hears_of_a_change_only_when_the_reading_moves() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	var heard: Array[int] = [0]
	gs.battery_changed.connect(func() -> void: heard[0] += 1)
	for i: int in 10:
		gs.drain_rover_battery("rover_1", 1.0)  # 10 m: 0.002 of the charge, under a 0.1 V step
	var quiet: int = heard[0]
	gs.drain_rover_battery("rover_1", 1000.0)
	var loud: int = heard[0]
	FarmCommands.guest = held
	gs.free()
	if quiet != 0:
		return "Ten metres must not be announced."
	return "" if loud == 1 else "A step of 0.1 V must be announced once, heard %d." % loud


func test_a_guest_never_changes_the_charge() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = true
	gs.drain_rover_battery("rover_1", 1000.0)
	gs.add_rover_usage(1000.0, "", "rover_1")
	gs.rover_battery["rover_2"] = 0.4
	var heard: Array[int] = [0]
	gs.battery_changed.connect(func() -> void: heard[0] += 1)
	gs._on_day_started(1)
	var kept: bool = gs.rover_battery.size() == 1 and is_equal_approx(gs.rover_charge("rover_2"), 0.4)
	var changed: bool = not (gs.rover_battery.size() == 1 and gs.rover_battery.has("rover_2"))
	FarmCommands.guest = held
	gs.free()
	if changed or not kept:
		return "A guest must only show the host's charge."
	return "A guest's new day must not touch or announce the charge." if heard[0] != 0 else ""


func test_the_autopilot_drains_the_routed_rover() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	var rid: String = gs.rover_for(gs.HOST_PLAYER_ID)
	gs.park_rover(rid, Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("crop_fields")))
	var problem: String = gs.set_rover_route(rid, ["bram_bay", "crop_fields"], gs.HOST_PLAYER_ID)
	if problem == "":
		gs.step_autopilot(1.0)
		if not gs.rover_charge(rid) < 1.0:
			problem = "An autopilot step must drain the routed rover, got %f." % gs.rover_charge(rid)
	FarmCommands.guest = held
	gs.free()
	return problem


func test_the_charge_saves_and_a_guest_sees_the_hosts_value() -> String:
	var host: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	host.drain_rover_battery("rover_1", 1500.0)
	var data: Dictionary = host.farm_to_dict()
	var other: GameStateScript = _state()
	var problem: String = other.farm_from_dict(data)
	if problem == "" and not is_equal_approx(other.rover_charge("rover_1"), host.rover_charge("rover_1")):
		problem = "The charge must come back as saved, got %f." % other.rover_charge("rover_1")
	if problem == "" and not "rover_battery" in (FarmSync.SHOWN_BY.get(&"battery_changed", []) as Array):
		problem = "FarmSync must carry the battery on battery_changed."
	if problem == "":
		var bytes: PackedByteArray = FarmSync.capture(host)
		var guest: GameStateScript = _state()
		var elapsed: float = GameClock.elapsed_days
		var open: bool = SaveGame.farm_open
		FarmCommands.guest = true
		problem = FarmSync.update(bytes, guest)
		FarmCommands.guest = held
		GameClock.elapsed_days = elapsed
		SaveGame.farm_open = open
		if problem == "" and not is_equal_approx(guest.rover_charge("rover_1"), host.rover_charge("rover_1")):
			problem = "The guest must see the host's charge, got %f." % guest.rover_charge("rover_1")
		guest.free()
	FarmCommands.guest = held
	host.free()
	other.free()
	return problem


func test_an_old_save_is_full_and_a_damaged_one_is_refused_or_clamped() -> String:
	var host: GameStateScript = _state()
	var data: Dictionary = host.farm_to_dict()
	data.erase("rover_battery")
	var old: GameStateScript = _state()
	var problem: String = old.farm_from_dict(data)
	if problem != "" or old.rover_charge("rover_1") != 1.0:
		problem = "A save with no battery must load full: %s" % problem
	var long_key: String = "x".repeat(CoopSession.MAX_TEXT + 1)
	var crowd: Dictionary = {}
	for i: int in GameStateScript.MAX_KNOWN_GUESTS + 3:
		crowd["rover_%d" % i] = 0.5
	for bad: Variant in [{ "rover_1": "full" }, { "": 0.5 }, { "rover_1": NAN }, [0.5], { "rover_1": INF }, { "rover_1": -INF }, { "rover_1": true }, { 1: 0.5 }, { long_key: 0.5 }, crowd]:
		var broken: Dictionary = host.farm_to_dict()
		broken["rover_battery"] = bad
		if problem == "" and host.farm_dict_problem(broken) == "":
			problem = "A damaged battery entry must be refused: %s." % [bad]
	var wide: Dictionary = host.farm_to_dict()
	wide["rover_battery"] = { "rover_1": 7.0, "rover_2": -3.0 }
	if problem == "":
		problem = old.farm_from_dict(wide)
	if problem == "" and (old.rover_battery["rover_1"] != 1.0 or old.rover_battery["rover_2"] != 0.0):
		problem = "An out of range charge must clamp to 0..1."
	host.free()
	old.free()
	return problem


func test_the_phone_row_reads_the_voltage_and_clears_when_away() -> String:
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	var label: Label = hud.get_node("%SpeedLabel").get_parent().get_node("BatteryLabel")
	var problem: String = ""
	hud.set_battery(1.0)
	if label.text != "BATTERY  25.2 V" or not label.visible:
		problem = "A full pack must show 'BATTERY  25.2 V', got '%s'." % label.text
	if problem == "" and label.get_theme_color("font_color") != FieldPhoneHUD.COLOR_OK:
		problem = "A full pack must read OK."
	hud.set_battery(0.2)
	if problem == "" and label.get_theme_color("font_color") != FieldPhoneHUD.COLOR_WARN:
		problem = "A low pack must read amber."
	hud.set_battery(0.05)
	if problem == "" and (label.text != "BATTERY  21.2 V" or label.get_theme_color("font_color") != FieldPhoneHUD.COLOR_FAIL):
		problem = "A nearly flat pack must read red, got '%s'." % label.text
	hud.set_rover_away()
	if problem == "" and label.text != "BATTERY  --":
		problem = "An away rover must show 'BATTERY  --', got '%s'." % label.text
	if problem == "" and label.has_theme_color_override("font_color"):
		problem = "An away rover must clear the colour."
	hud.set_battery(0.0)
	if problem == "" and label.text != "BATTERY  21.0 V  EMPTY":
		problem = "An empty pack must say EMPTY, got '%s'." % label.text
	(Engine.get_main_loop() as SceneTree).root.remove_child(hud)
	hud.free()
	return problem


func test_the_pack_runs_to_exactly_zero_and_says_so() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	var heard: Array[int] = [0]
	# Inside one display step and one band, landing under RESIDUE snaps to 0.
	gs.rover_battery["rover_1"] = RoverBattery.DRAIN_PER_M * 10.0 + 1.0e-9
	gs.battery_changed.connect(func() -> void: heard[0] += 1)
	for i: int in 10:
		gs.drain_rover_battery("rover_1", 1.0)
	var left: float = gs.rover_charge("rover_1")
	FarmCommands.guest = held
	gs.free()
	if left != 0.0:
		return "The pack must end at exactly 0, got %s." % String.num_scientific(left)
	return "" if heard[0] == 1 else "Running empty must be announced once, heard %d." % heard[0]


func test_the_autopilot_leaves_an_empty_rover_and_keeps_its_route() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	var rid: String = gs.rover_for(gs.HOST_PLAYER_ID)
	var from := Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("crop_fields"))
	gs.park_rover(rid, from)
	var problem: String = gs.set_rover_route(rid, ["bram_bay", "crop_fields"], gs.HOST_PLAYER_ID)
	gs.rover_battery[rid] = 0.0
	gs.step_autopilot(1.0)
	if problem == "" and (gs.parked_rover_transform(rid) != from or not gs.rover_routes.has(rid) or gs.is_autopilot_moving(rid)):
		problem = "An empty rover must stay put and keep its route."
	gs._on_day_started(1)
	gs.step_autopilot(1.0)
	gs.step_autopilot(1.0)
	if problem == "" and gs.parked_rover_transform(rid) == from:
		problem = "The route must resume after the overnight charge."
	FarmCommands.guest = held
	gs.free()
	return problem


func test_an_empty_rover_does_not_drive() -> String:
	var rover := RoverController.new()
	rover.rover_id = "rover_flat_test"
	var held_transforms: Dictionary = GameState.rover_transforms.duplicate()
	(Engine.get_main_loop() as SceneTree).root.add_child(rover)
	var held: Dictionary = GameState.rover_battery.duplicate()
	GameState.rover_battery[rover.rover_id] = 0.0
	rover._applied_throttle = 1.0
	rover._drive(0.1)
	var flat_speed: float = rover.speed_mps()
	GameState.rover_battery.erase(rover.rover_id)
	rover._drive(0.1)
	var full_speed: float = rover.speed_mps()
	GameState.rover_battery = held
	(Engine.get_main_loop() as SceneTree).root.remove_child(rover)
	rover.free()
	GameState.rover_transforms = held_transforms
	if flat_speed != 0.0:
		return "An empty rover must not pick up speed, got %f." % flat_speed
	return "" if full_speed > 0.0 else "A charged rover must still drive."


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
		problem = "A charged rover must still go home by the hub."
	if problem == "" and gs.move_rover(false, gs.local_player_id) == "":
		problem = "A charged rover must still require the pad and hub."
	gs.rover_battery[gs.TUNNEL_ROVER] = 0.0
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
	# Next day recharges and fast_travel works with no soft-lock.
	gs._on_day_started(1)
	if problem == "" and gs.rover_charge(gs.TUNNEL_ROVER) != 1.0:
		problem = "Next day must recharge the tunnel rover."
	gs._set_place(gs.local_player_id, ZonePresence.DOME, 0)
	if problem == "" and not gs.zones_unlocked.has(gs.TUNNELS_ZONE):
		gs.zones_unlocked.append(gs.TUNNELS_ZONE)
	var travel: String = gs.fast_travel(gs.TUNNELS_ZONE, gs.local_player_id)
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
	gs.rover_battery[gs.TUNNEL_ROVER] = 0.0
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


func test_battery_refused_emits_on_empty_and_resets_on_foot() -> String:
	var held_transforms: Dictionary = GameState.rover_transforms.duplicate()
	var rover := RoverController.new()
	rover.rover_id = GameState.ROVER
	(Engine.get_main_loop() as SceneTree).root.add_child(rover)
	var held_bat: Dictionary = GameState.rover_battery.duplicate()
	var held_out: Dictionary = CoopWalkers.out.duplicate()
	var heard: Array[String] = []
	rover.battery_refused.connect(func(reason: String) -> void: heard.append(reason))
	GameState.rover_battery[rover.rover_id] = 0.0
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
	GameState.rover_battery = held_bat
	CoopWalkers.out = held_out
	(Engine.get_main_loop() as SceneTree).root.remove_child(rover)
	rover.free()
	GameState.rover_transforms = held_transforms
	if while_in != 1 or on_foot_count != 1:
		return "battery_refused must emit once on becoming flat and stay quiet on foot, got %d/%d." % [while_in, on_foot_count]
	return "" if reboarded_count == 2 and heard[0] == RoverController.FLAT_TEXT else "Re-boarding a flat rover must emit again, got %d." % reboarded_count


func test_flat_text_for_driver_passenger_and_on_foot() -> String:
	var MainFarmScript: GDScript = preload("res://scripts/main_farm.gd")
	var farm: Node = MainFarmScript.new()
	var rover := RoverController.new()
	rover.rover_id = GameState.ROVER
	farm._rover = rover
	var held_bat: Dictionary = GameState.rover_battery.duplicate()
	var held_out: Dictionary = CoopWalkers.out.duplicate()
	var held_riding: Dictionary = CoopWalkers.riding.duplicate()
	GameState.rover_battery[GameState.ROVER] = 0.0
	GameState.rover_battery["rover_player_2"] = 0.0
	CoopWalkers.out.erase(GameState.local_player_id)
	CoopWalkers.riding.erase(GameState.local_player_id)
	var driver_text: String = farm._flat_text()
	CoopWalkers.out[GameState.local_player_id] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var foot_text: String = farm._flat_text()
	CoopWalkers.out.erase(GameState.local_player_id)
	CoopWalkers.riding[GameState.local_player_id] = "rover_player_2"
	var passenger_text: String = farm._flat_text()
	GameState.rover_battery = held_bat
	CoopWalkers.out = held_out
	CoopWalkers.riding = held_riding
	rover.free()
	farm.free()
	if driver_text != RoverController.FLAT_TEXT or passenger_text != RoverController.FLAT_TEXT:
		return "Driver and passenger on a flat rover must see FLAT_TEXT."
	return "" if foot_text == "" else "A player on foot must not see FLAT_TEXT, got '%s'." % foot_text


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
	if not gs._zone_rover_empty() or gs.rover_charge(gs.TUNNEL_ROVER) != 0.0:
		problem = "Driving a lent rover to 0 must drain TUNNEL_ROVER and trigger _zone_rover_empty()."
	if problem == "" and gs.rover_charge(gs.ROVER) != 1.0:
		problem = "Driving a lent rover must not drain the farm rover id."
	if problem == "" and gs.leave_zone(gs.local_player_id) != "":
		problem = "Drained lent rover must allow tow through leave_zone."
	FarmCommands.guest = held
	gs.free()
	return problem


func test_zone_tow_verb_and_subclasses_inherit_empty_handler() -> String:
	var BasaltScript: GDScript = preload("res://scripts/basalt_tunnels.gd")
	if BasaltScript.VERB_TOW == "Walk out":
		return "Tow verb must not say Walk out."
	var held_bat: Dictionary = GameState.rover_battery.duplicate()
	var held_transforms: Dictionary = GameState.rover_transforms.duplicate()
	var held_zone: String = GameState.rover_zone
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
	GameState.rover_battery[GameState.TUNNEL_ROVER] = 0.0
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
		root.add_child(zone)
		zone.set_process(false)
		var target: Dictionary = zone.verb_target()
		var verb: String = str(target.get("verb", ""))
		if not verb.begins_with(BasaltScript.VERB_TOW) or not "50 CR" in verb or not "2 ore" in verb:
			problem = "%s must offer '%s' with cost when flat, got %s." % [scene_path, BasaltScript.VERB_TOW, target]
		if problem == "":
			var ev := InputEventAction.new()
			ev.action = &"interact"
			ev.pressed = true
			zone._unhandled_input(ev)
			if zone._moving or not ("TOW: You are not in a zone." in zone._hud._log_lines):
				problem = "%s E handler must call _tow_out when flat." % scene_path
		root.remove_child(zone)
		zone.free()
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
	GameState.rover_battery = held_bat
	ZoneDepth.set_local(0, {})  # the zone scenes leave their own map in use
	return problem


func test_tow_out_handles_success_failure_and_guest() -> String:
	var held_bat: Dictionary = GameState.rover_battery.duplicate()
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
		GameState.rover_battery[GameState.TUNNEL_ROVER] = 0.0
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
	GameState.rover_battery = held_bat
	ZoneDepth.set_local(0, {})  # the zone scenes leave their own map in use
	return problem


func test_field_phone_shows_empty_for_guest_after_battery_sync() -> String:
	var host: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	host.rover_battery["rover_player_2"] = RoverBattery.DRAIN_PER_M
	host.drain_rover_battery("rover_player_2", 1.0)
	var bytes: PackedByteArray = FarmSync.capture(host)
	var guest: GameStateScript = _state()
	var elapsed: float = GameClock.elapsed_days
	var open: bool = SaveGame.farm_open
	var host_charge: float = host.rover_charge("rover_player_2")
	var before: float = guest.rover_charge("rover_player_2")
	FarmCommands.guest = true
	var problem: String = FarmSync.update(bytes, guest)
	FarmCommands.guest = held
	GameClock.elapsed_days = elapsed
	SaveGame.farm_open = open
	var after: float = guest.rover_charge("rover_player_2")
	var other: float = guest.rover_charge("rover_player_3")
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	tree.root.add_child(hud)
	hud.set_battery(after)
	var label: Label = hud.get_node("%SpeedLabel").get_parent().get_node("BatteryLabel") as Label
	var text: String = label.text
	hud.set_battery(other)
	var other_text: String = label.text
	tree.root.remove_child(hud)
	hud.free()
	guest.free()
	host.free()
	if problem != "":
		return problem
	if before != 1.0:
		return "Guest rover_player_2 must start full, got %s." % before
	if host_charge != 0.0:
		return "Host rover_player_2 must be empty, got %s." % host_charge
	if after != 0.0:
		return "Guest rover_player_2 must be empty after sync, got %s." % after
	if other != 1.0:
		return "Guest rover_player_3 must stay full, got %s." % other
	if other_text.contains("EMPTY"):
		return "Rover 3 label must not say EMPTY, got '%s'." % other_text
	return "" if text == "BATTERY  21.0 V  EMPTY" else "Guest phone must show EMPTY after sync, got '%s'." % text
