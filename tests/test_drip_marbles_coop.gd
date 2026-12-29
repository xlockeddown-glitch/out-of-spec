extends "res://tests/coop_farm.gd"

const Rules := preload("res://tests/test_drip_marbles.gd")
const Eggs := preload("res://tests/test_egg_runs.gd")
const Buttons := preload("res://tests/test_mug_trays.gd")
const ME := GameState.HOST_PLAYER_ID
const Mode := MinigameSettings.Mode
const MINE := MineCrawl.ID

func _new_session() -> Node:
	return Eggs.Lossy.new()

func _stand(farm: Node, who: String, at: Vector3, area: String = MINE) -> void:
	farm._walkers().in_area[who] = {"area": area, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}

func _bowl(farm: Node, slot: int = 0) -> Vector3:
	return DripMarbles.center(slot, DripMarbles.place(farm, slot, GameClock.get_day_index()))

func test_guest_and_late_join() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	farm.walk_areas[MINE] = {"levers": ["l0"]}
	for wait: int in 60:
		if DripMarbles.place(farm, 0, GameClock.get_day_index()) == Vector2i(8, 2):
			break
		GameClock.elapsed_days += 1.0
	if DripMarbles.place(farm, 0, GameClock.get_day_index()) != Vector2i(8, 2):
		return "No day put the bowl at (8, 2)."
	var day := GameClock.get_day_index()
	var at := _bowl(farm)
	var args := [0, day, Mode.SHARP, -14]
	if _ask(guest, &"marble_start", args).ok:
		return "Played outside the cave."
	_stand(farm, who, at + Vector3.RIGHT * 5)
	if _ask(guest, &"marble_start", args).ok:
		return "Played too far away."
	# (6, 2): walkable and in reach, with the rock at (7, 2) between.
	_stand(farm, who, at + Vector3.LEFT * 3.2)
	if _ask(guest, &"marble_start", args).ok:
		return "Reached through the rock."
	_stand(farm, who, _bowl(farm, 3), SingingCave.ID)
	if _ask(guest, &"marble_start", [3, day, Mode.OFF, -15]).ok:
		return "Played in a closed room."
	for id: String in [ME, who]:
		_stand(farm, id, at)
	var host := farm.marble_start(0, day, Mode.OFF)
	var guest_turn: Dictionary = _ask(guest, &"marble_start", args)
	if not host.ok or not guest_turn.ok or not farm.holding_turn(ME) or not farm.holding_turn(who):
		return "Could not share the bowl."
	if _ask(guest, &"marble_start", args) != guest_turn:
		return "Lost the first ticket."
	var late := _join()
	if late == null:
		return "Could not join during a roll."
	var walkers: Node = late.commands.walkers
	if not _both(func() -> bool: return walkers.marble_poses.has(who)):
		return "No crouch for the late arrival."
	walkers.tick(Time.get_ticks_msec())
	if walkers.marble_poses != {who: MINE}:
		return "Lost the crouch before the first walk or crouched for Off."
	var row := MarbleRing.deal(farm.world_seed, day, 0, guest_turn.level, guest_turn.mode)
	var finish := [guest_turn.ticket, Rules.answer(row)]
	var held: Dictionary = farm._marble_turns[who]
	held.from = Time.get_ticks_msec() + 5000
	if _ask(guest, &"marble_finish", finish).ok:
		return "Paid three rolls too soon."
	held.from = 0
	var repeated: int = (finish[1] & ~7) | ((finish[1] >> 3) & 7)
	var lumpy: int = (finish[1] & ~7) | row.bumps.find_custom(func(n: int) -> bool: return n != 0)
	for bad: int in [repeated, lumpy, 0]:
		if _ask(guest, &"marble_finish", [finish[0], bad]).ok or farm.skill_xp("hand_mining", who):
			return "Paid for bad rolls."
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	var before := [farm.gear_condition.duplicate(true), farm.walk_areas.duplicate(true), farm.action_counts.duplicate(true)]
	if _ask(guest, &"marble_finish", finish).ok or farm.holding_turn(who):
		return "Expected a lost reply to a paid turn."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("hand_mining", who)
	var replay: Dictionary = _ask(guest, &"marble_finish", finish)
	var source := DataManager.get_record(&"skills", "marble_" + row.rarity, "xp_sources")
	if not replay.ok or replay.xp != xp or xp != source.xp or farm.skill_xp("hand_mining", who) != xp:
		return "Lost the answer or paid twice."
	if not farm.marble_finish(host.ticket, 0).ok or farm.skill_xp("hand_mining", ME) != xp:
		return "The Off turn lost its place."
	if before != [farm.gear_condition, farm.walk_areas, farm.action_counts]:
		return "Changed a suit, deposit or action count."
	if _ask(guest, &"marble_start", args).ok or farm.marble_start(0, day, Mode.OFF).ok:
		return "Second go at the same bowl."
	_host_sync.send_farm()
	if not _both(func() -> bool: return walkers.marble_poses.is_empty() and guest.commands.state.marble_days == farm.marble_days):
		return "A crouch stayed or the book failed to arrive."
	GameClock.elapsed_days += 1
	_stand(farm, who, _bowl(farm))
	return "" if farm.marble_start(0, day + 1, Mode.OFF, who).ok else "No turn tomorrow."

