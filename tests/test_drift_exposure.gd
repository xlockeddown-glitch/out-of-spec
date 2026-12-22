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
		if now["parts"][HYGRO]["dependents"] != 3:
			return "The hygrometer serves %d tanks, expected 3." % now["parts"][HYGRO]["dependents"]
		if now["top"] != HYGRO or not is_equal_approx(now["pct"], 100.0 * 0.5 * 3 / total):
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


func test_the_score_never_reads_an_error() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var before: String = farm.exposure_text()
		var parts: Dictionary = DriftExposure.of(farm, 3)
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
			[3, 1, 0, true, 2, 0], [3, 1, 0, false, 3, 1], [1, 1, 2, false, 2, 0]]:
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
		farm._note_exposure(false)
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
		for bad: Array in [["exposure_tier", -1], ["exposure_tier", 4], ["exposure_calm_mornings", -1], ["exposure_calm_mornings", 2]]:
			var broken: Dictionary = saved.duplicate(true)
			broken[bad[0]] = bad[1]
			if problem == "" and farm.farm_dict_problem(broken) == "":
				problem = "%s = %d loads." % bad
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
		farm._note_exposure(false)
		if farm.exposure_tier != 3:
			return "The host is not ROGUE."
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return theirs.exposure_tier == 3 and told[0] > 0):
			return "The guest was not told of the new tier."
		if theirs.exposure_text() != farm.exposure_text():
			return "Guest '%s', host '%s'." % [theirs.exposure_text(), farm.exposure_text()]
		FarmCommands.guest = true
		theirs.exposure_tier = 1
		theirs._note_exposure(true)
		FarmCommands.guest = false
		return "" if theirs.exposure_tier == 1 else "A guest settled a tier of its own.")
