class_name BurrowSoil
extends RefCounted
## Taddy Marrow's probes and beds (slice 511). Three leads go into a tray of soil for a day and come back
## as a record for that depth: lowest, highest and the hour of the highest. Three sure records open the
## beds, one for each of six kinds: a depth, the water poured in at the bottom and the pipe's warmth.
## All of it is in `burrow_end_state` (BurrowCase), and only the host writes it. It pays nothing.
## The numbers are [PLACEHOLDER].

const KINDS: Array[String] = ["curlyhair", "mexican_redknee", "brazilian_black", "terracotta_knee",
	"cobalt_sentinel", "basalt_thermal_vent"]  # Bay1 to Bay6.
const STATIONS: Dictionary[String, String] = { "probe": "bench", "bed": "bays" }
const LEADS: int = 3
const FARM_LEAD: int = 2  # The spare lead of the farm's terrarium thermometer. 0 and 1 are Taddy's.
const TADDY_U: float = 0.1
## The farm lead reads this far off at most when no record says how good it is.
const UNKNOWN_OFF_U: float = 0.5
const MOST_U: float = 5.0
const MIDDLE_C: float = 24.0  # Of the tray at the bench.
const HOUSE_WARMEST_H: float = 12.0
const PROBE_DAYS: float = 1.0
const DEPTH_MIN: int = 5
const DEPTH_MAX: int = 55
const DEPTH_STEP: int = 5
const WATER_MAX: int = 32  # Half liters.
const PIPE_MIN: int = 18
const PIPE_MAX: int = 38
const BED_CM: float = 60.0
const DRY_PCT: float = 20.0
const POINTS_PER_L: float = 10.0
const DAMP_FADE_CM: float = 25.0
const CARD_CM: Array[int] = [10, 20, 30, 40, 50]
const DAMP_U_PCT: float = 1.0  # Taddy's damp card.
const WRONG_H: float = 1.0
const RECORDS_NEEDED: int = 3
## A saved record's lowest and highest lie within this of zero.
const RECORD_MOST_C: float = 100.0
const RECORD_KEYS: Array[String] = ["low", "high", "hour", "u", "sure"]


# --- Damp and judging (pure) ---------------------------------------------------------------

## Points of humidity that one liter adds at this depth.
static func points_at(depth_cm: float) -> float:
	return POINTS_PER_L * exp(-(BED_CM - depth_cm) / DAMP_FADE_CM)


static func humidity_at(depth_cm: float, liters: float) -> float:
	return minf(100.0, DRY_PCT + liters * points_at(depth_cm))


## Why this bed is wrong for `kind`: "pipe", "shallow", "damp", "dry", or "" when it is right. The
## doubt of the soil probe (`u_c`) and of the damp card count against it, so a right bed can be shown right.
static func miss(kind: String, depth: int, water: int, pipe: int, u_c: float = TADDY_U) -> String:
	var temp: Array[float] = Pairing.species_band(kind, Pairing.TEMPERATURE)
	var damp: Array[float] = Pairing.species_band(kind, Pairing.HUMIDITY)
	var tolerance: float = (temp[1] - temp[0]) * 0.5
	var off: float = absf(pipe - (temp[0] + temp[1]) * 0.5)
	# With the probe's doubt in it: a pipe that far off fails at every depth, so digging deeper is no help.
	if off + u_c > tolerance + 1e-6:
		return "pipe"
	if off + BurrowCase.swing_at(depth) + u_c > tolerance + 1e-6:
		return "shallow"
	var wet: float = humidity_at(depth, water * 0.5) - (damp[0] + damp[1]) * 0.5
	var room: float = (damp[1] - damp[0]) * 0.5 - DAMP_U_PCT + 1e-6
	if wet > room:
		return "damp"
	return "dry" if -wet > room else ""


## True when the bay of `kind` holds a right bed. A farm past "beds" has six of them.
static func is_right(farm: Node, kind: String) -> bool:
	var bay: Dictionary = farm.burrow_end_state["bays"].get(kind, {})
	if bay.is_empty():
		return false
	return BurrowCase.ORDER.find(farm.burrow_end_stage) >= BurrowCase.ORDER.find("beds") or miss(kind, bay["depth"], bay["water"], bay["pipe"]) == ""


