class_name CertaintyUI
extends CanvasLayer
## The radio call with Certainty Plus: Chet and what he reads out on one side; the small print, the
## one choice and the folder on the other. It shows only the shared state, so a guest sees what the
## host sees; every step is a command to the host. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"certainty_screen"
## The company's own green, for what its stickers say. Not the palette's teal: that one means that
## something was found in tolerance.
const GREEN := Color("#8CD44B")
const GREEN_ON_PAPER := Color("#2F6B12")
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const BODY: int = 24
const SMALL: int = 22
## Rows shown before "and n more": what is under the stickers, and the folder's newest.
const UNDER_ROWS: int = 4
const FOLDER_ROWS: int = 5

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _panel := PanelContainer.new()
var _page := HBoxContainer.new()
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, 22)
var _stops: Array[Button] = []
var _footer: Array[Button] = []
## The folder is shown in place of the call.
var _folder_open: bool = false


static func line(key: String) -> String:
	return CertaintyCase.line(key)


## True if the radio is Certainty Plus's now: the call is open, or another panel is in the way.
static func open_for(from: Node) -> bool:
	if GameState.certainty_stage == "":
		return false
	if not is_instance_valid(from) or not from.is_inside_tree():
		return true
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) == null and not QuestsUI.other_panel_open(tree):
		var scene: Node = tree.current_scene if tree.current_scene != null else from
		scene.add_child(CertaintyUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override(&"panel", style)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = _column(_panel, 10)
	_text(column, _title(), 30, ScopeTheme.INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override(&"separation", 10)
	column.add_child(_page)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_message.custom_minimum_size = Vector2(480, 64)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	for key: String in _footer_keys():
		var button: Button = PlanBoardUI._button(line("ui_" + key))
		button.add_theme_font_size_override(&"font_size", BODY)
		button.custom_minimum_size = Vector2(150, 52)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.set_meta(&"station_key", key)
		button.pressed.connect({ "folder": _turn_page, "notebook": _open_notebook, "crates": _open_crates, "radio": _open_radio, "close": close }[key])
		footer.add_child(button)
		_footer.append(button)
	get_viewport().size_changed.connect(_fit)
	for changed: Signal in [GameState.certainty_changed, GameState.jobs_changed, GameState.farm_loaded]:
		changed.connect(_changed)
	GameState.calibration_recorded.connect(_changed.unbind(1))
	_fit()
	_refresh()


func _title() -> String:
	return line("ui_title")


## The footer's buttons. Focus starts on one only when there is nothing else.
func _footer_keys() -> Array[String]:
	if GameState.errands_stage != "":
		return ["folder", "notebook", "crates", "close"]
	return ["folder", "notebook", "close"]


func _fit() -> void:
	_panel.custom_minimum_size = get_viewport().get_visible_rect().size.min(Vector2(1480, 860)) - Vector2.ONE * 24


# --- Building -----------------------------------------------------------------------

func _column(parent: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", gap)
	parent.add_child(column)
	return column


func _card(parent: Control, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 12))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column: VBoxContainer = _column(panel, 6)
	_text(column, title, 26)
	return column


func _text(parent: Control, said: String, size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String) -> void:
	var button: Button = PlanBoardUI._button(PlayerText.glue(caption))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.custom_minimum_size.y = 48
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", INK)
	button.set_meta(&"station_key", key)
	button.pressed.connect(_job.bind(key))
	parent.add_child(button)
	_stops.append(button)


## Draws the page afresh from the state. Focus stays on the same button. A new page starts on Close,
## so a second press on the answer never subscribes.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var stage: String = GameState.certainty_stage
	if stage == "":
		close()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var was: String = str(focused.get_meta(&"station_key", "")) if focused in _stops else ""
	_stops.clear()
	for child: Node in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	_build_page(stage)
	_stops.append_array(_footer)
	var next: Button = button_for(was)
	if next == null:
		next = _stops[0] if stage == "called" and not _folder_open else _footer[-1]
	next.grab_focus()


func _build_page(stage: String) -> void:
	_footer[0].text = line("ui_call") if _folder_open else line("ui_folder") % SP811.integer(CertaintyCase.records(GameState).size())
	if _folder_open:
		_build_folder()
	elif CollapseCase.stage_of(GameState) != "":
		_build_recording(CollapseCase.stage_of(GameState))
	elif stage == "called":
		var ringing: VBoxContainer = _card(_page, line("ui_chet"))
		_text(ringing, line("ui_ringing"), BODY)
		_button(ringing, "hear", line("ui_answer"))
	else:
		var said: VBoxContainer = _card(_page, line("ui_chet"))
		for part: String in CertaintyCase.lines("ui_on" if stage == "subscribed" else "ui_offer"):
			_text(said, part)
		if stage == "subscribed":
			_build_under(said)
		_build_terms(_card(_page, line("ui_print")), stage)


## Nobody answers any more: what is on the line, and which of the farm's own are still to be redone.
func _build_recording(stage: String) -> void:
	var said: VBoxContainer = _card(_page, line("ui_recording"))
	for part: String in CertaintyCase.lines("ui_" + stage):
		_text(said, part, BODY)
	var suspect: Dictionary = CollapseCase.still_suspect(GameState)
	if suspect.is_empty():
		_text(said, line("ui_suspect_none"))
		return
	_text(said, line("ui_suspect"), 26)
	for id: String in suspect.keys().slice(0, UNDER_ROWS):
		_text(said, line("ui_suspect_row") % [GameState.instrument_name(id), SP811.integer(suspect[id])])
	if suspect.size() > UNDER_ROWS:
		_text(said, line("ui_under_more") % SP811.integer(suspect.size() - UNDER_ROWS))


## What the stickers say, in the company's green, and what is under each of them.
func _build_under(card: VBoxContainer) -> void:
	_text(card, line("ui_under"), 26)
	var under: Array[String] = CertaintyCase.under_the_stickers(GameState)
	if under.is_empty():
		_text(card, line("ui_under_none"))
		return
	_text(card, line("sticker"), SMALL, GREEN_ON_PAPER)
	for row: String in under.slice(0, UNDER_ROWS):
		_text(card, row)
	if under.size() > UNDER_ROWS:
		_text(card, line("ui_under_more") % SP811.integer(under.size() - UNDER_ROWS))


func _build_terms(card: VBoxContainer, stage: String) -> void:
	var price: String = SP811.integer(CertaintyCase.price())
	for term: String in CertaintyCase.lines("ui_terms"):
		_text(card, "•  " + (term % price if term.contains("%s") else term))
	if stage == "subscribed":
		_button(card, "cancel", line("ui_cancel"))
	else:
		_button(card, "subscribe", line("ui_subscribe") % price)


## The as-founds taken under a sticker, the newest first.
func _build_folder() -> void:
	var rows: Array[Dictionary] = CertaintyCase.records(GameState)
	var out: int = rows.filter(func(row: Dictionary) -> bool:
		return str(row.get("as_found_result", row.get("result", ""))) == CalUncertainty.FAIL).size()
	var card: VBoxContainer = _card(_page, line("ui_folder_title") % [CertaintyCase.counted("found", rows.size()), SP811.integer(out)])
	if rows.is_empty():
		_text(card, line("ui_folder_none"))
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.day) > int(b.day))
	for row: Dictionary in rows.slice(0, FOLDER_ROWS):
		var who: String = str(row.customer) if row.has("job_id") else GameState.instrument_name(row.instrument_id, true)
		_text(card, line("ui_folder_row") % [SP811.integer(int(row.day)), who, CertaintyCase.record_text(GameState, row)])
	if rows.size() > FOLDER_ROWS:
		_text(card, line("ui_folder_more") % CertaintyCase.counted("found", rows.size() - FOLDER_ROWS))


