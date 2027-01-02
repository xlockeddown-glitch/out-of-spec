class_name PickerUI
extends Control
## The picker: name your character and choose its six parts (head, upper body, lower
## body, chassis, power unit, wheels). P opens it on the farm, in the dome, in the tunnels
## and on Phobos; the pad reaches it through the actions menu. The arrow buttons (or the
## pad's left and right) cycle a slot; APPLY asks for the change through FarmCommands, so
## the host checks it and syncs it to everyone, and a player only ever changes their own
## loadout. Who the player is changes at once, for free. A new farm, and a guest's first visit,
## open ChooseHeroUI by this page's offer. Every word, size and number here
## is a [PLACEHOLDER].

## A line for the log by the speedometer.
signal line(text: String)

const TITLE: String = "CHARACTER AND TRACTOR"
const ACTION: StringName = &"open_picker"
const NAME_PROMPT: String = "NAME"
const NAME_HINT: String = "Name your character"
const RENAME_TEXT: String = "PAD"
const APPLY_TEXT: String = "APPLY"
const BACK_TEXT: String = "CLOSE"
const HERO_TITLE: String = "WHO YOU ARE"
const NO_TRADE_OFF: String = "This only changes the look, not how it drives."
const FINISH_TITLES: Dictionary[StringName, String] = { FinishLook.TRACTOR: "TRACTOR FINISH", FinishLook.SUIT: "SUIT FINISH" }
const BUY_TEXT: String = "BUY  %s CR"
const SURE_TEXT: String = "SURE?  %s CR"
const WEAR_TEXT: String = "WEAR"
const WORN_TEXT: String = "ON"
const SURE_NOTE: String = "%s costs %s CR from the farm's wallet, which holds %s. Press again to buy it."
const BOUGHT_NOTE: String = "%s is yours. Press WEAR to put it on."
const FINISH_BUTTON_WIDTH: float = 190.0
const FINISH_LINE_HEIGHT: float = 48.0
const NOTE_HEIGHT: float = 52.0
## Kept free above and below the panel. Where the rows don't fit, they scroll.
const SCREEN_EDGE: float = 12.0
const SLOT_WIDTH: float = 190.0
const PART_WIDTH: float = 330.0
const PANEL_WIDTH: float = 1220.0
const BODY_SEPARATION: int = 14

## Set when a new farm starts, or when a guest joins a farm with no saved loadout yet:
## the next picker opens the page to choose a character once, then clears this.
static var offer_next: bool = false
## Set when a farm opens: one line then says once that a player can choose who they are.
static var tell_next: bool = false


## True when a guest has joined a farm without having applied a loadout.
static func should_offer_for_guest(farm: Node = GameState, is_guest: bool = FarmCommands.guest) -> bool:
	if not is_guest or farm.local_player_id == "":
		return false
	var entry: Dictionary = farm.player_loadouts.get(farm.local_player_id, {})
	if farm.has_chosen_hero(farm.local_player_id):
		return false
	return entry.get("name", "") == "" and entry.get("parts", {}).is_empty()

