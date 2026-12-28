class_name LinsDisplayUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const START := "Turn and tuck the vegetables into the basket, then shut the lid."
const TINTS := [4, 3, 1, 5, 0]
var _page_id := -get_instance_id()
var _slot: int
var _day: int
var _at: Vector2
var _mode: int
var _ticket := 0
var _lost := false
var _won := false
var _rest := true
var _age := 0.0
var _axes: Dictionary[int, int] = {}
var _row: Dictionary = {}
var _moves: Array[int] = []
var _used := 0
var _corner := Vector2i.ZERO
var _face := 0
var _guide := -1
var _tools := HBoxContainer.new()
var _undo_key: Button
var _help: Button
var _go: Button
var _back: Button
var _compact: bool

func _init() -> void:
	_cancel = &"display_cancel"

func start(slot: int, day: int) -> void:
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	_at = LinsDisplay.place(GameState, slot, day) if FarmBorders.ground_known(GameState.world_seed) else Vector2.INF
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	_compact = size.y < 480 or size.x < 650
	_panel.custom_minimum_size = Vector2(minf(760, size.x * center.anchor_right - 14), minf(610, size.y - 12))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperPanel.PAPER, NotebookPaper.CLOTH, 5, 18, 11 if _compact else 20))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 6 if _compact else 12)
	var header := _title.get_parent() as HBoxContainer
	header.get_child(1).free()
	_title.text = "Lin's Terribly Important Display"
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 18 if _compact else 30)
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_back = _button(header, "Close", close)
	_back.size_flags_horizontal = SIZE_SHRINK_END
	_back.custom_minimum_size.x = 80
	_hint.add_theme_color_override(&"font_color", PaperPanel.INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if _compact else 19)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.custom_minimum_size.y = 41 if _compact else 54
	_track.focus_mode = FOCUS_NONE
	_track.custom_minimum_size.y = 98
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	_track.gui_input.connect(_point)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 10)
	stack.add_child(actions)
	actions.add_child(_tools)
	_tools.size_flags_horizontal = SIZE_EXPAND_FILL
	_tools.size_flags_stretch_ratio = 3
	_tools.add_theme_constant_override(&"separation", 9)
	_button(_tools, "Turn  R / X", _turn)
	_undo_key = _button(_tools, "", _undo)
	FieldPanel.says_why(_undo_key)
	_help = _button(_tools, "Hint H/LB", _show_hint)
	_go = _button(actions, "", _act)
	_go.add_theme_stylebox_override(&"normal", ScopeTheme.box(NotebookSticker.COLOURS[1], PaperPanel.STAMP, 2, 9, 5))
	if not _at.is_finite():
		close.call_deferred(VegBasket.LATER)
		return
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed,
			GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(_site_changed)
	GameState.world_seed_changed.connect(close)
	var stick := Pads.left_stick()
	_axes = {JOY_AXIS_LEFT_X: int(signf(stick.x)), JOY_AXIS_LEFT_Y: int(signf(stick.y))}
	_request()

func _button(parent: Container, words: String, action: Callable) -> Button:
	var key := PaperPanel.button(words, action)
	key.custom_minimum_size.y = 29 if _compact else 42
	key.add_theme_font_size_override(&"font_size", 14 if _compact else 19)
	parent.add_child(key)
	return key

func _site_changed() -> void:
	if _pending and not _closed and (not FarmBorders.ground_known(GameState.world_seed) or LinsDisplay.place(GameState, _slot, _day) != _at):
		close("The stand moved. Find it again.")

func _answer() -> int:
	if _mode == Mode.OFF:
		return 0
	var picks := 1
	for move: int in _moves:
		picks = (picks << 6) | move
	return picks

