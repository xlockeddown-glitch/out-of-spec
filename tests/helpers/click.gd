extends RefCounted

## Real mouse clicks, sent through the window as a player's are.


static func half(at: Vector2, pressed: bool) -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.global_position = at
	event.pressed = pressed
	root.push_input(event, true)


static func on(control: Control) -> void:
	var at: Vector2 = control.get_global_rect().get_center()
	half(at, true)
	half(at, false)
