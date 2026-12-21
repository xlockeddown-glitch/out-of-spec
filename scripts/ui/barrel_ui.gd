class_name BarrelUI
extends CanvasLayer
## First Barrel (slice 385). The screen sees the tank scale, never the true mass
## or the span error. Left and right turn the screw against the stamped weight.
## Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"barrel_screen"
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _panel: PanelContainer = PanelContainer.new()
var _dial: PressureDial = PressureDial.new()
var _reading: Label
var _test: PanelContainer
var _weight: Label
var _notch: Label
var _pump: Label
var _terms: Label
var _checked: Label
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Button] = []
var _close: Button
## The last view shown (tests read it).
var shown: Dictionary = {}


static func line(key: String) -> String:
	return BarrelCase.line(key)


static func reach_problem(slack: float = 0.0) -> String:
	if BarrelCase.stage_of(GameState) == "":
		return line("need_well")
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not at.is_finite():
		return line("on_foot")
	if at.distance_to(WellUI.spot()) > WellRig.REACH_M + slack:
		return line("too_far")
	return ""


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var screen: BarrelUI = BarrelUI.new()
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(screen)
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	var body: HBoxContainer = _row(column)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 18)
	var face: VBoxContainer = VBoxContainer.new()
	face.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(face)
	_text(face, line("ui_title"), 32, ScopeTheme.INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dial.name = "Dial"
	_dial.unit = line("ui_kg")
	_dial.full_scale = BarrelSite.FULL_SCALE_KG
	_dial.major = 100.0
	_dial.minor = 10.0
	face.add_child(_dial)
	_reading = _text(face, "", 28, ScopeTheme.INK)
	_reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(face, "setup")
	var side: VBoxContainer = VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override(&"separation", 12)
	body.add_child(side)
	var test: VBoxContainer = _card(side, "ui_test")
	_test = test.get_parent()
	_weight = _text(test)
	_notch = _text(test)
	var screw: HBoxContainer = _row(test)
	_button(screw, "weight")
	_button(screw, "span_down")
	_button(screw, "span_up")
	var pump: VBoxContainer = _card(side, "ui_pump")
	_pump = _text(pump)
	var jobs: HBoxContainer = _row(pump)
	_button(jobs, "pump")
	_button(jobs, "wait")
	_button(jobs, "drain")
	var office: VBoxContainer = _card(side, "ui_office")
	_terms = _text(office)
	_checked = _text(office)
	_button(office, "sell")
	var footer: HBoxContainer = _row(column)
	_message.custom_minimum_size.x = 900.0  # Leave room to wrap replies before the first layout.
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
	GameState.barrel_changed.connect(_changed)
	GameState.well_changed.connect(_changed)
	_fit()
	_refresh()


func _fit() -> void:
	var extent: Vector2 = get_viewport().get_visible_rect().size
	var size: Vector2 = extent.min(Vector2(1424, 884)) - Vector2.ONE * 24
	_dial.custom_minimum_size = Vector2.ONE * clampf(size.y - 260.0, 420.0, 540.0)
	_panel.custom_minimum_size = size


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	parent.add_child(row)
	return row


func _card(parent: Control, title: String) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 14))
	parent.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	panel.add_child(column)
	_text(column, line(title), 26)
	return column


func _text(parent: Control, said: String = "", size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String) -> void:
	var button: Button = PlanBoardUI._button(line("ui_" + key))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.custom_minimum_size.y = 56
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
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


## Keep the same controls as the pump ticks. Only move focus if its job went away.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var view: Dictionary = BarrelCase.view(GameState)
	if view.stage == "" or (view.stage == "capped" and shown.get("stage", "capped") != "capped"):
		close()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var index: int = _stops.find(focused)
	shown = view
	var kg: float = view.reads + view.weight_reads
	_dial.set_reading(kg, view.good_lo, view.good_hi)
	_reading.text = line("ui_reading") % SP811.number(kg, 1 if view.weight else 0)
	_test.visible = view.stage == "set"
	var stamp: String = SP811.number(view.weight_kg, 0)
	_weight.text = line("ui_hanging") % [stamp, SP811.number(view.weight_reads, 1)] if view.weight else line("ui_stamp") % stamp
	_notch.visible = view.weight
	_notch.text = line("ui_span") % SP811.number(view.span, 0)
	_pump.text = line("ui_running" if view.pumping else "ui_stopped") % [SP811.number(view.reads, 0), SP811.number(view.full_kg, 0)]
	_terms.text = line("ui_terms") % [SP811.number(view.good_lo, 0), SP811.number(view.good_hi, 0), SP811.number(BarrelCase.num("PAY_PER_KG"), 2)]
	_checked.text = line("ui_checked") % [SP811.number(view.checked, 0), SP811.number(view.checked_reads, 0)] if view.checked_reads > 0 else line("ui_unchecked")
	if view.stage == "sold":
		_message.text = line("sold") % [SP811.number(view.checked, 0), SP811.number(view.paid, 0)]
	elif view.stage == "capped" and _message.text == "":
		_message.text = line("ui_capped")
	_buttons.weight.text = line("ui_lift" if view.weight else "ui_hang")
	_buttons.pump.text = line("ui_stop" if view.pumping else "ui_start")
	_stops.clear()
	for key: String in _buttons:
		var button: Button = _buttons[key]
		var span: bool = key in ["span_down", "span_up"]
		var job: String = "span" if span else key
		button.visible = view.stage == "capped" if key == "setup" else view.stage == "set" and (not span or view.weight)
		button.disabled = job not in view.legal or (key == "span_down" and view.span <= -view.span_max) or (key == "span_up" and view.span >= view.span_max)
		if button.visible and not button.disabled:
			_stops.append(button)
	_stops.append(_close)
	if focused not in _stops:
		_stops[clampi(index, 0, _stops.size() - 1)].grab_focus()


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			return button
	return null


## Lock the jobs while the host answers. Read the guard here, as the pump
## may have moved the scale since the button was put on the screen.
func _job(key: String) -> void:
	if _busy or _closing or button_for(key) == null:
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var view: Dictionary = BarrelCase.view(GameState)
	var seen: Array = [view.reads, view.span, view.weight, view.pumping]
	var answer: Variant
	match key:
		"setup":
			answer = await FarmCommands.request(&"barrel_setup", [])
		"weight":
			answer = await FarmCommands.request(&"barrel_weight", [not view.weight] + seen)
		"span_down", "span_up":
			var notch: int = view.span + (-1 if key == "span_down" else 1)
			answer = await FarmCommands.request(&"barrel_span", [notch] + seen)
		"pump":
			answer = await FarmCommands.request(&"barrel_pump", [not view.pumping] + seen)
		"wait":
			answer = await FarmCommands.request(&"barrel_wait", [])
		"drain":
			answer = await FarmCommands.request(&"barrel_drain", seen)
		"sell":
			answer = await FarmCommands.request(&"barrel_sell", seen)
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
	if event.is_action_pressed(&"ui_left"):
		_job("span_down")
		return
	if event.is_action_pressed(&"ui_right"):
		_job("span_up")
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var direction: int = 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
