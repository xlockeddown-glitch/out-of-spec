class_name ShortUI
extends CanvasLayer
## Short Measure (slice 407): two scales, one sticker and what to do about it. It shows only the
## shared state; every job is a command to the host. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"short_screen"
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _panel := PanelContainer.new()
var _bram: Label
var _print: Label
var _sticker: Label
var _gaps: Dictionary[String, Label] = {}
var _uncertainty: Label
var _fault: PanelContainer
var _end: PanelContainer
var _paid: Label
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Button] = []
var _close: Button
## The last view shown (tests read it).
var shown: Dictionary = {}


static func line(key: String) -> String:
	return ShortCase.line(key)


static func reach_problem(slack: float = 0.0) -> String:
	if GameState.short_stage == "":
		return line("not_ready")
	return ShortCase.reach_problem(GameState, GameState.local_player_id, slack)


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(ShortUI.new())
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
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 16)
	column.add_child(body)
	_build_words(body)
	_build_work(body)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_message.custom_minimum_size = Vector2(900, 62)  # Two lines, so a long reply moves nothing.
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.set_meta(&"station_key", "close")
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.short_changed.connect(_changed)
	GameClock.day_started.connect(_changed.unbind(1))
	GameState.marmalade_changed.connect(_changed)  # A guest hears of the new day this way.
	_fit()
	_refresh()


## Bram and the sticker.
func _build_words(body: HBoxContainer) -> void:
	var left: VBoxContainer = _column(body, 12)
	left.custom_minimum_size.x = 440
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	var bram: VBoxContainer = _card(left, line("ui_bram"))
	_bram = _text(bram)
	_button(bram, "hear", line("ui_ask") % _kg(ShortCase.reads("bnh", ShortCase.load_kg("full"))))
	_text(bram, line("ui_rack"))
	var sticker: VBoxContainer = _card(left, line("ui_sticker"))
	_sticker = _text(sticker)
	_print = _text(sticker)
	_button(sticker, "read", line("ui_read"))


## The two scales, then the answer, then what to do with it.
func _build_work(body: HBoxContainer) -> void:
	var right: VBoxContainer = _column(body, 12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	var scales: VBoxContainer = _card(right, line("ui_scales"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 6)
	scales.add_child(grid)
	for head: String in ["", line("ui_own"), line("ui_bnh"), line("ui_gap")]:
		_cell(grid, head)
	for load_id: String in ShortCase.LOADS:
		var what: String = line("ui_" + load_id)
		_cell(grid, what % _kg(ShortCase.load_kg("check")) if load_id == "check" else what)
		for scale: String in ShortCase.SCALES:
			_button(grid, scale + ":" + load_id, line("ui_weigh"))
		_gaps[load_id] = _cell(grid, "")
	_uncertainty = _text(scales, line("ui_uncertainty") % _kg(ShortCase.gap_u()))
	var fault: VBoxContainer = _card(right, line("ui_fault"))
	_fault = fault.get_parent()
	var answers := GridContainer.new()
	answers.columns = 2
	answers.add_theme_constant_override(&"h_separation", 10)
	answers.add_theme_constant_override(&"v_separation", 6)
	fault.add_child(answers)
	for id: String in ShortCase.FAULTS:
		var said: String = line("ui_forged" if id == "sticker" else "ui_" + id)
		_button(answers, "name:" + id, said % _kg(ShortCase.gap("full")) if id == "fixed" else said)
	var ending: VBoxContainer = _card(right, line("ui_end"))
	_end = ending.get_parent()
	_paid = _text(ending)
	for way: String in ShortCase.ENDINGS:
		_button(ending, "settle:" + way, line("ui_" + way))
		_buttons["settle:" + way].set_meta(&"note", _text(ending, line("ui_%s_note" % way)))


func _fit() -> void:
	_panel.custom_minimum_size = get_viewport().get_visible_rect().size.min(Vector2(1424, 884)) - Vector2.ONE * 24


static func _kg(value: float) -> String:
	return SP811.number(value, 0)


func _column(parent: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", gap)
	parent.add_child(column)
	return column


func _card(parent: Control, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 12))
	parent.add_child(panel)
	var column: VBoxContainer = _column(panel, 6)
	_text(column, title, 26)
	return column


func _text(parent: Control, said: String = "", size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _cell(parent: Control, said: String) -> Label:
	var label: Label = _text(parent, said)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


func _button(parent: Control, key: String, caption: String) -> void:
	var button: Button = PlanBoardUI._button(PlayerText.glue(caption))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", INK)
	button.set_meta(&"station_key", key)
	button.pressed.connect(_job.bind(key))
	parent.add_child(button)
	_buttons[key] = button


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


## Keep the same controls as the state moves on. Only move focus if its job went away.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var view: Dictionary = ShortCase.view(GameState)
	if view.stage == "":
		close()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var index: int = PadPlace.button_index(_stops, focused)
	shown = view
	_bram.text = PlayerText.glue(line("heard" if view.heard else "heard_again"))
	_sticker.text = PlayerText.glue(line("ui_sticker_new") % ["0", _kg(ShortCase.num("CAL_KG"))] if view.ending == "vance" else line("ui_sticker_old"))
	_print.visible = view.read
	_print.text = PlayerText.glue(line("small_print") % _kg(ShortCase.num("CAL_KG")))
	for load_id: String in ShortCase.LOADS:
		var both: bool = load_id in view.own and load_id in view.bnh
		_gaps[load_id].text = PlayerText.glue(line("ui_kg") % _kg(ShortCase.gap(load_id))) if both else line("ui_none")
	_uncertainty.visible = ShortCase.has_loads(view)
	_fault.visible = not view.fault and ShortCase.name_problem(view) == ""
	_end.visible = view.fault
	_paid.visible = view.ending != ""
	_paid.text = PlayerText.glue(line("ui_paid") if view.bench else line("ui_waiting") % _kg(ShortCase.gap("full")))
	_stops.clear()
	for key: String in _buttons:
		var button: Button = _buttons[key]
		_show_button(key, button, view)
		if button.is_visible_in_tree() and not button.disabled:
			_stops.append(button)
	_stops.append(_close)
	if focused not in _stops:
		_stops[clampi(index, 0, _stops.size() - 1)].grab_focus()


func _show_button(key: String, button: Button, view: Dictionary) -> void:
	var parts: PackedStringArray = key.split(":")
	match parts[0]:
		"hear":
			button.visible = not view.heard
			button.disabled = false
		"read":
			button.visible = view.heard and not view.read
			button.disabled = false
		"settle":
			button.visible = view.ending == ""
			button.disabled = false
			(button.get_meta(&"note") as Label).visible = button.visible
		"name":
			button.disabled = false
		_:
			var done: bool = parts[1] in view[parts[0]]
			button.text = PlayerText.glue(line("ui_kg") % _kg(ShortCase.reads(parts[0], ShortCase.load_kg(parts[1])))) if done else line("ui_weigh")
			button.disabled = done or not view.heard or (parts[0] == "own" and parts[1] != "check" and "check" not in view.own)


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
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var parts: PackedStringArray = key.split(":")
	var answer: Variant
	match parts[0]:
		"hear":
			answer = await FarmCommands.request(&"short_hear", [])
		"read":
			answer = await FarmCommands.request(&"short_read", [])
		"name":
			answer = await FarmCommands.request(&"short_name", [parts[1]])
		"settle":
			answer = await FarmCommands.request(&"short_settle", [parts[1]])
		_:
			answer = await FarmCommands.request(&"short_weigh", [parts[0], parts[1]])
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
