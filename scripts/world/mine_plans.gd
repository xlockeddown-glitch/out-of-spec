class_name MinePlans
extends RefCounted
## The Colony Mine's floor plans for depths 2 to 6: big dug shapes that differ from floor to floor.
## Depth 1 keeps its old carve, and MineDepth falls back to that carve if a plan ever fails its check.
##
## A map is ZoneDepth's grid, one character a cell:
##   #  rock           .  floor            ,  a nibble in the wall, open on about half the days
##   0 1 2  the floor of side rooms 0, 1 and 2
##   x y z  the two-cell mouth of rooms 0, 1 and 2 (the first in reading order holds the marker)
## Rules every map keeps (tests/test_mine_plans.gd holds them): the start, way up, hatch, lift and
## landing cells are floor; a side room is reached only through its mouth; no corridor floor lies
## inside a side room's bounding box; cell (15, 15) is rock, behind the landing's stencil sign.
## Every shape and line of text is a [PLACEHOLDER].

## "pillars": rock left standing in the side rooms, one more a level. "timber": the cells a timber set
## spans. "rail": the cells an old track runs along. "sign": a stencil sign against the rock north of
## it. "nooks": dead ends and far pockets; the open find always lies in one of them.
const PLANS: Array[Dictionary] = [
	{
		"id": &"cavern",
		"map": [
			"########################",
			"########2222222#########",
			"#######222222222########",
			"########222zz22#########",
			"###########..###########",
			"########,.......########",
			"######............######",
			"#####..............#####",
			"#####...#.....##...#####",
			"####............#......#",
			"##.......##............#",
			"##.......###........####",
			"#####...............####",
			"####.............,.#####",
			"####..###.....###..#####",
			"###0xx0#.......#1yy1####",
			"##00000#.......#11111###",
			"#000000#.......#111111##",
			"#000000#.......#111111##",
			"##00000###...###11111###",
			"###000####...####111####",
			"########################",
		],
		"pillars": [Vector2i(3, 19), Vector2i(18, 18), Vector2i(13, 1), Vector2i(5, 18), Vector2i(20, 17), Vector2i(9, 2), Vector2i(2, 17)],
		"timber": [Rect2i(11, 14, 2, 1), Rect2i(11, 4, 2, 1), Rect2i(4, 14, 2, 1)],
		"rail": Rect2i(12, 7, 2, 5),
		"sign": Vector2i(5, 7), "title": "ROUND ROOM", "line": "ROUND TO TWO DECIMAL PLACES",
		"nooks": [Vector2i(2, 10), Vector2i(2, 11), Vector2i(22, 9), Vector2i(22, 10)],
	},
	{
		"id": &"seam",
		"map": [
			"########################",
			"#222222#########.....###",
			"#222222z..............##",
			"#222222z......,.......##",
			"##2222##..##,######...##",
			"####################...#",
			"######.........#......##",
			"###..................###",
			"#..............##..#####",
			"#.....##########1yy1####",
			"###........####1111111##",
			"###..........##1111111##",
			"###..##.......##111111##",
			"###..####....###11111###",
			"##0xx0###....####111####",
			"#000000#.......#########",
			"#000000#........########",
			"#000000#.......,########",
			"##00000#.......#########",
			"###000####...###########",
			"##########...###########",
			"########################",
		],
		"pillars": [Vector2i(19, 13), Vector2i(5, 2), Vector2i(4, 18), Vector2i(18, 11), Vector2i(3, 3), Vector2i(2, 17), Vector2i(17, 13)],
		"timber": [Rect2i(11, 14, 2, 1), Rect2i(3, 12, 2, 1), Rect2i(20, 5, 2, 1)],
		"rail": Rect2i(8, 6, 6, 2),
		"sign": Vector2i(20, 1), "title": "LONG SEAM", "line": "STRAIGHT, ON AVERAGE",
		"nooks": [Vector2i(8, 4), Vector2i(9, 4), Vector2i(1, 8), Vector2i(1, 9)],
	},
	{
		"id": &"ring",
		"map": [
			"########################",
			"########222222##########",
			"#######22222222#########",
			"########22222zz#########",
			"#############...########",
			"#######,..........######",
			"######.............#####",
			"######...######.....####",
			"#000##..#########...####",
			"#0000#....########....##",
			"#0000x....########....##",
			"#0000x..#########...####",
			"#0000##..######....#####",
			"##000##............#####",
			"########,.....,..#######",
			"########.......##11111##",
			"#######,.......y111111##",
			"#######........y1111111#",
			"########.......#1111111#",
			"##########...###111111##",
			"##########...####111####",
			"########################",
		],
		"pillars": [Vector2i(21, 18), Vector2i(9, 2), Vector2i(2, 12), Vector2i(20, 16), Vector2i(11, 2), Vector2i(2, 9), Vector2i(18, 18)],
		"timber": [Rect2i(11, 14, 2, 1), Rect2i(6, 9, 2, 1), Rect2i(18, 9, 2, 1)],
		"rail": Rect2i(9, 5, 5, 2),
		"sign": Vector2i(8, 5), "title": "RING ROAD", "line": "THE MIDDLE IS OUT OF SPEC",
		"nooks": [Vector2i(9, 9), Vector2i(9, 10), Vector2i(21, 9), Vector2i(21, 10)],
	},
	{
		"id": &"comb",
		"map": [
			"########################",
			"#000####222####,..######",
			"#000#..#222#..#..##111##",
			"#000#..#222#..#..##111##",
			"#000#..#222#..#..##111##",
			"#000#..#222#..#..##111##",
			"#000#..#222#..#..##111##",
			"#000#..#222#..#..##111##",
			"#xx##..#zz##..#..###yy##",
			"#.....................##",
			"#......................#",
			"##....##...........#...#",
			"##...#####...##..###..##",
			"##..######...##..###..##",
			"##..#####....##..###..##",
			"##..####.......#####..##",
			"##,.####.......#####..##",
			"########.......#####,.##",
			"########.......#########",
			"##########...###########",
			"##########...###########",
			"########################",
		],
		"pillars": [Vector2i(20, 4), Vector2i(9, 5), Vector2i(2, 2), Vector2i(20, 6), Vector2i(9, 2), Vector2i(2, 5), Vector2i(21, 2)],
		"timber": [Rect2i(11, 14, 2, 1), Rect2i(5, 4, 2, 1), Rect2i(15, 4, 2, 1), Rect2i(2, 13, 2, 1)],
		"rail": Rect2i(13, 9, 6, 2),
		"sign": Vector2i(5, 2), "title": "COMB GALLERIES", "line": "GAPS CHECKED. ALL GAPS.",
		"nooks": [Vector2i(12, 2), Vector2i(13, 2), Vector2i(15, 2), Vector2i(16, 2), Vector2i(2, 15), Vector2i(21, 16)],
	},
	{
		"id": &"honeycomb",
		"map": [
			"########################",
			"##222####....###########",
			"#22222##......##1111####",
			"#222222z......#111111###",
			"#222222z.....##111111###",
			"##2222##....###1yy11####",
			"##########..####..######",
			"####..###....##....#####",
			"##......#.........,#####",
			"##...............#######",
			"###....#......#######,##",
			"####..###....###...#..##",
			"###..#####..####.....###",
			"##0xx0####....#.....####",
			"#000000##...........####",
			"#000000#.......#...#####",
			"#000000#.......#########",
			"##0000##.......#########",
			"###00###.......#########",
			"##########...###########",
			"##########...###########",
			"########################",
		],
		"pillars": [Vector2i(3, 17), Vector2i(17, 3), Vector2i(4, 2), Vector2i(5, 16), Vector2i(19, 3), Vector2i(5, 4), Vector2i(3, 15)],
		"timber": [Rect2i(11, 14, 2, 1), Rect2i(3, 12, 2, 1), Rect2i(10, 6, 2, 1), Rect2i(16, 6, 2, 1)],
		"rail": Rect2i(9, 8, 5, 2),
		"sign": Vector2i(11, 1), "title": "THE POCKETS", "line": "EACH ONE THE WRONG SIZE",
		"nooks": [Vector2i(2, 8), Vector2i(2, 9), Vector2i(20, 12), Vector2i(19, 13)],
	},
	{
		"id": &"split",
		"map": [
			"########################",
			"##00000#####222222######",
			"#0000000###22222222#####",
			"#00xx000###222zz222#####",
			"###..#########..########",
			"##............,....#####",
			"#....................###",
			"#......#..............##",
			"##...................###",
			"###..###########..,#####",
			"###..############..#####",
			"##........#.........####",
			"#.....................##",
			"#............#........##",
			"##......,.....#..#######",
			"####,###.......###11####",
			"########.......#111111##",
			"#######........y1111111#",
			"########.......y111111##",
			"##########...###11111###",
			"##########...####111####",
			"########################",
		],
		"pillars": [Vector2i(17, 2), Vector2i(6, 2), Vector2i(19, 16), Vector2i(12, 2), Vector2i(3, 1), Vector2i(17, 19), Vector2i(15, 1)],
		"timber": [Rect2i(11, 14, 2, 1), Rect2i(3, 10, 2, 1), Rect2i(17, 10, 2, 1)],
		"rail": Rect2i(10, 6, 8, 2),
		"sign": Vector2i(2, 11), "title": "TWO CROSSINGS", "line": "TOLERANCE: ONE CROSSING",
		"nooks": [Vector2i(1, 6), Vector2i(1, 7), Vector2i(1, 12), Vector2i(1, 13), Vector2i(21, 7), Vector2i(21, 12), Vector2i(21, 13)],
	},
	{
		"id": &"crooked",
		"map": [
			"########################",
			"##2222####..############",
			"#222222##...,###11111###",
			"#222222z....###1111111##",
			"##22222z..#####1111111##",
			"###222##.......y111111##",
			"#########......y11111###",
			"##########.....##111####",
			"#000######....##########",
			"#0000####....#####..,###",
			"#00000##....#####...####",
			"#00000x....##.......####",
			"#00000x.........########",
			"##0000##......##########",
			"###00#####...###########",
			"########.......#########",
			"##.............####..###",
			"##..,##........##....###",
			"##..####............####",
			"###,######...####.######",
			"##########...###########",
			"########################",
		],
		"pillars": [Vector2i(18, 6), Vector2i(2, 2), Vector2i(4, 11), Vector2i(20, 4), Vector2i(3, 4), Vector2i(3, 13), Vector2i(18, 4)],
		"timber": [Rect2i(11, 14, 2, 1), Rect2i(11, 8, 2, 1), Rect2i(10, 3, 2, 1)],
		"rail": Rect2i(7, 11, 4, 2),
		"sign": Vector2i(18, 9), "title": "CROOKED SHAFT", "line": "PLUMB WHEN MEASURED",
		"nooks": [Vector2i(19, 9), Vector2i(19, 10), Vector2i(2, 18), Vector2i(3, 18), Vector2i(19, 17), Vector2i(20, 17), Vector2i(10, 1), Vector2i(11, 1)],
	},
]

