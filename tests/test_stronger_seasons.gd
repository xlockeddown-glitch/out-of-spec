extends RefCounted
## Slice 299: the seasons show. Ground tint, puddles, snow patches, sand drifts, no winter flowers.

const SEEDS: Array[int] = [11, 222, 3333]


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		EnvScatter.reset()
		SurfaceScatter.reset()


func test_each_season_has_its_own_ground_tint() -> String:
	var seen: Dictionary[Color, bool] = {}
	for season: StringName in EnvScatter.SEASONS:
		var tint: Color = EnvScatter.ground_season(season)
		if tint.a <= 0.0 or tint.a > 0.6:
			return "%s tint strength %.2f out of range" % [season, tint.a]
		seen[tint] = true
	if seen.size() != EnvScatter.SEASONS.size():
		return "two seasons share a ground tint"
	if EnvScatter.ground_season(&"nonsense").a != 0.0:
		return "an unknown season should not tint"
	return ""


func test_decals_follow_the_season() -> String:
	for world_seed: int in SEEDS:
		var counts: Dictionary[StringName, int] = {}
		for day: int in [3, 10, 17, 24]:
			for decal: Dictionary in EnvScatter.season_decals(world_seed, day):
				if decal["kind"] != &"sand":
					counts[decal["kind"]] = counts.get(decal["kind"], 0) + 1
		if counts.get(&"puddle", 0) < 5 or counts.get(&"snow", 0) < 5:
			return "seed %d: puddles %d, snow %d" % [world_seed, counts.get(&"puddle", 0), counts.get(&"snow", 0)]
		for decal: Dictionary in EnvScatter.season_decals(world_seed, 3):
			if decal["kind"] != &"sand":
				return "seed %d: spring has a %s decal" % [world_seed, decal["kind"]]
		for decal: Dictionary in EnvScatter.season_decals(world_seed, 17):
			if decal["kind"] == &"snow":
				return "seed %d: snow in autumn" % world_seed
		for day: int in [10, 24]:
			for decal: Dictionary in EnvScatter.season_decals(world_seed, day):
				if decal["kind"] == &"puddle":
					return "seed %d: puddle on day %d" % [world_seed, day]
		for decal: Dictionary in EnvScatter.season_decals(world_seed, 10):
			if decal["kind"] == &"snow":
				return "seed %d: snow in summer" % world_seed
		var seen: int = 0
		for day: int in range(1, 29):
			for decal: Dictionary in EnvScatter.season_decals(world_seed, day):
				seen += 1
				var at: Vector2 = decal["at"]
				var reach: float = decal["rx"]
				for i: int in 16:
					var p: Vector2 = at + Vector2.from_angle(float(i) * TAU / 16.0) * reach
					var cell: Vector2i = Terrain.cell_at(p)
					if BiomeData.is_road_cell(cell):
						return "seed %d day %d: a %s decal's rim reaches a road" % [world_seed, day, decal["kind"]]
					if EnvScatter._blocked.has(cell):
						return "seed %d day %d: a %s decal's rim reaches a keep-clear cell" % [world_seed, day, decal["kind"]]
		if seen == 0:
			return "seed %d: no decals to check" % world_seed
	return ""


func test_decals_are_the_same_every_call() -> String:
	for world_seed: int in SEEDS:
		for day: int in [10, 17, 24]:
			var first: Array[Dictionary] = EnvScatter.season_decals(world_seed, day)
			EnvScatter.reset()
			var second: Array[Dictionary] = EnvScatter.season_decals(world_seed, day)
			if first != second:
				return "seed %d day %d: decals differ between calls" % [world_seed, day]
	return ""


func test_decals_stay_off_roads_and_keep_clear() -> String:
	for world_seed: int in SEEDS:
		var blocked: Dictionary[Vector2i, bool] = BigScatter.keep_clear(world_seed)
		blocked.merge(SurfaceScatter.keep_clear(world_seed))
		for day: int in [17, 24]:
			for decal: Dictionary in EnvScatter.season_decals(world_seed, day):
				var cell: Vector2i = Terrain.cell_at(decal["at"])
				if blocked.has(cell) or BiomeData.is_road_cell(cell):
					return "seed %d day %d: %s decal on a road or keep-clear cell" % [world_seed, day, decal["kind"]]
				if BiomeData.biome_at(decal["at"]) == BiomeData.FARM:
					return "seed %d: decal inside the farm" % world_seed
	return ""


func test_sand_drifts_only_on_drift_days() -> String:
	var found: bool = false
	for world_seed: int in SEEDS:
		for day: int in range(1, 29):
			var has_sand: bool = false
			for decal: Dictionary in EnvScatter.season_decals(world_seed, day):
				if decal["kind"] == &"sand":
					has_sand = true
			if has_sand and not EnvScatter.drift_active(world_seed, day):
				return "seed %d day %d: sand without a drift" % [world_seed, day]
			if has_sand:
				found = true
	if not found:
		return "no sand drift in any seed over 28 days"
	return ""
