class_name PauseUI
extends Control
## Esc on the farm: a small panel with RESUME and SAVE AND QUIT. With no other
## player connected it really pauses the game and says PAUSED. With others
## connected the farm is shared and runs on, so it says MENU. It sits first
## among its siblings so an open panel takes the Esc before it does, and it
## moves to the front while open so the HUD can't be clicked through it.

## [PLACEHOLDER] The two switches, each saying its state in words.
const REDUCED_TEXT: String = "Reduced effects"
const CLASSIC_TEXT: String = "Classic look"
const CLASSIC_WHEN: String = " (from the next start)"
## [PLACEHOLDER] The text size row, a name for each of GameSettings.TEXT_SIZES.
const TEXT_SIZE_TEXT: String = "Text size: %s"
const TEXT_SIZE_NAMES: Array[String] = ["Normal", "Larger", "Largest"]

var _title: Label
var _text: Label
var _note: Label
var _reduced_effects_button: CheckButton
var _classic_look_button: CheckButton
var _volume: HSlider
var _volume_label: Label
## Plays once when the volume changes, so the player hears what they picked.
var _sample: AudioStreamPlayer
var _dragging: bool = false
var _volume_unsaved: bool = false
var _text_size_label: Label
var _text_size_buttons: Array[Button] = []
var _resume_button: Button
var _quit_button: Button
var _glyph: Label
## True after the first press of QUIT: the next press really quits.
var _armed: bool = false
## The rover block as it was when the panel opened, put back on close.
var _blocked_before: bool = false
## Writes the farm: returns "" or why not. Replaceable in tests.
var saver: Callable
## Ends the game. Replaceable in tests.
var quitter: Callable


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = ScopeTheme.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not saver.is_valid():
		saver = SaveGame.write
	if not quitter.is_valid():
		quitter = func() -> void: get_tree().quit()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	_title = Label.new()
	_title.text = "PAUSED"
	_title.theme_type_variation = ScopeTheme.TITLE
	_title.add_theme_font_size_override(&"font_size", 50)
	header.add_child(_title)
	column.add_child(header)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	column.add_child(glass)
	var body := VBoxContainer.new()
	body.add_theme_constant_override(&"separation", 10)
	glass.add_child(body)
	_text = ScopeTheme.label("", ScopeTheme.INK_MUTED, 18)
	body.add_child(_text)
	_note = ScopeTheme.label("", ScopeTheme.AMBER, 20)
	body.add_child(_note)
	_reduced_effects_button = CheckButton.new()
	_reduced_effects_button.name = "ReducedEffectsButton"
	_reduced_effects_button.add_theme_font_size_override(&"font_size", 18)
	_reduced_effects_button.button_pressed = GameSettings.reduced_effects()
	_reduced_effects_button.toggled.connect(GameSettings.set_reduced_effects)
	_reduced_effects_button.toggled.connect(_name_switches.unbind(1))
	var notes: Button = ScopeTheme.button("Open playtest notes folder", 18)
	notes.pressed.connect(PlaytestNotes.open_notes_folder)
	body.add_child(notes)
	body.add_child(_volume_row())
	body.add_child(_text_size_row())
	_classic_look_button = CheckButton.new()
	_classic_look_button.name = "ClassicLookButton"
	_classic_look_button.add_theme_font_size_override(&"font_size", 18)
	_classic_look_button.button_pressed = not GameSettings.cute_look()
	_classic_look_button.toggled.connect(func(classic: bool) -> void: CuteLook.choose_for_next_start(not classic))
	_classic_look_button.toggled.connect(_name_switches.unbind(1))
	_name_switches()
	body.add_child(_classic_look_button)
	body.add_child(_reduced_effects_button)
	_resume_button = ScopeTheme.button("RESUME  (%s)" % Controls.key_label(&"ui_cancel"), 20)
	_resume_button.pressed.connect(close)
	_glyph = ScopeTheme.badge(&"ui_cancel")
	_resume_button.add_child(_glyph)
	column.add_child(_resume_button)
	_quit_button = ScopeTheme.button("SAVE AND QUIT", 20)
	_quit_button.pressed.connect(_on_quit)
	_quit_button.focus_exited.connect(_disarm)
	column.add_child(_quit_button)
	CoopSession.player_joined.connect(_on_players_changed.unbind(1))
	CoopSession.player_left.connect(_on_players_changed.unbind(1))
	CoopSession.lost.connect(_on_lost)
	hide()


