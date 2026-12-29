extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Eggs := preload("res://tests/test_egg_runs.gd")
const Mode := MinigameSettings.Mode

func test_00_placement() -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	var old := Eggs.new()
	var routes := old._routes()
	var roads := BigScatter.lane_cells(1.0)
	roads.merge(BigScatter.branch_cells(1.0))
	var window := false
	for world: int in range(39) + [384]:
		GameState.world_seed = world
		var marks: Array = []
		var scatter := hash(old._scatter(world))
		for day: int in 20:
			var before := hash(old._layout(world, day))
			var nests := range(3).map(func(i: int) -> Vector2: return EggRuns.place(GameState, i, day))
			var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
			var live: Array[Vector2] = []
			for slot: int in [3, 1, 2, 0]:
				var at := DewTrays.place(GameState, slot, day)
				if not at.is_finite():
					continue
				var cell := Terrain.cell_at(at)
				if cell in roads or old._traffic(at, routes, 0.9):
					return "Traffic at %s." % at
				if cell not in SurveyNails.paths(GameState) or not OldShapes.open(GameState, at) \
						or BiomeData.on_road(at) or DrawnPaths.on_drawn_path(at, 0.95) or Terrain.water_depth_m(at, true) > 0:
					return "Bad ground at %s." % at
				if live.any(func(p: Vector2) -> bool: return p.distance_to(at) < 10):
					return "Two trays together."
				for p: Vector2 in MugTrays._sites(world, day) + SurveyNails.spots(GameState, day):
					if p.distance_to(at) < 4:
						return "A tray covers a find."
				for row: Array in MugTrays.POINTS + EggRuns.POINTS:
					if row.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4):
						return "Too close to another stand."
				if Forage._candidate(KnockStones.grid_id(at), 0, false) != at:
					return "Wrong pose cell."
				if at in DewTrays.WINDOWS:
					window = true
				live.append(at)
			if live.size() < 3 or live.size() > 5:
				return "Seed %d day %d has %d trays." % [world, day, live.size()]
			if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls] or before != hash(old._layout(world, day)):
				return "A tray moved an old layout or cache."
			for slot: int in EggRuns.COUNT:
				if nests[slot] != EggRuns.place(GameState, slot, day):
					return "A nest moved."
			marks.append(before)
		marks.append(hash(old._scatter(world)))
		if marks.back() != scatter or hash(marks) != Eggs.BEFORE[mini(world, 39)]:
			return "Changed the original scatter or daily layouts on seed %d." % world
	return "" if window else "No window tray in the placement sweep."

# A route independent of the replay code. Sweep each drop column from the
# middle, crossing the divider once, then return to the mouth of the bottle.
func _route(row: Dictionary) -> String:
	var gap := 2
	for y: int in [0, 4]:
		if Vector2i(4, 2) in row.pins and Vector2i(4, y) not in row.pins:
			gap = y
	var moves := ""
	for x: int in [0, 2, 6, 8]:
		if x == 6:
			moves += "uurrrrdd" if gap == 0 else ("ddrrrruu" if gap == 4 else "rrrr")
		elif x > 0:
			moves += "rr"
		for p: Vector2i in row.drops:
			if p.x == x:
				moves += ("u" if p.y < 2 else "d").repeat(absi(p.y - 2)) + ("d" if p.y < 2 else "u").repeat(absi(p.y - 2))
	return moves

