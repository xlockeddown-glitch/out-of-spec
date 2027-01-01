class_name WobbleStackUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const HINT := "Drop six stones in the middle and push against any lean."

var _page_id := -get_instance_id()
var _slot: int
var _day: int
var _at: Vector3
var _turn: Dictionary = {}
var _row: Dictionary = {}
var _began: int
var _clock: int
var _rest := true
var _stick := false
var _retry: Array = []
var _tower := WobbleStackView.Tower.new()
var _view := SubViewport.new()
var _sound := AudioStreamPlayer.new()
var _drop: Button
var _left: Button
var _right: Button
var _close: Button
var _count: Label
var _fall := 0
var _offset := 0.0
var _pushed := false
var _won := false
var _xp: int
var _watch := ""
var _seen: Dictionary = {}
var _said_until := 0

func start(slot: int, day: int, at: Vector3) -> void:
	_cancel = &"wobble_cancel"
	_stick = absf(Pads.left_stick().x) >= DialUI.STICK_REST
	_slot = slot
	_day = day
	_at = at
	add_child(_sound)
	var compact := size.y < 480 or size.x < 650
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	_panel.custom_minimum_size = Vector2(minf(720, size.x * center.anchor_right - 18), minf(580, size.y - 14))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperPanel.PAPER, NotebookPaper.CLOTH, 5, 18, 11 if compact else 21))
	var column := _track.get_parent() as VBoxContainer
	column.add_theme_constant_override(&"separation", 6 if compact else 12)
	_title.text = "The Wobbly Stack"
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 18 if compact else 30)
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_close = _title.get_parent().get_child(1) as Button
	_close.text = "Close"
	_count = PaperPanel.label("0 / 6", 17 if compact else 22)
	_title.get_parent().add_child(_count)
	_title.get_parent().move_child(_count, 1)
	_hint.add_theme_color_override(&"font_color", PaperPanel.INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if compact else 20)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track.custom_minimum_size.y = 64
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	_picture()
	var keys := HBoxContainer.new()
	column.add_child(keys)
	_left = PaperPanel.button("Push left", _press.bind(-1))
	_drop = PaperPanel.button("Drop", _press.bind(0, true))
	_right = PaperPanel.button("Push right", _press.bind(1))
	for key: Button in [_left, _drop, _right, _close]:
		if key != _close:
			keys.add_child(key)
		key.custom_minimum_size.y = 31 if compact else 44
		key.add_theme_font_size_override(&"font_size", 15 if compact else 20)
	_watch = WobbleStack.friend(slot, day)
	if _watch.is_empty():
		_start_turn()
	else:
		_spectate()

func _start_turn() -> void:
	_watch = ""
	_turn = {}
	_fall = 0
	_began = Time.get_ticks_msec()
	_xp = GameState.skill_xp("spelunking", GameState.local_player_id)
	_pending = true
	_cancel_args = [_page_id]
	_send(&"wobble_start", [_slot, _day, MinigameSettings.mode(), _page_id])

func _can_play() -> bool:
	return _slot not in KnockStones.today(GameState.wobble_stacks, _day).get("done", {}).get(GameState.local_player_id, [])

func _spectate() -> void:
	var play := WobbleStack.playing(_slot, _day, _watch)
	var fell := not play.is_empty() and _tower.watch(play, _seen, play.lean * 0.19)
	var now := Time.get_ticks_msec()
	if play == _seen and (not _said_until or now < _said_until):
		return
	_seen = play
	if now >= _said_until or fell or play.get("lean", 0):
		_said_until = 0
	if play.is_empty():
		var built: Dictionary = KnockStones.today(GameState.wobble_stacks, _day).get("done", {})
		if _slot in built.get(_watch, []) or not WobbleStack.playing(_slot, _day, _watch, "cheer").is_empty():
			_tower.stack(6)
			_count.text = "6 / 6"
		else:
			_tower.heap()
			_count.text = "0 / 6"
		if not _said_until:
			_hint.text = "Your friend's turn is over."
		_keys(false, "My turn" if _can_play() else "", false)
		return
	_count.text = "%d / 6" % play.height
	if fell:
		_hint.text = "There they go!"
	elif play.lean:
		_hint.text = "Push left to help!" if play.lean > 0 else "Push right to help!"
	elif not _said_until:
		_hint.text = "Watch the stack and push against the lean to help."
	_keys(play.lean != 0, "My turn" if _can_play() else "", false)

