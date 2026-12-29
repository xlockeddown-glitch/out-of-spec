extends RefCounted
## Slice 258: FM-3 handheld multimeter check against the rover battery.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(7)
	return gs


func _give_fm3(gs: GameStateScript, err: float = 0.0) -> DriftingSensor:
	gs.owned_standards[gs.FM3_ID] = 1
	var fm3: DriftingSensor = gs.get_sensor(gs.FM3_ID)
	fm3.error = err
	return fm3


func test_fm3_reading_and_text_with_zero_nonzero_and_nonfinite_error() -> String:
	if not is_equal_approx(RoverBattery.fm3_reading(0.0, 0.0), 21.0):
		return "Empty pack with zero error must read 21.00 V."
	if not is_equal_approx(RoverBattery.fm3_reading(0.5, 0.0), 23.1):
		return "Half pack with zero error must read 23.10 V."
	if not is_equal_approx(RoverBattery.fm3_reading(1.0, 0.0), 25.2):
		return "Full pack with zero error must read 25.20 V."
	if not is_equal_approx(RoverBattery.fm3_reading(0.5, 0.014), 23.11):
		return "Positive error must add and snap to 0.01 V, got %f." % RoverBattery.fm3_reading(0.5, 0.014)
	if not is_equal_approx(RoverBattery.fm3_reading(0.5, -0.016), 23.08):
		return "Negative error must add and snap to 0.01 V, got %f." % RoverBattery.fm3_reading(0.5, -0.016)
	for bad: float in [NAN, INF, -INF]:
		if not is_equal_approx(RoverBattery.fm3_reading(0.5, bad), 23.1):
			return "Non-finite error %s must count as 0." % str(bad)
	if not is_equal_approx(RoverBattery.fm3_reading(1.5, 0.0), 25.2):
		return "Charge above 1 must clamp to 25.20 V, got %f." % RoverBattery.fm3_reading(1.5, 0.0)
	if not is_equal_approx(RoverBattery.fm3_reading(-0.5, 0.0), 21.0):
		return "Charge below 0 must clamp to 21.00 V, got %f." % RoverBattery.fm3_reading(-0.5, 0.0)
	if not is_equal_approx(RoverBattery.fm3_reading(1.5, 0.03), 25.23):
		return "Clamped charge must still add the error (25.23 V), got %f." % RoverBattery.fm3_reading(1.5, 0.03)
	if RoverBattery.fm3_text(24.63) != "24.63 V":
		return "fm3_text(24.63) must be '24.63 V', got '%s'." % RoverBattery.fm3_text(24.63)
	if RoverBattery.fm3_text(25.2) != "25.20 V":
		return "fm3_text(25.2) must pad to two decimals, got '%s'." % RoverBattery.fm3_text(25.2)
	return ""


func test_refusals_without_fm3_not_on_farm_and_rover_away() -> String:
	var gs: GameStateScript = _state()
	var problem: String = ""
	var no_fm3: Dictionary = gs.check_rover_battery()
	if not bool(no_fm3.get("refused", false)) or str(no_fm3.get("reason", "")) != "No FM-3 field meter on the colony yet.":
		problem = "Must refuse with the not-owned reason when FM-3 is not owned, got %s." % [no_fm3]
	var fm3: DriftingSensor = _give_fm3(gs, 0.0)
	if problem == "":
		# Owned but not in service: make it a non-standard with no calibrator.
		var old_role: String = fm3.role
		var old_cal: String = fm3.calibrated_by
		fm3.role = "instrument"
		fm3.calibrated_by = ""
		var idle: Dictionary = gs.check_rover_battery()
		fm3.role = old_role
		fm3.calibrated_by = old_cal
		if not gs.is_in_service(gs.FM3_ID):
			problem = "Precondition: restoring the FM-3 must put it back in service."
		elif not bool(idle.get("refused", false)) or str(idle.get("reason", "")) != "The FM-3 is not in service right now.":
			problem = "Must refuse with the not-in-service reason when owned but not in service, got %s." % [idle]
	if problem == "":
		gs._set_place(gs.local_player_id, ZonePresence.DOME, 0)
		var off_farm: Dictionary = gs.check_rover_battery()
		if not bool(off_farm.get("refused", false)) or str(off_farm.get("reason", "")) != "The rover battery check is done on the farm.":
			problem = "Must refuse with the farm reason when player is not on the farm, got %s." % [off_farm]
	if problem == "":
		gs._set_place(gs.local_player_id, ZonePresence.FARM, 0)
		gs.rover_zone = gs.TUNNELS_ZONE
		gs.rover_lent = true
		gs.rover_lent_from = gs.ROVER
		if gs.place_of(gs.local_player_id) != ZonePresence.FARM or not gs.rover_is_away(gs.rover_for(gs.local_player_id)):
			problem = "Precondition: player must be on the farm with the rover away, place=%s." % gs.place_of(gs.local_player_id)
		else:
			var away: Dictionary = gs.check_rover_battery()
			if not bool(away.get("refused", false)) or str(away.get("reason", "")) != "The rover is away. Bring it back to the farm first.":
				problem = "Must refuse with the away reason when the rover is away, got %s." % [away]
	if problem == "" and not gs.action_counts.is_empty():
		problem = "Refused checks must not increment action_counts, got %s." % [gs.action_counts]
	gs.free()
	return problem


