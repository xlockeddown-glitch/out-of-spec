extends RefCounted
## A standard adjusted against one that isn't good loses its traceable as-found. Its next good
## certificate can't vouch for what it calibrated before that, so that work is suspect.

const Recal: GDScript = preload("res://tests/test_long_recal.gd")
const Glitch: GDScript = preload("res://tests/test_bench_glitches.gd")
const RobotCal: GDScript = preload("res://tests/test_recalled_standard_robot.gd")
const LOST: String = "nobody can tell how far off"
const FOUND_OFF: String = "was reading too far off"
const GAUGE: String = "reference_gauge"
const CONTROLLER: String = "pressure_controller"
const TIRE: String = "rover_tire_pressure"
const DOME: String = "dome_pressure"
const METER: String = "field_meter_dc"
const CALIBRATOR: String = "multi_source_calibrator"
const THERMOMETER: String = "terrarium_thermometer"
## Each standard the bench can calibrate, the one above it, and a unit it calibrates.
const CHAINS: Array[Array] = [[GAUGE, CONTROLLER, TIRE], [METER, CALIBRATOR, THERMOMETER]]


## A farm that owns both chains, with everything on papers from OIRM or from the bench today.
func _with_farm(body: Callable) -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		for chain: Array in CHAINS:
			for id: String in [chain[0], chain[1]]:
				farm.owned_standards[id] = Recal.today()
		Recal.in_order(farm)
		return body.call(farm))


static func _ids(farm: Node) -> Array:
	var out: Array = farm.suspect_units.keys()
	out.sort()
	return out


static func _posts(farm: Node, text: String) -> int:
	return farm.phone_log.filter(func(said: Variant) -> bool: return str(said).contains(text)).size()


static func _days(count: int) -> void:
	GameClock.elapsed_days += float(count)


## The standard reads out of tolerance, and `unit` was a pass only because of that.
static func _pass_by_mistake(farm: Node, standard_id: String, unit_id: String) -> Dictionary:
	var standard: DriftingSensor = farm.get_sensor(standard_id)
	var unit: DriftingSensor = farm.get_sensor(unit_id)
	standard.error = minf(standard.mpe * 3.0, standard.max_error)
	var limit: float = farm.calibration_budget(unit_id)["acceptance_limit"]
	unit.error = limit * 0.999 + standard.error * unit.standard_sensitivity
	return farm.calibrate(unit_id)


## Zeroed against its own standard while that one is overdue, which is then good again.
static func _wipe(farm: Node, standard_id: String) -> Dictionary:
	var above: DriftingSensor = farm.get_sensor(farm.get_sensor(standard_id).calibrated_by)
	var due: int = above.cal_due_day
	above.cal_due_day = Recal.today() - 1
	var record: Dictionary = farm.calibrate(standard_id)
	above.cal_due_day = due
	return record


static func _certify(farm: Node, standard_id: String, at_oirm: bool) -> void:
	if at_oirm:
		farm.oirm_calibrate(standard_id, Recal.today())
	else:
		farm.calibrate(standard_id)


static func _reload(farm: Node) -> String:
	return farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))


# --- The fault ----------------------------------------------------------------------

func test_both_ways_end_with_the_same_suspects() -> String:
	for chain: Array in CHAINS:
		for at_oirm: bool in [false, true]:
			var ends: Array = []
			for wiped: bool in [false, true]:
				var why: String = _with_farm(func(farm: Node) -> String:
					var made: Dictionary = _pass_by_mistake(farm, chain[0], chain[2])
					if not made.traceable or made.result != CalUncertainty.PASS:
						return "Setup: %s should pass: %s" % [chain[2], made]
					if wiped and (_wipe(farm, chain[0]).traceable or not farm.suspect_units.is_empty()):
						return "The adjustment is no calibration, and recalls nothing yet."
					_days(1)
					_certify(farm, chain[0], at_oirm)
					if farm.certificates[chain[0]]["as_found_in_tolerance"] != wiped:
						return "Setup: only the wiped as-found is in tolerance."
					# The other units of the standard passed by more than its error.
					ends.append(chain[2] in _ids(farm))
					if farm.suspect_units.get(chain[2], -1) != Recal.today() or not farm._last_traceable_record(chain[2])["suspect"] \
							or farm._last_traceable_record(chain[2])["recalled_by"] != chain[0]:
						return "%s is suspect from today, by the %s (wiped %s, OIRM %s): %s" % [chain[2], chain[0], wiped, at_oirm, farm.suspect_units]
					return "")
				if why != "":
					return why
			if ends != [true, true]:
				return "Both ways end the same: %s" % [ends]
	return ""


