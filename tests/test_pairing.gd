extends RefCounted
## The pairing tank (Pairing, PairingUI, PairingTank): what her eggs need, the window the uncertainty
## leaves, the days, what a drifted instrument does to it, co-op, saves and the sale to Kestrel.

const Unset: GDScript = preload("res://tests/helpers/unset_species.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const GUEST: String = "player_2"
const THIRD: String = "player_3"
const CURLY: String = "curlyhair"
const COBALT: String = "cobalt_sentinel"
const RIME: String = "rime_carapace_spinner"
const WEAVER: String = "crystal_weaver"
const KNEE: String = "terracotta_knee"
const GLINT: String = "brass_glint_reticle"
const RUNNER: String = "banded_regolith_runner"
const SILK: String = "orbital_silk_spinner"
## A cross, from a save made while two species could still share the tank.
const OLD_CROSS: String = "cobalt_sentinel+curlyhair"
const START_DAYS: float = 20.25


# --- Setup -------------------------------------------------------------------------

func _farm() -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(626262)
	farm.local_player_id = HOST
	return farm


## A farm on day 21 with both climate instruments in service and freshly calibrated on standards in date,
## and with seven more tarantulas caught.
func _with_farm(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = START_DAYS
	FarmCommands.guest = false
	var farm: GameStateScript = _farm()
	farm.owned_standards["field_meter_dc"] = 1
	for id: String in farm.standard_ids():
		farm.get_sensor(id).error = 0.0
		farm.get_sensor(id).cal_due_day = 90
		farm.certificates[id] = { "id": "TEST-1", "standard_id": id, "day": 1, "due_day": 90 }
	for id: String in [COBALT, RIME, KNEE, GLINT, RUNNER, SILK, WEAVER]:
		farm.catch_species(id)
	farm.player_places[HOST] = [ZonePresence.DOME, 0]
	var problem: String = ""
	for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
		if not farm.calibrate(id, HOST).get("traceable", false):
			problem = "Setup: the %s must calibrate." % id
		farm.get_sensor(id).cal_due_day = 60
	var out: Variant = body.call(farm) if problem == "" else problem
	farm.free()
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


func _pass(farm: GameStateScript, days: float, steps: int = 1) -> void:
	var from: float = GameClock.elapsed_days
	for i: int in steps:
		var to: float = from + days * (i + 1) / steps
		var step: float = to - GameClock.elapsed_days
		GameClock.elapsed_days = to
		farm._on_time_advanced(step)


## Puts an instrument's true error where a test needs it, drifting by its own rate toward `sign`.
func _set_error(farm: GameStateScript, id: String, error: float, sign_to: float = 1.0) -> void:
	farm.get_sensor(id).error = error
	farm.get_sensor(id)._sign = sign_to


func _middle(mother: String, quantity: String) -> float:
	var band: Array[float] = Pairing.band_for(mother, quantity)
	return snappedf((band[0] + band[1]) / 2.0, 0.1)


func _start(farm: GameStateScript, mother: String = CURLY) -> String:
	return farm.start_pairing(mother, _middle(mother, Pairing.TEMPERATURE), _middle(mother, Pairing.HUMIDITY))


func _said(farm: GameStateScript, words: String) -> bool:
	return farm.phone_log.any(func(text: String) -> bool: return text.contains(words))


func _near(a: float, b: float, within: float = 0.0001) -> bool:
	return absf(a - b) <= within


# --- The rule ----------------------------------------------------------------------

## The Curlyhair's eggs have a sourced temperature; the rest is a share of what she lives in.
func test_what_her_eggs_need() -> String:
	for row: Array in [[CURLY, Pairing.TEMPERATURE, 24.0, 27.0], [CURLY, Pairing.HUMIDITY, 65.9, 70.1], [COBALT, Pairing.TEMPERATURE, 23.875, 26.125],
			[COBALT, Pairing.HUMIDITY, 78.8, 81.2], [WEAVER, Pairing.HUMIDITY, 67.2, 68.8], [SILK, Pairing.TEMPERATURE, 13.7, 14.3]]:
		var band: Array[float] = Pairing.band_for(row[0], row[1])
		if band.size() != 2 or not _near(band[0], row[2]) or not _near(band[1], row[3]):
			return "%s %s: %s to %s, got %s." % [row[0], row[1], row[2], row[3], band]
	return _with_farm(func(farm: GameStateScript) -> String:
		for id: String in Pairing.mothers(farm):
			for quantity: String in Pairing.QUANTITIES:
				var own: Array[float] = Pairing.species_band(id, quantity)
				var band: Array[float] = Pairing.band_for(id, quantity)
				if band[0] < own[0] - 0.0001 or band[1] > own[1] + 0.0001 or band[1] - band[0] < 0.5:
					return "%s: her eggs' %s must lie inside her own %s, got %s." % [id, quantity, own, band]
		return "")


## Real tarantulas breed with their own species, so there is no second one to choose anywhere.
func test_only_her_own_species() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		for mother: String in [CURLY, COBALT, RIME]:
			farm.pairing_state = Pairing.clean()
			farm.last_molts[mother] = GameClock.elapsed_days - 2.0  # hard again, and no molt due
			for sensor: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
				_set_error(farm, sensor, 0.0)
			if _start(farm, mother) != "" or farm.pairing_state["parents"] != [mother]:
				return "The %s alone goes in: the male is not one of the farm's. %s" % [mother, farm.pairing_state]
			for day: int in 5:
				_pass(farm, 1.0)
				_set_error(farm, GameState.HYGROMETER_ID, 0.0)
			if farm.pairing_state["slings"] != { mother: 6 }:
				return "Her young are her own kind: %s." % farm.pairing_state["slings"]
		return "")


## The choosy ones: left alone at the middle of her band, the hygrometer's drift (0.30 a day) takes the
## air out of it before day 5 (the band's half-width over the rate: Cobalt day 4, Terracotta day 3).
## One calibration on the way saves the clutch.
func test_a_choosy_clutch_left_to_drift_is_lost_and_one_calibration_saves_it() -> String:
	for row: Array in [[COBALT, 4.0, 2.0], [KNEE, 3.0, 2.5]]:
		var left: String = _with_farm(func(farm: GameStateScript) -> String:
			_set_error(farm, GameState.HYGROMETER_ID, 0.0)
			if _start(farm, row[0]) != "":
				return "Setup: %s must start." % row[0]
			_pass(farm, 6.0, 120)
			var at: float = float(farm.pairing_state["suspect"].get("at", -1.0)) - START_DAYS
			if farm.pairing_state["hatched"] != 0 or farm.pairing_state["stage"] != "" or absf(at - row[1]) > 0.1:
				return "%s left alone is lost on day %s, got day %s: %s" % [row[0], row[1], at, farm.pairing_state]
			return "")
		if left != "":
			return left
		var saved: String = _with_farm(func(farm: GameStateScript) -> String:
			_set_error(farm, GameState.HYGROMETER_ID, 0.0)
			if _start(farm, row[0]) != "":
				return "Setup: %s must start." % row[0]
			_pass(farm, row[2], 40)
			farm.hygrometer.next_operator_scale = 0.0
			farm.calibrate(GameState.HYGROMETER_ID, HOST)
			_pass(farm, 5.0 - row[2], 40)
			if farm.pairing_state["slings"] != { row[0]: 6 }:
				return "%s calibrated on day %s must hatch: %s" % [row[0], row[2], farm.pairing_state]
			return "")
		if saved != "":
			return saved
	return ""


func test_the_window_is_the_band_less_the_uncertainty_on_each_side() -> String:
	var band: Array[float] = [75.0, 79.0]
	if not _near(Pairing.middle_of([72.0, 82.0] as Array[float], 0.4)[0], band[0]) or not _near(Pairing.middle_of([72.0, 82.0] as Array[float], 0.4)[1], band[1]):
		return "A 0.4 share of 72 to 82 is 75 to 79, got %s." % [Pairing.middle_of([72.0, 82.0] as Array[float], 0.4)]
	var open: Array[float] = Pairing.window(band, 0.82)
	if open.size() != 2 or not _near(open[0], 75.9) or not _near(open[1], 78.1):
		return "U = 0.82 leaves 75.9 to 78.1, rounded inward to the display's step. Got %s." % [open]
	var last: float = 4.0
	for u: float in [0.1, 0.5, 1.0, 1.9]:
		open = Pairing.window(band, u)
		if open.is_empty() or open[1] - open[0] >= last or open[0] < band[0] + u - 0.0001 or open[1] > band[1] - u + 0.0001:
			return "The window must shrink as U grows and never reach into the guard band: U %s, %s." % [u, open]
		last = open[1] - open[0]
	for u: float in [2.1, 50.0, NAN, INF, -1.0]:
		if not Pairing.window(band, u).is_empty():
			return "U = %s leaves no window." % u
	return ""


func test_the_middle_is_never_wider_than_the_band() -> String:
	for row: Array in [[0.15, 1.6, 67.2, 68.8], [0.5, 1.6, 66.0, 70.0], [0.15, 20.0, 64.0, 72.0], [3.0, 0.0, 64.0, 72.0]]:
		var band: Array[float] = Pairing.middle_of([64.0, 72.0] as Array[float], row[0], row[1])
		if not _near(band[0], row[2]) or not _near(band[1], row[3]):
			return "Share %s, at least %s: got %s." % [row[0], row[1], band]
	Unset.add()
	var unset: Array[float] = Pairing.band_for(Unset.ID, Pairing.HUMIDITY)
	Unset.remove()
	return "" if unset.is_empty() else "An unset species has no band."


# --- Starting ----------------------------------------------------------------------

## The Crystal Weaver is one a plain calibration can't do and a careful one can.
func test_the_window_closes_when_uncertainty_grows_and_opens_after_a_better_calibration() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		if not _start(farm, WEAVER).contains("window is left"):
			return "An unskilled calibration must leave no window: '%s'." % _start(farm, WEAVER)
		farm.hygrometer.next_operator_scale = 0.0  # a steady Hold the Reading
		farm.calibrate(GameState.HYGROMETER_ID, HOST)
		farm.hygrometer.cal_due_day = 60
		if _start(farm, WEAVER) != "":
			return "A better calibration must open the window: '%s'." % _start(farm, WEAVER)
		return "")