func test_good_check_at_full_and_half_charge_and_count_increments() -> String:
	var gs: GameStateScript = _state()
	_give_fm3(gs, 0.0)
	var problem: String = ""
	gs.rover_battery[gs.ROVER] = 1.0
	var before: Dictionary = gs.rover_battery.duplicate(true)
	var full: Dictionary = gs.check_rover_battery()
	if gs.rover_battery != before:
		problem = "A successful check must not change rover_battery, got %s from %s." % [gs.rover_battery, before]
	elif bool(full.get("refused", true)):
		problem = "Full-charge check must succeed, got %s." % [full]
	elif not is_equal_approx(float(full.get("volts", 0.0)), 25.2) or not is_equal_approx(float(full.get("phone_volts", 0.0)), 25.2):
		problem = "Full charge must read 25.20 V / 25.2 V, got %s." % [full]
	elif int(full.get("band", -1)) != RoverBattery.OK:
		problem = "Full charge band must be OK, got %s." % [full]
	elif str(full.get("text", "")) != "FM-3 reads 25.20 V (phone 25.2 V)":
		problem = "Unexpected full-charge text: '%s'." % str(full.get("text", ""))
	if problem == "":
		gs.rover_battery[gs.ROVER] = 0.5
		before = gs.rover_battery.duplicate(true)
		var half: Dictionary = gs.check_rover_battery()
		if gs.rover_battery != before:
			problem = "A successful check must not change rover_battery, got %s from %s." % [gs.rover_battery, before]
		elif bool(half.get("refused", true)):
			problem = "Half-charge check must succeed, got %s." % [half]
		elif not is_equal_approx(float(half.get("volts", 0.0)), 23.1) or not is_equal_approx(float(half.get("phone_volts", 0.0)), 23.1):
			problem = "Half charge must read 23.10 V / 23.1 V, got %s." % [half]
		elif int(half.get("band", -1)) != RoverBattery.OK:
			problem = "Half charge band must be OK, got %s." % [half]
		elif str(half.get("text", "")) != "FM-3 reads 23.10 V (phone 23.1 V)":
			problem = "Unexpected half-charge text: '%s'." % str(half.get("text", ""))
	if problem == "":
		var entry: Dictionary = (gs.action_counts.get(gs.local_player_id, {}) as Dictionary).get(gs.BATTERY_CHECK_COUNT, {}) as Dictionary
		if int(entry.get("count", 0)) != 2 or int(entry.get("xp", -1)) != 0:
			problem = "Two good checks must count 2 with 0 XP, got %s." % [entry]
	gs.free()
	return problem