## ON or OFF in words, as SHOW THE WAY has it: the switch's own dot is small and grey.
func _name_switches() -> void:
	if _reduced_effects_button != null:
		_reduced_effects_button.text = ScopeTheme.switch_text(REDUCED_TEXT, _reduced_effects_button.button_pressed)
	if _classic_look_button != null:
		_classic_look_button.text = ScopeTheme.switch_text(CLASSIC_TEXT, _classic_look_button.button_pressed) + CLASSIC_WHEN


## Three keys, and the one in use named in words over them.
func _text_size_row() -> VBoxContainer:
	var rows := VBoxContainer.new()
	rows.name = "TextSize"
	rows.add_theme_constant_override(&"separation", 4)
	_text_size_label = ScopeTheme.label("", ScopeTheme.INK, 18)
	rows.add_child(_text_size_label)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override(&"separation", 8)
	rows.add_child(keys)
	var group := ButtonGroup.new()
	for i: int in GameSettings.TEXT_SIZES.size():
		var key: Button = ScopeTheme.button(TEXT_SIZE_NAMES[i], 18)
		key.name = TEXT_SIZE_NAMES[i]
		key.toggle_mode = true
		key.button_group = group
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.pressed.connect(_on_text_size.bind(GameSettings.TEXT_SIZES[i]))
		keys.add_child(key)
		_text_size_buttons.append(key)
	_show_text_size()
	return rows


func _show_text_size() -> void:
	var now: int = GameSettings.TEXT_SIZES.find(GameSettings.text_size())
	_text_size_label.text = TEXT_SIZE_TEXT % TEXT_SIZE_NAMES[now]
	for i: int in _text_size_buttons.size():
		_text_size_buttons[i].set_pressed_no_signal(i == now)


func _on_text_size(size: float) -> void:
	GameSettings.set_text_size(size)
	_show_text_size()


func _volume_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	var name_label: Label = ScopeTheme.label("Sound volume", ScopeTheme.INK, 18)
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(name_label)
	_volume = HSlider.new()
	_volume.name = "SoundVolume"
	_volume.max_value = 100.0
	_volume.step = 5.0
	_volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The bare slider barely changes when picked, so its name lights up for keys and pad.
	_volume.focus_entered.connect(name_label.add_theme_color_override.bind(&"font_color", ScopeTheme.TEAL))
	_volume.focus_exited.connect(name_label.add_theme_color_override.bind(&"font_color", ScopeTheme.INK))
	row.add_child(_volume)
	_volume_label = ScopeTheme.label("", ScopeTheme.INK, 18)
	_volume_label.custom_minimum_size.x = 56.0
	_volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_volume_label)
	_sample = AudioStreamPlayer.new()
	_sample.stream = DoorGreaseUI.SOUNDS["hold"]
	_sample.volume_db = DoorGreaseUI.SOUND_DB
	add_child(_sample)
	_show_volume()
	_volume.value_changed.connect(_on_volume)
	_volume.drag_started.connect(func() -> void: _dragging = true)
	_volume.drag_ended.connect(_on_volume_drag_ended)
	return row


func _show_volume() -> void:
	_volume.set_value_no_signal(GameSettings.sound_volume() * 100.0)
	_volume_label.text = _percent(_volume.value)


func _percent(value: float) -> String:
	return "Off" if value <= 0.0 else "%d %%" % roundi(value)


func _on_volume(value: float) -> void:
	_volume_label.text = _percent(value)
	GameSettings.set_sound_volume(value / 100.0)
	_volume_unsaved = true
	if not _dragging:
		_sample.play()


