extends RefCounted
## A calibration interval never outlasts the unit's own drift: a pass stops
## lengthening it at the day the drift reaches the guard band, and the first
## interval keeps to the same limit (Ryan, 2026-12-22). Numbers come from
## sensor_drift_config, so tuning the drift or the MPE moves the limits too.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const BenchUI: GDScript = preload("res://scripts/ui/cal_bench_ui.gd")
const DRIFT: StringName = &"sensor_drift_config"
const SCALE: String = "field_hanging_scale"
## Drift takes these to their MPE within eight days, before their old longest interval.
const FAST: Array[String] = [SCALE, "inertial_balance", "dose_badge", "relay_dish_azimuth"]


## A farm that owns every standard, each in date and reading true.
func _make_state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	for id: String in gs.sensors:
		var standard: DriftingSensor = gs.sensors[id]
		if standard.role != "standard":
			continue
		gs.owned_standards[id] = 0
		gs.suspect_units.erase(id)
		standard.error = 0.0
		standard.cal_due_day = 10000
		gs.certificates[id] = { "id": "T-%s" % id, "due_day": 10000 }
	return gs


func _set_day(day: int) -> void:
	GameClock.elapsed_days = float(day - 1)


func _units(gs: GameStateScript) -> Array[DriftingSensor]:
	var units: Array[DriftingSensor] = []
	for id: String in gs.sensors:
		if gs.sensors[id].role == "unit":
			units.append(gs.sensors[id])
	return units


func test_the_limit_is_the_last_whole_day_inside_the_guard_band() -> String:
	var gs: GameStateScript = _make_state()
	var shortest: int = int(DataManager.get_number(DRIFT, "calibration_interval/min_days", NAN))
	var longest: int = int(DataManager.get_number(DRIFT, "calibration_interval/max_days", NAN))
	var problem: String = ""
	for unit: DriftingSensor in _units(gs):
		var days: int = gs.interval_limit_days(unit.instrument_id)
		var green: float = unit.mpe * unit.acceptance_ratio
		var at_limit: float = unit.as_left_residual + unit.daily_drift_rate * days
		if days < shortest or days > longest:
			problem = "%s: %d d is outside %d d to %d d." % [unit.instrument_id, days, shortest, longest]
		elif days > shortest and at_limit > green + 1e-6:
			problem = "%s: %d d of drift ends at %f, over its guard band at %f." % [unit.instrument_id, days, at_limit, green]
		elif days < longest and at_limit + unit.daily_drift_rate <= green + 1e-6:
			problem = "%s: %d d is too short, one more day still ends inside %f." % [unit.instrument_id, days, green]
		elif unit.cal_interval_days > days:
			problem = "%s starts at %d d, over the %d d its drift allows." % [unit.instrument_id, unit.cal_interval_days, days]
		if problem != "":
			break
	gs.free()
	return problem


func test_a_limit_under_min_days_or_without_drift_is_still_an_interval() -> String:
	var sensor := DriftingSensor.new()
	sensor.mpe = 1.0
	sensor.daily_drift_rate = 5.0
	if sensor.interval_limit_days(2, 15) != 2:
		return "A unit that is out within a day keeps the shortest interval, got %d d." % sensor.interval_limit_days(2, 15)
	sensor.daily_drift_rate = 0.0
	if sensor.interval_limit_days(2, 15) != 15:
		return "A unit without drift keeps the longest interval, got %d d." % sensor.interval_limit_days(2, 15)
	return ""


## Each fast unit, calibrated on every due day for sixty days: never found out of
## tolerance, never past its limit, and the interval does get as far as the limit.
func test_calibrating_by_the_due_days_keeps_the_fast_units_in_tolerance() -> String:
	var saved: float = GameClock.elapsed_days
	var gs: GameStateScript = _make_state()
	var problem: String = ""
	for id: String in FAST:
		var unit: DriftingSensor = gs.get_sensor(id)
		var limit: int = gs.interval_limit_days(id)
		var last: int = 1
		_set_day(1)
		unit.error = 0.0
		gs.calibrate(id)
		var reached: int = unit.cal_interval_days
		while unit.cal_due_day < 60 and problem == "":
			var day: int = unit.cal_due_day
			_set_day(day)
			unit.advance_days(day - last)
			last = day
			var record: Dictionary = gs.calibrate(id)
			reached = maxi(reached, unit.cal_interval_days)
			if not record.get("traceable", false):
				problem = "%s: precondition, day %d should be traceable: %s" % [id, day, record]
			elif not record["as_found_in_tolerance"]:
				problem = "%s was out of tolerance on its due day %d: %f, MPE %f." % [id, day, record["as_found"], unit.mpe]
			elif record["interval_days"] > limit:
				problem = "%s got %d d, over its limit of %d d." % [id, record["interval_days"], limit]
		if problem == "" and reached != limit:
			problem = "%s stopped at %d d, its limit is %d d." % [id, reached, limit]
		if problem != "":
			break
	GameClock.elapsed_days = saved
	gs.free()
	return problem


