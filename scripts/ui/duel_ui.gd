class_name DuelUI
extends CanvasLayer
## The Claim Duel with BIG LOUD (slice 431): Otto's meter and calibrator, what is known so far,
## one question at a time, and the answer wheels or picks. The host judges every answer; this
## screen only shows the shared stage. Sizes and colors are [PLACEHOLDER].

const GROUP: StringName = &"duel_screen"
## Where the player stands: at BIG LOUD, on the 1 m mark or on the crowd's mark.
const BY_BIG_LOUD: StringName = &"big_loud"
const NEAR_MARK: StringName = &"near"
const FAR_MARK: StringName = &"far"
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

var spot: StringName = BY_BIG_LOUD

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _pushed: Dictionary[int, int] = {}
var _panel := PanelContainer.new()
## True while the words at the foot are a hint about a wrong answer to the question on show.
var _hinting: bool = false
var _message := PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
var _side: ScrollContainer
var _wheels: CurioWheels
var _answer: Callable
var _shown: String = ""
var _reading_taken := false


static func line(key: String) -> String:
	return LoudCase.line(key)


## False when the screen stays shut: no duel yet, or another panel is up.
static func open_for(from: Node, at: StringName = BY_BIG_LOUD) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or not LoudCase.open(GameState) or GameState.place_of(GameState.local_player_id) != Shuttle.HULLABALOO:
		return false
	var screen := DuelUI.new()
	screen.spot = at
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
	_close = PlanBoardUI._button(line("ui_close"))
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


func _stage() -> String:
	return LoudCase.stage(GameState.hullabaloo_state)


func _changed() -> void:
	# Rebuilt only when the step has moved, so typed digits and focus stay put.
	if not _busy and _shown != _stage():
		# A friend moved it on. A hint goes with its question; praise may have come before the news.
		if _hinting:
			_hinting = false
			_message.text = ""
		_refresh()


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var stage: String = _stage()
	if stage != _shown:
		_reading_taken = false
	_shown = stage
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
	var voice := _card(notes, BLUSH)
	_text(voice, line("big_loud"), SMALL, RUST)
	_text(voice, line("loud_" + stage), BODY, INK)
	if stage != "":
		_instruments(notes, stage)
	_known(notes, stage)
	_question(desk, stage)
	var target: Button = _close
	if _wheels != null:
		target = _wheels.keys.front()
	elif not _stops.is_empty():
		target = _stops.front()
	_stops.append(_close)
	target.grab_focus()
	_side.set_deferred(&"scroll_vertical", 0)


func _read() -> void:
	_reading_taken = true
	_refresh()


## What the meter shows, or "" for a dark screen. The crowd's reading stays dark until the player has
## worked it out; from then on the meter holds it wherever they stand.
func _reading(stage: String) -> String:
	var value: float = NAN
	match stage:
		"lent":
			if _reading_taken:
				value = LoudCase.num("meter_on_calibrator_db")
		"checked", "measured":
			if spot == NEAR_MARK and (_reading_taken or stage == "measured"):
				value = LoudCase.num("measured_db")
		"verdict":
			value = LoudCase.meter_far()
	return "" if is_nan(value) else SP811.number(value, 1)


func _instruments(parent: Control, stage: String) -> void:
	var card := _card(parent, MINT)
	_text(card, line("meter"), SMALL, GREEN)
	var reading: String = _reading(stage)
	var glass := PanelContainer.new()
	glass.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.SHADOW, GREEN, 3, 8, 8))
	card.add_child(glass)
	var screen := _text(glass, line("screen_off") if reading == "" else line("screen_db") % reading, 52, MINT, false)
	screen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	screen.name = "Reading"
	_text(card, line("calibrator") % SP811.number(LoudCase.num("calibrator_db"), 1), SMALL)