func test_deal() -> String:
	var counts := [0, 0, 0, 0]
	for world: int in range(39) + [384]:
		for day: int in 20:
			for slot: int in DewTrays.COUNT:
				var tier := DewTilt.rarity(world, day, slot)
				counts[MugCall.TIERS.find(tier)] += 1
				for level: int in [1, 10]:
					for mode: int in 4:
						var row := DewTilt.deal(world, day, slot, level, mode)
						var moves := "" if mode == Mode.OFF else _route(row)
						if not DewTilt.accepts(row, mode, moves) or DewTilt.accepts(row, mode, moves + "l"):
							return "Bad route %s on %s." % [moves, row]
						if row.tier != tier or row != DewTilt.deal(world, day, slot, level, mode):
							return "Replaying changed a deal."
						if (level == 10) != row.pins.any(func(p: Vector2i) -> bool: return p.x == 4):
							return "Wrong divider."
						if tier in ["rare", "legendary"]:
							var below: bool = row.mineral.y > 2
							row.at = row.mineral + (Vector2i.UP if below else Vector2i.DOWN)
							if not DewTilt.step(row, "D" if below else "U").is_empty() or row.mineral in DewTilt.step(row, "d" if below else "u").drops:
								return "Minerals need a gentle nudge."
	var first := DewTilt.deal(384, 3, 0, 1, Mode.STANDARD)
	if DewTilt.step(first, "R").at != DewTilt.SPOUT or DewTilt.step(first, "r").at != Vector2i(1, 2):
		return "Tilts and nudges need different stops."
	for i: int in 4:
		if absf(counts[i] - 32 * Fishing.rarity_weight(MugCall.TIERS[i])) > 90:
			return "Unexpected odds %s." % [counts]
	return ""

func test_host() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var w: Node = farm.walkers_node
	w.farm = farm
	var at := DewTrays.place(farm, 0, 3)
	w.stand(ME, ForageView._ground(at + Vector2.RIGHT * 3.51))
	if farm.dew_start(0, 3, 0).ok:
		return "Too far."
	w.stand(ME, ForageView._ground(at))
	w.riding[ME] = "rover_1"
	if farm.dew_start(0, 3, 0).ok:
		return "Reached from the seat."
	w.riding.clear()
	farm._fish_bites[ME] = {}
	if farm.dew_start(0, 3, 0).ok:
		return "Hands were busy."
	farm._fish_bites.clear()
	if farm.dew_start(0, 3, 0, "stranger").ok or farm.dew_start(-1, 3, 0).ok or farm.dew_start(4, 3, 0).ok \
			or farm.dew_start(0, 2, 0).ok or farm.dew_start(0, 4, 0).ok or farm.dew_start(0, 3, 4).ok:
		return "Invalid start."
	var a := farm.dew_start(0, 3, 0, ME, -7)
	if not a.ok or not w.hands_busy(ME) or farm.mine_start("", "", 0).ok:
		return "Missing reservation."
	farm._dew_turns[ME].until = Time.get_ticks_msec() + 1000
	if farm.dew_start(0, 3, 3, ME, -8) != a or farm._dew_turns[ME].until < Time.get_ticks_msec() + 175000:
		return "Lost the original mode or deadline."
	farm.dew_cancel(-7)
	var moves := _route(DewTilt.deal(384, 3, 0, a.level, a.mode))
	if ME not in farm._dew_turns or farm.dew_finish(a.ticket, moves).ok:
		return "Old page canceled or early answer paid."
	farm.dew_cancel(-8)
	var b := farm.dew_start(0, 3, 0)
	farm.dew_cancel(a.ticket)
	if not b.ok or b.ticket == a.ticket or farm.dew_finish(a.ticket, moves).ok or ME not in farm._dew_turns:
		return "Stale ticket."
	farm._dew_turns[ME].from = 0
	for wrong: String in ["", "l", "!", "u".repeat(65), moves.left(-1), moves + "u"]:
		if farm.dew_finish(b.ticket, wrong).ok or not w.hands_busy(ME) or farm.skill_xp("scavenging", ME):
			return "Bad answer paid or lost the tray."
	farm._dew_turns[ME].until = -1
	farm.prune_shapes()
	if w.hands_busy(ME) or farm.dew_finish(b.ticket, moves).ok:
		return "Expired turn."
	var c := farm.dew_start(0, 3, 3)
	var cell := Terrain.cell_at(at)
	farm.dug[cell] = 1
	if farm.dew_finish(c.ticket, "").ok or farm.holding_turn(ME):
		return "Paid after digging."
	var spare := DewTrays.place(farm, 0, 3)
	if not spare.is_finite() or spare == at:
		return "No spare."
	var other := Terrain.cell_at(spare)
	farm.plantings[Vector3i(other.x, 0, other.y)] = {}
	var last := DewTrays.place(farm, 0, 3)
	if last == spare:
		return "Covered a crop."
	if last.is_finite():
		farm.structures[Terrain.cell_at(last)] = {"kind": "shed", "rot": 0}
	if DewTrays.place(farm, 0, 3).is_finite():
		return "Covered a building."
	w.stand(ME, ForageView._ground(DewTrays.place(farm, 1, 3)))
	var d := farm.dew_start(1, 3, 3)
	if not d.ok or farm.dew_finish(d.ticket, "r").ok:
		return "Off accepted moves."
	GameClock.elapsed_days += 1
	return "Paid yesterday." if farm.dew_finish(d.ticket, "").ok or w.hands_busy(ME) else ""

