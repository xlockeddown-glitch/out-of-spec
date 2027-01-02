extends RefCounted
## Slice 374: the tractor fuel gauge drifts, the dipstick checks it.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const AT := Vector3(30.0, 0.0, 12.0)


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(7)
	return gs


func _hold() -> Dictionary:
	return {
		"week": preload("res://tests/helpers/no_first_week.gd").off(),
		"guest": FarmCommands.guest,
		"days": GameClock.elapsed_days,
		"waits": GameClock.morning_waits,
		"out": CoopWalkers.out.duplicate(true),
		"riding": CoopWalkers.riding.duplicate(true),
		"in_zone": CoopWalkers.in_zone.duplicate(true),
	}


func _restore(held: Dictionary, gs: GameStateScript = null) -> void:
	preload("res://tests/helpers/no_first_week.gd").back(held["week"])
	FarmCommands.guest = held["guest"]
	GameClock.elapsed_days = held["days"]
	GameClock.morning_waits = held["waits"]
	CoopWalkers.out = held["out"]
	CoopWalkers.riding = held["riding"]
	CoopWalkers.in_zone = held["in_zone"]
	if gs != null:
		gs.free()


## Host on foot beside the parked tractor at 10:00 on day 4.
func _ready_to_dip() -> GameStateScript:
	FarmCommands.guest = false
	GameClock.elapsed_days = 3.0 + 4.0 / 24.0
	GameClock.morning_waits = false
	var gs: GameStateScript = _state()
	gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, AT))
	CoopWalkers.riding.erase(gs.HOST_PLAYER_ID)
	CoopWalkers.in_zone.erase(gs.HOST_PLAYER_ID)
	CoopWalkers.out[gs.HOST_PLAYER_ID] = [AT.x, AT.y, AT.z, 0.0, 0.0]
	return gs


func _dips(gs: GameStateScript, who: String) -> int:
	return int((gs.action_counts.get(who, {}) as Dictionary).get(gs.FUEL_DIP_COUNT, {"count": 0})["count"])


func _gauge(gs: GameStateScript) -> DriftingSensor:
	return gs.get_sensor(gs.FUEL_GAUGE_ID)


func test_both_instruments_exist_and_dipstick_is_owned() -> String:
	var gs: GameStateScript = _state()
	var problem: String = ""
	var gauge: DriftingSensor = _gauge(gs)
	var dip: DriftingSensor = gs.get_sensor(gs.DIPSTICK_ID)
	if gauge == null or dip == null:
		problem = "Both the gauge and the dipstick must be in the registry."
	elif gauge.role != "unit" or dip.role != "standard" or gauge.calibrated_by != gs.DIPSTICK_ID:
		problem = "The gauge is a unit calibrated by the dipstick standard."
	elif not is_equal_approx(gauge.mpe, 1.0) or not is_equal_approx(gauge.resolution, 0.5) or not is_equal_approx(dip.resolution, 0.25):
		problem = "Gauge MPE 1.0 L, resolution 0.5 L; dipstick 0.25 L."
	elif absf(gauge.max_error - 3.0) > 0.01:
		problem = "The gauge's maximum error should be about 3 L, got %f." % gauge.max_error
	elif not gs.owned_standards.has(gs.DIPSTICK_ID) or not gs.certificates.has(gs.DIPSTICK_ID) or not gs.is_in_service(gs.FUEL_GAUGE_ID):
		problem = "The dipstick comes with the tractor, certified, and the gauge is in service."
	elif gs.bram_catalog().has(gs.DIPSTICK_ID):
		problem = "The dipstick is not for sale."
	elif gs.FUEL_GAUGE_ID in gs.FIELD_CAL_IDS:
		problem = "The field pad must not calibrate the gauge without a dip."
	gs.free()
	return problem


func test_drift_from_days_and_metres_and_never_on_a_guest() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs: GameStateScript = _state()
	var gauge: DriftingSensor = _gauge(gs)
	var problem: String = ""
	gs._on_time_advanced(5.0)
	if gauge.error == 0.0:
		problem = "Days must drift the gauge."
	var by_days: float = gauge.error
	gs.add_rover_usage(10000.0, gs.HOST_PLAYER_ID, gs.ROVER)
	if problem == "" and is_equal_approx(gauge.error, by_days):
		problem = "Metres driven must drift the gauge."
	var by_metres: float = gauge.error
	FarmCommands.guest = true
	gs._on_time_advanced(1.0)
	gs.add_rover_usage(10000.0, gs.HOST_PLAYER_ID, gs.ROVER)
	if problem == "" and gauge.error != by_metres:
		problem = "A guest must never drift the gauge."
	_restore(held, gs)
	return problem


