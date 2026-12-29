class_name HydroRules
extends RefCounted
## Dome hydroponic trays. Crops, treatments and every number are [PLACEHOLDER]
## (data/hydro_crops.json and the constants here).
##
## A tray holds one crop on nutrient solution. It is ready on a day and gives items
## plus hydroponics xp. Level opens more trays and crops and shortens growth (capped).
## Each treatment can be applied once per cycle; together they cut at most TEND_CUT_MAX days.
##
## A crop or treatment may also list "needs": items taken from the farm's item store. A spice
## crop needs one of its own item, so a spice has to be found on foot once before it can be
## grown. A treatment with a "yield_bonus" adds to the harvest and cuts no days. Spices cannot be
## sold, so a bonus works on a spice crop only; otherwise it would print credits.

## Hydroponics level that opens tray 0, 1, 2 ... [PLACEHOLDER].
const SLOT_LEVELS: Array[int] = [1, 8, 20, 35, 50, 70]
## Growth time multiplier: 1.0 at level 1 falling to GROWTH_FLOOR at level 99 [PLACEHOLDER].
const GROWTH_FLOOR: float = 0.6
const TEND_CUT_MAX: int = 2
const MAX_LEVEL: int = 99
const SEED: String = "seed_stock"
## Extra Seed Stock that stands in for a spice the farm found before and has used up [PLACEHOLDER].
const REGROW_SEEDS: int = 2
const UNFOUND: String = "Unfound spice"  # [PLACEHOLDER]
const SPICE_ONLY: String = "A Nutrient Pack only helps a spice crop. You keep the pack."  # [PLACEHOLDER]
const NOT_FOUND_YET: String = "Find some on foot first, then the trays can grow more."  # [PLACEHOLDER]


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
	return _needs_problem(record)


static func treatment_problem(record: Dictionary) -> String:
	if not FabRules.positive_count(record.get("min_level")):
		return "has a bad min_level."
	if not record.get("source") is String or (record.get("source") as String) == "":
		return "has no xp source."
	if record.has("yield_bonus") and not FabRules.positive_count(record["yield_bonus"]):
		return "has a bad yield_bonus."
	return _needs_problem(record)


static func _needs_problem(record: Dictionary) -> String:
	var wanted: Variant = record.get("needs", {})
	if not wanted is Dictionary:
		return "has needs that are not a dictionary."
	for item: Variant in wanted:
		if not item is String or item == "" or not FabRules.positive_count(wanted[item]):
			return "has a bad need."
	return ""


static func item_name(item: String) -> String:
	return str(DataManager.get_value(&"items", item + "/display_name", item.capitalize()))


## True for a crop that is started from its own produce.
static func is_spice(crop: Dictionary) -> bool:
	return (crop.get("needs", {}) as Dictionary).has(crop.get("item", ""))


## True when the farm holds this item or has emptied a cache that had it, so the last pinch
## of a one-time find going into a pot never loses the spice for good.
static func was_found(farm: Node, item: String) -> bool:
	if int(farm.walk_collectibles.get(item, 0)) > 0:
		return true
	for area_id: Variant in farm.walk_areas:
		var looted: Array = (farm.walk_areas[area_id] as Dictionary).get("looted", [])
		if looted.is_empty():
			continue
		var area: WalkArea = WalkArea.get_area(str(area_id))
		if area == null:
			continue
		for cache_id: Variant in looted:
			var reward: Dictionary = area.cache_in(str(cache_id)).get("reward", {})
			if (reward.get("items", {}) as Dictionary).has(item):
				return true
	return false


## The crop's name, or UNFOUND for a spice nobody has brought back yet.
static func shown_name(farm: Node, crop: Dictionary) -> String:
	return str(crop.display_name) if not is_spice(crop) or was_found(farm, crop.item) else UNFOUND


