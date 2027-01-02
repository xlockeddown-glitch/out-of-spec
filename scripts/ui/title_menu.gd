extends Control
## Title screen: continue the saved farm, start a new one or join a friend's. The clock is
## stopped here; it runs once a farm opens.

## The longest IPv4 address, "255.255.255.255".
const ADDRESS_LENGTH: int = 15
const FONT_TITLE: int = 84
## On a phone the whole menu has to fit under the title.
const FONT_TITLE_SMALL: int = 56
const FONT_TEXT: int = 22
const FONT_WHY: int = 18
## On a phone a key is at least this wide: two fit in a row, also the longest beside a short one.
const KEY_PHONE: float = 170.0
const BUTTON_SIZE := Vector2(500.0, 56.0)
const GAP: int = 12
## The main key is a little higher and has larger words [PLACEHOLDER].
const MAIN_HEIGHT: float = 72.0
const FONT_MAIN: int = 28
## Room between the paper and the edge of the window [PLACEHOLDER].
const EDGE: int = 90
## After a lost connection the farm is asked this many times, this long apart
## [PLACEHOLDER]. Together the waits are longer than CoopSession.QUIET_MS, so the last
## try comes after the host has given the old link up.
const REJOIN_TRIES: int = 3
const REJOIN_WAIT_S: float = 5.0
## [PLACEHOLDER] The words of the way back.
const BACK_BUTTON: String = "BACK TO THE FARM"
const STOP_BUTTON: String = "STOP TRYING"
const TRYING_LINE: String = "The connection was lost. Asking to come back, try %d of %d."
const WAITING_LINE: String = "%s\nTrying again in %d s."
const GAVE_UP_LINE: String = "%s\nTried %d times. Press %s to try again."
const HERE_LINE: String = "The farm hasn't closed your old connection yet."
const STOPPED_LINE: String = "Stopped trying. Press %s to try again."
## [PLACEHOLDER] What NEW FARM says first when there is a farm.
const NEW_FARM_LINE: String = "Your other farms stay as they are, under %s. Continue will open the new one."
const NEW_PLAYTEST_LINE: String = "The saved farm will be set aside, and Continue will open the new farm instead."
## [PLACEHOLDER] The settings, also in the pause menu.
const SETTINGS_BUTTON: String = "SETTINGS"
const SETTINGS_LINE: String = "Kept on this PC, for every farm you play here."

const TOGETHER_CONTINUES: String = "Your last farm opens."
const TOGETHER_NEW: String = "A new farm starts."
const TOGETHER_NO_FARM: String = "The saved farm did not load, so start or open another farm first."

## The day if playable, the problem if any. Empty when there was no file.
var _save: Dictionary = {}
var _starting: bool = false
var _note: Label
var _title: Label
var _column: VBoxContainer
var _inner: VBoxContainer
var _scenery: TitleScenery
## Why the player was sent back here, kept in view while the way back is tried.
var _ended: String = ""
var _main_buttons: HFlowContainer
var _confirm_buttons: VBoxContainer
var _join_buttons: VBoxContainer
var _address: LineEdit
## The keys on screen for the address, made the first time a controller asks.
var _keyboard: PadKeyboard
var _join_button: Button
var _recent: VBoxContainer
var _rejoin_buttons: VBoxContainer
var _together_button: Button
## Why the button above is grey.
var _together_why: Label
var _together_buttons: VBoxContainer
var _settings_button: Button
var _settings_box: VBoxContainer
var _settings: SettingsRows
## The address last asked.
var _asked: String = ""
## The farm this player was cut off from, or "".
var _way_back: String = ""
## Tries begun of REJOIN_TRIES, or 0 when none are under way.
var _tries: int = 0
## Until the next try; 0 while one is being answered.
var _wait_s: float = 0.0
## Why the last try did not work.
var _why: String = ""
## Only tests set another.
var ask: Callable = func(address: String) -> String: return CoopSession.join(address)


