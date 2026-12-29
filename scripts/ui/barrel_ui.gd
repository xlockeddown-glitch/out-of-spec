class_name BarrelUI
extends CanvasLayer
## First Barrel and repeat runs (slices 385, 394). Only shared readings and
## the last sold drum's sheet appear here. Left/right turn the valve or span.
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
var _face := VBoxContainer.new()
var _side := VBoxContainer.new()
var _title: Label
var _pump_card: PanelContainer
var _office: PanelContainer
var _well: PanelContainer
var _pressure := PressureDial.new()
var _valve: Label
var _reference: Label
var _drum: PanelContainer
var _status: Label
var _sheet: Label
var _repeat: bool = false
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
	_face.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(_face)
	_title = _text(_face, line("ui_title"), 32, ScopeTheme.INK)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dial.name = "Dial"
	_dial.unit = line("ui_kg")
	_dial.full_scale = BarrelSite.FULL_SCALE_KG
	_dial.major = 100.0
	_dial.minor = 10.0
	_face.add_child(_dial)
	_reading = _text(_face, "", 28, ScopeTheme.INK)
	_reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(_face, "setup")
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.alignment = BoxContainer.ALIGNMENT_CENTER
	_side.add_theme_constant_override(&"separation", 12)
	body.add_child(_side)
	var test: VBoxContainer = _card(_side, line("ui_test"))
	_test = test.get_parent()
	_weight = _text(test)
	_notch = _text(test)
	var screw: HBoxContainer = _row(test)
	_button(screw, "weight")
	_button(screw, "span_down")
	_button(screw, "span_up")
	var pump: VBoxContainer = _card(_side, line("ui_pump"))
	_pump_card = pump.get_parent()
	_pump = _text(pump)
	var jobs: HBoxContainer = _row(pump)
	_button(jobs, "pump")
	_button(jobs, "wait")
	_button(jobs, "drain")
	var office: VBoxContainer = _card(_side, line("ui_office"))
	_office = office.get_parent()
	_terms = _text(office)
	_checked = _text(office)
	_button(office, "sell")
	_build_repeat(body)
	_button(_side, "next", MarmaladeRun.line("ui_next"))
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
	GameState.marmalade_changed.connect(_changed)
	GameClock.day_started.connect(_changed.unbind(1))
	GameState.well_changed.connect(_changed)
	_fit()
	_refresh()


func _fit() -> void:
	var extent: Vector2 = get_viewport().get_visible_rect().size
	var size: Vector2 = extent.min(Vector2(1424, 884)) - Vector2.ONE * 24
	if _repeat:
		_dial.custom_minimum_size = Vector2.ONE * clampf(size.y - 556.0, 140.0, 320.0)
		_pressure.custom_minimum_size = Vector2.ONE * clampf(size.y - 526.0, 170.0, 285.0)
	else:
		_dial.custom_minimum_size = Vector2.ONE * clampf(size.y - 260.0, 420.0, 540.0)
	_panel.custom_minimum_size = size


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	parent.add_child(row)
	return row


func _card(parent: Control, title: String, compact: bool = false) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 10 if compact else 14))
	parent.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4 if compact else 6)
	panel.add_child(column)
	_text(column, title, 26)
	return column


