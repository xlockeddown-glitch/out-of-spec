class_name DewTraysUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const ARROWS := [&"ui_left", &"ui_up", &"ui_down", &"ui_right"]
const INK := PaperPanel.INK
const MILK := ScopeTheme.INK
const WATER := DewTraysView.WATER
const BLUE := DewTraysView.BLUE
const HONEY: Color = NotebookSticker.COLOURS[3]

var _page_id := -get_instance_id()
var _slot: int
var _day: int
var _at: Vector2
var _ticket := 0
var _mode: int
var _row: Dictionary = {}
var _path: Array[Dictionary] = []
var _moves := ""
var _gentle := false
var _retry := false
var _full := false
var _lost := false
var _rest := true
var _axes: Dictionary[int, int] = {}
var _age := 0.0
var _slide := 0.0
var _arrows: HBoxContainer
var _act: Button
var _back: Button

func _init() -> void:
	_cancel = &"dew_cancel"

func start(slot: int, day: int) -> void:
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	_at = DewTrays.place(GameState, slot, day) if FarmBorders.ground_known(GameState.world_seed) else Vector2.INF
	if not _at.is_finite():
		close.call_deferred(DewTilt.LATER)
		return
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(_site_changed)
	GameState.world_seed_changed.connect(close)
	var stick := Pads.left_stick()
	_axes = {JOY_AXIS_LEFT_X: int(signf(stick.x)), JOY_AXIS_LEFT_Y: int(signf(stick.y))}
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	var small := size.y < 500 or size.x < 650
	_panel.custom_minimum_size = Vector2(minf(830, size.x * center.anchor_right - 14), minf(620, size.y - 14))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperPanel.PAPER, NotebookPaper.CLOTH, 6, 20, 11 if small else 22))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 6 if small else 12)
	var header := _title.get_parent() as HBoxContainer
	header.get_child(1).free()
	_title.text = "The Dew Department"
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 19 if small else 31)
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_back = _button(header, "Close", close, small)
	_back.size_flags_horizontal = SIZE_SHRINK_END
	_back.autowrap_mode = TextServer.AUTOWRAP_OFF
	_back.custom_minimum_size.x = 86
	_hint.add_theme_color_override(&"font_color", INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if small else 20)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track.focus_mode = FOCUS_NONE
	_track.custom_minimum_size.y = 50
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	var keys := HBoxContainer.new()
	stack.add_child(keys)
	keys.add_theme_constant_override(&"separation", 12)
	_arrows = HBoxContainer.new()
	keys.add_child(_arrows)
	_arrows.size_flags_horizontal = SIZE_EXPAND_FILL
	_arrows.size_flags_stretch_ratio = 2.8
	for i: int in ARROWS.size():
		var arrow := _button(_arrows, ["Left", "Up", "Down", "Right"][i], _tilt.bind(i), small)
		arrow.focus_mode = FOCUS_NONE
	_act = _button(keys, "", _action, small)
	_act.add_theme_stylebox_override(&"normal", ScopeTheme.box(HONEY, PaperPanel.STAMP, 2, 10, 6))
	_request()

func _button(parent: Container, words: String, pressed: Callable, small: bool) -> Button:
	var button := PaperPanel.button(words, pressed)
	button.custom_minimum_size.y = 34 if small else 48
	button.add_theme_font_size_override(&"font_size", 14 if small else 20)
	parent.add_child(button)
	return button

func _site_changed() -> void:
	if _pending and not _closed and (not FarmBorders.ground_known(GameState.world_seed) or DewTrays.place(GameState, _slot, _day) != _at):
		close(DewTilt.LATER)

func _request() -> void:
	_waiting = true
	_pending = true
	_retry = false
	_lost = false
	_arrows.hide()
	_act.hide()
	_back.grab_focus()
	_hint.text = "Checking the tray..."
	_cancel_args = [_ticket if _ticket else _page_id]
	var reply: Variant = await FarmCommands.request(&"dew_finish" if _ticket else &"dew_start",
		[_ticket, _moves] if _ticket else [_slot, _day, _mode, _page_id])
	_waiting = false
	if _closed or not is_inside_tree():
		return
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost or not reply.ok:
		_hint.text = ("No reply yet. The bottle may be full." if _ticket else "No reply yet.") if _lost else reply.reason
		if not _lost and reply.reason == DewTilt.LATER:
			_pending = false
			return
		_retry = true
		_act.text = "Check again" if _lost else "Try again"
	elif _ticket:
		_finish(reply.xp)
		return
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_mode = reply.mode
		_gentle = _mode == Mode.RELAXED
		_row = DewTilt.deal(GameState.world_seed, _day, _slot, reply.level, _mode)
		_path.append(_row)
		_arrows.visible = _mode != Mode.OFF
		_act.text = "Fill bottle" if _mode == Mode.OFF else _switch_text()
		_hint.text = "Fill the bottle with dew." if _mode == Mode.OFF else "Use the arrows to join the drops and guide them to the bottle."
		_track.queue_redraw()
	_act.show()
	(_back if _mode == Mode.OFF and not _retry else _act).grab_focus()

