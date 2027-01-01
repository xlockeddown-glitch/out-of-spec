extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Mode := MinigameSettings.Mode
signal delayed(reply: Dictionary)

func test_halls_and_swings() -> String:
	var tiers := {}
	for world: int in 40:
		for slot: int in 3:
			var zone: String = WobbleStack.ZONES[slot]
			var grid := ZoneDepth.grid_for(0, world, 0, zone).duplicate()
			var keep := ZoneScatter.zone_keep_clear(zone, 0, {}, world, 0)
			var props := ZoneScatter.zone_props(zone, 0, world, 0)
			var paths := ZoneTrails.tree_of(zone, 0, {}, grid, world)
			for day: int in range(1, 21):
				var trail := ZoneTrails.markers(zone, 0, world, day)
				var at := WobbleStack.place(world, day, slot)
				if not at.is_finite() or at != WobbleStack._choose(world, day, slot):
					return "Lost ledge in %s on seed %d day %d." % [zone, world, day]
				var cell := ZoneTrails.cell_at(grid, at)
				if cell in keep or cell not in paths or not TunnelRock.holds_in(grid, at) or Camp.near(zone, at):
					return "Blocked ledge in %s at %s." % [zone, at]
				if slot == 0 and (TunnelRock.in_deep(at) or LavaCrawl.near_hub_hatch(at) or not LavaHub.nearest(at, []).is_empty()):
					return "Lava prompt collision."
				if slot == 1 and (ColonyMine.nearest_hub_hatch(at) != "" or MineDepth.crate_kind_near(at) != "" or MineDepth.near_sign(at)):
					return "Mine prompt collision."
				if slot == 2 and (VallesCrawl.near_hub_hatch(at) or at.distance_to(TunnelRock.at_in(grid, VallesDepth.plan_for(world).sign)) <= ZoneDepth.REACH_M):
					return "Canyon prompt collision."
				if grid != ZoneDepth.grid_for(0, world, day, zone) or keep != ZoneScatter.zone_keep_clear(zone, 0, {}, world, day) \
						or props != ZoneScatter.zone_props(zone, 0, world, day) or trail != ZoneTrails.markers(zone, 0, world, day):
					return "A stack moved something else."
				tiers[WobbleStack.rarity(world, day, slot)] = true
				for mode: int in [Mode.STANDARD, Mode.SHARP, Mode.RELAXED]:
					for i: int in 6:
						var row := WobbleStack.stone(world, day, slot, i, 1 + (day * i) % 99, mode)
						if row.crossing < WobbleStack.READY_MS or WobbleStack.land(row, row.crossing) != 0 \
								or absi(WobbleStack.land(row, WobbleStack.READY_MS)) > 1 or absi(WobbleStack.land(row, 2 * row.crossing)) != 2:
							return "No safe crossing, still pointer or topple."
	return "" if tiers.size() == 4 else "Missing prize tier."

func test_floor_flag_and_sleeper() -> String:
	for slot: int in 3:
		var tower := WobbleStackView.Tower.new()
		GameState.get_tree().root.add_child(tower)
		tower.position = WobbleStack.place(384, 7, slot)
		tower.rotation.y = PI / 4
		tower.build(384, 7, slot)
		var problem := _seats(tower, slot)
		tower.free()
		if problem != "":
			return problem
	return ""

