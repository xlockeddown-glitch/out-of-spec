class_name KeyBindings
extends RefCounted
## The player's own keys and pad buttons. project.godot holds the defaults; this keeps only
## what differs from them, puts it in the InputMap and saves it in the settings file on this
## PC (GameSettings), never in a farm and never over the network. Every prompt reads the
## InputMap (Controls), so every prompt follows.
## An action has one key and one pad button to change: the first of each in project.godot.
## A second default (the arrow keys for driving) stays as it is.
## ui_* actions are never changed, so Esc, Enter, the arrow keys, F1 and the pad's A, B and
## Start always work in menus.

enum Kind { KEY, PAD }

## One section of the settings file for each Kind.
const SECTIONS: Array[String] = ["keys", "pad_buttons"]
## A saved key is one of these: where it sits on the keyboard, or what it types.
const PLACE: String = "place"
const TYPED: String = "typed"
## Never changed: the ways out of a screen, and the playtest note, which reads F11 itself.
const FIXED: Array[StringName] = [&"open_pause", &"playtest_note"]
## The pad opens the actions menu with LB and RB together, never with one button.
const PAD_FIXED: Array[StringName] = [&"open_actions"]
## Keeps its default key beside a new one, so the way to this screen can't be lost.
const KEEPS_DEFAULT_KEY: Array[StringName] = [&"open_controls"]

## Keys that always do one thing, whatever this screen says: some scripts read them past the
## InputMap. [PLACEHOLDER] words.
const TAKEN_KEYS: Dictionary[int, String] = {
	KEY_ESCAPE: "%s always closes a screen and opens the menu.",
	KEY_F1: "%s always opens the controls.",
	KEY_F8: "%s is kept for testing.",
	KEY_F9: "%s is kept for testing.",
	KEY_F10: "%s is kept for testing.",
	KEY_F11: "%s always opens a playtest note.",
	KEY_ALT: "%s with Enter always switches full screen.",
	KEY_BRACKETLEFT: "%s always lowers the set point.",
	KEY_BRACKETRIGHT: "%s always raises the set point.",
}
## The keys the system or the keyboard keeps for itself.
const UNUSABLE_KEYS: Array[int] = [
	KEY_NONE, KEY_UNKNOWN, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK, KEY_PRINT, KEY_SYSREQ, KEY_MENU, KEY_HYPER]
## Keys that also do something small of their own, read past the InputMap. The player may
## use them and is told. [PLACEHOLDER] words.
const NUMBER_NOTE: String = "Keys 1 to 4 also pick numbered replies."
const KEY_NOTES: Dictionary[int, String] = {
	KEY_SHIFT: "Shift also repairs a structure in build mode.",
}

