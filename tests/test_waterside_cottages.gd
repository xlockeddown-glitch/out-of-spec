extends "res://tests/cottage_farms.gd"
## Two homes on the lake trail. The shops and homes share their index, hulls and bodies.

func test_each_home_fits_its_plot_and_has_one_draw_with_lit_glass() -> String:
	var sizes: Array[Vector2] = []
	var no_dig: Dictionary[Vector2i, int] = {}
	for k: int in _homes():
		var row: Dictionary = TownFronts.plots()[k]
		var bag := TownFronts.look_of(row)
		var mesh := bag.mesh()
		if mesh.get_surface_count() != 1 or mesh.surface_get_material(0) != StreetKit.material():
			return "%s needs more than one street mesh." % row.id
		var lit := false
		for color: Color in bag.colors:
			lit = lit or color.a == 1.0
		if not lit:
			return "%s has no lit glass." % row.id
		var box := mesh.get_aabb()
		if box.end.y > Waterside.cottages().roof_m:
			return "%s is taller than its clearance." % row.id
		for p: Vector3 in [box.position, box.end]:
			if absf(p.x) > row.half.x or absf(p.z) > row.half.y:
				return "%s sticks out of its plot." % row.id
		var floor_y := TownFronts.pose_of(row).origin.y
		for corner: Vector2 in row.plan:
			var gap := floor_y - Terrain.height(corner, no_dig, true)
			if gap < -0.02 or gap > -box.position.y:
				return "%s misses the ground at %s." % [row.id, corner]
		sizes.append(Vector2(box.size.x, box.size.z))
	return "" if sizes.size() == 2 and sizes[0] != sizes[1] else "Missing a cottage shape."


func test_homes_clear_the_trail_fishing_approaches_boats_and_every_prompt() -> String:
	var lanes := BigScatter.lane_cells()
	lanes.merge(BigScatter.branch_cells())
	var prompts: Array[Vector2] = [StationLayout.LAKE_SHORE_AT, StationLayout.RIVER_BANK_AT,
			Fishing.RACK, Fishing.BENCH, RiverSpeedQuest.LANDING, RiverSpeedQuest.STAND,
			RiverSpeedQuest.BOARD, GameState.Bottles.BANK, DownstreamCase.RILL_AT]
	prompts.append_array(GameState.Bottles.COURSE)
	var course := RiverSpeedQuest.tune()
	for m: int in range(floori(course.moor_m), ceili(course.end_m) + 1):
		prompts.append(RiverSpeedQuest.river_at(m))
	for slot: int in PuffBoat.COUNT:
		for bank: Vector2 in PuffBoat.banks(slot):
			prompts.append(bank)
			prompts.append(PuffBoat.point(slot, bank, 0.0, 0.0))
	for k: int in _homes():
		var row: Dictionary = TownFronts.plots()[k]
		var radius: float = row.half.length()
		var off: float = -DrawnPaths.FootPaths.trail_inset(row.at)
		if off < radius or off - radius > 4.0 or DrawnPaths.on_drawn_path(row.at, radius):
			return "%s is on a path or too far from the trail." % row.id
		if WestRiver.shore_m(row.at) < Fishing.RIVER_REACH_M + radius:
			return "%s is on fishing ground." % row.id
		for cell: Vector2i in row.cells:
			if cell in lanes or Footbridge.on_footprint(cell) or TownFronts.plot_at(cell) != k:
				return "%s shares a cell at %s." % [row.id, cell]
		for p: Vector2 in prompts:
			if PuckerLook.plan_gap_m(row.plan, p) < Waterside.table().numbers.boat_margin_m:
				return "%s crowds the water at %s." % [row.id, p]
		for leg: Array in FirstDome.legs():
			if BiomeData.segment_gap(row.at, leg[0], leg[1]) < radius + Shops.ROAD_M:
				return "%s is on a drive lane." % row.id
		if not TownFronts.boxes(true).has(row.box):
			return "%s is missing from the walking detours." % row.id
	return ""


func test_the_same_rover_legs_with_both_cottages() -> String:
	var stops := FirstDome._stops(false)
	var before: Array[Array] = []
	var shops: Array[Array] = []
	shops.assign(TownFronts.hulls().slice(0, TownFronts.rows().size()))
	RoverAutopilot.among(RoverAutopilot.solids(RoverAutopilot._shelf) + shops, func() -> void:
		before.append_array(FirstDome._all_legs(stops)))
	return "" if not before.is_empty() and before == FirstDome._all_legs(stops) else "A drive lane changed."


