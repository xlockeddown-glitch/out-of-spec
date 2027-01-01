class_name ClaimUI
extends CanvasLayer
## Roz's claim board (slice 381): the hook scale page and the map page. Everything
## shown comes from ClaimCase.board_view, so a guest sees what the host sees and
## nobody sees the seam before a good stake. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"claim_screen"
const VIEWS: Array[String] = ["hook", "board"]
const PAPER := Color("#fff1d3")
const MINT := Color("#d6efdc")
const INK := ScopeTheme.CARD_INK
const GREEN := Color("#126056")
const RUST := Color("#943e2b")
## The screen stays open this far past the board's own reach, so a step aside doesn't shut it.
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22

var _view: String
var _blocked_before: bool
var _focus_before: Control
var _closing := false
const SCROLL_PX: int = 60

var _busy := false
var _panel := PanelContainer.new()
var _header := HBoxContainer.new()
var _body := HBoxContainer.new()
var _message := PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
## Which reading the dial shows: "", "empty" or "tin".
var _dial_on := ""
var _dial: Dial
var _map: ClaimMap
var _side: ScrollContainer


static func line(key: String) -> String:
	return ClaimCase.line(key)


## "" when the local player stands on foot by the board, or why not.
static func reach_problem(slack: float = 0.0) -> String:
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not at.is_finite():
		return line("on_foot")
	if at.distance_to(ClaimCase.BOARD_AT) > ClaimCase.BOARD_M + slack:
		return line("too_far")
	return ""


static func open_for(from: Node, view: String) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree() or view not in VIEWS:
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var screen := ClaimUI.new()
	screen._view = view
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(screen)
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style := PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	shade.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	column.add_child(_header)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 18)
	column.add_child(_body)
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
	GameState.claim_changed.connect(_changed)
	var readings: Dictionary = GameState.claim_state.readings
	_dial_on = "tin" if readings.has("tin") else ("empty" if readings.has("empty") else "")
	_fit()
	_refresh()


func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	_panel.size = Vector2(minf(1640, extent.x - 24), minf(940, extent.y - 24))
	_panel.position = (extent - _panel.size) * 0.5
	if is_instance_valid(_map):
		_map.custom_minimum_size = Vector2.ONE * _map_side()
	if is_instance_valid(_dial):
		_dial.custom_minimum_size = Vector2.ONE * _dial_side()


## The map is square and as tall as the body leaves room for.
func _map_side() -> float:
	return clampf(_panel.size.y - 190.0, 300.0, 720.0)


func _dial_side() -> float:
	return clampf(_panel.size.y - 300.0, 260.0, 520.0)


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


func _changed() -> void:
	if not _busy:
		_refresh()


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = focused.get_meta(&"station_key", "") if focused != null else ""
	var index := PadPlace.button_index(_stops, focused)
	_clear(_header)
	_clear(_body)
	_stops.clear()
	_dial = null
	_map = null
	_side = null
	var view: Dictionary = ClaimCase.board_view(GameState)
	var title := _text(_header, line("ui_hook_title" if _view == "hook" else "ui_board_title"), 30, ScopeTheme.INK)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	if _view == "hook":
		_hook_page(view)
	else:
		_board_page(view)
	var target: Button = _close
	if focused != _close and not _stops.is_empty():
		target = _stops[clampi(index, 0, _stops.size() - 1)]
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			target = button
	_stops.append(_close)
	target.grab_focus()


func _card(parent: Control, color: Color = PAPER) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(color, ScopeTheme.ENAMEL_LIP, 2, 10, 14))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	return column


func _text(parent: Control, said: String, size: int = BODY, color: Color = INK) -> Label:
	var label := PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, action: Callable, locked: bool = false) -> Button:
	var button := PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 56
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	button.set_meta(&"station_key", key)
	parent.add_child(button)
	button.disabled = locked
	if not locked:
		_stops.append(button)
		button.pressed.connect(action)
	return button


func _ask(request: Callable, reply: String = "") -> void:
	if _busy or _closing:
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var problem: String = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = problem if problem != "" else reply
	_refresh()


# --- The hook scale -----------------------------------------------------------