func _finish(xp: int) -> void:
	_full = true
	_pending = false
	_lost = false
	_retry = false
	_act.hide()
	_back.grab_focus()
	_hint.text = "%s dew bottled! +%d Scavenging XP" % [_row.tier.capitalize(), xp]
	_track.queue_redraw()

func _switch_text() -> String:
	return "Use tilt" if _gentle else "Use nudge"

func _action() -> void:
	if _closed or _rest or _waiting or not _pending:
		return
	if _retry or _mode == Mode.OFF or DewTilt.poured(_row):
		_request()
	elif _moves.length() == CoopSession.MAX_TEXT:
		_row = _path[0]
		_path = [_row]
		_moves = ""
		_slide = 0
		_arrows.show()
		_act.text = _switch_text()
		_hint.text = "Fresh drops. Same bottle."
		_track.queue_redraw()
	else:
		_gentle = not _gentle
		_act.text = _switch_text()
		_hint.text = "Nudge one step at a time." if _gentle else "Tilt until you reach a drop, a rivet or the rim."

func _tilt(i: int) -> void:
	if _closed or _rest or not _arrows.visible:
		return
	var move: String = DewTilt.MOVES[i + (4 if _gentle else 0)]
	var next := DewTilt.step(_row, move)
	if next.is_empty():
		var ahead: Vector2i = _row.at + DewTilt.DIRS[i]
		_hint.text = "Nudge the diamond drop gently." if ahead == _row.mineral and ahead in _row.drops else "That way is blocked."
		return
	var joined: bool = next.drops.size() < _row.drops.size()
	# Retracing a loop changes nothing. Leave room on the wire for new moves.
	var loop := _path.find(next)
	if loop >= 0:
		_path.resize(loop + 1)
		_moves = _moves.left(loop)
	else:
		_moves += move
		_path.append(next)
	_row = next
	_slide = 0.0 if GameSettings.reduced_effects() or loop >= 0 else 0.24
	if DewTilt.poured(_row):
		_arrows.hide()
		_hint.text = "All together! Tip the drop into the bottle."
		_act.text = "Pour"
	elif _moves.length() == CoopSession.MAX_TEXT:
		_arrows.hide()
		_hint.text = "That's too many tilts. Start over and try a shorter way."
		_act.text = "Start over"
	elif _row.drops.is_empty():
		_hint.text = "Take the big drop to the bottle."
	elif _row.mineral in _row.drops:
		_hint.text = "Use a nudge to pick up the diamond drop."
	else:
		_hint.text = ("Plip! " if joined else "") + ("One drop left." if _row.drops.size() == 1 else "%d drops left." % _row.drops.size())
	_track.queue_redraw()

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
	elif event is InputEventJoypadMotion and event.axis in _axes:
		accept_event()
		if absf(event.axis_value) < DialUI.STICK_REST:
			_axes[event.axis] = 0
		elif absf(event.axis_value) >= DialUI.STICK_PUSH:
			var way := int(signf(event.axis_value))
			var fresh := _axes[event.axis] == 0
			_axes[event.axis] = way
			if fresh and not _rest:
				var horizontal: bool = event.axis == JOY_AXIS_LEFT_X
				_direction((0 if way < 0 else 3) if horizontal else (1 if way < 0 else 2))
	elif _rest and (event.is_action(&"ui_accept") or event.is_action(&"interact")):
		accept_event()
	else:
		for i: int in ARROWS.size():
			if event.is_action_pressed(ARROWS[i], true):
				accept_event()
				if not _rest and not event.is_echo():
					_direction(i)
				return

func _direction(i: int) -> void:
	if _arrows and _arrows.visible:
		_act.grab_focus()
		_tilt(i)
	elif _act and _act.visible:
		(_back if _act.has_focus() else _act).grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not PlaytestNotes.is_typing() and event.is_action(&"ui_accept"):
		accept_event()

func _process(delta: float) -> void:
	if _closed or not _act:
		return
	_rest = _rest and Pads.is_anything_down()
	_age += delta
	var who := GameState.local_player_id
	if _lost and _ticket and _day == GameState.dew_trays.get("day") and _slot in GameState.dew_trays.done.get(who, []):
		_finish(int(DataManager.get_record(&"skills", "dew_" + _row.tier, "xp_sources").xp))
	if _age >= DewTilt.WAIT or _day != GameClock.get_day_index() or not OldShapes.near(GameState, who, _at):
		close(DewTilt.LATER if _pending else "")
	elif _slide > 0:
		_slide = 0.0 if GameSettings.reduced_effects() else maxf(0, _slide - delta)
		_track.queue_redraw()

