class_name KeyBindingsUI
extends Control
## CHANGE KEYS, from the controls guide: the guide's groups, one row for each action, with
## its key and its pad button. Pick one, press the new one. If something else has it, both
## are named and the player swaps them or leaves it. KeyBindings knows the rules and saves.
## Works with a keyboard alone or a pad alone: up, down, left and right move, accept picks.
## While it listens it takes every key and button, so none of them also acts.

signal closed

const Kind := KeyBindings.Kind
const ROW_H: float = 46.0
const VERB_WIDTH: float = 560.0
const CELL_WIDTH: float = 210.0
const RESET_WIDTH: float = 110.0
const LIST_HEIGHT: float = 580.0
## What stands around the list, px: a larger text size leaves less for the list.
const AROUND_PX: float = 344.0
const FONT: int = 18
## Every line below is a [PLACEHOLDER].
const TITLE: String = "CHANGE KEYS"
const INTRO: String = "Pick a key or a button to change it. The gray ones stay as they are, so there is always a way out."
const LISTEN_KEY: String = "Press the new key for %s. %s, or %s on a pad, keeps the old one."
const LISTEN_PAD: String = "Press the new pad button for %s. %s on a keyboard, or %s, keeps the old one."
const SWAP_ASK: String = "%s is %s. Swap the two?"
const DONE: String = "%s is now %s."
const SWAPPED: String = "Swapped: %s is now %s, and %s is now %s."
const KEPT: String = "Nothing changed."
const STICKS: String = "The sticks and triggers stay as they are. Press a button."
const NOT_SAVED: String = "It works now, but this PC did not let the game save it."
const RESET_ALL: String = "RESET ALL"
const RESET_ALL_ASK: String = "Every key and button goes back to how the game came. Press RESET ALL again to do it."
const RESET_ALL_DONE: String = "Every key and button is back to how the game came."
const NO_BUTTON: String = "menu"
## The picture and the color beside each group of the guide.
const GROUP_LOOKS: Dictionary[String, Array] = {
	"DRIVING": [&"wheel", PaperTheme.HONEY],
	"ON FOOT": [&"person", PaperTheme.GREEN],
	"FARMING": [&"leaf", PaperTheme.MINT],
	"BUILDING AND STONE": [&"stone", PaperTheme.LILAC],
	"MENUS": [&"paper", PaperTheme.BLUE],
	"CO-OP SIGNALS": [&"bell", PaperTheme.PEACH],
	"SHOPPING": [&"coin", PaperTheme.HONEY],
	"PHONE": [&"phone", PaperTheme.LILAC],
}

var _scroll: ScrollContainer
var _status: Label
var _swap_row: HBoxContainer
var _swap_button: Button
var _keep_button: Button
var _reset_all: Button
var _close_button: Button
## One for each key or button on the screen:
## {"kind", "action", "button": Button, "reset": Button or null, "line": the guide's line}.
var _cells: Array[Dictionary] = []
## The cell being listened for, {} when none is.
var _listening: Dictionary = {}
## The plan waiting on SWAP, and the cell it is for.
var _asking: Dictionary = {}
var _asking_cell: Dictionary = {}
## RESET ALL was pressed once.
var _armed: bool = false
var _blocked_before: bool = false
## The key names as they were when it opened, for the screens that wrote one down.
var _names_before: Dictionary[StringName, String] = {}


## Opens it over the guide, in the guide's place; the guide comes back when it closes.
static func open_from(guide: ControlsGuideUI) -> KeyBindingsUI:
	guide.close()
	var panel := KeyBindingsUI.new()
	panel.closed.connect(guide.open)
	guide.get_parent().add_child(panel)
	return panel


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = PaperTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	for action: StringName in KeyBindings.game_actions():
		_names_before[action] = Controls.key_label(action)
	_build()
	_refresh()
	_say(INTRO)
	(_first_button() if _first_button() != null else _close_button).grab_focus()


## If the scene goes while it is open, the rover gets its controls back.
func _exit_tree() -> void:
	if visible:
		RoverController.input_blocked = _blocked_before


