class_name DialUI
extends CanvasLayer
## The Field House window. The farm shares the notebook and the question.
## Each screen keeps its own digits and choice preview.

const GROUP: StringName = &"dial_screen"
const PAPER := Color("#fff1d3")
const MINT := Color("#d6efdc")
const BLUSH := Color("#f6dcd3")
const INK := ScopeTheme.CARD_INK
const GREEN := Color("#126056")
const RUST := Color("#943e2b")
const BODY: int = 24
const SMALL: int = 22
const SCROLL_PX: int = 120
const STICK_PUSH: float = 0.6
const STICK_REST: float = 0.3

var _shade := ColorRect.new()
var _preview := ""
var _details: Label
var _part: Dictionary
var _locked := false

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _pushed: Dictionary[int, int] = {}
var _panel := PanelContainer.new()
## True while the words at the foot are a hint about a wrong answer to the question on show.
var _hinting := false
var _message := PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
var _side: ScrollContainer
var _wheels: CurioWheels
var _answer: Callable
var _shown: String = ""


static func line(key: String) -> String:
	return KnobCase.line(key)


## False when the screen stays shut: no offer yet, or another panel is up.
static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or not KnobCase.open(GameState) or GameState.place_of(GameState.local_player_id) != Shuttle.HULLABALOO:
		return false
	var screen := DialUI.new()
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(screen)
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	_shade.color = Color(0.05, 0.05, 0.1, 0.68)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_to_group(QuestsUI.MODAL_GROUP)
	_shade.theme = ScopeTheme.theme()
	add_child(_shade)
	var style := PlanBoardUI._panel_style()
	style.bg_color = Color("#232937")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	_shade.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	_text(column, line("title"), 30, ScopeTheme.INK, false)
	_side = ScrollContainer.new()
	_side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_side)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.set_meta(&"station_key", "close")
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.hullabaloo_changed.connect(_changed)
	_fit()
	_refresh()


func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	_panel.size = Vector2(minf(1380, extent.x - 24), minf(800, extent.y - 24))
	_panel.position = (extent - _panel.size) * 0.5
	# Leave the town in view as the Field fades.
	var resting := _shown in ["honest_hour", "chosen"]
	_shade.color.a = 0.0 if resting else 0.68
	if resting:
		_panel.size.y = minf(470, extent.y - 24)
		_panel.position.y = extent.y - _panel.size.y - 12


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		call_deferred(&"free")


func _process(_delta: float) -> void:
	if GameState.place_of(GameState.local_player_id) != Shuttle.HULLABALOO:
		close()
	elif _shown == "chosen" and _locked != KnobCase.locked(GameState):
		_changed()


func _changed() -> void:
	if not _busy and (_part != GameState.hullabaloo_state.get(KnobCase.KEY, {}) or _locked != KnobCase.locked(GameState)):
		# A friend moved it on. A hint goes with its question; praise may have come before the news.
		if _hinting:
			_hinting = false
			_message.text = ""
		_refresh()


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	_part = GameState.hullabaloo_state.get(KnobCase.KEY, {}).duplicate(true)
	_shown = GameState.knob_stage
	_locked = KnobCase.locked(GameState)
	_preview = ""
	for child: Node in _side.get_children():
		if child is HBoxContainer:
			_side.remove_child(child)
			child.queue_free()
	_stops.clear()
	_wheels = null
	_answer = Callable()
	var desk := HBoxContainer.new()
	desk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desk.add_theme_constant_override(&"separation", 16)
	_side.add_child(desk)
	var notes := VBoxContainer.new()
	notes.size_flags_stretch_ratio = 0.7
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_constant_override(&"separation", 10)
	desk.add_child(notes)
	if _shown in ["honest_hour", "chosen"]:
		_editions(notes, desk)
	else:
		_meter(notes)
		_question(_card(desk))
	_fit()
	var target: Button = _close
	if _wheels != null:
		target = _wheels.keys.front()
	elif not _stops.is_empty():
		target = _stops.front()
	_stops.append(_close)
	target.grab_focus()
	_side.set_deferred(&"scroll_vertical", 0)


