extends "res://tests/coop_farm.gd"

const Eggs := preload("res://tests/test_egg_runs.gd")

# Every part of the sweep must deal a window tray of its own.
func _placement(worlds: Array) -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	# Use the original farm seed for the fixed scene cells.
	if worlds[0] != 0:
		GameState.world_seed = 0
		LayoutSweep.fixed_cells()
	var old := Eggs.new()
	var routes := old._routes()
	var roads := BigScatter.lane_cells(1.0)
	roads.merge(BigScatter.branch_cells(1.0))
	var window := false
	for world: int in worlds:
		GameState.world_seed = world
		var marks: Array = []
		var scatter := hash(old._scatter(world))
		for day: int in 20:
			var before := hash(old._layout(world, day))
			var nests := range(3).map(func(i: int) -> Vector2: return EggRuns.place(GameState, i, day))
			var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
			var live: Array[Vector2] = []
			for slot: int in [3, 1, 2, 0]:
				var at := DewTrays.place(GameState, slot, day)
				if not at.is_finite():
					continue
				var cell := Terrain.cell_at(at)
				if cell in roads or old._traffic(at, routes, 0.9):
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
					window = true
				live.append(at)
			if live.size() < 3 or live.size() > 5:
				return "Seed %d day %d has %d trays." % [world, day, live.size()]
			if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls] or before != hash(old._layout(world, day)):
				return "A tray moved an old layout or cache."
			for slot: int in EggRuns.COUNT:
				if nests[slot] != EggRuns.place(GameState, slot, day):
					return "A nest moved."
			marks.append(before)
		marks.append(hash(old._scatter(world)))
		if marks.back() != scatter or hash(marks) != Eggs.BEFORE[mini(world, 39)]:
			return "Changed the original scatter or daily layouts on seed %d." % world
	return "" if window else "No window tray in the placement sweep."