func test_late_finishes() -> String:
	return _play(_late)

func _late(farm: GameStateScript, _guest_end: Node) -> String:
	var day := GameClock.get_day_index()
	var walkers: Node = farm._walkers()
	farm.walk_areas[MINE] = {"levers": ["l0"]}
	for why: String in ["cancel", "leave", "walk", "fall", "day"]:
		var slot := 2 if why == "fall" else 0
		var area := WalkArea.get_area(DripMarbles.AREAS[slot])
		_stand(farm, ME, _bowl(farm, slot), area.id)
		var start := farm.marble_start(slot, day, Mode.OFF, ME, -21)
		if not start.ok:
			return start.reason
		match why:
			"cancel":
				farm.marble_cancel(-21)
				var next := farm.marble_start(slot, day, Mode.OFF, ME, -22)
				farm.marble_cancel(-21)
				if not next.ok or not farm.holding_turn(ME) or farm.marble_finish(start.ticket, 0).ok:
					return "An old page or ticket affected the new turn."
				farm.cancel_turn(ME)
			"leave":
				walkers.leave_area(ME)
				_stand(farm, ME, _bowl(farm))
			"walk", "fall":
				_stand(farm, ME, area.cell_to_world(area.spawn_cell), area.id)
				walkers.tick(Time.get_ticks_msec())
				_stand(farm, ME, _bowl(farm, slot), area.id)
			"day":
				GameClock.elapsed_days += 1
		if farm.marble_finish(start.ticket, 0).ok or farm.skill_xp("hand_mining", ME) or farm.holding_turn(ME):
			return "Kept or paid a turn after " + why
	return ""

