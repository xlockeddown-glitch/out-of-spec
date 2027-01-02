extends RefCounted
## The button the player sees, through the window, with the real farm behind it.

const TRACTOR: String = GameState.ROVER
const HOST: String = GameState.HOST_PLAYER_ID
const Errand: GDScript = preload("res://tests/test_earn_tractor.gd")
const HINTS_PATH: String = "user://test_here_first_hints.cfg"


func test_folded_choices_keep_the_plan_and_exclude_the_pump() -> String:
	return Errand.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		GameState.rover_grades.clear()
		GameState.rover_fuel[TRACTOR] = 1.0
		GameState.rover_cans[TRACTOR] = RoverFuel.CAN_L
		GameState.wheel_meters = GameState.wheel_service_due_m()
		var choices: Array[Dictionary] = farm.here_actions()
		if choices.size() != 3 or choices[0].verb != "Pour fuel" or choices[1].action != &"wheel_service" or choices[2].verb != "Dip the tank":
			return "Wrong low tank choices %s" % str(choices)
		if choices[0].plan.args != [TRACTOR] or choices[0].plan.action != &"pour_fuel":
			return "The can lost its tank or changed verbs."
		for row: Dictionary in choices:
			if Controls.pad_label(row.action) != "" or row.action not in ActionsMenuUI.farm_actions():
				return "A dedicated button slipped into HERE."
		GameState.at_oirm[GameState.DIPSTICK_ID] = 5
		choices = farm.here_actions()
		return "" if choices.back().get("reason") == "The dipstick is at OIRM until day 5." else "Missing dip refusal.")