func test_tuned_to_leave_tolerance_around_its_interval() -> String:
	var gs: GameStateScript = _state()
	var gauge: DriftingSensor = _gauge(gs)
	var per_day: float = gauge.daily_drift_rate + gauge.usage_drift_rate * 2000.0
	var days: float = gauge.mpe / per_day
	var problem: String = ""
	if days < gauge.cal_interval_days * 0.6 or days > gauge.cal_interval_days * 1.6:
		problem = "About 2 km a day should take the gauge past its MPE near its %d-day interval, got %f days." % [gauge.cal_interval_days, days]
	gs.free()
	return problem


func test_reading_is_true_level_plus_gauge_error_and_stop_uses_truth() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs: GameStateScript = _state()
	var rid: String = gs.ROVER
	var gauge: DriftingSensor = _gauge(gs)
	var problem: String = ""
	gs.rover_fuel[rid] = 9.2
	gauge.error = 1.8
	if gs.rover_fuel_reading(rid) != 11.0:
		problem = "9.2 L + 1.8 L reads 11.0 L, got %f." % gs.rover_fuel_reading(rid)
	gauge.error = -1.3
	if problem == "" and gs.rover_fuel_reading(rid) != 8.0:
		problem = "9.2 L - 1.3 L reads 8.0 L, got %f." % gs.rover_fuel_reading(rid)
	gs.rover_fuel[rid] = 0.5
	if problem == "" and gs.rover_fuel_reading(rid) != 0.0:
		problem = "A low gauge clamps at empty."
	if problem == "" and RoverFuel.is_empty(gs.rover_fuel_liters(rid)):
		problem = "A gauge reading empty must not stop a tractor that still has fuel."
	gs.rover_fuel[rid] = 19.5
	gauge.error = 2.5
	if problem == "" and gs.rover_fuel_reading(rid) != RoverFuel.TANK_L:
		problem = "A high gauge clamps at a full tank."
	gs.rover_fuel[rid] = 0.0
	if problem == "" and not RoverFuel.is_empty(gs.rover_fuel_liters(rid)):
		problem = "A dry tank stops whatever the gauge says."
	_restore(held, gs)
	return problem


func test_autopilot_is_fooled_by_a_high_gauge_and_waits() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _ready_to_dip()
	var rid: String = gs.ROVER
	CoopWalkers.out.erase(gs.HOST_PLAYER_ID)
	gs.rover_fuel[rid] = 0.02
	_gauge(gs).error = 2.5
	var problem: String = gs.set_rover_route(rid, ["dome_door", "bram_bay"], gs.HOST_PLAYER_ID)
	if problem != "":
		problem = "A high gauge must let the route start, got: %s" % problem
	var log_before: int = gs.phone_log.size()
	for i: int in range(400):
		gs.step_autopilot(0.25)
	if problem == "" and not RoverFuel.is_empty(gs.rover_fuel_liters(rid)):
		problem = "The tractor should run dry on its true level."
	if problem == "" and not gs.rover_routes.has(rid):
		problem = "A dry tractor waits with its route."
	var said: bool = false
	for i: int in range(log_before, gs.phone_log.size()):
		if str(gs.phone_log[i]).contains("AUTOPILOT: Out of fuel"):
			said = true
	if problem == "" and not said:
		problem = "The autopilot must say it is out of fuel."
	_restore(held, gs)
	return problem


func _two_stops() -> Array:
	return ["dome_door", "bram_bay"]