# --- Doing --------------------------------------------------------------------------

## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			return button
	return null


## Lock the choice while the host answers.
func _job(key: String) -> void:
	if _busy or _closing or button_for(key) == null:
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button not in _footer
	var answer: Variant = await _request(key)
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	_refresh()


func _request(key: String) -> Variant:
	return await FarmCommands.request(&"certainty_step", [key])


func _changed() -> void:
	if not _busy:
		_refresh()


func _turn_page() -> void:
	if not _busy:
		_folder_open = not _folder_open
		_message.text = ""
		_refresh()


## Chet's old notebook is still behind the new call sign.
func _open_notebook() -> void:
	var scene: Node = get_parent()
	free_now()
	ChetRadioUI.open_for(scene)


## Chet's guesses, once he is a courier; and back from them.
func _open_crates() -> void:
	var scene: Node = get_parent()
	free_now()
	ChetErrandsUI.open_for(scene)


func _open_radio() -> void:
	var scene: Node = get_parent()
	free_now()
	CertaintyUI.open_for(scene)


## Out of the tree at once, so another panel can open in its place.
func free_now() -> void:
	close()
	get_parent().remove_child(self)


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


# --- Keys and pad -------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var direction: int = 0
	for back: StringName in [&"ui_up", &"ui_left", &"ui_focus_prev"]:
		if event.is_action_pressed(back):
			direction = -1
	for ahead: StringName in [&"ui_down", &"ui_right", &"ui_focus_next"]:
		if direction == 0 and event.is_action_pressed(ahead):
			direction = 1
	if direction != 0 and _busy:
		_footer[-1].grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