func _known(parent: Control, stage: String) -> void:
	var card := _card(parent)
	var near: String = SP811.number(LoudCase.num("claim_m"), 0)
	var far: String = SP811.number(LoudCase.num("crowd_m"), 0)
	_text(card, line("known_claim") % [SP811.number(LoudCase.num("claim_db"), 0), near], SMALL)
	if LoudCase.reached(stage, "checked"):
		_text(card, line("known_correction") % SP811.number(LoudCase.correction(), 1), SMALL)
	if LoudCase.reached(stage, "measured"):
		_text(card, line("known_reading") % [near, SP811.number(LoudCase.num("measured_db"), 1)], SMALL)
		_text(card, line("known_real") % [near, SP811.number(LoudCase.real_near(), 1)], SMALL)
	if LoudCase.reached(stage, "powered"):
		_text(card, line("known_times") % SP811.number(LoudCase.times(), 0), SMALL)
	if LoudCase.reached(stage, "verdict"):
		_text(card, line("known_real") % [far, SP811.number(LoudCase.real_far(), 1)], SMALL)


func _question(parent: Control, stage: String) -> void:
	var near: String = SP811.number(LoudCase.num("claim_m"), 0)
	var far: String = SP811.number(LoudCase.num("crowd_m"), 0)
	var card := _card(parent)
	match stage:
		"":
			_text(card, line("q_borrow"))
		"lent":
			if not _reading_taken:
				_button(card, "attach", line("attach"), _read)
				return
			_text(card, line("q_correct") % [SP811.number(LoudCase.num("calibrator_db"), 1),
				SP811.number(LoudCase.num("meter_on_calibrator_db"), 1)])
			_dial(card, LoudCase.ask_correct)
		"checked":
			if spot != NEAR_MARK:
				_text(card, line("q_walk_near") % near)
				return
			if not _reading_taken:
				_button(card, "read", line("read") % near, _read)
				return
			_text(card, line("q_level") % [near, SP811.number(LoudCase.num("measured_db"), 1)])
			_dial(card, LoudCase.ask_level)
		"measured":
			_text(card, line("otto_measured"), SMALL, GREEN)
			_text(card, line("q_power") % [SP811.number(LoudCase.num("claim_db"), 0), SP811.number(LoudCase.real_near(), 0),
				SP811.number(LoudCase.num("claim_db") - LoudCase.real_near(), 0), SP811.number(LoudCase.num("power_step_db"), 0)])
			var row := HBoxContainer.new()
			row.add_theme_constant_override(&"separation", 10)
			card.add_child(row)
			for pick: int in LoudCase.picks():
				_button(row, "pick_%d" % pick, line("pick") % SP811.number(pick, 0), _ask.bind(LoudCase.ask_power.bind(pick)))
			_cost(card)
		"powered":
			if spot != FAR_MARK:
				_text(card, line("q_walk_far") % far)
				return
			_text(card, line("q_crowd") % [SP811.number(LoudCase.real_near(), 1), near, far])
			_text(card, line("rule") % [SP811.number(LoudCase.drop_db(2.0 * LoudCase.num("claim_m")), 0),
				SP811.number(LoudCase.num("distance_factor_db"), 0), near], SMALL)
			for meters: Variant in DataManager.get_value(LoudCase.TABLE, "doublings", []):
				_text(card, line("rule_row") % [SP811.number(float(meters), 0),
					SP811.number(LoudCase.drop_db(float(meters)), 0)], SMALL)
			_dial(card, LoudCase.ask_crowd)
		"verdict":
			_text(card, line("drop") % [far, SP811.number(LoudCase.drop_db(LoudCase.num("crowd_m")), 1)])
			_text(card, line("q_show") % [SP811.number(LoudCase.meter_far(), 1), SP811.number(LoudCase.correction(), 1),
				SP811.number(LoudCase.real_far(), 1)])
			_button(card, "show", line("show"), _ask.bind(LoudCase.ask_show))
		_:
			_text(card, line("new_sign"), BODY, GREEN)
			_text(card, line("done"), SMALL)


## The answer wheels and their button. `ask` takes the number.
func _dial(card: Control, ask: Callable) -> void:
	_wheels = CurioWheels.new({ "kind": CurioCase.CLOCK, "decimals": 1 })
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
	var hours: float = LoudCase.num("wrong_minutes") / 60.0
	_text(card, line("cost_one") if is_equal_approx(hours, 1.0) else line("cost") % SP811.number(hours, 1), SMALL, RUST)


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
		if answer.get("right", false):
			said = line("krrang") + "  " + said
	# While the answer was out, _shown stayed the question it was for.
	var moved_on: bool = _stage() != _shown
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
