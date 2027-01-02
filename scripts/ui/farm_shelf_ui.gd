class_name FarmShelfUI
extends Control
## MY FARMS, over the title menu: every farm on this PC, to open, rename or take off the
## shelf, and a new one. It shows what SaveGame.farms() read. The words are [PLACEHOLDER].

## A farm was opened (""), or why it did not open.
signal opened(problem: String)
## The player wants a new farm, and there is room.
signal new_farm
signal closed

const TITLE: String = "MY FARMS"
const COUNT_LINE: String = "%d of %d farms"
const FACTS_LINE: String = "Day %s  ·  Lab level %d  ·  %s CR  ·  %s"
const LOST_LINE: String = "Day %s at its last save  ·  %s"
const BACKUP_LINE: String = "The newest save did not load. OPEN uses the save before it."
const REMOVE_LINE: String = "Take %s off the shelf? Nothing is deleted: its files go to the folder \"%s\", beside your farms."
const RENAME_LINE: String = "A new name for %s, up to %d characters."
const PANEL_WIDTH: float = 980.0
## Five farms fit; one that has a problem to tell makes it scroll.
const LIST_HEIGHT: float = 500.0
const FONT_NAME: int = 22
const FONT_TEXT: int = 17
## One pastel to a card, in turn, so two farms are easy to tell apart.
const PASTELS: Array[Color] = [PaperTheme.MINT, PaperTheme.BLUE, PaperTheme.LILAC, PaperTheme.GREEN, PaperTheme.HONEY]
## The picture on a farm's card.
const CARD_STICKER: float = 54.0

var _count: Label
var _note: Label
var _cards: VBoxContainer
var _list_view: VBoxContainer
var _ask_view: VBoxContainer
var _ask: Label
var _yes: Button
var _back: Button
var _new: Button
var _name_field: LineEdit
var _keyboard: PadKeyboard
var _first_buttons: Dictionary[String, Button] = {}
## The farm asked about, or "", and what a yes does with it.
var _about: String = ""
var _on_yes: Callable


func _ready() -> void:
	add_to_group(PhoneZoom.GROUP)
	theme = PaperTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = NotebookPaper.CLOTH_DARK.darkened(0.3)
	background.self_modulate.a = 0.35  # the title's picture stays in sight [PLACEHOLDER]
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size.x = PANEL_WIDTH
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	column.add_child(header)
	var head := HBoxContainer.new()
	header.add_child(head)
	var title := Label.new()
	title.text = TITLE
	title.theme_type_variation = ScopeTheme.TITLE
	head.add_child(title)
	PaperTheme.dress_title(title, &"house", PaperTheme.GREEN)
	_count = Label.new()
	_count.add_theme_color_override(&"font_color", PaperTheme.MUTED)
	_count.add_theme_font_size_override(&"font_size", FONT_TEXT)
	head.add_child(_count)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	column.add_child(glass)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override(&"separation", 12)
	glass.add_child(inner)
	_note = ScopeTheme.label("", PaperTheme.WARN, FONT_TEXT)
	inner.add_child(_note)
	_build_list(inner)
	_build_ask(inner)
	_keyboard = PadKeyboard.new()
	_keyboard.text_changed.connect(func(text: String) -> void: _name_field.text = text)
	_keyboard.finished.connect(func(_text: String) -> void: _yes.grab_focus())
	_keyboard.cancelled.connect(func() -> void: _yes.grab_focus())
	add_child(_keyboard)
	show_list()


func _build_list(parent: Node) -> void:
	_list_view = VBoxContainer.new()
	_list_view.add_theme_constant_override(&"separation", 12)
	parent.add_child(_list_view)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = LIST_HEIGHT
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_list_view.add_child(scroll)
	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override(&"separation", 10)
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	FieldPanel.ring_room(scroll).add_child(_cards)
	var row := _row(_list_view)
	_new = _button(row, "START A NEW FARM", _on_new)
	FieldPanel.set_primary(_new)
	PaperTheme.tint(_button(row, "BACK", closed.emit), PaperTheme.PEACH)


func _build_ask(parent: Node) -> void:
	_ask_view = VBoxContainer.new()
	_ask_view.add_theme_constant_override(&"separation", 18)
	parent.add_child(_ask_view)
	_ask = ScopeTheme.label("", PaperTheme.INK, FONT_NAME)
	_ask_view.add_child(_ask)
	_name_field = LineEdit.new()
	_name_field.max_length = Loadout.MAX_NAME
	_name_field.add_theme_font_size_override(&"font_size", FONT_NAME)
	_name_field.text_submitted.connect(func(_text: String) -> void: _on_yes.call())
	_name_field.gui_input.connect(_on_name_input)
	_ask_view.add_child(_name_field)
	var row := _row(_ask_view)
	_yes = _button(row, "", func() -> void: _on_yes.call())
	_back = _button(row, "BACK", _back_to_list)
	PaperTheme.tint(_back, PaperTheme.PEACH)


func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 12)
	parent.add_child(row)
	return row


func _button(parent: Node, text: String, on_pressed: Callable, font_size: int = 20) -> Button:
	var button: Button = ScopeTheme.button(text, font_size)
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button


