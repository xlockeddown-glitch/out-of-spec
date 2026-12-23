class_name AuditReportUI
extends CanvasLayer
## The page of Vance's audit report (AuditReport), in the look of the bench's Form 88-C. It shows the
## farm's audit log and changes nothing, so a guest reads the same page from the host's farm.
## The actions menu opens it at the latest audit, a clean audit's certificate on the dome's wall at that
## one. Up and down scroll, left and right move between OLDER, NEWER and CLOSE.
## Words, sizes and speeds are [PLACEHOLDER].

const GROUP: StringName = &"audit_report_screen"
const TITLE: String = "AUDIT REPORT (what Vance found)"
const HINT: String = "%s and %s scroll, %s and %s move, %s picks, %s closes."
const BODY: int = 20
const SMALL: int = 18
## A press scrolls this far, px. Held for HOLD_S, it goes on at SPEED, px per second.
const STEP: float = 80.0
const HOLD_S: float = 0.3
const SPEED: float = 1100.0
const MAX_SIZE := Vector2(1500, 960)
## How wide a column is beside the others, by how many there are.
const WIDTHS: Dictionary = { 1: [1.0], 2: [3.0, 2.0], 3: [3.0, 2.2, 5.0], 4: [3.0, 2.2, 1.2, 5.0], 6: [3.0, 2.8, 2.6, 1.8, 1.1, 5.0] }
const INK: Dictionary = { AuditReport.Tone.PLAIN: ScopeTheme.INK, AuditReport.Tone.GOOD: ScopeTheme.TEAL,
	AuditReport.Tone.WARN: ScopeTheme.AMBER, AuditReport.Tone.BAD: ScopeTheme.RED }

## The audit shown, as an index of GameState.audit_log.
var index: int = -1

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _held_s: float = 0.0
var _shade := ColorRect.new()
var _panel := PanelContainer.new()
var _title := Label.new()
var _chip_at := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _sections := VBoxContainer.new()
var _hint: Label
var _older: Button
var _newer: Button
var _close: Button


## Opens at audit_log[at], or at the latest. Not over another panel.
static func open_for(from: Node, at: int = -1) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree):
		return false
	var page := AuditReportUI.new()
	page.index = at if at >= 0 and at < GameState.audit_log.size() else GameState.audit_log.size() - 1
	(tree.current_scene if tree.current_scene != null else from).add_child(page)
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	_shade.color = Color(0, 0, 0, 0.55)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_to_group(QuestsUI.MODAL_GROUP)
	_shade.theme = ScopeTheme.theme()
	add_child(_shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(center)
	_panel.theme_type_variation = ScopeTheme.SHELL
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	var plate := PanelContainer.new()
	plate.theme_type_variation = ScopeTheme.HEADER
	column.add_child(plate)
	_title.theme_type_variation = ScopeTheme.TITLE
	_title.add_theme_font_size_override(&"font_size", 50)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	_chip_at.add_child(_title)
	plate.add_child(_chip_at)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	glass.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(glass)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	glass.add_child(_scroll)
	_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sections.add_theme_constant_override(&"separation", 12)
	_scroll.add_child(_sections)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_hint = ScopeTheme.label("", ScopeTheme.CARD_INK_MUTED, SMALL)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_hint)
	_older = _key(footer, "< OLDER", _turn.bind(-1))
	_newer = _key(footer, "NEWER >", _turn.bind(1))
	_close = _key(footer, "CLOSE  (%s)" % Controls.key_label(&"ui_cancel"), close)
	get_viewport().size_changed.connect(_fit)
	GameState.audit_completed.connect(_refresh.unbind(1))
	GameState.calibration_recorded.connect(_refresh.unbind(1))
	GameState.credits_changed.connect(_refresh.unbind(1))
	GameState.oirm_changed.connect(_refresh)
	GameState.robots_changed.connect(_refresh)
	GameState.burrow_end_changed.connect(_refresh)  # The Compliance Zone sign stops audits.
	GameState.farm_loaded.connect(_refresh)
	_fit()
	_refresh()
	_close.grab_focus()


func _key(parent: Control, text: String, pressed: Callable) -> Button:
	var button: Button = ScopeTheme.button(text)
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button


func _fit() -> void:
	_panel.custom_minimum_size = MAX_SIZE.min(get_viewport().get_visible_rect().size - Vector2(32, 32))


# --- The page -------------------------------------------------------------------------

## The page as drawn, for tests: AuditReport.page().
func shown() -> Dictionary:
	return AuditReport.page(GameState, index)


