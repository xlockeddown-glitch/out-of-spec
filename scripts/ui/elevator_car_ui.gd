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


static func open_for(scene: WalkAreaScene) -> void:
	if not QuestsUI.other_panel_open(scene.get_tree()):
		scene.add_child(ElevatorCarUI.new())


func _ready() -> void:
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = QuietUI.SHADE
	shade.theme = ScopeTheme.theme()
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(Color("#243337"), ScopeTheme.ENAMEL_LIP, 3, 12, 18))
	panel.custom_minimum_size.x = 420
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label(ElevatorCar.line("title"), ScopeTheme.INK, 32))
	for place: String in ElevatorCase.PLACES:
		var row := HBoxContainer.new()
		column.add_child(row)
		var slot := ColorRect.new()
		slot.color = ScopeTheme.AMBER if place != ElevatorCase.LOBBY else Color.TRANSPARENT
		slot.custom_minimum_size = Vector2(24, 5)
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(slot)
		var button: Button = PlanBoardUI._button(str(DataManager.get_value(ElevatorCase.TABLE, "names/" + place, "")))
		button.theme_type_variation = ScopeTheme.PHONE_KEY
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 43
		button.pressed.connect(_ask.bind(place))
		row.add_child(button)
		_buttons[place] = button
	_message = PlanBoardUI._label("", ScopeTheme.AMBER, 22)
	_message.custom_minimum_size.y = 72
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(_message)
	var close: Button = PlanBoardUI._button(ElevatorCar.line("close"))
	close.pressed.connect(queue_free)
	column.add_child(close)
	GameState.elevator_changed.connect(_changed)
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
	_buttons[ElevatorCase.TOP].text = str(DataManager.get_value(ElevatorCase.TABLE, "names/top", "")) if counted else ""
	_message.text = PlayerText.glue(ElevatorCar.line("not_yet" if counted else "locked")) if _locked else ""
	_wait(_busy)


func _wait(busy: bool) -> void:
	_busy = busy
	for place: String in _buttons:
		_buttons[place].disabled = busy or (place == ElevatorCase.TOP and _dead)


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


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
