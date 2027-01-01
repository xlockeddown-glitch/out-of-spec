extends RefCounted
## CHANGE KEYS: the player's own keys and pad buttons. They last, they reset to exactly
## project.godot's map, every prompt follows, and nobody can lock themselves out.
## All tests share one InputMap, so each runs inside _safely(), which puts it back.

const Kind := KeyBindings.Kind
const FILE: String = "user://test_key_bindings.cfg"
const TitleScript: GDScript = preload("res://scripts/ui/title_menu.gd")
const DomeScene: PackedScene = preload("res://scenes/dome_interior.tscn")
const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs one test on its own settings file, and puts the InputMap, the file, the device and
## the rover's block back whatever it returned. A test that breaks off returns null: that fails.
func _safely(body: Callable) -> String:
	var path_before: String = GameSettings.path
	GameSettings.path = FILE
	DirAccess.remove_absolute(FILE)
	GameSettings.reset()
	KeyBindings.forget()
	var problem: Variant = await body.call()
	for node: Node in _tree().root.get_children():
		if node.has_meta(&"key_test"):
			_tree().root.remove_child(node)
			node.free()
	KeyBindings.layout = {}
	KeyBindings.forget()
	DirAccess.remove_absolute(FILE)
	GameSettings.path = path_before
	GameSettings.reset()
	RoverController.input_blocked = false
	Controls.last_device = Controls.Device.KEY
	Controls.pad_present_override = false
	var left: String = _off_default()
	if not problem is String:
		return "The test broke off."
	return problem if problem != "" else left


## What in the InputMap is not as project.godot has it, "" if nothing.
func _off_default() -> String:
	for action: StringName in KeyBindings.game_actions():
		var want: Array = KeyBindings.default_events(action)
		var have: Array[InputEvent] = InputMap.action_get_events(action)
		if have.size() != want.size():
			return "%s has %d inputs, project.godot gives it %d" % [action, have.size(), want.size()]
		for i: int in want.size():
			if var_to_str(have[i]) != var_to_str(want[i]):
				return "%s: %s is not %s" % [action, have[i].as_text(), (want[i] as InputEvent).as_text()]
	return ""


