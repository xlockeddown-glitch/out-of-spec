extends "res://tests/coop_farm.gd"
## Places picked by open ground are kept once the ground starts to change (KeptSpots).

const ME := GameState.HOST_PLAYER_ID


## Every place on the farm that is picked by open ground.
func _all(day: int) -> Dictionary:
	var out := {"castle": GameState.Castles.site(GameState), "pit": GameState.Shoes.site(GameState),
		"nails": SurveyNails.spots(GameState, day), "glow": GameState.Gnats.spots(GameState, day)}
	for id: String in KeptSpots._games():
		for slot: int in KeptSpots._games()[id].COUNT:
			out["%s %d" % [id, slot]] = KeptSpots._games()[id].place(GameState, slot, day)
	return out


func _changed(before: Dictionary, now: Dictionary) -> String:
	for id: String in before:
		if before[id] != now[id]:
			return "%s went from %s to %s." % [id, before[id], now[id]]
	return ""


func _near_cell(at: Vector2) -> Vector3i:
	for x: int in range(1, 12):
		for z: int in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
			for side: int in [1, -1]:
				var cell := Terrain.cell_at(at) + Vector2i(x * side, z)
				if GameState.dig_problem(cell) == "" and not GameState.dug.has(cell):
					return Vector3i(cell.x, 0, cell.y)
	return Vector3i.MAX


func test_digging_nearby_moves_nothing() -> String:
	GameState.set_world_seed(823)
	GameState.gem_state.erase(KeptSpots.KEY)
	GameClock.elapsed_days = 9.4
	var day := GameClock.get_day_index()
	var before := _all(day)
	var start := Time.get_ticks_usec()
	GameState._keep_spots()
	var first := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	GameState._keep_spots()
	print("keeping the places: first %d us, again %d us" % [first, Time.get_ticks_usec() - start])
	var problem := _changed(before, _all(day))
	if problem != "":
		return "Keeping moved a place: " + problem
	for id: String in before:
		for at: Vector2 in (before[id] if before[id] is Array else [before[id]]):
			if not at.is_finite():
				continue
			var cell := _near_cell(at)
			if cell == Vector3i.MAX:
				continue
			problem = GameState.dig(cell)
			if problem != "":
				return "No hole by %s: %s" % [id, problem]
			problem = _changed(before, _all(day))
			if problem != "":
				return "A hole by %s moved a place: %s" % [id, problem]
	return ""


func test_first_hole_keeps_the_castle() -> String:
	# The very first hole on a farm with nothing kept yet, as in every older save.
	GameState.set_world_seed(823)
	GameState.gem_state.erase(KeptSpots.KEY)
	GameState.dug[Terrain.cell_at(GameState.Castles.SITES[0])] = 1
	var castle: Vector2 = GameState.Castles.site(GameState)
	if castle == GameState.Castles.SITES[0] or not castle.is_finite():
		return "An older save doesn't start from its castle of now."
	var problem := GameState.dig(_near_cell(castle + Vector2(5, 0)))
	GameState.dug.erase(Terrain.cell_at(GameState.Castles.SITES[0]))
	if problem != "" or GameState.Castles.site(GameState) != castle:
		return "Filling an old hole took the castle back: " + problem
	var cell := Terrain.cell_at(castle)
	if GameState.dig(Vector3i(cell.x, 0, cell.y)) != KeptSpots.CASTLE_TEXT or GameState.dug.has(cell):
		return "The castle's sand could be dug."
	if GameState.place_structure(Vector3i(cell.x, 0, cell.y), "fence", 0) != KeptSpots.CASTLE_BUILD_TEXT:
		return "The castle's sand could be built on."
	var pit := Terrain.cell_at(GameState.Shoes.site(GameState))
	return "" if GameState.dig(Vector3i(pit.x, 0, pit.y)) == KeptSpots.PIT_TEXT else "The horseshoe pit could be dug."


func test_a_games_ground_is_free_once_it_is_done() -> String:
	GameState.set_world_seed(823)
	GameState.gem_state.erase(KeptSpots.KEY)
	GameClock.elapsed_days = 9.4
	var day := GameClock.get_day_index()
	var at := GritSieve.place(GameState, 0, day)
	GameState._keep_spots()
	var cell := Terrain.cell_at(at)
	if GameState.dig_problem(cell) != KeptSpots.GAME_TEXT:
		return "A game that isn't played yet could be dug up."
	GameState.grit_sieve = {"day": day, "done": {ME: [0]}}
	if GameState.dig_problem(cell) != "" or GameState.dig(Vector3i(cell.x, 0, cell.y)) != "":
		return "A finished game still holds its ground."
	return "" if GritSieve.place(GameState, 1, day).is_finite() else "The next game went away."


