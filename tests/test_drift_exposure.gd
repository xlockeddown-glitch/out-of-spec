extends "res://tests/coop_farm.gd"
## Drift Exposure (slice 399): the score, its tiers, the two-morning drop, what is saved and
## what a guest sees. The score only: a tier changes nothing in play yet.

const HYGRO: String = "hygrometer"


func _farm(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(399)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(0, 8.0)
	var out: Variant = body.call(farm)
	farm.free()
	GameClock.elapsed_days = elapsed
	return out if out is String else "The test stopped early."


func _all(farm: GameStateScript) -> Array[String]:
	return farm.unit_ids() + farm.standard_ids()


## Every instrument in date until `day`.
func _in_date(farm: GameStateScript, day: int = 1000) -> void:
	for id: String in _all(farm):
		farm.get_sensor(id).cal_due_day = day


func _record(id: String, standard: String, traceable: bool = true) -> Dictionary:
	return { "instrument_id": id, "standard_id": standard, "traceable": traceable }


func test_severity_is_the_larger_of_overdue_and_recalled_up_to_the_cap() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var s: DriftingSensor = farm.hygrometer
		s.cal_due_day = 10
		s.cal_interval_days = 4
		for row: Array in [[10, false, 0.0], [11, false, 0.25], [14, false, 1.0], [200, false, 3.0],
				[10, true, 1.0], [11, true, 1.0], [16, true, 1.5]]:
			var got: float = DriftExposure.severity_of(s, row[0], row[1])
			if not is_equal_approx(got, row[2]):
				return "Day %d, recalled %s: severity %f, expected %f." % [row[0], row[1], got, row[2]]
		return "")


func test_the_score_is_severity_times_dependents_over_all_dependents() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_in_date(farm)
		if DriftExposure.of(farm, 20)["pct"] != 0.0 or DriftExposure.of(farm, 20)["top"] != "":
			return "A farm with nothing due is not at 0."
		farm.hygrometer.cal_due_day = 10
		farm.hygrometer.cal_interval_days = 20
		farm.enclosures = { "a_tank": {}, "another_tank": {}, "low_g_titan_carapace": {} }
		var now: Dictionary = DriftExposure.of(farm, 20)
		var total: int = 0
		for part: Dictionary in now["parts"].values():
			total += part["dependents"]
		if now["parts"][HYGRO]["dependents"] != 4:
			return "The hygrometer serves %d tanks, expected 4." % now["parts"][HYGRO]["dependents"]
		if now["top"] != HYGRO or not is_equal_approx(now["pct"], 100.0 * 0.5 * 4 / total):
			return "Score %s from %s." % [now["pct"], now["top"]]
		return "")


func test_a_standard_counts_the_calibrations_that_rest_on_it() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var ids: Array[String] = ["a", "b", "std", "top_std"]
		# "a" was done again with another standard, and an untraceable zero replaces nothing.
		var cal_log: Array[Dictionary] = [_record("a", "std"), _record("b", "std"), _record("std", "top_std"),
			_record("a", "top_std"), _record("b", "", false), _record("sold", "std")]
		var made: Dictionary = DriftExposure._calibrations_in_force(cal_log, ids)
		if DriftExposure._calibrations_on("std", made, []) != 1:
			return "std should hold up b only."
		if DriftExposure._calibrations_on("top_std", made, []) != 3:
			return "top_std should hold up a, std, and b through std."
		if DriftExposure._calibrations_on("x", { "x": ["y"], "y": ["x"] }, []) != 2:
			return "A loop in the log is not stopped."
		return "")


func test_oirm_replaces_the_bench_chain_on_the_same_day() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var meter: String = "field_meter_dc"
		var reference: String = "multi_source_calibrator"
		GameClock.elapsed_days = 6.0
		for id: String in [meter, reference]:
			farm.owned_standards[id] = 7
			farm.oirm_calibrate(id, 7)
		if not farm.calibrate(meter).get("traceable", false) or DriftExposure.of(farm, 7).parts[reference].dependents != 1:
			return "The bench certificate should depend on the calibrator."
		farm.oirm_calibrate(meter, 7)
		if DriftExposure.of(farm, 7).parts[reference].dependents != 0:
			return "The new OIRM certificate still rests on the old bench chain."
		return "" if farm.cal_log.size() == 1 else "Replacing a certificate changed the bench history.")


