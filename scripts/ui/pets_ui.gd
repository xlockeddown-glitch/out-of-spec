class_name PetsUI
extends Control
## The player's companion roster. Available at home through the shortcut or Actions.

## What the panel holds beside its rows: title, status line, CLOSE and the edges. [PLACEHOLDER]
const AROUND_PX: float = 300.0

var _nearby_species: Callable
## Somebody with every pet has more rows than the largest text size has room for.
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _status: Label
var _close_button: Button
var _blocked_before: bool
var _busy: bool
var _serial: int
var _day: int
var _before: Control


func _init(nearby_species: Callable = Callable()) -> void:
	_nearby_species = nearby_species


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shell: FieldPanel = FieldPanel.build(self, "PETS", 720.0, false, &"paw", PaperTheme.PEACH)
	PaperTheme.paint(shell.body, PaperTheme.PEACH)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.mouse_force_pass_scroll_events = false
	shell.body.add_child(_scroll)
	_rows = FieldPanel.stack(FieldPanel.ring_room(_scroll), 8)
	_rows.minimum_size_changed.connect(_fit)
	resized.connect(_fit)
	_status = ScopeTheme.label("", PaperTheme.GOOD, FieldPanel.BODY)
	shell.body.add_child(_status)
	_close_button = shell.close_key("CLOSE  (%s or %s)" % [Controls.key_label(&"open_pets"), Controls.key_label(&"ui_cancel")], _close)
	GameState.pets_changed.connect(_on_pets_changed)
	GameState.animals_changed.connect(_on_pets_changed)
	GameState.farm_loaded.connect(_reset)
	hide()


## As tall as its rows, and no taller than the screen leaves it.
func _fit() -> void:
	var needs: float = (_scroll.get_child(0) as Control).get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = minf(needs, maxf(get_viewport_rect().size.y - AROUND_PX, 120.0))


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"open_pets"):
		if visible:
			_close()
			get_viewport().set_input_as_handled()
		elif GameState.pet_home_allowed(GameState.local_player_id) and not QuestsUI.other_panel_open(get_tree(), self):
			_before = get_viewport().gui_get_focus_owner()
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


func _reset() -> void:
	_serial += 1
	_busy = false
	_status.text = ""
	if visible:
		_close()


func _close() -> void:
	hide()
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_before) and _before.is_visible_in_tree():
		_before.grab_focus()


func _process(_delta: float) -> void:
	if visible and _day != GameClock.get_day_index():
		_refresh()


func _on_pets_changed() -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	_day = GameClock.get_day_index()
	var place: Dictionary = PadPlace.note(_rows)
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var active := GameState.active_pet(GameState.local_player_id)
	var owned := GameState.owned_pets(GameState.local_player_id)
	if owned.is_empty():
		_rows.add_child(ScopeTheme.label("No companions yet.", PaperTheme.MUTED, FieldPanel.BODY))
	for at: int in owned.size():
		var id: String = owned.keys()[at]
		var label: String = Pets.species(id)["name"]
		if id == active:
			label += " (out)"
		var best: int = GameState._pet_day(GameState.local_player_id, "best", id)
		if best >= 0:
			label += "   Best moment: Day %d" % best
		_add_action("pet " + id, label, FarmCommands.request.bind(&"set_active_pet", [id]),
			"Companion selected.", id == active, NotebookSticker.COLOURS[posmod(at + 1, NotebookSticker.COLOURS.size())])
	if active != "":
		_add_action("away", "Put pet away", FarmCommands.request.bind(&"set_active_pet", [""]),
			"Companion put away.")
		var used: bool = GameState._pet_day(GameState.local_player_id, "pet", active) == _day
		_game_key("stroke", "Pet companion", active, "pat", "Already petted today" if used else "")
		if GameState.skill_level("taming", GameState.local_player_id) >= 15:
			_game_key("play", "Play", active, "play", "Play again tomorrow" if used else "")
	var enabled := GameState.pet_help_enabled(GameState.local_player_id)
	_add_action("help", "Disable pet help" if enabled else "Enable pet help",
		FarmCommands.request.bind(&"set_pet_help", [not enabled]), "Pet help updated.")
	if enabled and Pets.species(active).has("help_id"):
		_add_action("hint", "Ask for a hint", FarmCommands.request.bind(&"ask_pet_help"),
			"Your companion's hint is on the phone.")
	var nearby: String = _nearby_species.call() if _nearby_species.is_valid() else ""
	if nearby != "" and not owned.has(nearby):
		var species := Pets.species(nearby)
		var why: String = Pets.shy(GameState, nearby)
		if why == "":
			why = GameState.tame_problem(nearby, GameState.local_player_id)
		_game_key("tame", "Tame %s (%s CR)" % [species.name, SP811.integer(int(species.cost))], nearby, "tame", why)
	PadPlace.put_back(_rows, place, _close_button)


func _game_key(key: String, label: String, species: String, activity: String, why: String) -> void:
	var button: Button = ScopeTheme.button(label if why == "" else why)
	if activity == "tame" and why == "":
		FieldPanel.set_primary(button)
	button.disabled = why != ""
	FieldPanel.says_why(button)
	PadPlace.tag(button, key, true)
	button.pressed.connect(func() -> void:
		if not _busy:
			_close()
			TamingUI.open(get_parent(), species, activity))
	_rows.add_child(button)


func _add_action(key: String, label: String, command: Callable, done: String, disabled: bool = false, face: Color = NotebookPaper.PAPER) -> void:
	var button: Button = FieldPanel.row_key(label, 44.0)
	PaperTheme.tint(button, face, 14.0, 14.0)
	if disabled:
		PaperTheme.keep_on(button, face)
	button.disabled = disabled
	PadPlace.tag(button, key)
	button.pressed.connect(_ask.bind(command, done))
	_rows.add_child(button)


func _ask(command: Callable, done: String) -> void:
	if _busy:
		return
	_busy = true
	var visit: int = _serial
	var problem := str(await command.call())
	if not is_inside_tree() or visit != _serial:
		return
	_busy = false
	_status.text = done if problem == "" else problem
	_status.add_theme_color_override(&"font_color", PaperTheme.GOOD if problem == "" else PaperTheme.WARN)
