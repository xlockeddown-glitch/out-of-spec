class_name AquiferPlans
extends RefCounted
## The Flooded Aquifer's floor plans for depths 2 to 6: basins, shores and pools, a different shape
## from floor to floor. Depth 1 keeps its old carve, and AquiferDepth falls back to its old flooded
## chambers if a plan ever fails its check.
##
## A map is read by MinePlans.build, one character a cell, with three more kinds of mark here:
##   #  rock           .  floor            w  standing water nobody can pump or cross
##   0 1 2  the floor of side rooms 0, 1 and 2
##   x y z  the two-cell mouth of rooms 0, 1 and 2 (the first in reading order holds the seal's valve)
##   a b c  the pools the pump can drain: p0 before room 2 (always deep), p1 before room 0, p2 before room 1
## Rules every map keeps (tests/test_cave_plans.gd holds them): the start, way up, hatch, lift and
## landing cells are floor; the cells west of the landing are rock (pipes run along them); a side
## room is reached only through its mouth and its pool; nothing but the room, its mouth and standing
## water lies inside a room's bounding box (an open seal floods that box); with every pool full the
## landing still joins up; with every pool dry all the floor can be reached.
## Every shape is a [PLACEHOLDER].
const PLANS: Array[Dictionary] = [
	{
		# Three round basins on narrow necks round a middle one.
		"id": &"basins",
		"map": [
			"########################",
			"#########ww2222#########",
			"########22222222########",
			"#########222222#########",
			"###########zz###########",
			"###########aa###########",
			"###########aa###########",
			"##0000####....####1111##",
			"#0ww000##......##111111#",
			"#00000xbb..ww..ccy11111#",
			"#00000xbb..ww..ccy11111#",
			"#000000##......##111ww1#",
			"##0000####....####1111##",
			"##########...###########",
			"##########...###########",
			"########.......#########",
			"########.......#########",
			"########.......#########",
			"########.......#########",
			"##########...###########",
			"##########...###########",
			"########################",
		],
		"pillars": [],
		"nooks": [],
	},
	{
		# A horseshoe of shore round a lake, with a jetty out to the middle.
		"id": &"horseshoe",
		"map": [
			"########################",
			"#00000############11111#",
			"#00000wwwwwwwwwwww11111#",
			"#00000wwwwwwwwwwww11111#",
			"###xx#www222222www#yy###",
			"###bb#www222222www#cc###",
			"###bb#www222222www#cc###",
			"##....www222222www....##",
			"#.....wwwwwzzwwwww.....#",
			"#.....wwwwwaawwwww.....#",
			"#.....wwwwwaawwwww.....#",
			"##....................##",
			"##....................##",
			"##########...###########",
			"##########...###########",
			"########.......#########",
			"########.......#########",
			"########.......#########",
			"########.......#########",
			"##########...###########",
			"##########...###########",
			"########################",
		],
		"pillars": [],
		"nooks": [],
	},
	{
		# Pools stepping up to the west and the east.
		"id": &"steps",
		"map": [
			"########################",
			"#00000############11111#",
			"#00000###ww22ww###11111#",
			"####xx###222222###yy####",
			"#ww...###222222###...ww#",
			"#ww...###222222###...ww#",
			"#...bb#####zz#####cc...#",
			"####bbwww.#aa#.wwwcc####",
			"####......#aa#......####",
			"####......#..#......####",
			"########........########",
			"########........########",
			"########........########",
			"##########...###########",
			"##########...###########",
			"########.......#########",
			"########.......#########",
			"########.......#########",
			"########.......#########",
			"##########...###########",
			"##########...###########",
			"########################",
		],
		"pillars": [],
		"nooks": [],
	},
	{
		# A delta: two channels fan out to a shore under open water.
		"id": &"delta",
		"map": [
			"########################",
			"##0###wwwwwwwwwwww###1##",
			"#000##wwwwwwwwwwww##111#",
			"#000xb............cy111#",
			"#000xb............cy111#",
			"#000##..########..##111#",
			"##0###...#2222#...###1##",
			"######...#2222#...######",
			"#######..#2222#..#######",
			"#######...#zz#...#######",
			"#######...#aa#...#######",
			"########........########",
			"########........########",
			"##########...###########",
			"##########...###########",
			"########.......#########",
			"########.......#########",
			"########.......#########",
			"########.......#########",
			"##########...###########",
			"##########...###########",
			"########################",
		],
		"pillars": [],
		"nooks": [],
	},
	{
		# A loop round a lake with an island, and a cove in each south corner.
		"id": &"island",
		"map": [
			"########################",
			"#########......#########",
			"######............######",
			"####................####",
			"###.....wwwwwwww.....###",
			"###...wwwwwwwwwwww...###",
			"##....wwww2222wwww....##",
			"##...wwwww2222wwwww...##",
			"##....wwww2222wwww....##",
			"###....wwwwzzwwww....###",
			"###.......waaw.......###",
			"###bb..............cc###",
			"###bb#............#cc###",
			"###xx####......####yy###",
			"#00000####...#####11111#",
			"#00000##.......###11111#",
			"#00000##.......###11111#",
			"#00000##.......###11111#",
			"#ww000##.......###111ww#",
			"#ww000####...#####111ww#",
			"##########...###########",
			"########################",
		],
		"pillars": [],
		"nooks": [],
	},
]