func _request() -> void:
	_waiting = true
	_pending = true
	_lost = false
	_tools.hide()
	_go.hide()
	_back.grab_focus()
	_hint.text = "Checking with Lin..."
	_cancel_args = [_ticket if _ticket else _page_id]
	var reply: Variant = await FarmCommands.request(&"display_finish" if _ticket else &"display_start",
		[_ticket, _answer()] if _ticket else [_slot, _day, _mode, _page_id])
	_waiting = false
	if _closed:
		return
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost or not reply.ok:
		_hint.text = ("No reply yet. The lid may be shut." if _ticket else "No reply yet.") if _lost else reply.reason
		if not _lost and reply.reason in [VegBasket.LATER, "The stand moved. Find it again."]:
			_pending = false
			return
		_go.text = "Ask again" if _lost else "Try again"
		_go.show()
		_go.grab_focus()
	elif _ticket:
		_finish()
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_mode = reply.mode
		_row = VegBasket.deal(GameState.world_seed, _day, _slot, reply.level)
		_age = 0
		_go.show()
		if _mode == Mode.OFF:
			for piece: Dictionary in _row.pieces:
				_moves.append(piece.home)
			_hint.text = "Shut the lid on the packed basket."
			_go.text = "Shut lid"
			_go.grab_focus()
		else:
			_tools.show()
			_help.visible = _mode != Mode.SHARP
			_update(START)
		_track.queue_redraw()

func _finish() -> void:
	_won = true
	_lost = false
	_pending = false
	_go.hide()
	_back.grab_focus()
	var source := DataManager.get_record(&"skills", "display_" + _row.rarity, "xp_sources")
	var words: String = ["No bruises recorded.", "Peas present. All of them.", "No leaks. No leeks either.", "Squash intact.",
		"Contents unusually tidy.", "Zero dents. I checked.", "Carrot sitting up straight.", "Lid level. Pulse normal."][(_day * LinsDisplay.COUNT + _slot) % 8]
	if _row.rarity == "legendary":
		words = "Both legs accounted for."
	_hint.text = "LIN: %s  +%d Agronomy XP" % [words, source.xp]
	_track.queue_redraw()

func _move() -> int:
	return _face * 16 + _corner.y * 4 + _corner.x

func _fits() -> bool:
	var bits := VegBasket.mask(_row, _moves.size(), _move())
	return bits != 0 and (bits & _used) == 0

func _update(words: String = "") -> void:
	_track.queue_redraw()
	_go.grab_focus()
	_undo_key.disabled = _moves.is_empty()
	_undo_key.text = "No undo yet" if _undo_key.disabled else "Undo  U / Y"
	if _moves.size() == _row.pieces.size():
		_tools.hide()
		_hint.text = "All tucked in. Shut the lid."
		_go.text = "Shut lid"
		return
	if _mode == Mode.RELAXED and _guide == -1:
		_guide = _hint_mask()
	if _guide == 0:
		words = "Undo a piece to make room."
	var limit := Vector2i(3, _row.rows - 1)
	for p: Vector2i in _row.pieces[_moves.size()].faces[_face]:
		limit = limit.min(Vector2i(3, _row.rows - 1) - p)
	_corner = _corner.clamp(Vector2i.ZERO, limit)
	_go.text = "Tuck Enter/A"
	if words != "":
		_hint.text = words
	elif not _fits():
		_hint.text = "Those spots are full. Move or turn it."
	else:
		_hint.text = "It fits here. Tuck it in or keep looking."

func _turn() -> void:
	if _rest or not _tools.visible:
		return
	_face = (_face + 1) % 4
	_update()

func _undo() -> void:
	if _rest or not _tools.visible or _moves.is_empty():
		return
	var move: int = _moves.pop_back()
	_used ^= VegBasket.mask(_row, _moves.size(), move)
	_face = move / 16
	_corner = Vector2i(move % 4, move % 16 / 4)
	_guide = -1
	_update("Back in your hand.")

func _show_hint() -> void:
	if _rest or not _tools.visible or not _help.visible:
		return
	_guide = _hint_mask()
	_update("Try the dotted spots." if _guide else "Undo a piece to make room.")