func _new_session() -> Node:
	return Eggs.Lossy.new()

func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := DewTrays.place(farm, 0, 7)
	var start := [0, 7, Mode.SHARP, -21]
	for bad: Array in [[0, 7, 0, 1], [0, 7, 0, ME], [0, 7.0, 0], [0, 7]]:
		if guest.commands.problem(&"dew_start", bad) == "":
			return "Bad page or player."
	if guest.commands.problem(&"dew_finish", [1, 0]) == "" or guest.commands.problem(&"dew_cancel", ["-1"]) == "":
		return "Bad wire type."
	_walk(who, at)
	var w: Node = farm.walkers_node
	w.out.erase(who)
	if _ask(guest, &"dew_start", start).ok:
		return "Started after leaving the scene."
	_walk(who, at)
	_walk(ME, at)
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"dew_start", start).ok or who not in farm._dew_turns:
		return "Start reply did not drop."
	var held: Dictionary = farm._dew_turns[who]
	var a: Dictionary = _ask(guest, &"dew_start", start)
	if not a.ok or a.ticket != held.ticket or w.gathering[who].find.at != at:
		return "Lost ticket or pose."
	var watcher := _session()
	var sync := _watch(watcher)
	var seen: Array = []
	watcher.commands.walkers.pick_shown.connect(func(id: String, room: String, piece: String, phase: String, mode: int) -> void:
		if room == "dew":
			seen.append([id, phase, piece, mode]))
	watcher.join(LOCAL, _host_end.port())
	var site := str(KnockStones.grid_id(at))
	if not _both(func() -> bool: return sync.has_farm() and seen.has([who, "tilt", site, Mode.SHARP])):
		return "Late join missed the tray."
	var watching: Node = watcher.commands.walkers
	if who in watching.out:
		return "The first walk arrived before the tilt test."
	watching.tick(Time.get_ticks_msec())
	if who not in watching.gathering:
		return "Lost the tilt while waiting for the first walk."
	watcher.walkers_told.emit(w.out.duplicate(true))
	watching.tick(Time.get_ticks_msec())
	var pose: Dictionary = watching.gathering.get(who, {})
	if who not in watching.out or pose.get("phase") != "tilt" or pose.find.at != at or pose.mode != Mode.SHARP:
		return "The first walk lost the tilt."
	watcher.walkers_told.emit({})
	watching.tick(Time.get_ticks_msec())
	if who in watching.gathering:
		return "Kept tilting after leaving the farm."
	for bad: String in ["-1", "01", "1.5", "x", str(Forage.WIDTH * Forage.WIDTH)]:
		if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "dew", bad, "tilt", 0])):
			return "Invalid pose cell."
	held.from = 0
	var args := [a.ticket, _route(DewTilt.deal(384, 7, 0, a.level, a.mode))]
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	if farm.dew_finish(a.ticket, args[1], ME).ok or _ask(guest, &"dew_finish", [a.ticket, "x"]).ok:
		return "Took another player's ticket or a bad route."
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"dew_finish", args).ok or who not in farm._dew_turns or farm.skill_xp("scavenging", who):
		return "Lost request paid."
	var host := farm.dew_start(0, 7, Mode.OFF)
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"dew_finish", args).ok or who in farm._dew_turns:
		return "Lost reply kept a live ticket."
	var xp := farm.skill_xp("scavenging", who)
	guest.answer_timeout_ms = 3000
	w.out.erase(who)
	var receipt: Dictionary = _ask(guest, &"dew_finish", args)
	if xp <= 0 or not receipt.ok or receipt.xp != xp or farm.skill_xp("scavenging", who) != xp:
		return "Repeat lost the receipt or paid twice."
	if not host.ok or not farm.dew_finish(host.ticket, "").ok or farm.skill_xp("scavenging", ME) != xp:
		return "The host lost a turn."
	if not _both(func() -> bool: return seen.count([who, "cheer", site, 0]) == 1 and seen.has([ME, "cheer", site, 0])):
		return "Wrong cheers."
	_walk(who, at)
	if farm.dew_start(0, 7, 0, who).ok:
		return "Twice in one day."
	_walk(who, DewTrays.place(farm, 1, 7))
	var b := farm.dew_start(1, 7, Mode.OFF, who)
	if not b.ok or farm.dew_finish(a.ticket, args[1], who).ok:
		return "Stale receipt."
	w.out.erase(who)
	if _ask(guest, &"dew_finish", [b.ticket, ""]).ok:
		return "Finished after leaving the scene."
	_walk(who, DewTrays.place(farm, 1, 7))
	if not _ask(guest, &"dew_start", [1, 7, 0, -22]).ok:
		return "No new ticket after returning."
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or w.hands_busy(who):
		return "Left holding the tray."
	var again := _session()
	again.profile._key = guest.profile._key
	var back := _watch(again)
	again.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return back.has_farm()) or again.commands.state.local_player_id != who:
		return "Could not rejoin."
	CoopSession.players.assign(_host_end.players)
	_walk(who, at)
	if again.commands.state.dew_trays != farm.dew_trays or again.commands.state.skill_xp("scavenging", who) != xp or _ask(again, &"dew_start", start).ok:
		return "Rejoining changed a receipt."
	return ""