func _build() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var shell := PanelContainer.new()
	shell.theme_type_variation = ScopeTheme.SHELL
	center.add_child(shell)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	shell.add_child(column)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	var title := Label.new()
	title.text = TITLE
	title.theme_type_variation = ScopeTheme.TITLE
	header.add_child(title)
	PaperTheme.dress_title(title, &"keycap", PaperTheme.LILAC)
	column.add_child(header)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	column.add_child(glass)
	var inner := VBoxContainer.new()
	glass.add_child(inner)
	inner.add_child(_heads())
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, minf(LIST_HEIGHT, get_viewport_rect().size.y - AROUND_PX))
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	inner.add_child(_scroll)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 6)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(rows)
	_add_rows(rows)
	_status = ScopeTheme.label("", PaperTheme.INK, 20)
	# Two lines high, so the panel never jumps when the words change.
	_status.custom_minimum_size = Vector2(0, 60)
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(_status)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override(&"separation", 12)
	column.add_child(bottom)
	_swap_row = HBoxContainer.new()
	_swap_row.add_theme_constant_override(&"separation", 12)
	_swap_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_swap_row)
	_swap_button = _bottom_button(_swap_row, "SWAP", _on_swap, PaperTheme.GREEN)
	_keep_button = _bottom_button(_swap_row, "LEAVE IT", _on_keep, PaperTheme.HONEY)
	_reset_all = _bottom_button(bottom, RESET_ALL, _on_reset_all, PaperTheme.LILAC)
	_reset_all.focus_exited.connect(_disarm)
	_close_button = _bottom_button(bottom, "BACK  (%s)" % Controls.prompt(&"ui_cancel"), close, PaperTheme.PEACH)


## The words over the two columns. They stay put while the list scrolls.
func _heads() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	for each: Array in [["", VERB_WIDTH], ["KEY", CELL_WIDTH], ["", RESET_WIDTH], ["PAD", CELL_WIDTH], ["", RESET_WIDTH]]:
		var head: Label = _words(each[0], PaperTheme.MUTED, 16)
		head.custom_minimum_size.x = each[1]
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(head)
	return row


func _bottom_button(parent: Node, text: String, pressed_call: Callable, color: Color) -> Button:
	var button: Button = ScopeTheme.button(text, 20)
	PaperTheme.tint(button, color)
	button.pressed.connect(pressed_call)
	parent.add_child(button)
	return button


func _add_rows(rows: VBoxContainer) -> void:
	for group: Dictionary in ControlsGuideUI.GROUPS:
		var look: Array = GROUP_LOOKS.get(group["title"], [&"pad", PaperTheme.BLUE])
		rows.add_child(PaperTheme.heading(group["title"], look[0], look[1]))
		for line: Dictionary in group["lines"]:
			# Walking is the driving keys: they are changed under DRIVING.
			if line.has("move"):
				continue
			for action: StringName in line.get("actions", [line.get("action")]):
				var row := HBoxContainer.new()
				row.add_theme_constant_override(&"separation", 10)
				var verb: Label = _words("  " + KeyBindings.row_name(line, action), PaperTheme.INK, FONT)
				verb.custom_minimum_size = Vector2(VERB_WIDTH, ROW_H)
				verb.clip_text = true
				verb.tooltip_text = String(line["verb"])
				row.add_child(verb)
				_add_cell(row, Kind.KEY, action, line)
				_add_cell(row, Kind.PAD, action, line)
				rows.add_child(row)


func _add_cell(row: HBoxContainer, kind: Kind, action: StringName, line: Dictionary) -> void:
	var button: Button = _small_button(CELL_WIDTH, PaperTheme.HONEY if kind == Kind.KEY else PaperTheme.BLUE)
	row.add_child(button)
	var cell: Dictionary = {"kind": kind, "action": action, "button": button, "reset": null, "line": line}
	if KeyBindings.can_change(kind, action):
		button.pressed.connect(_listen.bind(cell))
	else:
		button.disabled = true
		button.focus_mode = Control.FOCUS_NONE
	# The reset keeps its room while there is nothing to reset, so the columns stay put.
	var room := Control.new()
	room.custom_minimum_size = Vector2(RESET_WIDTH, ROW_H)
	row.add_child(room)
	if not button.disabled:
		var reset: Button = _small_button(RESET_WIDTH, PaperTheme.PEACH)
		reset.text = "RESET"
		reset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		reset.pressed.connect(_on_reset.bind(cell))
		room.add_child(reset)
		cell["reset"] = reset
	_cells.append(cell)


