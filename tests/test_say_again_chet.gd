extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Eggs := preload("res://tests/test_egg_runs.gd")
const Keys := preload("res://tests/test_mug_trays.gd")

func _nests(day: int) -> Array:
	return range(EggRuns.COUNT).map(func(i: int) -> Vector2: return EggRuns.place(GameState, i, day))

func test_00_ground() -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	var eggs := Eggs.new()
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
		var marks := []
		for day: int in 20:
			var before := eggs._layout(world, day)
			var nests := _nests(day)
			var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
			var sites := SayAgainChet.spots(world, day)
			if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]:
				return "Radio changed the warm morning."
			SayAgainChet._key = []
			if sites != SayAgainChet.spots(world, day) or before != eggs._layout(world, day) or nests != _nests(day):
				return "A radio moved another game on %d day %d." % [world, day]
			marks.append(hash(before))
			var found: Array[Vector2] = []
			for slot: int in SayAgainChet.COUNT:
				var at := SayAgainChet.place(GameState, slot, day)
				if not at.is_finite():
					continue
				var cell := Terrain.cell_at(at)
				if cell not in SurveyNails.paths(GameState) or cell in SayAgainChet._traffic or not OldShapes.open(GameState, at):
					return "Can't walk up to %s." % at
				if BiomeData.on_road(at) or DrawnPaths.on_drawn_path(at, 0.8) or Terrain.water_depth_m(at, true) > 0:
					return "On a road or wet at %s." % at
				if at.distance_to(LandMeasure.AIRLOCK) <= 4 or at.distance_to(Fishing.BENCH) < 3 or at.distance_to(HonestyTin.AT) < 3:
					return "In front of a door, bench or tin."
				if not Forage._free(at, FarmBorders.open_ground(world), before[0].finds + before[1].finds, before[0].homes):
					return "On a find or home."
				for group: Array in [before[2], before[3], before[4], before[5], nests, found]:
					for other: Vector2 in group:
						if at.distance_to(other) < 3:
							return "Overlapping prompts at %s." % at
				found.append(at)
			if found.size() < 3 or found.size() > 5:
				return "Wrong radio count on %d day %d: %s." % [world, day, found]
		marks.append(hash(eggs._scatter(world)))
		if hash(marks) != Eggs.BEFORE[mini(world, 39)]:
			return "Ground before the egg run changed on %d." % world
		print("Radios through seed ", world)
	return ""

func test_calls() -> String:
	var heard := {}
	var counts := [0, 0, 0, 0]
	for day: int in 2500:
		var today := []
		for slot: int in SayAgainChet.COUNT:
			var game := RadioTuning.deal(41, day, slot, 1, 0)
			var row: Dictionary = game.row
			if row.id in today or row.choices.size() != 3 or (row.caller != "Chet") != (game.rarity == "rare"):
				return "Bad call %s." % row.id
			today.append(row.id)
			counts[MugCall.TIERS.find(game.rarity)] += 1
			if row.id in heard:
				continue
			heard[row.id] = true
			var lines := [row.opening, row.line]
			for choice: Dictionary in row.choices:
				lines.append_array([choice.text, choice.reply])
			for line: String in lines:
				if line.is_empty() or line in heard or "[PLACEHOLDER]" in line:
					return "Bad or repeated line: " + line
				heard[line] = true
			for level: int in [1, 9, 10, 99]:
				for mode: int in 4:
					var puzzle := RadioTuning.deal(41, day, slot, level, mode)
					if puzzle != RadioTuning.deal(41, day, slot, level, mode) or puzzle.row != row:
						return "Call changed on reopen."
					if puzzle.cross != (game.rarity == "legendary" or (level >= 10 and mode in [0, 2])):
						return "Wrong second voice."
					var dial := 0
					for goal: int in [puzzle.first, puzzle.last]:
						var gap := RadioTuning.gap(dial, goal, puzzle.steps)
						if (gap != 0 if mode == 3 else absi(gap) < 3):
							return "No drift or broken Off setting."
						for step: int in absi(gap):
							dial = posmod(dial + signi(gap), puzzle.steps)
						if dial != goal or RadioTuning.broken(row.opening, 0) != row.opening or RadioTuning.broken(row.opening, 1) == row.opening:
							return "Unreachable signal."
	var total := DataManager.get_records(&"chet_calls").size()
	if total < 24 or heard.size() != 9 * total:
		return "Missing calls."
	for i: int in 4:
		if absi(counts[i] - [6000, 2500, 1200, 300][i]) > 180:
			return "Wrong rarity weights %s." % [counts]
	return ""

