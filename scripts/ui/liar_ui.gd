class_name LiarUI
extends CanvasLayer
## The page of Ballast's log (slice 456): twenty morning checks of one brass stud as bars
## against the stud's line, the count to tell the captain, the player's own readings and how
## far they scatter, Ballast owning up, and the one choice. Everything shown comes from
## LiarCase.view, so a guest sees what the host sees and nobody sees Ballast's number before
## Ballast says it. Sizes and colors are [PLACEHOLDER].

const GROUP: StringName = &"liar_screen"
const PAPER := Color("#fff1d3")
const MINT := Color("#d6efdc")
const BLUSH := Color("#f6dcd3")
const INK := ScopeTheme.CARD_INK
const GREEN := Color("#126056")
const RUST := Color("#943e2b")
const NAVY := Color("#2f3d6b")
## The screen stays open this far past Ballast's own reach, so a step aside doesn't shut it.
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
const SCROLL_PX: int = 120
const ROW_H: float = 34.0
const TRACK_W: float = 280.0
## Half of what a bar's track shows, in meters: room for the widest honest bar.
const TRACK_HALF_M: float = 0.19
## The same for the page while its bars are still the small ones, so they are easy to count.
const PAGE_HALF_M: float = 0.125
const READS_H: float = 86.0
const STICK_PUSH: float = 0.6
const STICK_REST: float = 0.3

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _pushed: Dictionary[int, int] = {}  # stick axis -> the way it is held: -1, 0 or 1
var _panel := PanelContainer.new()
var _header := VBoxContainer.new()
var _body := HBoxContainer.new()
var _message := PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
var _side: ScrollContainer
## What the two dials stand at, until told to the captain.
var _count: int = LiarCase.LINES / 2
var _times: float = LiarCase.TIMES_MIN


static func line(key: String) -> String:
	return LiarCase.line(key)


## "" when the local player stands on foot by Ballast (or by the board, once it is up) with
## the quest open, or why the screen stays shut.
static func reach_problem(slack: float = 0.0) -> String:
	if not LiarCase.open(GameState):
		return line("not_asked")
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not at.is_finite():
		return line("on_foot")
	if at.distance_to(LiarCase.AT) <= LiarCase.REACH_M + slack:
		return ""
	var by_board: bool = LiarCase.done(GameState) and at.distance_to(LiarCase.BOARD_AT) <= LiarCase.BOARD_REACH_M + slack
	return "" if by_board else line("too_far")


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(LiarUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.05, 0.1, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style := PlanBoardUI._panel_style()
	style.bg_color = Color("#232937")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	shade.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	_header.add_theme_constant_override(&"separation", 0)
	column.add_child(_header)
	# One line: text that wraps asks for a very tall panel before it has a width.
	_text(_header, line("ui_title"), 30, ScopeTheme.INK, false)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 18)
	column.add_child(_body)
	_side = ScrollContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(_side)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.set_meta(&"station_key", "close")
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.second_changed.connect(_changed)
	_fit()
	_refresh()


func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	_panel.size = Vector2(minf(1240, extent.x - 24), minf(960, extent.y - 24))
	_panel.position = (extent - _panel.size) * 0.5


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _process(_delta: float) -> void:
	if reach_problem(REACH_SLACK) != "":
		close()


var _shown: String = ""

func _changed() -> void:
	# Rebuilt only when what it would show is different, so a held button keeps its focus.
	if not _busy and _shown != _stamp():
		_refresh()


