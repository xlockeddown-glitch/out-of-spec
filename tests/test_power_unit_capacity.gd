extends RefCounted
## Slice 256: Power Unit fuel range. Pure Loadout/RoverBattery rules, host-only
## GameState drain with owner/driver pack selection, old-save compatibility and empty stop.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(7)
	return gs


func test_loadout_capacity_per_part_default_unknown_and_clamp() -> String:
	if &"capacity" in Loadout.DRIVE_KEYS:
		return "Capacity must stay out of Loadout.DRIVE_KEYS."
	if not is_equal_approx(Loadout.capacity(Loadout.default_parts()), 1.0):
		return "Default parts must have capacity 1.0, got %f." % Loadout.capacity(Loadout.default_parts())
	var expected: Dictionary = {
		&"thermal_diesel_block": 1.0,
		&"twin_cell_battery_pack": 1.5,
		&"folding_solar_array": 1.2,
		&"silk_coil_harmonic_cell": 0.8,
	}
	for id: StringName in expected:
		var got: float = Loadout.capacity({ Loadout.POWER: id })
		if not is_equal_approx(got, float(expected[id])):
			return "%s must have capacity %f, got %f." % [id, float(expected[id]), got]
	for odd: Variant in [{}, null, "bad", { Loadout.POWER: &"no_such_power" }, { Loadout.POWER: 42 }]:
		if not is_equal_approx(Loadout.capacity(odd), 1.0):
			return "Unknown or missing part must give 1.0, got %f for %s." % [Loadout.capacity(odd), [odd]]
	var entry: Dictionary = Loadout.part(Loadout.POWER, &"twin_cell_battery_pack")
	var held: float = float(entry["capacity"])
	entry["capacity"] = 5.0
	var high: float = Loadout.capacity({ Loadout.POWER: &"twin_cell_battery_pack" })
	entry["capacity"] = 0.1
	var low: float = Loadout.capacity({ Loadout.POWER: &"twin_cell_battery_pack" })
	entry["capacity"] = -1.0
	var neg: float = Loadout.capacity({ Loadout.POWER: &"twin_cell_battery_pack" })
	entry["capacity"] = NAN
	var nan_cap: float = Loadout.capacity({ Loadout.POWER: &"twin_cell_battery_pack" })
	entry["capacity"] = held
	if not is_equal_approx(high, 2.0) or not is_equal_approx(low, 0.5):
		return "Capacity must clamp to [0.5, 2.0], got high=%f low=%f." % [high, low]
	if not is_equal_approx(neg, 1.0) or not is_equal_approx(nan_cap, 1.0):
		return "Non-positive or NaN table capacity must fall back to 1.0, got neg=%f nan=%f." % [neg, nan_cap]
	return ""


func test_rover_battery_drained_scales_by_capacity_and_handles_bad_values() -> String:
	var base: float = RoverBattery.drained(1.0, 1500.0)
	var base_explicit: float = RoverBattery.drained(1.0, 1500.0, 1.0)
	if not is_equal_approx(base, 0.7) or base != base_explicit:
		return "Default capacity must match old behaviour (0.7), got %f vs %f." % [base, base_explicit]
	var big: float = RoverBattery.drained(1.0, 1500.0, 1.5)
	if not is_equal_approx(1.0 - big, (1.0 - base) * (2.0 / 3.0)):
		return "Capacity 1.5 must use 2/3 the charge, got left=%f." % big
	var small: float = RoverBattery.drained(1.0, 1000.0, 0.8)
	var base_1k: float = RoverBattery.drained(1.0, 1000.0)
	if not is_equal_approx(1.0 - small, (1.0 - base_1k) * 1.25):
		return "Capacity 0.8 must use 1.25x the charge, got left=%f." % small
	for bad: float in [0.0, -0.5, NAN, INF, -INF]:
		if RoverBattery.drained(1.0, 1500.0, bad) != base:
			return "Bad capacity %s must count as 1.0." % [bad]
	return ""


