extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Ground := preload("res://tests/test_forage.gd")
const BED := OldShapes.BED

func test_sand_and_forage_cache() -> String:
	for world: int in 60:
		var blocked := LayoutSweep.fixed_cells().duplicate()
		for prop: Dictionary in BigScatter.props(world):
			LayoutSweep._box(blocked, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, "rock")
		var paths := LayoutSweep._reachable(blocked)
		for day: int in 30:
			var normal := Forage.layout(world, day)
			var early := Forage.layout(world, day, true)
			Forage.layout(world, day - 1)
			var kept := [Forage._morning, Forage._sites.duplicate(), Forage._pearls]
			var sites := OldShapes.sites(world, day)
			if kept != [Forage._morning, Forage._sites, Forage._pearls] or normal != Forage.layout(world, day) or early != Forage.layout(world, day, true):
				return "Brush moved forage or changed its cache."
			if sites.size() != 3:
				return "Missing patch on %d/%d." % [world, day]
			for at: Vector2 in sites:
				var edge := at.dot([Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT][OldShapes.side])
				if edge < 81 or edge > 115 or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0 or (Terrain.cell_at(at) not in paths and not Terrain.neighbors(Terrain.cell_at(at)).any(func(c: Vector2i) -> bool: return c in paths)):
					return "Can't reach %s." % at
				if not Forage._free(at, FarmBorders.open_ground(world), normal.finds + early.finds, normal.homes):
					return "Crowded patch."
				for other: Vector2 in sites:
					if sites.count(at) > 1 or at.distance_to(other) > 45 or (at != other and at.distance_to(other) < 12):
						return "Bad spacing."
			for row: Dictionary in normal.finds + early.finds + normal.homes:
				if row.at.distance_to(BED) < 2.5:
					return "Find in bed."
	return ""

func test_bed_ground() -> String:
	for at: Vector2 in Crockery.SITES:
		if BED.distance_to(at) < 3 or BED.distance_to(ColonyRuin.PARK_AT) < 4 or BED.distance_to(ColonyRuin.ENTRANCE_AT) < 7:
			return "Too near the table or rover."
	for x: int in range(-3, 4):
		for z: int in range(-2, 3):
			var p := BED + Vector2(x, z) * 0.5
			if GameState.dig_problem(Terrain.cell_at(p)) != ColonyRuin.DIG_REFUSAL or BiomeData.on_road(p) or DrawnPaths.on_drawn_path(p) or absf(Terrain.height(p, {}) - Terrain.height(BED, {})) > 0.05:
				return "Check bed ground %s at %s vs %s." % [p, Terrain.height(p, {}), Terrain.height(BED, {})]
	return ""

func test_layers_and_missing_first() -> String:
	var rare := 0
	var found: Array = []
	for day: int in 300:
		for level: int in [1, 5, 12, 40]:
			var seen: Array = []
			var layers: Array = []
			for slot: int in 3:
				var band := OldShapes.layer(805, day, slot, level)
				layers.append(band)
				rare += int(band == 3 and level == 1)
				var item := OldShapes.choose(805, day, slot, band, found, range(slot))
				if item in seen or (item in found and OldShapes.NOTES.keys().slice([0, 4, 7, 9][band], [4, 7, 9, 12][band]).any(func(id: String) -> bool: return id not in found)):
					return "Duplicate or skipped hollow."
				seen.append(item)
				if item not in found:
					found.append(item)
			layers.erase(3)
			if layers.max() != int(level >= 5) + int(level >= 12):
				return "Wrong layer."
	return "" if found.size() == 12 and rare in range(75, 126) else "Bad spread %s/%s." % [found, rare]

func test_host_and_missed_rare() -> String:
	return Ground.new()._with_farm(_pay)