## A save from before the limit: the due day on the sticker stands, and the next
## calibration, whatever kind of pass it is, brings the interval down.
func test_an_old_saves_long_interval_comes_down_at_the_next_calibration() -> String:
	var saved: float = GameClock.elapsed_days
	var problem: String = ""
	for late: int in [0, 2]:
		var gs: GameStateScript = _make_state()
		var unit: DriftingSensor = gs.get_sensor(SCALE)
		var old: Dictionary = unit.to_dict()
		old["cal_interval_days"] = 15
		old["cal_due_day"] = 40
		old["last_cal_day"] = 25
		old["error"] = 0.0
		if not unit.apply_dict(old) or unit.cal_due_day != 40:
			problem = "Loading must not move the due day, got day %d." % unit.cal_due_day
		else:
			_set_day(40 + late)
			var record: Dictionary = gs.calibrate(SCALE)
			var limit: int = gs.interval_limit_days(SCALE)
			if record["interval_days"] != limit or record["due_day"] != 40 + late + limit:
				problem = "%d days late: expected %d d, got %d d, due day %d." % [late, limit, record["interval_days"], record["due_day"]]
			elif BenchUI.interval_verdict(record) != "Interval shortened to the longest that its drift allows.":
				problem = "The bench says: %s" % BenchUI.interval_verdict(record)
		gs.free()
		if problem != "":
			break
	GameClock.elapsed_days = saved
	return problem


func test_the_bench_says_what_happened_to_the_interval() -> String:
	var row: Dictionary = { "previous_interval_days": 3, "interval_days": 3, "on_time": true, "interval_evidence": true, "result": CalUncertainty.PASS }
	var cases: Array[Array] = [
		[{}, "Interval unchanged. It is already the longest allowed."],
		[{ "interval_days": 5 }, "Interval lengthened."],
		[{ "interval_evidence": false }, "Interval unchanged, because it is too soon after the last calibration."],
		[{ "on_time": false }, "Interval unchanged."],
		[{ "result": CalUncertainty.INDETERMINATE }, "Interval unchanged."],
	]
	for case: Array in cases:
		var got: String = BenchUI.interval_verdict(row.merged(case[0], true))
		if got != case[1]:
			return "%s: expected \"%s\", got \"%s\"" % [case[0], case[1], got]
	return ""


func test_first_calibration_uses_its_grade_on_the_new_sticker() -> String:
	var saved: float = GameClock.elapsed_days
	_set_day(1)
	var problem: String = ""
	for row: Array in [[-1, 1.0], [60, 0.98], [80, 0.95], [95, 0.90], [98, 0.85]]:
		var gs: GameStateScript = _make_state()
		var tire: DriftingSensor = gs.get_sensor(gs.TIRE_ID)
		tire.cal_interval_days = 15
		tire.usage_since_cal = 300.0
		var drift: float = (tire.daily_drift_rate + 300.0 * tire.usage_drift_rate) * float(row[1])
		var days: int = floori((tire.acceptance_ratio * tire.mpe - tire.as_left_residual) / drift)
		MinigameScore.arm(gs, gs.TIRE_ID, row[0])
		var record: Dictionary = gs.calibrate(gs.TIRE_ID)
		if record.get("due_day") != 1 + days or tire.cal_due_day != 1 + days or record.get("due_distance_m") != tire.distance_limit():
			problem = "Wrong first sticker for %s: %s." % [row, record]
		gs.free()
		if problem != "":
			break
	GameClock.elapsed_days = saved
	return problem
