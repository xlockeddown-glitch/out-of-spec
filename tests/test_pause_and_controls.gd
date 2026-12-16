extends RefCounted
## Slice 338: quitting takes two presses, no two farm actions share a pad button
## or a key by accident, the farm's own E and L lines, F2 for the actions menu,
## and the controls guide showing whole rows.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")

## Pad buttons two actions may share, each with why it is safe.
const PAD_SHARED_OK: Dictionary[String, String] = {
	"get_out_in+rover_lights": "D-pad up: the farm reads get_out_in first and switches its headlights itself; the tunnels read rover_lights and have no get_out_in.",
	"cycle_seed+moon_tether": "D-pad left: moon_tether is read only on Phobos, cycle_seed only on the farm.",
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


# --- Quit takes two presses -------------------------------------------------

func _pause_with(calls: Array[String]) -> PauseUI:
	var pause := PauseUI.new()
	pause.saver = func() -> String:
		calls.append("save")
		return ""
	pause.quitter = func() -> void: calls.append("quit")
	_tree().root.add_child(pause)
	return pause


func _end_pause(pause: PauseUI, guest: bool, farm_open: bool, blocked: bool) -> void:
	pause.close()
	pause.free()
	CoopSession.players = []
	FarmCommands.guest = guest
	SaveGame.farm_open = farm_open
	RoverController.input_blocked = blocked
	_tree().paused = false


func test_quit_needs_two_presses_alone_with_guests_and_as_a_guest() -> String:
	var guest: bool = FarmCommands.guest
	var farm_open: bool = SaveGame.farm_open
	var blocked: bool = RoverController.input_blocked
	var problem: String = ""
	# [players, guest, first-press note, what the second press does]
	var cases: Array = [
		[["player_1"], false, "Press again to save and quit.", ["save", "quit"]],
		[["player_1", "player_2"], false, "Guests will be dropped. Press again to save and quit.", ["save", "quit"]],
		[["player_1", "player_2"], true, "Press again to leave. The farm runs on at the host's.", ["quit"]],
	]
	for case: Array in cases:
		var calls: Array[String] = []
		var pause := _pause_with(calls)
		SaveGame.farm_open = true
		CoopSession.players.assign(case[0])
		FarmCommands.guest = case[1]
		pause.open()
		pause._quit_button.pressed.emit()
		if problem == "" and (not calls.is_empty() or pause._note.text != case[2]):
			problem = "The first press must only say '%s', got '%s' and calls %s." % [case[2], pause._note.text, calls]
		pause._quit_button.pressed.emit()
		if problem == "" and str(calls) != str(case[3]):
			problem = "The second press must do %s, did %s." % [case[3], calls]
		_end_pause(pause, guest, farm_open, blocked)
	return problem


func test_closing_or_moving_focus_disarms_quit() -> String:
	var guest: bool = FarmCommands.guest
	var farm_open: bool = SaveGame.farm_open
	var blocked: bool = RoverController.input_blocked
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
	_end_pause(pause, guest, farm_open, blocked)
	return problem


func test_a_failed_save_stays_armed_and_retries() -> String:
	var guest: bool = FarmCommands.guest
	var farm_open: bool = SaveGame.farm_open
	var blocked: bool = RoverController.input_blocked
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
	_end_pause(pause, guest, farm_open, blocked)
	return problem


func test_up_from_resume_reaches_reduced_effects() -> String:
	var blocked: bool = RoverController.input_blocked
	var pause := PauseUI.new()
	_tree().root.add_child(pause)
	pause.open()
	# Focus moves by where the buttons are: let the panel lay itself out first.
	await _tree().process_frame
	await _tree().process_frame
	_tree().root.push_input(_press(KEY_UP))
	var owner: Control = _tree().root.gui_get_focus_owner()
	var problem: String = "" if owner == pause._reduced_effects_button else "Up from RESUME must reach Reduced effects, reached %s." % owner
	pause.close()
	pause.free()
	RoverController.input_blocked = blocked
	_tree().paused = false
	_reset_controls()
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
	var job: int = GameState.tractor_job
	var local: String = GameState.local_player_id
	var settle: bool = Controls.settle_text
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
	GameState.tractor_job = job
	GameState.local_player_id = local
	Controls.settle_text = settle
	_reset_controls()
	return problem


# --- The farm: U, F6, F or D-pad up, E and L ----------------------------------

## The farm scene, with this screen the host in its own rover, parked well away
## from the pads. Returns [farm, held snapshot, saved local id, saved guest].
func _farm() -> Array:
	var held: Dictionary = SaveGame.snapshot()
	var saved: Array = [GameState.local_player_id, FarmCommands.guest, RoverController.input_blocked]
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
	CoopWalkers.forget()
	_tree().root.remove_child(farm)
	farm.free()
	GameState.local_player_id = made[2][0]
	FarmCommands.guest = made[2][1]
	RoverController.input_blocked = made[2][2]
	SaveGame.restore(made[1])
	_tree().paused = false
	_reset_controls()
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
	var problem: String = ""
	var panel := Control.new()
	panel.add_to_group(QuestsUI.MODAL_GROUP)
	_tree().root.add_child(panel)
	_tree().root.push_input(_pad(JOY_BUTTON_DPAD_UP))
	_tree().root.push_input(_press(KEY_F))
	if CoopWalkers.on_foot():
		problem = "With a panel open, D-pad up and F must not get out of the rover."
	panel.free()
	_tree().root.gui_release_focus()
	_tree().root.push_input(_pad(JOY_BUTTON_DPAD_UP))
	if problem == "" and not CoopWalkers.on_foot():
		problem = "With no panel open, D-pad up must get out of the stopped rover."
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
	# A real target wins: in Bram's bay, E trades.
	(farm.get(&"_bram_bay") as ParkingPad).rover_inside = true
	farm.get(&"_hints_said").clear()
	_forget_last_log(farm)
	_tree().root.push_input(_press(KEY_E))
	if problem == "" and _said(farm, line) != 3:
		problem = "In Bram's bay, E must trade, not say there is nothing to use."
	(farm.get(&"_bram_bay") as ParkingPad).rover_inside = false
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
	if problem == "" and (_said(farm, line) != 1 or _said(farm, "LIN: Nothing in your bin. Bring me crops, and keep that spider away from my stall.") != 1):
		problem = "L in Bram's bay must still sell to Lin."
	(farm.get(&"_bram_bay") as ParkingPad).rover_inside = false
	# On foot: the headlights line, not the on-foot refusal.
	var rover: RoverController = farm.get(&"_rover")
	var at: Vector3 = rover.global_position + Vector3(3.0, 0.0, 0.0)
	CoopWalkers.out["player_1"] = [at.x, at.y, at.z, 0.0, 0.0]
	farm.get(&"_hints_said").clear()
	_forget_last_log(farm)
	_tree().root.push_input(_press(KEY_L))
	if problem == "" and _said(farm, line) != 2:
		problem = "L on foot on the farm must say the headlights are automatic."
	return _end_farm(made, problem)


# --- F2 and the actions menu ---------------------------------------------------

func test_f2_opens_and_closes_the_actions_menu_but_not_over_a_panel() -> String:
	var blocked: bool = RoverController.input_blocked
	var viewport := SubViewport.new()
	_tree().root.add_child(viewport)
	var menu := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
	viewport.add_child(menu)
	var problem: String = ""
	viewport.push_input(_press(KEY_F2))
	if not menu.visible or not viewport.is_input_handled():
		problem = "F2 must open the actions menu."
	viewport.push_input(_press(KEY_F2))
	if problem == "" and menu.visible:
		problem = "F2 again must close it."
	var other := Control.new()
	other.add_to_group(QuestsUI.MODAL_GROUP)
	viewport.add_child(other)
	viewport.push_input(_press(KEY_F2))
	if problem == "" and menu.visible:
		problem = "F2 must not open the menu over another panel."
	viewport.free()
	RoverController.input_blocked = blocked
	_reset_controls()
	return problem


func test_the_menu_names_the_keys_of_the_device_in_use() -> String:
	var blocked: bool = RoverController.input_blocked
	var settle: bool = Controls.settle_text
	Controls.settle_text = false
	var menu := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
	_tree().root.add_child(menu)
	var problem: String = ""
	_reset_controls()
	menu.open()
	if menu._hint.text != "Space picks, Esc closes." or menu._close_button.text != "CLOSE  (Esc)":
		problem = "On a keyboard it must name Space and Esc: '%s', '%s'." % [menu._hint.text, menu._close_button.text]
	menu.close()
	Controls.pad_present_override = true
	Controls.last_device = Controls.Device.PAD
	menu.open()
	if problem == "" and (menu._hint.text != "A picks, B closes." or menu._close_button.text != "CLOSE  (B)"):
		problem = "On a pad it must name A and B: '%s', '%s'." % [menu._hint.text, menu._close_button.text]
	menu.close()
	menu.free()
	Controls.settle_text = settle
	RoverController.input_blocked = blocked
	_reset_controls()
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
	var blocked: bool = RoverController.input_blocked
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
		# At rest it snaps to a row, on in the way it was going, so a tap never sticks.
		for way: int in [1, -1, 0]:
			guide._scroll.scroll_vertical = row_h * 3 + 8
			guide._scroll_way = way
			guide._process(0.016)
			var want: int = row_h * (4 if way > 0 else 3)
			if problem == "" and guide._scroll.scroll_vertical != want:
				problem = "%s: at rest after going %d it must snap to %d, is %d." % [size, way, want, guide._scroll.scroll_vertical]
		guide._scroll.scroll_vertical = end - 4
		guide._scroll_way = 1
		guide._process(0.016)
		if problem == "" and guide._scroll.scroll_vertical != end:
			problem = "%s: a push down near the end must reach the end, is %d." % [size, guide._scroll.scroll_vertical]
		guide.close()
		viewport.free()
	RoverController.input_blocked = blocked
	return problem