func test_all_of_its_earlier_work_is_named_once() -> String:
	return _with_farm(func(farm: Node) -> String:
		_wipe(farm, GAUGE)
		_days(1)
		var posts: int = farm.phone_log.size()
		var day: int = farm.certificates[GAUGE]["day"]
		farm.calibrate(GAUGE)
		if _ids(farm) != [DOME, TIRE]:
			return "Nothing shows that either was right: %s" % [_ids(farm)]
		var said: Array = farm.phone_log.slice(posts).filter(func(line: Variant) -> bool: return str(line).contains(LOST))
		if said.size() != 1:
			return "One line: %s" % [farm.phone_log.slice(posts)]
		for word: String in [farm.instrument_name(GAUGE), farm.instrument_name(TIRE), farm.instrument_name(DOME), "day %d" % day]:
			if not str(said[0]).contains(word):
				return "It should name %s: %s" % [word, said[0]]
		if str(said[0]).contains("%"):
			return "A slot is left open: %s" % said[0]
		_days(1)
		farm.calibrate(GAUGE)
		farm.oirm_calibrate(GAUGE, Recal.today())
		return "" if _posts(farm, LOST) == 1 and farm.suspect_units[TIRE] == Recal.today() - 1 else "Told once, and it keeps its day.")


## An adjustment against a bad standard can leave the gauge far out. That as-found is of the
## adjustment, so no old result is judged by it.
func test_a_failed_as_found_after_it_judges_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.get_sensor(CONTROLLER).error = farm.get_sensor(CONTROLLER).max_error
		_wipe(farm, GAUGE)
		farm.get_sensor(CONTROLLER).error = 0.0
		farm.get_sensor(GAUGE).error = farm.get_sensor(GAUGE).max_error
		_days(1)
		if farm.calibrate(GAUGE).result != CalUncertainty.FAIL:
			return "Setup: it should be found out of tolerance."
		if _ids(farm) != [DOME, TIRE] or farm._last_traceable_record(TIRE).has("suspect_result"):
			return "Suspect for want of evidence, with no new verdict: %s" % farm._last_traceable_record(TIRE)
		return "" if _posts(farm, LOST) == 1 and _posts(farm, FOUND_OFF) == 0 else "One line, not two.")


func test_recalibrating_a_unit_clears_it() -> String:
	return _with_farm(func(farm: Node) -> String:
		_wipe(farm, GAUGE)
		farm.calibrate(GAUGE)
		farm.calibrate(TIRE)
		if _ids(farm) != [DOME] or not farm.traceability_chain(TIRE)["traceable"]:
			return "The tire gauge is done again: %s" % [_ids(farm)]
		_days(1)
		_wipe(farm, GAUGE)
		farm.oirm_calibrate(GAUGE, Recal.today())
		return "" if _ids(farm) == [DOME, TIRE] and farm.suspect_units[TIRE] == Recal.today() and farm.suspect_units[DOME] == Recal.today() - 1 \
			else "The second time takes the new record: %s" % farm.suspect_units)


# --- Only what it covers ------------------------------------------------------------