func _on_volume_drag_ended(changed: bool) -> void:
	_dragging = false
	if changed:
		_sample.play()


## Written once when the panel closes or the game ends, not on every step of the slider.
func _keep_volume() -> void:
	_dragging = false
	if _volume_unsaved:
		_volume_unsaved = false
		GameSettings.save_sound_volume()


func _process(_delta: float) -> void:
	if visible:
		ScopeTheme.refresh_badge(_glyph)


func _exit_tree() -> void:
	_keep_volume()
	RoverController.input_blocked = false
	if get_tree() != null and visible:
		get_tree().paused = false


## Only this player is here: nobody to keep the farm running for.
static func is_alone() -> bool:
	return not CoopSession.is_guest() and CoopSession.players.size() <= 1


func _unhandled_input(event: InputEvent) -> void:
	# Esc and the pad's Start open it. Esc and the pad's B close it, so B never opens it.
	if visible and (event.is_action_pressed(&"open_pause") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		close()
	elif not visible and event.is_action_pressed(&"open_pause"):
		# Not over a minigame or another panel: they own Esc and Start.
		if not QuestsUI.other_panel_open(get_tree(), self):
			get_viewport().set_input_as_handled()
			open()
	elif visible and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		# No key reaches the farm behind the panel.
		get_viewport().set_input_as_handled()


func open() -> void:
	if not visible:
		_blocked_before = RoverController.input_blocked
	_disarm()
	if _reduced_effects_button != null:
		_reduced_effects_button.set_pressed_no_signal(GameSettings.reduced_effects())
	if _classic_look_button != null:
		_classic_look_button.set_pressed_no_signal(not GameSettings.cute_look())
	_name_switches()
	if _volume != null:
		_show_volume()
	if _text_size_label != null:
		_show_text_size()
	var alone: bool = is_alone()
	_apply(alone)
	_text.text = _body(alone)
	if get_parent() != null:
		get_parent().move_child(self, get_parent().get_child_count() - 1)
	show()
	_resume_button.grab_focus()


## The link dropped: nothing is left to keep running for, so the menu closes.
func _on_lost() -> void:
	if visible:
		close()


func _on_players_changed() -> void:
	if visible:
		# The guests it warned about may be other ones now.
		_disarm()
		_apply(is_alone())
		_text.text = _body(is_alone())


## Pauses the game and says PAUSED when alone; otherwise MENU, and the game runs
## on with this screen's driving keys blocked.
func _apply(alone: bool) -> void:
	_title.text = "PAUSED" if alone else "MENU"
	if is_inside_tree():
		get_tree().paused = alone
	RoverController.input_blocked = is_inside_tree() and not alone


func _body(alone: bool) -> String:
	if FarmCommands.guest:
		_quit_button.text = "QUIT"
		return "The farm runs on and is saved on the host's computer."
	_quit_button.text = "SAVE AND QUIT"
	var lead: String = "The game is paused. " if alone else "The farm runs on. "
	return lead + "It saves each morning and when you quit here or close the window."


func close() -> void:
	_disarm()
	_keep_volume()
	RoverController.input_blocked = _blocked_before
	if is_inside_tree():
		get_tree().paused = false
	hide()
	if get_parent() != null:
		get_parent().move_child(self, 0)


## Forgets a first QUIT press and its note.
func _disarm() -> void:
	_armed = false
	if _note != null:
		_note.text = ""


## The first press only arms and says what the second will do.
func _on_quit() -> void:
	if not _armed:
		_armed = true
		_note.text = _arm_note()
		return
	if FarmCommands.guest:
		quitter.call()
		return
	if SaveGame.farm_open:
		var problem: String = saver.call()
		if problem != "":
			# Stays armed: the next press tries the save again.
			_note.text = "SAVE FAILED: " + problem
			return
	quitter.call()


func _arm_note() -> String:
	if FarmCommands.guest:
		return "Press again to leave. The farm runs on at the host's."
	if CoopSession.players.size() > 1:
		return "Guests will be dropped. Press again to save and quit."
	return "Press again to save and quit."
