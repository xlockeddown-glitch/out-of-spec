class_name Pads
extends RefCounted
## Which controller this copy of the game listens to (slice 700). Two linked copies on one PC
## both hear every controller, focus or not, so each keeps to the one its player claimed.
## This is the one place that decides it:
## - events: passes() stands between the window and the game, so no screen sees the others;
## - actions, sticks and menus: the InputMap is marked with the claimed controller's number;
## - direct questions (is this key, stick or button down): asked here and not of Input.
## Off, which is always so outside "Play together on this PC", nothing is held back.

const NOBODY: int = -1
## A device number that no controller, keyboard or mouse ever has.
const NO_DEVICE: int = 1000
## How long a press is remembered, s.
const REMEMBER_S: float = 3.0

static var active: bool = false
## The controller this copy listens to, in this copy's own numbers, or NOBODY.
static var claimed: int = NOBODY
## Whether this copy also listens to the keyboard and the mouse.
static var keys: bool = true
## Every controller's button presses of the last REMEMBER_S, oldest first: device, button, at.
static var presses: Array[Dictionary] = []
## Told of each such press (device, button, at), also of controllers that are held back.
static var heard: Callable = Callable()
## Keys pressed since turn_on(). A window that loses the focus never hears them come up, so
## is_anything_down() still asks Input about each.
static var _keys_down: Dictionary[Key, bool] = {}

## Only tests set others: the connected controllers, and a clock both copies share, in s.
static var list: Callable = Input.get_connected_joypads
static var clock: Callable = Time.get_unix_time_from_system


static func turn_on(with_keys: bool) -> void:
	active = true
	keys = with_keys
	claimed = NOBODY
	presses.clear()
	_keys_down.clear()
	# This is Godot's default. Only one of the two windows has the focus.
	Input.ignore_joypad_on_unfocused_application = false
	_mark_actions()
	# From here on the window's events go through hear(). Off, it lets everything pass.
	DisplayServer.window_set_input_event_callback(hear)


static func turn_off() -> void:
	if not active:
		return
	active = false
	keys = true
	claimed = NOBODY
	presses.clear()
	_keys_down.clear()
	heard = Callable()
	_mark_actions()


## Listens to `device` and to no other controller; NOBODY for none.
static func claim(device: int) -> void:
	if active and device != claimed:
		claimed = device
		_mark_actions()


## What the window does with an event, for those that pass.
static func hear(event: InputEvent) -> void:
	# Asked first: the press that claims a controller does nothing else.
	var goes_on: bool = passes(event)
	_note(event)
	if not goes_on:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	tree.root.window_input.emit(event)
	if tree.root.is_inside_tree():
		tree.root.push_input(event)


static func passes(event: InputEvent) -> bool:
	if not active:
		return true
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return claimed != NOBODY and event.device == claimed
	# No device makes these: the game sends them to itself, as the actions menu does.
	return keys or event is InputEventAction


static func _note(event: InputEvent) -> void:
	if active and event is InputEventKey:
		if (event as InputEventKey).pressed:
			_keys_down[(event as InputEventKey).keycode] = true
		else:
			_keys_down.erase((event as InputEventKey).keycode)
	var button := event as InputEventJoypadButton
	if not active or button == null or not button.pressed:
		return
	var now: float = clock.call()
	presses = presses.filter(func(press: Dictionary) -> bool: return now - float(press["at"]) < REMEMBER_S)
	presses.append({ "device": button.device, "button": int(button.button_index), "at": now })
	if heard.is_valid():
		heard.call(button.device, int(button.button_index), now)


## Marks every action again. KeyBindings calls it after it has changed some.
static func refresh() -> void:
	if active:
		_mark_actions()


## An action's event only answers to its own device number, in events, in Input.is_action_pressed
## and in get_axis alike. Copies are marked: the originals belong to the project's settings.
static func _mark_actions() -> void:
	for action: StringName in InputMap.get_actions():
		var events: Array[InputEvent] = InputMap.action_get_events(action)
		# This also lets go of the action, so nothing stays held by a controller that is given away.
		InputMap.action_erase_events(action)
		for event: InputEvent in events:
			var own := event.duplicate() as InputEvent
			own.device = _number_for(own)
			InputMap.action_add_event(action, own)


