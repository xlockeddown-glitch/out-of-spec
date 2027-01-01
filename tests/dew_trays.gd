extends "res://tests/coop_farm.gd"

const Eggs := preload("res://tests/test_egg_runs.gd")

# Every part of the sweep must deal a window tray of its own.
var _eggs := Eggs.new()
var _routes_seen: Dictionary = {}
var _roads: Dictionary = {}
var _window := false


## The rules for a day's stands. test_stands_walk_*.gd calls this for every recorded farm day.
func stands_problem(world: int, day: int, _before: Array, _nests: Array) -> String:
	if _roads.is_empty():
		_routes_seen = _eggs._routes()
		_roads = BigScatter.lane_cells(1.0)
		_roads.merge(BigScatter.branch_cells(1.0))
	var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
	var live: Array[Vector2] = []
	for slot: int in [3, 1, 2, 0]:
		var at := DewTrays.place(GameState, slot, day)
		if not at.is_finite():
			continue
		var cell := Terrain.cell_at(at)
		if cell in _roads or _eggs._traffic(at, _routes_seen, 0.9):
			return "Traffic at %s." % at
		if cell not in SurveyNails.paths(GameState) or not OldShapes.open(GameState, at) \
				or BiomeData.on_road(at) or DrawnPaths.on_drawn_path(at, 0.95) or Terrain.water_depth_m(at, true) > 0:
			return "Bad ground at %s." % at
		if live.any(func(p: Vector2) -> bool: return p.distance_to(at) < 10):
			return "Two trays together."
		for p: Vector2 in MugTrays._sites(world, day) + SurveyNails.spots(GameState, day):
			if p.distance_to(at) < 4:
				return "A tray covers a find."
		for row: Array in MugTrays.POINTS + EggRuns.POINTS:
			if row.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4):
				return "Too close to another stand."
		if Forage._candidate(KnockStones.grid_id(at), 0, false) != at:
			return "Wrong pose cell."
		if at in DewTrays.WINDOWS:
			_window = true
		live.append(at)
	if live.size() < 3 or live.size() > 5:
		return "Seed %d day %d has %d trays." % [world, day, live.size()]
	if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]:
		return "A tray moved an old cache."
	return ""


func after_walk() -> String:
	return "" if _window else "No window tray in the placement sweep."

