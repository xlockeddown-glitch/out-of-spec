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


func test_saved_and_sent() -> String:
	GameState.set_world_seed(823)
	GameState.gem_state.erase(KeptSpots.KEY)
	GameClock.elapsed_days = 9.4
	GameState._keep_spots()
	var kept: Dictionary = GameState.gem_state[KeptSpots.KEY]
	if KeptSpots.state_problem(bytes_to_var(var_to_bytes(kept))) != "" or KeptSpots.state_problem({}) != "":
		return "A good book was refused."
	for bad: Variant in [[], {"world": 1}, {"world": 1, "last": {"castle": "x"}, "day": 1, "today": {}},
			{"world": 1, "last": {"castle": Vector2(NAN, 0)}, "day": 1, "today": {}},
			{"world": 1, "last": {"moon": Vector2.ZERO}, "day": 1, "today": {}},
			{"world": 1, "last": {}, "day": 1, "today": {"grit_sieve": {99: Vector2.ZERO}}},
			{"world": 1, "last": {}, "day": 1, "today": {"grit_sieve": {0: Vector2(9000, 0)}}}]:
		if KeptSpots.state_problem(bad) == "":
			return "A broken book was let in: %s" % str(bad)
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
