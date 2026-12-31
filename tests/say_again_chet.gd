extends "res://tests/coop_farm.gd"

const Eggs := preload("res://tests/test_egg_runs.gd")

func _nests(day: int) -> Array:
	return range(EggRuns.COUNT).map(func(i: int) -> Vector2: return EggRuns.place(GameState, i, day))

func _ground(worlds: Array) -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	var eggs := Eggs.new()
	# Build the fixed scene cells with seed zero in every file.
	if not worlds.is_empty() and int(worlds[0]) != 0:
		_reset_ground(0)
		for day: int in 20:
			eggs._layout(0, day)
			_nests(day)
		eggs._scatter(0)
	for world: int in worlds:
		_reset_ground(world)
		var marks := []
		for day: int in 20:
			var before := eggs._layout(world, day)
			var nests := _nests(day)
			var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
			var sites := SayAgainChet.spots(world, day)
			if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]:
				return "Radio changed the warm morning."
			SayAgainChet._key = []
			if sites != SayAgainChet.spots(world, day) or before != eggs._layout(world, day) or nests != _nests(day):
				return "A radio moved another game on %d day %d." % [world, day]
			marks.append(hash(before))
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
		marks.append(hash(eggs._scatter(world)))
		if hash(marks) != Eggs.BEFORE[mini(world, 39)]:
			return "Ground before the egg run changed on %d." % world
		print("Radios through seed ", world)
	return ""

func _reset_ground(world: int) -> void:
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
