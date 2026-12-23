class_name SomewhereUI
extends CanvasLayer
## The page of Somewhere to Be (slice 473): the three give or takes as they come in, their
## squares as bars, the total the player works out, which one to improve and the choice, and
## afterwards what the stone says and what has come by phone. Keys, pad and mouse as LiarUI.
## Sizes and colors are [PLACEHOLDER].

const GROUP: StringName = &"somewhere_screen"
const PAPER := Color("#fff1d3")
const MINT := Color("#d6efdc")
const BLUSH := Color("#f6dcd3")
const INK := ScopeTheme.CARD_INK
const GREEN := Color("#126056")
const RUST := Color("#943e2b")
const NAVY := Color("#2f3d6b")
## The screen stays open this far past the spot's own reach, so a step aside doesn't shut it.
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
const SCROLL_PX: int = 120
const BAR := Vector2(260, 30)
const STICK_PUSH: float = 0.6
const STICK_REST: float = 0.3

## Where it was opened: "ondine", "ballast", "pim", "stone" or "keep".
var spot: String = "ondine"

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _pushed: Dictionary[int, int] = {}  # stick axis -> the way it is held: -1, 0 or 1
var _panel := PanelContainer.new()
var _side: ScrollContainer
var _stops: Array[Button] = []
var _close: Button
var _clock: Label
var _clock_minute := -1
var _shown: String = ""
var _said: String = ""
var _printed: Array[String] = []
var _focus_key: String = ""
## The dials' total, and the side picked but not yet confirmed. Neither is kept.
var _whole_m: int = 1
var _tenths: int = 0
var _pick: String = ""


static func line(key: String) -> String:
	return SomewhereCase.line(key)


## "" when the local player stands on foot at `at_spot` with the quest open, or why not.
static func reach_problem(at_spot: String, slack: float = 0.0) -> String:
	if not SomewhereCase.open(GameState):
		return line("not_asked")
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not at.is_finite():
		return line("on_foot")
	if at.distance_to(SomewhereCase.spot_at(at_spot)) > SomewhereCase.reach_of(at_spot) + slack:
		return line("too_far_" + at_spot)
	return ""


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or not SomewhereCase.open(GameState):
		return false
	var use: Dictionary = SomewhereCase.use_at(GameState.second_state, ClaimCase.foot_of(GameState, GameState.local_player_id))
	if use.is_empty():
		return false
	var screen := SomewhereUI.new()
	screen.spot = str(use["somewhere"])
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
	# One line: text that wraps asks for a very tall panel before it has a width.
	var title := _text(column, line("ui_title"), 30, ScopeTheme.INK)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_side = ScrollContainer.new()
	_side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_side)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(footer)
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
		get_parent().remove_child(self)
		call_deferred(&"free")


func _process(_delta: float) -> void:
	if reach_problem(spot, REACH_SLACK) != "":
		close()
		return
	if is_instance_valid(_clock):
		var minute := roundi(GameClock.get_hour() * 60.0)
		if minute != _clock_minute:
			_clock_minute = minute
			_clock.text = PlayerText.glue(SomewhereCase.stone_lines()[1])


func _changed() -> void:
	# Rebuilt only when what it would show is different, so a held button keeps its focus.
	if not _busy and _shown != _stamp():
		_refresh()


func _stamp() -> String:
	return str(SomewhereCase.of(GameState.second_state))


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	_shown = _stamp()
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = _focus_key
	if key == "" and focused != null:
		key = focused.get_meta(&"station_key", "")
	_focus_key = ""
	var index := _stops.find(focused)
	var scrolled: int = _side.scroll_vertical
	for child: Node in _side.get_children():
		if child is VBoxContainer:
			_side.remove_child(child)
			child.queue_free()
	_stops.clear()
	_printed.clear()
	_clock = null
	var notes := VBoxContainer.new()
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_constant_override(&"separation", 10)
	_side.add_child(notes)
	var state: Dictionary = SomewhereCase.of(GameState.second_state)
	var now: String = SomewhereCase.stage(GameState.second_state)
	if now != "choice":
		_pick = ""
	match spot:
		"stone": _stone_page(notes, state)
		"keep": _keep_page(notes, state)
		_: _person_page(notes, state, now)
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


