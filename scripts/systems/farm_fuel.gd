class_name FarmFuel
extends RefCounted
## Farm storage tank, pump, prover, temperature expansion and book/tube rules (slice 375).
## GameState owns the saved liters, pending bulk order, book stock and proving run.

const METER_ID: String = "pump_meter"
const PROVER_ID: String = "fuel_prover"

## Tank capacity and bulk order [PLACEHOLDER].
const TANK_CAPACITY_L: float = 200.0
const BULK_ORDER_L: float = 100.0
const BULK_ORDER_PRICE_CR: int = 270
const PRESET_L: float = 10.0
const PROVER_NOMINAL_L: float = 10.0
const PROVER_MIN_TANK_L: float = 10.0
const POUR_MIN_SPACE_L: float = 0.5
const RESIDUE: float = RoverFuel.RESIDUE

## Ambient temperature curve and fuel thermal expansion [PLACEHOLDER].
const REF_TEMP_C: float = 15.0
const TEMP_MIN_HOUR: float = 5.0
const TEMP_MAX_HOUR: float = 15.0
const TEMP_MIN_C: float = 7.0
const TEMP_MAX_C: float = 27.0
const THERMAL_EXPANSION_PER_C: float = 0.00083

## Sight tube and book/tube clue [PLACEHOLDER].
const TUBE_STEP_L: float = 2.0
const DISAGREE_L: float = 4.0
const DISAGREE_CLUE: String = "The book and the sight tube don't match. Prove the meter."

## Farm placement (on clear flat ground outside the plot, bays and roads) and reach [PLACEHOLDER].
const TANK_SPOT := Vector3(-16.0, 0.0, 4.0)
const PUMP_SPOT := Vector3(-14.5, 0.0, 4.0)
const PUMP_REACH_M: float = 6.0


## Smooth ambient temperature in degC as a pure function of game hour (0..24):
## 7 degC at 05:00, 27 degC at 15:00.
static func ambient_temp_c(hour: float) -> float:
	if not is_finite(hour):
		return REF_TEMP_C
	var h: float = fposmod(hour, 24.0)
	var mid: float = 0.5 * (TEMP_MIN_C + TEMP_MAX_C)
	var amp: float = 0.5 * (TEMP_MAX_C - TEMP_MIN_C)
	if h >= TEMP_MIN_HOUR and h <= TEMP_MAX_HOUR:
		var phase: float = PI * (h - TEMP_MIN_HOUR) / (TEMP_MAX_HOUR - TEMP_MIN_HOUR)
		return mid - amp * cos(phase)
	var since_max: float = h - TEMP_MAX_HOUR if h > TEMP_MAX_HOUR else h + (24.0 - TEMP_MAX_HOUR)
	var fall_hours: float = 24.0 - (TEMP_MAX_HOUR - TEMP_MIN_HOUR)
	return mid + amp * cos(PI * since_max / fall_hours)


## Expansion factor at `temp_c` relative to 15 degC.
static func expansion_factor(temp_c: float) -> float:
	var t: float = temp_c if is_finite(temp_c) else REF_TEMP_C
	return maxf(0.5, 1.0 + THERMAL_EXPANSION_PER_C * (t - REF_TEMP_C))


## Volume at `temp_c` for `liters_at_15` stored liters.
static func volume_at_temp(liters_at_15: float, temp_c: float) -> float:
	if not is_finite(liters_at_15) or liters_at_15 <= 0.0:
		return 0.0
	return liters_at_15 * expansion_factor(temp_c)


## Reference liters at 15 degC corresponding to `volume_at_t` at `temp_c`.
static func liters_at_15_from_temp(volume_at_t: float, temp_c: float) -> float:
	if not is_finite(volume_at_t) or volume_at_t <= 0.0:
		return 0.0
	return volume_at_t / expansion_factor(temp_c)


## Fractional meter error from `meter_error_per_10l` (expressed in liters per 10 L).
static func meter_factor(meter_error_per_10l: float) -> float:
	var err: float = meter_error_per_10l if is_finite(meter_error_per_10l) else 0.0
	return maxf(0.1, 1.0 + err / 10.0)


