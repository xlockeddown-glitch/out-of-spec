extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Mode := MinigameSettings.Mode
const Nests := preload("res://tests/test_egg_runs.gd")

func _nests(day: int) -> Array:
	return range(EggRuns.COUNT).map(func(i: int) -> Vector2: return EggRuns.place(GameState, i, day))

func test_00_ground() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_ground_before_circus)


func _ground_before_circus() -> String:
	# Same fixed scene and old layout fingerprints as the nests, plus all nests.
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	var old := Nests.new()
	var lanes := BigScatter.lane_cells()
	lanes.merge(BigScatter.branch_cells())
	var walks: Array[Array] = []
	for id: String in NpcRounds.ids():
		var points := NpcRounds.route_points(id)
		for i: int in points.size():
			if points[i].zone == "farm" and points[i-1].zone == "farm":
				walks.append([points[i-1].at, points[i].at])
	# Run with CORE_FULL_SWEEP=1 after changing a daily layout.
	var worlds: Array = range(39) + [384] if OS.get_environment("CORE_FULL_SWEEP") == "1" else [0, 1, 384]
	for world: int in worlds:
		GameState.world_seed = world
		var marks: Array = []
		old._layout(world, 0)
		var ground := FarmBorders.open_ground(world)
		var scatter := hash(old._scatter(world))
		for day: int in 20:
			var before := old._layout(world, day)
			var nests := _nests(day)
			var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
			var sites := CoreHalves.spots(world, day)
			if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]:
				return "Changed the warm morning."
			var placed: Array[Vector2] = []
			for slot: int in CoreHalves.COUNT:
				var at := CoreHalves.place(GameState, slot, day)
				if at.is_finite():
					placed.append(at)
			if placed.size() < 3 or placed.size() > 5:
				return "Found %d cores on seed %d day %d." % [placed.size(), world, day]
			# Check the host test's spare against the same ground as the main sites.
			if world == 384 and day == 3:
				var first := CoreHalves.place(GameState, 0, day)
				if not first.is_finite():
					return "Missing first core."
				var dug := Terrain.cell_at(first)
				GameState.dug[dug] = 1
				var spare := CoreHalves.place(GameState, 0, day)
				GameState.dug.erase(dug)
				if not spare.is_finite() or spare in placed:
					return "No spare core."
				placed.append(spare)
			for at: Vector2 in placed:
				var cell := Terrain.cell_at(at)
				if cell not in SurveyNails.paths(GameState) or cell in lanes or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0 \
						or DrawnPaths.on_drawn_path(at, CoreHalves.RADIUS_M) or not clear_spot(at, world, before[0].finds + before[1].finds, before[0].homes):
					return "Blocked core %s." % at
				if BiomeData.road_gap(at) > 14 and at.distance_to(Vector2(GameState.MINE_PAD.x, GameState.MINE_PAD.z)) > 13:
					return "Far from a road or the mine."
				for walk: Array in walks:
					if BiomeData.segment_gap(at, walk[0], walk[1]) < 3:
						return "On an NPC round."
				for p: Vector2 in nests + before[2] + before[3] + before[4] + before[5]:
					if p.distance_to(at) < 4:
						return "Covered another prompt."
				for p: Vector2 in sites:
					if p != at and p.distance_to(at) < 12:
						return "Cores too close."
			if world == 384 and day == 7:
				FarmBorders.forget_layout()
				Forage._sites.clear()
				MugTrays._day = []
				KnockStones._key = []
				OldShapes._key = []
				SurveyNails._spots_key = []
				SurveyNails._bands_key = []
				if sites != CoreHalves.spots(world, day):
					return "Cold ground changed the cores."
				ground = FarmBorders.open_ground(world)
			var after := old._layout(world, day)
			if after != before or nests != _nests(day):
				return "A core moved another find."
			marks.append(hash(after))
		marks.append(hash(old._scatter(world)))
		if marks.back() != scatter or hash(marks) != Nests.BEFORE[mini(world, 39)]:
			return "Old ground changed on %d." % world
		print("Core ground through seed ", world)
	return ""

# Solve by comparing the marks in order, independently of the host check.
func _answer(row: Dictionary) -> int:
	var picks := 0
	var n: int = row.bands.size()
	for shift: int in row.starts:
		var wins: Array[int] = []
		for turn: int in n:
			var fits := true
			for i: int in n:
				if row.bands[i] != row.bands[(i + shift + turn) % n]:
					fits = false
					break
			if fits:
				wins.append(turn)
		if wins.size() != 1 or wins[0] == 0:
			return -1
		picks = picks * 10 + wins[0]
	return picks

