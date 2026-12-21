extends RefCounted

const StateHelper = preload("res://tests/test_planboard_kestrel_ui.gd")


## Holds a guest's request open until the test releases it.
class Host extends RefCounted:
	signal answered

	func send(_action: StringName, _arguments: Array) -> String:
		await answered
		return ""


## Passed on by every event that reaches the world's side of the screen.
class Probe extends Node:
	var got: Array[InputEvent] = []

	func _unhandled_input(event: InputEvent) -> void:
		got.append(event)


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
	var saved_areas := CoopWalkers.in_area
	var saved_out: Dictionary = CoopWalkers.out.duplicate(true)
	CoopWalkers.in_area = {}
	if ConversationUI.open_for(holder, "tibby") or GameState.talk_to_npc("tibby") != MaybeCase.WALK_IN:
		problems.append("Talked to Tibby outside the shed.")
	for id: String in NpcMoods.IDS:
		if id == "tibby":
			CoopWalkers.in_area[GameState.local_player_id] = {"area": MaybeCase.AREA, "pose": [0.0, 0.0, 0.0, 0.0, 0.0]}
		if id == "roz":  # Roz is out at her claim (slice 381).
			CoopWalkers.in_area.erase(GameState.local_player_id)
			CoopWalkers.stand(GameState.local_player_id, Vector3(ClaimCase.ROZ_AT.x, 0.0, ClaimCase.ROZ_AT.y))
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
		if id == "tibby":
			screen._choices[0].pressed.emit()
			if screen._reply == "" or not GameState.npc_mood_quest(id).is_empty() or not GameState.talked_today(id):
				problems.append("Expected a reply and no quest offer in The Maybe.")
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
	CoopWalkers.in_area = saved_areas
	CoopWalkers.out = saved_out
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


func test_guest_screen_gone_before_the_answer() -> String:
	var helper := StateHelper.new()
	return await helper._with_state(_check_gone)


func _check_gone() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var helper := StateHelper.new()
	var holder := Node.new()
	tree.root.add_child(holder)
	var host := Host.new()
	var remote_before: Callable = FarmCommands.remote
	var blocked: bool = RoverController.input_blocked
	var problems: Array[String] = []
	GameClock.elapsed_days = helper._flare_time()
	FarmCommands.guest = true
	FarmCommands.remote = host.send
	for ask: String in ["talk", "choice", "quest"]:
		for how: String in ["close", "free"]:
			var what: String = "%s, %s" % [ask, how]
			RoverController.input_blocked = false
			GameState.npc_bonds.clear()
			GameState.player_quest_state.clear()
			GameState._talked_on.clear()
			GameState.npc_moods["bram"] = {"mood": "cheerful", "strength": 40, "reason": "Test", "fired": {}}
			GameState.npc_bonds[GameState.local_player_id] = {"bram": NpcMoods.bond(GameState, "bram", GameState.local_player_id).merged({"friendship": 2}, true)}
			if ask != "talk":
				GameState._talked_on[GameState.local_player_id] = {"bram": GameClock.get_day_index()}
			ConversationUI.open_for(holder, "bram")
			var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			# Answer the offer's "seen" record, so only the request under test is out.
			if ask != "talk":
				host.answered.emit()
			var action: StringName = &"talk_to_npc"
			if ask == "choice":
				action = &"npc_choose"
				screen._choices.back().pressed.emit()
			elif ask == "quest":
				action = &"accept_mood_quest"
				var accept: Button = helper._find_button(screen, "Accept")
				if accept == null:
					problems.append("Accept missing: " + what)
				else:
					accept.pressed.emit()
			for _frame: int in 3:
				await tree.process_frame
			var side: bool = action in FarmCommands.SIDE_ACTIONS
			if not (FarmCommands._waiting_side.has(action) if side else FarmCommands._waiting):
				problems.append("The request was not left waiting: " + what)
			if how == "close":
				screen.close()
				await tree.process_frame
				await tree.process_frame
			else:
				screen.free()
			if is_instance_valid(screen) or RoverController.input_blocked:
				problems.append("Input still blocked or screen still there: " + what)
			host.answered.emit()
			await tree.process_frame
			if FarmCommands._waiting or not FarmCommands._waiting_side.is_empty():
				problems.append("The request never finished: " + what)
	FarmCommands.remote = remote_before
	RoverController.input_blocked = blocked
	holder.free()
	return "\n".join(problems)


func test_input_stays_on_the_open_screen() -> String:
	var helper := StateHelper.new()
	return await helper._with_state(_check_input)


func _check_input() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var holder := Node.new()
	var probe := Probe.new()
	tree.root.add_child(holder)
	tree.root.add_child(probe)
	var events: Array[InputEvent] = []
	for action: StringName in [&"sell_lin", &"open_pause", &"phone_scroll_up", &"phone_scroll_down", &"ui_cancel"]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = true
		events.append(event)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(2, 2)
	click.pressed = true
	var problems: Array[String] = []
	ConversationUI.open_for(holder, "lin")
	var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	# ui_cancel closes the screen, so it goes last.
	for event: InputEvent in [click] + events:
		tree.root.push_input(event, true)
	if not probe.got.is_empty():
		problems.append("Input passed the open screen: %s" % str(probe.got))
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(screen):
		problems.append("ui_cancel did not close the screen.")
		screen.free()
	probe.got.clear()
	for event: InputEvent in events:
		tree.root.push_input(event)
	if probe.got.size() != events.size():
		problems.append("Input did not return after closing: %s" % str(probe.got))
	probe.free()
	holder.free()
	return "\n".join(problems)


func test_talk_entry_buttons() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var phone := preload("res://ui/field_phone_hud.tscn").instantiate()
	var shop := KestrelUI.new()
	tree.root.add_child(phone)
	tree.root.add_child(shop)
	var bram := phone.find_child("TalkBram", true, false) as Button
	var lin := phone.find_child("TalkLin", true, false) as Button
	var remote_tibby: bool = phone.find_child("TalkTibby", true, false) != null or shop.find_child("TalkTibby", true, false) != null
	var remote_roz: bool = phone.find_child("TalkRoz", true, false) != null or shop.find_child("TalkRoz", true, false) != null
	var found: bool = bram != null and lin != null and shop.find_child("TalkKestrel", true, false) != null
	if found:
		phone.show_bram("Test", 6, 0, false)
		found = bram.is_visible_in_tree() and lin.is_visible_in_tree()
		phone.hide_bram()
		found = found and not bram.is_visible_in_tree() and not lin.is_visible_in_tree()
	phone.free()
	shop.free()
	if remote_tibby:
		return "Tibby should only be available in The Maybe."
	if remote_roz:
		return "Roz should only be available at her claim."
	return "" if found else "Talk entry button missing."
