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

func test_covering_a_patch_stops_the_guest_brushing() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var day := GameClock.get_day_index()
		var at := OldShapes.sites(farm.world_seed, day)[0]
		_walk(who, at)
		var turn: Dictionary = _ask(guest, &"shape_start", [0, day, MinigameSettings.Mode.STANDARD, true])
		if not turn.ok or who not in farm.walkers_node.gathering:
			return "No brush at the patch."
		farm.stone_pieces[Terrain.cell_at(at)] = 1
		farm.stone_changed.emit()
		if who in farm._brushing or who in farm.walkers_node.gathering:
			return "The brush kept going under the stone."
		farm.stone_pieces.clear()
		farm.stone_changed.emit()
		return "The old ticket came back." if farm.shape_finish(turn.ticket, 900, who).ok else "")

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

func test_games_off_hides_the_hold_on_mastered_sand() -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	var saved := world._saved()
	var mode := MinigameSettings.mode()
	GameState.local_player_id = ME
	CoopWalkers.in_area.clear()
	GameState.old_shapes = {}
	GameState.give_skill_xp("archaeology", GameState.xp_for_level(40), ME)
	var view := OldShapesView.new()
	GameState.get_tree().root.add_child(view)
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	var problem := "No mastered patch."
	for slot: int in view.left:
		CoopWalkers.stand(ME, ForageView._ground(view.left[slot]))
		if view.target().get("mastered", false):
			MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
			var prompt := view.target()
			problem = "Games off still offered a hold." if prompt.mastered or "hold" in prompt.verb else ""
			break
	view.free()
	MinigameSettings.set_mode(mode)
	world._put_back(saved)
	return problem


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

func test_rare_needs_brushing() -> String:
	for swept: int in [0, 3, 4]:
		var bar := ShapeBar.new("Round Friend", 3, 0)
		for i: int in bar.picture.slice(0, swept):
			var at := Vector2(i % 12, i / 12)
			bar.brush = at
			bar.step(0.25, at, false)
			bar.step(0.12, at, true)
		bar.brush = Vector2.ZERO
		bar.step(3.6 - bar.elapsed, Vector2.ZERO, false)
		bar.tap(Vector2.ZERO)
		bar.tap(Vector2.ZERO)
		bar.step(1.5, Vector2.ZERO, false)
		bar.step(0.6, Vector2.ZERO, true)
		bar.step(2, Vector2.ZERO, false)
		if not bar.finished or not bar.level or bar.puffs != 0 or bar.clean.size() != swept or (bar.result() >= 700) != (swept == 4):
			return "%d swept scored %d." % [swept, bar.result()]
		bar.level = false
		if bar.result() >= 700:
			return "Won without the lift."
	return ""

func test_future_day_loses_only_its_day() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		var day := GameClock.get_day_index()
		var slot := 0 if OldShapes.layer(384, day, 0, 1) != 3 else 1
		var saved := farm.farm_to_dict()
		for ahead: int in [0, 1, 500, SurveyNails.LIMIT - day]:
			saved.old_shapes = {"day": day + ahead, "done": {ME: [slot]}, "found": ["Leaf Print"]}
			if farm.farm_dict_problem(saved, {}, GameClock.elapsed_days) != "" or farm.farm_from_dict(saved) != "":
				return "Refused the save."
			Ground.new()._stand(farm, OldShapes.sites(384, day)[slot])
			if farm.old_shapes.found != ["Leaf Print"] or farm.old_shapes.day != day or farm.shape_start(slot, day, 0, true).ok != (ahead > 0):
				return "Wrong record %d days ahead." % ahead
		return "")

func test_late_lost_and_repeated_requests() -> String:
	return _play(_travel)