func _point(cell: Vector2i) -> Vector2:
	return Vector2(80, 80) + Vector2(cell) * 100

func _draw_track() -> void:
	if _row.is_empty():
		return
	var zoom := minf(_track.size.x / 1120, _track.size.y / 560)
	_track.draw_set_transform(_track.size / 2 - Vector2(560, 280) * zoom, 0, Vector2.ONE * zoom)
	var tray := Rect2(6, 6, 948, 548)
	_track.draw_style_box(ScopeTheme.box(DewTraysView.GOLD, INK, 7, 68), tray)
	_track.draw_style_box(ScopeTheme.box(NotebookSticker.COLOURS[5], BLUE, 7, 52), tray.grow(-19))
	for x: int in 9:
		for y: int in 5:
			_track.draw_circle(_point(Vector2i(x, y)), 6, MILK)
	for pin: Vector2i in _row.pins:
		var p := _point(pin)
		if pin.x == 4:
			_track.draw_style_box(ScopeTheme.box(NotebookPaper.CLOTH, INK, 6, 22), Rect2(p - Vector2(31, 50), Vector2(62, 100)))
		_track.draw_circle(p, 30, INK, true, -1, true)
		_track.draw_circle(p, 23, HONEY, true, -1, true)
		_track.draw_line(p - Vector2(11, 11), p + Vector2(11, 11), INK, 7, true)
	var open: bool = _row.drops.is_empty() or _mode == Mode.OFF
	_track.draw_line(Vector2(880, 280), Vector2(1030, 280), INK, 38)
	_track.draw_line(Vector2(880, 280), Vector2(1030, 280), WATER if _full else MILK, 24)
	_track.draw_circle(_point(DewTilt.SPOUT), 39, HONEY if open else MILK, true, -1, true)
	_track.draw_arc(_point(DewTilt.SPOUT), 39, 0, TAU, 36, INK, 6, true)
	_track.draw_polyline(PackedVector2Array([Vector2(870, 260), Vector2(893, 280), Vector2(870, 300)]), INK, 10, true)
	_track.draw_style_box(ScopeTheme.box(MILK, INK, 7, 15), Rect2(1011, 231, 80, 76))
	_track.draw_style_box(ScopeTheme.box(WATER if _full else MILK, INK, 8, 45), Rect2(986, 291, 130, 165))
	_track.draw_style_box(ScopeTheme.box(DewTraysView.GOLD if _full else WATER, INK, 7, 12), Rect2(996, 219, 110, 32))
	_track.draw_line(Vector2(1010, 334), Vector2(1010, 379), NotebookPaper.WIRE_SHINE, 12, true)
	if _full:
		_track.draw_polyline(PackedVector2Array([Vector2(1020, 363), Vector2(1047, 393), Vector2(1085, 342)]), INK, 13, true)
		return
	for drop: Vector2i in _row.drops:
		var p := _point(drop)
		_pearl(p, 25)
		if drop == _row.mineral:
			_track.draw_colored_polygon(PackedVector2Array([p + Vector2.UP * 18, p + Vector2.RIGHT * 14, p + Vector2.DOWN * 18, p + Vector2.LEFT * 14]), INK)
	var bead := _point(_row.at)
	if _slide > 0:
		bead = bead.lerp(_point(_path[-2].at), smoothstep(0, 0.24, _slide))
	var big: bool = _row.tier == "legendary" and _row.drops.size() <= 1
	var radius: int = 64 if big else 34 + 3 * (int(_row.count) - _row.drops.size())
	_track.draw_arc(bead, radius + 8, 0, TAU, 48, INK, 5, true)
	_pearl(bead, radius)
	if big:
		# The hood and goggles reflected upside down in the last big drop.
		var suit := WalkerModel.suit_for(GameState.local_player_id, CoopSession.players)
		_track.draw_circle(bead, 45, suit, true, -1, true)
		_track.draw_circle(bead - Vector2(0, 6), 35, HONEY, true, -1, true)
		_track.draw_arc(bead - Vector2(0, 23), 8, PI, TAU, 10, INK, 4, true)
		for side: int in [-1, 1]:
			var eye := bead + Vector2(17 * side, 5)
			_track.draw_circle(eye, 19, INK, true, -1, true)
			_track.draw_circle(eye + Vector2(-5, 6), 6, MILK, true, -1, true)

func _pearl(p: Vector2, r: float) -> void:
	_track.draw_circle(p + Vector2.DOWN * 4, r, BLUE, true, -1, true)
	_track.draw_circle(p, r - 3, WATER, true, -1, true)
	_track.draw_arc(p, r * 0.72, 3.45, 4.6, 16, MILK, 7, true)
	_track.draw_circle(p + Vector2(0.49, 0.35) * r, r * 0.12, MILK, true, -1, true)
