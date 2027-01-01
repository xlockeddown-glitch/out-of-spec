class_name Controls
extends RefCounted
## The names of the keys and pad buttons, read from the InputMap so they never go
## stale, and which device the local player used last. Every on-screen "press E"
## builds its key with prompt(), at the moment it is shown, on that player's PC:
## never store this text in a save or send it over the network.

enum Device { KEY, PAD }

## What the pad buttons are called on an Xbox pad.
const PAD_BUTTONS: Dictionary[int, String] = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
}
## Keys whose Godot names are long or not what is printed on the key.
const KEY_NAMES: Dictionary[int, String] = {
	KEY_ESCAPE: "Esc", KEY_SPACE: "Space", KEY_TAB: "Tab", KEY_ENTER: "Enter", KEY_KP_ENTER: "Enter",
	KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_UP: "Up", KEY_DOWN: "Down",
	KEY_LEFT: "Left", KEY_RIGHT: "Right", KEY_PAGEUP: "Page Up", KEY_PAGEDOWN: "Page Down",
	KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_SEMICOLON: ";", KEY_APOSTROPHE: "'",
	KEY_BACKSLASH: "\\", KEY_EQUAL: "=", KEY_MINUS: "-",
}
## A stick must be pushed this far to count as the player using the pad.
const STICK_NOTICE: float = 0.5
## [PLACEHOLDER] words for a verb the pad reaches only through the actions menu.
const MENU_WORDS: String = "LB + RB > %s"
const CONTROLS_ACTION: StringName = &"open_controls"
## Where an action has several keys, the one the game's text names first.
const PREFERRED_KEYS: Dictionary[StringName, int] = {&"ui_accept": KEY_SPACE}
## What a phone button says on a pad for a verb that has no pad button.
const SHORT_MENU: String = "menu"

## The device the local player touched last.
static var last_device: Device = Device.KEY
## Tests set this to act as if a pad were plugged in.
static var pad_present_override: bool = false
## The first-launch line is told once for each run of the game.
static var hint_told: bool = false
## [PLACEHOLDER] The wording on screen follows the device only after it has held
## still this long (shown_pad). A pad that also sends key presses (Steam Input, a
## remapper) flips last_device on every event; without this the text would flip too.
const DEVICE_DWELL_MSEC: int = 600
## False makes shown_pad() the raw device at once (the test runner does this).
static var settle_text: bool = true
static var _raw_pad: bool = false
static var _raw_msec: int = 0
static var _shown_pad: bool = false
static var _shown_known: bool = false


## Called with every input event (GameState does). A key or mouse click means
## the keyboard; a pad button, or a stick pushed hard, means the pad.
static func note_event(event: InputEvent) -> void:
	if event is InputEventKey:
		if (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			last_device = Device.KEY
	elif event is InputEventMouseButton:
		if (event as InputEventMouseButton).pressed:
			last_device = Device.KEY
	elif event is InputEventJoypadButton:
		if (event as InputEventJoypadButton).pressed:
			last_device = Device.PAD
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) >= STICK_NOTICE:
			last_device = Device.PAD


## Panels hear _input before the note box, including the key that opens it.
static func for_notes(event: InputEvent) -> bool:
	return PlaytestNotes.is_typing() or (event is InputEventKey and event.physical_keycode == KEY_F11)


## For panels that take every key and pad event and leave the mouse to the GUI.
static func panel_input(event: InputEvent) -> bool:
	return not for_notes(event) and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction)


## A stick sends many events for one push, and each one past the dead zone counts as
## a new press. A page keeps one of these and shows it every event it takes:
##	if _stick_push.repeat(event):
##		return
## Not part of panel_input(): a page with its own count needs every event.
class Stick:
	## Which way each left stick axis is held, by device and axis.
	var _held: Dictionary[int, int] = {}

	## A stick already held when the page opens is not a new push.
	func _init() -> void:
		for device: int in Pads.connected():
			for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
				var value: float = Pads.axis_value(device, axis)
				if absf(value) >= DialUI.STICK_REST:
					_held[device * 16 + axis] = int(signf(value))

	## True for a left stick event that is not the start of a push.
	func repeat(event: InputEvent) -> bool:
		var motion := event as InputEventJoypadMotion
		if motion == null or (motion.axis != JOY_AXIS_LEFT_X and motion.axis != JOY_AXIS_LEFT_Y):
			return false
		var key: int = motion.device * 16 + motion.axis
		if absf(motion.axis_value) < DialUI.STICK_REST:
			_held.erase(key)
			return true
		var way: int = int(signf(motion.axis_value))
		if absf(motion.axis_value) < DialUI.STICK_PUSH or _held.get(key, 0) == way:
			return true
		_held[key] = way
		return false