const SHOULDERS: Array[int] = [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]
const SHOULDER_ACTIONS: Array[StringName] = [&"setpoint_down", &"setpoint_up"]
const DPAD: Array[int] = [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
## Read in the dome and on the moons, where the D-pad moves the pointer (DomePadPointer).
const POINTER_ACTIONS: Array[StringName] = [&"swap_scene", &"interact", &"rover_till", &"walk_run", &"moon_tether"]

## Actions read in one place only. Two from different places are never live at once, so they
## may share a key. Everything else may share only if project.godot already shares it.
const PLACES: Array[Array] = [
	# The farm. The dome's house reads `build_rotate` too: that is no cave and no moon either.
	[&"place_stone", &"stone_kind", &"check_block", &"block_stack", &"cycle_seed", &"sell_lin", &"wheel_service",
		&"open_robots", &"check_battery", &"build_mode", &"build_next",
		&"build_rotate", &"build_remove", &"wrap_encoder",
		&"buy_1", &"buy_2", &"buy_3", &"buy_4", &"buy_5", &"buy_6", &"buy_7", &"buy_8", &"buy_9"],
	# The caves.
	[&"leave_marker"],
	# The moons.
	[&"moon_tether"],
]
## Read on the farm and in the caves, and never on a moon: these may share with the tether.
const NOT_ON_MOONS: Array[StringName] = [&"rover_dig", &"rover_fill"]

## Which key types what, by place on the keyboard: {} asks the system. Tests set it to act
## as another keyboard.
static var layout: Dictionary[int, int] = {}
## For each Kind, action -> InputEvent: only what differs from project.godot.
static var _changes: Array[Dictionary] = [{}, {}]


# --- What the defaults are ----------------------------------------------------

## The events project.godot gives the action, [] if it is not in there.
static func default_events(action: StringName) -> Array:
	var setting: String = "input/" + action
	if not ProjectSettings.has_setting(setting):
		return []
	return (ProjectSettings.get_setting(setting) as Dictionary)["events"]


## Every action a player presses in the game: no ui_* ones.
static func game_actions() -> Array[StringName]:
	var all: Array[StringName] = []
	for action: StringName in InputMap.get_actions():
		if not String(action).begins_with("ui_") and not default_events(action).is_empty():
			all.append(action)
	return all


## The default key or pad button this screen changes, null if there is none.
static func default_input(kind: Kind, action: StringName) -> InputEvent:
	for event: InputEvent in default_events(action):
		if _is_kind(kind, event):
			return event
	return null


## The key or pad button in use now, null if there is none.
static func current(kind: Kind, action: StringName) -> InputEvent:
	return _in_use(kind, action, _changes[kind])


static func is_changed(kind: Kind, action: StringName) -> bool:
	return _changes[kind].has(action)


static func any_changed() -> bool:
	return not (_changes[Kind.KEY].is_empty() and _changes[Kind.PAD].is_empty())


## Whether the player may change it. Sticks and triggers stay as they are.
static func can_change(kind: Kind, action: StringName) -> bool:
	if String(action).begins_with("ui_") or action in FIXED or default_events(action).is_empty():
		return false
	if kind == Kind.KEY:
		return default_input(Kind.KEY, action) != null
	# A verb with no key (only a mouse button, or only its row in the actions menu) gets no button either.
	if action in PAD_FIXED or default_input(Kind.KEY, action) == null:
		return false
	return default_input(Kind.PAD, action) != null or not default_events(action).any(
		func(event: InputEvent) -> bool: return event is InputEventJoypadMotion)


# --- One key or button ----------------------------------------------------------

## The number two inputs of a Kind are compared by: the pad button, or what the key types
## on this keyboard. An action may name its key by place or by what it types.
static func code_of(event: InputEvent) -> int:
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).button_index
	var key := event as InputEventKey
	if key == null:
		return -1
	return key.keycode if key.keycode != KEY_NONE else _typed_by(key.physical_keycode)


static func name_of_input(event: InputEvent) -> String:
	if event is InputEventJoypadButton:
		return Controls.PAD_BUTTONS.get((event as InputEventJoypadButton).button_index, "")
	return Controls._key_name(event as InputEventKey) if event is InputEventKey else ""


## The input a press stands for, as it is kept. A key is kept by its place on the keyboard,
## as project.godot keeps most. Letters show what is printed on them that way; any other key
## that types something else on this keyboard is kept by what it types, so its name is right.
static func from_press(press: InputEvent) -> InputEvent:
	if press is InputEventJoypadButton:
		return _button((press as InputEventJoypadButton).button_index)
	var pressed_key := press as InputEventKey
	if pressed_key == null:
		return null
	var place: Key = pressed_key.physical_keycode
	var typed: Key = pressed_key.keycode
	if place == KEY_NONE:
		return _key(TYPED, typed)
	var by_place: bool = typed == KEY_NONE or typed == place or (place >= KEY_A and place <= KEY_Z) or (place >= KEY_0 and place <= KEY_9)
	return _key(PLACE, place) if by_place else _key(TYPED, typed)