## A key as the system sends it: its place on the keyboard and what it types.
func _press(place: Key, typed: Key = KEY_NONE, down: bool = true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = place
	event.keycode = typed if typed != KEY_NONE else place
	event.pressed = down
	return event


func _pad(index: JoyButton, down: bool = true) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = down
	return event


## Gives the action the key, as the panel would, and says what came of it.
func _give(action: StringName, event: InputEvent, kind: Kind = Kind.KEY, swap: bool = true) -> String:
	var made: Dictionary = KeyBindings.plan(kind, action, KeyBindings.from_press(event))
	if made["result"] == "set" or (swap and made["result"] == "swap"):
		KeyBindings.apply_plan(made)
	return made["result"]


func _does(event: InputEvent, action: StringName) -> bool:
	return event.is_action(action)


func _add(node: Node) -> Node:
	node.set_meta(&"key_test", true)
	_tree().root.add_child(node)
	return node


# --- Change, keep, reset -----------------------------------------------------

func test_a_change_lasts_after_a_restart() -> String:
	return await _safely(func() -> String:
		if _give(&"rover_dig", _press(KEY_INSERT)) != "set" or _give(&"rover_fill", _pad(JOY_BUTTON_B), Kind.PAD) != "set":
			return "Insert and B are free, so they must just be taken."
		# A restart: the map is project.godot's, and the file is read again.
		KeyBindings.forget()
		if _does(_press(KEY_INSERT), &"rover_dig"):
			return "Setup: the map must be back to the defaults."
		GameSettings.reset()
		KeyBindings.load_saved()
		if not _does(_press(KEY_INSERT), &"rover_dig") or _does(_press(KEY_G), &"rover_dig"):
			return "Dig must be Insert after a restart, and G no more."
		if not _does(_pad(JOY_BUTTON_B), &"rover_fill") or _does(_pad(JOY_BUTTON_Y), &"rover_fill"):
			return "Fill must be B after a restart, and Y no more."
		if Controls.key_label(&"rover_dig") == "G" or Controls.pad_label(&"rover_fill") != "B":
			return "Shovel hints did not follow the new controls."
		if not _does(_pad(JOY_BUTTON_X), &"rover_dig") or not _does(_press(KEY_H), &"rover_fill"):
			return "A new key must leave the pad button alone, and the other way round."
		return "")


func test_the_title_screen_reads_the_players_keys() -> String:
	return await _safely(func() -> String:
		_give(&"survey", _press(KEY_INSERT))
		KeyBindings.forget()
		GameSettings.reset()
		var clock: Array = [GameClock.paused, GameClock.seconds_per_day, PickerUI.offer_next]
		var title := _add(TitleScript.new())
		title.free()
		GameClock.paused = clock[0]
		GameClock.seconds_per_day = clock[1]
		PickerUI.offer_next = clock[2]
		return "" if _does(_press(KEY_INSERT), &"survey") else "The game must load the player's keys where it starts.")


func test_only_what_differs_is_kept_and_other_settings_stay() -> String:
	return await _safely(func() -> String:
		GameSettings.set_reduced_effects(true)
		_give(&"rover_dig", _press(KEY_INSERT))
		var file := ConfigFile.new()
		file.load(FILE)
		if file.get_section_keys("keys") != PackedStringArray(["rover_dig"]) or file.has_section("pad_buttons"):
			return "Only the changed key belongs in the file."
		_give(&"rover_dig", _press(KEY_G))
		file = ConfigFile.new()
		file.load(FILE)
		if file.has_section("keys") or not file.get_value("accessibility", "reduced_effects", false):
			return "Back on its default there is nothing to keep, and the other settings stay."
		# And a setting changed later must not lose the keys.
		_give(&"rover_dig", _press(KEY_INSERT))
		GameSettings.set_reduced_effects(false)
		file = ConfigFile.new()
		file.load(FILE)
		return "" if file.has_section_key("keys", "rover_dig") else "Another setting's save must keep the keys.")


func test_reset_gives_exactly_the_default_map() -> String:
	return await _safely(func() -> String:
		_give(&"rover_forward", _press(KEY_INSERT))
		_give(&"open_controls", _press(KEY_HOME))
		_give(&"rover_dig", _press(KEY_H))
		_give(&"open_quests", _pad(JOY_BUTTON_B), Kind.PAD)
		_give(&"rover_dig", _pad(JOY_BUTTON_Y), Kind.PAD)
		if _off_default() == "":
			return "Setup: the map must have changed."
		KeyBindings.reset_all()
		if _off_default() != "":
			return _off_default()
		var file := ConfigFile.new()
		file.load(FILE)
		return "The file must hold no keys after RESET ALL." if file.has_section("keys") or file.has_section("pad_buttons") else "")


func test_reset_one_puts_only_that_one_back() -> String:
	return await _safely(func() -> String:
		_give(&"rover_dig", _press(KEY_INSERT))
		_give(&"survey", _press(KEY_HOME))
		_give(&"open_quests", _pad(JOY_BUTTON_B), Kind.PAD)
		KeyBindings.apply_plan(KeyBindings.plan_reset(Kind.KEY, &"rover_dig"))
		KeyBindings.apply_plan(KeyBindings.plan_reset(Kind.PAD, &"open_quests"))
		if not _does(_press(KEY_G), &"rover_dig") or not _does(_press(KEY_HOME), &"survey"):
			return "Only dig goes back."
		if Controls.pad_label(&"open_quests") != "":
			return "An added pad button must just go."
		# After a swap the default is the other one's: the reset asks for a swap back.
		_give(&"rover_dig", _press(KEY_H))
		var back: Dictionary = KeyBindings.plan_reset(Kind.KEY, &"rover_dig")
		if back["result"] != "swap" or back["others"] != [&"rover_fill"]:
			return "Resetting one half of a swap must offer to swap back, got %s." % [back]
		KeyBindings.apply_plan(back)
		return "" if not KeyBindings.is_changed(Kind.KEY, &"rover_fill") and not KeyBindings.is_changed(Kind.KEY, &"rover_dig") else "Both must be on their defaults.")


func test_driving_keeps_the_arrow_keys_and_the_guide_keeps_f1() -> String:
	return await _safely(func() -> String:
		_give(&"rover_forward", _press(KEY_INSERT))
		if not _does(_press(KEY_INSERT), &"rover_forward") or not _does(_press(KEY_UP), &"rover_forward") or _does(_press(KEY_W), &"rover_forward"):
			return "Forward must be Insert and still the up arrow."
		if Controls.key_label(&"rover_forward") != "Insert":
			return "The new key is the one the prompts name, not %s." % Controls.key_label(&"rover_forward")
		_give(&"open_controls", _press(KEY_END))
		if not _does(_press(KEY_HOME), &"phone_toggle") or not _does(_press(KEY_F1), &"open_controls") or not _does(_press(KEY_END), &"open_controls"):
			return "F1 must open the guide whatever is changed."
		return "")


# --- A broken file ----------------------------------------------------------

func test_a_broken_file_means_the_defaults() -> String:
	return await _safely(func() -> String:
		var bad: Array[String] = [
			"[keys\nrover_dig=???",
			"[keys]\nrover_dig=\"Ins\"\nrover_fill={}\nsurvey={\"place\": -3}\ncheck_block={\"place\": \"x\"}\nno_such={\"place\": 71}\nui_accept={\"place\": 71}\nui_cancel={\"place\": 71}\nopen_pause={\"place\": 71}",
			"[keys]\nrover_dig={\"typed\": 4194305}\nrover_fill={\"place\": 4194332}\nsurvey={\"place\": 91}",
			"[pad_buttons]\nrover_dig=\"Y\"\nrover_fill=-1\nsurvey=999\ninteract=6\nrover_till=9\nswap_scene=11\nrover_forward=1\nopen_actions=1",
			# Half a swap: dig and fill would both be H.
			"[keys]\nrover_dig={\"place\": 72}",
		]
		for text: String in bad:
			var file := FileAccess.open(FILE, FileAccess.WRITE)
			file.store_string(text)
			file.close()
			GameSettings.reset()
			KeyBindings.load_saved()
			if _off_default() != "":
				return "From %s: %s" % [text.c_escape(), _off_default()]
		return "")


## A new version of the game can give a new action the key the player has moved something to.
func test_a_saved_key_that_now_meets_another_action_gives_way_alone() -> String:
	return await _safely(func() -> String:
		var file := ConfigFile.new()
		file.set_value("keys", "rover_dig", {"place": KEY_O})
		file.set_value("keys", "survey", {"place": KEY_INSERT})
		file.save(FILE)
		GameSettings.reset()
		KeyBindings.load_saved()
		if not _does(_press(KEY_G), &"rover_dig") or _does(_press(KEY_O), &"rover_dig"):
			return "O opens the quests, so dig must be G again."
		return "" if _does(_press(KEY_INSERT), &"survey") else "The other change must stay.")


# --- A key that something else has ----------------------------------------------

func test_a_taken_key_is_named_and_can_be_swapped() -> String:
	return await _safely(func() -> String:
		var made: Dictionary = KeyBindings.plan(Kind.KEY, &"rover_dig", KeyBindings.from_press(_press(KEY_H)))
		if made["result"] != "swap" or made["others"] != [&"rover_fill"]:
			return "H is fill: it must offer the swap, got %s." % [made]
		if _off_default() != "":
			return "A plan must change nothing by itself: %s" % _off_default()
		KeyBindings.apply_plan(made)
		if not _does(_press(KEY_H), &"rover_dig") or not _does(_press(KEY_G), &"rover_fill") or _does(_press(KEY_H), &"rover_fill"):
			return "Dig must be H and fill G."
		return "")


## B is a stone on the farm and a marker in the caves: both make way together.
func test_two_that_share_a_key_swap_together() -> String:
	return await _safely(func() -> String:
		var made: Dictionary = KeyBindings.plan(Kind.KEY, &"open_quests", KeyBindings.from_press(_press(KEY_B)))
		if made["result"] != "swap" or (made["others"] as Array).size() != 2:
			return "Quests on B must swap with the stone and the marker, got %s." % [made]
		KeyBindings.apply_plan(made)
		if not _does(_press(KEY_O), &"place_stone") or not _does(_press(KEY_O), &"leave_marker"):
			return "Both must be on O."
		return "")


func test_a_swap_that_would_make_a_new_clash_is_refused() -> String:
	return await _safely(func() -> String:
		# L sells to Lin and works the lights. The skills on L would send K to both: fine.
		if KeyBindings.plan(Kind.KEY, &"open_skills", KeyBindings.from_press(_press(KEY_L)))["result"] != "swap":
			return "Skills on L must offer the swap."
		# Selling on K would leave the skills on L with the lights.
		var made: Dictionary = KeyBindings.plan(Kind.KEY, &"sell_lin", KeyBindings.from_press(_press(KEY_K)))
		if made["result"] != "no" or not "lights" in String(made["why"]).to_lower():
			return "Selling on K must be refused and name the lights, got %s." % [made]
		return "")


func test_the_second_key_of_driving_is_not_traded() -> String:
	return await _safely(func() -> String:
		var made: Dictionary = KeyBindings.plan(Kind.KEY, &"rover_dig", KeyBindings.from_press(_press(KEY_UP)))
		return "" if made["result"] == "no" and "Drive forward" in made["why"] else "The up arrow stays with driving, got %s." % [made])


func test_keys_that_can_not_be_used() -> String:
	return await _safely(func() -> String:
		for code: Key in [KEY_ESCAPE, KEY_F1, KEY_F8, KEY_F9, KEY_F10, KEY_F11, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_META, KEY_CAPSLOCK, KEY_UNKNOWN]:
			var made: Dictionary = KeyBindings.plan(Kind.KEY, &"rover_dig", KeyBindings.from_press(_press(code)))
			if made["result"] != "no" or made["why"] == "":
				return "%s must be refused with a reason, got %s." % [OS.get_keycode_string(code), made]
		for action: StringName in [&"ui_accept", &"ui_cancel", &"open_pause", &"playtest_note"]:
			if KeyBindings.can_change(Kind.KEY, action) or KeyBindings.can_change(Kind.PAD, action):
				return "%s must not be changed." % action
		# Each still goes back to its own default.
		_give(&"setpoint_down", _press(KEY_INSERT))
		if _give(&"setpoint_down", _press(KEY_BRACKETLEFT)) != "set":
			return "The set point must be able to go back to its own bracket."
		return "")


func test_number_keys_may_be_used_and_say_what_else_they_do() -> String:
	return await _safely(func() -> String:
		for code: Key in [KEY_4, KEY_5, KEY_9]:
			var note: String = "Keys 1 to 4 also pick numbered replies." if code == KEY_4 else ""
			var physical: InputEventKey = _press(code)
			physical.keycode = KEY_NONE
			if KeyBindings.note_for(_press(code)) != note or KeyBindings.note_for(physical) != note:
				return "The talk note disagrees with reply key %d." % code
		if KeyBindings.note_for(_press(KEY_3)) != KeyBindings.NUMBER_NOTE or KeyBindings.note_for(_press(KEY_G)) != "":
			return "Only the number keys get the number note."
		return "" if "Shift" in KeyBindings.note_for(_press(KEY_SHIFT)) and KeyBindings.note_for(_press(KEY_R)) == "" else "Shift must say what else it does, and R does nothing else: furniture turns with build_rotate.")


## Whatever the player does, the ways out stay: every key is offered to every action.
func test_nobody_can_lock_themselves_out() -> String:
	return await _safely(func() -> String:
		var menu_keys: Dictionary = {KEY_ESCAPE: &"ui_cancel", KEY_ENTER: &"ui_accept", KEY_SPACE: &"ui_accept", KEY_UP: &"ui_up", KEY_DOWN: &"ui_down",
			KEY_LEFT: &"ui_left", KEY_RIGHT: &"ui_right", KEY_F1: &"open_controls"}
		var menu_pads: Dictionary = {JOY_BUTTON_A: &"ui_accept", JOY_BUTTON_B: &"ui_cancel", JOY_BUTTON_START: &"open_pause"}
		var spots: Array[Key] = [KEY_ENTER, KEY_SPACE, KEY_UP, KEY_ESCAPE, KEY_F1, KEY_INSERT, KEY_E, KEY_TAB]
		var n: int = 0
		for action: StringName in KeyBindings.game_actions():
			_give(action, _press(spots[n % spots.size()]))
			_give(action, _pad(n % 15 as JoyButton), Kind.PAD)
			n += 1
			for code: Key in menu_keys:
				if not _does(_press(code), menu_keys[code]):
					return "After %s, %s no longer does %s." % [action, OS.get_keycode_string(code), menu_keys[code]]
			for index: JoyButton in menu_pads:
				if not _does(_pad(index), menu_pads[index]):
					return "After %s, pad button %d no longer does %s." % [action, index, menu_pads[index]]
			if not _does(_press(KEY_ESCAPE), &"open_pause"):
				return "Esc must open the menu."
			if not KeyBindings._clashes(Kind.KEY, KeyBindings._changes[Kind.KEY]).is_empty() or not KeyBindings._clashes(Kind.PAD, KeyBindings._changes[Kind.PAD]).is_empty():
				return "After %s two actions meet on one key." % action
			if KeyBindings.can_change(Kind.KEY, action) and Controls.key_label(action) == "":
				return "%s has no key any more." % action
		return "")


# --- The pad ------------------------------------------------------------------

func test_numbered_pad_offers_keep_their_own_number_after_loading() -> String:
	return await _safely(func() -> String:
		for group: Dictionary in ControlsGuideUI.GROUPS:
			for line: Dictionary in group.lines:
				if not line.has("actions"):
					continue
				for slot: int in [0, 1]:
					KeyBindings.forget()
					if ControlsGuideUI.pad_text(line) != "menu":
						return "An unbound group needs only the menu."
					var action: StringName = line.actions[slot]
					if _give(action, _pad(JOY_BUTTON_B), Kind.PAD) != "set":
						return "Could not give B to " + action
					KeyBindings.forget()
					GameSettings.reset()
					KeyBindings.load_saved()
					var expected := "B for %s, menu for the rest" % String(action).right(1)
					for choice: StringName in line.actions:
						if _does(_pad(JOY_BUTTON_B), choice) != (choice == action):
							return "B picked the wrong offer."
					if ControlsGuideUI.pad_text(line) != expected:
						return "Wrong button or menu for %s: %s" % [action, ControlsGuideUI.pad_text(line)]
		return "")


func test_the_pad_rules() -> String:
	return await _safely(func() -> String:
		var no: Array[Array] = [
			[&"rover_dig", JOY_BUTTON_START], [&"rover_dig", JOY_BUTTON_LEFT_SHOULDER], [&"interact", JOY_BUTTON_RIGHT_SHOULDER],
			[&"rover_dig", JOY_BUTTON_GUIDE], [&"swap_scene", JOY_BUTTON_DPAD_UP], [&"interact", JOY_BUTTON_DPAD_LEFT], [&"moon_tether", JOY_BUTTON_DPAD_LEFT],
			# The other half of the swap would break a rule: dig can't have LB, View can't go to the D-pad.
			[&"setpoint_down", JOY_BUTTON_X], [&"rover_lights", JOY_BUTTON_BACK],
			# Quests has no button of its own to give in return.
			[&"open_quests", JOY_BUTTON_X],
			[&"rover_forward", JOY_BUTTON_B], [&"phone_scroll_up", JOY_BUTTON_B], [&"open_actions", JOY_BUTTON_B]]
		for each: Array in no:
			var made: Dictionary = KeyBindings.plan(Kind.PAD, each[0], KeyBindings.from_press(_pad(each[1])))
			if made["result"] != "no" or made["why"] == "":
				return "%s on pad button %d must be refused with a reason, got %s." % [each[0], each[1], made]
		if _give(&"setpoint_down", _pad(JOY_BUTTON_RIGHT_SHOULDER), Kind.PAD) != "swap" or Controls.pad_label(&"setpoint_up") != "LB":
			return "The two shoulders may swap the set point."
		if _give(&"open_quests", _pad(JOY_BUTTON_B), Kind.PAD) != "set" or Controls.pad_label(&"open_quests") != "B":
			return "A free button may be added to a verb that had none."
		return "")


func test_the_shoulder_chord_still_opens_the_actions_menu() -> String:
	return await _safely(func() -> String:
		_give(&"setpoint_down", _pad(JOY_BUTTON_B), Kind.PAD)
		_give(&"open_actions", _press(KEY_INSERT))
		var menu := _add(ActionsMenuUI.new(ActionsMenuUI.farm_actions())) as ActionsMenuUI
		menu._input(_pad(JOY_BUTTON_LEFT_SHOULDER))
		menu._input(_pad(JOY_BUTTON_RIGHT_SHOULDER))
		if not menu.visible:
			return "LB and RB must open the actions menu."
		menu.close()
		menu._unhandled_input(_press(KEY_INSERT))
		return "" if menu.visible else "The new key must open the actions menu.")


# --- Sharing --------------------------------------------------------------------

func test_what_may_share_a_key() -> String:
	return await _safely(func() -> String:
		if not KeyBindings._clashes(Kind.KEY, {}).is_empty() or not KeyBindings._clashes(Kind.PAD, {}).is_empty():
			return "What project.godot shares is never a clash."
		if _give(&"moon_tether", _press(KEY_C)) != "set":
			return "The tether is only for the moons and the seed only for the farm: they may share."
		if not KeyBindings.may_share(Kind.PAD, &"moon_tether", &"rover_dig") or not KeyBindings.may_share(Kind.PAD, &"rover_fill", &"moon_tether"):
			return "Nobody digs on a moon: the tether may share with dig and fill."
		if KeyBindings.may_share(Kind.KEY, &"get_out_in", &"rover_lights"):
			return "Those two share a pad button by a rule of the pad: not a key."
		if KeyBindings.may_share(Kind.KEY, &"rover_dig", &"rover_fill"):
			return "Dig and fill are live together."
		for turns: StringName in [&"setpoint_down", &"setpoint_up"]:
			if KeyBindings.may_share(Kind.KEY, turns, &"leave_marker") or KeyBindings.may_share(Kind.KEY, turns, &"moon_tether"):
				return "%s turns the circus winch too: it is not only for the farm." % turns
		return "")


## An action listed as read in one place must not be read by a script of another.
func test_the_places_are_where_the_scripts_read_them() -> String:
	var farm: PackedStringArray = ["main_farm.gd", "key_bindings.gd", "actions_menu_ui.gd", "controls_guide_ui.gd", "field_phone_hud.gd"]
	var read_in: Dictionary = {}
	var reads := RegEx.create_from_string("is_action_(?:just_)?(?:pressed|released)\\(&\"(\\w+)\"")
	var dirs: Array[String] = ["res://scripts"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for sub: String in DirAccess.get_directories_at(dir):
			dirs.append(dir + "/" + sub)
		for file: String in DirAccess.get_files_at(dir):
			if file.ends_with(".gd"):
				for found: RegExMatch in reads.search_all(FileAccess.get_file_as_string(dir + "/" + file)):
					(read_in.get_or_add(StringName(found.get_string(1)), []) as Array).append(file)
	for action: StringName in KeyBindings.PLACES[0]:
		if not InputMap.has_action(action):
			return "%s is gone: take it off the list." % action
		for file: String in read_in.get(action, []):
			# The dome's house turns furniture with it, and is no cave and no moon either.
			if action == &"build_rotate" and file == "house_wing.gd":
				continue
			if not file in farm:
				return "%s is on the farm's list, but %s reads it too." % [action, file]
	for file: String in read_in[&"leave_marker"]:
		if file == "main_farm.gd":
			return "The marker is on the caves' list, but the farm reads it."
	for file: String in read_in[&"moon_tether"]:
		# Loveday's Ledge is on Phobos too.
		if not file.begins_with("phobos_") and file != "umbra_dark_ui.gd":
			return "The tether is on the moons' list, but %s reads it." % file
	return ""


# --- Other keyboards ------------------------------------------------------------

## On an AZERTY board the key in Q's place types A; the one after L types M.
func test_other_keyboards() -> String:
	return await _safely(func() -> String:
		KeyBindings.layout = {KEY_Q: KEY_A, KEY_A: KEY_Q, KEY_W: KEY_Z, KEY_Z: KEY_W, KEY_SEMICOLON: KEY_M, KEY_M: KEY_COMMA}
		var letter: InputEventKey = KeyBindings.from_press(_press(KEY_X, KEY_X))
		if letter.physical_keycode != KEY_X or letter.keycode != KEY_NONE:
			return "A letter is kept by its place."
		var moved: InputEventKey = KeyBindings.from_press(_press(KEY_SEMICOLON, KEY_M))
		if moved.keycode != KEY_M or KeyBindings.name_of_input(moved) != "M":
			return "The key after L types M there, and must say so, not %s." % KeyBindings.name_of_input(moved)
		# check_battery is the typed M: the same key, though the two are written down differently.
		var made: Dictionary = KeyBindings.plan(Kind.KEY, &"rover_dig", moved)
		if made["result"] != "swap" or not (made["others"] as Array).has(&"check_battery"):
			return "It must meet the battery check on M, got %s." % [made]
		# There project.godot itself has the driving key in W's place type Z. Loading must still end.
		KeyBindings.load_saved()
		KeyBindings.layout = {}
		return "")


# --- The prompts -----------------------------------------------------------------

func test_the_prompt_the_guide_and_the_menu_show_the_new_key() -> String:
	return await _safely(func() -> String:
		_give(&"interact", _press(KEY_INSERT))
		_give(&"interact", _pad(JOY_BUTTON_X), Kind.PAD)
		_give(&"open_actions", _press(KEY_HOME))
		_give(&"buy_2", _press(KEY_DELETE))
		_give(&"buy_2", _pad(JOY_BUTTON_B), Kind.PAD)
		if Controls.prompt(&"interact") != "Insert":
			return "The prompt says %s, not Insert." % Controls.prompt(&"interact")
		Controls.pad_present_override = true
		Controls.last_device = Controls.Device.PAD
		if Controls.prompt(&"interact") != "X":
			return "The pad prompt says %s, not X." % Controls.prompt(&"interact")
		Controls.last_device = Controls.Device.KEY
		var guide := _add(ControlsGuideUI.new()) as ControlsGuideUI
		guide.open()
		var text: String = ""
		for label: Node in guide.find_children("*", "Label", true, false):
			text += (label as Label).text + "\n"
		if not "\nInsert\nX\n" in text:
			return "The guide must list Insert and X for interact."
		if not text.contains("Home, or LB + RB"):
			return "The guide's line about the actions menu must name Home."
		if not "1 Delete 3" in text:
			return "A run with a changed key must list every key."
		if not text.contains("Bram's standards 1 to 9: press twice while offered"):
			return "The two presses need a visible offer."
		if not "B for 2" in text:
			return "The guide must show the button assigned to the second standard."
		if not "1 3 4 5 6 / wheel" in text or "1 to 6 / wheel" in text:
			return "The toolbar hint must skip 2 after the second standard changes."
		return "")


func test_first_days_uses_this_players_dig_till_and_menu_keys() -> String:
	return await _safely(func() -> String:
		_give(&"rover_dig", _press(KEY_INSERT))
		_give(&"rover_till", _press(KEY_DELETE))
		_give(&"open_actions", _press(KEY_HOME))
		var before: String = GameState.local_player_id
		var job: int = GameState.tractor_job
		var seen_path: String = QuickStart.path
		QuickStart.path = "user://test_key_bindings_first_days.cfg"
		var issue: String = ""
		GameState.tractor_job = GameState.TRACTOR_JOB_WALK
		for who: String in [GameState.HOST_PLAYER_ID, "player_2", GameState.HOST_PLAYER_ID]:
			GameState.local_player_id = who
			var sheet := _add(QuickStart.new()) as QuickStart
			var first: String = "Fit the drive coupling first. " if who == GameState.HOST_PLAYER_ID and GameState.tractor_locked() else ""
			if sheet._lines[2].text != first + "Dig [Insert] with a shovel or digger. Sit in the tractor to till, plant and harvest [Delete]." or not sheet._lines[6].text.begins_with("Not sure what to do next? Open the menu with Home"):
				issue = "Wrong guide for %s: %s" % [who, sheet._lines[2].text]
			sheet.free()
			if who == "player_2":
				GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameState.local_player_id = before
		GameState.tractor_job = job
		DirAccess.remove_absolute(QuickStart.path)
		QuickStart.path = seen_path
		return issue)


func test_screens_that_wrote_a_key_down_are_told() -> String:
	return await _safely(func() -> String:
		var hud := _add(HudScene.instantiate()) as FieldPhoneHUD
		var skills := _add(SkillsUI.new()) as SkillsUI
		await _tree().process_frame
		var guide := _add(ControlsGuideUI.new()) as ControlsGuideUI
		guide.open()
		var panel: KeyBindingsUI = KeyBindingsUI.open_from(guide)
		_give(&"rover_zero_steering", _press(KEY_INSERT))
		_give(&"open_skills", _press(KEY_HOME))
		panel.close()
		if not "[Insert]" in hud._zero_button.text:
			return "The phone's button still says %s." % hud._zero_button.text
		if skills._close_button.text != "CLOSE  (Home or Esc)":
			return "The skills view still says %s." % skills._close_button.text
		if not guide.visible or not RoverController.input_blocked:
			return "The guide must come back, and still hold the rover."
		guide.close()
		return "" if not RoverController.input_blocked else "Closing the guide must free the rover.")


func test_the_dome_line_follows_a_change_made_in_the_dome() -> String:
	return await _safely(func() -> String:
		var dome := _add(DomeScene.instantiate())
		await _tree().process_frame
		await _tree().process_frame
		var guides: Array[Node] = dome.find_children("*", "Control", true, false).filter(func(node: Node) -> bool: return node is ControlsGuideUI)
		var panel: KeyBindingsUI = KeyBindingsUI.open_from(guides[0] as ControlsGuideUI)
		_give(&"open_skills", _press(KEY_HOME))
		panel.close()
		await _tree().process_frame
		await _tree().process_frame
		return "" if "Home" in dome._default_text else "The dome's line still says %s." % dome._default_text)


## The key that is down when it is given away must not leave its old action held.
func test_no_action_stays_held_after_its_key_moves() -> String:
	return await _safely(func() -> String:
		Input.parse_input_event(_press(KEY_SHIFT))
		Input.flush_buffered_events()
		if not Input.is_action_pressed(&"walk_run"):
			return "Setup: Shift must hold run."
		_give(&"rover_dig", _press(KEY_SHIFT))
		Input.parse_input_event(_press(KEY_SHIFT, KEY_SHIFT, false))
		Input.flush_buffered_events()
		if Input.is_action_pressed(&"walk_run") or Input.is_action_pressed(&"rover_dig"):
			return "Nothing may stay held once Shift is up."
		return "")


# --- The panel -----------------------------------------------------------------

## A window of its own, with the guide open in it.
func _window() -> SubViewport:
	var window := SubViewport.new()
	window.size = Vector2i(1920, 1080)
	_add(window)
	return window


func _tap(window: SubViewport, event: InputEvent) -> void:
	window.push_input(event)
	await _tree().process_frame
	var up: InputEvent = event.duplicate()
	up.set(&"pressed", false)
	window.push_input(up)
	await _tree().process_frame


func _panel_in(window: SubViewport) -> KeyBindingsUI:
	for node: Node in window.get_children():
		if node is KeyBindingsUI and not node.is_queued_for_deletion():
			return node as KeyBindingsUI
	return null


## Steps the focus with `way` until it is on `target`.
func _walk_to(window: SubViewport, target: Control, way: InputEvent) -> bool:
	for i: int in 120:
		if window.gui_get_focus_owner() == target:
			return true
		await _tap(window, way)
	return window.gui_get_focus_owner() == target


func _cell(panel: KeyBindingsUI, kind: Kind, action: StringName) -> Dictionary:
	for cell: Dictionary in panel._cells:
		if cell["kind"] == kind and cell["action"] == action:
			return cell
	return {}


## The whole way with one device: from the guide into the panel, change dig, meet a taken
## one and swap, meet another and leave it, reset one, reset all, and back out.
func _whole_way(kind: Kind, to: Dictionary) -> String:
	var window: SubViewport = _window()
	var guide := ControlsGuideUI.new()
	window.add_child(guide)
	guide.open()
	await _tree().process_frame
	await _tap(window, to["left"])
	await _tap(window, to["accept"])
	var panel: KeyBindingsUI = _panel_in(window)
	if panel == null or guide.visible:
		return "Left and accept in the guide must open CHANGE KEYS in its place."
	await _tree().process_frame
	var dig: Dictionary = _cell(panel, kind, &"rover_dig")
	if kind == Kind.PAD:
		# The panel starts in the key column. The first row with a pad button to change is
		# further down, so go down to it and then across.
		if not await _walk_to(window, _cell(panel, Kind.KEY, &"rover_dig")["button"], to["down"]):
			return "Down must reach dig's row."
		await _tap(window, to["right"])
	if not await _walk_to(window, dig["button"], to["down"]):
		return "Moving must reach dig, the focus is on %s." % window.gui_get_focus_owner()
	if not panel._scroll.get_global_rect().encloses((dig["button"] as Control).get_global_rect()):
		return "The row in focus must be on the screen."
	# Cancel first.
	await _tap(window, to["accept"])
	if panel._listening.is_empty():
		return "Accept must start listening."
	await _tap(window, to["stop"])
	if not panel._listening.is_empty() or not is_instance_valid(panel) or not panel.visible or KeyBindings.any_changed():
		return "Stopping must change nothing and stay in the panel."
	# One that can't be used keeps listening and says why.
	await _tap(window, to["accept"])
	await _tap(window, to["never"])
	if panel._listening.is_empty() or panel._status.text == "" or KeyBindings.any_changed():
		return "A key that can't be used must be refused, with the words, and it listens on."
	await _tap(window, to["free"])
	if (dig["button"] as Button).text != to["free_name"] or window.gui_get_focus_owner() != dig["button"]:
		return "Dig must read %s and keep the focus, it reads %s." % [to["free_name"], (dig["button"] as Button).text]
	# A taken one: leave it, then swap it.
	await _tap(window, to["accept"])
	await _tap(window, to["fill"])
	if panel._asking.is_empty() or not "Fill with a shovel or tractor digger" in panel._status.text or window.gui_get_focus_owner() != panel._swap_button:
		return "Fill's own must be named and SWAP offered, it says %s." % panel._status.text
	await _tap(window, to["cancel"])
	if not panel._asking.is_empty() or not panel.visible or (dig["button"] as Button).text != to["free_name"]:
		return "Cancel must leave it as it was and stay in the panel."
	await _tap(window, to["accept"])
	await _tap(window, to["fill"])
	await _tap(window, to["accept"])
	if (dig["button"] as Button).text != to["fill_name"] or (_cell(panel, kind, &"rover_fill")["button"] as Button).text != to["free_name"]:
		return "The two must have swapped."
	# RESET stands right of the button. Fill moved into the way, so nothing asks here: dig's own is free.
	await _tap(window, to["right"])
	if window.gui_get_focus_owner() != dig["reset"]:
		return "Right must reach dig's RESET."
	await _tap(window, to["accept"])
	if KeyBindings.is_changed(kind, &"rover_dig") or window.gui_get_focus_owner() != dig["button"]:
		return "RESET must put dig back and give the focus to its button."
	# All of them, in two presses.
	if not await _walk_to(window, panel._close_button, to["down"]) and window.gui_get_focus_owner() != panel._reset_all:
		return "Down must reach the bottom row, the focus is on %s." % window.gui_get_focus_owner()
	if window.gui_get_focus_owner() != panel._reset_all:
		await _tap(window, to["left"])
	if window.gui_get_focus_owner() != panel._reset_all:
		return "Left of BACK must be RESET ALL."
	await _tap(window, to["accept"])
	if not KeyBindings.any_changed():
		return "One press of RESET ALL must only ask."
	await _tap(window, to["accept"])
	if KeyBindings.any_changed():
		return "The second press must reset."
	await _tap(window, to["cancel"])
	if _panel_in(window) != null or not guide.visible:
		return "Cancel must close the panel and bring the guide back."
	await _tap(window, to["cancel"])
	return "" if not guide.visible and not RoverController.input_blocked else "And once more must close the guide and free the rover."


func test_the_whole_panel_works_with_a_keyboard_alone() -> String:
	return await _safely(func() -> String:
		return await _whole_way(Kind.KEY, {"left": _press(KEY_LEFT), "right": _press(KEY_RIGHT), "down": _press(KEY_DOWN), "accept": _press(KEY_ENTER),
			"stop": _press(KEY_ESCAPE), "cancel": _press(KEY_ESCAPE), "never": _press(KEY_F11), "free": _press(KEY_INSERT), "free_name": "Insert",
			"fill": _press(KEY_H), "fill_name": "H"}))


func test_the_whole_panel_works_with_a_pad_alone() -> String:
	return await _safely(func() -> String:
		return await _whole_way(Kind.PAD, {"left": _pad(JOY_BUTTON_DPAD_LEFT), "right": _pad(JOY_BUTTON_DPAD_RIGHT), "down": _pad(JOY_BUTTON_DPAD_DOWN), "accept": _pad(JOY_BUTTON_A),
			"stop": _pad(JOY_BUTTON_START), "cancel": _pad(JOY_BUTTON_B), "never": _pad(JOY_BUTTON_LEFT_SHOULDER), "free": _pad(JOY_BUTTON_B), "free_name": "B",
			"fill": _pad(JOY_BUTTON_Y), "fill_name": "Y"}))


## Listening takes the key: nothing else in the window hears it.
class Ear extends Node:
	var heard: Array[String] = []

	func _input(event: InputEvent) -> void:
		heard.append(event.as_text())

	func _unhandled_input(event: InputEvent) -> void:
		heard.append(event.as_text())


## Rows that can't change may name a key that can ("F2 menu" for ending the day).
func test_a_row_that_names_the_menu_key_follows_it() -> String:
	return await _safely(func() -> String:
		var window: SubViewport = _window()
		var guide := ControlsGuideUI.new()
		window.add_child(guide)
		guide.open()
		var panel: KeyBindingsUI = KeyBindingsUI.open_from(guide)
		var cell: Dictionary = _cell(panel, Kind.KEY, &"end_day")
		if cell.is_empty() or (cell["button"] as Button).text != "%s menu" % Controls.key_label(&"open_actions"):
			return "Setup: ending the day must be shown on the actions menu's key."
		panel._listen(_cell(panel, Kind.KEY, &"open_actions"))
		window.push_input(_press(KEY_INSERT))
		if not _does(_press(KEY_INSERT), &"open_actions"):
			return "Setup: the menu must now open with Insert."
		var shown: String = (cell["button"] as Button).text
		return "" if shown == "%s menu" % Controls.key_label(&"open_actions") else "The row still says \"%s\"." % shown)


func test_a_key_being_listened_for_does_nothing_else() -> String:
	return await _safely(func() -> String:
		var window: SubViewport = _window()
		var ear := Ear.new()
		window.add_child(ear)
		var guide := ControlsGuideUI.new()
		window.add_child(guide)
		guide.open()
		var panel: KeyBindingsUI = KeyBindingsUI.open_from(guide)
		panel._listen(_cell(panel, Kind.KEY, &"rover_dig"))
		window.push_input(_pad(JOY_BUTTON_X))
		window.push_input(_press(KEY_F1))
		window.push_input(_press(KEY_K))
		return "" if ear.heard.is_empty() else "These got past it: %s" % ", ".join(ear.heard))


func test_the_panel_lists_every_action_and_fits() -> String:
	return await _safely(func() -> String:
		var window: SubViewport = _window()
		var guide := ControlsGuideUI.new()
		window.add_child(guide)
		guide.open()
		var panel: KeyBindingsUI = KeyBindingsUI.open_from(guide)
		await _tree().process_frame
		await _tree().process_frame
		for action: StringName in KeyBindings.game_actions():
			if _cell(panel, Kind.KEY, action).is_empty() or _cell(panel, Kind.PAD, action).is_empty():
				return "%s has no row." % action
		var shell: Control = panel.get_child(0).get_child(0)
		if not Rect2(Vector2.ZERO, Vector2(window.size)).encloses(shell.get_global_rect()):
			return "The panel must fit the screen, it is %s." % shell.get_global_rect()
		var font_room: float = 0.0
		for cell: Dictionary in panel._cells:
			var button: Button = cell["button"]
			font_room = button.size.x - button.get_theme_stylebox(&"normal").get_minimum_size().x
			if button.get_theme_font(&"font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, KeyBindingsUI.FONT).x > font_room:
				return "\"%s\" does not fit its button." % button.text
		for label: Node in panel._scroll.find_children("*", "Label", true, false):
			var words := label as Label
			if words.clip_text and words.get_theme_font(&"font").get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, KeyBindingsUI.FONT).x > words.size.x:
				return "\"%s\" is cut off." % words.text
		return "")
