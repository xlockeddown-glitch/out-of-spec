extends RefCounted
## The Colony Mine's floor plans at depths 2 to 6 (MinePlans): the rules every map keeps, that every
## plan is drawn and passes the reachability check, that floors differ, and that an old save is safe.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const SEEDS: Array[int] = [0, 1, -17, 357, 7919, 104729, 4294967311]
const SEED: int = 357
const DAYS: int = 21
const STEPS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


func test_every_map_keeps_the_fixed_cells_and_the_rooms_rules() -> String:
	if MinePlans.PLANS.size() < 6:
		return "Only %d plans." % MinePlans.PLANS.size()
	for plan: Dictionary in MinePlans.PLANS:
		var map: Array = plan["map"]
		var where: String = "Plan %s" % plan["id"]
		if map.size() != ZoneDepth.HEIGHT or map.any(func(row: String) -> bool: return row.length() != ZoneDepth.WIDTH):
			return "%s is not 24 by 22." % where
		for y: int in ZoneDepth.HEIGHT:
			for x: int in ZoneDepth.WIDTH:
				if (x == 0 or y == 0 or x == ZoneDepth.WIDTH - 1 or y == ZoneDepth.HEIGHT - 1) and map[y][x] != "#":
					return "%s is open at the edge (%d, %d)." % [where, x, y]
		if map[15][15] != "#":
			return "%s has no rock behind the landing's sign." % where
		var fixed: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL]
		for depth: int in range(2, 7):
			fixed.append_array(ZoneDepth._kept_clear(depth))
		fixed.append_array(ZoneDepth._floor_cells(PackedStringArray(Array(map).map(func(row: String) -> String: return row.replace("#", "."))), MineDepth.LANDING))
		for cell: Vector2i in fixed:
			if map[cell.y][cell.x] != ".":
				return "%s has '%s' on the fixed cell %s." % [where, map[cell.y][cell.x], cell]
		var built: Dictionary = MinePlans.build(plan, 1, 6)
		for room: int in 3:
			var rect: Rect2i = built["rooms"][room]
			var first: Vector2i = built["mouths"][room]
			var second: Vector2i = first + (built["across"][room] as Vector2i)
			var marks: int = 0
			for row: String in map:
				marks += row.count("xyz"[room])
			if marks != 2 or not built["across"][room] in [Vector2i.RIGHT, Vector2i.DOWN]:
				return "%s's room %d has a mouth that is not two cells side by side." % [where, room]
			for y: int in ZoneDepth.HEIGHT:
				for x: int in ZoneDepth.WIDTH:
					var cell := Vector2i(x, y)
					var mark: String = map[y][x]
					var here: bool = mark == str(room) or mark == "xyz"[room]
					if rect.has_point(cell) and mark != "#" and not here:
						return "%s has '%s' inside room %d's box at %s." % [where, mark, room, cell]
					if mark != str(room):
						continue
					for step: Vector2i in STEPS:
						var next: Vector2i = cell + step
						if map[next.y][next.x] != "#" and map[next.y][next.x] != str(room) and next != first and next != second:
							return "%s's room %d opens at %s, not by its mouth." % [where, room, cell]
	return ""


func test_every_plan_is_drawn_and_none_falls_back() -> String:
	for seed_value: int in SEEDS:
		for depth: int in range(2, 7):
			var drawn: Dictionary = {}
			for day: int in DAYS:
				var data: Dictionary = MineDepth.layout(seed_value, depth, day)
				if not data.has("plan"):
					return "Seed %d depth %d day %d fell back to the old floor." % [seed_value, depth, day]
				drawn[data["plan"]] = true
			if drawn.size() != MinePlans.PLANS.size():
				return "Seed %d depth %d drew only %s." % [seed_value, depth, drawn.keys()]
	return ""


## Every plan at every depth, whatever the hash draws for its nibbles, finds and falls.
func test_every_plan_is_reachable_at_every_depth() -> String:
	for plan: Dictionary in MinePlans.PLANS:
		for depth: int in range(2, 7):
			for draw: int in 60:
				var base: int = ZoneDepth.stream(draw * 7919, MineDepth.ZONE, depth, draw)
				var dug: Dictionary = MinePlans.build(plan, base, depth)
				if MineDepth.checked_floor(dug, base, depth) != dug:
					return "Plan %s fails the check at depth %d (draw %d)." % [plan["id"], depth, draw]
				var seen: Dictionary = _reach(dug["grid"])
				for y: int in ZoneDepth.HEIGHT:
					for x: int in ZoneDepth.WIDTH:
						if dug["grid"][y][x] == "." and not seen.has(Vector2i(x, y)):
							return "Plan %s has floor at (%d, %d) nobody can reach (depth %d)." % [plan["id"], x, y, depth]
	return ""


