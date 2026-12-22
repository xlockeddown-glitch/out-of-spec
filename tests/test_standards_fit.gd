extends RefCounted
## Every instrument is calibrated against a standard of its own quantity: the hanging scale and the
## inertial balance against reference masses, the dose badge against a sealed source. Also when those
## two standards count (GameState.standard_awaits_service), and what an older save gets.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const KIT: String = "gravimetric_kit"
## Unit -> [its standard, the quest that puts it in service].
const MOVED: Dictionary = {
	"field_hanging_scale": ["reference_mass_set", "colony_wildlife_survey"],
	"inertial_balance": ["reference_mass_set", "belt_balance_job"],
	"dose_badge": ["dose_reference_source", "count_the_dose"],
}
## Units that read another quantity than their standard on purpose, and why.
const CONVERTED: Dictionary = {
	"instruments/terrarium_thermometer": "The FM-3 reads the 0 V to 10 V output of its transmitter: 5 °C/V.",
	"robot_sensors/robot_soil_probe": "The FM-3 reads the probe's voltage output: 5 % per volt.",
}


## Runs `body` on a farm of its own on day 1, as the host, and puts the clock back.
func _with(body: Callable) -> String:
	var held: Array = [GameClock.elapsed_days, FarmCommands.guest]
	GameClock.elapsed_days = 0.0
	FarmCommands.guest = false
	var gs: GameStateScript = _farm()
	var problem: String = body.call(gs)
	gs.free()
	GameClock.elapsed_days = held[0]
	FarmCommands.guest = held[1]
	return problem


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(2026)
	gs.reset_credibility()
	gs.credits = 5000
	return gs


## Lets the farm live to 00:00 of day `day`, a day at a time, as the clock does.
func _live_to(gs: GameStateScript, day: int) -> void:
	while GameClock.get_day_index() < day:
		GameClock.elapsed_days += 1.0
		gs._on_time_advanced(1.0)


func _offer(gs: GameStateScript, quest: String) -> void:
	gs.quest_state[quest] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }


## `data` as a version before the two standards would have written it.
func _older(gs: GameStateScript) -> Dictionary:
	var old: Dictionary = gs.farm_to_dict().duplicate(true)
	for id: String in [gs.MASS_SET_ID, gs.DOSE_SOURCE_ID]:
		(old["sensors"] as Dictionary).erase(id)
		(old["owned_standards"] as Dictionary).erase(id)
	(old["certificate_log"] as Array).assign((old["certificate_log"] as Array).filter(func(cert: Dictionary) -> bool:
		return not cert["standard_id"] in [gs.MASS_SET_ID, gs.DOSE_SOURCE_ID]))
	for id: String in MOVED:
		old["sensors"][id]["calibrated_by"] = KIT
	return old


func test_every_unit_has_a_standard_of_its_own_quantity_or_a_stated_conversion() -> String:
	var instruments: Dictionary = DataManager.get_value(&"sensor_drift_config", "instruments", {})
	var seen: Array[String] = []
	for table: String in ["instruments", "robot_sensors"]:
		var rows: Dictionary = DataManager.get_value(&"sensor_drift_config", table, {})
		for id: String in rows:
			if id.begins_with("_") or not (rows[id] as Dictionary).has("calibrated_by"):
				continue
			var row: Dictionary = rows[id]
			var path: String = "%s/%s" % [table, id]
			var standard: Dictionary = instruments.get(row["calibrated_by"], {})
			if standard.get("role", "") != "standard":
				return "%s: '%s' is not a standard." % [path, row["calibrated_by"]]
			var same: bool = row["error_unit"] == standard["error_unit"]
			if same and float(row.get("standard_sensitivity", 1.0)) != 1.0:
				return "%s reads what its standard reads (%s), so it needs no standard_sensitivity." % [path, row["error_unit"]]
			if not same and not (CONVERTED.has(path) and row.has("standard_sensitivity")):
				return "%s reads %s and its standard %s reads %s. Give it a standard of its own quantity, or state the conversion here." % [
					path, row["error_unit"], row["calibrated_by"], standard["error_unit"]]
			if not same:
				seen.append(path)
	for path: String in CONVERTED:
		if not path in seen:
			return "%s no longer converts: take it off the list." % path
	return ""


