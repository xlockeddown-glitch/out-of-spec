class_name Forage
extends RefCounted
## The slot, not its position, names a find. Shopping lists stay with the farm across days.

const REACH_M: float = 3.5
const RADIUS_M: float = 0.65
# One row of cell centers between -77 and 77 meters, and 18 rows from 81 to 115.
const WIDTH: int = 78
const BAND: int = 18
const KINDS: Dictionary[String, Dictionary] = {
	"stone": {"name": "Wind-polished stone", "item": "stone", "count": 1, "xp": 4, "night": false, "ring": false, "spots": 4},
	"packet": {"name": "Lost seed packet", "item": "seed_stock", "count": 1, "xp": 5, "night": false, "ring": false, "spots": 2},
	"pebble": {"name": "Striped pebble", "item": "stone", "count": 1, "xp": 6, "night": false, "ring": true, "spots": 8},
	"ore": {"name": "Crystal chip", "item": "crystal_ore", "count": 1, "xp": 8, "night": false, "ring": true, "spots": 1},
	"frost": {"name": "Frost flower", "item": "ice_shard", "count": 1, "xp": 10, "night": true, "ring": true, "spots": 4},
	"salt": {"name": "Salt frost flower", "shape": "frost", "item": "ice_salt", "count": 1, "xp": 12, "night": true, "ring": true, "spots": 1},
	"tin": {"name": "Dented tin", "item": "nutrient_pack", "count": 1, "xp": 7, "night": false, "ring": false, "spots": 3},
	"list": {"name": "Shopping list", "item": "", "count": 0, "xp": 9, "night": false, "ring": false, "spots": 1},
	"star": {"name": "Fallen star", "item": "crystal_ore", "count": 1, "xp": 14, "night": true, "ring": true, "spots": 2, "gone": "It has gone out."},
	"print": {"name": "Paw prints", "item": "", "count": 0, "xp": 2, "night": false, "ring": true, "spots": 3},
	"heap": {"name": "Burrow heap", "item": "hydro_berries", "count": 1, "xp": 14, "night": false, "ring": true, "spots": 1},
}
const TRAIL: Array[String] = ["print_0", "print_1", "print_2", "heap_0"]
const LIST_COUNT: int = 16
const FRIDGE: String = "decor_fridge_door"


static func available(kind: String, found: Array[String]) -> bool:
	return kind != "list" or found.size() < LIST_COUNT


## Rank the remaining papers by seed. Skipping a day never changes their order.
static func next_list(world_seed: int, found: Array[String]) -> String:
	var first: String = "last_word"
	var best: int = 0x100000000
	for id: StringName in DataManager.get_ids(&"shopping_lists", "lists"):
		if id == &"last_word" or String(id) in found:
			continue
		var rank: int = ZoneDepth.stream(world_seed, "list_" + String(id), 0, 0)
		if rank < best:
			first = String(id)
			best = rank
	return first


static func lists_problem(found: Array) -> String:
	var unseen: Array[StringName] = DataManager.get_ids(&"shopping_lists", "lists")
	for entry: Variant in found:
		if not entry is String:
			return "'shopping_lists' holds a name that is not text."
		var id: String = entry
		if not unseen.has(StringName(id)):
			return "'shopping_lists' holds an unknown or repeated list."
		if id == "last_word" and unseen.size() != 1:
			return "'shopping_lists' has the last list too soon."
		unseen.erase(StringName(id))
	return ""


static func good(kind: String) -> String:
	var item: String = KINDS[kind].item
	return item if item in ["", "stone", "crystal_ore"] else FabRules.COLLECTIBLE_INPUT + item


# The old finds and animal homes keep their sites. Only the new finds move aside.
# Both views and the host share the draw, but get their own rows to decorate.
static var _ground: FarmBorders.Taken
static var _day: int = -1
static var _draw: Dictionary = {}


static func for_day(world_seed: int, day: int) -> Array[Dictionary]:
	return layout(world_seed, day).finds.duplicate(true)