func _hook_page(view: Dictionary) -> void:
	var readings: Dictionary = view.readings
	var left := VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 10)
	_body.add_child(left)
	_dial = Dial.new()
	_dial.custom_minimum_size = Vector2.ONE * _dial_side()
	_dial.reading = float(readings.get(_dial_on, 0.0))
	_dial.shown = readings.has(_dial_on)
	left.add_child(_dial)
	var readout := _text(left, _reading_text(readings), 36, ScopeTheme.TEAL)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	readout.add_theme_stylebox_override(&"normal", ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.GLASS_LINE, 2, 8, 8))
	var right := _card(_body)
	(right.get_parent() as Control).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_text(right, line("ui_hook_intro"))
	var scooped: bool = bool(GameState.claim_state.scooped)
	if not scooped:
		_text(right, line("need_scooped"), BODY, RUST)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	right.add_child(row)
	_button(row, "empty", line("ui_read_empty"), _read.bind("empty"), not scooped)
	_button(row, "tin", line("ui_hang_tin"), _read.bind("tin"), not scooped)
	for which: String in ClaimCase.HOOKS:
		if readings.has(which):
			_text(right, line("ui_reading_" + which) % SP811.number(float(readings[which]), 2), BODY, GREEN)
	if bool(view.weighed):
		var done := _card(right, MINT)
		_text(done, line("ui_weighed") % SP811.number(float(readings.tin) - float(readings.empty), 2), BODY, GREEN)
		return
	var options: Array[Dictionary] = view.weigh
	if options.is_empty():
		return
	_text(right, line("weigh_question"), 28, INK)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override(&"separation", 12)
	right.add_child(answers)
	for i: int in options.size():
		var kg: String = SP811.number(float(options[i].kg), 2) + " kg"
		_button(answers, "answer_%d" % i, kg, _weigh.bind(i))


func _reading_text(readings: Dictionary) -> String:
	if not readings.has(_dial_on):
		return line("ui_no_reading")
	return line("ui_reading_" + _dial_on) % SP811.number(float(readings[_dial_on]), 2)


func _read(which: String) -> void:
	_dial_on = which
	_ask(FarmCommands.request.bind(&"claim_hook", [which]))


func _weigh(index: int) -> void:
	_ask(FarmCommands.request.bind(&"claim_weigh", [index]), line("ui_weigh_right"))


# --- The claim board ------------------------------------------------------------

func _board_page(view: Dictionary) -> void:
	_map = ClaimMap.new()
	_map.view = view
	_map.custom_minimum_size = Vector2.ONE * _map_side()
	_map.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_body.add_child(_map)
	_side = ScrollContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(_side)
	var notes := VBoxContainer.new()
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_constant_override(&"separation", 12)
	_side.add_child(notes)
	if not bool(view.weighed):
		_text(_card(notes), line("ui_not_yet"))
	else:
		_lines_card(notes, view)
		var stake: Dictionary = view.stake
		if not stake.is_empty():
			var card := _card(notes, MINT if bool(stake.good) else PAPER)
			_text(card, line("ui_stake_heading"), 26, GREEN)
			_text(card, str(view.roz), BODY, GREEN if bool(stake.good) else RUST)
			_text(card, line("ui_tries") % str(view.tries), SMALL)
	var next := _card(notes, MINT)
	_text(next, line("ui_next_heading"), 26, GREEN)
	_text(next, next_step(view))


func _lines_card(parent: Control, view: Dictionary) -> void:
	var card := _card(parent)
	_text(card, line("ui_lines_heading"), 26, GREEN)
	var lines: Array = view.lines
	if lines.is_empty():
		_text(card, line("ui_no_lines"))
	var trues: Array = view.true_bearings
	var said: Array = view.encoder
	for i: int in lines.size():
		var bearing: String = SP811.number(float(lines[i].bearing), 1)
		var text: String = line("ui_line") % [str(i + 1), bearing]
		if i < trues.size() and i < said.size():
			var told: String = str(said[i])
			text = line("ui_line_true") % [str(i + 1), bearing, SP811.number(float(trues[i]), 1),
				told.substr(0, 1).to_upper() + told.substr(1)]
		_text(card, text, BODY, ClaimMap.LINE_COLORS[i % ClaimMap.LINE_COLORS.size()])
	if bool(view.crosses):
		_text(card, line("ui_angle") % SP811.number(float(view.angle), 0), SMALL)
	elif view.has("problem"):
		_text(card, str(view.problem), SMALL, RUST)