## Draw tags of the Mine's stream (440 to 463 are this file's).
const NIBBLE_TAG: int = 440
const START_TAG: int = 460
const DEPTH_STEP_TAG: int = 461
const DAY_STEP_TAG: int = 462

const ROOM_MARKS: String = "012"
const MOUTH_MARKS: String = "xyz"


## Which plan `depth` has on `day`. The farm's seed picks where the cycle starts and how far it moves
## for each depth and each day. The plan count is prime and no step is 0, so no two depths share a plan
## on one day, and no depth repeats its plan the next day; the steps differ, so a day is never
## yesterday's plans moved one depth along.
static func plan_index(world_seed: int, depth: int, day: int) -> int:
	return index_for(MineDepth.ZONE, PLANS.size(), world_seed, depth, day)


## Which of `count` plans `zone` has at `depth` on `day` (the Ice Caves and the Aquifer pick theirs
## here too). With a prime `count`, depths side by side differ, a depth differs from itself the
## day before, and tomorrow is not today moved one depth along.
static func index_for(zone: String, count: int, world_seed: int, depth: int, day: int) -> int:
	var base: int = ZoneDepth.stream(world_seed, zone, 0, 0)
	var depth_step: int = 1 + ZoneDepth.draw(base, DEPTH_STEP_TAG, count - 1)
	var day_steps: Array[int] = []
	for step: int in range(1, count):
		if step != depth_step and step != count - depth_step:
			day_steps.append(step)
	var day_step: int = day_steps[ZoneDepth.draw(base, DAY_STEP_TAG, day_steps.size())]
	return posmod(ZoneDepth.draw(base, START_TAG, count) + depth * depth_step + posmod(day, count) * day_step, count)