static func _number_for(event: InputEvent) -> int:
	if not active:
		return -1  # as project.godot and KeyBindings write them: any device
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return NO_DEVICE if claimed == NOBODY else claimed
	return -1 if keys else NO_DEVICE


# --- Direct questions --------------------------------------------------------------------------

## The controllers this copy listens to. All of them, unless it keeps to one.
static func connected() -> Array[int]:
	var all: Array[int] = []
	for device: int in list.call():
		if not active or device == claimed:
			all.append(device)
	return all


## Seed a screen with the strongest stick already held by this player.
static func left_stick() -> Vector2:
	var held := Vector2.ZERO
	for id: int in connected():
		var stick := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		if stick.length_squared() > held.length_squared():
			held = stick
	return held


## Seed a newly opened panel even when a stick is partway back to rest.
static func leaning(axis: JoyAxis, direction: int, rest: float) -> bool:
	for device: int in connected():
		if direction * Input.get_joy_axis(device, axis) >= rest:
			return true
	return false


static func is_button_down(device: int, button: JoyButton) -> bool:
	return device in connected() and Input.is_joy_button_pressed(device, button)


static func is_key_down(key: Key) -> bool:
	return _hears_keys() and Input.is_key_pressed(key)


static func is_physical_key_down(key: Key) -> bool:
	return _hears_keys() and Input.is_physical_key_pressed(key)


static func is_action_down(action: StringName) -> bool:
	# The input map already carries the claimed controller's number.
	return Input.is_action_pressed(action)


static func is_mouse_down(button: MouseButton) -> bool:
	return _hears_keys() and Input.is_mouse_button_pressed(button)


static func has_mouse() -> bool:
	return _hears_keys()


## Where the mouse is on `viewport`. A window is told that also while the mouse is the other
## copy's; for this one it then stays at `before`.
static func mouse_at(viewport: Viewport, before: Vector2) -> Vector2:
	return viewport.get_mouse_position() if has_mouse() else before


static func _hears_keys() -> bool:
	return keys or not active


## Any key, mouse button or controller button this copy listens to.
static func is_anything_down() -> bool:
	if not active:
		return Input.is_anything_pressed()
	for device: int in connected():
		for button: int in JOY_BUTTON_SDL_MAX:
			if Input.is_joy_button_pressed(device, button as JoyButton):
				return true
	# The actions are marked, so this is a stick or a trigger of the claimed controller, or a key.
	for action: StringName in InputMap.get_actions():
		if Input.is_action_pressed(action):
			return true
	if not keys:
		return false
	for key: Key in _keys_down:
		if Input.is_key_pressed(key):
			return true
	for button: int in range(MOUSE_BUTTON_LEFT, MOUSE_BUTTON_XBUTTON2 + 1):
		if Input.is_mouse_button_pressed(button as MouseButton):
			return true
	return false


## Whether losing the window's focus is no reason to let go: the claimed controller goes on.
static func outlasts_focus() -> bool:
	return active and claimed != NOBODY


static func axis_value(device: int, axis: JoyAxis) -> float:
	return Input.get_joy_axis(device, axis) if device in connected() else 0.0


static func phone_scroll_axis() -> float:
	return Input.get_axis(&"phone_scroll_up", &"phone_scroll_down")


## How far a list is being scrolled, -1 to 1: Page Up and Page Down, or the right stick of any pad.
static func scroll_axis() -> float:
	var push: float = (1.0 if is_key_down(KEY_PAGEDOWN) else 0.0) - (1.0 if is_key_down(KEY_PAGEUP) else 0.0)
	for device: int in connected():
		var lean: float = axis_value(device, JOY_AXIS_RIGHT_Y)
		if absf(lean) >= 0.2 and absf(lean) > absf(push):
			push = lean
	return clampf(push, -1.0, 1.0)


## Like the farm walker, including rebound keys and the claimed stick.
static func walk_axes() -> Vector2:
	return Vector2(Input.get_axis(&"rover_steer_left", &"rover_steer_right"),
		Input.get_axis(&"rover_forward", &"rover_reverse"))


static func running() -> bool:
	return Input.is_action_pressed(&"walk_run")
