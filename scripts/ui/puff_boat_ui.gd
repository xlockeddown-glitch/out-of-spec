class_name PuffBoatUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const HINT := "Hold Puff to sail, let go to drift and steer left or right to the flag."
var _page_id := -get_instance_id()
var _slot: int
var _day: int
var _at: Vector2
var _mode: int
var _ticket := 0
var _age := 0.0
var _turn_age := 0.0
var _rest := true
var _retry := false
var _lost := false
var _guard := 0.0
var _row: Dictionary
var _boat := PuffRun.launch()
var _path := ""
var _time := 0.0
var _previous := Vector2.ZERO
var _way := 0
var _stick := 0
var _tap := false
var _gusts := 0
var _watch := ""
var _help: Button
var _run := PuffBoatView.Run.new()
var _view := SubViewport.new()
var _left: Button
var _right: Button
var _puff: Button
var _back: Button

func _init() -> void:
	_cancel = &"puff_cancel"

func start(slot: int, day: int) -> void:
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	_at = PuffBoat.place(GameState, slot, day) if FarmBorders.ground_known(GameState.world_seed) else Vector2.INF
	add_child(_view)
	_view.add_child(_run)
	if not _at.is_finite():
		close.call_deferred(PuffRun.LATER)
		return
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(_site_changed)
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	var small := size.y < 480 or size.x < 650
	_panel.custom_minimum_size = Vector2(minf(790, size.x * center.anchor_right - 14), minf(680, size.y - 12))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperPanel.PAPER, NotebookPaper.CLOTH, 5, 18, 10 if small else 18))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 6 if small else 10)
	(_title.get_parent() as Control).hide()
	_track.focus_mode = FOCUS_NONE
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	_hint.add_theme_color_override(&"font_color", PaperPanel.INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if small else 20)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var keys := HBoxContainer.new()
	keys.alignment = BoxContainer.ALIGNMENT_END
	keys.add_theme_constant_override(&"separation", 9)
	stack.add_child(keys)
	_left = PaperPanel.button("Left", _steer.bind(-1))
	_puff = PaperPanel.button("Puff", _press)
	_puff.focus_exited.connect(func() -> void: _held = false)
	_right = PaperPanel.button("Right", _steer.bind(1))
	_back = PaperPanel.button("Close", close)
	for key: Button in [_left, _puff, _right, _back]:
		keys.add_child(key)
		key.custom_minimum_size.y = 34 if small else 48
		key.add_theme_font_size_override(&"font_size", 15 if small else 20)
	_back.size_flags_horizontal = SIZE_FILL
	_back.custom_minimum_size.x = 76 if small else 106
	_help = PaperPanel.button("Side puff", _assist)
	_help.custom_minimum_size.y = _back.custom_minimum_size.y
	_help.add_theme_font_size_override(&"font_size", 15 if small else 20)
	keys.add_child(_help)
	keys.move_child(_help, 0)
	_help.hide()
	_left.focus_mode = FOCUS_NONE
	_right.focus_mode = FOCUS_NONE
	_puff.add_theme_stylebox_override("normal", ScopeTheme.box(PaperPanel.BACKDROP, PaperPanel.STAMP, 2, 9, 5))
	_picture()
	var fleet := PuffBoat.fleet(slot)
	for who: String in fleet:
		if who == GameState.local_player_id or fleet[who].wave:
			continue
		_watch = who
		_row = PuffRun.deal(GameState.world_seed, day, slot, 1, _mode)
		_run.build(slot, _at, _row, true)
		_left.hide()
		_right.hide()
		_help.show()
		_puff.visible = slot not in KnockStones.today(GameState.puff_boats, day).get("done", {}).get(GameState.local_player_id, [])
		_puff.text = "Race"
		_hint.text = "Give your friend a side puff or race to the flag." if _puff.visible else "Give your friend a side puff."
		_help.grab_focus()
		return
	_request()