func test_the_reading_must_stand_in_the_window() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var temp: float = _middle(CURLY, Pairing.TEMPERATURE)
		var open: Array[float] = Pairing.window(Pairing.band_for(CURLY, Pairing.HUMIDITY), Pairing.uncertainty(farm, Pairing.HUMIDITY))
		for reading: float in [open[0] - 0.1, open[1] + 0.1, NAN, INF, -5.0]:
			if not farm.start_pairing(CURLY, temp, reading).contains("inside its window"):
				return "A reading of %s must be refused." % reading
		if not farm.start_pairing(CURLY, temp + 2.0, open[0]).contains("temperature inside its window"):
			return "The temperature must stand in its window too."
		if farm.pairing_state != Pairing.clean():
			return "A refusal changes nothing."
		if farm.start_pairing(CURLY, temp, open[0]) != "":
			return "The window's edge counts as inside."
		if not _start(farm, RIME).contains("One clutch at a time"):
			return "The tank holds one mother."
		return "")


func test_only_an_instrument_in_date_with_a_traceable_record_can_start_it() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		farm.hygrometer.cal_due_day = GameClock.get_day_index() - 1
		if not _start(farm).contains("hygrometer is overdue"):
			return "An overdue hygrometer: '%s'." % _start(farm)
		farm.hygrometer.cal_due_day = 60
		farm.get_sensor(GameState.THERMOMETER_ID).cal_due_day = 1
		if not _start(farm).contains("thermometer is overdue"):
			return "An overdue thermometer: '%s'." % _start(farm)
		farm.get_sensor(GameState.THERMOMETER_ID).cal_due_day = 60
		var record: Dictionary = farm.last_cal_records[GameState.HYGROMETER_ID]
		for change: Array in [["standard_uncertainty", null], ["traceable", false], ["suspect", true]]:
			var was: Variant = record[change[0]]
			record[change[0]] = change[1]
			if not _start(farm).contains("no traceable calibration"):
				return "A record with %s = %s gives no uncertainty to stand on: '%s'." % [change[0], change[1], _start(farm)]
			record[change[0]] = was
		farm.last_cal_records.erase(GameState.HYGROMETER_ID)
		if not _start(farm).contains("no traceable calibration"):
			return "No record at all must be refused."
		return "")


