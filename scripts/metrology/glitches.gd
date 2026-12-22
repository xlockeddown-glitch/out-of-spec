class_name Glitches
extends RefCounted
## Glitch Pack A (story acts, slice 411): the first funny, visible effects of Drift
## Exposure. Nothing here is saved or sent: it is worked out from the synced farm (tier,
## due days, recalls, tags) and the day, so host and guest agree.
##
## Honesty: a glitch follows only DriftExposure's severity (overdue or recalled), never an
## instrument's error, so none can show a drift before a calibration does.

const TABLE: StringName = &"glitches"


## { "clock": instrument id or "", "stickers": ids, "rover": instrument id or "" }.
static func of(farm: Node, day: int) -> Dictionary:
	var out: Dictionary = { "clock": "", "stickers": [] as Array[String], "rover": "" }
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
	return out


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


static func clock_note(farm: Node, id: String) -> String:
	return "The phone is hedging. %s is due for calibration. [PLACEHOLDER]" % farm.instrument_name(id)


## Seconds of driving before the day's nth steering flip: never under gap_s.
static func spike_gap_s(world_seed: int, day: int, index: int) -> float:
	var roll: float = float(hash("%d:%d:%d:flip" % [world_seed, day, index]) % 1000) / 1000.0
	return number("rover/gap_s", 40.0) + roll * number("rover/gap_jitter_s", 30.0)


static func number(key: String, fallback: float) -> float:
	return DataManager.get_number(TABLE, key, fallback)


static func _int(key: String, fallback: int) -> int:
	return int(number(key, fallback))
