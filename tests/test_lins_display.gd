extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Eggs := preload("res://tests/test_egg_runs.gd")
const Keys := preload("res://tests/test_mug_trays.gd")

func test_00_ground() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_ground_before_circus)


func _ground_before_circus() -> String:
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
		eggs._layout(world, 0)
		var scatter := hash(eggs._scatter(world))
		var marks: Array = []
		for day: int in 20:
			var before := hash(eggs._layout(world, day))
			var nests: Array = range(EggRuns.COUNT).map(func(i: int) -> Vector2: return EggRuns.place(GameState, i, day))
			var old: Array[Vector2] = MugTrays._sites(world, day) + SurveyNails.spots(GameState, day)
			old.append_array(nests)
			var stands: Array[Vector2] = []
			for slot: int in LinsDisplay.COUNT:
				var at := LinsDisplay.place(GameState, slot, day)
				if not at.is_finite():
					continue
				if Terrain.cell_at(at) not in SurveyNails.paths(GameState) or not LinsDisplay.clear_lane(at) or BiomeData.on_road(at) \
						or Terrain.water_depth_m(at, true) > 0 or DrawnPaths.on_drawn_path(at, LinsDisplay.RADIUS_M):
					return "Stand in traffic or out of reach at %s." % at
				if old.any(func(p: Vector2) -> bool: return at.distance_to(p) < 4) or stands.any(func(p: Vector2) -> bool: return at.distance_to(p) < 8):
					return "A stand crowded another prompt."
				stands.append(at)
			if stands.size() < 3 or stands.size() > 5:
				return "Seed %d day %d has %d stands." % [world, day, stands.size()]
			if before != hash(eggs._layout(world, day)):
				return "The older finds moved."
			for i: int in EggRuns.COUNT:
				if nests[i] != EggRuns.place(GameState, i, day):
					return "A stand moved a nest."
			marks.append(before)
		marks.append(hash(eggs._scatter(world)))
		if scatter != marks.back() or hash(marks) != Eggs.BEFORE[mini(world, 39)]:
			return "Changed the pinned layout on seed %d." % world
	return ""

func _answer(row: Dictionary) -> int:
	var answer := 1
	for piece: Dictionary in row.pieces:
		answer = (answer << 6) | piece.home
	return answer

func test_every_basket_fits() -> String:
	var tiers := {}
	for world: int in 40:
		for day: int in 20:
			for slot: int in LinsDisplay.COUNT:
				for level: int in [1, 9, 10, 25, 99]:
					var row := VegBasket.deal(world, day, slot, level)
					if row != VegBasket.deal(world, day, slot, level):
						return "A second look changed the order."
					tiers[row.rarity] = true
					if row.rarity in ["common", "uncommon"] and row.rows != (3 if level < 10 else 4):
						return "Wrong level of basket."
					# Independently put each square back, checking bounds and overlap.
					var filled := {}
					for piece: Dictionary in row.pieces:
						for p: Vector2i in piece.faces[piece.home / 16]:
							var cell := p + Vector2i(piece.home % 4, piece.home % 16 / 4)
							if cell in filled or not Rect2i(0, 0, 4, row.rows).has_point(cell):
								return "A vegetable did not fit."
							filled[cell] = true
					var answer := _answer(row)
					if filled.size() != 4 * row.rows or not VegBasket.accepts(row, 0, answer) or not VegBasket.accepts(row, 3, 0):
						return "Unsolvable order %s." % [row]
					if VegBasket.accepts(row, 3, answer) or VegBasket.accepts(row, 0, answer << 6) or VegBasket.accepts(row, 0, answer | 15) \
							or VegBasket.accepts(row, 0, 1 << (6 * row.pieces.size())):
						return "Extra or overhanging vegetable."
					if level == 10:
						var used := 0
						for i: int in row.pieces.size():
							var move := VegBasket.hint(row, i, used, {})
							if move < 0:
								return "Hints led to a dead end."
							used |= VegBasket.mask(row, i, move)
	return "" if tiers.size() == 4 else "Missing an order."

