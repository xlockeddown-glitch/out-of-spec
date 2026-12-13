class_name HydroRules
extends RefCounted
## Dome hydroponic trays. Crops, treatments and every number are [PLACEHOLDER]
## (data/hydro_crops.json and the constants here).
##
## A tray holds one crop on nutrient solution. It is ready on a day and gives items
## plus hydroponics xp. Level opens more trays and crops and shortens growth (capped).
## Each treatment can be applied once per cycle; together they cut at most TEND_CUT_MAX days.

## Hydroponics level that opens tray 0, 1, 2 ... [PLACEHOLDER].
const SLOT_LEVELS: Array[int] = [1, 8, 20, 35, 50, 70]
## Growth time multiplier: 1.0 at level 1 falling to GROWTH_FLOOR at level 99 [PLACEHOLDER].
const GROWTH_FLOOR: float = 0.6
const TEND_CUT_MAX: int = 2
const MAX_LEVEL: int = 99


static func slot_count(level: int) -> int:
	var open: int = 0
	for need: int in SLOT_LEVELS:
		if level >= need:
			open += 1
	return open


static func growth_factor(level: int) -> float:
	var t: float = clampf((float(level) - 1.0) / float(MAX_LEVEL - 1), 0.0, 1.0)
	return lerpf(1.0, GROWTH_FLOOR, t)


## In-game days a crop takes for a grower of this level. Never below one day.
static func growth_days(crop: Dictionary, level: int) -> int:
	return maxi(1, ceili(float(int(crop.get("growth_days", 1))) * growth_factor(level)))


static func crop_problem(record: Dictionary) -> String:
	for field: String in ["growth_days", "yield", "min_level", "solution_cost"]:
		if not FabRules.positive_count(record.get(field)):
			return "has a bad %s." % field
	if not record.get("item") is String or (record.get("item") as String) == "":
		return "has no item."
	if not record.get("source") is String or (record.get("source") as String) == "":
		return "has no xp source."
	return ""


static func treatment_problem(record: Dictionary) -> String:
	if not FabRules.positive_count(record.get("min_level")):
		return "has a bad min_level."
	if not record.get("source") is String or (record.get("source") as String) == "":
		return "has no xp source."
	return ""


## The tray record for a slot, or {} when it is empty.
static func tray(farm: Node, slot: int) -> Dictionary:
	var held: Variant = farm.hydro_trays.get(str(slot), {})
	return held as Dictionary if held is Dictionary else {}


static func tended(record: Dictionary) -> PackedStringArray:
	var text: String = str(record.get("tends", ""))
	return PackedStringArray() if text == "" else text.split(",", false)


## Days cut from this cycle so far.
static func days_cut(record: Dictionary) -> int:
	return mini(tended(record).size(), TEND_CUT_MAX)


static func is_ready(record: Dictionary, day: int) -> bool:
	return not record.is_empty() and day >= int(record.get("ready_day", 0))


static func plant(farm: Node, slot: int, crop_id: String, player_id: String, day: int = -1) -> String:
	if day < 0:
		day = GameClock.get_day_index()
	var level: int = farm.skill_level("hydroponics", player_id)
	if slot < 0 or slot >= SLOT_LEVELS.size():
		return "No such tray."
	if slot >= slot_count(level):
		return "Tray %d needs Hydroponics %d." % [slot + 1, SLOT_LEVELS[slot]]
	if not tray(farm, slot).is_empty():
		return "That tray is already planted."
	var crop: Dictionary = DataManager.get_record(&"hydro_crops", crop_id, "crops")
	if crop.is_empty():
		return "Unknown crop."
	if level < int(crop.min_level):
		return "Requires Hydroponics %d." % int(crop.min_level)
	var cost: int = int(crop.solution_cost)
	if int(farm.credits) < cost:
		return "Nutrient solution costs %d credits." % cost
	farm.add_credits(-cost)
	var ready: int = day + growth_days(crop, level)
	farm.hydro_trays[str(slot)] = {
		"crop": crop_id, "planted_day": day, "ready_day": ready, "player": player_id, "tends": "",
	}
	farm.hydro_changed.emit()
	return ""


static func tend(farm: Node, slot: int, treatment_id: String, player_id: String, day: int = -1) -> String:
	if day < 0:
		day = GameClock.get_day_index()
	var record: Dictionary = tray(farm, slot)
	if record.is_empty():
		return "Nothing is growing there."
	if is_ready(record, day):
		return "Ready to harvest."
	var treatment: Dictionary = DataManager.get_record(&"hydro_crops", treatment_id, "treatments")
	if treatment.is_empty():
		return "Unknown treatment."
	var level: int = farm.skill_level("hydroponics", player_id)
	if level < int(treatment.min_level):
		return "Requires Hydroponics %d." % int(treatment.min_level)
	var done: PackedStringArray = tended(record)
	if treatment_id in done:
		return "Already done this cycle."
	var cut: int = 1 if done.size() < TEND_CUT_MAX else 0
	done.append(treatment_id)
	record["tends"] = ",".join(done)
	var old_ready: int = int(record.get("ready_day", 0))
	var new_ready: int = maxi(int(record.get("planted_day", 0)) + 1, old_ready - cut)
	record["ready_day"] = new_ready
	farm.hydro_trays[str(slot)] = record
	# Only a tend that really shortened the cycle trains, so tending cannot be farmed.
	if new_ready < old_ready:
		farm._award_xp(treatment.source, player_id)
	farm.hydro_changed.emit()
	return ""


static func harvest(farm: Node, slot: int, player_id: String, day: int = -1) -> String:
	if day < 0:
		day = GameClock.get_day_index()
	var record: Dictionary = tray(farm, slot)
	if record.is_empty():
		return "Nothing is growing there."
	if not is_ready(record, day):
		return "Not ready yet."
	var crop: Dictionary = DataManager.get_record(&"hydro_crops", str(record.get("crop", "")), "crops")
	farm.hydro_trays.erase(str(slot))
	if not crop.is_empty():
		var item: String = crop.item
		farm.walk_collectibles[item] = int(farm.walk_collectibles.get(item, 0)) + int(crop.yield)
		farm._award_xp(crop.source, player_id)
	farm.hydro_changed.emit()
	return ""


## Whole non-negative counts only, JSON floats included.
static func clean(value: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not value is Dictionary:
		return out
	for key: Variant in value:
		var row: Variant = value[key]
		if not key is String or not row is Dictionary:
			continue
		var fixed: Dictionary = {}
		for field: Variant in row:
			var cell: Variant = row[field]
			fixed[field] = int(cell) if (cell is float or cell is int) and typeof(cell) != TYPE_BOOL else cell
		out[key] = fixed
	return out


## Shape only. A crop or treatment id that is not in the current data still loads.
static func saved_problem(data: Dictionary) -> String:
	var held: Variant = data.get("hydro_trays", {})
	if not held is Dictionary:
		return "Invalid hydroponic trays."
	for key: Variant in held:
		var row: Variant = held[key]
		if not key is String or not row is Dictionary:
			return "Invalid hydroponic trays."
		for field: Variant in row:
			var cell: Variant = row[field]
			if not field is String:
				return "Invalid hydroponic trays."
			match field:
				"crop", "player", "tends":
					if not cell is String:
						return "Invalid hydroponic trays."
				"planted_day", "ready_day":
					if typeof(cell) == TYPE_BOOL or not WalkAreaState.is_count(cell):
						return "Invalid hydroponic trays."
		if not row.has("planted_day") or not row.has("ready_day"):
			return "Invalid hydroponic trays."
	return ""
