class_name Pairing
extends RefCounted
## The dome's pairing tank: a tarantula has young if her climate is held. It follows real tarantulas
## (data/pairing.json names the sources). She needs a mate of her own species. The farm's are all females,
## who live for decades; a grown male has had his last molt, so he comes on loan, as keepers do it.
## They drum, they mate within minutes and he goes home. She keeps his sperm until she lays, and a
## molt would shed it, so hers waits. Then she guards and turns one silk sac until hundreds hatch.
##
## Guard banding, applied to a tank. The eggs need a BAND: a part of her species' own. The panel only
## knows what the climate instrument reads, so the set point must stand inside the WINDOW: that band
## less the expanded uncertainty U (k = 2) on each side, with U from the instrument's last calibration
## record. The tank then holds the READING at the set point. The air is the reading less the
## instrument's error, as in the catch cup (GameState.catch_sentinel), so an instrument that drifts
## takes the air with it while the display stays put. The true air decides, and it is never shown: a
## lost sac names the instrument, and that instrument's next calibration says what its as-found error was.
##
## The rule is pure functions. `farm` is a GameState; only the host's changes. Numbers are in
## data/pairing.json, and they and every line here are [PLACEHOLDER].

const TABLE: StringName = &"pairing"
const COURTING: String = "courting"
## Mated, and not yet laid.
const GRAVID: String = "gravid"
const SAC: String = "sac"
const HUMIDITY: String = "humidity"
const TEMPERATURE: String = "temperature"
## Each quantity's species fields, share of her band, instrument and place in pairing_state.
const QUANTITIES: Dictionary = {
	HUMIDITY: { "ideal": "ideal_humidity_pct", "tolerance": "humidity_tolerance_pct", "share": "humidity_share", "least": "humidity_least", "laid": "sac_humidity_pct",
		"instrument": "hygrometer", "set": "set_humidity_pct", "name": "relative humidity", "unit": "%" },
	TEMPERATURE: { "ideal": "ideal_temp_c", "tolerance": "temp_tolerance_c", "share": "temp_share", "least": "temp_least", "laid": "sac_temp_c",
		"instrument": "terrarium_thermometer", "set": "set_temp_c", "name": "temperature", "unit": "°C" },
}
## A set point moves in steps of one display digit.
const STEP: float = 0.1
const EPS: float = 0.000001
## "parents" holds the mother alone. A save from before she had a male on loan can hold two (from_save).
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


## The middle of a band: `share` of its width, but `least` where that is more and the band has it.
static func middle_of(band: Array[float], share: float, least: float = 0.0) -> Array[float]:
	if band.is_empty():
		return []
	var width: float = band[1] - band[0]
	var half: float = minf(maxf(width * clampf(share, 0.0, 1.0), least), width) / 2.0
	var middle: float = (band[0] + band[1]) / 2.0
	return [middle - half, middle + half]


## The band her eggs need in one quantity: her species' own where a source gives one, else the middle
## of what she lives in. [] where that is unset.
static func band_for(species_id: String, quantity: String) -> Array[float]:
	var known: Variant = DataManager.get_value(TABLE, "%s/%s" % [QUANTITIES[quantity]["laid"], species_id], null)
	if known is Array and (known as Array).size() == 2:
		return [float(known[0]), float(known[1])]
	return middle_of(species_band(species_id, quantity), num(QUANTITIES[quantity]["share"]), num(QUANTITIES[quantity]["least"]))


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


# --- What the farm has -------------------------------------------------------------

## Who may be a mother: the dome's first tarantula and every one the farm has caught.
static func mothers(farm: Node) -> Array[String]:
	var ids: Array[String] = [String(farm.dome_species_id)]
	for id: Variant in farm.enclosures:
		if not str(id) in ids:
			ids.append(str(id))
	return ids


## The quantities a pairing is judged on. The temperature counts once the thermometer is in service,
## as it does for the other tanks (GameState.enclosure_pause_reason).
static func judged(farm: Node) -> Array[String]:
	var out: Array[String] = [HUMIDITY]
	if farm.is_in_service(GameState.THERMOMETER_ID):
		out.append(TEMPERATURE)
	return out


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