func _text(parent: Control, said: String = "", size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String = "") -> void:
	var button: Button = PlanBoardUI._button(line("ui_" + key) if caption == "" else caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.custom_minimum_size.y = 56
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	button.set_meta(&"station_key", key)
	button.pressed.connect(_job.bind(key))
	parent.add_child(button)
	_buttons[key] = button


func _wrapped(parent: Control, said: String = "") -> Label:
	var label: Label = _text(parent, said)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _build_repeat(body: HBoxContainer) -> void:
	var well: VBoxContainer = _card(body, MarmaladeRun.line("ui_well"), true)
	_well = well.get_parent()
	body.move_child(_well, 0)
	_well.visible = false
	_well.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pressure.name = "WellDial"
	well.add_child(_pressure)
	_text(well, WellRig.line("ui_band") % [SP811.number(WellRig.band_lo(), 0), SP811.number(WellRig.band_hi(), 0)])
	_valve = _text(well)
	var valves: HBoxContainer = _row(well)
	for key: String in ["valve_down", "valve_up"]:
		_button(valves, key, WellRig.line("ui_" + key))
	_button(well, "listen", WellRig.line("ui_listen"))
	_reference = _text(well)
	_button(well, "check", WellRig.line("ui_check"))
	_button(well, "trim", WellRig.line("ui_trim"))
	var drum: VBoxContainer = _card(_side, MarmaladeRun.line("ui_drum"), true)
	_drum = drum.get_parent()
	_drum.visible = false
	_drum.custom_minimum_size.x = 330
	_status = _wrapped(drum)
	_button(drum, "seal", MarmaladeRun.line("ui_seal"))
	_wrapped(drum, MarmaladeRun.line("ui_prices") % [SP811.number(MarmaladeRun.num("PRICE_A"), 2),
		SP811.number(MarmaladeRun.num("PRICE_B"), 2), SP811.number(MarmaladeRun.num("PRICE_C"), 2)])
	_wrapped(drum, MarmaladeRun.limits())
	_sheet = _wrapped(drum)


## Keep the same tank controls and focus as the first sale unlocks repeat runs.
func _layout_repeat(active: bool) -> void:
	if _repeat == active:
		return
	_repeat = active
	var style: StyleBoxFlat = _panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	style.set_content_margin_all(10 if active else 18)
	_well.visible = active
	_drum.visible = active
	_office.visible = not active
	_title.visible = not active
	for card: PanelContainer in [_test, _pump_card]:
		card.reparent(_face if active else _side, false)
		if not active:
			_side.move_child(card, 0 if card == _test else 1)
	for key: String in _buttons:
		_buttons[key].custom_minimum_size.y = 44 if active else 56
		_buttons[key].add_theme_font_size_override(&"font_size", SMALL if active else BODY)
	_fit()


func _show_batch(batch: Dictionary, view: Dictionary) -> void:
	_pressure.set_reading(batch.dial, WellRig.band_lo(), WellRig.band_hi(), batch.ref)
	_valve.text = WellRig.line("ui_valve") % [str(batch.valve), str(WellRig.whole("VALVE_MAX"))]
	_reference.text = WellRig.line("ui_no_wd1") if not WellRig.owns_wd1(GameState) else ""
	if batch.ref >= 0:
		_reference.text = WellRig.line("ui_ref") % SP811.number(batch.ref, 1)
	_reference.visible = _reference.text != ""
	match batch.phase:
		"fill":
			_status.text = MarmaladeRun.line("ui_fill") % SP811.number(view.good_lo, 0)
		"drum":
			_status.text = MarmaladeRun.line("ui_pad" if batch.drum_at == "pad" else "ui_loaded") % SP811.number(batch.stamp, 0)
		"rest":
			_status.text = MarmaladeRun.line("rest") % str(batch.rest_day) if GameClock.get_day_index() < batch.rest_day else MarmaladeRun.line("ui_ready")
	_sheet.visible = not batch.sheet.is_empty()
	if _sheet.visible:
		_sheet.text = MarmaladeRun.line("ui_sheet") + "\n" + MarmaladeRun.sheet_line(batch.sheet)


func _show_button(key: String, button: Button, batch: Dictionary, view: Dictionary) -> void:
	var filling: bool = batch.get("phase") == "fill"
	var wd1: bool = WellRig.owns_wd1(GameState)
	match key:
		"next":
			button.visible = view.stage == "sold" or batch.get("phase") == "rest"
			button.disabled = GameClock.get_day_index() < batch.get("rest_day", 0)
		"valve_down", "valve_up", "listen", "check", "trim":
			button.visible = filling and (wd1 or key not in ["check", "trim"])
			button.disabled = not filling or (key == "trim" and batch.ref < 0.0) \
				or (key == "valve_down" and batch.valve <= 0) or (key == "valve_up" and batch.valve >= WellRig.whole("VALVE_MAX"))
		"seal":
			button.visible = filling
			button.disabled = view.pumping or view.weight or view.reads < view.good_lo
		_:
			var span: bool = key in ["span_down", "span_up"]
			var job: String = "span" if span else key
			button.visible = view.stage == "capped" if key == "setup" else view.stage == "set" and (not span or view.weight)
			if _repeat and (not filling or key == "sell"):
				button.visible = false
			button.disabled = job not in view.legal or (key == "span_down" and view.span <= -view.span_max) or (key == "span_up" and view.span >= view.span_max)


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
	var index: int = PadPlace.button_index(_stops, focused)
	shown = view
	var batch: Dictionary = GameState.marmalade_state
	_layout_repeat(not batch.is_empty())
	if _repeat:
		_show_batch(batch, view)
	var kg: float = view.reads + view.weight_reads
	_dial.set_reading(kg, view.good_lo, view.good_hi)
	_reading.text = line("ui_reading") % SP811.number(kg, 1 if view.weight else 0)
	_test.visible = view.stage == "set" and batch.get("phase", "fill") == "fill"
	_pump_card.visible = batch.get("phase", "fill") == "fill"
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
		_show_button(key, button, batch, view)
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
	var batch: Dictionary = GameState.marmalade_state
	var answer: Variant
	match key:
		"next":
			answer = await FarmCommands.request(&"marmalade_next", [])
		"valve_down", "valve_up":
			var to: int = batch.valve + (-1 if key == "valve_down" else 1)
			answer = await FarmCommands.request(&"marmalade_valve", [to, batch.round, batch.valve])
		"check":
			answer = await FarmCommands.request(&"marmalade_check", [batch.round, batch.valve])
		"trim":
			answer = await FarmCommands.request(&"marmalade_trim", [batch.round, batch.valve])
		"listen":
			answer = await FarmCommands.request(&"marmalade_listen", [batch.round, batch.valve])
		"seal":
			answer = await FarmCommands.request(&"marmalade_seal", [batch.round] + seen)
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
	if PlaytestNotes.is_typing() or (event is InputEventKey and event.physical_keycode == KEY_F11):
		return
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		var valve: bool = _repeat and (not shown.weight or (focused != null and _well.is_ancestor_of(focused)))
		_job(("valve" if valve else "span") + ("_down" if event.is_action_pressed(&"ui_left") else "_up"))
		return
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
