class_name TownWaterPlayUI
extends Control
## The page for packing a parcel and the page for reading the river gauge. The host checks both
## answers, so this only shows them.

## The host took a good answer.
signal finished

const Play := preload("res://scripts/world/town_water_play.gd")
const PAPER := NotebookPaper.PAPER
const INK := PaperTheme.INK
const RIBBON := PaperTheme.RUST_INK
const KEY_SIZE := 66.0
## Widths of the page and sizes of one square in the box, on a large screen and on a phone.
const WIDE := 1040.0
const WIDE_SMALL := 1480.0
const SQUARE := 118.0
## The pieces after the next one are drawn this much smaller.
const LATER := 0.5
const SOUNDS: Dictionary[StringName, AudioStreamWAV] = {
	&"put": preload("res://assets/sounds/place_take.wav"),
	&"turn": preload("res://assets/sounds/sand_pat.wav"),
	&"no": preload("res://assets/sounds/farm_boop.wav"),
	&"lid": preload("res://assets/sounds/place_thump.wav"),
	&"mark": preload("res://assets/sounds/farm_stamp.wav"),
	&"wave": preload("res://assets/sounds/pucker_lap.wav"),
	&"right": preload("res://assets/sounds/daily_right.wav"),
	&"wrong": preload("res://assets/sounds/daily_wrong.wav"),
}
const LOUD_DB := -14.0

# The theme's pastels are for cards. What lies on them gets a stronger shade of the same colors.
static var _goods: Array[Color] = [_strong(PaperTheme.PEACH, 0.54, 0.91), _strong(PaperTheme.GREEN, 0.40, 0.69),
		_strong(PaperTheme.HONEY, 0.73, 0.93)]
static var _water := _strong(PaperTheme.MINT, 0.43, 0.77)
static var _duck := _strong(PaperTheme.HONEY, 0.76, 1.0)

var _id: String
var _can_continue: Callable
var _row: Dictionary
var _day: int
var _seconds := 0.0
var _running := false
var _pending := false
var _done := false
var _is_blocked: bool
var _previous: Control
var _shell: FieldPanel
var _hint: Label
var _start: Button
var _close: Button
var _keys: Array[Button] = []
var _art: Control
var _sound := AudioStreamPlayer.new()
var _age := 0.0

var _board: Control
var _cells: Array[Button] = []
var _order: Array[Array] = []
var _placements: Array[Array] = []  # [spot, turns] in the order of the pieces
var _tray: Dictionary[Vector2i, int] = {}
var _turns := 0
var _over := Vector2i.ZERO
var _rotate: Button
var _undo: Button
var _since := 9.0  # seconds since the last piece went in
var _wrong := 0.0
var _lid := 0.0

var _waves: Array[int] = []
var _wave := -1
var _mark := -1.0
var _tag := 0.0
var _splash := 0.0


static func open_for(parent: Node, id: String, can_continue: Callable) -> TownWaterPlayUI:
	if QuestsUI.other_panel_open(parent.get_tree()):
		return null
	var page := TownWaterPlayUI.new()
	page.name = "TownWaterPlayUI"
	page._id = id
	page._can_continue = can_continue
	parent.add_child(page)
	return page


func _ready() -> void:
	_previous = get_viewport().gui_get_focus_owner()
	_is_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	add_to_group(QuestsUI.MODAL_GROUP)
	set_meta(PhoneZoom.OWN_FIT, true)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_force_pass_scroll_events = false
	_sound.volume_db = LOUD_DB
	add_child(_sound)
	_row = Play.spec(_id)
	_day = GameClock.get_day_index()
	var is_parcel := _id == Play.PARCEL
	_shell = FieldPanel.build(self, _row.title, WIDE, true, &"tag" if is_parcel else &"drop",
			PaperTheme.PEACH if is_parcel else PaperTheme.BLUE)
	PaperTheme.paint(_shell.body, PaperTheme.PEACH if is_parcel else PaperTheme.BLUE)
	_hint = ScopeTheme.label(_row.help, ScopeTheme.CARD_INK, 30)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shell.body.add_child(_hint)
	if is_parcel:
		_build_parcel()
	else:
		_build_gauge()
	_start = _shell.key(Play.word("start"), _press)
	_close = _shell.close_key(Play.word("close"), _leave)
	_keys.append_array([_start, _close])
	_fit()
	get_viewport().size_changed.connect(_fit)
	GameState.farm_loaded.connect(_leave)
	CoopSession.lost.connect(_leave)
	_start.grab_focus()
	if is_parcel:
		_begin()


