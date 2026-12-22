class_name NanaUI
extends CanvasLayer
## The ship's radio, and the hand set that goes with it (slice 460). Parked: a row of knitting
## that fills a stitch a ping, and a strip of pings whose average closes in. Chasing: the quick
## fix on a line out from where the player stands, an arrow for how far she has driven since
## and a band for the circle that deserves. Everything shown comes from NanaCase.view, so a
## guest sees what the host sees and nobody sees where she really is. Sizes and colors are
## [PLACEHOLDER].

const GROUP: StringName = &"nana_screen"
const PAPER := Color("#fff1d3")
const MINT := Color("#d6efdc")
const BLUSH := Color("#f6dcd3")
const INK := ScopeTheme.CARD_INK
const GREEN := Color("#126056")
const RUST := Color("#943e2b")
const NAVY := Color("#2f3d6b")
const WOOL := Color("#c2577a")
## The screen stays open this far past the radio's own reach, so a step aside doesn't shut it.
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
const SCROLL_PX: int = 120
const STRIP_H: float = 92.0
const KNIT_H: float = 30.0
## Half of what the strip of pings shows, in meters.
const STRIP_HALF_M: float = 24.0
## All of what the chase's line shows, in meters from the hand set.
const LINE_M: float = 150.0
const STICK_PUSH: float = 0.6
const STICK_REST: float = 0.3

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _pushed: Dictionary[int, int] = {}  # stick axis -> the way it is held: -1, 0 or 1
var _panel := PanelContainer.new()
var _header := VBoxContainer.new()
var _title: Label
var _body := HBoxContainer.new()
var _message := PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
var _side: ScrollContainer
## What the two dials stand at, until the search party is sent.
var _ahead: int = 0
var _give: int = roundi(NanaCase.fix_give(NanaCase.QUICK_PINGS))
var _dials_for: int = -1
var _holds: Label
var _chart: Control


static func line(key: String) -> String:
	return NanaCase.line(key)


## Whether the local player stands where the next thing is done, give or take `slack`.
static func at_work(slack: float = 0.0) -> bool:
	var state: Dictionary = NanaCase.of(GameState.second_state)
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	var where: Vector2 = NanaCase.here(state)
	if not at.is_finite() or NanaCase.step(state) in ["look", "cave", "done"]:
		return false
	return at.distance_to(where) <= (NanaCase.REACH_M if where == NanaCase.RADIO_AT else NanaCase.SPOT_REACH_M) + slack


## "" when the local player stands on foot by the radio, or by a place Nana has left, with the
## quest open, or why the screen stays shut.
static func reach_problem(slack: float = 0.0) -> String:
	if not NanaCase.open(GameState):
		return line("not_asked")
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not at.is_finite():
		return line("on_foot")
	if at.distance_to(NanaCase.RADIO_AT) <= NanaCase.REACH_M + slack:
		return ""
	# The hand set stays up at any place she has left, so what it says last can be read there.
	var state: Dictionary = NanaCase.of(GameState.second_state)
	for index: int in (state.spots as Array).size():
		if at.distance_to(NanaCase.spot(state, index)) <= NanaCase.SPOT_REACH_M + slack:
			return ""
	return line("too_far")


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(NanaUI.new())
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
	_title = _text(_header, line("ui_title"), 30, ScopeTheme.INK, false)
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
	elif _stood != _where():
		_changed()  # carried from the radio to a place she left, or back


## Where the local player is using it: 1 at the place the next thing is done, 2 out by the
## hand set, 3 both.
func _where() -> int:
	var far: bool = ClaimCase.foot_of(GameState, GameState.local_player_id).distance_to(NanaCase.RADIO_AT) > NanaCase.REACH_M + REACH_SLACK
	return int(at_work(REACH_SLACK)) + 2 * int(far)


var _shown: String = ""
var _stood: int = 0

func _changed() -> void:
	# Rebuilt only when what it would show is different, so a held button keeps its focus.
	if not _busy and _shown != _stamp():
		_refresh()