func test_dip_reads_the_dipstick_and_costs_five_minutes() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _ready_to_dip()
	var rid: String = gs.ROVER
	gs.rover_fuel[rid] = 9.1
	_gauge(gs).error = 1.9
	gs.get_sensor(gs.DIPSTICK_ID).error = 0.1
	var before: float = GameClock.elapsed_days
	var result: Variant = gs.dip_fuel_tank(rid, gs.HOST_PLAYER_ID)
	var problem: String = ""
	if result is String:
		problem = "The dip must work: %s" % result
	elif float(result["liters"]) != 9.25 or float(result["gauge"]) != 11.0:
		problem = "Dip 9.25 L, gauge 11.0 L expected, got %s." % str(result)
	elif not is_equal_approx(GameClock.elapsed_days - before, 5.0 / 1440.0):
		problem = "A dip costs 5 minutes."
	elif str(result["text"]) != "DIPSTICK: 9.25 L. The gauge says 11.0 L. It reads 1.75 L high.":
		problem = "Phone line was: %s" % result["text"]
	elif result["band"] != DriftingSensor.Band.OUT_OF_TOLERANCE or gs.phone_log.back() != result["text"]:
		problem = "A dip should report the gauge band and post its comparison."
	elif _dips(gs, gs.HOST_PLAYER_ID) != 1:
		problem = "A dip is counted in action_counts."
	_restore(held, gs)
	return problem


func test_dip_refusals() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _ready_to_dip()
	var rid: String = gs.ROVER
	var who: String = gs.HOST_PLAYER_ID
	var problem: String = ""
	var messages: int = gs.phone_count
	CoopWalkers.out[who] = [AT.x + 80.0, AT.y, AT.z + 80.0, 0.0, 0.0]
	if not gs.dip_fuel_tank(rid, who) is String:
		problem = "A dip from across the farm must refuse."
	CoopWalkers.out.erase(who)
	CoopWalkers.riding[who] = rid
	if problem == "" and not gs.dip_fuel_tank(rid, who) is String:
		problem = "A dip while riding must refuse."
	CoopWalkers.riding.erase(who)
	CoopWalkers.out[who] = [AT.x, AT.y, AT.z, 0.0, 0.0]
	gs.rover_routes[rid] = {"stops": _two_stops(), "index": 0}
	if problem == "" and not gs.dip_fuel_tank(rid, who) is String:
		problem = "A dip of a moving rover must refuse."
	gs.rover_routes.erase(rid)
	GameClock.morning_waits = true
	GameClock.elapsed_days = 3.0 + 23.99 / 24.0
	var night: Variant = gs.dip_fuel_tank(rid, who)
	if problem == "" and night != gs.NO_TIME_TONIGHT:
		problem = "A dip at night must refuse like the bench, got %s." % str(night)
	if problem == "" and gs.phone_count != messages:
		problem = "Refusals must stay off the phone."
	if problem == "" and _dips(gs, who) != 0:
		problem = "A refused dip is not counted."
	_restore(held, gs)
	return problem


func test_calibration_needs_a_fresh_dip_and_fixes_the_gauge() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _ready_to_dip()
	var rid: String = gs.ROVER
	var who: String = gs.HOST_PLAYER_ID
	gs.rover_fuel[rid] = 12.0
	var gauge: DriftingSensor = _gauge(gs)
	gauge.error = 2.2
	gs.get_sensor(gs.DIPSTICK_ID).error = 0.0
	var problem: String = ""
	if gs.calibrate_fuel_gauge(rid, who) == "":
		problem = "Calibrating without a dip must refuse."
	gs.dip_fuel_tank(rid, who)
	gs.drain_rover_fuel(rid, 250.0, who)
	if problem == "" and gs.calibrate_fuel_gauge(rid, who) == "":
		problem = "Driving or pouring after the dip must need a new dip."
	gs.dip_fuel_tank(rid, who)
	var logged: int = gs.cal_log.size()
	var reason: String = gs.calibrate_fuel_gauge(rid, who)
	if problem == "" and reason != "":
		problem = "Calibration after a fresh dip must work: %s" % reason
	if problem == "" and gs.cal_log.size() != logged + 1:
		problem = "Calibration must leave exactly one record."
	if problem == "":
		var record: Dictionary = gs.cal_log[gs.cal_log.size() - 1]
		if record.get("instrument_id", "") != gs.FUEL_GAUGE_ID or record.get("standard_id", "") != gs.DIPSTICK_ID:
			problem = "The record names the gauge and the dipstick: %s" % str(record)
		elif not record.has("as_found") or not record.has("as_left") or absf(float(record["as_found"]) - 2.2) > 0.01:
			problem = "The record holds as-found 2.2 L and an as-left: %s" % str(record)
		elif not record["traceable"] or record["due_day"] != gauge.cal_due_day or record["tur"] < CalUncertainty.tur_floor():
			problem = "The normal calibration budget, due date and certificate must apply."
		elif gs.skill_xp("calibration", who) <= 0:
			problem = "The first traceable calibration earns Calibration XP."
		elif gauge.error != record["as_left"] or absf(gauge.error) > gauge.as_left_residual:
			problem = "After calibration the gauge reads right within its residual, error %f." % gauge.error
		elif gs.rover_fuel_reading(rid) != 11.0:
			problem = "After calibration the reading matches the tank."
	if problem == "":
		var check: String = gs.farm_dict_problem(gs.farm_to_dict())
		if check != "":
			problem = "A save with the gauge record must validate: %s" % check
	if problem == "":
		gs.dip_fuel_tank(rid, who)
		if gs.calibrate_fuel_gauge(rid, who) != "":
			problem = "An in-tolerance gauge still calibrates normally."
	_restore(held, gs)
	return problem