func _turn(by: int) -> void:
	index = clampi(index + by, 0, maxi(GameState.audit_log.size() - 1, 0))
	_refresh()
	_scroll.scroll_vertical = 0


## Draws the page afresh. The scroll stays, and so does the focus unless its button has gone grey.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var last: int = GameState.audit_log.size() - 1
	index = clampi(index, mini(last, 0), last)
	var page: Dictionary = shown()
	_title.text = page["title"]
	if _chip_at.get_child_count() > 1:
		var old: Node = _chip_at.get_child(1)
		_chip_at.remove_child(old)
		old.queue_free()
	if page["verdict"] != "":
		var ink: Color = INK[page["tone"]]
		var chip: PanelContainer = ScopeTheme.chip(page["verdict"], ink, ink, 24)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_chip_at.add_child(chip)
	for child: Node in _sections.get_children():
		_sections.remove_child(child)
		child.queue_free()
	if page["note"] != "":
		_sections.add_child(_text(page["note"], ScopeTheme.INK, BODY))
	for section: Dictionary in page["sections"]:
		_add_section(section)
	_older.disabled = index <= 0
	_newer.disabled = index >= last
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	if focused in [_older, _newer] and focused.disabled:
		_close.grab_focus()


static func _text(words: String, color: Color, size: int) -> Label:
	return ScopeTheme.label(PlayerText.glue(words), color, size)


func _add_section(section: Dictionary) -> void:
	var card := PanelContainer.new()
	card.theme_type_variation = ScopeTheme.CARD
	card.name = str(section["id"])
	_sections.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 5)
	card.add_child(column)
	var title: Label = ScopeTheme.label(section["title"], ScopeTheme.ENAMEL_TOP, 26)
	column.add_child(title)
	if section["note"] != "":
		column.add_child(_text(section["note"], ScopeTheme.INK_MUTED, SMALL))
	var head: Array = section["head"]
	if not head.is_empty():
		_add_row(column, head, ScopeTheme.INK_MUTED, ScopeTheme.INK_MUTED)
	for row: Dictionary in section["rows"]:
		var ink: Color = INK[row["tone"]]
		# In a table the tone marks what the row is about, at its end, and the figures stay plain.
		_add_row(column, row["cells"], ink if head.is_empty() else ScopeTheme.INK, ink)


func _add_row(parent: Control, cells: Array, ink: Color, mark: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	parent.add_child(row)
	# What needs you is marked by its name, a table of readings by its result.
	var marked: int = cells.size() - 1 if cells.size() > 3 else 0
	for i: int in cells.size():
		var cell: Label = _text(str(cells[i]), mark if i == marked else ink, BODY)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_stretch_ratio = WIDTHS[cells.size()][i]
		row.add_child(cell)


# --- Keys and pad ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_name_keys()
	var axis: float = 0.0 if _closing else Input.get_axis(&"ui_up", &"ui_down")
	_held_s = 0.0 if is_zero_approx(axis) else _held_s + delta
	if _held_s > HOLD_S:
		_scroll.scroll_vertical += roundi(axis * SPEED * delta)


func _name_keys() -> void:
	var text: String = HINT % [Controls.prompt(&"ui_up"), Controls.prompt(&"ui_down"), Controls.prompt(&"ui_left"),
		Controls.prompt(&"ui_right"), Controls.prompt(&"ui_accept"), Controls.prompt(&"ui_cancel")]
	if _hint.text != text:
		_hint.text = text


## Every key and pad press stays on the page.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	if PlaytestNotes.is_typing():
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
	elif event.is_action_pressed(&"ui_down"):
		_scroll.scroll_vertical += roundi(STEP)
	elif event.is_action_pressed(&"ui_up"):
		_scroll.scroll_vertical -= roundi(STEP)
	elif event.is_action_pressed(&"ui_page_down"):
		_scroll.scroll_vertical += roundi(_scroll.size.y * 0.9)
	elif event.is_action_pressed(&"ui_page_up"):
		_scroll.scroll_vertical -= roundi(_scroll.size.y * 0.9)
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		_step(-1)
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		_step(1)
	elif event.is_action_pressed(&"ui_accept"):
		var focused: Button = get_viewport().gui_get_focus_owner() as Button
		if focused in [_older, _newer, _close] and not focused.disabled:
			focused.pressed.emit()


## To the next button that can be pressed, that way. It stops at the ends.
func _step(by: int) -> void:
	var live: Array = [_older, _newer, _close].filter(func(button: Button) -> bool: return not button.disabled)
	var at: int = live.find(get_viewport().gui_get_focus_owner())
	live[live.size() - 1 if at < 0 else clampi(at + by, 0, live.size() - 1)].grab_focus()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()
