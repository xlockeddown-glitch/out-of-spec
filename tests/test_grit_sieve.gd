extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Eggs := preload("res://tests/test_egg_runs.gd")
const Presses := preload("res://tests/test_mug_trays.gd")

func _nests(day: int) -> Array:
	return range(EggRuns.COUNT).map(func(slot: int) -> Vector2: return EggRuns.place(GameState, slot, day))

func test_00_ground() -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	var earlier := Eggs.new()
	for world: int in range(39) + [384]:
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
						or not ground.is_free(at, 0.9, {cell: true}) or not Forage._free(at, ground, finds, before[0].homes):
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

func test_deals() -> String:
	var counts := [0, 0, 0, 0]
	var springs := 0
	for day: int in 2500:
		for slot: int in GritSieve.COUNT:
			var base := SieveRound.deal(41, day, slot, 1, 0)
			counts[MugCall.TIERS.find(base.rarity)] += 1
			springs += int(base.spring >= 0)
			if day >= 800:
				continue
			var world := 384 if day / 20 == 39 else day / 20
			base = SieveRound.deal(world, day % 20, slot, 1, 0)
			for level: int in [1, 9, 10, 24, 25, 50]:
				for mode: int in 4:
					var row := SieveRound.deal(world, day % 20, slot, level, mode)
					if row != SieveRound.deal(world, day % 20, slot, level, mode) or row.rarity != base.rarity or row.mesh != int(level >= 10) + int(level >= 25):
						return "Reopening changed a find or mesh."
					var answer := SieveRound.answer(row)
					if mode == 3:
						if answer or row.ms or not row.moves.is_empty():
							return "Off needed a game."
						continue
					if row.rocks != [4, 3, 5][mode] or row.moves.size() != 3 * (row.rocks + 1) or row.spring >= 3 * row.rocks:
						return "Wrong number of rocks."
					if row.ms != roundi(row.beat * 3000 * row.rocks) or (row.beat > 1.5) != (row.rarity in ["rare", "legendary"]):
						return "Wrong wait for flakes."
					for scoop: int in 3:
						var start: int = scoop * (row.rocks + 1)
						var rocks: Array = row.moves.slice(start, start + row.rocks)
						if 0 not in rocks or 1 not in rocks or 2 not in rocks:
							return "Missed an edge."
					for i: int in range(row.moves.size() - 1, -1, -1):
						if row.moves[i] != answer % 3:
							return "No button can make this move."
						answer /= 3
					if answer != 1:
						return "Leading moves lost."
	for i: int in 4:
		if absf(counts[i] - Fishing.rarity_weight(MugCall.TIERS[i]) * 100) > 180:
			return "Wrong rarity counts %s." % [counts]
	return "" if springs in range(1100, 1700) else "Spring count %d." % springs

