class_name UmbraPage
extends CanvasLayer
## What the viewers page and the strip page share (slice 563): one modal panel, its buttons by key,
## one line that answers, and one command at a time. Sizes are [PLACEHOLDER].

const GROUP: StringName = &"umbra_page"
static var HOLD_MS: int:
	get: return int(UmbraMeters.num("hold_ms"))

var _layout: Dictionary = DataManager.get_value(UmbraCase.TABLE, "meter_pages/layout", {})

var _blocked_before: bool
var _focus_before: Control
var _busy: bool = false
var _hold_until: int = 0
var _closing: bool = false
var _panel: PanelContainer  # Made in _ready: a page refused at opening must leave no node behind.
var _buttons: Dictionary[String, Button] = {}
var _message: Label
var _pushed: Dictionary[int, int] = {}  # Which way each stick axis is held.


static func line(key: String) -> String:
	return UmbraMeters.line(key)


static func _open(page: UmbraPage, from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		page.free()
		return false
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
	return _buttons.values().front()


# --- The frame ----------------------------------------------------------------------------

func _ready() -> void:
	add_to_group(GROUP)
	layer = int(_layout.layer)
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(_layout.shade)
	shade.theme = ScopeTheme.theme()
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(Color(_layout.panel), ScopeTheme.ENAMEL_LIP,
		_layout.border, _layout.radius, _layout.margin))
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", _layout.gap)
	_panel.add_child(column)
	_build(column)
	var footer: HBoxContainer = _row(column)
	_message = _text(footer, "", _layout.text, ScopeTheme.AMBER)
	_message.custom_minimum_size.y = _layout.answer_height  # Two lines, so that an answer moves nothing.
	_button(footer, "close", line("close"), _leave).size_flags_horizontal = Control.SIZE_SHRINK_END
	_buttons["close"].custom_minimum_size.x = _layout.close_width
	get_viewport().size_changed.connect(_fit)
	GameState.umbra_changed.connect(_changed)
	_fit()
	_refresh()
	_harmless().grab_focus()


func _fit() -> void:
	_panel.custom_minimum_size.x = minf(_layout.width, get_viewport().get_visible_rect().size.x - _layout.inset)


func _row(parent: Control, gap: int = 0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", gap if gap else int(_layout.gap))
	parent.add_child(row)
	return row


func _column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", _layout.column_gap)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	return column


func _text(parent: Control, said: String, size: int = 0, color: Color = ScopeTheme.INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size if size else int(_layout.text))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, act: Callable) -> Button:
	var button: Button = PlanBoardUI._button(PlayerText.glue(caption))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", _layout.text)
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	button.custom_minimum_size.y = _layout.button_height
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


func _send(request: Callable) -> void:
	if _busy or _closing:
		return
	if Time.get_ticks_msec() < _hold_until:
		_harmless().grab_focus()
		return
	_busy = true
	_hold_until = Time.get_ticks_msec() + HOLD_MS
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	# A host can get the answer in the same frame as the press.
	_hold_until = Time.get_ticks_msec() + HOLD_MS
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	_refresh()
	_harmless().grab_focus()


func _changed() -> void:
	if not _closing:
		_refresh()
		_settle()


## The Close key. Where the focus comes to rest on it, the second half of a double press
## must not take away the line just said.
func _leave() -> void:
	if _harmless() != _buttons["close"] or Time.get_ticks_msec() >= _hold_until:
		close()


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
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _closing or (event is InputEventJoypadMotion and not _fresh_push(event)):
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var stops: Array[Button] = _stops()
	var focus: Control = get_viewport().gui_get_focus_owner()
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		stops[posmod(PadPlace.button_index(stops, focus) - 1, stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		stops[posmod(PadPlace.button_index(stops, focus) + 1, stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focus in stops:
		(focus as Button).pressed.emit()


## One push of a stick sends many events; it moves the focus one step.
func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var held: int = _pushed.get(motion.axis, 0)
	var way: int = held
	if absf(motion.axis_value) < DialUI.STICK_REST:
		way = 0
	elif absf(motion.axis_value) >= DialUI.STICK_PUSH:
		way = signi(int(signf(motion.axis_value)))
	_pushed[motion.axis] = way
	return way != 0 and way != held


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


# `room` stays untyped: a room freed with its page cannot be passed to a Node.
static func _hand_on(open: Callable, room: Variant) -> void:
	if is_instance_valid(room):
		open.call(room)
