extends RefCounted
## Slices 205 and 206: branch roads to the zone pads. BFS along the roads
## from the farm, a 6 m clear strip, and lamps that light at each zone's band start.

const ZONES: Array[StringName] = [
	&"valles_marineris", &"olympus_caves", &"polar_caps",
	&"flooded_aquifer", &"colony_mine", &"ice_caves",
]
const SEEDS: Array[int] = [0, 7, 99, 424242]
## Joins the farm's level circle to a road that starts a little outside it.
const FARM_REACH_M: float = Terrain.FARM_LEVEL_M + BiomeData.ROAD_START_SLACK_M


func test_each_far_pad_has_a_sound_branch_road() -> String:
	for line: String in BiomeData.problems(BiomeData.raw_rows()):
		return line
	var branches: Dictionary[StringName, Array] = BiomeData.branches()
	if branches.size() != ZONES.size():
		return "Expected %d branch roads, got %s" % [ZONES.size(), branches.keys()]
	for zone: StringName in ZONES:
		if not branches.has(zone):
			return "%s has no branch road" % zone
		var end: Vector2 = branches[zone].back()
		if end.distance_to(BiomeData.zone_pad(zone)) > BiomeData.PAD_HALF_M + BiomeData.ROAD_END_SLACK_M:
			return "%s's road ends at %s, not at its pad" % [zone, end]
		for i: int in range(branches[zone].size() - 1):
			var a: Vector2 = branches[zone][i]
			var b: Vector2 = branches[zone][i + 1]
			for k: int in ceili(a.distance_to(b)) + 1:
				var cell: Vector2i = Terrain.cell_at(a.move_toward(b, k))
				if not BiomeData.is_road_cell(cell):
					return "%s: %s on the road is not a road cell" % [zone, cell]
	return ""


func test_a_branch_that_starts_nowhere_is_refused() -> String:
	# Branch starts are named nodes now. Disconnect Valles at a valid but
	# unjoined junction to exercise the same failure without a malformed point.
	var original: Dictionary = StationLayout._table()
	var table: Dictionary = original.duplicate(true)
	table["junctions"].append({"id": "stranded_fork", "at": [60, 17]})
	for row: Dictionary in table["paths"]:
		if row["to"] == "valles_pad":
			row["from"] = "stranded_fork"
	StationLayout._data = table
	PathNetwork.reset()
	var branch: Array = BiomeData.branches()[&"valles_marineris"]
	var found: Array[String] = PathNetwork.problems()
	StationLayout._data = original
	PathNetwork.reset()
	if not branch.is_empty() or not found.has("valles_pad is not joined to the farm"):
		return "The stranded Valles branch must be unreachable and diagnosed: %s" % [found]
	return ""


func test_a_branch_row_in_the_biome_table_is_named() -> String:
	var polar: Array = [[-31, 12], [-52, 22], [-76, 25.5]]
	var rows: Array = BiomeData.raw_rows()
	for row: Variant in rows:
		if (row as Dictionary)["id"] == "badlands":
			(row as Dictionary)["branches"] = [{"zone": "polar_caps", "road": polar}]
	var found: Array[String] = BiomeData.problems(rows)
	if not found.any(func(line: String) -> bool: return line.begins_with("badlands: branches belongs to the path network")):
		return "A branches list in a biome row was not named: %s" % [found]
	return ""


func test_a_malformed_road_elsewhere_is_reported_not_a_crash() -> String:
	for bad: Variant in [null, [1], ["a", "b"]]:
		var rows: Array = BiomeData.raw_rows()
		for row: Variant in rows:
			if (row as Dictionary)["id"] == "frost_flats":
				(row as Dictionary)["road"] = [bad, [0, -60]]
		if BiomeData.problems(rows).is_empty():
			return "The bad waypoint %s passed" % [bad]
	return ""


func test_a_route_runs_from_the_farm_along_roads_to_each_pad() -> String:
	var context: Dictionary = LayoutSweep.lane_context()
	for world_seed: int in SEEDS:
		var obstacles: Dictionary[Vector2i, String] = (context["fixed"] as Dictionary[Vector2i, String]).duplicate()
		for prop: Dictionary in BigScatter.props(world_seed):
			var size: Vector3 = prop["size"]
			LayoutSweep._box(obstacles, prop["at"], Vector2(size.x, size.z) * 0.5, str(prop["kind"]))
		var seen: Dictionary[Vector2i, bool] = _walk(obstacles)
		for zone: StringName in ZONES:
			var end: Vector2 = BiomeData.branches()[zone].back()
			if not seen.has(Terrain.cell_at(end)) or not LayoutSweep._has_approach(seen, end):
				return "Seed %d: no road route from the farm to %s" % [world_seed, zone]
	return ""


