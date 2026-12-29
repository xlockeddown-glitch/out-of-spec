extends RefCounted

const RARE: Array[String] = ["", "ironstone_vein", "quartz_seam", "quartz_seam", "banded_quartz", "citrine_pocket", "prismatic_vein"]
const DAYS: Array[int] = [0, 1, 2]


# Pre-change tube draw, three xxyy pairs per seed. Cycle the six levels and five days.
const TUBES: Array[String] = [
	"111611111104", "120511071116", "110511041108", "101611051106", "110910161107", "131412111317",
	"101112111105", "131512041208", "120710091208", "130113111105", "121013181306", "111013181212",
	"110813021208", "131612161314", "121011041206", "120111161001", "110911051007", "111511071108",
	"100511071105", "120912041303", "120911091110", "120713151216", "100810071314", "131612151314",
	"100112031304", "120912061111", "111112161105", "111013091002", "101610041108", "131711031204",
	"120713101216", "110612161208", "110812061208", "120912161318", "100412101209", "121312071314",
	"110610051004", "130412091305", "111012071111", "120912071208", "131313151207", "120311081318",
	"121012091211", "131611161204", "130712041104", "131010161004", "110712071105", "110312091206",
	"131511061208", "110412161109", "131713081111", "100413141002", "120713071208", "101113181211",
	"100313031005", "120811051108", "131711161007", "120913031109", "130713151107", "110512061208",
]


func test_tube_seams_match_the_old_draw() -> String:
	for seed_id: int in TUBES.size():
		var depth: int = 1 + seed_id % 6
		var drawn: String = ""
		for seam: Dictionary in HandMining.zone_seams(ZoneDepth.ZONE, seed_id, depth, 1 + seed_id % 5):
			var index: int = drawn.length() >> 2
			if seam.id != "d%d_seam%d" % [depth, index] or seam.node.id != ("stone_seam" if index < 2 else "smoky_quartz"):
				return "Wrong tube deposit at seed %d" % seed_id
			drawn += "%02d%02d" % [seam.cell.x, seam.cell.y]
		if drawn != TUBES[seed_id]:
			return "Tube draw at seed %d was %s, expected %s" % [seed_id, drawn, TUBES[seed_id]]
	return ""


func test_mine_seams_keep_the_passage_rules() -> String:
	var seen_plan: Dictionary = {}
	var short: int = 0
	for seed_id: int in 200:
		for depth: int in range(1, MineDepth.MAX_DEPTH + 1):
			for day: int in DAYS:
				var base: int = ZoneDepth.stream(seed_id, MineDepth.ZONE, depth, day)
				var layout: Dictionary = MineDepth.layout(seed_id, depth, day)
				if layout.has("plan"):
					seen_plan[layout.plan] = true
				var seams: Array[Dictionary] = HandMining.zone_seams(MineDepth.ZONE, seed_id, depth, day)
				var why: String = _seams_ok(seed_id, depth, day, layout, seams)
				if why != "":
					return why
				if depth > 1:
					var fallback: Dictionary = MineDepth.layout_on(MineDepth.old_floor(base), base, depth, day)
					var old: Array[Dictionary] = HandMining._mine_seams(fallback, base)
					short += int(old.size() < 3)
					why = _seams_ok(seed_id, depth, day, fallback, old)
					if why != "":
						return "Fallback " + why
	if short != 18:
		return "%d of 3000 fallback floors drew fewer than three seams" % short
	if seen_plan.size() != MinePlans.PLANS.size():
		return "Saw %d plans" % seen_plan.size()
	return ""


