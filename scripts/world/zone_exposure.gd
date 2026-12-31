class_name ZoneExposure
extends RefCounted
## The zones that run on the shared exposure clock: GameState's `cold_since` stamps (saved and
## synced) read as the Ice Caves' cold, Valles Marineris' thin air, the Olympus Mons caves' heat, the Polar Caps' cold, the belt claims' suit air or the Outer Moons' cold.
## One lookup per zone, from the one table below, instead of a branch per zone in the farm: the grace
## on leaving, the reading, whether a spent suit stops finds, the words, and the first long drive of
## the far sites. Every number is the zone's own (IceDepth, VallesDepth, OlympusDepth, PolarDepth, BeltDepth); nothing here is a number.

const PLACES: Array[String] = [IceDepth.ZONE, VallesDepth.ZONE, OlympusDepth.ZONE, PolarDepth.ZONE, BeltDepth.ZONE, MoonDepth.ZONE]
## The far sites: a first trip costs rover time, then fast travel is free.
const FAR_SITES: Array[String] = [VallesDepth.ZONE, OlympusDepth.ZONE, PolarDepth.ZONE]

## A zone with no entry here (the Ice Caves have no spent-suit rule or drive) reads as the Ice
## Caves' cold, and a zone with no `is_out`, `out_reply` or `late` as Valles' thin air did before the
## table. A new place is one entry and one name in PLACES. Entries: `grace` (left, now) -> bool,
## `used` (since, now) -> float, `blocks` (a spent suit stops finds), `is_out` (reading) -> bool,
## `out_reply` () -> String, `drive` (visited) -> float, `late` () -> String.
static var _rows: Dictionary = {}


static func _table() -> Dictionary:
	if _rows.is_empty():
		_rows = {
			BeltDepth.ZONE: { "grace": BeltDepth.within_grace, "used": BeltDepth.air_used, "blocks": true,
				"is_out": BeltDepth.air_is_out, "out_reply": BeltDepth.air_out_reply },
			MoonDepth.ZONE: { "grace": MoonDepth.within_grace, "used": MoonDepth.cold_used, "blocks": true,
				"gem": "cold", "is_out": MoonDepth.cold_is_out, "out_reply": MoonDepth.cold_out_reply },
			IceDepth.ZONE: { "grace": IceDepth.within_grace, "used": IceDepth.cold, "blocks": false,
				"gem": "cold" },
			VallesDepth.ZONE: { "grace": VallesDepth.within_grace, "used": VallesDepth.air_used, "blocks": true,
				"is_out": VallesDepth.air_is_out, "out_reply": VallesDepth.air_out_reply,
				"drive": VallesDepth.drive_hours, "late": VallesDepth.drive_too_late_text },
			OlympusDepth.ZONE: { "grace": OlympusDepth.within_grace, "used": OlympusDepth.heat_used, "blocks": true,
				"gem": "heat", "is_out": OlympusDepth.heat_is_out, "out_reply": OlympusDepth.heat_out_reply,
				"drive": OlympusDepth.drive_hours, "late": OlympusDepth.drive_too_late_text },
			PolarDepth.ZONE: { "grace": PolarDepth.within_grace, "used": PolarDepth.cold_used, "blocks": true,
				"gem": "cold", "is_out": PolarDepth.cold_is_out, "out_reply": PolarDepth.cold_out_reply,
				"drive": PolarDepth.drive_hours, "late": PolarDepth.drive_too_late_text },
		}
	return _rows


## The zone's entry, or the Ice Caves' for a name that has none.
static func _row(zone: String) -> Dictionary:
	var rows: Dictionary = _table()
	return rows[zone] if rows.has(zone) else rows[IceDepth.ZONE]


## The Valles entry's Callable `key` for a zone whose own entry has none.
static func _call_of(zone: String, key: String) -> Callable:
	var row: Dictionary = _row(zone)
	return row[key] if row.has(key) else _table()[VallesDepth.ZONE][key]


static func is_place(place: String) -> bool:
	return place in PLACES


static func is_far(zone: String) -> bool:
	return zone in FAR_SITES


## Whether leaving `zone` at `left` is still within its own grace at `now`.
static func within_grace(zone: String, left: float, now: float) -> bool:
	var grace: Callable = _row(zone)["grace"]
	return grace.call(left, now)


## Gem benefit kind that slows exposure in `zone`, or "" if none applies.
static func gem_kind(zone: String) -> String:
	return str(_row(zone).get("gem", ""))


## The reading, 0 to 100 %, of a player in `zone` who came in at stamp `since`, at `now`.
static func used(zone: String, since: float, now: float, share: float = 0.0) -> float:
	var row: Dictionary = _row(zone)
	var effective_now: float = now
	if str(row.get("gem", "")) != "" and share > 0.0:
		effective_now = since + maxf(now - since, 0.0) * maxf(1.0 - share, 0.0)
	var reading: Callable = row["used"]
	return reading.call(since, effective_now)


## `used`, slowed by the gem in the tool `who` carries. The stored stamp never moves.
static func used_by(farm: Node, who: String, zone: String, since: float, now: float) -> float:
	return used(zone, since, now, Smithing.share(farm, who, gem_kind(zone)))


## True for a zone whose spent suit stops the host taking finds (not the Ice Caves').
static func blocks_finds(zone: String) -> bool:
	return _row(zone)["blocks"] == true


static func is_out(zone: String, reading: float) -> bool:
	var out: Callable = _call_of(zone, "is_out")
	return out.call(reading)


static func out_reply(zone: String) -> String:
	var reply: Callable = _call_of(zone, "out_reply")
	return reply.call()


## The game hours a first trip into `zone` costs (0 once visited, and for a zone that is no far site).
static func drive_hours(zone: String, visited: bool) -> float:
	var row: Dictionary = _row(zone)
	if not row.has("drive"):
		return 0.0
	var hours: Callable = row["drive"]
	return hours.call(visited)


static func drive_too_late_text(zone: String) -> String:
	var late: Callable = _call_of(zone, "late")
	return late.call()