func test_the_near_pad_lanes_start_where_a_rover_can_join_them() -> String:
	# Aquifer and Mine now leave their approach at the northwest and north gates.
	# Their old starts on the farm's 33 m circle are inside the new network routes.
	var forks: Dictionary[StringName, Array] = {
		&"flooded_aquifer": ["gate_northwest", &"lab_quarter"],
		&"colony_mine": ["gate_north", &"frost_flats"],
		&"ice_caves": ["frost_gate", &"frost_flats"],
	}
	var branches: Dictionary[StringName, Array] = BiomeData.branches()
	for zone: StringName in forks:
		var fork: String = forks[zone][0]
		var biome: StringName = forks[zone][1]
		var start: Vector2 = PathNetwork.node_at(fork)
		if branches[zone].is_empty() or branches[zone].front() != start:
			return "%s's lane must start at %s" % [zone, fork]
		if BiomeData._gap_to(start, [BiomeData.road(biome)]) > BiomeData.ROAD_END_SLACK_M:
			return "%s's lane must join the %s road at %s" % [zone, biome, fork]
	return ""


## The farm's level ground reaches the Aquifer's and Mine's pads by itself, so each
## lane is also walked on its own road cells only, from its start to its end.
func test_each_branch_can_be_driven_along_its_own_lane() -> String:
	var fixed: Dictionary[Vector2i, String] = LayoutSweep.lane_context()["fixed"]
	for world_seed: int in SEEDS:
		var obstacles: Dictionary[Vector2i, String] = fixed.duplicate()
		for prop: Dictionary in BigScatter.props(world_seed):
			var size: Vector3 = prop["size"]
			LayoutSweep._box(obstacles, prop["at"], Vector2(size.x, size.z) * 0.5, str(prop["kind"]))
		for zone: StringName in ZONES:
			var points: Array = BiomeData.branches()[zone]
			var start: Vector2i = Terrain.cell_at(points.front())
			var end: Vector2i = Terrain.cell_at(points.back())
			var seen: Dictionary[Vector2i, bool] = {start: true}
			var pending: Array[Vector2i] = [start]
			while not pending.is_empty():
				var cell: Vector2i = pending.pop_back()
				for step: Vector2i in LayoutSweep.DIRECTIONS:
					var next: Vector2i = cell + step
					var middle: Vector2 = (Vector2(next) + Vector2.ONE * 0.5) * Terrain.CELL_M
					if seen.has(next) or obstacles.has(next) or _line_gap(middle, points) > Terrain.CELL_M:
						continue
					if not BiomeData.is_road_cell(next) and next != end:
						continue
					seen[next] = true
					pending.append(next)
			if not seen.has(end):
				return "Seed %d: %s cannot be driven along its lane" % [world_seed, zone]
	return ""


func test_the_near_pad_lamps_stand_outside_the_pads_use_reach() -> String:
	for zone: StringName in [&"flooded_aquifer", &"colony_mine", &"ice_caves", &"valles_marineris"]:
		for at: Vector2 in RoadLamps.spots(zone):
			if at.distance_to(BiomeData.zone_pad(zone)) <= GameState.TUNNEL_PAD_REACH_M:
				return "%s: the lamp at %s is within the pad's use reach" % [zone, at]
	# Slice 335: the Valles branch runs in from the Wash Fork, long enough to light along
	# the way instead of only at its pad's corners.
	var lit: int = RoadLamps.spots(&"valles_marineris").size()
	if lit != 3:
		return "Valles should light three lamps along its branch, got %d lamps" % lit
	return ""


func _line_gap(at: Vector2, points: Array) -> float:
	var best: float = INF
	for i: int in range(points.size() - 1):
		best = minf(best, Geometry2D.get_closest_point_to_segment(at, points[i], points[i + 1]).distance_to(at))
	return best


## The diggable cells whose middle is on this branch's own 3 m road.
func _diggable_cells(zone: StringName) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var points: Array = BiomeData.branches()[zone]
	for i: int in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		for k: int in ceili(a.distance_to(b) * 4.0) + 1:
			var on_line: Vector2 = a.move_toward(b, k * 0.25)
			for x: int in range(-1, 2):
				for y: int in range(-1, 2):
					var cell: Vector2i = Terrain.cell_at(on_line) + Vector2i(x, y)
					var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
					if not out.has(cell) and Terrain.can_dig(cell) and _line_gap(middle, points) <= BiomeData.ROAD_HALF_M:
						out.append(cell)
	return out