func test_save() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 3]}}
	GameState.dew_trays = book
	var data := GameState.farm_to_dict()
	GameState._dew_answers[ME] = {"ticket": 3}
	if GameState.farm_from_dict(data) != "" or GameState.dew_trays != book or GameState._dew_answers or GameState._dew_turns:
		return "Lost bottles or kept a live receipt."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys(), DewTrays.COUNT):
		return "Too many players."
	for bad: Variant in [null, [], 0, {"day": SurveyNails.LIMIT + 1, "done": {}}, {"day": -1, "done": {}}, {"day": 0.0, "done": {}},
			{"day": day, "done": {}, "extra": 1}, {"day": day, "done": []}, {"day": day, "done": {"stranger": [1]}},
			{"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}}, {"day": day, "done": {ME: [-1]}},
			{"day": day, "done": {ME: [4]}}, {"day": day, "done": {ME: [1, 1]}}, {"day": day, "done": {ME: [0, 1, 2, 3, 4]}}]:
		data.dew_trays = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.dew_trays = {"day": day + 1, "done": {ME: [2]}}
	if GameState.farm_from_dict(data) != "" or not GameState.dew_trays.done.is_empty():
		return "Tomorrow counted today."
	data.erase("dew_trays")
	if GameState.farm_from_dict(data) != "" or not GameState.dew_trays.is_empty():
		return "Old save."
	GameState.dew_trays = book
	GameState.guest_ids["key"] = "player_2"
	GameState.dew_trays.done["player_2"] = [1]
	var signals: Array = []
	GameState.dew_trays_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if signals.size() != 1 or "player_2" in GameState.dew_trays.done:
		return "Forgotten friend kept a tray."
	GameState.new_farm()
	return "" if GameState.dew_trays.is_empty() else "Bottles carried across farms."

func test_page() -> String:
	if MinigameSettings.path != "user://test_run_minigames.cfg":
		return "The page needs the runner's minigame settings file."
	var root := GameState.get_tree().root
	var old := [root.content_scale_size, root.content_scale_factor, GameSettings.text_size(), GameSettings.reduced_effects(),
		GameSettings.sound_volume(), MinigameSettings.mode(), GameClock.paused, GameClock.elapsed_days, RoverController.input_blocked]
	var out := CoopWalkers.out.duplicate(true)
	var remote := FarmCommands.remote
	var guest := FarmCommands.guest
	GameState.new_farm()
	GameState.set_world_seed(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	GameSettings.set_sound_volume(0)
	GameSettings.set_text_size(1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	await root.get_tree().process_frame
	FarmBorders.open_ground(384)
	FarmCommands.guest = false
	var view := DewTraysView.new()
	root.add_child(view)
	var problem := ""
	for mode: int in 4:
		MinigameSettings.set_mode(mode)
		GameSettings.set_reduced_effects(mode == Mode.RELAXED)
		CoopWalkers.stand(ME, ForageView._ground(DewTrays.place(GameState, mode, 7)))
		var verb := view.target()
		if not verb.has_all(["at", "verb", "action"]) or verb.get("dew") != mode:
			problem = "Missing tray prompt."
			break
		var page := DewTraysUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(mode, 7)
		for frame: int in 4:
			await root.get_tree().process_frame
		problem = await _play_page(page, mode)
		page.close()
		if problem != "" or RoverController.input_blocked != old[8] or mode in view.left:
			problem += " Check modal input and pickup state."
			break
	view.free()
	if problem == "":
		problem = await _replies(root)
	FarmCommands.guest = guest
	FarmCommands.remote = remote
	CoopWalkers.out.assign(out)
	root.content_scale_size = old[0]
	root.content_scale_factor = old[1]
	GameSettings.set_text_size(old[2])
	GameSettings.set_reduced_effects(old[3])
	GameSettings.set_sound_volume(old[4])
	MinigameSettings.set_mode(old[5])
	GameClock.paused = old[6]
	GameClock.elapsed_days = old[7]
	return problem

func _play_page(page: DewTraysUI, mode: int) -> String:
	var input := preload("res://tests/test_mug_trays.gd").new()
	var first := page._back if mode == Mode.OFF else page._act
	if not page._ticket or not first.has_focus() or not page.get_rect().encloses(page._panel.get_global_rect()):
		return "No ticket, first focus or room."
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = -1
	page._input(stick)
	page._process(0.1)
	page._input(stick)
	GameState.dew_trays_changed.emit()
	if not page._moves.is_empty() or not first.has_focus():
		return "Held stick acted or refresh stole focus."
	if mode == Mode.OFF:
		var down := InputEventKey.new()
		down.keycode = KEY_DOWN
		input._key(page.get_tree().root, down)
		if not page._act.has_focus() or page._full:
			return "Off must move from Close to Fill bottle before accepting."
	else:
		GameState._dew_turns[ME].from = 0
		if not page._gentle:
			input._press(page._act, "pad")
		if not page._gentle:
			return "Could not switch to nudges."
		var route := _route(page._row)
		for move: String in route:
			var i := "ludr".find(move)
			if mode == Mode.STANDARD:
				input._press(page._arrows.get_child(i), "mouse")
			elif mode == Mode.RELAXED:
				var key := InputEventKey.new()
				key.keycode = [KEY_LEFT, KEY_UP, KEY_DOWN, KEY_RIGHT][i]
				input._key(page.get_tree().root, key)
			else:
				stick.axis = JOY_AXIS_LEFT_X if i in [0, 3] else JOY_AXIS_LEFT_Y
				stick.axis_value = 0
				page._input(stick)
				stick.axis_value = -1 if i < 2 else 1
				page._input(stick)
			if mode == Mode.RELAXED and page._slide != 0:
				return "Reduced effects still moved."
		if not DewTilt.poured(page._row) or page._act.text != "Pour":
			return "Missed the bottle on mode %d." % mode
		await page.get_tree().process_frame
	input._press(page._act, "key")
	return "" if page._full and page._back.has_focus() and "XP" in page._hint.text else "Missing receipt."

func _replies(root: Window) -> String:
	var input := preload("res://tests/test_mug_trays.gd").new()
	var host := {"hold": true, "finish": false, "sent": [], "lost": true}
	var replies := [null, {"ok": false, "reason": "Wait."}, {"ok": true, "ticket": 77, "xp": 5}]
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args.duplicate()])
		if action == &"dew_start":
			while host.hold:
				await root.get_tree().process_frame
			return null if host.lost else {"ok": true, "ticket": 77, "mode": host.mode, "level": 10}
		while action == &"dew_finish" and host.finish:
			await root.get_tree().process_frame
		return replies.pop_front() if action == &"dew_finish" else ""
	for how: String in ["esc", "pad", "close", "load", "lost", "sync", "pending", "off"]:
		host.mode = Mode.OFF if how == "off" else Mode.RELAXED
		host.hold = how not in ["lost", "sync", "pending", "off"]
		host.finish = how == "pending"
		GameState.dew_trays = {}
		CoopWalkers.stand(ME, ForageView._ground(DewTrays.place(GameState, 0, 7)))
		var page := DewTraysUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, 7)
		for frame: int in 3:
			await root.get_tree().process_frame
		page._process(0.1)
		if host.hold:
			var cancel := [&"dew_cancel", [page._page_id]]
			if how == "load":
				GameState.farm_loaded.emit()
			elif how == "close":
				input._press(page._back, "mouse")
			elif how == "pad":
				var pad := InputEventJoypadButton.new()
				pad.button_index = JOY_BUTTON_B
				input._key(root, pad)
			else:
				var esc := InputEventKey.new()
				esc.keycode = KEY_ESCAPE
				input._key(root, esc)
			host.hold = false
			if not page._closed or cancel not in host.sent:
				page.close()
				return "Pending start kept the page."
			await root.get_tree().process_frame
			continue
		if how == "off":
			input._press(page._back, "pad")
			if not page._closed or host.sent.back() != [&"dew_cancel", [77]]:
				page.close()
				return "Accepting Off without moving should close the tray."
			continue
		if how == "lost":
			if not page._lost or not page._act.has_focus():
				page.close()
				return "Lost start."
			host.lost = false
			input._press(page._act, "key")
		else:
			replies.append(null)
		for move: String in _route(page._row):
			page._tilt("ludr".find(move))
		var sent := [&"dew_finish", [77, page._moves]]
		input._press(page._act, "key")
		if host.finish:
			input._press(page._back, "mouse")
			host.finish = false
			if not page._closed or [&"dew_cancel", [77]] not in host.sent:
				page.close()
				return "Pending pour kept the ticket."
			await root.get_tree().process_frame
			continue
		if not page._lost or not page._pending:
			page.close()
			return "Lost finish gave up."
		if how == "sync":
			GameState.dew_trays = {"day": 7, "done": {ME: [0]}}
			page._process(0.1)
		else:
			input._press(page._act, "key")
			if page._lost or page._hint.text != "Wait.":
				page.close()
				return "Refusal looked like a lost reply."
			input._press(page._act, "key")
			if host.sent.count(sent) != 3:
				page.close()
				return "Changed moves on retry."
		page.close()
		if not page._full or page._pending:
			return "Missed a paid turn."
	return ""

