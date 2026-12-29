class_name DriftExposure
extends RefCounted
## Drift Exposure (story acts, slice 399): how much of the farm rests on instruments
## nobody can vouch for. Worked out from the farm each time, never saved.
##
##   exposure = sum of severity x dependents / sum of dependents
##
## over the instruments in use. GameState keeps only the tier and its small counter.
##
## Severity never reads a sensor's error. It uses what the farm's own papers say: days
## overdue (the sticker) and a recall (the phone names the instrument). So neither the
## number, the tier nor the named instrument can tell a player that something has drifted
## before a calibration has.

const TABLE: StringName = &"sensor_drift_config"
const DEFAULT_TIERS: Array = [{ "name": "IN SPEC", "from_pct": 0.0 }]


## { "pct": float (100 = every dependent rests on one full unverified interval; it can be
## more), "top": the id of the instrument that adds most ("" with none), "parts": id ->
## { "severity": float, "dependents": int } }.
## An instrument in `tagged_out` counts as zero, but what rests on it stays in the total.
static func of(farm: Node, day: int, tagged_out: Array[String] = []) -> Dictionary:
	var ids: Array[String] = farm.unit_ids() + farm.standard_ids()
	var made_with: Dictionary = _calibrations_in_force(farm.cal_log, ids, farm.certificates)
	var parts: Dictionary = {}
	var total: int = 0
	var sum: float = 0.0
	var top: String = ""
	var most: float = 0.0
	for id: String in ids:
		var sensor: DriftingSensor = farm.get_sensor(id)
		var dependents: int = _calibrations_on(id, made_with, []) if sensor.role == "standard" else _readers(farm, id)
		var severity: float = 0.0 if id in tagged_out else severity_of(sensor, day, farm.suspect_units.has(id))
		parts[id] = { "severity": severity, "dependents": dependents }
		total += dependents
		sum += severity * dependents
		if severity * dependents > most:
			most = severity * dependents
			top = id
	# Rounded far below what shows, so the tier and the phone's whole number agree at an edge.
	var pct: float = roundf(1.0e6 * sum / total) / 1.0e4 if total > 0 else 0.0
	return { "pct": pct, "top": top, "parts": parts }


## 0 = verified, 1 = a whole interval overdue or recalled, up to the cap.
static func severity_of(sensor: DriftingSensor, day: int, suspect: bool) -> float:
	var overdue: float = maxf(float(day - sensor.cal_due_day) / maxi(sensor.cal_interval_days, 1), 0.0)
	if sensor.is_past_distance():  # a whole distance over counts as a whole interval does
		overdue = maxf(overdue, sensor.usage_since_cal / sensor.distance_limit() - 1.0)
	var recalled: float = _number("suspect_severity", 1.0) if suspect else 0.0
	return clampf(maxf(overdue, recalled), 0.0, _number("severity_cap", 3.0))


## The tier a percentage is in. A tier starts at its "from_pct", or just over its "over_pct".
static func tier_for(pct: float) -> int:
	var index: int = 0
	var all: Array = tiers()
	for i: int in all.size():
		var tier: Dictionary = all[i]
		if (tier.has("over_pct") and pct > float(tier["over_pct"])) or (tier.has("from_pct") and pct >= float(tier["from_pct"])):
			index = i
	return index


static func tiers() -> Array:
	var raw: Variant = DataManager.get_value(TABLE, "drift_exposure/tiers", DEFAULT_TIERS)
	return raw if raw is Array and not (raw as Array).is_empty() else DEFAULT_TIERS


static func tier_name(tier: int) -> String:
	var all: Array = tiers()
	return str(all[clampi(tier, 0, all.size() - 1)]["name"])


## Mornings in a row under a tier before it drops by one.
static func drop_mornings() -> int:
	return maxi(int(_number("drop_mornings", 2.0)), 1)


## The next [tier, calm mornings] when the score is in `target`. A rise is at once. Only a
## morning counts towards a drop, and a drop is one tier.
static func step(tier: int, calm: int, target: int, morning: bool) -> Array[int]:
	tier = mini(tier, tiers().size() - 1)
	if target >= tier:
		return [target, 0]
	if not morning:
		return [tier, calm]
	if calm >= drop_mornings() - 1:
		return [tier - 1, 0]
	return [tier, calm + 1]


## "DRIFT: WOBBLY. Unverified dependence: 12 %, most from Hygrometer". Rounded down, so
## a score just under a tier's start never shows that number, and it stops at 100 %.
static func text(farm: Node, day: int, tier: int, tagged_out: Array[String] = []) -> String:
	var now: Dictionary = of(farm, day, tagged_out)
	var shown: int = mini(floori(now["pct"]), 100)
	var line: String = "DRIFT: %s. Unverified dependence: %s %%" % [tier_name(tier), SP811.integer(shown)]
	return line if shown == 0 else line + ", most from %s" % farm.instrument_name(now["top"])


## What uses a unit's reading. "one" (the default) is the single thing it serves.
static func _readers(farm: Node, id: String) -> int:
	match str(DataManager.get_value(TABLE, "drift_exposure/readers/" + id, "one")):
		"rovers":
			return maxi(farm.rover_owners.size(), 1)
		"tanks":
			# The main terrarium, and each caught tarantula that lives in the dome.
			return 1 + farm.enclosures.keys().filter(func(species: Variant) -> bool:
				return not StringName(species) in farm.NO_DOME_TANK).size()
		"irrigation":
			return ceili(farm.growing_plots() / maxf(_number("plots_per_zone", 10.0), 1.0))
	return 1


## Standard id -> the instruments whose latest traceable calibration was made with it: the
## records recall() can turn into suspect units. An older one no longer holds anything up.
static func _calibrations_in_force(cal_log: Array[Dictionary], ids: Array[String], certificates: Dictionary = {}) -> Dictionary:
	var made_with: Dictionary = {}
	var seen: Dictionary = {}
	for i: int in range(cal_log.size() - 1, -1, -1):
		var record: Dictionary = cal_log[i]
		var id: String = str(record.get("instrument_id", ""))
		if seen.has(id) or not id in ids or not record.get("traceable", false):
			continue
		seen[id] = true
		# A return from OIRM replaces the bench certificate even on the same day.
		var cert: Dictionary = certificates.get(id, {})
		if cert.get("issuer") == "OIRM" and int(cert.get("day", 0)) >= int(record.get("day", 0)):
			continue
		(made_with.get_or_add(str(record.get("standard_id", "")), []) as Array).append(id)
		if seen.size() == ids.size():
			break
	return made_with


## Those calibrations, and through another standard the ones made with that, as recall() goes.
static func _calibrations_on(id: String, made_with: Dictionary, path: Array) -> int:
	if id in path:
		return 0
	var count: int = 0
	for made: String in made_with.get(id, []):
		count += 1 + _calibrations_on(made, made_with, path + [id])
	return count


static func _number(key: String, fallback: float) -> float:
	return DataManager.get_number(TABLE, "drift_exposure/" + key, fallback)
