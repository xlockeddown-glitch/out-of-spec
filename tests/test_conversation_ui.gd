extends RefCounted

const StateHelper = preload("res://tests/test_planboard_kestrel_ui.gd")


func test_conversation_screen() -> String:
	var helper := StateHelper.new()
	return await helper._with_state(_check_screen)


func _check_screen() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var holder := Node.new()
	tree.root.add_child(holder)
	var problems: Array[String] = []
	var blocked: bool = RoverController.input_blocked
	GameState.npc_bonds.clear()
	GameState.npc_moods.clear()
	GameState.player_quest_state.clear()
	GameState._talked_on.clear()
	GameState.harvest_bin.assign([{"crop_id": "biscuit_reed", "in_spec": true}])
	var helper := StateHelper.new()
	GameClock.elapsed_days = helper._flare_time()
	if ConversationUI.open_for(holder, "unknown"):
		problems.append("Unknown character opened.")
	for id: String in NpcMoods.IDS:
		if not ConversationUI.open_for(holder, id):
			problems.append("Could not open " + id)
			continue
		var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		if screen == null:
			problems.append("Conversation missing.")
			continue
		if not RoverController.input_blocked or screen._choices.is_empty() or screen._choices.size() > 3 or screen._close_button == null:
			problems.append("Input lock or buttons missing for " + id)
		ConversationUI.open_for(holder, id)
		if tree.get_nodes_in_group(ConversationUI.GROUP).size() != 1:
			problems.append("Duplicate conversation.")
		if id == "bram":
			var offer: Dictionary = GameState.npc_mood_quest(id)
			if offer.is_empty() or NpcMoods.bond(GameState, id, GameState.local_player_id)["offer"].get("id") != offer.get("id"):
				problems.append("Offer missing or not recorded.")
			else:
				var decline: Button = helper._find_button(screen, "Not now")
				if decline == null:
					problems.append("Decline missing.")
				else:
					decline.pressed.emit()
					if not GameState.npc_mood_quest(id).is_empty():
						problems.append("Decline failed.")
			var key := InputEventKey.new()
			key.keycode = KEY_1
			key.pressed = true
			tree.root.push_input(key)
			if screen._reply == "":
				problems.append("Number key did not select a reply.")
			var gift: Button = null
			for choice: Button in screen._choices:
				if choice.text.contains("Give a "):
					gift = choice
			if gift == null:
				problems.append("Givable crop was missing.")
			else:
				gift.pressed.emit()
				if not GameState.harvest_bin.is_empty() or not NpcMoods.gifted_today(GameState, id, GameState.local_player_id):
					problems.append("Gift did not consume one crop.")
			var xp: int = GameState.skill_xp("relationships", GameState.local_player_id)
			ConversationUI.open_for(holder, id)
			if GameState.skill_xp("relationships", GameState.local_player_id) != xp:
				problems.append("Reopening paid talk XP twice.")
		if id == "lin":
			screen._choices[0].grab_focus()
			var tab := InputEventKey.new()
			tab.keycode = KEY_TAB
			tab.pressed = true
			tree.root.push_input(tab)
			if tree.root.gui_get_focus_owner() == screen._choices[0]:
				problems.append("Tab did not move focus.")
			screen._choices[0].grab_focus()
			var enter := InputEventKey.new()
			enter.keycode = KEY_ENTER
			enter.pressed = true
			tree.root.push_input(enter)
			if screen._reply == "":
				problems.append("Enter did not select the focused reply.")
		if id == "kestrel":
			var cancel := InputEventJoypadButton.new()
			cancel.button_index = JOY_BUTTON_B
			cancel.pressed = true
			tree.root.push_input(cancel)
		else:
			var cancel := InputEventKey.new()
			cancel.keycode = KEY_ESCAPE
			cancel.pressed = true
			tree.root.push_input(cancel)
		await tree.process_frame
		await tree.process_frame
		if tree.get_first_node_in_group(ConversationUI.GROUP) != null or RoverController.input_blocked != blocked:
			problems.append("Cancel did not close and restore input.")
	# A departed Kestrel closes the screen without a key press.
	ConversationUI.open_for(holder, "kestrel")
	GameClock.elapsed_days += 1.0
	await tree.process_frame
	await tree.process_frame
	if tree.get_first_node_in_group(ConversationUI.GROUP) != null:
		problems.append("Kestrel's departure did not close the screen.")
	# Open the next day, then accept by button signal.
	RoverController.input_blocked = true
	GameState.npc_moods["bram"] = {"mood": "cheerful", "strength": 40, "reason": "Test", "fired": {}}
	ConversationUI.open_for(holder, "bram")
	var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	if screen != null:
		var accept: Button = helper._find_button(screen, "Accept")
		if accept == null:
			problems.append("Accept missing.")
		else:
			accept.pressed.emit()
			if not GameState.player_quest_state.get(GameState.local_player_id, {}).has("bram_mood_request"):
				problems.append("Accept failed.")
		screen.free()
	if not RoverController.input_blocked:
		problems.append("Free did not restore the previous input block.")
	RoverController.input_blocked = blocked
	holder.free()
	return "\n".join(problems)


func test_guest_conversation_requests() -> String:
	var helper := StateHelper.new()
	return await helper._with_state(_check_guest)


func _check_guest() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var holder := Node.new()
	tree.root.add_child(holder)
	var remote_before: Callable = FarmCommands.remote
	var calls: Array[StringName] = []
	GameState._talked_on.clear()
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, _arguments: Array) -> String:
		calls.append(action)
		return ""
	ConversationUI.open_for(holder, "lin")
	var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	if screen != null and not screen._choices.is_empty():
		screen._choices[0].pressed.emit()
		screen.free()
	FarmCommands.remote = remote_before
	holder.free()
	return "" if &"talk_to_npc" in calls and &"npc_choose" in calls else "Guest requests missing: %s" % str(calls)


func test_talk_entry_buttons() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var phone := preload("res://ui/field_phone_hud.tscn").instantiate()
	var shop := KestrelUI.new()
	tree.root.add_child(phone)
	tree.root.add_child(shop)
	var bram := phone.find_child("TalkBram", true, false) as Button
	var lin := phone.find_child("TalkLin", true, false) as Button
	var found: bool = bram != null and lin != null and shop.find_child("TalkKestrel", true, false) != null
	if found:
		phone.show_bram("Test", 6, 0, false)
		found = bram.is_visible_in_tree() and lin.is_visible_in_tree()
		phone.hide_bram()
		found = found and not bram.is_visible_in_tree() and not lin.is_visible_in_tree()
	phone.free()
	shop.free()
	return "" if found else "Talk entry button missing."
