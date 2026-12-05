class_name BeltHazards
extends RefCounted
## The belt's hazards and the gear against them (docs/design/belt_and_outer_moons.md section 4.4,
## slice 52). Pure rules, nothing stored here: the debris cycle is a function of the clock (as
## the vents are, ZoneHazards). GameState saves the host's debris judgments and the day's
## floaters. Every number is a [PLACEHOLDER].

## One debris pass crosses each claim every PERIOD_MIN game minutes and lasts LENGTH_MIN of them.
## Claim `depth` is offset from the one above by OFFSET_MIN, so the claims are never all hit at once.
const PERIOD_MIN: int = 180
const LENGTH_MIN: int = 20
const OFFSET_MIN: int = 60

## What a knock adds to the struck instrument's drift, as a share of its MPE. The wear lands at the
## bench: the lab's next check decides what it means.
const KNOCK_WEAR_MPE: float = 0.25
## The pack instruments a knock can hit, tried from the one the hash picks.
const PACK_INSTRUMENTS: Array[String] = ["soil_probe", "field_hanging_scale"]

## The gear the outpost shop sells (Loadout.GEAR_IDS is the list a save may hold).
const SUIT_CLIP: String = "suit_clip"
const ANCHOR_LINE: String = "anchor_line"
const SHIELDED_BAG: String = "shielded_bag"
## The Outer Moons' shop sells the bag and these cleats, which stop a slide on slick ice.
const ICE_CLEATS: String = "ice_cleats"
## Credits each costs when economy.json names no price.
const GEAR_PRICE_DEFAULT: Dictionary[String, int] = { SUIT_CLIP: 10, ANCHOR_LINE: 40, SHIELDED_BAG: 60, ICE_CLEATS: 40 }

## The claim whose tether station replaces the lift (every third depth, ZoneDepth.LIFT_EVERY).
const STATION_DEPTH: int = ZoneDepth.LIFT_EVERY

## The stacks that can come loose (item ids). Quest items and gauge blocks are
## never in this list and `never_floats` says so by name: a hazard cannot undo a long search.
const DROPPABLE: Array[String] = ["crystal_ore"]
## Most floaters a claim day may hold, so a looping client cannot grow the save.
const MAX_FLOATERS: int = 24
## A floater is placed this far in (m) of a grip.
const FLOAT_OFFSET := Vector3(-1.2, 0.6, 0.0)
const MAX_POS_M: float = 200.0
const ZONE: String = BeltDepth.ZONE


# --- The debris cycle -----------------------------------------------------------

static func _minutes(days: float) -> float:
	return days * 24.0 * 60.0


## Game minutes since day 1, 06:00 at which pass `index` begins at claim `depth`.
static func pass_start_min(depth: int, index: int) -> int:
	return index * PERIOD_MIN + maxi(depth - 1, 0) * OFFSET_MIN


## True while a pass is crossing claim `depth` at `elapsed_days` (GameClock's).
static func in_pass(depth: int, elapsed_days: float) -> bool:
	if depth < 1 or not is_finite(elapsed_days) or elapsed_days < 0.0:
		return false
	var now: float = _minutes(elapsed_days) - float(pass_start_min(depth, 0))
	return now >= 0.0 and fposmod(now, float(PERIOD_MIN)) < float(LENGTH_MIN)


## The passes (by index) that crossed claim `depth` in the time from `from_days` up to `to_days`,
## oldest first: any pass that overlaps it, even by a moment.
static func passes_between(depth: int, from_days: float, to_days: float) -> Array[int]:
	var out: Array[int] = []
	if depth < 1 or not is_finite(from_days) or not is_finite(to_days) or to_days <= from_days or to_days < 0.0:
		return out
	var from_min: float = _minutes(maxf(from_days, 0.0))
	var to_min: float = _minutes(to_days)
	var offset: float = float(pass_start_min(depth, 0))
	var first: int = maxi(floori((from_min - float(LENGTH_MIN) - offset) / float(PERIOD_MIN)), 0)
	var last: int = floori((to_min - offset) / float(PERIOD_MIN))
	for index: int in range(first, last + 1):
		var start: float = float(pass_start_min(depth, index))
		if start < to_min and start + float(LENGTH_MIN) > from_min:
			out.append(index)
	return out