func test_a_wrong_dipstick_leaves_a_wrong_gauge() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _ready_to_dip()
	var rid: String = gs.ROVER
	var who: String = gs.HOST_PLAYER_ID
	gs.rover_fuel[rid] = 10.0
	_gauge(gs).error = 0.0
	gs.get_sensor(gs.DIPSTICK_ID).error = 0.375
	gs.dip_fuel_tank(rid, who)
	var problem: String = gs.calibrate_fuel_gauge(rid, who)
	if problem == "" and gs.rover_fuel_reading(rid) != 10.5:
		problem = "The gauge takes on the dipstick's own error, got %f." % _gauge(gs).error
	_restore(held, gs)
	return problem


func test_save_round_trip_and_old_save() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs: GameStateScript = _state()
	_gauge(gs).error = 1.7
	var data: Dictionary = gs.farm_to_dict()
	var back: GameStateScript = _state()
	var problem: String = back.farm_from_dict(data.duplicate(true))
	if problem == "" and not is_equal_approx(_gauge(back).error, 1.7):
		problem = "The gauge error must survive a save, got %f." % _gauge(back).error
	var old: Dictionary = data.duplicate(true)
	(old["sensors"] as Dictionary).erase(gs.FUEL_GAUGE_ID)
	(old["sensors"] as Dictionary).erase(gs.DIPSTICK_ID)
	(old["owned_standards"] as Dictionary).erase(gs.DIPSTICK_ID)
	(old["certificate_log"] as Array).assign((old["certificate_log"] as Array).filter(func(c: Variant) -> bool:
		return not (c is Dictionary and str((c as Dictionary).get("standard_id", "")) == gs.DIPSTICK_ID)))
	GameClock.elapsed_days = 200.0
	var older: GameStateScript = _state()
	var old_problem: String = older.farm_from_dict(old)
	if problem == "" and old_problem != "":
		problem = "An old save must load: %s" % old_problem
	if problem == "" and (_gauge(older).is_overdue(GameClock.get_day_index()) or absf(_gauge(older).error) > _gauge(older).mpe or not older.owned_standards.has(gs.DIPSTICK_ID) or older.standard_problem(gs.DIPSTICK_ID) != ""):
		problem = "An old save gets a good gauge and a certified dipstick."
	back.free()
	older.free()
	_restore(held, gs)
	return problem


func test_two_rovers_share_one_gauge_error_with_separate_levels() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs: GameStateScript = _state()
	gs.rover_fuel[gs.ROVER] = 10.0
	gs.rover_fuel[gs.TUNNEL_ROVER] = 4.0
	_gauge(gs).error = 1.0
	var problem: String = ""
	if gs.rover_fuel_reading(gs.ROVER) != 11.0 or gs.rover_fuel_reading(gs.TUNNEL_ROVER) != 5.0:
		problem = "Both rovers read high by the one shared error, got %f and %f." % [gs.rover_fuel_reading(gs.ROVER), gs.rover_fuel_reading(gs.TUNNEL_ROVER)]
	_restore(held, gs)
	return problem