func test_page() -> String:
	var world := Rules.World.new()
	var saved := world._saved()
	var root := GameState.get_tree().root
	var held := [root.content_scale_size, root.content_scale_factor, GameClock.paused, GameClock._host_days,
		GameClock._host_limit, FarmCommands.remote, GameSettings.path, MinigameSettings.path]
	GameSettings.path = "user://test_drip_marbles.cfg"
	MinigameSettings.path = "user://test_drip_mode.cfg"
	GameSettings._config().set_value("sound", "volume", 0.0)
	GameSettings._config().set_value("screen", "text_size", 1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	GameClock.paused = true
	GameState.local_player_id = ME
	GameState.new_farm()
	GameState.set_world_seed(384)
	var problem := await _pages(root)
	FarmCommands.guest = false
	FarmCommands.remote = held[5]
	GameSettings.path = held[6]
	MinigameSettings.path = held[7]
	root.content_scale_size = held[0]
	root.content_scale_factor = held[1]
	world._put_back(saved)
	GameClock.paused = held[2]
	GameClock._host_days = held[3]
	GameClock._host_limit = held[4]
	return problem

func _pages(root: Window) -> String:
	GameState.walk_areas[MINE] = {"levers": ["l0"]}
	for day: int in range(1, 50):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		if DripMarbles.place(GameState, 0, day).x == 8:
			break
	GameClock._host_days = GameClock.elapsed_days
	GameClock._host_limit = GameClock.elapsed_days
	var wire := {"sent": [], "lost": true, "hold": false}
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		wire.sent.append([action, args.duplicate()])
		while wire.hold and action != &"marble_cancel":
			await root.get_tree().process_frame
		if action == &"marble_start":
			return {"ok": true, "ticket": 77, "level": 1, "mode": args[2]}
		if action == &"marble_cancel":
			return ""
		if wire.lost:
			wire.lost = false
			return null
		return {"ok": true, "ticket": 77, "xp": 5}
	var pads: Callable = Pads.list
	for how: String in ["moved", "play", "esc", "pad", "close", "held", "drift"]:
		FarmCommands.guest = how != "moved"
		wire.hold = how in ["esc", "close"]
		wire.sent.clear()
		var mode := Mode.SHARP if how in ["play", "held", "drift"] else Mode.OFF
		MinigameSettings._config().set_value(MinigameSettings.SECTION, "mode", mode)
		_stand(GameState, ME, _bowl(GameState))
		var before := Button.new()
		root.add_child(before)
		before.grab_focus()
		var blocked := RoverController.input_blocked
		if how in ["held", "drift"]:
			Pads.list = func() -> Array[int]: return [0] as Array[int]
			_stick(0.9 if how == "held" else 0.1)
		var page := DripMarblesUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, GameClock.get_day_index())
		for frame: int in 4:
			await root.get_tree().process_frame
		var problem := _stick_page(page, how) if how in ["held", "drift"] else _play_page(page, how, wire)
		page.close()
		if how in ["held", "drift"]:
			_stick(0.0)
			Pads.list = pads
		if RoverController.input_blocked != blocked or not before.has_focus():
			problem = "Did not restore input and focus."
		before.free()
		wire.hold = false
		await root.get_tree().process_frame
		if problem != "":
			return problem
	return ""

func _stick(pushed: float) -> void:
	var push := InputEventJoypadMotion.new()
	push.axis = JOY_AXIS_LEFT_X
	push.axis_value = pushed
	Input.parse_input_event(push)
	Input.flush_buffered_events()

# A held stick acts only after it is let go. A drifting one never counts as held.
func _stick_page(page: DripMarblesUI, how: String) -> String:
	page._process(0.1)
	if how == "held":
		_stick(0.95)
		if page._pick != 0:
			return "A held stick acted."
		_stick(0.0)
		page._process(0.1)
	_stick(0.9)
	return "" if page._pick == 1 else "The first push of a %s stick was lost." % how

func _play_page(page: DripMarblesUI, how: String, wire: Dictionary) -> String:
	var input := Buttons.new()
	var root := page.get_tree().root
	if not page.get_rect().encloses(page._panel.get_global_rect()):
		return "The panel runs off the phone."
	var axis := InputEventJoypadMotion.new()
	axis.axis = JOY_AXIS_LEFT_X
	axis.axis_value = 0.9
	root.push_input(axis, true)
	axis.axis_value = 0.0
	root.push_input(axis, true)
	if page._pick != 0:
		return "A held stick acted."
	page._process(0.1)
	if how == "moved":
		GameState.walk_areas[MINE] = {}
		input._press(page._go, "mouse")
		if page._closed or page._hint.text != DripMarbles.MOVED or GameState.holding_turn(ME) or GameState.skill_xp("hand_mining", ME):
			return "The cut-off bowl paid, stuck or gave no reason."
		GameState.walk_areas[MINE] = {"levers": ["l0"]}
		_stand(GameState, ME, _bowl(GameState))
		input._press(page._go, "key")
		return "" if page._ticket and GameState.holding_turn(ME) else "Could not try again."
	if how == "play":
		return _rolls(page, wire)
	if how == "close":
		input._press(page._back, "mouse")
	elif how == "esc":
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		input._key(root, esc)
	else:
		wire.hold = true
		input._press(page._go, "mouse")
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_B
		input._key(root, pad)
	var cancel := [77 if how == "pad" else page._page_id]
	return "" if page._closed and [&"marble_cancel", cancel] in wire.sent else "Could not close pending " + how