## Meter reading (at current temperature, with meter error) for `liters_at_15` true liters.
static func meter_reading_for_15(liters_at_15: float, temp_c: float, meter_error_per_10l: float) -> float:
	return volume_at_temp(liters_at_15, temp_c) * meter_factor(meter_error_per_10l)


## True liters at 15 degC delivered when the meter reads `shown_liters` at `temp_c`.
static func liters_at_15_for_meter_reading(shown_liters: float, temp_c: float, meter_error_per_10l: float) -> float:
	if not is_finite(shown_liters) or shown_liters <= 0.0:
		return 0.0
	return liters_at_15_from_temp(shown_liters / meter_factor(meter_error_per_10l), temp_c)


## Coarse sight tube reading (true volume at `temp_c`, in 2 L steps).
static func tube_reading_at_temp(tank_15: float, temp_c: float) -> float:
	var max_at_t: float = volume_at_temp(TANK_CAPACITY_L, temp_c)
	return snappedf(clampf(volume_at_temp(tank_15, temp_c), 0.0, max_at_t), TUBE_STEP_L)


## Pours min(space, can) into the farm tank, conserving tank + can.
static func pour_into_tank(tank: float, can: float) -> Dictionary:
	var safe_tank: float = tank if is_finite(tank) else 0.0
	var safe_can: float = can if is_finite(can) else 0.0
	var room: float = TANK_CAPACITY_L - safe_tank
	if room < POUR_MIN_SPACE_L or safe_can <= RESIDUE:
		return {"ok": false, "tank": safe_tank, "can": safe_can}
	var poured: float = minf(room, safe_can)
	var left: float = safe_can - poured
	var filled: float = safe_tank + poured
	if left > 0.0 and left < RESIDUE and filled + left <= TANK_CAPACITY_L:
		filled += left
		left = 0.0
	return {"ok": true, "tank": filled, "can": left}


## Status of the tank sight tube, pump book stock, pending delivery and clue flag.
static func status(tank_15: float, book_15: float, pending_15: float, temp_c: float) -> Dictionary:
	var tube_l: float = tube_reading_at_temp(tank_15, temp_c)
	var book_l: float = volume_at_temp(book_15, temp_c)
	var disagree: bool = absf(book_l - tube_l) >= DISAGREE_L
	return {
		"tank_15_l": tank_15,
		"tube_l": tube_l,
		"book_l": book_l,
		"book_15_l": book_15,
		"temp_c": temp_c,
		"pending_l": pending_15,
		"disagree": disagree,
		"clue": DISAGREE_CLUE if disagree else "",
	}


## Validates saved farm fuel fields in GameState.farm_dict_problem().
static func saved_problem(data: Dictionary) -> String:
	for pair: Array in [
		["farm_fuel_tank", TANK_CAPACITY_L],
		["farm_fuel_pending", BULK_ORDER_L],
		["farm_fuel_book", TANK_CAPACITY_L],
	]:
		if data.has(pair[0]):
			var val: Variant = data[pair[0]]
			if not (val is float or val is int) or not is_finite(float(val)) or float(val) < 0.0 or float(val) > float(pair[1]):
				return "'%s' is out of range." % pair[0]
	if data.has("farm_fuel_proving"):
		var raw: Variant = data["farm_fuel_proving"]
		if not raw is Dictionary:
			return "'farm_fuel_proving' is not a dictionary."
		var proving: Dictionary = raw
		if not proving.is_empty():
			var keys: Array[String] = ["day", "meter_reading", "prover_reading", "temp_c"]
			if proving.size() != keys.size() or not proving.has_all(keys):
				return "'farm_fuel_proving' has the wrong keys."
			if not proving["day"] is int or int(proving["day"]) < 0:
				return "'farm_fuel_proving' has a bad day."
			for k: String in ["meter_reading", "prover_reading", "temp_c"]:
				var v: Variant = proving[k]
				if not (v is float or v is int) or not is_finite(float(v)):
					return "'farm_fuel_proving' has a bad %s." % k
			if float(proving["meter_reading"]) < 0.0 or float(proving["prover_reading"]) < 0.0:
				return "'farm_fuel_proving' has a negative reading."
	return ""
