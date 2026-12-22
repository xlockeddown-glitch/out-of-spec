extends RefCounted

const REGRESSION_SEEDS: Array[int] = [0, 7, 99, 424242]
const SEEDS: Array[int] = [0, 7, 99]
const DAYS: Array[int] = [1, 2, 3]


func test_lane_regression_seeds() -> String:
	var lanes: Dictionary = LayoutSweep.lane_sweep(REGRESSION_SEEDS)
	if lanes["passed"] != REGRESSION_SEEDS.size() or not lanes["failures"].is_empty():
		return "Regression seeds with unreachable targets: %s" % str(lanes["failures"])
	return ""


func test_surface_budget_counts_and_ranges() -> String:
	var counts: Dictionary = LandMeasure.scatter_counts(SEEDS[0])
	var single: Dictionary = LayoutSweep.budget_sweep([SEEDS[0]])
	var summary: Dictionary = LayoutSweep.budget_sweep(SEEDS)
	for biome: String in counts:
		var expected: Dictionary = counts[biome]
		var measured: Dictionary = single[biome]
		var combined: Dictionary = summary[biome]
		for size: String in ["small", "big"]:
			var one: Dictionary = measured[size]
			var total: Dictionary = combined[size]
			if one["sum"] != expected[size] or one["n"] != 1:
				return "%s %s counts differ from LandMeasure" % [biome, size]
			var average: float = LayoutSweep.mean(total)
			if total["n"] != SEEDS.size() or average < total["min"] or average > total["max"]:
				return "%s %s has an invalid summary" % [biome, size]
	return ""


func test_fallback_counts() -> String:
	var zones: Dictionary = LayoutSweep.zone_sweep(SEEDS, DAYS)
	var fallback: Dictionary = zones["fallback"]
	var max_depths: Dictionary[String, int] = {
		MineDepth.ZONE: MineDepth.MAX_DEPTH,
		IceDepth.ZONE: IceDepth.MAX_DEPTH,
		AquiferDepth.ZONE: AquiferDepth.MAX_DEPTH,
	}
	for zone: String in max_depths:
		var depths: Dictionary = fallback[zone]
		for depth: int in range(2, max_depths[zone] + 1):
			var tally: Dictionary = depths[depth]
			var tries: int = tally["tries"]
			var fallbacks: int = tally["fallbacks"]
			if tries != SEEDS.size() * DAYS.size() or fallbacks < 0 or fallbacks > tries:
				return "%s depth %d has an invalid fallback tally" % [zone, depth]
			if zone == AquiferDepth.ZONE:
				var expected: int = 0
				for world_seed: int in SEEDS:
					for day: int in DAYS:
						var layout_data: Dictionary = AquiferDepth.layout(world_seed, depth, day)
						expected += int(not layout_data.has("plan"))
				if fallbacks != expected:
					return "Aquifer depth %d fallback tally disagrees with its plans" % depth
	return ""


func test_polar_hub_and_depth_tallies() -> String:
	var scatter: Dictionary = LayoutSweep.zone_sweep(SEEDS, DAYS)["scatter"]
	var depths: Dictionary = scatter[PolarDepth.ZONE]
	if not depths.has(0) or depths[0]["n"] != SEEDS.size() or depths[0]["max"] < 1:
		return "Polar Caps has no depth 0 hub tally"
	for depth: int in [1, 2, 3]:
		if not depths.has(depth) or depths[depth]["n"] != SEEDS.size() * DAYS.size():
			return "Polar Caps has no scatter tally for depth %d" % depth
		if (depths[depth]["max"] > 0) != (depth > 1):
			return "Polar Caps has the wrong scatter count at depth %d" % depth
	return ""


func test_sweeps_are_deterministic() -> String:
	if LayoutSweep.lane_sweep(SEEDS) != LayoutSweep.lane_sweep(SEEDS):
		return "Lane results changed"
	if LayoutSweep.budget_sweep(SEEDS) != LayoutSweep.budget_sweep(SEEDS):
		return "Surface budget results changed"
	if LayoutSweep.zone_sweep(SEEDS, DAYS) != LayoutSweep.zone_sweep(SEEDS, DAYS):
		return "Zone results changed"
	return ""