static func layout(world_seed: int, day: int) -> Dictionary:
	var ground := FarmBorders.open_ground(world_seed)
	if ground == _ground and day == _day:
		return _draw
	var homes: Array[Dictionary] = []
	var finds: Array[Dictionary] = []
	var side: int = ZoneDepth.draw(ZoneDepth.stream(world_seed, "forage", 0, day), 0, 4)
	for kind: String in KINDS:
		if kind == "print":
			_place_trail(ZoneDepth.stream(world_seed, "trail", 0, day), ground, finds, homes)
			continue
		if kind == "heap":
			continue
		if kind == "tin":
			homes = Meetings.place(world_seed, day, finds, ground)
		var spec: Dictionary = KINDS[kind]
		for i: int in spec.spots:
			var id: String = "%s_%d" % [kind, i]
			var base: int = ZoneDepth.stream(world_seed, id, 0, day)
			var cells: int = WIDTH * (BAND if spec.ring else WIDTH)
			var start: int = ZoneDepth.draw(base, 0, cells)
			# A stride coprime to both cell counts visits every candidate once.
			for attempt: int in cells:
				var at: Vector2 = _candidate((start + attempt * 1931) % cells, side, spec.ring)
				if not _free(at, ground, finds, homes):
					continue
				finds.append({"id": id, "kind": kind, "at": at})
				break
			side = (side + 1) % 4
	_ground = ground
	_day = day
	_draw = {"finds": finds, "homes": homes}
	return _draw


static func _free(at: Vector2, ground: FarmBorders.Taken, finds: Array[Dictionary], homes: Array[Dictionary]) -> bool:
	if not ground.is_free(at, RADIUS_M, {Terrain.cell_at(at): true}):
		return false
	for other: Dictionary in finds:
		if at.distance_squared_to(other.at) < 36.0:
			return false
	for home: Dictionary in homes:
		if at.distance_squared_to(home.at) < 64.0:
			return false
	return true


# Walk straight along one edge. Commit the row only once all four sites fit.
static func _place_trail(roll: int, ground: FarmBorders.Taken, finds: Array[Dictionary], homes: Array[Dictionary]) -> void:
	var cells: int = WIDTH * BAND
	var start: int = ZoneDepth.draw(roll, 0, cells)
	var side: int = ZoneDepth.draw(roll, 1, 4)
	for attempt: int in cells * 4:
		var edge: int = (side + attempt) % 4
		var first: Vector2 = _candidate((start + (attempt / 4) * 1931) % cells, edge, true)
		if not _free(first, ground, finds, homes):
			continue
		var axis: Vector2 = Vector2.RIGHT if edge % 2 == 0 else Vector2.DOWN
		var stride: Vector2 = axis * (10 + 2 * ZoneDepth.draw(roll, attempt + 2, 4))
		if first.dot(axis) > 0:
			stride = -stride
		var count: int = 1
		while count < TRAIL.size() and _free(first + count * stride, ground, finds, homes):
			count += 1
		if count == TRAIL.size():
			for i: int in count:
				var id: String = TRAIL[i]
				finds.append({"id": id, "kind": id.get_slice("_", 0), "at": first + i * stride, "stride": stride})
			return


static func next_track(farm: Node, finds: Array[Dictionary], taken: Array[String]) -> String:
	for find: Dictionary in finds:
		if find.id in TRAIL and find.id not in taken and not farm.forage_covered(find.at):
			return find.id
	return ""


## Odd coordinates put the entire piece inside one terrain cell, even on a slope.
static func _candidate(index: int, side: int, ring: bool) -> Vector2:
	var along: int = (index % WIDTH) * 2 - 77
	var across: int = (index / WIDTH) * 2 + (81 if ring else -77)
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
	var step: int = 0
	for id: Variant in record.ids:
		if not id is String or not valid.has(id):
			return "'forage_taken' holds an unknown or repeated find."
		if id in TRAIL:
			if id != TRAIL[step]:
				return "'forage_taken' has paw prints out of order."
			step += 1
		valid.erase(id)
	return ""
