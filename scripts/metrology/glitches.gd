class_name Glitches
extends RefCounted
## Glitch Pack A (story acts, slice 411): the first funny, visible effects of Drift
## Exposure. Nothing here is saved or sent: it is worked out from the synced farm (tier,
## due days, recalls, tags) and the day, so host and guest agree.
##
## Pack B, the bench half: rain over the calibration bench, and webs on the displays
## nobody has looked after. BenchRain and BenchGlitchLayer show them.
##
## The last two (story act 6): Dust Turnips with corners while the soil probe is long overdue,
## and stickers in the Curlyhair's tank. FarmGrid, GameState.harvest_crop() and Terrarium use them.
##
## Honesty: a glitch follows only DriftExposure's severity (overdue or recalled), never an
## instrument's error, so none can show a drift before a calibration does.

const TABLE: StringName = &"glitches"


## { "clock": instrument id or "", "stickers": ids, "rover": instrument id or "",
## "rain": instrument id or "", "webs": ids, worst first, "corners": instrument id or "",
## "hoard": ids, worst first }.
static func of(farm: Node, day: int) -> Dictionary:
	var out: Dictionary = { "clock": "", "stickers": [] as Array[String], "rover": "", "rain": "", "webs": [] as Array[String],
		"corners": corners(farm, day), "hoard": [] as Array[String] }
	var tier: int = farm.exposure_tier
	if tier < mini(mini(_int("clock/tier", 1), _int("stickers/tier", 1)), _int("rover/tier", 2)):
		return out
	var exposure: Dictionary = DriftExposure.of(farm, day, farm.tagged_out())
	var parts: Dictionary = exposure["parts"]
	var due: Array[String] = []
	for id: String in parts:
		if parts[id]["severity"] > 0.0:
			due.append(id)
	if tier >= _int("stickers/tier", 1):
		out["stickers"] = due
	if tier >= _int("clock/tier", 1):
		out["clock"] = _clock_cause(due, str(exposure["top"]), parts)
	var encoder: String = str(DataManager.get_value(TABLE, "rover/instrument", "rover_steering_encoder"))
	if tier >= _int("rover/tier", 2) and encoder in due and parts[encoder]["severity"] >= number("rover/min_severity", 1.0):
		out["rover"] = encoder
	if tier >= _int("rain/tier", 2):
		out["rain"] = _rain_cause(due, parts)
	if tier >= _int("webs/tier", 2):
		out["webs"] = _webbed(farm, due, parts)
	if tier >= _int("hoard/tier", 3):
		out["hoard"] = _hoarded(farm, due, parts)
	return out


## The soil probe while it is due enough to put corners on the turnips, or "". By itself, as every
## harvest and every planted cell asks it.
static func corners(farm: Node, day: int) -> String:
	var id: String = str(DataManager.get_value(TABLE, "corners/instrument", "soil_probe"))
	if farm.exposure_tier < _int("corners/tier", 2) or farm.is_tagged(id) or not farm.is_in_service(id):
		return ""
	var severity: float = DriftExposure.severity_of(farm.get_sensor(id), day, farm.suspect_units.has(id))
	return id if severity > 0.0 and severity >= number("corners/min_severity", 1.0) else ""


## Whether the crop standing ready in `cell` has corners today. The date on the probe's sticker
## decides, never the soil: a square one may have had perfect soil.
static func is_square(farm: Node, cell: Vector3i, day: int) -> bool:
	return farm.is_crop_ready(cell) and corners(farm, day) != "" \
			and str(farm.plantings[cell]["crop_id"]) == str(DataManager.get_value(TABLE, "corners/crop", "dust_turnip"))


## What Lin pays for a square one, as a share of the full price.
static func square_share() -> float:
	return clampf(number("corners/pays_pct", 60.0) / 100.0, 0.0, 1.0)


## "Corners on the Dust Turnips. Soil probe: overdue 6 days."
static func corners_note(farm: Node, id: String, day: int) -> String:
	return "Corners on the %s. %s." % [ # [PLACEHOLDER]
		farm.crop_name(str(DataManager.get_value(TABLE, "corners/crop", "dust_turnip"))) + "s", why(farm, id, day)]


## The worst few whose stickers can be seen: those are gone from their instruments and lie in the
## Curlyhair's tank. One that is away at OIRM keeps its own.
static func _hoarded(farm: Node, due: Array[String], parts: Dictionary) -> Array[String]:
	var places: Dictionary = DataManager.get_value(TABLE, "stickers/places", {})
	return _worst_first(due.filter(func(id: String) -> bool:
		return parts[id]["severity"] >= number("hoard/min_severity", 1.0) and places.has(id) and not farm.at_oirm.has(id)),
		parts).slice(0, _int("hoard/at_most", 2))


