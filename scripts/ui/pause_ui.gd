class_name PauseUI
extends Control
## Esc on the farm: a small panel with RESUME and SAVE AND QUIT. With no other
## player connected it really pauses the game and says PAUSED. With others
## connected the farm is shared and runs on, so it says MENU. It sits first
## among its siblings so an open panel takes the Esc before it does, and it
## moves to the front while open so the HUD can't be clicked through it.

var _title: Label
var _text: Label
var _note: Label
var _rows: SettingsRows
var _resume_button: Button
var _quit_button: Button
var _quit_unsaved_button: Button
## The settings and the notes key, put away while a failed save is on the page.
var _extras: Array[Control] = []
var _panel: PanelContainer
## RESUME and the ways out: one under another, or side by side where a failed save has to fit a phone.
var _ways: BoxContainer
## How wide the card is, and how wide with a failed save on a phone, where height is what runs short.
const CARD_WIDE: float = 560.0
const PHONE_FAILED_WIDE: float = 900.0
var _glyph: Label
## True after the first press of QUIT: the next press really quits.
var _armed: bool = false
## The rover block as it was when the panel opened, put back on close.
var _blocked_before: bool = false
## Whether the tree was already paused when the panel opened, put back on close.
var _paused_before: bool = false
## Writes the farm: returns "" or why not. Replaceable in tests.
var saver: Callable
## Ends the game. Replaceable in tests.
var quitter: Callable
## Made only to say that closing the window could not save; it goes when it closes.
var _temporary: bool = false
## Its layer: over every page and the scene fade.
const WARNING_LAYER: int = 128
const FAILED_TEXT: String = "Your farm could not be saved, so the game is still open. Choose Save and Quit to try again."
const FAILED_CLOSE_TEXT: String = " Closing the window again quits even if the save still fails."


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = PaperTheme.theme()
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
	panel.custom_minimum_size = Vector2(CARD_WIDE, 0)
	_panel = panel
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	_title = Label.new()
	_title.text = "PAUSED"
	_title.theme_type_variation = ScopeTheme.TITLE
	header.add_child(_title)
	PaperTheme.dress_title(_title, &"cup", PaperTheme.MINT)
	column.add_child(header)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	# The two cards of the settings stand on the sheet itself.
	glass.add_theme_stylebox_override(&"panel", ScopeTheme.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0, SettingsRows.CARD_EDGE))
	column.add_child(glass)
	var body := VBoxContainer.new()
	body.add_theme_constant_override(&"separation", 12)
	glass.add_child(body)
	_text = ScopeTheme.label("", PaperTheme.MUTED, 18)
	body.add_child(_text)
	_note = ScopeTheme.label("", ScopeTheme.CARD_WARN, 20)
	body.add_child(_note)
	var notes: Button = ScopeTheme.button("Open playtest notes folder", 18)
	PaperTheme.tint(notes, NotebookPaper.PAPER.lightened(0.6))
	notes.pressed.connect(PlaytestNotes.open_notes_folder)
	body.add_child(notes)
	# The cards are drawn around the settings, so they need room under the key above.
	var room := Control.new()
	room.custom_minimum_size.y = SettingsRows.CARD_EDGE - 12
	body.add_child(room)
	_rows = SettingsRows.new()
	_rows.paper()
	body.add_child(_rows)
	_resume_button = ScopeTheme.button("RESUME  (%s)" % Controls.key_label(&"ui_cancel"), 20)
	_resume_button.pressed.connect(close)
	_glyph = ScopeTheme.badge(&"ui_cancel")
	_resume_button.add_child(_glyph)
	PaperTheme.tint(_resume_button, PaperTheme.GREEN)
	PaperTheme.ink_badge(_glyph)
	_ways = BoxContainer.new()
	_ways.vertical = true
	_ways.add_theme_constant_override(&"separation", 12)
	column.add_child(_ways)
	_ways.add_child(_resume_button)
	_rows.lead_down_to(_resume_button)
	_extras = [notes, room, _rows]
	_quit_button = ScopeTheme.button("SAVE AND QUIT", 20)
	PaperTheme.tint(_quit_button, PaperTheme.PEACH)
	_quit_button.pressed.connect(_on_quit)
	_quit_button.focus_exited.connect(_on_quit_focus_exited)
	_ways.add_child(_quit_button)
	_quit_unsaved_button = ScopeTheme.button("QUIT WITHOUT SAVING", 20)
	PaperTheme.tint(_quit_unsaved_button, PaperTheme.PEACH)
	_quit_unsaved_button.pressed.connect(func() -> void: quitter.call())
	_quit_unsaved_button.hide()
	_ways.add_child(_quit_unsaved_button)
	CoopSession.player_joined.connect(_on_players_changed.unbind(1))
	CoopSession.player_left.connect(_on_players_changed.unbind(1))
	CoopSession.lost.connect(_on_lost)
	hide()