func test_host() -> String:
	if FarmCommands.problem(&"radio_start", [0, 3, 0, 1]) == "" or FarmCommands.problem(&"radio_finish", [1, 0, "2", 0]) == "":
		return "Accepted a bad page or reply type."
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, finds: Array[Dictionary]) -> String:
	var w: Node = farm.walkers_node
	w.farm = farm
	var at := SayAgainChet.place(farm, 0, 3)
	w.stand(ME, ForageView._ground(at + Vector2.RIGHT * 4))
	if farm.radio_start(0, 3, 0).ok:
		return "Too far."
	w.stand(ME, ForageView._ground(at))
	w.riding[ME] = "rover_1"
	if farm.radio_start(0, 3, 0).ok:
		return "Answered while riding."
	w.riding.clear()
	for args: Array in [[-1, 3, 0], [4, 3, 0], [0, 2, 0], [0, 4, 0], [0, 3, -1], [0, 3, 4], [0, 3, 0, "nobody"]]:
		if farm.callv("radio_start", args).ok:
			return "Accepted %s." % [args]
	w.lines[ME] = {}
	if farm.radio_start(0, 3, 0).ok:
		return "Started with full hands."
	w.lines.clear()
	var a := farm.radio_start(0, 3, 0, ME, -17)
	if not a.ok or a != farm.radio_start(0, 3, 3, ME, -18) or not w.hands_busy(ME) or farm.radio_start(1, 3, 0).ok:
		return "Reopening changed the turn."
	var game := RadioTuning.deal(384, 3, 0, a.level, a.mode)
	farm.radio_cancel(-17)
	if ME not in farm._radio_turns or farm.radio_finish(a.ticket, game.first, 0, game.last).ok or farm.fish_bite("farm_tank").ok or farm.take_forage(finds[0].id, 3, ME) == "":
		return "Late cancel, early answer or free hands."
	farm.radio_cancel(-18)
	var b := farm.radio_start(0, 3, 0)
	farm.radio_cancel(a.ticket)
	if a.ticket == b.ticket or farm._radio_turns[ME].from <= Time.get_ticks_msec():
		return "Reused a ticket."
	farm._radio_turns[ME].from = 0
	for args: Array in [[a.ticket, game.first, 0, game.last], [b.ticket, 0, 0, game.last], [b.ticket, game.first, 0, game.first],
			[b.ticket, game.first, -1, game.last], [b.ticket, game.first, 3, game.last]]:
		if farm.callv("radio_finish", args).ok or not w.hands_busy(ME) or farm.skill_xp("calibration", ME):
			return "Bad answer changed the turn."
	farm._radio_turns[ME].until = 0
	farm.prune_shapes()
	if w.hands_busy(ME) or not farm.radio_start(0, 3, 0).ok:
		return "Expired hands."
	w.out.erase(ME)
	farm.prune_shapes()
	if w.hands_busy(ME):
		return "Kept a turn after leaving."
	w.stand(ME, ForageView._ground(at))
	var off := farm.radio_start(0, 3, 3)
	var answer := farm.radio_finish(off.ticket, 0, 2, 0)
	var xp := farm.skill_xp("calibration", ME)
	if not answer.ok or xp != 14 or farm.radio_finish(off.ticket, 0, 1, 0) != answer or xp != farm.skill_xp("calibration", ME) or farm.radio_start(0, 3, 0).ok:
		return "Wrong payment or replay."
	at = SayAgainChet.place(farm, 1, 3)
	w.stand(ME, ForageView._ground(at))
	if not farm.radio_start(1, 3, 0).ok:
		return "No second call."
	farm.dug[Terrain.cell_at(at)] = 1
	farm.terrain_changed.emit()
	if w.hands_busy(ME) or SayAgainChet.place(farm, 1, 3) == at:
		return "Still tuning over a hole."
	for i: int in 2:
		var spare := SayAgainChet.place(farm, 1, 3)
		if not spare.is_finite():
			break
		farm.dug[Terrain.cell_at(spare)] = 1
	if SayAgainChet.place(farm, 1, 3).is_finite():
		return "Used another radio's spare."
	farm.dug.clear()
	if not farm.radio_start(1, 3, 0).ok:
		return "Couldn't return after filling a hole."
	GameClock.elapsed_days += 1
	farm.prune_shapes()
	return "Yesterday's turn stayed." if w.hands_busy(ME) else ""

