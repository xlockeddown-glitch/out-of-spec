extends RefCounted

const HOST: String = GameState.HOST_PLAYER_ID
const State: GDScript = preload("res://scripts/autoload/GameState.gd")


func test_two_hundred_days_of_open_ground() -> String:
	var context: Dictionary = LayoutSweep.lane_context()
	for world_seed: int in [0, 7, 99, 384, 424242]:
		var kept := SurfaceScatter.keep_clear(world_seed)
		var obstacles: Dictionary[Vector2i, String] = context.fixed.duplicate()
		for prop: Dictionary in BigScatter.props(world_seed):
			LayoutSweep._box(obstacles, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, "rock")
		var reachable := LayoutSweep._reachable(obstacles)
		var previous: Array[Dictionary] = []
		for day: int in 40:
			var today := Forage.for_day(world_seed, day)
			if today == previous or today != Forage.for_day(world_seed, day):
				return "The daily draw failed for seed %d day %d." % [world_seed, day]
			previous = today
			var problem := _check_day(today, kept, reachable, FarmBorders.open_ground(world_seed))
			if problem != "":
				return "Seed %d day %d. %s" % [world_seed, day, problem]
	return ""


func _check_day(today: Array[Dictionary], kept: Dictionary[Vector2i, bool], reachable: Dictionary[Vector2i, bool], ground: FarmBorders.Taken) -> String:
	var seen: Dictionary[String, Vector2] = {}
	var sides: Array[Vector2] = []
	var ring: int = 0
	var night: int = 0
	var salt: int = 0
	var worth: int = 0
	for find: Dictionary in today:
		var at: Vector2 = find.at
		var cell := Terrain.cell_at(at)
		var spec: Dictionary = Forage.KINDS[find.kind]
		if seen.has(find.id) or seen.values().any(func(other: Vector2) -> bool: return at.distance_to(other) < 6.0):
			return "Duplicate or crowded find %s." % find
		seen[find.id] = at
		if not ground.is_free(at, 0.65, FarmBorders._cells(at, 0.65, 0.0)) or kept.has(cell) or SurfaceScatter._rough_ground(cell):
			return "Bad ground at %s." % at
		if BiomeData.on_road(at) or OuterFill.on_drawn_path(at, 0.65) or Terrain.water_depth_m(at, true) > 0.0:
			return "Wet feet or traffic at %s." % at
		if not reachable.has(cell) and not Terrain.neighbors(cell).any(func(c: Vector2i) -> bool: return reachable.has(c)):
			return "No way to %s." % at
		for home: String in WildAnimals.HOME_SPOTS:
			var spot: Vector3 = WildAnimals.HOME_SPOTS[home]
			for pos: Vector3 in [spot, spot + WildAnimals.FIND_OFFSETS[home]]:
				if at.distance_to(Vector2(pos.x, pos.z)) < 5.0:
					return "Too near an animal at %s." % at
		for foot: Rect2 in ground.boxes:
			if at.distance_to(at.clamp(foot.position, foot.end)) < 5.0:
				return "Too close to %s at %s." % [foot, at]
		if spec.ring != (maxf(absf(at.x), absf(at.y)) >= 80.0) or (spec.night and not spec.ring):
			return "Wrong region for %s." % find
		if spec.ring:
			ring += 1
			var side := Vector2(signf(at.x), 0) if absf(at.x) > absf(at.y) else Vector2(0, signf(at.y))
			if not sides.has(side):
				sides.append(side)
		night += int(spec.night)
		if spec.item == "ice_salt":
			salt += spec.count
		worth += TradeRules.value_of(Forage.good(find.kind)) * int(spec.count)
	if today.size() != 20 or ring != 14 or night != 5 or sides.size() != 4 or salt > 1:
		return "Bad daily counts %s." % [[today.size(), ring, night, sides, salt]]
	# 12 stones, 2 packets, 1 ore, 4 shards and 1 salt total 88 CR at face value.
	if worth != 88 or worth >= 4 * int(GameState.crop("biscuit_reed").base_sell_credits):
		return "Finds worth %d CR should come in below four Biscuit Reeds." % worth
	return ""
