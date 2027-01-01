extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const P := SnowPlay.CENTER
const STYLE := "Tall/Bucket/Smile/Twigs"
const Tractor := preload("res://tests/test_earn_tractor.gd")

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
		if not _both(func() -> bool: return not told.is_empty()) or lost[0].reason != FarmCommands.MAYBE_DONE_TEXT or told[0].slice(0, 2) != [&"snow_finish", [turn.ticket, 0]] or not told[0][2].ok or not told[0][2].has("got"):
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
	var clock := GameClock.elapsed_days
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
	GameClock.elapsed_days = clock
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
		_click(root, page.keys[2], true)
		_click(root, page.keys[2], false)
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
			sent.clear()
			# The day turned while the page was open.
			GameClock.elapsed_days += 1
			if phase == 1:
				_click(root, page._build, true)
				_click(root, page._build, false)
			else:
				page._build.grab_focus()
				root.push_input(key if phase == 2 else pad)
			if sent.is_empty() or sent[0][0] != &"snow_start" or sent[0][1][1] != GameClock.get_day_index():
				why = "Build it asked for the wrong day."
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
					var stacked := _round(root, page, [key, pad])
					if stacked != "":
						why = stacked
					CoopSession.late_answer.emit(&"snow_finish", [808, 3], {"ok": false, "reason": "Stand taken."})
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

func _click(root: Window, button: Button, down: bool) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = button.get_global_rect().get_center()
	mouse.global_position = mouse.position
	mouse.pressed = down
	root.push_input(mouse, true)

# One ball each by mouse, key and pad, with the page's own clock running the round.
func _round(root: Window, page: SnowPage, presses: Array) -> String:
	for code: Key in [KEY_TAB, KEY_RIGHT, KEY_UP]:
		var nudge := InputEventKey.new()
		nudge.keycode = code
		nudge.pressed = true
		root.push_input(nudge)
		if not page._drop.has_focus():
			return "Focus left Stack."
	var game := page.game
	for i: int in 601:
		if page.game == null:
			break
		if i % 200 == 100:
			if i == 100:
				_click(root, page._drop, true)
			else:
				root.push_input(presses[i / 200 - 1])
			if not game.landed:
				return "Stack %d waited for the release." % (i / 200)
			if i == 100:
				_click(root, page._drop, false)
		page._process(0.01)
	if page.game or game.hits != 3 or page._lost != [808, 3]:
		return "Round ended with %d hits." % game.hits
	return ""

class Link:
	signal reply(answer: Variant)
	var sent: Array = []
	func ask(action: StringName, args: Array) -> Variant:
		sent.append([action, args])
		if action == &"snow_cancel":
			return ""
		return await reply
	func count(action: StringName) -> int:
		return sent.filter(func(row: Array) -> bool: return row[0] == action).size()

func _on_view(body: Callable) -> String:
	var root := GameState.get_tree().root
	var held := FarmCommands.guest
	var who := GameState.local_player_id
	var link := Link.new()
	var view := SnowPlayView.new()
	var said: Array[String] = []
	view.line.connect(func(words: String) -> void: said.append(words))
	root.add_child(view)
	view.set_process(false)
	FarmCommands.guest = true
	FarmCommands.remote = link.ask
	var why: String = body.call(view, link, said)
	FarmCommands.cancel_wait()
	FarmCommands.guest = held
	FarmCommands.remote = Callable()
	CoopWalkers.angels.erase(who)
	view.free()
	return why

func _esc() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	GameState.get_tree().root.push_input(key)

func test_escape_while_waiting() -> String:
	return _on_view(_escape)

