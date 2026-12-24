class_name UmbraPage
extends CanvasLayer
## What the viewers page and the strip page share (slice 563): one modal panel, its buttons by key,
## one line that answers, and one command at a time. Sizes are [PLACEHOLDER].

const GROUP: StringName = &"umbra_page"
const SMALL: int = 22
const WIDE: float = 1470.0
## After an answer, a second press by habit does nothing for this long. A busy flag alone would not
## do: the host's answer comes in the same frame. [PLACEHOLDER]
const HOLD_MS: int = 450

var _blocked_before: bool
var _focus_before: Control
var _busy: bool = false
var _hold_until: int = 0
var _closing: bool = false
var _panel: PanelContainer  # Made in _ready: a page refused at opening must leave no node behind.
var _buttons: Dictionary[String, Button] = {}
var _message: Label


static func line(key: String) -> String:
	return UmbraMeters.line(key)


static func _open(page: UmbraPage, from: Node) -> bool:
	var tree: SceneTree = from.get_tree()
	if page._reach() != "" or QuestsUI.other_panel_open(tree):
		page.free()
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(page)
	return true


# --- What each page fills in ------------------------------------------------------------

## Where on the farm this page is read.
func _spot() -> Vector2:
	return Vector2.INF


func _build(_column: VBoxContainer) -> void:
	pass


func _refresh() -> void:
	pass


## A stop that changes nothing when it is pressed, not even the line just said.
func _harmless() -> Button:
	return _buttons["close"]


# --- The frame ----------------------------------------------------------------------------

func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.theme = ScopeTheme.theme()
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(Color("#243337"), ScopeTheme.ENAMEL_LIP, 3, 12, 18))
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	_panel.add_child(column)
	_build(column)
	var footer: HBoxContainer = _row(column)
	_message = _text(footer, "", SMALL, ScopeTheme.AMBER)
	_message.custom_minimum_size.y = 60  # Two lines, so that an answer moves nothing.
	_button(footer, "close", line("close"), close).size_flags_horizontal = Control.SIZE_SHRINK_END
	_buttons["close"].custom_minimum_size.x = 170
	get_viewport().size_changed.connect(_fit)
	GameState.umbra_changed.connect(_changed)
	_fit()
	_refresh()
	_harmless().grab_focus()


func _fit() -> void:
	_panel.custom_minimum_size.x = minf(WIDE, get_viewport().get_visible_rect().size.x - 24.0)


func _row(parent: Control, gap: int = 10) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", gap)
	parent.add_child(row)
	return row


func _column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	return column


func _text(parent: Control, said: String, size: int = SMALL, color: Color = ScopeTheme.INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, act: Callable) -> Button:
	var button: Button = PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	button.custom_minimum_size.y = 46
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(act)
	parent.add_child(button)
	_buttons[key] = button
	return button


## A click gives even a disabled button the focus, and Enter is dead there.
func _off(key: String, off: bool) -> void:
	_buttons[key].disabled = off
	_buttons[key].focus_mode = Control.FOCUS_NONE if off else Control.FOCUS_ALL


func _stops() -> Array[Button]:
	var out: Array[Button] = []
	for button: Button in _buttons.values():
		if PadPlace.can_press(button):
			out.append(button)
	return out


## Takes the focus off nothing: a button may have gone grey or away under it.
func _settle() -> void:
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus == null or not is_ancestor_of(focus) or not PadPlace.can_press(focus):
		_harmless().grab_focus()


func _send(action: StringName, arguments: Array) -> void:
	if _busy or _closing or Time.get_ticks_msec() < _hold_until:
		return
	_busy = true
	var answer: Variant = await FarmCommands.request(action, arguments)
	if _closing or not is_inside_tree():
		return
	_busy = false
	_hold_until = Time.get_ticks_msec() + HOLD_MS
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	_refresh()
	_harmless().grab_focus()


func _changed() -> void:
	if not _closing:
		_refresh()
		_settle()


func close() -> void:
	_closing = true
	queue_free()


func _process(_delta: float) -> void:
	if not _closing and _reach() != "":
		close()


func _reach() -> String:
	return UmbraMeters.reach_problem(GameState, GameState.local_player_id, _spot())


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var stops: Array[Button] = _stops()
	var focus: Control = get_viewport().gui_get_focus_owner()
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		stops[posmod(stops.find(focus) - 1, stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		stops[posmod(stops.find(focus) + 1, stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focus in stops:
		(focus as Button).pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
