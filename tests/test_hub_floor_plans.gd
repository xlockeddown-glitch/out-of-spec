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
	var held: int = GameState.world_seed
	for zone: String in ZONES:
		for world_seed: int in range(40):
			var variant: int = ZoneDepth.hub_variant(zone, world_seed)
			var bytes: PackedByteArray = var_to_bytes([_grid(zone, world_seed), ZoneDepth.hub_hatch_cell_for(zone, world_seed)])
			for other_seed: int in [0, 5, 77]:
				for day: int in [0, 3, 9]:
					GameState.world_seed = other_seed
					var again: PackedByteArray = var_to_bytes([ZoneDepth.grid_for(0, world_seed, day, zone), ZoneDepth.hub_hatch_cell_for(zone, world_seed)])
					var same_variant: bool = ZoneDepth.hub_variant(zone, world_seed) == variant
					GameState.world_seed = held
					if not same_variant or again != bytes:
						return "%s seed %d changes with the day %d or the ambient seed %d." % [zone, world_seed, day, other_seed]
	GameState.world_seed = held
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
			var floor_cells: Array[Vector2i] = ZoneScatter.floor_cells(grid)
			var reached: Array[Vector2i] = ZoneDepth.reachable(grid, ZoneDepth.START_CELL)
			if not reached.has(ZoneDepth.START_CELL):
				return "%s seed %d: the start cell is not floor." % [zone, world_seed]
			for cell: Vector2i in floor_cells:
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


func test_the_zone_descent_and_the_exit_pose_follow_the_plan() -> String:
	var held: int = GameState.world_seed
	var problem: String = ""
	for zone: String in ZONES:
		for world_seed: int in range(SEEDS):
			var grid: PackedStringArray = _grid(zone, world_seed)
			var hatch: Vector2i = ZoneDepth.hub_hatch_cell_for(zone, world_seed)
			GameState.world_seed = world_seed
			if ZoneDepth.hatch_cell(0, zone) != hatch or ZoneDepth.hatch_cell_for(0, zone, world_seed) != hatch:
				problem = "%s seed %d: hatch_cell(0) does not follow the seed." % [zone, world_seed]
			elif ZoneDepth.hatch_cell(1, zone) != ZoneDepth.HATCH_CELL:
				problem += "%s: a depth's hatch moved." % zone
			elif AquiferDepth.cell_in(grid, TunnelRock.at_in(grid, hatch)) != hatch:
				problem = "%s seed %d: the hatch cell does not round-trip." % [zone, world_seed]
			var beside: Vector2i = hatch + Vector2i(0, 1)
			for pose: Transform3D in [
				ZoneDepth.hatch_exit_transform(0, zone), ZoneDepth.pose_for_depth(0, zone),
				ZoneDepth.arrival_pose(0, false, false, zone),
			]:
				if problem.is_empty() and AquiferDepth.cell_in(grid, pose.origin) != beside:
					problem = "%s seed %d: the exit pose is not beside the hatch." % [zone, world_seed]
			if problem.is_empty() and not ZoneDepth.near_descent(ZoneDepth.hatch_exit_transform(0, zone).origin, 0, zone):
				problem = "%s seed %d: the exit pose is out of reach of the hatch." % [zone, world_seed]
			var down: Vector3 = ZoneDepth.descent_position(0, zone)
			if problem.is_empty() and AquiferDepth.cell_in(grid, down) != hatch:
				problem = "%s seed %d: descent_position is not the plan's hatch." % [zone, world_seed]
			if not problem.is_empty():
				GameState.world_seed = held
				return problem
	GameState.world_seed = held
	return ""


func test_hub_plan_counts_agree() -> String:
	if VallesDepth.HUB_PLANS.size() != ZoneDepth.HUB_PLANS or OlympusDepth.HUB_PLANS.size() != ZoneDepth.HUB_PLANS or PolarDepth.HUB_PLANS.size() != ZoneDepth.HUB_PLANS:
		return "ZoneDepth.HUB_PLANS does not match a zone's plan list."
	return ""


