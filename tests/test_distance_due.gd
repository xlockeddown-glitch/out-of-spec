extends RefCounted
## The tire gauge and the fuel gauge come due by the day or by the metres driven since the last
## calibration, whichever is first (Ryan, 2026-12-22). Days and metres share the guard band, so both
## used up together still end inside it. Numbers come from sensor_drift_config.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const BenchUI: GDScript = preload("res://scripts/ui/cal_bench_ui.gd")
const TIRE: String = "rover_tire_pressure"
const FUEL: String = "rover_fuel_gauge"
const BY_DISTANCE: Array[String] = [TIRE, FUEL]


## Runs `body(farm)` on a farm that owns every standard, in date and reading true. The clock is put back.
func _with_farm(body: Callable) -> String:
	var clock: float = GameClock.elapsed_days
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	for id: String in gs.sensors:
		var standard: DriftingSensor = gs.sensors[id]
		if standard.role != "standard":
			continue
		gs.owned_standards[id] = 0
		standard.error = 0.0
		standard.cal_due_day = 10000
		gs.certificates[id] = { "id": "T-%s" % id, "due_day": 10000 }
	_set_day(1)
	var problem: String = body.call(gs)
	GameClock.elapsed_days = clock
	gs.free()
	return problem


func _set_day(day: int) -> void:
	GameClock.elapsed_days = float(day - 1)


func _calibrate(gs: GameStateScript, id: String) -> Dictionary:
	return gs.calibrate(id, "", true, 0.0, "", true)


func test_only_the_two_gauges_come_due_by_distance() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		for id: String in gs.sensors:
			var sensor: DriftingSensor = gs.sensors[id]
			if is_finite(sensor.distance_limit()) != (id in BY_DISTANCE):
				return "%s: distance limit %s." % [id, sensor.distance_limit()]
			if not id in BY_DISTANCE and (sensor.due_words() != "day %d" % sensor.cal_due_day or sensor.driven_words() != ""):
				return "%s must keep its day alone: %s." % [id, sensor.due_words()]
		return "")


func test_days_and_metres_used_up_together_end_at_the_guard_band() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		for id: String in BY_DISTANCE:
			var sensor: DriftingSensor = gs.get_sensor(id)
			var green: float = sensor.mpe * sensor.acceptance_ratio
			for days: int in range(5, gs.interval_limit_days(id) + 1):
				sensor.cal_interval_days = days
				var metres: float = sensor.distance_limit()
				var worst: float = sensor.as_left_residual + days * sensor.daily_drift_rate + metres * sensor.usage_drift_rate
				if metres <= 0.0 or worst > green + 1e-6:
					return "%s at %d d and %s m ends at %f, its guard band is %f." % [id, days, metres, worst, green]
				if worst + DriftingSensor.DISTANCE_STEP_M * sensor.usage_drift_rate <= green - 1e-6:
					return "%s at %d d: %s m is too short." % [id, days, metres]
			# A failure cuts the days. It must not give metres back.
			sensor.cal_interval_days = 5
			var at_five: float = sensor.distance_limit()
			sensor.cal_interval_days = 2
			if sensor.distance_limit() != at_five:
				return "%s: a 2 d interval has %s m, 5 d has %s m." % [id, sensor.distance_limit(), at_five]
		return "")


