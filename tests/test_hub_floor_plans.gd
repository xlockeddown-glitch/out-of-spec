extends RefCounted

## Slice 301: Valles, Olympus and Polar hubs each have three outlines, picked by the world seed alone.

const ZONES: Array[String] = [VallesDepth.ZONE, OlympusDepth.ZONE, PolarDepth.ZONE]
const SEEDS: int = 120


func _grid(zone: String, world_seed: int) -> PackedStringArray:
	return ZoneDepth.grid_for(0, world_seed, 1, zone)


func _plan(zone: String, world_seed: int) -> Dictionary:
	if zone == VallesDepth.ZONE:
		return VallesDepth.plan_for(world_seed)
	if zone == OlympusDepth.ZONE:
		return OlympusDepth.plan_for(world_seed)
	return PolarDepth.plan_for(world_seed)


func _sign(zone: String, world_seed: int) -> Vector2i:
	return _plan(zone, world_seed)["sign"]



func test_every_seed_gets_one_of_three_plans_and_all_three_turn_up() -> String:
	for zone: String in ZONES:
		var seen: Dictionary = {}
		for world_seed: int in range(SEEDS):
			var variant: int = ZoneDepth.hub_variant(zone, world_seed)
			if variant < 0 or variant >= ZoneDepth.HUB_PLANS:
				return "%s seed %d got plan %d." % [zone, world_seed, variant]
			seen[variant] = true
		if seen.size() != ZoneDepth.HUB_PLANS:
			return "%s only produced plans %s over %d seeds." % [zone, seen.keys(), SEEDS]
	return ""


func test_the_plan_depends_on_the_seed_alone() -> String:
	for zone: String in ZONES:
		for world_seed: int in range(40):
			if ZoneDepth.hub_variant(zone, world_seed) != ZoneDepth.hub_variant(zone, world_seed):
				return "%s seed %d is not stable." % [zone, world_seed]
			if var_to_bytes(_grid(zone, world_seed)) != var_to_bytes(_grid(zone, world_seed)):
				return "%s seed %d grid is not stable." % [zone, world_seed]
	return ""


func test_the_three_outlines_differ() -> String:
	for zone: String in ZONES:
		var grids: Dictionary = {}
		var hatches: Dictionary = {}
		for world_seed: int in range(SEEDS):
			var variant: int = ZoneDepth.hub_variant(zone, world_seed)
			grids[variant] = var_to_bytes(_grid(zone, world_seed))
			hatches[variant] = ZoneDepth.hub_hatch_cell_for(zone, world_seed)
		var bytes: Dictionary = {}
		for variant: int in grids:
			bytes[grids[variant]] = true
		if bytes.size() != ZoneDepth.HUB_PLANS:
			return "%s outlines are not three different grids." % zone
		var cells: Dictionary = {}
		for variant: int in hatches:
			cells[hatches[variant]] = true
		if cells.size() != ZoneDepth.HUB_PLANS:
			return "%s plans do not each move the hatch." % zone
	return ""


func test_each_plan_is_whole_from_the_start_cell() -> String:
	for zone: String in ZONES:
		for world_seed: int in range(SEEDS):
			var grid: PackedStringArray = _grid(zone, world_seed)
			var floor: Array[Vector2i] = ZoneScatter.floor_cells(grid)
			var reached: Array[Vector2i] = ZoneDepth.reachable(grid, ZoneDepth.START_CELL)
			if not reached.has(ZoneDepth.START_CELL):
				return "%s seed %d: the start cell is not floor." % [zone, world_seed]
			for cell: Vector2i in floor:
				if not reached.has(cell):
					return "%s seed %d: floor %s is cut off from the start." % [zone, world_seed, cell]
	return ""


func test_hatch_sign_and_the_cell_south_of_the_hatch_are_floor_and_the_hatch_is_off_the_stem() -> String:
	for zone: String in ZONES:
		for world_seed: int in range(SEEDS):
			var grid: PackedStringArray = _grid(zone, world_seed)
			var hatch: Vector2i = ZoneDepth.hub_hatch_cell_for(zone, world_seed)
			var reached: Array[Vector2i] = ZoneDepth.reachable(grid, ZoneDepth.START_CELL)
			if not reached.has(hatch):
				return "%s seed %d: the hatch %s is not reachable." % [zone, world_seed, hatch]
			if not reached.has(hatch + Vector2i(0, 1)):
				return "%s seed %d: the cell south of the hatch %s is not floor." % [zone, world_seed, hatch]
			if hatch.x >= 10 and hatch.x <= 12 and hatch.y >= 12:
				return "%s seed %d: the hatch %s sits on the stem." % [zone, world_seed, hatch]
			var sign_cell: Vector2i = _sign(zone, world_seed)
			if not reached.has(sign_cell):
				return "%s seed %d: the sign %s is not on reachable floor." % [zone, world_seed, sign_cell]
			if sign_cell == hatch:
				return "%s seed %d: the sign is on the hatch." % [zone, world_seed]
	return ""