## Why the action can't have this input, "" if it can. Another action on it is plan()'s matter.
static func refusal(kind: Kind, action: StringName, event: InputEvent) -> String:
	if not can_change(kind, action):
		return "This one stays as it is."
	var code: int = code_of(event)
	var spelled: String = name_of_input(event)
	var usual: InputEvent = default_input(kind, action)
	if usual != null and code_of(usual) == code:
		return ""
	if kind == Kind.KEY:
		if code in UNUSABLE_KEYS or spelled == "":
			return "That key can't be used. Pick another."
		return TAKEN_KEYS[code] % spelled if TAKEN_KEYS.has(code) else ""
	if spelled == "":
		return "That button can't be used. Pick another."
	if code == JOY_BUTTON_START:
		return "%s always opens the menu." % spelled
	if code in SHOULDERS and not action in SHOULDER_ACTIONS:
		return "LB and RB are kept for the set point and the actions menu."
	if code in DPAD and action in POINTER_ACTIONS:
		return "The D-pad moves the pointer in the dome and on the moons, so this one can't use it."
	return ""


## What else a key does past this screen, "" for most.
static func note_for(event: InputEvent) -> String:
	var key := event as InputEventKey
	if key == null:
		return ""
	var code: int = code_of(key)
	if (code >= KEY_1 and code <= KEY_4) or (key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_4):
		return NUMBER_NOTE
	return KEY_NOTES.get(code, "")


# --- Changing -----------------------------------------------------------------

## Works out what giving `event` to the action would do, and changes nothing:
## "result" is "set" (free), "swap" ("others" would take the action's old one), "same" or
## "no" ("why" says it); "changes" is what apply_plan() would keep.
static func plan(kind: Kind, action: StringName, event: InputEvent) -> Dictionary:
	var why: String = refusal(kind, action, event)
	if why != "":
		return {"result": "no", "why": why}
	var mine: InputEvent = current(kind, action)
	if mine != null and code_of(mine) == code_of(event):
		return {"result": "same"}
	var trial: Dictionary = _changes[kind].duplicate()
	_put(trial, kind, action, event)
	var others: Array[StringName] = []
	for pair: Array in _clashes(kind, trial):
		if pair.has(action):
			others.append(pair[0] if pair[1] == action else pair[1])
	if others.is_empty():
		return {"result": "set", "kind": kind, "changes": trial}
	for other: StringName in others:
		var theirs: InputEvent = current(kind, other)
		if not can_change(kind, other) or theirs == null or code_of(theirs) != code_of(event):
			return {"result": "no", "why": "%s is also %s, and that stays. Pick another." % [name_of_input(event), action_name(other)]}
		if mine == null:
			return {"result": "no", "why": "%s is %s. Move that one first." % [name_of_input(event), action_name(other)]}
		var theirs_no: String = refusal(kind, other, mine)
		if theirs_no != "":
			return {"result": "no", "why": "%s is %s, and they can't swap. %s" % [name_of_input(event), action_name(other), theirs_no]}
		_put(trial, kind, other, mine)
	var left: Array[Array] = _clashes(kind, trial)
	if not left.is_empty():
		return {"result": "no", "why": "%s is %s, and they can't swap: %s is also %s." % [name_of_input(event), action_name(others[0]),
			name_of_input(mine), action_name(left[0][1] if left[0][0] in others else left[0][0])]}
	return {"result": "swap", "kind": kind, "changes": trial, "others": others}


## Puts a "set" or "swap" plan in the InputMap and saves it. Returns the save's error.
static func apply_plan(made: Dictionary) -> Error:
	_change_to(made["kind"], made["changes"])
	return _save()


## What putting the action's own default back would do. An added pad button just goes.
static func plan_reset(kind: Kind, action: StringName) -> Dictionary:
	var usual: InputEvent = default_input(kind, action)
	if usual != null:
		return plan(kind, action, usual)
	var trial: Dictionary = _changes[kind].duplicate()
	trial.erase(action)
	return {"result": "set", "kind": kind, "changes": trial}