func test_past_the_distance_it_is_overdue_before_its_day() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		for id: String in BY_DISTANCE:
			_calibrate(gs, id)
			var sensor: DriftingSensor = gs.get_sensor(id)
			var limit: float = sensor.distance_limit()
			var said: int = gs.phone_log.size()
			if TagOut.real_sticker(gs, id, 1) != "Due day %d or after %s m" % [sensor.cal_due_day, SP811.integer(int(limit))]:
				return "The sticker reads: %s" % TagOut.real_sticker(gs, id, 1)
			gs.add_rover_usage(limit)
			if sensor.usage_since_cal != limit or sensor.is_overdue(1):
				return "%s: at %s m of %s m it still holds." % [id, sensor.usage_since_cal, limit]
			for i: int in 3:
				gs.add_rover_usage(40.0)
			var lines: Array = gs.phone_log.slice(said).filter(func(text: String) -> bool: return text.begins_with("LAB: %s," % gs.instrument_name(id)))
			if lines.size() != 1:
				return "The phone says it once, got %s." % [lines]
			if not sensor.is_overdue(1) or sensor.overdue_words(1) != "OVERDUE by 120 m" or TagOut.real_sticker(gs, id, 1) != "Overdue 120 m":
				return "%s, 120 m over: %s, %s." % [id, sensor.overdue_words(1), TagOut.real_sticker(gs, id, 1)]
			if sensor.overdue_words(sensor.cal_due_day + 1) != DriftingSensor.overdue_text(sensor.cal_due_day):
				return "Once the day has passed too, the day is said: %s." % sensor.overdue_words(sensor.cal_due_day + 1)
			if DriftExposure.severity_of(sensor, 1, false) <= 0.0:
				return "%s over its distance must count as drift exposure." % id
			var chain: Dictionary = gs.traceability_chain(id)
			if chain["traceable"] or not str(chain["text"]).ends_with("OVERDUE by 120 m"):
				return "The chain says: %s" % chain
		return "")


func test_a_dipstick_trip_only_excuses_a_crossing_while_away() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		var fuel: DriftingSensor = gs.get_sensor(FUEL)
		fuel.cal_due_day = 20
		_set_day(2)
		gs._wear_by_distance(FUEL, fuel.distance_limit() + 1.0)
		var saved: Dictionary = JSON.parse_string(JSON.stringify(fuel.to_dict()))
		_set_day(5)
		if not fuel.apply_dict(saved) or fuel.distance_crossed_day != 2:
			return "Could not reload the crossing day."
		gs._wear_by_distance(FUEL, 1.0)
		gs.oirm_trips.append({"standard_id": fuel.calibrated_by, "sent_day": 3, "return_day": 7, "courier": true})
		if gs._excused_units(5).has(FUEL):
			return "The gauge was already overdue when the dipstick left."
		gs.oirm_trips[0].sent_day = 1
		if not gs._excused_units(5).has(FUEL):
			return "The distance ran out while the dipstick was away."
		gs.oirm_trips[0].sent_day = 3
		saved.erase("distance_crossed_day")
		if not fuel.apply_dict(saved) or not gs._excused_units(5).has(FUEL):
			return "A legacy gauge should keep yesterday's estimate."
		gs.oirm_trips.clear()
		gs._wear_by_distance(FUEL, 1.0)
		if fuel.distance_crossed_day != -1:
			return "More driving must not invent a crossing day for an old gauge."
		if not _calibrate(gs, FUEL).get("traceable", false) or fuel.usage_since_cal != 0.0:
			return "The fuel gauge should start a new interval."
		gs._wear_by_distance(FUEL, fuel.distance_limit() + 1.0)
		if fuel.distance_crossed_day != 5:
			return "The next interval needs a fresh crossing day."
		_calibrate(gs, FUEL)
		return "" if fuel.to_dict().get("distance_crossed_day") == -1 else "A guest needs the reset after calibration.")


func test_an_audit_finds_a_gauge_past_its_distance() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		_calibrate(gs, TIRE)
		var sensor: DriftingSensor = gs.get_sensor(TIRE)
		sensor.usage_since_cal = sensor.distance_limit() + 1.0
		sensor.error = 0.0  # in tolerance: only the sticker is wrong
		var none: Array[Dictionary] = []
		var report: Dictionary = AuditEngine.evaluate(5, { TIRE: sensor }, {}, none)
		if report["passed"] or not report["lines"][0]["overdue"] or report["lines"][0]["out_of_tolerance"]:
			return "Expected one overdue finding, got %s." % report["lines"]
		sensor.usage_since_cal = 0.0
		return "" if AuditEngine.evaluate(5, { TIRE: sensor }, {}, none)["passed"] else "In date and in tolerance must pass.")