func test_the_score_never_reads_an_error() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 8.0)
		_in_date(farm)
		farm.hygrometer.cal_due_day = 1
		farm.suspect_units["rover_steering_encoder"] = 2
		var before: String = farm.exposure_text()
		var parts: Dictionary = DriftExposure.of(farm, 3)
		if parts["parts"][HYGRO]["severity"] <= 0.0 or parts["parts"]["rover_steering_encoder"]["severity"] != 1.0:
			return "Nothing is overdue and recalled: %s" % parts
		for id: String in _all(farm):
			var s: DriftingSensor = farm.get_sensor(id)
			s.error = s.mpe * 50.0
			s.reference_offset = s.mpe * 20.0
		if farm.exposure_text() != before or DriftExposure.of(farm, 3) != parts:
			return "Hidden drift changed the phone line or the score."
		return "")


func test_a_tagged_out_instrument_counts_as_zero_but_stays_in_the_total() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_in_date(farm)
		farm.hygrometer.cal_due_day = 0
		farm.steering.cal_due_day = 0
		var both: Dictionary = DriftExposure.of(farm, 5)
		var one: Dictionary = DriftExposure.of(farm, 5, [HYGRO] as Array[String])
		if one["parts"][HYGRO]["severity"] != 0.0 or one["pct"] >= both["pct"] or one["pct"] <= 0.0:
			return "Tagging out gave %s from %s." % [one["pct"], both["pct"]]
		return "" if one["parts"][HYGRO]["dependents"] == both["parts"][HYGRO]["dependents"] else "The total moved.")


func test_tier_edges() -> String:
	for row: Array in [[0.0, "IN SPEC"], [9.99, "IN SPEC"], [10.0, "WOBBLY"], [29.99, "WOBBLY"],
			[30.0, "WONKY"], [60.0, "WONKY"], [60.01, "ROGUE"], [300.0, "ROGUE"]]:
		if DriftExposure.tier_name(DriftExposure.tier_for(row[0])) != row[1]:
			return "%s %% is not %s." % row
	return ""


func test_a_tier_rises_at_once_and_drops_one_step_after_two_mornings() -> String:
	for row: Array in [[0, 0, 3, false, 3, 0], [2, 1, 2, true, 2, 0], [3, 0, 0, true, 3, 1],
			[3, 1, 0, true, 2, 0], [3, 1, 0, false, 3, 1], [1, 1, 2, false, 2, 0],
			[2, 1, 3, true, 3, 0], [9, 0, 0, true, 3, 1], [3, 9, 0, true, 2, 0],
			[3, 9223372036854775807, 0, true, 2, 0]]:
		var got: Array[int] = DriftExposure.step(row[0], row[1], row[2], row[3])
		if got != ([row[4], row[5]] as Array[int]):
			return "%s gave %s." % [row, got]
	return ""


func test_mornings_and_calibrations_move_the_farms_tier() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_in_date(farm)
		for id: String in _all(farm):
			farm.get_sensor(id).cal_due_day = -100
		farm._on_day_started(1)
		if farm.exposure_tier != 3:
			return "Everything long overdue is tier %d." % farm.exposure_tier
		_in_date(farm)
		farm._note_exposure(false, 1)
		if farm.exposure_tier != 3 or farm.exposure_calm_mornings != 0:
			return "A calibration dropped the tier."
		for row: Array in [[2, 3, 1], [3, 2, 0], [4, 2, 1], [5, 1, 0]]:
			farm._on_day_started(row[0])
			_in_date(farm)
			if farm.exposure_tier != row[1] or farm.exposure_calm_mornings != row[2]:
				return "Day %d: tier %d, calm %d." % [row[0], farm.exposure_tier, farm.exposure_calm_mornings]
		return "")


func test_a_calibration_settles_the_score() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var told: Array[int] = [0]
		farm.drift_exposure_changed.connect(func() -> void: told[0] += 1)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 8.0)
		var before: float = DriftExposure.of(farm, 3)["pct"]
		var record: Dictionary = farm.calibrate(HYGRO)
		if record.is_empty() or told[0] != 1:
			return "A calibration told the phone %d times." % told[0]
		return "" if DriftExposure.of(farm, 3)["pct"] < before else "The score did not fall.")


class CountingPhone extends FieldPhoneHUD:
	var reads: int = 0

	func _refresh_exposure() -> void:
		reads += 1
		super()