func _meter(parent: Control) -> void:
	var card := _card(parent, MINT)
	_text(card, line("meter"), SMALL, GREEN)
	var dial := Control.new()
	dial.custom_minimum_size.y = 230
	dial.draw.connect(_draw_dial.bind(dial))
	card.add_child(dial)
	var taken: Array = _part.get("read", [])
	var readings := KnobCase.readings()
	var reading := line("dark") if taken.is_empty() else line("reading") % SP811.number(readings[taken.back() - 1], 1)
	var glass := PanelContainer.new()
	glass.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.SHADOW, GREEN, 3, 8, 5))
	card.add_child(glass)
	var display := _text(glass, reading, 36, MINT, false)
	display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	display.name = "Reading"
	_text(card, line("table"), SMALL, GREEN)
	for i: int in readings.size():
		var row := HBoxContainer.new()
		card.add_child(row)
		_text(row, SP811.number(i + 1, 0), BODY, INK, false)
		var shown := taken.has(i + 1)
		_text(row, SP811.number(readings[i], 1) if shown else line("dark"), BODY, INK, false)
		var bar := Control.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_stretch_ratio = 4
		row.add_child(bar)
		if shown:
			bar.draw.connect(_draw_bar.bind(bar, float(readings[i]) / readings.max()))


func _draw_bar(bar: Control, fraction: float) -> void:
	bar.draw_rect(Rect2(0, 6, fraction * bar.size.x, bar.size.y - 12), GREEN)


func _draw_dial(dial: Control) -> void:
	var center := dial.size * 0.5
	var count := int(KnobCase.num("positions"))
	var taken: Array = _part.get("read", [])
	var current: int = taken.back() if not taken.is_empty() else 0
	var printed := count if _part.get("written", false) or _shown == "dial_labelled" else 0
	if _shown == "doubled" and printed == 0:
		printed = count - 1
	dial.draw_circle(center, 77, GREEN)
	dial.draw_circle(center, 71, PAPER)
	dial.draw_circle(center, 49, RUST)
	for pos: int in range(1, count + 1):
		var ray := Vector2.from_angle(lerpf(PI * 0.75, TAU + PI * 0.25, float(pos - 1) / (count - 1)))
		dial.draw_line(center + ray * 55, center + ray * 67, INK, 4, true)
		if pos == current:
			dial.draw_line(center, center + ray * 46, PAPER, 7, true)
		var at := center + ray * 96
		dial.draw_rect(Rect2(at - Vector2(21, 15), Vector2(42, 30)), PAPER)
		if pos <= printed:
			dial.draw_string(ScopeTheme.display_font(), at + Vector2(-21, 8), SP811.number(KnobCase.label_at(pos), 0),
				HORIZONTAL_ALIGNMENT_CENTER, 42, 28, INK)


func _question(card: Control) -> void:
	var count := int(KnobCase.num("positions"))
	match _shown:
		"":
			_text(card, line("first"))
		"asked":
			_text(card, line("take"))
			for pos: int in range(1, KnobCase.readings().size() + 1):
				if not _part.read.has(pos):
					_button(card, "read_%d" % pos, line("read") % SP811.number(pos, 0), _ask.bind(KnobCase.ask_read.bind(pos)))
		"dial_read":
			_text(card, line("predict") % [SP811.number(KnobCase.readings().size() + 1, 0), SP811.number(KnobCase.num("tolerance_pct"), 0)])
			_dial(card, KnobCase.ask_predict)
		"doubled":
			if not _part.written:
				_text(card, line("label") % SP811.number(count, 0))
				_dial(card, KnobCase.ask_label)
				return
			_text(card, line("log") % SP811.number(KnobCase.num("logbook"), 1))
			var row := HBoxContainer.new()
			card.add_child(row)
			for pos: int in range(1, count + 1):
				_button(row, "pos_%d" % pos, SP811.number(pos, 0), _ask.bind(KnobCase.ask_log.bind(pos)))
			_cost(card)
		"dial_labelled":
			_text(card, line("confession"), BODY, RUST)
			_button(card, "turn", line("turn") % SP811.number(1, 0), _ask.bind(KnobCase.ask_turn))


func _editions(notes: Control, desk: Control) -> void:
	var voice := _card(notes, BLUSH)
	_text(voice, line("pru_hour"), BODY, RUST)
	_text(voice, line("otto_hour"))
	var previous: String = _part.get("edition", "")
	if previous != "":
		_text(voice, line("picked_" + previous), SMALL, GREEN)
	var card := _card(desk)
	_text(card, line("locked" if _locked else "choose"), SMALL)
	if not _locked:
		var row := HBoxContainer.new()
		card.add_child(row)
		for pick: String in KnobCase.EDITIONS:
			if pick != previous:
				_button(row, pick, line(pick), _pick.bind(pick, previous))
	_details = _text(card, "", SMALL, RUST)
	if previous != "":
		_describe(previous)