func test_a_calibration_starts_the_distance_again_and_an_untraceable_zero_does_not() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		var sensor: DriftingSensor = gs.get_sensor(TIRE)
		sensor.usage_since_cal = 1000.0
		gs.calibrate(TIRE, "", false)
		if sensor.usage_since_cal != 1000.0:
			return "A zero without a standard is no calibration: %s m." % sensor.usage_since_cal
		gs._untraceable_since_cal.clear()
		var record: Dictionary = _calibrate(gs, TIRE)
		if sensor.usage_since_cal != 0.0 or record.get("due_distance_m") != sensor.distance_limit():
			return "After a calibration: %s m, record %s." % [sensor.usage_since_cal, record.get("due_distance_m")]
		if DriftingSensor.record_due_words(record) != sensor.due_words():
			return "The record says %s, the sticker %s." % [DriftingSensor.record_due_words(record), sensor.due_words()]
		return "" if not _calibrate(gs, "dome_pressure").has("due_distance_m") else "Only the two gauges have metres on their records.")


## Going by the stickers alone for sixty days, whatever the driver does: never found out of tolerance,
## and no longer interval than that pace has metres for.
func test_going_by_the_stickers_keeps_them_in_tolerance_at_any_pace() -> String:
	for pace: float in [0.0, 100.0, 625.0, 2500.0]:
		var problem: String = _with_farm(func(gs: GameStateScript) -> String:
			for id: String in BY_DISTANCE:
				var sensor: DriftingSensor = gs.get_sensor(id)
				_set_day(1)
				sensor.error = 0.0
				sensor.last_cal_day = 1  # so this first one is no evidence for a longer interval
				_calibrate(gs, id)
				var longest: int = 0
				for day: int in range(1, 61):
					_set_day(day)
					sensor.add_usage(pace)
					if sensor.is_overdue(day):
						return "%s at %s m a day ran over on day %d, the evening before gave no word." % [id, pace, day]
					if sensor.runs_out_today(day):
						var record: Dictionary = _calibrate(gs, id)
						if not record["as_found_in_tolerance"] or not record["interval_evidence"]:
							return "%s at %s m a day, day %d: %s." % [id, pace, day, record]
						longest = maxi(longest, sensor.cal_interval_days)
					sensor.advance_days(1.0)
				if pace == 0.0 and longest != gs.interval_limit_days(id) or pace == 2500.0 and longest != 5:
					return "%s at %s m a day grew to %d d." % [id, pace, longest]
			return "")
		if problem != "":
			return problem
	return ""


func test_the_evening_page_names_a_gauge_that_another_days_driving_uses_up() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		for id: String in gs.sensors:
			gs.sensors[id].cal_due_day = 1000
		var sensor: DriftingSensor = gs.get_sensor(TIRE)
		sensor.last_cal_day = 2
		sensor.usage_since_cal = sensor.distance_limit() * 0.4
		if EndDayPage.undone_text(gs, 3) != "":
			return "Another day like it still fits: %s" % EndDayPage.undone_text(gs, 3)
		sensor.usage_since_cal = sensor.distance_limit() * 0.6
		var text: String = EndDayPage.undone_text(gs, 3)
		return "" if gs.instrument_name(TIRE) in text else "Expected the tire gauge, got: %s" % text)


func test_an_older_save_starts_its_distance_at_the_load() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		var farm: Dictionary = gs.farm_to_dict().duplicate(true)
		(farm["sensors"][TIRE] as Dictionary).erase("usage_since_cal")
		farm["sensors"][TIRE]["cal_interval_days"] = 15
		farm["sensors"][TIRE]["cal_due_day"] = 9
		var problem: String = gs.farm_from_dict(farm)
		var sensor: DriftingSensor = gs.get_sensor(TIRE)
		if problem != "" or sensor.usage_since_cal != 0.0 or sensor.cal_due_day != 9 or sensor.is_overdue(9):
			return "%s Loaded with %s m, due %s." % [problem, sensor.usage_since_cal, sensor.due_words()]
		sensor.add_usage(700.5)
		var again: DriftingSensor = DriftingSensor.from_config(TIRE)
		if not again.apply_dict(sensor.to_dict()) or again.usage_since_cal != 700.5 or again.due_words() != sensor.due_words():
			return "A guest or a reload must see the same sticker: %s, %s." % [again.due_words(), sensor.due_words()]
		var bad: Dictionary = sensor.to_dict()
		bad["usage_since_cal"] = INF
		return "" if not again.apply_dict(bad) else "A count that is not finite must be refused.")