## With every rockfall in place, the finds outside the shut rooms can all be reached.
func test_open_finds_are_reachable_past_every_rockfall() -> String:
	for seed_value: int in SEEDS:
		for depth: int in range(2, 7):
			for day: int in DAYS:
				var data: Dictionary = MineDepth.layout(seed_value, depth, day)
				var shut: Array[Vector2i] = []
				var shut_rooms: Array[int] = []
				for fall: Dictionary in data["rockfalls"]:
					shut.append(fall["cell"])
					shut.append((fall["cell"] as Vector2i) + MineDepth.across_of(data, int(fall["room"])))
					shut_rooms.append(int(fall["room"]))
				var seen: Dictionary = _reach(data["grid"], shut)
				for find: Dictionary in data["finds"]:
					if seen.has(find["cell"]) == (int(find["room"]) in shut_rooms):
						return "Seed %d depth %d day %d: find %s is on the wrong side of the rock." % [seed_value, depth, day, find["id"]]
	return ""


func test_floors_differ_from_their_neighbours_and_from_yesterday() -> String:
	for seed_value: int in SEEDS + Array(range(1000, 1040), TYPE_INT, &"", null):
		for day: int in DAYS:
			var today: Dictionary = {}
			var moved_along: Array[int] = [0, 0]
			for depth: int in range(2, 7):
				var plan: int = MinePlans.plan_index(seed_value, depth, day)
				if today.has(plan):
					return "Seed %d day %d: two depths have plan %d." % [seed_value, day, plan]
				today[plan] = true
				if plan == MinePlans.plan_index(seed_value, depth, day + 1):
					return "Seed %d depth %d repeats its plan on day %d." % [seed_value, depth, day + 1]
				for way: int in 2:
					if plan == MinePlans.plan_index(seed_value, depth + [1, -1][way], day + 1):
						moved_along[way] += 1
			if 5 in moved_along:
				return "Seed %d day %d: tomorrow is today moved one depth along." % [seed_value, day]
	return ""


func test_a_broken_plan_falls_back_to_the_old_floor() -> String:
	var base: int = ZoneDepth.stream(SEED, MineDepth.ZONE, 3, 5)
	for room: int in 3:
		var dug: Dictionary = MinePlans.build(MinePlans.PLANS[0], base, 3)
		var grid: PackedStringArray = dug["grid"]
		for cell: Vector2i in [dug["mouths"][room], dug["mouths"][room] + dug["across"][room]]:
			grid[cell.y] = grid[cell.y].substr(0, cell.x) + "#" + grid[cell.y].substr(cell.x + 1)
		dug["grid"] = grid
		var used: Dictionary = MineDepth.checked_floor(dug, base, 3)
		if used.has("plan") or used["rooms"] != MineDepth.ROOMS:
			return "A plan with room %d walled up was used." % room
		if MineDepth.finds_on(used, base, 3).size() != MineDepth.find_count():
			return "The old floor lacks finds."
	return ""


func test_dead_ends_hold_the_open_find() -> String:
	var checked: Dictionary = {}
	for depth: int in range(2, 7):
		for day: int in DAYS:
			var data: Dictionary = MineDepth.layout(SEED, depth, day)
			var nooks: Array = MinePlans.plan_of(data)["nooks"]
			var at: Vector2i = data["finds"][-1]["cell"]
			if int(data["finds"][-1]["room"]) != -1:
				return "The last find is not the open one."
			if nooks.is_empty():
				return "Plan %s has no dead end worth a look." % data["plan"]
			checked[data["plan"]] = true
			if not at in nooks or MineDepth.LANDING.has_point(at):
				return "Depth %d day %d: the open find is at %s, not in a dead end." % [depth, day, at]
	return "" if checked.size() == MinePlans.PLANS.size() else "Only the plans %s came up." % [checked.keys()]