func test_work_on_an_earlier_or_later_certificate_stands() -> String:
	return _with_farm(func(farm: Node) -> String:
		# The dome's record is on the certificate before: the gauge was then found good.
		_days(1)
		farm.calibrate(GAUGE)
		farm.calibrate(TIRE)
		_wipe(farm, GAUGE)
		if RecoveryChain.no_evidence(farm) != ([TIRE] as Array[String]):
			return "The Long Recal goes by the same rule: %s" % [RecoveryChain.no_evidence(farm)]
		var after: Dictionary = farm.calibrate(DOME)
		if after.traceable:
			return "Nothing is traceable to a gauge that was adjusted like that."
		_days(1)
		farm.calibrate(GAUGE)
		if _ids(farm) != [TIRE] or after.suspect:
			return "Only the tire gauge: %s" % [_ids(farm)]
		farm.calibrate(TIRE)
		_days(1)
		farm.calibrate(GAUGE)
		return "" if farm.suspect_units.is_empty() else "A good gauge recalls nothing: %s" % farm.suspect_units)


func test_a_unit_that_moved_on_is_not_suspect() -> String:
	return _with_farm(func(farm: Node) -> String:
		var old: Dictionary = farm._last_traceable_record(TIRE)
		_days(1)
		var newer: Dictionary = farm.calibrate(TIRE).duplicate()
		newer["standard_id"] = "rotary_table"
		newer["standard_certificate"] = farm.certificates["rotary_table"]["id"]
		farm.cal_log.append(newer)
		_wipe(farm, GAUGE)
		farm.calibrate(GAUGE)
		if not old["suspect"] or newer["suspect"]:
			return "The old record is suspect and the later one is not."
		return "" if _ids(farm) == [DOME] else "Its papers rest on something else now: %s" % [_ids(farm)])


func test_a_plain_unit_and_a_good_standard_lose_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		_days(1)
		farm.get_sensor(GAUGE).cal_due_day = Recal.today() - 1
		if farm.calibrate(TIRE).traceable:
			return "Setup: the gauge is overdue."
		farm.calibrate(GAUGE)
		farm.calibrate(TIRE)
		return "" if farm.suspect_units.is_empty() and _posts(farm, LOST) == 0 else "Nobody adjusted the gauge: %s" % farm.suspect_units)


## The controller, the gauge it certified and the gauge's units. Only OIRM calibrates a
## controller, so the mark is set by hand.
func test_a_chain_of_two_goes_down_and_ends() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.calibrate(GAUGE)
		farm.calibrate(TIRE)
		farm._untraceable_since_cal[CONTROLLER] = true
		# A record that rests on itself, as only a broken save could hold.
		var odd: Dictionary = farm._last_traceable_record(GAUGE).duplicate()
		odd["standard_id"] = GAUGE
		odd["standard_certificate"] = odd["certificate"]
		farm.cal_log.append(odd)
		farm.oirm_calibrate(CONTROLLER, Recal.today())
		if _ids(farm) != [GAUGE, TIRE]:
			return "The gauge and what it did on that certificate, not the dome: %s" % [_ids(farm)]
		return "" if farm.standard_problem(GAUGE) == "suspect" and _posts(farm, LOST) == 1 else "Told in one line.")


# --- Beside the others ----------------------------------------------------------------

func test_during_a_long_recal_nothing_is_told_twice() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.get_sensor(GAUGE).error = farm.get_sensor(GAUGE).max_error
		_wipe(farm, GAUGE)
		farm.get_sensor(GAUGE).error = farm.get_sensor(GAUGE).max_error
		farm.recal_state.offered = true
		farm.recal_start([])
		var began: int = Recal.today()
		if _ids(farm) != [DOME, TIRE] or _posts(farm, LOST) != 1:
			return "Taking it on says so: %s" % [_ids(farm)]
		farm.recal_send()
		Recal.Rules.sleep(farm)
		if farm._untraceable_since_cal.has(GAUGE):
			return "Setup: the gauge is back."
		if _posts(farm, LOST) != 1 or _posts(farm, FOUND_OFF) != 0:
			return "The gauge's certificate says it no second time: %s" % [farm.phone_log.slice(-6)]
		if farm.suspect_units.get(TIRE) != began or farm.suspect_units.get(DOME) != began:
			return "They keep their day: %s" % farm.suspect_units
		var why: String = Recal.calibrate_all(farm)
		return why if why != "" or farm.recal_stage == "clean" else "Every chain should hold: %s" % RecoveryChain.phone_text(farm))


