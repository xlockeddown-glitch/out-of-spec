class_name TownWaterPlayUI
extends Control

const Play := TownWaterPlay
const PIECE_COLORS: Array[Color] = [PaperTheme.HONEY, PaperTheme.GREEN, PaperTheme.PEACH]
const WATER := PaperTheme.MINT
const CELL_FILL := NotebookPaper.PAPER
const CELL_EDGE := PaperTheme.INK
const MARK_FONT := 28
const KEY_SIZE := 66.0

var _id: String
var _can_continue: Callable
var _row: Dictionary
var _day: int
var _turn := 0
var _seconds := 0.0
var _running := false
var _pending := false
var _is_blocked: bool
var _previous: Control
var _shell: FieldPanel
var _hint: Label
var _start: Button
var _close: Button
var _keys: Array[Button] = []
var _draw_area: Control
var _cells: Array[Button] = []
var _marks: Array[Button] = []
var _order: Array[int] = []
var _placements: Array[Array] = []
var _tray: Dictionary[Vector2i, int] = {}
var _turns := 0
var _rotate: Button
var _undo: Button
var _samples: Array[int] = []
var _mark := 0.0


static func open_for(parent: Node, id: String, can_continue: Callable) -> void:
	if QuestsUI.other_panel_open(parent.get_tree()):
		return
	var page := TownWaterPlayUI.new()
	page.name = "TownWaterPlayUI"
	page._id = id
	page._can_continue = can_continue
	parent.add_child(page)


func _ready() -> void:
	_previous = get_viewport().gui_get_focus_owner()
	_is_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	add_to_group(QuestsUI.MODAL_GROUP)
	set_meta(PhoneZoom.OWN_FIT, true)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_force_pass_scroll_events = false
	_row = Play.spec(_id)
	_day = GameClock.get_day_index()
	_shell = FieldPanel.build(self, _row.title, 710, true, &"paper", PaperTheme.HONEY)
	_hint = ScopeTheme.label(_row.help, ScopeTheme.CARD_INK, 32)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shell.body.add_child(_hint)
	if _id == Play.PARCEL:
		_build_parcel()
	else:
		_build_gauge()
	_start = _shell.key(Play.word("start"), _begin)
	_close = _shell.close_key(Play.word("close"), _leave)
	_keys.append_array([_start, _close])
	_fit()
	get_viewport().size_changed.connect(_fit)
	GameState.farm_loaded.connect(_leave)
	CoopSession.lost.connect(_leave)
	_start.grab_focus()


func _fit() -> void:
	var height := maxf(KEY_SIZE, PhoneZoom.key_height())
	for key: Button in _keys:
		key.custom_minimum_size.y = height
	for cell: Button in _cells:
		cell.custom_minimum_size.x = height
	_hint.add_theme_font_size_override(&"font_size", roundi(32 * PhoneZoom.words_scale(32)))


func _leave() -> void:
	hide()
	queue_free()


func _exit_tree() -> void:
	RoverController.input_blocked = _is_blocked
	if is_instance_valid(_previous) and _previous.is_visible_in_tree():
		_previous.grab_focus()


func _input(event: InputEvent) -> void:
	if not visible or Controls.for_notes(event) or PlaytestNotes.is_typing():
		return
	if (event is InputEventJoypadButton or event is InputEventJoypadMotion) and not Pads.passes(event):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel") and (Pads.passes(event) or event.has_meta(PhoneZoom.OWN_PRESS)):
		get_viewport().set_input_as_handled()
		_leave()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action(&"interact") or event.is_action(&"ui_accept")):
		get_viewport().set_input_as_handled()


func _key(parent: Control, words: String, action: Callable) -> Button:
	var button := ScopeTheme.button(words, 32)
	button.pressed.connect(action)
	parent.add_child(button)
	_keys.append(button)
	return button


