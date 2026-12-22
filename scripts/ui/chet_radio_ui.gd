class_name ChetRadioUI
extends CanvasLayer
## The radio call with Chet (Give or Take, part 1): his notebook on one side, the next step on the
## other. It shows only the shared state, so a guest sees what the host sees; every step is a
## command to the host. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"chet_radio_screen"
## The footer's buttons. Focus never falls on one because the step before it went away.
const FOOTER: Array[String] = ["lever", "close"]
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const LEVER := Color("#8a1f14")
const BODY: int = 24
const SMALL: int = 22

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _panel := PanelContainer.new()
var _page := VBoxContainer.new()
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _lever: Button
var _close: Button


static func line(key: String) -> String:
	return ChetCase.line(key)


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or GameState.chet_stage == "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(ChetRadioUI.new())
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
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override(&"panel", style)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = _column(_panel, 10)
	_text(column, line("ui_title"), 30, ScopeTheme.INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override(&"separation", 10)
	column.add_child(_page)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_message.custom_minimum_size = Vector2(760, 94)  # Three lines, so a long reply moves nothing.
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_lever = _footer_button(footer, "lever")
	_lever.add_theme_color_override(&"font_color", LEVER)
	_lever.add_theme_color_override(&"font_focus_color", LEVER)
	_lever.pressed.connect(_job.bind("lever"))
	_close = _footer_button(footer, "close")
	_close.pressed.connect(close)
	get_viewport().size_changed.connect(_fit)
	GameState.chet_changed.connect(_changed)
	GameState.hut_changed.connect(_changed)
	GameState.farm_loaded.connect(_changed)
	_fit()
	_refresh()


func _footer_button(parent: Control, key: String) -> Button:
	var button: Button = PlanBoardUI._button(line("ui_" + key))
	button.add_theme_font_size_override(&"font_size", BODY)
	button.custom_minimum_size = Vector2(170, 52)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.set_meta(&"station_key", key)
	parent.add_child(button)
	return button


func _fit() -> void:
	_panel.custom_minimum_size = get_viewport().get_visible_rect().size.min(Vector2(1424, 884)) - Vector2.ONE * 24


# --- Building -----------------------------------------------------------------------

func _column(parent: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", gap)
	parent.add_child(column)
	return column


func _card(parent: Control, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 12))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column: VBoxContainer = _column(panel, 6)
	_text(column, title, 26)
	return column


func _text(parent: Control, said: String, size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, live: bool = true) -> Button:
	var button: Button = PlanBoardUI._button(PlayerText.glue(caption))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", INK)
	button.set_meta(&"station_key", key)
	button.disabled = not live
	button.pressed.connect(_job.bind(key))
	parent.add_child(button)
	if live:
		_stops.append(button)
	return button


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	parent.add_child(row)
	return row


## Draws the page afresh from the state. Focus stays on the same job, or the one in its place.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var stage: String = GameState.chet_stage
	if stage == "":
		close()
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var index: int = _stops.find(focused)
	var was: String = str(focused.get_meta(&"station_key", "")) if index >= 0 else ""
	_stops.clear()
	for child: Node in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	var body: HBoxContainer = _row(_page)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if stage != "ready":
		_build_book(_card(body, line("ui_book")))
	_build_step(_card(body, line("ui_step")), stage)
	_lever.visible = stage not in ["ready", "home", "done"]
	_lever.disabled = false
	if _lever.visible:
		_stops.append(_lever)
	_stops.append(_close)
	var next: Button = button_for(was)
	if next == null:
		next = _stops[index] if index >= 0 and index < _stops.size() else _stops[0]
		if str(next.get_meta(&"station_key", "")) in FOOTER:
			next = _stops[0] if _stops[0] != _lever else _close
	next.grab_focus()


func _build_book(card: VBoxContainer) -> void:
	for said: String in ChetCase.notebook(GameState.chet_state):
		_text(card, said)


## What there is to do now.
func _build_step(card: VBoxContainer, stage: String) -> void:
	var state: Dictionary = GameState.chet_state
	match stage:
		"ready":
			_text(card, line("ui_offer"))
			_text(card, line("ui_offer_ask"))
			_button(card, "hear", line("ui_hear"))
		"heard":
			_text(card, line("ui_guess"))
			_text(card, line("ui_no_rush"))
			for thing: String in ChetCase.SIZES:
				if not state.guesses.has(thing):
					_button(card, "guess:" + thing, line("ui_ask_guess") % line("names/" + thing))
		"guessed":
			_text(card, line("ui_name"), BODY)
			for answer: String in ChetCase.NAMES:
				var said: String = line("ui_" + answer)
				_button(card, "name:" + answer, said % ChetCase.say_factor(state) if answer == ChetCase.RIGHT_NAME else said)
		"named":
			var kilos: String = SP811.integer(int(ChetCase.num("DRUM_KG_GUESS")))
			_text(card, line("ui_use") % kilos)
			_text(card, line("ui_use_ask"), BODY)
			_button(card, "use:liters", line("ui_liters") % ChetCase.say_factor(state))
			_button(card, "use:kilos", line("ui_kilos") % [kilos, ChetCase.say_factor(state)])
			_button(card, "use:both", line("ui_both"))
		"used", "judged", "measured":
			if stage != "used" and ChetCase.outlook(state).verdict != ChetCase.YES:
				_text(card, line("ui_better"))
				if state.measured <= 0.0:
					_button(card, "measure", line("ui_measure"))
				if not state.notch:
					_button(card, "notch", line("ui_notch"))
			_text(card, line("ui_judge"), BODY)
			var answers: HBoxContainer
			for i: int in ChetCase.ANSWERS.size():
				if i % 2 == 0:
					answers = _row(card)
				_button(answers, "judge:" + ChetCase.ANSWERS[i], line("ui_" + ChetCase.ANSWERS[i]))
		"home":
			_text(card, line("ui_home"))
			_button(card, "hear", line("ui_back"))
		"done":
			_text(card, line("ui_done" if CertaintyCase.stage_of(GameState) == "" else "ui_done_called"))
			# Part 2: his hut (slice 437). The notebook, once it is over or someone else is on shift.
			if GameState.hut_stage != "":
				_button(card, "hut", HutUI.radio_caption())


# --- Doing --------------------------------------------------------------------------

## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			return button
	return null


## Lock the jobs while the host answers.
func _job(key: String) -> void:
	if _busy or _closing or button_for(key) == null:
		return
	if key == "hut":
		_open_hut()
		return
	var parts: PackedStringArray = key.split(":")
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var answer: Variant
	match parts[0]:
		"hear":
			answer = await FarmCommands.request(&"chet_hear", [])
		"guess":
			answer = await FarmCommands.request(&"chet_guess", [parts[1]])
		"name":
			answer = await FarmCommands.request(&"chet_name", [parts[1]])
		"use":
			answer = await FarmCommands.request(&"chet_use", [parts[1]])
		"judge":
			answer = await FarmCommands.request(&"chet_judge", [parts[1]])
		"measure":
			answer = await FarmCommands.request(&"chet_measure", [])
		"notch":
			answer = await FarmCommands.request(&"chet_notch", [])
		"lever":
			answer = await FarmCommands.request(&"chet_lever", [])
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	_refresh()


## The hut takes this screen's place, and gives the focus back to where it was before both.
func _open_hut() -> void:
	var from: Node = get_parent()
	_closing = true
	from.remove_child(self)
	queue_free()
	HutUI.open_for(from)


func _changed() -> void:
	if not _busy:
		_refresh()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


# --- Keys and pad -------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var direction: int = 0
	for back: StringName in [&"ui_up", &"ui_left", &"ui_focus_prev"]:
		if event.is_action_pressed(back):
			direction = -1
	for ahead: StringName in [&"ui_down", &"ui_right", &"ui_focus_next"]:
		if direction == 0 and event.is_action_pressed(ahead):
			direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