func _seats(tower: WobbleStackView.Tower, slot: int) -> String:
	var grid := ZoneDepth.grid_for(0, 384, 7, WobbleStack.ZONES[slot])
	var rim := Rect2()
	var first := true
	var top := 0.0
	for count: int in [0, 6]:
		if count:
			tower.stack(count)
		for child: MeshInstance3D in tower.get_children():
			if not child.visible:
				continue
			var low := INF
			var high := -INF
			for surface: int in child.mesh.get_surface_count():
				var points: PackedVector3Array = child.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for local: Vector3 in points:
					var v := child.global_transform * local
					if v.y >= 1 or v.y < -0.0001 or not TunnelRock.holds_in(grid, v):
						return "Stone in a wall, floor or helmet."
					if child.name == &"Ledge" and v.y < 0.111:
						rim = Rect2(Vector2(v.x, v.z), Vector2.ZERO) if first else rim.expand(Vector2(v.x, v.z))
						first = false
					elif count and child.name != &"Ledge" and not rim.has_point(Vector2(v.x, v.z)):
						return "Stone or sleeper outside the ledge."
					low = minf(low, v.y)
					if child.name != &"Ledge" or v.y < 0.111:
						high = maxf(high, v.y)
			if child.name == &"Ledge":
				if absf(low) > 0.0001:
					return "Ledge off the ground."
			elif count and (low > top + 0.001 or low < top - 0.02):
				return "Bad seat for %s at %s over %s." % [child.name, low, top]
			top = high
	return ""

func _stand(farm: GameStateScript, who: String, slot: int, day: int, offset: Vector3 = Vector3.ZERO) -> Vector3:
	var zone: String = WobbleStack.ZONES[slot]
	var at := WobbleStack.place(farm.world_seed, day, slot) + offset
	farm.rover_zone = zone
	farm.rover_depth = 0
	farm.player_places[who] = [zone, 0]
	farm._walkers()._put_in_zone(who, zone, 0, [at.x, at.y, at.z, 0.0, 0.0])
	return at

func test_host() -> String:
	GameState.new_farm()
	GameState.set_world_seed(384)
	var day := GameClock.get_day_index()
	for slot: int in 3:
		_stand(GameState, ME, slot, day, Vector3.RIGHT * 3)
		if GameState.wobble_start(slot, day, 0).ok:
			return "Too far."
		_stand(GameState, ME, slot, day)
		GameState._pole_steps[ME] = {"t": Time.get_ticks_msec()}
		var busy := GameState.wobble_start(slot, day, 0)
		GameState._pole_steps.erase(ME)
		if busy.ok or GameState.wobble_start(slot, day, 0, "unknown").ok:
			return "Busy or absent walker started."
		for args: Array in [[slot, day, 4], [slot, day, -1], [3, day, 0], [-1, day, 0], [slot, day + 1, 0],
				[(slot + 1) % 3, day, 0], [slot, day, 0, 1], [slot, day, 0, "page"]]:
			if FarmCommands.execute(ME, &"wobble_start", args).ok:
				return "Bad start %s." % [args]
		var a := GameState.wobble_start(slot, day, 0, ME, -21)
		if not a.ok or GameState.wobble_finish(a.ticket).ok or GameState.wobble_start(slot, day, 0, ME, -23) != a:
			return "No held turn."
		GameState.wobble_cancel(-21)
		if not GameState.holding_turn(ME):
			return "Stale page took a turn."
		GameState.wobble_cancel(-23)
		if GameState.holding_turn(ME) or GameState.wobble_finish(a.ticket).ok:
			return "Page cancel missed."
		a = GameState.wobble_start(slot, day, 0)
		var ticket: int = a.ticket
		for args: Array in [[ticket, 0, 0, 0], [ticket, 1, 1200, 0], [ticket, 0, 2000000, 0], [ticket + 1, 0, 1200, 0], [ticket, 0, 0, 1]]:
			if FarmCommands.execute(ME, &"wobble_step", args).ok:
				return "Bad drop %s." % [args]
		var held: Dictionary = GameState._stack_turns[ME]
		held.from -= 5000
		a = GameState.wobble_step(ticket, 0, WobbleStack.READY_MS, 0)
		if not a.ok or not a.lean or GameState.wobble_step(ticket, 1, 0, 2).ok:
			return "Missing lean or bad direction."
		a = GameState.wobble_step(ticket, 1, 0, a.lean)
		if not a.fell or a.height or GameState.wobble_finish(ticket).ok:
			return "Toppled tower counted."
		for i: int in 6:
			held.from -= 6000
			var row := WobbleStack.stone(384, day, slot, i, a.level, a.mode)
			a = GameState.wobble_step(ticket, 2 + i, row.crossing, 0)
			if not a.ok or a.height != i + 1 or a != GameState.wobble_step(ticket, 2 + i, row.crossing, 0):
				return "A repeated drop changed height."
		var before := GameState.skill_xp("spelunking", ME)
		var paid := GameState.wobble_finish(ticket)
		if not paid.ok or paid.xp <= 0 or GameState.wobble_finish(ticket) != paid or GameState.wobble_start(slot, day, Mode.OFF).ok \
				or GameState.skill_xp("spelunking", ME) != before + paid.xp:
			return "Wrong payout."
	CoopWalkers.forget()
	return ""

