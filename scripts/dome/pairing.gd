class_name Pairing
extends RefCounted
## The dome's pairing tank: two tarantulas have young if the climate they share is held.
##
## Guard banding, applied to a tank. The pair needs a BAND: the middle of the overlap of both
## parents' own bands. The panel only knows what the climate instrument reads, so the set point
## must stand inside the WINDOW: that band less the expanded uncertainty U (k = 2) on each side,
## with U from the instrument's last calibration record. The tank then holds the READING at the
## set point. The air is the reading less the instrument's error, as in the catch cup
## (GameState.catch_sentinel), so an instrument that drifts takes the air with it while the display
## stays put. The true air decides, and it is never shown: a lost pairing names the instrument, and
## that instrument's next calibration says what its as-found error was.
##
## The rule is pure functions. `farm` is a GameState; only the host's changes. Numbers are in
## data/pairing.json, and they and every line here are [PLACEHOLDER].

const TABLE: StringName = &"pairing"
const COURTING: String = "courting"
const SAC: String = "sac"
const HUMIDITY: String = "humidity"
const TEMPERATURE: String = "temperature"
## Each quantity's species fields, share of the overlap, instrument and place in pairing_state.
const QUANTITIES: Dictionary = {
	HUMIDITY: { "ideal": "ideal_humidity_pct", "tolerance": "humidity_tolerance_pct", "share": "humidity_share",
		"instrument": "hygrometer", "set": "set_humidity_pct", "name": "relative humidity", "unit": "%" },
	TEMPERATURE: { "ideal": "ideal_temp_c", "tolerance": "temp_tolerance_c", "share": "temp_share",
		"instrument": "terrarium_thermometer", "set": "set_temp_c", "name": "temperature", "unit": "°C" },
}
## A set point moves in steps of one display digit.
const STEP: float = 0.1
const EPS: float = 0.000001
const KEYS: Array[String] = ["stage", "parents", "set_humidity_pct", "set_temp_c", "with_temp", "started", "rest",
	"slings", "hatched", "suspect"]
const SUSPECT_KEYS: Array[String] = ["quantity", "display", "low", "high", "at"]


## An empty tank, with nobody resting and no slings.
static func clean() -> Dictionary:
	return { "stage": "", "parents": [], "set_humidity_pct": 0.0, "set_temp_c": 0.0, "with_temp": false,
		"started": 0.0, "rest": {}, "slings": {}, "hatched": 0, "suspect": {} }


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, key, 0.0)


# --- The rule --------------------------------------------------------------------

## A species' own band [low, high], or [] where the data leaves it unset.
static func species_band(species_id: String, quantity: String) -> Array[float]:
	var row: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, StringName(species_id))
	var ideal: Variant = row.get(QUANTITIES[quantity]["ideal"])
	var tolerance: Variant = row.get(QUANTITIES[quantity]["tolerance"])
	if not (ideal is float or ideal is int) or not (tolerance is float or tolerance is int):
		return []
	return [float(ideal) - float(tolerance), float(ideal) + float(tolerance)]


## What two bands share, or [] when they share nothing.
static func overlap(first: Array[float], second: Array[float]) -> Array[float]:
	if first.is_empty() or second.is_empty():
		return []
	var low: float = maxf(first[0], second[0])
	var high: float = minf(first[1], second[1])
	if high - low <= EPS:
		return []
	return [low, high]


## The part of the overlap a pair needs: its middle, `share` of its width.
static func pair_band(shared: Array[float], share: float) -> Array[float]:
	if shared.is_empty():
		return []
	var middle: float = (shared[0] + shared[1]) / 2.0
	var half: float = (shared[1] - shared[0]) / 2.0 * clampf(share, 0.0, 1.0)
	return [middle - half, middle + half]


## Where the reading may stand: the band less `u` on each side, rounded inward to whole steps of the
## display so every value shown is one that counts. [] when no step is left.
static func window(band: Array[float], u: float) -> Array[float]:
	if band.is_empty() or not is_finite(u) or u < 0.0:
		return []
	var low: float = ceilf((band[0] + u) / STEP - EPS) * STEP
	var high: float = floorf((band[1] - u) / STEP + EPS) * STEP
	if high - low <= -EPS:
		return []
	return [low, high]


