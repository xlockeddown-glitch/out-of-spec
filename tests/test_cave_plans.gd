extends RefCounted
## The Ice Caves' and the Flooded Aquifer's floor plans below depth 1 (IcePlans, AquiferPlans): the
## rules every map keeps, that every plan is drawn and passes its check, that everything on a floor
## can be reached, that floors differ, that the two zones can be told apart, and that an old save
## is safe.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const SEEDS: Array[int] = [0, 1, -17, 357, 7919, 104729, 4294967311]
const SEED: int = 357
const DAYS: int = 21
const STEPS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
## The room each pool stands before: p0 before room 2, p1 before room 0, p2 before room 1.
const POOL_ROOM: Array[int] = [2, 0, 1]
## Two outlines count as different shapes when at least this many of the 528 cells differ.
const DIFFERENT_CELLS: int = 60


func test_every_map_keeps_the_fixed_cells_and_the_rooms_rules() -> String:
	for zone: String in [IceDepth.ZONE, AquiferDepth.ZONE]:
		var ice: bool = zone == IceDepth.ZONE
		var plans: Array[Dictionary] = IcePlans.PLANS if ice else AquiferPlans.PLANS
		if plans.size() < 5:
			return "%s has only %d plans." % [zone, plans.size()]
		var ids: Dictionary = {}
		for plan: Dictionary in plans:
			var name: String = "%s plan %s" % [zone, plan["id"]]
			if ids.has(plan["id"]):
				return "%s: the id is used twice." % name
			ids[plan["id"]] = true
			var map: Array = plan["map"]
			if map.size() != ZoneDepth.HEIGHT:
				return "%s has %d rows." % [name, map.size()]
			var marks: Dictionary = {}
			for y: int in ZoneDepth.HEIGHT:
				var row: String = map[y]
				if row.length() != ZoneDepth.WIDTH:
					return "%s row %d is %d wide." % [name, y, row.length()]
				for x: int in ZoneDepth.WIDTH:
					marks[row[x]] = int(marks.get(row[x], 0)) + 1
					var edge: bool = x == 0 or y == 0 or x == ZoneDepth.WIDTH - 1 or y == ZoneDepth.HEIGHT - 1
					if edge and row[x] != "#":
						return "%s is open at the edge (%d, %d)." % [name, x, y]
			var allowed: String = "#.,012" if ice else "#.,012xyzabcw"
			for mark: String in marks:
				if not mark in allowed:
					return "%s has a mark '%s' its zone does not use." % [name, mark]
			for mark: String in "012" if ice else "012xyzabcw":
				if not marks.has(mark):
					return "%s has no '%s'." % [name, mark]
			for depth: int in range(2, ZoneDepth.max_depth_of(zone) + 1):
				for cell: Vector2i in ZoneDepth._kept_clear(depth):
					if map[cell.y][cell.x] != ".":
						return "%s: the kept cell %s is not plain floor." % [name, cell]
			var landing: Rect2i = ZoneDepth.LANDING
			for y: int in range(landing.position.y, landing.end.y):
				for x: int in range(landing.position.x, landing.end.x):
					if map[y][x] != ".":
						return "%s: the landing is not plain floor at (%d, %d)." % [name, x, y]
				# The probe, the drill rack and the pipes stand against the landing's side walls.
				if map[y][landing.position.x - 1] != "#" or (ice and map[y][landing.end.x] != "#"):
					return "%s: the landing has no side wall on row %d." % [name, y]
			for pillar: Vector2i in plan["pillars"]:
				if map[pillar.y][pillar.x] == "#" or landing.grow(1).has_point(pillar):
					return "%s: the pillar at %s is not on floor away from the landing." % [name, pillar]
			var drawn: Dictionary = MinePlans.build(plan, 0, ZoneDepth.max_depth_of(zone))
			var rooms: Array[Rect2i] = drawn["rooms"]
			if rooms.size() != 3:
				return "%s has %d rooms." % [name, rooms.size()]
			for index: int in rooms.size():
				var room: Rect2i = rooms[index]
				var middle: Vector2i = room.get_center()
				if drawn["grid"][middle.y][middle.x] != ".":
					return "%s: the middle of room %d is rock (a lamp hangs there)." % [name, index]
				if ZoneDepth._floor_cells(drawn["grid"], room).size() < 6:
					return "%s: room %d is too small for its finds." % [name, index]
				if ice:
					continue
				# An open seal floods the whole box: nothing but the room and its own water is in it.
				for y: int in range(room.position.y, room.end.y):
					for x: int in range(room.position.x, room.end.x):
						if not map[y][x] in "#w" + str(index) + "xyz"[index]:
							return "%s: room %d's box holds '%s' at (%d, %d)." % [name, index, map[y][x], x, y]
	return ""