func _small_button(width: float, color: Color) -> Button:
	var button: Button = ScopeTheme.button("", FONT)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	PaperTheme.tint(button, color, 10.0, 10.0)
	button.custom_minimum_size = Vector2(width, ROW_H)
	button.clip_text = true
	return button


func _words(text: String, color: Color, size: int) -> Label:
	var label: Label = ScopeTheme.label(text, color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	return label


func _first_button() -> Button:
	for cell: Dictionary in _cells:
		if not (cell["button"] as Button).disabled:
			return cell["button"]
	return null


## Writes the keys and buttons in use on every row.
func _refresh() -> void:
	for cell: Dictionary in _cells:
		var button: Button = cell["button"]
		if button.disabled:
			# Read each time: a row like "F2 menu" names a key that can change.
			button.text = ControlsGuideUI.key_text(cell["line"]) if cell["kind"] == Kind.KEY else ControlsGuideUI.pad_text(cell["line"])
			continue
		var label: String = Controls.key_labels(cell["action"]) if cell["kind"] == Kind.KEY else Controls.pad_label(cell["action"])
		button.text = "..." if cell == _listening else label if label != "" else NO_BUTTON
		(cell["reset"] as Button).visible = KeyBindings.is_changed(cell["kind"], cell["action"])
	_swap_button.visible = not _asking.is_empty()
	_keep_button.visible = not _asking.is_empty()


func _say(text: String) -> void:
	_status.text = text


# --- Listening ------------------------------------------------------------------

func _listen(cell: Dictionary) -> void:
	_asking = {}
	_listening = cell
	_say((LISTEN_KEY if cell["kind"] == Kind.KEY else LISTEN_PAD) % [KeyBindings.action_name(cell["action"]),
		Controls.KEY_NAMES[KEY_ESCAPE], Controls.PAD_BUTTONS[JOY_BUTTON_START]])
	_refresh()


## While it listens, every key and button except the playtest note stops here.
func _input(event: InputEvent) -> void:
	if _listening.is_empty() or Controls.for_notes(event):
		return
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		# A click anywhere stops listening, and then does what it would have done.
		if event is InputEventMouseButton and event.is_pressed():
			_stop_listening(KEPT)
		return
	get_viewport().set_input_as_handled()
	if event is InputEventJoypadMotion:
		if _listening["kind"] == Kind.PAD and absf((event as InputEventJoypadMotion).axis_value) >= Controls.STICK_NOTICE:
			_say(STICKS)
		return
	if not event.is_pressed() or event.is_echo() or event is InputEventAction:
		return
	var pad := event as InputEventJoypadButton
	var key := event as InputEventKey
	if (key != null and KeyBindings.code_of(key) == KEY_ESCAPE) or (pad != null and pad.button_index == JOY_BUTTON_START):
		_stop_listening(KEPT)
	elif _listening["kind"] == Kind.KEY and key != null or _listening["kind"] == Kind.PAD and pad != null:
		_took(KeyBindings.from_press(event))
	elif pad != null and pad.button_index == JOY_BUTTON_B:
		# A pad alone can leave a key as it was with B too: no pad button is a key.
		_stop_listening(KEPT)


func _stop_listening(words: String) -> void:
	_listening = {}
	_say(words)
	_refresh()


## A new key or button came in for the cell. One that can't be used keeps it listening.
func _took(event: InputEvent) -> void:
	var cell: Dictionary = _listening
	var made: Dictionary = KeyBindings.plan(cell["kind"], cell["action"], event)
	if made["result"] == "no":
		_say(made["why"])
		return
	_listening = {}
	_carry_out(cell, made, event)


func _carry_out(cell: Dictionary, made: Dictionary, event: InputEvent) -> void:
	match made["result"]:
		"set":
			_apply(cell, made)
		"swap":
			_asking = made
			_asking_cell = cell
			_say(SWAP_ASK % [KeyBindings.name_of_input(event), _names(made["others"])])
			_refresh()
			_swap_button.grab_focus()
		"no":
			_say(made["why"])
			_refresh()
		_:
			_say(KEPT)
			_refresh()


func _names(actions: Array) -> String:
	return " and ".join(actions.map(func(action: StringName) -> String: return KeyBindings.action_name(action)))


func _apply(cell: Dictionary, made: Dictionary) -> void:
	var kind: Kind = cell["kind"]
	var err: Error = KeyBindings.apply_plan(made)
	var words: String = DONE % [KeyBindings.action_name(cell["action"]), _in_use(kind, cell["action"])]
	if made["result"] == "swap":
		words = SWAPPED % [KeyBindings.action_name(cell["action"]), _in_use(kind, cell["action"]),
			_names(made["others"]), _in_use(kind, made["others"][0])]
	var note: String = KeyBindings.note_for(KeyBindings.current(kind, cell["action"])) if KeyBindings.is_changed(kind, cell["action"]) else ""
	_say(" ".join([words, note, NOT_SAVED if err != OK else ""]).strip_edges())
	_refresh()
	# The reset that was pressed may be gone, and SWAP is: the row keeps the focus.
	(cell["button"] as Button).grab_focus()


func _in_use(kind: Kind, action: StringName) -> String:
	var event: InputEvent = KeyBindings.current(kind, action)
	return KeyBindings.name_of_input(event) if event != null else NO_BUTTON


func _on_swap() -> void:
	var made: Dictionary = _asking
	_asking = {}
	if not made.is_empty():
		_apply(_asking_cell, made)


func _on_keep() -> void:
	_asking = {}
	_say(KEPT)
	_refresh()
	(_asking_cell["button"] as Button).grab_focus()


# --- Resetting --------------------------------------------------------------------

func _on_reset(cell: Dictionary) -> void:
	_asking = {}
	_carry_out(cell, KeyBindings.plan_reset(cell["kind"], cell["action"]), KeyBindings.default_input(cell["kind"], cell["action"]))


## The first press only says what the second will do.
func _on_reset_all() -> void:
	_asking = {}
	_refresh()
	if not _armed:
		_armed = true
		_say(RESET_ALL_ASK)
		return
	_armed = false
	var err: Error = KeyBindings.reset_all()
	_say(RESET_ALL_DONE if err == OK else RESET_ALL_DONE + " " + NOT_SAVED)
	_refresh()


func _disarm() -> void:
	if _armed:
		_armed = false
		_say(KEPT)


# --- Closing ------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(Controls.CONTROLS_ACTION):
		get_viewport().set_input_as_handled()
		if _asking.is_empty():
			close()
		else:
			_on_keep()
	# As in the guide: no key or pad press reaches the farm behind the view.
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func close() -> void:
	RoverController.input_blocked = _blocked_before
	_retell()
	hide()
	queue_free()
	closed.emit()


## Most prompts read the key when they are shown. These wrote it down earlier: the phone's
## buttons, the dome's hint line, the label over a thing in reach, Bram's number tags and
## the "CLOSE  (K or Esc)" of a panel.
func _retell() -> void:
	var renamed: Dictionary = {}
	for action: StringName in _names_before:
		if Controls.key_label(action) != _names_before[action] and (String(action).begins_with("open_") or action == ToolRollUI.ACTION):
			renamed["(%s or " % _names_before[action]] = "(%s or " % Controls.key_label(action)
	for node: Node in get_tree().root.find_children("*", "", true, false):
		if node is FieldPhoneHUD:
			(node as FieldPhoneHUD)._refresh_keys()
		elif node is VerbPrompt:
			(node as VerbPrompt)._has_text = false
		elif node is Button:
			for old: String in renamed:
				if (node as Button).text.begins_with("CLOSE") and (node as Button).text.contains(old):
					(node as Button).text = (node as Button).text.replace(old, renamed[old])
					break
		elif &"_default_text" in node and node.has_method(&"_refresh_prompts"):
			node.set(&"_default_text", "")
		elif node.has_method(&"_refresh_bram") and node.get(&"_bram_bay").rover_inside:
			node.call(&"_refresh_bram")