func test_twin_cell_host_loadout_drains_less_than_diesel() -> String:
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	var diesel: GameStateScript = _state()
	diesel.set_loadout("", Loadout.encode({ Loadout.POWER: &"thermal_diesel_block" }))
	diesel.add_rover_usage(1500.0, diesel.HOST_PLAYER_ID, diesel.ROVER)
	var diesel_left: float = diesel.rover_fuel_litres(diesel.ROVER)
	var twin: GameStateScript = _state()
	twin.set_loadout("", Loadout.encode({ Loadout.POWER: &"twin_cell_battery_pack" }))
	twin.add_rover_usage(1500.0, twin.HOST_PLAYER_ID, twin.ROVER)
	var twin_left: float = twin.rover_fuel_litres(twin.ROVER)
	FarmCommands.guest = held
	diesel.free()
	twin.free()
	if not is_equal_approx(diesel_left, 14.0) or not is_equal_approx(twin_left, 16.0):
		return "Twin-cell must drain less than diesel (expected 16 L vs 14 L, got %f vs %f)." % [twin_left, diesel_left]
	return ""


func test_guest_own_rover_uses_owners_pack_not_hosts() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	gs.set_loadout("", Loadout.encode({ Loadout.POWER: &"twin_cell_battery_pack" }), gs.HOST_PLAYER_ID)
	gs.set_loadout("", Loadout.encode({ Loadout.POWER: &"silk_coil_harmonic_cell" }), "player_2")
	var guest_rover: String = gs.rover_id_for("player_2")
	gs.rover_owners[guest_rover] = "player_2"
	var cap_no_arg: float = gs.rover_capacity(guest_rover)
	var cap_host_arg: float = gs.rover_capacity(guest_rover, gs.HOST_PLAYER_ID)
	gs.add_rover_usage(1000.0, gs.HOST_PLAYER_ID, guest_rover)
	var left: float = gs.rover_fuel_litres(guest_rover)
	FarmCommands.guest = held
	gs.free()
	if not is_equal_approx(cap_no_arg, 0.8) or not is_equal_approx(cap_host_arg, 0.8):
		return "Guest's own rover must use owner's capacity 0.8, got %f / %f." % [cap_no_arg, cap_host_arg]
	return "" if is_equal_approx(left, 15.0) else "Guest's own rover must drain at 0.8 capacity (15 L left), got %f." % left


func test_drivers_pack_is_used_when_driver_is_passed_or_active() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	var held_drivers: Dictionary = CoopRovers._drivers.duplicate(true)
	FarmCommands.guest = false
	gs.set_loadout("", Loadout.encode({ Loadout.POWER: &"thermal_diesel_block" }), gs.HOST_PLAYER_ID)
	gs.set_loadout("", Loadout.encode({ Loadout.POWER: &"twin_cell_battery_pack" }), "player_2")
	gs.add_rover_usage(1500.0, "player_2", gs.TUNNEL_ROVER)
	var passed_left: float = gs.rover_fuel_litres(gs.TUNNEL_ROVER)
	# Without player_id, active CoopRovers.driver() supplies the pack.
	CoopRovers._drivers[gs.ROVER] = ["player_2", Time.get_ticks_msec() + 5000]
	var active_cap: float = gs.rover_capacity(gs.ROVER)
	gs.drain_rover_fuel(gs.ROVER, 1500.0)
	var active_left: float = gs.rover_fuel_litres(gs.ROVER)
	CoopRovers._drivers = held_drivers
	FarmCommands.guest = held
	gs.free()
	if not is_equal_approx(passed_left, 16.0):
		return "Passing player_2 must drain with their 1.5 pack (16 L left), got %f." % passed_left
	if not is_equal_approx(active_cap, 1.5) or not is_equal_approx(active_left, 16.0):
		return "Active driver's pack must be used when player_id is omitted, got cap=%f left=%f." % [active_cap, active_left]
	return ""