func test_a_standard_that_takes_over_reads_the_units_quantity() -> String:
	var instruments: Dictionary = DataManager.get_value(&"sensor_drift_config", "instruments", {})
	for id: String in instruments:
		if id.begins_with("_"):
			continue
		for unit: String in (instruments[id] as Dictionary).get("takes_over", []):
			if instruments[unit]["error_unit"] != instruments[id]["error_unit"]:
				return "%s takes over %s, which reads another quantity." % [id, unit]
	return ""


func test_the_three_have_their_own_standard_at_4_to_1_or_better() -> String:
	return _with(func(gs: GameStateScript) -> String:
		for id: String in MOVED:
			for robot: bool in [false, true]:
				var budget: Dictionary = gs.calibration_budget(id, "", robot)
				if budget["standard_id"] != MOVED[id][0]:
					return "%s is calibrated against %s." % [id, budget["standard_id"]]
				if not budget["clean"]:
					return "%s needs a TUR of 4:1, got %s (robot: %s)." % [id, budget["tur"], robot]
				# Worked out here from the data, not by the game: U = 2 x RSS, TUR = MPE / U.
				var unit: DriftingSensor = gs.get_sensor(id)
				var standard: DriftingSensor = gs.get_sensor(MOVED[id][0])
				var parts: Array[float] = [standard.mpe / sqrt(3.0), standard.certificate_uncertainty / 2.0,
					unit.resolution / sqrt(12.0), unit.mpe * 0.05, unit.mpe * 0.1 / sqrt(3.0) if robot else 0.0]
				var squares: float = 0.0
				for part: float in parts:
					squares += part * part
				if absf(budget["tur"] - unit.mpe / (2.0 * sqrt(squares))) > 1.0e-9:
					return "%s: TUR %s is not MPE / U from the data." % [id, budget["tur"]]
		return "")


func test_the_soil_probe_keeps_the_kit_and_soil_moisture_jobs_need_it() -> String:
	return _with(func(gs: GameStateScript) -> String:
		if gs.get_sensor(gs.SOIL_PROBE_ID).calibrated_by != KIT:
			return "The soil probe stays on the kit."
		for discipline: String in gs.job_disciplines():
			var listed: Array = gs.job_disciplines()[discipline]
			if gs.MASS_SET_ID in listed or gs.DOSE_SOURCE_ID in listed or (KIT in listed) != (discipline == "soil moisture"):
				return "%s jobs list %s." % [discipline, listed]
		return "")


func test_what_the_bench_and_the_tag_say() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var masses: DriftingSensor = gs.get_sensor(gs.MASS_SET_ID)
		var source: DriftingSensor = gs.get_sensor(gs.DOSE_SOURCE_ID)
		if masses.quantity_title() != "Mass" or source.quantity_title() != "Dose" or gs.get_sensor(gs.DOSE_BADGE_ID).quantity_title() != "Dose":
			return "Headings: '%s', '%s'." % [masses.quantity_title(), source.quantity_title()]
		if masses.format_value(0.0021) != "+0.0021 kg" or source.format_value(-0.5) != SP811.signed(-0.5, 2) + " % of limit":
			return "Values: '%s', '%s'." % [masses.format_value(0.0021), source.format_value(-0.5)]
		var waits: String = TagOut.stops(gs, gs.MASS_SET_ID)
		if not "Field scale" in waits or not "Inertial balance" in waits or "badge" in waits:
			return "Tag on the masses: %s" % waits
		if not "Dose badge" in TagOut.stops(gs, gs.DOSE_SOURCE_ID) or "Field scale" in TagOut.stops(gs, KIT):
			return "Tag on the source or the kit names the wrong instruments."
		gs.calibrate(gs.HANGING_SCALE_ID)
		var chain: Dictionary = gs.traceability_chain(gs.HANGING_SCALE_ID)
		var expected: String = "Field scale <- Mass set (%s, day 1) <- OIRM" % gs.certificates[gs.MASS_SET_ID]["id"]
		return "" if chain == { "traceable": true, "text": expected } else "Chain: %s" % chain)


