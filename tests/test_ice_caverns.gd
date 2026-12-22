extends RefCounted
## Tests for slice 87 = LD6b Ice caverns (IceDepth depth 2 broad cavern carves).
## Since the drawn plans (IcePlans) these caverns are only the fallback: the tests read IceDepth.old_layout.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const SEEDS: Array[int] = [1, 7, 99, 424242, 123456]
const DAYS: Array[int] = [0, 1, 7, 42, 100, 365]


func _rock_count(grid: PackedStringArray) -> int:
	var n: int = 0
	for row: String in grid:
		n += row.count("#")
	return n


func _floor_count(grid: PackedStringArray) -> int:
	var n: int = 0
	for row: String in grid:
		n += row.count(".")
	return n


func test_depth_one_unchanged_structure_and_determinism() -> String:
	for seed_val: int in SEEDS:
		for day: int in DAYS:
			var a: Dictionary = IceDepth.old_layout(seed_val, 1, day)
			var b: Dictionary = IceDepth.old_layout(seed_val, 1, day)
			if a != b:
				return "Depth 1 layout not deterministic for seed %d day %d." % [seed_val, day]
			var grid: PackedStringArray = a["grid"]
			if grid.size() != ZoneDepth.HEIGHT:
				return "Depth 1 grid height %d != %d." % [grid.size(), ZoneDepth.HEIGHT]
			for row: String in grid:
				if row.length() != ZoneDepth.WIDTH:
					return "Depth 1 grid width %d != %d." % [row.length(), ZoneDepth.WIDTH]
			if a["rooms"] != IceDepth.ROOMS:
				return "Depth 1 rooms changed."
			var finds: Array = a["finds"]
			if finds.size() != IceDepth.find_count():
				return "Depth 1 find count %d != %d." % [finds.size(), IceDepth.find_count()]
			var reach: Array[Vector2i] = ZoneDepth.reachable(grid, ZoneDepth.START_CELL)
			if not ZoneDepth.UP_CELL in reach or not IceDepth.LANDING.position in reach:
				return "Depth 1 UP_CELL or LANDING unreachable for seed %d day %d." % [seed_val, day]
			for i: int in finds.size():
				var find: Dictionary = finds[i]
				if str(find["id"]) != ZoneDepth.find_id(i, 1):
					return "Depth 1 find id mismatch: %s." % find["id"]
				if not find["cell"] in reach:
					return "Depth 1 find %s unreachable." % find["id"]
	return ""


func test_depth_two_caverns_connectivity_and_determinism() -> String:
	for seed_val: int in SEEDS:
		for day: int in DAYS:
			var a: Dictionary = IceDepth.old_layout(seed_val, IceDepth.DEEP_DEPTH, day)
			var b: Dictionary = IceDepth.old_layout(seed_val, IceDepth.DEEP_DEPTH, day)
			if a != b:
				return "Depth 2 layout not deterministic for seed %d day %d." % [seed_val, day]
			var grid: PackedStringArray = a["grid"]
			if grid.size() != ZoneDepth.HEIGHT:
				return "Depth 2 grid height %d != %d." % [grid.size(), ZoneDepth.HEIGHT]
			for row: String in grid:
				if row.length() != ZoneDepth.WIDTH:
					return "Depth 2 grid width %d != %d." % [row.length(), ZoneDepth.WIDTH]
			if a["rooms"] != IceDepth.DEEP_ROOMS or (a["rooms"] as Array).size() != 3:
				return "Depth 2 rooms changed."
			var finds: Array = a["finds"]
			if finds.size() != IceDepth.find_count():
				return "Depth 2 find count %d != %d." % [finds.size(), IceDepth.find_count()]
			var reach: Array[Vector2i] = ZoneDepth.reachable(grid, ZoneDepth.START_CELL)
			if reach.size() != _floor_count(grid):
				return "Depth 2 has unreachable floor cells (seed %d day %d): %d != %d." % [seed_val, day, reach.size(), _floor_count(grid)]
			for cell: Vector2i in [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, IceDepth.LANDING.position]:
				if not cell in reach:
					return "Depth 2 key cell %s unreachable (seed %d day %d)." % [cell, seed_val, day]
			for room: Rect2i in IceDepth.DEEP_ROOMS:
				if not room.get_center() in reach:
					return "Depth 2 room center %s unreachable (seed %d day %d)." % [room.get_center(), seed_val, day]
			var kept: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, IceDepth.LANDING.position]
			for room: Rect2i in IceDepth.DEEP_ROOMS:
				kept.append(room.get_center())
			for i: int in finds.size():
				var find: Dictionary = finds[i]
				if str(find["id"]) != ZoneDepth.find_id(i, IceDepth.DEEP_DEPTH):
					return "Depth 2 find id mismatch: %s." % find["id"]
				if not find["cell"] in reach:
					return "Depth 2 find %s unreachable (seed %d day %d)." % [find["id"], seed_val, day]
			if not IceDepth._caverns_connected(grid, kept, finds):
				return "IceDepth._caverns_connected returned false for valid depth 2 layout (seed %d day %d)." % [seed_val, day]
	return ""