func _pay(farm: GameStateScript, _today: Array[Dictionary]) -> String:
	var day := 3
	while OldShapes.layer(384, day, 0, 1) != 3:
		day += 1
	GameClock.elapsed_days = day - 1
	var sites := OldShapes.sites(384, day)
	var cell := Terrain.cell_at(sites[0])
	Ground.new()._stand(farm, sites[0])
	farm.dug[cell] = 1
	if farm.shape_start(0, day, 0, true).ok or not OldShapes.open(farm, sites[1]):
		return "Dug."
	farm.dug.clear()
	farm.stone_pieces[cell] = 1
	if farm.shape_start(0, day, 0, true).ok or not OldShapes.open(farm, sites[2]):
		return "Covered."
	farm.stone_pieces.clear()
	farm.walkers_node.riding[ME] = "rover"
	if farm.shape_start(0, day, 0, true).ok:
		return "Riding."
	farm.walkers_node.riding.clear()
	if farm.shape_start(1, day, 0, true).ok or farm.shape_start(0, day - 1, 0, true).ok or farm.shape_start(0, day, 7, true).ok or FarmCommands.problem(&"shape_finish", ["1", 1]) == "":
		return "Bad request."
	var first := farm.shape_start(0, day, 0, true)
	farm.shape_cancel()
	if farm.shape_finish(first.ticket, 999).ok or farm.shape_quick(0, day).ok:
		return "Cancelled."
	for bad: int in [0, 1, -1, 1001]:
		var turn := farm.shape_start(0, day, 0, true)
		if turn.item != first.item or farm.shape_finish(turn.ticket + 1, 700).ok:
			return "Rerolled."
		if bad != 0:
			farm._brushing[ME].from = 0
		if bad == 1:
			farm._brushing[ME].until = -1
		if farm.shape_finish(turn.ticket, bad).ok:
			return "Forged finish."
	var rare := farm.shape_start(0, day, 0, true)
	farm._brushing[ME].from = 0
	if not farm.shape_finish(rare.ticket, 699).ok or rare.item in farm.old_shapes.found or farm.skill_xp("archaeology", ME) != 6:
		return "Missed rare reached bed or paid wrong XP."
	var saved := farm.farm_to_dict()
	if farm.farm_from_dict(saved) != "" or farm.old_shapes != saved.old_shapes:
		return "Reload."
	Ground.new()._stand(farm, sites[0])
	if farm.shape_start(0, day, 0, true).ok:
		return "Second try after loading."
	GameClock.elapsed_days += 1
	if farm.farm_from_dict(saved) != "" or farm.old_shapes.done != {} or farm.old_shapes.found != saved.old_shapes.found:
		return "New day."
	saved.erase("old_shapes")
	if farm.farm_from_dict(saved) != "" or farm.old_shapes != {}:
		return "Old farm."
	for bad: Variant in [3, {"day": "0"}, {"day": -1}, {"day": 1.5}, {"done": []}, {"done": {"ghost": [0]}}, {"done": {ME: [0, 0]}}, {"done": {ME: [3]}}, {"done": {ME: ["0"]}}, {"found": ["?"]}, {"found": [1]}, {"found": [rare.item, rare.item]}, {"extra": 0}]:
		saved.old_shapes = {"day": 0, "found": [], "done": {}}.merged(bad, true) if bad is Dictionary else bad
		if farm.farm_from_dict(saved) == "":
			return "Accepted %s." % bad
	return ""

func test_two_brushes_one_ticket_each() -> String:
	return _play(_share)

func _share(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var day := GameClock.get_day_index()
	var slot := 0 if OldShapes.layer(384, day, 0, 1) != 3 else 1
	for id: String in [who, ME]:
		_walk(id, OldShapes.sites(384, day)[slot])
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	var turn: Dictionary = _ask(guest, &"shape_start", [slot, day, 3, true])
	var host := farm.shape_start(slot, day, 0, true)
	if not turn.ok or not host.ok or turn.item != host.item:
		return "Can't share a patch."
	farm._brushing[ME].from = 0
	if not farm.shape_finish(host.ticket, 850).ok or _works(guest, &"shape_finish", [turn.ticket, MiningBar.OFF_SCORE]) != "":
		return "Failed finish."
	if farm.shape_finish(host.ticket, 850).ok or farm.skill_xp("archaeology", ME) != 7 or farm.skill_xp("archaeology", who) != 6:
		return "Double payment or wrong XP."
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.old_shapes == farm.old_shapes) or copy.old_shapes.found != [host.item]:
		return "Different beds."
	guest.leave()
	if not _both(func() -> bool: return not farm.walkers_node.is_out(who)):
		return "Guest stayed."
	farm._forget_a_guest([ME])
	return "" if farm.old_shapes.done == {ME: [slot]} and farm.old_shapes.found == [host.item] else "Forgot too much."

func test_rare_and_mastery() -> String:
	return Ground.new()._with_farm(_mastery)