func test_webbing_does_not_recalculate_exposure() -> String:
	var held: Dictionary = GameState.enclosures
	GameState.enclosures = {}
	var scene: FieldPhoneHUD = preload("res://ui/field_phone_hud.tscn").instantiate()
	# The original script creates these before _ready attaches them to the scene.
	for loose: Node in [scene._attention, scene._shortcuts, scene._readings]:
		loose.free()
	scene.set_script(CountingPhone)
	var phone := scene as CountingPhone
	(Engine.get_main_loop() as SceneTree).root.add_child(phone)
	var before: int = phone.reads
	GameState.enclosures["cobalt_sentinel"] = {"molt_progress": 0.0, "molt_stage": 0, "exuvia_until_day": 0}
	GameState.enclosures_changed.emit()
	var problem: String = ""
	if phone.reads != before + 1 or phone._exposure_label.text != PlayerText.glue(GameState.exposure_text()):
		problem = "A new tank must refresh the drift line once."
	for tick: int in 4:
		GameState.enclosures["cobalt_sentinel"]["molt_progress"] = 0.01 * (tick + 1)
		GameState.enclosures_changed.emit()
	if phone.reads != before + 1 or phone._extra_tanks_box.get_child_count() != 1:
		problem = "Progress must still show the tank without reading drift again."
	GameState.enclosures.clear()
	GameState.enclosures_changed.emit()
	if phone.reads != before + 2:
		problem = "Removing the tank must refresh drift once."
	phone.free()
	GameState.enclosures = held
	return problem


func test_the_phone_line() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_in_date(farm)
		if farm.exposure_text() != "DRIFT: IN SPEC. Unverified dependence: 0 %":
			return "Calm line: '%s'" % farm.exposure_text()
		farm.suspect_units[HYGRO] = 0
		var pct: int = floori(DriftExposure.of(farm, 0)["pct"])
		farm.exposure_tier = 1
		var want: String = "DRIFT: WOBBLY. Unverified dependence: %d %%, most from %s" % [pct, farm.hygrometer.short_name]
		if farm.exposure_text() != want:
			return "'%s', expected '%s'" % [farm.exposure_text(), want]
		for id: String in _all(farm):
			farm.get_sensor(id).cal_due_day = -1000
		return "" if farm.exposure_text().contains("dependence: 100 %") else "Over 100: '%s'" % farm.exposure_text())


func test_save_load_and_an_old_save() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.exposure_tier = 2
		farm.exposure_calm_mornings = 1
		var saved: Dictionary = farm.farm_to_dict()
		for key: String in saved:
			if key.contains("exposure") and not key in ["exposure_tier", "exposure_calm_mornings"]:
				return "'%s' is saved." % key
		var other: GameStateScript = GameStateScript.new()
		var problem: String = other.farm_from_dict(saved.duplicate(true))
		if problem == "" and (other.exposure_tier != 2 or other.exposure_calm_mornings != 1):
			problem = "Loaded tier %d, calm %d." % [other.exposure_tier, other.exposure_calm_mornings]
		var old: Dictionary = saved.duplicate(true)
		old.erase("exposure_tier")
		old.erase("exposure_calm_mornings")
		if problem == "":
			problem = other.farm_from_dict(old)
		if problem == "" and (other.exposure_tier != 0 or other.exposure_calm_mornings != 0):
			problem = "An old save is not IN SPEC."
		for bad: Array in [["exposure_tier", -1], ["exposure_tier", NAN], ["exposure_tier", "2"], ["exposure_calm_mornings", -1], ["exposure_calm_mornings", [1]]]:
			var broken: Dictionary = saved.duplicate(true)
			broken[bad[0]] = bad[1]
			if problem == "" and farm.farm_dict_problem(broken) == "":
				problem = "%s = %s loads." % bad
		other.free()
		return problem)


func test_a_guest_joins_with_the_tier_and_sees_the_hosts_line() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var theirs: GameStateScript = guest.commands.state
		var day: int = GameClock.get_day_index()
		if theirs.exposure_tier != farm.exposure_tier or theirs.exposure_text() != farm.exposure_text():
			return "On joining: '%s', host '%s'." % [theirs.exposure_text(), farm.exposure_text()]
		var told: Array[int] = [0]
		theirs.drift_exposure_changed.connect(func() -> void: told[0] += 1)
		for id: String in _all(farm):
			farm.get_sensor(id).cal_due_day = day - 100
		farm._note_exposure(false, day)
		if farm.exposure_tier != 3:
			return "The host is not ROGUE."
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return theirs.exposure_tier == 3 and told[0] > 0):
			return "The guest was not told of the new tier."
		# No tier moves here: the calibration itself has to refresh the guest's phone.
		var shown: Array[String] = [""]
		theirs.calibration_recorded.connect(func(_record: Dictionary) -> void: shown[0] = theirs.exposure_text())
		var before: String = farm.exposure_text()
		farm.calibrate(HYGRO)
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return shown[0] != "") or farm.exposure_tier != 3:
			return "The guest was not told of the calibration."
		if shown[0] != farm.exposure_text() or DriftExposure.of(theirs, day) != DriftExposure.of(farm, day):
			return "After a calibration: guest '%s', host '%s' (was '%s')." % [shown[0], farm.exposure_text(), before]
		if theirs.exposure_text() != farm.exposure_text():
			return "Guest '%s', host '%s'." % [theirs.exposure_text(), farm.exposure_text()]
		FarmCommands.guest = true
		theirs.exposure_tier = 1
		theirs._note_exposure(true, day)
		FarmCommands.guest = false
		return "" if theirs.exposure_tier == 1 else "A guest settled a tier of its own.")