func _stamp() -> String:
	return str([NanaCase.of(GameState.second_state), GameClock.get_day_index(), _where()])


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	_shown = _stamp()
	_stood = _where()
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = focused.get_meta(&"station_key", "") if focused != null else ""
	var index := _stops.find(focused)
	var scrolled: int = _side.scroll_vertical
	for child: Node in _side.get_children():
		if child is VBoxContainer:
			_side.remove_child(child)
			child.queue_free()
	_stops.clear()
	_holds = null
	_chart = null
	var view: Dictionary = NanaCase.view(GameState)
	_title.text = line("ui_set_title" if _stood >= 2 else "ui_title")
	var notes := VBoxContainer.new()
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_constant_override(&"separation", 8)
	_side.add_child(notes)
	var now: String = str(view.step)
	if now in ["listen", "aim"] and not at_work(REACH_SLACK):
		now = "away"
	match now:
		"call":
			var card := _card(notes)
			_text(card, line("ui_call_head"), 26, GREEN, false)
			_text(card, line("ui_call_text"), BODY)
			_button(card, "call", line("ui_call"), _ask.bind(FarmCommands.request.bind(&"nana_call", [])))
		"choose":
			var card := _card(notes, BLUSH)
			_text(card, line("ui_choose_head"), 26, RUST, false)
			_text(card, line("ui_choose_text"), BODY)
			for road: String in NanaCase.ROADS:
				_button(card, "choose_" + road, line("ui_" + road), _ask.bind(FarmCommands.request.bind(&"nana_choose", [road])))
				_text(card, line("ui_%s_note" % road), SMALL)
		"listen" when str(view.road) == "park":
			_park(notes, view)
		"listen":
			var card := _card(notes)
			_text(card, str(view.head), 26, GREEN, false)
			for said: String in view.lines:
				_text(card, said, BODY)
			_button(card, "quick", line("ui_quick"), _ask.bind(FarmCommands.request.bind(&"nana_listen", [])))
		"aim":
			_aim(notes, view)
		"away":
			var card := _card(notes, MINT)
			_text(card, str(view.head), 26, GREEN, false)
			_text(card, line("ui_go_set") % str(NanaCase.next_spot(GameState.second_state).get("name", "")), BODY, GREEN)
		"done":
			var card := _card(notes, MINT)
			_text(card, line("ui_done_head"), 26, GREEN, false)
			_text(card, str(view.today), BODY, GREEN)
			_text(_card(notes, BLUSH), line("ui_done_" + str(view.road)), SMALL, RUST)
		_:
			var card := _card(notes, MINT)
			_text(card, str(view.head), 26, GREEN, false)
			for said: String in view.lines:
				_text(card, said, BODY, GREEN)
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


func _miss(card: Control, view: Dictionary) -> void:
	if str(view.miss) != "":
		_text(card, str(view.miss), SMALL, RUST)


# --- Parked: one long fix ------------------------------------------------------------

func _park(parent: Control, view: Dictionary) -> void:
	var card := _card(parent)
	_text(card, str(view.head), 26, GREEN, false)
	var lines: Array = view.lines
	_text(card, str(lines[0]), SMALL)
	var knit := Control.new()
	knit.name = "Knit"
	knit.custom_minimum_size = Vector2(400, KNIT_H)
	knit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	knit.draw.connect(_draw_knit.bind(knit, view))
	card.add_child(knit)
	for said: Variant in lines.slice(1):
		_text(card, str(said), BODY, RUST if bool(view.is_gone) else NAVY)
	var strip := Control.new()
	strip.name = "Pings"
	strip.custom_minimum_size = Vector2(400, STRIP_H)
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.draw.connect(_draw_strip.bind(strip, view))
	card.add_child(strip)
	_text(card, line("ui_axis"), SMALL)
	var act := _card(parent, BLUSH)
	_button(act, "listen", line("ui_listen_again" if bool(view.is_gone) else "ui_listen"), _ask.bind(FarmCommands.request.bind(&"nana_listen", [])))
	if bool(view.can_fix):
		_button(act, "fix", line("ui_fix"), _ask.bind(FarmCommands.request.bind(&"nana_fix", [])))
	_miss(act, view)