## Ryan, 2026-12-22: the source gives the badge 20 % of the limit.
func test_the_sources_certificate_states_the_dose_it_delivers() -> String:
	var source: DriftingSensor = GameState.get_sensor(GameState.DOSE_SOURCE_ID)
	if source.certified_at != 20.0 or not is_equal_approx(source.certificate_uncertainty / source.certified_at, 0.015):
		return "U is 1.5 %% of a dose of 20 %% of the limit, got %s at %s." % [source.certificate_uncertainty, source.certified_at]
	if source.certified_at + GameState.get_sensor(GameState.DOSE_BADGE_ID).mpe > DoseRules.LIMIT:
		return "The badge must be able to read the dose."
	var bench: CalBenchUI = (load("res://ui/cal_bench_ui.tscn") as PackedScene).instantiate()
	var dose: String = bench._certificate_text(GameState.DOSE_SOURCE_ID)
	var masses: String = bench._certificate_text(GameState.MASS_SET_ID)
	bench.free()
	if not "U ±0.300 % of limit (k = 2) at 20.00 % of limit" in dose:
		return "The source's certificate: %s" % dose
	return "" if masses.ends_with("(k = 2)") else "A certificate stated at no value says none: %s" % masses


func test_a_farm_without_the_three_has_no_new_chore() -> String:
	return _with(func(gs: GameStateScript) -> String:
		_live_to(gs, 95)
		for id: String in [gs.MASS_SET_ID, gs.DOSE_SOURCE_ID]:
			if not gs.owned_standards.has(id) or not gs.standard_awaits_service(id):
				return "%s is on the farm from day 0 and waits for its instrument." % id
			if id in gs.standard_ids() or gs.set_tag_out(id, true) == "":
				return "%s is not in use, so it is not listed and takes no tag." % id
			if gs.standard_problem(id) != "" or gs.get_sensor(id).error != 0.0:
				return "%s must stay certified while it waits: '%s'." % [id, gs.standard_problem(id)]
		var exposure: Dictionary = DriftExposure.of(gs, 95, [] as Array[String])
		if (exposure["parts"] as Dictionary).has(gs.MASS_SET_ID) or (exposure["parts"] as Dictionary).has(gs.DOSE_SOURCE_ID):
			return "A standard that waits weighs nothing in Drift Exposure."
		gs.audit_grace_used = true
		gs._run_audit(95)
		for line: Dictionary in gs.audit_log[-1]["lines"]:
			if line["instrument_id"] in [gs.MASS_SET_ID, gs.DOSE_SOURCE_ID]:
				return "Vance must not look at %s." % line["instrument_id"]
		return "")


func test_the_first_calibration_late_in_a_farm_is_traceable_and_starts_the_interval() -> String:
	for id: String in MOVED:
		var problem: String = _with(func(gs: GameStateScript) -> String:
			var standard_id: String = MOVED[id][0]
			_live_to(gs, 44)
			_offer(gs, MOVED[id][1])
			if standard_id in gs.standard_ids():
				return "At the offer the standard waits, as its instrument does."
			_live_to(gs, 45)
			var record: Dictionary = gs.calibrate(id)
			if not record.get("traceable", false):
				return "The first calibration must be traceable: %s." % record.get("standard_problem", record)
			if not id in gs.unit_ids() or not standard_id in gs.standard_ids():
				return "The instrument and its standard go into use together."
			var due: int = 45 + gs.get_sensor(standard_id).cal_interval_days
			if gs.get_sensor(standard_id).cal_due_day != due or gs.certificates[standard_id]["due_day"] != due:
				return "Its interval starts that day: due %d, certificate %s." % [gs.get_sensor(standard_id).cal_due_day, gs.certificates[standard_id]]
			# From now on it wears and falls due like any other.
			_live_to(gs, due + 1)
			if gs.standard_problem(standard_id) != "overdue" or gs.get_sensor(standard_id).error == 0.0:
				return "In use it drifts and falls due: '%s'." % gs.standard_problem(standard_id)
			gs.audit_grace_used = true
			gs._run_audit(due + 1)
			var fined: bool = (gs.audit_log[-1]["lines"] as Array).any(func(line: Dictionary) -> bool:
				return line["instrument_id"] == standard_id and line["violation"])
			return "" if fined else "Overdue and in use, it is a finding.")
		if problem != "":
			return "%s: %s" % [id, problem]
	return ""