# Keep the poses used to write the batches. Headless MultiMesh reads return identity.
var _drawn: Dictionary[Vector2i, Array] = {}
var _vertices: Dictionary[Mesh, PackedVector3Array] = {}

func _points(mesh: Mesh) -> PackedVector3Array:
	if mesh not in _vertices:
		var points := PackedVector3Array()
		for i: int in mesh.get_surface_count():
			points.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		_vertices[mesh] = points
	return _vertices[mesh]

func _radius(mesh: Mesh) -> float:
	var radius := 0.0
	for v: Vector3 in _points(mesh):
		radius = maxf(radius, Vector2(v.x, v.z).length())
	return radius

func _piece(mesh: Mesh, pose: Transform3D, column := false, poppy := false, reserve := 0.0) -> void:
	var box := pose * mesh.get_aabb()
	var low := Vector2(box.position.x, box.position.z)
	var high := Vector2(box.end.x, box.end.z)
	var center := Vector2(pose.origin.x, pose.origin.z)
	var bounds := Rect2(low, high - low).merge(Rect2(center, Vector2.ZERO).grow(reserve)).grow(1.1)
	if column:
		bounds = bounds.grow_individual(4, 4, 0, 0)
	var row := {"mesh": mesh, "pose": pose, "bounds": bounds, "column": column, "poppy": poppy, "reserve": reserve}
	var start := Vector2i((bounds.position / 4).floor())
	var stop := Vector2i((bounds.end / 4).floor())
	for x: int in range(start.x, stop.x + 1):
		for z: int in range(start.y, stop.y + 1):
			_drawn.get_or_add(Vector2i(x, z), []).append(row)