func _fit() -> void:
	var height := maxf(KEY_SIZE, PhoneZoom.key_height())
	var words := roundi(30 * PhoneZoom.words_scale(30))
	_shell.panel.custom_minimum_size.x = WIDE_SMALL if PhoneZoom.is_small() else WIDE
	_shell.note.add_theme_font_size_override(&"font_size", words)
	for key: Button in _keys:
		key.custom_minimum_size.y = height
		key.add_theme_font_size_override(&"font_size", words)
	for cell: Button in _cells:
		cell.custom_minimum_size = Vector2.ONE * maxf(SQUARE, height * 1.2)
	if _id == Play.RIVER:
		_art.custom_minimum_size.y = 470.0
	_hint.add_theme_font_size_override(&"font_size", words)
	# Two lines stay free, so the page keeps its height while the words change.
	_hint.custom_minimum_size.y = _hint.get_theme_font(&"font").get_height(words) * 2.0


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
	elif _rotate != null and not _rotate.disabled and event.is_action_pressed(&"build_rotate"):
		get_viewport().set_input_as_handled()
		_rotate_piece()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action(&"interact") or event.is_action(&"ui_accept")):
		get_viewport().set_input_as_handled()
		if _id == Play.RIVER and _running and event.is_action_pressed(&"interact") and Pads.passes(event):
			_press()


func _play(id: StringName, pitch: float = 1.0) -> void:
	_sound.stream = SOUNDS[id]
	_sound.pitch_scale = pitch
	_sound.play()


func _key(parent: Control, words: String, action: Callable) -> Button:
	var button := ScopeTheme.button(words, 30)
	button.pressed.connect(action)
	parent.add_child(button)
	_keys.append(button)
	return button


func _picture(parent: Control, minimum: Vector2, draw: Callable) -> Control:
	var art := Control.new()
	art.custom_minimum_size = minimum
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size_flags_horizontal = SIZE_EXPAND_FILL
	art.draw.connect(draw)
	parent.add_child(art)
	return art


func _press() -> void:
	if _id == Play.RIVER and _running:
		_mark_water()
	else:
		_begin()


func _begin() -> void:
	if _pending or _running:
		return
	if not _can_continue.call():
		_result(Play.word("away"))
		return
	_day = GameClock.get_day_index()
	_pending = true
	_start.disabled = true
	var reply: Variant = await FarmCommands.request(&"read_dial", [_id, _day, Play.READ_START])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_pending = false
	if not reply is Dictionary or not reply.get("ok", false):
		_result(_read_reply(reply))
		return
	_running = true
	_done = false
	_seconds = 0.0
	_hint.text = _row.help
	if _id == Play.PARCEL:
		_order = Play.parcel_order(GameState.world_seed, _day, reply.visit)
		_tray.clear()
		_placements.clear()
		_turns = _order[0][1]
		_lid = 0.0
		_start.hide()
		_refresh_board()
		_cells[0].grab_focus()
	else:
		_waves.assign(reply.marks)
		_wave = -1
		_mark = -1.0
		_start.text = _row.press
		_start.disabled = false
		_start.grab_focus()


func _process(delta: float) -> void:
	_age += delta
	_since += delta
	_wrong = maxf(0.0, _wrong - delta * 3.0)
	_splash = maxf(0.0, _splash - delta * 2.0)
	_art.queue_redraw()
	if _board != null:
		_board.queue_redraw()
	if not _running:
		return
	if _day != GameClock.get_day_index():
		_result(Play.word("fresh"))
		return
	if not _can_continue.call():
		_result(Play.word("away"))
		return
	_seconds += delta
	if _id == Play.RIVER:
		_run_gauge(delta)
	elif not _order.is_empty() and _placements.size() == _order.size():
		var before := _lid
		_lid = minf(1.0, _lid + delta / float(_row.lid_s))
		if before < 0.5 and _lid >= 0.5:
			_play(&"lid")
		if _lid >= 1.0:
			_send(_answer())