static func pad_connected() -> bool:
	return pad_present_override or not Pads.connected().is_empty()


## Whether prompts show the pad: it is the last device used and one is plugged in.
static func using_pad() -> bool:
	return last_device == Device.PAD and pad_connected()


## The device the text on screen is written for: using_pad(), but it changes only
## once using_pad() has stayed the same for DEVICE_DWELL_MSEC. A flip that goes on
## never changes it. The first call takes the device at once. `now` is the clock in
## milliseconds (tests pass their own).
static func shown_pad(now: int = -1) -> bool:
	var raw: bool = using_pad()
	if not settle_text:
		return raw
	if now < 0:
		now = Time.get_ticks_msec()
	if not _shown_known:
		_shown_known = true
		_shown_pad = raw
		_raw_pad = raw
		_raw_msec = now
		return raw
	if raw != _raw_pad:
		_raw_pad = raw
		_raw_msec = now
	if raw != _shown_pad and now - _raw_msec >= DEVICE_DWELL_MSEC:
		_shown_pad = raw
	return _shown_pad


## Forgets what shown_pad() settled on, so the next call takes the device at once.
static func reset_shown() -> void:
	_shown_known = false


## "E", "Space", "Esc", "[": the first key of the action, "" if it has none.
static func key_label(action: StringName) -> String:
	var all: PackedStringArray = _key_list(action)
	return all[0] if not all.is_empty() else ""


## Every key of the action: "W / Up".
static func key_labels(action: StringName) -> String:
	return " / ".join(_key_list(action))


## The keys of the action, the preferred one (if it has one) first.
static func _key_list(action: StringName) -> PackedStringArray:
	var found: PackedStringArray = []
	for event: InputEvent in _events(action):
		if event is InputEventKey:
			var text: String = _key_name(event as InputEventKey)
			if text != "" and not text in found:
				found.append(text)
	if PREFERRED_KEYS.has(action):
		var want: String = KEY_NAMES.get(PREFERRED_KEYS[action], "")
		var at: int = found.find(want)
		if at > 0:
			found.remove_at(at)
			found.insert(0, want)
	return found


## "A", "RB", "D-pad up", "LS up / RT": every pad input of the action, "" if it has none.
static func pad_label(action: StringName) -> String:
	var found: PackedStringArray = []
	for event: InputEvent in _events(action):
		var text: String = ""
		if event is InputEventJoypadButton:
			text = PAD_BUTTONS.get((event as InputEventJoypadButton).button_index, "")
		elif event is InputEventJoypadMotion:
			text = _axis_name(event as InputEventJoypadMotion)
		if text != "" and not text in found:
			found.append(text)
	return " / ".join(found)


## What to tell the player to press for the action, on the device they use:
## the key, or the pad button, or for a verb only the actions menu has, the way there.
static func prompt(action: StringName) -> String:
	if shown_pad():
		var pad: String = pad_label(action)
		if pad != "":
			return pad
		return MENU_WORDS % menu_name(action)
	var key: String = key_label(action)
	return key if key != "" else pad_label(action)


## The four keys that walk and drive, as in "W, A, S and D", or "the left stick" on a pad that
## still has them there.
static func move_prompt() -> String:
	var actions: Array[StringName] = [&"rover_forward", &"rover_steer_left", &"rover_reverse", &"rover_steer_right"]
	if shown_pad() and actions.all(func(action: StringName) -> bool: return pad_label(action).contains("LS ")):
		return "the left stick"
	var named: PackedStringArray = []
	for action: StringName in actions:
		var label: String = prompt(action)
		if label != "" and not label in named:
			named.append(label)
	if named.size() < 2:
		return "".join(named)
	return "%s and %s" % [", ".join(named.slice(0, -1)), named[-1]]