static func sure_count(records: Dictionary) -> int:
	return records.values().filter(func(row: Dictionary) -> bool: return row["sure"]).size()


static func is_depth(depth: int) -> bool:
	return depth >= DEPTH_MIN and depth <= DEPTH_MAX and depth % DEPTH_STEP == 0


# --- Who may ---------------------------------------------------------------------------------

## "" when `who` stands in the house at `station`. The pages ask it too, on a guest's own screen.
static func reach_problem(farm: Node, who: String, station: String) -> String:
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return BurrowCase.line("players_only")
	var walkers: Node = farm._walkers()
	if not walkers.is_in_area(who, BurrowEnd.ID):
		return BurrowCase.line("not_inside")
	var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
	var there: Vector3 = WalkArea.get_area(BurrowEnd.ID).cell_to_world(BurrowEnd.CELLS[station])
	if Vector2(at.x - there.x, at.z - there.z).length() > WalkArea.REACH_M:
		return BurrowCase.line("too_far_" + station)
	return ""


static func _guard(farm: Node, who: String, station: String) -> String:
	if FarmCommands.guest:
		return BurrowCase.line("not_host")
	return reach_problem(farm, who, station)


static func _reply(ok: bool, text: String, sound: String = "") -> Dictionary:
	var reply: Dictionary = { "ok": ok, "line": text }
	if sound != "":
		reply["sound"] = sound
	return reply


# --- The probes ------------------------------------------------------------------------------

## Host: "bury" puts `lead` in at `depth`; "read" takes its record once a day has gone, and `depth`
## and `seen` then count for nothing. Neither moves the clock.
static func do_probe(farm: Node, who: String, job: String, lead: int, depth: int, seen: int) -> Dictionary:
	var why: String = _guard(farm, who, STATIONS["probe"])
	if why == "" and BurrowCase.ORDER.find(farm.burrow_end_stage) < BurrowCase.ORDER.find("met"):
		why = BurrowCase.line("not_yet")
	if why == "" and (lead < 0 or lead >= LEADS):
		why = BurrowCase.line("probe/bad")
	if why != "":
		return _reply(false, why)
	match job:
		"bury":
			return _bury(farm, lead, depth, seen)
		"read":
			return _read(farm, lead)
	return _reply(false, BurrowCase.line("bad_job"))


## `seen` is the depth the player last saw this lead at, 0 when out. If it is elsewhere now, nothing is done:
## a friend may have put it there since, and a move starts its day over. Asked before "same" and "taken",
## which speak of the leads as they are now.
static func _bury(farm: Node, lead: int, depth: int, seen: int) -> Dictionary:
	if not is_depth(depth) or (seen != 0 and not is_depth(seen)):
		return _reply(false, BurrowCase.line("probe/bad"))
	var probes: Array = farm.burrow_end_state["probes"]
	if depth_of(probes[lead]) != seen:
		return _reply(false, BurrowCase.line("probe/changed"))
	for other: int in LEADS:
		if (probes[other] as Dictionary).get("depth", 0) == depth:
			# Its own depth too, so that a second press does not start the day over.
			return _reply(false, BurrowCase.line("probe/same" if other == lead else "probe/taken"))
	var moved: bool = not (probes[lead] as Dictionary).is_empty()
	probes[lead] = { "depth": depth, "from": GameClock.elapsed_days }
	farm.burrow_end_changed.emit()
	return _reply(true, BurrowCase.line("probe/moved" if moved else "probe/in") % depth, "page")


## Where a lead is, 0 when it is out.
static func depth_of(probe: Dictionary) -> int:
	return probe.get("depth", 0)


## Whole hours left of a buried lead's day: 0 when it can be read.
static func hours_left(probe: Dictionary) -> int:
	var left: float = PROBE_DAYS - (GameClock.elapsed_days - float(probe["from"]))
	return maxi(0, ceili(left * GameClock.HOURS_PER_DAY - 1e-3))


