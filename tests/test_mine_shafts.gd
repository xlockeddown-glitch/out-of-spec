extends RefCounted

const SEEDS: Array[int] = [0, 1, -17, 7919, 104729, 4294967311]
const DAYS: Array[int] = [0, 1, 4, 17, 35, 66]
const ORIGINAL_ROOMS: Array[Rect2i] = [
	Rect2i(2, 8, 7, 5), Rect2i(15, 8, 7, 5), Rect2i(8, 1, 7, 5),
]


func test_mine_depth_one_keeps_original_carve() -> String:
	for seed_value: int in SEEDS:
		for day: int in DAYS:
			if MineDepth.layout(seed_value, 1, day)["grid"] != _original_grid(seed_value, day):
				return "Depth-one carve changed for seed %d day %d." % [seed_value, day]
	return ""


func test_mine_shafts_connect_and_keep_find_slots() -> String:
	for seed_value: int in SEEDS:
		for day: int in DAYS:
			for depth: int in range(2, 7):
				var layout: Dictionary = MineDepth.layout(seed_value, depth, day)
				var grid: PackedStringArray = layout["grid"]
				var where: String = "Seed %d depth %d day %d" % [seed_value, depth, day]
				if grid == _original_grid(seed_value, day) or grid == _original_grid(seed_value, day, depth):
					return "%s still uses the original carve." % where
				if grid != MineDepth.layout(seed_value, depth, day)["grid"]:
					return "%s has a nondeterministic shaft grid." % where
				if layout["rooms"] != ORIGINAL_ROOMS:
					return "%s changed the room slots." % where
				var seen: Dictionary = _reachable(grid)
				if seen.size() + _rock_count(grid) != 24 * 22:
					return "%s has an unreachable floor cell." % where
				var keys: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, MineDepth.LANDING.get_center()]
				keys.append_array(ZoneDepth._kept_clear(depth))
				for room: Rect2i in ORIGINAL_ROOMS:
					keys.append(room.get_center())
				for fall: Dictionary in layout["rockfalls"]:
					keys.append(fall["cell"])
				for cell: Vector2i in keys:
					if not seen.has(cell):
						return "%s cannot reach required cell %s." % [where, str(cell)]
				var finds: Array = layout["finds"]
				var find_rooms: Array[int] = [0, 0, 1, 1, 2, 2, -1]
				if finds.size() != find_rooms.size():
					return "%s changed the find count." % where
				for index: int in finds.size():
					var find: Dictionary = finds[index]
					if find["id"] != "d%d_f%d" % [depth, index] or find["room"] != find_rooms[index]:
						return "%s changed the ID or room of find %d." % [where, index]
					if not seen.has(find["cell"]):
						return "%s cannot reach find %s." % [where, find["id"]]
	return ""


func test_mine_shafts_get_more_cluttered_with_depth() -> String:
	var totals: Dictionary = {}
	for depth: int in range(2, 7):
		var rocks: int = 0
		for seed_value: int in SEEDS:
			for day: int in DAYS:
				rocks += _rock_count(MineDepth.layout(seed_value, depth, day)["grid"])
		totals[depth] = rocks
	for depth: int in range(3, 7):
		if totals[depth] < totals[2]:
			return "Depth %d has fewer rock cells on average than depth 2." % depth
	return ""


func test_mine_shafts_protocol() -> String:
	return "" if CoopSession.PROTOCOL == 83 else "Mine shafts require protocol 83."


func _rock_count(grid: PackedStringArray) -> int:
	var rocks: int = 0
	for row: String in grid:
		rocks += row.count("#")
	return rocks


func _reachable(grid: PackedStringArray) -> Dictionary:
	var start: Vector2i = ZoneDepth.START_CELL
	var seen: Dictionary = {}
	if grid[start.y][start.x] != ".":
		return seen
	var queue: Array[Vector2i] = [start]
	seen[start] = true
	var bounds := Rect2i(0, 0, grid[0].length(), grid.size())
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if bounds.has_point(next) and not seen.has(next) and grid[next.y][next.x] == ".":
				seen[next] = true
				queue.append(next)
	return seen


## The pre-slice carve, with the original room and passage bounds.
func _original_grid(seed_value: int, day: int, depth: int = 1) -> PackedStringArray:
	var base: int = ZoneDepth.stream(seed_value, "colony_mine", depth, day)
	var areas: Array[Rect2i] = ORIGINAL_ROOMS.duplicate()
	areas.append_array([
		Rect2i(8, 15, 7, 4), Rect2i(10, 13, 3, 8), Rect2i(11, 6, 2, 8),
		Rect2i(8, 9 + ZoneDepth.draw(base, 30, 2), 5, 2),
		Rect2i(11, 9 + ZoneDepth.draw(base, 31, 2), 5, 2),
	])
	var grid := PackedStringArray()
	for y: int in 22:
		var row: String = ""
		for x: int in 24:
			var tile: String = "#"
			for area: Rect2i in areas:
				if area.has_point(Vector2i(x, y)):
					tile = "."
					break
			row += tile
		grid.append(row)
	return grid