func test_a_strict_audit_finds_it_once() -> String:
	return _with_farm(func(farm: Node) -> String:
		_wipe(farm, GAUGE)
		farm.calibrate(GAUGE)
		for days: int in 2:
			var found: Array = RecoveryChain.findings(farm, Recal.today(), farm.unit_ids() + farm.standard_ids())["findings"]
			var ours: Array = found.filter(func(one: Dictionary) -> bool: return one["id"] == TIRE)
			if ours.size() != 1 or (int(ours[0]["fine"]) > 0) != (days == 1):
				return "One finding, with a fine from the next morning on: day %d, %s" % [days, ours]
			_days(1)
		return "")


## A normal recall's days: found the morning of an audit it is fined at the next one, not that one.
func test_the_audit_fines_it_only_if_it_is_left() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.audit_grace_used = true
		_wipe(farm, GAUGE)
		farm.oirm_calibrate(GAUGE, Recal.today())
		farm._run_audit(Recal.today())
		var fined: int = int(farm.offence_counts.get(TIRE, 0))
		_days(5)
		farm._run_audit(Recal.today())
		return "" if fined == 0 and int(farm.offence_counts.get(TIRE, 0)) == 1 else "Fined %d, then %d." % [fined, farm.offence_counts.get(TIRE, 0)])


func test_the_collapse_first_and_the_collapse_after() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.certainty_state = CertaintyCase.begin(Recal.today())
		farm.certainty_state.ever[TIRE] = Recal.today()
		farm.suspect_units[TIRE] = Recal.today()  # As the collapse leaves it.
		_wipe(farm, GAUGE)
		_days(1)
		farm.calibrate(GAUGE)
		if farm.suspect_units[TIRE] != Recal.today() - 1 or farm.suspect_units.get(DOME) != Recal.today():
			return "An older recall keeps its day: %s" % farm.suspect_units
		var said: String = str(farm.phone_log.filter(func(line: Variant) -> bool: return str(line).contains(LOST))[-1])
		if said.contains(farm.instrument_name(TIRE)) or not said.contains(farm.instrument_name(DOME)):
			return "Only what is new is named: %s" % said
		farm.calibrate(TIRE)
		return "" if not farm.suspect_units.has(TIRE) and not CollapseCase.still_suspect(farm).has(TIRE) else "Done once, it is clear of both.")


## A robot's own sensor counts before the robot is released too, and the robot does no work with a
## gauge that is suspect.
func test_robots() -> String:
	return RobotCal.new()._run(func(farm: Node) -> String:
		farm.owned_standards[CONTROLLER] = Recal.today()
		farm.oirm_calibrate(CONTROLLER, Recal.today())
		farm.calibrate(GAUGE)
		var robot: String = RobotCal.ROBOT
		var tank: String = "robot_tank_pressure@" + robot
		if not farm.calibrate(tank).get("traceable", false) or farm._robot_cal_problem(robot, TIRE, farm.local_player_id) != "":
			return "Setup: the robot should be in order: %s" % farm._robot_cal_problem(robot, TIRE, farm.local_player_id)
		farm.robots[robot]["state"] = "commissioning"
		farm._untraceable_since_cal[CONTROLLER] = true
		farm.oirm_calibrate(CONTROLLER, Recal.today())
		if not farm.suspect_units.has(tank) or farm.robot_sensor_problem(tank) != "suspect, recalled":
			return "Its tank sensor has to be done again before it is released: %s" % farm.suspect_units
		farm.robots[robot]["state"] = "released"
		var said: String = farm._robot_cal_problem(robot, TIRE, farm.local_player_id)
		return "" if said.contains("suspect") else "The gauge is suspect, so it refuses: '%s'" % said)


const ENCODER: String = "robot_joint_encoder@" + RobotCal.ROBOT
const TABLE_ID: String = "rotary_table"


static func _by_robot(farm: Node, unit: String, robot: String = RobotCal.ROBOT) -> Dictionary:
	return farm.calibrate(unit, farm.local_player_id, true, 0.0, robot)


