class_name WashLineUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const INK := PaperPanel.INK
const PAPER := PaperPanel.PAPER
const GOLD := ScopeTheme.GOLD
const AIM := "Press Peg when the dot is between the posts."
var _page_id := -get_instance_id()
var _slot: int
var _day: int
var _at: Vector2
var _row: Dictionary
var _turn: Dictionary = {}
var _beat: Dictionary = {}
var _args: Array
var _peg: Button
var _back: Button
var _goal: Label
var _sound := AudioStreamPlayer.new()
var _start_ms := 0
var _age := 0.0
var _rest := true
var _retry := false
var _lost := false
var _snap := false
var _axes: Dictionary[int, int] = {}

func _init() -> void:
	_cancel = &"wash_cancel"

func start(slot: int, day: int) -> void:
	_slot = slot
	_day = day
	add_child(_sound)
	_at = WashLine.place(GameState, slot, day) if FarmBorders.ground_known(GameState.world_seed) else Vector2.INF
	if not _at.is_finite():
		close.call_deferred(WashLine.LATER)
		return
	_row = WashLine.deal(GameState.world_seed, day, slot)
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed,
			GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(_site_changed)
	GameState.world_seed_changed.connect(close)
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	var small := size.y < 500 or size.x < 650
	_panel.custom_minimum_size = Vector2(minf(750, size.x * center.anchor_right - 14), minf(520, size.y - 12))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, NotebookPaper.CLOTH, 5, 18, 12 if small else 22))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 5 if small else 12)
	var header := _title.get_parent()
	header.get_child(1).free()
	_title.text = "Peg It Before It Flies"
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 19 if small else 30)
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_goal = PaperPanel.label("", 15 if small else 20)
	_goal.autowrap_mode = TextServer.AUTOWRAP_OFF
	header.add_child(_goal)
	_hint.add_theme_color_override(&"font_color", INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if small else 21)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	_track.custom_minimum_size.y = 63
	var buttons := HBoxContainer.new()
	stack.add_child(buttons)
	buttons.add_theme_constant_override(&"separation", 16)
	_peg = PaperPanel.button("Peg", _press)
	FieldPanel.says_why(_peg)
	_peg.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_back = PaperPanel.button("Close", close)
	for key: Button in [_peg, _back]:
		buttons.add_child(key)
		key.custom_minimum_size.y = 32 if small else 46
		key.add_theme_font_size_override(&"font_size", 15 if small else 21)
	_axes = {JOY_AXIS_LEFT_X: int(signf(Pads.left_stick().x)), JOY_AXIS_LEFT_Y: int(signf(Pads.left_stick().y))}
	_args = [slot, day, MinigameSettings.mode(), _page_id]
	_cancel_args = [_page_id]
	_pending = true
	_request()

func _site_changed() -> void:
	if not _closed and _pending and (not FarmBorders.ground_known(GameState.world_seed) or WashLine.place(GameState, _slot, _day) != _at):
		close(WashLine.LATER)

func _request() -> void:
	var keep := _back.has_focus()
	_retry = false
	_lost = false
	_waiting = true
	_peg.text = "Checking..."
	_peg.disabled = true
	_peg.focus_mode = FOCUS_NONE
	_track.focus_mode = FOCUS_ALL
	if not keep:
		_track.grab_focus()
	var starting := _turn.is_empty()
	var reply: Variant = await FarmCommands.request(&"wash_start" if starting else &"wash_finish", _args)
	_waiting = false
	if _closed or not _pending:
		return
	_start_ms = Time.get_ticks_msec()
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost or not reply.ok:
		_hint.text = ("No reply yet." if _turn.is_empty() else "No reply yet. The host may have that peg.") if _lost else reply.reason
		if not _lost and reply.reason == WashLine.LATER:
			_pending = false
			_peg.text = "Turn over"
			return
		_retry = true
		_peg.text = "Check again" if _lost else "Try again"
	else:
		_snap = not _turn.is_empty() and reply.pinned > _turn.pinned
		if _turn.is_empty() and reply.reverse:
			_row.items.reverse()
		_turn = reply
		_cancel_args = [_turn.ticket]
		if _turn.paid:
			_finish("All pegged! You got %d Field Ops XP." % _turn.xp)
			return
		_goal.text = "%d of %d pegged" % [_turn.pinned, _row.items.size()]
		_beat = WashLine.swing(_row, _turn.pinned, _turn.level, _turn.mode)
		_hint.text = AIM
		if _turn.mode == Mode.OFF:
			_hint.text = "Press Peg to pin the whole load."
			_peg.text = "Peg all"
		elif _turn.hat != "":
			_hint.text = "It's on your helmet!" if _turn.hat == GameState.local_player_id else "It landed on a friend's helmet!"
			_peg.text = "Pick it off"
			_play(4)
		elif _snap:
			_play(5)
	_track.focus_mode = FOCUS_NONE
	_peg.disabled = false
	_peg.focus_mode = FOCUS_ALL
	if not keep and not _back.has_focus():
		_peg.grab_focus()
	_update()

