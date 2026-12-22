extends RefCounted

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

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
				var rooms: Array[Rect2i] = layout["rooms"]
				if rooms.size() != ORIGINAL_ROOMS.size():
					return "%s has %d side rooms, not three." % [where, rooms.size()]
				if rooms[0].intersects(rooms[1]) or rooms[0].intersects(rooms[2]) or rooms[1].intersects(rooms[2]):
					return "%s has side rooms that overlap." % where
				var seen: Dictionary = _reachable(grid)
				if seen.size() + _rock_count(grid) != 24 * 22:
					return "%s has an unreachable floor cell." % where
				var keys: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, MineDepth.LANDING.get_center()]
				keys.append_array(ZoneDepth._kept_clear(depth))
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
					if find_rooms[index] >= 0 and not rooms[find_rooms[index]].has_point(find["cell"]):
						return "%s has find %s outside its room." % [where, find["id"]]
	return ""


func test_mine_shafts_get_more_cluttered_with_depth() -> String:
	for seed_value: int in SEEDS:
		for day: int in DAYS:
			var last: int = -1
			for depth: int in range(2, 7):
				var layout: Dictionary = MineDepth.layout(seed_value, depth, day)
				var grid: PackedStringArray = layout["grid"]
				var map: Array = MinePlans.plan_of(layout)["map"]
				var pillars: int = 0
				for y: int in map.size():
					for x: int in (map[y] as String).length():
						if map[y][x] in "012xyz" and grid[y][x] == "#":
							pillars += 1
				if pillars != depth + 1:
					return "Depth %d has %d room pillars, not %d." % [depth, pillars, depth + 1]
				if pillars <= last:
					return "Depth %d is not more cluttered than the one above." % depth
				last = pillars
	return ""


## A rockfall still seals its room: with the unshored falls (full mouth width) as walls, the room is not reachable.
func test_mine_shafts_keep_rockfalls_sealing_rooms() -> String:
	for seed_value: int in SEEDS:
		for day: int in DAYS:
			for depth: int in range(2, 7):
				var layout: Dictionary = MineDepth.layout(seed_value, depth, day)
				var grid: PackedStringArray = layout["grid"]
				var seen: Dictionary = _reachable(grid, _fall_cells(layout))
				for fall: Dictionary in layout["rockfalls"]:
					var room: Rect2i = layout["rooms"][int(fall["room"])]
					for y: int in range(room.position.y, room.end.y):
						for x: int in range(room.position.x, room.end.x):
							if seen.has(Vector2i(x, y)):
								return "Seed %d depth %d day %d: blocked room %d is reachable around its rockfall." % [seed_value, depth, day, fall["room"]]
	return ""


## The connectivity check rejects a disconnected plan (the fallback path).
func test_mine_shafts_check_rejects_disconnected_plan() -> String:
	var layout: Dictionary = MineDepth.layout(1, 2, 3)
	var grid: PackedStringArray = layout["grid"]
	var kept: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL]
	var mouths: Array[Vector2i] = []
	for fall: Dictionary in layout["rockfalls"]:
		mouths.append(fall["cell"])
	var rooms: Array[Rect2i] = layout["rooms"]
	if not MineDepth._shafts_connected(grid, kept, mouths, layout["finds"], rooms):
		return "The check rejects a good plan."
	var sealed: PackedStringArray = grid.duplicate()
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i.ZERO]:
		var at: Vector2i = ZoneDepth.START_CELL + step
		sealed[at.y] = sealed[at.y].substr(0, at.x) + "#" + sealed[at.y].substr(at.x + 1)
	if MineDepth._shafts_connected(sealed, kept, mouths, layout["finds"], rooms):
		return "The check accepts a plan with the start walled in."
	var short_finds: Array = (layout["finds"] as Array).duplicate()
	short_finds.pop_back()
	if MineDepth._shafts_connected(grid, kept, mouths, short_finds, rooms):
		return "The check accepts a plan with a find missing."
	return ""


func _fall_cells(layout: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for fall: Dictionary in layout["rockfalls"]:
		if not fall["shored"]:
			# A mouth is two cells wide: the marker's cell and its neighbour across the passage.
			var cell: Vector2i = fall["cell"]
			cells.append(cell)
			cells.append(cell + MineDepth.across_of(layout, int(fall["room"])))
	return cells


func test_mine_shafts_protocol() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "Mine shafts require protocol %d." % ProtocolPin.EXPECTED


func _rock_count(grid: PackedStringArray) -> int:
	var rocks: int = 0
	for row: String in grid:
		rocks += row.count("#")
	return rocks


func _reachable(grid: PackedStringArray, walls: Array[Vector2i] = []) -> Dictionary:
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
			if bounds.has_point(next) and not seen.has(next) and not next in walls and grid[next.y][next.x] == ".":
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