func test_polar_centre_and_decor_sit_on_floor_for_every_plan() -> String:
	for world_seed: int in range(SEEDS):
		var grid: PackedStringArray = PolarDepth.hub_grid_for(world_seed)
		var floor_cells: Array[Vector2i] = ZoneScatter.floor_cells(grid)
		var spec: Dictionary = PolarDepth.plan_for(world_seed)
		var centre: Vector2i = spec["centre"]
		if not floor_cells.has(centre):
			return "Polar seed %d: centre %s is not floor." % [world_seed, centre]
		for spire: Variant in spec["spires"]:
			var cell: Vector2i = spire[0]
			if not floor_cells.has(cell):
				return "Polar seed %d: spire %s is not on floor." % [world_seed, cell]
	return ""


func test_olympus_skylight_and_blocks_sit_on_the_hall_for_every_plan() -> String:
	for world_seed: int in range(SEEDS):
		var grid: PackedStringArray = OlympusDepth.hub_grid_for(world_seed)
		var floor_cells: Array[Vector2i] = ZoneScatter.floor_cells(grid)
		var spec: Dictionary = OlympusDepth.plan_for(world_seed)
		var light: Vector2i = spec["skylight"]
		if not floor_cells.has(light):
			return "Olympus seed %d: skylight %s is not floor." % [world_seed, light]
		var hall: Rect2i = spec["hall"]
		if not hall.has_point(light):
			return "Olympus seed %d: skylight %s is outside the hall %s." % [world_seed, light, hall]
	return ""


func test_the_south_landing_start_and_up_cells_stay_fixed() -> String:
	var landing: Rect2i = VallesDepth.LANDING
	for zone: String in ZONES:
		var base: PackedStringArray = _grid(zone, 0)
		for world_seed: int in range(SEEDS):
			var grid: PackedStringArray = _grid(zone, world_seed)
			for y: int in range(landing.position.y, landing.end.y):
				if grid[y] != base[y]:
					return "%s seed %d: landing row %d moved." % [zone, world_seed, y]
			for y: int in range(19, grid.size()):
				if grid[y] != base[y]:
					return "%s seed %d: south landing row %d moved." % [zone, world_seed, y]
			for cell: Vector2i in [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneScatter.BEACON_CELL]:
				if grid[cell.y][cell.x] != ".":
					return "%s seed %d: fixed cell %s is not floor." % [zone, world_seed, cell]
			for x: int in range(landing.position.x, landing.end.x):
				for y: int in range(landing.position.y, landing.end.y):
					if grid[y][x] != ".":
						return "%s seed %d: landing cell (%d, %d) is not floor." % [zone, world_seed, x, y]
	return ""


func test_the_stem_is_floor_and_rock_stays_above_the_landing_in_every_plan() -> String:
	for zone: String in ZONES:
		for world_seed: int in range(SEEDS):
			var grid: PackedStringArray = _grid(zone, world_seed)
			for y: int in range(12, 15):
				for x: int in range(10, 13):
					if y >= int(_plan_bottom(zone, world_seed)) and grid[y][x] != ".":
						return "%s seed %d: the stem has a gap at (%d, %d)." % [zone, world_seed, x, y]
			# Row 14, the one above the landing, is rock outside the stem (the south wall's foot is clear of the pad).
			for x: int in [8, 9, 13, 14]:
				if grid[14][x] != "#":
					return "%s seed %d: (%d, 14) above the landing is not rock." % [zone, world_seed, x]
	return ""


func _plan_bottom(zone: String, world_seed: int) -> int:
	var spec: Dictionary = _plan(zone, world_seed)
	if zone == VallesDepth.ZONE:
		return spec["bottom"]
	if zone == OlympusDepth.ZONE:
		return (spec["hall"] as Rect2i).end.y - 1
	return 12