var _farm: Node
var _menu: ActionsMenuUI
var _sent: Array[StringName] = []


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _pad(button: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(button: JoyButton) -> void:
	_pad(button, true)
	_pad(button, false)


func _stick(value: float, axis: JoyAxis = JOY_AXIS_LEFT_Y) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = axis
	motion.axis_value = value
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func _open() -> void:
	_pad(JOY_BUTTON_LEFT_SHOULDER, true)
	_tap(JOY_BUTTON_RIGHT_SHOULDER)
	_pad(JOY_BUTTON_LEFT_SHOULDER, false)
	for i: int in 3:
		await _tree().process_frame


func _stand(x: float) -> void:
	CoopWalkers.stand(GameState.local_player_id, Vector3(x, 0.05, 0))
	_farm._walkers._physics_process(0.016)


func _answered(action: StringName, _args: Array, _answer: Variant) -> void:
	if action in [&"dip_fuel_tank", &"calibrate_fuel_gauge", &"pour_fuel", &"take_fuel_can", &"stow_fuel_can"]:
		_sent.append(action)


## The hints go to a file of the test's own, never the player's, and start unseen.
func _own_hints() -> String:
	var held: String = HazardHints.path
	_forget_hints(HINTS_PATH)
	return held


func _forget_hints(path: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(HINTS_PATH))
	HazardHints.path = path
	HazardHints.reset()


func _play(body: Callable) -> String:
	var hints: String = _own_hints()
	var saved: Dictionary = SaveGame.snapshot()
	var before: Array = [Controls.last_device, Controls.pad_present_override, RoverController.input_blocked, GameClock.paused, GameState.local_player_id]
	GameState.local_player_id = HOST
	GameClock.paused = true
	Controls.pad_present_override = true
	Controls.last_device = Controls.Device.PAD
	Controls.reset_shown()
	GameState.ensure_player_rover(HOST)
	GameState.park_rover(TRACTOR, Transform3D(Basis.IDENTITY, Vector3(-20, 0.05, 0)))
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.rover_grades.clear()
	GameState.rover_cans[TRACTOR] = RoverFuel.CAN_L
	GameState.rover_fuel[TRACTOR] = RoverFuel.TANK_L
	GameState.wheel_meters = 0
	_farm = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	_tree().root.add_child(_farm)
	for child: Node in _farm.get_node("HUDLayer").get_children():
		if child is ActionsMenuUI:
			_menu = child
	_stand(-18)
	await _tree().process_frame
	await _tree().process_frame
	_sent.clear()
	FarmCommands.answered.connect(_answered)
	var result: Variant = await body.call()
	FarmCommands.answered.disconnect(_answered)
	GameState.local_player_id = before[4]
	_farm.free()
	_forget_hints(hints)
	CoopWalkers.forget()
	Controls.last_device = before[0]
	Controls.pad_present_override = before[1]
	Controls.reset_shown()
	RoverController.input_blocked = before[2]
	GameClock.paused = before[3]
	var restored: String = SaveGame.restore(saved)
	if not result is String:
		return "The pad walk stopped early."
	return result if result != "" else restored


func _first(verb: String) -> String:
	_farm._update_verb_prompt()
	var choices: Array[Dictionary] = _farm.here_actions()
	if choices.is_empty() or choices[0].verb != verb:
		return "Expected %s, got %s" % [verb, choices]
	var prompt: VerbPrompt = _farm._offer_prompt(choices[0].action)
	if not prompt.visible or not prompt.text.begins_with(VerbPrompt.text_for(verb, choices[0].action)):
		return "Wrong prompt for %s (%s)" % [verb, prompt.text]
	await _open()
	if not _menu.visible or _menu.buttons().is_empty() or not _menu.buttons()[0].has_focus() or _menu.buttons()[0].text != verb:
		return "First focus missed %s." % verb
	_tap(JOY_BUTTON_A)
	await _tree().process_frame
	return "" if not _menu.visible else "A did not take %s." % verb


func test_first_focus_and_one_host_action() -> String:
	return await _play(func() -> String:
		var why: String = await _first("Dip the tank")
		if why != "":
			return why
		why = await _first("Calibrate the fuel gauge")
		if why != "":
			return why
		if _sent != [&"dip_fuel_tank", &"calibrate_fuel_gauge"] or not GameState.last_cal_records.has(GameState.FUEL_GAUGE_ID):
			return "Expected one dip and one record, got %s." % str(_sent)
		GameState.rover_fuel[TRACTOR] = 1.0
		why = await _first("Pour fuel")
		if why != "":
			return why
		if _sent.count(&"pour_fuel") != 1 or GameState.rover_fuel_liters(TRACTOR) != 11.0:
			return "The low tank should get one can."
		GameState.wheel_meters = GameState.wheel_service_due_m()
		why = await _first("Set up the wheels")
		if why != "":
			return why
		return "" if _farm.has_node("HUDLayer/TractorSetup") and GameState.rover_grades.is_empty() else "Open setup once without spending a try.")


func test_named_tank_and_walk_away() -> String:
	return await _play(func() -> String:
		var other: String = GameState.ensure_player_rover("player_2")
		GameState.park_rover(other, Transform3D(Basis.IDENTITY, Vector3(-14, 0.05, 0)))
		_farm.rover_node_for_id(other).global_position = Vector3(-14, 0.05, 0)
		await _open()
		_stand(-16)
		if GameState.fuel_gauge_target(HOST).get("rover_id") != other:
			return "Second tank did not become nearer."
		_tap(JOY_BUTTON_A)
		if not GameState._fuel_dips.has(TRACTOR) or GameState._fuel_dips.has(other):
			return "A dipped the nearest tank instead of the named one."
		await _open()
		var first: Button = _menu.buttons()[0]
		_stand(0)
		await _tree().process_frame
		await _tree().process_frame
		_tap(JOY_BUTTON_A)
		if not first.has_focus() or not first.disabled or not "Stand on foot beside the rover." in first.text or _sent.size() != 1:
			return "A stale dip moved focus, hid the reason or acted. " + first.text
		_tap(JOY_BUTTON_B)
		return "" if not RoverController.input_blocked else "B left the farm blocked.")


func test_no_nearby_choice_and_two_players() -> String:
	return await _play(func() -> String:
		_stand(0)
		var plain := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
		var old: Array[Dictionary] = plain.rows()
		plain.free()
		await _open()
		if _menu.rows() != old or not _menu.buttons()[0].has_focus() or _menu.buttons()[0].get_meta("action") != ActionsMenuUI.END_DAY:
			return "An empty HERE changed the day."
		_tap(JOY_BUTTON_B)
		GameState.local_player_id = "player_2"
		_stand(-18)
		await _open()
		if _menu.rows()[0].heading != "HERE" or _menu.rows()[0].label != "Dip the tank":
			return "Player two did not see the nearby tractor."
		var hint: String = "What's next to you is always at the top."
		if not hint in _menu._hint.text:
			return "Player two missed the first hint."
		_tap(JOY_BUTTON_B)
		await _open()
		if hint in _menu._hint.text:
			return "Player two saw the hint twice."
		_tap(JOY_BUTTON_B)
		GameState.local_player_id = HOST
		await _open()
		return "" if _menu.rows()[0].heading == ActionsMenuUI.DAY_HEADING else "Player two's offers leaked.")


func test_held_pad_and_bay_order() -> String:
	return await _play(func() -> String:
		_stand(-22)
		_farm._bram_bay.rover_inside = true
		_stick(0.9)
		_pad(JOY_BUTTON_A, true)
		await _open()
		_stick(1.0)
		_pad(JOY_BUTTON_A, false)
		_stick(0.0)
		if not _menu.visible or not _sent.is_empty() or not _menu.buttons()[0].has_focus():
			return "Held stick or A moved or picked the first choice."
		var rows: Array[Dictionary] = _menu.rows()
		return "" if rows[0].heading == "HERE" and rows[_farm.here_actions().size()].heading == ActionsMenuUI.BAY_HEADING else "Bram should follow HERE.")


func test_folded_words_all_choices_and_dip_calibrate_pour() -> String:
	return await _play(func() -> String:
		GameState.rover_fuel[TRACTOR] = 1.0
		var seen: Array[StringName] = []
		for pick: String in ["Dip the tank", "Calibrate the fuel gauge", "Pour fuel"]:
			var choices: Array[Dictionary] = _farm.here_actions()
			_farm._update_verb_prompt(100)
			var prompt: VerbPrompt = _farm._offer_prompt(choices[0].action)
			# Slice 1271: one offer beside the main prompt, a count, and the keys of the menu with the rest.
			if not prompt.text.ends_with("+%d more [%s]" % [choices.size() - 1, ActionsMenuUI.CHORD_TEXT]):
				return "The folded count is wrong. " + prompt.text
			_farm._update_verb_prompt(1600)
			if prompt.text.contains("\n") or not ("[LB + RB] " + choices[0].verb) in prompt.text:
				return "Standing still should still show one offer. " + prompt.text
			await _open()
			var rows: Array[Dictionary] = _menu.rows()
			var index: int = -1
			for i: int in choices.size():
				var offer: Dictionary = choices[i]
				seen.append(offer.action)
				if rows[i].heading != "HERE" or rows[i].action != offer.action or rows[i].label != offer.verb or _menu.buttons()[i].text != offer.verb:
					return "HERE disagreed with offer %d (%s)." % [i, offer.verb]
				if offer.verb == pick:
					index = i
			if index < 0 or (pick != "Dip the tank" and index != 0):
				return "Could not reach %s at the expected place." % pick
			for step: int in index:
				_tap(JOY_BUTTON_DPAD_DOWN)
			_tap(JOY_BUTTON_A)
			await _tree().process_frame
		for action: StringName in _farm.OFFER_ACTIONS:
			if not action in seen:
				return "Did not exercise " + action
		return "" if _sent == [&"dip_fuel_tank", &"calibrate_fuel_gauge", &"pour_fuel"] else "Wrong host requests %s" % str(_sent))


func test_stale_dip_and_keyboard() -> String:
	return await _play(func() -> String:
		GameState.rover_fuel[TRACTOR] = 10.0
		var why: String = await _first("Dip the tank")
		if why != "":
			return why
		for down: bool in [true, false]:
			var key := InputEventKey.new()
			key.physical_keycode = KEY_F2
			key.pressed = down
			Input.parse_input_event(key)
			Input.flush_buffered_events()
		_tap(JOY_BUTTON_B)
		Controls.last_device = Controls.Device.KEY
		_farm._update_verb_prompt(100)
		if not _farm._calibrate_prompt.text.begins_with("[0] Calibrate fuel gauge"):
			return "Keyboard calibration changed. " + _farm._calibrate_prompt.text
		Controls.last_device = Controls.Device.PAD
		await _open()
		var first: Button = _menu.buttons()[0]
		GameState.drain_rover_fuel(TRACTOR, 10.0)
		await _tree().process_frame
		await _tree().process_frame
		if not first.disabled or not first.has_focus() or not GameState.DIP_FIRST in first.text:
			return "Driving did not explain the lost dip. " + first.text
		_tap(JOY_BUTTON_B)
		# The menu above gave the reason; the prompt goes back to the step that comes first.
		_farm._update_verb_prompt(100)
		return "" if "Dip the tank" in _farm._dip_prompt.text else "The prompt should ask for the dip again. " + _farm._dip_prompt.text)


func test_largest_text_with_phone() -> String:
	var window: Window = _tree().root
	var old: Vector2i = window.size
	window.size = Vector2i(1280, 720)
	var problem: String = await preload("res://tests/test_text_size.gd").new()._at(1.25, func() -> String:
		return await _play(func() -> String:
			await _open()
			var first: Button = _menu.buttons()[0]
			var box: Rect2 = first.get_global_rect()
			if _farm._hud.put_away or not first.has_focus() or not _menu._scroll.get_global_rect().encloses(box) or not window.get_visible_rect().encloses(box):
				return "First choice outside the open list %s at %s." % [box, window.get_visible_rect()]
			return ""))
	window.size = old
	return problem


func test_check_post_and_tunnel_menu() -> String:
	var why: String = await _play(func() -> String:
		CoopWalkers.out.erase(HOST)
		GameState.claim_state.met = true
		GameState.claim_changed.emit()
		await preload("res://tests/test_claim_world.gd").new()._park(_farm, ClaimCase.MARK_AT)
		await _open()
		var first: Button = _menu.buttons()[0]
		if first.text != ClaimCase.line("verb_sight_post") or not first.has_focus():
			return "Missing sight at the mark. " + first.text
		_tap(JOY_BUTTON_A)
		return "" if _farm._hud._log_lines.has(ClaimCase.line("roz_post")) else "A missed the post.")
	if why != "":
		return why
	var hints: String = _own_hints()
	why = await _dip_in_the_tunnel()
	_forget_hints(hints)
	return why


func _dip_in_the_tunnel() -> String:
	var caves := preload("res://tests/test_tunnel_walk_scene.gd").new()
	var scene: Node = await caves._open()
	# Aboard, D-pad up switches the lights. Use the existing get-out row.
	await _open()
	for i: int in 20:
		var focused: Control = _tree().root.gui_get_focus_owner()
		if focused != null and focused.get_meta("action", &"") == &"get_out_in":
			break
		_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_A)
	await _tree().process_frame
	await _tree().process_frame
	await caves._settle()
	await _open()
	var first := _tree().root.gui_get_focus_owner() as Button
	if first == null or first.text != "Dip the tank":
		return caves._finish("No dip on foot in the tunnel. %s, %s" % [caves._out(), first.text if first else "no focus"])
	_tap(JOY_BUTTON_A)
	return caves._finish("" if scene._fuel.dipped == GameState.TUNNEL_ROVER else "Wrong tunnel tank.")