func test_hints_after_a_different_fit() -> String:
	# Four straight pieces of length three. Start at the right of the top row.
	var row := VegBasket.deal(11, 0, 0, 1)
	var used := VegBasket.mask(row, 0, 1)
	if not used or used == VegBasket.mask(row, 0, row.pieces[0].home):
		return "Expected a different first placement."
	# Filling the bottom row from the left leaves room for the third piece but never the fourth.
	var blocked := used | VegBasket.mask(row, 1, 8)
	if VegBasket.hint(row, 2, blocked, {}) != -1:
		return "A hint led into a dead end."
	var answer := (1 << 6) | 1
	for i: int in range(1, row.pieces.size()):
		var move := VegBasket.hint(row, i, used, {})
		if move < 0:
			return "No hint after a different first placement."
		used |= VegBasket.mask(row, i, move)
		answer = (answer << 6) | move
	return "" if VegBasket.accepts(row, 0, answer) else "Hints did not finish the basket."

func test_host() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var walkers: Node = farm.walkers_node
	walkers.farm = farm
	var at := LinsDisplay.place(farm, 0, 3)
	walkers.stand(ME, ForageView._ground(at + Vector2.RIGHT * 4))
	if farm.display_start(0, 3, 0).ok:
		return "Packed from afar."
	walkers.stand(ME, ForageView._ground(at))
	walkers.riding[ME] = "rover_1"
	if farm.display_start(0, 3, 0).ok:
		return "Packed from a rover."
	walkers.riding.clear()
	if farm.display_start(-1, 3, 0).ok or farm.display_start(4, 3, 0).ok or farm.display_start(0, 2, 0).ok or farm.display_start(0, 3, 4).ok:
		return "Bad place, day or mode."
	var start := farm.display_start(0, 3, 0, ME, -11)
	if not start.ok or not walkers.hands_busy(ME) or farm.fish_bite("farm_tank").ok or farm.mine_start("", "", 0).ok:
		return "No turn or no reservation."
	var turn: Dictionary = farm._display_turns[ME]
	turn.until = Time.get_ticks_msec() + 500
	if start != farm.display_start(0, 3, 3, ME, -12) or turn.until < Time.get_ticks_msec() + 170000:
		return "Lost ticket or deadline."
	farm.display_cancel(-11)
	var answer := _answer(VegBasket.deal(384, 3, 0, start.level))
	if not farm.holding_turn(ME) or farm.display_finish(start.ticket, answer).ok:
		return "Late cancel or early pay."
	farm.display_cancel(-12)
	var fresh := farm.display_start(0, 3, 0)
	farm.display_cancel(start.ticket)
	if not fresh.ok or fresh.ticket == start.ticket or farm.display_finish(start.ticket, answer).ok:
		return "Reused ticket."
	farm._display_turns[ME].from = 0
	for bad: int in [-1, 0, 1, answer | 15, answer >> 6, 9223372036854775807]:
		if farm.display_finish(fresh.ticket, bad).ok or not farm.holding_turn(ME) or farm.skill_xp("agronomy", ME):
			return "Wrong answer paid or lost the puzzle."
	farm._display_turns[ME].until = 0
	farm.prune_shapes()
	if walkers.hands_busy(ME):
		return "Expired turn."
	var off := farm.display_start(0, 3, 3)
	var cell := Terrain.cell_at(at)
	farm.dug[cell] = 1
	if farm.display_finish(off.ticket, 0).ok or walkers.hands_busy(ME):
		return "Stand moved but the ticket stood."
	var spare := LinsDisplay.place(farm, 0, 3)
	if not spare.is_finite() or spare == at:
		return "No spare site."
	var next := Terrain.cell_at(spare)
	farm.plantings[Vector3i(next.x, 0, next.y)] = {}
	if LinsDisplay.place(farm, 0, 3) == spare:
		return "Covered a crop."
	farm.dug.clear()
	farm.plantings.clear()
	off = farm.display_start(0, 3, 3)
	walkers.out.erase(ME)
	if farm.display_finish(off.ticket, 0).ok:
		return "Paid after leaving the scene."
	walkers.stand(ME, ForageView._ground(at))
	off = farm.display_start(0, 3, 3)
	GameClock.elapsed_days += 1
	return "Paid yesterday's ticket." if farm.display_finish(off.ticket, 0).ok else ""

