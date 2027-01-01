extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Room := preload("res://tests/test_dome_walk.gd")
const Mode := MinigameSettings.Mode
const CLEAN := BotBath.CLEAN
const Lossy := preload("res://tests/test_knock_stones.gd").Lossy

func _new_session() -> Node:
	return Lossy.new()

func _bounds(part: MeshInstance3D) -> AABB:
	var low := Vector3.INF
	var high := -Vector3.INF
	for surface: int in part.mesh.get_surface_count():
		var vertices: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in part.global_transform * vertices:
			low = low.min(v)
			high = high.max(v)
	return AABB(low, high - low)

func _drawn(view: BotBathView, furniture: Array[Rect2]) -> String:
	var shell := _bounds(view.bot.shell)
	for node: Node in view.find_children("*", "MeshInstance3D", true, false):
		var box := _bounds(node)
		if box.position.y < -0.001 or box.end.y >= 1:
			return "%s cuts the floor or reaches a head." % node.name
		if node.get_parent() == view.bot.shell:
			if not shell.grow(0.003).intersects(box):
				return "Loose part %s." % node.name
		elif absf(box.position.y) > 0.001:
			return "%s floats at %s." % [node.name, box.position.y]
		var foot := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		if not DomeWalk.FLOOR.encloses(foot):
			return "Off the floor."
		for other: Rect2 in furniture:
			var gap := foot.position.max(other.position) - foot.end.min(other.end)
			if gap.max(Vector2.ZERO).length() < 0.15:
				return "%s too close to %s." % [node.name, other]
	return ""

func test_floor_and_daily_visitors() -> String:
	var room := Room.new()
	var seed_before := GameState.world_seed
	var result := await room._in_dome(func() -> String:
		var view: BotBathView = room.walk.get_node("BotBath")
		var walk := room.walk
		var sites := {}
		for size: int in GameState.lab_sizes().size():
			GameState.lab_size = size
			GameState.lab_changed.emit()
			await room._frames(5)
			if not view.visible or not view.click in walk.stations or view.find_children("*", "PhysicsBody3D", true, false):
				return "Missing or solid tub in lab %d." % size
			var at := Vector2(view.global_position.x, view.global_position.z)
			if not walk.clear_at(at) or walk.nearest(at + Vector2.DOWN * 0.9, Vector2.UP) != view.click:
				return "Cannot use the tub from the aisle."
			var furniture: Array[Rect2] = []
			for item: Node3D in walk._solids:
				if view.is_ancestor_of(item):
					return "The tub displaced a walker."
				if item is MeshInstance3D:
					var b := _bounds(item)
					furniture.append(Rect2(b.position.x, b.position.z, b.size.x, b.size.z))
			var before := walk._solids.duplicate()
			var stations := walk.stations.duplicate()
			var held := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls, GameState.rng.state]
			for world: int in 40:
				if world % GameState.lab_sizes().size() != size:
					continue
				GameState.world_seed = world
				view.day = -1
				for day: int in range(1, 21):
					GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
					view.refresh()
					var row := BotBath.deal(world, day)
					if [view.bot.style, view.bot.duck] != [row.style, row.duck] or BotBath.place(walk) != at:
						return "Different visitor or site for seed %d day %d." % [world, day]
					if not sites.has([size, row.style, row.duck]):
						sites[[size, row.style, row.duck]] = true
						var why := _drawn(view, furniture)
						if why != "":
							return why
			if before != walk._solids or stations != walk.stations or held != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls, GameState.rng.state]:
				return "The bath changed the floor, a prompt or a farm roll."
		var old := view.global_position
		room._box(Vector3.ONE, old + Vector3.UP * 0.5)
		await room._frames()
		return "Still in the cabinet." if view.visible and view.global_position == old else "", true, true)
	GameState.world_seed = seed_before
	return result

