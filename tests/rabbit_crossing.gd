extends "res://tests/coop_farm.gd"

const Eggs := preload("res://tests/test_egg_runs.gd")

var _legs: Array[Array] = []


## The rules for a day's stands. test_stands_walk_*.gd calls this for every recorded farm day.
func stands_problem(world: int, day: int, before: Array, nests: Array) -> String:
	if _legs.is_empty():
		_legs = _traffic()
	var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
	var seen: Array[Vector2] = []
	for slot: int in RabbitCrossing.COUNT:
		var at := RabbitCrossing.place(GameState, slot, day)
		if not at.is_finite():
			continue
		var cell := Terrain.cell_at(at)
		var ground := FarmBorders.open_ground(world)
		if cell not in SurveyNails.paths(GameState) or cell in ground.dressing or not OldShapes.open(GameState, at) \
				or not ground.is_free(at, RabbitCrossing.RADIUS_M, {}) \
				or not clear_spot(at, world, before[0].finds + before[1].finds, before[0].homes) \
				or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0 or DrawnPaths.on_drawn_path(at, 0.9):
			return "Bad crossing at %s, seed %d, day %d." % [at, world, day]
		for leg: Array in _legs:
			if BiomeData.segment_gap(at, leg[0], leg[1]) < 3:
				return "Crossing at %s too close to %s." % [at, leg]
		for p: Vector2 in before[2] + before[3] + before[4] + before[5] + nests + seen:
			if at.distance_to(p) < (8 if p in seen else 4):
				return "Too close at %s and %s." % [at, p]
		seen.append(at)
	if seen.size() < 3 or seen.size() > 5:
		return "Seed %d day %d has %d crossings." % [world, day, seen.size()]
	if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]:
		return "Changed the warm morning."
	return ""

func _traffic() -> Array[Array]:
	var legs: Array[Array] = []
	for id: String in NpcRounds.ids():
		var points := NpcRounds.route_points(id)
		for i: int in points.size():
			if points[i].zone == "farm" and points[i - 1].zone == "farm":
				legs.append([points[i - 1].at, points[i].at])
	var stops := RoverAutopilot.stop_ids()
	for start: String in stops:
		for end: String in stops:
			var here := RoverAutopilot.stop_position(start)
			var goal := RoverAutopilot.stop_position(end)
			for hop: int in 12:
				if here == goal:
					break
				var next := RoverAutopilot.waypoint(here, goal)
				legs.append([Vector2(here.x, here.z), Vector2(next.x, next.z)])
				here = next
	return legs