func _finish(words: String) -> void:
	_pending = false
	_turn.pinned = _row.items.size()
	_goal.text = "All %d pegged" % _row.items.size()
	_hint.text = words
	_track.focus_mode = FOCUS_ALL
	if not _back.has_focus():
		_track.grab_focus()
	# Keep Close out of the way of a second click on the last peg.
	_peg.text = "All pegged"
	_peg.focus_mode = FOCUS_NONE
	_peg.disabled = true
	_track.queue_redraw()
	_play(5)

func _play(note: int) -> void:
	if GameSettings.sound_volume() > 0:
		_sound.stream = KnockBar.sound(note)
		_sound.play()

func _press() -> void:
	var ms := Time.get_ticks_msec() - _start_ms
	if _rest or _closed or not _pending or _waiting or ms < (500 if _snap else 350):
		return
	if not _retry:
		_args = [_turn.ticket, _turn.step, 0 if _turn.hat != "" or _turn.mode == Mode.OFF else ms]
	_request()

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
	elif event is InputEventJoypadMotion:
		var way := int(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_REST:
			_axes[event.axis] = 0
		if _rest or absf(event.axis_value) < DialUI.STICK_PUSH or _axes.get(event.axis) == way:
			accept_event()
		else:
			_axes[event.axis] = way
	elif event.is_action(&"ui_accept") or event.is_action(&"interact"):
		if not _back or not _back.has_focus() or _rest:
			accept_event()
			if _peg and event.is_pressed() and not event.is_echo():
				_press()

# Let Close take its keys first, then keep the same press out of the farm.
func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not PlaytestNotes.is_typing() and (event.is_action(&"ui_accept") or event.is_action(&"interact")):
		accept_event()

func _process(delta: float) -> void:
	if _closed or not _peg:
		return
	if _rest:
		_rest = Pads.is_anything_down()
		_start_ms = Time.get_ticks_msec()
	_age += delta
	var who := GameState.local_player_id
	if _day != GameClock.get_day_index() or not OldShapes.near(GameState, who, _at) or who in CoopWalkers.rolling:
		close(WashLine.LATER if _pending else "")
	elif _pending and _lost and not _turn.is_empty() and GameState.wash_lines.get("day") == _day and _slot in GameState.wash_lines.done.get(who, []):
		_finish("All pegged! You got Field Ops XP.")
	elif _pending and not _waiting:
		if _age > WashLine.WAIT:
			close(WashLine.LATER)
		else:
			_update()

func _update() -> void:
	_track.queue_redraw()
	if _retry or _turn.mode == Mode.OFF:
		return
	if _turn.hat != "":
		return
	var ms := Time.get_ticks_msec() - _start_ms
	if ms > _beat.mid + _beat.width + 380 and not _rest:
		_press()
		return
	var now := WashLine.caught(_beat, ms)
	_peg.text = "Peg now!" if now else "Peg"
	var name_tag: String = WashLine.NAMES[_row.items[_turn.pinned]]
	if _snap and ms < 720:
		_hint.text = "Snap! That's one more."
	elif _beat.gust and ms > 650 and ms < _beat.mid - _beat.width:
		_hint.text = "Gust! Wait for the dot."
	elif _turn.step > 0 or ms > 2000:
		_hint.text = name_tag + ("   •   Peg now!" if now else "   •   Watch the dot.")

func _box(at: Vector2, extent: Vector2, tint: Color, radius: int = 8) -> void:
	_track.draw_style_box(ScopeTheme.box(tint, INK, 2, radius, 0), Rect2(at, extent))

func _cloth(kind: int, at: Vector2, tilt: float, zoom: float) -> void:
	var tint: Color = WashLineView.CLOTH[kind]
	_track.draw_set_transform(at, tilt, Vector2.ONE * zoom)
	match kind:
		0:
			_box(Vector2(-21, 0), Vector2(42, 98), tint, 15)
			_box(Vector2(-21, 68), Vector2(78, 38), tint, 18)
			_box(Vector2(-25, -4), Vector2(50, 20), PAPER)
			_box(Vector2(33, 69), Vector2(25, 36), PAPER, 12)
		1:
			for j: int in 4:
				var w := 37 if j == 1 else 46
				_box(Vector2(-w, j * 23), Vector2(w * 2, 26), tint, 12)
			_box(Vector2(-5, 0), Vector2(10, 94), PAPER)
			_box(Vector2(-9, 13), Vector2(18, 22), GOLD)
		2:
			_box(Vector2(-38, 0), Vector2(76, 96), tint)
			_box(Vector2(-38, 74), Vector2(76, 12), PAPER)
			_box(Vector2(-5, 21), Vector2(31, 36), WashLineView.CLOTH[0])
		3:
			for side: int in [-1, 1]:
				var x := side * 24 - 20
				_box(Vector2(x, 19), Vector2(40, 84), tint)
				_box(Vector2(x, 86), Vector2(40, 17), PAPER)
				for j: int in 3:
					_track.draw_circle(Vector2(x + 20, 39 + j * 17), 5, PAPER)
			_box(Vector2(-44, 0), Vector2(88, 31), tint)
	_track.draw_set_transform(Vector2.ZERO, 0)

func _draw_track() -> void:
	if _turn.is_empty() or _track.size.y < 1:
		return
	var span := _track.size
	var fit := minf(span.y / 270, span.x / 620)
	_box(Vector2.ZERO, span, NotebookSticker.COLOURS[5], 16)
	var y := span.y * 0.22
	var ms := Time.get_ticks_msec() - _start_ms
	var still := GameSettings.reduced_effects()
	var hat: bool = _turn.hat != "" and _pending
	var gust := 0.0
	if not still and _beat.gust and _pending and not hat:
		gust = smoothstep(650, 1650, ms) - smoothstep(1650, 2800, ms)
	var count: int = _row.items.size()
	var rope := span.y * 0.78
	_track.draw_line(Vector2(5, rope), Vector2(span.x - 5, rope), INK, 3)
	for i: int in count:
		var at := Vector2(span.x * (count - i if _turn.reverse else i + 1) / (count + 1), rope)
		if i < _turn.pinned or not _pending:
			_box(at - Vector2(6, 22) * fit, Vector2(12, 32) * fit, GOLD)
		elif i == _turn.pinned:
			continue
		_cloth(_row.items[i], at, -gust * 0.91 if i > _turn.pinned else 0.0, fit * 0.45)
	var middle := Vector2(span.x * 0.63, y)
	var kind: int = _row.items[mini(count - 1, _turn.pinned)]
	if hat:
		var head := Vector2(span.x * 0.5, span.y * 0.47)
		_track.draw_circle(head, 74 * fit, INK, true, -1, true)
		_track.draw_circle(head, 70 * fit, PAPER, true, -1, true)
		_box(head - Vector2(58, 23) * fit, Vector2(116, 62) * fit, PaperPanel.STAMP, 24)
		for side: int in [-1, 1]:
			_track.draw_circle(head + Vector2(21 * side, 9) * fit, 7 * fit, PAPER)
		var t := 1.0 if still else smoothstep(0, 480, ms)
		_cloth(kind, middle.lerp(head - Vector2(35, 60) * fit, t), -1.1 * t, fit)
		return
	var dx: float = span.x * 0.50 / _beat.mid
	var edge: float = dx * _beat.width
	_box(middle - Vector2(edge, 29 * fit), Vector2(edge * 2, 58 * fit), NotebookSticker.COLOURS[1])
	for side: int in [-1, 1]:
		_box(middle + Vector2(side * edge - 5 * fit, -35 * fit), Vector2(10, 70) * fit, GOLD)
	_track.draw_line(Vector2(4, y), Vector2(span.x - 4, y), INK, 4)
	var marker := middle
	if _pending and _turn.mode != Mode.OFF and not _retry:
		marker.x += dx * (mini(ms, _beat.mid + _beat.width + 380) - _beat.mid)
	var snapped := not _pending or (_snap and ms < 490)
	if snapped:
		marker = middle
		kind = _row.items[_turn.pinned - 1]
	var tilt := 0.0 if still or snapped else -gust - 0.22 * sin(ms * 0.004)
	_cloth(kind, middle if still else marker, tilt, fit)
	_track.draw_circle(marker, 16 * fit, INK, true, -1, true)
	_track.draw_circle(marker, 11 * fit, PAPER, true, -1, true)
	if snapped:
		_box(middle - Vector2(9, 39) * fit, Vector2(18, 62) * fit, GOLD)