func test_reading_follows_fm3_error() -> String:
	var gs: GameStateScript = _state()
	var fm3: DriftingSensor = _give_fm3(gs, 0.03)
	gs.rover_battery[gs.ROVER] = 0.5
	var problem: String = ""
	if not is_equal_approx(fm3.error, 0.03):
		problem = "Precondition: FM-3 error must hold 0.03 V without clamping, got %f." % fm3.error
	if problem == "":
		var hi: Dictionary = gs.check_rover_battery()
		if bool(hi.get("refused", true)):
			problem = "Check with positive FM-3 error must succeed, got %s." % [hi]
		elif not is_equal_approx(float(hi.get("volts", 0.0)), 23.13):
			problem = "FM-3 reading must follow +0.03 V error (23.13 V), got %f." % float(hi.get("volts", 0.0))
		elif not is_equal_approx(float(hi.get("phone_volts", 0.0)), 23.1):
			problem = "Phone voltage must stay 23.1 V, got %f." % float(hi.get("phone_volts", 0.0))
		elif str(hi.get("text", "")) != "FM-3 reads 23.13 V (phone 23.1 V)":
			problem = "Unexpected +error text: '%s'." % str(hi.get("text", ""))
	if problem == "":
		fm3.error = -0.02
		var lo: Dictionary = gs.check_rover_battery()
		if not is_equal_approx(float(lo.get("volts", 0.0)), 23.08) or str(lo.get("text", "")) != "FM-3 reads 23.08 V (phone 23.1 V)":
			problem = "FM-3 reading must follow -0.02 V error (23.08 V), got %s." % [lo]
	gs.free()
	return problem


func test_band_follows_amber_and_red_charge() -> String:
	var gs: GameStateScript = _state()
	_give_fm3(gs, 0.0)
	var problem: String = ""
	var cases: Array = [
		[RoverBattery.WARN_BELOW - 0.01, RoverBattery.WARN],
		[RoverBattery.WARN_BELOW, RoverBattery.OK],
		[RoverBattery.FAIL_BELOW - 0.01, RoverBattery.FAIL],
		[RoverBattery.FAIL_BELOW, RoverBattery.WARN],
		[0.0, RoverBattery.FAIL],
	]
	for row: Array in cases:
		gs.rover_battery[gs.ROVER] = float(row[0])
		var got: Dictionary = gs.check_rover_battery()
		if bool(got.get("refused", true)) or int(got.get("band", -1)) != int(row[1]):
			problem = "Charge %f must give band %d, got %s." % [float(row[0]), int(row[1]), got]
			break
	gs.free()
	return problem


func test_guest_command_path_via_farm_commands_execute() -> String:
	var commands: Node = CommandsScript.new()
	var gs: GameStateScript = _state()
	commands.state = gs
	_give_fm3(gs, 0.02)
	gs.rover_battery[gs.rover_for("player_2")] = 0.5
	gs.rover_battery[gs.ROVER] = 0.9
	var problem: String = ""
	if gs.rover_for("player_2") == gs.ROVER:
		problem = "Precondition: player_2 must have its own rover, not the host's."
	elif not &"check_rover_battery" in CommandsScript.ACTIONS:
		problem = "check_rover_battery must be in FarmCommands.ACTIONS."
	elif not &"check_rover_battery" in CoopWalkers.ON_FOOT or not &"check_rover_battery" in CoopWalkers.WHILE_RIDING:
		problem = "check_rover_battery must be in CoopWalkers.ON_FOOT and WHILE_RIDING."
	elif commands.problem(&"check_rover_battery", []) != "":
		problem = "Zero arguments must validate: %s" % commands.problem(&"check_rover_battery", [])
	elif commands.problem(&"check_rover_battery", ["extra"]) == "":
		problem = "Extra arguments must be refused."
	if problem == "":
		var answer: Variant = commands.execute("player_2", &"check_rover_battery", [])
		if not answer is Dictionary:
			problem = "Guest command must return a Dictionary, got %s." % [answer]
		else:
			var dict: Dictionary = answer as Dictionary
			if bool(dict.get("refused", true)) or not is_equal_approx(float(dict.get("volts", 0.0)), 23.12):
				problem = "Guest check must read 23.12 V on host, got %s." % [dict]
			elif str(dict.get("text", "")) != "FM-3 reads 23.12 V (phone 23.1 V)":
				problem = "Unexpected guest text: '%s'." % str(dict.get("text", ""))
			else:
				var guest_count: int = int(((gs.action_counts.get("player_2", {}) as Dictionary).get(gs.BATTERY_CHECK_COUNT, {}) as Dictionary).get("count", 0))
				var host_count: int = int(((gs.action_counts.get(gs.local_player_id, {}) as Dictionary).get(gs.BATTERY_CHECK_COUNT, {}) as Dictionary).get("count", 0))
				if guest_count != 1 or host_count != 0:
					problem = "Count must credit player_2 alone, got guest=%d host=%d." % [guest_count, host_count]
		if problem == "":
			gs._set_place("player_2", ZonePresence.DOME, 0)
			var off: Variant = commands.execute("player_2", &"check_rover_battery", [])
			var off_dict: Dictionary = off as Dictionary if off is Dictionary else {}
			var count_after: int = int(((gs.action_counts.get("player_2", {}) as Dictionary).get(gs.BATTERY_CHECK_COUNT, {}) as Dictionary).get("count", 0))
			if not bool(off_dict.get("refused", false)) or str(off_dict.get("reason", "")) != "The rover battery check is done on the farm.":
				problem = "Guest off the farm must be refused with the farm reason, got %s." % [off]
			elif count_after != 1:
				problem = "A refused guest check must not count, got %d." % count_after
	gs.free()
	commands.free()
	return problem