func _dressing(world: int) -> String:
	_drawn.clear()
	var small := SurfaceScatter.new()
	small.build(world)
	var props := SurfaceScatter.props(world)
	for i: int in props.size():
		if i not in small._hidden:
			_piece(small._mesh_of(props[i].kind), small._transforms[i])
	for body: StaticBody3D in small.big._bodies:
		if body.visible:
			for child: Node in body.get_children():
				if child is MeshInstance3D:
					_piece(child.mesh, body.transform * child.transform, true)
	small.free()
	var hills := HillDressing.new()
	var radii: Dictionary[Mesh, float] = {}
	for plant: HillDressing.Placed in HillDressing.plants(world):
		var path: String = HillDressing.LOOSE_SHRUB_MODEL if plant.is_loose() else HillDressing.PLANT_MODELS[plant.plant]
		var mesh := hills._mesh_of(path)
		if mesh not in radii:
			radii[mesh] = _radius(mesh)
		var pose := plant.place()
		var radius := radii[mesh] * pose.basis.x.length()
		if absf(radius - DewTrays.Clearance._plant_radius(plant)) > 0.001:
			hills.free()
			return "Wrong plant radius for %s." % path
		_piece(mesh, pose, false, plant.plant == HillDressing.Plant.POPPY, radius)
	hills.free()
	var fill := MapFillNear.new()
	fill.build(world)
	for group: int in fill._members.size():
		for i: int in fill._members[group]:
			if i not in fill._patch_data:
				_piece(fill._batches[group].mesh, fill._poses[i], false, false, fill.pieces[i].radius)
	fill.free()
	var outer := OuterFill.new()
	outer.build(world)
	for group: Dictionary in outer._groups.values():
		for index: int in group.ids:
			if index not in outer._hidden:
				var pose: Transform3D = outer.pieces[index].pose
				_piece(group.mesh, pose.translated(group.origin))
	outer.free()
	var borders := FarmBorders.new()
	borders.build(world)
	for i: int in borders.stones.size():
		var batch := borders._stones_drawn if i < borders._large else borders._pebbles_drawn
		_piece(batch.mesh, borders.stones[i].pose, false, false, borders.stones[i].size.x * 1.2)
	borders.free()
	return ""