func test_the_bench_says_why_the_interval_stopped() -> String:
	var row: Dictionary = { "previous_interval_days": 5, "interval_days": 5, "on_time": true, "interval_evidence": true,
		"result": CalUncertainty.PASS, "due_day": 12, "due_distance_m": 2850.0 }
	if BenchUI.interval_verdict(row) != "Interval unchanged. It is already the longest allowed for how far you drive.":
		return "The bench says: %s" % BenchUI.interval_verdict(row)
	return "" if DriftingSensor.record_due_words(row) == "day 12 or after %s m" % SP811.integer(2850) else DriftingSensor.record_due_words(row)


# --- Half the interval, in days or in metres: one rule for XP and the contract run ----------------

func _all_xp(gs: GameStateScript) -> int:
	var total: int = 0
	for skills: Variant in gs.player_skill_xp.values():
		for xp: Variant in (skills as Dictionary).values():
			total += int(xp)
	for xp: Variant in gs.farm_skill_xp.values():
		total += int(xp)
	return total


## A tire gauge (calibrated on day 1 by the caller) on a 5 d interval, a share of its distance driven, day 3 reached.
func _second_pass(gs: GameStateScript, metres_share: float) -> Dictionary:
	var sensor: DriftingSensor = gs.get_sensor(TIRE)
	sensor.cal_interval_days = 5
	sensor.cal_due_day = 6
	sensor.error = 0.0
	sensor.usage_since_cal = sensor.distance_limit() * metres_share
	_set_day(3)
	gs.contract_state = "active"
	gs.contract_run = 0
	return _calibrate(gs, TIRE)


func test_a_pass_by_distance_on_day_two_pays_xp_and_counts_in_the_contract_run() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		_calibrate(gs, TIRE)
		var before: int = _all_xp(gs)
		var record: Dictionary = _second_pass(gs, 1.0)
		if not record["traceable"] or not record["on_time"] or record.get("half_run") != true:
			return "Expected a traceable, on-time pass that had run half: %s." % record
		if _all_xp(gs) <= before:
			return "A pass after the full distance paid no XP."
		return "" if gs.contract_run == 1 else "The contract run is %d, not 1." % gs.contract_run)


func test_before_half_of_both_days_and_metres_there_is_no_xp_and_no_run() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		_calibrate(gs, TIRE)
		var before: int = _all_xp(gs)
		var record: Dictionary = _second_pass(gs, 0.25)
		if record.get("half_run") != false:
			return "Expected half_run false: %s." % record.get("half_run")
		if _all_xp(gs) != before:
			return "A too-soon pass paid XP."
		return "" if gs.contract_run == 0 else "A too-soon pass counted in the run.")


func test_a_robots_calibration_by_distance_pays_its_robotics_xp() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		_calibrate(gs, TIRE)
		var record: Dictionary = _second_pass(gs, 1.0)
		gs.robots["R-1"] = { "name": "Rover" }
		var before: int = gs.skill_xp("robotics", "")
		gs._report_robot_calibration("R-1", record, "")
		if gs.skill_xp("robotics", "") <= before:
			return "A robot's pass by distance paid no Robotics XP."
		var soon: Dictionary = record.duplicate()
		soon["half_run"] = false
		var again: int = gs.skill_xp("robotics", "")
		gs._report_robot_calibration("R-1", soon, "")
		return "" if gs.skill_xp("robotics", "") == again else "A too-soon robot pass paid XP.")