func test_a_book_from_another_version_still_loads() -> String:
	GameState.set_world_seed(823)
	GameState.gem_state.erase(KeptSpots.KEY)
	GameClock.elapsed_days = 9.4
	GameState._keep_spots()
	var day := GameClock.get_day_index()
	var before := _all(day)
	var kept: Dictionary = GameState.gem_state[KeptSpots.KEY]
	var farm: Node = GameState.get_script().new()
	farm.build_registry()
	farm.set_world_seed(823)
	var why := ""
	# Each of these is what the save holds in place of a good part.
	for bad: Variant in [[], 7, {"world": 823}, {"last": {}}, {"today": {"old_game": {0: Vector2.ZERO}}}, {"today": {7: {}}},
			{"today": {"grit_sieve": {0: Vector2(9000, 0)}}}, {"today": {"grit_sieve": {0: "x"}}}, {"today": {"grit_sieve": []}},
			{"today": {"nails": {3: Vector2.ZERO}}}, {"today": 1}, {"day": "x"}, {"last": {"castle": "x", "moon": Vector2.ZERO}},
			{"last": {"castle": Vector2(NAN, 0), "pit": Vector2(1, 1)}}, {"last": null}, {"world": null}]:
		var data: Dictionary = farm.farm_to_dict().duplicate(true)
		data.gem_state[KeptSpots.KEY] = kept.duplicate(true).merged(bad, true) if bad is Dictionary and bad != {"world": 823} else bad
		GameState.gem_state.erase(KeptSpots.KEY)
		var back: Node = GameState.get_script().new()
		back.build_registry()
		var problem: String = back.farm_from_dict(data)
		if problem != "":
			why = "%s stopped the save: %s" % [bad, problem]
		else:
			# The good parts stay, and the rest is picked and kept again.
			GameState.gem_state[KeptSpots.KEY] = back.gem_state[KeptSpots.KEY]
			GameState._keep_spots()
			problem = _changed(before, _all(day))
			if problem != "" or GameState.gem_state[KeptSpots.KEY] != kept:
				why = "%s was not put right: %s" % [bad, problem]
		back.free()
		if why != "":
			break
	# One bad game leaves the others where they were kept.
	var part := kept.duplicate(true)
	part.today.old_game = {0: Vector2.ZERO}
	part.today.grit_sieve[99] = Vector2.ZERO
	if why == "" and KeptSpots.mended(part) != kept:
		why = "A game that is gone took others with it."
	farm.free()
	return why


func test_a_harvest_moves_nothing() -> String:
	# A ripe crop is all that keeps the castle off its first place, and nothing is kept yet.
	GameState.set_world_seed(823)
	GameState.gem_state.erase(KeptSpots.KEY)
	var on := Terrain.cell_at(GameState.Castles.SITES[0])
	var cell := Vector3i(on.x, 0, on.y)
	GameState.plantings[cell] = {"crop_id": "turnip", "days_grown": 99, "out_of_band_days": 0, "planted_at": 0.0}
	var castle: Vector2 = GameState.Castles.site(GameState)
	if castle == GameState.Castles.SITES[0] or not castle.is_finite():
		return "The crop isn't in the castle's way."
	if GameState.harvest_crop(cell).is_empty():
		GameState.plantings.erase(cell)
		return "The crop could not be picked."
	return "" if GameState.Castles.site(GameState) == castle else "Picking a crop moved the castle."


func test_a_new_place_keeps_off_the_others() -> String:
	GameState.set_world_seed(823)
	GameState.gem_state.erase(KeptSpots.KEY)
	GameClock.elapsed_days = 9.4
	var day := GameClock.get_day_index()
	GameState._keep_spots()
	var row: Dictionary = GameState.gem_state[KeptSpots.KEY].today.grit_sieve
	var cell := Terrain.cell_at(row[0])
	GameState.dug[cell] = 1
	var other: Vector2 = DewTrays.place(GameState, 0, day)
	var why := ""
	for taken: Vector2 in [row[1], row[2] + Vector2(0.5, 0.5), other]:
		if KeptSpots.today(GameState, "grit_sieve", 0, day, func(_f: Node, _s: int, _d: int) -> Vector2: return taken).is_finite():
			why = "Two places for today share the ground at %s." % taken
	var free: Vector2 = row[0] + Vector2(0, 0.25)
	if KeptSpots.today(GameState, "grit_sieve", 0, day, func(_f: Node, _s: int, _d: int) -> Vector2: return free) != free:
		why = "A free place was turned down."
	GameState.dug.erase(cell)
	return why


func _ore_cell(world: int, sand: Dictionary[Vector2i, bool]) -> int:
	return OrePocket.cells(world).find_custom(func(at: Vector2i) -> bool: return sand.has(at))