static func holds(range_in: Array[float], value: float) -> bool:
	return not range_in.is_empty() and value >= range_in[0] - EPS and value <= range_in[1] + EPS


## The young's own band, { ideal, tolerance }: midway between the parents, and narrower than the
## narrower of them. {} where a parent's is unset.
static func offspring_band(first: String, second: String, quantity: String) -> Dictionary:
	var a: Array[float] = species_band(first, quantity)
	var b: Array[float] = species_band(second, quantity)
	if a.is_empty() or b.is_empty():
		return {}
	return { "ideal": (a[0] + a[1] + b[0] + b[1]) / 4.0,
		"tolerance": minf(a[1] - a[0], b[1] - b[0]) / 2.0 * num("offspring_band_share") }


## Days into a step until the air leaves `band`, or INF. The reading stands at `set_point`; the
## instrument's error goes from `before` to `after` at `rate` a day (DriftingSensor.advance_days).
static func leaves_after(band: Array[float], set_point: float, before: float, after: float, rate: float, days: float) -> float:
	if not holds(band, set_point - before):
		return 0.0
	if holds(band, set_point - after):
		return INF
	var at_edge: float = set_point - (band[0] if set_point - after < band[0] else band[1])
	if rate <= 0.0:
		return 0.0
	return clampf(absf(at_edge - before) / rate, 0.0, days)


## One name for a pair, whichever way round.
static func pair_key(first: String, second: String) -> String:
	return "%s+%s" % ([first, second] if first < second else [second, first])


# --- What the farm has -------------------------------------------------------------

## Who may pair: the dome's first tarantula and every one the farm has caught.
static func parents(farm: Node) -> Array[String]:
	var ids: Array[String] = [String(farm.dome_species_id)]
	for id: Variant in farm.enclosures:
		if not str(id) in ids:
			ids.append(str(id))
	return ids


## True for a tarantula with a tank of its own in the dome, where it spins silk.
static func spins(species_id: String) -> bool:
	return not StringName(species_id) in GameState.NO_DOME_TANK


## The quantities a pairing is judged on. The temperature counts once the thermometer is in service,
## as it does for the other tanks (GameState.enclosure_pause_reason).
static func judged(farm: Node) -> Array[String]:
	var out: Array[String] = [HUMIDITY]
	if farm.is_in_service(GameState.THERMOMETER_ID):
		out.append(TEMPERATURE)
	return out


## The band a pair needs in one quantity, or [].
static func band_for(first: String, second: String, quantity: String) -> Array[float]:
	return pair_band(overlap(species_band(first, quantity), species_band(second, quantity)), num(QUANTITIES[quantity]["share"]))


## Expanded uncertainty (k = 2) of the quantity's instrument from its last calibration record, or NAN
## when there is none to stand on. (The record's "standard_uncertainty" is already expanded.)
static func uncertainty(farm: Node, quantity: String) -> float:
	var record: Dictionary = farm.last_cal_records.get(QUANTITIES[quantity]["instrument"], {})
	var u: Variant = record.get("standard_uncertainty")
	if not (u is float or u is int) or not record.get("traceable", false) or record.get("suspect", false):
		return NAN
	return float(u)


## Why this quantity's instrument can't set a pairing's climate, or "".
static func instrument_problem(farm: Node, quantity: String) -> String:
	var id: String = QUANTITIES[quantity]["instrument"]
	var label: String = instrument_label(id)
	var tagged: String = TagOut.refusal(farm, id)
	if tagged != "":
		return tagged
	if (farm.get_sensor(id) as DriftingSensor).is_overdue(GameClock.get_day_index()):
		return "The %s is overdue for calibration. Calibrate it at the bench first." % label
	if is_nan(uncertainty(farm, quantity)):
		return "The %s has no traceable calibration on file, so its uncertainty is unknown. Calibrate it at the bench first." % label
	return ""