func _describe(pick: String) -> void:
	var hour := KnobCase.num("start_hour")
	var times := [SP811.number(hour, 0)]
	if pick == "plain":
		times.append(SP811.number(hour + KnobCase.num("honest_hours"), 0))
	_details.text = PlayerText.glue(line("preview_" + pick) % times)


func _pick(pick: String, previous: String) -> void:
	if _preview == pick:
		_ask(KnobCase.ask_choose.bind(pick, previous))
	else:
		_preview = pick
		_describe(pick)


## The answer wheels and their button. `ask` takes the number.
func _dial(card: Control, ask: Callable) -> void:
	_wheels = CurioWheels.new({ "kind": CurioCase.NOISEMAKER, "decimals": 1 })
	_wheels.name = "Wheels"
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.SHADOW, ScopeTheme.ENAMEL_LIP, 3, 8, 10))
	card.add_child(tray)
	tray.add_child(_wheels)
	_wheels.alignment = BoxContainer.ALIGNMENT_CENTER
	_stops.append_array(_wheels.keys)
	_answer = func() -> void: _ask(ask.bind(_wheels.answer()))
	_button(card, "answer", line("answer"), _answer)
	_text(card, line("wheels"), SMALL)
	_cost(card)


func _cost(card: Control) -> void:
	_text(card, line("cost") % SP811.number(KnobCase.num("wrong_minutes"), 0), SMALL, RUST)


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


func _button(parent: Control, key: String, caption: String, action: Callable) -> Button:
	var button := PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 52
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta(&"station_key", key)
	parent.add_child(button)
	button.pressed.connect(action)
	_stops.append(button)
	return button


func _ask(request: Callable) -> void:
	if _busy or _closing:
		return
	_busy = true
	var focused := get_viewport().gui_get_focus_owner()
	for button: Button in _stops:
		button.disabled = button != _close
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	var said: String = WellUI.said_by(answer)
	if answer is Dictionary and answer.has("text"):
		said = str(answer["text"])
	# The confession and the edition are already printed in the new panel.
	if answer is Dictionary and answer.get("right", false) and (_part.get("written", false) or _shown in ["honest_hour", "chosen"]):
		said = ""
	# While the answer was out, _part stayed as it was when the question was asked.
	var moved_on: bool = _part != GameState.hullabaloo_state.get(KnobCase.KEY, {})
	_hinting = answer is Dictionary and not (answer.get("refused", false) or answer.get("right", false))
	if _hinting and moved_on:
		# A friend answered first, so this hint is about a question that is gone.
		_hinting = false
		said = ""
	_message.text = PlayerText.glue(said)
	if moved_on or (answer is Dictionary and (answer.get("refused", false) or answer.get("right", false))):
		_refresh()
		return
	# A wrong answer: the same question, with the digits left to look at.
	for button: Button in _stops:
		button.disabled = false
	if _wheels != null:
		_wheels.retry()
		_wheels.keys.front().grab_focus()
	elif is_instance_valid(focused):
		focused.grab_focus()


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
	var vertical: int = int(event.is_action_pressed(&"ui_down", true)) - int(event.is_action_pressed(&"ui_up", true))
	var horizontal: int = int(event.is_action_pressed(&"ui_right", true)) - int(event.is_action_pressed(&"ui_left", true))
	if _wheels != null and focused in _stops and focused != _close and not _busy:
		if event is InputEventKey and _wheels.type_key(event as InputEventKey, focused):
			return
		if focused in _wheels.keys:
			if vertical != 0:
				_wheels.turn(focused, -vertical)
				return
			if event.is_action_pressed(&"ui_accept"):
				_answer.call()
				return
			if horizontal != 0:
				_wheels.moved()
	var direction: int = vertical if vertical != 0 else horizontal
	if event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()  # The only button that works until the answer comes.
	elif direction != 0 and _stops.size() == 1:
		_side.scroll_vertical += direction * SCROLL_PX
	elif direction != 0:
		_go_to(_stops[posmod(_stops.find(focused) + direction, _stops.size())])
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


## Only the first event of a stick push counts.
func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var held: int = _pushed.get(motion.axis, 0)
	var way: int = held
	if absf(motion.axis_value) < STICK_REST:
		way = 0
	elif absf(motion.axis_value) >= STICK_PUSH:
		way = signi(int(signf(motion.axis_value)))
	_pushed[motion.axis] = way
	return way != 0 and way != held


func _go_to(button: Button) -> void:
	button.grab_focus()
	if button == _close:
		_side.scroll_vertical = int(_side.get_v_scroll_bar().max_value)
	else:
		_side.ensure_control_visible(button)


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