func _hint_mask() -> int:
	var move := VegBasket.hint(_row, _moves.size(), _used, {})
	return VegBasket.mask(_row, _moves.size(), move) if move >= 0 else 0

func _act() -> void:
	if _rest or _waiting or not _go.visible:
		return
	if not _tools.visible:
		_request()
	elif _fits():
		_used |= VegBasket.mask(_row, _moves.size(), _move())
		_moves.append(_move())
		_face = 0
		_corner = Vector2i.ZERO
		_guide = -1
		_update("Tucked in. Pick a gap for the next one.")
	else:
		_update()

func _point(event: InputEvent) -> void:
	if _rest or not _tools.visible or _closed or PlaytestNotes.is_typing():
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if not click and not event is InputEventMouseMotion:
		return
	var box := _basket()
	if box.has_point(event.position):
		var cell := Vector2i(((event.position - box.position) / (box.size.x / 4)).floor())
		if cell != _corner or click:
			_corner = cell
			_update()
		if click:
			accept_event()
			_act()

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
		return
	if event is InputEventJoypadMotion:
		var way := int(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_REST:
			_axes[event.axis] = 0
		if absf(event.axis_value) < DialUI.STICK_PUSH or _axes.get(event.axis) == way:
			accept_event()
			return
		_axes[event.axis] = way
		if _rest:
			accept_event()
			return
	if _rest:
		if event.is_action(&"ui_accept") or event.is_action(&"interact"):
			accept_event()
		return
	if not _tools.visible:
		return
	var key: int = event.keycode if event is InputEventKey and event.pressed and not event.echo else KEY_NONE
	var pad: int = event.button_index if event is InputEventJoypadButton and event.pressed else JOY_BUTTON_INVALID
	if key == KEY_R or pad == JOY_BUTTON_X:
		_turn()
	elif key == KEY_U or pad == JOY_BUTTON_Y:
		_undo()
	elif key == KEY_H or pad == JOY_BUTTON_LEFT_SHOULDER:
		_show_hint()
	else:
		var dx := int(event.is_action_pressed(&"ui_right", true)) - int(event.is_action_pressed(&"ui_left", true))
		var dy := int(event.is_action_pressed(&"ui_down", true)) - int(event.is_action_pressed(&"ui_up", true))
		if not dx and not dy:
			return
		_corner += Vector2i(dx, dy)
		_update()
	accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not PlaytestNotes.is_typing() and event.is_action(&"ui_accept"):
		accept_event()

func _process(delta: float) -> void:
	if _closed or not _go:
		return
	_rest = _rest and Pads.is_anything_down()
	_age += delta
	var who := GameState.local_player_id
	if _lost and _ticket and _day == GameState.lins_display.get("day") and _slot in GameState.lins_display.done.get(who, []):
		_finish()
	if _age >= VegBasket.WAIT or _day != GameClock.get_day_index() or not OldShapes.near(GameState, who, _at):
		close(VegBasket.LATER if _pending else "")

func _basket() -> Rect2:
	var step := minf((_track.size.y - 16) / _row.rows, (_track.size.x * 0.5 - 20) / 4)
	var span := Vector2(4, _row.rows) * step
	return Rect2((_track.size * Vector2(0.5, 1) - span) * 0.5, span)

func _draw_track() -> void:
	if _row.is_empty():
		return
	var box := _basket()
	var step := box.size.x / 4
	var ink := PaperPanel.INK
	_track.draw_style_box(ScopeTheme.box(PaperPanel.BUTTON, PaperPanel.STAMP, 3, 12, 0), box.grow(7))
	for i: int in 4 * _row.rows:
		var spot := box.position + Vector2(i % 4, i / 4) * step
		_track.draw_style_box(ScopeTheme.box(PaperPanel.PAPER, NotebookSticker.PENCIL, 1, 7, 0), Rect2(spot, Vector2.ONE * step).grow(-1))
	for i: int in _moves.size():
		_vegetable(i, _moves[i], box.position, step, false)
	var side := _track.size.x * 0.5
	var font_size := 15 if _compact else 21
	var label := "Lid shut" if _won else "Basket full"
	var cue: String = _row.rarity.capitalize() + " order"
	if _tools.visible:
		var index := _moves.size()
		var kind: int = _row.pieces[index].kind
		var veg: String = VegBasket.NAMES[kind]
		if kind == 0 and _row.rarity in ["rare", "legendary"]:
			veg = "Giant turnip" if _row.rarity == "rare" else "Turnip with legs"
		label = "%s   %d / %d" % [veg, index + 1, _row.pieces.size()]
		cue = "Move with arrows or stick"
		_vegetable(index, _move(), box.position, step, true)
		if _guide > 0:
			for i: int in 4 * _row.rows:
				if _guide & (1 << i):
					_track.draw_circle(box.position + (Vector2(i % 4, i / 4) + Vector2.ONE * 0.5) * step, step * 0.09, ink)
		var unit := minf(side / 10, (_track.size.y - 2.8 * font_size) / 8)
		var start := Vector2(1.5 * side - 4.5 * unit, _track.size.y * 0.5 - 4 * unit)
		if index + 1 == _row.pieces.size():
			_vegetable(index, _face * 16, start + Vector2(0.5, 0) * unit, unit * 2, false)
		for i: int in range(index + 1, _row.pieces.size()):
			var j := i - index - 1
			_vegetable(i, 0, start + Vector2(j % 2 * 5, j / 2 * 4) * unit, unit, false)
	else:
		_track.draw_circle(Vector2(1.5 * side, _track.size.y * 0.5), step * 0.85, NotebookSticker.COLOURS[1])
		_track.draw_string(NotebookUI.hand_font(), Vector2(side, _track.size.y * 0.5 + step * 0.25), "Lin", HORIZONTAL_ALIGNMENT_CENTER, side, int(step * 0.76), ink)
	_track.draw_string(ScopeTheme.body_font(), Vector2(side, font_size + 2), label, HORIZONTAL_ALIGNMENT_CENTER, side, font_size, ink)
	_track.draw_string(ScopeTheme.body_font(), Vector2(side, _track.size.y - 6), cue, HORIZONTAL_ALIGNMENT_CENTER, side, font_size, PaperPanel.STAMP)

# A continuous root with a leafy end. A ring marks the piece in hand, crosses mark clashes.
func _vegetable(index: int, move: int, start: Vector2, step: float, held: bool) -> void:
	var piece: Dictionary = _row.pieces[index]
	var shape: Array = piece.faces[move / 16]
	var base := start + Vector2(move % 4 + 0.5, move % 16 / 4 + 0.5) * step
	var tint: Color = NotebookSticker.COLOURS[TINTS[piece.kind]]
	var ink := PaperPanel.INK
	for edge: bool in [true, false]:
		var radius := step * (0.43 if edge else 0.37)
		var paint := ink if edge else tint
		for p: Vector2i in shape:
			var center := base + Vector2(p) * step
			_track.draw_circle(center, radius, paint, true, -1, true)
			for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				if p + dir in shape:
					_track.draw_line(center, center + Vector2(dir) * step, paint, radius * 1.6, true)
	var tip := base + Vector2(shape[0]) * step
	for side: int in [-1, 1]:
		_track.draw_line(tip, tip + Vector2(side * 0.19, -0.22) * step, ScopeTheme.CARD_OK, step * 0.11, true)
	if held:
		for p: Vector2i in shape:
			var center := base + Vector2(p) * step
			if _used & (1 << (move % 16 + p.y * 4 + p.x)):
				for side: int in [-1, 1]:
					var arm := Vector2(side, 1) * step * 0.27
					_track.draw_line(center - arm, center + arm, ScopeTheme.CARD_ALERT, 4, true)
			else:
				_track.draw_circle(center, step * 0.46, PaperPanel.STAMP, false, 2, true)