func test_a_tagged_instrument_starts_nothing_and_one_under_way_goes_on() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			if farm.set_tag_out(id, true) != "" or not _start(farm).contains("is tagged DO NOT USE"):
				return "With the %s tagged out nothing starts: '%s'." % [id, _start(farm)]
			farm.set_tag_out(id, false)
			_set_error(farm, id, 0.0)
		if _start(farm) != "" or farm.set_tag_out(GameState.HYGROMETER_ID, true) != "":
			return "Setup: she must start, and then the tag goes on."
		_pass(farm, 5.0, 5)
		return "" if farm.pairing_state["hatched"] == 1 else "A tag is no harm to a clutch under way: %s." % farm.pairing_state)


func test_the_temperature_counts_only_with_the_thermometer_in_service() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		farm.owned_standards.erase("field_meter_dc")
		if farm.start_pairing(CURLY, NAN, _middle(CURLY, Pairing.HUMIDITY)) != "" or farm.pairing_state["with_temp"]:
			return "Without the thermometer only the humidity is judged, as in the other tanks."
		# It comes into service, uncalibrated and far out, while she is in: not hers to pay for.
		farm.owned_standards["field_meter_dc"] = 1
		_set_error(farm, GameState.THERMOMETER_ID, 1.4)
		_set_error(farm, GameState.HYGROMETER_ID, 0.0)
		_pass(farm, 5.0, 5)
		return "" if farm.pairing_state["hatched"] == 1 else "She started without a thermometer and must be judged without it."
	)


func test_who_can_be_a_mother() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		if not farm.start_pairing("mexican_redknee", 25.0, 60.0).contains("doesn't keep"):
			return "The Redknee is a prop, not the farm's."
		if not farm.start_pairing("nobody", 25.0, 60.0).contains("doesn't keep"):
			return "An unknown id must be refused."
		farm.pairing_state["slings"] = { CURLY: int(Pairing.num("max_slings")) - 1 }
		if not _start(farm).contains("rack is full"):
			return "The rack holds only so many slings."
		return "")