func test_fixed_fixtures_are_reachable_floor_in_every_plan() -> String:
	for zone: String in ZONES:
		for world_seed: int in range(SEEDS):
			var grid: PackedStringArray = _grid(zone, world_seed)
			var reached: Array[Vector2i] = ZoneDepth.reachable(grid, ZoneDepth.START_CELL)
			var fixed: Array[Vector2i] = [ZoneScatter.BEACON_CELL, ZoneDepth.UP_CELL]
			if Camp.CELLS.has(zone):
				fixed.append(Camp.CELLS[zone])
			for cell: Vector2i in fixed:
				if not reached.has(cell):
					return "%s seed %d: fixture %s is off the reachable floor." % [zone, world_seed, cell]
	return ""


func test_polar_camp_and_decor_do_not_overlap_in_any_plan() -> String:
	for world_seed: int in range(SEEDS):
		var spec: Dictionary = PolarDepth.plan_for(world_seed)
		var hatch: Vector2i = spec["hatch"]
		var taken: Array[Vector2i] = [hatch, hatch + Vector2i(0, 1), spec["sign"], spec["centre"], Camp.CELLS[PolarDepth.ZONE]]
		var seen: Dictionary = {}
		for cell: Vector2i in taken:
			if seen.has(cell):
				return "Polar seed %d: fixture %s doubled." % [world_seed, cell]
			seen[cell] = true
		for list: Array in [spec["spires"], spec["layers"]]:
			for entry: Array in list:
				var cell: Vector2i = entry[0]
				if seen.has(cell):
					return "Polar seed %d: decor %s is on a fixture or other decor." % [world_seed, cell]
				seen[cell] = true
				if cell.x >= 10 and cell.x <= 12 and cell.y >= 12:
					return "Polar seed %d: decor %s is on the stem." % [world_seed, cell]
	return ""


func test_olympus_blocks_sit_on_the_floor_and_off_the_fixtures_in_every_plan() -> String:
	for world_seed: int in range(SEEDS):
		var grid: PackedStringArray = OlympusDepth.hub_grid_for(world_seed)
		var spec: Dictionary = OlympusDepth.plan_for(world_seed)
		var hatch: Vector2i = spec["hatch"]
		var taken: Array[Vector2i] = [hatch, hatch + Vector2i(0, 1), spec["sign"], spec["skylight"]]
		var seen: Dictionary = {}
		for cell: Vector2i in taken:
			if seen.has(cell):
				return "Olympus seed %d: fixture %s doubled." % [world_seed, cell]
			seen[cell] = true
		for entry: Array in spec["blocks"]:
			var cell: Vector2i = entry[0]
			if grid[cell.y][cell.x] != ".":
				return "Olympus seed %d: block %s is not on floor." % [world_seed, cell]
			if seen.has(cell):
				return "Olympus seed %d: block %s is on a fixture or another block." % [world_seed, cell]
			seen[cell] = true
			if cell.x >= 10 and cell.x <= 12:
				return "Olympus seed %d: block %s is on the stem columns." % [world_seed, cell]
	return ""


func test_polar_layers_and_valles_talus_sit_on_floor_in_every_plan() -> String:
	for world_seed: int in range(SEEDS):
		var polar_grid: PackedStringArray = PolarDepth.hub_grid_for(world_seed)
		for entry: Array in PolarDepth.plan_for(world_seed)["layers"]:
			var cell: Vector2i = entry[0]
			if polar_grid[cell.y][cell.x] != ".":
				return "Polar seed %d: ice layer %s is not on floor." % [world_seed, cell]
		var grid: PackedStringArray = VallesDepth.hub_grid_for(world_seed)
		var spec: Dictionary = VallesDepth.plan_for(world_seed)
		var hatch_at: Vector3 = TunnelRock.at_in(grid, spec["hatch"])
		var sign_at: Vector3 = TunnelRock.at_in(grid, spec["sign"])
		for spot: Array in VallesHub.talus_spots(spec):
			var at: Vector3 = spot[0]
			var cell: Vector2i = AquiferDepth.cell_in(grid, at)
			if cell.y < 0 or cell.y >= grid.size() or grid[cell.y][cell.x] != ".":
				return "Valles seed %d: talus at %s is off the floor." % [world_seed, at]
			var half: float = float(spot[1]) * 0.5 + 0.4
			for fixture: Vector3 in [hatch_at, sign_at]:
				if absf(fixture.x - at.x) < half + 1.0 and absf(fixture.z - at.z) < 2.4:
					return "Valles seed %d: talus at %s crowds a fixture." % [world_seed, at]
	return ""