func _new_session() -> Node:
	return Eggs.Lossy.new()

func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := SayAgainChet.place(farm, 0, 7)
	_walk(who, at)
	farm.walkers_node.out.erase(who)
	if _ask(guest, &"radio_start", [0, 7, 0]).ok:
		return "Guest used stale feet."
	_walk(who, at)
	_walk(ME, at)
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	guest.answer_timeout_ms = 120
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"radio_start", [0, 7, 0, -12]).ok or who not in farm._radio_turns:
		return "Start answer did not drop."
	var held: Dictionary = farm._radio_turns[who]
	var turn: Dictionary = _ask(guest, &"radio_start", [0, 7, 0, -13])
	if not turn.ok or turn.ticket != held.ticket or _ask(guest, &"radio_cancel", [-12]) != "" or who not in farm._radio_turns:
		return "Bad resume or stale cancel."
	var watcher := _session()
	var sync := _watch(watcher)
	var seen: Array = []
	watcher.commands.walkers.pick_shown.connect(func(id: String, room: String, piece: String, phase: String, _mode: int) -> void:
		if room == "radio" and piece == KnockStones.pose_id(at):
			seen.append([id, phase]))
	watcher.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm() and seen.has([who, "tune"])):
		return "Late joiner missed the call."
	var game := RadioTuning.deal(384, 7, 0, turn.level, turn.mode)
	var args := [turn.ticket, game.first, 1, game.last]
	held.from = 0
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	var host := farm.radio_start(0, 7, 3)
	if not host.ok or _ask(guest, &"radio_finish", [host.ticket, 0, 1, 0]).ok or _ask(guest, &"radio_finish", [turn.ticket, 0, 1, 0]).ok:
		return "Foreign ticket or mode change."
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"radio_finish", args).ok or who not in farm._radio_turns:
		return "Dropped request paid."
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"radio_finish", args).ok or who in farm._radio_turns:
		return "Dropped answer lost payment."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("calibration", who)
	if xp == 0 or not _ask(guest, &"radio_finish", args).ok or farm.skill_xp("calibration", who) != xp:
		return "Replay paid twice."
	if not farm.radio_finish(host.ticket, 0, 0, 0).ok or farm.skill_xp("calibration", ME) != xp:
		return "Host and guest did not both get paid."
	if not _both(func() -> bool: return seen.has([who, "cheer"]) and seen.has([ME, "cheer"])):
		return "Missing celebrations."
	for bad: String in ["-1", "1", "00", "60840", "1egg", ""]:
		if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "radio", bad, "tune", 0])):
			return "Bad pose."
	_walk(who, SayAgainChet.place(farm, 1, 7))
	if not farm.radio_start(1, 7, 0, who).ok or farm.radio_finish(turn.ticket, 0, 1, 0, who).ok:
		return "Old receipt survived the next call."
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or farm.walkers_node.hands_busy(who):
		return "Left with the receiver."
	var again := _session()
	again.profile._key = guest.profile._key
	var back := _watch(again)
	again.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return back.has_farm()) or again.commands.state.local_player_id != who:
		return "Could not rejoin."
	CoopSession.players.assign(_host_end.players)
	if again.commands.state.say_again_chet != farm.say_again_chet or again.commands.state.skill_xp("calibration", who) != xp:
		return "Missing calls on rejoin."
	_walk(who, at)
	if _ask(again, &"radio_start", [0, 7, 0]).ok:
		return "Rejoined for another go."
	_walk(who, SayAgainChet.place(farm, 1, 7))
	return "" if _ask(again, &"radio_start", [1, 7, 0]).ok else "Another radio stayed shut."