## What to do next, from the shared view alone.
static func next_step(view: Dictionary) -> String:
	if not bool(view.weighed):
		return line("ui_next_weigh")
	var stake: Dictionary = view.stake
	if not stake.is_empty():
		if bool(stake.good):
			return line("ui_next_done")
		return line("ui_fix_" + str(stake.cause)) + " " + line("ui_next_pull") % Controls.prompt(&"interact")
	var lines: Array = view.lines
	if lines.is_empty():
		return line("ui_next_lines") % Controls.prompt(&"survey")
	if lines.size() == 1:
		return line("ui_next_one") % Controls.prompt(&"survey")
	if not bool(view.crosses):
		return str(view.get("problem", line("no_cross")))
	return line("ui_next_plant") % Controls.prompt(&"interact")


# --- Keys and pad -----------------------------------------------------------------

var _stick_push := Controls.Stick.new()


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _stick_push.repeat(event):
		return
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	var direction := 0
	if event.is_action_pressed(&"ui_up", _side != null) or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down", _side != null) or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _side != null and (event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_down", true)):
		_side.scroll_vertical += direction * SCROLL_PX  # The board page: its notes can be taller than the screen.
	elif direction != 0 and _busy:
		_close.grab_focus()  # The only button that works until the answer comes.
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


# --- Drawings ---------------------------------------------------------------------

## The hook scale's big dial: -1 to 4 kg over three quarters of a turn.
class Dial extends Control:
	const LOW: float = -1.0
	const HIGH: float = 4.0
	const SWEEP: float = 270.0
	var reading: float = 0.0
	var shown: bool = false

	func _angle(kg: float) -> float:
		# 0 kg-ish at the lower left, climbing clockwise; screen angles run clockwise.
		var t: float = clampf((kg - LOW) / (HIGH - LOW), 0.0, 1.0)
		return deg_to_rad(135.0 + SWEEP * t)

	func _draw() -> void:
		var middle: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.5 - 6.0
		var font: Font = get_theme_default_font()
		draw_circle(middle, radius + 4.0, ScopeTheme.GOLD)
		draw_circle(middle, radius, ClaimUI.PAPER)
		var steps: int = roundi((HIGH - LOW) / 0.1)
		for i: int in steps + 1:
			var kg: float = LOW + i * 0.1
			var way: Vector2 = Vector2.from_angle(_angle(kg))
			var whole: bool = absf(kg - roundf(kg)) < 0.01
			var half: bool = absf(kg * 2.0 - roundf(kg * 2.0)) < 0.01
			var inner: float = radius * (0.80 if whole else (0.86 if half else 0.91))
			draw_line(middle + way * inner, middle + way * (radius - 4.0), ClaimUI.INK, 3.0 if whole else 1.5, true)
			if whole:
				var size_px: int = maxi(18, int(radius * 0.13))
				var label: String = SP811.number(roundf(kg), 0)
				var at: Vector2 = middle + way * radius * 0.66
				var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
				draw_string(font, at + Vector2(-width * 0.5, size_px * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, ClaimUI.INK)
		var unit: String = ClaimCase.line("ui_dial_kg")
		var unit_px: int = maxi(18, int(radius * 0.12))
		var unit_w: float = font.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, unit_px).x
		draw_string(font, middle + Vector2(-unit_w * 0.5, radius * 0.42), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, unit_px, ClaimUI.GREEN)
		if shown:
			var tip: Vector2 = middle + Vector2.from_angle(_angle(reading)) * radius * 0.86
			draw_line(middle, tip, ClaimUI.RUST, 5.0, true)
		draw_circle(middle, radius * 0.07, ScopeTheme.TERRA_DARK)


