extends "res://tests/coop_farm.gd"

const Eggs := preload("res://tests/test_egg_runs.gd")

## The rules for a day's stands. test_stands_walk_*.gd calls this for every recorded farm day.
func stands_problem(world: int, day: int, before: Array, nests: Array) -> String:
	var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
	var sites := SayAgainChet.spots(world, day)
	if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]:
		return "Radio changed the warm morning."
	SayAgainChet._key = []
	if sites != SayAgainChet.spots(world, day):
		return "A cold draw moved the radios."
	var found: Array[Vector2] = []
	for slot: int in SayAgainChet.COUNT:
		var at := SayAgainChet.place(GameState, slot, day)
		if not at.is_finite():
			continue
		var cell := Terrain.cell_at(at)
		if cell not in SurveyNails.paths(GameState) or cell in SayAgainChet._traffic or not OldShapes.open(GameState, at):
			return "Can't walk up to %s." % at
		if BiomeData.on_road(at) or DrawnPaths.on_drawn_path(at, 0.8) or Terrain.water_depth_m(at, true) > 0:
			return "On a road or wet at %s." % at
		if at.distance_to(LandMeasure.AIRLOCK) <= 4 or at.distance_to(Fishing.BENCH) < 3 or at.distance_to(HonestyTin.AT) < 3:
			return "In front of a door, bench or tin."
		if not clear_spot(at, world, before[0].finds + before[1].finds, before[0].homes):
			return "On a find or home."
		for group: Array in [before[2], before[3], before[4], before[5], nests, found]:
			for other: Vector2 in group:
				if at.distance_to(other) < 3:
					return "Overlapping prompts at %s." % at
		found.append(at)
	if found.size() < 3 or found.size() > 5:
		return "Wrong radio count on %d day %d: %s." % [world, day, found]
	return ""