static func instrument_label(id: String) -> String:
	return "hygrometer" if id == GameState.HYGROMETER_ID else "thermometer"


## Why these two can't pair whatever the climate, or "".
static func pair_problem(farm: Node, first: String, second: String) -> String:
	if first == second:
		return "Pick two different tarantulas."
	for id: String in [first, second]:
		if not id in parents(farm):
			return "The farm doesn't keep that tarantula."
	for id: String in [first, second]:
		var left: float = rest_left(farm, id)
		if left > 0.0:
			return "The %s is resting for another %s d." % [Substrates.species_name(id), SP811.number(ceilf(left * 10.0) / 10.0, 1)]
	if not spins(first) and not spins(second):
		return "Neither of them spins silk here, and Kestrel only takes slings from a silk line."
	for quantity: String in [HUMIDITY, TEMPERATURE]:
		for id: String in [first, second]:
			if species_band(id, quantity).is_empty():
				return "Nobody knows the right %s for the %s yet." % [QUANTITIES[quantity]["name"], Substrates.species_name(id)]
		if band_for(first, second, quantity).is_empty():
			return "The %s and the %s share no %s, so no tank suits them both." % [
				Substrates.species_name(first), Substrates.species_name(second), QUANTITIES[quantity]["name"]]
	return ""


## Why a pairing can't start at these readings, or "".
static func start_problem(farm: Node, first: String, second: String, temp_c: float, humidity_pct: float) -> String:
	var state: Dictionary = farm.pairing_state
	if state["stage"] != "":
		return "One pairing at a time: the %s and the %s have the tank." % names(state["parents"])
	var problem: String = pair_problem(farm, first, second)
	if problem != "":
		return problem
	if sling_count(farm) + int(num("clutch")) > int(num("max_slings")):
		return "The sling rack is full. Kestrel buys slings on solar flare nights."
	for quantity: String in judged(farm):
		problem = instrument_problem(farm, quantity)
		if problem != "":
			return problem
		var open: Array[float] = window(band_for(first, second, quantity), uncertainty(farm, quantity))
		if open.is_empty():
			return "No %s window is left: the %s's uncertainty takes all of it. A better calibration opens one." % [
				QUANTITIES[quantity]["name"], instrument_label(QUANTITIES[quantity]["instrument"])]
		var set_point: float = humidity_pct if quantity == HUMIDITY else temp_c
		if not is_finite(set_point) or not holds(open, set_point):
			return "Set the %s inside its window, %s." % [QUANTITIES[quantity]["name"], range_text(open, quantity)]
	return ""


static func start(farm: Node, first: String, second: String, temp_c: float, humidity_pct: float) -> String:
	var problem: String = start_problem(farm, first, second, temp_c, humidity_pct)
	if problem != "":
		return problem
	var state: Dictionary = farm.pairing_state
	state["stage"] = COURTING
	state["parents"] = [first, second]
	state["with_temp"] = TEMPERATURE in judged(farm)
	state["set_humidity_pct"] = humidity_pct
	state["set_temp_c"] = temp_c if state["with_temp"] else 0.0
	state["started"] = GameClock.elapsed_days
	farm.post_phone("PAIRING TANK: The %s and the %s are in. Hold the climate for %s d and there should be an egg sac." % [
		Substrates.species_name(first), Substrates.species_name(second), _days(num("sac_days"))])
	farm.pairing_changed.emit()
	return ""


## The instruments' errors before a stretch of drift, for tick().
static func errors(farm: Node) -> Dictionary:
	var out: Dictionary = {}
	for quantity: String in QUANTITIES:
		var sensor: DriftingSensor = farm.get_sensor(QUANTITIES[quantity]["instrument"])
		out[quantity] = sensor.error if sensor != null else 0.0
	return out