func test_deals() -> String:
	var counts := [0, 0, 0, 0]
	for world: int in 40:
		for day: int in 20:
			for slot: int in CoreHalves.COUNT:
				var tier: String = CoreRoll.deal(world, day, slot, 1, 0).rarity
				counts[MugCall.TIERS.find(tier)] += 1
				for level: int in [1, 10, 25]:
					for mode: int in Mode.values():
						var row := CoreRoll.deal(world, day, slot, level, mode)
						var hard := mode == Mode.SHARP or (mode == Mode.STANDARD and level >= 25)
						var three := hard or (mode == Mode.STANDARD and (level >= 10 or tier in ["uncommon", "rare"]))
						if row != CoreRoll.deal(world, day, slot, level, mode) or row.rarity != tier or row.starts.size() != 1 + int(three):
							return "Unstable puzzle or wrong number of breaks."
						for mark: int in (4 if hard else 3):
							if row.bands.count(mark) != 1:
								return "Missing or ambiguous band."
						var key := 0 if mode == Mode.OFF else _answer(row)
						if key < 0 or not CoreRoll.accepts(row, mode, key):
							return "Unsolvable core."
						for bad: int in [key + 1, key - 1, key + 100, -999]:
							if CoreRoll.accepts(row, mode, bad):
								return "Accepted a bad turn."
	for i: int in 4:
		if absi(counts[i] - [1920, 800, 384, 96][i]) > 100 or counts[i] == 0:
			return "Unexpected tiers %s." % [counts]
	return ""

