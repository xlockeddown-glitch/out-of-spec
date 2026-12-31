extends "res://tests/coop_farm.gd"

const Eggs := preload("res://tests/test_egg_runs.gd")

func _sites(worlds: Array) -> String:
	# Keep the original sweep's fixed scene and twenty-day pins, including all three scatters.
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	# Use the original farm seed for the fixed scene cells.
	if worlds[0] != 0:
		GameState.world_seed = 0
		LayoutSweep.fixed_cells()
	var old := Eggs.new()
	for world: int in worlds:
		GameState.world_seed = world
		PathNetwork.reset()
		BigScatter.reset()
		MapFillNear.reset()
		FarmBorders.forget_layout()
		old._layout(world, 0)
		var marks := []
		var scatter := old._scatter(world)
		for day: int in 20:
			var before := old._layout(world, day)
			var nests := _nests(day)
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
			if before != old._layout(world, day) or nests != _nests(day):
				return "Frost moved a find or a nest."
			marks.append(hash(before))
		marks.append(hash(old._scatter(world)))
		if scatter != old._scatter(world) or hash(marks) != Eggs.BEFORE[mini(39, world)]:
			return "Changed older ground on seed %d." % world
		print("Frost through seed ", world)
	return ""

func _nests(day: int) -> Array[Vector2]:
	var sites: Array[Vector2] = []
	for slot: int in EggRuns.COUNT:
		sites.append(EggRuns.place(GameState, slot, day))
	return sites