func test_every_plan_is_drawn_and_none_falls_back() -> String:
	for zone: String in [IceDepth.ZONE, AquiferDepth.ZONE]:
		var count: int = _plans(zone).size()
		for seed_value: int in SEEDS:
			var drawn: Dictionary = {}
			for depth: int in range(2, ZoneDepth.max_depth_of(zone) + 1):
				for day: int in DAYS:
					var data: Dictionary = _layout(zone, seed_value, depth, day)
					if not data.has("plan"):
						return "%s seed %d depth %d day %d fell back to the old floor." % [zone, seed_value, depth, day]
					drawn[data["plan"]] = true
			if drawn.size() != count:
				return "%s seed %d drew only %s." % [zone, seed_value, drawn.keys()]
		if _layout(zone, SEED, 1, 3).has("plan"):
			return "%s depth 1 is drawn from a plan." % zone
	return ""


## Every Ice plan at every depth, whatever the hash draws for its nibbles and finds.
func test_every_ice_plan_is_reachable_at_every_depth() -> String:
	for plan: Dictionary in IcePlans.PLANS:
		for depth: int in range(2, IceDepth.MAX_DEPTH + 1):
			for day: int in DAYS:
				var data: Dictionary = IceDepth.planned_floor(plan, SEEDS[day % SEEDS.size()], depth, day)
				var name: String = "Ice plan %s depth %d day %d" % [plan["id"], depth, day]
				if data.is_empty():
					return "%s fails its check." % name
				var grid: PackedStringArray = data["grid"]
				var seen: Dictionary = _reach(grid)
				for y: int in ZoneDepth.HEIGHT:
					for x: int in ZoneDepth.WIDTH:
						if grid[y][x] == "." and not seen.has(Vector2i(x, y)):
							return "%s: the floor at (%d, %d) can't be reached." % [name, x, y]
				for cell: Vector2i in ZoneDepth._kept_clear(depth):
					if not seen.has(cell):
						return "%s: %s can't be reached." % [name, cell]
				var problem: String = _finds_problem(data, seen, IceDepth.find_count(), depth)
				if problem != "":
					return "%s: %s" % [name, problem]
	return ""


## Every Aquifer plan at every depth. With the pools as they stand the landing and its ways up and
## down join up, and a deep pool cuts off its own room and no other; pumped dry, everything joins.
func test_every_aquifer_plan_is_reachable_and_its_pools_guard_their_rooms() -> String:
	var cut_off: int = 0
	for plan: Dictionary in AquiferPlans.PLANS:
		for depth: int in range(2, AquiferDepth.MAX_DEPTH + 1):
			var all_dry: Array[String] = []
			for id: String in AquiferDepth.POOL_IDS:
				all_dry.append(AquiferDepth.storage_id(depth, id))
			for day: int in DAYS:
				var seed_value: int = SEEDS[day % SEEDS.size()]
				var name: String = "Aquifer plan %s depth %d day %d" % [plan["id"], depth, day]
				var wet: Dictionary = AquiferDepth.planned_floor(plan, seed_value, depth, day)
				var dry: Dictionary = AquiferDepth.planned_floor(plan, seed_value, depth, day, all_dry)
				if wet.is_empty() or dry.is_empty():
					return "%s fails its check." % name
				if wet["finds"] != dry["finds"] or wet["rooms"] != dry["rooms"]:
					return "%s: pumping moved the finds or the rooms." % name
				var dry_grid: PackedStringArray = dry["grid"]
				var seen: Dictionary = _reach(dry_grid)
				for y: int in ZoneDepth.HEIGHT:
					for x: int in ZoneDepth.WIDTH:
						if dry_grid[y][x] == "." and not seen.has(Vector2i(x, y)):
							return "%s: pumped dry, the floor at (%d, %d) can't be reached." % [name, x, y]
				var problem: String = _finds_problem(dry, seen, AquiferDepth.find_count(), depth)
				if problem != "":
					return "%s: %s" % [name, problem]
				var seals: Array = dry["seals"]
				if seals.size() != 1 or not seen.has(seals[0]["cell"]):
					return "%s: the seal's valve can't be reached." % name
				var rooms: Array[Rect2i] = dry["rooms"]
				if not rooms[seals[0]["room"]].has_point(seals[0]["cell"]):
					return "%s: the valve is outside the room it floods." % name
				var standing: Dictionary = _reach(wet["grid"])
				for cell: Vector2i in ZoneDepth._kept_clear(depth) + [AquiferDepth.LANDING.get_center()]:
					if not standing.has(cell):
						return "%s: with the pools full %s can't be reached." % [name, cell]
				var pools: Array = wet["pools"]
				if pools.size() != 3 or not AquiferDepth.is_deep(pools[0]):
					return "%s: there are not three pools with p0 deep." % name
				for index: int in pools.size():
					var pool: Dictionary = pools[index]
					var rect: Rect2i = pool["rect"]
					if rect.size.x < 1 or rect.size.y < 1:
						return "%s: pool %s has no cells." % [name, pool["id"]]
					var deep: bool = AquiferDepth.is_deep(pool)
					for y: int in range(rect.position.y, rect.end.y):
						for x: int in range(rect.position.x, rect.end.x):
							if plan["map"][y][x] != "abc"[index]:
								return "%s: pool %s is not a full box of its own mark." % [name, pool["id"]]
							if (wet["grid"][y][x] == "w") != deep or dry_grid[y][x] != ".":
								return "%s: pool %s stands wrong at (%d, %d)." % [name, pool["id"], x, y]
					var room: Rect2i = rooms[POOL_ROOM[index]]
					if standing.has(room.get_center()) == deep:
						return "%s: pool %s (deep: %s) does not decide the way into room %d." % [name, pool["id"], deep, POOL_ROOM[index]]
					cut_off += int(deep)
				for basin: Rect2i in wet["basins"]:
					for y: int in range(basin.position.y, basin.end.y):
						for x: int in range(basin.position.x, basin.end.x):
							if dry_grid[y][x] != "w":
								return "%s: a basin lies over (%d, %d), which is not standing water." % [name, x, y]
	return "" if cut_off > 100 else "Only %d deep pools were tried." % cut_off