# --- Holding it ----------------------------------------------------------------------

## Six hours with him, three days to the sac, two in it.
func test_the_steps_in_order() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_set_error(farm, GameState.HYGROMETER_ID, 0.0)
		_set_error(farm, GameState.THERMOMETER_ID, 0.0)
		if _start(farm) != "" or farm.pairing_state["stage"] != Pairing.COURTING or Pairing.progress_text(farm) != "Mating, 6 hours left":
			return "They court first: %s, '%s'." % [farm.pairing_state["stage"], Pairing.progress_text(farm)]
		var steps: Array = [[0.2, Pairing.COURTING, "Mating, 2 hours left", "on loan from another keeper"], [0.1, Pairing.GRAVID, "Laying in 2.7 days", "on his way home"],
			[2.6, Pairing.GRAVID, "Laying in 0.1 days", ""], [0.2, Pairing.SAC, "Hatching in 1.9 days", "has laid"], [0.8, Pairing.SAC, "Hatching in 1.1 days", ""],
			[0.2, Pairing.SAC, "Hatching in 0.9 days", "They have legs now"]]
		for step: Array in steps:
			_pass(farm, step[0])
			if farm.pairing_state["stage"] != step[1] or Pairing.progress_text(farm) != step[2] or (step[3] != "" and not _said(farm, step[3])):
				return "Expected %s: got %s, '%s', %s." % [step, farm.pairing_state["stage"], Pairing.progress_text(farm), farm.phone_log.slice(-2)]
		_pass(farm, 0.95)
		if farm.pairing_state["hatched"] != 1 or farm.pairing_state["stage"] != "" or farm.pairing_state["slings"] != { CURLY: 6 }:
			return "Slings at 5 days: %s." % farm.pairing_state
		if not _said(farm, "Hundreds of slings hatched. 6 are on your rack") or not _said(farm, "LIN: They hatched!"):
			return "The farm keeps six of hundreds, and Dr. Lin has a word."
		if farm.phone_log.filter(func(text: String) -> bool: return text.contains("They have legs now")).size() != 1:
			return "Each step is told once."
		return "")


## One sac, then food and rest: a real mother has about one a year.
func test_a_mother_rests_after_her_sac() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			_set_error(farm, id, 0.0)
		_start(farm)
		_pass(farm, 5.5)
		if not _near(farm.pairing_state["rest"].get(CURLY, 0.0), START_DAYS + 7.0) or not _start(farm).contains("resting for another 1.5 d"):
			return "She rests 2 days from the hatching: %s, '%s'." % [farm.pairing_state["rest"], _start(farm)]
		_pass(farm, 1.6)
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			_set_error(farm, id, 0.0)
		return "" if _start(farm) == "" else "Rested, she can go again: '%s'." % _start(farm))


## A molt would shed what the male left, so hers waits until the young are out.
func test_she_does_not_molt_until_her_sac_is_done() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			_set_error(farm, id, 0.0)
		_start(farm)
		farm._tick_molt(farm.molt_days() * 0.5)
		if farm.molt_progress != 0.0 or not farm.enclosures[RIME]["molt_progress"] > 0.0:
			return "The one in the tank must not molt, and the others must."
		if not farm.molt_text().contains("in the pairing tank"):
			return "Her own tank must say where she is: '%s'." % farm.molt_text()
		_pass(farm, 5.0, 5)
		_pass(farm, 2.1)
		farm._tick_molt(farm.molt_days() * 0.5)
		if not farm.molt_progress > 0.0:
			return "Home and rested, she molts again."
		# (Eight days on she is close to a molt of her own, and nobody pairs one of those.)
		farm.last_molts[COBALT] = GameClock.elapsed_days - 3.0
		_start(farm, COBALT)
		farm.enclosures[COBALT].merge({ "molt_progress": 0.0, "molt_stage": int(GameState.MoltStage.ACTIVE) }, true)
		farm._tick_molt(farm.molt_days() * 0.5)
		return "" if farm.enclosures[COBALT]["molt_progress"] == 0.0 and farm.enclosure_text(COBALT).contains("in the pairing tank") else "A caught one too: '%s'." % farm.enclosure_text(COBALT))