func _send(answer: int) -> void:
	if _pending:
		return
	_pending = true
	var day := _day
	var reply: Variant = await FarmCommands.request(&"read_dial", [_id, day, answer])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_pending = false
	if not _running:
		return
	var is_good: bool = reply is Dictionary and reply.get("ok", false)
	var words := _read_reply(reply) if is_good or day == GameClock.get_day_index() else Play.word("fresh")
	if _id == Play.RIVER and reply is Dictionary and (is_good or words == _row.miss):
		words += " " + _row.compare % [_mark, _waves.max() / 10.0]
	_result(words, is_good)


func _result(words: String, is_good: bool = false) -> void:
	_running = false
	_done = is_good
	_hint.text = words
	_shell.note.text = ""
	for key: Button in _keys:
		key.disabled = key not in [_start, _close]
	_start.text = _row.more if is_good and _id == Play.PARCEL else Play.word("retry")
	_start.show()
	_start.grab_focus()
	_play(&"right" if is_good else &"wrong")
	if is_good:
		finished.emit()


func _read_reply(reply: Variant) -> String:
	if FarmCommands._no_answer.get(&"read_dial", false):
		return Play.word("no_reply")
	return str(reply.get("line", reply.get("reason", Play.word("no_reply")))) if reply is Dictionary else Play.word("no_reply")


# --- The parcel ------------------------------------------------------------------

func _build_parcel() -> void:
	var row := FieldPanel.side_by_side(_shell.body)
	var grid := GridContainer.new()
	grid.columns = Play.parcel_size().x
	grid.add_theme_constant_override(&"h_separation", 0)
	grid.add_theme_constant_override(&"v_separation", 0)
	var box := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		box.add_theme_constant_override(side, 14)
	row.add_child(box)
	box.add_child(grid)
	var empty := StyleBoxEmpty.new()
	for y: int in Play.parcel_size().y:
		for x: int in Play.parcel_size().x:
			var cell := Vector2i(x, y)
			var button := Button.new()
			for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed", &"focus"]:
				button.add_theme_stylebox_override(state, empty)
			button.accessibility_name = "Column %d, row %d" % [x + 1, y + 1]
			button.pressed.connect(_place_piece.bind(cell))
			button.focus_entered.connect(_point_at.bind(cell))
			button.mouse_entered.connect(_point_at.bind(cell))
			button.disabled = true
			grid.add_child(button)
			_keys.append(button)
			_cells.append(button)
	_board = Control.new()
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	box.add_child(_board)
	var card := FieldPanel.stack(row, 10)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	_art = _picture(card, Vector2(240, 120), _draw_waiting)
	_art.size_flags_vertical = SIZE_EXPAND_FILL
	_rotate = _key(card, Play.word("turn"), _rotate_piece)
	_undo = _key(card, Play.word("undo"), _undo_piece)
	_rotate.disabled = true
	_undo.disabled = true


func _point_at(cell: Vector2i) -> void:
	_over = cell


## Where the piece goes when the player points at a square: its middle follows, and it stays in the box.
func _spot(shape: Array[Vector2i], cell: Vector2i) -> Vector2i:
	var far := Vector2i.ZERO
	for part: Vector2i in shape:
		far = far.max(part)
	return (cell - far / 2).clamp(Vector2i.ZERO, Play.parcel_size() - far - Vector2i.ONE)


func _shape() -> Array[Vector2i]:
	return Play.piece(_order[_placements.size()][0], _turns)


func _rotate_piece() -> void:
	_turns = (_turns + 1) % 4
	_play(&"turn", 1.2)