func test_watch_from_the_aisle() -> String:
	var visit := preload("res://tests/test_dome_friends.gd").new()
	return await visit._visit(func(room: Room) -> String:
		var view: BotBathView = room.walk.get_node("BotBath")
		var at := view.global_position
		room._stand(at.x, at.z + 0.9, Vector2.UP)
		visit._put(at.x - 0.9, at.z)
		CoopWalkers.pick_shown.emit(ME, "bath", "1", "rub", 0)
		await room._frames()
		var washing := is_instance_valid(room.walk.model._find_piece) and not view.bot.patches[0].visible
		CoopWalkers.pick_shown.emit(ME, "bath", str(CLEAN), "cheer", 0)
		CoopWalkers.bath_poses.erase(ME)
		return "" if washing and view.bot.targets.size() == 2 else "Missing sponge or dry watcher.")

func test_deals_and_modes() -> String:
	var counts := [0, 0, 0, 0]
	var ducks := 0
	for day: int in 10000:
		var row := BotBath.deal(41, day)
		var i := MugCall.TIERS.find(row.rarity)
		if i < 0 or not TradeRules.good_ok(row.good) or row.style == BotBath.deal(41, day + 1).style:
			return "Bad deal."
		counts[i] += 1
		ducks += int(row.duck)
	for i: int in counts.size():
		if absf(counts[i] - 100 * Fishing.rarity_weight(MugCall.TIERS[i])) > 190:
			return "Wrong weights %s." % [counts]
	if ducks < 450 or ducks > 800:
		return "Unexpected duck count %d." % ducks
	for level: int in [1, 10, 25, 99]:
		var seconds := BotBath.seconds(level, 0)
		if seconds <= BotBath.seconds(level, 1) or seconds >= BotBath.seconds(level, 2) or seconds * 9 < 20:
			return "Wrong sponge speed."
	return "" if BotBath.seconds(1, 0) > BotBath.seconds(99, 0) else "Robotics made no difference."

func test_alone() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_alone)