func test_floors_differ_from_their_neighbours_and_from_yesterday() -> String:
	for zone: String in [IceDepth.ZONE, AquiferDepth.ZONE]:
		var ice: bool = zone == IceDepth.ZONE
		for seed_value: int in SEEDS + Array(range(1000, 1040), TYPE_INT, &"", null):
			for day: int in DAYS:
				var today: Dictionary = {}
				for depth: int in range(2, ZoneDepth.max_depth_of(zone) + 1):
					var plan: int = IcePlans.plan_index(seed_value, depth, day) if ice else AquiferPlans.plan_index(seed_value, depth, day)
					var next_day: int = IcePlans.plan_index(seed_value, depth, day + 1) if ice else AquiferPlans.plan_index(seed_value, depth, day + 1)
					if today.has(plan):
						return "%s seed %d day %d: two depths have plan %d." % [zone, seed_value, day, plan]
					today[plan] = true
					if plan == next_day:
						return "%s seed %d depth %d repeats its plan on day %d." % [zone, seed_value, depth, day + 1]
	return ""


## Outlines alone: no two of the ten plans are near the same shape, and only the Aquifer's have
## water, pools and room mouths drawn in.
func test_the_two_zones_and_all_ten_plans_have_their_own_shapes() -> String:
	var outlines: Dictionary = {}
	for zone: String in [IceDepth.ZONE, AquiferDepth.ZONE]:
		for plan: Dictionary in _plans(zone):
			var outline: String = ""
			var wet: int = 0
			for row: String in plan["map"]:
				for mark: String in row:
					outline += "#" if mark in "#w" else "."
					wet += int(mark in "wabc")
			if zone == AquiferDepth.ZONE and wet < 12:
				return "Aquifer plan %s has only %d cells of water." % [plan["id"], wet]
			if zone == IceDepth.ZONE and wet != 0:
				return "Ice plan %s has water." % plan["id"]
			outlines["%s %s" % [zone, plan["id"]]] = outline
	var names: Array = outlines.keys()
	for first: int in names.size():
		for second: int in range(first + 1, names.size()):
			var a: String = outlines[names[first]]
			var b: String = outlines[names[second]]
			var differ: int = 0
			for index: int in a.length():
				differ += int(a[index] != b[index])
			if differ < DIFFERENT_CELLS:
				return "%s and %s differ in only %d cells." % [names[first], names[second], differ]
	return ""