func _undo_piece() -> void:
	if _placements.is_empty():
		return
	var index := _placements.size() - 1
	_turns = _placements.pop_back()[1]
	for cell: Vector2i in _tray.keys():
		if _tray[cell] == index:
			_tray.erase(cell)
	_hint.text = _row.help
	_play(&"turn", 0.85)
	_refresh_board()
	if _undo.disabled:
		_cells[0].grab_focus()


func _place_piece(cell: Vector2i) -> void:
	if not _running or _placements.size() >= _order.size():
		return
	_over = cell
	var shape := _shape()
	var at := _spot(shape, cell)
	if not Play.fits(_tray, shape, at):
		_hint.text = _row.miss
		_wrong = 1.0
		_play(&"no")
		return
	for part: Vector2i in shape:
		_tray[at + part] = _placements.size()
	_placements.append([at, _turns])
	_since = 0.0
	_play(&"put", 0.9 + 0.12 * _placements.size())
	var is_full := _placements.size() == _order.size()
	if not is_full:
		_turns = _order[_placements.size()][1]
	_hint.text = _row.packed if is_full else _row.help
	_refresh_board()


func _answer() -> int:
	var answer := 0
	for i: int in _placements.size():
		answer |= Play.placed(i, _placements[i][0], _placements[i][1])
	return answer


func _refresh_board() -> void:
	var is_full := _order.size() == _placements.size()
	for cell: Button in _cells:
		cell.disabled = is_full
	_rotate.disabled = is_full
	_undo.disabled = is_full or _placements.is_empty()
	if is_full:
		_close.grab_focus()


## A soft parcel piece: one rounded shape over all its squares, with a stitched edge and a small pattern.
func _draw_goods(on: Control, cells: Array[Vector2i], corner: Vector2, unit: float, index: int, fade: float = 0.0) -> void:
	var color := _goods[index].lerp(PAPER, fade)
	for layer: int in 3:
		var inset: float = unit * [0.03, 0.065, 0.13][layer]
		var box := StyleBoxFlat.new()
		box.anti_aliasing = true
		box.bg_color = [INK.lerp(color, 0.25 + fade * 0.5), color, color.lightened(0.16)][layer]
		for cell: Vector2i in cells:
			var is_left := cell + Vector2i.LEFT in cells
			var is_right := cell + Vector2i.RIGHT in cells
			var is_up := cell + Vector2i.UP in cells
			var is_down := cell + Vector2i.DOWN in cells
			var r := roundi(unit * 0.3 - inset)
			box.corner_radius_top_left = 0 if is_left or is_up else r
			box.corner_radius_top_right = 0 if is_right or is_up else r
			box.corner_radius_bottom_left = 0 if is_left or is_down else r
			box.corner_radius_bottom_right = 0 if is_right or is_down else r
			var from := corner + Vector2(cell) * unit + Vector2(0.0 if is_left else inset, 0.0 if is_up else inset)
			var to := corner + Vector2(cell + Vector2i.ONE) * unit - Vector2(-1.5 if is_right else inset, -1.5 if is_down else inset)
			on.draw_style_box(box, Rect2(from, to - from))
	var ink := INK.lerp(color, 0.45 + fade * 0.4)
	for cell: Vector2i in cells:
		var middle := corner + (Vector2(cell) + Vector2.ONE * 0.5) * unit
		match index:
			0:
				on.draw_circle(middle + Vector2(-0.07, -0.05) * unit, unit * 0.085, ink, true, -1.0, true)
				on.draw_circle(middle + Vector2(0.07, -0.05) * unit, unit * 0.085, ink, true, -1.0, true)
				on.draw_colored_polygon(PackedVector2Array([middle + Vector2(-0.145, -0.01) * unit,
						middle + Vector2(0.145, -0.01) * unit, middle + Vector2(0, 0.16) * unit]), ink)
			1:
				for k: int in 3:
					var x := (k - 1) * 0.16 * unit
					on.draw_line(middle + Vector2(x - 0.05 * unit, 0.14 * unit), middle + Vector2(x + 0.05 * unit, -0.14 * unit), ink, unit * 0.05, true)
			_:
				for k: int in 5:
					on.draw_circle(middle + Vector2.from_angle(TAU * k / 5.0 - PI / 2.0) * unit * 0.1, unit * 0.06, ink, true, -1.0, true)
				on.draw_circle(middle, unit * 0.05, PAPER, true, -1.0, true)


