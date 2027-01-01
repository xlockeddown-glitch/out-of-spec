extends "res://tests/coop_farm.gd"

const Eggs := preload("res://tests/test_egg_runs.gd")

## The rules for a day's stands. test_stands_walk_*.gd calls this for every recorded farm day.
func stands_problem(world: int, day: int, before: Array, nests: Array) -> String:
	var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
	var sites := FrostZippers.spots(world, day)
	if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]:
		return "Frost changed the warm morning."
	var finds: Array[Dictionary] = before[0].finds + before[1].finds
	var count := 0
	for slot: int in FrostZippers.COUNT:
		var at := FrostZippers.place(GameState, slot, day)
		if not at.is_finite():
			continue
		count += 1
		if Terrain.cell_at(at) not in SurveyNails.paths(GameState) or Terrain.water_depth_m(at, true) > 0 or BiomeData.on_road(at):
			return "Unreachable frost, water or road at %s." % at
		if not clear_spot(at, world, finds, before[0].homes) or DrawnPaths.on_drawn_path(at, 0.9):
			return "Blocked ground at %s." % at
		for group: Array in [before[2], before[3], before[4], before[5], nests]:
			if group.any(func(p: Vector2) -> bool: return at.distance_to(p) < 3):
				return "Frost hides an older prompt at %s." % at
		for leg: Array in FrostZippers._traffic:
			if Geometry2D.get_closest_point_to_segment(at, leg[0], leg[1]).distance_to(at) < leg[2]:
				return "Frost on a walk or lane at %s." % at
		if sites.count(at) != 1 or sites.any(func(p: Vector2) -> bool: return p != at and p.distance_to(at) < 7):
			return "Crowded frost."
	if count < 3 or count > 5:
		return "Seed %d, day %d gave %d patches." % [world, day, count]
	if day == 7:
		FrostZippers._day = []
		SurveyNails._bands_key = []
		SurveyNails._spots_key = []
		KnockStones._key = []
		Forage._sites.clear()
		if FrostZippers.spots(world, day) != sites:
			return "Cold ground moved the frost."
	return ""

