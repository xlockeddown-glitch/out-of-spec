extends RefCounted

func test_two_hundred_days() -> String:
	var context := LayoutSweep.lane_context()
	for world_seed: int in [0, 7, 99, 384, 424242]:
		var obstacles: Dictionary[Vector2i, String] = context.fixed.duplicate()
		for prop: Dictionary in BigScatter.props(world_seed):
			LayoutSweep._box(obstacles, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, "rock")
		var reachable := LayoutSweep._reachable(obstacles)
		var previous: Array[Dictionary] = []
		for day: int in 40:
			var today := Meetings.for_day(world_seed, day)
			if today == previous or today != Meetings.for_day(world_seed, day):
				return "The daily layout did not change or did not repeat."
			previous = today
			var problem := _check(today, Forage.for_day(world_seed, day), FarmBorders.open_ground(world_seed), reachable)
			if problem != "":
				return "Seed %d day %d. %s" % [world_seed, day, problem]
	return ""


func _check(today: Array[Dictionary], finds: Array[Dictionary], ground: FarmBorders.Taken, reachable: Dictionary) -> String:
	var counts: Dictionary = {}
	var sides: Dictionary = {}
	var gifts: int = 0
	var seen: Dictionary = {}
	for m: Dictionary in today:
		var at: Vector2 = m.at
		if seen.has(m.id) or seen.values().any(func(p: Vector2) -> bool: return at.distance_to(p) < 20):
			return "Crowded or repeated meeting %s." % m
		seen[m.id] = at
		if not ground.is_free(at, 4, FarmBorders._cells(at, 4, 0)) or not reachable.has(Terrain.cell_at(at)):
			return "Blocked ground at %s." % at
		if OuterFill.on_drawn_path(at, 4) or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0:
			return "Traffic or wet ground at %s." % at
		for p: Vector3 in WildAnimals.HOME_SPOTS.values():
			if at.distance_to(Vector2(p.x, p.z)) < 15:
				return "Too near a feeding spot."
		if finds.any(func(f: Dictionary) -> bool: return at.distance_to(f.at) < 8):
			return "Too near a find."
		var ring: bool = maxf(absf(at.x), absf(at.y)) >= 80
		if m.kind != "night_rabbits" and ring != (m.kind in ["pair", "file", "far_hen", "sleepers"]):
			return "Wrong region for %s." % m
		if ring:
			sides[Vector2(signf(at.x), 0) if absf(at.x) > 80 else Vector2(0, signf(at.y))] = true
		counts[m.kind] = int(counts.get(m.kind, 0)) + 1
		if m.gift in ["stone", "seed_stock"]:
			gifts += 1
	if gifts != 1 or sides.size() != 4 or counts != {"chicks": 1, "lookout": 1, "pair": 2, "file": 1, "far_hen": 1, "night_rabbits": 2, "sleepers": 1}:
		return "Got %s, %d sides, %d gifts." % [counts, sides.size(), gifts]
	return ""


func test_clock_loops() -> String:
	var host := Meetings.for_day(384, 1)
	var guest := Meetings.for_day(384, 1)
	for i: int in host.size():
		for minute: int in 1440:
			var at := Meetings.at_time(host[i], minute)
			if at.distance_to(host[i].at) > 3 or at != Meetings.at_time(guest[i], minute) or at != Meetings.at_time(host[i], minute + 1440):
				return "Loop left home or disagreed at %s." % minute
	return ""