## The heart of it. The display never moves; the hygrometer does.
func test_a_drifted_hygrometer_loses_the_sac_while_the_display_reads_fine() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_set_error(farm, GameState.THERMOMETER_ID, 0.0)
		_set_error(farm, GameState.HYGROMETER_ID, 1.0)  # 1.0 + 0.3 a day passes the band's 2.1 after 3.67 days
		if _start(farm) != "":
			return "The error is hidden, so the start must be allowed: '%s'." % _start(farm)
		_pass(farm, 3.5)
		if farm.pairing_state["stage"] != Pairing.SAC:
			return "Still inside at 3.5 days: %s." % farm.pairing_state
		var before: Dictionary = farm.pairing_state.duplicate(true)
		for key: String in before:
			if before[key] is float and _near(before[key], 2.05, 0.2):
				return "The farm's shared state must not hold the true error: %s." % before
		_pass(farm, 0.5)
		if farm.pairing_state["stage"] != "" or farm.pairing_state["hatched"] != 0 or not farm.pairing_state["slings"].is_empty():
			return "Past the band the sac is lost: %s." % farm.pairing_state
		if not _said(farm, "The egg sac didn't make it, and she has cleared it away") or not _said(farm, "The hygrometer read 68.0 % the whole time") or not _said(farm, "Calibrate it to see its as-found error"):
			return "The loss must name the instrument and what it read: %s." % [farm.phone_log.slice(-3)]
		if farm.enclosures.size() != 7 or not farm.is_caught(COBALT):
			return "Nothing else is lost."
		if not _near(farm.pairing_state["rest"][CURLY], START_DAYS + 1.1 / 0.3 + 2.0, 0.001):
			return "She rests 2 days from the moment it was lost: %s." % farm.pairing_state["rest"]
		if not _start(farm).contains("resting") or _start(farm, RIME).contains("resting"):
			return "Only the mother rests."
		return "")


## True = reading less error: a hygrometer that reads high leaves the air dry.
func test_the_next_calibration_says_what_the_as_found_error_was() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_set_error(farm, GameState.THERMOMETER_ID, 0.0)
		_set_error(farm, GameState.HYGROMETER_ID, 1.9)
		_start(farm)
		_pass(farm, 1.0)
		if not _said(farm, "She never laid."):
			return "Before the sac there is none to lose: %s." % [farm.phone_log.slice(-2)]
		farm.calibrate(GameState.THERMOMETER_ID, HOST)
		if farm.pairing_state["suspect"].is_empty() or _said(farm, "as-found error was"):
			return "The thermometer has nothing to do with it."
		farm.get_sensor("humidity_generator").error = 0.0
		farm.calibrate(GameState.HYGROMETER_ID, HOST)
		if not _said(farm, "The hygrometer's as-found error was +2.20 percentage points (U = 0.82, k = 2). It drifts about 0.30 a day, so it was nearer +2.10 percentage points when she gave up, 0.3 days ago. While it read 68.0 %, the air got to about 65.9 %. Her eggs needed (65.9 to 70.1) %."):
			return "The as-found error explains it: %s." % [farm.phone_log.slice(-3)]
		if _said(farm, "doesn't explain it") or not farm.pairing_state["suspect"].is_empty():
			return "It is explained, once."
		var lines: int = farm.phone_count
		farm.calibrate(GameState.HYGROMETER_ID, HOST)
		return "" if not farm.phone_log.slice(-(farm.phone_count - lines)).any(func(t: String) -> bool: return t.contains("PAIRING TANK")) or farm.phone_count == lines \
			else "The next calibration has no more to say.")


## Drift goes on after the loss, and none of that was in the tank with them.
func test_a_late_calibration_takes_off_the_drift_since_the_loss() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_set_error(farm, GameState.THERMOMETER_ID, 0.0)
		_set_error(farm, GameState.HYGROMETER_ID, 1.9)
		_start(farm)
		_pass(farm, 1.0)
		_pass(farm, 9.0)
		farm.get_sensor("humidity_generator").error = 0.0
		farm.calibrate(GameState.HYGROMETER_ID, HOST)
		if not _said(farm, "as-found error was +4.90 percentage points") or not _said(farm, "nearer +2.10 percentage points when she gave up, 9.3 days ago"):
			return "The error then, not the error now: %s." % [farm.phone_log.slice(-3)]
		if not _said(farm, "the air got to about 65.9 %") or _said(farm, "doesn't explain it"):
			return "She gave up when the air reached the edge: %s." % [farm.phone_log.slice(-3)]
		return "")


## A standard that is itself off hides that much of the error.
func test_an_as_found_that_does_not_explain_it_points_at_the_standard() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_set_error(farm, GameState.THERMOMETER_ID, 0.0)
		_set_error(farm, GameState.HYGROMETER_ID, 1.9)
		_start(farm)
		_pass(farm, 1.0)
		farm.get_sensor("humidity_generator").error = 1.5
		farm.calibrate(GameState.HYGROMETER_ID, HOST)
		if not _said(farm, "as-found error was +0.70 percentage points") or not _said(farm, "That alone doesn't explain it."):
			return "2.2 found against a standard 1.5 off is 0.7, inside the band by more than U: %s." % [farm.phone_log.slice(-3)]
		return "")