## The claim drawn from above, north up: the survey ring, the props, both lines with
## their bearings, the crossing, the stake and a scale bar. The seam and the true
## bearings only come in the view after a good stake.
class ClaimMap extends Control:
	const HALF_M: float = 36.0
	const REACH_M: float = 80.0
	const LINE_COLORS: Array[Color] = [Color("#1f5f9e"), Color("#7a3a96")]
	const FIELD := Color("#c9a37a")
	const ORANGE := Color("#e8891c")
	var view: Dictionary = {}

	func _ready() -> void:
		clip_contents = true

	func _scale() -> float:
		return size.x / (HALF_M * 2.0)

	func to_px(at: Vector2) -> Vector2:
		return (at - ClaimCase.CENTER + Vector2(HALF_M, HALF_M)) * _scale()

	func _pair(pair: Variant) -> Vector2:
		return Vector2(float(pair[0]), float(pair[1]))

	func _font_px() -> int:
		return PhoneZoom.drawn(self, maxi(18, int(size.x / 30.0)))

	func _label(at: Vector2, text: String, color: Color, px: int = -1, centred: bool = false) -> void:
		var font: Font = get_theme_default_font()
		var size_px: int = px if px > 0 else _font_px()
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		var start: Vector2 = at - Vector2(width * 0.5, 0.0) if centred else at
		start.x = clampf(start.x, 4.0, size.x - width - 4.0)
		draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, ClaimUI.PAPER)
		draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

	func _draw() -> void:
		var s: float = _scale()
		draw_rect(Rect2(Vector2.ZERO, size), ClaimUI.PAPER)
		for m: int in range(-30, 31, 10):
			var x: float = (m + HALF_M) * s
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0.85, 0.78, 0.62), 1.0)
			draw_line(Vector2(0, x), Vector2(size.x, x), Color(0.85, 0.78, 0.62), 1.0)
		var middle: Vector2 = to_px(ClaimCase.CENTER)
		draw_circle(middle, ClaimCase.FIELD_M * s, Color(FIELD, 0.18))
		draw_arc(middle, ClaimCase.FIELD_M * s, 0.0, TAU, 96, FIELD, 3.0, true)
		_label(middle + Vector2(0, -ClaimCase.FIELD_M * s + _font_px() + 4), ClaimCase.line("map_ring"), Color("#8a6a45"), -1, true)
		_props(s)
		var lines: Array = view.get("lines", [])
		for i: int in lines.size():
			_line(i, lines[i], s)
		var seam_list: Array = view.get("seam", [])
		if not seam_list.is_empty():
			_truth(lines, _pair(seam_list), s)
		var cross: Array = view.get("crossing", [])
		if not cross.is_empty():
			var at: Vector2 = to_px(_pair(cross))
			draw_arc(at, ClaimCase.PLANT_M * s, 0.0, TAU, 48, ClaimUI.GREEN, 3.0, true)
			draw_circle(at, 3.0, ClaimUI.GREEN)
		var stake: Dictionary = view.get("stake", {})
		if not stake.is_empty():
			_stake(to_px(_pair(stake.at)), bool(stake.good))
		if not seam_list.is_empty():
			_seam(to_px(_pair(seam_list)))
		_north()
		_scale_bar(s)
		draw_rect(Rect2(Vector2.ZERO, size), ScopeTheme.ENAMEL_LIP, false, 3.0)

	func _props(s: float) -> void:
		var small: int = PhoneZoom.drawn(self, maxi(16, _font_px() - 4))
		draw_circle(to_px(ClaimCase.PUDDLE_AT), ClaimCase.PUDDLE_W * 0.5 * s, Color(ORANGE, 0.75))
		var rover: Vector2 = to_px(ClaimCase.ROVER_AT)
		draw_rect(Rect2(rover - Vector2(1.2, 0.8) * s, Vector2(2.4, 1.6) * s), Color("#5b6470"))
		_label(rover + Vector2(-1.4 * s, 2.6 * s), ClaimCase.line("map_rover"), ClaimUI.INK, small, true)
		var board: Vector2 = to_px(ClaimCase.BOARD_AT)
		draw_rect(Rect2(board - Vector2(0.9, 0.4) * s, Vector2(1.8, 0.8) * s), Color("#7a4f2a"))
		_label(board + Vector2(0.0, -0.8 * s), ClaimCase.line("map_board"), ClaimUI.INK, small, true)
		var roz: Vector2 = to_px(ClaimCase.ROZ_AT)
		draw_circle(roz, 0.7 * s, ClaimUI.RUST)
		_label(roz + Vector2(-0.6 * s, -1.2 * s), ClaimCase.line("map_roz"), ClaimUI.RUST, small, true)
		var flag: Vector2 = to_px(ClaimCase.FLAG_AT)
		draw_colored_polygon(PackedVector2Array([flag, flag + Vector2(0, -2.2) * s, flag + Vector2(1.6, -1.6) * s]), ORANGE)
		draw_line(flag, flag + Vector2(0, -2.2) * s, ClaimUI.INK, 2.0)
		_label(flag + Vector2(1.0 * s, 1.6 * s), ClaimCase.line("map_flag"), ClaimUI.INK, small)
		var mark: Vector2 = to_px(ClaimCase.MARK_AT)
		draw_rect(Rect2(mark - Vector2.ONE * 0.8 * s, Vector2.ONE * 1.6 * s), Color("#f2d64b"))
		draw_rect(Rect2(mark - Vector2.ONE * 0.8 * s, Vector2.ONE * 1.6 * s), ClaimUI.INK, false, 2.0)
		_label(mark + Vector2(1.2 * s, 0.4 * s), ClaimCase.line("map_mark"), ClaimUI.INK, small)
		var post: Vector2 = to_px(ClaimCase.POST_AT)
		draw_dashed_line(mark, post, Color(ClaimUI.INK, 0.35), 1.5, 6.0)
		draw_circle(post, 0.7 * s, ClaimUI.INK)
		_label(post + Vector2(1.0 * s, 0.4 * s), ClaimCase.line("map_post"), ClaimUI.INK, small)

	func _line(i: int, row: Dictionary, s: float) -> void:
		var color: Color = LINE_COLORS[i % LINE_COLORS.size()]
		var from: Vector2 = _pair(row.from)
		var way: Vector2 = OrePocket.way(float(row.bearing))
		draw_line(to_px(from), to_px(from + way * REACH_M), color, 3.0, true)
		draw_circle(to_px(from), 0.9 * s, color)
		draw_circle(to_px(from), 0.45 * s, ClaimUI.PAPER)
		# The bearing sits beside the spot, on the side away from the line.
		var text: String = SP811.number(float(row.bearing), 1) + "°"
		var away: Vector2 = -way * 2.5 * s + Vector2(0, _font_px() * 0.35)
		_label(to_px(from) + away, text, color, -1, true)

	func _truth(lines: Array, seam: Vector2, s: float) -> void:
		for i: int in lines.size():
			var color: Color = LINE_COLORS[i % LINE_COLORS.size()]
			draw_dashed_line(to_px(_pair(lines[i].from)), to_px(seam), Color(color, 0.8), 2.5, 0.8 * s)

	func _stake(at: Vector2, good: bool) -> void:
		var color: Color = ClaimUI.GREEN if good else ClaimUI.RUST
		var arm: float = 9.0
		draw_line(at + Vector2(-arm, -arm), at + Vector2(arm, arm), color, 4.0, true)
		draw_line(at + Vector2(-arm, arm), at + Vector2(arm, -arm), color, 4.0, true)
		_label(at + Vector2(arm + 4.0, -arm), ClaimCase.line("map_stake"), color)

	func _seam(at: Vector2) -> void:
		var points := PackedVector2Array()
		for k: int in 10:
			var r: float = 13.0 if k % 2 == 0 else 6.0
			points.append(at + Vector2.from_angle(-PI * 0.5 + k * PI / 5.0) * r)
		draw_colored_polygon(points, ScopeTheme.GOLD)
		points.append(points[0])
		draw_polyline(points, ClaimUI.INK, 2.0, true)
		_label(at + Vector2(16.0, _font_px() + 8.0), ClaimCase.line("map_seam"), Color("#7a5a10"))

	func _north() -> void:
		var px: int = _font_px()
		var top := Vector2(size.x - 34.0, 14.0)
		draw_colored_polygon(PackedVector2Array([top, top + Vector2(-10, 26), top + Vector2(10, 26)]), ClaimUI.INK)
		_label(top + Vector2(0, 30.0 + px), ClaimCase.line("map_north"), ClaimUI.INK, px, true)

	func _scale_bar(s: float) -> void:
		var left := Vector2(16.0, size.y - 18.0)
		var length: float = 10.0 * s
		draw_rect(Rect2(left - Vector2(0, 5), Vector2(length, 10)), ClaimUI.INK)
		draw_rect(Rect2(left - Vector2(0, 5) + Vector2(length * 0.5, 0), Vector2(length * 0.5, 10)), ClaimUI.PAPER)
		draw_rect(Rect2(left - Vector2(0, 5), Vector2(length, 10)), ClaimUI.INK, false, 2.0)
		_label(left + Vector2(length + 8.0, 7.0), ClaimCase.line("map_scale") % SP811.number(10.0, 0), ClaimUI.INK)