func test_host_and_guest_build_the_same_hub_trails_and_scatter_whatever_the_ambient_seed() -> String:
	var held: int = GameState.world_seed
	var problem: String = ""
	var done: Dictionary = {}
	for world_seed: int in range(SEEDS):
		for zone: String in ZONES:
			var variant: int = ZoneDepth.hub_variant(zone, world_seed)
			if done.has([zone, variant]):
				continue
			done[[zone, variant]] = true
			var other: int = world_seed + 1
			while ZoneDepth.hub_variant(zone, other) == variant:
				other += 1
			GameState.world_seed = world_seed
			var host: PackedByteArray = var_to_bytes([ZoneTrails.markers(zone, 0, world_seed, 1), ZoneTrails.avoid_points(zone, 0, world_seed, 1),
					ZoneScatter.zone_props(zone, 0, world_seed, 1), ZoneScatter.keep_ring(zone, 0, {}, world_seed)])
			GameState.world_seed = other
			var guest: PackedByteArray = var_to_bytes([ZoneTrails.markers(zone, 0, world_seed, 1), ZoneTrails.avoid_points(zone, 0, world_seed, 1),
					ZoneScatter.zone_props(zone, 0, world_seed, 1), ZoneScatter.keep_ring(zone, 0, {}, world_seed)])
			if host != guest and problem.is_empty():
				problem = "%s plan %d: the build changes with the ambient seed." % [zone, variant]
	GameState.world_seed = held
	return problem


func test_trails_reach_the_sites_and_the_hatch_in_every_plan() -> String:
	var problem: String = ""
	var done: Dictionary = {}
	for world_seed: int in range(SEEDS):
		for zone: String in ZONES:
			var variant: int = ZoneDepth.hub_variant(zone, world_seed)
			if done.has([zone, variant]):
				continue
			done[[zone, variant]] = true
			var data: Dictionary = ZoneTrails.layout_of(zone, 0, world_seed, 1)
			var grid: PackedStringArray = ZoneTrails.grid_of(zone, 0, data, world_seed)
			var open: PackedStringArray = ZoneTrails.open_grid(zone, 0, data, grid, world_seed)
			var tree: Dictionary = ZoneTrails.tree_of(zone, 0, data, grid, world_seed)
			var targets: Array[Vector2i] = ZoneTrails.target_cells(zone, 0, open, data, tree, world_seed)
			if not ZoneDepth.hatch_cell_for(0, zone, world_seed) in targets:
				problem = "%s plan %d: no trail to the hatch." % [zone, variant]
			for site: Vector2i in ZoneTrails.site_cells(zone, 0, world_seed):
				if problem.is_empty() and not site in targets:
					problem = "%s plan %d: site %s has no trail." % [zone, variant, site]
	return problem


# --- Slice 305: footprints and the stem, against every plan -------------------------------------

## A square of `half` metres either side of a cell's middle.
func _around(grid: PackedStringArray, cell: Vector2i, half: float) -> Rect2:
	var at: Vector3 = TunnelRock.at_in(grid, cell)
	return Rect2(at.x - half, at.z - half, half * 2.0, half * 2.0)


