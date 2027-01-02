extends RefCounted
## Slice 338: quitting takes two presses, no two farm actions share a pad button
## or a key by accident, the farm's own E and L lines, F2 for the actions menu,
## and the controls guide showing whole rows.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")

## Pad buttons two actions may share, each with why it is safe.
const PAD_SHARED_OK: Dictionary[String, String] = {
	"get_out_in+rover_lights": "D-pad up: the farm reads get_out_in first and switches its headlights itself. In tunnel scenes it switches lights aboard and gets back in while on foot.",
	"moon_tether+rover_dig": "X: moon_tether is read only on the moons, rover_dig only on the farm and in the Basalt Tunnels.",
	"leave_marker+stone_kind": "D-pad right: leave_marker is read only in the on-foot areas off the farm.",
}
## Keys two actions may share, each with why it is safe (they depend on the place).
const KEY_SHARED_OK: Dictionary[String, String] = {
	"rover_lights+sell_lin": "L: in Bram's bay it sells to Lin; elsewhere on the farm it says the headlights are automatic.",
	"moon_tether+open_robots": "T: the robots panel opens only in Bram's bay; moon_tether is read only on Phobos.",
	"leave_marker+place_stone": "B: leave_marker is read only in the on-foot areas off the farm.",
}


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## A key press as the OS sends it: the typed and the physical key both set.
func _press(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event


func _pad(index: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	return event


func _reset_controls() -> void:
	Controls.last_device = Controls.Device.KEY
	Controls.pad_present_override = false
	Controls.reset_shown()


## Every global the tests below touch, as it came in, so a test puts back what
## it found rather than forcing the defaults it happens to prefer.
func _global_state() -> Dictionary:
	return {
		"device": Controls.last_device, "pad": Controls.pad_present_override,
		"settle": Controls.settle_text, "shown_known": Controls._shown_known,
		"shown_pad": Controls._shown_pad, "raw_pad": Controls._raw_pad, "raw_msec": Controls._raw_msec,
		"players": CoopSession.players.duplicate(), "guest": FarmCommands.guest,
		"farm_open": SaveGame.farm_open, "blocked": RoverController.input_blocked,
		"paused": _tree().paused, "local": GameState.local_player_id,
		"tractor_job": GameState.tractor_job,
		"out": CoopWalkers.out.duplicate(true), "riding": CoopWalkers.riding.duplicate(true),
		"in_area": CoopWalkers.in_area.duplicate(true), "asking": CoopWalkers.asking,
	}


func _restore_global(state: Dictionary) -> void:
	Controls.last_device = state["device"]
	Controls.pad_present_override = state["pad"]
	Controls.settle_text = state["settle"]
	Controls._shown_known = state["shown_known"]
	Controls._shown_pad = state["shown_pad"]
	Controls._raw_pad = state["raw_pad"]
	Controls._raw_msec = state["raw_msec"]
	CoopSession.players.assign(state["players"])
	FarmCommands.guest = state["guest"]
	SaveGame.farm_open = state["farm_open"]
	RoverController.input_blocked = state["blocked"]
	_tree().paused = state["paused"]
	GameState.local_player_id = state["local"]
	GameState.tractor_job = state["tractor_job"]
	CoopWalkers.out = (state["out"] as Dictionary).duplicate(true)
	CoopWalkers.riding = (state["riding"] as Dictionary).duplicate(true)
	CoopWalkers.in_area = (state["in_area"] as Dictionary).duplicate(true)
	CoopWalkers.asking = state["asking"]


# --- Quit takes two presses -------------------------------------------------

func _pause_with(calls: Array[String]) -> PauseUI:
	var pause := PauseUI.new()
	pause.saver = func() -> String:
		calls.append("save")
		return ""
	pause.quitter = func() -> void: calls.append("quit")
	_tree().root.add_child(pause)
	return pause


func _end_pause(pause: PauseUI, state: Dictionary) -> void:
	pause.close()
	pause.free()
	_restore_global(state)


func test_quit_needs_two_presses_alone_with_guests_and_as_a_guest() -> String:
	var state: Dictionary = _global_state()
	var problem: String = ""
	# [players, guest, first-press note, what the second press does]
	var cases: Array = [
		[["player_1"], false, "Press again to save and quit.", ["save", "quit"]],
		[["player_1", "player_2"], false, "Guests will be dropped. Press again to save and quit.", ["save", "quit"]],
		[["player_1", "player_2"], true, "Press again to leave. The farm keeps going for the host.", ["quit"]],
	]
	for case: Array in cases:
		var calls: Array[String] = []
		var pause := _pause_with(calls)
		SaveGame.farm_open = true
		CoopSession.players.assign(case[0])
		FarmCommands.guest = case[1]
		pause.open()
		var room := pause._note.get_theme_stylebox(&"normal").get_minimum_size()
		pause._quit_button.pressed.emit()
		if problem == "" and pause._note.get_theme_stylebox(&"normal").get_minimum_size() != room:
			problem = "The quit note should keep its space when it appears."
		if problem == "" and (not calls.is_empty() or pause._note.text != case[2]):
			problem = "The first press must only say '%s', got '%s' and calls %s." % [case[2], pause._note.text, calls]
		pause._quit_button.pressed.emit()
		if problem == "" and str(calls) != str(case[3]):
			problem = "The second press must do %s, did %s." % [case[3], calls]
		_end_pause(pause, state)
	return problem


func test_closing_or_moving_focus_disarms_quit() -> String:
	var state: Dictionary = _global_state()
	var calls: Array[String] = []
	var pause := _pause_with(calls)
	SaveGame.farm_open = true
	var problem: String = ""
	pause.open()
	pause._quit_button.grab_focus()
	pause._quit_button.pressed.emit()
	pause._resume_button.grab_focus()
	if pause._armed or pause._note.text != "":
		problem = "Focus leaving QUIT must disarm it and clear the note."
	pause._quit_button.grab_focus()
	pause._quit_button.pressed.emit()
	pause.close()
	pause.open()
	pause._quit_button.grab_focus()
	if problem == "" and (pause._armed or pause._note.text != ""):
		problem = "Closing the panel must disarm QUIT."
	pause._quit_button.pressed.emit()
	CoopSession.players = ["player_1", "player_2"]
	pause._on_players_changed()
	if problem == "" and (pause._armed or pause._note.text != ""):
		problem = "A change in the players must disarm QUIT."
	if problem == "" and not calls.is_empty():
		problem = "Nothing may be saved or quit without a second press: %s" % [calls]
	_end_pause(pause, state)
	return problem


func test_a_failed_save_stays_armed_and_retries() -> String:
	var state: Dictionary = _global_state()
	var calls: Array[String] = []
	var pause := _pause_with(calls)
	var answers: Array[String] = ["Disk full.", ""]
	pause.saver = func() -> String:
		calls.append("save")
		return answers.pop_front()
	SaveGame.farm_open = true
	FarmCommands.guest = false
	var problem: String = ""
	pause.open()
	pause._on_quit()
	pause._on_quit()
	if str(calls) != str(["save"]) or pause._note.text != "SAVE FAILED: Disk full." or not pause._armed:
		problem = "A failed save must say so and stay armed: %s, '%s'." % [calls, pause._note.text]
	pause._on_quit()
	if problem == "" and str(calls) != str(["save", "save", "quit"]):
		problem = "The next press must save again and quit: %s" % [calls]
	_end_pause(pause, state)
	return problem


func test_window_close_stops_on_failed_save_and_closes_on_retry_or_second_close() -> String:
	var state: Dictionary = _global_state()
	var held_quitter: Callable = SaveGame.close_quitter
	var held_saver: Callable = SaveGame.close_saver
	var held_warning: PauseUI = SaveGame._close_warning
	var calls: Array[String] = []
	# A scene's own panel, and a page open over the farm that keeps Esc to itself.
	var pause := _pause_with(calls)
	var page := Control.new()
	page.add_to_group(QuestsUI.MODAL_GROUP)
	_tree().root.add_child(page)
	var save_result: Array[String] = ["Disk full."]
	SaveGame.close_saver = func() -> String:
		calls.append("close_save")
		return save_result[0]
	SaveGame.close_quitter = func() -> void: calls.append("close_quit")
	SaveGame._close_warning = null
	var close := func() -> void: SaveGame._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var problem: String = _close_cases(calls, save_result, close, pause)
	if is_instance_valid(SaveGame._close_warning):
		SaveGame._close_warning.get_parent().free()
	SaveGame.close_quitter = held_quitter
	SaveGame.close_saver = held_saver
	SaveGame._close_warning = held_warning
	page.free()
	_end_pause(pause, state)
	return problem


func _close_cases(calls: Array[String], save_result: Array[String], close: Callable, pause: PauseUI) -> String:
	# The title page and a guest close at once, without saving.
	for case: Array in [[false, false], [true, true]]:
		calls.clear()
		SaveGame.farm_open = case[0]
		FarmCommands.guest = case[1]
		close.call()
		if calls != ["close_quit"]:
			return "Title and guest must close at once: %s %s" % [case, calls]
	SaveGame.farm_open = true
	FarmCommands.guest = false
	calls.clear()
	save_result[0] = ""
	close.call()
	if calls != ["close_save", "close_quit"]:
		return "A good save closes at once: %s" % [calls]
	# A failed save shows a warning of its own, over the open page.
	calls.clear()
	save_result[0] = "Disk full."
	_tree().paused = false
	close.call()
	var warning: PauseUI = SaveGame._close_warning
	if calls != ["close_save"] or warning == null or not warning.visible or warning == pause:
		return "A failed close must stay open and warn: %s" % [calls]
	if (warning.get_parent() as CanvasLayer).layer != PauseUI.WARNING_LAYER:
		return "The warning must be over every page."
	if warning._note.text != "SAVE FAILED: Disk full." or warning._rows.visible or not warning._quit_unsaved_button.visible:
		return "The warning is wrong: '%s'" % warning._note.text
	# Moving to the other key, and another player coming, must leave it there.
	warning._quit_unsaved_button.grab_focus()
	warning._on_players_changed()
	if not warning._quit_unsaved_button.visible or warning._note.text == "":
		return "QUIT WITHOUT SAVING must stay."
	warning._quit_unsaved_button.pressed.emit()
	if calls != ["close_save", "close_quit"]:
		return "Quit without saving must only quit: %s" % [calls]
	calls.clear()
	close.call()
	if calls != ["close_save", "close_quit"]:
		return "A second close always quits: %s" % [calls]
	# Back to the game: the warning is gone, and the next close warns again.
	warning.close()
	if _tree().paused:
		return "Resume must let the game run."
	if not warning.get_parent().is_queued_for_deletion():
		return "The warning must not be left behind."
	calls.clear()
	close.call()
	if calls != ["close_save"] or SaveGame._close_warning == warning or not SaveGame._close_warning.visible:
		return "After resume a failed close warns again: %s" % [calls]
	return ""

func test_up_from_resume_reaches_reduced_effects() -> String:
	var state: Dictionary = _global_state()
	var pause := PauseUI.new()
	_tree().root.add_child(pause)
	pause.open()
	# Focus moves by where the buttons are: let the panel lay itself out first.
	await _tree().process_frame
	await _tree().process_frame
	_tree().root.push_input(_press(KEY_UP))
	var owner: Control = _tree().root.gui_get_focus_owner()
	var problem: String = "" if owner == pause._rows.reduced_effects else "Up from RESUME must reach Reduced effects, reached %s." % owner
	# One more reaches the text sizes, so a pad can change them too.
	_tree().root.push_input(_press(KEY_UP))
	owner = _tree().root.gui_get_focus_owner()
	if problem == "" and owner != pause._rows.text_size_keys[0]:
		problem = "Up from Reduced effects must reach the text sizes, reached %s." % owner
	pause.close()
	pause.free()
	_restore_global(state)
	return problem


# --- No accidental shared buttons or keys ------------------------------------

## action -> its events, from the InputMap; ui_* (panel navigation) left out.
func _bindings() -> Dictionary[StringName, Array]:
	var all: Dictionary[StringName, Array] = {}
	for action: StringName in InputMap.get_actions():
		if not String(action).begins_with("ui_"):
			all[action] = InputMap.action_get_events(action)
	return all


## "a+b" for every two actions that share a pad button (pad) or a key, but are not
## on the allowed list. A key may be bound by keycode or by physical_keycode.
func _shared(bindings: Dictionary[StringName, Array], pad: bool) -> PackedStringArray:
	var by_input: Dictionary = {}
	for action: StringName in bindings:
		for event: InputEvent in bindings[action]:
			var id: int = -1
			if pad and event is InputEventJoypadButton:
				id = (event as InputEventJoypadButton).button_index
			elif not pad and event is InputEventKey:
				var key := event as InputEventKey
				id = key.keycode if key.keycode != KEY_NONE else key.physical_keycode
			if id < 0:
				continue
			var holders: Array = by_input.get(id, [])
			if not holders.has(String(action)):
				holders.append(String(action))
			by_input[id] = holders
	var allowed: Dictionary[String, String] = PAD_SHARED_OK if pad else KEY_SHARED_OK
	var bad: PackedStringArray = []
	for id: int in by_input:
		var holders: Array = by_input[id]
		holders.sort()
		for i: int in holders.size():
			for j: int in range(i + 1, holders.size()):
				var pair: String = "%s+%s" % [holders[i], holders[j]]
				if not allowed.has(pair):
					bad.append(pair)
	return bad


func _with_event(bindings: Dictionary[StringName, Array], action: StringName, drop: Callable, add: InputEvent) -> Dictionary[StringName, Array]:
	var copy: Dictionary[StringName, Array] = bindings.duplicate()
	var events: Array = (copy[action] as Array).filter(func(event: InputEvent) -> bool: return not drop.call(event))
	events.append(add)
	copy[action] = events
	return copy


func test_no_two_farm_actions_share_a_pad_button() -> String:
	var bad: PackedStringArray = _shared(_bindings(), true)
	if not bad.is_empty():
		return "Pad buttons shared with no reason on the list: %s" % ", ".join(bad)
	# The old layout had get_out_in on L3 with walk_run: the check must catch it.
	var old := _with_event(_bindings(), &"get_out_in", func(event: InputEvent) -> bool: return event is InputEventJoypadButton,
		_pad(JOY_BUTTON_LEFT_STICK))
	if not "get_out_in+walk_run" in _shared(old, true):
		return "The check must catch get_out_in and walk_run both on L3."
	return ""


func test_no_two_farm_actions_share_a_key() -> String:
	var bad: PackedStringArray = _shared(_bindings(), false)
	if not bad.is_empty():
		return "Keys shared with no reason on the list: %s" % ", ".join(bad)
	# The old layout had Pets on the physical U, with build mode on the typed U.
	var u := InputEventKey.new()
	u.physical_keycode = KEY_U
	var old := _with_event(_bindings(), &"open_pets", func(event: InputEvent) -> bool: return event is InputEventKey, u)
	if not "build_mode+open_pets" in _shared(old, false):
		return "The check must catch Pets and build mode both on U."
	return ""


func test_every_allowed_pair_really_shares_and_says_why() -> String:
	for pad: bool in [true, false]:
		var allowed: Dictionary[String, String] = PAD_SHARED_OK if pad else KEY_SHARED_OK
		for pair: String in allowed:
			if allowed[pair].length() < 20:
				return "%s needs a reason." % pair
			var both: PackedStringArray = pair.split("+")
			if not InputMap.has_action(both[0]) or not InputMap.has_action(both[1]):
				return "%s names an action that is gone." % pair
			# A stale entry would hide a later clash: every listed pair must still share.
			if not _share(InputMap.action_get_events(both[0]), InputMap.action_get_events(both[1]), pad):
				return "%s is on the allowed list but no longer shares: take it off." % pair
	return ""


func _share(a: Array, b: Array, pad: bool) -> bool:
	for one: InputEvent in a:
		for two: InputEvent in b:
			if pad and one is InputEventJoypadButton and two is InputEventJoypadButton:
				if (one as InputEventJoypadButton).button_index == (two as InputEventJoypadButton).button_index:
					return true
			elif not pad and one is InputEventKey and two is InputEventKey:
				var k1 := one as InputEventKey
				var k2 := two as InputEventKey
				if (k1.keycode if k1.keycode != KEY_NONE else k1.physical_keycode) == (k2.keycode if k2.keycode != KEY_NONE else k2.physical_keycode):
					return true
	return false


func test_the_tractor_hints_name_l3_and_dpad_up_on_a_pad() -> String:
	var state: Dictionary = _global_state()
	Controls.settle_text = false
	Controls.pad_present_override = true
	Controls.last_device = Controls.Device.PAD
	GameState.local_player_id = GameState.HOST_PLAYER_ID
	var problem: String = ""
	GameState.tractor_job = GameState.TRACTOR_JOB_RUN
	var run: String = GameState.tractor_hint(GameState.HOST_PLAYER_ID)
	if not run.begins_with("Hold L3 to run"):
		problem = "On a pad the run step must say 'Hold L3 to run', got '%s'." % run
	GameState.tractor_job = GameState.TRACTOR_JOB_BOARD
	var board: String = GameState.tractor_hint(GameState.HOST_PLAYER_ID)
	if problem == "" and board != "Press D-pad up to get in":
		problem = "On a pad the board step must say 'Press D-pad up to get in', got '%s'." % board
	_restore_global(state)
	return problem


# --- The farm: U, F6, F or D-pad up, E and L ----------------------------------

## The farm scene, with this screen the host in its own rover, parked well away
## from the pads. Returns [farm, held snapshot, the globals as they came in].
func _farm() -> Array:
	var held: Dictionary = SaveGame.snapshot()
	var saved: Dictionary = _global_state()
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.harvest_bin.clear()
	GameState.ensure_player_rover("player_1")
	var farm: Node = FarmScene.instantiate()
	_tree().root.add_child(farm)
	_tree().root.gui_release_focus()
	return [farm, held, saved]


func _end_farm(made: Array, problem: String) -> String:
	var farm: Node = made[0]
	_tree().root.remove_child(farm)
	farm.free()
	SaveGame.restore(made[1])
	# The walker state (and every other global) as it came in, not cleared.
	_restore_global(made[2])
	return problem


func _farm_const(farm: Node, name: String) -> String:
	return (farm.get_script() as Script).get_script_constant_map()[name]


func _said(farm: Node, line: String) -> int:
	var hud: FieldPhoneHUD = farm.get(&"_hud")
	return Array(hud._log_lines).count(line)


## The phone drops a line repeated within a moment; a test that moves on in
## no time at all forgets the last line's time.
func _forget_last_log(farm: Node) -> void:
	(farm.get(&"_hud") as FieldPhoneHUD)._last_log_msec = -1000000


func test_u_on_the_farm_reaches_build_mode_and_f6_opens_pets() -> String:
	var made: Array = _farm()
	var farm: Node = made[0]
	var problem: String = ""
	_tree().root.push_input(_press(KEY_U))
	if not farm.get(&"_build_on"):
		problem = "U on the farm must turn build mode on."
	_tree().root.push_input(_press(KEY_U))
	var pets: PetsUI = null
	for node: Node in farm.find_children("*", "PetsUI", true, false):
		pets = node as PetsUI
	_tree().root.push_input(_press(KEY_F6))
	if problem == "" and (pets == null or not pets.visible):
		problem = "F6 on the farm must open Pets."
	if problem == "" and farm.get(&"_build_on"):
		problem = "F6 must not touch build mode."
	_tree().root.push_input(_press(KEY_F6))
	if problem == "" and pets.visible:
		problem = "F6 again must close Pets."
	return _end_farm(made, problem)


func test_get_out_in_waits_while_a_panel_is_open() -> String:
	var made: Array = _farm()
	var farm: Node = made[0]
	var problem: String = ""
	var panel := Control.new()
	panel.add_to_group(QuestsUI.MODAL_GROUP)
	_tree().root.add_child(panel)
	# Each press is judged on its own: two toggles must not cancel out unseen.
	_tree().root.push_input(_pad(JOY_BUTTON_DPAD_UP))
	await _tree().process_frame
	await _tree().process_frame
	if CoopWalkers.on_foot():
		problem = "With a panel open, D-pad up must not get out of the rover."
	_tree().root.push_input(_press(KEY_F))
	await _tree().process_frame
	await _tree().process_frame
	if problem == "" and CoopWalkers.on_foot():
		problem = "With a panel open, F must not get out of the rover."
	panel.free()
	_tree().root.gui_release_focus()
	_tree().root.push_input(_pad(JOY_BUTTON_DPAD_UP))
	await _tree().process_frame
	await _tree().process_frame
	if problem == "" and not CoopWalkers.on_foot():
		problem = "With no panel open, D-pad up must get out of the stopped rover."
	CoopWalkers.out.erase("player_1")
	_tree().root.push_input(_press(KEY_F))
	await _tree().process_frame
	await _tree().process_frame
	if problem == "" and not CoopWalkers.on_foot():
		problem = "With no panel open, F must get out of the stopped rover."
	# Starting on foot, beside the rover: one press gets back in.
	CoopWalkers.out.erase("player_1")
	var rover: RoverController = farm.get(&"_rover")
	var at: Vector3 = rover.global_position + Vector3(3.0, 0.0, 0.0)
	CoopWalkers.out["player_1"] = [at.x, at.y, at.z, 0.0, 0.0]
	await _tree().process_frame
	await _tree().process_frame
	_tree().root.push_input(_press(KEY_F))
	await _tree().process_frame
	await _tree().process_frame
	if problem == "" and CoopWalkers.on_foot():
		problem = "On foot beside the rover, F must get back in."
	return _end_farm(made, problem)


func test_e_with_nothing_in_reach_says_so_now_and_then() -> String:
	var made: Array = _farm()
	var farm: Node = made[0]
	var line: String = _farm_const(farm, "NOTHING_TO_USE")
	var rover: RoverController = farm.get(&"_rover")
	var problem: String = ""
	for i: int in 3:
		_forget_last_log(farm)
		_tree().root.push_input(_press(KEY_E))
	if _said(farm, line) != 1:
		problem = "E with nothing in reach must say it once for repeated presses, said %d." % _said(farm, line)
	rover.global_position += Vector3(6.0, 0.0, 0.0)
	_forget_last_log(farm)
	_tree().root.push_input(_press(KEY_E))
	if problem == "" and _said(farm, line) != 2:
		problem = "After the rover moves over 5 m it must say it again."
	var hints: Dictionary = farm.get(&"_hints_said")
	(hints[line] as Array)[1] = int(hints[line][1]) - 31000
	_forget_last_log(farm)
	_tree().root.push_input(_press(KEY_E))
	if problem == "" and _said(farm, line) != 3:
		problem = "After 30 s it must say it again."
	# Riding as a passenger: E keeps the riding refusal, never the fallback.
	CoopWalkers.riding["player_1"] = GameState.ROVER
	_forget_last_log(farm)
	_tree().root.push_input(_press(KEY_E))
	if problem == "" and (_said(farm, CoopWalkers.RIDING_REFUSAL) != 1 or _said(farm, line) != 3):
		problem = "E while riding must say the riding refusal, not the nothing-to-use line."
	CoopWalkers.riding.erase("player_1")
	# On foot: E keeps the on-foot refusal.
	var foot_at: Vector3 = rover.global_position + Vector3(-3.0, 0.0, 0.0)  # the side away from where Bram may stand
	CoopWalkers.out["player_1"] = [foot_at.x, foot_at.y, foot_at.z, 0.0, 0.0]
	_forget_last_log(farm)
	_tree().root.push_input(_press(KEY_E))
	if problem == "" and (_said(farm, CoopWalkers.REFUSAL) != 1 or _said(farm, line) != 3):
		problem = "E on foot must say the on-foot refusal, not the nothing-to-use line."
	CoopWalkers.out.erase("player_1")
	# A real target wins: parked in Bram's bay, E opens his stall (slice 772).
	rover.global_position = BramBay.pose().origin
	rover.reset_physics_interpolation()
	await _tree().process_frame
	await _tree().process_frame
	farm.get(&"_hints_said").clear()
	_forget_last_log(farm)
	_tree().root.push_input(_press(KEY_E))
	await _tree().process_frame
	var stall: Control = farm.get(&"_stall")
	if problem == "" and (not stall.visible or _said(farm, line) != 3):
		problem = "In Bram's bay, E must open his stall: open %s, fallback said %d." % [stall.visible, _said(farm, line)]
	stall.call(&"close")
	return _end_farm(made, problem)


func test_l_on_the_farm_says_the_headlights_are_automatic() -> String:
	var made: Array = _farm()
	var farm: Node = made[0]
	var line: String = _farm_const(farm, "HEADLIGHTS_AUTOMATIC")
	var problem: String = ""
	var lights: bool = GameState.rover_lights
	_tree().root.push_input(_press(KEY_L))
	_forget_last_log(farm)
	_tree().root.push_input(_press(KEY_L))
	if _said(farm, line) != 1 or GameState.rover_lights != lights:
		problem = "L in the rover on the farm must say the headlights are automatic, once, said %d." % _said(farm, line)
	# In Bram's bay L still sells to Lin.
	(farm.get(&"_bram_bay") as ParkingPad).rover_inside = true
	farm.get(&"_hints_said").clear()
	_forget_last_log(farm)
	_tree().root.push_input(_press(KEY_L))
	if problem == "" and (_said(farm, line) != 1 or _said(farm, "LIN: " + GameState.lin_bin_quote(GameState.local_player_id)) != 1):
		problem = "L in Bram's bay must still sell to Lin."
	(farm.get(&"_bram_bay") as ParkingPad).rover_inside = false
	# Riding as a passenger: the riding refusal, not the headlights line.
	CoopWalkers.riding["player_1"] = GameState.ROVER
	_forget_last_log(farm)
	_tree().root.push_input(_press(KEY_L))
	if problem == "" and (_said(farm, CoopWalkers.RIDING_REFUSAL) != 1 or _said(farm, line) != 1):
		problem = "L while riding must say the riding refusal, not the headlights line."
	CoopWalkers.riding.erase("player_1")
	# On foot: the on-foot refusal, not the headlights line (slice 348).
	var lights_said: int = _said(farm, line)
	var rover: RoverController = farm.get(&"_rover")
	var at: Vector3 = rover.global_position + Vector3(3.0, 0.0, 0.0)
	CoopWalkers.out["player_1"] = [at.x, at.y, at.z, 0.0, 0.0]
	farm.get(&"_hints_said").clear()
	_forget_last_log(farm)
	_tree().root.push_input(_press(KEY_L))
	if problem == "" and (_said(farm, CoopWalkers.REFUSAL) != 1 or _said(farm, line) != lights_said):
		problem = "L on foot on the farm must give the on-foot refusal, not the headlights line."
	return _end_farm(made, problem)


# --- F2 and the actions menu ---------------------------------------------------

func test_f2_opens_and_closes_the_actions_menu_but_not_over_a_panel() -> String:
	var state: Dictionary = _global_state()
	var viewport := SubViewport.new()
	_tree().root.add_child(viewport)
	var menu := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
	viewport.add_child(menu)
	await _tree().process_frame
	var problem: String = ""
	# From each starting value: blocked while open, that value back on close.
	for was_blocked: bool in [false, true]:
		RoverController.input_blocked = was_blocked
		viewport.push_input(_press(KEY_F2))
		if not menu.visible or not viewport.is_input_handled():
			problem = "F2 must open the actions menu."
		elif not RoverController.input_blocked:
			problem = "While the menu is open, rover input must be blocked (was %s)." % was_blocked
		viewport.push_input(_press(KEY_F2))
		if problem == "" and menu.visible:
			problem = "F2 again must close it."
		elif problem == "" and RoverController.input_blocked != was_blocked:
			problem = "Closing must put back input_blocked=%s, got %s." % [was_blocked, RoverController.input_blocked]
	var other := Control.new()
	other.add_to_group(QuestsUI.MODAL_GROUP)
	viewport.add_child(other)
	viewport.push_input(_press(KEY_F2))
	if problem == "" and menu.visible:
		problem = "F2 must not open the menu over another panel."
	viewport.free()
	_restore_global(state)
	return problem


func test_the_menu_names_the_keys_of_the_device_in_use() -> String:
	var state: Dictionary = _global_state()
	# The real settling case, settling left ON: pad play has settled the shown
	# device on the pad, then F2 arrives well inside the settle time.
	Controls.settle_text = true
	Controls.pad_present_override = true
	Controls.last_device = Controls.Device.PAD
	Controls.reset_shown()
	if not Controls.shown_pad():
		_restore_global(state)
		return "Setup must settle the shown device on the pad first."
	var menu := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
	_tree().root.add_child(menu)
	await _tree().process_frame
	var problem: String = ""
	Controls.note_event(_press(KEY_F2))
	if problem == "" and not Controls.shown_pad():
		problem = "Setup must still be inside the settle time when F2 arrives."
	menu._unhandled_input(_press(KEY_F2))
	if not menu.visible or menu._hint.text != "Space picks, Esc closes.  Farm tools: 1 to 6 or wheel to pick, E to use." or menu._close_button.text != "CLOSE  (Esc)":
		problem = "F2 after pad play must name Space and Esc at once, got '%s', '%s'." % [menu._hint.text, menu._close_button.text]
	# Switching device while it is open renames the keys, no settle wait.
	Controls.note_event(_pad(JOY_BUTTON_A))
	menu._input(_pad(JOY_BUTTON_A))
	await _tree().process_frame
	if problem == "" and (menu._hint.text != "A picks, B closes.  Farm tools: RS left or right to pick, %s to use." % Controls.pad_label(&"interact") or menu._close_button.text != "CLOSE  (B)"):
		problem = "Switching to a pad while open must name A and B, got '%s', '%s'." % [menu._hint.text, menu._close_button.text]
	Controls.note_event(_press(KEY_A))
	menu._input(_press(KEY_A))
	await _tree().process_frame
	if problem == "" and menu._hint.text != "Space picks, Esc closes.  Farm tools: 1 to 6 or wheel to pick, E to use.":
		problem = "Switching to a keyboard while open must name Space and Esc, got '%s'." % menu._hint.text
	menu.close()
	# The chord is the pad, whatever the last device was.
	_reset_controls()
	Controls.pad_present_override = true
	menu._input(_pad(JOY_BUTTON_LEFT_SHOULDER))
	menu._input(_pad(JOY_BUTTON_RIGHT_SHOULDER))
	if problem == "" and (not menu.visible or menu._hint.text != "A picks, B closes.  Farm tools: RS left or right to pick, %s to use." % Controls.pad_label(&"interact") or menu._close_button.text != "CLOSE  (B)"):
		problem = "The LB + RB chord must name A and B, got '%s', '%s'." % [menu._hint.text, menu._close_button.text]
	menu.close()
	menu.free()
	_restore_global(state)
	return problem


func test_the_guide_lists_the_actions_menu_with_its_chord() -> String:
	for group: Dictionary in ControlsGuideUI.GROUPS:
		for line: Dictionary in group["lines"]:
			if line.get("action") == &"open_actions":
				if group["title"] != "MENUS" or line["verb"] != "Actions menu":
					return "The actions menu belongs under MENUS as 'Actions menu'."
				if ControlsGuideUI.key_text(line) != "F2" or ControlsGuideUI.pad_text(line) != "LB + RB":
					return "Its line must read F2 and LB + RB, not %s and %s." % [ControlsGuideUI.key_text(line), ControlsGuideUI.pad_text(line)]
				return ""
	return "The guide has no line for the actions menu."


# --- The guide shows whole rows ----------------------------------------------

func _rows_cut(guide: ControlsGuideUI) -> String:
	var top: int = guide._scroll.scroll_vertical
	var height: float = guide._scroll.size.y
	for row: Control in guide._rows.get_children():
		var start: float = row.position.y - top
		var end: float = start + row.size.y
		if (start < -0.5 and end > 0.5) or (start < height - 0.5 and end > height + 0.5):
			return "row at %s to %s is cut (scroll %d, height %s)" % [start, end, top, height]
	return ""


func test_the_guide_shows_whole_rows_at_both_sizes() -> String:
	var state: Dictionary = _global_state()
	var problem: String = ""
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		var viewport := SubViewport.new()
		viewport.size = size
		_tree().root.add_child(viewport)
		var guide := ControlsGuideUI.new()
		viewport.add_child(guide)
		guide.open()
		await _tree().process_frame
		await _tree().process_frame
		var row_h: int = ControlsGuideUI.ROW_H
		var panel: Control = guide.get_child(0).get_child(0) as Control
		for row: Control in guide._rows.get_children():
			if problem == "" and not is_equal_approx(row.size.y, row_h):
				problem = "%s: every row must be %d high, one is %s." % [size, row_h, row.size.y]
		if problem == "" and not is_zero_approx(fmod(guide._scroll.size.y, row_h)):
			problem = "%s: the list must show a whole number of rows, height %s." % [size, guide._scroll.size.y]
		if problem == "" and not Rect2(Vector2.ZERO, Vector2(size)).encloses(panel.get_global_rect()):
			problem = "%s: the panel must fit, it is %s." % [size, panel.get_global_rect()]
		if problem == "" and _rows_cut(guide) != "":
			problem = "%s at the top: %s" % [size, _rows_cut(guide)]
		guide._scroll.scroll_vertical = 100000
		await _tree().process_frame
		var end: int = guide._scroll.scroll_vertical
		if problem == "" and (end <= 0 or end % row_h != 0 or _rows_cut(guide) != ""):
			problem = "%s at the end (scroll %d): %s" % [size, end, _rows_cut(guide)]
		guide.close()
		viewport.free()
	_restore_global(state)
	return problem


func _wheel(down: bool, factor: float = 1.0) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	event.pressed = true
	event.factor = factor
	return event


func _mouse_left(pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	return event


## Real input only: wheel steps through the viewport, the arrow keys through
## Input, and the mouse button through Input while the scrollbar is held.
func test_the_guide_snaps_only_once_scrolling_settles() -> String:
	var state: Dictionary = _global_state()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	_tree().root.add_child(viewport)
	var guide := ControlsGuideUI.new()
	viewport.add_child(guide)
	guide.open()
	await _tree().process_frame
	await _tree().process_frame
	var row_h: int = ControlsGuideUI.ROW_H
	var problem: String = ""
	# Small wheel steps, one per frame: nothing snaps back between them, the
	# steps add up, and the snap lands on a whole row once they settle.
	var before: int = guide._scroll.scroll_vertical
	for i: int in 3:
		var step := _wheel(true, 0.2)
		step.position = guide._scroll.get_global_rect().get_center()
		viewport.push_input(step)
		await _tree().process_frame
		if guide._scroll.scroll_vertical < before:
			problem = "A wheel step must not snap back: %d then %d." % [before, guide._scroll.scroll_vertical]
		before = guide._scroll.scroll_vertical
	if problem == "" and before <= 0:
		problem = "Wheel steps must scroll the guide, it is still at %d." % before
	await _tree().create_timer(ControlsGuideUI.SNAP_SETTLE_S + 0.15).timeout
	await _tree().process_frame
	if problem == "" and guide._scroll.scroll_vertical % row_h != 0:
		problem = "Once the wheel settles it must snap to a whole row, is %d." % guide._scroll.scroll_vertical
	# The arrow keys scroll while held and snap the way they were going, at once
	# on release (no settle wait).
	Input.parse_input_event(_press(KEY_DOWN))
	await _tree().process_frame
	await _tree().process_frame
	var held_at: int = guide._scroll.scroll_vertical
	var release := InputEventKey.new()
	release.keycode = KEY_DOWN
	release.physical_keycode = KEY_DOWN
	release.pressed = false
	Input.parse_input_event(release)
	await _tree().process_frame
	await _tree().process_frame
	if problem == "" and (guide._scroll.scroll_vertical % row_h != 0 or guide._scroll.scroll_vertical < held_at):
		problem = "Releasing Down must snap on to a whole row at once, held %d, now %d." % [held_at, guide._scroll.scroll_vertical]
	# While the mouse holds (the scrollbar), no snap; after it lets go, the
	# pending snap still lands, so it cannot stay unsnapped forever.
	var dragged: int = guide._scroll.scroll_vertical
	for i: int in 4:
		if dragged % row_h != 0:
			break
		var drag_step := _wheel(true, 0.2)
		drag_step.position = guide._scroll.get_global_rect().get_center()
		viewport.push_input(drag_step)
		await _tree().process_frame
		dragged = guide._scroll.scroll_vertical
	if problem == "" and dragged % row_h == 0:
		problem = "Setup must leave the scroll off a whole row, it is at %d." % dragged
	Input.parse_input_event(_mouse_left(true))
	await _tree().create_timer(ControlsGuideUI.SNAP_SETTLE_S + 0.15).timeout
	await _tree().process_frame
	if problem == "" and guide._scroll.scroll_vertical != dragged:
		problem = "While the mouse holds the scrollbar it must not snap, %d became %d." % [dragged, guide._scroll.scroll_vertical]
	Input.parse_input_event(_mouse_left(false))
	await _tree().create_timer(ControlsGuideUI.SNAP_SETTLE_S + 0.15).timeout
	await _tree().process_frame
	if problem == "" and guide._scroll.scroll_vertical % row_h != 0:
		problem = "After the scrollbar is let go the snap must land, is %d." % guide._scroll.scroll_vertical
	guide.close()
	viewport.free()
	_restore_global(state)
	return problem


## On a phone the whole warning is on the screen, with keys for a finger and words to read.
func test_the_failed_save_warning_fits_a_phone() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var root: Window = tree.root
	var size: Vector2i = root.size
	var units: Vector2i = root.content_scale_size
	var phone := Vector2i(844, 390)
	root.size = phone
	root.content_scale_size = GameSettings.units_for(phone)
	# The game's own one would work on the same page.
	var others: Array[Node] = root.find_children("*", "CanvasLayer", true, false).filter(func(it: Node) -> bool: return it is PhoneZoom)
	for other: Node in others:
		other.process_mode = Node.PROCESS_MODE_DISABLED
	var zoom := PhoneZoom.new()
	root.add_child(zoom)
	var warning := PauseUI.show_save_failed(tree, "Could not write user://farm_1.save (error 12).",
			func() -> String: return "", func() -> void: pass)
	for i: int in 30:
		await tree.process_frame
	var problem: String = ""
	var pixels: float = PhoneZoom.pixels()
	for it: Control in [warning._title, warning._text, warning._note, warning._resume_button, warning._quit_button, warning._quit_unsaved_button]:
		var box: Rect2 = root.get_stretch_transform() * it.get_global_rect()
		var words: float = it.get_theme_font_size(&"font_size") * it.get_global_transform().get_scale().y * pixels
		if not it.is_visible_in_tree() or not Rect2(Vector2.ZERO, phone).grow(0.5).encloses(box):
			problem = "%s is cut off at %s." % [it.get(&"text"), box]
		elif it is Button and box.size.y < PhoneZoom.KEY - 0.1:
			problem = "%s is %.0f pixels high." % [it.get(&"text"), box.size.y]
		elif words < PhoneZoom.WORDS - 0.1:
			problem = "%s has words %.1f pixels high." % [it.get(&"text"), words]
		if problem != "":
			break
	warning.close()
	zoom.free()
	for other: Node in others:
		other.process_mode = Node.PROCESS_MODE_ALWAYS
	root.size = size
	root.content_scale_size = units
	await tree.process_frame
	return problem