## Why she can't have a clutch now whatever the climate, or "".
static func mother_problem(farm: Node, species_id: String) -> String:
	if not species_id in mothers(farm):
		return "The farm doesn't keep that tarantula."
	var left: float = rest_left(farm, species_id)
	if left > 0.0:
		return "The %s is resting for another %s." % [Substrates.species_name(species_id), Shuttle.days_text(SP811.number(ceilf(left * 10.0) / 10.0, 1))]
	var molting: String = Molts.pairing_problem(farm, species_id)
	if molting != "":
		return molting
	for quantity: String in [HUMIDITY, TEMPERATURE]:
		if band_for(species_id, quantity).is_empty():
			return "Nobody knows the right %s for the %s yet." % [QUANTITIES[quantity]["name"], Substrates.species_name(species_id)]
	return ""


## Why a pairing can't start at these readings, or "".
static func start_problem(farm: Node, mother: String, temp_c: float, humidity_pct: float) -> String:
	var state: Dictionary = farm.pairing_state
	if state["stage"] != "":
		return "One clutch at a time: the %s has the tank." % mother_name(state)
	var problem: String = mother_problem(farm, mother)
	if problem != "":
		return problem
	if sling_count(farm) + int(num("clutch")) > int(num("max_slings")):
		return "The sling rack is full. Kestrel buys slings on solar flare nights."
	for quantity: String in judged(farm):
		problem = instrument_problem(farm, quantity)
		if problem != "":
			return problem
		var open: Array[float] = window(band_for(mother, quantity), uncertainty(farm, quantity))
		if open.is_empty():
			return "No %s window is left: the %s's uncertainty takes all of it. A better calibration opens one." % [
				QUANTITIES[quantity]["name"], instrument_label(QUANTITIES[quantity]["instrument"])]
		var set_point: float = humidity_pct if quantity == HUMIDITY else temp_c
		if not is_finite(set_point) or not holds(open, set_point):
			return "Set the %s inside its window, %s." % [QUANTITIES[quantity]["name"], range_text(open, quantity)]
	return ""


static func start(farm: Node, mother: String, temp_c: float, humidity_pct: float) -> String:
	var problem: String = start_problem(farm, mother, temp_c, humidity_pct)
	if problem != "":
		return problem
	var state: Dictionary = farm.pairing_state
	state["stage"] = COURTING
	state["parents"] = [mother]
	state["with_temp"] = TEMPERATURE in judged(farm)
	state["set_humidity_pct"] = humidity_pct
	state["set_temp_c"] = temp_c if state["with_temp"] else 0.0
	state["started"] = GameClock.elapsed_days
	var own: String = SpiderLine.pairing_started(farm, mother)
	farm.post_phone(own if own != "" else "PAIRING TANK: The %s is in, and so is a male %s on loan from another keeper. He is drumming. Give them %s." % [
		mother_name(state), mother_name(state), Shuttle.span_text(num("court_days") * 24.0)])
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
				before[quantity], sensor.error, sensor.daily_drift(), days)
			if at < lost_at:
				lost_at = at
				culprit = quantity
		# Each step on the way that lies in this stretch and before any loss, in order.
		for step: Array in [[COURTING, "court_days", GRAVID], [GRAVID, "sac_days", SAC]]:
			var step_at: float = float(state["started"]) + num(step[1])
			if state["stage"] == step[0] and step_at <= now + EPS and step_at <= lost_at:
				state["stage"] = step[2]
				changed = true
				_say_step(farm, state)
		var legs_at: float = float(state["started"]) + num("legs_days")
		if legs_at > now - days + EPS and legs_at <= now + EPS and legs_at <= lost_at:
			farm.post_phone("PAIRING TANK: The eggs are halfway there. They have legs now, but they won't hatch for a while.")
		var hatch_at: float = float(state["started"]) + num("hatch_days")
		if hatch_at <= now + EPS and hatch_at <= lost_at:
			_hatch(farm, hatch_at)
			_drop_rested(state, now)
			changed = true
		elif lost_at <= now:
			_lose(farm, culprit, lost_at)
			_drop_rested(state, now)
			changed = true
	if changed:
		farm.pairing_changed.emit()


