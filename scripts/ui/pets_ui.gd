class_name PetsUI
extends Control
## The player's companion roster. Available at home through the shortcut or Actions.

var _nearby_species: Callable
var _rows: VBoxContainer
var _status: Label
var _close_button: Button
var _blocked_before: bool
var _busy: bool


func _init(nearby_species: Callable = Callable()) -> void:
	_nearby_species = nearby_species


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# [PLACEHOLDER] Use the existing Actions panel's look and controller buttons.
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 420
	panel.add_theme_stylebox_override(&"panel", PlanBoardUI._panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	column.add_child(PlanBoardUI._label("Pets", SkillsUI.TEAL, 30))
	_rows = VBoxContainer.new()
	column.add_child(_rows)
	_status = PlanBoardUI._label("", SkillsUI.TEXT, 18)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	_close_button = PlanBoardUI._button("Close")
	_close_button.pressed.connect(_close)
	column.add_child(_close_button)
	GameState.pets_changed.connect(_on_pets_changed)
	hide()


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"open_pets"):
		if visible:
			_close()
			get_viewport().set_input_as_handled()
		elif GameState.pet_home_allowed(GameState.local_player_id) and not QuestsUI.other_panel_open(get_tree(), self):
			_blocked_before = RoverController.input_blocked
			RoverController.input_blocked = true
			_status.text = ""
			show()
			_refresh()
			_close_button.grab_focus()
			get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed(&"ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if visible:
		RoverController.input_blocked = _blocked_before


func _close() -> void:
	hide()
	RoverController.input_blocked = _blocked_before


func _on_pets_changed() -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	var place: Dictionary = PadPlace.note(_rows)
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var active := GameState.active_pet(GameState.local_player_id)
	var owned := GameState.owned_pets(GameState.local_player_id)
	if owned.is_empty():
		_rows.add_child(PlanBoardUI._label("No companions yet.", SkillsUI.DIM, 18))
	for id: String in owned:
		var label: String = Pets.species(id)["name"]
		if id == active:
			label += " (out)"
		_add_action("pet " + id, label, FarmCommands.request.bind(&"set_active_pet", [id]),
			"Companion selected.", id == active)
	if active != "":
		_add_action("away", "Put pet away", FarmCommands.request.bind(&"set_active_pet", [""]),
			"Companion put away.")
		_add_action("stroke", "Pet companion", FarmCommands.request.bind(&"pet_companion"),
			str(Pets.species(active)["speech"][0]))
	var enabled := GameState.pet_help_enabled(GameState.local_player_id)
	_add_action("help", "Disable pet help" if enabled else "Enable pet help",
		FarmCommands.request.bind(&"set_pet_help", [not enabled]), "Pet help updated.")
	if enabled and Pets.species(active).has("help_id"):
		_add_action("hint", "Ask for a hint", FarmCommands.request.bind(&"ask_pet_help"),
			"Your companion's hint is on the phone.")
	var nearby: String = _nearby_species.call() if _nearby_species.is_valid() else ""
	if nearby != "" and not owned.has(nearby):
		var species := Pets.species(nearby)
		_add_action("tame", "Tame %s (%s CR)" % [species["name"], SP811.integer(int(species["cost"]))],
			FarmCommands.request.bind(&"tame", [nearby]), "Companion added.", false, true)
	PadPlace.put_back(_rows, place, _close_button)


func _add_action(key: String, label: String, command: Callable, done: String, disabled: bool = false, careful: bool = false) -> void:
	var button := PlanBoardUI._button(label)
	button.disabled = disabled
	PadPlace.tag(button, key, careful)
	button.pressed.connect(_ask.bind(command, done))
	_rows.add_child(button)


func _ask(command: Callable, done: String) -> void:
	if _busy:
		return
	_busy = true
	var problem := str(await command.call())
	if not is_inside_tree():
		return
	_busy = false
	_status.text = done if problem == "" else problem
