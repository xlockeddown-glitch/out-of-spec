extends "res://tests/coop_farm.gd"
## No tests here: test_waterside_cottages.gd and test_cottage_farms_*.gd use it. Forty farms in one file take too long.

const Shops := preload("res://tests/test_town_fronts.gd")
const Banks := preload("res://tests/test_waterside.gd")
const Ground := preload("res://tests/test_groundfall_ui.gd")
const DAYS := 20
const FENCE := {"kind": "fence", "rot": 0, "wear": 0, "day_built": 0, "repaired_day": -1, "upgraded": false}


func _homes() -> Array[int]:
	var out: Array[int] = []
	out.assign(range(TownFronts.rows().size(), TownFronts.plots().size()))
	return out


func _standing(farm: Node) -> Array[int]:
	return _homes().filter(func(k: int) -> bool: return TownFronts.stands(farm, k))


## Twenty busy days on each farm: what the day deals stays free, and the homes stay where they are.
func _stay_put(seeds: Array) -> String:
	var old_seed := GameState.world_seed
	var old_days := GameClock.elapsed_days
	var counts: Dictionary[int, int] = {}
	var farms: Dictionary[int, int] = {}
	for k: int in _homes():
		counts[k] = 0
		farms[k] = 0
	var problem := ""
	for world_seed: int in seeds:
		Shops.new()._reseed(world_seed)
		var farm: GameStateScript = GameStateScript.new()
		farm.world_seed = world_seed
		farm.build_registry()
		problem = _twenty_days(farm, counts, farms)
		farm.free()
		if problem != "":
			break
	GameClock.elapsed_days = old_days
	Shops.new()._reseed(old_seed)
	if problem != "":
		return problem
	var samples := seeds.size() * DAYS
	for k: int in _homes():
		var report := "%s stood on %d/%d farms and %d/%d farm days." % [
				TownFronts.plots()[k].id, farms[k], seeds.size(), counts[k], samples]
		print(report)
		# A house stays put. Where it stands at all, it is there on nine days in ten.
		if farms[k] * 4 < seeds.size() * 3 or counts[k] * 4 < samples * 3 or counts[k] * 10 < farms[k] * DAYS * 9:
			return report
	return ""


func _twenty_days(farm: GameStateScript, counts: Dictionary[int, int], farms: Dictionary[int, int]) -> String:
	var banks := Banks.new()
	var world := farm.world_seed
	var layout := MapFillNear.dealt_layout(world)
	var dealt := hash(layout)
	var seen: Array[int] = []
	var reserved := SurfaceScatter._seed_delta(world).duplicate()
	for rock: Vector2i in HillDressing.rocks(world):
		reserved[Terrain.cell_at(Vector2(rock))] = true
	for day: int in range(1, DAYS + 1):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		_all_games_out(farm)
		var problem := _covered(farm, day, banks._targets(farm, day), _standing(farm))
		if problem != "":
			return problem
		_games_dealt(farm, day)
		var targets := banks._targets(farm, day)
		var up := _standing(farm)
		if day == 1 and targets != banks._targets(farm, day):
			return "Looking at the cottages changed the deal on seed %d." % world
		# Nobody may see a house come or go at dusk.
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 21.5)
		if _standing(farm) != up:
			return "A cottage came or went at dusk on seed %d, day %d." % [world, day]
		problem = _covered(farm, day, targets, up)
		if problem != "":
			return problem
		for k: int in up:
			counts[k] += 1
			var row: Dictionary = TownFronts.plots()[k]
			if k not in seen:
				seen.append(k)
				farms[k] += 1
				for cell: Vector2i in row.cells:
					if cell in reserved or not ReferenceBlock.at(world, cell).is_empty():
						return "%s stands on a rock or buried find on seed %d." % [row.id, world]
				for piece: Dictionary in layout + MapFillNear.layout(world):
					if piece.place != &"" and PuckerLook.plan_gap_m(row.plan, piece.at) < piece.radius:
						return "%s covers %s on seed %d." % [row.id, piece.place, world]
				for prop: Dictionary in BigScatter.props(world):
					if TownFronts._meets(row.plan, Structures._box_rect(prop.at, GolfCart.flat(prop.size) * 0.5)):
						return "%s is in a boulder on seed %d." % [row.id, world]
	return "" if dealt == hash(MapFillNear.dealt_layout(world)) else "Seed %d lost a scene." % world


func _covered(farm: GameStateScript, day: int, targets: Array[Vector2], up: Array[int]) -> String:
	for k: int in up:
		var row: Dictionary = TownFronts.plots()[k]
		for at: Vector2 in targets:
			if at.is_finite() and PuckerLook.plan_gap_m(row.plan, at) < 1.0:
				return "%s covers %s on seed %d, day %d." % [row.id, at, farm.world_seed, day]
	return ""


## The busiest day there can be: every spot of every small game is out at once. An old save is like that
## until its first new morning.
func _all_games_out(farm: GameStateScript) -> void:
	ShownFirst._keep(farm, {})


## Every other day: the farm knows all the games, and the morning dealt which spots are out.
func _games_dealt(farm: GameStateScript, day: int) -> void:
	var known := {}
	for game: String in ShownFirst.COUNTED:
		known[game] = 0
	ShownFirst._keep(farm, {"known": known, "last": {}, "open": {}, "next": 9999, "from": 0, "day": day - 1, "out": {}})
	ShownFirst.dawn(farm, day)