func _text(parent: Control, words: String, size: int = BODY, color: Color = INK) -> Label:
	var label := PlanBoardUI._label(PlayerText.glue(words), color, size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	_printed.append(words)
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


## The last answer, where it says something the page doesn't already.
func _reply(parent: Control) -> void:
	if _said != "" and _said not in _printed:
		_text(_card(parent, BLUSH), _said, BODY, RUST)


# --- Pages ------------------------------------------------------------------------

func _person_page(notes: Control, state: Dictionary, now: String) -> void:
	match now:
		"":
			_text(_card(notes), line("ui_offer"))
			_button(_card(notes), "talk", line("verb_talk"), _ask.bind(_send_talk))
			_reply(notes)
		"talked":
			_heard_page(notes, state)
		"budget", "answered", "stone":
			_budget(notes, state)
			_reply(notes)
			if now == "stone":
				_text(_card(notes, MINT), line("ui_go_set"), BODY, GREEN)
			elif spot != "ondine":
				_text(_card(notes, MINT), line("ui_see_ondine"), BODY, GREEN)
			elif now == "budget":
				_total_card(notes)
			else:
				_improve_card(notes)
		"choice":
			_reply(notes)
			if spot == "ondine":
				_choice_card(notes)
			else:
				_text(_card(notes, MINT), line("ui_see_ondine"), BODY, GREEN)
		"waiting":
			_text(_card(notes, MINT), line("ui_waiting"), BODY, GREEN)
			_reply(notes)
		_:
			_text(_card(notes, MINT), line("ui_done_" + str(state.choice)), BODY, GREEN)


func _heard_page(notes: Control, state: Dictionary) -> void:
	var card := _card(notes, MINT)
	_text(card, line("talked"), BODY, GREEN)
	for part: String in SomewhereCase.PARTS:
		if part in state.heard:
			_text(card, SomewhereCase.part_line(part), BODY, NAVY)
	_reply(notes)
	var asked: bool = false
	for part: String in SomewhereCase.PARTS:
		if str(SomewhereCase.WHO[part]) == spot and part not in state.heard:
			_button(_card(notes), "part_" + part, line("verb_part_" + part), _ask.bind(_send_collect.bind(part)))
			asked = true
	if not asked:
		_text(_card(notes), line("ui_missing"), SMALL)


## The three squares as bars against the biggest. The total shows only once it has been told.
func _budget(notes: Control, state: Dictionary) -> void:
	var card := _card(notes)
	card.name = "Budget"
	_text(card, line("ui_budget_head"), 26, GREEN)
	var most: float = pow(SomewhereCase.stars_m(), 2.0)
	for part: String in SomewhereCase.PARTS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 14)
		card.add_child(row)
		_text(row, SomewhereCase.row_line(part), SMALL)
		var track := Control.new()
		track.custom_minimum_size = BAR
		track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		track.draw.connect(_draw_bar.bind(track, pow(SomewhereCase.part_m(part), 2.0) / most))
		row.add_child(track)
	if float(state.answer) > 0.0:
		_text(card, line("ui_total_is") % SP811.number(SomewhereCase.total_m(), 1), BODY, GREEN)


func _draw_bar(track: Control, share: float) -> void:
	track.draw_rect(Rect2(Vector2.ZERO, track.size), Color(INK, 0.12))
	track.draw_rect(Rect2(Vector2.ZERO, Vector2(track.size.x * share, track.size.y)), NAVY)


func _total_card(notes: Control) -> void:
	var card := _card(notes, BLUSH)
	_text(card, line("ui_total_head"), BODY, RUST)
	_dial(card, "whole", _whole_caption, _whole_step)
	_dial(card, "tenths", _tenths_caption, _tenths_step)
	var tell := _button(card, "tell", _tell_caption(), _tell)
	tell.set_meta(&"caption", _tell_caption)
	_text(card, line("ui_step_hint"), SMALL)


func _improve_card(notes: Control) -> void:
	var card := _card(notes, BLUSH)
	_text(card, line("ui_improve_head"), BODY, RUST)
	for part: String in SomewhereCase.PARTS:
		_button(card, "improve_" + part, line("part_" + part), _ask.bind(_send_improve.bind(part)))


## Both sides are told first, and a pick asks once more before it is sent.
func _choice_card(notes: Control) -> void:
	var card := _card(notes, BLUSH)
	_text(card, line("ui_choice_head"), BODY, RUST)
	if _pick == "":
		for pick: String in SomewhereCase.CHOICES:
			_text(card, line("ui_%s_about" % pick), SMALL)
			_button(card, "choose_" + pick, line("ui_" + pick), _choose.bind(pick))
		_text(card, line("ui_choice_note"), SMALL)
		return
	_text(card, line("ui_%s_about" % _pick), SMALL)
	_text(card, line("ui_confirm_" + _pick), BODY, RUST)
	_button(card, "confirm", line("ui_yes"), _ask.bind(_send_choose.bind(_pick)))
	_button(card, "back", line("ui_back"), _back)