func _travel(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day := GameClock.get_day_index()
	while OldShapes.layer(384, day, 0, 1) == 3 or OldShapes.layer(384, day, 1, 1) == 3:
		day += 1
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 8.0)
	farm.give_skill_xp("archaeology", farm.xp_for_level(40), who)
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	_walk(who, OldShapes.sites(384, day)[0])
	# Five seconds of travel on top of a full round is in time, with slack for a slow machine; a minute is not.
	for late: int in [60000, 5000]:
		var turn: Dictionary = _ask(guest, &"shape_start", [0, day, 0, true])
		if not turn.ok:
			return "No start: %s" % [turn]
		var early: Variant = _ask(guest, &"shape_finish", [turn.ticket, 1000])
		if early.ok or farm._brushing.has(who):
			return "Too fast."
		turn = _ask(guest, &"shape_start", [0, day, 0, true])
		# The ticket itself leaves room for all ten seconds a guest waits, past the 6.1 s after the shortest finish.
		if farm._brushing[who].until - farm._brushing[who].from < 6100 + 10000:
			return "The ticket ends before a late finish can land."
		farm._brushing[who].from -= 12000 + late
		farm._brushing[who].until -= 12000 + late
		if late == 5000:
			# Leaving while the finish travels: paid once, and nothing stays open.
			var before := farm.skill_xp("archaeology", who)
			var told: Array = []
			guest.late_answer.connect(func(action: StringName, args: Array, answer: Variant) -> void: told.append([action, args, answer]))
			guest.answer_timeout_ms = -1
			var lost := _request(guest, &"shape_finish", [turn.ticket, 700])
			_request(guest, &"shape_cancel")
			if not _both(func() -> bool: return not told.is_empty()):
				return "The late finish was never told."
			guest.answer_timeout_ms = 3000
			var paid := farm.skill_xp("archaeology", who) - before
			if lost.size() != 1 or lost[0].reason != FarmCommands.MAYBE_DONE_TEXT or told[0][0] != &"shape_finish" or told[0][1] != [turn.ticket, 700] or not told[0][2].ok or paid <= 0 or farm._brushing.has(who):
				return "Late finish: %s, %s, %d." % [lost, told, paid]
			if _ask(guest, &"shape_finish", [turn.ticket, 700]).ok or farm.skill_xp("archaeology", who) != before + paid:
				return "Paid twice."
		elif _ask(guest, &"shape_finish", [turn.ticket, 700]).ok:
			return "An old ticket paid."
	# The same quick press again goes out again, and pays once.
	_walk(who, OldShapes.sites(384, day)[1])
	var had := farm.skill_xp("archaeology", who)
	var sent: int = guest._last_number
	guest.answer_timeout_ms = -1
	var first := _request(guest, &"shape_quick", [1, day])
	_both(func() -> bool: return not first.is_empty())
	guest.answer_timeout_ms = 3000
	var again: Variant = _ask(guest, &"shape_quick", [1, day])
	if first.size() != 1 or first[0].reason != ZonePresence.NO_ANSWER or guest._last_number != sent + 2 or not again is Dictionary or again.ok or farm.old_shapes.done[who] != [0, 1] or farm.skill_xp("archaeology", who) <= had:
		return "Quick again: %s, %s." % [first, again]
	# The day turns while a finish travels.
	_walk(who, OldShapes.sites(384, day)[2])
	var last: Dictionary = _ask(guest, &"shape_start", [2, day, 3, true])
	had = farm.skill_xp("archaeology", who)
	GameClock.elapsed_days += 1
	return "" if last.ok and not _ask(guest, &"shape_finish", [last.ticket, MiningBar.OFF_SCORE]).ok and farm.skill_xp("archaeology", who) == had else "Paid for yesterday."

func test_joining_sees_the_brush() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var day := GameClock.get_day_index()
		for id: String in [ME, who]:
			_walk(id, OldShapes.sites(384, day)[0])
		if not farm.shape_start(0, day, MinigameSettings.Mode.RELAXED, true).ok or not farm.shape_start(0, day, MinigameSettings.Mode.OFF, true, who).ok:
			return "No start."
		var end: Node = _session()
		var sync: Node = _watch(end)
		var seen: Array = []
		end.commands.walkers.pick_shown.connect(func(id: String, room: String, deposit: String, phase: String, mode: int) -> void: seen.append([id, room, deposit, phase, mode]))
		end.join(LOCAL, _host_end.port())
		_both(func() -> bool: return sync.has_farm() and not seen.is_empty())
		var walkers: Node = end.commands.walkers
		walkers.out.erase(ME)
		walkers._show_find(ME, "shape", "0", "brush", MinigameSettings.Mode.RELAXED)
		walkers.tick(Time.get_ticks_msec())
		if ME not in walkers.gathering:
			return "The brush vanished before the walker arrived."
		walkers.stand(ME, ForageView._ground(OldShapes.sites(384, day)[0]))
		walkers.tick(Time.get_ticks_msec())
		walkers.out.erase(ME)
		walkers.tick(Time.get_ticks_msec())
		if ME in walkers.gathering:
			return "The brush stayed after the walker left."
		return "" if seen == [[ME, "shape", "0", "brush", MinigameSettings.Mode.RELAXED]] else "Saw %s." % [seen])