func _ready() -> void:
	add_to_group(PhoneZoom.GROUP)
	set_meta(PhoneZoom.NO_CLOSE, true)
	set_meta(PhoneZoom.AT_RIGHT, true)
	# No farm's scene is open here, so a friend's farm is left for good.
	CoopSession.leave()
	PickerUI.offer_next = false
	PickerUI.tell_next = false
	GameClock.seconds_per_day = GameClock.DEFAULT_SECONDS_PER_DAY
	GameClock.paused = true
	KeyBindings.load_saved()
	GameSettings.apply_text_size()
	GameSettings.start_screen()
	CoopSession.joined.connect(_on_joined.unbind(1))
	CoopSession.refused.connect(_on_refused)
	CoopSync.farm_ready.connect(_on_farm_ready)
	TwoScreens.chosen.connect(_on_together_chosen)
	get_viewport().size_changed.connect(_fit)
	_check_save()
	_way_back = CoopScenes.take_way_back()
	_build()
	_show_main()
	if TwoScreens.at_title():
		# Player 2's copy has only one farm to go to.
		_main_buttons.visible = false
		_note.text = TwoScreens.JOINING_LINE
		return
	var note: String = CoopScenes.take_note()
	if note != "":
		_note.text = note
		_ended = note
	if _way_back != "":
		_start_rejoin()


func _process(delta: float) -> void:
	_note.visible = _note.text != ""
	if _main_buttons.visible:
		_refresh_together()
	if _wait_s <= 0.0:
		return
	var shown: int = ceili(_wait_s)
	_wait_s -= delta
	if _wait_s <= 0.0:
		_try_rejoin()
	elif ceili(_wait_s) != shown:
		_note.text = _with_ended(WAITING_LINE % [_why, ceili(_wait_s)])


func _build() -> void:
	theme = PaperTheme.theme()
	if _scenery == null:
		_scenery = TitleScenery.new()
		add_child(_scenery)
	# On the right, so the three in the picture stand beside it. Its settings are wider and reach to the left.
	var room := MarginContainer.new()
	room.set_anchors_preset(Control.PRESET_FULL_RECT)
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: StringName in [&"margin_left", &"margin_right"]:
		room.add_theme_constant_override(side, EDGE)
	add_child(room)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	room.add_child(panel)
	_column = VBoxContainer.new()
	panel.add_child(_column)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	_title = Label.new()
	_title.text = "OUT OF SPEC"
	_title.theme_type_variation = ScopeTheme.TITLE
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(_title)
	_column.add_child(header)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	_column.add_child(glass)
	_inner = VBoxContainer.new()
	var inner: VBoxContainer = _inner
	glass.add_child(inner)
	_note = ScopeTheme.label("", PaperTheme.INK, FONT_TEXT)
	_note.custom_minimum_size.x = BUTTON_SIZE.x
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(_note)
	# One key to a row; on a phone two, so the whole menu shows at once.
	_main_buttons = HFlowContainer.new()
	_main_buttons.custom_minimum_size.x = BUTTON_SIZE.x
	_main_buttons.add_theme_constant_override(&"h_separation", GAP)
	inner.add_child(_main_buttons)
	if _way_back != "":
		_button(_main_buttons, BACK_BUTTON, _start_rejoin)
	if _save.has("day"):
		_button(_main_buttons, _continue_text(), _on_continue)
	_button(_main_buttons, "NEW FARM", _on_new_farm)
	if not SaveGame.playtest() and not _save.is_empty():
		_button(_main_buttons, FarmShelfUI.TITLE, _show_farms)
	_button(_main_buttons, CoopUI.JOIN_BUTTON, _show_join)
	_button(_main_buttons, TwoScreens.BUTTON, _show_together)
	_together_button = _main_buttons.get_child(-1) as Button
	FieldPanel.says_why(_together_button)
	_together_why = ScopeTheme.label("", PaperTheme.MUTED, FONT_WHY)
	_together_why.custom_minimum_size.x = BUTTON_SIZE.x
	_together_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_main_buttons.add_child(_together_why)
	_refresh_together()
	_button(_main_buttons, SETTINGS_BUTTON, _show_settings)
	_settings_button = _main_buttons.get_child(-1) as Button
	_button(_main_buttons, "QUIT", get_tree().quit)
	# Going on with the farm is what most players are here for. Without one it is a new farm.
	var main := _main_buttons.get_child(0) as Button
	main.theme_type_variation = ScopeTheme.MAIN_KEY
	main.custom_minimum_size.y = MAIN_HEIGHT
	main.add_theme_font_size_override(&"font_size", FONT_MAIN)
	_confirm_buttons = _button_box(inner)
	_button(_confirm_buttons, "START A NEW FARM", _start_new)
	_button(_confirm_buttons, "BACK", _show_main)
	_together_buttons = _button_box(inner)
	_button(_together_buttons, TwoScreens.KEYS_BUTTON, TwoScreens.keep_keys)
	_button(_together_buttons, "BACK", _on_together_back)
	_join_buttons = _button_box(inner)
	_address = LineEdit.new()
	_address.placeholder_text = "Your friend's IP address"
	_address.custom_minimum_size = BUTTON_SIZE
	_address.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_address.add_theme_font_size_override(&"font_size", FONT_TEXT)
	_address.text_submitted.connect(_on_join.unbind(1))
	# The editor can take Esc before it reaches unhandled input.
	_address.gui_input.connect(_unhandled_input)
	_address.gui_input.connect(_on_address_input)
	_join_buttons.add_child(_address)
	_button(_join_buttons, "JOIN", _on_join)
	_join_button = _join_buttons.get_child(1) as Button
	_button(_join_buttons, "BACK", _on_join_back)
	_recent = _button_box(_join_buttons)
	_join_buttons.move_child(_recent, 1)
	_rejoin_buttons = _button_box(inner)
	_button(_rejoin_buttons, STOP_BUTTON, _on_stop_rejoin)
	_settings_box = _button_box(inner)
	# Every page here fits a phone whole. Only the long settings move up and down.
	_settings_box.visibility_changed.connect(_fit)
	_settings = SettingsRows.new()
	_settings.paper()
	# Each column draws its card a little outside itself.
	var around := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		around.add_theme_constant_override(side, SettingsRows.CARD_EDGE)
	around.add_child(_settings)
	_settings_box.add_child(around)
	_button(_settings_box, "BACK", _on_settings_back)
	var back := _settings_box.get_child(1) as Button
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_settings.lead_down_to(back)
	_fit()