func _stamp() -> String:
	return str([LiarCase.of(GameState.second_state), GameClock.get_day_index()])


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	_shown = _stamp()
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = focused.get_meta(&"station_key", "") if focused != null else ""
	var index := PadPlace.button_index(_stops, focused)
	var scrolled: int = _side.scroll_vertical
	for child: Node in _side.get_children():
		if child is VBoxContainer:
			_side.remove_child(child)
			child.queue_free()
	_stops.clear()
	var view: Dictionary = LiarCase.view(GameState)
	var notes := VBoxContainer.new()
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_constant_override(&"separation", 8)
	_side.add_child(notes)
	match str(view.stage):
		"":
			_text(notes, line("ui_offer"), BODY, ScopeTheme.INK)
			_button(_card(notes), "take", line("ui_take"), _ask.bind(FarmCommands.request.bind(&"liar_take", [])))
		"page":
			_page(notes, view)
			_count_card(notes, view)
		"readings":
			_text(_card(notes, MINT), str(view.count_line), BODY, GREEN)
			_readings(notes, view)
			_page(notes, view)
		"found":
			_text(_card(notes, MINT), str(view.times_line), BODY, GREEN)
			_readings(notes, view, false)
			_button(_card(notes), "gently", line("ui_gently"), _ask.bind(FarmCommands.request.bind(&"liar_ask", [])))
		"owned":
			_said(notes, view)
			_choice(notes)
		"waiting":
			_said(notes, view)
			_text(_card(notes, MINT), line("ui_waiting"), BODY, GREEN)
		_:
			_text(_card(notes, MINT), str(view.today), BODY, GREEN)
			_page(notes, view)
			_text(_card(notes, MINT), str(view.count_line), BODY, GREEN)
			_said(notes, view)
			_text(_card(notes, BLUSH), line("ui_stays_" + str(view.choice)), SMALL, RUST)
	var target: Button = _close
	if focused != _close and not _stops.is_empty():
		target = _stops[clampi(index, 0, _stops.size() - 1)]
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			target = button
	_stops.append(_close)
	target.grab_focus()
	_side.set_deferred(&"scroll_vertical", scrolled)


func _card(parent: Control, color: Color = PAPER) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(color, ScopeTheme.ENAMEL_LIP, 2, 10, 14))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	return column


func _text(parent: Control, said: String, size: int = BODY, color: Color = INK, wraps: bool = true) -> Label:
	var label := PlanBoardUI._label(PlayerText.glue(said), color, size)
	if not wraps:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, action: Callable, stops: bool = true) -> Button:
	var button := PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 52
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta(&"station_key", key)
	parent.add_child(button)
	button.pressed.connect(action)
	if stops:
		_stops.append(button)
	else:
		button.focus_mode = Control.FOCUS_NONE  # for a mouse: the pad turns the dial with left and right
	return button


## The twenty lines in two columns: each line's words, and its bar against the stud's line.
## Nothing says which bars hold the stud until the count has been told; then they are tinted.
func _page(parent: Control, view: Dictionary) -> void:
	var card := _card(parent)
	var honest: bool = bool(view.honest)
	_text(card, line("ui_page_head"), 26, GREEN, false)
	_text(card, str(view.known_line), SMALL)
	_text(card, line("ui_legend_true" if honest else "ui_legend"), SMALL)
	var grid := GridContainer.new()
	grid.name = "Page"
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 26)
	grid.add_theme_constant_override(&"v_separation", 0)
	card.add_child(grid)
	var rows: Array = view.rows
	var tinted: bool = str(view.stage) != "page"
	var half: int = ceili(rows.size() / 2.0)
	for i: int in rows.size():
		# Down the first column, then down the second, as a page reads.
		var row: Dictionary = rows[(i / 2) + (half if i % 2 == 1 else 0)]
		var cell := HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override(&"separation", 10)
		grid.add_child(cell)
		_text(cell, str(row.text), SMALL, INK, false)
		var ink: Color = NAVY if not tinted else GREEN if bool(row.holds) else RUST
		var track := Control.new()
		track.custom_minimum_size = Vector2(TRACK_W, ROW_H)
		track.draw.connect(_draw_bar.bind(track, float(row.value) - float(view.known), float(view.give), ink, TRACK_HALF_M if honest else PAGE_HALF_M))
		cell.add_child(track)