## Which way it drifts matters off-centre: the same error, at either edge of the window.
func test_a_hygrometer_that_reads_high_leaves_the_air_dry() -> String:
	for at_top: bool in [true, false]:
		var problem: String = _with_farm(func(farm: GameStateScript) -> String:
			_set_error(farm, GameState.THERMOMETER_ID, 0.0)
			_set_error(farm, GameState.HYGROMETER_ID, 1.4)
			var open: Array[float] = Pairing.window(Pairing.band_for(CURLY, Pairing.HUMIDITY), Pairing.uncertainty(farm, Pairing.HUMIDITY))
			if farm.start_pairing(CURLY, _middle(CURLY, Pairing.TEMPERATURE), open[1 if at_top else 0]) != "":
				return "Setup: both edges must start."
			_pass(farm, 5.0, 3)
			if (farm.pairing_state["hatched"] == 1) != at_top:
				return "Reading 1.4 high: set at the top the air is still inside, at the bottom it is too dry. At the %s: %s." % ["top" if at_top else "bottom", farm.pairing_state]
			return "")
		if problem != "":
			return problem
	return ""


func test_a_calibration_halfway_saves_it() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_set_error(farm, GameState.THERMOMETER_ID, 0.0)
		_set_error(farm, GameState.HYGROMETER_ID, 1.0)
		_start(farm)
		_pass(farm, 2.5)
		farm.calibrate(GameState.HYGROMETER_ID, HOST)
		_pass(farm, 2.5)
		return "" if farm.pairing_state["hatched"] == 1 else "A recalibration on the way must carry it through: %s." % farm.pairing_state)


func test_the_temperature_can_lose_it_too_and_is_named() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_set_error(farm, GameState.HYGROMETER_ID, 0.0)
		_set_error(farm, GameState.THERMOMETER_ID, -0.19, -1.0)
		farm.start_pairing(CURLY, 26.8, 68.0)  # the window's top: the air is 0.01 °C from too warm
		_pass(farm, 1.0)
		if farm.pairing_state["stage"] != "" or not _said(farm, "The thermometer read 26.8 °C the whole time"):
			return "The thermometer went out first: %s." % [farm.phone_log.slice(-2)]
		return "")


func test_one_long_jump_ends_as_many_short_ones() -> String:
	for start_error: float in [0.0, 0.7, 1.0, 1.6, 1.95, 2.05]:
		var ends: Array = []
		for steps: int in [1, 7, 700]:
			var problem: String = _with_farm(func(farm: GameStateScript) -> String:
				_set_error(farm, GameState.THERMOMETER_ID, 0.0)
				_set_error(farm, GameState.HYGROMETER_ID, start_error)
				if _start(farm) != "":
					return "Setup: must start."
				_pass(farm, 5.5, steps)
				ends.append(farm.pairing_state.duplicate(true))
				ends[-1]["said"] = Array(farm.phone_log).filter(func(t: String) -> bool: return t.begins_with("PAIRING TANK"))
				return "")
			if problem != "":
				return problem
		for end: Dictionary in ends:
			for key: String in end:
				if key != "rest" and end[key] != ends[0][key]:
					return "Start error %s: '%s' differs by the step: %s and %s." % [start_error, key, end[key], ends[0][key]]
			if end["rest"].size() != ends[0]["rest"].size():
				return "Start error %s: rest differs." % start_error
			for id: String in end["rest"]:
				if not _near(end["rest"][id], ends[0]["rest"][id], 0.000001):
					return "Start error %s: the rest must end at the same moment." % start_error
	return ""


## Through the clock itself, which splits a jump at each morning.
func test_a_skip_through_the_clock_hatches_too() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_set_error(farm, GameState.THERMOMETER_ID, 0.0)
		_set_error(farm, GameState.HYGROMETER_ID, 0.0)
		_start(farm)
		var step: Callable = farm._on_time_advanced
		var others: Array = GameClock.time_advanced.get_connections() + GameClock.day_started.get_connections() + GameClock.night_passing.get_connections()
		for link: Dictionary in others:
			(link["signal"] as Signal).disconnect(link["callable"])
		GameClock.time_advanced.connect(step)
		GameClock.advance(5.0)
		GameClock.time_advanced.disconnect(step)
		for link: Dictionary in others:
			(link["signal"] as Signal).connect(link["callable"], link["flags"])
		return "" if farm.pairing_state["hatched"] == 1 else "Five days in one jump: %s." % farm.pairing_state)


# --- Slings --------------------------------------------------------------------------