func _picture(parent: Control, minimum: Vector2, draw: Callable) -> void:
	_draw_area = Control.new()
	_draw_area.custom_minimum_size = minimum
	_draw_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_area.size_flags_horizontal = SIZE_EXPAND_FILL
	_draw_area.draw.connect(draw)
	parent.add_child(_draw_area)


func _build_parcel() -> void:
	var row := FieldPanel.side_by_side(_shell.body)
	var board := GridContainer.new()
	board.columns = Play.parcel_size().x
	board.add_theme_constant_override(&"h_separation", 7)
	board.add_theme_constant_override(&"v_separation", 7)
	row.add_child(board)
	for y: int in Play.parcel_size().y:
		for x: int in Play.parcel_size().x:
			var cell := Vector2i(x, y)
			var button := _key(board, "·", _place_piece.bind(cell))
			button.disabled = true
			_cells.append(button)
	var card := FieldPanel.stack(row, 6)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	_picture(card, Vector2(176, 96), _draw_piece)
	_rotate = _key(card, Play.word("turn"), _rotate_piece)
	_undo = _key(card, Play.word("undo"), _undo_piece)
	_rotate.disabled = true
	_undo.disabled = true


func _build_gauge() -> void:
	_picture(_shell.body, Vector2(560, 186), _draw_gauge)
	var buttons := FieldPanel.side_by_side(_shell.body)
	for mark: int in range(1, int(_row.marks) + 1):
		var button := _key(buttons, str(mark), _read.bind(mark))
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.disabled = true
		_marks.append(button)


func _begin() -> void:
	if _pending or _running:
		return
	if not _can_continue.call():
		_result(Play.word("away"))
		return
	_day = GameClock.get_day_index()
	if _id == Play.RIVER:
		_pending = true
		_start.disabled = true
		var reply: Variant = await FarmCommands.request(&"read_dial", [_id, _day, Play.READ_START])
		if not is_inside_tree() or is_queued_for_deletion():
			return
		_pending = false
		if not reply is Dictionary or not reply.get("ok", false):
			_result(_read_reply(reply))
			return
		_samples.assign(reply.marks)
		_mark = 0.0
	else:
		_order = Play.parcel_order(GameState.world_seed, _day, _turn)
		_turn += 1
		_tray.clear()
		_placements.clear()
		_turns = 0
	_running = true
	_seconds = 0.0
	_hint.text = _row.help
	_start.disabled = true
	if _id == Play.PARCEL:
		_refresh_board()
		_cells[0].grab_focus()
	else:
		_close.grab_focus()


func _process(delta: float) -> void:
	if not _running:
		return
	if _day != GameClock.get_day_index():
		_result(Play.word("fresh"))
		return
	if not _can_continue.call():
		_result(Play.word("away"))
		return
	_seconds += delta
	if _id == Play.PARCEL and _placements.size() == _order.size() and _seconds >= float(_row.settle_s):
		_result(_row.success)
	elif _seconds >= float(_row.seconds):
		_result(Play.word("over"))
	elif _id == Play.RIVER:
		_update_gauge(delta)


func _result(words: String) -> void:
	_running = false
	_hint.text = words
	for key: Button in _keys:
		key.disabled = key not in [_start, _close]
	_start.text = Play.word("retry")
	_start.grab_focus()
	_draw_area.queue_redraw()


func _read(mark: int) -> void:
	if _pending or not _running or _seconds < Play.gauge_seconds():
		return
	_pending = true
	var day := _day
	var reply: Variant = await FarmCommands.request(&"read_dial", [_id, day, mark])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_pending = false
	if _running:
		_result(_read_reply(reply) if day == GameClock.get_day_index() else Play.word("fresh"))


func _read_reply(reply: Variant) -> String:
	if FarmCommands._no_answer.get(&"read_dial", false):
		return Play.word("no_reply")
	return str(reply.get("line", reply.get("reason", Play.word("no_reply")))) if reply is Dictionary else Play.word("no_reply")