## One line of the log: the stud's line down the middle, the reading as a dot, and its give or
## take as a bar with ends.
func _draw_bar(track: Control, off_m: float, give_m: float, ink: Color, half_m: float) -> void:
	var per_m: float = track.size.x * 0.5 / half_m
	var mid := Vector2(track.size.x * 0.5, track.size.y * 0.5)
	var at: float = mid.x + off_m * per_m
	var reach: float = give_m * per_m
	track.draw_line(Vector2(mid.x, 0), Vector2(mid.x, track.size.y), Color(RUST, 0.75), 2.0)
	track.draw_rect(Rect2(at - reach, mid.y - 6.0, 2.0 * reach, 12.0), Color(ink, 0.3))
	track.draw_line(Vector2(at - reach, mid.y), Vector2(at + reach, mid.y), ink, 3.0)
	for end: float in [at - reach, at + reach]:
		track.draw_line(Vector2(end, mid.y - 9.0), Vector2(end, mid.y + 9.0), ink, 3.0)
	track.draw_circle(Vector2(at, mid.y), 4.5, ink)


## A dial: left and right change the number, accept tells it. Fewer and More are for a mouse.
func _dial(card: Control, key: String, caption: Callable, step: Callable, tell: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	card.add_child(row)
	var less := _button(row, key + "_less", line("ui_less"), step.bind(-1), false)
	var main := _button(row, key + "_tell", caption.call(), tell)
	var more := _button(row, key + "_more", line("ui_more"), step.bind(1), false)
	for side: Button in [less, more]:
		side.size_flags_horizontal = Control.SIZE_FILL
		side.custom_minimum_size.x = 150
	main.set_meta(&"dial", step)
	main.set_meta(&"caption", caption)
	_text(card, line("ui_step_hint"), SMALL)


func _turn(button: Button, direction: int) -> void:
	if _busy or button == null or not button.has_meta(&"dial"):
		return
	(button.get_meta(&"dial") as Callable).call(direction)


func _retitle() -> void:
	for button: Button in _stops:
		if button.has_meta(&"caption"):
			button.text = (button.get_meta(&"caption") as Callable).call()


func _count_caption() -> String:
	return line("ui_count_tell") % [SP811.integer(_count), SP811.integer(LiarCase.LINES)]


func _count_step(direction: int) -> void:
	_count = clampi(_count + direction, 0, LiarCase.LINES)
	_retitle()


func _times_caption() -> String:
	return line("ui_times_tell") % SP811.number(_times, 1)


func _times_step(direction: int) -> void:
	_times = clampf(_times + direction * LiarCase.TIMES_STEP, LiarCase.TIMES_MIN, LiarCase.TIMES_MAX)
	_retitle()


func _tell_count() -> void:
	_ask(FarmCommands.request.bind(&"liar_count", [_count]))


func _tell_times() -> void:
	_ask(FarmCommands.request.bind(&"liar_factor", [_times]))


func _miss(card: Control, view: Dictionary) -> void:
	if str(view.miss) != "":
		_text(card, str(view.miss), SMALL, RUST)


func _count_card(parent: Control, view: Dictionary) -> void:
	var card := _card(parent, BLUSH)
	_text(card, line("ui_count_head"), BODY, RUST)
	_dial(card, "count", _count_caption, _count_step, _tell_count)
	_miss(card, view)


## The player's own readings of the stud: where each landed, how far they scatter, and the
## log's give or take beside them for size. With `live`, the buttons to read again and to say
## how many times too small.
func _readings(parent: Control, view: Dictionary, live: bool = true) -> void:
	var card := _card(parent)
	_text(card, line("ui_reads_head"), 26, GREEN, false)
	var track := Control.new()
	track.name = "Reads"
	track.custom_minimum_size = Vector2(400, READS_H)
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.draw.connect(_draw_reads.bind(track, view))
	card.add_child(track)
	var reads: Array = view.read_lines
	if not reads.is_empty():
		_text(card, "   ".join(reads.slice(maxi(0, reads.size() - 4))), SMALL)
	_text(card, str(view.spread_line), BODY, NAVY)
	if not live:
		return
	if bool(view.can_read):
		_button(card, "read", line("ui_read"), _ask.bind(FarmCommands.request.bind(&"liar_read", [])))
	if bool(view.can_answer):
		var ask := _card(parent, BLUSH)
		_text(ask, line("ui_times_head"), BODY, RUST)
		_dial(ask, "times", _times_caption, _times_step, _tell_times)
		_miss(ask, view)


## The stud's line, every reading as a dot, the readings' own scatter as a wide pale band and
## the log's give or take as a short dark bar under it.
func _draw_reads(track: Control, view: Dictionary) -> void:
	var per_m: float = track.size.x * 0.5 / TRACK_HALF_M
	var mid: float = track.size.x * 0.5
	var reads: Array = view.reads
	track.draw_line(Vector2(mid, 0), Vector2(mid, track.size.y), Color(RUST, 0.75), 2.0)
	if reads.size() >= 2:
		var mean: float = mid + (LiarCase.mean_m(reads) - float(view.known)) * per_m
		var wide: float = float(view.spread) * per_m
		track.draw_rect(Rect2(mean - wide, 6.0, 2.0 * wide, 40.0), Color(GREEN, 0.2))
		track.draw_rect(Rect2(mean - wide, 6.0, 2.0 * wide, 40.0), Color(GREEN, 0.8), false, 2.0)
	for value: float in reads:
		track.draw_circle(Vector2(mid + (value - float(view.known)) * per_m, 26.0), 6.0, NAVY)
	var said: float = LiarCase.STATED_M * per_m
	track.draw_line(Vector2(mid - said, 66.0), Vector2(mid + said, 66.0), NAVY, 4.0)
	for end: float in [mid - said, mid + said]:
		track.draw_line(Vector2(end, 56.0), Vector2(end, 76.0), NAVY, 4.0)


func _said(parent: Control, view: Dictionary) -> void:
	var card := _card(parent)
	for words: String in view.said:
		_text(card, words, SMALL, INK)


func _choice(parent: Control) -> void:
	var card := _card(parent, BLUSH)
	_text(card, line("ui_choice_head"), BODY, RUST)
	for pick: String in LiarCase.CHOICES:
		_button(card, "choose_" + pick, line("ui_" + pick), _ask.bind(FarmCommands.request.bind(&"liar_choose", [pick])))
	_text(card, line("ui_choice_note"), SMALL)


func _ask(request: Callable) -> void:
	if _busy or _closing:
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	_refresh()


# --- Keys and pad -----------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event is InputEventJoypadMotion and not _fresh_push(event as InputEventJoypadMotion):
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	var turn := 0
	if focused != null and focused.has_meta(&"dial") and not _busy:
		turn = int(event.is_action_pressed(&"ui_right", true)) - int(event.is_action_pressed(&"ui_left", true))
	if turn != 0:
		_turn(focused, turn)
		return
	var direction := 0
	if event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down", true) or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()  # The only button that works until the answer comes.
	elif direction != 0 and _stops.size() == 1:
		_side.scroll_vertical += direction * SCROLL_PX  # nothing to step through: only read
	elif direction != 0:
		_go_to(_stops[posmod(_stops.find(focused) + direction, _stops.size())])
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


## A stick sends a run of events on its way out and back. Only the first one past
## STICK_PUSH counts, and the stick must come back inside STICK_REST before it counts again:
## one push is one click of a dial or one step along the buttons.
func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var held: int = _pushed.get(motion.axis, 0)
	var way: int = held
	if absf(motion.axis_value) < STICK_REST:
		way = 0
	elif absf(motion.axis_value) >= STICK_PUSH:
		way = signi(int(signf(motion.axis_value)))
	_pushed[motion.axis] = way
	return way != 0 and way != held


## Moves on to a button and brings it into sight. The first one shows the top of the notes and
## Close shows the end, so nothing on the screen needs a mouse to be read.
func _go_to(button: Button) -> void:
	button.grab_focus()
	if button == _stops[0] and button != _close:
		_side.scroll_vertical = 0
	elif button == _close:
		_side.scroll_vertical = int(_side.get_v_scroll_bar().max_value)
	else:
		_side.ensure_control_visible(button)


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