## Her row: a square a stitch. Filled ones have been heard, and the row's end is marked once
## anybody knows where it is.
func _draw_knit(knit: Control, view: Dictionary) -> void:
	var most: int = NanaCase.ROW_MAX + NanaCase.STITCH_PINGS
	var cell: float = minf(18.0, knit.size.x / float(most))
	var heard: int = (view.reads as Array).size()
	var left: int = int(view.left)
	for index: int in most:
		var box := Rect2(index * cell + 1.0, (knit.size.y - cell) * 0.5 + 1.0, cell - 3.0, cell - 3.0)
		var late: bool = left > 0 and index >= left
		if index < heard:
			knit.draw_rect(box, RUST if late else WOOL)
		elif not late:
			knit.draw_rect(box, Color(WOOL, 0.35), false, 1.5)
	if left > 0:
		knit.draw_line(Vector2(left * cell - 0.5, 0.0), Vector2(left * cell - 0.5, knit.size.y), RUST, 3.0)


## Every ping as a dot on a line of meters, the average as a mark and what it is good to as
## a bar with ends: the bar closes in as the dots pile up.
func _draw_strip(strip: Control, view: Dictionary) -> void:
	var reads: Array = view.reads
	var mid: float = strip.size.x * 0.5
	var per_m: float = mid / STRIP_HALF_M
	strip.draw_line(Vector2(0.0, 58.0), Vector2(strip.size.x, 58.0), Color(INK, 0.5), 2.0)
	for tick: int in range(-2, 3):
		strip.draw_line(Vector2(mid + tick * 10.0 * per_m, 52.0), Vector2(mid + tick * 10.0 * per_m, 64.0), Color(INK, 0.5), 2.0)
	if reads.is_empty():
		return
	var mean: float = float(view.mean)
	var still: int = int(view.still)
	for index: int in reads.size():
		var at: float = clampf(mid + (float(reads[index]) - mean) * per_m, 6.0, strip.size.x - 6.0)
		# Stacked a little, so two pings alike are two dots.
		strip.draw_circle(Vector2(at, 44.0 - (index % 4) * 9.0), 5.0, NAVY if index < still else RUST)
	var wide: float = float(view.give) * per_m
	strip.draw_rect(Rect2(mid - wide, 70.0, 2.0 * wide, 14.0), Color(GREEN, 0.25))
	strip.draw_line(Vector2(mid - wide, 77.0), Vector2(mid + wide, 77.0), GREEN, 3.0)
	for end: float in [mid - wide, mid + wide]:
		strip.draw_line(Vector2(end, 67.0), Vector2(end, 87.0), GREEN, 3.0)
	strip.draw_line(Vector2(mid, 4.0), Vector2(mid, 87.0), GREEN, 2.0)


# --- Chasing: quick fixes, aimed ahead -------------------------------------------------

func _aim(parent: Control, view: Dictionary) -> void:
	if _dials_for != int(view.fixes):
		_dials_for = int(view.fixes)
		_ahead = 0
		_give = roundi(NanaCase.fix_give(NanaCase.QUICK_PINGS))
	var card := _card(parent)
	_text(card, str(view.head), 26, GREEN, false)
	for said: String in view.lines:
		_text(card, said, BODY, NAVY)
	_chart = Control.new()
	_chart.name = "Aim"
	_chart.custom_minimum_size = Vector2(400, STRIP_H)
	_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chart.draw.connect(_draw_aim.bind(_chart, view))
	card.add_child(_chart)
	_text(card, line("ui_axis_set"), SMALL)
	var act := _card(parent, BLUSH)
	_dial(act, "ahead", _ahead_caption, _ahead_step)
	_dial(act, "give", _give_caption, _give_step)
	_text(act, line("ui_step_hint"), SMALL)
	_holds = _text(act, _holds_line(int(view.gone)), SMALL, NAVY)
	_holds.set_meta(&"gone", int(view.gone))
	_button(act, "aim", line("ui_aim"), _send_aim)
	_miss(act, view)