## The cells a footprint touches, by the grid's own cell rule (a cell is 3 m square about its middle).
func _cells_under(grid: PackedStringArray, block: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var eps: float = 0.001
	for y: int in grid.size():
		for x: int in grid[y].length():
			var at: Vector3 = TunnelRock.at_in(grid, Vector2i(x, y))
			var cell := Rect2(at.x - TunnelRock.CELL_M * 0.5, at.z - TunnelRock.CELL_M * 0.5, TunnelRock.CELL_M, TunnelRock.CELL_M).grow(-eps)
			if cell.intersects(block):
				out.append(Vector2i(x, y))
	return out


## Fixtures a block or heap must keep clear of: the hatch and its posts, the notice board, the
## start pad, the way up and the beacon pad (about 1.4 m either side of each cell's middle).
func _fixtures(zone: String, grid: PackedStringArray, world_seed: int) -> Array[Rect2]:
	var hatch: Vector2i = ZoneDepth.hub_hatch_cell_for(zone, world_seed)
	var out: Array[Rect2] = []
	for cell: Vector2i in [hatch, hatch + Vector2i(0, 1), _sign(zone, world_seed), ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneScatter.BEACON_CELL]:
		out.append(_around(grid, cell, 1.4))
	# The posts either side of the way down (x mirrored, a little north of the hatch).
	var hatch_at: Vector3 = TunnelRock.at_in(grid, hatch)
	var offset: Vector3 = VallesHub.POST_OFFSET if zone == VallesDepth.ZONE else OlympusHub.POST_OFFSET
	for side: float in [-1.0, 1.0]:
		var post: Vector3 = hatch_at + Vector3(offset.x * side, 0.0, offset.z)
		out.append(Rect2(post.x - 0.4, post.z - 0.4, 0.8, 0.8))  # Olympus pillar band is 0.76 m wide
	return out


func test_olympus_blocks_and_valles_talus_stay_on_floor_and_off_fixtures_and_stem_in_every_plan() -> String:
	for world_seed: int in range(SEEDS):
		for zone: String in [OlympusDepth.ZONE, VallesDepth.ZONE]:
			var grid: PackedStringArray = _grid(zone, world_seed)
			var blocks: Array[Rect2] = ZoneTrails.decor_footprints(zone, 0, {}, grid, world_seed)
			if blocks.is_empty():
				return "%s seed %d: no footprints." % [zone, world_seed]
			var fixtures: Array[Rect2] = _fixtures(zone, grid, world_seed)
			# The stem's columns 10 to 12, from the plan's bottom row down to the landing (edges shared are fine).
			var stem: Rect2 = _around(grid, Vector2i(10, _plan_bottom(zone, world_seed)), 1.5).merge(_around(grid, Vector2i(12, ZoneDepth.UP_CELL.y), 1.5)).grow(-0.01)
			var bounds := Rect2(TunnelRock.at_in(grid, Vector2i(0, 0)).x - 1.5, TunnelRock.at_in(grid, Vector2i(0, 0)).z - 1.5, grid[0].length() * 3.0, grid.size() * 3.0)
			for block: Rect2 in blocks:
				if not bounds.encloses(block):
					return "%s seed %d: footprint %s sticks out past the grid." % [zone, world_seed, block]
				for cell: Vector2i in _cells_under(grid, block):
					if grid[cell.y][cell.x] != ".":
						return "%s seed %d: footprint %s overlaps the wall at %s." % [zone, world_seed, block, cell]
				for fixture: Rect2 in fixtures:
					if block.intersects(fixture):
						return "%s seed %d: footprint %s overlaps the fixture %s." % [zone, world_seed, block, fixture]
				if block.intersects(stem):
					return "%s seed %d: footprint %s sits on the stem." % [zone, world_seed, block]
	return ""


func test_trails_around_the_footprints_reach_the_hatch_the_sign_and_the_bottom_row_in_every_plan() -> String:
	for world_seed: int in range(SEEDS):
		for zone: String in ZONES:
			var grid: PackedStringArray = _grid(zone, world_seed)
			var blocks: Array[Rect2] = ZoneTrails.decor_footprints(zone, 0, {}, grid, world_seed)
			var data: Dictionary = ZoneTrails.layout_of(zone, 0, world_seed, 1)
			var tree: Dictionary = ZoneTrails.tree_of(zone, 0, data, grid, world_seed)
			var bottom: int = _plan_bottom(zone, world_seed)
			var wanted: Array[Vector2i] = [ZoneDepth.hub_hatch_cell_for(zone, world_seed), _sign(zone, world_seed), Vector2i(11, bottom), Vector2i(11, bottom + 1)]
			for cell: Vector2i in wanted:
				if not tree.has(cell):
					return "%s seed %d: no trail from the start to %s round the footprints." % [zone, world_seed, cell]
			# Every floor cell of the bottom row can walk to the stem, so no pocket is cut off from the way out.
			for x: int in grid[bottom].length():
				var cell := Vector2i(x, bottom)
				if grid[bottom][x] != "." or blocks.any(func(block: Rect2) -> bool: return block.intersects(_around(grid, cell, 0.8))):
					continue
				if not tree.has(cell):
					return "%s seed %d: bottom-row cell (%d, %d) is cut off from the stem." % [zone, world_seed, x, bottom]
	return ""


# --- Slice 308: the rover's spawn at the way down ----------------------------------------------

## Where the rover comes out of the hub (ZoneDepth.hatch_exit_transform): one cell south of the hatch.
const SPAWN_CLEAR_M: float = 1.2  # [PLACEHOLDER] a rover's half-width


func test_the_rover_spawn_is_clear_of_props_posts_and_walls_in_every_plan() -> String:
	var problem: String = ""
	var done: Dictionary = {}
	for world_seed: int in range(SEEDS):
		for zone: String in ZONES:
			var variant: int = ZoneDepth.hub_variant(zone, world_seed)
			if done.has([zone, variant]):
				continue
			done[[zone, variant]] = true
			var grid: PackedStringArray = _grid(zone, world_seed)
			var hatch: Vector2i = ZoneDepth.hub_hatch_cell_for(zone, world_seed)
			var spawn: Vector3 = TunnelRock.at_in(grid, hatch + Vector2i(0, 1))
			var zone_name: String = "%s plan %d" % [zone, variant]
			var around := Rect2(spawn.x - SPAWN_CLEAR_M, spawn.z - SPAWN_CLEAR_M, SPAWN_CLEAR_M * 2.0, SPAWN_CLEAR_M * 2.0)
			for cell: Vector2i in _cells_under(grid, around):
				if grid[cell.y][cell.x] != ".":
					problem += "%s: the spawn %s is against rock at %s. " % [zone_name, spawn, cell]
					break
			if zone != PolarDepth.ZONE:
				# The hatch's two posts stand on floor, not in the wall beside the way down.
				for fixture: Rect2 in _fixtures(zone, grid, world_seed).slice(-2):
					for cell: Vector2i in _cells_under(grid, fixture):
						if grid[cell.y][cell.x] != "." and not problem.contains(zone_name + ": a post"):
							problem += "%s: a post %s stands in rock at %s. " % [zone_name, fixture, cell]
			for fixture: Rect2 in _fixtures(zone, grid, world_seed).slice(2):
				# The first two are the hatch and the spawn's own cell; the rest must be clear.
				if fixture.intersects(around) and not problem.contains(zone_name + ": a"):
					problem += "%s: a fixture %s is on the spawn %s." % [zone_name, fixture, spawn]
			for block: Rect2 in ZoneTrails.decor_footprints(zone, 0, {}, grid, world_seed):
				if block.intersects(around) and not problem.contains(zone_name + ": a"):
					problem += "%s: a block %s is on the spawn %s." % [zone_name, block, spawn]
			for prop: Dictionary in ZoneScatter.zone_props(zone, 0, world_seed, 1):
				var at: Vector3 = ZoneScatter.world_position(prop)
				if absf(at.x - spawn.x) < SPAWN_CLEAR_M and absf(at.z - spawn.z) < SPAWN_CLEAR_M and not problem.contains(zone_name + ": a"):
					problem += "%s: scatter prop %s is on the spawn %s." % [zone_name, prop.get("kind", "?"), spawn]
			if zone == VallesDepth.ZONE:
				for spot: Array in VallesHub.talus_spots(VallesDepth.plan_for(world_seed)):
					var t: Vector3 = spot[0]
					var half: float = float(spot[1]) * 0.5
					if absf(t.x - spawn.x) < half + SPAWN_CLEAR_M and absf(t.z - spawn.z) < 2.4 + SPAWN_CLEAR_M and problem.is_empty():
						problem += "%s: talus at %s is on the spawn %s." % [zone_name, t, spawn]
	return problem
