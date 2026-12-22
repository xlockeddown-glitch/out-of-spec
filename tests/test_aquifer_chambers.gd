extends RefCounted
## LD7b coverage for the permanent chamber basins.
## Since the drawn plans (AquiferPlans) these chambers are only the fallback: the tests read AquiferDepth.old_layout.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const SEEDS: Array[int] = [0, 1, 7, 99, 424242]
const DAYS: Array[int] = [0, 1, 7, 42, 100, 333]


func _water_count(grid: PackedStringArray) -> int:
	var count: int = 0
	for row: String in grid:
		count += row.count("w")
	return count


func test_depth_one_matches_the_original_layout_hashes() -> String:
	for sample: Array in [[1, 7, 7265224], [99, 100, 2438048273], [424242, 333, 2501604597]]:
		var data: Dictionary = AquiferDepth.old_layout(sample[0], 1, sample[1])
		if str(data).hash() != sample[2]:
			return "Depth 1 layout changed for seed %d day %d." % [sample[0], sample[1]]
	return ""


func test_chambers_are_deterministic_and_reachable_after_pumping() -> String:
	var all_drained: Array[String] = AquiferDepth.storage_ids(AquiferDepth.POOL_IDS)
	for seed_value: int in SEEDS:
		for depth: int in range(2, AquiferDepth.MAX_DEPTH + 1):
			for day: int in DAYS:
				var where: String = "seed %d depth %d day %d" % [seed_value, depth, day]
				var wet: Dictionary = AquiferDepth.old_layout(seed_value, depth, day)
				var dry: Dictionary = AquiferDepth.old_layout(seed_value, depth, day, all_drained)
				if wet != AquiferDepth.old_layout(seed_value, depth, day):
					return "Chambers differ on repeat generation for %s." % where
				if wet["finds"] != dry["finds"] or wet["basins"] != dry["basins"]:
					return "Pumping moved finds or basins for %s." % where
				var grid: PackedStringArray = dry["grid"]
				var seen: Array[Vector2i] = ZoneDepth.reachable(grid, ZoneDepth.START_CELL)
				var required: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, AquiferDepth.LANDING.position]
				required.append_array(ZoneDepth._kept_clear(depth))
				for cell: Vector2i in required:
					if not cell in seen:
						return "Required cell %s is unreachable for %s." % [cell, where]
				var finds: Array = dry["finds"]
				if finds.size() != AquiferDepth.find_count():
					return "Find count changed for %s." % where
				for index: int in finds.size():
					var find: Dictionary = finds[index]
					var cell: Vector2i = find["cell"]
					if find["id"] != ZoneDepth.find_id(index, depth) or not cell in seen or wet["grid"][cell.y][cell.x] != ".":
						return "Find %s changed id or is on blocked floor for %s." % [find["id"], where]
	return ""


func test_every_room_has_permanent_water_and_drained_pools_stay_dry() -> String:
	var all_drained: Array[String] = AquiferDepth.storage_ids(AquiferDepth.POOL_IDS)
	for seed_value: int in SEEDS:
		for depth: int in range(2, AquiferDepth.MAX_DEPTH + 1):
			for day: int in DAYS:
				var where: String = "seed %d depth %d day %d" % [seed_value, depth, day]
				var dry: Dictionary = AquiferDepth.old_layout(seed_value, depth, day, all_drained)
				var grid: PackedStringArray = dry["grid"]
				var basins: Array = dry.get("basins", [])
				if dry["rooms"] != AquiferDepth.ROOMS or basins.size() != AquiferDepth.ROOMS.size():
					return "Expected one basin in each original room for %s." % where
				var basin_water: int = 0
				for index: int in basins.size():
					var basin: Rect2i = basins[index]
					if not AquiferDepth.ROOMS[index].encloses(basin.grow(1)) or basin.get_area() < 12:
						return "Basin %d lacks a rim or is too small for %s." % [index, where]
					basin_water += basin.get_area()
					for y: int in range(basin.position.y, basin.end.y):
						for x: int in range(basin.position.x, basin.end.x):
							if grid[y][x] != "w":
								return "A basin cell is dry for %s." % where
				# The old carve had water only in the three four-cell pools.
				if _water_count(grid) != basin_water or basin_water <= 12:
					return "Expected more water than the old carve, with every pool dry, for %s." % where
	return ""


func test_chamber_guard_rejects_a_flooded_required_cell() -> String:
	var depth: int = 3
	var data: Dictionary = AquiferDepth.old_layout(424242, depth, 1, AquiferDepth.storage_ids(AquiferDepth.POOL_IDS))
	for cell: Vector2i in [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneDepth.LIFT_CELL, ZoneDepth.HATCH_CELL,
			AquiferDepth.LANDING.position, data["finds"][0]["cell"]]:
		var grid: PackedStringArray = data["grid"].duplicate()
		grid[cell.y] = grid[cell.y].substr(0, cell.x) + "w" + grid[cell.y].substr(cell.x + 1)
		if AquiferDepth._chambers_connected(grid, depth, data["finds"]):
			return "Connectivity guard accepted water at required cell %s." % cell
	return ""


func test_protocol_is_87() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "Expected protocol %d, got %d." % [ProtocolPin.EXPECTED, CoopSession.PROTOCOL]