func _process(_delta: float) -> void:
	if visible:
		ScopeTheme.refresh_badge(_glyph)
		_lay_out()


## A failed save on a phone: a wider, lower card, so that all of it is on the screen.
func _lay_out() -> void:
	var low: bool = _quit_unsaved_button.visible and PhoneZoom.is_small()
	if _ways.vertical != low:
		return
	_ways.vertical = not low
	_panel.custom_minimum_size.x = PHONE_FAILED_WIDE if low else CARD_WIDE
	for key: Control in _ways.get_children():
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _exit_tree() -> void:
	RoverController.input_blocked = false
	if get_tree() != null and visible:
		get_tree().paused = _paused_before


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
		_paused_before = is_inside_tree() and get_tree().paused
	_disarm()
	_rows.refresh()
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
	if visible and _quit_unsaved_button.visible:
		# The failed save stays on the page; only whether the game waits changes.
		_apply(is_alone())
	elif visible:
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
		return "The farm keeps going and is saved on the host's computer."
	_quit_button.text = "SAVE AND QUIT"
	var lead: String = "The game is paused. " if alone else "The farm keeps going. "
	return lead + "It saves each morning and when you quit here or close the window."


func close() -> void:
	_disarm()
	_rows.keep()
	RoverController.input_blocked = _blocked_before
	if is_inside_tree():
		get_tree().paused = _paused_before
	hide()
	if get_parent() != null:
		get_parent().move_child(self, 0)
	if _temporary:
		get_parent().queue_free()


## Opens the panel showing a failed save so the player can retry or quit without saving.
func open_save_failed(problem: String) -> void:
	open()
	_armed = true
	_show_failed(problem)
	_text.text += FAILED_CLOSE_TEXT
	_quit_button.grab_focus()


## The failed save in place of the settings, so it fits on a small screen.
func _show_failed(problem: String) -> void:
	_title.text = "NOT SAVED"
	_text.text = FAILED_TEXT
	_say("SAVE FAILED: " + problem)
	for extra: Control in _extras:
		extra.hide()
	_quit_unsaved_button.show()
	_lay_out()


## A panel of its own over everything, whatever page or mini-game is open under it.
static func show_save_failed(tree: SceneTree, problem: String, save_with: Callable = Callable(), quit_with: Callable = Callable()) -> PauseUI:
	var layer := CanvasLayer.new()
	layer.layer = WARNING_LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var made := PauseUI.new()
	made._temporary = true
	made.saver = save_with
	made.quitter = quit_with
	layer.add_child(made)
	tree.root.add_child(layer)
	made.open_save_failed(problem)
	return made


func _on_quit_focus_exited() -> void:
	# After a failed save the way out without saving stays: moving to it must not take it away.
	if not _quit_unsaved_button.visible:
		_disarm()


## Forgets a first QUIT press and its note.
func _disarm() -> void:
	_armed = false
	_say("")
	if _quit_unsaved_button != null:
		_quit_unsaved_button.hide()
		for extra: Control in _extras:
			extra.show()
		_lay_out()


## What QUIT says before it does it, on a yellow slip. The line keeps its place when empty.
func _say(words: String) -> void:
	_note.text = words
	_note.add_theme_stylebox_override(&"normal", PaperTheme.tag_box(NotebookUI.NOTE) if words != "" else ScopeTheme.box(Color.TRANSPARENT, Color.TRANSPARENT, 2, 9, 3))


## The first press only arms and says what the second will do.
func _on_quit() -> void:
	if not _armed:
		_armed = true
		_say(_arm_note())
		return
	if FarmCommands.guest:
		quitter.call()
		return
	if SaveGame.farm_open:
		var problem: String = saver.call()
		if problem != "":
			# Stays armed: the next press tries the save again.
			_show_failed(problem)
			return
	quitter.call()


func _arm_note() -> String:
	if FarmCommands.guest:
		return "Press again to leave. The farm keeps going for the host."
	if CoopSession.players.size() > 1:
		return "Guests will be dropped. Press again to save and quit."
	return "Press again to save and quit."