func _rolls(page: DripMarblesUI, wire: Dictionary) -> String:
	var root := page.get_tree().root
	var input := Buttons.new()
	var bumps: Array = page._row.bumps
	var lump: int = bumps.find_custom(func(n: int) -> bool: return n != 0)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = page._track.global_position + page._spot(lump)
	mouse.global_position = mouse.position
	page._age = 0
	input._key(root, mouse)
	if not page._queued or page._roll >= 0:
		return "A tap in the blur did not wait."
	page._process(1.05)
	page._process(MarbleRing.ROLL_S)
	if not page._cups.is_empty() or not page._hint.text.contains("bump"):
		return "The bump went through."
	var touch := InputEventScreenTouch.new()
	touch.position = page._track.global_position + page._spot(bumps.find(0))
	input._key(root, touch)
	page._process(MarbleRing.ROLL_S)
	if page._cups.size() != 1:
		return "Touch missed."
	GameSettings._config().set_value(GameSettings.SECTION, GameSettings.KEY_REDUCED_EFFECTS, true)
	for kind: String in ["key", "pad"]:
		var right: InputEvent
		if kind == "key":
			var key := InputEventKey.new()
			key.keycode = KEY_RIGHT
			right = key
		else:
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_DPAD_RIGHT
			right = pad
		var last := page._pick
		for i: int in bumps.size():
			input._key(root, right)
			if bumps[page._pick] == 0:
				break
		if (kind == "key" and page._pick == last) or bumps[page._pick] != 0:
			return "Could not select another round one."
		input._press(page._go, kind)
		if page._queued:
			page._process(1.1)
		page._process(MarbleRing.ROLL_S)
	if not page._lost or not page._go.has_focus() or page._sound.playing:
		return "No lost answer or made noise."
	input._press(page._go, "key")
	input._press(page._go, "key")
	if page._pending or page._closed or wire.sent.size() != 3 or wire.sent[1] != wire.sent[2] or wire.sent[1][1][0] != 77:
		return "Retry changed the ticket, paid twice or closed."
	return ""

func test_mining_path_bonus() -> String:
	return _play(_bonus)

# The "More hand mining XP" step raises a bowl's XP once, for its owner only.
func _bonus(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	farm.skill_picks = {who: ["hand_mining"]}
	farm.walk_areas[MINE] = {"levers": ["l0"]}
	var counts := farm.action_counts.duplicate(true)
	var raised := false
	for i: int in 20:
		var day := GameClock.get_day_index()
		for id: String in [ME, who]:
			_stand(farm, id, _bowl(farm))
			var turn := farm.marble_start(0, day, Mode.OFF, id)
			if not turn.ok:
				return turn.reason
			var row := MarbleRing.deal(farm.world_seed, day, 0, turn.level, turn.mode)
			var source := DataManager.get_record(&"skills", "marble_" + row.rarity, "xp_sources")
			var before := farm.skill_xp("hand_mining", id)
			var paid := farm.marble_finish(turn.ticket, 0, id)
			var again := farm.marble_finish(turn.ticket, 0, id)
			var want := roundi(float(source.xp) * SkillPaths.xp(farm, source, id))
			if not paid.ok or paid.xp != want or again != paid or farm.skill_xp("hand_mining", id) - before != want:
				return "Paid %s, not %d." % [paid, want]
			if id == ME and want != int(source.xp):
				return "The host got a friend's bonus."
			raised = raised or want > int(source.xp)
		if raised:
			break
		GameClock.elapsed_days += 1
	if not raised:
		return "The path never raised a bowl."
	return "" if farm.action_counts == counts else "The bonus changed an action count."
