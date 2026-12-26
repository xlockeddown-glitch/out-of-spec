class_name Forage
extends RefCounted
## The slot, not its position, names a find. Only the day and taken slots need saving.

const REACH_M: float = 3.5
const RADIUS_M: float = 0.65
const KINDS: Dictionary[String, Dictionary] = {
	"stone": {"name": "Wind-polished stone", "item": "stone", "count": 1, "xp": 4, "night": false, "ring": false, "spots": 4},
	"packet": {"name": "Lost seed packet", "item": "seed_stock", "count": 1, "xp": 5, "night": false, "ring": false, "spots": 2},
	"pebble": {"name": "Striped pebble", "item": "stone", "count": 1, "xp": 6, "night": false, "ring": true, "spots": 8},
	"ore": {"name": "Crystal chip", "item": "crystal_ore", "count": 1, "xp": 8, "night": false, "ring": true, "spots": 1},
	"frost": {"name": "Frost flower", "item": "ice_shard", "count": 1, "xp": 10, "night": true, "ring": true, "spots": 4},
	"salt": {"name": "Salt frost flower", "item": "ice_salt", "count": 1, "xp": 12, "night": true, "ring": true, "spots": 1},
}


static func good(kind: String) -> String:
	var item: String = KINDS[kind].item
	return item if item in ["stone", "crystal_ore"] else FabRules.COLLECTIBLE_INPUT + item


static func for_day(world_seed: int, day: int) -> Array[Dictionary]:
	var ground := FarmBorders.open_ground(world_seed)
	var finds: Array[Dictionary] = []
	var side: int = ZoneDepth.draw(ZoneDepth.stream(world_seed, "forage", 0, day), 0, 4)
	for kind: String in KINDS:
		var spec: Dictionary = KINDS[kind]
		for i: int in spec.spots:
			var id: String = "%s_%d" % [kind, i]
			var base: int = ZoneDepth.stream(world_seed, id, 0, day)
			for attempt: int in 256:
				var at: Vector2 = _candidate(base, attempt, side, spec.ring)
				if not ground.is_free(at, RADIUS_M, {Terrain.cell_at(at): true}):
					continue
				if finds.any(func(other: Dictionary) -> bool: return at.distance_squared_to(other.at) < 36.0):
					continue
				finds.append({"id": id, "kind": kind, "at": at})
				break
			side = (side + 1) % 4
	return finds


## Odd coordinates put the entire piece inside one terrain cell, even on a slope.
static func _candidate(base: int, attempt: int, side: int, ring: bool) -> Vector2:
	var along: int = ZoneDepth.draw(base, attempt * 2, 78) * 2 - 77
	var across: int = ZoneDepth.draw(base, attempt * 2 + 1, 18) * 2 + 81 if ring else ZoneDepth.draw(base, attempt * 2 + 1, 78) * 2 - 77
	if side >= 2:
		across = -across
	return Vector2(along, across) if side % 2 == 0 else Vector2(across, along)


static func taken_problem(record: Variant) -> String:
	if not record is Dictionary:
		return "'forage_taken' must be a dictionary."
	if record.is_empty():
		return ""
	if record.size() != 2 or not record.get("day") is int or record.day < 0 or not record.get("ids") is Array:
		return "'forage_taken' needs a day and its finds."
	var valid: Array[String] = []
	for kind: String in KINDS:
		for i: int in KINDS[kind].spots:
			valid.append("%s_%d" % [kind, i])
	for id: Variant in record.ids:
		if not id is String or not valid.has(id):
			return "'forage_taken' holds an unknown or repeated find."
		valid.erase(id)
	return ""