## A phone is low and wide: smaller gaps, a smaller title, and two keys to a row under the main one.
func _fit() -> void:
	var small: bool = PhoneZoom.is_small()
	if not _settings_box.visible:
		set_meta(PhoneZoom.WHOLE, true)
	else:
		remove_meta(PhoneZoom.WHOLE)
	_title.add_theme_font_size_override(&"font_size", FONT_TITLE_SMALL if small else FONT_TITLE)
	for box: VBoxContainer in [_column, _inner]:
		box.add_theme_constant_override(&"separation", 8 if small else 18)
	_main_buttons.add_theme_constant_override(&"v_separation", 6 if small else GAP)
	for box: VBoxContainer in [_confirm_buttons, _join_buttons, _together_buttons]:
		box.add_theme_constant_override(&"separation", 6 if small else GAP)
	for i: int in range(1, _main_buttons.get_child_count()):
		if _main_buttons.get_child(i) is Button:
			(_main_buttons.get_child(i) as Button).custom_minimum_size.x = KEY_PHONE if small else BUTTON_SIZE.x
			(_main_buttons.get_child(i) as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(_main_buttons.get_child(i) as Button).add_theme_font_size_override(&"font_size", FONT_WHY if small else FONT_TEXT)


func _button_box(parent: Node) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(box)
	return box


func _button(parent: Node, text: String, on_pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_size_override("font_size", FONT_TEXT)
	button.pressed.connect(on_pressed)
	parent.add_child(button)


func _show_main() -> void:
	_main_buttons.visible = true
	_confirm_buttons.visible = false
	_join_buttons.visible = false
	_together_buttons.visible = false
	_rejoin_buttons.visible = false
	_settings_box.visible = false
	_note.text = note_for(_save)
	(_main_buttons.get_child(0) as Button).grab_focus()


func _check_save() -> void:
	_save = SaveGame.check()
	if _save.has("data"):
		_save["day"] = SaveGame.day_of(_save["data"])
		_save.erase("data")


## Continue's words. With more than one farm they say which it opens.
func _continue_text() -> String:
	var day: int = _save["day"]
	if SaveGame.playtest() or SaveGame.shelf.ids().size() < 2:
		return "CONTINUE (DAY %d)" % day
	return "CONTINUE: %s (DAY %d)" % [SaveGame.shelf.known(SaveGame.shelf.id_of(SaveGame.farm_path()))["name"], day]


## What the menu says about the save; "" when there is nothing to say.
static func note_for(save: Dictionary) -> String:
	var problem: String = save.get("problem", "")
	if problem == "":
		return ""
	if save.has("day") or save.has("data"):
		return "The newest save did not load: %s Continue opens the save before it." % problem
	return "The saved farm did not load: %s" % problem


func _on_continue() -> void:
	if _starting:
		return
	_open(SaveGame.continue_farm())


func _on_new_farm() -> void:
	if not SaveGame.exists():
		_start_new()
		return
	if SaveGame.new_farm_problem() != "":
		_note.text = SaveGame.new_farm_problem()
		return
	_main_buttons.visible = false
	_confirm_buttons.visible = true
	_note.text = NEW_PLAYTEST_LINE if SaveGame.playtest() else NEW_FARM_LINE % FarmShelfUI.TITLE
	(_confirm_buttons.get_child(1) as Button).grab_focus()


func _start_new() -> void:
	if _starting:
		return
	var problem: String = SaveGame.start_new()
	PickerUI.offer_next = problem == ""
	QuickStart.offer_next = problem == ""
	_open(problem)


func _show_farms() -> void:
	if _starting:
		return
	var farms := FarmShelfUI.new()
	farms.opened.connect(_open)
	farms.new_farm.connect(_start_new)
	# Built again: Continue's farm may have been renamed or removed.
	farms.closed.connect(_rebuild)
	_main_buttons.visible = false  # or the arrow keys would reach them from there
	(_column.get_parent() as Control).hide()
	add_child(farms)


func _show_settings() -> void:
	if _starting:
		return
	_main_buttons.visible = false
	_settings_box.visible = true
	_note.text = SETTINGS_LINE
	_settings.refresh()
	_settings.full_screen.grab_focus()


func _on_settings_back() -> void:
	_settings.keep()
	_show_main()
	_settings_button.grab_focus()


## Monitors and controllers can come and go while the menu is open.
func _refresh_together() -> void:
	var why: String = TwoScreens.refusal()
	if why == "" and not _save.has("day") and not _save.is_empty():
		why = TOGETHER_NO_FARM
	_together_button.disabled = why != ""
	_together_why.visible = why != ""
	_together_why.text = why


func _show_together() -> void:
	if _starting:
		return
	_main_buttons.visible = false
	_together_buttons.visible = true
	TwoScreens.choose()
	_note.text = "%s\n%s" % [TwoScreens.CHOOSE_LINE if TwoScreens.asking else TwoScreens.CHOOSE_KEYS_LINE,
		TOGETHER_CONTINUES if _save.has("day") else TOGETHER_NEW]
	# BACK has the focus: a second press of the same key must not choose for player 1.
	(_together_buttons.get_child(1) as Button).grab_focus()


func _on_together_back() -> void:
	TwoScreens.cancel()
	_show_main()
	_together_button.grab_focus()


## Player 1 has a controller or the keyboard. TwoScreens goes on when the farm is open.
func _on_together_chosen() -> void:
	_together_buttons.visible = false
	if _save.has("day"):
		_on_continue()
	else:
		_start_new()


## Esc and the pad's B take the same way back as the page's button.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	if _together_buttons.visible:
		_on_together_back()
	elif _settings_box.visible:
		_on_settings_back()
	elif _rejoin_buttons.visible:
		_on_stop_rejoin()
	elif _confirm_buttons.visible:
		_show_main()
	elif _join_buttons.visible:
		_on_join_back()
	else:
		return
	get_viewport().set_input_as_handled()


func _show_join() -> void:
	_main_buttons.visible = false
	_join_buttons.visible = true
	_note.text = "Your friend opens their farm, presses %s and hosts it. Your own saved farm is not touched." % Controls.key_label(&"open_coop")
	_show_recent()
	_set_joining(false)
	_address.grab_focus()


## A controller has no keys of its own, so its A on the address box puts some on screen.
func _on_address_input(event: InputEvent) -> void:
	if not (event is InputEventJoypadButton and event.is_action_pressed(&"ui_accept")) or not _address.editable:
		return
	_address.accept_event()
	if _keyboard == null:
		_keyboard = PadKeyboard.new()
		_keyboard.use_address_keys()
		_keyboard.text_changed.connect(func(typed: String) -> void: _address.text = typed)
		_keyboard.finished.connect(_on_address_typed)
		_keyboard.cancelled.connect(_address.grab_focus)
		add_child(_keyboard)
	_keyboard.open(_address.text, maxi(ADDRESS_LENGTH, _address.text.length()))


func _on_address_typed(typed: String) -> void:
	_address.text = typed
	if typed == "":
		_address.grab_focus()
	else:
		_join_button.grab_focus()


## The box starts with the farm last joined. With more than one, each has a button.
func _show_recent() -> void:
	var kept: PackedStringArray = CoopAddresses.recent()
	if _address.text == "" and not kept.is_empty():
		_address.text = kept[0]
	for button: Node in _recent.get_children():
		_recent.remove_child(button)
		button.queue_free()
	_recent.visible = kept.size() > 1
	for address: String in (kept if kept.size() > 1 else PackedStringArray()):
		_button(_recent, address, _pick_recent.bind(address))


func _pick_recent(address: String) -> void:
	if not _join_button.disabled:
		_address.text = address
		_join_button.grab_focus()


func _set_joining(joining: bool) -> void:
	_address.editable = not joining
	_join_button.disabled = joining


func _on_join() -> void:
	if _starting or _join_button.disabled:
		return
	_asked = _address.text.strip_edges()
	var problem: String = str(ask.call(_asked))
	_set_joining(problem == "")
	_note.text = problem if problem != "" else "Asking the host to let you in..."


func _on_join_back() -> void:
	if _starting:
		return
	CoopSession.leave()
	_show_main()


## Asks to be let back in to the farm this player was cut off from, a few times.
func _start_rejoin() -> void:
	if _starting or _way_back == "":
		return
	_main_buttons.visible = false
	_rejoin_buttons.visible = true
	(_rejoin_buttons.get_child(0) as Button).grab_focus()
	_tries = 0
	_try_rejoin()


## The line, under the reason this player was sent back, when there is one.
func _with_ended(line: String) -> String:
	return line if _ended == "" else "%s\n%s" % [_ended, line]


func _try_rejoin() -> void:
	_wait_s = 0.0
	_tries += 1
	_asked = _way_back
	_note.text = _with_ended(TRYING_LINE % [_tries, REJOIN_TRIES])
	var problem: String = str(ask.call(_asked))
	if problem != "":
		_rejoin_failed(problem)


## `reason` is why this try did not work. A full farm or another version stays so.
func _rejoin_failed(reason: String) -> void:
	if reason in [CoopSession.REASONS["full"], CoopSession.REASONS["version"]]:
		_stop_rejoin(reason)
	elif _tries >= REJOIN_TRIES:
		_stop_rejoin(GAVE_UP_LINE % [reason, REJOIN_TRIES, BACK_BUTTON])
	else:
		_why = HERE_LINE if reason == CoopSession.REASONS["here"] else reason
		_wait_s = REJOIN_WAIT_S
		_note.text = _with_ended(WAITING_LINE % [_why, ceili(_wait_s)])


func _on_stop_rejoin() -> void:
	if _starting:
		return
	CoopSession.leave()
	_stop_rejoin(STOPPED_LINE % BACK_BUTTON)


func _stop_rejoin(note: String) -> void:
	_ended = ""
	_tries = 0
	_wait_s = 0.0
	_show_main()
	_note.text = note


func _on_joined() -> void:
	CoopAddresses.remember(_asked)
	CoopScenes.joined_at(_asked)
	_note.text = "Joined. Getting the farm."


func _on_refused(reason: String) -> void:
	CoopSession.leave()
	if _tries > 0:
		_rejoin_failed(reason)
		return
	_set_joining(false)
	_note.text = reason


func _on_farm_ready() -> void:
	_starting = true
	_note.text = "Opening the farm."
	# Not on the way back in: they have been here, and are in the middle of something.
	PickerUI.offer_next = _tries == 0 and PickerUI.should_offer_for_guest()
	PickerUI.tell_next = true
	FirstLook.on = true


func _open(problem: String) -> void:
	if problem != "":
		TwoScreens.cancel()
		# Built again: the saved farm may not be what it was.
		_rebuild()
		_note.text = problem
		return
	_starting = true
	PickerUI.tell_next = true
	FirstLook.on = true
	GameClock.paused = false
	SceneSwitcher.go_to(SaveGame.open_scene)


func _rebuild() -> void:
	for child: Node in get_children():
		if child == _scenery:
			continue
		remove_child(child)
		child.queue_free()
	_check_save()
	_build()
	_show_main()