func test_old_save_loads_and_drains_identically() -> String:
	var host: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	host.drain_rover_battery(host.ROVER, 1000.0)
	var data: Dictionary = host.farm_to_dict()
	data.erase("player_loadouts")
	var loaded: GameStateScript = _state()
	var problem: String = loaded.farm_dict_problem(data)
	if problem == "":
		problem = loaded.farm_from_dict(data)
	var before: float = loaded.rover_charge(loaded.ROVER)
	loaded.add_rover_usage(1000.0, loaded.HOST_PLAYER_ID, loaded.ROVER)
	var after: float = loaded.rover_charge(loaded.ROVER)
	FarmCommands.guest = held
	host.free()
	loaded.free()
	if problem != "":
		return "Old save must load cleanly, got '%s'." % problem
	if not is_equal_approx(before, 0.8) or not is_equal_approx(after, 0.6):
		return "Old save must keep charge 0.8 and drain to 0.6, got %f -> %f." % [before, after]
	return ""


func test_empty_tank_still_stops_with_big_capacity_part() -> String:
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	gs.set_loadout("", Loadout.encode({ Loadout.POWER: &"twin_cell_battery_pack" }), gs.HOST_PLAYER_ID)
	# Full 1.5x tank is 7500 m; 5000 m leaves 1/3, another 2500 m empties it.
	gs.add_rover_usage(5000.0, gs.HOST_PLAYER_ID, gs.ROVER)
	var mid_empty: bool = RoverFuel.is_empty(gs.rover_fuel_litres(gs.ROVER))
	gs.add_rover_usage(2500.0, gs.HOST_PLAYER_ID, gs.ROVER)
	var at_zero: float = gs.rover_fuel_litres(gs.ROVER)
	var now_empty: bool = RoverFuel.is_empty(at_zero)
	gs.rover_zone = gs.TUNNELS_ZONE
	gs.add_rover_usage(7500.0, gs.HOST_PLAYER_ID, gs.TUNNEL_ROVER)
	var zone_empty: bool = gs._zone_rover_empty()
	FarmCommands.guest = held
	gs.free()
	if mid_empty:
		return "A 1.5x tank must not be empty after 5000 m."
	if at_zero != 0.0 or not now_empty or not zone_empty:
		return "A 1.5x tank at 0 must report empty (litres=%f, empty=%s, zone=%s)." % [at_zero, now_empty, zone_empty]
	return ""


func test_charge_never_leaves_unit_interval() -> String:
	for cap: float in [0.5, 0.8, 1.0, 1.2, 1.5, 2.0, 0.0, -1.0, NAN, INF]:
		for start: float in [-0.5, 0.0, 0.5, 1.0, 1.8]:
			for dist: float in [-10.0, 0.0, 500.0, 1.0e9, NAN]:
				var left: float = RoverBattery.drained(start, dist, cap)
				if not is_finite(left) or left < 0.0 or left > 1.0:
					return "Charge left 0..1: start=%s dist=%s cap=%s -> %s." % [start, dist, cap, left]
	var gs: GameStateScript = _state()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = false
	gs.set_loadout("", Loadout.encode({ Loadout.POWER: &"twin_cell_battery_pack" }), gs.HOST_PLAYER_ID)
	gs.set_loadout("", Loadout.encode({ Loadout.POWER: &"silk_coil_harmonic_cell" }), "player_2")
	gs.add_rover_usage(1000.0, gs.HOST_PLAYER_ID, gs.ROVER)
	gs.add_rover_usage(1000.0, "player_2", gs.ROVER)
	var swapped: float = gs.rover_charge(gs.ROVER)
	gs.add_rover_usage(1.0e6, "player_2", gs.ROVER)
	var drained_out: float = gs.rover_charge(gs.ROVER)
	FarmCommands.guest = held
	gs.free()
	if swapped < 0.0 or swapped > 1.0 or drained_out != 0.0:
		return "Swapping drivers and over-draining must stay in 0..1, got %f / %f." % [swapped, drained_out]
	return ""