func test_a_broken_plan_falls_back_to_the_old_floor() -> String:
	# Ice: chamber 1 walled in. Aquifer: the pool before room 2 turned to water nobody can pump.
	var ice: Dictionary = IcePlans.PLANS[0].duplicate(true)
	var map: Array = ice["map"]
	var walled: Array = map.duplicate()
	for y: int in range(1, ZoneDepth.HEIGHT - 1):
		for x: int in range(1, ZoneDepth.WIDTH - 1):
			if map[y][x] == "1":
				continue
			for step: Vector2i in STEPS:
				if map[y + step.y][x + step.x] == "1":
					walled[y] = (walled[y] as String).substr(0, x) + "#" + (walled[y] as String).substr(x + 1)
	ice["map"] = walled
	var aquifer: Dictionary = AquiferPlans.PLANS[0].duplicate(true)
	aquifer["id"] = &"broken"
	var flooded: Array = []
	for row: String in aquifer["map"]:
		flooded.append(row.replace("z", "w"))
	aquifer["map"] = flooded
	for depth: int in range(2, 5):
		if not IceDepth.planned_floor(ice, SEED, depth, 5).is_empty():
			return "An Ice plan with a chamber walled in was used at depth %d." % depth
		if not AquiferDepth.planned_floor(aquifer, SEED, depth, 5).is_empty():
			return "An Aquifer plan with a room under standing water was used at depth %d." % depth
		var old_ice: Dictionary = IceDepth.old_layout(SEED, depth, 5)
		if old_ice.has("plan") or (old_ice["finds"] as Array).size() != IceDepth.find_count():
			return "The old Ice floor at depth %d is not whole." % depth
		var old_aquifer: Dictionary = AquiferDepth.old_layout(SEED, depth, 5)
		if old_aquifer.has("plan") or (old_aquifer["finds"] as Array).size() != AquiferDepth.find_count():
			return "The old Aquifer floor at depth %d is not whole." % depth
	return ""


func test_host_and_guest_build_the_same_floor() -> String:
	for zone: String in [IceDepth.ZONE, AquiferDepth.ZONE]:
		for depth: int in range(2, ZoneDepth.max_depth_of(zone) + 1):
			for day: int in 6:
				var ours: Dictionary = _layout(zone, SEED, depth, day)
				AquiferPlans._read.clear()  # a guest starts with nothing read
				var theirs: Dictionary = _layout(zone, SEED, depth, day)
				if var_to_str(ours) != var_to_str(theirs):
					return "%s depth %d day %d: two builds of one floor differ." % [zone, depth, day]
				if ZoneDepth.grid_for(depth, SEED, day, zone) != ours["grid"]:
					return "%s depth %d day %d: grid_for gives another floor." % [zone, depth, day]
	return ""


func test_aquifer_pipes_and_drips_hang_on_walls_and_keep_clear_of_loose_rock() -> String:
	var checked: int = 0
	for plan: Dictionary in AquiferPlans.PLANS:
		var marks: Dictionary = AquiferPlans.marks_of(plan)
		var map: Array = plan["map"]
		if (marks["north"] as Array).is_empty() or (marks["west"] as Array).is_empty():
			return "Aquifer plan %s has too few straight walls for its pipes." % plan["id"]
		for cell: Vector2i in marks["north"]:
			if not map[cell.y][cell.x] in ".012" or map[cell.y - 1][cell.x] != "#":
				return "Aquifer plan %s: no north wall at %s." % [plan["id"], cell]
		for cell: Vector2i in marks["west"]:
			if not map[cell.y][cell.x] in ".012" or map[cell.y][cell.x - 1] != "#":
				return "Aquifer plan %s: no west wall at %s." % [plan["id"], cell]
	for depth: int in range(2, AquiferDepth.MAX_DEPTH + 1):
		for day: int in DAYS:
			var data: Dictionary = AquiferDepth.layout(SEED, depth, day)
			var kept: Array[Vector2i] = AquiferPlans.decor_cells(AquiferPlans.plan_of(data))
			for prop: Dictionary in ZoneScatter.zone_props(AquiferDepth.ZONE, depth, SEED, day, data):
				checked += 1
				if prop["cell"] in kept:
					return "Depth %d day %d: a prop stands under the pipes at %s." % [depth, day, prop["cell"]]
	return "" if checked > 100 else "Only %d props." % checked