func test_host() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var walkers: Node = farm.walkers_node
	walkers.farm = farm
	var at := CoreHalves.place(farm, 0, 3)
	if not at.is_finite() or farm.core_start(0, 3, 0).ok:
		return "No first site or started without a walker."
	walkers.stand(ME, ForageView._ground(at))
	for bad: Array in [[-1, 3, 0], [4, 3, 0], [0, 2, 0], [0, 4, 0], [0, 3, 4]]:
		if farm.core_start(bad[0], bad[1], bad[2]).ok:
			return "Bad start %s." % [bad]
	if farm.core_start(0, 3, 0, "absent").ok:
		return "Unknown player started."
	walkers.riding[ME] = "rover_1"
	if farm.core_start(0, 3, 0).ok:
		return "Started from a rover."
	walkers.riding.erase(ME)
	for seat: Dictionary in [walkers.driving, walkers.in_area]:
		if is_same(seat, walkers.driving):
			seat[ME] = true
		else:
			seat[ME] = {"area": "mine"}
		if farm.core_start(0, 3, 0).ok:
			return "Started while driving or indoors."
		seat.erase(ME)
	# Starting steps the rider off. Rolling again loses the turn.
	walkers._set_ride(ME, "trail")
	if ME not in walkers.rolling or ME not in walkers.roads:
		return "No rider at the core."
	var stepped: Dictionary = farm.core_start(0, 3, Mode.STANDARD)
	if not stepped.ok or ME in walkers.rolling or ME in walkers.roads:
		return "Did not step off to hold a core."
	if farm._core_turns.get(ME, {}).get("ticket") != stepped.ticket or not walkers.hands_busy(ME):
		return "Stepping off did not start a live turn."
	farm._core_turns[ME].from = 0
	var deal: Dictionary = CoreRoll.deal(farm.world_seed, 3, 0, stepped.level, stepped.mode)
	var right: int = _answer(deal)
	if not CoreRoll.accepts(deal, stepped.mode, right):
		return "The core must fit before rolling away."
	walkers.rolling[ME] = "trail"
	var rolled: Dictionary = farm.core_finish(stepped.ticket, right)
	if rolled.ok or rolled.reason != CoreRoll.LATER or ME in farm._core_turns or walkers.hands_busy(ME):
		return "Rolling away did not cancel the live core."
	if ME in farm._core_answers or not farm.core_halves.is_empty() or farm.skill_xp("earthworks", ME):
		return "Rolling away paid or recorded the core."
	walkers.rolling.erase(ME)
	farm._fish_bites[ME] = {}
	if farm.core_start(0, 3, 0).ok:
		return "Started with full hands."
	farm._fish_bites.clear()
	var first := farm.core_start(0, 3, 0, ME, -17)
	if not first.ok or not walkers.hands_busy(ME) or farm.pole_start("") != "Finish what you're doing first.":
		return "Hands were not reserved."
	var held: Dictionary = farm._core_turns[ME]
	var earliest: int = held.from
	held.until = Time.get_ticks_msec() + 500
	if first != farm.core_start(0, 3, 3, ME, -18) or held.from != earliest or held.until < Time.get_ticks_msec() + 175000:
		return "Reopening changed the ticket, difficulty or minimum time."
	farm.core_cancel(-17)
	var picks := _answer(CoreRoll.deal(384, 3, 0, first.level, first.mode))
	if farm.core_finish(first.ticket, picks).ok or ME not in farm._core_turns:
		return "Early finish or stale cancel."
	farm.core_cancel(-18)
	if walkers.hands_busy(ME):
		return "Page cancel kept hands busy."
	var fresh := farm.core_start(0, 3, 0)
	farm.core_cancel(first.ticket)
	if not fresh.ok or fresh.ticket == first.ticket or ME not in farm._core_turns:
		return "Old ticket canceled a new turn."
	farm._core_turns[ME].from = 0
	if farm.core_finish(first.ticket, picks).ok or farm.core_finish(fresh.ticket, 0).ok or ME not in farm._core_turns:
		return "Bad ticket or answer took a turn."
	farm._core_turns[ME].until = 0
	farm.prune_shapes()
	if walkers.hands_busy(ME):
		return "Timeout kept hands busy."
	for why: String in ["distance", "ride", "scene", "day", "ground"]:
		walkers.stand(ME, ForageView._ground(at))
		var turn := farm.core_start(0, 3, Mode.OFF)
		if not turn.ok or farm.core_finish(turn.ticket, picks).ok:
			return "Bad Off ticket."
		match why:
			"distance": walkers.stand(ME, ForageView._ground(at + Vector2.RIGHT * 8))
			"ride": walkers.riding[ME] = "rover_1"
			"scene": walkers.out.erase(ME)
			"day": GameClock.elapsed_days += 1
			"ground": farm.dug[Terrain.cell_at(at)] = 1
		if farm.core_finish(turn.ticket, 0).ok or walkers.hands_busy(ME) or farm.skill_xp("earthworks", ME):
			return "Finish ignored " + why
		if why == "day":
			GameClock.elapsed_days -= 1
	var spare := CoreHalves.place(farm, 0, 3)
	if not spare.is_finite() or spare == at:
		return "No spare."
	var cell := Terrain.cell_at(spare)
	farm.plantings[Vector3i(cell.x, 0, cell.y)] = {}
	var last := CoreHalves.place(farm, 0, 3)
	if last == spare:
		return "Covered a crop."
	if last.is_finite():
		farm.structures[Terrain.cell_at(last)] = {"kind": "shed", "rot": 0}
	return "Covered a building." if CoreHalves.place(farm, 0, 3).is_finite() else ""

func _new_session() -> Node:
	return Nests.Lossy.new()