## Every key and button as project.godot has it, and nothing about them in the file.
static func reset_all() -> Error:
	forget()
	return _save()


## Back to project.godot's map without touching the file.
static func forget() -> void:
	for kind: Kind in [Kind.KEY, Kind.PAD]:
		_change_to(kind, {})


# --- The file -----------------------------------------------------------------

## Reads the player's keys and puts them in the InputMap. Anything unusable in the file is
## left out. So is a change that now meets another action (a new version may have given a
## new action that key): the default comes back, and no key ever does two things by accident.
static func load_saved() -> void:
	var file: ConfigFile = GameSettings._config()
	for kind: Kind in [Kind.KEY, Kind.PAD]:
		var found: Dictionary = {}
		if file.has_section(SECTIONS[kind]):
			for name: String in file.get_section_keys(SECTIONS[kind]):
				var event: InputEvent = _read(kind, file.get_value(SECTIONS[kind], name))
				if event != null and refusal(kind, StringName(name), event) == "":
					_put(found, kind, StringName(name), event)
		# What project.godot shares is never a clash, so one of the two is always a change,
		# and each round drops at least one.
		var bad: Array[Array] = _clashes(kind, found)
		while not bad.is_empty() and not found.is_empty():
			for pair: Array in bad:
				found.erase(pair[0])
				found.erase(pair[1])
			bad = _clashes(kind, found)
		_change_to(kind, found)


static func _save() -> Error:
	var file: ConfigFile = GameSettings._config()
	for kind: Kind in [Kind.KEY, Kind.PAD]:
		if file.has_section(SECTIONS[kind]):
			file.erase_section(SECTIONS[kind])
		for action: StringName in _changes[kind]:
			file.set_value(SECTIONS[kind], String(action), _written(_changes[kind][action]))
	var err: Error = file.save(GameSettings.path)
	if err != OK:
		push_warning("KeyBindings: could not save %s (error %d)" % [GameSettings.path, err])
	return err


static func _written(event: InputEvent) -> Variant:
	if event is InputEventJoypadButton:
		return int((event as InputEventJoypadButton).button_index)
	var key := event as InputEventKey
	return {TYPED: int(key.keycode)} if key.keycode != KEY_NONE else {PLACE: int(key.physical_keycode)}


## null for anything that is not a key or a button as _written() writes it.
static func _read(kind: Kind, value: Variant) -> InputEvent:
	if kind == Kind.PAD:
		return _button(value) if value is int and value >= 0 and value < JOY_BUTTON_SDL_MAX else null
	if not value is Dictionary:
		return null
	for how: String in [PLACE, TYPED]:
		if value.get(how) is int and value[how] > 0:
			return _key(how, value[how])
	return null


# --- Names --------------------------------------------------------------------

## The guide's words for the action, without what stands in brackets:
## "Jump / Drill, till, plant or harvest".
static func action_name(action: StringName) -> String:
	var words: PackedStringArray = []
	for group: Dictionary in ControlsGuideUI.GROUPS:
		for line: Dictionary in group["lines"]:
			if line.get("action") == action or (line.has("actions") and (line["actions"] as Array).has(action)):
				words.append(row_name(line, action))
	return "\"%s\"" % " / ".join(words) if not words.is_empty() else String(action)


## A guide line's verb with no brackets; one action of a run gets its number.
static func row_name(line: Dictionary, action: StringName) -> String:
	if line.has("actions"):
		return ("Accept job offer %s" if String(action).begins_with("accept_job") else "Buy Bram's standard %s") % String(action).right(1)
	return String(line["verb"]).get_slice(" (", 0)


# --- Inside -------------------------------------------------------------------

static func _is_kind(kind: Kind, event: InputEvent) -> bool:
	return event is InputEventKey if kind == Kind.KEY else event is InputEventJoypadButton