# Project the whole column, including the space between its vertices.
func _covers(box: AABB, at: Vector2, y: float, gap: float) -> bool:
	var ends := PackedVector2Array()
	for x: float in [box.position.x, box.end.x]:
		for z: float in [box.position.z, box.end.z]:
			ends.append(Vector2(x, z))
			ends.append(Vector2(x, z) - Vector2.ONE * maxf(0, box.end.y - y))
	var hull := Geometry2D.convex_hull(ends)
	for i: int in range(1, hull.size()):
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, hull[i - 1], hull[i])) < gap:
			return true
	return Geometry2D.is_point_in_polygon(at, hull)

# The shared ground reserves seasonal scatter even when it isn't drawn today.
func _reserved(ground: FarmBorders.Taken, at: Vector2, gap: float) -> bool:
	var bucket := Vector2i((at / 8).floor())
	for point: Vector3 in ground.occupied.get(bucket, []):
		if at.distance_to(Vector2(point.x, point.y)) < gap + point.z:
			return true
	for i: int in ground.near.get(bucket, []):
		var piece := ground.pieces[i]
		if at.distance_to(piece.at) < gap + piece.radius:
			return true
	return false

func _touches(at: Vector2, gap: float, day: int, reservations := false) -> bool:
	var y := Terrain.height(at, {}, true)
	for row: Dictionary in _drawn.get(Vector2i((at / 4).floor()), []):
		if not row.bounds.has_point(at) or (row.poppy and EnvScatter.season_for_day(day) == &"winter"):
			continue
		var mesh: Mesh = row.mesh
		var pose: Transform3D = row.pose
		if row.column:
			if _covers(pose * mesh.get_aabb(), at, y, gap):
				return true
			continue
		if reservations and row.reserve > 0 and at.distance_to(Vector2(pose.origin.x, pose.origin.z)) < gap + row.reserve:
			return true
		for v: Vector3 in _points(mesh):
			var p := pose * v
			if Vector2(p.x, p.z).distance_to(at) < gap:
				return true
	return false