func test_the_due_day_survives_a_save() -> String:
	return _with(func(gs: GameStateScript) -> String:
		_live_to(gs, 40)
		_offer(gs, MOVED["dose_badge"][1])
		gs.calibrate("dose_badge")
		_live_to(gs, 50)
		var back: GameStateScript = _farm()
		var problem: String = back.farm_from_dict(gs.farm_to_dict().duplicate(true))
		if problem == "" and back.certificates != gs.certificates:
			problem = "Certificates after a load: %s, before: %s." % [back.certificates, gs.certificates]
		if problem == "" and (back.standard_ids() != gs.standard_ids() or back.get_sensor(gs.DOSE_SOURCE_ID).error != gs.get_sensor(gs.DOSE_SOURCE_ID).error):
			problem = "A load must not take the source out of service."
		if problem == "" and back.certificate_log.size() != gs.certificate_log.size():
			problem = "A load must not issue certificates."
		back.free()
		return problem)


func test_an_older_save_gets_both_standards_and_moves_its_instruments_over() -> String:
	return _with(func(gs: GameStateScript) -> String:
		# A farm deep in the survey, its scale calibrated against the kit.
		_live_to(gs, 198)
		_offer(gs, MOVED["field_hanging_scale"][1])
		gs.oirm_calibrate(KIT, 198)
		var scale: DriftingSensor = gs.get_sensor(gs.HANGING_SCALE_ID)
		scale.calibrated_by = KIT
		scale.standard_sensitivity = 0.05
		if not gs.calibrate(gs.HANGING_SCALE_ID).get("traceable", false):
			return "The old calibration against the kit must be on the log."
		var older: GameStateScript = _farm()
		var problem: String = older.farm_from_dict(_older(gs))
		if problem != "":
			older.free()
			return "It must load: %s" % problem
		for id: String in MOVED:
			if older.get_sensor(id).calibrated_by != MOVED[id][0] or older.calibration_budget(id)["refused"] or not older.is_in_service(id):
				problem = "%s must move to %s and stay in service." % [id, MOVED[id][0]]
		for id: String in [gs.MASS_SET_ID, gs.DOSE_SOURCE_ID]:
			if older.standard_problem(id) != "" or older.get_sensor(id).cal_due_day != 198 + older.get_sensor(id).cal_interval_days:
				problem = "%s must come certified from day 198: '%s'." % [id, older.standard_problem(id)]
		if problem == "" and (not older.MASS_SET_ID in older.standard_ids() or older.DOSE_SOURCE_ID in older.standard_ids()):
			problem = "The masses are in use at once (the scale is), the source is not: %s." % [older.standard_ids()]
		# The record and its chain stay the kit's until the next calibration.
		var chain: String = older.traceability_chain(older.HANGING_SCALE_ID)["text"]
		if problem == "" and (older.cal_log != gs.cal_log or not "Gravimetric kit" in chain):
			problem = "Old records are not rewritten: %s" % chain
		older.calibrate(older.HANGING_SCALE_ID)
		chain = older.traceability_chain(older.HANGING_SCALE_ID)["text"]
		if problem == "" and not "Mass set" in chain:
			problem = "The next calibration is against the masses: %s" % chain
		older.free()
		return problem)


func test_recalling_the_kit_judges_old_records_by_what_the_kit_did_to_them() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var kit_error: float = 0.6
		for id: String in MOVED:
			var unit: DriftingSensor = gs.get_sensor(id)
			var former: float = float(DataManager.get_value(&"sensor_drift_config", "instruments/%s/former_standards/%s" % [id, KIT], 0.0))
			if former <= 0.0 or not is_equal_approx(gs._sensitivity_to(unit, KIT), former) or gs._sensitivity_to(unit, unit.calibrated_by) != 1.0:
				return "%s: the kit's share is %s, its own standard's %s." % [id, gs._sensitivity_to(unit, KIT), gs._sensitivity_to(unit, unit.calibrated_by)]
			# A pass with room for the kit's real share, but not for all of the kit's error.
			gs.cal_log.append({ "instrument_id": id, "standard_id": KIT, "standard_certificate": "OIRM-0003", "day": 0,
				"as_found": 0.0, "mpe": unit.mpe, "acceptance_limit": 1.5 * kit_error * former, "result": CalUncertainty.PASS,
				"traceable": true, "suspect": false })
		if not gs.recall(KIT, kit_error, 0).is_empty():
			return "A kit off by %s %% moved none of the three out of its limit." % kit_error
		return "" if gs.recall(KIT, 4.0 * kit_error, 0).size() == MOVED.size() else "A kit that far off makes all three suspect.")