## Like prompt(), but never longer than a phone button can hold: on a pad a verb
## with no button is just "menu".
static func short_prompt(action: StringName) -> String:
	if shown_pad():
		var pad: String = pad_label(action)
		return pad.replace("D-pad ", "D-") if pad != "" else SHORT_MENU
	var key: String = key_label(action)
	return key if key != "" else pad_label(action)


## The name the actions menu gives the verb: "ROBOTS", "BUY", "CONTROLS".
static func menu_name(action: StringName) -> String:
	for entry: Dictionary in ActionsMenuUI.ENTRIES:
		if entry["action"] == action:
			return String(entry["label"]).split(" (")[0]
	if ActionsMenuUI.BUY_ACTIONS.has(action):
		return "BUY"
	if ActionsMenuUI.JOB_ACTIONS.has(action):
		return "ACCEPT JOB"
	return "ACTIONS"


## The first-launch line, wording for the device: the pad player sees the pad way.
static func hint_text() -> String:
	var menu: String = MENU_WORDS % menu_name(CONTROLS_ACTION)
	if shown_pad():
		return "Press %s for the controls." % menu
	var key: String = key_label(CONTROLS_ACTION)
	if pad_connected():
		return "Press %s (or %s) for the controls." % [key, menu]
	return "Press %s for the controls." % key


## Says the first-launch line once to a phone (anything with push_log).
static func tell_once(hud: Object) -> void:
	if hint_told or hud == null:
		return
	hint_told = true
	hud.call(&"push_log", hint_text())


static func _events(action: StringName) -> Array[InputEvent]:
	if not InputMap.has_action(action):
		return []
	return InputMap.action_get_events(action)


static func _key_name(event: InputEventKey) -> String:
	var code: int = event.keycode
	if code == KEY_NONE:
		code = event.physical_keycode
		## A letter key shows what is printed on this keyboard (AZERTY, QWERTZ).
		if code >= KEY_A and code <= KEY_Z and DisplayServer.get_name() != "headless":
			var printed: int = DisplayServer.keyboard_get_label_from_physical(code as Key)
			if printed != KEY_NONE and printed != KEY_UNKNOWN:
				code = printed
	if KEY_NAMES.has(code):
		return KEY_NAMES[code]
	var named: String = OS.get_keycode_string(code)
	if named == "" and event.physical_keycode != KEY_NONE:
		# No label for this key: the physical key's own name is better than nothing.
		named = OS.get_keycode_string(event.physical_keycode)
	return named


static func _axis_name(event: InputEventJoypadMotion) -> String:
	var up: bool = event.axis_value < 0.0
	match event.axis:
		JOY_AXIS_LEFT_X:
			return "LS left" if up else "LS right"
		JOY_AXIS_LEFT_Y:
			return "LS up" if up else "LS down"
		JOY_AXIS_RIGHT_X:
			return "RS left" if up else "RS right"
		JOY_AXIS_RIGHT_Y:
			return "RS up" if up else "RS down"
		JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
	return ""


## Puts a watcher at the end of the root's children, so it sees every input event
## first (the last child runs _input first), even while paused and even when a
## minigame or a panel would eat the event. Safe to call twice.
static func install_observer(tree: SceneTree) -> Observer:
	var existing: Node = tree.root.get_node_or_null(^"ControlsObserver")
	if existing != null:
		return existing as Observer
	var watcher: Observer = Observer.new()
	watcher.name = "ControlsObserver"
	tree.root.add_child(watcher)
	return watcher


## Only watches: it never handles an event.
class Observer extends Node:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.child_entered_tree.connect(_on_root_child)

	func _input(event: InputEvent) -> void:
		Controls.note_event(event)

	## The settle moves on every frame, not only when a screen asks, so a scene with no
	## caller (the title, a moon hub) does not leave the next one on stale wording.
	func _process(_delta: float) -> void:
		Controls.shown_pad()

	func _on_root_child(node: Node) -> void:
		if node != self:
			keep_last.call_deferred()

	## A scene added after this node would run _input before it: move back to the end.
	func keep_last() -> void:
		var root: Node = get_parent()
		if root != null and root.get_child(root.get_child_count() - 1) != self:
			root.move_child(self, root.get_child_count() - 1)