## Why saved debris judgments cannot load, or "" if their shape is valid.
static func judged_problem(judged: Variant, max_players: int) -> String:
	if not judged is Dictionary or judged.size() > max_players:
		return "'_debris_judged' must be a bounded dictionary of players."
	for who: Variant in judged:
		var claims: Variant = judged[who]
		if not who is String or who.is_empty() or not claims is Dictionary or claims.size() > BeltDepth.MAX_DEPTH:
			return "'_debris_judged' has a bad player or claim table."
		for depth: Variant in claims:
			if not depth is int or depth < 1 or depth > BeltDepth.MAX_DEPTH:
				return "'_debris_judged' has a depth outside the Belt's claims."
			var index: Variant = claims[depth]
			if not index is int or index < -1:
				return "'_debris_judged' has a bad pass index."
	return ""


## Keeps only passes that start today. The claim offset can put the same index on a different day.
static func prune_judged(judged: Dictionary, day: int) -> Dictionary:
	var start_min: float = _minutes(float(day - 1))
	var end_min: float = _minutes(float(day))
	var out: Dictionary = {}
	for who: String in judged:
		var claims: Dictionary = {}
		for depth: int in judged[who]:
			var index: int = judged[who][depth]
			var pass_min: float = float(index) * PERIOD_MIN + float(pass_start_min(depth, 0))
			if index >= 0 and pass_min >= start_min and pass_min < end_min:
				claims[depth] = index
		if not claims.is_empty():
			out[who] = claims
	return out


## Which pack instrument a pass tries to knock for `who`: a hash of the player and the pass, so the
## same pass picks the same one however often it is asked.
static func knock_order(who: String, depth: int, index: int) -> Array[String]:
	var first: int = absi(("%s:%d:%d" % [who, depth, index]).hash()) % PACK_INSTRUMENTS.size()
	var out: Array[String] = []
	for step: int in PACK_INSTRUMENTS.size():
		out.append(PACK_INSTRUMENTS[(first + step) % PACK_INSTRUMENTS.size()])
	return out


# --- Gear -----------------------------------------------------------------------

static func price(gear_id: String) -> int:
	return maxi(int(Shuttle.number("belt_gear_%s_credits" % gear_id, float(GEAR_PRICE_DEFAULT.get(gear_id, 0)))), 0)


## What repairing the tether station costs: x credits, y crystal ore.
static func station_cost() -> Vector2i:
	return Vector2i(maxi(int(Shuttle.number("belt_station_credits", 150.0)), 0), maxi(int(Shuttle.number("belt_station_ore", 3.0)), 0))


static func gear_name(gear_id: String) -> String:
	return Shuttle.text("belt_gear_%s_name" % gear_id)


## What a missed catch costs at claim `depth` for a player with or without the anchor line.
static func miss_cost_min(depth: int, anchored: bool) -> int:
	return DriftMotion.miss_cost_min(1 if anchored else depth)


## Why a saved loadout's `gear` can't be, or "": a list of known gear ids, none twice.
static func gear_problem(gear: Variant) -> String:
	if not gear is Array:
		return "a loadout whose gear is not a list"
	var seen: Array[String] = []
	for id: Variant in gear:
		if not id is String or not (id in Loadout.GEAR_IDS or id in Loadout.MOON_GEAR_IDS):
			return "a loadout with gear that is not for sale"
		if id in seen:
			return "a loadout with the same gear twice"
		seen.append(id)
	return ""


# --- Floaters -------------------------------------------------------------------
# The record: { "day": int, "next": int, "items": [ { "id", "zone", "depth", "item", "pos": [x, y, z] } ] }.
# `day` is the claim day every item belongs to; `next` is the serial the next one takes, so an id is
# never given twice in a day, whatever was fetched meanwhile.

## True for the items a hazard may not touch: the gauge blocks and anything a quest hands out.
static func never_floats(item_id: String) -> bool:
	return item_id.begins_with("gauge_block") or item_id.begins_with("block_") \
		or QuestEngine.has_one_use(item_id) or QuestEngine.keepsake_name(item_id) != ""


static func prune(record: Dictionary, day: int) -> Dictionary:
	if record.is_empty() or int(record.get("day", -1)) != day or not record.get("items") is Array:
		return {}
	return record.duplicate(true)