func test_zone_scatter_count() -> String:
	var world_seed: int = SEEDS[0]
	var day: int = DAYS[0]
	var layout_data: Dictionary = MineDepth.layout(world_seed, 2, day)
	var expected: int = ZoneScatter.zone_props(MineDepth.ZONE, 2, world_seed, day, layout_data).size()
	var zones: Dictionary = LayoutSweep.zone_sweep([world_seed], [day])
	var scatter: Dictionary = zones["scatter"]
	var mine: Dictionary = scatter[MineDepth.ZONE]
	var tally: Dictionary = mine[2]
	if tally["n"] != 1 or tally["min"] != expected or tally["max"] != expected or tally["sum"] != expected:
		return "Mine depth 2 scatter tally disagrees with zone_props"
	return ""


func test_lane_result_flags_blocked_lane_cell() -> String:
	var context: Dictionary = LayoutSweep.lane_context()
	var lane: Dictionary[Vector2i, bool] = context["lane"]
	var fixed: Dictionary[Vector2i, String] = context["fixed"]
	var blocked: Dictionary[Vector2i, String] = fixed.duplicate()
	blocked[lane.keys()[0]] = "test block"
	var changed: Dictionary = context.duplicate()
	changed["fixed"] = blocked
	var result: Dictionary = LayoutSweep.lane_result(SEEDS[0], changed)
	var problem: String = result["problem"]
	if problem.is_empty():
		return "A blocked lane cell did not produce a problem"
	var sweep_context: Dictionary = LayoutSweep.lane_result(SEEDS[0], context)
	var clean: String = sweep_context["problem"]
	if not clean.is_empty():
		return "Unmodified context already has a problem: %s" % clean
	return ""


func test_lane_result_flags_walled_in_target() -> String:
	var context: Dictionary = LayoutSweep.lane_context()
	var targets: Dictionary[String, Vector2] = context["targets"]
	var label: String = targets.keys()[0]
	var centre: Vector2i = Terrain.cell_at(targets[label])
	var fixed: Dictionary[Vector2i, String] = context["fixed"]
	var walled: Dictionary[Vector2i, String] = fixed.duplicate()
	for z: int in range(centre.y - 8, centre.y + 9):
		for x: int in range(centre.x - 8, centre.x + 9):
			walled[Vector2i(x, z)] = "test wall"
	var changed: Dictionary = context.duplicate()
	changed["fixed"] = walled
	var result: Dictionary = LayoutSweep.lane_result(SEEDS[0], changed)
	var unreachable: Array[String] = result["unreachable"]
	if not unreachable.has(label):
		return "Walled-in target %s is not listed as unreachable" % label
	var problem: String = result["problem"]
	if problem.is_empty():
		return "Walled-in target %s produced no problem" % label
	return ""


func test_fell_back_aquifer_follows_plan() -> String:
	var world_seed: int = SEEDS[0]
	var day: int = DAYS[0]
	var with_basins: Dictionary = AquiferDepth.layout(world_seed, 2, day).duplicate()
	with_basins["plan"] = &"basins"
	var without: Dictionary = with_basins.duplicate()
	without.erase("plan")
	if not LayoutSweep.fell_back(AquiferDepth.ZONE, 2, world_seed, day, without):
		return "Aquifer layout without a plan did not count as a fallback"
	if LayoutSweep.fell_back(AquiferDepth.ZONE, 2, world_seed, day, with_basins):
		return "Aquifer layout with a plan counted as a fallback"
	for zone: String in LayoutSweep.FALLBACK_DEPTHS:
		if LayoutSweep.fell_back(zone, 1, world_seed, day, without):
			return "%s depth 1 counted as a fallback" % zone
	return ""


func test_fell_back_matches_real_grid() -> String:
	for zone: String in [MineDepth.ZONE, IceDepth.ZONE]:
		for depth: int in range(2, LayoutSweep.FALLBACK_DEPTHS[zone] + 1):
			for world_seed: int in SEEDS:
				for day: int in DAYS:
					var layout_data: Dictionary
					if zone == MineDepth.ZONE:
						layout_data = MineDepth.layout(world_seed, depth, day)
					else:
						layout_data = IceDepth.layout(world_seed, depth, day)
					var candidate: PackedStringArray = LayoutSweep.candidate_grid(zone, depth, world_seed, day, layout_data)
					var fell: bool = LayoutSweep.fell_back(zone, depth, world_seed, day, layout_data)
					var same: bool = layout_data["grid"] == candidate
					if fell == same:
						return "%s d%d seed %d day %d: fell_back %s but grid match is %s" % [zone, depth, world_seed, day, fell, same]
	return ""