func test_host() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, finds: Array[Dictionary]) -> String:
	var w: Node = farm.walkers_node
	w.farm = farm
	var at := GritSieve.place(farm, 0, 3)
	if farm.grit_start(0, 3, 0).ok or farm.grit_start(0, 3, 0, "nobody").ok:
		return "Started without a walker."
	w.stand(ME, ForageView._ground(at + Vector2.RIGHT * 3.51))
	if farm.grit_start(0, 3, 0).ok:
		return "Too far."
	w.stand(ME, ForageView._ground(at))
	for bad: Array in [[-1, 3, 0], [4, 3, 0], [0, 2, 0], [0, 4, 0], [0, 3, -1], [0, 3, 4]]:
		if farm.grit_start(bad[0], bad[1], bad[2]).ok:
			return "Accepted %s." % [bad]
	for pair: Array in [[w.riding, "rover_1"], [w.rolling, "trail"], [w.driving, true], [w.in_area, {}], [farm.player_places, [ZonePresence.DOME, 0]]]:
		var live := farm.grit_start(0, 3, 3)
		pair[0][ME] = pair[1]
		if not live.ok or farm.grit_finish(live.ticket, 0).ok or farm.grit_start(0, 3, 0).ok:
			return "Started or finished off foot."
		pair[0].erase(ME)
	farm._angling[ME] = {}
	if farm.grit_start(0, 3, 0).ok:
		return "Hands were busy."
	farm._angling.clear()
	var first := farm.grit_start(0, 3, 0, ME, -7)
	if not first.ok or not w.hands_busy(ME) or farm.take_forage(finds[0].id, 3, ME) == "" or farm.fish_bite("farm_tank", ME).ok:
		return "Hands not held."
	var held: Dictionary = farm._grit_turns[ME]
	var earliest: int = held.from
	held.until = Time.get_ticks_msec() + 500
	if first != farm.grit_start(0, 3, 3, ME, -8) or held.from != earliest or held.until < earliest or farm.grit_start(1, 3, 0).ok:
		return "Bad repeat."
	farm.grit_cancel(-7)
	if ME not in farm._grit_turns or farm.grit_finish(first.ticket, held.picks).ok:
		return "Old page canceled or paid early."
	farm.grit_cancel(-8)
	var turn := farm.grit_start(0, 3, 2)
	farm.grit_cancel(first.ticket)
	if not turn.ok or turn.ticket == first.ticket or farm._grit_turns[ME].from <= Time.get_ticks_msec():
		return "Lost the new ticket."
	held = farm._grit_turns[ME]
	held.from = 0
	if farm.grit_finish(first.ticket, held.picks).ok or farm.grit_finish(turn.ticket, 0).ok or ME not in farm._grit_turns:
		return "Bad answer lost the turn."
	held.until = 0
	farm.prune_shapes()
	if w.hands_busy(ME):
		return "Timed out holding the pan."
	turn = farm.grit_start(0, 3, 3)
	w.stand(ME, ForageView._ground(at + Vector2.RIGHT * 5))
	if farm.grit_finish(turn.ticket, 0).ok:
		return "Paid from far away."
	w.stand(ME, ForageView._ground(at))
	turn = farm.grit_start(0, 3, 3)
	var cell := Terrain.cell_at(at)
	farm.dug[cell] = 1
	farm.terrain_changed.emit()
	if w.hands_busy(ME) or farm.grit_finish(turn.ticket, 0).ok:
		return "Dug heap kept its ticket."
	var spare := GritSieve.place(farm, 0, 3)
	if not spare.is_finite() or spare == at:
		return "No spare."
	cell = Terrain.cell_at(spare)
	farm.plantings[Vector3i(cell.x, 0, cell.y)] = {}
	var last := GritSieve.place(farm, 0, 3)
	if last == spare:
		return "Covered a crop."
	if last.is_finite():
		farm.structures[Terrain.cell_at(last)] = {"kind": "shed", "rot": 0}
		if GritSieve.place(farm, 0, 3).is_finite():
			return "Covered a building."
	farm.dug.clear()
	farm.plantings.clear()
	farm.structures.clear()
	farm.stone = StonePieces.MAX_STONE
	farm.crystal_ore = WalkAreaState.COUNT_MAX
	turn = farm.grit_start(0, 3, 3)
	var result := farm.grit_finish(turn.ticket, 0)
	if not result.ok or not result.full or result.xp <= 0 or farm.stone != StonePieces.MAX_STONE or farm.crystal_ore != WalkAreaState.COUNT_MAX:
		return "Full stores overflowed or lost XP."
	if farm.grit_start(0, 3, 0).ok or farm.grit_finish(turn.ticket, 0) != result or farm.skill_xp("earthworks", ME) != result.xp:
		return "Double payment."
	w.stand(ME, ForageView._ground(GritSieve.place(farm, 1, 3)))
	turn = farm.grit_start(1, 3, 3)
	GameClock.elapsed_days += 1
	return "Held yesterday's turn." if not turn.ok or farm.grit_finish(turn.ticket, 0).ok or w.hands_busy(ME) else ""

func _new_session() -> Node:
	return Eggs.Lossy.new()

