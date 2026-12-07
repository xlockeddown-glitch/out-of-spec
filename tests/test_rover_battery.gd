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
	return ""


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
	gs._on_day_started(1)
	if problem == "" and (not gs.rover_battery.is_empty() or gs.rover_charge("rover_1") != 1.0):
		problem = "A new day must recharge every rover."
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
	var changed: bool = not gs.rover_battery.is_empty()
	FarmCommands.guest = held
	gs.free()
	return "A guest must only show the host's charge." if changed else ""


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
	if problem == "" and not FarmSync.SHOWN_BY.has(&"battery_changed"):
		problem = "FarmSync must carry the battery."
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
	for bad: Variant in [{ "rover_1": "full" }, { "": 0.5 }, { "rover_1": NAN }, [0.5]]:
		var broken: Dictionary = host.farm_to_dict()
		broken["rover_battery"] = bad
		if problem == "" and host.farm_dict_problem(broken) == "":
			problem = "A damaged battery entry must be refused: %s." % [bad]
	var wide: Dictionary = host.farm_to_dict()
	wide["rover_battery"] = { "rover_1": 7.0, "rover_2": -3.0 }
	if problem == "":
		problem = old.farm_from_dict(wide)
	if problem == "" and (old.rover_charge("rover_1") != 1.0 or old.rover_battery["rover_2"] != 0.0):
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
	hud.set_battery(0.05)
	if problem == "" and (label.text != "BATTERY  21.2 V" or label.get_theme_color("font_color") != FieldPhoneHUD.COLOR_FAIL):
		problem = "A nearly flat pack must read red, got '%s'." % label.text
	hud.set_rover_away()
	if problem == "" and label.text != "BATTERY  --":
		problem = "An away rover must show 'BATTERY  --', got '%s'." % label.text
	(Engine.get_main_loop() as SceneTree).root.remove_child(hud)
	hud.free()
	return problem