func _draw_board() -> void:
	var size_cells := Vector2(Play.parcel_size())
	var unit := _board.size.x / size_cells.x
	var inside := Rect2(Vector2.ZERO, size_cells * unit)
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(22)
	box.bg_color = PaperTheme.HONEY.darkened(0.18)
	box.border_color = INK
	box.set_border_width_all(3)
	_board.draw_style_box(box, inside.grow(14))
	box.set_corner_radius_all(14)
	box.set_border_width_all(0)
	box.bg_color = PAPER
	_board.draw_style_box(box, inside)
	for y: int in Play.parcel_size().y:
		for x: int in Play.parcel_size().x:
			_board.draw_circle((Vector2(x, y) + Vector2.ONE * 0.5) * unit, unit * 0.06, Color(INK, 0.22), true, -1.0, true)
	for index: int in _placements.size():
		var cells: Array[Vector2i] = []
		var middle := Vector2.ZERO
		for cell: Vector2i in _tray:
			if _tray[cell] == index:
				cells.append(cell)
				middle += (Vector2(cell) + Vector2.ONE * 0.5) * unit / 4.0
		var grow := 1.0
		if index == _placements.size() - 1 and _since < 0.3:
			grow = 1.0 + 0.16 * sin(_since / 0.3 * PI) * (1.0 - _since / 0.3)
		_board.draw_set_transform(middle * (1.0 - grow), 0.0, Vector2.ONE * grow)
		_draw_goods(_board, cells, Vector2.ZERO, unit, index)
	_board.draw_set_transform(Vector2.ZERO)
	if _running and _placements.size() < _order.size():
		var shape := _shape()
		var at := _spot(shape, _over)
		var is_free := Play.fits(_tray, shape, at)
		var sway := Vector2(sin(_wrong * 18.0) * _wrong * 8.0, 0)
		if is_free:
			_draw_goods(_board, shape, Vector2(at) * unit, unit, _placements.size(), 0.5)
		else:
			for part: Vector2i in shape:
				var spot := Rect2(Vector2(at + part) * unit + sway, Vector2.ONE * unit).grow(-unit * 0.16)
				_board.draw_line(spot.position, spot.end, PaperTheme.BAD, 6.0, true)
				_board.draw_line(Vector2(spot.end.x, spot.position.y), Vector2(spot.position.x, spot.end.y), PaperTheme.BAD, 6.0, true)
	if _lid > 0.0 and _order.size() == _placements.size():
		_draw_lid(inside)


## The lid drops on, then the ribbon crosses it and the bow opens.
func _draw_lid(inside: Rect2) -> void:
	var down := clampf(_lid / 0.5, 0.0, 1.0)
	var fall := 1.0 - down * down
	var lid := inside.grow(18 + fall * 26)
	lid.position.y -= fall * inside.size.y * 0.55
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(24)
	box.bg_color = Color(PaperTheme.HONEY, minf(1.0, down * 2.5))
	box.border_color = Color(INK, box.bg_color.a)
	box.set_border_width_all(3)
	_board.draw_style_box(box, lid)
	var tie := clampf((_lid - 0.55) / 0.25, 0.0, 1.0)
	if tie <= 0.0:
		return
	var middle := lid.get_center()
	var half := (lid.size * 0.5 - Vector2.ONE * 3.0) * tie
	_board.draw_rect(Rect2(middle - Vector2(half.x, 17), Vector2(half.x * 2.0, 34)), RIBBON)
	_board.draw_rect(Rect2(middle - Vector2(17, half.y), Vector2(34, half.y * 2.0)), RIBBON)
	var bloom := clampf((_lid - 0.78) / 0.22, 0.0, 1.0)
	bloom = bloom + sin(bloom * PI) * 0.25
	for side: float in [-1.0, 1.0]:
		for layer: int in 2:
			_board.draw_set_transform(middle + Vector2(side * 54.0 * bloom, -16.0 * bloom), side * -0.35, Vector2(1.5, 1.0) * bloom)
			_board.draw_circle(Vector2.ZERO, 38.0 if layer == 0 else 31.0, RIBBON.darkened(0.25) if layer == 0 else RIBBON.lightened(0.14), true, -1.0, true)
	_board.draw_set_transform(Vector2.ZERO)
	_board.draw_circle(middle, 22.0 * bloom, RIBBON.darkened(0.25), true, -1.0, true)
	_board.draw_circle(middle, 17.0 * bloom, RIBBON.lightened(0.2), true, -1.0, true)