func _assist() -> void:
	var friend: Dictionary = PuffBoat.fleet(_slot).get(_watch, {})
	if _rest or friend.is_empty() or friend.wave:
		return
	var reason: String = await FarmCommands.request(&"puff_help", [_watch, friend.ticket, friend.gusts + 1])
	if not _closed and _watch != "":
		_hint.text = "A puff for your friend!" if reason == "" else reason

func _picture() -> void:
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_track.add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_view.size = Vector2i(864, 600)
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	picture.texture = _view.get_texture()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.5
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = PaperPanel.PAPER
	camera.environment.ambient_light_energy = 0.62
	_view.add_child(camera)
	camera.position = Vector3(0, 6, 5)
	camera.look_at(Vector3.UP * 0.18)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48, -32, 0)
	light.light_energy = 0.68
	_view.add_child(light)

func _site_changed() -> void:
	if (_pending or _watch != "") and not _closed and (not FarmBorders.ground_known(GameState.world_seed) or PuffBoat.place(GameState, _slot, _day) != _at):
		close(PuffRun.LATER)

func _request() -> void:
	_waiting = true
	_pending = true
	_retry = false
	_lost = false
	_held = false
	_cancel_args = [_ticket if _ticket else _page_id]
	_left.hide()
	_right.hide()
	_puff.hide()
	_back.grab_focus()
	_guard = _age + 0.45
	_hint.text = "Checking the dock..." if _ticket else HINT
	var reply: Variant = await FarmCommands.request(&"puff_finish" if _ticket else &"puff_start",
		[_ticket, PuffRun.chunks(_path)] if _ticket else [_slot, _day, _mode, _page_id])
	_waiting = false
	if _closed or not _pending:
		# A guest can see the run in the farm's book before the answer that says what it paid.
		if not _closed and _ticket and reply is Dictionary and reply.has("got"):
			_goodbye(reply)
		return
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost or not reply.ok:
		_hint.text = ("No reply yet. You may have docked." if _ticket else "No reply yet.") if _lost else reply.reason
		if not _lost and reply.reason == PuffRun.LATER:
			_pending = false
			return
		_retry = true
		_puff.text = "Check again" if _lost else "Try again"
	elif _ticket:
		_finish(reply)
		return
	else:
		_ticket = reply.ticket
		_turn_age = _age
		_cancel_args = [_ticket]
		_mode = reply.mode
		_row = PuffRun.deal(GameState.world_seed, _day, _slot, reply.level, _mode)
		if _run.row.is_empty():
			_run.build(_slot, _at, _row, true)
		_path = reply.get("path", "")
		_gusts = reply.get("gusts", 0)
		if _path != "":
			_boat = PuffRun.replay(_row, PuffRun.chunks(_path), _gusts)
			_previous = Vector2(_boat.x, _boat.y)
		_left.visible = _mode != Mode.OFF
		_right.visible = _left.visible
		_puff.text = "Puff" if _left.visible else "Sail to the flag"
		_hint.text = HINT if _left.visible else "Send your passenger to the flag."
	_puff.show()
	_puff.grab_focus()

func _finish(reply: Variant = null) -> void:
	_pending = false
	_puff.hide()
	_back.grab_focus()
	_guard = _age + 0.55
	_goodbye(reply)

func _goodbye(reply: Variant) -> void:
	_hint.text = "%s waves goodbye. %s" % [PuffRun.RIDERS[_row.rider], Winnings.words(reply)]

func _press() -> void:
	if _rest or _waiting or not _puff.visible:
		return
	if _watch != "":
		_watch = ""
		_turn_age = _age  # Leave time to retry if the start reply gets lost.
		_help.hide()
		_request()
	elif _retry:
		_request()
	elif _mode == Mode.OFF:
		_boat = PuffRun.replay(_row, [], 0)
		_request()
	else:
		_tap = true
		_hint.text = "Puff!"

func _steer(way: int) -> void:
	if not _rest and _left.visible:
		_way = way
		_hint.text = "Left!" if way < 0 else "Right!"

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_held = false