func _rim(stone: bool) -> float:
	var kit := RoundKit.new()
	if stone:
		KnockStonesView.body(kit, 0, -1)
	else:
		DewTraysView._tray(kit, false, false)
	return _radius(kit.mesh())

func test_clearance() -> String:
	GameState.new_farm()
	var tray := _rim(false)
	var ring := _rim(true)
	# The hexagonal tube's outer vertices sit half a turn step off the radius.
	if absf(tray - 0.743) > 0.002 or not is_equal_approx(ring, 0.72 + 0.08 * cos(PI / 6)):
		return "Missing rim."
	# Seed 357 captures by day, game and slot. Keep the original deal.
	var reported := {
		[11, false, 2]: Vector2(-37, -73), # Poppies
		[11, true, 1]: Vector2(39, -7), # Column
		[18, false, 0]: Vector2(23, 27), # Window by the radio
	}
	for world: int in range(19) + [357, 384]:
		GameState.world_seed = world
		var problem := _dressing(world)
		if problem != "":
			return problem
		var ground := FarmBorders.open_ground(world)
		for day: int in range(1, 31):
			var stands: Array[Vector2] = []
			var radios := SayAgainChet.spots(world, day)
			for stone: bool in [false, true]:
				var sites := KnockStones.spots(world, day) if stone else DewTrays.spots(world, day)
				var count := KnockStones.COUNT if stone else DewTrays.COUNT
				var gap := (0.8 if stone else 0.743) + 0.3
				var place := KnockStones.place if stone else DewTrays.place
				for slot: int in count:
					var at: Vector2 = place.call(GameState, slot, day)
					if at != place.call(GameState, slot, day) or (at.is_finite() and at in stands):
						return "Moved or doubled on %d day %d at %s." % [world, day, at]
					var key := [day, stone, slot]
					if world == 357 and key in reported:
						if slot >= sites.size() or sites[slot] != reported[key] or not at.is_finite() or _touches(at, gap, day):
							return "Check the reported spot %s on day %d, now %s." % [reported[key], day, at]
						reported.erase(key)
					stands.append(at)
					var first := Vector2.INF
					var clear := Vector2.INF
					for i: int in range(slot, sites.size(), count):
						var p := sites[i]
						if not OldShapes.open(GameState, p):
							continue
						if not first.is_finite():
							first = p
						if not _reserved(ground, p, gap) and not _touches(p, gap, day, true):
							clear = p
							break
					if first.is_finite() and first == clear and at != first:
						return "Moved a clear main on %d day %d from %s to %s." % [world, day, first, at]
					# With no room anywhere, a spare in the open may stand in for a hidden main.
					var moved_out := not clear.is_finite() and at.is_finite() and _touches(first, gap, day) and not _touches(at, gap, day)
					if not moved_out and at != (clear if clear.is_finite() else first):
						return "Wrong spare on %d day %d at %s." % [world, day, at]
					if not at.is_finite():
						continue
					for radio: Vector2 in radios:
						if radio.distance_to(at) < 4:
							return "Radio beside %s." % at
					if not clear.is_finite() and _touches(at, gap, day):
						for i: int in range(slot, sites.size(), count):
							if OldShapes.open(GameState, sites[i]) and not _touches(sites[i], gap, day):
								return "Crowded on %d day %d at %s with spare %s." % [world, day, at, sites[i]]
			for at: Vector2 in stands:
				if at.is_finite():
					GameState.dug[Terrain.cell_at(at) + Vector2i.RIGHT] = 1
			for i: int in stands.size():
				var again := DewTrays.place(GameState, i, day) if i < DewTrays.COUNT else KnockStones.place(GameState, i - DewTrays.COUNT, day)
				if again != stands[i]:
					return "A dig moved %s on %d day %d." % [stands[i], world, day]
			GameState.dug.clear()
	_drawn.clear()
	_vertices.clear()
	return "" if reported.is_empty() else "Missed a reported spot."