## The floaters lying in the claims on `day`: copies, oldest first.
static func today(record: Dictionary, day: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Variant in prune(record, day).get("items", []):
		if entry is Dictionary:
			out.append((entry as Dictionary).duplicate(true))
	return out


static func find(record: Dictionary, day: int, floater_id: String) -> Dictionary:
	for entry: Dictionary in today(record, day):
		if entry.get("id", "") == floater_id:
			return entry
	return {}


static func is_full(record: Dictionary, day: int) -> bool:
	return today(record, day).size() >= MAX_FLOATERS


## The record with one more floater (its id is in the returned entry's "added" key of the result's
## second element: [record, id]).
static func with_floater(record: Dictionary, day: int, depth: int, item_id: String, pos: Vector3) -> Array:
	var kept: Dictionary = prune(record, day)
	var items: Array = (kept.get("items", []) as Array).duplicate(true)
	var serial: int = int(kept.get("next", 0))
	var id: String = "fl_%d" % serial
	items.append({ "id": id, "zone": ZONE, "depth": depth, "item": item_id, "pos": [pos.x, pos.y, pos.z] })
	return [{ "day": day, "next": serial + 1, "items": items }, id]


static func without(record: Dictionary, day: int, floater_id: String) -> Dictionary:
	var kept: Dictionary = prune(record, day)
	if kept.is_empty():
		return {}
	var items: Array = []
	for entry: Variant in kept["items"]:
		if not (entry is Dictionary and (entry as Dictionary).get("id", "") == floater_id):
			items.append(entry)
	kept["items"] = items
	return kept


static func position_of(entry: Dictionary) -> Vector3:
	var pos: Variant = entry.get("pos", [])
	if not pos is Array or (pos as Array).size() != 3:
		return Vector3.ZERO
	return Vector3(float(pos[0]), float(pos[1]), float(pos[2]))


## Where a drop with serial `serial` comes to rest at claim `depth` on a day: beside one of that
## day's grips, chosen by the serial, so a walker can reach it from a grip.
static func rest_position(holds: Array, depth: int, serial: int) -> Vector3:
	if holds.is_empty():
		return Vector3.ZERO
	var pick: int = absi(("float:%d:%d" % [depth, serial]).hash()) % holds.size()
	return (holds[pick] as Vector3) + FLOAT_OFFSET


## Why a saved `floaters_today` can't be, or "". Shape only: a past day drops on load.
static func floaters_problem(record: Variant) -> String:
	if not record is Dictionary:
		return "'floaters_today' must be a dictionary."
	var dict: Dictionary = record as Dictionary
	if dict.is_empty():
		return ""
	var day: Variant = dict.get("day")
	var next: Variant = dict.get("next")
	var items: Variant = dict.get("items")
	if dict.size() != 3 or not day is int or day < 0 or not next is int or next < 0 or not items is Array:
		return "'floaters_today' is not a day, a next serial and its items."
	if (items as Array).size() > MAX_FLOATERS or next > 1000000:
		return "'floaters_today' holds too many items."
	var seen: Array[String] = []
	for entry: Variant in items:
		if not entry is Dictionary or (entry as Dictionary).size() != 5:
			return "'floaters_today' has an item that is not a floater."
		var floater: Dictionary = entry
		var id: Variant = floater.get("id")
		if not id is String or not (id as String).begins_with("fl_") or not (id as String).substr(3).is_valid_int() \
				or int((id as String).substr(3)) < 0 or int((id as String).substr(3)) >= next or id in seen:
			return "'floaters_today' has a floater with a bad or repeated id."
		seen.append(id)
		var depth: Variant = floater.get("depth")
		if floater.get("zone") != ZONE or not depth is int or depth < 1 or depth > BeltDepth.MAX_DEPTH:
			return "'floaters_today' has a floater outside the belt's claims."
		var item: Variant = floater.get("item")
		if not item is String or not item in DROPPABLE or never_floats(item):
			return "'floaters_today' has a floater that may not float."
		var pos: Variant = floater.get("pos")
		if not pos is Array or (pos as Array).size() != 3:
			return "'floaters_today' has a floater with no position."
		for axis: Variant in pos:
			if not (axis is float or axis is int) or not is_finite(float(axis)) or absf(float(axis)) > MAX_POS_M:
				return "'floaters_today' has a floater with a bad position."
	return ""
