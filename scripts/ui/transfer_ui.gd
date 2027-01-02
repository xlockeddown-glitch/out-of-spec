class_name TransferUI
extends CanvasLayer
## The tray by the calibration bench (Form T-4): the form to countersign, then the thermometer
## taken as found, then the night bench. It shows the shared state only, and every job is a command
## to the host. A sheet of the paper pages (PaperTheme). Sizes and colors are [PLACEHOLDER].

const GROUP: StringName = &"transfer_screen"
const INK := PaperTheme.INK
const BODY: int = 24
const SMALL: int = 22
const HEADING: int = 34
## The night bench lists this many at once; the rest wait their turn.
const ROWS: int = 6

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _panel := PanelContainer.new()
var _page := VBoxContainer.new()
var _message: Label = PlanBoardUI._label("", PaperTheme.WARN, SMALL)
var _stops: Array[Button] = []
var _close: Button
var _stage: String = ""


static func line(key: String) -> String:
	return TransferCase.line(key)


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or GameState.transfer_stage in ["", "arrived"]:
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(TransferUI.new())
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
	shade.theme = PaperTheme.theme()
	add_child(shade)
	_panel.theme_type_variation = ScopeTheme.SHELL
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	_page.add_theme_constant_override(&"separation", 10)
	column.add_child(_page)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_message.custom_minimum_size = Vector2(640, 94)  # Three lines, so a long reply moves nothing.
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close.set_meta(&"station_key", "close")
	PaperTheme.tint(_close, PaperTheme.PEACH)
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.transfer_changed.connect(_changed)
	GameState.calibration_recorded.connect(_changed.unbind(1))
	_fit()
	_refresh()


func _fit() -> void:
	_panel.custom_minimum_size.x = minf(get_viewport().get_visible_rect().size.x, 1144.0) - 24.0


static func _opening() -> String:
	var mine: bool = GameState.local_player_id in GameState.transfer_state.get("signed", [])
	return { "draft": line("ui_waiting_on" if mine else "ui_draft"), "signed": line("ui_signed"), "case": line("ui_case_first") }.get(GameState.transfer_stage, "")


# --- Building -----------------------------------------------------------------