## Host: the last `days` went by, in which the instruments drifted from `before`. Works out when in
## that stretch each thing happened, so one long jump and many short ones end the same.
static func tick(farm: Node, days: float, before: Dictionary) -> void:
	var state: Dictionary = farm.pairing_state
	var now: float = GameClock.elapsed_days
	var changed: bool = _drop_rested(state, now)
	if state["stage"] != "":
		var lost_at: float = INF
		var culprit: String = ""
		for quantity: String in _running(state):
			var sensor: DriftingSensor = farm.get_sensor(QUANTITIES[quantity]["instrument"])
			var at: float = now - days + leaves_after(running_band(state, quantity), state[QUANTITIES[quantity]["set"]],
				before[quantity], sensor.error, sensor.daily_drift_rate, days)
			if at < lost_at:
				lost_at = at
				culprit = quantity
		var sac_at: float = float(state["started"]) + num("sac_days")
		var hatch_at: float = sac_at + num("hatch_days")
		if state["stage"] == COURTING and sac_at <= now + EPS and sac_at <= lost_at:
			state["stage"] = SAC
			changed = true
			farm.post_phone("PAIRING TANK: An egg sac, round as a button. Hold the climate for %s d more." % _days(num("hatch_days")))
		if hatch_at <= now + EPS and hatch_at <= lost_at:
			_hatch(farm)
			changed = true
		elif lost_at <= now:
			_lose(farm, culprit, lost_at)
			_drop_rested(state, now)
			changed = true
	if changed:
		farm.pairing_changed.emit()


static func _hatch(farm: Node) -> void:
	var state: Dictionary = farm.pairing_state
	var key: String = pair_key(state["parents"][0], state["parents"][1])
	var clutch: int = int(num("clutch"))
	state["slings"][key] = int(state["slings"].get(key, 0)) + clutch
	state["hatched"] = int(state["hatched"]) + 1
	farm.post_phone("PAIRING TANK: %s slings hatched. The %s and the %s are back in their own tanks." % (
		[SP811.integer(clutch)] + names(state["parents"])))
	farm.post_phone("LIN: " + line("lin/pairing/hatched"))
	state["stage"] = ""
	state["parents"] = []


## The sac (or the courting) ends; the parents only need a rest. Says what the display read and which
## instrument to look at, and nothing the player could not know.
static func _lose(farm: Node, quantity: String, at: float) -> void:
	var state: Dictionary = farm.pairing_state
	var band: Array[float] = running_band(state, quantity)
	var display: float = state[QUANTITIES[quantity]["set"]]
	var label: String = instrument_label(QUANTITIES[quantity]["instrument"])
	var what: String = "The egg sac didn't make it." if state["stage"] == SAC else "They never settled."
	farm.post_phone("PAIRING TANK: %s The %s and the %s are fine, and want %s d of rest. The %s read %s the whole time. Calibrate it to see its as-found error." % (
		[what] + names(state["parents"]) + [_days(num("rest_days")), label, value_text(display, quantity)]))
	for id: String in state["parents"]:
		state["rest"][id] = at + num("rest_days")
	state["suspect"] = { "quantity": quantity, "display": display, "low": band[0], "high": band[1], "at": snappedf(at, 0.001) }
	state["stage"] = ""
	state["parents"] = []


static func _drop_rested(state: Dictionary, now: float) -> bool:
	var rested: Array = (state["rest"] as Dictionary).keys().filter(func(id: Variant) -> bool: return float(state["rest"][id]) <= now)
	for id: Variant in rested:
		state["rest"].erase(id)
	return not rested.is_empty()