## True when every floor cell of `grid` can be walked to from the start and every cell of `need`
## is one of them. Anything but "." is a wall (rock, and the Aquifer's standing water).
static func joined(grid: PackedStringArray, need: Array[Vector2i]) -> bool:
	var width: int = ZoneDepth.WIDTH
	var floor_count: int = 0
	for row: String in grid:
		floor_count += row.count(".")
	var start: int = ZoneDepth.START_CELL.y * width + ZoneDepth.START_CELL.x
	if grid[ZoneDepth.START_CELL.y][ZoneDepth.START_CELL.x] != ".":
		return false
	var seen := PackedByteArray()
	seen.resize(width * ZoneDepth.HEIGHT)
	seen[start] = 1
	var todo := PackedInt32Array([start])
	var head: int = 0
	while head < todo.size():
		var at: int = todo[head]
		head += 1
		var x: int = at % width
		@warning_ignore("integer_division")
		var y: int = at / width
		if x > 0 and seen[at - 1] == 0 and grid[y][x - 1] == ".":
			seen[at - 1] = 1
			todo.append(at - 1)
		if x < width - 1 and seen[at + 1] == 0 and grid[y][x + 1] == ".":
			seen[at + 1] = 1
			todo.append(at + 1)
		if y > 0 and seen[at - width] == 0 and grid[y - 1][x] == ".":
			seen[at - width] = 1
			todo.append(at - width)
		if y < ZoneDepth.HEIGHT - 1 and seen[at + width] == 0 and grid[y + 1][x] == ".":
			seen[at + width] = 1
			todo.append(at + width)
	if todo.size() != floor_count:
		return false
	for cell: Vector2i in need:
		if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= ZoneDepth.HEIGHT or seen[cell.y * width + cell.x] == 0:
			return false
	return true