func _new_session() -> Node:
	return Eggs.Lossy.new()

func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := LinsDisplay.place(farm, 0, 7)
	var args := [0, 7, 0, -14]
	_walk(who, at + Vector2.RIGHT * 8)
	if _ask(guest, &"display_start", args).ok:
		return "Packed remotely."
	_walk(who, at)
	_walk(ME, at)
	for bad: Array in [[0, 7, 0, 1], [0, 7, 0, who], [0, 7.0, 0], [0, 7]]:
		if FarmCommands.problem(&"display_start", bad) == "":
			return "Bad page or arguments."
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"display_start", args).ok or who not in farm._display_turns:
		return "Did not lose the first answer."
	var held: Dictionary = farm._display_turns[who]
	var turn: Dictionary = _ask(guest, &"display_start", args)
	if not turn.ok or turn.ticket != held.ticket:
		return "Did not resume."
	var watcher := _session()
	var sync := _watch(watcher)
	var seen: Array = []
	watcher.commands.walkers.pick_shown.connect(func(id: String, room: String, piece: String, phase: String, _mode: int) -> void:
		if room == "display":
			seen.append([id, piece, phase]))
	watcher.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm() and seen.has([who, held.pose, "pick"])):
		return "Late join missed a turn."
	for bad: String in ["", "-1", "01", "1x", "2", str(LinsDisplay.WIDTH * LinsDisplay.WIDTH * 10)]:
		if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "display", bad, "pick", 0])):
			return "Took a bad pose."
	var row := VegBasket.deal(384, 7, 0, turn.level)
	var finish := [turn.ticket, _answer(row)]
	held.from = 0
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	if _ask(guest, &"display_finish", [turn.ticket, 0]).ok or farm.display_finish(turn.ticket, finish[1], ME).ok:
		return "Wrong player or answer."
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"display_finish", finish).ok or not farm.holding_turn(who):
		return "A lost request paid."
	var host := farm.display_start(0, 7, 3)
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"display_finish", finish).ok or farm.holding_turn(who):
		return "Did not lose the finish answer."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("agronomy", who)
	if xp != DataManager.get_record(&"skills", "display_" + row.rarity, "xp_sources").xp:
		return "Wrong pay."
	farm.walkers_node.out.erase(who)
	if not _ask(guest, &"display_finish", finish).ok or farm.skill_xp("agronomy", who) != xp:
		return "Lost receipt or paid twice."
	if not host.ok or not farm.display_finish(host.ticket, 0).ok or farm.skill_xp("agronomy", ME) != xp:
		return "No independent Off turn."
	if not _both(func() -> bool: return seen.has([who, held.pose, "cheer"]) and seen.has([ME, held.pose, "cheer"])):
		return "A friend missed the prize."
	if _ask(guest, &"display_start", [1, 7, 0]).ok:
		return "Started after leaving the scene."
	_walk(who, LinsDisplay.place(farm, 1, 7))
	if not _ask(guest, &"display_start", [1, 7, 0]).ok or farm.display_finish(turn.ticket, finish[1], who).ok:
		return "Old receipt survived a fresh turn."
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or farm.holding_turn(who):
		return "Departed with a basket."
	var again := _session()
	again.profile._key = guest.profile._key
	var back := _watch(again)
	again.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return back.has_farm()) or again.commands.state.lins_display != farm.lins_display:
		return "Lost the record on rejoin."
	CoopSession.players.assign(_host_end.players)
	_walk(who, at)
	return "Rejoin paid again." if _ask(again, &"display_start", args).ok else ""