static func _read(farm: Node, lead: int) -> Dictionary:
	var probes: Array = farm.burrow_end_state["probes"]
	var probe: Dictionary = probes[lead]
	if probe.is_empty():
		return _reply(false, BurrowCase.line("probe/empty"))
	if hours_left(probe) > 0:
		return _reply(false, BurrowCase.line("probe/wait") % hours_left(probe))
	var depth: int = probe["depth"]
	var records: Dictionary = farm.burrow_end_state["records"]
	var record: Dictionary = record_of(farm, lead, depth)
	probes[lead] = {}
	var text: String
	if record["sure"] or not (records.get(str(depth), {}) as Dictionary).get("sure", false):
		records[str(depth)] = record
		if record["sure"]:
			text = BurrowCase.line("probe/record") % [depth, "%.1f" % record["low"], "%.1f" % record["high"], clock_text(record["hour"])]
		else:
			var unfit: bool = lead == FARM_LEAD and Pairing.instrument_problem(farm, Pairing.TEMPERATURE) != ""
			text = BurrowCase.line("probe/unfit" if unfit else "probe/unsure") % depth
	else:
		text = BurrowCase.line("probe/kept") % depth
	if farm.burrow_end_stage == "met" and sure_count(records) >= RECORDS_NEEDED:
		BurrowCase.move_on(farm, "probes", GameClock.get_day_index())
		text += " " + BurrowCase.line("probe/ready")
	farm.burrow_end_changed.emit()
	return _reply(true, text, "page")


## What `lead` shows for `depth`. Its own error is fixed, drawn from the world's seed, and moves the
## lowest and highest alike, so the swing stays right. The error is never saved or sent.
static func record_of(farm: Node, lead: int, depth: int) -> Dictionary:
	var u: float = TADDY_U
	var off_u: float = TADDY_U
	var fit: bool = true
	if lead == FARM_LEAD:
		var own: float = Pairing.uncertainty(farm, Pairing.TEMPERATURE)
		fit = is_finite(own) and Pairing.instrument_problem(farm, Pairing.TEMPERATURE) == ""
		u = minf(own, MOST_U) if is_finite(own) else MOST_U
		off_u = u if is_finite(own) else UNKNOWN_OFF_U
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:burrow_probe:%d" % [farm.world_seed, lead])
	# In tenths, so that rounding never tips a comparison.
	var off: int = roundi(rng.randf_range(-1.0, 1.0) * roundi(off_u * 10.0))
	var swing: float = BurrowCase.swing_at(depth)
	var low: int = roundi((MIDDLE_C - swing) * 10.0) + off
	var high: int = roundi((MIDDLE_C + swing) * 10.0) + off
	var u_tenths: int = roundi(u * 10.0)
	return { "low": low / 10.0, "high": high / 10.0,
		"hour": snappedf(fposmod(HOUSE_WARMEST_H + BurrowCase.hours_late(depth), GameClock.HOURS_PER_DAY), 0.1),
		"u": u_tenths / 10.0, "sure": fit and high - low > 2 * u_tenths }


## 0.9 h as "00:54".
static func clock_text(hour: float) -> String:
	var minutes: int = roundi(hour * 60.0) % 1440
	return "%02d:%02d" % [minutes / 60, minutes % 60]


# --- The beds --------------------------------------------------------------------------------

## Host: digs the bed of `kind`. `water` is in half liters.
static func do_bed(farm: Node, who: String, kind: String, depth: int, water: int, pipe: int) -> Dictionary:
	var why: String = _guard(farm, who, STATIONS["bed"])
	if why == "" and BurrowCase.ORDER.find(farm.burrow_end_stage) < BurrowCase.ORDER.find("probes"):
		why = BurrowCase.line("bed/before")
	if why == "" and (kind not in KINDS or not is_depth(depth) or water < 0 or water > WATER_MAX
			or pipe < PIPE_MIN or pipe > PIPE_MAX):
		why = BurrowCase.line("bed/bad")
	if why == "" and farm.burrow_end_state["homes"].has(kind):
		why = BurrowCase.line("home/lives_here")
	if why == "" and is_right(farm, kind):
		why = BurrowCase.line("bed/done")
	var bed: Dictionary = { "depth": depth, "water": water, "pipe": pipe }
	if why == "" and farm.burrow_end_state["bays"].get(kind, {}) == bed:
		why = BurrowCase.line("bed/same")
	# Right and wrong alike, so that a full evening gives nothing away.
	if why == "" and GameClock.waits_within(WRONG_H / GameClock.HOURS_PER_DAY):
		why = GameState.NO_TIME_TONIGHT
	if why != "":
		return _reply(false, why)
	farm.burrow_end_state["bays"][kind] = bed
	var wrong: String = miss(kind, depth, water, pipe)
	if wrong != "":
		farm.burrow_end_changed.emit()
		GameClock.advance(WRONG_H / GameClock.HOURS_PER_DAY)
		return _reply(false, BurrowCase.line("bed/" + wrong), "bad")
	var text: String = BurrowCase.line("bed/right")
	if KINDS.all(func(id: String) -> bool: return is_right(farm, id)):
		BurrowCase.move_on(farm, "beds", GameClock.get_day_index())
		text = BurrowCase.line("bed/all")
	farm.burrow_end_changed.emit()
	return _reply(true, text, "good")