func test_save() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 3]}}
	GameState.say_again_chet = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.say_again_chet != book:
		return "Lost calls."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys(), SayAgainChet.COUNT):
		return "Too many players."
	for bad: Variant in [null, [], 0, {"day": -1, "done": {}}, {"day": SurveyNails.LIMIT + 1, "done": {}}, {"day": 0.0, "done": {}},
			{"day": day, "done": {}, "extra": 1}, {"day": day, "done": []}, {"day": day, "done": {"nobody": [1]}},
			{"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}}, {"day": day, "done": {ME: [-1]}},
			{"day": day, "done": {ME: [4]}}, {"day": day, "done": {ME: [1, 1]}}, {"day": day, "done": {ME: range(5)}}]:
		data.say_again_chet = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.say_again_chet = {"day": day + 1, "done": {ME: [2]}}
	if GameState.farm_from_dict(data) != "" or not GameState.say_again_chet.done.is_empty():
		return "Counted tomorrow."
	data.erase("say_again_chet")
	if GameState.farm_from_dict(data) != "" or not GameState.say_again_chet.is_empty():
		return "Old farm failed."
	GameState.say_again_chet = book
	GameState.guest_ids["key"] = "player_2"
	book.done["player_2"] = [1]
	GameState._radio_turns["player_2"] = {"ticket": 32}
	GameState._radio_answers["player_2"] = {"ticket": 31}
	var signals := []
	GameState.say_again_chet_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if signals.size() != 1 or "player_2" in book.done or "player_2" in GameState._radio_turns or "player_2" in GameState._radio_answers:
		return "Forgotten guest kept a call."
	GameState.new_farm()
	return "" if GameState.say_again_chet.is_empty() else "Carried calls across farms."

func test_page() -> String:
	var root := GameState.get_tree().root
	var old := [root.content_scale_size, root.content_scale_factor, MinigameSettings.mode(), GameSettings.reduced_effects(),
		GameSettings.text_size(), GameSettings.sound_volume(), FarmCommands.guest, FarmCommands.remote, GameClock.paused, GameClock.elapsed_days]
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.set_world_seed(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	FarmBorders.open_ground(384)
	GameSettings.set_sound_volume(0)
	GameSettings.set_text_size(1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	await root.get_tree().process_frame
	var problem := ""
	for mode: int in 4:
		MinigameSettings.set_mode(mode)
		GameSettings.set_reduced_effects(mode == 1)
		CoopWalkers.stand(ME, ForageView._ground(SayAgainChet.place(GameState, 0, 7)))
		var page := SayAgainChetUI.new()
		root.add_child(page)
		page.set_process(false)
		var sent := []
		var replies := [null, {"ok": false, "reason": "Give the caller a moment."}, {"ok": true, "ticket": 77, "choice": 0}]
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			if action == &"radio_start":
				return {"ok": true, "ticket": 77, "mode": args[2], "level": 10}
			if action == &"radio_finish":
				sent.append(args)
				return replies.pop_front()
			return ""
		page.start(0, 7)
		problem = await _buttons(page, sent)
		page.close()
		if problem != "":
			break
	if problem == "":
		problem = await _pending_close(root)
	CoopWalkers.out.assign(out)
	root.content_scale_size = old[0]
	root.content_scale_factor = old[1]
	MinigameSettings.set_mode(old[2])
	GameSettings.set_reduced_effects(old[3])
	GameSettings.set_text_size(old[4])
	GameSettings.set_sound_volume(old[5])
	FarmCommands.guest = old[6]
	FarmCommands.remote = old[7]
	GameClock.paused = old[8]
	GameClock.elapsed_days = old[9]
	return problem

func _buttons(page: SayAgainChetUI, sent: Array) -> String:
	var input := Keys.new()
	var kind: String = ["mouse", "key", "pad", "pad"][page._mode]
	for frame: int in 4:
		await page.get_tree().process_frame
	input._press(page._back, "key")
	if page._closed or page._dial or page._choice >= 0 or not page.get_rect().encloses(page._panel.get_global_rect()):
		return "Opening press acted or panel spilled."
	page._process(0.1)
	for pass_index: int in 2:
		for frame: int in 3:
			await page.get_tree().process_frame
		var key := page._choices.get_child(0) as Button if pass_index == 0 else page._send
		if page._turns.visible:
			var gap := page._gap()
			var turn := page._turns.get_child(int(gap > 0)) as Button
			turn.grab_focus()
			for i: int in absi(gap):
				input._press(turn, kind)
			input._press(key, "key")
			if (pass_index == 0 and page._choice != -1) or not sent.is_empty():
				return "An extra turn picked or sent a reply."
			page._process(0.25)
		if page._gap() != 0:
			return "Couldn't tune with " + kind
		for frame: int in 3:
			await page.get_tree().process_frame
		if not key.has_focus() or not page.get_rect().encloses(key.get_global_rect()):
			return "Lost focus or clipped reply."
		GameState.crops_changed.emit()
		if not key.has_focus():
			return "Background refresh took focus."
		input._press(key, kind)
	if not page._lost or not page._pending:
		return "Missing lost reply."
	input._press(page._send, "key")
	if page._lost or page._hint.text != "Give the caller a moment.":
		return "A refusal looked like a lost reply."
	input._press(page._send, "pad")
	var args := [77, page._call.first, 0, page._call.last]
	if sent != [args, args, args] or page._pending or not page._back.has_focus() or page._sound.playing:
		return "Changed the answer, lost focus or played sound."
	return "" if page._words.text == page._call.row.choices[0].reply and "14 Calibration XP" in page._hint.text else "Wrong result."

func _pending_close(root: Window) -> String:
	var input := Keys.new()
	for how: String in ["esc", "pad", "close", "finish", "load"]:
		var sent := []
		var blocked := RoverController.input_blocked
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			sent.append([action, args])
			if action == &"radio_start":
				if how != "finish":
					await root.get_tree().process_frame
				return {"ok": true, "ticket": 88, "mode": 3, "level": 1}
			if action == &"radio_finish":
				await root.get_tree().process_frame
				return {"ok": true, "ticket": 88, "choice": 1}
			return ""
		var page := SayAgainChetUI.new()
		root.add_child(page)
		page.start(0, 7)
		var cancel := [&"radio_cancel", [page._page_id]]
		if how == "finish":
			page._process(0.1)
			page._answer(1)
			page._send.pressed.emit()
			cancel = [&"radio_cancel", [88]]
		if how in ["esc", "finish"]:
			var key := InputEventKey.new()
			key.keycode = KEY_ESCAPE
			input._key(root, key)
		elif how == "pad":
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_B
			input._key(root, pad)
		elif how == "close":
			page._back.pressed.emit()
		else:
			GameState.farm_loaded.emit()
		if not page._closed or cancel not in sent or RoverController.input_blocked != blocked:
			page.close()
			return "Pending close failed: " + how
		await root.get_tree().process_frame
	return ""