func test_borrowed_tractor_supplies_both_battery_readings() -> String:
	var gs := _state()
	_give_fm3(gs, 0.02)
	var who := "player_2"
	gs.rover_battery[gs.rover_for(who)] = 1.0
	gs.rover_battery[gs.ROVER] = 0.5
	var held := CoopWalkers.borrowed
	CoopWalkers.borrowed = {who: gs.ROVER}
	var answer := gs.check_rover_battery(who)
	CoopWalkers.borrowed = held
	gs.free()
	return "" if answer.get("text") == "FM-3 reads 23.12 V (phone 23.1 V)" else "The meter and phone must read the loan. %s" % [answer]


func test_battery_check_count_survives_save_round_trip() -> String:
	var gs: GameStateScript = _state()
	_give_fm3(gs, 0.0)
	gs.rover_battery[gs.ROVER] = 0.6
	var first: bool = bool(gs.check_rover_battery().get("refused", true))
	var second: bool = bool(gs.check_rover_battery().get("refused", true))
	var problem: String = ""
	var loaded: GameStateScript = null
	if first or second:
		problem = "Precondition: both checks must be allowed."
	else:
		var before: int = _count(gs)
		if before != 2:
			problem = "Two checks must count 2 before save, got %d." % before
		else:
			var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
			loaded = _state()
			problem = loaded.farm_from_dict(data)
			if problem != "":
				problem = "Load refused: %s" % problem
			elif _count(loaded) != 2:
				problem = "battery_check count must be 2 after load, got %d." % _count(loaded)
	gs.free()
	if loaded != null:
		loaded.free()
	return problem


func _count(gs: GameStateScript) -> int:
	return int(((gs.action_counts.get(gs.local_player_id, {}) as Dictionary).get(gs.BATTERY_CHECK_COUNT, {}) as Dictionary).get("count", 0))


func test_non_finite_charge_still_reads_finite_volts() -> String:
	var problem: String = ""
	for bad: float in [NAN, INF, -INF]:
		var gs: GameStateScript = _state()
		_give_fm3(gs, 0.0)
		gs.rover_battery[gs.ROVER] = bad
		var got: Dictionary = gs.check_rover_battery()
		var volts: float = float(got.get("volts", NAN))
		var phone: float = float(got.get("phone_volts", NAN))
		var text: String = str(got.get("text", "")).to_lower()
		var charge: float = gs.rover_charge(gs.ROVER)
		if bool(got.get("refused", true)):
			problem = "A check with charge %s must not be refused, got %s." % [str(bad), got]
		elif not is_finite(volts) or not is_finite(phone):
			problem = "Charge %s gave non-finite volts %s / phone %s." % [str(bad), volts, phone]
		elif text.contains("nan") or text.contains("inf"):
			problem = "Charge %s gave text '%s'." % [str(bad), got.get("text", "")]
		elif not is_equal_approx(charge, 1.0):
			problem = "Charge %s gave rover_charge %s, is not 1.0 (a non-finite charge reads as full)." % [str(bad), charge]
		gs.free()
		if problem != "":
			return problem
	return ""