func _update_gauge(delta: float) -> void:
	var s := float(_row.sample_s)
	var sample := floori(_seconds / s)
	if sample < _samples.size():
		var last := 0.0 if sample == 0 else float(_samples[sample - 1])
		_mark = lerpf(last, _samples[sample], smoothstep(0.0, 0.6, fmod(_seconds, s) / s))
	else:
		if _marks[0].disabled:
			for mark: Button in _marks:
				mark.disabled = false
			_marks[0].grab_focus()
		_mark = move_toward(_mark, 0.0, delta * float(_row.marks))
	_draw_area.queue_redraw()


func _rotate_piece() -> void:
	_turns = (_turns + 1) % 4
	_draw_area.queue_redraw()


func _undo_piece() -> void:
	if _placements.is_empty():
		return
	var cells: Array = _placements.pop_back()
	for cell: Vector2i in cells:
		_tray.erase(cell)
	_turns = 0
	_hint.text = _row.help
	_refresh_board()
	if _undo.disabled:
		_cells[0].grab_focus()


func _place_piece(at: Vector2i) -> void:
	var index := _placements.size()
	if index >= _order.size():
		return
	var shape := Play.piece(_order[index], _turns)
	if not Play.fits(_tray, shape, at):
		_hint.text = _row.miss
		return
	var placed: Array[Vector2i] = []
	for cell: Vector2i in shape:
		var where := at + cell
		_tray[where] = index
		placed.append(where)
	_placements.append(placed)
	_turns = 0
	var packed := _placements.size() == _order.size()
	_hint.text = _row.packed if packed else _row.help
	_refresh_board()


func _refresh_board() -> void:
	var dimensions := Play.parcel_size()
	var packed := _order.size() == _placements.size()
	for i: int in _cells.size():
		var at := Vector2i(i % dimensions.x, floori(float(i) / dimensions.x))
		_cells[i].text = str(_tray[at] + 1) if _tray.has(at) else "·"
		_cells[i].disabled = packed
	_rotate.disabled = packed
	_undo.disabled = packed or _placements.is_empty()
	if packed:
		_close.grab_focus()
	_draw_area.queue_redraw()


func _draw_piece() -> void:
	var index := _placements.size()
	if not _running or index >= _order.size():
		return
	var shape := Play.piece(_order[index], _turns)
	var unit := 29.0
	var origin := Vector2(18, 2)
	for cell: Vector2i in shape:
		var box := Rect2(origin + Vector2(cell) * unit, Vector2.ONE * (unit - 3))
		_draw_area.draw_rect(box, PIECE_COLORS[index])
		_draw_area.draw_rect(box, CELL_EDGE, false, 2)
	_draw_area.draw_rect(Rect2(origin, Vector2.ONE * (unit - 3)), CELL_EDGE, false, 3)
	_draw_area.draw_string(ThemeDB.fallback_font, Vector2(121, 37), str(index + 1),
		HORIZONTAL_ALIGNMENT_LEFT, -1, MARK_FONT, CELL_EDGE)


func _draw_gauge() -> void:
	var left := _draw_area.size.x * 0.5 - 126.0
	var box := Rect2(left, 14, 230, 168)
	var steps := float(_row.marks)
	var wet := box.size.y * _mark / steps
	_draw_area.draw_rect(box, CELL_FILL)
	_draw_area.draw_rect(Rect2(box.position.x, box.end.y - wet, box.size.x, wet), WATER)
	_draw_area.draw_rect(box, CELL_EDGE, false, 3)
	for mark: int in int(_row.marks):
		var y := box.end.y - box.size.y * (mark + 1) / steps
		_draw_area.draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y), CELL_EDGE, 2, true)
		_draw_area.draw_string(ThemeDB.fallback_font, Vector2(box.end.x + 16, y + 9), str(mark + 1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, MARK_FONT, CELL_EDGE)
