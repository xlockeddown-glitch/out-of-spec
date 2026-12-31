class_name SmithScreen
extends GemScreen
## Tool cards, the player's controls and the reference comparison at both benches.

var _book := Smithing.numbers()
var _mode := MinigameSettings.mode()
var _auto := _mode == MinigameSettings.Mode.OFF
var _kind: String = _book.kinds.keys()[0]
var _tool := 0
var _action: Button
var _finger_frame: int = -1
var _check_words := ""
var _cal_day := -1
var _check_reading := 0.0


func _ready() -> void:
	get_window().focus_exited.connect(_let_go)


func close() -> void:
	_let_go()
	super()


func _press_action(keys: Control, advance: Callable) -> void:
	_action = _button(keys, "action", "", advance)
	# On press, not release: the hold time of a click is not part of the timing. It never changes, or one press could count twice.
	_action.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_action.gui_input.connect(_one_press)


## The first finger reaches the button as a mouse and then again as a touch. Only one of them may count.
## A second finger, while the first holds the bellows, is a touch alone and still counts.
func _one_press(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.device == InputEvent.DEVICE_ID_EMULATION:
		_finger_frame = Engine.get_process_frames()
	elif event is InputEventScreenTouch and event.pressed and _finger_frame == Engine.get_process_frames():
		_action.accept_event()


func _tool_words(row: Dictionary) -> String:
	return "%s\n%s made it. Its shape is %d." % [str(_book.kinds[row.kind].name).capitalize(), row.maker_name, row.shape]


func _choice(kind: String, id: int, words: String) -> void:
	var button := _button(_list, "tool:%s:%d" % [kind, id], words, _pick_tool.bind(kind, id))
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override(&"font_size", 20)
	button.toggle_mode = true
	Art.paint(button, _card_color, 9)
	button.set_pressed_no_signal(_kind == kind and _tool == id)
	_stones.append(button)


func _pick_tool(_next_kind: String, _id: int) -> void:
	pass


func _comparison(standard: String, instrument: String) -> float:
	return GameState.get_sensor(standard).certified_at + GameState.get_sensor(instrument).observed_error
