class_name ProspectRules
extends RefCounted
## Prospecting: what earns xp and what the level improves. Every number is [PLACEHOLDER].
##
## Each activity is one xp source in data/skills.json (prospect_<activity>) and opens at
## its level, as Part A's recipes do. xp is paid once per key per day, or once ever for
## "once" keys, so a survey repeated on the spot does not train anyone.

## Activity id -> the level it starts paying at. Matches the skills.json training table.
const ACTIVITIES: Dictionary = {
	"survey_pocket": 1, "survey_clear": 6, "dig_pocket": 11, "find_tunnels": 16,
	"rare_find": 21, "find_phobos": 26, "find_aquifer": 31, "survey_new_ground": 36,
	"find_mine": 41, "find_moon": 46, "find_ice": 51, "survey_rare": 56,
	"find_belt": 61, "find_valles": 66, "find_deep": 71, "find_olympus": 76,
	"find_polar": 81, "survey_far": 86, "find_case": 91, "find_core": 96,
}
const SOURCE_PREFIX: String = "prospect_"
const MAX_LEVEL: int = 99
## A survey reaches RANGE_M at level 1 and RANGE_M * RANGE_GAIN at level 99 [PLACEHOLDER].
const RANGE_GAIN: float = 1.5
## Chance a survey that finds a pocket also turns up a rare find [PLACEHOLDER].
const RARE_START: float = 0.04
const RARE_END: float = 0.12
## Crystal ore a rare survey find adds [PLACEHOLDER].
const RARE_ORE: int = 1
## Size of a survey block, in metres, for "new ground" [PLACEHOLDER].
const BLOCK_M: float = 20.0
## Most once-ever keys kept for one player.
const ONCE_CAP: int = 1500
const ONCE: String = "once:"
## Most clear-ground surveys that train one player in a day [PLACEHOLDER].
const CLEAR_DAILY_CAP: int = 12
## The log row for things that happen once for the whole world (the rare bonus ore).
const WORLD_LOG: String = "_world"


static func source_of(activity: String) -> String:
	return SOURCE_PREFIX + activity


static func survey_range(level: int) -> float:
	var t: float = clampf((float(level) - 1.0) / float(MAX_LEVEL - 1), 0.0, 1.0)
	return OrePocket.RANGE_M * lerpf(1.0, RANGE_GAIN, t)


static func rare_chance(level: int) -> float:
	var t: float = clampf((float(level) - 1.0) / float(MAX_LEVEL - 1), 0.0, 1.0)
	return lerpf(RARE_START, RARE_END, t)


static func block_of(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / BLOCK_M), floori(at.y / BLOCK_M))