func test_stale_turns() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	for change: String in ["depth", "day", "aboard", "expired", "away", "moved", "place"]:
		_stand(GameState, ME, 0, day)
		var a := GameState.wobble_start(0, day, Mode.OFF)
		if not a.ok:
			return a.reason
		var held: Dictionary = GameState._stack_turns[ME]
		match change:
			"depth": GameState.rover_depth = 1
			"day": held.day -= 1
			"aboard": CoopWalkers.in_zone.erase(ME)
			"expired": held.until = -1
			"away": GameState.player_places[ME] = [ZonePresence.FARM, 0]
			"moved": held.at += Vector3.RIGHT * 0.1
			"place": GameState.rover_zone = MineDepth.ZONE
		if GameState.wobble_finish(a.ticket).ok or GameState.skill_xp("spelunking", ME) != 0:
			return "Paid after " + change
		GameState.wobble_cancel(a.ticket)
	CoopWalkers.forget()
	return ""

func _new_session() -> Node:
	return preload("res://tests/test_knock_stones.gd").Lossy.new()

func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	_stand(farm, who, 0, 7)
	_stand(farm, ME, 0, 7)
	guest.answer_timeout_ms = 140
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"wobble_start", [0, 7, 0, -9]).ok or who not in farm._stack_turns:
		return "Expected lost start."
	var held: Dictionary = farm._stack_turns[who]
	var a: Dictionary = _ask(guest, &"wobble_start", [0, 7, 0, -9])
	if not a.ok or a.ticket != held.ticket:
		return "Lost the guest's ticket."
	held.from -= 3000
	var args := [a.ticket, 0, WobbleStack.READY_MS, 0]
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"wobble_step", args).ok or held.answer.step:
		return "A lost drop landed."
	a = _ask(guest, &"wobble_step", args)
	var watcher := _join()
	if watcher == null or not _both(func() -> bool: return who in watcher.commands.walkers.gathering):
		return "Late join lost the builder."
	var seen: Dictionary = watcher.commands.walkers.gathering[who].find
	if not a.lean or seen.lean != a.lean or seen.ticket != a.ticket or seen.at != held.at:
		return "Wrong tower on arrival."
	_stand(farm, ME, 0, 7, Vector3.LEFT * 5)
	if farm.wobble_help(who, a.ticket, a.step, -a.lean, ME).ok:
		return "Help from across the cave."
	_stand(farm, ME, 0, 7)
	if farm.wobble_help(who, a.ticket, a.step, -a.lean, who).ok or farm.wobble_help(who, a.ticket, a.step + 1, -a.lean, ME).ok:
		return "Self help or a future push counted."
	if farm.wobble_help(who, a.ticket, a.step, a.lean, ME).ok or not farm.wobble_help(who, a.ticket, a.step, -a.lean, ME).ok \
			or not farm.wobble_help(who, a.ticket, a.step, -a.lean, ME).ok or held.answer.height != 1 or held.answer.lean:
		return "Wrong or repeated help counted."
	for i: int in range(1, 6):
		held.from -= 5000
		var row := WobbleStack.stone(384, 7, 0, i, a.level, a.mode)
		if not farm.wobble_step(a.ticket, i + 1, row.crossing, 0, who).ok:
			return "Guest could not finish."
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"wobble_finish", [a.ticket]).ok or who in farm._stack_turns:
		return "The reply should be lost after payment."
	var xp := farm.skill_xp("spelunking", who)
	guest.answer_timeout_ms = 3000
	var paid: Dictionary = _ask(guest, &"wobble_finish", [a.ticket])
	if not paid.ok or paid.xp != xp or xp == 0 or farm.skill_xp("spelunking", who) != xp or farm.skill_xp("spelunking", ME):
		return "Shared, lost or repeated XP."
	# No frames ran here, so end the helper's one-second hand gesture by hand.
	farm._walkers().gathering.erase(ME)
	var own := farm.wobble_start(0, 7, Mode.OFF, ME)
	if not own.ok or not farm.wobble_finish(own.ticket, ME).ok:
		return "Helping used up a turn."
	_stand(farm, who, 1, 7)
	farm._walkers()._go_in(who)
	if _ask(guest, &"wobble_start", [1, 7, 0]).ok:
		return "Guest played after leaving."
	return ""

