class_name SurveyUI
extends CanvasLayer
## Orin's survey board (slice 406): the map with its crosses and arrows, what was measured,
## the question, and the page out of the tin. Everything shown comes from SurveyCase.view, so
## a guest sees what the host sees, and nobody sees where a pin really is. Sizes and colors
## are [PLACEHOLDER].

const GROUP: StringName = &"survey_screen"
const PAPER := Color("#fff1d3")
const MINT := Color("#d6efdc")
const INK := ScopeTheme.CARD_INK
const GREEN := Color("#126056")
const RUST := Color("#943e2b")
## The screen stays open this far past the board's own reach, so a step aside doesn't shut it.
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
const SCROLL_PX: int = 120

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _panel := PanelContainer.new()
var _header := VBoxContainer.new()
var _body := HBoxContainer.new()
var _message := PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
var _map: SurveyMap
var _side: ScrollContainer


static func line(key: String) -> String:
	return SurveyCase.line(key)


## "" when the local player stands on foot by a tripod, the fifth cross or the open tin, or
## why the board stays shut.
static func reach_problem(slack: float = 0.0) -> String:
	if not SurveyCase.open(GameState):
		return line("not_asked")
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not at.is_finite():
		return line("on_foot")
	return "" if SurveyCase.board_near(GameState.survey_state, at, slack) else line("too_far")


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(SurveyUI.new())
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
	_header.add_theme_constant_override(&"separation", 0)
	column.add_child(_header)
	# One line each: text that wraps asks for a very tall panel before it has a width.
	_text(_header, line("title"), 30, ScopeTheme.INK, false)
	_text(_header, line("subtitle"), SMALL, ScopeTheme.INK, false)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 18)
	column.add_child(_body)
	_map = SurveyMap.new()
	_map.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_body.add_child(_map)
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
	GameState.survey_changed.connect(_changed)
	GameState.recal_changed.connect(_map.queue_redraw)
	GameState.drift_exposure_changed.connect(_map.queue_redraw)
	GameState.oirm_changed.connect(_map.queue_redraw)
	GameState.calibration_recorded.connect(_map.queue_redraw.unbind(1))
	_fit()
	_refresh()


func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	_panel.size = Vector2(minf(1640, extent.x - 24), minf(940, extent.y - 24))
	_panel.position = (extent - _panel.size) * 0.5
	_map.custom_minimum_size = Vector2.ONE * _map_side()


## The map is square and as tall as the body leaves room for.
func _map_side() -> float:
	return clampf(_panel.size.y - 190.0, 300.0, 720.0)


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


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = focused.get_meta(&"station_key", "") if focused != null else ""
	var index := PadPlace.button_index(_stops, focused)
	var scrolled: int = _side.scroll_vertical
	for child: Node in _side.get_children():
		if child is VBoxContainer:
			_side.remove_child(child)
			child.queue_free()
	_stops.clear()
	var view: Dictionary = SurveyCase.view(GameState)
	_map.view = view
	_map.queue_redraw()
	var notes := VBoxContainer.new()
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_constant_override(&"separation", 12)
	_side.add_child(notes)
	var stage: String = view.stage
	if stage in ["found", "told"]:
		_page(notes, stage == "told")
	_text(_card(notes, MINT), str(view.verdict), BODY, GREEN)
	if stage in ["sighted", "marked"]:
		_question(notes, str(view.kind))
	_readings(notes, view)
	var target: Button = _close
	# Once an answer is marked there is digging to do: Close, unless the player was on another key.
	var on_answer: bool = str(view.kind) != "" and key in ["", str(view.kind)]
	if focused != _close and not on_answer and not _stops.is_empty():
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


func _button(parent: Control, key: String, caption: String, action: Callable, locked: bool = false) -> Button:
	var button := PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 52
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", GREEN if locked else ScopeTheme.CARD_INK_MUTED)
	if locked:  # the answer that is marked
		button.add_theme_stylebox_override(&"disabled", ScopeTheme.box(MINT, GREEN, 3, 10, 14))
	button.set_meta(&"station_key", key)
	parent.add_child(button)
	button.disabled = locked
	if not locked:
		_stops.append(button)
		button.pressed.connect(action)
	return button