func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := GritSieve.place(farm, 0, 7)
	for bad: Array in [[0, 7, 0, 0], [0, 7, 0, ME], [0, 7.0, 0], [0, 7], [0, 7, 0, -1, -2]]:
		if FarmCommands.problem(&"grit_start", bad) == "":
			return "Accepted a bad page or player."
	_walk(who, at)
	farm.walkers_node._go_in(who)
	if who in farm.walkers_node.out or _ask(guest, &"grit_start", [0, 7, 0]).ok:
		return "Started after leaving the farm."
	for id: String in [ME, who]:
		_walk(id, at)
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"grit_start", [0, 7, 0, -14]).ok or who not in farm._grit_turns:
		return "Start reply did not drop."
	var held: Dictionary = farm._grit_turns[who]
	var turn: Dictionary = _ask(guest, &"grit_start", [0, 7, 0, -14])
	if not turn.ok or turn.ticket != held.ticket:
		return "Start did not resume."
	var watcher := _session()
	var sync := _watch(watcher)
	var seen: Array = []
	watcher.commands.walkers.pick_shown.connect(func(id: String, room: String, piece: String, phase: String, _mode: int) -> void:
		if room == "grit":
			seen.append([id, phase, piece]))
	watcher.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm() and seen.has([who, "rock", KnockStones.pose_id(at)])):
		return "Late join missed the sieve."
	var row := SieveRound.deal(384, 7, 0, turn.level, turn.mode)
	var args := [turn.ticket, SieveRound.answer(row)]
	var good := "crystal_ore" if row.rarity in ["rare", "legendary"] else "stone"
	var stock := TradeRules.stock(farm, good)
	held.from = 0
	for bad: int in [0, -1, args[1] + 1, args[1] * 3]:
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(SessionScript.BURST)
		if _ask(guest, &"grit_finish", [turn.ticket, bad]).ok or who not in farm._grit_turns or farm.skill_xp("earthworks", who):
			return "Guest got paid for a wrong answer."
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"grit_finish", args).ok or who not in farm._grit_turns:
		return "Lost request paid."
	var host := farm.grit_start(0, 7, 3)
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"grit_finish", args).ok or who in farm._grit_turns:
		return "Lost reply lost the find."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("earthworks", who)
	if not _ask(guest, &"grit_finish", args).ok or not xp or xp != farm.skill_xp("earthworks", who) or TradeRules.stock(farm, good) != stock + 1:
		return "Repeat paid twice or lost the answer."
	if not host.ok or not farm.grit_finish(host.ticket, 0).ok or farm.skill_xp("earthworks", ME) != xp or TradeRules.stock(farm, good) != stock + 2:
		return "Friends did not get independent turns."
	var prize := KnockStones.pose_id(at, MugCall.TIERS.find(row.rarity))
	if not _both(func() -> bool: return seen.count([who, "cheer", prize]) == 1 and seen.has([ME, "cheer", prize])):
		return "Missed a prize."
	for bad: Array in [["-1", ""], ["01", "rock"], ["4", "cheer"], ["60840", "rock"], ["1", "rock"], ["0", "turn"]]:
		if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "grit", bad[0], bad[1], 0])):
			return "Bad pose reached the farm."
	_walk(who, GritSieve.place(farm, 1, 7))
	if not farm.grit_start(1, 7, 0, who).ok or farm.grit_finish(turn.ticket, args[1], who).ok:
		return "Another turn reused the ticket."
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or farm.walkers_node.hands_busy(who):
		return "Left holding the sieve."
	var again := _session()
	again.profile._key = guest.profile._key
	var back := _watch(again)
	again.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return back.has_farm()) or again.commands.state.grit_sieve != farm.grit_sieve:
		return "Rejoining lost the finds."
	CoopSession.players.assign(_host_end.players)
	_walk(who, at)
	return "Rejoining paid again." if _ask(again, &"grit_start", [0, 7, 3]).ok else ""