## Host: after a calibration. The first one of the instrument a lost pairing named explains it: the
## as-found error, less the drift since the loss, and so what the air was when the pair gave up.
## An air inside the band by more than U is not explained by that error.
static func after_calibration(farm: Node, record: Dictionary) -> void:
	var suspect: Dictionary = farm.pairing_state["suspect"]
	if suspect.is_empty() or record.get("instrument_id") != QUANTITIES[suspect["quantity"]]["instrument"] or str(record.get("standard_id", "")) == "":
		return
	var quantity: String = suspect["quantity"]
	var sensor: DriftingSensor = farm.get_sensor(record["instrument_id"])
	var band: Array[float] = [suspect["low"], suspect["high"]]
	var as_found: float = record["as_found"]
	var u: float = float(record["standard_uncertainty"])
	var since: float = maxf(0.0, GameClock.elapsed_days - float(suspect["at"]))
	var then: float = as_found - signf(as_found) * minf(sensor.daily_drift_rate * since, absf(as_found))
	var air: float = float(suspect["display"]) - then
	var text: String = "PAIRING TANK: The %s's as-found error was %s (U = %s, k = 2)." % [
		instrument_label(record["instrument_id"]), sensor.format_value(as_found), SP811.number(u, 2)]
	if since >= 0.05:
		text += " It drifts about %s a day, so it was nearer %s when the pair gave up, %s d ago." % [
			SP811.number(sensor.daily_drift_rate, 2), sensor.format_value(then), SP811.number(since, 1)]
	text += " While it read %s, the air got to about %s. The pair needed %s." % [
		value_text(suspect["display"], quantity), value_text(air, quantity), range_text(band, quantity)]
	if air > band[0] + u and air < band[1] - u:
		# The as-found error is only as good as the standard it was found with.
		text += " That alone doesn't explain it. When was the %s last certified?" % farm.instrument_name(str(record["standard_id"]))
	farm.pairing_state["suspect"] = {}
	farm.post_phone(text)
	farm.pairing_changed.emit()


# --- Slings ------------------------------------------------------------------------

static func sling_count(farm: Node) -> int:
	var total: int = 0
	for key: Variant in farm.pairing_state["slings"]:
		total += int(farm.pairing_state["slings"][key])
	return total


## What Kestrel pays for one sling of a pair: so much for each parent whose silk line it carries.
static func sling_credits(key: String) -> int:
	var spinning: int = 0
	for id: String in key.split("+"):
		spinning += int(spins(id))
	return spinning * int(num("sling_credits_per_spinning_parent"))


static func slings_credits(farm: Node) -> int:
	var total: int = 0
	for key: Variant in farm.pairing_state["slings"]:
		total += int(farm.pairing_state["slings"][key]) * sling_credits(str(key))
	return total


static func sell_problem(farm: Node) -> String:
	if not farm.kestrel_present():
		return "Kestrel only comes on solar flare nights."
	return "" if sling_count(farm) > 0 else "There are no slings to sell."


static func sell(farm: Node) -> String:
	var problem: String = sell_problem(farm)
	if problem != "":
		return problem
	var pay: int = slings_credits(farm)
	farm.pairing_state["slings"] = {}
	farm.add_credits(pay)
	farm.post_phone("KESTREL: " + line("kestrel/pairing/bought"))
	farm.pairing_changed.emit()
	return ""


# --- What it says --------------------------------------------------------------------

## True while a tarantula is in the pairing tank, or resting after it: it spins no silk.
static func is_busy(farm: Node, species_id: String) -> bool:
	return busy_reason(farm, species_id) != ""


static func busy_reason(farm: Node, species_id: String) -> String:
	if in_tank(farm, species_id):
		return "in the pairing tank"
	return "resting after the pairing tank" if rest_left(farm, species_id) > 0.0 else ""


static func in_tank(farm: Node, species_id: String) -> bool:
	return species_id in farm.pairing_state["parents"]


static func rest_left(farm: Node, species_id: String) -> float:
	return maxf(0.0, float(farm.pairing_state["rest"].get(species_id, 0.0)) - GameClock.elapsed_days)


## "Egg sac in 1.4 d" or "Hatching in 2.0 d", or "" while the tank is empty.
static func progress_text(farm: Node) -> String:
	var state: Dictionary = farm.pairing_state
	if state["stage"] == "":
		return ""
	var due: float = float(state["started"]) + num("sac_days") + (num("hatch_days") if state["stage"] == SAC else 0.0)
	return "%s in %s d" % ["Egg sac" if state["stage"] == COURTING else "Hatching",
		SP811.number(maxf(0.0, due - GameClock.elapsed_days), 1)]