## A spare place under a cottage only counts once a game has moved there.
func test_a_cottage_makes_way_when_a_game_moves_to_its_spare_place() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	var days := GameClock.elapsed_days
	var why := _move_a_game(farm) if _free_seed(farm) else "No open cottage plot."
	GameClock.elapsed_days = days
	farm.free()
	return why


func _move_a_game(farm: GameStateScript) -> String:
	for day: int in range(1, 60):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		_all_games_out(farm)
		for k: int in _standing(farm):
			for game: GDScript in [KnockStones, FrostZippers, CoreHalves, AsteriskSays, DewTrays,
					GritSieve, RabbitCrossing, SayAgainChet, TortoiseSpots]:
				var spots: Array = game.spots(farm.world_seed, day)
				for i: int in range(game.COUNT, spots.size()):
					if PuckerLook.plan_gap_m(TownFronts.plots()[k].plan, spots[i]) > 0.0:
						continue
					for first: int in range(i % game.COUNT, i, game.COUNT):
						farm.structures[Terrain.cell_at(spots[first])] = FENCE.duplicate()
					farm.structures_changed.emit()
					TownFronts.forget()
					var moved: bool = game.place(farm, i % game.COUNT, day) == spots[i]
					var stays := TownFronts.stands(farm, k)
					farm.structures.clear()
					farm.structures_changed.emit()
					TownFronts.forget()
					if moved:
						return "%s covers the spare place a game moved to." % TownFronts.plots()[k].id if stays else ""
	return "No game moved under a cottage, so nothing was checked."


## Pick an actually free plot. A check that starts with a missing cottage proves nothing.
func _free_seed(farm: Node, both: bool = false) -> bool:
	if _standing(farm).size() >= (2 if both else 1):
		return true
	for world_seed: int in [357, 1234, 7, 0, 1, 5, 12, 20]:
		farm.set_world_seed(world_seed)
		if _standing(farm).size() >= (2 if both else 1):
			return true
	return false


func test_every_kind_of_work_and_kept_place_takes_precedence() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	var why := _occupy(farm) if _free_seed(farm) else "No open cottage plot."
	farm.free()
	return why


func _occupy(farm: GameStateScript) -> String:
	var k: int = _standing(farm)[0]
	var row: Dictionary = TownFronts.plots()[k]
	var cell: Vector2i = row.cells[0]
	var soil := Vector3i(cell.x, 0, cell.y)
	var cover := func() -> bool:
		return not TownFronts.stands(farm, k) and TownFronts.problem(farm, cell, true).is_empty()
	var pose := Transform3D(Basis(Vector3.UP, PI / 4), Vector3(row.at.x + row.half.x, 0, row.at.y))
	# The second cell of a rotated path reaches in from outside.
	var origin := cell - Vector2i.DOWN
	if origin in row.cells:
		return "Expected the path to start outside the plot."
	for item: Array in [
			["structures", origin, {"kind": "wide_path", "rot": 1}],
			["stone_pieces", cell, StonePieces.WALL], ["stone_pieces", cell, StonePieces.PAD],
			["stone_pieces", cell, StonePieces.CHANNEL], ["dug", cell, 1],
			["plantings", soil, Shops.WEED.duplicate()], ["tilled_cells", soil, true],
			["well_state", "cell0", [cell.x, cell.y]],
			["carts", "player_9", {"at": pose}]]:
		var edits: Dictionary = farm.get(item[0])
		edits[item[1]] = item[2]
		if not cover.call():
			return "%s stood on %s." % [row.id, item[0]]
		edits.erase(item[1])
		if not TownFronts.stands(farm, k):
			return "%s never returned after clearing %s." % [row.id, item[0]]
	farm.new_pockets.append(cell)
	if not cover.call():
		return "Ore grew under a cottage."
	farm.new_pockets.erase(cell)
	var rover: String = farm.rover_for("player_1")
	farm.rover_transforms[rover] = pose
	if not cover.call():
		return "A cottage overlapped a parked rover."
	farm.rover_transforms.erase(rover)
	var ping := PingCase.clean()
	ping.found = [row.at.x, row.at.y]
	var nana := NanaCase.clean()
	nana.spots = [[row.at.x, row.at.y]]
	for story: Array in [[PingCase.KEY, ping], [NanaCase.KEY, nana]]:
		farm.second_state[story[0]] = story[1]
		farm.second_changed.emit()
		if not cover.call():
			return "A cottage covered %s." % story[0]
		farm.second_state.erase(story[0])
		farm.second_changed.emit()
		if not TownFronts.stands(farm, k):
			return "The quest cleared, but the plot stayed empty."
	farm.gem_state[KeptSpots.KEY] = {"world": farm.world_seed, "last": {}, "day": GameClock.get_day_index(),
			"today": {KeptSpots.NAILS: {0: row.at}}}
	farm.gem_pouch_changed.emit()
	return "" if cover.call() else "A cottage covered a kept nail."