## The piece to place now, and the ones after it smaller beside it.
func _draw_waiting() -> void:
	if _order.is_empty() or _lid > 0.0:
		return
	var shapes: Array[Array] = []
	var spans: Array[Vector2] = []
	var wide := 0.0
	for index: int in range(_placements.size(), _order.size()):
		var is_next := shapes.is_empty()
		var shape := Play.piece(_order[index][0], _turns if is_next else int(_order[index][1]))
		var far := Vector2i.ZERO
		for part: Vector2i in shape:
			far = far.max(part)
		shapes.append(shape)
		spans.append(Vector2(far + Vector2i.ONE))
		# The first one keeps the same room whichever way it is turned.
		wide += maxf(far.x, far.y) + 1.0 if is_next else (far.x + 1.0) * LATER
	if shapes.is_empty():
		return
	var gap := 22.0
	var unit := minf(_art.size.y / 4.1, (_art.size.x - gap * shapes.size()) / wide)
	var left := gap * 0.5
	for k: int in shapes.size():
		var each := unit if k == 0 else unit * LATER
		_draw_goods(_art, shapes[k], Vector2(left, (_art.size.y - spans[k].y * each) * 0.5), each, _placements.size() + k)
		left += (maxf(spans[0].x, spans[0].y) if k == 0 else spans[k].x) * each + gap


# --- The gauge -------------------------------------------------------------------

func _build_gauge() -> void:
	_art = _picture(_shell.body, Vector2(560, 300), _draw_gauge)


func _run_gauge(delta: float) -> void:
	var s := float(_row.sample_s)
	var wave := floori(_seconds / s)
	if wave != _wave and wave < _waves.size():
		_wave = wave
		_shell.note.text = _row.wave % [wave + 1, _waves.size()]
		_play(&"wave", 0.9 + 0.08 * wave)
	_tag = lerpf(_tag, maxf(_mark, 0.0), 1.0 - exp(-22.0 * delta))
	if _seconds < Play.gauge_seconds() + float(_row.end_s):
		return
	if _mark < 0.0:
		_result(_row.unmarked)
	else:
		_send(roundi(_mark * 10.0))


func _mark_water() -> void:
	if _pending or _seconds >= Play.gauge_seconds():
		return
	_mark = snappedf(Play.water(_waves, _seconds), 0.1)
	if _tag <= 0.0:
		_tag = _mark
	_splash = 1.0
	_play(&"mark", 0.85 + _mark * 0.04)


