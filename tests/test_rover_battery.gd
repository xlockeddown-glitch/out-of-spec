extends RefCounted
## Slice 219: the rover battery sensor. Pure rules, the host's drain and recharge, the
## save, the guest's copy and the phone row.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")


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
	if CoopSession.PROTOCOL != ProtocolPin.EXPECTED:
		return "Slice 219 pins the protocol at %d, got %d." % [ProtocolPin.EXPECTED, CoopSession.PROTOCOL]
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


func test_a_lent_tractor_keeps_its_own_battery_underground() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	var rid := gs.rover_for("player_2")
	gs.rover_battery[rid] = 0.2
	gs.rover_battery[gs.TUNNEL_ROVER] = 0.9
	gs.rover_zone = AquiferDepth.ZONE
	gs.rover_lent_from = rid
	gs.rover_lent = true
	var before := gs.rover_charge(gs.TUNNEL_ROVER)
	gs.add_rover_usage(100.0, "player_2", gs.TUNNEL_ROVER)
	var after := gs.rover_charge(gs.TUNNEL_ROVER)
	gs.rover_zone = ""
	var problem := ""
	if before != 0.2 or not is_equal_approx(after, RoverBattery.drained(before, 100.0)) or gs.rover_charge(rid) != after:
		problem = "The guest's charge changed at the entrance or exit."
	elif gs.rover_charge(gs.TUNNEL_ROVER) != 0.9 or gs.rover_charge(gs.ROVER) != 1.0:
		problem = "The trip drained a parked rover."
	FarmCommands.guest = held
	gs.free()
	return problem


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
	if problem == "" and label.get_theme_color("font_color") != ScopeTheme.on_card(FieldPhoneHUD.COLOR_OK):
		problem = "A full pack must read OK."
	hud.set_battery(0.2)
	if problem == "" and label.get_theme_color("font_color") != ScopeTheme.on_card(FieldPhoneHUD.COLOR_WARN):
		problem = "A low pack must read amber."
	hud.set_battery(0.05)
	if problem == "" and (label.text != "BATTERY  21.2 V" or label.get_theme_color("font_color") != ScopeTheme.on_card(FieldPhoneHUD.COLOR_FAIL)):
		problem = "A nearly flat pack must read red, got '%s'." % label.text
	hud.set_rover_away()
	if problem == "" and label.text != "BATTERY  --":
		problem = "An away rover must show 'BATTERY  --', got '%s'." % label.text
	if problem == "" and label.get_theme_color("font_color") != ScopeTheme.CARD_INK_MUTED:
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
