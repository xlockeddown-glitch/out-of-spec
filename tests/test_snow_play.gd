extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const P := SnowPlay.CENTER
const STYLE := "Tall/Bucket/Smile/Twigs"

func _make(farm: GameStateScript, who: String, slot: int, hits: int = 0) -> Dictionary:
	var turn := farm.snow_start(slot, GameClock.get_day_index(), "" if slot == -1 else STYLE, 0, who)
	if not turn.ok:
		return turn
	farm._snow_turns[who].from = 0
	return farm.snow_finish(turn.ticket, hits, who)

func test_limits_and_reload() -> String:
	return _play(_limits)

func _limits(farm: GameStateScript, guest: Node) -> String:
	var day := GameClock.get_day_index()
	var walkers: Node = farm.walkers_node
	_walk(ME, Vector2.ZERO)
	if farm.snow_start(0, day, STYLE, 0).ok or farm.snow_start(-1, day, "", 0).ok:
		return "Accepted a distant walker."
	_walk(ME, P)
	walkers.riding[ME] = GameState.ROVER
	if farm.snow_start(-1, day, "", 0).ok:
		return "Still riding."
	walkers.riding.clear()
	if guest.commands.problem(&"snow_start", ["0", day, STYLE, 0]) == "" or farm.snow_start(0, day, "boots", 0).ok:
		return "Bad request."
	farm.dug[Terrain.cell_at(P)] = 1
	if farm.snow_start(-1, day, "", 0).ok:
		return "Dug cell."
	farm.dug.clear()
	_walk(ME, P)
	var early := farm.snow_start(-1, day, "", 0)
	if not early.ok or farm.snow_finish(early.ticket, 0).ok or not farm.snow_play.is_empty():
		return "An instant angel left a mark."
	_walk(ME, SnowPlay.STANDS[1])
	var stand := farm.snow_start(1, day, STYLE, 0)
	if not stand.ok or farm.snow_finish(stand.ticket, 3).ok:
		return "Skipped the stack."
	_walk(ME, P)
	var canceled := farm.snow_start(-1, day, "", 0)
	if not canceled.ok or farm.snow_cancel(canceled.ticket) != "" or ME in walkers.angels or farm.snow_finish(canceled.ticket, 0).ok:
		return "Canceled angel stayed."
	var xp := farm.skill_xp("stamina", ME)
	for i: int in 3:
		_walk(ME, P + Vector2((i - 1) * 2, 0))
		if not _make(farm, ME, -1).ok or farm.snow_start(-1, day, "", 0).ok:
			return "Overlapping marks."
	_walk(ME, P + Vector2.DOWN * 2)
	if farm.snow_start(-1, day, "", 0).ok:
		return "Fourth angel."
	for slot: int in 3:
		_walk(ME, SnowPlay.STANDS[slot])
		if not _make(farm, ME, slot).ok:
			return "Stand refused."
	if farm.snow_start(2, day, STYLE, 0).ok or farm.skill_xp("stamina", ME) != xp + 3:
		return "Double pay or occupied stand."
	var saved := farm.farm_to_dict()
	if farm.farm_from_dict(saved) != "" or farm.snow_play != saved.snow_play:
		return "Reload."
	_walk(ME, SnowPlay.STANDS[0])
	if not farm.snow_remove(0, day, 1).ok or not _make(farm, ME, 0, 3).ok or farm.snow_remove(0, day, 1).ok or farm.skill_xp("stamina", ME) != xp + 3:
		return "Stale removal or paid again."
	for bad: Variant in [null, 3, {"day": day + 1}, {"built": -1}, {"found": ["Boot"]}, {"angels": [false]}, {"friends": ["hat"]}]:
		saved.snow_play = {ME: farm.snow_play[ME].merged(bad, true) if bad is Dictionary else bad}
		if farm.farm_from_dict(saved) == "":
			return "Accepted broken snow."
	for value: Variant in [P + Vector2(8, 0), Vector2.INF, "bad", Vector2(NAN, 0)]:
		saved.snow_play = farm.snow_play.duplicate(true)
		saved.snow_play[ME].angels[0].at = value
		if farm.farm_from_dict(saved) == "":
			return "Invalid position."
	for bad: Dictionary in [{"day": day + 1}, {"style": STYLE + "/Boot"}, {"slot": 4}, {"lean": 1}, {"bird": "yes"}]:
		saved.snow_play = farm.snow_play.duplicate(true)
		var friends: Array = saved.snow_play[ME].friends
		friends[0].merge(bad, true)
		if farm.farm_from_dict(saved) == "":
			return "Accepted a broken friend."
	saved.erase("snow_play")
	return "" if farm.farm_from_dict(saved) == "" and farm.snow_play.is_empty() else "Old farm."

func test_shared_marks_and_late_answers() -> String:
	return _play(_share)

func _sync_snow(farm: GameStateScript, copy: GameStateScript) -> bool:
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.snow_play == farm.snow_play)

