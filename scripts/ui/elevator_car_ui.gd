class_name ElevatorCarUI
extends CanvasLayer
## The lobby is the lever's rest. Only the six stops above it have notches.

var _blocked_before: bool
var _focus_before: Control
var _buttons: Dictionary[String, Button] = {}
var _message: Label
var _busy: bool = false
var _locked: bool
## The sixth notch before the count: it has no name and nothing to say.
var _dead: bool
var _scene: WalkAreaScene
var _panel: PanelContainer
## The notches, and in their place what Merritt said (slice 538a).
var _stops: VBoxContainer
var _said: VBoxContainer
var _said_key: Button
var _lever_line: Label
var _doze: Button
var _close: Button
## One night to a page: alone the answer is back before a second press.
var _dozed: bool = false


## The room may hand over the stool's line, but the page works it out itself: it changes with the hour.
static func open_for(scene: WalkAreaScene, _said_at_open: String = "") -> void:
	if not QuestsUI.other_panel_open(scene.get_tree()):
		var page := ElevatorCarUI.new()
		page._scene = scene
		scene.add_child(page)


func _ready() -> void:
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = QuietUI.SHADE
	shade.theme = PaperTheme.theme()
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", PaperTheme.sheet(18))
	panel.custom_minimum_size.x = 420
	center.add_child(panel)
	_panel = panel
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	panel.add_child(column)
	column.add_child(PaperTheme.head(PlanBoardUI._label(ElevatorCar.line("title"), PaperTheme.TITLE_INK, 32), &"panel", PaperTheme.BLUE))
	_stops = VBoxContainer.new()
	_stops.add_theme_constant_override(&"separation", 6)
	column.add_child(_stops)
	for place: String in ElevatorCase.PLACES:
		var row := HBoxContainer.new()
		_stops.add_child(row)
		var slot := ColorRect.new()
		slot.color = NotebookPaper.CLOTH if place != ElevatorCase.LOBBY else Color.TRANSPARENT
		slot.custom_minimum_size = Vector2(24, 5)
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(slot)
		var button: Button = PlanBoardUI._button(ElevatorCase.floor_name(place))
		button.theme_type_variation = ScopeTheme.PHONE_KEY
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 43
		button.pressed.connect(_ask.bind(place))
		row.add_child(button)
		_buttons[place] = button
	_message = PlanBoardUI._label("", PaperTheme.WARN, 22)
	_message.custom_minimum_size.y = 72
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stops.add_child(_message)
	_lever_line = PlanBoardUI._label("", PaperTheme.INK, 22)
	_stops.add_child(_lever_line)
	_doze = PlanBoardUI._button(ElevatorTop.line("doze"))
	_doze.custom_minimum_size.y = 43
	_doze.pressed.connect(_doze_off)
	_stops.add_child(_doze)
	_said = VBoxContainer.new()
	_said.add_theme_constant_override(&"separation", 10)
	_said.visible = false
	column.add_child(_said)
	for words: String in ElevatorTop.said():
		_said.add_child(PlanBoardUI._label(PlayerText.glue(words), PaperTheme.INK, 22))
	_said_key = PlanBoardUI._button(ElevatorTop.line("said_title"))
	_said_key.pressed.connect(_turn_said)
	column.add_child(_said_key)
	_close = PlanBoardUI._button(ElevatorCar.line("close"))
	_close.pressed.connect(queue_free)
	column.add_child(_close)
	GameState.elevator_changed.connect(_changed)
	GameClock.time_advanced.connect(_show_stool.unbind(1))
	GameClock.guest_time_shown.connect(_show_stool)
	_changed()
	_buttons[ElevatorCase.LOBBY].grab_focus()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func _changed() -> void:
	if ElevatorCar.moving(GameState.elevator_state.car, GameClock.elapsed_days) or not ElevatorCar.runs(GameState.elevator_state):
		queue_free()
		return
	_locked = not ElevatorCar.top_open(GameState.elevator_state)
	# A counted stop has its name, and can be pressed: the host's refusal is Merritt's.
	var counted: bool = ElevatorCar.counted(GameState.elevator_state)
	_dead = not counted
	_buttons[ElevatorCase.SWAP_AT].text = ElevatorCase.floor_name(ElevatorCase.SWAP_AT)
	_buttons[ElevatorCase.TOP].text = ElevatorCase.floor_name(ElevatorCase.TOP) if counted else ""
	_message.text = PlayerText.glue(ElevatorCar.line("not_yet" if counted else "locked")) if _locked else ""
	var offered: bool = ElevatorTop.offered(GameState)
	_show_stool()
	_lever_line.visible = offered
	_doze.visible = offered
	_said_key.visible = GameState.elevator_state.stage == ElevatorCase.TOP
	_wait(_busy)


func _show_stool() -> void:
	var music: bool = ElevatorLasts.music(GameState.elevator_state, GameClock.get_hour())
	_lever_line.text = PlayerText.glue(ElevatorLasts.line("stool") if music else ElevatorTop.line("lever"))


func _wait(busy: bool) -> void:
	_busy = busy
	# A dozer gets up by E: a pulled notch would get them up and drive off besides.
	var asleep: bool = _dozed or GameState.local_player_id in CoopBeds.in_bed
	for place: String in _buttons:
		_buttons[place].disabled = busy or asleep or (place == ElevatorCase.TOP and _dead)
	_doze.disabled = busy or asleep


func _ask(place: String) -> void:
	if _busy or is_queued_for_deletion() or _buttons[place].disabled:
		return
	_wait(true)
	var answer: Variant = await FarmCommands.request(&"elevator_go", [place])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if answer is Dictionary and answer.get("ok", false):
		queue_free()
		return
	_wait(false)
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	_buttons[place].grab_focus()


func _doze_off() -> void:
	if _busy or _doze.disabled or is_queued_for_deletion():
		return
	_wait(true)
	var answer: Variant = await _scene.request_doze()
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_dozed = answer is Dictionary and answer.get("ok", false)
	_wait(false)
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	if _dozed:
		_close.grab_focus()
		if _scene._asleep_in_car():
			_message.text = _scene._asleep_line()
	else:
		_doze.grab_focus()


func _turn_said() -> void:
	_said.visible = not _said.visible
	_stops.visible = not _said.visible
	_panel.custom_minimum_size.x = 820 if _said.visible else 420
	_said_key.text = ElevatorTop.line("back" if _said.visible else "said_title")


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	# The pad's A is also interact. A repeat goes to Close, never Get up.
	if _dozed and event is InputEventKey and event.is_action_pressed(&"interact") and _scene._asleep_in_car():
		queue_free()
		_scene.use_nearest()