## The encoder is out while the robot works, then found by a good table, or adjusted against an
## overdue one first.
func test_a_robots_sensor_loses_it_too() -> String:
	for wiped: bool in [false, true]:
		var why: String = RobotCal.new()._run(func(farm: Node) -> String:
			var encoder: DriftingSensor = farm.get_sensor(ENCODER)
			var early: Dictionary = _by_robot(farm, DOME)
			farm.calibrate(ENCODER)
			var done: Dictionary = _by_robot(farm, TIRE)
			var by_hand: Dictionary = farm.calibrate("soil_probe")
			encoder.error = encoder.max_error
			if wiped:
				_wipe(farm, ENCODER)
				if not farm.suspect_units.is_empty():
					return "The adjustment recalls nothing yet."
			var posts: int = farm.phone_log.size()
			var last: Dictionary = farm.calibrate(ENCODER)
			if (last.result == CalUncertainty.FAIL) == wiped:
				return "Setup: only the wiped as-found passes: %s" % last
			if _ids(farm) != [TIRE] or not done["suspect"] or done["recalled_by"] != ENCODER or early["suspect"] or by_hand["suspect"]:
				return "Its work since the encoder was last good (wiped %s): %s" % [wiped, _ids(farm)]
			var said: Array = farm.phone_log.slice(posts).filter(func(line: Variant) -> bool: return str(line).contains(LOST if wiped else FOUND_OFF))
			return "" if said.size() == 1 and str(said[0]).contains(farm.instrument_name(TIRE)) and not str(said[0]).contains("%") else "One line: %s" % [said])
		if why != "":
			return why
	return ""


func test_a_robots_work_after_the_adjustment_is_covered() -> String:
	return RobotCal.new()._run(func(farm: Node) -> String:
		farm.calibrate(ENCODER)
		_by_robot(farm, TIRE)
		_wipe(farm, ENCODER)
		_by_robot(farm, DOME)
		farm.calibrate(ENCODER)
		if _ids(farm) != [TIRE]:
			return "The new as-found speaks for the dome, not for the tire gauge: %s" % [_ids(farm)]
		_by_robot(farm, TIRE)
		farm.calibrate(ENCODER)
		return "" if farm.suspect_units.is_empty() and _posts(farm, LOST) == 1 else "Done again, it is clear, and nothing is told twice.")


func test_a_robots_failed_as_found_recalls_all_of_it_in_one_line() -> String:
	return RobotCal.new()._run(func(farm: Node) -> String:
		farm.calibrate(ENCODER)
		_by_robot(farm, TIRE)
		_wipe(farm, ENCODER)
		_by_robot(farm, DOME)
		farm.get_sensor(ENCODER).error = farm.get_sensor(ENCODER).max_error
		farm.calibrate(ENCODER)
		return "" if _ids(farm) == [DOME, TIRE] and _posts(farm, LOST) + _posts(farm, FOUND_OFF) == 1 else "Both, once: %s" % [_ids(farm)])