func _share(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who := copy.local_player_id
	var day := GameClock.get_day_index()
	var xp := farm.skill_xp("stamina", who)
	_walk(ME, P)
	_walk(who, P + Vector2.RIGHT * 1.96)
	var told: Array = []
	guest.late_answer.connect(func(action: StringName, args: Array, answer: Variant) -> void: told.append([action, args, answer]))
	for slot: int in [-1, 0]:
		if slot == 0:
			_walk(who, SnowPlay.STANDS[0])
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(SessionScript.BURST)
		var turn: Dictionary = _ask(guest, &"snow_start", [slot, day, "" if slot == -1 else STYLE, 0])
		if not turn.ok or (slot == -1 and not _make(farm, ME, -1).ok):
			return "No shared start."
		farm._snow_turns[who].from = 0
		guest.answer_timeout_ms = -1
		told.clear()
		var lost := _request(guest, &"snow_finish", [turn.ticket, 0])
		if not _both(func() -> bool: return not told.is_empty()) or lost[0].reason != FarmCommands.MAYBE_DONE_TEXT or told[0] != [&"snow_finish", [turn.ticket, 0], {"ok": true}]:
			return "No late finish."
		guest.answer_timeout_ms = 3000
		_walk(who, P + Vector2.DOWN * 2)
		if _ask(guest, &"snow_finish", [turn.ticket, 0]).ok:
			return "Repeated ticket."
	if not _sync_snow(farm, copy) or "Hands" not in copy.snow_play[ME].found or "Hands" not in copy.snow_play[who].found:
		return "Missing heart."
	if farm.skill_xp("stamina", who) != xp + 3 or farm.snow_play[who].angels.size() != 1:
		return "Repeat paid twice."
	guest.leave()
	if not _both(func() -> bool: return not farm.walkers_node.is_out(who)):
		return "Still present."
	var again := _session()
	again.profile._key = guest.profile._key
	var sync := _watch(again)
	again.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm()) or again.commands.state.local_player_id != who:
		return "Could not rejoin."
	copy = again.commands.state
	_walk(who, P + Vector2.DOWN * 2)
	if not _make(farm, who, -1).ok or farm.skill_xp("stamina", who) != xp + 3:
		return "Rejoin paid twice."
	for offset: int in [1, 4, 5]:
		GameClock.elapsed_days = day - 1 + offset
		farm._on_day_started(day + offset)
		if not _sync_snow(farm, copy) or not copy.snow_play[who].angels.is_empty() or copy.snow_play[who].friends.size() != int(offset < 5):
			return "Wrong thaw on day %d." % offset
	return ""

func test_open_ground() -> String:
	var box := SnowPlay.PATCH.grow(2)
	if box.intersects(SnowBank.footprint().expand(Vector2(32, -98))) or Terrain.cell_at(P) not in LayoutSweep._reachable(LayoutSweep.fixed_cells()):
		return "Bank or approach blocked."
	var heights := PackedFloat32Array()
	for x: int in range(-12, 13):
		for z: int in range(-12, 13):
			var at := P + Vector2(x, z) * 0.5
			var cell := Terrain.cell_at(at)
			if BiomeData.on_road(at) or DrawnPaths.on_drawn_path(at) or Terrain.is_near_water(cell) or WestRiver.is_near(cell) or BiomeMarkers.is_pad_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
				return "Ground already taken at %s." % at
			if maxi(absi(x), absi(z)) <= 8:
				heights.append(Terrain.height(at, {}))
			if SnowPlay.reserved(cell) and GameState.dig_problem(cell) != SnowPlay.KEEP:
				return "Dig at %s." % cell
	heights.sort()
	print("Patch height range ", heights[-1] - heights[0])
	if heights[-1] - heights[0] > 0.42:
		return "Too steep."
	var doors: Dictionary[String, Vector2] = {}
	for id: String in StoryTracks.IDS:
		doors[id] = preload("res://tests/test_umbra_site.gd").WELL_AT if id == "well" else StoryTracks.door(id, GameState)
	for seed: int in [1, 384, 808]:
		for path: PackedVector2Array in StoryTracks.plan(seed, doors).values():
			for point: Vector2 in path:
				if SnowPlay.covers(point, StoryTracks.HALF_M):
					return "On a story track."
		for spot: Dictionary in Forage.layout(seed, 3).finds:
			if box.has_point(spot.at):
				return "On a find."
		for foot: Rect2 in FrostDressing.feature_footprints(seed).values():
			if box.intersects(foot):
				return "Frost on a stand."
	return ""

func test_pose_with_a_joiner() -> String:
	return _play(_pose)