func _alone(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var w: Node = farm.walkers_node
	w.farm = farm
	if farm.bath_start(3, 0).ok:
		return "Washed from outside."
	farm.player_places[ME] = [ZonePresence.DOME, 0]
	if farm.bath_start(2, 0).ok or farm.bath_start(3, 4).ok or farm.bath_start(3, 0, "cat").ok:
		return "Bad day, mode or visitor."
	for table: Dictionary in [w.riding, w.driving, w.rolling, farm._in_transit, farm._fish_bites]:
		if is_same(table, w.driving):
			table[ME] = true
		else:
			table[ME] = "busy"
		var allowed: bool = farm.bath_start(3, 0).ok
		table.erase(ME)
		if allowed:
			return "Washed with busy hands."
	var a := farm.bath_start(3, 1, ME, -41)
	if not a.ok or a != farm.bath_start(3, 3, ME, -42) or not w.hands_busy(ME):
		return "Lost or changed a ticket."
	farm.bath_cancel(-41)
	if not w.hands_busy(ME):
		return "Old page ended another turn."
	farm.bath_cancel(-42)
	var b := farm.bath_start(3, 0)
	farm.bath_cancel(a.ticket)
	if not b.ok or farm.bath_rub(a.ticket, 0).ok or farm.bath_rub(b.ticket, 0).ok or farm.bath_finish(b.ticket, CLEAN).ok:
		return "Accepted an early or stale answer."
	var turn: Dictionary = farm._bath_turns[ME]
	turn.from = 0
	if farm.bath_rub(b.ticket, -1).ok or farm.bath_rub(b.ticket, 9).ok:
		return "An extra patch counted."
	for patch: int in [4, 5, 6, 7, 8, 0, 1, 2, 3]:
		turn.from = 0
		var answer := farm.bath_rub(b.ticket, patch)
		if not answer.ok or answer != farm.bath_rub(b.ticket, patch) or farm.bath_finish(b.ticket, 0).ok:
			return "Lost a patch on replay."
	if farm.bath_finish(a.ticket, CLEAN).ok or not farm.bot_baths.is_empty():
		return "Stale finish paid."
	var good: String = BotBath.deal(384, 3).good
	var paid := farm.bath_finish(b.ticket, CLEAN)
	var xp := farm.skill_xp("robotics", ME)
	if not paid.ok or paid != farm.bath_finish(b.ticket, CLEAN) or farm.bath_start(3, 0).ok or w.hands_busy(ME):
		return "Wrong daily limit."
	if xp < 5 or farm.skill_xp("robotics", ME) != xp or TradeRules.stock(farm, good) != 1:
		return "Wrong payment."
	GameClock.elapsed_days += 1
	var off := farm.bath_start(4, Mode.OFF)
	var item: String = BotBath.deal(384, 4).good.get_file()
	farm.walk_collectibles[item] = WalkAreaState.COUNT_MAX
	if not off.ok or farm.bath_rub(off.ticket, 0).ok or not farm.bath_finish(off.ticket, 0).full or farm.walk_collectibles[item] != WalkAreaState.COUNT_MAX:
		return "Quick rinse overflowed a pack."
	var said := TradeRules.room_problem(farm, "walk_collectibles/" + item, 1)
	if said != "The farm stores can't hold any more %s. Use some to make room." % TradeRules.good_name("walk_collectibles/" + item):
		return "Full stores said: " + said
	GameClock.elapsed_days += 1
	var next := farm.bath_start(5, 0)
	GameClock.elapsed_days += 1
	farm.prune_shapes()
	return "" if next.ok and not w.hands_busy(ME) else "Yesterday's sponge stayed."

func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var w: Node = _walkers[0]
	var start := [7, 0, -18]
	if _ask(guest, &"bath_start", start).ok:
		return "Remote wash."
	_walk(who, Vector2.ZERO)
	for id: String in [ME, who]:
		farm.player_places[id] = [ZonePresence.DOME, 0]
	if _ask(guest, &"bath_start", start).ok:
		return "No room pose yet."
	var here := [1.0, 0.0, 2.0, 0.0, 0.0, WalkersScript.DOME_TAG]
	w._on_walked(who, here)
	var quick := farm.bath_start(7, Mode.OFF, who)
	w._on_walked(who, [0.0, 0.0, 0.0, 0.0, 0.0, WalkersScript.HOUSE_TAG])
	if not quick.ok or farm.bath_finish(quick.ticket, 0, who).ok or who in farm._bath_turns:
		return "Washed from the house."
	w._on_walked(who, here)
	guest.answer_timeout_ms = 150
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"bath_start", start).ok or who not in farm._bath_turns:
		return "Start reply did not drop."
	var held: Dictionary = farm._bath_turns[who]
	var a: Dictionary = _ask(guest, &"bath_start", start)
	w._heard_at[who] = -WalkersScript.SILENT_MS - 1
	w.tick(Time.get_ticks_msec())
	if not a.ok or held.ticket != a.ticket or who in w.out or who not in farm._bath_turns:
		return "An outdoor pose took the new sponge."
	held.from = 0
	if not _ask(guest, &"bath_rub", [a.ticket, 0]).ok:
		return "Could not scrub."
	var b := farm.bath_start(7, 1)
	if not b.ok or b.clean != 1 or _ask(guest, &"bath_rub", [b.ticket, 2]).ok:
		return "Host did not join at the same spot or lent a ticket."
	var watcher := _join()
	if not watcher or not _both(func() -> bool:
		var poses: Dictionary = watcher.commands.walkers.bath_poses
		return poses.get(who, {}).get("clean") == 1 and poses.get(ME, {}).get("phase") == "rub"):
		return "Late watcher missed a sponge."
	for patch: int in range(1, 9):
		farm._bath_turns[ME].from = 0
		if not farm.bath_rub(b.ticket, patch).ok:
			return "Partner could not finish."
	var args := [a.ticket, CLEAN]
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"bath_finish", args).ok or who not in farm._bath_turns:
		return "Lost request paid."
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"bath_finish", args).ok or who in farm._bath_turns:
		return "Lost answer did not pay."
	var xp := farm.skill_xp("robotics", who)
	if not _ask(guest, &"bath_finish", args).ok or not farm.bath_finish(b.ticket, CLEAN).shared:
		return "Could not repeat a finish or share a find."
	if xp == 0 or xp != farm.skill_xp("robotics", who) or xp != farm.skill_xp("robotics", ME) or TradeRules.stock(farm, BotBath.deal(384, 7).good) != 1:
		return "The second sponge changed the pay."
	if not _both(func() -> bool: return watcher.commands.walkers.bath_poses.get(who, {}).get("phase") == "cheer"):
		return "Watcher missed the splash."
	return "" if farm.skill_xp("robotics", watcher.commands.state.local_player_id) == 0 else "Watcher paid."