func test_page_input() -> String:
	return await _with_page(_press_things)

func test_page_waits_for_the_host() -> String:
	return await _with_page(_answers)

## The real page as a guest, with the host's replies made here. "say" holds the next finish or quick reply.
func _with_page(check: Callable) -> String:
	var day := GameClock.elapsed_days
	var book := GameState.old_shapes
	var mode := MinigameSettings.mode()
	var who := GameState.local_player_id
	var out: Dictionary = CoopWalkers.out.duplicate(true)
	var ask := MinigameSettings.ask_before_quick()
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	MinigameSettings.set_ask_before_quick(false)
	GameState.old_shapes = {}
	var at := OldShapes.sites(GameState.world_seed, GameClock.get_day_index())[0]
	CoopWalkers.stand(who, Vector3(at.x, 0, at.y))
	var host := {"sent": [], "say": null, "band": 1, "words": []}
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args])
		return {"ok": true, "ticket": 77, "item": "Curly Stone", "band": host.band} if action == &"shape_start" else host.say
	var why: String = check.call(host)
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	PlaytestNotes._closing = false
	GameClock.elapsed_days = day
	GameState.old_shapes = book
	MinigameSettings.set_mode(mode)
	MinigameSettings.set_ask_before_quick(ask)
	CoopWalkers.out.assign(out)
	for frame: int in 3:
		await GameState.get_tree().process_frame
	return why

func _page(host: Dictionary, playing: bool = true) -> ShapeUI:
	host.sent.clear()
	host.words.clear()
	var page := ShapeUI.new()
	GameState.get_tree().root.add_child(page)
	page.set_process(false)
	page.done.connect(func(words: String) -> void: host.words.append(words))
	page.start(0, GameClock.get_day_index(), true)
	page._track.size = Vector2(620, 150)
	if playing:
		page._process(0.4)
		page._process(0.01)
	return page

func _key(down: bool, key: Key = KEY_ENTER) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	GameState.get_tree().root.push_input(event)