func test_depth_two_caverns_are_wider_and_differ_from_depth_one() -> String:
	var total_d1_rock: int = 0
	var total_d2_rock: int = 0
	var seen_d2: Dictionary = {}
	for seed_val: int in SEEDS:
		for day: int in DAYS:
			var d1: Dictionary = IceDepth.old_layout(seed_val, 1, day)
			var d2: Dictionary = IceDepth.old_layout(seed_val, IceDepth.DEEP_DEPTH, day)
			var g1: PackedStringArray = d1["grid"]
			var g2: PackedStringArray = d2["grid"]
			if g1 == g2:
				return "Depth 2 matched depth 1 for seed %d day %d." % [seed_val, day]
			total_d1_rock += _rock_count(g1)
			total_d2_rock += _rock_count(g2)
			seen_d2["|".join(g2)] = true
	if total_d2_rock >= total_d1_rock:
		return "Expected depth 2 caverns to have fewer rock cells than depth 1 on average (%d vs %d)." % [total_d2_rock, total_d1_rock]
	if seen_d2.size() < 10:
		return "Expected varied depth 2 cavern layouts across seeds and days, got %d." % seen_d2.size()
	return ""


func test_caverns_connectivity_guard_rejects_broken_grids() -> String:
	var data: Dictionary = IceDepth.old_layout(424242, IceDepth.DEEP_DEPTH, 1)
	var base: PackedStringArray = data["grid"]
	var finds: Array = data["finds"]
	var kept: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, IceDepth.LANDING.position]
	for room: Rect2i in IceDepth.DEEP_ROOMS:
		kept.append(room.get_center())
	if not IceDepth._caverns_connected(base, kept, finds):
		return "Expected valid layout to pass _caverns_connected."
	# Block START_CELL.
	var blocked_start: PackedStringArray = base.duplicate()
	var s: Vector2i = ZoneDepth.START_CELL
	blocked_start[s.y] = blocked_start[s.y].substr(0, s.x) + "#" + blocked_start[s.y].substr(s.x + 1)
	if IceDepth._caverns_connected(blocked_start, kept, finds):
		return "_caverns_connected accepted a blocked START_CELL."
	# Block UP_CELL.
	var blocked_up: PackedStringArray = base.duplicate()
	var u: Vector2i = ZoneDepth.UP_CELL
	blocked_up[u.y] = blocked_up[u.y].substr(0, u.x) + "#" + blocked_up[u.y].substr(u.x + 1)
	if IceDepth._caverns_connected(blocked_up, kept, finds):
		return "_caverns_connected accepted a blocked UP_CELL."
	# Disconnected find.
	var bad_finds: Array = finds.duplicate(true)
	bad_finds[0]["cell"] = Vector2i(0, 0)
	if IceDepth._caverns_connected(base, kept, bad_finds):
		return "_caverns_connected accepted an unreachable/rock find cell."
	return ""


func test_caverns_are_used_on_every_sample_never_the_fallback() -> String:
	for seed_val: int in SEEDS:
		for day: int in DAYS:
			var grid: PackedStringArray = IceDepth.old_layout(seed_val, IceDepth.DEEP_DEPTH, day)["grid"]
			var rock: int = 0
			for y: int in range(5, 15):
				for x: int in range(6, 18):
					if grid[y][x] == "#":
						rock += 1
			if rock > 6:
				return "Depth 2 central cavern has %d rock cells (fallback?) for seed %d day %d." % [rock, seed_val, day]
	return ""


func test_caverns_guard_rejects_an_isolated_floor_pocket() -> String:
	var data: Dictionary = IceDepth.old_layout(424242, IceDepth.DEEP_DEPTH, 1)
	var pocket: PackedStringArray = data["grid"].duplicate()
	pocket[0] = "#.#" + pocket[0].substr(3)
	var kept: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL]
	if IceDepth._caverns_connected(pocket, kept, data["finds"]):
		return "_caverns_connected accepted a floor pocket cut off from the start."
	return ""


func test_protocol_is_97() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "Expected CoopSession.PROTOCOL == %d, got %d." % [ProtocolPin.EXPECTED, CoopSession.PROTOCOL]