const WATER_MARK: String = "w"
const POOL_MARKS: String = "abc"
## A wall needs this many floor cells in a row before pipes or drips hang on it.
const WALL_RUN: int = 3
const WALL_SPAN: int = 4
const NORTH_WALLS: int = 5
const WEST_WALLS: int = 1

## What a plan's marks say, worked out once a plan: id -> { "water", "pools", "basins", "north", "west" }.
static var _read: Dictionary = {}


static func plan_index(world_seed: int, depth: int, day: int) -> int:
	return MinePlans.index_for(AquiferDepth.ZONE, PLANS.size(), world_seed, depth, day)


## The plan drawn for `depth` on `day`.
static func plan_for(world_seed: int, depth: int, day: int) -> Dictionary:
	return PLANS[plan_index(world_seed, depth, day)]


## The plan with this layout's id, or {} (depth 1 and the old chambers have none).
static func plan_of(layout_data: Dictionary) -> Dictionary:
	var id: StringName = layout_data.get("plan", &"")
	for plan: Dictionary in PLANS:
		if plan["id"] == id:
			return plan
	return {}


## `plan` as a floor with every pool dry: MinePlans.build's { "plan", "grid", "rooms", "mouths", ... }
## with the standing water as `w` on the grid, plus "pools" (three Rect2i, p0 first) and "basins"
## (the standing water as Rect2i slabs, biggest first).
static func build(plan: Dictionary, base: int, depth: int) -> Dictionary:
	var out: Dictionary = MinePlans.build(plan, base, depth)
	var marks: Dictionary = marks_of(plan)
	var grid: PackedStringArray = out["grid"]
	var water: Dictionary = marks["water"]
	for y: int in water:
		var row: String = grid[y]
		for x: int in water[y]:
			row[x] = WATER_MARK
		grid[y] = row
	out["grid"] = grid
	out["pools"] = marks["pools"]
	out["basins"] = marks["basins"]
	return out