func test_book() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 2]}}
	GameState.wobble_stacks = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.wobble_stacks != book:
		return "Lost stacks."
	for bad: Variant in [null, [], {"day": -1, "done": {}}, {"day": 1.0, "done": {}}, {"day": SurveyNails.LIMIT + 1, "done": {}},
			{"day": day, "done": []}, {"day": day, "done": {"unknown": [1]}}, {"day": day, "done": {}, "extra": true}]:
		data.wobble_stacks = bad
		if GameState.farm_dict_problem(data) == "":
			return "Bad book accepted."
	for slots: Variant in [1, [0.0], [-1], [3], [0, 1, 2, 3], [2, 2]]:
		data.wobble_stacks = {"day": day, "done": {ME: slots}}
		if GameState.farm_dict_problem(data) == "":
			return "Bad ledge list accepted."
	data.wobble_stacks = {"day": day + 1, "done": {ME: [0]}}
	if GameState.farm_from_dict(data) != "" or not GameState.wobble_stacks.done.is_empty():
		return "Another day's turn."
	data.erase("wobble_stacks")
	if GameState.farm_from_dict(data) != "" or not GameState.wobble_stacks.is_empty():
		return "Missing old save default."
	GameState.wobble_stacks = book
	GameState.guest_ids["key"] = "player_2"
	book.done["player_2"] = [1]
	var signals: Array = []
	GameState.wobble_stacks_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if signals.size() != 1 or "player_2" in GameState.wobble_stacks.done:
		return "Forgotten player kept a ledge."
	GameState.new_farm()
	return "" if GameState.wobble_stacks.is_empty() else "Stacks carried over."

func test_page() -> String:
	return await _page_test(_controls)

func test_watch_and_help() -> String:
	return await _page_test(_watch_page)

func test_helped_builder() -> String:
	return await _page_test(_helped)

func test_timeout() -> String:
	return await _page_test(_timeout)