func test_ore_keeps_off_the_castle_and_the_pit() -> String:
	var sand := KeptSpots.sand().duplicate()
	var none: Dictionary = {}
	var tried := 0
	for world: int in range(1, 1201):
		var first: Array[Vector2i] = OrePocket.cells(world).duplicate()
		# New ore never grows there, and it only grows somewhere else for that reason.
		var fresh: Vector2i = OrePocket.replacement(world, Vector2i(3, 4), none, none, [] as Array[Vector2i])
		KeptSpots._sand.assign({Vector2i(9999, 9999): true})
		var before: Vector2i = OrePocket.replacement(world, Vector2i(3, 4), none, none, [] as Array[Vector2i])
		OrePocket.reset()
		var as_drawn: bool = OrePocket.cells(world) == first
		KeptSpots._sand.assign(sand)
		if not as_drawn:
			return "Seed %d: the farm's own draw of ore changed." % world
		if sand.has(fresh) or not sand.has(before) and fresh != before:
			return "Seed %d: new ore went from %s to %s." % [world, before, fresh]
		var under: Array = first.filter(func(at: Vector2i) -> bool: return sand.has(at))
		if under.is_empty() or tried >= 6:
			continue
		tried += 1
		var why: String = _ore_under_the_sand(world, under)
		if why != "":
			return "Seed %d: %s" % [world, why]
	return "" if tried >= 3 else "Only %d farms had ore under the sand." % tried


## An older save: some of the first ore and one grown since lie under the sand, and the castle is
## already kept on top of it where it can be.
func _ore_under_the_sand(world: int, under: Array) -> String:
	var sand := KeptSpots.sand()
	var was: Vector2i = under[0]
	var farm: Node = GameState.get_script().new()
	farm.build_registry()
	farm.set_world_seed(world)
	var grown: Vector2i = sand.keys().filter(func(at: Vector2i) -> bool: return at not in under and Terrain.can_dig(at))[0]
	farm.found_pockets[Vector2i(30, 30)] = true
	farm.new_pockets.assign([grown])
	for site: Vector2 in GameState.Castles.SITES:
		if GameState.Castles.cells(site).has(was):
			farm.gem_state[KeptSpots.KEY] = {"world": world, "last": {KeptSpots.CASTLE: site}, "day": -1, "today": {}}
	var data: Dictionary = farm.farm_to_dict().duplicate(true)
	var back: Node = GameState.get_script().new()
	back.build_registry()
	var why: String = back.farm_from_dict(data)
	if why == "" and back.new_pockets.size() != 1 + under.size():
		why = "The ore didn't grow elsewhere: %s" % [back.new_pockets]
	if why == "" and (back.crystal_ore != farm.crystal_ore or RiverSave.clear_sand_ore(back) != 0):
		why = "Moving it gave ore, or it moved twice."
	for at: Vector2i in OrePocket.cells(world) + back.new_pockets if why == "" else []:
		if sand.has(at):
			if back.is_live_pocket(at):
				why = "Ore still lies under the sand."
			continue
		var middle := (Vector2(at) + Vector2.ONE * 0.5) * Terrain.CELL_M
		if at in back.new_pockets and OrePocket.nearest(world, back.found_pockets, middle, back.new_pockets) != middle:
			why = "The survey doesn't point at the ore."
	for at: Vector2i in back.new_pockets.duplicate() if why == "" else []:
		var ore: int = back.crystal_ore
		why = back.dig(Vector3i(at.x, 0, at.y))
		if why == "" and back.crystal_ore != ore + OrePocket.ORE:
			why = "The ore didn't come up."
		if why != "":
			break
	# Ore already dug there before stays dug, and nothing grows for it a second time.
	data.new_pockets.clear()
	for at: Vector2i in under:
		data.found_pockets[at] = true
	if why == "":
		why = back.farm_from_dict(data)
	if why == "" and (not back.new_pockets.is_empty() or not back.pocket_pending.is_empty()):
		why = "Ore dug before came back."
	farm.free()
	back.free()
	return why


func test_saved_and_sent() -> String:
	GameState.set_world_seed(823)
	GameState.gem_state.erase(KeptSpots.KEY)
	GameClock.elapsed_days = 9.4
	GameState._keep_spots()
	var kept: Dictionary = GameState.gem_state[KeptSpots.KEY]
	if KeptSpots.mended(bytes_to_var(var_to_bytes(kept))) != kept:
		return "A good book was changed."
	# A guest never picks for itself, and another world's book is left alone.
	FarmCommands.guest = true
	GameState.gem_state.erase(KeptSpots.KEY)
	GameState._keep_spots()
	FarmCommands.guest = false
	if GameState.gem_state.has(KeptSpots.KEY):
		return "A guest kept places of its own."
	GameState.gem_state[KeptSpots.KEY] = kept
	GameState.set_world_seed(824)
	return "" if KeptSpots.lasting(GameState, KeptSpots.CASTLE) == Vector2.INF else "Another farm's castle was used."