var _hero: String = ""
var _hero_label: Label
var _heroes_asked: int = 0
var _parts: Dictionary = {}
var _coat_color: String = ""
var _coat_row: HBoxContainer
var _coat_label: Label
var _poncho: String = ""
var _poncho_row: HBoxContainer
var _poncho_label: Label
var _poncho_chip: ColorRect
var _name_field: LineEdit
var _rename_button: Button
var _keyboard: PadKeyboard
var _part_labels: Dictionary[StringName, Label] = {}
var _trade_labels: Dictionary[StringName, Label] = {}
var _prev_buttons: Dictionary[StringName, Button] = {}
var _next_buttons: Dictionary[StringName, Button] = {}
var _finish_shown: Dictionary[StringName, String] = {}
var _finish_labels: Dictionary[StringName, Label] = {}
var _finish_lines: Dictionary[StringName, Label] = {}
var _finish_buttons: Dictionary[StringName, Button] = {}
## The finish whose BUY was pressed once: the next press buys it.
var _sure_of: String = ""
## When that press was, in ticks (ms). It lapses after SURE_LAPSE_MSEC, and a press sooner than SURE_DELAY_MSEC after it is a double tap and buys nothing.
var _sure_at: int = 0
const SURE_LAPSE_MSEC: int = 5000
const SURE_DELAY_MSEC: int = 400
var _finish_asked: bool = false
var _visit: int = 0
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _panel: PanelContainer
var _preview: PickerPreview
var _note: Label
var _apply_button: Button
var _close_button: Button
var _glyph: Label
## What had the focus when the picker opened: it gets it back.
var _focus_before: Control
## The rover's input block as it was when the picker opened: it goes back to that.
var _blocked_before: bool = false


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = PaperTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	var title := Label.new()
	title.text = TITLE
	title.theme_type_variation = ScopeTheme.TITLE
	title.add_theme_font_size_override(&"font_size", 50)
	header.add_child(title)
	PaperTheme.dress_title(title, &"person", PaperTheme.BLUE)
	column.add_child(header)
	var body := HBoxContainer.new()
	body.add_theme_constant_override(&"separation", BODY_SEPARATION)
	column.add_child(body)
	var card := PanelContainer.new()
	card.theme_type_variation = ScopeTheme.PHONE_CARD
	card.add_theme_stylebox_override(&"panel", PaperTheme.pastel_box(PaperTheme.MINT))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	_preview = PickerPreview.new()
	body.add_child(_preview)
	_scroll = ScrollContainer.new()
	_scroll.name = &"Rows"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	card.add_child(_scroll)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 10)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(rows)
	_rows = rows
	_panel = panel
	rows.minimum_size_changed.connect(_fit)
	resized.connect(_fit)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override(&"separation", 12)
	_hero_label = ScopeTheme.label("", ScopeTheme.CARD_INK, 24)
	_hero_label.name = &"HeroLabel"
	_color_row(rows, "hero", HERO_TITLE, cycle_hero, _hero_label).show()
	rows.move_child(rows.get_node(^"Row_hero"), 0)
	rows.add_child(name_row)
	var name_label: Label = PlanBoardUI._label(NAME_PROMPT, ScopeTheme.CARD_INK, 20)
	name_label.custom_minimum_size = Vector2(SLOT_WIDTH, 0)
	name_row.add_child(name_label)
	_name_field = LineEdit.new()
	_name_field.name = &"NameField"
	_name_field.max_length = Loadout.MAX_NAME
	# Enter must not leave a focused field that no longer types (a "p" would close us).
	_name_field.keep_editing_on_text_submit = true
	_name_field.placeholder_text = NAME_HINT
	_name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_field.add_theme_font_size_override(&"font_size", 22)
	_name_field.gui_input.connect(_on_name_field_input)
	name_row.add_child(_name_field)
	_rename_button = Button.new()
	_rename_button.name = &"RenamePad"
	_rename_button.text = RENAME_TEXT
	_rename_button.add_theme_font_size_override(&"font_size", 20)
	_rename_button.pressed.connect(open_keyboard)
	name_row.add_child(_rename_button)
	for slot: StringName in Loadout.SLOTS:
		_add_row(rows, slot)
		if slot == Loadout.LOWER:
			_add_finish_row(rows, FinishLook.SUIT)
			_add_coat_row(rows)
			_add_poncho_row(rows)
	_add_finish_row(rows, FinishLook.TRACTOR)
	GameState.loadouts_changed.connect(_show_finishes)
	GameState.loadouts_changed.connect(_show_hero)
	GameState.umbra_changed.connect(_show_poncho_unlock)
	_note = PlanBoardUI._label("", ScopeTheme.CARD_INK_MUTED, 18)
	_note.name = &"Note"
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Room for two lines, so that an answer never makes the panel jump.
	_note.custom_minimum_size = Vector2(0, NOTE_HEIGHT)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 12)
	column.add_child(buttons)
	buttons.add_child(_note)
	_apply_button = Button.new()
	_apply_button.name = &"Apply"
	_apply_button.text = APPLY_TEXT
	_apply_button.add_theme_font_size_override(&"font_size", 22)
	_apply_button.pressed.connect(apply)
	buttons.add_child(_apply_button)
	_close_button = Button.new()
	_close_button.name = &"Close"
	_close_button.text = "%s  (%s)" % [BACK_TEXT, Controls.key_label(&"ui_cancel")]
	_close_button.add_theme_font_size_override(&"font_size", 22)
	_close_button.pressed.connect(close)
	_glyph = ScopeTheme.badge(&"ui_cancel")
	_close_button.add_child(_glyph)
	buttons.add_child(_close_button)
	_keyboard = PadKeyboard.new()
	_keyboard.text_changed.connect(_on_keyboard_text)
	_keyboard.finished.connect(_on_keyboard_finished)
	_keyboard.cancelled.connect(_on_keyboard_cancelled)
	add_child(_keyboard)
	hide()
	if offer_next:
		offer_next = false
		ChooseHeroUI.open_beside.call_deferred(self)