func test_dip_expires_after_pouring_or_overnight_and_is_tank_specific() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _ready_to_dip()
	var rid: String = gs.ROVER
	var who: String = gs.HOST_PLAYER_ID
	var other: String = gs.ensure_player_rover("player_2")
	gs.park_rover(other, Transform3D(Basis.IDENTITY, AT + Vector3.RIGHT))
	var problem: String = ""
	gs.rover_fuel[rid] = 10.0
	gs.dip_fuel_tank(rid, who)
	if gs.calibrate_fuel_gauge(other, who) == "":
		problem = "A dip of one tank must not count for another."
	gs.fuel_in_hand[who] = 1.0
	if gs.pour_fuel(rid, who) != "":
		problem = "The can should pour into the dipped tank."
	gs.drain_rover_fuel(rid, 250.0, who)
	if gs.rover_fuel_liters(rid) != 10.0 or gs.calibrate_fuel_gauge(rid, who) == "":
		problem = "Even returning to the dipped level must not revive a stale dip."
	gs.dip_fuel_tank(rid, who)
	gs.fuel_in_hand[who] = 1.0
	if gs.pour_fuel(rid, who) != "" or gs.calibrate_fuel_gauge(rid, who) == "":
		problem = "Pouring invalidates a dip."
	gs.dip_fuel_tank(rid, who)
	GameClock.elapsed_days += 1.0
	if gs.calibrate_fuel_gauge(rid, who) == "" or not gs.cal_log.is_empty():
		problem = "Yesterday's dip cannot authorize calibration."
	_restore(held, gs)
	return problem


func test_commands_use_the_hosts_pose_and_the_bench_cannot_skip_a_dip() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _ready_to_dip()
	var commands := preload("res://scripts/autoload/FarmCommands.gd").new()
	commands.state = gs
	gs.lab_xp = gs.xp_for_level(Shuttle.license_level())
	gs.update_quests()
	if not gs._quest_open("masa_audit_eve"):
		commands.free()
		_restore(held, gs)
		return "Audit Eve must be open before the tank calibration."
	var rid: String = gs.ROVER
	var who: String = "player_2"
	var problem: String = ""
	CoopWalkers.riding.erase(who)
	CoopWalkers.in_zone.erase(who)
	CoopWalkers.out[who] = [AT.x + 80.0, AT.y, AT.z, 0.0, 0.0]
	for action: StringName in [&"dip_fuel_tank", &"calibrate_fuel_gauge"]:
		if action not in FarmCommands.ACTIONS or action not in CoopWalkers.ON_FOOT or action in CoopWalkers.WHILE_RIDING:
			problem = "%s must be a command for walkers only." % action
		var answer: Variant = commands.execute(who, action, [rid])
		if not answer is String or answer == "":
			problem = "The host must refuse %s from across the farm." % action
	CoopWalkers.out[who] = [AT.x, AT.y, AT.z, 0.0, 0.0]
	if not commands.execute(who, &"dip_fuel_tank", [rid]) is Dictionary or _dips(gs, who) != 1:
		problem = "The host should return readings and count the teammate's dip."
	if not gs.calibrate_at_bench(gs.FUEL_GAUGE_ID, who).get("refused", false):
		problem = "Even with a dip, calibration belongs at the tank."
	if commands.execute(who, &"calibrate_fuel_gauge", [rid]) != "" or gs.cal_log.size() != 1 or gs.cal_log.back()["performed_by"] != who:
		problem = "The host must credit the walker who calibrated the gauge."
	gs.update_quests([], false)
	if not gs._quest_open("shuttle_exam") or gs.shuttle_licensed:
		problem = "A guest's tank calibration must leave the Shuttle Exam open."
	if not gs._quest_open("masa_audit_eve") or not gs.quest_state.masa_audit_eve.shown.is_empty():
		problem = "A tank calibration should not count toward Audit Eve's two bench instruments."
	commands.free()
	_restore(held, gs)
	return problem


func test_standard_away_or_overdue_follows_normal_rules() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _ready_to_dip()
	var rid: String = gs.ROVER
	var who: String = gs.HOST_PLAYER_ID
	var problem: String = ""
	gs.at_oirm[gs.DIPSTICK_ID] = GameClock.get_day_index() + 1
	if not gs.dip_fuel_tank(rid, who) is String or _dips(gs, who) != 0:
		problem = "A dipstick at OIRM is unavailable."
	gs.at_oirm.clear()
	gs.get_sensor(gs.DIPSTICK_ID).cal_due_day = 1
	gs.dip_fuel_tank(rid, who)
	if gs.calibrate_fuel_gauge(rid, who) != "" or gs.cal_log.is_empty():
		problem = "An overdue standard can still adjust the gauge."
	elif gs.cal_log.back()["traceable"] or not gs.cal_log.back()["standard_overdue"]:
		problem = "An overdue dipstick breaks traceability."
	_restore(held, gs)
	return problem