func test_a_blocked_branch_road_is_noticed() -> String:
	for zone: StringName in ZONES:
		var points: Array = BiomeData.branches()[zone]
		var end: Vector2 = points.back()
		var middle: Vector2 = (points[points.size() - 2] as Vector2).lerp(end, 0.5)
		var obstacles: Dictionary[Vector2i, String] = {}
		LayoutSweep._box(obstacles, middle, Vector2.ONE * 4.0, "block")
		if _walk(obstacles).has(Terrain.cell_at(end)):
			return "%s: a blocked road still reaches its pad" % zone
	return ""


## The cells a rover reaches from the farm on road cells and the farm's level ground.
func _walk(obstacles: Dictionary[Vector2i, String]) -> Dictionary[Vector2i, bool]:
	var start: Vector2i = Terrain.cell_at(BiomeData.centre(BiomeData.FARM))
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var pending: Array[Vector2i] = [start]
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_back()
		for step: Vector2i in LayoutSweep.DIRECTIONS:
			var next: Vector2i = cell + step
			if seen.has(next) or obstacles.has(next):
				continue
			var middle: Vector2 = (Vector2(next) + Vector2.ONE * 0.5) * Terrain.CELL_M
			if middle.length() > FARM_REACH_M and not BiomeData.is_road_cell(next):
				continue
			seen[next] = true
			pending.append(next)
	return seen


func test_each_branch_keeps_a_lane_six_metres_wide() -> String:
	if BigScatter.BRANCH_HALF_M * 2.0 < 6.0 or BigScatter.TURN_RADIUS_M * 2.0 < 8.0:
		return "The branch strip or its turning space is too narrow"
	var context: Dictionary = LayoutSweep.lane_context()
	var lane: Dictionary[Vector2i, bool] = context["lane"]
	var branch: Dictionary[Vector2i, bool] = BigScatter.branch_cells()
	for cell: Vector2i in branch:
		if not lane.has(cell):
			return "The sweep's lane check misses branch cell %s" % cell
		if (context["fixed"] as Dictionary).has(cell):
			return "%s stands in a branch lane at cell %s" % [context["fixed"][cell], cell]
	for world_seed: int in SEEDS:
		for prop: Dictionary in BigScatter.props(world_seed):
			for cell: Vector2i in prop["cells"]:
				if branch.has(cell):
					return "Seed %d: %s in a branch lane at %s" % [world_seed, prop["kind"], cell]
		for prop: Dictionary in SurfaceScatter.props(world_seed):
			if BiomeData.branch_gap(prop["at"]) < BigScatter.BRANCH_HALF_M:
				return "Seed %d: small clutter on a branch lane at %s" % [world_seed, prop["at"]]
			for zone: StringName in ZONES:
				if (BiomeData.branches()[zone].back() as Vector2).distance_to(prop["at"]) < BigScatter.TURN_RADIUS_M:
					return "Seed %d: small clutter in %s's turning space at %s" % [world_seed, zone, prop["at"]]
	for plant: HillDressing.Placed in HillDressing.plants():
		if BiomeData.branch_gap(Vector2(plant.at.x, plant.at.z)) <= BiomeData.ROAD_HALF_M + plant.half_m():
			return "A plant grows on a branch road at %s" % plant.at
	return ""