func test_a_score_on_an_edge_shows_the_number_its_tier_starts_at() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_in_date(farm)
		var total: int = 0
		for part: Dictionary in DriftExposure.of(farm, 0)["parts"].values():
			total += part["dependents"]
		# One unit with one dependent, overdue by just the part that makes 10 %.
		farm.steering.cal_interval_days = 1000
		farm.steering.cal_due_day = 0
		var day: int = 100 * total
		for row: Array in [[day, 1, "10 %"], [day - 1, 0, "9 %"]]:
			var now: Dictionary = DriftExposure.of(farm, row[0])
			if now["parts"]["rover_steering_encoder"]["dependents"] != 1 or DriftExposure.tier_for(now["pct"]) != row[1]:
				return "Day %d: %s" % [row[0], now]
			if not DriftExposure.text(farm, row[0], row[1]).contains("dependence: %s," % row[2]):
				return DriftExposure.text(farm, row[0], row[1])
		return "")


func test_rovers_and_plots_are_counted_and_every_reader_is_a_real_unit() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var readers: Dictionary = DataManager.get_value(&"sensor_drift_config", "drift_exposure/readers", {})
		var probe: String = ""
		for id: String in readers:
			if not id in farm.all_unit_ids() or not readers[id] in ["rovers", "tanks", "irrigation"]:
				return "'%s': '%s' is not a unit and a known use." % [id, readers[id]]
			if readers[id] == "irrigation":
				probe = id
		if DriftExposure._readers(farm, probe) != 0:
			return "The probe serves %d zones with nothing growing." % DriftExposure._readers(farm, probe)
		for row: Array in [[1, 1], [10, 1], [11, 2], [20, 2], [21, 3]]:
			farm.plantings = {}
			for x: int in row[0]:
				farm.plantings[Vector3i(x, 0, 0)] = { "crop_id": "x", "days_grown": -9999, "setpoint": 0.2, "moisture": 0.2 }
			if farm.growing_plots() != row[0] or DriftExposure._readers(farm, probe) != row[1]:
				return "%d plots (%d growing) are %d zones, expected %d." % [row[0], farm.growing_plots(), DriftExposure._readers(farm, probe), row[1]]
		farm.plantings = {}
		farm.rover_owners["rover_two"] = "two"
		return "" if DriftExposure._readers(farm, "rover_steering_encoder") == 2 else "Two rovers count as %d." % DriftExposure._readers(farm, "rover_steering_encoder"))


func test_work_at_dawn_waits_for_the_mornings_own_step() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		for id: String in _all(farm):
			farm.get_sensor(id).cal_due_day = -100
		var told: Array[int] = [0]
		farm.drift_exposure_changed.connect(func() -> void: told[0] += 1)
		farm._morning = true
		farm.calibrate(HYGRO)
		if farm.exposure_tier != 0 or told[0] != 0:
			return "A calibration at dawn moved the tier."
		farm._on_day_started(1)
		return "" if farm.exposure_tier == 3 else "The morning settled tier %d." % farm.exposure_tier)


func test_a_standards_dependents_are_what_its_recall_would_flag() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.hygrometer.error = 0.0  # so the calibration passes, and the recall overturns it
		var record: Dictionary = farm.calibrate(HYGRO)
		var standard: String = record.get("standard_id", "")
		if standard == "" or not record["traceable"]:
			return "The test needs a traceable calibration."
		var counted: int = DriftExposure.of(farm, 0)["parts"][standard]["dependents"]
		var flagged: int = farm.recall(standard, 1000.0, 0).size()
		return "" if counted == flagged and counted == 1 else "%d dependents, %d recalled: %s" % [counted, flagged, record])


func test_driving_farther_raises_the_tier_before_dawn() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var gauge: DriftingSensor = farm.get_sensor(farm.TIRE_ID)
		farm.owned_standards[gauge.calibrated_by] = 0
		_in_date(farm)
		farm.add_tire_usage(gauge.distance_limit() + 1.0)
		var crossed: int = farm.exposure_tier
		farm.add_tire_usage(3.0 * gauge.distance_limit())
		var target: int = DriftExposure.tier_for(DriftExposure.of(farm, GameClock.get_day_index())["pct"])
		if target <= crossed or farm.exposure_tier != target:
			return "The tier stayed at %d after driving on, expected %d." % [farm.exposure_tier, target]
		return "")