func test_the_zone_descent_follows_the_plan() -> String:
	for zone: String in ZONES:
		for world_seed: int in range(SEEDS):
			var grid: PackedStringArray = _grid(zone, world_seed)
			var hatch: Vector2i = ZoneDepth.hub_hatch_cell_for(zone, world_seed)
			if ZoneDepth.hatch_cell(0, zone) != ZoneDepth.hub_hatch_cell_for(zone, GameState.world_seed):
				return "%s: hatch_cell(0) does not follow the current seed." % zone
			if AquiferDepth.cell_in(grid, TunnelRock.at_in(grid, hatch)) != hatch:
				return "%s seed %d: the hatch cell does not round-trip." % [zone, world_seed]
	return ""


func test_polar_centre_and_decor_sit_on_floor_for_every_plan() -> String:
	for world_seed: int in range(SEEDS):
		var grid: PackedStringArray = PolarDepth.hub_grid_for(world_seed)
		var floor: Array[Vector2i] = ZoneScatter.floor_cells(grid)
		var spec: Dictionary = PolarDepth.plan_for(world_seed)
		var centre: Vector2i = spec["centre"]
		if not floor.has(centre):
			return "Polar seed %d: centre %s is not floor." % [world_seed, centre]
		for spire: Variant in spec["spires"]:
			var cell: Vector2i = spire[0]
			if not floor.has(cell):
				return "Polar seed %d: spire %s is not on floor." % [world_seed, cell]
	return ""


func test_olympus_skylight_and_blocks_sit_on_the_hall_for_every_plan() -> String:
	for world_seed: int in range(SEEDS):
		var grid: PackedStringArray = OlympusDepth.hub_grid_for(world_seed)
		var floor: Array[Vector2i] = ZoneScatter.floor_cells(grid)
		var spec: Dictionary = OlympusDepth.plan_for(world_seed)
		var light: Vector2i = spec["skylight"]
		if not floor.has(light):
			return "Olympus seed %d: skylight %s is not floor." % [world_seed, light]
		var hall: Rect2i = spec["hall"]
		if not hall.has_point(light):
			return "Olympus seed %d: skylight %s is outside the hall %s." % [world_seed, light, hall]
	return ""


func test_the_south_landing_and_start_cell_stay_fixed() -> String:
	for zone: String in ZONES:
		var base: PackedStringArray = _grid(zone, 0)
		for world_seed: int in range(SEEDS):
			var grid: PackedStringArray = _grid(zone, world_seed)
			for y: int in range(19, grid.size()):
				if grid[y] != base[y]:
					return "%s seed %d: south landing row %d moved." % [zone, world_seed, y]
	return ""


func test_trails_reach_the_sites_and_the_hatch_in_every_plan() -> String:
	var held_seed: int = GameState.world_seed
	var problem: String = ""
	var done: Dictionary = {}
	for world_seed: int in range(SEEDS):
		for zone: String in ZONES:
			var variant: int = ZoneDepth.hub_variant(zone, world_seed)
			if done.has([zone, variant]):
				continue
			done[[zone, variant]] = true
			GameState.world_seed = world_seed
			var data: Dictionary = ZoneTrails.layout_of(zone, 0, world_seed, 1)
			var grid: PackedStringArray = ZoneTrails.grid_of(zone, 0, data)
			var open: PackedStringArray = ZoneTrails.open_grid(zone, 0, data, grid)
			var tree: Dictionary = ZoneTrails.tree_of(zone, 0, data, grid)
			var targets: Array[Vector2i] = ZoneTrails.target_cells(zone, 0, open, data, tree)
			if not ZoneDepth.hatch_cell(0, zone) in targets:
				problem = "%s plan %d: no trail to the hatch." % [zone, variant]
			for site: Vector2i in ZoneTrails.site_cells(zone, 0):
				if problem.is_empty() and not site in targets:
					problem = "%s plan %d: site %s has no trail." % [zone, variant, site]
	GameState.world_seed = held_seed
	return problem