## The rows take the height they need, or what the screen leaves them.
func _fit() -> void:
	var card := _scroll.get_parent() as Control
	var around: float = _panel.get_combined_minimum_size().y - (card.get_parent() as Control).get_combined_minimum_size().y \
			+ card.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = maxf(minf(_rows.get_combined_minimum_size().y, size.y - 2.0 * SCREEN_EDGE - around), 0.0)


func _add_row(rows: VBoxContainer, slot: StringName) -> void:
	var row := HBoxContainer.new()
	row.name = "Row_%s" % slot
	row.add_theme_constant_override(&"separation", 12)
	rows.add_child(row)
	var title: Label = PlanBoardUI._label(String(Loadout.SLOT_TITLES[slot]), ScopeTheme.CARD_INK, 20)
	title.custom_minimum_size = Vector2(SLOT_WIDTH, 0)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var prev := Button.new()
	prev.name = "Prev_%s" % slot
	prev.text = "<"
	prev.add_theme_font_size_override(&"font_size", 22)
	prev.pressed.connect(cycle.bind(slot, -1))
	row.add_child(prev)
	var words := VBoxContainer.new()
	words.custom_minimum_size = Vector2(PART_WIDTH, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var part_label: Label = PlanBoardUI._label("", ScopeTheme.CARD_INK, 22)
	part_label.name = &"Part"
	words.add_child(part_label)
	var trade: Label = PlanBoardUI._label("", ScopeTheme.CARD_INK_MUTED, 16)
	trade.name = &"TradeOff"
	words.add_child(trade)
	var next := Button.new()
	next.name = "Next_%s" % slot
	next.text = ">"
	next.add_theme_font_size_override(&"font_size", 22)
	next.pressed.connect(cycle.bind(slot, 1))
	row.add_child(next)
	_part_labels[slot] = part_label
	_trade_labels[slot] = trade
	_prev_buttons[slot] = prev
	_next_buttons[slot] = next


## Turns through every finish of a kind, bought or not, and buys or wears the one shown.
func _add_finish_row(rows: VBoxContainer, kind: StringName) -> void:
	var row := HBoxContainer.new()
	row.name = "Row_finish_%s" % kind
	row.add_theme_constant_override(&"separation", 12)
	rows.add_child(row)
	var title: Label = PlanBoardUI._label(FINISH_TITLES[kind], ScopeTheme.CARD_INK, 20)
	title.custom_minimum_size = Vector2(SLOT_WIDTH, 0)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	for step: int in [-1, 1]:
		var turn := Button.new()
		turn.name = "%s_finish_%s" % ["Prev" if step < 0 else "Next", kind]
		turn.text = "<" if step < 0 else ">"
		turn.add_theme_font_size_override(&"font_size", 22)
		turn.pressed.connect(cycle_finish.bind(kind, step))
		row.add_child(turn)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	row.move_child(words, 2)
	_finish_labels[kind] = PlanBoardUI._label("", ScopeTheme.CARD_INK, 22)
	_finish_lines[kind] = PlanBoardUI._label("", ScopeTheme.CARD_INK_MUTED, 16)
	# Room for two lines, so that turning through them never moves the rows below.
	_finish_lines[kind].custom_minimum_size = Vector2(0, FINISH_LINE_HEIGHT)
	words.add_child(_finish_labels[kind])
	words.add_child(_finish_lines[kind])
	var button := Button.new()
	button.name = "Get_finish_%s" % kind
	button.custom_minimum_size = Vector2(FINISH_BUTTON_WIDTH, 0)
	button.add_theme_font_size_override(&"font_size", 20)
	button.pressed.connect(press_finish.bind(kind))
	button.focus_exited.connect(disarm_finish)
	row.add_child(button)
	_finish_buttons[kind] = button


func cycle_finish(kind: StringName, step: int) -> void:
	if _keyboard != null and _keyboard.visible:
		return
	var ids: Array[String] = FinishLook.ids_of(kind)
	_finish_shown[kind] = ids[posmod(ids.find(_finish_shown.get(kind, "")) + step, ids.size())]
	_sure_of = ""
	_note.text = ""
	_show_finishes()


## Forgets a first BUY press: focus went to another row, or time ran out.
func disarm_finish() -> void:
	if _sure_of == "":
		return
	_sure_of = ""
	_note.text = ""
	_show_finishes()


func shown_finish(kind: StringName) -> String:
	return _finish_shown.get(kind, FinishLook.PLAIN[kind])


## BUY asks once more with the price, the second press buys, and WEAR puts it on.
func press_finish(kind: StringName) -> void:
	var id: String = shown_finish(kind)
	if _finish_asked or (_keyboard != null and _keyboard.visible) or GameState.finish_worn(kind, GameState.local_player_id) == id:
		return
	var title: String = FinishLook.shown_name(id)
	var cost: String = SP811.integer(FinishLook.price(id))
	if _has_finish(kind, id):
		_note.text = await _ask_finish(id)
	elif GameState.credits < FinishLook.price(id):
		_sure_of = ""
		_note.text = FinishLook.SHORT_TEXT % [title, cost, SP811.integer(GameState.credits)]
	elif _sure_of != id or Time.get_ticks_msec() - _sure_at > SURE_LAPSE_MSEC:
		_sure_of = id
		_sure_at = Time.get_ticks_msec()
		_note.text = SURE_NOTE % [title, cost, SP811.integer(GameState.credits)]
	elif Time.get_ticks_msec() - _sure_at < SURE_DELAY_MSEC:
		return  # a double tap: the first press stands, and nothing is bought
	else:
		_sure_of = ""
		var refusal: String = await _ask_finish(id, true)
		_note.text = refusal if refusal != "" else BOUGHT_NOTE % title
	_show_finishes()


func _ask_finish(id: String, buy: bool = false) -> String:
	_finish_asked = true
	var answer: Variant = await FarmCommands.request(&"buy_finish", [id]) if buy else await FarmCommands.request(&"wear_finish", [id])
	_finish_asked = false
	return answer if answer is String else ""


func _has_finish(kind: StringName, id: String) -> bool:
	return id == FinishLook.PLAIN[kind] or id in GameState.finishes_of(GameState.local_player_id)


func _show_finishes() -> void:
	if not is_node_ready():
		return
	for kind: StringName in FinishLook.KINDS:
		var id: String = shown_finish(kind)
		_finish_labels[kind].text = FinishLook.shown_name(id)
		_finish_lines[kind].text = FinishLook.line(id)
		var cost: String = SP811.integer(FinishLook.price(id))
		if GameState.finish_worn(kind, GameState.local_player_id) == id:
			_finish_buttons[kind].text = WORN_TEXT
		elif _has_finish(kind, id):
			_finish_buttons[kind].text = WEAR_TEXT
		else:
			_finish_buttons[kind].text = (SURE_TEXT if _sure_of == id else BUY_TEXT) % cost
	_preview.show_finishes(shown_finish(FinishLook.SUIT), shown_finish(FinishLook.TRACTOR))


func _color_row(rows: VBoxContainer, id: String, caption: String, cycle_color: Callable, label: Label, chip: ColorRect = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Row_" + id
	row.add_theme_constant_override(&"separation", 12)
	rows.add_child(row)
	var title: Label = PlanBoardUI._label(caption, ScopeTheme.CARD_INK, 20)
	title.custom_minimum_size = Vector2(SLOT_WIDTH, 0)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var previous: Button
	for step: int in [-1, 1]:
		var turn := Button.new()
		turn.name = ("Prev_" if step < 0 else "Next_") + id
		turn.text = "<" if step < 0 else ">"
		turn.add_theme_font_size_override(&"font_size", 22)
		turn.pressed.connect(cycle_color.bind(step))
		row.add_child(turn)
		if step < 0:
			previous = turn
			if chip != null:
				row.add_child(chip)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
		else:
			turn.focus_neighbor_left = turn.get_path_to(previous)
			previous.focus_neighbor_right = previous.get_path_to(turn)
	row.hide()
	return row


func _add_coat_row(rows: VBoxContainer) -> void:
	_coat_label = PlanBoardUI._label("", ScopeTheme.CARD_INK, 22)
	_coat_label.name = &"CoatColorLabel"
	_coat_row = _color_row(rows, "coat_color", "LAB COAT COLOR", cycle_coat_color, _coat_label)


func _add_poncho_row(rows: VBoxContainer) -> void:
	_poncho_label = ScopeTheme.label("", ScopeTheme.CARD_INK, 22)
	_poncho_label.name = &"PonchoLabel"
	_poncho_chip = ColorRect.new()
	_poncho_chip.custom_minimum_size = Vector2(28, 28)
	_poncho_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_poncho_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poncho_row = _color_row(rows, "poncho", "PONCHO", cycle_poncho, _poncho_label, _poncho_chip)


## A farm from before there was a choice: one line says once where to make it.
func _tell_old_farm() -> void:
	if SceneSwitcher.swap_pending() or RoverController.input_blocked or QuestsUI.other_panel_open(get_tree(), self):
		return
	tell_next = false
	if GameState.has_chosen_hero(GameState.local_player_id):
		return
	var tip: String = HazardHints.tell(&"hero", GameState.local_player_id)
	if tip != "":
		line.emit(tip)


## Turns to the next character, or the one before. It is free, so it counts at once, for the friend too.
func cycle_hero(step: int) -> void:
	if _keyboard != null and _keyboard.visible:
		return
	var ids: Array[String] = HeroBody.ids()
	_hero = ids[posmod(ids.find(_hero) + step, ids.size())]
	_hero_label.text = HeroBody.called(_hero)
	_heroes_asked += 1
	var answer: Variant = await FarmCommands.request(&"set_hero", [_hero])
	if not is_instance_valid(self):
		return
	_heroes_asked -= 1
	if answer is String and answer != "":
		_note.text = answer
	_show_hero()
	_preview.face_front()
	_preview.walker_model().cheer()


## The character the farm says this player is, unless a newer press is still on its way there.
func _show_hero() -> void:
	if not is_node_ready() or _heroes_asked > 0:
		return
	_hero = GameState.hero_of(GameState.local_player_id)
	_hero_label.text = HeroBody.called(_hero)


func cycle_poncho(step: int) -> void:
	if _keyboard.visible or not _poncho_row.visible:
		return
	_poncho = Cosmetics.step_poncho(_poncho, step)
	_show_parts()


func cycle_coat_color(step: int) -> void:
	if _keyboard != null and _keyboard.visible:
		return
	_coat_color = Cosmetics.step_coat_color(_coat_color, step)
	_show_parts()


func _process(_delta: float) -> void:
	if tell_next and not visible and line.has_connections():
		_tell_old_farm()
	if visible:
		ScopeTheme.refresh_badge(_glyph)
		if _sure_of != "" and Time.get_ticks_msec() - _sure_at > SURE_LAPSE_MSEC:
			disarm_finish()


func _unhandled_input(event: InputEvent) -> void:
	if _keyboard != null and _keyboard.visible:
		return
	var key := event as InputEventKey
	var toggled: bool = event.is_action_pressed(ACTION)
	if not visible:
		if toggled and not QuestsUI.other_panel_open(get_tree(), self):
			get_viewport().set_input_as_handled()
			open()
		return
	if toggled and _name_field.has_focus():
		# A letter typed into the name is not the toggle; Esc still closes.
		get_viewport().set_input_as_handled()
	elif toggled or event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif key != null or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


## Shows the picker with the local player's current loadout.
func open() -> void:
	_visit += 1
	if not visible:
		_blocked_before = RoverController.input_blocked
		_focus_before = get_viewport().gui_get_focus_owner()
	RoverController.input_blocked = true
	var own: Dictionary = GameState.loadout_of(GameState.local_player_id)
	_parts = (own["parts"] as Dictionary).duplicate()
	_coat_color = str(own.get("coat_color", ""))
	_poncho = own.poncho
	_name_field.text = String(own["name"])
	_note.text = ""
	_sure_of = ""
	for kind: StringName in FinishLook.KINDS:
		_finish_shown[kind] = GameState.finish_worn(kind, GameState.local_player_id)
	_show_finishes()
	_show_parts()
	_show_hero()
	show()
	_next_buttons[Loadout.SLOTS[0]].grab_focus()


## Hides the picker and gives the focus back to what had it before open().
func close() -> void:
	if _keyboard != null and _keyboard.visible:
		_keyboard.close()
	if visible:
		RoverController.input_blocked = _blocked_before
	hide()
	var before: Control = _focus_before
	_focus_before = null
	if is_instance_valid(before) and before.is_inside_tree() and before.is_visible_in_tree():
		before.grab_focus()
	else:
		var owner: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if owner != null and is_ancestor_of(owner):
			owner.release_focus()


## If the picker is torn down while open, the rover gets its controls back.
func _exit_tree() -> void:
	if visible:
		RoverController.input_blocked = _blocked_before


## Moves a slot to the next part (step 1) or the one before (step -1), wrapping round.
func cycle(slot: StringName, step: int) -> void:
	if _keyboard != null and _keyboard.visible:
		return
	var count: int = Loadout.parts_of(slot).size()
	var at: int = Loadout.index_of(slot, _parts.get(slot, ""))
	_parts[slot] = Loadout.parts_of(slot)[posmod(at + step, count)]["id"]
	_show_parts()


## Opens the on-screen pad keyboard for the character name field.
func open_keyboard() -> void:
	if _keyboard == null or not visible:
		return
	_keyboard.open(_name_field.text, Loadout.MAX_NAME)


func _on_name_field_input(event: InputEvent) -> void:
	if not visible or (_keyboard != null and _keyboard.visible):
		return
	if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_A:
		get_viewport().set_input_as_handled()
		open_keyboard()


func _on_keyboard_text(value: String) -> void:
	_name_field.text = value


func _on_keyboard_finished(value: String) -> void:
	_name_field.text = value
	if is_inside_tree() and visible:
		_next_buttons[Loadout.SLOTS[0]].grab_focus()


func _on_keyboard_cancelled() -> void:
	_name_field.text = _keyboard.text()
	if is_inside_tree() and visible:
		_next_buttons[Loadout.SLOTS[0]].grab_focus()


## The part ids as picked now.
func chosen() -> Dictionary:
	return _parts.duplicate()


func chosen_name() -> String:
	return _name_field.text


func set_chosen_name(text: String) -> void:
	_name_field.text = text


func _show_parts() -> void:
	for slot: StringName in Loadout.SLOTS:
		var entry: Dictionary = Loadout.part(slot, _parts.get(slot, ""))
		_part_labels[slot].text = String(entry["name"])
		var trade: String = String(entry["trade_off"])
		_trade_labels[slot].text = trade if trade != "" else NO_TRADE_OFF
	if _coat_row != null:
		var unlocked: bool = Cosmetics.has_lab_coat_unlock(GameState, GameState.local_player_id)
		_coat_row.visible = unlocked
		_coat_label.text = Cosmetics.coat_color_name(_coat_color)
	if _preview != null:
		_poncho_row.visible = Cosmetics.has_poncho_unlock(GameState)
		_poncho_label.text = Cosmetics.poncho_name(_poncho)
		_poncho_chip.color = UmbraPeople.PONCHOS.get(_poncho, Color.TRANSPARENT)
		_preview.show_loadout(_parts)
		_preview.walker_model().set_coat_color(_coat_color)
		_preview.walker_model().set_poncho(_poncho)


## A friend can finish the story while this is open.
func _show_poncho_unlock() -> void:
	if visible and _preview != null and _poncho_row.visible != Cosmetics.has_poncho_unlock(GameState):
		_show_parts()


## Asks for the picked loadout and name. Returns the refusal, or "" when it was taken;
## closes the picker once taken.
func apply() -> String:
	# The picker can close and open again while the host answers the first request.
	var visit: int = _visit
	var who: String = GameState.local_player_id
	var poncho: String = _poncho
	var change_poncho: bool = Cosmetics.has_poncho_unlock(GameState) and poncho != GameState.poncho(who)
	var coat: String = _coat_color
	var change_coat: bool = Cosmetics.has_lab_coat_unlock(GameState, who) and coat != GameState.lab_coat_color(who)
	var finishes: Array[String] = []
	for kind: StringName in FinishLook.KINDS:
		var id: String = shown_finish(kind)
		if _has_finish(kind, id) and id != GameState.finish_worn(kind, who):
			finishes.append(id)
	var reason: String = ""
	var answer: Variant = await FarmCommands.request(&"set_loadout", [_name_field.text, Loadout.encode(_parts)])
	if answer is String:
		reason = answer
	if reason == "" and change_coat:
		var coat_answer: Variant = await FarmCommands.request(&"set_lab_coat_color", [coat])
		if coat_answer is String:
			reason = coat_answer
	if reason == "" and change_poncho:
		var poncho_answer: Variant = await FarmCommands.request(&"set_poncho", [poncho])
		if poncho_answer is String:
			reason = poncho_answer
	for id: String in finishes:
		if reason == "" and is_instance_valid(self):
			reason = await _ask_finish(id)
	if is_instance_valid(self) and visible and visit == _visit:
		if reason == "":
			close()
		else:
			_note.text = reason
	return reason