## The same farm, block and day always roll the same, so a reload re-rolls nothing.
static func rare_roll(world_seed: int, block: Vector2i, day: int, level: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:rare:%d,%d:%d" % [world_seed, block.x, block.y, day])
	return rng.randf() < rare_chance(level)


## The activity a find in `zone` pays under, or "". A case, a core and a deep floor
## outrank the zone itself.
## `core` is true for a core the caller recognised (Ice "core"/"deep_core", a polar core,
## a Moon deep ice_core). `level` is the player's prospecting level: a special find the
## level has not reached pays under the zone's own activity instead of nothing.
static func find_activity(zone: String, kind: String, deep: bool, core: bool = false, level: int = MAX_LEVEL) -> String:
	if kind in [AquiferDepth.CASE, MineDepth.CASE] and level >= int(ACTIVITIES["find_case"]):
		return "find_case"
	if (core or kind in ["core", "deep_core"]) and level >= int(ACTIVITIES["find_core"]):
		return "find_core"
	if deep and level >= int(ACTIVITIES["find_deep"]):
		return "find_deep"
	return _zone_activity(zone)


static func _zone_activity(zone: String) -> String:
	match zone:
		ZoneDepth.ZONE:
			return "find_tunnels"
		AquiferDepth.ZONE:
			return "find_aquifer"
		MineDepth.ZONE:
			return "find_mine"
		IceDepth.ZONE:
			return "find_ice"
		VallesDepth.ZONE:
			return "find_valles"
		OlympusDepth.ZONE:
			return "find_olympus"
		PolarDepth.ZONE:
			return "find_polar"
		PhobosDepth.ZONE:
			return "find_phobos"
		MoonDepth.ZONE:
			return "find_moon"
		BeltDepth.ZONE:
			return "find_belt"
	return ""


## True the first time this key is seen today (or ever, for a once key). Writes the log.
static func mark(farm: Node, player_id: String, key: String, day: int, once: bool) -> bool:
	var mine: Dictionary = farm.prospect_log.get(player_id, {})
	var fresh: bool = true
	if once:
		var kept: String = ONCE + key
		if mine.has(kept) or _once_count(mine) >= ONCE_CAP:
			fresh = false
		else:
			mine[kept] = 0
	else:
		if int(mine.get(key, -1)) == day:
			fresh = false
		else:
			mine[key] = day
			for old: Variant in mine.keys():
				if not (old as String).begins_with(ONCE) and int(mine[old]) < day:
					mine.erase(old)
	if fresh:
		farm.prospect_log[player_id] = mine
	return fresh


static func _once_count(mine: Dictionary) -> int:
	var count: int = 0
	for key: Variant in mine:
		if (key as String).begins_with(ONCE):
			count += 1
	return count


## Clear-ground surveys that paid today for this player.
static func clear_paid_today(farm: Node, player_id: String, day: int) -> int:
	var count: int = 0
	var mine: Dictionary = farm.prospect_log.get(player_id, {})
	for key: Variant in mine:
		if (key as String).begins_with("survey_clear:") and int(mine[key]) == day:
			count += 1
	return count


## Pays the activity's xp if the player's level has reached it and the key is new. True if paid.
static func award(farm: Node, player_id: String, activity: String, key: String, day: int, once: bool = false) -> bool:
	if FarmCommands.guest or not ACTIVITIES.has(activity):
		return false
	if farm.skill_level("prospecting", player_id) < int(ACTIVITIES[activity]):
		return false
	if not mark(farm, player_id, activity + ":" + key, day, once):
		return false
	farm._award_xp(source_of(activity), player_id)
	farm.prospecting_changed.emit()
	return true


## After a survey that was not refused: pays its xp, rolls the rare find and adds the
## bonus. Returns the result with "rare" set. Writes the log before the signal.
static func on_survey(farm: Node, player_id: String, result: Dictionary, at: Vector2, day: int) -> Dictionary:
	if bool(result.get("refused", true)) or FarmCommands.guest:
		return result
	var level: int = farm.skill_level("prospecting", player_id)
	var block: Vector2i = block_of(at)
	var key: String = "%d,%d" % [block.x, block.y]
	var found: bool = bool(result.get("found", false))
	var rare: bool = false
	if found:
		# Keyed on the pocket found, not on where the player stands, so hopping between
		# blocks cannot repay the same pocket.
		var pocket: Vector2 = OrePocket.nearest(farm.world_seed, farm.found_pockets, at, farm.new_pockets, survey_range(level))
		var pocket_key: String = "%d,%d" % [roundi(pocket.x), roundi(pocket.y)] if pocket != Vector2.INF else key
		award(farm, player_id, "survey_pocket", pocket_key, day)
		if OrePocket.nearest(farm.world_seed, farm.found_pockets, at, farm.new_pockets) == Vector2.INF:
			award(farm, player_id, "survey_far", pocket_key, day, true)
		var pocket_block: Vector2i = block_of(pocket) if pocket != Vector2.INF else block
		# One roll per pocket and day for the whole world, not per player.
		if rare_roll(farm.world_seed, pocket_block, day, level) and mark(farm, WORLD_LOG, "rare_bonus:" + pocket_key, day, false):
			rare = true
			TradeRules._add(farm, "crystal_ore", RARE_ORE, player_id)
			farm.ore_changed.emit(farm.crystal_ore)
			farm.prospecting_changed.emit()  # the mark is written; sync it even if no xp follows
			award(farm, player_id, "survey_rare", pocket_key, day)
			farm._rare_find_hook("survey_rare", player_id)
	elif clear_paid_today(farm, player_id, day) < CLEAR_DAILY_CAP:
		award(farm, player_id, "survey_clear", key, day)
	award(farm, player_id, "survey_new_ground", key, day, true)
	result["rare"] = rare
	return result


## Shape only. A key that no activity uses still loads.
static func saved_problem(data: Dictionary) -> String:
	var held: Variant = data.get("prospect_log", {})
	if not held is Dictionary:
		return "Invalid prospecting log."
	for player: Variant in held:
		var rows: Variant = held[player]
		if not player is String or not rows is Dictionary:
			return "Invalid prospecting log."
		for key: Variant in rows:
			var day: Variant = rows[key]
			if not key is String or typeof(day) == TYPE_BOOL or not WalkAreaState.is_count(day):
				return "Invalid prospecting log."
	return ""