func _page_test(check: Callable) -> String:
	var root := GameState.get_tree().root
	var old := [GameSettings._file, MinigameSettings._file, GameSettings._loaded_from, MinigameSettings._loaded_from,
		root.content_scale_size, root.content_scale_factor, GameClock.paused, FarmCommands.guest, FarmCommands.remote, RoverController.input_blocked]
	GameSettings._file = ConfigFile.new()
	GameSettings._loaded_from = GameSettings.path
	MinigameSettings._file = ConfigFile.new()
	MinigameSettings._loaded_from = MinigameSettings.path
	GameSettings._file.set_value("sound", "volume", 0.0)
	GameSettings._file.set_value("screen", "text_size", 1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	GameClock.paused = true
	GameState.new_farm()
	var day := GameClock.get_day_index()
	var at := _stand(GameState, ME, 0, day)
	var problem: String = await check.call(root, day, at)
	CoopWalkers.forget()
	GameSettings._file = old[0]
	MinigameSettings._file = old[1]
	GameSettings._loaded_from = old[2]
	MinigameSettings._loaded_from = old[3]
	root.content_scale_size = old[4]
	root.content_scale_factor = old[5]
	GameClock.paused = old[6]
	FarmCommands.guest = old[7]
	FarmCommands.remote = old[8]
	RoverController.input_blocked = old[9]
	return problem

func _page(root: Window, day: int, at: Vector3) -> WobbleStackUI:
	var page := WobbleStackUI.new()
	root.add_child(page)
	page.set_process(false)
	page.start(0, day, at)
	return page

func _controls(root: Window, day: int, at: Vector3) -> String:
	var page := _page(root, day, at)
	for i: int in 4:
		await root.get_tree().process_frame
	var problem := _inputs(page)
	page.close()
	return problem if problem != "" else _replies(root, day, at)

func _inputs(page: WobbleStackUI) -> String:
	var input := preload("res://tests/test_mug_trays.gd").new()
	if page._turn.is_empty() or not page._drop.has_focus() or not page.get_rect().encloses(page._panel.get_global_rect()):
		return "Check initial focus and fit. " + page._hint.text
	input._press(page._drop, "pad")
	if page._turn.step:
		return "Opening press counted."
	page._process(0)
	for still: bool in [false, true]:
		GameSettings._file.set_value(GameSettings.SECTION, GameSettings.KEY_REDUCED_EFFECTS, still)
		var held: Dictionary = GameState._stack_turns[ME]
		held.from -= 8000
		page._clock = Time.get_ticks_msec() - WobbleStack.READY_MS
		page._press(0)
		if not page._turn.lean:
			return "Expected a lean before the fall."
		var now := Time.get_ticks_msec()
		held.until = now + 5000
		page._began -= WobbleStack.WAIT * 1000
		page._press(page._turn.lean)
		page._process(0)
		if page._closed or held.until < now + WobbleStack.WAIT * 1000 or not page._turn.fell or not page._hint.text.contains("There they go!"):
			return "A topple should restart the clock and show the fall."
		page._animate(100)
		var stone := page._tower.stones[0]
		var before := stone.transform
		page._animate(500)
		if not stone.visible or (stone.transform == before) != still:
			return "Only reduced effects should hold the fallen stone still."
	for i: int in 6:
		GameSettings._file.set_value(GameSettings.SECTION, GameSettings.KEY_REDUCED_EFFECTS, i == 0)
		GameState._stack_turns[ME].from -= 8000
		page._clock = Time.get_ticks_msec() - int(page._row.crossing)
		input._press(page._drop, ["mouse", "key", "pad"][i % 3])
		if i == 0:
			page._animate(100)
			var still := page._tower.stones[0].transform
			page._animate(900)
			if not page._turn.lean or still != page._tower.stones[0].transform:
				return "Reduced effects should hold the lean still."
			var push := InputEventJoypadMotion.new()
			push.axis = JOY_AXIS_LEFT_X
			push.axis_value = -page._turn.lean
			page._input(push)
		if page._turn.height != i + 1:
			return "Missed drop %d." % i
	input._press(page._drop, "pad")
	if page._closed or not page._won or not page._track.has_focus() or not page._hint.text.contains("XP"):
		return "Lost result to a double press."
	return ""

func _replies(root: Window, day: int, at: Vector3) -> String:
	FarmCommands.guest = true
	var sent: Array = []
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		sent.append([action, args])
		if action == &"wobble_cancel":
			return ""
		if sent.size() == 1:
			return {"ok": false, "reason": "Walk closer."}
		if sent.size() == 2:
			return null
		return await delayed
	var page := WobbleStackUI.new()
	root.add_child(page)
	page.start(0, day, at)
	page._rest = false
	var problem := "" if page._drop.has_focus() and page._hint.text == "Walk closer." else "Refusal trapped the guest."
	page._press(0)
	if not page._hint.text.contains("No reply"):
		problem = "Missing reply looked like a refusal."
	page._press(0)
	var cancel := [&"wobble_cancel", [page._page_id]]
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	page._input(back)
	delayed.emit({"ok": true, "ticket": 27})
	if not page._closed or sent.back() != cancel or not page._turn.is_empty():
		problem = "A late reply reopened the turn."
	page.close()
	var blocked := RoverController.input_blocked
	for how: String in ["Esc", "Close", "reload"]:
		page = WobbleStackUI.new()
		root.add_child(page)
		page.start(0, day, at)
		match how:
			"Esc":
				var esc := InputEventKey.new()
				esc.keycode = KEY_ESCAPE
				esc.pressed = true
				page._input(esc)
			"Close": page._close.pressed.emit()
			"reload": GameState.farm_loaded.emit()
		delayed.emit({"ok": true, "ticket": 28})
		if not page._closed or not page._turn.is_empty() or RoverController.input_blocked != blocked:
			problem = "%s left a turn open or blocked the walker." % how
		page.close()
	for reason: String in ["That ledge is gone.", "You built a stack here today."]:
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Dictionary: return {"ok": false, "reason": reason}
		page = _page(root, day, at)
		if page._pending or page._retry or page._drop.visible or page._hint.text != reason:
			problem = "Offered another try after " + reason
		page.close()
	return problem

func _pose(who: String, day: int, step: int, height: int, lean: int = 0, phase: String = "stack") -> void:
	CoopWalkers._show_find(who, "wobble", "0:%d:42:%d:%d:%d" % [day, step, height, lean], phase, Mode.STANDARD)

func _watch_page(root: Window, day: int, at: Vector3) -> String:
	var hall := WobbleStackView.new()
	root.add_child(hall)
	hall.set_process(false)
	_pose("player_2", day, 0, 0)
	var page := _page(root, day, at)
	for i: int in 4:
		await root.get_tree().process_frame
	var problem := _spectator(page, hall, day)
	page.close()
	hall.free()
	return problem

func _spectator(page: WobbleStackUI, hall: WobbleStackView, day: int) -> String:
	var who := "player_2"
	hall._process(0)
	if not hall.tower.stones[5].visible or hall.tower.sleeper.visible or not page._track.has_focus():
		return "Missing heap or watch focus."
	_pose(who, day, 1, 0, 1)
	hall._process(0)
	page._process(0)
	if not page._left.visible or hall.tower.stones[1].visible or not hall.tower.stones[0].rotation.z:
		return "The first lean did not reach the page and hall."
	var accept := InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	page._input(accept)
	page._drop.grab_focus()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = page._track.get_global_rect().get_center()
	page._input(click)
	if page._watch != who or page._pending:
		return "Accept on the picture or a click took a turn."
	var sent: Array = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		sent.append([action, args])
		if action == &"wobble_help":
			_pose(who, day, 2, 1)
			return {"ok": true}
		if action == &"wobble_start":
			return {"ok": true, "ticket": 43, "mode": Mode.STANDARD, "level": 1, "step": 0, "height": 0, "lean": 0, "fell": false}
		return ""
	page._left.pressed.emit()
	page._process(0)
	if sent != [[&"wobble_help", [who, 42, 1, -1]]] or page._hint.text != "You caught it!" or page._count.text != "1 / 6" or page._left.visible:
		return "Help lost the reply, count or keys."
	for still: bool in [false, true]:
		GameSettings._file.set_value(GameSettings.SECTION, GameSettings.KEY_REDUCED_EFFECTS, still)
		var step := 5 if still else 3
		_pose(who, day, step, 0 if still else 1, -1)
		page._process(0)
		hall._process(0)
		if page._hint.text != "Push right to help!":
			return "The next lean should replace the help result."
		_pose(who, day, step + 1, 0)
		page._process(0)
		hall._process(0)
		if page._hint.text != "There they go!" or page._count.text != "0 / 6":
			return "The watcher missed the fall."
		for tower: WobbleStackView.Tower in [page._tower, hall.tower]:
			var before := tower.stones[0].transform
			tower._fell_at -= 300
			page._process(0)
			hall._process(0)
			if not tower.stones[0].visible or (tower.stones[0].transform == before) != still:
				return "Check the fall with reduced effects set to %s." % still
	_pose(who, day, 12, 6, 0, "cheer")
	page._process(0)
	hall._process(0)
	if not page._tower.sleeper.visible or not hall.tower.sleeper.visible:
		return "The friend did not see the nap."
	_pose(who, day, 12, 6, 0, "")
	hall._process(0)
	if hall.tower.sleeper.visible or not hall.tower.stones[5].visible:
		return "The hall did not return to the heap."
	page._drop.grab_focus()
	page._input(accept)
	if page._watch != "" or sent.size() != 2 or page._turn.get("ticket") != 43:
		return "My turn did not start a turn."
	_pose(who, day, 12, 6, 0, "cheer")
	hall._process(0)
	var old := GameClock.elapsed_days
	GameClock.elapsed_days += 1
	hall._process(0)
	GameClock.elapsed_days = old
	if hall.day != day + 1 or hall.tower.sleeper.visible or hall.tower.position != WobbleStack.place(GameState.world_seed, day + 1, 0):
		return "Yesterday's cheer stayed in the hall."
	return ""

func _helped(root: Window, day: int, at: Vector3) -> String:
	var sent: Array = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		sent.append([action, args])
		if action == &"wobble_start" or (action == &"wobble_step" and args[1] == 7):
			var first := action == &"wobble_start"
			return {"ok": true, "ticket": 42, "mode": Mode.STANDARD, "level": 1, "step": 4 if first else 8,
				"height": 3 if first else 5, "lean": 1, "fell": false}
		return null
	var page := _page(root, day, at)
	var problem := ""
	for height: int in [4, 5, 6]:
		if height > 4:
			page._clock = Time.get_ticks_msec() - WobbleStack.READY_MS
			page._press(0)
			if (height == 5 and not page._retry) or (height == 6 and not page._turn.lean):
				problem = "Expected a lost drop, then a leaning sixth stone."
				break
		_pose(ME, day, 2 * height - 3, height)
		page._process(0)
		if page._turn.height != height or page._turn.lean or (height < 6 and (page._retry or page._hint.text != "Steady again!")):
			problem = "Missed help on stone %d." % height
			break
	page._process(0)
	if problem == "" and (sent.count([&"wobble_finish", [42]]) != 1 or not page._hint.text.contains("No reply")):
		problem = "The sixth stone should send one finish and keep its lost reply visible."
	GameState.wobble_stacks = {"day": day, "done": {ME: [0]}}
	GameState.give_skill_xp("spelunking", 5, ME)
	page._process(0)
	page._process(0)
	if problem == "" and (not page._won or page._pending or page._retry or not page._hint.text.contains("5 Spelunking XP") or sent.size() != 4):
		problem = "The synced win should settle the lost finish without sending again."
	page.close()
	return problem

func _timeout(root: Window, _day: int, _at: Vector3) -> String:
	var pending := ZoneDepth.arrive_pending
	ZoneDepth.arrive_pending = false
	var hub := (load(SceneSwitcher.TUNNELS_SCENE) as PackedScene).instantiate()
	root.add_child(hub)
	hub._use_hub({"kind": "wobble"})
	var page := hub._hud.get_parent().get_child(-1) as WobbleStackUI
	var problem := "The ledge did not open a turn."
	if page and ME in GameState._stack_turns:
		page._began -= WobbleStack.WAIT * 1000
		page._process(0)
		if not page._closed or ME in GameState._stack_turns:
			problem = "Timeout did not cancel the ticket."
		elif hub._hud._log_lines.is_empty() or hub._hud._log_lines[-1] != "You can stack the stones later.":
			problem = "Timeout did not reach the phone."
		else:
			problem = ""
	hub.free()
	ZoneDepth.arrive_pending = pending
	return problem