func _help(side: int) -> void:
	if not _seen.get("lean", 0):
		_hint.text = "It's steady for now."
		return
	_waiting = true
	var lean := _seen
	var reply: Variant = await FarmCommands.request(&"wobble_help", [_watch, lean.ticket, lean.step, side])
	if _closed:
		return
	_waiting = false
	if _seen != lean and _seen.get("lean", 0):
		return
	_said_until = Time.get_ticks_msec() + 1500
	if not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		_hint.text = "No reply yet. Watch the stack."
	else:
		_hint.text = "You caught it!" if reply.ok else reply.reason

func _picture() -> void:
	add_child(_view)
	_view.size = Vector2i(800, 500)
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.add_child(_tower)
	_tower.build(GameState.world_seed, _day, _slot)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.23
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = PaperPanel.PAPER
	camera.environment.ambient_light_energy = 0.62
	_view.add_child(camera)
	camera.position = Vector3(0, 1.25, 4)
	camera.look_at(Vector3.UP * 0.53)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-47, -28, 0)
	light.light_energy = 0.7
	_view.add_child(light)
	var picture := TextureRect.new()
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_track.add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	picture.texture = _view.get_texture()

func _draw_track() -> void:
	_track.draw_style_box(ScopeTheme.box(NotebookPaper.CLOTH, PaperPanel.STAMP, 3, 16), Rect2(Vector2.ZERO, _track.size))
	var side: int = (_turn if _watch.is_empty() else _seen).get("lean", 0)
	if GameSettings.reduced_effects() and side and not _won:
		var tip := _track.size * Vector2(0.5 + side * 0.33, 0.5)
		_track.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-side * 23, -14), tip + Vector2(-side * 23, 14)]), PaperPanel.PAPER)

func _keys(push: bool, drop: String, focus: bool = true) -> void:
	_track.queue_redraw()
	_left.visible = push
	_right.visible = push
	_drop.visible = drop != ""
	_drop.text = drop
	if focus and _drop.visible:
		_drop.grab_focus()
	elif focus or get_viewport().gui_get_focus_owner() == null:
		_track.grab_focus()

func _send(action: StringName, args: Array) -> void:
	_waiting = true
	_retry = []
	_keys(false, "")
	_hint.text = HINT if action == &"wobble_start" else "Checking the stack..."
	var reply: Variant = await FarmCommands.request(action, args)
	if _closed or not _pending:
		return
	_waiting = false
	var lost: bool = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if lost or not reply.get("ok", false):
		_hint.text = "No reply yet. Your turn may have gone through." if lost else reply.reason
		if not lost and reply.reason in [WobbleStack.OVER, WobbleStack.BUILT, WobbleStack.GONE]:
			_pending = false
			_keys(false, "Start over" if reply.reason == WobbleStack.OVER and _can_play() else "")
		else:
			_retry = [action, args]
			_keys(false, "Check again" if lost else "Try again")
	elif action == &"wobble_finish":
		_win(reply)
	else:
		_turn = reply
		_cancel_args = [_turn.ticket]
		_next()

func _next() -> void:
	_clock = Time.get_ticks_msec()
	_began = _clock
	_count.text = "%d / 6" % _turn.height
	_row = WobbleStack.stone(GameState.world_seed, _day, _slot, _turn.height, _turn.level, _turn.mode)
	if _turn.height == WobbleStack.HEIGHT:
		_send(&"wobble_finish", [_turn.ticket])
		return
	if _turn.mode == Mode.OFF:
		_hint.text = "Set all six stones on the ledge."
		_keys(false, "Stack six")
		return
	if _turn.fell:
		_hint.text = "There they go! Try the middle."
	elif _turn.lean:
		_hint.text = "Leaning right! Push left." if _turn.lean > 0 else "Leaning left! Push right."
	else:
		_hint.text = HINT if not _turn.step else "Plop! Drop the next one in the middle."
	_keys(_turn.lean != 0, "" if _turn.lean else "Drop")
	_play(6 if _turn.fell else 4)

func _play(id: int) -> void:
	if GameSettings.sound_volume() > 0:
		_sound.stream = KnockBar.sound(id)
		_sound.play()

func _win(reply: Variant = null) -> void:
	_pending = false
	_retry = []
	_won = true
	_clock = Time.get_ticks_msec()
	_count.text = "6 / 6"
	_hint.text = "Nap approved! " + Winnings.words(reply)
	_keys(false, "")
	_play(1)