func _stone_page(notes: Control, state: Dictionary) -> void:
	var card := _card(notes, MINT)
	if not bool(state.stone):
		_text(card, line("ui_stone_here"), BODY, GREEN)
		_button(card, "set", line("verb_stone"), _ask.bind(_send_stone))
		_reply(notes)
		return
	var lines: Array[String] = SomewhereCase.stone_lines()
	for i: int in lines.size():
		var label := _text(card, lines[i], BODY, GREEN)
		if i == 1:
			_clock = label


func _keep_page(notes: Control, state: Dictionary) -> void:
	_text(_card(notes, MINT), line("ui_shelf_head" if state.choice == "go" else "ui_counter_head"), 26, GREEN)
	var kept: Array[String] = SomewhereCase.kept_lines(GameState.second_state)
	if kept.is_empty():
		_text(_card(notes), line("ui_shelf_empty"), SMALL)
	for words: String in kept:
		_text(_card(notes), words, SMALL)


# --- Dials and choice -------------------------------------------------------------

## A dial: left and right change the number, accept tells the total. Fewer and More are for a mouse.
func _dial(card: Control, key: String, caption: Callable, step: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	card.add_child(row)
	var less := _button(row, key + "_less", line("ui_less"), step.bind(-1), false)
	var main := _button(row, key, caption.call(), _tell)
	var more := _button(row, key + "_more", line("ui_more"), step.bind(1), false)
	for side: Button in [less, more]:
		side.size_flags_horizontal = Control.SIZE_FILL
		side.custom_minimum_size.x = 150
	main.set_meta(&"dial", step)
	main.set_meta(&"caption", caption)


func _turn(button: Button, direction: int) -> void:
	if _busy or button == null or not button.has_meta(&"dial"):
		return
	(button.get_meta(&"dial") as Callable).call(direction)


func _retitle() -> void:
	for button: Button in _stops:
		if button.has_meta(&"caption"):
			button.text = (button.get_meta(&"caption") as Callable).call()


func _total() -> float:
	return minf(_whole_m + _tenths / 10.0, SomewhereCase.ANSWER_MOST_M)


func _whole_caption() -> String:
	return line("ui_whole") % SP811.integer(_whole_m)


func _tenths_caption() -> String:
	return line("ui_tenths") % SP811.integer(_tenths)


func _tell_caption() -> String:
	return line("ui_tell") % SP811.number(_total(), 1)


func _whole_step(direction: int) -> void:
	_whole_m = clampi(_whole_m + direction, 0, int(SomewhereCase.ANSWER_MOST_M) - 1)
	_retitle()


func _tenths_step(direction: int) -> void:
	_tenths = clampi(_tenths + direction, 0, 9)
	_retitle()


func _tell() -> void:
	_ask(_send_total.bind(_total()))


func _choose(pick: String) -> void:
	_pick = pick
	_said = ""
	_focus_key = "back"  # a double press must not settle it
	_refresh()


func _back() -> void:
	_focus_key = "choose_" + _pick
	_pick = ""
	_refresh()


# --- Commands ---------------------------------------------------------------------

func _send_talk() -> Variant:
	var answer: Variant = await FarmCommands.request(&"somewhere_talk", [], GameState.local_player_id)
	return answer if is_inside_tree() else null


func _send_collect(part: String) -> Variant:
	var answer: Variant = await FarmCommands.request(&"somewhere_collect", [part], GameState.local_player_id)
	return answer if is_inside_tree() else null


func _send_total(value: float) -> Variant:
	var answer: Variant = await FarmCommands.request(&"somewhere_total", [value], GameState.local_player_id)
	return answer if is_inside_tree() else null


func _send_improve(part: String) -> Variant:
	var answer: Variant = await FarmCommands.request(&"somewhere_improve", [part], GameState.local_player_id)
	return answer if is_inside_tree() else null


func _send_stone() -> Variant:
	var answer: Variant = await FarmCommands.request(&"somewhere_stone", [], GameState.local_player_id)
	return answer if is_inside_tree() else null


func _send_choose(pick: String) -> Variant:
	var answer: Variant = await FarmCommands.request(&"somewhere_choose", [pick], GameState.local_player_id)
	return answer if is_inside_tree() else null


func _ask(request: Callable) -> void:
	if _busy or _closing:
		return
	_busy = true
	for button: Button in _side.find_children("*", "Button", true, false):
		button.disabled = true
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	_said = WellUI.said_by(answer)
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


## A stick sends a run of events on its way out and back: one push is one step.
func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var held: int = _pushed.get(motion.axis, 0)
	var way: int = held
	if absf(motion.axis_value) < STICK_REST:
		way = 0
	elif absf(motion.axis_value) >= STICK_PUSH:
		way = signi(int(signf(motion.axis_value)))
	_pushed[motion.axis] = way
	return way != 0 and way != held


## Moves on to a button and brings it into sight. The first one shows the top of the page and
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