func _pose(farm: GameStateScript, guest: Node) -> String:
	var walkers: Node = farm.walkers_node
	var who: String = guest.commands.state.local_player_id
	for why: String in ["move", "ride", "leave"]:
		_walk(who, P)
		var start := farm.snow_start(-1, GameClock.get_day_index(), "", 0, who)
		if not start.ok or not walkers.hands_busy(who) or start.has("bird"):
			return "No pose or early surprise."
		if why == "move":
			if not _both(func() -> bool: return who in guest.commands.walkers.angels):
				return "Pose missing."
			var newcomer := _join()
			if not newcomer or not _both(func() -> bool: return who in newcomer.commands.walkers.angels):
				return "No replay."
			_walk(who, P + Vector2.RIGHT)
		elif why == "ride":
			walkers.riding[who] = GameState.ROVER
		else:
			guest.leave()
			_both(func() -> bool: return not walkers.is_out(who))
		walkers.tick(Time.get_ticks_msec())
		if who in walkers.angels or who in farm._snow_turns or farm.snow_finish(start.ticket, 0, who).ok:
			return "Still down after " + why
	return ""

func test_stack() -> String:
	for good: bool in [true, false]:
		var game := SnowStack.new(0)
		for i: int in 601:
			game.step(0.01, i % 200 == (100 if good else 35))
		if game.hits != (3 if good else 0):
			return "Wrong stack."
	return ""

func test_bird() -> String:
	return _play(_bird)

func _bird(farm: GameStateScript, _guest: Node) -> String:
	var birds := 0
	_walk(ME, SnowPlay.STANDS[2])
	for day: int in range(1, 241):
		GameClock.elapsed_days = day - 1
		SnowPlay.thaw(farm.snow_play, day)
		var turn := farm.snow_start(2, day, STYLE, 1)
		if not turn.ok or turn.size() != 2 or not farm.snow_finish(turn.ticket, 3).ok:
			return "Early hint or no easy build."
		var b := SnowPlay.friend(farm.snow_play, 2)
		birds += int(b.bird)
		if b.lean or not farm.snow_remove(2, day, 1).ok:
			return "Wrong easy build."
	return "" if birds in range(8, 36) else "Bird visits %d." % birds

func test_builder_page() -> String:
	var root := GameState.get_tree().root
	var before := root.content_scale_factor
	var blocked := RoverController.input_blocked
	var paused := GameClock.paused
	var mode := MinigameSettings.mode()
	var still := GameSettings.reduced_effects()
	var sent: Array = []
	root.content_scale_factor = 1.25
	MinigameSettings.set_mode(0)
	GameSettings.set_reduced_effects(false)
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		sent.append([action, args])
		if action == &"snow_start":
			return {"ok": true, "ticket": 808}
		return "" if action == &"snow_cancel" else null
	var why := await _page(root, sent)
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	MinigameSettings.set_mode(mode)
	GameSettings.set_reduced_effects(still)
	GameClock.paused = paused
	root.content_scale_factor = before
	return why if RoverController.input_blocked == blocked else "Still blocked."

func _page(root: Window, sent: Array) -> String:
	var why := ""
	for phase: int in 4:
		var page := SnowPage.new()
		root.add_child(page)
		await root.get_tree().process_frame
		page._fit()
		var room := page.size * Vector2(FieldPhoneHUD.left_anchor(page.size), 1)
		if not page._back.has_focus() or not Rect2(Vector2.ZERO, room).encloses(page.paper.get_global_rect()):
			why = "Unsafe first focus or phone overlap."
		for down: bool in [true, false]:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.position = page.keys[2].get_global_rect().get_center()
			mouse.global_position = mouse.position
			mouse.pressed = down
			root.push_input(mouse, true)
		page.keys[4].grab_focus()
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = true
		root.push_input(key)
		page.keys[8].grab_focus()
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_A
		pad.pressed = true
		root.push_input(pad)
		if page.picks != PackedStringArray(["Tiny", "Bucket", "Surprised", "Twigs"]):
			why = "Choice input %s." % str(page.picks)
		if phase >= 1:
			GameSettings.set_reduced_effects(phase == 3)
			page._ask()
			if phase == 3:
				if page.game or page._lost.is_empty():
					why = "Reduced motion or timeout."
			elif page.game:
				GameClock.paused = true
				var elapsed := page.game.elapsed
				page._process(0.1)
				if page.game.elapsed != elapsed:
					why = "Sway during pause."
				GameClock.paused = false
				if phase == 2:
					page._finish(1)
					CoopSession.late_answer.emit(&"snow_finish", [808, 1], {"ok": false, "reason": "Stand taken."})
					if page._hint.text != "Stand taken." or page.picks[0] != "Tiny":
						why = "Lost choices after refusal."
			else:
				why = "No stacking round."
		if phase == 1:
			pad.button_index = JOY_BUTTON_B
			root.push_input(pad)
		else:
			key.keycode = KEY_ESCAPE
			root.push_input(key)
		if not page._closed:
			page.close()
			why = "Can't cancel step %d." % phase
		await root.get_tree().process_frame
	return why if not sent.is_empty() else "Never asked."