static func _key(how: String, code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.device = -1
	if how == TYPED:
		event.keycode = code as Key
	else:
		event.physical_keycode = code as Key
	return event


static func _button(index: int) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = index as JoyButton
	return event


static func _typed_by(place: Key) -> int:
	if not layout.is_empty():
		return layout.get(place, place)
	if DisplayServer.get_name() == "headless":
		return place
	var typed: Key = DisplayServer.keyboard_get_keycode_from_physical(place)
	return place if typed == KEY_NONE or typed == KEY_UNKNOWN else typed


static func _in_use(kind: Kind, action: StringName, changes: Dictionary) -> InputEvent:
	return changes[action] if changes.has(action) else default_input(kind, action)


## Keeps the change, or drops it if it is the default anyway.
static func _put(changes: Dictionary, kind: Kind, action: StringName, event: InputEvent) -> void:
	var usual: InputEvent = default_input(kind, action)
	if usual != null and code_of(usual) == code_of(event):
		changes.erase(action)
	else:
		changes[action] = event


## The action's events with these changes: the new one first, in its default's place.
static func _events_with(action: StringName, keys: Dictionary, pads: Dictionary) -> Array[InputEvent]:
	var made: Array[InputEvent] = []
	for event: InputEvent in default_events(action):
		if keys.has(action) and event == default_input(Kind.KEY, action):
			made.append(keys[action])
			if action in KEEPS_DEFAULT_KEY:
				made.append(event)
		elif pads.has(action) and event == default_input(Kind.PAD, action):
			made.append(pads[action])
		else:
			made.append(event)
	if pads.has(action) and default_input(Kind.PAD, action) == null:
		made.append(pads[action])
	return made


## Every two actions on one input that may not share it.
static func _clashes(kind: Kind, changes: Dictionary) -> Array[Array]:
	var holders: Dictionary = {}
	for action: StringName in game_actions():
		var events: Array[InputEvent] = _events_with(action, changes if kind == Kind.KEY else {}, changes if kind == Kind.PAD else {})
		for event: InputEvent in events:
			if _is_kind(kind, event):
				var on_it: Array = holders.get_or_add(code_of(event), [])
				if not on_it.has(action):
					on_it.append(action)
	var bad: Array[Array] = []
	for code: int in holders:
		var on_it: Array = holders[code]
		for i: int in on_it.size():
			for j: int in range(i + 1, on_it.size()):
				if not may_share(kind, on_it[i], on_it[j]):
					bad.append([on_it[i], on_it[j]])
	return bad


## Whether two actions may sit on one key or button: project.godot has them so, or they
## are never read in the same place.
static func may_share(kind: Kind, a: StringName, b: StringName) -> bool:
	var place_a: int = _place(a)
	var place_b: int = _place(b)
	if place_a >= 0 and place_b >= 0 and place_a != place_b:
		return true
	if (a == &"moon_tether" and b in NOT_ON_MOONS) or (b == &"moon_tether" and a in NOT_ON_MOONS):
		return true
	for mine: InputEvent in default_events(a):
		for theirs: InputEvent in default_events(b):
			if _is_kind(kind, mine) and _is_kind(kind, theirs) and code_of(mine) == code_of(theirs):
				return true
	return false


static func _place(action: StringName) -> int:
	for i: int in PLACES.size():
		if PLACES[i].has(action):
			return i
	return -1


static func _change_to(kind: Kind, changes: Dictionary) -> void:
	var touched: Dictionary = _changes[kind].merged(changes)
	_changes[kind] = changes
	for action: StringName in touched:
		# This also lets go of the action if its key is down now: that key may be another
		# action's when it comes up.
		InputMap.action_erase_events(action)
		for event: InputEvent in _events_with(action, _changes[Kind.KEY], _changes[Kind.PAD]):
			InputMap.action_add_event(action, event)
	Pads.refresh()
	if kind == Kind.KEY and not touched.is_empty():
		GameSettings.bus().keys_changed.emit()