## What was measured, pin by pin. With all four in, each can be left out, for a reason.
func _readings(parent: Control, view: Dictionary) -> void:
	var rows: Array = (view.pins as Array).filter(func(row: Dictionary) -> bool: return row.sighted)
	if rows.is_empty():
		return
	var card := _card(parent)
	_text(card, line("ui_readings"), 26, GREEN)
	for row: Dictionary in rows:
		var across := HBoxContainer.new()
		across.add_theme_constant_override(&"separation", 12)
		card.add_child(across)
		var said := VBoxContainer.new()
		said.add_theme_constant_override(&"separation", 0)
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		said.size_flags_stretch_ratio = 1.6
		across.add_child(said)
		_text(said, str(row.text), BODY, SurveyMap.OUT if bool(row.left_out) else INK)
		var foot: String = "tag_unseen" if not bool(row.foot) else ("tag_fresh" if bool(row.fresh) else "tag_firm")
		_text(said, line(foot), SMALL, RUST if bool(row.fresh) else SurveyMap.OUT)
		if str(view.stage) in ["sighted", "marked"]:
			var out: bool = row.left_out
			var pin: int = row.pin
			_button(across, "pin_%d" % pin, line("put_in" if out else "leave_out") % SP811.integer(pin),
				_ask.bind(FarmCommands.request.bind(&"survey_leave_out", [pin, not out])))


func _question(parent: Control, chosen: String) -> void:
	var card := _card(parent)
	_text(card, line("ask_kind"), 28)
	for kind: String in SurveyCase.KINDS:
		_button(card, kind, line("kind_" + kind), _ask.bind(FarmCommands.request.bind(&"survey_answer", [kind])), kind == chosen)


## The page out of the tin. The name is smudged until Orin says it.
func _page(parent: Control, told: bool) -> void:
	var card := _card(parent)
	_text(card, line("page_title"), 28, RUST)
	for key: String in ["page_due", "page_signed", "page_name_told" if told else "page_name"]:
		_text(card, line(key))
	if not told:
		_text(card, line("page_next"), SMALL, GREEN)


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


## Moves on to a button and brings it into sight. The first one shows the top of the notes and
## Close shows the end, so nothing on the board needs a mouse to be read.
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


# --- The map ------------------------------------------------------------------------

