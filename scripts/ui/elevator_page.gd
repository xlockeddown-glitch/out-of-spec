class_name ElevatorPage
extends CanvasLayer
## What the port page and the sheet share (slice 533): one modal panel over the room, its buttons
## by key, one line that answers, and focus that never falls where a second press does harm.
## Sizes and colors are [PLACEHOLDER].

const BODY: int = 24
const SMALL: int = 22
## A little less than the smallest screen: 1920 at the largest text size, 1.25.
const WIDE: float = 1470.0

var scene: WalkAreaScene
var _blocked_before: bool
var _focus_before: Control
var _busy: bool = false
var _buttons: Dictionary[String, Button] = {}
var _title: Label
var _message: Label
var _close: Button


static func line(key: String) -> String:
	return ElevatorRooms.word("pages/" + key)


static func floor_name(place: String) -> String:
	return str(DataManager.get_value(ElevatorCase.TABLE, "names/" + place, ""))


static func pa_text(pa: int) -> String:
	return SP811.integer(pa) + " Pa"


static func m_text(meters: int) -> String:
	return SP811.integer(meters) + " m"


## "Day 7, 09:12". The farm's day begins at 06:00, as on the clock at the top of the screen.
static func when_text(minute: int) -> String:
	var of_day: int = posmod(minute + 360, 1440)
	return "%s, %02d:%02d" % [line("day").format({ "day": SP811.integer(floori(minute / 1440.0) + 1) }), of_day / 60, of_day % 60]


func _ready() -> void:
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = QuietUI.SHADE
	shade.theme = ScopeTheme.theme()
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(Color("#243337"), ScopeTheme.ENAMEL_LIP, 3, 12, 18))
	panel.custom_minimum_size.x = _wide()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	_title = _text(column, "", 32)
	_build(column)
	var footer: HBoxContainer = _row(column)
	_message = _text(footer, "", BODY, ScopeTheme.AMBER)
	_message.custom_minimum_size.y = 60  # Two lines, so that an answer moves nothing.
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_close = _button(footer, "close", line("close"), queue_free)
	_close.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close.custom_minimum_size.x = 170
	GameState.elevator_changed.connect(_changed)
	_refresh()


# --- What each page fills in ------------------------------------------------------------

func _wide() -> float:
	return WIDE


func _build(_column: VBoxContainer) -> void:
	pass


func _refresh() -> void:
	pass


## A button that can always be pressed and does nothing new when it is pressed again.
func _harmless() -> Button:
	return _close


# --- The pieces ---------------------------------------------------------------------------

func _row(parent: Control, gap: int = 10) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", gap)
	parent.add_child(row)
	return row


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
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(act)
	parent.add_child(button)
	_buttons[key] = button
	return button


func _say(said: String) -> void:
	_message.text = PlayerText.glue(said)


## Greys a button that can't be used now. All but the way out wait while a request is out.
func _enable(key: String, on: bool) -> void:
	_buttons[key].disabled = not on or _busy


## Moves the focus off a button that went away or grey: to one where a second press by habit
## changes nothing, not even the line that has just been said.
func _settle() -> void:
	var owner: Control = get_viewport().gui_get_focus_owner()
	if _busy or (owner != null and is_ancestor_of(owner) and PadPlace.can_press(owner)):
		return
	_harmless().grab_focus(owner != null and not owner.has_focus(true))


func _changed() -> void:
	var state: Dictionary = GameState.elevator_state
	if not ElevatorCar.runs(state) or (_in_car() and ElevatorCar.moving(state.car, GameClock.elapsed_days)):
		queue_free()
		return
	_refresh()
	_settle()


func _in_car() -> bool:
	return scene.area.id == ElevatorRooms.CAR_ID


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