func _press(side: int, button: bool = false) -> void:
	if _closed or _rest or _waiting:
		return
	if not _watch.is_empty():
		if side:
			_help(side)
		elif button and _can_play():
			_start_turn()
		return
	if not _pending:
		if not _won and _drop.visible and not side:
			_start_turn()
		return
	if _retry:
		if side == 0:
			_send(_retry[0], _retry[1])
		return
	if _turn.mode == Mode.OFF:
		if not side:
			_send(&"wobble_finish", [_turn.ticket])
		return
	var ms := Time.get_ticks_msec() - _clock
	if _turn.lean:
		if side == 0:
			_hint.text = "Push left." if _turn.lean > 0 else "Push right."
			return
		_pushed = true
		_fall = _turn.height + 1
		ms = 0
	else:
		if side or ms < WobbleStack.READY_MS:
			_hint.text = "Wait for the middle." if not side else "Drop a stone first."
			return
		if GameSettings.reduced_effects():
			ms = WobbleStack.READY_MS
		_pushed = false
		_offset = WobbleStack.swing(_row, ms) * 0.0046
		_fall = _turn.height + 1
	_send(&"wobble_step", [_turn.ticket, _turn.step, ms, side])

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
	elif event is InputEventJoypadMotion:
		accept_event()
		if event.axis != JOY_AXIS_LEFT_X:
			return
		if absf(event.axis_value) < DialUI.STICK_REST:
			_stick = false
		elif not _stick and absf(event.axis_value) >= DialUI.STICK_PUSH:
			_press(int(signf(event.axis_value)))
			_stick = true
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		accept_event()
		_press(-1 if event.is_action_pressed(&"ui_left") else 1)
	elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		if _rest or not _close.has_focus():
			accept_event()
			_press(-1 if _left.has_focus() else (1 if _right.has_focus() else 0), _drop.has_focus())
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _track.get_global_rect().has_point(event.position):
		accept_event()
		_press(0)

func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not PlaytestNotes.is_typing() and (event is InputEventKey or event is InputEventJoypadButton):
		accept_event()

func _process(_delta: float) -> void:
	if _closed or not _drop:
		return
	_rest = _rest and Pads.is_anything_down()
	var now := Time.get_ticks_msec()
	var who := GameState.local_player_id
	var foot: Variant = GameState.tunnel_actor(GameState.local_player_id, Vector3.INF)
	if _day != GameClock.get_day_index() or not CoopWalkers.is_in_zone(who, WobbleStack.ZONES[_slot]) or foot == null \
			or _at.distance_to(foot) > WobbleStack.REACH or (_pending and now - _began >= WobbleStack.WAIT * 1000):
		close("You can stack the stones later." if _pending else "")
	elif not _watch.is_empty():
		_spectate()
	elif _retry and _retry[0] == &"wobble_finish" and _day == GameState.wobble_stacks.get("day") and _slot in GameState.wobble_stacks.done.get(who, []):
		# The finish counted but its answer never came: the synced farm still says what it paid.
		var paid := GameState.skill_xp("spelunking", who) - _xp
		_win({"got": {"xp": {"spelunking": paid}}} if paid > 0 else null)
	elif not _waiting and not _turn.is_empty() and (_pending or _won):
		var live := WobbleStack.playing(_slot, _day, who)
		if _pending and live.get("ticket") == _turn.ticket and live.step > _turn.step and not live.lean and live.height > _turn.height:
			_retry = []
			_turn.merge(live, true)
			_turn.fell = false
			_fall = 0
			_next()
			if not _waiting and not _won and not _retry:
				_hint.text = "Steady again!"
		elif not _retry:
			_animate(now - _clock)

func _animate(ms: int) -> void:
	var still := GameSettings.reduced_effects()
	if _won:
		_tower.stack(6, 0, 1 if still else smoothstep(360, 1030, ms))
		if not still and not _pushed and _fall == 6 and ms < 360:
			_tower.sleeper.hide()
			_tower.stones[5].position = Vector3(_offset, 0.99, 0).lerp(_tower.stones[5].position, (ms / 360.0) ** 2)
	elif _turn.mode == Mode.OFF:
		return
	elif _turn.fell and ms < 1000 and not still:
		_tower.scatter(_fall, _pushed, ms * 0.001)
	else:
		var tilt := float(_turn.lean) * (0.18 + (0.0 if still else 0.085 * sin(ms * 0.012)))
		_tower.stack(_turn.height + int(_turn.lean != 0), tilt)
		if not _turn.lean:
			var stone := _tower.stones[_turn.height]
			stone.show()
			stone.position = Vector3(WobbleStack.swing(_row, WobbleStack.READY_MS if still else ms) * 0.0046, 0.99, 0)
		if not still and not _pushed and _fall and not _turn.fell and _fall == _turn.height + int(_turn.lean != 0) and ms < 400:
			var landing := _tower.stones[_fall - 1]
			landing.position = Vector3(_offset, 0.99, 0).lerp(landing.position, (ms / 400.0) ** 2)
