extends "res://tests/coop_farm.gd"

const Eggs := preload("res://tests/test_egg_runs.gd")

func _nests(day: int) -> Array:
	return range(EggRuns.COUNT).map(func(slot: int) -> Vector2: return EggRuns.place(GameState, slot, day))

func _ground(worlds: Array) -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	# Use the original farm seed for the fixed scene cells.
	if worlds[0] != 0:
		GameState.world_seed = 0
		LayoutSweep.fixed_cells()
	var earlier := Eggs.new()
	for world: int in worlds:
		GameState.world_seed = world
		PathNetwork.reset()
		BigScatter.reset()
		MapFillNear.reset()
		FarmBorders.forget_layout()
		SurveyNails._spots_key = []
		SurveyNails._bands_key = []
		OldShapes._key = []
		KnockStones._key = []
		MugTrays._day = []
		Forage._sites.clear()
		earlier._layout(world, 0)
		var scatter := hash(earlier._scatter(world))
		var marks: Array = []
		for day: int in 20:
			var before := earlier._layout(world, day)
			marks.append(hash(before))
			var nests := _nests(day)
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
			if sites != GritSieve.spots(world, day) or nests != _nests(day) or marks[-1] != hash(earlier._layout(world, day)):
				return "A layout moved on %d day %d." % [world, day]
		marks.append(hash(earlier._scatter(world)))
		if marks[-1] != scatter or hash(marks) != Eggs.BEFORE[mini(world, 39)]:
			return "Moved scatter or an older find on seed %d." % world
	return ""