## The line out from the hand set: the quick fix and what it is good to, the arrow on to where
## the dial aims, and the dial's circle round that.
func _draw_aim(chart: Control, view: Dictionary) -> void:
	var per_m: float = (chart.size.x - 12.0) / LINE_M
	var fix: float = 6.0 + float(view.mean) * per_m
	var aim: float = fix + _ahead * per_m
	chart.draw_line(Vector2(6.0, 58.0), Vector2(chart.size.x - 6.0, 58.0), Color(INK, 0.5), 2.0)
	for tick: int in int(LINE_M / 10.0) + 1:
		var tall: float = 8.0 if tick % 5 == 0 else 4.0
		chart.draw_line(Vector2(6.0 + tick * 10.0 * per_m, 58.0 - tall), Vector2(6.0 + tick * 10.0 * per_m, 58.0 + tall), Color(INK, 0.5), 2.0)
	chart.draw_rect(Rect2(0.0, 48.0, 12.0, 20.0), INK)
	# The circle, edge on.
	var wide: float = _give * per_m
	chart.draw_rect(Rect2(aim - wide, 8.0, 2.0 * wide, 36.0), Color(GREEN, 0.22))
	chart.draw_rect(Rect2(aim - wide, 8.0, 2.0 * wide, 36.0), GREEN, false, 2.0)
	# The fix and its own give or take.
	var fix_wide: float = float(view.give) * per_m
	chart.draw_line(Vector2(fix - fix_wide, 76.0), Vector2(fix + fix_wide, 76.0), NAVY, 3.0)
	for end: float in [fix - fix_wide, fix + fix_wide]:
		chart.draw_line(Vector2(end, 68.0), Vector2(end, 84.0), NAVY, 3.0)
	chart.draw_circle(Vector2(fix, 58.0), 6.0, NAVY)
	if _ahead > 0:
		chart.draw_line(Vector2(fix, 26.0), Vector2(aim, 26.0), RUST, 3.0)
		chart.draw_colored_polygon(PackedVector2Array([Vector2(aim, 26.0), Vector2(aim - 10.0, 19.0), Vector2(aim - 10.0, 33.0)]), RUST)
	chart.draw_line(Vector2(aim, 8.0), Vector2(aim, 58.0), GREEN, 2.0)


## A dial: left and right change the number, accept goes on to the next thing. Fewer and
## More are for a mouse.
func _dial(card: Control, key: String, caption: Callable, step: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	card.add_child(row)
	var less := _button(row, key + "_less", line("ui_less"), step.bind(-1), false)
	var main := _button(row, key, caption.call(), _onward)
	var more := _button(row, key + "_more", line("ui_more"), step.bind(1), false)
	for side: Button in [less, more]:
		side.size_flags_horizontal = Control.SIZE_FILL
		side.custom_minimum_size.x = 150
	main.set_meta(&"dial", step)
	main.set_meta(&"caption", caption)


func _onward() -> void:
	var focused := get_viewport().gui_get_focus_owner() as Button
	if focused in _stops:
		_go_to(_stops[posmod(_stops.find(focused) + 1, _stops.size())])


func _turn(button: Button, direction: int) -> void:
	if _busy or button == null or not button.has_meta(&"dial"):
		return
	(button.get_meta(&"dial") as Callable).call(direction)


func _retitle() -> void:
	for button: Button in _stops:
		if button.has_meta(&"caption"):
			button.text = (button.get_meta(&"caption") as Callable).call()
	if is_instance_valid(_holds):
		_holds.text = PlayerText.glue(_holds_line(int(_holds.get_meta(&"gone", 0))))
	if is_instance_valid(_chart):
		_chart.queue_redraw()


func _holds_line(gone_s: int) -> String:
	return line("ui_holds") % SP811.integer(roundi(100.0 * NanaCase.holds(float(_give), gone_s)))


func _ahead_caption() -> String:
	return line("ui_ahead") % SP811.integer(_ahead)


func _ahead_step(direction: int) -> void:
	_ahead = clampi(_ahead + direction * NanaCase.AHEAD_STEP_M, 0, NanaCase.AHEAD_MAX_M)
	_retitle()


func _give_caption() -> String:
	return line("ui_give") % SP811.integer(_give)


func _give_step(direction: int) -> void:
	_give = clampi(_give + direction, NanaCase.GIVE_MIN_M, NanaCase.GIVE_MAX_M)
	_retitle()


func _send_aim() -> void:
	_ask(FarmCommands.request.bind(&"nana_aim", [_ahead, _give]))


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