func test_seam_search_cost_on_crowded_and_large_floors() -> String:
	# Reachable cells are unique. In each of the four (x, y) parity groups
	# all cells are mutually legal, so at most eight cells can yield only two.
	var cluster: Array[Vector2i] = []
	for x: int in 4:
		for y: int in 2:
			cluster.append(Vector2i(x, y))
	var large: Array[Vector2i] = []
	for x: int in 32:
		for y: int in 32:
			large.append(Vector2i(x, y))
	for base: int in 256:
		var visits: Array[int] = [0, 0, 0]
		if HandMining._pick_seams(cluster.duplicate(), base, 0, visits).size() != 2:
			return "The crowded floor must yield exactly two seams."
		# Eight first picks and twelve legal pairs (three pairs of columns, four ways each).
		if visits != [8, 12, 0]:
			return "Crowded floor at seed %d visited %s candidates by depth." % [base, visits]
		# Each pick rules out at most nine cells. Above 18 the first branch must finish.
		visits.fill(0)
		if HandMining._pick_seams(large.duplicate(), base, 0, visits).size() != 3 or visits != [1, 1, 1]:
			return "Large floor at seed %d visited %s candidates by depth." % [base, visits]
	return ""


func test_shoring_does_not_move_a_seam() -> String:
	var base: int = ZoneDepth.stream(4, MineDepth.ZONE, 3, 1)
	var before: Array[Dictionary] = HandMining.zone_seams(MineDepth.ZONE, 4, 3, 1)
	var safe: Dictionary = MineDepth.layout(4, 3, 1, MineDepth.ROCKFALL_IDS, MineDepth.BAD_AIR_IDS, MineDepth.CHARGE_IDS)
	return "" if before == HandMining._mine_seams(safe, base) else "Making the mine safe moved a seam"


func _seams_ok(seed_id: int, depth: int, day: int, layout: Dictionary, seams: Array[Dictionary]) -> String:
	var where: String = "%d/%d/%d" % [seed_id, depth, day]
	if seams.size() != 3 and not (depth == 6 and not layout.has("plan") and seams.size() == 2):
		return "%d seams at %s" % [seams.size(), where]
	var grid: PackedStringArray = layout.grid
	var walls: Array[Vector2i] = []
	for fall: Dictionary in layout.rockfalls:
		walls.append(fall.cell)
		walls.append(fall.cell + MineDepth.across_of(layout, fall.room))
	var open: Dictionary = preload("res://tests/test_mine_plans.gd").new()._reach(grid, walls)
	var ban: Dictionary = ZoneDepth.ring_cells(depth, 1)
	if layout.has("plan"):
		for cell: Vector2i in MinePlans.decor_cells(MinePlans.plan_of(layout)):
			ban[cell] = true
	else:
		for cell: Vector2i in ZoneScatter.MINE_DEPTH_DECOR:
			ban[cell] = true
	ban[Vector2i(14, 15)] = true
	var keep_clear: Array[Vector2i] = []
	for item: Dictionary in layout.finds + layout.charges:
		keep_clear.append(item.cell)
	for index: int in layout.rooms.size():
		keep_clear.append(layout.mouths[index])
		keep_clear.append(layout.mouths[index] + MineDepth.across_of(layout, index))
	for index: int in seams.size():
		var seam: Dictionary = seams[index]
		var cell: Vector2i = seam.cell
		if seam.kind != "seam" or seam.id != "d%d_seam%d" % [depth, index]:
			return "Id at %s" % where
		var want: String = "stone_seam" if index < 2 else RARE[depth]
		if seam.node.id != want:
			return "Expected %s at %s" % [want, where]
		if not open.has(cell) or ban.has(cell) or MineDepth.pocket_in_reach(layout, TunnelRock.at_in(grid, cell)):
			return "Bad cell %s at %s" % [cell, where]
		for room: Rect2i in layout.rooms:
			if room.has_point(cell):
				return "In a room at %s" % where
		for other: Vector2i in keep_clear:
			if cell.distance_squared_to(other) <= 2:
				return "Neighbors at %s" % where
		keep_clear.append(cell)
		var horizontal: String = grid[cell.y][cell.x - 1] + grid[cell.y][cell.x + 1]
		var vertical: String = grid[cell.y - 1][cell.x] + grid[cell.y + 1][cell.x]
		if horizontal == "##" or vertical == "##" or horizontal + vertical == "....":
			return "Wrong passage width or missing rock at %s" % where
	return ""