func test_an_old_farm_keeps_its_fence_field_hole_stone_and_rover() -> String:
	return await Ground.new()._on_the_farm(_old_save, func() -> void: _free_seed(GameState, true))


func _old_save(world: RefCounted, farm: Node) -> String:
	var fronts := farm.find_child("TownFronts", true, false) as TownFronts
	var up := _standing(GameState)
	if not fronts or up.size() != 2 or fronts.bodies.size() != TownFronts.plots().size():
		return "Expected a solid for every plot and two open cottage plots."
	var cells: Array[Vector2i] = TownFronts.plots()[up[0]].cells
	var at: Vector2 = TownFronts.plots()[up[1]].at
	var rover := GameState.rover_for("player_1")
	var before: Transform3D = GameState.rover_transforms[rover]
	var soil := Vector3i(cells[1].x, 0, cells[1].y)
	GameState.structures[cells[0]] = FENCE.duplicate()
	GameState.plantings[soil] = Shops.WEED.duplicate()
	GameState.dug[cells[2]] = 1
	GameState.stone_pieces[cells[3]] = StonePieces.CHANNEL
	# Park before loading, with the site held open until the vehicle is in place.
	var parking := Terrain.cell_at(at)
	GameState.new_pockets.append(parking)
	fronts.refresh()
	await world._frames(3)
	await world._park(farm, at)
	GameState.rover_transforms[rover] = (farm.get(&"_rover") as Node3D).global_transform
	GameState.new_pockets.erase(parking)
	var saved := SaveGame.snapshot()
	var why := SaveGame.restore(saved.duplicate(true))
	if not why.is_empty():
		return "The old farm did not load. " + why
	await world._frames(4)
	fronts.refresh()
	var loaded: Dictionary = SaveGame.snapshot().farm
	for key: String in ["structures", "plantings", "dug", "stone_pieces"]:
		if not loaded.has(key) or str(loaded[key]) != str(saved.farm[key]):
			return "Loading the old farm changed %s." % key
	if GolfCart.flat(GameState.rover_transforms[rover].origin).distance_to(at) > 0.01:
		return "Loading the old farm moved the rover."
	for k: int in up:
		if fronts.shown[k] or fronts.bodies[k].collision_layer != 0 or fronts.bodies[k].is_visible_in_tree():
			return "A cottage stood on an old farm's work."
	GameState.structures.erase(cells[0])
	GameState.plantings.erase(soil)
	GameState.dug.erase(cells[2])
	GameState.stone_pieces.erase(cells[3])
	await world._park(farm, GolfCart.flat(before.origin))
	GameState.rover_transforms[rover] = before
	GameState.structures_changed.emit()
	await world._frames(4)
	fronts.refresh()
	for k: int in up:
		var row: Dictionary = TownFronts.plots()[k]
		var cell := Terrain.cell_at(row.at)
		if not fronts.shown[k] or fronts.bodies[k].collision_layer != Ford.LAYER_WORLD:
			return "%s did not come back." % row.id
		var look := fronts.get_child(k) as MeshInstance3D
		if not look.is_visible_in_tree() or look.find_children("*", "Clickable", true, false).size() > 0:
			return "%s should be visible with no prompt." % row.id
		if not TownFronts.blocks_route(GameState, row.at + Vector2.RIGHT * 5, row.at):
			return "A rover could drive through %s." % row.id
		if not GolfCart.solids_for(GameState).any(func(box: Rect2) -> bool: return box.has_point(row.at)):
			return "A cart could drive through %s." % row.id
		if GameState.dig_problem(cell) != Waterside.cottages().dig or GameState._structure_problem(cell, "fence", 0, "player_1") != Waterside.cottages().build:
			return "The occupied plot allowed digging or building."
		if GameState.place_stone(Vector3i(cell.x, 0, cell.y), StonePieces.WALL, "player_1") != Waterside.cottages().build:
			return "The occupied plot allowed paving."
	return ""


func test_a_cottage_waits_for_the_walker_and_the_first_word() -> String:
	return await Ground.new()._on_the_farm(_wait_for_walker, func() -> void: _free_seed(GameState))