func test_timber_track_and_sign_stand_on_floor() -> String:
	for plan: Dictionary in MinePlans.PLANS:
		for depth: int in range(2, 7):
			for draw: int in 8:
				var grid: PackedStringArray = MinePlans.build(plan, draw * 104729, depth)["grid"]
				for cell: Vector2i in MinePlans.decor_cells(plan):
					if grid[cell.y][cell.x] != ".":
						return "Plan %s has decor in rock at %s." % [plan["id"], cell]
				var sign_at: Vector2i = plan["sign"]
				if grid[sign_at.y - 1][sign_at.x] != "#":
					return "Plan %s's sign has no rock behind it." % plan["id"]
	return ""


func test_no_loose_rock_lies_on_the_timber_track_or_signs() -> String:
	var checked: int = 0
	for depth: int in range(2, 7):
		for day: int in DAYS:
			var data: Dictionary = MineDepth.layout(SEED, depth, day)
			var kept: Array[Vector2i] = MinePlans.decor_cells(MinePlans.plan_of(data))
			for prop: Dictionary in ZoneScatter.zone_props(MineDepth.ZONE, depth, SEED, day, data):
				checked += 1
				if prop["cell"] in kept:
					return "Depth %d day %d: a prop stands on the dressing at %s." % [depth, day, prop["cell"]]
	return "" if checked > 100 else "Only %d props." % checked


## A save from before the plans: the rover stands where the old floor was open and is rock now, and
## today's find, shored room, cleared air and safe charge ids are in it. All still count.
func test_an_old_save_with_the_rover_in_rock_loads_safely() -> String:
	var tried: int = 0
	var day: int = GameClock.get_day_index()
	for depth: int in range(2, 7):
		var gs: GameStateScript = GameStateScript.new()
		gs.world_seed = SEED
		var old: PackedStringArray = MineDepth.old_floor(ZoneDepth.stream(SEED, MineDepth.ZONE, depth, day))["grid"]
		var now: PackedStringArray = MineDepth.layout(SEED, depth, day)["grid"]
		for y: int in ZoneDepth.HEIGHT:
			for x: int in ZoneDepth.WIDTH:
				if old[y][x] != "." or now[y][x] == ".":
					continue
				tried += 1
				gs.rover_zone = MineDepth.ZONE
				gs.rover_depth = depth
				gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(old, Vector2i(x, y)))
				var epoch: int = gs.rover_epoch
				if not gs.settle_rover_depth(false) or gs.rover_epoch != epoch + 1:
					gs.free()
					return "Depth %d: a rover in rock at (%d, %d) was left there." % [depth, x, y]
				if not TunnelRock.holds_body_in(now, gs.parked_rover_transform(gs.TUNNEL_ROVER)):
					gs.free()
					return "Depth %d: the rover was put back into rock." % depth
		gs.free()
		# The ids are the old ones: what was taken, shored, cleared or made safe today stays so.
		var kept: Dictionary = MineDepth.layout(SEED, depth, day, ["r0", "r1", "r2"], ["a0"], ["c0", "c1"])
		for index: int in (kept["finds"] as Array).size():
			if kept["finds"][index]["id"] != "d%d_f%d" % [depth, index]:
				return "Depth %d changed a find's id." % depth
		for fall: Dictionary in kept["rockfalls"]:
			if not fall["shored"]:
				return "Depth %d forgot that room %d was shored." % [depth, fall["room"]]
		if not (kept["bad_air"] as Dictionary).is_empty() and not kept["bad_air"]["cleared"]:
			return "Depth %d forgot the cleared air." % depth
		for charge: Dictionary in kept["charges"]:
			if not charge["safe"]:
				return "Depth %d forgot a safe charge." % depth
	return "" if tried > 20 else "Only %d rovers in rock tried." % tried


func _reach(grid: PackedStringArray, walls: Array[Vector2i] = []) -> Dictionary:
	var seen: Dictionary = { ZoneDepth.START_CELL: true }
	var queue: Array[Vector2i] = [ZoneDepth.START_CELL]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step: Vector2i in STEPS:
			var next: Vector2i = cell + step
			if not seen.has(next) and not next in walls and grid[next.y][next.x] == ".":
				seen[next] = true
				queue.append(next)
	return seen
