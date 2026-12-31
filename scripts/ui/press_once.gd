class_name PressOnce
extends RefCounted
## One finger reaches a timing button as a mouse and then again as a touch. Only the mouse may count.
## A second finger, while the first holds something else, is a touch alone and still counts.


## Act as the button goes down, so the time a finger stays on it is not part of the timing.
static func arm(button: BaseButton) -> void:
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	var frame: Array[int] = [-1]
	button.gui_input.connect(_guard.bind(button, frame))


static func _guard(event: InputEvent, button: BaseButton, frame: Array[int]) -> void:
	if event is InputEventMouseButton and event.pressed and event.device == InputEvent.DEVICE_ID_EMULATION:
		frame[0] = Engine.get_process_frames()
	elif event is InputEventScreenTouch and event.pressed and frame[0] == Engine.get_process_frames():
		frame[0] = -1
		button.accept_event()