static func _say_step(farm: Node, state: Dictionary) -> void:
	if state["stage"] == GRAVID:
		farm.post_phone("PAIRING TANK: He drummed, she drummed back, and they have mated. He is out safely and on his way home. Hold the climate and the %s should lay in %s." % [
			mother_name(state), Shuttle.days_text(SP811.number(num("sac_days") - num("court_days"), 1))])
	else:
		farm.post_phone("PAIRING TANK: The %s has laid. Her egg sac is round as a button, and she keeps a leg on it. Hold the climate for %s more." % [
			mother_name(state), Shuttle.days_text(_days(num("hatch_days") - num("sac_days")))])


static func _hatch(farm: Node, at: float) -> void:
	var state: Dictionary = farm.pairing_state
	var mother: String = state["parents"][0]
	var clutch: int = int(num("clutch"))
	state["slings"][mother] = int(state["slings"].get(mother, 0)) + clutch
	state["hatched"] = int(state["hatched"]) + 1
	BurrowCase.hatched(farm, mother)
	farm.post_phone("PAIRING TANK: Hundreds of slings hatched. %s are on your rack and the rest are off to other keepers. The %s is back in her own tank, and wants food and %s of rest." % [
		SP811.integer(clutch), mother_name(state), Shuttle.days_text(_days(num("rest_days")))])
	farm.post_phone("LIN: " + line("lin/pairing/hatched"))
	_go_home(state, at)
	SpiderLine.hatched(farm, mother, at)


## Whoever is in the tank goes home, and rests from `at`.
static func _go_home(state: Dictionary, at: float) -> void:
	for id: String in state["parents"]:
		state["rest"][id] = at + num("rest_days")
	state["stage"] = ""
	state["parents"] = []


## The clutch ends; she only needs a rest. Says what the display read and which instrument to look
## at, and nothing the player could not know.
static func _lose(farm: Node, quantity: String, at: float) -> void:
	var state: Dictionary = farm.pairing_state
	var band: Array[float] = running_band(state, quantity)
	var display: float = state[QUANTITIES[quantity]["set"]]
	var what: String = { COURTING: "They never settled, and he has gone home.", GRAVID: "She never laid.",
		SAC: "The egg sac didn't make it, and she has cleared it away, as tarantulas do." }[state["stage"]]
	farm.post_phone("PAIRING TANK: %s The %s is fine, and wants %s of rest. The %s read %s the whole time. Calibrate it to see its as-found error." % [
		what, mother_name(state), Shuttle.days_text(_days(num("rest_days"))), instrument_label(QUANTITIES[quantity]["instrument"]), value_text(display, quantity)])
	state["suspect"] = { "quantity": quantity, "display": display, "low": band[0], "high": band[1], "at": snappedf(at, 0.001) }
	_go_home(state, at)
	SpiderLine.pairing_lost(farm)


static func _drop_rested(state: Dictionary, now: float) -> bool:
	var rested: Array = (state["rest"] as Dictionary).keys().filter(func(id: Variant) -> bool: return float(state["rest"][id]) <= now)
	for id: Variant in rested:
		state["rest"].erase(id)
	return not rested.is_empty()