func test_save() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 3]}}
	GameState.grit_sieve = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.grit_sieve != book:
		return "Lost finds."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys(), GritSieve.COUNT):
		return "Too many players."
	for bad: Variant in [null, [], 0, {"day": -1, "done": {}}, {"day": 0.0, "done": {}}, {"day": SurveyNails.LIMIT + 1, "done": {}},
			{"day": day, "done": {}, "extra": 1}, {"day": day, "done": []}, {"day": day, "done": {"nobody": [1]}},
			{"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}}, {"day": day, "done": {ME: [-1]}},
			{"day": day, "done": {ME: [4]}}, {"day": day, "done": {ME: [1, 1]}}, {"day": day, "done": {ME: [0, 1, 2, 3, 4]}}]:
		data.grit_sieve = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.grit_sieve = {"day": day + 1, "done": {ME: [2]}}
	if GameState.farm_from_dict(data) != "" or not GameState.grit_sieve.done.is_empty():
		return "Counted tomorrow's finds."
	data.erase("grit_sieve")
	if GameState.farm_from_dict(data) != "" or not GameState.grit_sieve.is_empty():
		return "Old save needs a sieve."
	GameState.grit_sieve = book
	GameState.guest_ids["key"] = "player_2"
	GameState.grit_sieve.done["player_2"] = [1]
	GameState._grit_turns["player_2"] = {"ticket": 88}
	GameState._grit_answers["player_2"] = {"ticket": 87}
	var signals: Array = []
	GameState.grit_sieve_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if signals.size() != 1 or "player_2" in GameState.grit_sieve.done or not GameState._grit_turns.is_empty() or not GameState._grit_answers.is_empty():
		return "Forgotten friend kept a turn."
	GameState.new_farm()
	return "" if GameState.grit_sieve.is_empty() else "Carried finds across farms."

func test_panel() -> String:
	var root := GameState.get_tree().root
	var window := [root.content_scale_size, root.content_scale_factor]
	var out := CoopWalkers.out.duplicate(true)
	var old := [MinigameSettings.mode(), GameSettings.reduced_effects(), GameSettings.text_size(), GameSettings.sound_volume(),
		GameClock.paused, GameClock.elapsed_days, RoverController.input_blocked]
	GameState.new_farm()
	GameState.set_world_seed(384)
	GameClock.paused = true
	GameSettings.set_sound_volume(0)
	GameSettings.set_text_size(1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	await root.get_tree().process_frame
	var problem := ""
	for mode: int in 4:
		MinigameSettings.set_mode(mode)
		GameSettings.set_reduced_effects(mode == 1)
		var day: int = [21, 1, 29, 7][mode]
		var page := await _open(root, day)
		problem = await _buttons(page, mode)
		page.close()
		if RoverController.input_blocked != old[6]:
			problem = "Movement stayed blocked."
		if problem != "":
			break
	if problem == "":
		problem = await _replies(root)
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	CoopWalkers.out.assign(out)
	root.content_scale_size = window[0]
	root.content_scale_factor = window[1]
	MinigameSettings.set_mode(old[0])
	GameSettings.set_reduced_effects(old[1])
	GameSettings.set_text_size(old[2])
	GameSettings.set_sound_volume(old[3])
	GameClock.paused = old[4]
	GameClock.elapsed_days = old[5]
	return problem

func _open(root: Window, day: int) -> GritSieveUI:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
	CoopWalkers.stand(ME, ForageView._ground(GritSieve.place(GameState, 0, day)))
	var page := GritSieveUI.new()
	root.add_child(page)
	page.set_process(false)
	page.start(0, day)
	for frame: int in 4:
		await root.get_tree().process_frame
	return page

func _buttons(page: GritSieveUI, mode: int) -> String:
	var input := Presses.new()
	var first_focus := page._back if mode == 3 else page._buttons[1]
	if not page._ticket or not first_focus.has_focus() or not page.get_rect().encloses(page._panel.get_global_rect()):
		return "Missing first focus or oversized sheet. " + page._hint.text
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = -1.0
	page.get_viewport().push_input(stick)
	input._press(page._buttons[1], "key")
	stick.axis_value = 0.0
	page.get_viewport().push_input(stick)
	if page._stage != "scoop" or not first_focus.has_focus():
		return "Opening input acted."
	page._process(0.1)
	GameState._grit_turns[ME].from = 0
	if mode == 3:
		page._buttons[1].grab_focus()
		input._press(page._buttons[1], "pad")
	else:
		for scoop: int in 3:
			input._press(page._buttons[1], "key")
			await page.get_tree().process_frame
			if page._stage != "rock" or not page.get_rect().encloses(page._panel.get_global_rect()):
				return "Missing or oversized controls."
			if scoop == 0:
				var first: int = page._row.moves[0]
				var left := InputEventAction.new()
				left.action = &"ui_left"
				input._key(page.get_tree().root, left)
				if not page._buttons[0].has_focus():
					return "Arrow missed the left edge."
				page._press(first)
				page._press(first)
				if (mode == 1 and page._step != 1) or (mode != 1 and page._stage != "scoop"):
					return "Wrong spill."
				if mode != 1:
					page._press(1)
				else:
					page._process(page._row.beat)
				await page.get_tree().process_frame
			for step: int in range(page._step, page._row.rocks):
				var key := page._buttons[page._row.moves[page._index()]]
				key.grab_focus()
				input._press(key, ["mouse", "key", "pad"][scoop])
				if page._step != step + 1 or page._settle <= 0 or page._spring != (scoop * page._row.rocks + step == page._row.spring):
					return "Lost a rock or spring."
				page._process(page._row.beat)
			if page._stage != "pick" or not page._buttons[1].has_focus():
				return "The pieces stayed buried."
			var hit: int = page._row.moves[page._index()]
			page._press((hit + 1) % 3)
			if page._stars != scoop:
				return "A pebble counted."
			page._buttons[hit].grab_focus()
			input._press(page._buttons[hit], "pad")
	if page._pending or page._picks != SieveRound.answer(page._row) or not page._back.has_focus() or "Earthworks" not in page._hint.text:
		return "Wrong finish. " + page._hint.text
	return ""

func _replies(root: Window) -> String:
	var input := Presses.new()
	var host := {"hold": "", "lost": true, "sent": []}
	var replies: Array = [null, {"ok": false, "reason": "Wait a bit."}, null]
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args.duplicate()])
		while host.hold == action:
			await root.get_tree().process_frame
		if action == &"grit_start":
			return null if host.lost else {"ok": true, "ticket": 77, "mode": 0 if host.hold == "" else 3, "level": 1}
		return replies.pop_front() if action == &"grit_finish" and replies else ""
	var page := await _open(root, 8)
	page._process(0.1)
	if not page._lost or not page._buttons[1].has_focus():
		page.close()
		return "Lost start had no retry."
	host.lost = false
	for words: String in ["Scoop", "Ask again", "Try again", "Ask again"]:
		input._press(page._buttons[1], "key")
		if page._stage == "rock":
			for move: int in page._row.moves:
				if page._stage == "scoop":
					page._press(1)
				page._press(move)
				page._process(page._row.beat)
		if page._buttons[1].text != words or (words == "Try again" and page._hint.text != "Wait a bit."):
			page.close()
			return "Confused a lost answer with a refusal."
	GameState.grit_sieve = {"day": 8, "done": {ME: [0]}}
	page._process(0.1)
	page.close()
	if page._pending or host.sent.count([&"grit_finish", [77, SieveRound.answer(page._row)]]) != 3:
		return "Lost a synced result or changed the picks."
	for how: String in ["esc", "pad", "close", "load"]:
		host.sent.clear()
		host.hold = &"grit_finish" if how in ["pad", "close"] else &"grit_start"
		page = await _open(root, 9)
		page._process(0.1)
		if page._ticket:
			page._press(1)
		var cancel := [&"grit_cancel", [page._ticket if page._ticket else page._page_id]]
		if how == "close":
			input._press(page._back, "mouse")
		elif how == "load":
			GameState.farm_loaded.emit()
		elif how == "esc":
			var escape := InputEventKey.new()
			escape.keycode = KEY_ESCAPE
			input._key(root, escape)
		else:
			var back := InputEventJoypadButton.new()
			back.button_index = JOY_BUTTON_B
			input._key(root, back)
		host.hold = ""
		if not page._closed or host.sent.count(cancel) != 1:
			page.close()
			return "Pending %s did not cancel." % how
		await root.get_tree().process_frame
	return ""
