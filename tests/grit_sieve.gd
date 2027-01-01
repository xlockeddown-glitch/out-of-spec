extends "res://tests/coop_farm.gd"

const Eggs := preload("res://tests/test_egg_runs.gd")

## The rules for a day's stands. test_stands_walk_*.gd calls this for every recorded farm day.
func stands_problem(world: int, day: int, before: Array, nests: Array) -> String:
	var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
	var sites := GritSieve.spots(world, day)
	if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]:
		return "Changed the dew cache."
	var used: Array[Vector2] = []
	var ground := FarmBorders.open_ground(world)
	var finds: Array[Dictionary] = before[0].finds + before[1].finds
	for slot: int in GritSieve.COUNT:
		var at := GritSieve.place(GameState, slot, day)
		if not at.is_finite():
			continue
		var cell := Terrain.cell_at(at)
		if cell not in SurveyNails.paths(GameState) or cell in GritSieve._traffic or CoffeeTruck.on_lane(cell) \
				or BiomeData.on_road(at) or DrawnPaths.on_drawn_path(at, 0.9) or Terrain.water_depth_m(at, true) > 0 \
				or not clear_spot(at, world, finds, before[0].homes):
			return "Bad ground at %s on %d day %d." % [at, world, day]
		for p: Vector2 in before[2] + before[3] + before[4] + before[5] + nests + used:
			if p.distance_to(at) < 4:
				return "Crowded a stop at %s." % p
		used.append(at)
	if used.size() < 3 or used.size() > 5:
		return "Got %d heaps on %d day %d." % [used.size(), world, day]
	GritSieve._day = -1
	return "" if sites == GritSieve.spots(world, day) else "A cold draw moved the heaps."