func test_save() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(384)
	var why: String = _save(farm)
	farm.free()
	return why

func _save(farm: GameStateScript) -> String:
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0]}}
	farm.bot_baths = book
	var data := farm.farm_to_dict()
	if farm.farm_from_dict(data) != "" or book != farm.bot_baths:
		return "Lost the visit."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys(), 1):
		return "Too many bathers."
	for bad: Variant in [0, [], null, {"day": -1, "done": {}}, {"day": 0.0, "done": {}}, {"day": 1, "done": []},
			{"day": day, "done": {"cat": [0]}}, {"day": day, "done": {}, "extra": true}, {"day": day, "done": {ME: 1}},
			{"day": day, "done": {ME: [0.0]}}, {"day": day, "done": {ME: [0, 0]}}, {"day": day, "done": {ME: [1]}}]:
		data.bot_baths = bad
		if farm.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.bot_baths = {"day": day + 1, "done": {ME: [0]}}
	if farm.farm_from_dict(data) != "" or not farm.bot_baths.done.is_empty():
		return "Wrong day."
	data.erase("bot_baths")
	if farm.farm_from_dict(data) != "" or not farm.bot_baths.is_empty():
		return "Old farm."
	var who := "player_2"
	farm.bot_baths = book.duplicate(true)
	farm.bot_baths.done[who] = [0]
	farm.guest_ids["old"] = who
	farm._bath_turns[who] = {"ticket": 3}
	farm._bath_answers[who] = {"ticket": 1}
	var heard := []
	farm.bot_baths_changed.connect(func() -> void: heard.append(true))
	farm._forget_a_guest([ME])
	if heard.size() != 1 or farm.bot_baths != book or who in farm._bath_turns or who in farm._bath_answers:
		return "Forgotten guest kept a bath."
	farm.new_farm()
	return "" if farm.bot_baths.is_empty() else "Another farm kept the bath."

func test_phone_and_inputs() -> String:
	var root := GameState.get_tree().root
	var old := [GameSettings.path, MinigameSettings.path, root.content_scale_size, root.content_scale_factor, FarmCommands.remote, RoverController.input_blocked]
	GameSettings.path = "user://bath_test.cfg"
	MinigameSettings.path = "user://bath_mode_test.cfg"
	GameSettings.set_sound_volume(0)
	GameSettings.set_text_size(1.25)
	root.content_scale_size = Vector2i(640, 360)
	var result: String = await Room.State.new()._with_state(_pages.bind(root))
	root.content_scale_size = old[2]
	root.content_scale_factor = old[3]
	GameSettings.path = old[0]
	MinigameSettings.path = old[1]
	GameSettings.reset()
	FarmCommands.remote = old[4]
	RoverController.input_blocked = old[5]
	CoopWalkers.bath_poses.erase(ME)
	GameState._bath_answers.erase(ME)
	return result

func _key() -> InputEventAction:
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	return key

func _pages(root: Window) -> String:
	GameState.player_places[ME] = [ZonePresence.DOME, 0]
	GameState.bot_baths = {}
	for mode: int in [0, 1, 2, 3]:
		MinigameSettings.set_mode(mode)
		GameSettings.set_reduced_effects(mode == 2)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4 + mode, 12)
		var page := BotBathUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(GameClock.get_day_index())
		for frame: int in 4:
			await root.get_tree().process_frame
		var why := _scrub(page, mode)
		if why == "" and mode == 0:
			why = await _full_stores(page)
		page.close()
		if why != "":
			return why
	return await _replies(root)