## "She has the hygrometer's sticker. She's keeping it.", or "" with none.
static func hoard_note(farm: Node, ids: Array[String]) -> String:
	if ids.is_empty():
		return ""
	var names: Array = ids.map(func(id: String) -> String:
		var said: String = farm.instrument_name(id)
		# "Soil probe" is a word and "FM-3 field meter" a name.
		return "the %s's" % (said if said.substr(1, 1) == said.substr(1, 1).to_upper() else said.left(1).to_lower() + said.substr(1)))
	return "She has %s sticker%s. She's keeping %s." % [ # [PLACEHOLDER]
		" and ".join(names), "" if ids.size() == 1 else "s", "it" if ids.size() == 1 else "them"]


## The bench's own hygrometer, or else the humidity standard behind it.
static func _rain_cause(due: Array[String], parts: Dictionary) -> String:
	for id: String in DataManager.get_value(TABLE, "rain/instruments", []):
		if id in due and parts[id]["severity"] >= number("rain/min_severity", 0.5):
			return id
	return ""


## The worst displays the bench can read, a few at most.
static func _webbed(farm: Node, due: Array[String], parts: Dictionary) -> Array[String]:
	return _worst_first(due.filter(func(id: String) -> bool:
		return parts[id]["severity"] >= number("webs/min_severity", 1.0) and _bench_reads(farm, id)), parts).slice(0, webs_at_most())


## Equal ones go by id, so every machine picks the same.
static func _worst_first(ids: Array[String], parts: Dictionary) -> Array[String]:
	ids.sort_custom(func(a: String, b: String) -> bool:
		var by: float = parts[a]["severity"] - parts[b]["severity"]
		return a < b if is_zero_approx(by) else by > 0.0)
	return ids


static func webs_at_most() -> int:
	return _int("webs/at_most", 2)


## Whether the bench shows an as-found for it: not for a standard that only OIRM can
## measure, nor for anything while it or its reference is away.
static func _bench_reads(farm: Node, id: String) -> bool:
	var sensor: DriftingSensor = farm.get_sensor(id)
	if farm.at_oirm.has(id) or farm.at_oirm.has(sensor.calibrated_by):
		return false
	return sensor.role != "standard" or farm.has_bench_reference(id)


static func rain_note(farm: Node, id: String, day: int) -> String:
	return "It is raining on the bench, and only on the bench. %s." % why(farm, id, day) # [PLACEHOLDER]


## A glitch's cause, from the real state: "Hygrometer: overdue 2 days". With a Certainty Plus sticker on
## it, that is said too and the cause stays: "Hygrometer: overdue 2 days, under a green sticker".
static func why(farm: Node, id: String, day: int) -> String:
	var state: String = TagOut.real_sticker(farm, id, day).to_lower()
	if CertaintyCase.is_stickered(farm, id):
		state += ", " + CertaintyCase.line("rain_sticker")
	return "%s: %s" % [farm.instrument_name(id), state]


## The phone's timebase, or else the worst of them once enough are due.
static func _clock_cause(due: Array[String], top: String, parts: Dictionary) -> String:
	var timebase: String = str(DataManager.get_value(TABLE, "clock/instrument", "relay_timebase"))
	if timebase in due:
		return timebase
	if due.size() < _int("clock/any_overdue", 3):
		return ""
	if top in due:
		return top
	# Nothing rests on any of them: the most overdue one.
	var worst: String = due[0]
	for id: String in due:
		if parts[id]["severity"] > parts[worst]["severity"]:
			worst = id
	return worst


## "DAY 3  14:07" becomes "DAY 3  about 14:07, probably": the real time stays readable.
static func hedge(clock: String) -> String:
	var at: int = clock.rfind("  ")
	if at < 0:
		return "about %s, probably" % clock
	return "%sabout %s, probably" % [clock.substr(0, at + 2), clock.substr(at + 2)]


## Why the clock hedges and what to do about it, in one sentence.
static func clock_note(farm: Node, id: String) -> String:
	return "CLOCK: Calibrate the %s%s, because the phone can only guess the time without it." % [farm.instrument_name(id, true), " at the dome bench" if _bench_reads(farm, id) else ""]


## Seconds of driving before the day's nth steering flip: never under gap_s.
static func spike_gap_s(world_seed: int, day: int, index: int) -> float:
	var roll: float = float(hash("%d:%d:%d:flip" % [world_seed, day, index]) % 1000) / 1000.0
	return number("rover/gap_s", 40.0) + roll * number("rover/gap_jitter_s", 30.0)


static func number(key: String, fallback: float) -> float:
	return DataManager.get_number(TABLE, key, fallback)


static func _int(key: String, fallback: int) -> int:
	return int(number(key, fallback))
