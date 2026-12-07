extends RefCounted
## Slice 205: branch roads to the Valles, Olympus and Polar pads. BFS along the roads
## from the farm, a 6 m clear strip, and lamps that light at each zone's band start.

const ZONES: Array[StringName] = [&"valles_marineris", &"olympus_caves", &"polar_caps"]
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
	var rows: Array = BiomeData.raw_rows()
	for row: Variant in rows:
		if (row as Dictionary)["id"] == "badlands":
			(row as Dictionary)["branches"] = [{"zone": "polar_caps", "road": [[-60, 25], [-76, 25.5]]}]
	for line: String in BiomeData.problems(rows):
		if line.begins_with("polar_caps: road starts"):
			return ""
	return "A branch starting off every road passed: %s" % [BiomeData.problems(rows)]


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
			if not LayoutSweep._has_approach(seen, end):
				return "Seed %d: no road route from the farm to %s" % [world_seed, zone]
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
	for plant: HillDressing.Placed in HillDressing.plants():
		if BiomeData.on_road(Vector2(plant.at.x, plant.at.z)) and BiomeData.branch_gap(Vector2(plant.at.x, plant.at.z)) <= BiomeData.ROAD_HALF_M:
			return "A plant grows on a branch road at %s" % plant.at
	return ""


func test_branch_roads_refuse_digging_and_stone() -> String:
	var none: Dictionary[Vector2i, int] = {}
	for zone: StringName in ZONES:
		var points: Array = BiomeData.branches()[zone]
		var cell: Vector2i = Terrain.cell_at((points[points.size() - 2] as Vector2).lerp(points.back(), 0.5))
		if Terrain.dig_problem(cell, none) != BiomeData.ROAD_TEXT:
			return "%s: digging its road says '%s'" % [zone, Terrain.dig_problem(cell, none)]
	return ""


func test_each_branch_lights_when_its_own_zone_opens() -> String:
	var lamps := RoadLamps.new()
	lamps.build({})
	var fail: String = ""
	for zone: StringName in ZONES:
		var start: int = ZoneData.band_of(ZoneData.zone(zone)).x
		if lamps.lamp_count(zone) < 2:
			fail = "%s has %d lamps" % [zone, lamps.lamp_count(zone)]
		elif RoadLamps.is_open(zone, start - 1, 99) or not RoadLamps.is_open(zone, start, 0):
			fail = "%s does not open exactly at lab level %d" % [zone, start]
		elif RoadLamps.is_open(zone, BiomeData.opens(&"badlands")["lab_level"], 99):
			fail = "%s lights with the Badlands" % zone
	lamps.free()
	return fail