## A line of someone's from data/dialogue_dispatches.json.
static func line(path: String) -> String:
	return str(DataManager.get_value(GameState.DISPATCH_TABLE, "npcs/" + path, ""))


static func names(ids: Array) -> Array:
	return ids.map(func(id: Variant) -> String: return Substrates.species_name(str(id)))


## "77.0 %" or "24.5 °C".
static func value_text(value: float, quantity: String) -> String:
	return "%s %s" % [SP811.number(value, 1), QUANTITIES[quantity]["unit"]]


## "(75.9 to 78.1) %"
static func range_text(range_in: Array[float], quantity: String) -> String:
	return "(%s to %s) %s" % [SP811.number(range_in[0], 1), SP811.number(range_in[1], 1), QUANTITIES[quantity]["unit"]]


static func _days(days: float) -> String:
	return SP811.number(days, 0 if is_equal_approx(days, roundf(days)) else 1)


## The quantities the running pairing is judged on: those it started with.
static func _running(state: Dictionary) -> Array[String]:
	var out: Array[String] = [HUMIDITY]
	if state["with_temp"]:
		out.append(TEMPERATURE)
	return out


static func running_band(state: Dictionary, quantity: String) -> Array[float]:
	return band_for(state["parents"][0], state["parents"][1], quantity)


# --- Saves ------------------------------------------------------------------------

## Why a save's pairing_state can't load, or "". `kept` is every tarantula of that save.
static func problem(raw: Variant, kept: Array[String]) -> String:
	const BAD: String = "'pairing_state' has a bad %s."
	if not raw is Dictionary or (raw as Dictionary).size() != KEYS.size() or not (raw as Dictionary).has_all(KEYS):
		return "'pairing_state' is not a pairing tank."
	var state: Dictionary = raw
	if not state["stage"] is String or not state["stage"] in ["", COURTING, SAC]:
		return BAD % "stage"
	if not state["parents"] is Array or (state["parents"] as Array).size() != (0 if state["stage"] == "" else 2):
		return BAD % "pair of parents"
	for id: Variant in state["parents"]:
		if not id is String or not id in kept or (state["parents"] as Array).count(id) != 1:
			return BAD % "parent"
	if state["stage"] != "":
		for quantity: String in QUANTITIES:
			if running_band(state, quantity).is_empty():
				return BAD % "pair of parents"
	for key: String in ["set_humidity_pct", "set_temp_c", "started"]:
		if not state[key] is float or not is_finite(state[key]) or (key == "started" and state[key] < 0.0):
			return BAD % key
	if not state["with_temp"] is bool or not state["hatched"] is int or state["hatched"] < 0:
		return BAD % "count"
	if not state["rest"] is Dictionary or not state["slings"] is Dictionary or not state["suspect"] is Dictionary:
		return BAD % "table"
	for id: Variant in state["rest"]:
		if not id is String or not id in kept or not state["rest"][id] is float or not is_finite(state["rest"][id]) or state["rest"][id] < 0.0:
			return BAD % "rest"
	for key: Variant in state["slings"]:
		var pair: PackedStringArray = str(key).split("+")
		if not key is String or pair.size() != 2 or not pair[0] in kept or not pair[1] in kept or pair[0] == pair[1] or pair_key(pair[0], pair[1]) != key \
				or not state["slings"][key] is int or state["slings"][key] < 1 or state["slings"][key] > int(num("max_slings")):
			return BAD % "sling"
	var suspect: Dictionary = state["suspect"]
	if not suspect.is_empty():
		if suspect.size() != SUSPECT_KEYS.size() or not suspect.has_all(SUSPECT_KEYS) or not suspect["quantity"] is String or not QUANTITIES.has(suspect["quantity"]):
			return BAD % "suspect"
		for key: String in ["display", "low", "high", "at"]:
			if not suspect[key] is float or not is_finite(suspect[key]):
				return BAD % "suspect"
	return ""
