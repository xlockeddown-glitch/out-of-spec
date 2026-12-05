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
						expected += int(not layout_data.has("basins"))
				if fallbacks != expected:
					return "Aquifer depth %d fallback tally disagrees with basins" % depth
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