func test_a_stick_held_before_opening_waits_for_rest() -> String:
	var pads: Callable = Pads.list
	Pads.list = func() -> Array[int]: return [0] as Array[int]
	var why: String = await _play(func() -> String:
		_stick(0.9)
		# A load forgets the stick, and a stick that is held still sends nothing more.
		_menu._loaded()
		await _open()
		_stick(0.02, JOY_AXIS_LEFT_X)
		if not _menu._wait_for_rest:
			return "A tiny move on the other axis ended the wait for a held stick."
		_stick(0.0)
		return "" if not _menu._wait_for_rest else "Letting go must end the wait.")
	_stick(0.0)
	_stick(0.0, JOY_AXIS_LEFT_X)
	Pads.list = pads
	return why


## Each scene's tank rules go with it, and stop listening for a loaded farm.
func test_freed_scenes_let_go_of_their_tank_rules() -> String:
	var listening: int = GameState.farm_loaded.get_connections().size()
	var held: Array[WeakRef] = []
	var why: String = await _play(func() -> String:
		held.append(weakref(_farm._fuel))
		var before: int = _farm._fuel.generation
		GameState.farm_loaded.emit()
		return "" if _farm._fuel.generation == before + 1 else "A loaded farm must reset the farm's tank rules once.")
	if why != "":
		return why
	var caves := preload("res://tests/test_tunnel_walk_scene.gd").new()
	var scene: Node = await caves._open()
	held.append(weakref(scene._fuel))
	var before: int = scene._fuel.generation
	GameState.farm_loaded.emit()
	why = caves._finish("" if scene._fuel.generation == before + 1 else "A loaded farm must reset the tunnel's tank rules once.")
	if why != "":
		return why
	for i: int in 2:
		if held[i].get_ref() != null:
			return "The %s's tank rules outlived it." % ["farm", "tunnel"][i]
	var left: int = GameState.farm_loaded.get_connections().size()
	return "" if left == listening else "farm_loaded has %d listeners, had %d." % [left, listening]