func test_branch_roads_refuse_digging_and_stone() -> String:
	var none: Dictionary[Vector2i, int] = {}
	for zone: StringName in ZONES:
		var cells: Array[Vector2i] = _diggable_cells(zone)
		if cells.is_empty():
			return "%s has no diggable road cell" % zone
		# The lane's middle too: on the farm's level ground that refuses digging and stone first.
		var points: Array = BiomeData.branches()[zone]
		cells.append(Terrain.cell_at((points[points.size() - 2] as Vector2).lerp(points.back(), 0.5)))
		for cell: Vector2i in cells:
			var refusal: String = BiomeData.ROAD_TEXT if Terrain.can_dig(cell) else "This ground can't be dug."
			# Slice 334: the Aquifer pad is kept clear whole, and its box covers the road's end.
			if (BiomeMarkers.is_blocked_cell(cell) or BiomeMarkers.is_pad_cell(cell)) and Terrain.can_dig(cell):
				refusal = BiomeMarkers.BLOCKED_TEXT
			if Terrain.dig_problem(cell, none, GameState.world_seed, {}) != refusal:
				return "%s: digging its road says '%s'" % [zone, Terrain.dig_problem(cell, none, GameState.world_seed, {})]
			var no_pieces: Dictionary[Vector2i, int] = {}
			var no_rovers: Array[Transform3D] = []
			var stone: String = StonePieces.problem(cell, StonePieces.WALL, no_pieces, no_rovers, none, GameState.world_seed)
			var no_stone: String = BiomeData.ROAD_TEXT if Terrain.can_dig(cell) else "Nothing can be built on this ground."
			if (BiomeMarkers.is_blocked_cell(cell) or BiomeMarkers.is_pad_cell(cell)) and Terrain.can_dig(cell):
				no_stone = BiomeMarkers.BLOCKED_TEXT
			if stone != no_stone:
				return "%s: a wall on its road says '%s'" % [zone, stone]
			var commands: Node = load("res://scripts/autoload/FarmCommands.gd").new()
			var refused: Variant = commands.execute("player_1", &"place_stone", [Vector3i(cell.x, 0, cell.y), StonePieces.WALL])
			commands.free()
			if refused != no_stone:
				return "%s: the host's answer to a wall was '%s'" % [zone, refused]
	return ""


func test_an_old_save_with_digging_and_stone_on_a_branch_loads_and_can_be_put_right() -> String:
	for zone: StringName in ZONES:
		# Slice 425: old digging and stone on the coffee truck's way are cleared on a load.
		var cells: Array[Vector2i] = _diggable_cells(zone).filter(func(cell: Vector2i) -> bool: return not CoffeeTruck.on_lane(cell))
		if cells.size() < 2:
			return "%s has %d diggable road cells, need 2" % [zone, cells.size()]
		var dug_at: Vector2i = cells.front()
		var wall_at: Vector2i = cells.back()
		var gs: Node = load("res://scripts/autoload/GameState.gd").new()
		gs.dug[dug_at] = 1
		gs.stone_pieces[wall_at] = StonePieces.WALL
		gs.stone = 0
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var other: Node = load("res://scripts/autoload/GameState.gd").new()
		var bad: String = other.farm_from_dict(data)
		if bad == "" and (not other.dug.has(dug_at) or not other.stone_pieces.has(wall_at)):
			bad = "the old digging or stone did not load"
		if bad == "" and other.fill(Vector3i(dug_at.x, 0, dug_at.y)) != "":
			bad = "the old digging could not be filled"
		if bad == "" and other.place_stone(Vector3i(wall_at.x, 0, wall_at.y), StonePieces.TAKE_UP) != "":
			bad = "the old wall could not be taken up"
		gs.free()
		other.free()
		if bad != "":
			return "%s: %s" % [zone, bad]
	return ""


func test_each_branch_lights_when_its_own_zone_opens() -> String:
	var days: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 22.0)  # road lamps glow at night
	var lamps := RoadLamps.new()
	lamps.build({})
	var before: int = GameState.lab_xp
	var fail: String = ""
	for zone: StringName in ZONES:
		var start: int = ZoneData.band_of(ZoneData.zone(zone)).x
		GameState.lab_xp = GameState.xp_for_level(start - 1)
		lamps.refresh()
		if lamps.lamp_count(zone) < 2:
			fail = "%s has %d lamps" % [zone, lamps.lamp_count(zone)]
		elif lamps.is_lit(zone) or _lit_heads(lamps, zone) != 0:
			fail = "%s is lit below lab level %d" % [zone, start]
		GameState.lab_xp = GameState.xp_for_level(start)
		lamps.refresh()
		if fail == "" and (not lamps.is_lit(zone) or _lit_heads(lamps, zone) != lamps.lamp_count(zone)):
			fail = "%s is dark at lab level %d" % [zone, start]
		if fail == "" and RoadLamps.is_open(zone, BiomeData.opens(&"badlands")["lab_level"], 99):
			fail = "%s lights with the Badlands" % zone
		if fail != "":
			break
	GameClock.elapsed_days = days
	GameState.lab_xp = before
	lamps.free()
	return fail


func _lit_heads(lamps: RoadLamps, zone: StringName) -> int:
	var count: int = 0
	for i: int in lamps.lamp_count(zone):
		var head: MeshInstance3D = lamps.get_node("Lamp_%s_%d/Head" % [zone, i])
		if (head.material_override as StandardMaterial3D).emission_enabled:
			count += 1
	return count