## Host: after a calibration. The first one of the instrument a lost pairing named explains it: the
## as-found error, less the drift since the loss, and so what the air was when she gave up.
## An air inside the band by more than U is not explained by that error.
static func after_calibration(farm: Node, record: Dictionary, prior_drift: float = -1.0) -> void:
	var suspect: Dictionary = farm.pairing_state["suspect"]
	if suspect.is_empty() or record.get("instrument_id") != QUANTITIES[suspect["quantity"]]["instrument"] or str(record.get("standard_id", "")) == "":
		return
	var quantity: String = suspect["quantity"]
	var sensor: DriftingSensor = farm.get_sensor(record["instrument_id"])
	var band: Array[float] = [suspect["low"], suspect["high"]]
	var as_found: float = record["as_found"]
	var u: float = float(record["standard_uncertainty"])
	var since: float = maxf(0.0, GameClock.elapsed_days - float(suspect["at"]))
	# This calibration can improve the grade. The loss happened at the old rate.
	var rate: float = prior_drift if prior_drift >= 0.0 else sensor.daily_drift()
	var then: float = as_found - signf(as_found) * minf(rate * since, absf(as_found))
	var air: float = float(suspect["display"]) - then
	var text: String = "PAIRING TANK: The %s's as-found error was %s (U = %s, k = 2)." % [
		instrument_label(record["instrument_id"]), sensor.format_value(as_found), SP811.number(u, 2)]
	if since >= 0.05:
		text += " It drifts about %s a day, so it was nearer %s when she gave up, %s ago." % [
			SP811.number(rate, 2), sensor.format_value(then), Shuttle.days_text(SP811.number(since, 1))]
	text += " While it read %s, the air got to about %s. Her eggs needed %s." % [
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


## What Kestrel pays for one sling. A key with a "+" is a cross from an old save, still sold at both
## its parents' price.
static func sling_credits(key: String) -> int:
	return int(num("sling_credits")) * key.split("+").size()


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
	var count: int = sling_count(farm)
	farm.pairing_state["slings"] = {}
	farm.add_credits(pay)
	farm.post_phone("KESTREL: " + line("kestrel/pairing/bought"))
	BurrowCase.sold(farm, count)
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


## "Mating, 4 h left", "Laying in 1.4 d" or "Hatching in 2.0 d", or "" while the tank is empty.
static func progress_text(farm: Node) -> String:
	var state: Dictionary = farm.pairing_state
	if state["stage"] == "":
		return ""
	var due: float = num({ COURTING: "court_days", GRAVID: "sac_days", SAC: "hatch_days" }[state["stage"]])
	var left: float = maxf(0.0, float(state["started"]) + due - GameClock.elapsed_days)
	if state["stage"] == COURTING:
		return "Mating, %s left" % Shuttle.span_text(ceilf(left * 24.0 - EPS))
	return "%s in %s" % ["Laying" if state["stage"] == GRAVID else "Hatching", Shuttle.days_text(SP811.number(left, 1))]


## What real tarantulas do at this point: data/pairing.json's own words.
static func fact(stage: String) -> String:
	return str(DataManager.get_value(TABLE, "facts/" + (stage if stage != "" else "before"), ""))


## A line of someone's from data/dialogue_dispatches.json.
static func line(path: String) -> String:
	return str(DataManager.get_value(GameState.DISPATCH_TABLE, "npcs/" + path, ""))


static func mother_name(state: Dictionary) -> String:
	return Substrates.species_name(str(state["parents"][0]))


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
	return band_for(state["parents"][0], quantity)


# --- Saves ------------------------------------------------------------------------

## A loaded farm's tank. Before the male came on loan, two species could share it: such a pair goes
## home, and their young, who can't be, are on the rack all the same.
static func from_save(state: Dictionary) -> Dictionary:
	if (state["parents"] as Array).size() != 2:
		return state
	var pair: Array = state["parents"].duplicate()
	pair.sort()
	var out: Dictionary = state.duplicate(true)
	var key: String = "+".join(pair)
	var room: int = int(num("max_slings"))
	for kept: Variant in out["slings"]:
		room -= int(out["slings"][kept])
	if room > 0:
		out["slings"][key] = int(out["slings"].get(key, 0)) + mini(room, int(num("clutch")))
	out["stage"] = ""
	out["parents"] = []
	return out


## Why a save's pairing_state can't load, or "". `kept` is every tarantula of that save.
static func problem(raw: Variant, kept: Array[String]) -> String:
	const BAD: String = "'pairing_state' has a bad %s."
	if not raw is Dictionary or (raw as Dictionary).size() != KEYS.size() or not (raw as Dictionary).has_all(KEYS):
		return "'pairing_state' is not a pairing tank."
	var state: Dictionary = raw
	if not state["stage"] is String or not state["stage"] in ["", COURTING, GRAVID, SAC]:
		return BAD % "stage"
	if not state["parents"] is Array or (state["parents"] as Array).is_empty() != (state["stage"] == "") or (state["parents"] as Array).size() > 2 \
			or ((state["parents"] as Array).size() == 2 and state["stage"] == GRAVID):
		return BAD % "mother"
	for id: Variant in state["parents"]:
		if not id is String or not id in kept or (state["parents"] as Array).count(id) != 1:
			return BAD % "parent"
	if (state["parents"] as Array).size() == 1:
		for quantity: String in QUANTITIES:
			if running_band(state, quantity).is_empty():
				return BAD % "mother"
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
		var line_of: PackedStringArray = str(key).split("+")
		var sorted: PackedStringArray = line_of.duplicate()
		sorted.sort()
		if not key is String or line_of.size() > 2 or sorted != line_of or line_of.size() != Array(line_of).filter(func(id: String) -> bool: return id in kept and line_of.count(id) == 1).size() \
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