func _draw_gauge() -> void:
	var high := float(_row.scale)
	var tank := Rect2(_art.size.x * 0.5 - 250.0, 12, 440, _art.size.y - 24)
	var level := Play.water(_waves, _seconds) if _running else float(_row.low)
	var height := func(mark: float) -> float: return tank.end.y - 8.0 - (tank.size.y - 24.0) * mark / high
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(26)
	box.bg_color = PAPER
	box.border_color = INK
	box.set_border_width_all(4)
	_art.draw_style_box(box, tank)
	var surface := PackedVector2Array()
	var top: float = height.call(level)
	var bob := 3.0 + _splash * 5.0
	for k: int in 25:
		var x := tank.position.x + 5.0 + (tank.size.x - 10.0) * k / 24.0
		surface.append(Vector2(x, top + sin(k * 0.55 + _age * 3.4) * bob))
	var body := surface.duplicate()
	for k: int in 9:
		body.append(tank.end + Vector2(-26, -26) + Vector2.from_angle(PI * 0.5 * k / 8.0) * 21.0)
	for k: int in 9:
		body.append(Vector2(tank.position.x + 26, tank.end.y - 26) + Vector2.from_angle(PI * 0.5 + PI * 0.5 * k / 8.0) * 21.0)
	_art.draw_colored_polygon(body, _water)
	_art.draw_polyline(surface, PAPER, 5.0, true)
	for k: int in 4:
		var rise := fposmod(_age * 0.25 + k * 0.27, 1.0)
		var at := Vector2(tank.position.x + 60 + k * 100, lerpf(tank.end.y - 14, top + 14, rise))
		if at.y > top + 12:
			_art.draw_arc(at, 4.0 + k % 2 * 2.0, 0, TAU, 14, Color(PAPER, 0.8), 2.0, true)
	_draw_duck(Vector2(tank.position.x + 92, top + sin(92.0 / 12.5 + _age * 3.4) * bob), sin(_age * 2.6) * 0.1)
	var font := ThemeDB.fallback_font
	var px := PhoneZoom.drawn(_art, 24)
	for mark: int in int(high) + 1:
		var y: float = height.call(float(mark))
		var is_long := mark % 2 == 0
		_art.draw_line(Vector2(tank.end.x - (44 if is_long else 26), y), Vector2(tank.end.x - 6, y), INK, 4 if is_long else 2, true)
		if is_long:
			PhoneZoom.paint_word(_art, font, Vector2(tank.end.x + 12, y + px * 0.35), str(mark), HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)
	if not _running and not _waves.is_empty() and (_done or _mark >= 0.0):
		var y: float = height.call(_waves.max() / 10.0)
		_art.draw_dashed_line(Vector2(tank.position.x + 6, y), Vector2(tank.end.x - 6, y), PaperTheme.TEAL_INK, 5, 14, true, true)
	if _mark >= 0.0:
		var y: float = height.call(_tag if _running else _mark)
		var tip := Vector2(tank.position.x + 14, y)
		var flag := PackedVector2Array([tip, tip + Vector2(-26, -20), tip + Vector2(-104, -20), tip + Vector2(-104, 20), tip + Vector2(-26, 20)])
		_art.draw_colored_polygon(flag, PaperTheme.PEACH)
		flag.append(tip)
		_art.draw_polyline(flag, INK, 4, true)
		_art.draw_line(tip, Vector2(tank.end.x - 48, y), RIBBON, 4, true)
		PhoneZoom.paint_word(_art, font, tip + Vector2(-98, px * 0.35), "%.1f" % _mark, HORIZONTAL_ALIGNMENT_CENTER, 72, px, INK)


func _draw_duck(at: Vector2, lean: float) -> void:
	_art.draw_set_transform(at, lean)
	for layer: int in 2:
		var grow := 3.0 if layer == 0 else 0.0
		var color := INK if layer == 0 else _duck
		_art.draw_colored_polygon(_oval(Vector2(0, -8), Vector2(34 + grow, 20 + grow)), color)
		_art.draw_colored_polygon(PackedVector2Array([Vector2(-26, -14), Vector2(-46 - grow, -28 - grow), Vector2(-28, 4 + grow)]), color)
		_art.draw_circle(Vector2(20, -36), 17 + grow, color, true, -1.0, true)
		_art.draw_colored_polygon(_oval(Vector2(40, -33), Vector2(10 + grow, 5 + grow)), INK if layer == 0 else PaperTheme.PEACH)
	_art.draw_circle(Vector2(25, -40), 3.5, INK, true, -1.0, true)
	_art.draw_arc(Vector2(-6, -12), 11, 0.3, 2.6, 12, INK.lerp(_duck, 0.4), 3.0, true)
	_art.draw_set_transform(Vector2.ZERO)


static func _oval(middle: Vector2, half: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: int in 24:
		out.append(middle + Vector2.from_angle(TAU * k / 24.0) * half)
	return out


static func _strong(color: Color, saturation: float, value: float) -> Color:
	color.s = saturation
	color.v = value
	return color