## Play test: a full store said "Your pack is full", but the find goes to the farm stores.
func _full_stores(page: BotBathUI) -> String:
	page._thanks({"ok": true, "full": true, "shared": false})
	await page.get_tree().process_frame
	var item := TradeRules.good_name(page._row.good)
	if not page._hint.text.ends_with("The farm stores can't hold any more %s, so the find was left behind. Use some to make room." % item):
		return "Full stores said: " + page._hint.text
	return "" if page.get_viewport_rect().grow(1).encloses(page._panel.get_global_rect()) else "The full-stores words don't fit."

func _scrub(page: BotBathUI, mode: int) -> String:
	if not page.get_viewport_rect().grow(1).encloses(page._panel.get_global_rect()) or not page._track.has_focus() or not page._ticket:
		return "Missing ticket, focus or room for text."
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 1
	page._input(stick)
	page._process(0.3)
	if page._soap.count(0.0) != BotBath.PATCHES or not page._rest:
		return "Held stick."
	stick.axis_value = 0
	page._input(stick)
	page._process(0.1)
	if mode == 0 or mode == 3:
		page._input(_key())
	elif mode == 2:
		stick.axis_value = 1
		page._input(stick)
	else:
		var down := InputEventMouseButton.new()
		down.button_index = MOUSE_BUTTON_LEFT
		down.pressed = true
		down.position = page._track.global_position + page._center(0)
		page._input(down)
	for i: int in (0 if mode == 3 else 9):
		if mode == 1:
			var move := InputEventMouseMotion.new()
			move.position = page._track.global_position + page._center(i)
			page._input(move)
		GameState._bath_turns[ME].from = 0
		var mask := page._clean
		page._process(page._seconds * 0.5)
		if page._soap[page._part] <= 0 or page._clean != mask:
			return "No live feedback."
		page._process(page._seconds * 0.51)
		if page._clean == mask:
			return "No progress on mode %d." % mode
	page._process(0.01)
	page._input(_key())
	page._process(0.53)
	if page._pending or page._closed or not page._bot.eyes.visible or not page._hint.text.contains("Robotics XP"):
		return "Missing result or a double press closed the page."
	if page._bot.drops.is_empty() != (mode == 2):
		return "Wrong spray."
	page._process(2.5)
	return "" if page._bot.gift.visible else "No thank-you find."

func _replies(root: Window) -> String:
	FarmCommands.guest = true
	var host := {"hold": false, "sent": [], "lost": true}
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args])
		if action == &"bath_start":
			while host.hold:
				await root.get_tree().process_frame
			return {"ok": true, "ticket": 33, "mode": 0, "level": 1, "clean": 0}
		if action == &"bath_rub":
			return null if host.lost else {"ok": false, "reason": "Another rub."}
		return ""
	for how: String in ["retry", "esc", "pad", "close", "load"]:
		host.hold = how != "retry"
		var page := BotBathUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(GameClock.get_day_index())
		page._process(0.1)
		if how == "retry":
			page._input(_key())
			page._process(3)
			if not page._retry or not page._hint.text.contains("No reply"):
				page.close()
				return "Missing lost answer."
			host.lost = false
			page._process(0.1)
			page._input(_key())
			var kept := page._track.has_focus() and page._soap[8] == 1 and page._hint.text.contains("Another rub.")
			page.close()
			if not kept:
				return "Refusal lost work or focus."
			continue
		if how == "esc":
			var key := _key()
			key.action = &"ui_cancel"
			page._input(key)
		elif how == "pad":
			var back := InputEventJoypadButton.new()
			back.button_index = JOY_BUTTON_B
			back.pressed = true
			page._input(back)
		elif how == "load":
			GameState.farm_loaded.emit()
		else:
			(page._title.get_parent().get_child(1) as Button).pressed.emit()
		host.hold = false
		if not page._closed or [&"bath_cancel", [page._page]] not in host.sent:
			page.close()
			return "Could not cancel before the answer."
		await root.get_tree().process_frame
	return ""