func test_fuel_warnings_follow_the_gauge_not_the_tank() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _ready_to_dip()
	var rid: String = gs.ROVER
	var problem: String = ""
	_gauge(gs).error = -2.0
	gs.rover_fuel[rid] = 7.0
	gs.drain_rover_fuel(rid, 100.0)
	if gs.phone_log.is_empty() or not gs.phone_log.back().contains("Fuel low") or gs.rover_fuel_liters(rid) <= 5.0:
		problem = "A low gauge warns even with more than a quarter tank left."
	gs.drain_rover_fuel(rid, 750.0)
	if gs.phone_log.is_empty() or not gs.phone_log.back().contains("Fuel critical") or gs.rover_fuel_liters(rid) <= 2.0:
		problem = "The critical warning also follows the gauge."
	_restore(held, gs)
	return problem


func _lines(gs: GameStateScript, fragment: String) -> int:
	var count: int = 0
	for line: String in gs.phone_log:
		if fragment in line:
			count += 1
	return count


func test_cough_once_per_physical_tank_even_after_reload_until_refuel() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _ready_to_dip()
	var rid: String = gs.ROVER
	_gauge(gs).error = 2.0
	gs.rover_fuel[rid] = 1.6
	var scale: float = gs.rover_capacity(rid)
	gs.drain_rover_fuel(rid, 20.0 * scale)
	var problem: String = ""
	if _lines(gs, "coughed") != 0:
		problem = "The engine should be quiet above 1.5 L."
	gs.drain_rover_fuel(rid, 5.0 * scale)
	var line: String = "ROVER: The engine coughed, but the gauge says 3.5 L. Something is wrong."
	if _lines(gs, line) != 1 or not is_equal_approx(gs.rover_fuel_liters(rid), 1.5):
		problem = "A high gauge must be challenged at 1.5 L, before empty: %s" % [gs.phone_log]
	var back: GameStateScript = _state()
	var error: String = back.farm_from_dict(gs.farm_to_dict())
	back.rover_lent = true
	back.drain_rover_fuel(gs.TUNNEL_ROVER, 10.0)
	if error != "" or _lines(back, "coughed") != 1:
		problem = "The same tank must stay quiet through a reload and a loan: %s" % error
	back.free()
	gs.drain_rover_fuel(rid, 100.0 * scale)
	if _lines(gs, "coughed") != 1:
		problem = "Repeated driving must not repeat the cough."
	gs.fuel_in_hand[gs.HOST_PLAYER_ID] = 1.0
	if gs.pour_fuel(rid, gs.HOST_PLAYER_ID) != "":
		problem = "The can should refuel the coughing rover."
	gs.drain_rover_fuel(rid, 175.0 * scale)
	if _lines(gs, "coughed") != 2 or _lines(gs, "1.5 L") or _lines(gs, "1.4 L"):
		problem = "A fresh tank must cough again without printing its level: %s" % [gs.phone_log]
	_restore(held, gs)
	return problem


func test_zero_reading_keeps_driving_and_the_host_speaks_once() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _ready_to_dip()
	var rid: String = gs.ROVER
	_gauge(gs).error = -2.0
	gs.rover_fuel[rid] = 2.4
	var scale: float = gs.rover_capacity(rid)
	FarmCommands.guest = true
	gs.drain_rover_fuel(rid, 100.0 * scale)
	var problem: String = ""
	if _lines(gs, "gauge says empty") or gs.rover_fuel_liters(rid) != 2.4:
		problem = "Guests must wait for the host's line."
	FarmCommands.guest = false
	gs.drain_rover_fuel(rid, 100.0 * scale)
	gs.drain_rover_fuel(rid, 50.0 * scale)
	if gs.rover_fuel_reading(rid) != 0.0 or not is_equal_approx(gs.rover_fuel_liters(rid), 1.8) or _lines(gs, "gauge says empty") != 1:
		problem = "An empty reading must allow further driving and one dry line."
	gs.drain_rover_fuel(rid, 100.0 * scale)
	if _lines(gs, "coughed") != 1 or _lines(gs, "gauge says empty") != 1 or _lines(gs, " L"):
		problem = "A low gauge still gets a cough, without any tank levels: %s" % [gs.phone_log]
	_restore(held, gs)
	return problem