func _mastery(farm: GameStateScript, _today: Array[Dictionary]) -> String:
	farm.give_skill_xp("archaeology", farm.xp_for_level(40), ME)
	var day := 3
	while OldShapes.layer(384, day, 0, 40) != 3:
		day += 1
	GameClock.elapsed_days = day - 1
	for slot: int in 3:
		Ground.new()._stand(farm, OldShapes.sites(384, day)[slot])
		var before := farm.skill_xp("archaeology", ME)
		var band := OldShapes.layer(384, day, slot, 40)
		var turn := farm.shape_start(slot, day, 0, true)
		if not turn.ok or farm.shape_quick(slot, day).ok:
			return "Quick beat a running round."
		if slot == 1:
			farm.shape_cancel()
			if not farm.shape_quick(slot, day).ok:
				return "No quick brush."
		else:
			farm._brushing[ME].from = 0
			if not farm.shape_finish(turn.ticket, 700 if slot == 0 else 0).ok or turn.item not in farm.old_shapes.found:
				return "Lost the shape."
		if farm.skill_xp("archaeology", ME) - before != [6, 8, 10, 12][band]:
			return "Wrong layer pay."
	return ""

func test_brush_moves_and_devices() -> String:
	var scores: Array[int] = []
	for art: String in ShapeBar.ART:
		if art.length() != 48 or art.count("#") not in range(12, 19):
			return "Bad picture."
	for mode: int in 3:
		for device: int in 3:
			var game := ShapeBar.new("Curly Stone", 0, mode)
			for row: int in 4:
				var way := 1 if row % 2 == 0 else -1
				var start := Vector2(1 if way > 0 else 10, row)
				for frame: int in 55:
					game.step(0.016, start, false)
				for frame: int in 85:
					var motion := Vector2(way, 0)
					game.step(0.016, [start + motion * 9, game.brush + motion, game.brush + motion * 0.7][device], true)
			scores.append(game.result())
	print("Brush scores, mouse, keys, stick: ", scores)
	if scores.min() < 850 or scores.max() - scores.min() > 100:
		return "Uneven sweep."
	var bar := ShapeBar.new("Folded Fern", 2, 0)
	var i := bar.drift[0]
	bar.brush = Vector2(i % 12, i / 12)
	bar.step(0.05, bar.brush, true)
	bar.step(0.01, bar.brush, false)
	if bar.puffs != 2 or i not in bar.clean:
		return "No puff."
	i = bar.picture[10]
	bar.brush = Vector2(i % 12, i / 12)
	bar.step(0.2, bar.brush, true)
	bar.step(0.8, bar.brush, false)
	if i in bar.clean:
		return "No second pass."
	bar.step(0.2, bar.brush, true)
	bar.step(0.4, bar.brush, true)
	bar.step(12, bar.brush, false)
	return "" if i in bar.clean and bar.scuffs == [i] and bar.finished else "Missing scuff or timeout."

func test_sweep_rim_and_lift() -> String:
	var bar := ShapeBar.new("Round Friend", 3, 0)
	for i: int in bar.picture:
		var at := Vector2(i % 12, i / 12)
		bar.step(0.65 if i == bar.picture[4] else 0.25, at, false)
		bar.step(0.12, at, true)
	bar.step(0.95, Vector2.ZERO, false)
	for tap: int in 2:
		bar.step(0.1, Vector2.ZERO, true)
		bar.step(0.1, Vector2.ZERO, false)
	bar.step(1.2, Vector2.ZERO, false)
	bar.step(0.6, Vector2.ZERO, true)
	bar.step(1.5, Vector2.ZERO, false)
	return "" if bar.picture.size() == 6 and bar.level and bar.puffs == 0 and bar.result() == 1000 and bar.finished else "Rare lift missed."

func test_patch_bed_and_reload() -> String:
	var saved := GameState.old_shapes
	var reduced := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(true)
	var view := OldShapesView.new()
	GameState.get_tree().root.add_child(view)
	var why := ""
	for count: int in [0, 5, 12]:
		GameState.old_shapes = {"day": GameClock.get_day_index(), "done": {} if count == 0 else {GameState.local_player_id: [0]}, "found": OldShapes.NOTES.keys().slice(0, count)}
		view.refresh()
		var sections := Notebook.sections(Notebook.COLONY, GameState, ME)
		if sections.size() != NotebookUI.STICKERS[Notebook.COLONY].size() or sections[9].rows.size() != 12 or Notebook.tally([sections[9]] as Array[Dictionary])[0] != count:
			why = "Notebook lost a sticker or a row."
		if view.pieces.filter(func(piece: Node3D) -> bool: return piece.visible).size() != count or (0 in view.left) != (count == 0):
			why = "Wrong bed or flag."
	var page := ShapeUI.new()
	GameState.get_tree().root.add_child(page)
	page.start(0, GameClock.get_day_index(), false)
	page.bar = ShapeBar.new("Round Friend", 3, 0)
	GameState.old_shapes = saved
	GameState.farm_loaded.emit()
	view.free()
	GameSettings.set_reduced_effects(reduced)
	return why if page._closed and page.bar == null else "Brush survived reload."