## A save from before the plans: the rover stands where the old floor was open and is rock now, and
## today's taken finds, drained pools and shut seal are in it. All still count.
func test_an_old_save_with_the_rover_in_rock_loads_safely() -> String:
	var tried: int = 0
	var day: int = GameClock.get_day_index()
	for zone: String in [IceDepth.ZONE, AquiferDepth.ZONE]:
		for depth: int in range(2, ZoneDepth.max_depth_of(zone) + 1):
			var gs: GameStateScript = GameStateScript.new()
			gs.world_seed = SEED
			var old_data: Dictionary = IceDepth.old_layout(SEED, depth, day) if zone == IceDepth.ZONE else AquiferDepth.old_layout(SEED, depth, day)
			var old: PackedStringArray = old_data["grid"]
			var now: PackedStringArray = ZoneDepth.grid_for(depth, SEED, day, zone)
			for y: int in ZoneDepth.HEIGHT:
				for x: int in ZoneDepth.WIDTH:
					if old[y][x] != "." or now[y][x] == ".":
						continue
					tried += 1
					gs.rover_zone = zone
					gs.rover_depth = depth
					gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(old, Vector2i(x, y)))
					var epoch: int = gs.rover_epoch
					var moved: bool = gs.settle_rover_depth(false)
					if not TunnelRock.holds_body_in(now, gs.parked_rover_transform(gs.TUNNEL_ROVER)):
						gs.free()
						return "%s depth %d: a rover in rock at (%d, %d) was left in rock." % [zone, depth, x, y]
					if moved and gs.rover_epoch != epoch + 1:
						gs.free()
						return "%s depth %d: the rover moved without telling anyone." % [zone, depth]
			gs.free()
			# The ids are the old ones: what was taken, drained or shut today stays so.
			var kept: Dictionary = _layout(zone, SEED, depth, day)
			if (kept["finds"] as Array).size() != (old_data["finds"] as Array).size():
				return "%s depth %d has another number of finds." % [zone, depth]
			for index: int in (kept["finds"] as Array).size():
				if kept["finds"][index]["id"] != old_data["finds"][index]["id"] or kept["finds"][index]["room"] != old_data["finds"][index]["room"]:
					return "%s depth %d changed find %d's id or room." % [zone, depth, index]
			if zone != AquiferDepth.ZONE:
				continue
			var drained: Array[String] = []
			var shut: Array[String] = []
			for id: String in AquiferDepth.POOL_IDS:
				drained.append(AquiferDepth.storage_id(depth, id))
			for id: String in AquiferDepth.SEAL_IDS:
				shut.append(AquiferDepth.storage_id(depth, id))
			var saved: Dictionary = AquiferDepth.layout(SEED, depth, day, drained, shut)
			for index: int in (saved["pools"] as Array).size():
				var pool: Dictionary = saved["pools"][index]
				var before: Dictionary = old_data["pools"][index]
				if not pool["drained"] or pool["id"] != before["id"] or pool["depth_m"] != before["depth_m"]:
					return "Aquifer depth %d forgot that pool %s was drained, or changed it." % [depth, pool["id"]]
			var seal: Dictionary = saved["seals"][0]
			if not seal["shut"] or seal["id"] != old_data["seals"][0]["id"]:
				return "Aquifer depth %d forgot the shut seal, or opened another." % depth
	return "" if tried > 20 else "Only %d rovers in rock tried." % tried


func _plans(zone: String) -> Array[Dictionary]:
	return IcePlans.PLANS if zone == IceDepth.ZONE else AquiferPlans.PLANS


func _layout(zone: String, seed_value: int, depth: int, day: int) -> Dictionary:
	return IceDepth.layout(seed_value, depth, day) if zone == IceDepth.ZONE else AquiferDepth.layout(seed_value, depth, day)


## "" when `data` has `count` finds with the old ids, each on reachable floor of its own room.
func _finds_problem(data: Dictionary, seen: Dictionary, count: int, depth: int) -> String:
	var finds: Array = data["finds"]
	if finds.size() != count:
		return "it has %d finds." % finds.size()
	var cells: Dictionary = {}
	for index: int in finds.size():
		var find: Dictionary = finds[index]
		var cell: Vector2i = find["cell"]
		if find["id"] != ZoneDepth.find_id(index, depth):
			return "find %d has another id." % index
		if cells.has(cell) or not seen.has(cell):
			return "the find at %s can't be reached, or shares its cell." % cell
		cells[cell] = true
		var room: int = find["room"]
		var area: Rect2i = ZoneDepth.LANDING if room < 0 else (data["rooms"][room] as Rect2i)
		if not area.has_point(cell):
			return "the find at %s is outside room %d." % [cell, room]
	return ""


func _reach(grid: PackedStringArray) -> Dictionary:
	var seen: Dictionary = { ZoneDepth.START_CELL: true }
	var queue: Array[Vector2i] = [ZoneDepth.START_CELL]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step: Vector2i in STEPS:
			var next: Vector2i = cell + step
			if not seen.has(next) and grid[next.y][next.x] == ".":
				seen[next] = true
				queue.append(next)
	return seen