func _escape(view: SnowPlayView, link: Link, said: Array[String]) -> String:
	var held := GameState.snow_play
	var who := GameState.local_player_id
	var angel := {"snow": -1, "reason": ""}
	view.use(angel)
	_esc()
	if FarmCommands._waiting or view._waiting or link.sent[-1] != [&"snow_cancel", [0]]:
		return "Esc left the start waiting."
	link.reply.emit({"ok": true, "ticket": 5})
	if link.sent[-1] != [&"snow_cancel", [5]] or view._ticket:
		return "A late start kept its turn."
	view.use(angel)
	link.reply.emit({"ok": true, "ticket": 6})
	CoopWalkers.angels[who] = {"at": P, "start": Time.get_ticks_msec()}
	var panel := Control.new()
	panel.add_to_group(QuestsUI.MODAL_GROUP)
	view.get_tree().root.add_child(panel)
	_esc()
	panel.free()
	if view._ticket != 6:
		return "Esc for a panel stopped the angel."
	view._process(3.1)
	if link.sent[-1] != [&"snow_finish", [6, 0]]:
		return "No finish."
	_esc()
	if FarmCommands._waiting or view._waiting or link.sent[-1] != [&"snow_cancel", [6]]:
		return "Esc left the finish waiting."
	link.reply.emit({"ok": false, "reason": "Old."})
	var day := GameClock.get_day_index()
	GameState.snow_play = {who: {"friends": [{"slot": 0, "day": day, "number": 1}], "angels": []}}
	var cancels := link.count(&"snow_cancel")
	view.use({"snow": 0, "reason": ""})
	var asked: bool = link.sent[-1] == [&"snow_remove", [0, day, 1]]
	_esc()
	GameState.snow_play = held
	link.reply.emit({"ok": true})
	if not asked or FarmCommands._waiting or view._waiting:
		return "Esc left the removal waiting."
	if link.count(&"snow_cancel") != cancels:
		return "A removal sent a needless cancel."
	return "" if said.is_empty() else "Said %s." % str(said)

## Play test: an angel was made and the game said nothing.
func test_an_angel_says_what_happened() -> String:
	return _on_view(_angel_told)

func _angel_told(view: SnowPlayView, link: Link, said: Array[String]) -> String:
	for xp: Dictionary in [{"stamina": 1}, {}]:
		said.clear()
		view.use({"snow": -1, "reason": ""})
		link.reply.emit({"ok": true, "ticket": 9})
		CoopWalkers.angels[GameState.local_player_id] = {"at": P, "start": Time.get_ticks_msec()}
		view._process(3.1)
		link.reply.emit({"ok": true, "got": {"xp": xp}})
		var expected := "You made a snow angel. " + ("Only the first one each day earns XP." if xp.is_empty() else "You earned 1 Stamina XP.")
		if said != [expected]:
			return "An angel said %s." % str(said)
	return ""

func test_late_refusal_is_told() -> String:
	return _on_view(_refused_late)

func _refused_late(view: SnowPlayView, link: Link, said: Array[String]) -> String:
	for good: bool in [false, true]:
		said.clear()
		view.use({"snow": -1, "reason": ""})
		link.reply.emit({"ok": true, "ticket": 9})
		CoopWalkers.angels[GameState.local_player_id] = {"at": P, "start": Time.get_ticks_msec()}
		view._process(3.1)
		link.reply.emit(null)
		if said != [FarmCommands.MAYBE_DONE_TEXT] or view._ticket or view._waiting:
			return "Lost finish said %s." % str(said)
		CoopSession.late_answer.emit(&"snow_finish", [8, 0], {"ok": false, "reason": "Other."})
		CoopSession.late_answer.emit(&"snow_finish", [9, 0], {"ok": good, "reason": "Too close."})
		CoopSession.late_answer.emit(&"snow_finish", [9, 0], {"ok": good, "reason": "Too close."})
		var late: String = SnowPlayView.angel_words({"ok": true}) if good else "Too close."
		if said.size() != 2 or said[1] != late:
			return "Late answer said %s." % str(said)
	return ""

func test_line_before_the_place() -> String:
	return _play(_early_line)