func _input(event: InputEvent) -> void:
	if event.is_action_released(&"ui_accept") or event.is_action_released(&"interact"):
		_held = false
	if _closed or not _back or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
	elif event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_X and not _rest:
			_stick = int(signf(event.axis_value)) if absf(event.axis_value) >= DialUI.STICK_PUSH else 0
		if _rest or _left.visible:
			accept_event()
	elif event.is_action(&"ui_accept") or event.is_action(&"interact"):
		if _rest or (_age < _guard and _back.has_focus()):
			accept_event()
		elif _puff.has_focus():
			accept_event()
			if event.is_pressed() and not event.is_echo():
				_held = true
				_press()
	elif _left.visible and (event.is_action(&"ui_left") or event.is_action(&"ui_right")):
		accept_event()
		if event.is_pressed():
			_steer(-1 if event.is_action(&"ui_left") else 1)

func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not PlaytestNotes.is_typing() and (event.is_action(&"ui_accept") or event.is_action(&"interact")):
		accept_event()

func _tick() -> void:
	var turn := int(_right.button_pressed or Pads.is_action_down(&"ui_right")) - int(_left.button_pressed or Pads.is_action_down(&"ui_left"))
	if _way or _stick:
		turn = _way if _way else _stick
	var squeeze := _tap or _held or _puff.button_pressed
	if not turn and (_boat.y == 1000 or (not squeeze and _boat.y == 0 and _gusts == _boat.help)):
		_previous = Vector2(_boat.x, _boat.y)
		return
	var move := turn + 1 + (6 if _gusts > _boat.help else 3 if squeeze else 0)
	_tap = false
	_way = 0
	_path += str(move)
	_previous = Vector2(_boat.x, _boat.y)
	PuffRun.step(_row, _boat, move)
	_hint.text = "A friendly puff!" if move >= 6 else "Puff!" if squeeze else "Drifting..."
	if _boat.spin:
		_hint.text = "Oops! Around we go."
	elif _boat.y >= 880:
		_hint.text = "Straight ahead!" if absi(_boat.x - _row.goal) <= _row.width else ("Steer left to the flag." if _boat.x > _row.goal else "Steer right to the flag.")
	if _boat.docked:
		_request()
	elif _boat.tick >= PuffRun.LIMIT:
		close("The little boat is tired. Try again.")
	elif _boat.tick % 4 == 0:
		FarmCommands.request(&"puff_sail", [_ticket, PuffRun.chunks(_path)])

func _process(delta: float) -> void:
	if _closed or not _back:
		return
	_age += delta
	_rest = _rest and (Pads.is_anything_down() or Pads.left_stick().length() > DialUI.STICK_REST)
	var who := GameState.local_player_id
	if _day != GameClock.get_day_index() or not PuffBoat.near(GameState, who, _at) or (_pending and _age - _turn_age >= PuffRun.WAIT and not _waiting):
		close(PuffRun.LATER if _pending else "")
		return
	if _row.is_empty():
		return
	var fleet := _run.show_friends(_age, delta)
	if _watch != "":
		if _help.visible and (_watch not in fleet or fleet[_watch].wave):
			_hint.text = "Your friend docked!" if _watch in fleet else "Your friend has gone ashore."
			if _help.has_focus():
				(_puff if _puff.visible else _back).grab_focus()
			_help.hide()
			_guard = _age + 0.55
		return
	if who in fleet and fleet[who].ticket == _ticket:
		_gusts = fleet[who].gusts
	if _pending and (_waiting or _lost) and _day == GameState.puff_boats.get("day") and _slot in GameState.puff_boats.done.get(who, []):
		_finish({} if _lost else {"ok": true})
	if _left.visible and not _rest and not PlaytestNotes.is_typing():
		_time += delta
		while _time >= 0.2 and _left.visible and not _closed:
			_time -= 0.2
			_tick()
	var fish := PuffRun.lane(_row, 2, _boat.tick)
	_run.fish.position = _run.spot(fish, PuffRun.MARKS[2])
	var pos := _previous.lerp(Vector2(_boat.x, _boat.y), 1.0 if _boat.docked else clampf(_time * 5, 0, 1))
	_run.sail(who, pos.x, pos.y, _age, maxf(0, _boat.spin - _time * 5) / 4, _boat.docked)