## Twelve robots that all lost the evidence, and calibrate each other's encoders in one go.
func test_many_robots_are_one_line() -> String:
	return RobotCal.new()._run(func(farm: Node) -> String:
		var robots: Array[String] = [RobotCal.ROBOT]
		for i: int in range(2, 13):
			robots.append("TR-%d" % i)
			farm.robots[robots[-1]] = (farm.robots[RobotCal.ROBOT] as Dictionary).duplicate(true)
			farm.robots[robots[-1]]["name"] = robots[-1]
		farm._sync_robot_sensors(farm.robots)
		var encoder_of: Callable = func(robot: String) -> String: return "robot_joint_encoder@" + robot
		for robot: String in robots:
			for id: String in farm.robot_sensor_ids(robot):
				farm.calibrate(id)
		for i: int in robots.size():
			# Each one's work: the grip of the next robot.
			if not _by_robot(farm, "robot_grip_torque@" + robots[(i + 1) % robots.size()], robots[i]).get("traceable", false):
				return "Setup: %s should work." % robots[i]
		for robot: String in robots:
			_wipe(farm, encoder_of.call(robot))
		for i: int in robots.size():
			farm.robots[robots[i]]["cards"] = []
			var why: String = farm.add_robot_calibrate_card(robots[i], encoder_of.call(robots[(i + 1) % robots.size()]), "clock", 12)
			if why != "":
				return "Setup: %s" % why
		var posts: int = farm.phone_count
		RobotCal.new()._tick(farm, 7.26)
		if farm.suspect_units.size() != robots.size():
			return "All twelve grips are suspect: %s" % farm.suspect_units
		var said: Array = farm.phone_log.filter(func(line: Variant) -> bool: return str(line).contains(LOST))
		if said.size() != 1 or farm.phone_count != posts + robots.size() + 1:
			return "One line beside each robot's own report: %s" % [farm.phone_log.slice(-15)]
		if not str(said[0]).contains("and 8 more") or str(said[0]).length() > 420 or str(said[0]).contains("%"):
			return "Some by name, the rest counted: %s" % said[0]
		return "" if farm._lost_robot_work.is_empty() and not farm._cards_running else "Nothing is left to say.")


# --- Saves and guests -------------------------------------------------------------------

func test_a_save_between_the_two_calibrations() -> String:
	return _with_farm(func(farm: Node) -> String:
		_wipe(farm, GAUGE)
		var why: String = _reload(farm)
		if why != "":
			return why
		if not farm.suspect_units.is_empty() or not farm._untraceable_since_cal.has(GAUGE):
			return "Loading changes nothing."
		farm.calibrate(GAUGE)
		if _ids(farm) != [DOME, TIRE]:
			return "The next good certificate does: %s" % [_ids(farm)]
		why = _reload(farm)
		return why if why != "" else "" if _ids(farm) == [DOME, TIRE] and farm._last_traceable_record(TIRE)["suspect"] else "And it is saved.")


# --- The bench ----------------------------------------------------------------------------

func _at_bench(body: Callable) -> String:
	var places: Dictionary = GameState.player_places.duplicate(true)
	var out: String = await Glitch.new()._at_bench(func() -> void:
		GameState.recal_state = RecoveryChain.clean()
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(Recal.DAY, 8.0)
		for chain: Array in CHAINS:
			for id: String in [chain[0], chain[1]]:
				GameState.owned_standards[id] = Recal.today()
		Recal.in_order(GameState), body)
	GameState.player_places = places
	return out


const WARNING: String = "AS-FOUND AT RISK"


func test_the_bench_warns_before_it_and_lets_them() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		var gauge: DriftingSensor = GameState.get_sensor(GAUGE)
		var controller: DriftingSensor = GameState.get_sensor(CONTROLLER)
		bench.open(GAUGE)
		if bench._result_label.text.contains(WARNING):
			return "The controller is good."
		var said: Array[String] = []
		controller.cal_due_day = Recal.today() - 1
		for error: float in [0.0, gauge.max_error]:
			gauge.error = error
			bench.open(GAUGE)
			said.append(bench._result_label.text.get_slice("\n", 0))
		if not said[0].contains(WARNING) or said[0] != said[1]:
			return "The same words whether it is out or not: %s" % [said]
		for word: String in [GameState.instrument_name(GAUGE), GameState.instrument_name(CONTROLLER), "overdue", "day %d" % Recal.DAY]:
			if not said[0].contains(word):
				return "It should say %s: %s" % [word, said[0]]
		if said[0].contains("%") or bench._calibrate_button.disabled:
			return "They may still go on: %s" % said[0]
		bench.open(TIRE)
		if bench._result_label.text.contains(WARNING):
			return "Not for a plain unit."
		GameState.get_sensor(GAUGE).cal_due_day = Recal.today() - 1
		bench.open(TIRE)
		if bench._result_label.text.contains(WARNING):
			return "Not for a plain unit against an overdue gauge."
		bench.open(GAUGE)
		await bench._on_calibrate_pressed()
		if not GameState._untraceable_since_cal.has(GAUGE):
			return "It goes on: %s" % bench._result_label.text
		bench.open(GAUGE)
		if bench._result_label.text.contains(WARNING):
			return "It is gone already: nothing more to lose."
		controller.cal_due_day = Recal.today() + 9
		bench.open(GAUGE)
		await bench._on_calibrate_pressed()
		if not GameState.suspect_units.has(TIRE) or not bench._result_label.text.contains("says nothing about the time before"):
			return "The new certificate says what it can't show: %s" % bench._result_label.text
		return "" if not bench._result_label.text.contains("is recalled") else "That is another reason.")