func _early_line(_farm: GameStateScript, guest: Node) -> String:
	var walkers: Node = guest.commands.walkers
	var lie := Vector3(P.x, 0, P.y)
	for why: String in ["move", "leave"]:
		walkers.out[ME] = [P.x + 1.5, 0.0, P.y, 0.0, 0.0]
		walkers._show_line(ME, "snow", lie)
		walkers.tick(Time.get_ticks_msec())
		if ME not in walkers.angels:
			return "The angel went before its place came."
		walkers.out[ME] = [P.x, 0.0, P.y, 0.0, 0.0]
		walkers.tick(Time.get_ticks_msec())
		if ME not in walkers.angels:
			return "The angel went on arrival."
		if why == "move":
			walkers.out[ME] = [P.x + 1.5, 0.0, P.y, 0.0, 0.0]
		else:
			walkers.out.erase(ME)
		walkers.tick(Time.get_ticks_msec())
		if ME in walkers.angels:
			return "The angel stayed after " + why
	return ""

func test_removal_refusals() -> String:
	return _play(_removals)

func _removals(farm: GameStateScript, guest: Node) -> String:
	var day := GameClock.get_day_index()
	var who: String = guest.commands.state.local_player_id
	_walk(ME, SnowPlay.STANDS[0])
	_walk(who, SnowPlay.STANDS[0])
	var early := farm.snow_start(0, day, STYLE, 0)
	if not early.ok or not is_inf(farm._snow_turns[ME].until):
		return "A pause can end a stand's turn."
	farm.snow_cancel(early.ticket)
	if not _make(farm, ME, 0).ok:
		return "No friend."
	var before := farm.snow_play.duplicate(true)
	for args: Array in [[0, day, 1, who], [0, day - 1, 1, ME], [0, day, 2, ME], [1, day, 1, ME]]:
		if farm.snow_remove.callv(args).ok:
			return "Removed with %s." % str(args)
	_walk(ME, SnowPlay.STANDS[0] + Vector2.DOWN * 9)
	if farm.snow_remove(0, day, 1).ok or farm.snow_play != before:
		return "Removed from afar."
	_walk(ME, SnowPlay.STANDS[0])
	return "" if farm.snow_remove(0, day, 1).ok else "Maker refused."

func test_name_with_a_stop() -> String:
	var who := GameState.local_player_id
	var held := GameState.snow_play
	var kept: Variant = GameState.player_loadouts.get(who)
	var out: Dictionary = CoopWalkers.out.duplicate()
	var day := GameClock.get_day_index()
	var friends: Array = []
	for slot: int in 3:
		friends.append({"slot": slot, "day": day, "number": slot + 1, "style": STYLE, "lean": false, "bird": false})
	GameState.player_loadouts[who] = {"name": "Dr. Lin"}
	GameState.snow_play = {who: {"friends": friends, "angels": []}}
	CoopWalkers.out[who] = [SnowPlay.STANDS[1].x, 0.0, SnowPlay.STANDS[1].y, 0.0, 0.0]
	var view := SnowPlayView.new()
	GameState.get_tree().root.add_child(view)
	var row := view.target()
	view.free()
	CoopWalkers.out.assign(out)
	GameState.snow_play = held
	if kept == null:
		GameState.player_loadouts.erase(who)
	else:
		GameState.player_loadouts[who] = kept
	return "" if row.get("verb") == "Take yours down. Next stand in 5 days." else "Said %s." % str(row)

func test_note_or_panel_keeps_the_angel() -> String:
	return Tractor.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var walker: Walker = farm._walkers._own
		var foot := Vector2(walker.global_position.x, walker.global_position.z)
		CoopWalkers.angels[ME] = {"at": foot, "start": Time.get_ticks_msec()}
		RoverController.input_blocked = true
		walker._physics_process(0.016)
		RoverController.input_blocked = false
		var kept: bool = ME in CoopWalkers.angels
		CoopWalkers.angels.erase(ME)
		return "" if kept else "A panel ended the angel.")