## What a planting or treatment takes from the item store now: { item: count }. A spice that was
## found before but is all used up asks for REGROW_SEEDS more Seed Stock in its place.
static func needs(farm: Node, record: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var wanted: Dictionary = record.get("needs", {})
	for item: String in wanted:
		out[item] = int(wanted[item])
	if is_spice(record):
		var spice: String = record.item
		if int(farm.walk_collectibles.get(spice, 0)) < int(out[spice]) and was_found(farm, spice):
			out.erase(spice)
			out[SEED] = int(out.get(SEED, 0)) + REGROW_SEEDS
	return out


## "Needs 1 Seed Stock (you have 0)." for what is short, "" when all is there.
static func shortage(farm: Node, wanted: Dictionary) -> String:
	var bits: Array[String] = []
	for item: String in wanted:
		if int(farm.walk_collectibles.get(item, 0)) < int(wanted[item]):
			bits.append(_count_text(farm, item, int(wanted[item])))
	return "" if bits.is_empty() else "Needs %s." % ", ".join(bits)


static func _count_text(farm: Node, item: String, count: int) -> String:
	return "%d %s (you have %d)" % [count, item_name(item), int(farm.walk_collectibles.get(item, 0))]


static func _take(farm: Node, wanted: Dictionary) -> void:
	for item: String in wanted:
		var left: int = int(farm.walk_collectibles.get(item, 0)) - int(wanted[item])
		if left > 0:
			farm.walk_collectibles[item] = left
		else:
			farm.walk_collectibles.erase(item)


## What the tray screen says about planting `crop` [PLACEHOLDER].
static func planting_text(farm: Node, crop: Dictionary, level: int) -> String:
	if is_spice(crop) and not was_found(farm, crop.item):
		return NOT_FOUND_YET
	var bits: Array[String] = ["%s CR (you have %s)" % [SP811.integer(int(crop.solution_cost)), SP811.integer(int(farm.credits))]]
	var wanted: Dictionary = needs(farm, crop)
	for item: String in wanted:
		bits.append(_count_text(farm, item, int(wanted[item])))
	var text: String = "Needs %s." % ", ".join(bits)
	if is_spice(crop) and not wanted.has(crop.item):
		text += " You are out of %s, so it regrows from scraps with extra seed." % item_name(crop.item)
	var days: int = growth_days(crop, level)
	return text + " Ready in %d %s, gives %d." % [days, "day" if days == 1 else "days", int(crop.yield)]


## What the tray screen says about a treatment [PLACEHOLDER].
static func treatment_text(farm: Node, treatment: Dictionary) -> String:
	var bits: Array[String] = []
	var wanted: Dictionary = needs(farm, treatment)
	for item: String in wanted:
		bits.append(_count_text(farm, item, int(wanted[item])))
	var text: String = "" if bits.is_empty() else "Needs %s. " % ", ".join(bits)
	if _cuts_days(treatment):
		return text + "Can save a day. The first %d such treatments count." % TEND_CUT_MAX
	return text + "Adds %d to this harvest of a spice crop. Other crops refuse it and keep the pack." % int(treatment.yield_bonus)


static func _cuts_days(treatment: Dictionary) -> bool:
	return not treatment.has("yield_bonus")


## A yield bonus is for the spice a tray holds. The host decides here, so a guest cannot get round it.
static func _bonus_ok(record: Dictionary) -> bool:
	var crop: Dictionary = DataManager.get_record(&"hydro_crops", str(record.get("crop", "")), "crops")
	return not crop.is_empty() and is_spice(crop)


## The tray record for a slot, or {} when it is empty.
static func tray(farm: Node, slot: int) -> Dictionary:
	var held: Variant = farm.hydro_trays.get(str(slot), {})
	return held as Dictionary if held is Dictionary else {}


static func tended(record: Dictionary) -> PackedStringArray:
	var text: String = str(record.get("tends", ""))
	return PackedStringArray() if text == "" else text.split(",", false)


## Days cut from this cycle so far.
static func days_cut(record: Dictionary) -> int:
	var cuts: int = 0
	for id: String in tended(record):
		if _cuts_days(DataManager.get_record(&"hydro_crops", id, "treatments")):
			cuts += 1
	return mini(cuts, TEND_CUT_MAX)


## Extra items this cycle's treatments add to the harvest. Read from "tends", so a tray saved
## by an older build simply has none.
static func yield_bonus(record: Dictionary) -> int:
	var bonus: int = 0
	for id: String in tended(record):
		bonus += int(DataManager.get_record(&"hydro_crops", id, "treatments").get("yield_bonus", 0))
	return bonus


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
		return "Nutrient solution costs %s CR." % SP811.integer(cost)
	if is_spice(crop) and not was_found(farm, crop.item):
		return NOT_FOUND_YET
	var wanted: Dictionary = needs(farm, crop)
	var short: String = shortage(farm, wanted)
	if short != "":
		return short
	_take(farm, wanted)
	farm.add_credits(-cost)
	var ready: int = day + growth_days(crop, level)
	farm.hydro_trays[str(slot)] = {
		"crop": crop_id, "planted_day": day, "ready_day": ready, "player": player_id, "tends": "",
	}
	farm.hydro_changed.emit()
	if is_spice(crop):
		farm.offer_first(player_id)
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
	if not _cuts_days(treatment) and not _bonus_ok(record):
		return SPICE_ONLY
	var wanted: Dictionary = needs(farm, treatment)
	var short: String = shortage(farm, wanted)
	if short != "":
		return short
	_take(farm, wanted)
	var cut: int = 1 if _cuts_days(treatment) and days_cut(record) < TEND_CUT_MAX else 0
	done.append(treatment_id)
	record["tends"] = ",".join(done)
	var old_ready: int = int(record.get("ready_day", 0))
	var new_ready: int = maxi(int(record.get("planted_day", 0)) + 1, old_ready - cut)
	record["ready_day"] = new_ready
	farm.hydro_trays[str(slot)] = record
	# Only a tend that really shortened the cycle trains, so tending cannot be farmed.
	if treatment_id == "feed_nutrient_pack":
		farm._count_quest_action(player_id, "feed_nutrient_pack")
	if new_ready < old_ready:
		farm._award_xp(treatment.source, player_id)
	farm.hydro_changed.emit()
	return ""


static func harvest(farm: Node, slot: int, _player_id: String, day: int = -1) -> String:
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
		farm.walk_collectibles[item] = int(farm.walk_collectibles.get(item, 0)) + int(crop.yield) + (yield_bonus(record) if is_spice(crop) else 0)
		# Anyone can clear a ripe tray. Only a planter the farm still knows earns XP.
		var planter: String = record.get("player", "")
		if planter == farm.HOST_PLAYER_ID or planter in farm.guest_ids.values():
			farm._award_xp(crop.source, planter)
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