func test_kestrel_alone_buys_the_slings() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		farm.pairing_state["slings"] = { CURLY: 6, OLD_CROSS: 6 }
		var credits: int = farm.credits
		if farm.kestrel_present() or not farm.sell_slings().contains("flare nights") or farm.credits != credits:
			return "No flare, no Kestrel, no sale."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(int(DataManager.get_number(&"sensor_drift_config", "flares/first_day", 0.0)),
			DataManager.get_number(&"sensor_drift_config", "flares/start_hour", 0.0) + 1.0)
		var pay: int = Pairing.slings_credits(farm)
		if pay != 6 * 12 + 6 * 24 or farm.sell_slings() != "" or farm.credits != credits + pay or not farm.pairing_state["slings"].is_empty():
			return "She pays 12 CR each, and an old save's crosses at both parents' price, once: %d, %s." % [pay, farm.pairing_state["slings"]]
		if farm.sell_slings() == "" or farm.credits != credits + pay:
			return "There is nothing left to sell."
		farm.pairing_state["slings"] = { CURLY: 6 }
		var commands: Node = CommandsScript.new()
		commands.state = farm
		farm.player_places[GUEST] = [ZonePresence.FARM, 0]
		var outside: Variant = commands.execute(GUEST, &"sell_slings", [])
		farm.player_places[GUEST] = [ZonePresence.DOME, 0]
		var inside: Variant = commands.execute(GUEST, &"sell_slings", [])
		commands.free()
		if not str(outside).contains("dome airlock") or inside != "" or farm.credits != credits + pay + 72:
			return "A guest sells for the farm, but only at the dome door: '%s', '%s'." % [outside, inside]
		return "")


## The least her own tank gives up is one spool a day, for a player who looks in once a day.
func test_slings_never_beat_the_mothers_spools() -> String:
	if Pairing.num("spool_worth_credits") <= 0.0 or GameState.molt_days() > 1.0:
		return "A tank must spin at least a spool a day for this to hold."
	var pay: float = Pairing.num("clutch") * Pairing.sling_credits(CURLY)
	var worth: float = Pairing.num("hatch_days") * Pairing.num("spool_worth_credits")
	if not GameState.NO_DOME_TANK.is_empty():
		return "One that spins nothing in the dome would cost nothing, so Kestrel's money would be free."
	return "" if pay > 0.0 and pay < worth else "A clutch pays %s CR for %s CR of spools not spun." % [pay, worth]


# --- Saves and co-op ------------------------------------------------------------------

func test_a_save_with_a_sac_goes_on_and_an_old_save_has_an_empty_tank() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			_set_error(farm, id, 0.0)
		var old: Dictionary = farm.farm_to_dict()
		old.erase("pairing_state")
		_start(farm)
		_pass(farm, 3.5)
		farm.pairing_state["slings"] = { RIME: 6 }
		farm.pairing_state["rest"] = { RIME: GameClock.elapsed_days + 1.0 }
		farm.pairing_state["suspect"] = { "quantity": Pairing.HUMIDITY, "display": 70.0, "low": 65.0, "high": 75.0, "at": START_DAYS }
		var now: float = GameClock.elapsed_days
		var other: GameStateScript = _farm()
		var problem: String = other.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		if problem == "" and other.pairing_state != farm.pairing_state:
			problem = "The tank must come back as it was: %s." % other.pairing_state
		if problem == "":
			_pass(other, 2.0)
			if other.pairing_state["hatched"] != 1:
				problem = "The loaded sac must hatch: %s." % other.pairing_state
		GameClock.elapsed_days = now
		if problem == "":
			problem = other.farm_from_dict(old)
			if problem == "" and other.pairing_state != Pairing.clean():
				problem = "An old save has an empty tank."
		other.free()
		return problem)


func test_a_bad_save_is_refused() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_start(farm)
		var save: Dictionary = farm.farm_to_dict()
		if farm.farm_dict_problem(save) != "":
			return "Setup: the save must be good."
		for change: Array in [["stage", "hatching"], ["stage", ""], ["stage", 2], ["parents", []], ["parents", [CURLY, CURLY]], ["parents", [CURLY, COBALT, RIME]], ["parents", [CURLY, "mexican_redknee"]],
				["started", -1.0], ["started", 3], ["set_humidity_pct", "77"], ["with_temp", 1], ["hatched", -1], ["rest", []],
				["rest", { "nobody": 3.0 }], ["rest", { CURLY: "3" }], ["slings", { "nobody": 6 }], ["slings", { "curlyhair+curlyhair": 6 }], ["slings", { "cobalt_sentinel+curlyhair+terracotta_knee": 6 }], ["slings", { "": 6 }], ["slings", { "curlyhair+cobalt_sentinel": 6 }],
				["slings", { "cobalt_sentinel+curlyhair": 0 }], ["slings", { "cobalt_sentinel+curlyhair": 100000 }], ["suspect", { "quantity": "pressure", "display": 1.0, "low": 0.0, "high": 2.0 }],
				["suspect", { "quantity": "humidity" }], ["extra", 1]]:
			var bad: Dictionary = save.duplicate(true)
			bad["pairing_state"][change[0]] = change[1]
			if farm.farm_dict_problem(bad) == "":
				return "A save with %s = %s must be refused." % change
		var short: Dictionary = save.duplicate(true)
		short["pairing_state"].erase("rest")
		return "" if farm.farm_dict_problem(short) != "" else "A missing field must be refused.")