## Shows the farms as they are now, with `note` above them.
func show_list(note: String = "") -> void:
	var farms: Array[Dictionary] = SaveGame.farms()
	_count.text = COUNT_LINE % [farms.size(), FarmShelf.MOST]
	_say(note)
	for card: Node in _cards.get_children():
		_cards.remove_child(card)
		card.queue_free()
	_first_buttons.clear()
	for farm: Dictionary in farms:
		_first_buttons[farm["path"]] = _add_card(farm)
	_back_to_list()


func _back_to_list() -> void:
	var focus: Button = _new if _first_buttons.is_empty() else _first_buttons.values()[0]
	focus = _first_buttons.get(_about, focus)
	_about = ""
	_list_view.show()
	_ask_view.hide()
	focus.grab_focus()


func _say(note: String) -> void:
	_note.text = note
	_note.visible = note != ""


## Returns the card's first button that can be pressed.
func _add_card(farm: Dictionary) -> Button:
	var damaged: bool = farm["problem"] != ""
	var pastel: Color = PaperTheme.PEACH if damaged else PASTELS[_cards.get_child_count() % PASTELS.size()]
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override(&"panel", PaperTheme.pastel_box(pastel))
	_cards.add_child(holder)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	holder.add_child(row)
	row.add_child(PaperSticker.new(&"care" if damaged else &"house", pastel, CARD_STICKER))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	texts.add_child(ScopeTheme.label(farm["name"], PaperTheme.INK, FONT_NAME))
	texts.add_child(ScopeTheme.label(facts_text(farm), PaperTheme.MUTED, FONT_TEXT))
	if damaged:
		texts.add_child(ScopeTheme.label(problem_text(farm), PaperTheme.WARN, FONT_TEXT))
	var open: Button = _button(row, "OPEN", _on_open.bind(farm["path"]), FONT_TEXT)
	open.disabled = not farm["loads"]
	open.focus_mode = Control.FOCUS_ALL if farm["loads"] else Control.FOCUS_NONE
	FieldPanel.set_primary(open)
	var rename: Button = _button(row, "RENAME", _ask_name.bind(farm), FONT_TEXT)
	PaperTheme.tint(_button(row, "REMOVE", _ask_remove.bind(farm), FONT_TEXT), PaperTheme.PEACH)
	for button: Node in row.get_children():
		if button is Button:
			button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return open if farm["loads"] else rename


## Why a farm needs care. The reasons name the file by its path on the disk, which says nothing here.
static func problem_text(farm: Dictionary) -> String:
	return BACKUP_LINE if farm["loads"] else RegEx.create_from_string("user://\\S+").sub(farm["problem"], "This farm's file", true)


static func facts_text(farm: Dictionary) -> String:
	var played: String = played_text(farm["played"], Time.get_unix_time_from_system())
	if farm["loads"]:
		return FACTS_LINE % [SP811.integer(farm["day"]), farm["level"], SP811.integer(farm["credits"]), played]
	return LOST_LINE % [SP811.integer(farm["day"]), played] if farm.has("day") else played


## "Played today", "Played yesterday" or "Played 3 days ago", by this PC's own date.
static func played_text(at: float, now: float) -> String:
	var shift: float = Time.get_time_zone_from_system()["bias"] * 60.0
	var days: int = floori((now + shift) / 86400.0) - floori((at + shift) / 86400.0)
	if days <= 0:
		return "Played today"
	return "Played yesterday" if days == 1 else "Played %s days ago" % SP811.integer(days)


func _on_open(path: String) -> void:
	opened.emit(SaveGame.continue_farm(path))


func _on_new() -> void:
	var problem: String = SaveGame.new_farm_problem()
	if problem != "":
		_say(problem)
	else:
		new_farm.emit()


func _ask_about(farm: Dictionary, question: String, yes: String, on_yes: Callable) -> void:
	_about = farm["path"]
	_on_yes = on_yes
	_say("")
	_ask.text = question
	_yes.text = yes
	_name_field.visible = false
	_list_view.hide()
	_ask_view.show()
	_back.grab_focus()


func _ask_remove(farm: Dictionary) -> void:
	_ask_about(farm, REMOVE_LINE % [farm["name"], FarmShelf.REMOVED], "REMOVE", func() -> void:
		show_list(SaveGame.remove_farm(_about)))


func _ask_name(farm: Dictionary) -> void:
	_ask_about(farm, RENAME_LINE % [farm["name"], Loadout.MAX_NAME], "RENAME", func() -> void:
		show_list(SaveGame.rename_farm(_about, _name_field.text)))
	_name_field.text = farm["name"]
	_name_field.visible = true
	_name_field.edit()
	_name_field.select_all()
	if Controls.shown_pad():
		_keyboard.open(_name_field.text)


## A on a pad opens the keys, as in the character picker.
func _on_name_input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if pad != null and pad.pressed and pad.button_index == JOY_BUTTON_A:
		accept_event()
		_keyboard.open(_name_field.text)


func _unhandled_input(event: InputEvent) -> void:
	if _keyboard.visible or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _ask_view.visible:
		_back_to_list()
	else:
		closed.emit()