func test_a_record_without_half_run_follows_the_days_rule() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		var old: Dictionary = { "days_in_service": 2, "previous_interval_days": 5 }
		if GameStateScript.record_ran_half(old):
			return "Two days of five is not half."
		old["days_in_service"] = 3
		if not GameStateScript.record_ran_half(old):
			return "Three days of five is half."
		old["half_run"] = "yes"
		if not GameStateScript.record_ran_half(old):
			return "A half_run that is not a bool must fall back to the days."
		_calibrate(gs, TIRE)
		var save: Dictionary = gs.farm_to_dict().duplicate(true)
		save["cal_log"][0]["half_run"] = "yes"
		if gs.farm_from_dict(save) == "":
			return "A bad half_run must refuse the save."
		save["cal_log"][0].erase("half_run")
		return gs.farm_from_dict(save))


## The tire gauge's wear was halved (Ryan, 2026-12-22). A farm saved before that gets the new rate, and
## the metres it had driven count for the wear they did: the same share of the sticker is used up.
func test_an_older_save_gets_the_halved_tire_wear() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		var fresh: float = gs.get_sensor(TIRE).usage_drift_rate
		var farm: Dictionary = gs.farm_to_dict().duplicate(true)
		farm["sensors"][TIRE]["usage_drift_rate"] = fresh * 2.0
		farm["sensors"][TIRE]["usage_since_cal"] = 1000.0
		farm["sensors"][TIRE]["error"] = 0.7
		for load: int in 2:  # a second save and load must not count them again
			var problem: String = gs.farm_from_dict(farm)
			var sensor: DriftingSensor = gs.get_sensor(TIRE)
			if problem != "" or not is_equal_approx(sensor.usage_drift_rate, fresh) or not is_equal_approx(sensor.usage_since_cal, 2000.0) or sensor.error != 0.7:
				return "%s Load %d: rate %s, %s m, error %s." % [problem, load + 1, sensor.usage_drift_rate, sensor.usage_since_cal, sensor.error]
			farm = gs.farm_to_dict().duplicate(true)
		# At today's rate, even one a JSON file rounded, the count comes back to the last digit.
		farm["sensors"][TIRE]["usage_drift_rate"] = fresh * (1.0 + 1e-9)
		farm["sensors"][TIRE]["usage_since_cal"] = 108.68302
		var again: String = gs.farm_from_dict(farm)
		return again if gs.get_sensor(TIRE).usage_since_cal == 108.68302 else "Loading moved the count to %.12f." % gs.get_sensor(TIRE).usage_since_cal)


## The daily step says "at least halfway into its interval, not overdue": by days or by distance.
func test_the_daily_calibration_counts_distance_as_well_as_days() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		for id: String in gs.sensors:
			var other: DriftingSensor = gs.sensors[id]
			other.last_cal_day = 3
			other.cal_due_day = 1000
			other.cal_interval_days = 997
		var tire: DriftingSensor = gs.get_sensor(TIRE)
		tire.last_cal_day = 2
		tire.cal_interval_days = 10
		tire.cal_due_day = 12
		_set_day(3)
		var limit: float = tire.distance_limit()
		for row: Array in [[0.4, 0], [0.5, 1], [1.0, 1]]:
			tire.usage_since_cal = limit * float(row[0])
			var ahead: int = DailyOffers.due_ahead(gs, "player_1")
			if ahead != row[1]:
				return "One day in, %s of its distance driven: %d gauges count, not %d." % [row[0], ahead, row[1]]
		tire.usage_since_cal = limit + 1.0
		return "" if DailyOffers.due_ahead(gs, "player_1") == 0 else "Past its distance it is overdue, whatever its due day says.")


func test_the_tire_card_labels_wear_separately_from_distance_driven() -> String:
	return _with_farm(func(gs: GameStateScript) -> String:
		var tire: DriftingSensor = gs.get_sensor(TIRE)
		var fuel: DriftingSensor = gs.get_sensor(FUEL)
		tire.usage_since_cal = 80.0
		fuel.usage_since_cal = 100.0
		if GameStateScript.gauge_usage_words(tire) != "80 m of wear" or GameStateScript.gauge_usage_words(fuel) != "100 m driven":
			return "The tire gauge must label its skill-adjusted wear."
		return "")