func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := CoreHalves.place(farm, 0, 7)
	var start := [0, 7, Mode.SHARP, -14]
	for bad: Array in [[0, 7, 0, 0], [0, 7, 0, ME], [0, 7, 0, 1], [0, 7, false], [0.0, 7, 0]]:
		if FarmCommands.problem(&"core_start", bad) == "":
			return "Bad page or start argument."
	_walk(who, at + Vector2.RIGHT * 12)
	if _ask(guest, &"core_start", start).ok:
		return "Remote core."
	_walk(who, at)
	_walk(ME, at)
	guest.answer_timeout_ms = 150
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"core_start", start).ok or who not in farm._core_turns:
		return "Missing start reply did not leave the host holding the turn."
	var held: Dictionary = farm._core_turns[who]
	var turn: Dictionary = _ask(guest, &"core_start", start)
	if not turn.ok or turn.ticket != held.ticket:
		return "Retry failed to recover the same ticket."
	var watcher := _session()
	var sync := _watch(watcher)
	var seen: Array = []
	watcher.commands.walkers.pick_shown.connect(func(id: String, room: String, piece: String, phase: String, _mode: int) -> void:
		if room == "core":
			seen.append([id, piece, phase]))
	watcher.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm() and seen.has([who, KnockStones.pose_id(at), "turn"])):
		return "Late join missed the core."
	var row := CoreRoll.deal(384, 7, 0, turn.level, turn.mode)
	var args := [turn.ticket, _answer(row)]
	held.from = 0
	var host := farm.core_start(0, 7, Mode.OFF)
	if not host.ok or _ask(guest, &"core_cancel", [host.ticket]) != "" or _ask(guest, &"core_finish", [host.ticket, 0]).ok:
		return "A guest could claim another player's core."
	for picks: int in [0, -args[1], args[1] % 10, args[1] + 100, 99999]:
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(SessionScript.BURST)
		if _ask(guest, &"core_finish", [turn.ticket, picks]).ok or farm.skill_xp("earthworks", who):
			return "Bad slide paid."
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"core_finish", args).ok or who not in farm._core_turns:
		return "Lost command joined the core."
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"core_finish", args).ok or who in farm._core_turns:
		return "Lost finish did not pay."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("earthworks", who)
	if xp != DataManager.get_record(&"skills", "core_" + row.rarity, "xp_sources").xp:
		return "Wrong payout."
	farm.walkers_node.out.erase(who)
	if farm._core_answers[who].get("xp") != xp:
		return "The receipt did not carry the paid XP."
	var replay: Dictionary = _ask(guest, &"core_finish", args)
	if replay.get("got", {}).get("xp", {}).get("earthworks") != xp:
		return "The repeated answer did not say what was paid."
	replay.erase("got")
	if replay != farm._core_answers[who] or farm.skill_xp("earthworks", who) != xp:
		return "Lost receipt after leaving the scene."
	if not farm.core_finish(host.ticket, 0).ok or farm.skill_xp("earthworks", ME) != xp:
		return "Each player needs their own go."
	var prize := KnockStones.pose_id(at, MugCall.TIERS.find(row.rarity))
	if not _both(func() -> bool: return seen.has([who, prize, "cheer"]) and seen.has([ME, prize, "cheer"])):
		return "Not everyone saw both finds."
	for code: String in ["", "-1", "2a", "00", "4", "1.5", str(Forage.WIDTH * Forage.WIDTH * 10)]:
		if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "core", code, "cheer", 0])):
			return "Bad pose " + code
	if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "core", "0", "dig", 0])):
		return "Bad phase."
	var other := CoreHalves.place(farm, 1, 7)
	_walk(who, other)
	if not _ask(guest, &"core_start", [1, 7, 1, -15]).ok or _ask(guest, &"core_finish", args).ok:
		return "A fresh turn used the old ticket."
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or farm.walkers_node.hands_busy(who) or who in farm.walkers_node.gathering:
		return "Player left holding a core."
	var again := _session()
	again.profile._key = guest.profile._key
	var back := _watch(again)
	again.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return back.has_farm()) or again.commands.state.local_player_id != who:
		return "Could not rejoin."
	CoopSession.players.assign(_host_end.players)
	_walk(who, at)
	if again.commands.state.core_halves != farm.core_halves or _ask(again, &"core_start", start).ok:
		return "Rejoining lost today's cores."
	_walk(who, other)
	return "" if _ask(again, &"core_start", [1, 7, 3]).ok else "Could not resume the unfinished site."