## The floor of `depth` on `day`: { "plan", "grid", "rooms", "mouths", "across", "nooks" }. "mouths" has
## each room's marker cell and "across" the step to the mouth's other cell.
static func floor_for(world_seed: int, depth: int, day: int) -> Dictionary:
	return build(PLANS[plan_index(world_seed, depth, day)], ZoneDepth.stream(world_seed, MineDepth.ZONE, depth, day), depth)


static func build(plan: Dictionary, base: int, depth: int) -> Dictionary:
	var grid := PackedStringArray()
	var low: Array[Vector2i] = []
	var high: Array[Vector2i] = []
	var mouths: Array[Vector2i] = []
	var across: Array[Vector2i] = []
	for index: int in ROOM_MARKS.length():
		low.append(Vector2i(ZoneDepth.WIDTH, ZoneDepth.HEIGHT))
		high.append(Vector2i(-1, -1))
		mouths.append(Vector2i(-1, -1))
		across.append(Vector2i.ZERO)
	var pillars: Array = (plan["pillars"] as Array).slice(0, depth + 1)
	var nibbles: int = 0
	var map: Array = plan["map"]
	for y: int in map.size():
		var row: String = ""
		for x: int in (map[y] as String).length():
			var mark: String = (map[y] as String)[x]
			var cell := Vector2i(x, y)
			var room: int = maxi(ROOM_MARKS.find(mark), MOUTH_MARKS.find(mark))
			if room >= 0:
				low[room] = low[room].min(cell)
				high[room] = high[room].max(cell)
			if mark in MOUTH_MARKS:
				if mouths[room].x < 0:
					mouths[room] = cell
				else:
					across[room] = cell - mouths[room]
			var open: bool = mark != "#" and not cell in pillars
			if mark == ",":
				open = ZoneDepth.draw(base, NIBBLE_TAG + nibbles, 2) == 0
				nibbles += 1
			row += "." if open else "#"
		grid.append(row)
	var rooms: Array[Rect2i] = []
	for index: int in low.size():
		rooms.append(Rect2i(low[index], high[index] - low[index] + Vector2i.ONE))
	var nooks: Array[Vector2i] = []
	nooks.assign(plan["nooks"])
	return { "plan": plan["id"], "grid": grid, "rooms": rooms, "mouths": mouths, "across": across, "nooks": nooks }


## The plan with this id, or {} (depth 1 and the old carve have none).
static func plan_of(layout_data: Dictionary) -> Dictionary:
	var id: StringName = layout_data.get("plan", &"")
	for plan: Dictionary in PLANS:
		if plan["id"] == id:
			return plan
	return {}


## The floor cells `plan`'s timber sets, track and sign stand on.
static func decor_cells(plan: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = [plan["sign"]]
	for area: Rect2i in (plan["timber"] as Array) + [plan["rail"]]:
		for y: int in range(area.position.y, area.end.y):
			for x: int in range(area.position.x, area.end.x):
				out.append(Vector2i(x, y))
	return out


## The middle of some cells in metres, on the map the scene uses.
static func middle_of(area: Rect2i) -> Vector3:
	var blank: PackedStringArray = ZoneDepth._blank()
	return (TunnelRock.at_in(blank, area.position) + TunnelRock.at_in(blank, area.end - Vector2i.ONE)) * 0.5
