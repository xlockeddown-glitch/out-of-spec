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
	"dew": {"name": "Dew pearl", "item": "hydro_greens", "count": 1, "xp": 4, "night": false, "ring": false, "spots": 3},
}
const DRY_HOUR: float = 8.0
const TRAIL: Array[String] = ["print_0", "print_1", "print_2", "heap_0"]
const LIST_COUNT: int = 16
const FRIDGE: String = "decor_fridge_door"


# Compare elapsed days so rounding an exact 08:00 back to hours cannot extend the window.
static func dew_morning() -> int:
	var day: int = GameClock.get_day_index()
	if GameClock.elapsed_days < GameClock.elapsed_at_hour(day, DRY_HOUR):
		return day
	var dawn: float = DataManager.get_number(&"day_night", "dawn_hour", 4.5)
	return day + 1 if GameClock.elapsed_days >= GameClock.elapsed_at_hour(day, dawn) else -1


static func early_dew() -> bool:
	return dew_morning() > GameClock.get_day_index()


# One morning spans two farm days. Carry just the picks made before the turn.
static func prune(record: Dictionary, day: int) -> Dictionary:
	if record.get("day") != day - 1:
		return PhobosDepth.prune(record, day)
	if not record.get("ids") is Array:
		return {}
	var carried: Array[String] = []
	for id: Variant in record.ids:
		if id is String and id.begins_with("early_dew_"):
			carried.append(id.trim_prefix("early_"))
	return {} if carried.is_empty() else {"day": day, "ids": carried}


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
static var _sites: Dictionary[int, Dictionary] = {}
static var _morning: int = -1
static var _pearls: Array[Dictionary] = []


static func for_day(world_seed: int, day: int) -> Array[Dictionary]:
	return layout(world_seed, day).finds.duplicate(true)


static func current(world_seed: int) -> Dictionary:
	return layout(world_seed, GameClock.get_day_index(), early_dew())


# Check both days' sites so the same leaves can stay put across the turn. The result shares the
# cached homes and rows, which are read-only: duplicate(true) before changing anything.
static func layout(world_seed: int, day: int, early: bool = false) -> Dictionary:
	var ground := FarmBorders.open_ground(world_seed)
	var morning: int = day + int(early)
	if ground != _ground:
		_ground = ground
		_sites.clear()
	if morning != _morning or _sites.is_empty():
		_morning = morning
		for old: int in _sites.keys():
			if old < morning - 1 or old > morning:
				_sites.erase(old)
		for d: int in [morning - 1, morning]:
			if not _sites.has(d):
				_sites[d] = _place(world_seed, d, ground)
		var before: Dictionary = _sites[morning - 1]
		var after: Dictionary = _sites[morning]
		var occupied: Array[Dictionary] = before.finds + after.finds
		var homes: Array[Dictionary] = before.homes + after.homes
		var side: int = ZoneDepth.draw(ZoneDepth.stream(world_seed, "dew", 0, morning), 0, 4)
		var start: int = occupied.size()
		_scatter(world_seed, morning, "dew", side, ground, occupied, homes)
		_pearls = occupied.slice(start)
		for pearl: Dictionary in _pearls:
			pearl.make_read_only()
		_pearls.make_read_only()
	var today: Dictionary = _sites[day]
	return {"finds": today.finds + _pearls, "homes": today.homes}


static func _place(world_seed: int, day: int, ground: FarmBorders.Taken) -> Dictionary:
	var homes: Array[Dictionary] = []
	var finds: Array[Dictionary] = []
	var side: int = ZoneDepth.draw(ZoneDepth.stream(world_seed, "forage", 0, day), 0, 4)
	for kind: String in KINDS:
		if kind in ["print", "heap", "dew"]:
			continue
		if kind == "tin":
			homes = Meetings.place(world_seed, day, finds, ground)
		side = _scatter(world_seed, day, kind, side, ground, finds, homes)
	_place_trail(ZoneDepth.stream(world_seed, "trail", 0, day), ground, finds, homes)
	for row: Dictionary in finds + homes:
		row.make_read_only()
	finds.make_read_only()
	homes.make_read_only()
	return {"finds": finds, "homes": homes}


static func _scatter(world_seed: int, day: int, kind: String, side: int, ground: FarmBorders.Taken, finds: Array[Dictionary], homes: Array[Dictionary]) -> int:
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
	return side


static func _free(at: Vector2, ground: FarmBorders.Taken, finds: Array[Dictionary], homes: Array[Dictionary]) -> bool:
	if GameState.Castles.by_sand(at) or GolfCart.SITE.has_point(Terrain.cell_at(at)) or not ground.is_free(at, RADIUS_M, {Terrain.cell_at(at): true}):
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
		if first.dot(axis) > 0:
			axis = -axis
		var row: Array[Vector2] = [first]
		var offset: int = ZoneDepth.draw(roll, attempt + 2, 4)
		for step: int in TRAIL.size() - 1:
			# A stone in the way? Try a longer or shorter hop on the same line.
			for hop: int in 4:
				var at: Vector2 = row[-1] + axis * (10 + 2 * ((offset + hop) % 4))
				if _free(at, ground, finds, homes):
					row.append(at)
					break
			if row.size() == step + 1:
				break
		if row.size() == TRAIL.size():
			for i: int in row.size():
				var id: String = TRAIL[i]
				finds.append({"id": id, "kind": id.get_slice("_", 0), "at": row[i], "stride": axis})
			return


static func next_track(farm: Node, finds: Array[Dictionary], taken: Array[String]) -> String:
	for find: Dictionary in finds:
		if find.id not in TRAIL or find.id in taken or farm.forage_covered(find.at):
			continue
		if find.kind != "print" or _can_reach_print(farm, find.at):
			return find.id
	return ""


## A fence can leave the print's own cell clear. Check the farm's open routes,
## including places close enough to pick it up from the other side.
static func _can_reach_print(farm: Node, at: Vector2) -> bool:
	if farm.structures.is_empty() and farm.stone_pieces.is_empty():
		return true
	var paths := SurveyNails.walking_paths(farm)
	if Terrain.cell_at(at) in paths:
		return true
	var low := Terrain.cell_at(at - Vector2.ONE * REACH_M)
	var high := Terrain.cell_at(at + Vector2.ONE * REACH_M)
	var inset := Vector2.ONE * Walker.RADIUS_M
	for z: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			var cell := Vector2i(x, z)
			if cell in paths:
				var corner := Vector2(cell) * Terrain.CELL_M
				var nearest := at.clamp(corner + inset, corner + Vector2.ONE * Terrain.CELL_M - inset)
				if nearest.distance_to(at) <= REACH_M:
					return true
	return false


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
			if kind == "dew":
				valid.append("early_dew_%d" % i)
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