## Two species could share the tank before. Theirs loads: they go home, and the slings are on the rack.
func test_an_old_saves_cross_goes_home_with_its_slings() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var save: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = _farm()
		var problem: String = ""
		for case: Array in [[Pairing.COURTING, {}, { OLD_CROSS: 6 }], [Pairing.SAC, { OLD_CROSS: 6 }, { OLD_CROSS: 12 }], [Pairing.SAC, { OLD_CROSS: 26 }, { OLD_CROSS: 30 }], [Pairing.SAC, { OLD_CROSS: 30 }, { OLD_CROSS: 30 }]]:
			save["pairing_state"].merge({ "stage": case[0], "parents": [CURLY, COBALT], "started": START_DAYS - 1.0, "slings": case[1] }, true)
			problem = other.farm_from_dict(save.duplicate(true))
			if problem == "" and (other.pairing_state["stage"] != "" or other.pairing_state["parents"] != [] or other.pairing_state["slings"] != case[2]):
				problem = "%s: got %s." % [case, other.pairing_state]
			if problem == "":
				problem = other.farm_dict_problem(other.farm_to_dict())
			if problem != "":
				break
		if problem == "" and Pairing.sling_credits(OLD_CROSS) != 24:
			problem = "Theirs sell at both parents' price."
		other.free()
		return problem)


## A guest asks, the host decides, and a third player sees it.
func test_a_guest_starts_it_the_host_decides_and_a_third_player_sees_it() -> String:
	return await _with_farm_async(func(host: GameStateScript) -> String:
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			_set_error(host, id, 0.0)
		var server: Node = CommandsScript.new()
		server.state = host
		var guest: GameStateScript = _farm()
		guest.local_player_id = GUEST
		var third: GameStateScript = _farm()
		third.local_player_id = THIRD
		var client: Node = CommandsScript.new()
		client.state = guest
		client.guest = true
		client.remote = func(action: StringName, arguments: Array) -> Variant:
			FarmCommands.guest = false
			var answer: Variant = server.execute(GUEST, action, arguments)
			FarmCommands.guest = true
			return answer
		FarmCommands.guest = true
		var problem: String = ""
		for copy: GameStateScript in [guest, third]:
			problem += FarmSync.join(FarmSync.capture(host), copy)
		var ask: Array = [CURLY, _middle(CURLY, Pairing.TEMPERATURE), _middle(CURLY, Pairing.HUMIDITY)]
		host.player_places[GUEST] = [ZonePresence.FARM, 0]
		if problem == "" and not str(await client.request(&"start_pairing", ask)).contains("in the dome"):
			problem = "A guest on the farm can't reach the tank."
		host.player_places[GUEST] = [ZonePresence.DOME, 0]
		if problem == "" and not str(await client.request(&"start_pairing", [CURLY, ask[1], 60.0])).contains("inside its window"):
			problem = "The host must judge the guest's set point."
		if problem == "" and (guest.start_pairing(ask[0], ask[1], ask[2]) == "" or guest.sell_slings() == ""):
			problem = "A guest's own copy decides nothing."
		if problem == "" and (await client.request(&"start_pairing", ask) != "" or host.pairing_state["stage"] != Pairing.COURTING):
			problem = "The guest's pairing must start on the host: %s." % host.pairing_state
		if problem == "" and guest.pairing_state["stage"] != "":
			problem = "The guest's copy waits for the host's word."
		var seen: Array[String] = []
		third.pairing_changed.connect(func() -> void: seen.append(third.pairing_state["stage"]))
		for step: Array in [[0.0, Pairing.COURTING], [2.5, Pairing.GRAVID], [0.6, Pairing.SAC], [2.0, ""]]:
			FarmCommands.guest = false
			if step[0] > 0.0:
				_pass(host, step[0])
			FarmCommands.guest = true
			for copy: GameStateScript in [guest, third]:
				if problem == "":
					problem = FarmSync.update(FarmSync.capture(host), copy)
				if problem == "" and (copy.pairing_state != host.pairing_state or copy.pairing_state["stage"] != step[1]):
					problem = "Everyone sees the host's tank: %s." % copy.pairing_state
		if problem == "" and seen != [Pairing.COURTING, Pairing.GRAVID, Pairing.SAC, ""]:
			problem = "The third player's screen must be told each time: %s." % [seen]
		if problem == "" and Pairing.sling_count(third) != 6:
			problem = "The slings are everyone's."
		FarmCommands.guest = false
		for node: Node in [client, server, guest, third]:
			node.free()
		return problem)


func _with_farm_async(body: Callable) -> String:
	# _with_farm frees the farm on return, so the coroutine must end inside it: these never wait a frame.
	var box: Array = ["The coroutine did not finish."]
	var problem: String = _with_farm(func(farm: GameStateScript) -> String:
		_into(box, body, farm)
		return "")
	return problem if problem != "" else str(box[0])


func _into(box: Array, body: Callable, farm: GameStateScript) -> void:
	box[0] = await body.call(farm)
