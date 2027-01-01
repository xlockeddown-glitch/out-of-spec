extends RefCounted

const LEGACY: Dictionary[StringName, Vector2] = {
	&"RockA": Vector2(-17, -10), &"RockB": Vector2(-9, -17),
	&"RockC": Vector2(27, 3), &"RockD": Vector2(5, -16),
}


func test_legacy_positions() -> String:
	if FarmBoulders.layout(0) != LEGACY:
		return "Seed zero moved an authored rock"
	return ""


func test_seed_changes_layout_and_reset_repeats_it() -> String:
	var different: int = 0
	for world_seed: int in [1, 3, 5, 7]:
		var before: Dictionary[StringName, Vector2] = FarmBoulders.layout(world_seed)
		if before != FarmBoulders.layout(world_seed + 1):
			different += 1
		FarmBoulders.reset()
		if before != FarmBoulders.layout(world_seed):
			return "Layout changed after reset for seed %d" % world_seed
	return "" if different >= 2 else "Too few seeds moved the rocks"


## [PLACEHOLDER] Check the placement distances independently of the sampler.
func test_clearance_across_seeds() -> String:
	var boxes: Array[Vector4] = BiomeData.first_spots(0)
	for box: Vector4 in FarmBoulders.ROCKS.values():
		boxes.erase(box)
	for world_seed: int in range(1, 13):
		var rocks: Dictionary[StringName, Vector2] = FarmBoulders.layout(world_seed)
		for id: StringName in LEGACY:
			var at: Vector2 = FarmBoulders.position_of(id, world_seed)
			var half: Vector2 = FarmBoulders.half_size(id)
			var prefix: String = "Seed %d %s at %s " % [world_seed, id, at]
			if _overlaps(at, half, Vector2(0, 2), Vector2(1.2, 1.6)):
				return prefix + "covers the rover start"
			if _overlaps(at, half, Vector2(16.5, -2), Vector2(4, 3.5)):
				return prefix + "covers the rover pad"
			for other: StringName in rocks:
				if other == id:
					continue
				if at.distance_to(rocks[other]) < 8.0 or _overlaps(at, half + Vector2.ONE * 2.5, rocks[other], FarmBoulders.half_size(other)):
					return prefix + "too close to " + String(other)
			if at == LEGACY[id]:
				continue
			var problem: String = _problem(at, half, boxes)
			if problem != "":
				return prefix + problem
	return ""


func _overlaps(at: Vector2, half: Vector2, other: Vector2, size: Vector2) -> bool:
	return Rect2(at - half, half * 2).intersects(Rect2(other - size, size * 2))


func _problem(at: Vector2, half: Vector2, boxes: Array[Vector4]) -> String:
	if at != at.round() or at.length() > 30.0 or maxf(absf(at.x), absf(at.y)) < 18.0:
		return "outside the sampling range"
	if _overlaps(at, half, Vector2.ZERO, Vector2.ONE * (BiomeData.PLOT_HALF_M + BiomeData.PLOT_CLEAR_M)):
		return "touches the plot"
	for box: Vector4 in boxes:
		if _overlaps(at, half + Vector2.ONE * 2.5, Vector2(box.x, box.y), Vector2(box.z, box.w)):
			return "too close to %s" % box
	var first: Vector2i = Terrain.cell_at(at - half)
	var last: Vector2i = Terrain.cell_at(at + half)
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			var middle := (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
			if BiomeData.is_road_cell(cell) or BiomeMarkers.is_blocked_cell(cell) or BiomeData.on_road(middle):
				return "covers a road or marker at %s" % cell
	var reach: float = maxf(half.x, half.y)
	if BiomeData.branch_gap(at) < BigScatter.BRANCH_HALF_M + 1.0 + reach:
		return "too close to a branch"
	for post: Dictionary in ExitSignposts.signs():
		if at.distance_to(post["at"]) <= 3.0:
			return "too close to a sign"
	for biome: StringName in BiomeData.ids():
		for lamp: Vector2 in RoadLamps.spots(biome):
			if at.distance_to(lamp) <= 3.0:
				return "too close to a lamp"
	var road: Vector2 = Terrain.RELAY_WAY * clampf(at.dot(Terrain.RELAY_WAY), 0.0, Terrain.RELAY.length())
	if at.distance_to(road) < Terrain.ROAD_LEVEL_M + reach:
		return "on the relay strip"
	if BiomeData.pad_spread_m(at) > BiomeData.PAD_SPREAD_MAX_M:
		return "on uneven ground"
	return ""


func test_scatter_reserves_seeded_centres() -> String:
	for world_seed: int in [1, 2]:
		var blocked: Dictionary[Vector2i, bool] = SurfaceScatter.shared_keep_clear(world_seed, false)
		for at: Vector2 in FarmBoulders.layout(world_seed).values():
			if not blocked.has(Terrain.cell_at(at)):
				return "Scatter can cover %s for seed %d" % [at, world_seed]
	return ""


func test_most_rocks_leave_their_legacy_spot() -> String:
	# Slice 335: the network's roads cover more of the farm surround, so fewer free spots are
	# left and seed 1 now keeps two rocks where they were (retaking the draw would move rocks on
	# every existing farm). Every seed must still move at least two, and all but one seed three.
	var short: Array[int] = []
	for world_seed: int in range(1, 13):
		var moved: int = 0
		for id: StringName in LEGACY:
			if FarmBoulders.position_of(id, world_seed) != LEGACY[id]:
				moved += 1
		if moved < 2:
			return "Seed %d left %d rocks at legacy spots" % [world_seed, 4 - moved]
		if moved < 3:
			short.append(world_seed)
	if short.size() > 1:
		return "Seeds %s each left two rocks at legacy spots" % [short]
	return ""


func test_saved_pose_is_pushed_out_of_a_seeded_rock() -> String:
	for world_seed: int in [1, 7, 99]:
		var laid: Dictionary[StringName, Vector2] = FarmBoulders.layout(world_seed)
		for id: StringName in laid:
			var out: Vector2 = FarmBoulders.clear_of_rocks(laid[id], world_seed)
			var half: Vector2 = FarmBoulders.half_size(id)
			var d: Vector2 = out - laid[id]
			if absf(d.x) < half.x and absf(d.y) < half.y:
				return "Pose still inside %s for seed %d" % [id, world_seed]
	if FarmBoulders.clear_of_rocks(LEGACY[&"RockA"], 0) != LEGACY[&"RockA"]:
		return "Seed zero pose was moved"
	return ""