func test_save() -> String:
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 1, 3]}}
	GameState.core_halves = book
	var data := GameState.farm_to_dict()
	GameState._core_turns[ME] = {"ticket": 33}
	GameState._core_answers[ME] = {"ticket": 30}
	if GameState.farm_from_dict(data) != "" or GameState.core_halves != book or GameState._core_turns or GameState._core_answers:
		return "Load lost a find or kept a live ticket."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys(), CoreHalves.COUNT):
		return "Too many guests."
	for bad: Variant in [null, [], "core", {"day": SurveyNails.LIMIT + 1, "done": {}}, {"day": -1, "done": {}}, {"day": 0.0, "done": {}},
			{"day": day, "done": {}, "extra": 1}, {"day": day, "done": []}, {"day": day, "done": {"nobody": [1]}},
			{"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}}, {"day": day, "done": {ME: [-1]}},
			{"day": day, "done": {ME: [4]}}, {"day": day, "done": {ME: [1, 1]}}, {"day": day, "done": {ME: [0, 1, 2, 3, 4]}}]:
		data.core_halves = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.core_halves = {"day": day + 1, "done": {ME: [2]}}
	if GameState.farm_from_dict(data) != "" or not GameState.core_halves.done.is_empty():
		return "Future cores carried back."
	data.erase("core_halves")
	if GameState.farm_from_dict(data) != "" or not GameState.core_halves.is_empty():
		return "Old save."
	GameState.core_halves = book
	GameState.guest_ids["key"] = "player_2"
	GameState.core_halves.done["player_2"] = [2]
	GameState._core_turns["player_2"] = {"ticket": 23}
	GameState._core_answers["player_2"] = {"ticket": 20}
	var signals: Array = []
	GameState.core_halves_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if signals.size() != 1 or "player_2" in GameState.core_halves.done or GameState._core_turns or GameState._core_answers:
		return "Forgotten player kept a core."
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	return "" if GameState.core_halves.is_empty() else "Cores carried to a new farm."

func _page(root: Window, slot: int) -> CoreHalvesUI:
	var day := GameClock.get_day_index()
	CoopWalkers.stand(ME, ForageView._ground(CoreHalves.place(GameState, slot, day)))
	var page := CoreHalvesUI.new()
	root.add_child(page)
	page.set_process(false)
	page.start(slot, day)
	for frame: int in 4:
		await root.get_tree().process_frame
	return page

func _view(root: Window) -> String:
	var view := CoreHalvesView.new()
	root.add_child(view)
	var at := CoreHalves.place(GameState, 0, 7)
	CoopWalkers.stand(ME, ForageView._ground(at))
	GameState.core_halves = {"day": 7, "done": {"player_2": [0]}}
	GameState.core_halves_changed.emit()
	var use := view.target()
	var split := view._pieces[0].mesh
	GameState.core_halves.done[ME] = [0, 1, 2, 3]
	GameState.core_halves_changed.emit()
	var joined := view.target().is_empty() and 0 not in view.left and view._pieces[0].mesh != split
	GameClock.elapsed_days += 1
	view._process(0.1)
	var fresh := view.day == 8 and view.left.size() >= 3
	view.free()
	GameState.core_halves = {}
	return "" if joined and fresh and use.has_all(["at", "verb", "action"]) and use.get("core") == 0 else "Wrong daily core or prompt."

func test_panel() -> String:
	var root := GameState.get_tree().root
	var old := [root.content_scale_size, root.content_scale_factor, GameSettings.text_size(), GameSettings.sound_volume(),
		MinigameSettings.mode(), GameSettings.reduced_effects(), GameClock.elapsed_days, GameClock.paused, FarmCommands.guest, FarmCommands.remote]
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	GameSettings.set_sound_volume(0)
	GameSettings.set_text_size(1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	await root.get_tree().process_frame
	var problem := _view(root)
	for mode: int in Mode.values():
		if problem != "":
			break
		MinigameSettings.set_mode(mode)
		GameSettings.set_reduced_effects(mode == Mode.SHARP)
		var day := 1
		while day < 500 and (CoreRoll.deal(384, day, mode, 1, mode).rarity != MugCall.TIERS[mode] or not CoreHalves.place(GameState, mode, day).is_finite()):
			day += 1
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		var page := await _page(root, mode)
		problem = await _buttons(page)
		page.close()
	if problem == "":
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
		problem = await _replies(root)
	FarmCommands.guest = old[8]
	FarmCommands.remote = old[9]
	CoopWalkers.out.assign(out)
	root.content_scale_size = old[0]
	GameSettings.set_text_size(old[2])
	root.content_scale_factor = old[1]
	GameSettings.set_sound_volume(old[3])
	MinigameSettings.set_mode(old[4])
	GameSettings.set_reduced_effects(old[5])
	GameClock.elapsed_days = old[6]
	GameClock.paused = old[7]
	return problem

func _buttons(page: CoreHalvesUI) -> String:
	var input := preload("res://tests/test_mug_trays.gd").new()
	if not page._ticket or not page.get_rect().encloses(page._panel.get_global_rect()):
		return "Missing or oversized page. " + page._hint.text
	var first := page._join if page._mode == Mode.OFF else page._up
	if not first.has_focus():
		return "Unsafe focus."
	var held := InputEventJoypadMotion.new()
	held.axis = JOY_AXIS_LEFT_X
	held.axis_value = 1
	page.get_viewport().push_input(held, true)
	input._press(first, "key")
	if page._turns or page._slide or not first.has_focus():
		return "Opening input acted."
	held.axis_value = 0
	page.get_viewport().push_input(held, true)
	page._process(4)
	if page._mode == Mode.OFF:
		input._press(page._join, "pad")
		page._process(0.6)
		return "" if page._won and not page._picks else "Off needed a puzzle."
	GameState._core_turns[ME].from = 0
	for cut: int in page._row.starts.size():
		if not page._up.has_focus() or not page._join.disabled:
			return "Wrong first action at a break."
		var words := page._hint.text
		input._press(page._up, "pad")
		if words == page._hint.text or (page._rolling == 0) != GameSettings.reduced_effects():
			return "No feedback or ignored reduced effects."
		input._press(page._down, "mouse")
		if page._turns != 0:
			return "Mouse did not undo the pad."
		page._up.grab_focus()
		GameState.core_halves_changed.emit()
		if not page._up.has_focus():
			return "Refresh stole focus."
		for step: int in page._row.starts[cut]:
			input._press(page._up, "key")
		if page._join.disabled:
			return "Bands matched but could not slide."
		input._press(page._join, "mouse")
		page._process(0.6)
		await page.get_tree().process_frame
	if page._picks != _answer(page._row) or page._pending or not page._back.has_focus() or page._sound.playing or "Earthworks XP" not in page._hint.text:
		return "Wrong finish. " + page._hint.text
	return ""

func _replies(root: Window) -> String:
	var input := preload("res://tests/test_mug_trays.gd").new()
	var host := {"hold": true, "finish": false, "sent": [], "replies": [null, {"ok": false, "reason": "Wait a moment."}, null]}
	FarmCommands.guest = true
	GameState.core_halves = {}
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args.duplicate()])
		if action == &"core_start":
			while host.hold:
				await root.get_tree().process_frame
			return {"ok": true, "ticket": 77, "mode": Mode.OFF if host.finish else Mode.RELAXED, "level": 1}
		if action == &"core_finish" and host.finish:
			while host.finish:
				await root.get_tree().process_frame
			return {"ok": true, "ticket": 77}
		return host.replies.pop_front() if action == &"core_finish" else ""
	for how: String in ["esc", "pad", "close", "load", "finish"]:
		host.finish = how == "finish"
		host.hold = not host.finish
		var blocked := RoverController.input_blocked
		var page := await _page(root, 0)
		page._process(0.1)
		var cancel := [&"core_cancel", [77 if host.finish else page._page_id]]
		if host.finish:
			input._press(page._join, "key")
			page._process(0.6)
		if not page._waiting:
			host.hold = false
			host.finish = false
			page.close()
			return "Missing pending reply."
		match how:
			"esc", "finish":
				var key := InputEventKey.new()
				key.keycode = KEY_ESCAPE
				input._key(root, key)
			"pad":
				var pad := InputEventJoypadButton.new()
				pad.button_index = JOY_BUTTON_B
				input._key(root, pad)
			"close": input._press(page._back, "mouse")
			"load": GameState.farm_loaded.emit()
		host.hold = false
		host.finish = false
		if not page._closed or cancel not in host.sent or RoverController.input_blocked != blocked:
			page.close()
			return "A pending page did not close on " + how
		await root.get_tree().process_frame
	var live := await _page(root, 0)
	live._process(3)
	for step: int in live._row.starts[0]:
		input._press(live._up, "key")
	input._press(live._join, "mouse")
	live._process(0.6)
	var sent := [&"core_finish", [77, _answer(live._row)]]
	var lost := live._lost and live._join.text == "Ask again"
	input._press(live._join, "key")
	var refused := not live._lost and live._join.text == "Try again" and live._hint.text == "Wait a moment."
	input._press(live._join, "key")
	GameState.core_halves = {"day": GameClock.get_day_index(), "done": {ME: [0]}}
	live._process(0.1)
	var joined: bool = live._won and host.sent.count(sent) == 3
	live.close()
	if "XP" in live._hint.text:
		return "A recovered join guessed the XP: " + live._hint.text
	GameState.core_halves = {}
	host.replies = [{"ok": true, "ticket": 77, "xp": 13, "got": {"xp": {"earthworks": 13}}}]
	var paid := await _page(root, 0)
	paid._process(3)
	for step: int in paid._row.starts[0]:
		input._press(paid._up, "key")
	input._press(paid._join, "mouse")
	paid._process(0.6)
	paid.close()
	if "13 Earthworks XP" not in paid._hint.text:
		return "The host's amount was not shown: " + paid._hint.text
	return "" if lost and refused and joined else "Lost reply, refusal or sync changed the work."