func _click(page: ShapeUI, down: bool, cell: Vector2, away: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = Vector2(-50, -50) if away else page._track.global_position + (cell + Vector2.ONE * 0.5) / Vector2(12, 4) * page._track.size
	event.global_position = event.position
	GameState.get_tree().root.push_input(event, true)

func _press_things(host: Dictionary) -> String:
	var page := _page(host)
	if page.bar == null or page._rest or page._held:
		return "The round didn't open."
	# Mouse and key are held apart, and the mouse is still heard outside the tray.
	_click(page, true, Vector2(3, 2))
	page._process(0.01)
	if not page._held or not page._aim.is_equal_approx(Vector2(3, 2)):
		return "Lost the mouse press: %s, aim %s, tray %s." % [page._holds, page._aim, page._track.get_global_rect()]
	_key(true)
	_click(page, false, Vector2.ZERO, true)
	if not page._held or page._mouse:
		return "The mouse let go of the key."
	page._track.release_focus()
	_key(false)
	if page._held:
		return "Stuck after the tray lost focus."
	# Both halves of a tap between two frames: one puff, and one only.
	page._track.grab_focus()
	page._process(0.2)
	var puffs := page.bar.puffs
	_key(true)
	_key(false)
	for frame: int in 3:
		page._process(0.03)
	if page.bar.puffs != puffs - 1:
		return "A quick tap made %d puffs." % (puffs - page.bar.puffs)
	# A note, and then a lost window: nothing stays down, and a note stops the round.
	for lost: String in ["note", "window"]:
		_key(true)
		page._process(0.2)
		if not page._held:
			return "Didn't hold."
		var before := page.bar.elapsed
		if lost == "note":
			PlaytestNotes._closing = true
			_key(false)
			page._process(0.2)
			PlaytestNotes._closing = false
			if page.bar.elapsed != before:
				return "Brushed while typing."
		else:
			page.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		if page._held or not page._rest:
			return "Held after a lost %s." % lost
		_key(false)
		page._process(0.01)
		page._process(0.01)
	# The controller's cancel button.
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_B
	pad.pressed = true
	GameState.get_tree().root.push_input(pad)
	if not page._closed or host.sent.back()[0] != &"shape_cancel":
		return "The controller can't leave."
	# A mastered patch: a tap brushes, a hold plays, a lost release does neither.
	host.say = {"ok": true, "item": "Curly Stone", "fresh": true, "missed": false}
	page = _page(host, false)
	page._process(0.1)
	_click(page, false, Vector2.ZERO)
	if host.sent != [[&"shape_quick", [0, GameClock.get_day_index()]]] or page._end != 0:
		return "A tap sent %s." % [host.sent]
	page.close()
	page = _page(host)
	if host.sent[0][0] != &"shape_start":
		return "A hold didn't play."
	page.close()
	page = _page(host, false)
	page.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	return "" if page._closed and host.sent.is_empty() else "A lost release sent %s." % [host.sent]

func _answers(host: Dictionary) -> String:
	var paid := {"ok": true, "item": "Curly Stone", "fresh": true, "missed": false}
	for round: String in ["late", "never", "other", "shown", "day"]:
		host.say = null
		var page := _page(host)
		page.bar.elapsed = 11.999
		page._process(0.01)
		if host.sent.back()[0] != &"shape_finish" or page._lost != 0:
			return "No finish: %s" % [host.sent]
		var score: int = host.sent.back()[1][1]
		if round == "late":
			page._process(3)
			CoopSession.late_answer.emit(&"shape_finish", [77, score], paid)
			if page._end != 0 or page._item != "Curly Stone":
				return "Missed the late answer."
			page._process(3)
			if page._closed:
				return "The find went away by itself."
			_click(page, true, Vector2(3, 2))
			if not page._closed or host.words != [""]:
				return "The find didn't end."
			continue
		if round == "other":
			CoopSession.late_answer.emit(&"shape_finish", [76, score], paid)
			if page._end >= 0:
				return "Took another round's answer."
		if round == "shown":
			GameState.old_shapes = {"day": GameClock.get_day_index(), "done": {GameState.local_player_id: [0]}, "found": ["Curly Stone"]}
		if round == "day":
			GameClock.elapsed_days += 1
		page._process(3)
		if round != "shown":
			page._process(3)
			page._process(0.1)
		var want := "This patch is brushed." if round == "shown" else "No reply yet. This patch may have been saved."
		if not page._closed or host.words != [want]:
			return "%s: said %s." % [round, host.words]
		GameState.old_shapes = {}
	return ""


func test_notebook_never_lays_the_ground() -> String:
	var kept := [FarmBorders._ground_key, FarmBorders._open_ground]
	FarmBorders._ground_key = []
	var without := _shapes_heading()
	var laid := FarmBorders.ground_known(GameState.world_seed)
	FarmBorders.open_ground(GameState.world_seed)
	var with := _shapes_heading()
	FarmBorders._ground_key = kept[0]
	FarmBorders._open_ground = kept[1]
	if laid:
		return "Opening the notebook laid the whole farm's ground, which stops the game for a second."
	if without == "" or without.contains("Today:") or not with.contains("Today:"):
		return "The side should be told only once the ground is laid: '%s', then '%s'." % [without, with]
	return ""


func _shapes_heading() -> String:
	for section: Dictionary in Notebook.sections(Notebook.COLONY, GameState, ME):
		if section.title == "OLD SHAPES":
			return section.whose
	return ""