# --- Saves -----------------------------------------------------------------------------------

static func _whole(value: Variant, least: int, most: int) -> bool:
	return typeof(value) == TYPE_INT and value >= least and value <= most


static func _number(value: Variant) -> bool:
	return typeof(value) == TYPE_FLOAT and is_finite(value)


static func _depth_in(value: Variant) -> bool:
	return typeof(value) == TYPE_INT and is_depth(value)


static func _has_just(value: Variant, keys: Array) -> bool:
	return value is Dictionary and (value as Dictionary).size() == keys.size() and (value as Dictionary).has_all(keys)


static func _record_ok(value: Variant) -> bool:
	if not _has_just(value, RECORD_KEYS):
		return false
	var row: Dictionary = value
	return _number(row["low"]) and _number(row["high"]) and row["low"] <= row["high"] \
		and row["low"] >= -RECORD_MOST_C and row["high"] <= RECORD_MOST_C \
		and _number(row["hour"]) and row["hour"] >= 0.0 and row["hour"] <= 24.0 \
		and _number(row["u"]) and row["u"] >= 0.0 and row["u"] <= MOST_U and typeof(row["sure"]) == TYPE_BOOL


## The part of a save's book that this class writes, or "". `stage` is already checked. Against the
## constants here only, so that a change of data never refuses a save; no bed is judged again.
static func problem(state: Dictionary) -> String:
	const BAD: String = "'burrow_end_state' has a bad %s."
	var probes: Variant = state["probes"]
	if not probes is Array or (probes as Array).size() != LEADS:
		return BAD % "list of leads"
	var taken: Dictionary = {}
	for probe: Variant in probes:
		if not probe is Dictionary:
			return BAD % "lead"
		if (probe as Dictionary).is_empty():
			continue
		if not _has_just(probe, ["depth", "from"]) or not _depth_in(probe["depth"]) or not _number(probe["from"]) \
				or taken.has(probe["depth"]):
			return BAD % "lead"
		taken[probe["depth"]] = true
	var records: Variant = state["records"]
	if not records is Dictionary:
		return BAD % "list of records"
	for key: Variant in records:
		if not key is String or str(int(key)) != key or not is_depth(int(key)) or not _record_ok(records[key]):
			return BAD % "record"
	var bays: Variant = state["bays"]
	if not bays is Dictionary:
		return BAD % "list of beds"
	for kind: Variant in bays:
		var bay: Variant = bays[kind]
		if not kind is String or not kind in KINDS or not _has_just(bay, ["depth", "water", "pipe"]) \
				or not _depth_in(bay["depth"]) or not _whole(bay["water"], 0, WATER_MAX) or not _whole(bay["pipe"], PIPE_MIN, PIPE_MAX):
			return BAD % "bed"
	var at: int = BurrowCase.ORDER.find(state["stage"])
	if at < BurrowCase.ORDER.find("met") and (not taken.is_empty() or not records.is_empty()):
		return BAD % "lead before its stage"
	if at < BurrowCase.ORDER.find("probes"):
		if not bays.is_empty():
			return BAD % "bed before its stage"
	elif sure_count(records) < RECORDS_NEEDED:
		return BAD % "count of records"
	if at >= BurrowCase.ORDER.find("beds") and bays.size() != KINDS.size():
		return BAD % "count of beds"
	return ""