func test_pour_only_suggests_a_dip_for_visible_disagreement_out_of_tolerance() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _ready_to_dip()
	var who: String = gs.HOST_PLAYER_ID
	var rid: String = gs.ROVER
	var problem: String = ""
	# [tank, error, hint]. Both sides of full, a clipped zero and an
	# invisible offset in mid-tank. The exact MPE is still in tolerance.
	for sample: Array in [[16.5, 2.0, true], [16.5, -2.0, true], [10.0, -2.0, true], [0.5, -2.0, true],
			[16.5, 1.0, false], [16.5, -1.0, false], [4.5, 2.0, false]]:
		gs.rover_fuel[rid] = sample[0]
		_gauge(gs).error = sample[1]
		gs.fuel_in_hand[who] = RoverFuel.CAN_L
		var hints: int = _lines(gs, "dipstick")
		var result: String = gs.pour_fuel(rid, who)
		if result != "" or _lines(gs, "dipstick") - hints != int(sample[2]):
			problem = "Unexpected pour hint for %s: %s, %s" % [sample, result, gs.phone_log]
			break
		if _lines(gs, RoverFuel.text(gs.rover_fuel_liters(rid))) or _lines(gs, "16.5 L") or _lines(gs, "0.5 L"):
			problem = "A pour may name the amount poured, never the tank level."
			break
	_restore(held, gs)
	return problem


