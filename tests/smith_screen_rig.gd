extends "res://tests/gem_screen_rig.gd"

const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Mode := MinigameSettings.Mode
const FRIEND := "player_2"

var _root: Window = (Engine.get_main_loop() as SceneTree).root
var _who := GameState.local_player_id
## Typing this as SmithScreen here keeps the model resources alive at test shutdown.
var _screen: CanvasLayer
var _sent: Array[Array] = []


func _run(body: Callable) -> String:
	var kept := [_root.size, _root.content_scale_size, Input.emulate_mouse_from_touch, MinigameSettings.mode(),
		CoopSession.players.duplicate(), FarmCommands.remote, RoverController.input_blocked, GameState._gem_seen]
	var problem: String = await State.new()._with_state(func() -> String:
		_root.size = Vector2i(844, 390)
		_root.content_scale_size = GameSettings.units_for(_root.size)
		GameState.player_places[_who] = [ZonePresence.DOME, 0]
		GameState.owned_standards[Smithing.STANDARD_ID] = 1
		GameState.owned_standards[Smithing.BLOCK_ID] = 1
		GameState.get_sensor(Smithing.TESTER_ID).error = 0
		GameState.get_sensor(Smithing.TESTER_ID).reference_offset = 0
		GameState.get_sensor(Smithing.ID).error = 0
		GameState.get_sensor(Smithing.ID).reference_offset = 0
		GameState.stone = 100
		GameState.crystal_ore = 100
		GameState.gem_state = {}
		GameState.player_skill_xp[_who] = {"smithing": GameState.xp_for_level(20)}
		Input.emulate_mouse_from_touch = true
		FarmCommands.answered.connect(_record)
		var result: String = await body.call()
		_shut()
		FarmCommands.answered.disconnect(_record)
		return result)
	_root.size = kept[0]
	_root.content_scale_size = kept[1]
	Input.emulate_mouse_from_touch = kept[2]
	MinigameSettings.set_mode(kept[3])
	CoopSession.players.assign(kept[4])
	FarmCommands.remote = kept[5]
	RoverController.input_blocked = kept[6]
	GameState._gem_seen = kept[7]
	return problem


func _record(action: StringName, args: Array, answer: Variant) -> void:
	_sent.append([action, args, answer])


func _shut() -> void:
	if is_instance_valid(_screen):
		_screen.free()


func _tools() -> Array:
	return Smithing.rows(GameState, _who)


func _input_at(button: Button, device: String, down: bool) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size / 2.0)
	var event: InputEvent
	match device:
		"mouse":
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = center
		"touch":
			event = InputEventScreenTouch.new()
			event.position = _root.get_stretch_transform() * center
		"keyboard":
			event = InputEventKey.new()
			event.keycode = KEY_ENTER
		"controller":
			event = InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_A
	event.pressed = down
	if device == "touch":
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else:
		_root.push_input(event, true)


func _use(button: Button, device: String, seconds: float = 0.0) -> bool:
	if not button.is_visible_in_tree() or button.disabled:
		return false
	if device in ["keyboard", "controller"] and not await _reach(_root, button, device):
		return false
	_input_at(button, device, true)
	if seconds > 0.0:
		_screen._process(seconds)
	_input_at(button, device, false)
	await _wait(3)
	return _screen._holding == null


func _layout() -> String:
	var focus := _root.gui_get_focus_owner()
	if not _screen._stops().has(focus):
		return "Focus left the controls."
	var sheet := Rect2(_screen._panel.position, _screen._panel.size * _screen._panel.scale)
	if not _root.get_visible_rect().encloses(sheet) or _screen._panel.size != GemScreen.SHEET:
		return "The sheet grew to %s." % _screen._panel.size
	for button: Control in _screen._stops():
		var box := button.get_global_transform() * Rect2(Vector2.ZERO, button.size)
		if not _screen._stones.has(button) or button == focus:
			if not sheet.grow(1.0).encloses(box):
				return "A control leaves the page."
		if roundi(box.size.y * _root.get_stretch_transform().get_scale().y) < 48:
			return "A button is too small."
	return ""


func _visible_details() -> String:
	var words := _words(_screen)
	for control: Control in _screen.find_children("*", "Control", true, false):
		words += control.tooltip_text + str(control.get_meta(&"station_key", ""))
		if not str(control.name).begins_with("@"):
			words += str(control.name)
	return words