## What `plan`'s map says besides floor and rock: "water" (row -> the columns of standing water),
## "pools" (Array[Rect2i]), "basins" (Array[Rect2i]), and "north" and "west", the middle cells of
## the longest straight walls (rock to the north, rock to the west) for the scene's pipes and drips.
static func marks_of(plan: Dictionary) -> Dictionary:
	var id: StringName = plan["id"]
	if _read.has(id):
		return _read[id]
	var map: Array = plan["map"]
	var water: Dictionary = {}
	var basins: Array[Rect2i] = []
	var low: Array[Vector2i] = []
	var high: Array[Vector2i] = []
	for index: int in POOL_MARKS.length():
		low.append(Vector2i(ZoneDepth.WIDTH, ZoneDepth.HEIGHT))
		high.append(Vector2i(-1, -1))
	for y: int in map.size():
		var row: String = map[y]
		var columns: Array[int] = []
		var run_from: int = -1
		for x: int in row.length() + 1:
			var mark: String = row[x] if x < row.length() else "#"
			var pool: int = POOL_MARKS.find(mark)
			if pool >= 0:
				low[pool] = low[pool].min(Vector2i(x, y))
				high[pool] = high[pool].max(Vector2i(x, y))
			if mark == WATER_MARK:
				columns.append(x)
				if run_from < 0:
					run_from = x
			elif run_from >= 0:
				_add_slab(basins, Rect2i(run_from, y, x - run_from, 1))
				run_from = -1
		if not columns.is_empty():
			water[y] = columns
	basins.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
		if a.get_area() != b.get_area():
			return a.get_area() > b.get_area()
		return a.position.y < b.position.y or (a.position.y == b.position.y and a.position.x < b.position.x))
	var pools: Array[Rect2i] = []
	for index: int in low.size():
		pools.append(Rect2i(low[index], high[index] - low[index] + Vector2i.ONE))
	var marks: Dictionary = { "water": water, "pools": pools, "basins": basins,
			"north": _walls(map, Vector2i.UP, NORTH_WALLS), "west": _walls(map, Vector2i.LEFT, WEST_WALLS) }
	_read[id] = marks
	return marks


## Adds one row of water to `slabs`, growing the slab right above it when the two line up.
static func _add_slab(slabs: Array[Rect2i], strip: Rect2i) -> void:
	for index: int in slabs.size():
		var slab: Rect2i = slabs[index]
		if slab.position.x == strip.position.x and slab.size.x == strip.size.x and slab.end.y == strip.position.y:
			slabs[index] = Rect2i(slab.position, slab.size + Vector2i(0, 1))
			return
	slabs.append(strip)


## Where to hang things on the `count` longest runs of floor with rock on `side`, longest first.
## Rows and columns from the landing down are left out: the landing has its own dressing.
static func _walls(map: Array, side: Vector2i, count: int) -> Array[Vector2i]:
	var along: Vector2i = Vector2i.RIGHT if side == Vector2i.UP else Vector2i.DOWN
	var lines: int = AquiferDepth.LANDING.position.y if side == Vector2i.UP else ZoneDepth.WIDTH
	var length: int = ZoneDepth.WIDTH if side == Vector2i.UP else AquiferDepth.LANDING.position.y
	var runs: Array = []
	for line: int in range(1, lines):
		var from: int = -1
		for step: int in length + 1:
			var cell: Vector2i = Vector2i(step, line) if side == Vector2i.UP else Vector2i(line, step)
			var wall: bool = step < length and _is_floor(map, cell) and (map[cell.y + side.y] as String)[cell.x + side.x] == "#"
			if wall and from < 0:
				from = step
			elif not wall and from >= 0:
				var long: int = step - from
				if long >= WALL_RUN:
					# A long wall is hung more than once, WALL_SPAN cells apart.
					@warning_ignore("integer_division")
					var hangs: int = maxi(long / WALL_SPAN, 1)
					for hang: int in hangs:
						@warning_ignore("integer_division")
						var back: int = long - ((2 * hang + 1) * long) / (2 * hangs)
						runs.append([long, cell - along * back])
				from = -1
	runs.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0] > b[0]
		var first: Vector2i = a[1]
		var second: Vector2i = b[1]
		return first.y < second.y or (first.y == second.y and first.x < second.x))
	var out: Array[Vector2i] = []
	for run: Array in runs.slice(0, count):
		out.append(run[1])
	return out


static func _is_floor(map: Array, cell: Vector2i) -> bool:
	return (map[cell.y] as String)[cell.x] in ".012"


## The floor cells `plan`'s pipes, drips and mineral streaks stand on, for the loose rock to keep off.
static func decor_cells(plan: Dictionary) -> Array[Vector2i]:
	var marks: Dictionary = marks_of(plan)
	var out: Array[Vector2i] = []
	for cell: Vector2i in marks["north"]:
		out.append_array([cell + Vector2i.LEFT, cell, cell + Vector2i.RIGHT])
	for cell: Vector2i in marks["west"]:
		out.append_array([cell + Vector2i.UP, cell, cell + Vector2i.DOWN])
	return out