func test_the_warning_comes_when_the_controller_falls_due() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		bench.open(GAUGE)
		GameState.get_sensor(CONTROLLER).cal_due_day = Recal.today() - 1
		bench._on_time_advanced()
		if not bench._result_label.text.contains(WARNING):
			return "With the bench open too."
		GameState.tagged_instruments.append(CONTROLLER)
		bench.open(GAUGE)
		if bench._result_label.text.contains(WARNING):
			return "A tagged controller is refused, so nothing is at risk."
		GameState.tagged_instruments.clear()
		GameState.recal_state.offered = true
		GameState.recal_start([])
		bench.open(GAUGE)
		return "" if not bench._result_label.text.contains(WARNING) and bench._calibrate_button.disabled else "The Long Recal refuses it, with its own words.")


## A standard only OIRM can certify shows no warning. The one from the gauge must not stay behind:
## it would redraw the screen on every tick of the clock, and SEND TO OIRM could never be pressed.
func test_the_warning_does_not_follow_to_the_controller() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		GameState.get_sensor(CONTROLLER).cal_due_day = Recal.today() - 1
		bench.open(GAUGE)
		if not bench._result_label.text.contains(WARNING):
			return "The gauge should warn."
		bench._on_row_picked(bench._ids.find(CONTROLLER))
		if bench._current_id != CONTROLLER or not bench._send_button.visible or bench._send_button.disabled:
			return "The controller should offer SEND TO OIRM."
		bench._send_button.grab_focus()
		var redrawn: Array[int] = [0]
		var count := func() -> void: redrawn[0] += 1
		bench._send_button.visibility_changed.connect(count)
		for tick: int in 3:
			bench._on_time_advanced()
		bench._send_button.visibility_changed.disconnect(count)
		if redrawn[0] != 0 or not bench._send_button.has_focus():
			return "SEND TO OIRM was hidden and shown %d times." % redrawn[0]
		return "")


func test_the_bench_warns_for_a_robots_sensor() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		var robot: String = RobotCal.ROBOT
		GameState.robots[robot] = { "name": robot, "frame": "trellis", "state": "released", "ready_day": 0, "ordered_by": GameState.local_player_id, "cards": [], "holding": false }
		GameState._sync_robot_sensors(GameState.robots)
		GameState.calibrate(ENCODER)
		GameState.get_sensor(TABLE_ID).cal_due_day = Recal.today() - 1
		bench.open(ENCODER)
		if bench._result_label.text.contains(WARNING):
			return "The robot has done nothing with it yet."
		GameState.get_sensor(TABLE_ID).cal_due_day = Recal.today() + 9
		_by_robot(GameState, TIRE)
		bench.open(ENCODER)
		if bench._result_label.text.contains(WARNING):
			return "The table is good."
		GameState.get_sensor(TABLE_ID).cal_due_day = Recal.today() - 1
		var said: Array[String] = []
		for error: float in [0.0, GameState.get_sensor(ENCODER).max_error]:
			GameState.get_sensor(ENCODER).error = error
			bench.open(ENCODER)
			said.append(bench._result_label.text.get_slice("\n", 0))
		if not said[0].contains(WARNING) or not said[0].contains("the robot calibrated") or said[0] != said[1] or said[0].contains("%"):
			return "It is warned, whatever it reads: %s" % [said]
		await bench._on_calibrate_pressed()
		bench.open(ENCODER)
		return "" if not bench._result_label.text.contains(WARNING) else "Gone already.")