func test_fuel_row_uses_the_gauge_band_and_marks_only_overdue() -> String:
	var gauge: DriftingSensor = _gauge(GameState)
	var due: int = gauge.cal_due_day
	var error: float = gauge.error
	var levels: Dictionary = GameState.rover_fuel.duplicate()
	var hud: FieldPhoneHUD = preload("res://ui/field_phone_hud.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	GameState.rover_fuel[GameState.ROVER] = 3.0
	gauge.error = 2.0
	gauge.cal_due_day = GameClock.get_day_index()
	hud.set_fuel(GameState.rover_fuel_reading(GameState.ROVER))
	var problem: String = ""
	if hud._fuel_label.text != "FUEL  5.0 L" or hud._fuel_label.get_theme_color("font_color") != ScopeTheme.on_card(hud.COLOR_OK):
		problem = "A due-today gauge reading 5 L should be green with no question mark."
	gauge.cal_due_day -= 1
	gauge.error = -2.0
	hud.set_fuel(GameState.rover_fuel_reading(GameState.ROVER), true)
	if hud._fuel_label.text != "FUEL  1.0 L +CAN ?" or hud._fuel_label.get_theme_color("font_color") != ScopeTheme.on_card(hud.COLOR_FAIL):
		problem = "An overdue gauge reading 1 L should be red, marked and keep the can."
	hud.free()
	gauge.error = error
	gauge.cal_due_day = due
	GameState.rover_fuel = levels
	return problem


var _asked: Array = []


func _host(action: StringName, arguments: Array) -> Variant:
	_asked.append([action, arguments.duplicate()])
	return "Wait for the rover to stand still."


func _host_dips(_action: StringName, _arguments: Array) -> Variant:
	return {"liters": 5.0, "gauge": 5.0, "text": "", "band": 0}


func test_walker_prompts_keys_and_guest_requests_on_both_screens() -> String:
	var held: Dictionary = _hold()
	var remote: Callable = FarmCommands.remote
	var poses: Dictionary = GameState.rover_transforms.duplicate(true)
	var blocked: bool = RoverController.input_blocked
	var zone: String = GameState.rover_zone
	var device: Controls.Device = Controls.last_device
	Controls.last_device = Controls.Device.KEY
	var who: String = GameState.local_player_id
	var problem: String = ""
	for file: String in ["main_farm", "basalt_tunnels"]:
		var farm: bool = file == "main_farm"
		var rid: String = "rover_player_2" if farm else GameState.TUNNEL_ROVER
		GameState.rover_zone = "" if farm else GameState.TUNNELS_ZONE
		if farm:
			# Spawn the other tractor so the local dip can target its model.
			GameState.rover_transforms[rid] = Transform3D(Basis.IDENTITY, AT)
		var scene: Node = (load("res://scenes/%s.tscn" % file) as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(scene)
		FarmCommands.guest = true
		FarmCommands.remote = _host
		CoopWalkers.riding.erase(who)
		CoopWalkers.out.erase(who)
		CoopWalkers.in_zone.erase(who)
		var at: Vector3 = AT if farm else scene._rover.global_position
		GameState.rover_transforms[rid] = Transform3D(Basis.IDENTITY, at)
		var pose: Array = [at.x, at.y, at.z, 0.0, 0.0]
		if farm:
			CoopWalkers.out[who] = pose
		else:
			CoopWalkers.in_zone[who] = {"zone": GameState.TUNNELS_ZONE, "depth": 0, "pose": pose}
		var menu: Array = ActionsMenuUI.farm_actions() if farm else scene._menu_actions()
		var before: int = GameState.phone_count
		scene._world_camera.look_at_from_position(at + Vector3(8, 12, 8), at)
		scene._update_verb_prompt()
		if scene._calibrate_prompt.visible:
			problem = "%s must not offer calibration before a dip." % file
		for action: StringName in [&"dip_fuel_tank", &"calibrate_fuel_gauge"]:
			var dip: bool = action == &"dip_fuel_tank"
			if not dip:
				# A refused dip offers nothing. An accepted one brings up the next step.
				scene._update_verb_prompt()
				if scene._calibrate_prompt.visible:
					problem = "%s must not offer calibration after a refused dip." % file
				var target: RoverController = scene.rover_node_for_id(rid) if farm else scene._rover
				if target.has_node("VisualRoot/FuelDipstick"):
					problem = "%s showed a dipstick on refusal." % file
				FarmCommands.remote = _host_dips
				scene._use_fuel_gauge(&"dip_fuel_tank")
				FarmCommands.remote = _host
				var stick := target.get_node_or_null("VisualRoot/FuelDipstick") as ModelSlot
				if stick == null or not stick.has_model() or not stick.visible:
					problem = "%s did not show the dipstick on the selected tractor." % file
				if farm and scene._rover.has_node("VisualRoot/FuelDipstick"):
					problem = "Dipping a teammate's tank showed a stick on our tractor."
				if farm and RecoveryChain.dipped_rover(GameState) != rid:
					problem = "The guest's Long Recal guide missed the dip."
				scene._update_verb_prompt()
			var prompt: VerbPrompt = scene._dip_prompt if dip else scene._calibrate_prompt
			var verb: String = "Dip the tank" if dip else "Calibrate fuel gauge"
			if action in preload("res://tests/test_farm_commands.gd").NO_SCREEN_YET or action not in menu or action not in ControlsGuideUI.listed_actions():
				problem = "%s must have a screen, a menu entry and a guide entry." % action
			var expected: String = VerbPrompt.text_for(verb, action)
			if not dip:
				expected += RoverFuel.more_text(2)
			if not prompt.visible or prompt.text != expected:
				problem = "%s should prompt for %s, got '%s'." % [file, verb, prompt.text]
			if Controls.menu_name(action) != verb.to_upper():
				problem = "%s must name the same verb in the pad menu." % action
			var key := InputEventKey.new()
			key.keycode = KEY_MINUS if dip else KEY_0
			key.physical_keycode = key.keycode
			key.pressed = true
			_asked.clear()
			scene._hud._log_lines.clear()
			scene._unhandled_input(key)
			if _asked != [[action, [rid]]]:
				problem = "%s must send %s for the nearby rover, got %s." % [file, action, _asked]
			elif scene._hud._log_lines.is_empty() or not scene._hud._log_lines[-1].contains("stand still") or GameState.phone_count != before:
				problem = "%s must show the refusal locally." % file
		scene.free()
		if problem != "":
			break
	GameState.rover_zone = zone
	GameState.rover_transforms = poses
	Controls.last_device = device
	RoverController.input_blocked = blocked
	FarmCommands.remote = remote
	_restore(held)
	return problem
