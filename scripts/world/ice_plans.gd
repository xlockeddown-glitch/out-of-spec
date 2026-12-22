class_name IcePlans
extends RefCounted
## The Ice Caves' floor plans for depths 2 to 4: cracks, rings and fingers in the ice, a different
## shape from floor to floor. Depth 1 keeps its old carve, and IceDepth falls back to its old
## caverns if a plan ever fails its check.
##
## A map is read by MinePlans.build, one character a cell:
##   #  ice           .  floor            ,  a nibble in the wall, open on about half the days
##   0 1 2  the floor of chambers 0, 1 and 2, where the finds lie
## Rules every map keeps (tests/test_cave_plans.gd holds them): the start, way up, hatch, lift and
## landing cells are floor; the cells west and east of the landing are ice (the frozen probe and
## the drill rack stand against them); the middle of each chamber is floor (a lamp hangs there).
## "pillars": ice columns left standing, one more a level. Every shape is a [PLACEHOLDER].
const PLANS: Array[Dictionary] = [
	{
		# One long crack from corner to corner, with two spurs.
		"id": &"crevasse",
		"map": [
			"########################",
			"########################",
			"###################1111#",
			"##################11111#",
			"#####22##########.11111#",
			"####2222########....####",
			"#####222.#####.....#####",
			"######....####....######",
			"#######....#......######",
			"########...........#####",
			"#########.....##....####",
			"#########.....###....###",
			"########....######...###",
			"#######......###########",
			"######.......###########",
			"####...#.......#########",
			"####00.#.......#########",
			"##0000##.......#########",
			"##0000##.......#########",
			"##0000####...###########",
			"##########...###########",
			"########################",
		],
		"pillars": [Vector2i(11, 10), Vector2i(16, 6), Vector2i(3, 17), Vector2i(21, 4), Vector2i(13, 8)],
		"nooks": [],
	},
	{
		# A ring round a frozen pillar, and a crack down to each south corner.
		"id": &"pillar",
		"map": [
			"########################",
			"###########22###########",
			"##########2222##########",
			"########.222222.########",
			"######............######",
			"#####.....####.....#####",
			"###.....########.....###",
			"##....############....##",
			"###.....########.....###",
			"#####.....####.....#####",
			"####................####",
			"####..##........##..####",
			"###...####....####...###",
			"###...####...#####...###",
			"##...#####...######...##",
			"##000###.......####111##",
			"##000###.......####111##",
			"##0000##.......###11111#",
			"##0000##.......###11111#",
			"###00#####...######111##",
			"##########...###########",
			"########################",
		],
		"pillars": [Vector2i(8, 10), Vector2i(15, 10), Vector2i(11, 4), Vector2i(3, 17), Vector2i(21, 18)],
		"nooks": [],
	},
	{
		# A wide hall with thin cracks off both sides.
		"id": &"hall",
		"map": [
			"########################",
			"###0####################",
			"#00000###......#####22##",
			"#00000.........###22222#",
			"##0000............22222#",
			"#######...........22####",
			"#########........#######",
			"#########......#########",
			"#########......#########",
			"########.......#########",
			"#####...........########",
			"####..............######",
			"##.....##...........####",
			"##....####...###.....###",
			"##########...#####...###",
			"########.......####..###",
			"########.......####11###",
			"########.......###1111##",
			"########.......###1111##",
			"##########...#####1111##",
			"##########...###########",
			"########################",
		],
		"pillars": [Vector2i(10, 4), Vector2i(13, 4), Vector2i(10, 8), Vector2i(13, 8), Vector2i(11, 6)],
		"nooks": [],
	},
	{
		# A square spiral that winds in to its middle.
		"id": &"spiral",
		"map": [
			"########################",
			"#0000.................##",
			"#0000.................##",
			"#0000###############..##",
			"##..##.......22222##..##",
			"##..##.......22222##..##",
			"##..##..#####22222##..##",
			"##..##..###########1111#",
			"##..##.............1111#",
			"##..##.............1111#",
			"##..####,##########1111#",
			"##...........###########",
			"##...........###########",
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
		# A fan of five fingers off one palm.
		"id": &"fingers",
		"map": [
			"########################",
			"######..###22###..######",
			"##0##....#2222#....##1##",
			"#000##..###22###..##111#",
			"#000##...##..##...##111#",
			"#000##...##..##...##111#",
			"##....#..##..##..#....##",
			"##....#..##..##..#....##",
			"####......#..#......####",
			"####......#..#......####",
			"#####..............#####",
			"######............######",
			"######............######",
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
		"pillars": [Vector2i(8, 11), Vector2i(15, 11), Vector2i(11, 11), Vector2i(1, 4), Vector2i(22, 4)],
		"nooks": [],
	},
]


static func plan_index(world_seed: int, depth: int, day: int) -> int:
	return MinePlans.index_for(IceDepth.ZONE, PLANS.size(), world_seed, depth, day)


## The plan drawn for `depth` on `day`.
static func plan_for(world_seed: int, depth: int, day: int) -> Dictionary:
	return PLANS[plan_index(world_seed, depth, day)]


## The plan with this layout's id, or {} (depth 1 and the old caverns have none).
static func plan_of(layout_data: Dictionary) -> Dictionary:
	var id: StringName = layout_data.get("plan", &"")
	for plan: Dictionary in PLANS:
		if plan["id"] == id:
			return plan
	return {}