## The whole farm map, north up. A cross is where the map says a pin is; an arrow runs from it
## to where the pin was measured.
class SurveyMap extends Control:
	const HALF_M: float = 124.0
	const BAR_M: float = 50.0
	const GRID := Color(0.85, 0.78, 0.62)
	const ARROW := Color("#0f7d6c")
	const OUT := Color("#6f625b")
	const MARK := Color("#a35a00")
	var view: Dictionary = {}

	func _ready() -> void:
		clip_contents = true

	func _scale() -> float:
		return size.x / (HALF_M * 2.0)

	func to_px(at: Vector2) -> Vector2:
		return (at + Vector2.ONE * HALF_M) * _scale()

	func _font_px() -> int:
		return PhoneZoom.drawn(self, maxi(18, int(size.x / 30.0)))

	func _label(at: Vector2, text: String, color: Color, centered: bool = false) -> void:
		var font: Font = get_theme_default_font()
		var px: int = _font_px()
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var start: Vector2 = at - Vector2(width * 0.5, 0.0) if centered else at
		start.x = clampf(start.x, 4.0, size.x - width - 4.0)
		start.y = clampf(start.y, px + 2.0, size.y - 6.0)
		draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, SurveyUI.PAPER)
		draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

	func _x(at: Vector2, arm: float, color: Color, wide: float) -> void:
		draw_line(at + Vector2(-arm, -arm), at + Vector2(arm, arm), color, wide, true)
		draw_line(at + Vector2(-arm, arm), at + Vector2(arm, -arm), color, wide, true)

	func _draw() -> void:
		var s: float = _scale()
		draw_rect(Rect2(Vector2.ZERO, size), SurveyUI.PAPER)
		for m: int in range(-120, 121, 20):
			var x: float = (m + HALF_M) * s
			draw_line(Vector2(x, 0), Vector2(x, size.y), GRID, 1.0)
			draw_line(Vector2(0, x), Vector2(size.x, x), GRID, 1.0)
		var farm: Vector2 = to_px(Vector2.ZERO)
		draw_rect(Rect2(farm - Vector2.ONE * 6.0 * s, Vector2.ONE * 12.0 * s), Color(SurveyUI.GREEN, 0.25))
		draw_rect(Rect2(farm - Vector2.ONE * 6.0 * s, Vector2.ONE * 12.0 * s), SurveyUI.GREEN, false, 2.0)
		_label(farm + Vector2(0.0, 6.0 * s + _font_px()), SurveyCase.line("map_farm"), SurveyUI.GREEN, true)
		for hole: Vector2 in view.get("holes", []):
			draw_circle(to_px(hole), maxf(5.0, SurveyCase.HOLE_M * s), Color(SurveyUI.INK, 0.45))
		if view.has("mark"):
			_mark(to_px(view.mark), s)
		for row: Dictionary in view.get("pins", []):
			_pin(row, s)
		var who := GameState.local_player_id
		if GameState.carts.has(who) and not CoopWalkers.driving.has(who):
			var cart := to_px(GolfCart.flat(GameState.carts[who].at.origin))
			draw_rect(Rect2(cart - Vector2(6, 4), Vector2(12, 8)), MARK)
			_label(cart + Vector2(9, -4), "Cart", MARK)
		var place: Dictionary = recal_mark()
		if place.has("at"):
			var spot: Vector2 = to_px(place.at)
			draw_circle(spot, 9.0, SurveyUI.PAPER)
			draw_circle(spot, 6.0, SurveyUI.RUST)
			_label(spot + Vector2(12, -10), place.name, SurveyUI.RUST)
		_north()
		_scale_bar(s)
		draw_rect(Rect2(Vector2.ZERO, size), ScopeTheme.ENAMEL_LIP, false, 3.0)

	static func recal_mark() -> Dictionary:
		var who: String = GameState.local_player_id
		if not GameSettings.show_the_way() or QuestGuide.guided(GameState, who) != RecoveryChain.QUEST:
			return {}
		return QuestGuide.where_is(QuestGuide.pinned_place(GameState, who))

	func _pin(row: Dictionary, s: float) -> void:
		var at: Vector2 = to_px(row.cross)
		_x(at, 7.0, SurveyUI.INK, 3.0)
		_label(at + Vector2(-12.0 - _font_px() * 0.5, -8.0), SP811.integer(int(row.pin)), SurveyUI.INK)
		if not bool(row.sighted):
			return
		var tip: Vector2 = to_px(row.at)
		var way: Vector2 = at.direction_to(tip)
		if bool(row.left_out):
			draw_dashed_line(at, tip, OUT, 3.0, 3.0 * s)
		else:
			draw_line(at, tip, ARROW, 4.0, true)
		var color: Color = OUT if bool(row.left_out) else ARROW
		for turn: float in [28.0, -28.0]:
			draw_line(tip, tip - way.rotated(deg_to_rad(turn)) * 14.0, color, 4.0, true)

	func _mark(at: Vector2, s: float) -> void:
		draw_circle(at, float(view.radius) * s, Color(MARK, 0.14))
		draw_arc(at, float(view.radius) * s, 0.0, TAU, 64, MARK, 3.0, true)
		_x(at, 6.0, MARK, 3.0)
		_label(at + Vector2(0.0, 12.0 + _font_px()), SurveyCase.line("map_you_marked"), MARK, true)

	func _north() -> void:
		var top := Vector2(size.x - 34.0, 14.0)
		draw_colored_polygon(PackedVector2Array([top, top + Vector2(-10, 26), top + Vector2(10, 26)]), SurveyUI.INK)
		_label(top + Vector2(0, 30.0 + _font_px()), SurveyCase.line("map_north"), SurveyUI.INK, true)

	func _scale_bar(s: float) -> void:
		var left := Vector2(16.0, size.y - 18.0)
		var length: float = BAR_M * s
		draw_rect(Rect2(left - Vector2(0, 5), Vector2(length, 10)), SurveyUI.INK)
		draw_rect(Rect2(left - Vector2(0, 5) + Vector2(length * 0.5, 0), Vector2(length * 0.5, 10)), SurveyUI.PAPER)
		draw_rect(Rect2(left - Vector2(0, 5), Vector2(length, 10)), SurveyUI.INK, false, 2.0)
		_label(left + Vector2(length + 8.0, 7.0), SurveyCase.line("map_scale") % SP811.number(BAR_M, 0), SurveyUI.INK)