func test_save() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 3]}}
	GameState.lins_display = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.lins_display != book:
		return "Lost the packed baskets."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [1]
	if KnockStones.valid({"day": day, "done": many}, many.keys(), LinsDisplay.COUNT):
		return "Too many players."
	for bad: Variant in [null, [], {"day": SurveyNails.LIMIT + 1, "done": {}}, {"day": -1, "done": {}}, {"day": 0.0, "done": {}},
			{"day": 0, "done": {}, "extra": 1}, {"day": day, "done": []}, {"day": day, "done": {"nobody": [1]}},
			{"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}}, {"day": day, "done": {ME: [-1]}},
			{"day": day, "done": {ME: [4]}}, {"day": day, "done": {ME: [1, 1]}}, {"day": day, "done": {ME: [0, 1, 2, 3, 4]}}]:
		data.lins_display = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.lins_display = {"day": day + 1, "done": {ME: [1]}}
	if GameState.farm_from_dict(data) != "" or not GameState.lins_display.done.is_empty():
		return "Tomorrow counted today."
	data.erase("lins_display")
	if GameState.farm_from_dict(data) != "" or not GameState.lins_display.is_empty():
		return "Old farm."
	GameState.lins_display = book
	GameState.guest_ids["key"] = "player_2"
	GameState.lins_display.done["player_2"] = [1]
	var signals: Array = []
	GameState.lins_display_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if signals.size() != 1 or "player_2" in GameState.lins_display.done:
		return "Kept a forgotten basket."
	GameState.new_farm()
	return "" if GameState.lins_display.is_empty() else "Carried across farms."

func test_panel() -> String:
	var root := GameState.get_tree().root
	var old := [root.content_scale_size, root.content_scale_factor, GameSettings.text_size(), GameSettings.sound_volume(),
		GameSettings.reduced_effects(), MinigameSettings.mode(), FarmCommands.guest, FarmCommands.remote, GameClock.paused, GameClock.elapsed_days]
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.set_world_seed(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	CoopWalkers.stand(ME, ForageView._ground(LinsDisplay.place(GameState, 0, 7)))
	GameSettings.set_sound_volume(0)
	GameSettings.set_text_size(1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	var host := {"hold": false, "sent": [], "replies": []}
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args.duplicate()])
		if action == &"display_cancel":
			return ""
		while host.hold:
			await root.get_tree().process_frame
		if action == &"display_start":
			return {"ok": true, "ticket": 77, "mode": args[2], "level": 10}
		return host.replies.pop_front()
	await root.get_tree().process_frame
	var problem := ""
	for how: String in ["key", "mouse", "pad", "off", "esc", "back", "close", "load"]:
		var mode := maxi(0, ["key", "mouse", "pad", "off"].find(how))
		MinigameSettings.set_mode(mode)
		GameSettings.set_reduced_effects(mode == 0)
		host.hold = how in ["esc", "back", "close", "load"]
		host.sent.clear()
		host.replies = [null, {"ok": false, "reason": "Wait a moment."}, {"ok": true, "ticket": 77}]
		var page := LinsDisplayUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, 7)
		for frame: int in 4:
			await root.get_tree().process_frame
		if host.hold:
			var cancel := [&"display_cancel", [page._page_id]]
			if how == "load":
				GameState.farm_loaded.emit()
			elif how == "close":
				Keys.new()._press(page._back, "mouse")
			elif how == "back":
				var back := InputEventJoypadButton.new()
				back.button_index = JOY_BUTTON_B
				Keys.new()._key(root, back)
			else:
				var esc := InputEventKey.new()
				esc.keycode = KEY_ESCAPE
				Keys.new()._key(root, esc)
			host.hold = false
			if not page._closed or cancel not in host.sent:
				problem = "Could not cancel with " + how
		else:
			problem = _buttons(root, page, how, host)
		page.close()
		await root.get_tree().process_frame
		if problem != "":
			break
	CoopWalkers.out.assign(out)
	root.content_scale_size = old[0]
	root.content_scale_factor = old[1]
	GameSettings.set_text_size(old[2])
	GameSettings.set_sound_volume(old[3])
	GameSettings.set_reduced_effects(old[4])
	MinigameSettings.set_mode(old[5])
	FarmCommands.guest = old[6]
	FarmCommands.remote = old[7]
	GameClock.paused = old[8]
	GameClock.elapsed_days = old[9]
	return problem