func _card(title: String, picture: StringName, color: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", PaperTheme.pastel_box(color))
	_page.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	var heading: Label = PaperTheme.heading(title, picture, color)
	heading.add_theme_font_size_override(&"font_size", HEADING)
	column.add_child(heading)
	return column


func _text(parent: Control, words: String, size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(words), color, size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	parent.add_child(row)
	return row


func _button(parent: Control, key: String, caption: String) -> Button:
	var button: Button = PlanBoardUI._button(PlayerText.glue(caption))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = 48
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta(&"station_key", key)
	button.pressed.connect(_job.bind(key))
	parent.add_child(button)
	_stops.append(button)
	return button


## Draws the page afresh from the state. Focus stays on the same job, or the one in its place.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var stage: String = GameState.transfer_stage
	if stage in ["", "arrived"]:
		close()
		return
	var index: int = -1 if stage != _stage else PadPlace.button_index(_stops, get_viewport().gui_get_focus_owner())
	var was: String = str(_stops[index].get_meta(&"station_key", "")) if index >= 0 else ""
	_stops.clear()
	for child: Node in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	match stage:
		"draft", "signed":
			_build_form(stage)
		"case", "certified":
			_build_case(stage)
		"resident":
			_build_night()
	_stops.append(_close)
	if stage != _stage:
		_stage = stage
		_message.text = PlayerText.glue(_opening())
	var next: Button = button_for(was)
	(next if next != null else _stops[clampi(index, 0, _stops.size() - 1)]).grab_focus()


func _build_form(stage: String) -> void:
	var card: VBoxContainer = _card(line("ui_form"), &"letter", PaperTheme.LILAC)
	_text(card, line("ui_form_body"))
	_text(card, line("ui_reason_note"), SMALL, PaperTheme.MUTED)
	var signed: Array = GameState.transfer_state.signed
	_text(card, line("ui_signatory") % (line("ui_blank") if signed.is_empty() else _names(signed)), BODY)
	if stage == "signed":
		return
	var left: Array[String] = TransferCase.unsigned(GameState)
	if not signed.is_empty() and not left.is_empty():
		_text(card, line("ui_waiting") % _names(left))
	if GameState.local_player_id not in signed:
		FieldPanel.set_primary(_button(card, "sign", line("ui_sign")))


static func _names(ids: Array) -> String:
	return ", ".join(ids.map(func(id: String) -> String: return CoopUI.player_name(id)))


func _build_case(stage: String) -> void:
	var state: Dictionary = GameState.transfer_state
	var card: VBoxContainer = _card(line("ui_case"), &"thermometer", PaperTheme.PEACH)
	var mpe: String = SP811.number(TransferCase.num("MPE"), 2)
	_text(card, line("ui_case_body") % [SP811.number(TransferCase.num("RES"), 2), mpe,
		SP811.number(TransferCase.num("YEARS"), 0), SP811.number(TransferCase.point_value("gallium"), 4)])
	var work: VBoxContainer = _card(line("ui_points"), &"lens", PaperTheme.BLUE)
	for point: String in TransferCase.POINTS:
		if state.reads.has(point):
			_text(work, row_text(point, state.reads[point]))
		else:
			_button(work, "read:" + point, line("ui_read_" + point) % [_value(point), Shuttle.span_text(TransferCase.num("HOURS"))])
	if stage == "case" and (state.reads as Dictionary).size() < TransferCase.POINTS.size():
		_button(work, "adjust", line("ui_adjust"))
		return
	var found: Dictionary = TransferCase.verdict(state)
	_text(work, line("ui_limit") % [mpe, SP811.number(found.limit, 3), SP811.number(found.tur, 1)])
	if stage == "certified":
		_text(work, "%s %s" % [line("ui_say"), line("ui_in")], BODY)
		_text(work, line("ui_record") % SP811.number(TransferCase.num("YEARS"), 0))
		return
	_text(work, line("ui_say"), BODY)
	var answers: HBoxContainer = _row(work)
	for answer: String in TransferCase.CALLS:
		_button(answers, "call:" + answer, line("ui_" + answer))


static func _value(point: String) -> String:
	return SP811.number(TransferCase.point_value(point), 2 if point == "ice" else 4)


static func row_text(point: String, reading: float) -> String:
	return line("ui_row_" + point) % [_value(point), SP811.number(reading, 2),
		SP811.signed(TransferCase.error_of(point, reading), 3), SP811.number(TransferCase.uncertainty(point), 3),
		SP811.number(CalUncertainty.coverage_factor(), 0)]


func _build_night() -> void:
	var card: VBoxContainer = _card(line("ui_night"), &"moon", PaperTheme.LILAC)
	_text(card, line("ui_night_body"))
	var tonight: String = GameState.transfer_state.tonight
	if tonight != "":
		_text(card, line("ui_night_out") % GameState.instrument_name(tonight, true), BODY)
		_button(card, "leave:", line("ui_take_back"))
	var waiting: Array[String] = TransferCase.overdue(GameState)
	waiting.erase(tonight)
	if waiting.is_empty() and tonight == "":
		_text(card, line("ui_night_none"))
	# What can't be done tonight says why, once, and takes no row.
	var me: String = GameState.local_player_id
	var held: Array[String] = waiting.filter(func(id: String) -> bool: return TransferCase.night_problem(GameState, id, me) != "")
	waiting = waiting.filter(func(id: String) -> bool: return id not in held)
	if not held.is_empty():
		_text(card, line("ui_night_held") % [GameState.instrument_name(held[0], true), TransferCase.night_problem(GameState, held[0], me)], SMALL, PaperTheme.MUTED)
	for id: String in waiting.slice(0, ROWS):
		_button(card, "leave:" + id, line("ui_night_row") % [GameState.instrument_name(id, true),
			GameState.get_sensor(id).overdue_words(GameClock.get_day_index())])


# --- Doing --------------------------------------------------------------------

## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			return button
	return null


## Locks the jobs while the host answers.
func _job(key: String) -> void:
	if _busy or _closing or button_for(key) == null:
		return
	var job: String = key.get_slice(":", 0)
	if job == "adjust":
		_message.text = PlayerText.glue(line("adjust_first"))
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var given: String = key.trim_prefix(job + ":")
	var answer: Variant
	match job:
		"sign":
			answer = await FarmCommands.request(&"transfer_sign", [])
		"read":
			answer = await FarmCommands.request(&"transfer_read", [given])
		"call":
			answer = await FarmCommands.request(&"transfer_call", [given])
		"leave":
			answer = await FarmCommands.request(&"transfer_leave_out", [given])
	if _closing or not is_inside_tree():
		return
	_busy = false
	_refresh()
	_message.text = PlayerText.glue(WellUI.said_by(answer))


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


# --- Keys and pad -------------------------------------------------------------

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
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var direction: int = 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
