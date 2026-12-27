extends "res://tests/coop_farm.gd"

const Rules := preload("res://scripts/world/sand_castles.gd")
const ME := GameState.HOST_PLAYER_ID


func test_site() -> String:
	var open: Dictionary = LayoutSweep._reachable(LayoutSweep.fixed_cells())
	for at: Vector2 in Rules.SITES:
		if not open.has(Terrain.cell_at(at)):
			return "No walk to %s." % at
		var low := INF
		var high := -INF
		for x: int in range(-3, 4):
			for z: int in range(-3, 4):
				var p := at + Vector2(x, z)
				low = minf(low, Terrain.natural(Vector2i(p)))
				high = maxf(high, Terrain.natural(Vector2i(p)))
				if WestRiver.shore_m(p) <= 0 or DrawnPaths.on_drawn_path(p, 2.0):
					return "Wet or on a path at %s." % p
				for other: Vector2 in GameState.Bottles.COURSE + [GameState.Bottles.BANK, Vector2(-40,20), Vector2(-64,57)]:
					if p.distance_to(other) < 2:
						return "Crowded bank."
		if high - low > 0.9:
			return "Too steep for a bucket."
		for id: String in NpcRounds.ids():
			var route := NpcRounds.route_points(id)
			for i: int in route.size():
				if at.distance_to(Geometry2D.get_closest_point_to_segment(at, route[i].at, route[i-1].at)) < 6.25:
					return "In the way of " + id
	return ""


func test_old_ground() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.set_world_seed(818)
	var at: Vector2 = Rules.site(farm)
	farm.dug[Terrain.cell_at(at)] = 1
	var next: Vector2 = Rules.site(farm)
	var good: bool = at.is_finite() and next.is_finite() and at.distance_to(next) > 3 and farm.dug.size() == 1
	farm.free()
	return "" if good else "The bucket covered old digging."


func test_bad_book() -> String:
	var book := {"plots": {0: {"maker": ME, "born": 0, "through": 0, "age": 0, "shape": 1,
		"parts": "012", "flag": 5, "friends": {}}}, "players": {}, "turns": PackedInt32Array([1, 0, 0, 0])}
	if not Rules.valid(book, [], 0) or not Rules.valid({}, [], 0):
		return "Day zero or old book refused."
	for field: String in ["maker", "born", "through", "age", "parts", "shape", "flag", "friends", "extra"]:
		for bad: Variant in [NAN, INF, true, "mud", 99, [], null]:
			var copy := book.duplicate(true)
			copy.plots[0][field] = bad
			if Rules.valid(copy, [], 0):
				return "Accepted a broken " + field
	return ""