func _buttons(root: Window, page: LinsDisplayUI, how: String, host: Dictionary) -> String:
	var input := Keys.new()
	if not page._ticket or not page._go.has_focus() or not page.get_rect().encloses(page._panel.get_global_rect()):
		return "Missing turn, focus or room."
	var count := page._moves.size()
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 1.0
	root.push_input(stick, true)
	input._press(page._go, "key")
	if page._moves.size() != count or host.sent.size() != 1:
		return "Opening press acted."
	page._process(0.1)
	root.push_input(stick, true)
	if page._corner != Vector2i.ZERO:
		return "A held stick moved the first vegetable."
	if how == "pad":
		stick.axis_value = 0.0
		root.push_input(stick, true)
		stick.axis_value = 1.0
		root.push_input(stick, true)
		if page._corner != Vector2i.RIGHT:
			return "A fresh stick push did not move the vegetable one spot right."
		stick.axis_value = -1.0
		root.push_input(stick, true)
		if page._corner != Vector2i.ZERO:
			return "The stick did not move the vegetable back."
	if how != "off":
		if (page._guide > 0) != (how == "mouse") or page._help.visible == (how == "pad"):
			return "Wrong help."
		var spin := InputEventJoypadButton.new()
		spin.button_index = JOY_BUTTON_X
		var key := InputEventKey.new()
		key.keycode = KEY_R
		for i: int in page._row.pieces.size():
			var move: int = page._row.pieces[i].home
			for j: int in move / 16:
				if how == "mouse":
					input._press(page._tools.get_child(0), "mouse")
				else:
					input._key(root, spin if how == "pad" else key)
			if how == "mouse":
				var box := page._basket()
				var mouse := InputEventMouseButton.new()
				mouse.button_index = MOUSE_BUTTON_LEFT
				mouse.position = page._track.global_position + box.position + Vector2(move % 4 + 0.5, move % 16 / 4 + 0.5) * box.size.x / 4
				mouse.global_position = mouse.position
				input._key(root, mouse)
			else:
				for axis: int in 2:
					var steps := move % 4 if axis == 0 else move % 16 / 4
					for j: int in steps:
						var arrow := InputEventAction.new()
						arrow.action = &"ui_right" if axis == 0 else &"ui_down"
						input._key(root, arrow)
				input._press(page._go, how)
			if page._moves.size() != i + 1 or page._moves[i] != move:
				return "Missed a tuck by " + how
			if i == 0:
				input._press(page._undo_key, "mouse")
				if not page._moves.is_empty() or page._used or page._move() != move:
					return "Undo lost the vegetable."
				input._press(page._go, "key")
	var picks := 0 if how == "off" else _answer(page._row)
	for attempt: int in 3:
		input._press(page._go, "key")
		if host.sent.size() != attempt + 2 or host.sent.back() != [&"display_finish", [77, picks]]:
			return "Retry changed the answer."
		if attempt == 0 and (not page._lost or page._go.text != "Ask again"):
			return "Lost reply looked like a refusal."
		if attempt == 1 and (page._lost or page._hint.text != "Wait a moment."):
			return "Refusal lost the reason."
	return "" if not page._pending and page._back.has_focus() and "Agronomy XP" in page._hint.text else "Missing reward."