func _wait_for_walker(world: RefCounted, farm: Node) -> String:
	var fronts := farm.find_child("TownFronts", true, false) as TownFronts
	var up := _standing(GameState)
	if up.is_empty():
		return "No cottage to test."
	var k := up[0]
	var row: Dictionary = TownFronts.plots()[k]
	var cell := Terrain.cell_at(row.at)
	GameState.new_pockets.append(cell)
	fronts.refresh()
	CoopWalkers.out.erase(GameState.local_player_id)
	await world._frames(3)
	await world._stand(row.at)
	GameState.new_pockets.erase(cell)
	fronts.refresh()
	if fronts.shown[k] or fronts.bodies[k].collision_layer != 0:
		return "A cottage appeared on a player."
	var waiting := CoopWalkers._awaits_word
	CoopWalkers._awaits_word = true
	CoopWalkers.out.erase(GameState.local_player_id)
	fronts._process(TownFronts.number("poll_s"))
	var early: bool = fronts.shown[k]
	CoopWalkers._awaits_word = waiting
	fronts._process(TownFronts.number("poll_s"))
	if early or not fronts.shown[k]:
		return "The cottage did not wait for the first walker update."
	return ""


func test_the_guest_clock_alone_can_clear_yesterdays_plot() -> String:
	var time := [GameClock.elapsed_days, GameClock._host_days, GameClock._host_limit]
	var saved := SaveGame.snapshot()
	var problem := _follow_morning()
	SaveGame.restore(saved)
	GameClock.elapsed_days = time[0]
	GameClock._host_days = time[1]
	GameClock._host_limit = time[2]
	return problem


func _follow_morning() -> String:
	var day := GameClock.get_day_index()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day + 1, 9.0)
	if not _free_seed(GameState):
		return "No cottage for the new day."
	var k: int = _standing(GameState)[0]
	var at: Vector2 = TownFronts.plots()[k].at
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 9.0)
	GameState.gem_state[KeptSpots.KEY] = {"world": GameState.world_seed, "last": {}, "day": day,
			"today": {KeptSpots.NAILS: {0: at}}}
	GameState.gem_pouch_changed.emit()
	var fronts := TownFronts.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(fronts)
	var covered: bool = fronts.shown[k]
	# The host clock reaches the guest without a day_started signal or any edits.
	GameClock.follow(GameClock.elapsed_at_hour(day + 1, 9.0), GameClock.seconds_per_day, true)
	fronts._process(TownFronts.number("poll_s"))
	var came_back := fronts.shown[k] and fronts.bodies[k].collision_layer == Ford.LAYER_WORLD
	fronts.free()
	return "" if not covered and came_back else "A guest kept yesterday's cottage layout."


func test_host_guest_and_late_joiner_agree_with_a_player_on_the_plot() -> String:
	return _play(_friends)


func _friends(host: GameStateScript, guest: Node) -> String:
	if not _free_seed(host, true):
		return "No pair of cottages for the host."
	var up := _standing(host)
	var copy: GameStateScript = guest.commands.state
	_host_sync.send_farm()
	if not _both(func() -> bool: return copy.world_seed == host.world_seed and _standing(copy) == up):
		return "The guest did not see both cottages."
	var cell := Terrain.cell_at(TownFronts.plots()[up[0]].at)
	var me := copy.local_player_id
	host.dug[cell] = 1
	host.terrain_changed.emit()
	_walk(me, TownFronts.plots()[up[1]].at)
	_host_sync.send_farm()
	_host_end.tell_walkers(_host_end.commands.walkers.out)
	if not _both(func() -> bool: return cell in copy.dug and guest.commands.walkers.out.has(me)):
		return "The guest did not hear about the hole and walker."
	if not _standing(host).is_empty() or _standing(host) != _standing(copy):
		return "Someone sees a cottage on a player or hole."
	var late := _join()
	if late == null:
		return "The late guest got no farm."
	_host_end.tell_walkers(_host_end.commands.walkers.out)
	if not _both(func() -> bool: return late.commands.walkers.out.has(me)):
		return "The late guest did not hear about the walker."
	if _standing(late.commands.state) != _standing(host):
		return "The late guest saw a cottage on an occupied plot."
	host.dug.erase(cell)
	host.terrain_changed.emit()
	_host_sync.send_farm()
	_host_end.tell_walkers(_host_end.commands.walkers.out)
	var restored := _both(func() -> bool:
		return _standing(host) == [up[0]] and _standing(copy) == _standing(host) and _standing(late.commands.state) == _standing(host))
	return "" if restored else "The players did not get the same cottage back."
