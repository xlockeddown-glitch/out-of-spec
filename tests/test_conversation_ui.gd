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
	var saved_elevator: Dictionary = GameState.elevator_state
	CoopWalkers.in_area = {}
	if ConversationUI.open_for(holder, "tibby") or GameState.talk_to_npc("tibby") != MaybeCase.WALK_IN:
		problems.append("Talked to Tibby outside the shed.")
	for id: String in NpcMoods.IDS:
		if id == "tibby":
			CoopWalkers.in_area[GameState.local_player_id] = {"area": MaybeCase.AREA, "pose": [0.0, 0.0, 0.0, 0.0, 0.0]}
		if id == "roz":  # Roz is out at her claim (slice 381).
			CoopWalkers.in_area.erase(GameState.local_player_id)
			CoopWalkers.stand(GameState.local_player_id, Vector3(ClaimCase.ROZ_AT.x, 0.0, ClaimCase.ROZ_AT.y))
		if id == "rill":  # Rick is by the pump house (slice 391).
			CoopWalkers.stand(GameState.local_player_id, Vector3(DownstreamCase.RILL_AT.x, 0.0, DownstreamCase.RILL_AT.y))
		if id == PuckerCase.NPC:  # Odile is by her chair at Pucker Lake (slice 481).
			CoopWalkers.stand(GameState.local_player_id, Vector3(PuckerCase.ODILE_AT.x, 0.0, PuckerCase.ODILE_AT.y))
		if id == SecondCase.NPC:  # the captain has landed and been met (slice 408)
			GameState.quest_state[SecondCase.QUEST_ID] = {"accepted": 5, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
			GameState.second_state.met = [SecondCase.NPC]
			var by_ship: Vector2 = SecondCase.spot(SecondCase.NPC)
			CoopWalkers.stand(GameState.local_player_id, Vector3(by_ship.x, 0.0, by_ship.y))
		if id == EchoCase.NANA:  # Nana Bea has been found, and knits by the ship (slice 462)
			GameState.quest_state[EchoCase.QUEST_ID] = GameState.quest_state[SecondCase.QUEST_ID].duplicate(true)
			var found: Dictionary = EchoCase.clean()
			found.merge({ "entered": true, "found": 0, "met": true, "home": true }, true)
			GameState.second_state["echo"] = found
			CoopWalkers.stand(GameState.local_player_id, Vector3(EchoCase.NANA_AT.x, 0.0, EchoCase.NANA_AT.y))
		if id in Hullabaloo.PEOPLE:  # they are only met in their own town (slice 427)
			GameState.shuttle_trips[GameState.local_player_id] = { "moon": Shuttle.HULLABALOO, "ends_at": GameClock.elapsed_days + 0.25 }
			GameState.player_places[GameState.local_player_id] = [Shuttle.HULLABALOO, 0]
		if id in ElevatorTalk.PLACES:  # They are met in the elevator's lobby and on its Floor 2 (slice 539).
			GameState.elevator_state = ElevatorCase.clean()
			GameState.elevator_state.stage = "running"
			GameState.elevator_state.stops = ElevatorCase.STOPS.duplicate()
			var by_them: Vector3 = ElevatorTalk.talk_spot(ElevatorTalk.PLACES[id])
			CoopWalkers.in_area[GameState.local_player_id] = {"area": ElevatorTalk.PLACES[id]["area"], "pose": [by_them.x, by_them.y, by_them.z, 0.0, 0.0]}
		if id in UmbraTalk.PEOPLE:  # The Society has come, and they stand at its camp (slice 571).
			GameState.quest_state[UmbraQuests.PONCHO] = {"accepted": 5, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
			CoopWalkers.in_area.erase(GameState.local_player_id)
			var at_camp: Vector2 = UmbraQuests.spot(UmbraTalk.PEOPLE.find(id))
			CoopWalkers.stand(GameState.local_player_id, Vector3(at_camp.x, 0.0, at_camp.y))
		if id in ChanceTalk.PEOPLE or (id in FarTalks.PEOPLE and id != FarTalks.KESTREL):  # They are out on some days (slices 1054 and 1081).
			while ChanceTalk.place_of(GameState, id) == "":
				GameClock.elapsed_days += 1.0
			var out_at: String = ChanceTalk.place_of(GameState, id)
			var on_deck: bool = out_at == ChanceTalk.BELT or out_at in FarTalks.PLACES
			var beside: Vector3 = ChanceTalk.at_place(GameState.world_seed, GameClock.get_day_index(), out_at).at
			CoopWalkers.out.erase(GameState.local_player_id)
			CoopWalkers.in_area.erase(GameState.local_player_id)
			GameState.player_places[GameState.local_player_id] = [out_at if on_deck else WalkArea.get_area(out_at).hub_place, 0]
			if not on_deck:
				CoopWalkers.in_area[GameState.local_player_id] = {"area": out_at, "pose": [beside.x, beside.y, beside.z, 0.0, 0.0]}
		if id in ["merritt", "tibby"]:
			NpcMoods.record_gift(GameState, id, "lensberry" if id == "merritt" else "biscuit_reed", GameState.local_player_id)
		var opened: bool = ConversationUI.open_for(holder, id)
		if id in Hullabaloo.PEOPLE:
			GameState.shuttle_trips.erase(GameState.local_player_id)
			GameState.player_places.erase(GameState.local_player_id)
		if not opened:
			problems.append("Could not open " + id)
			continue
		var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		if screen == null:
			problems.append("Conversation missing.")
			continue
		if not RoverController.input_blocked or screen._choices.is_empty() or screen._choices.size() > 4 or screen._close_button == null:
			problems.append("Input lock or buttons missing for " + id)
		ConversationUI.open_for(holder, id)
		if tree.get_nodes_in_group(ConversationUI.GROUP).size() != 1:
			problems.append("Duplicate conversation.")
		if id in ["merritt", "tibby"]:
			var memory: String = NpcMoods.definition(id).memory_lines.gift_liked
			if helper._find_button(screen, ConversationUI.MORE) != null or not _labels_text(screen).contains(PlayerText.glue(memory)):
				problems.append("Missing gift memory under the greeting for " + id)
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
				screen._choices[0].pressed.emit()  # The list's one thing to give.
				if not GameState.harvest_bin.is_empty() or not NpcMoods.gifted_today(GameState, id, GameState.local_player_id):
					problems.append("Gift did not consume one crop.")
			var xp: int = GameState.skill_xp("relationships", GameState.local_player_id)
			ConversationUI.open_for(holder, id)
			if GameState.skill_xp("relationships", GameState.local_player_id) != xp:
				problems.append("Reopening paid talk XP twice.")
		if id == "lin":
			var first: Button = helper._find_button(screen, NpcMoods.available_choices(GameState, id, GameState.local_player_id)[0].text)
			first.grab_focus()
			var tab := InputEventKey.new()
			tab.keycode = KEY_TAB
			tab.pressed = true
			tree.root.push_input(tab)
			if tree.root.gui_get_focus_owner() == first:
				problems.append("Tab did not move focus.")
			first.grab_focus()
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
	GameState.elevator_state = saved_elevator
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


func test_a_job_lost_during_hello_was_never_seen() -> String:
	var helper := StateHelper.new()
	return await helper._with_state(func() -> String:
		var who: String = GameState.local_player_id
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameState.npc_bonds.clear()
		GameState.player_quest_state.clear()
		GameState._talked_on.clear()
		GameState.npc_moods["bram"] = {"mood": "grumpy", "strength": 10, "reason": "A long day.", "fired": {}}
		if GameState.npc_mood_quest("bram").get("id") != "bram_leg_work":
			return "Manual Mileage should be ready before hello."
		var holder := Node.new()
		helper._tree().root.add_child(holder)
		ConversationUI.open_for(holder, "bram")
		var screen := helper._tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		var problem: String = ""
		if screen == null or not GameState.talked_today("bram") or not GameState.npc_mood_quest("bram").is_empty():
			problem = "The hello should lift Bram's mood and withdraw the offer."
		elif screen._seen_offer != "" or not NpcMoods.bond(GameState, "bram", who).offer.is_empty():
			problem = "The disabled offer counted as seen."
		if screen != null:
			screen.free()
		holder.free()
		return problem)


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
				screen._choices[2].pressed.emit()  # After the two offer buttons.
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
	# Isolate the four visible replies from what any particular choice does.
	var real: Array[Button] = screen._choices
	var picked: Array[int] = []
	screen._choices = []
	for n: int in range(1, 5):
		var reply := Button.new()
		reply.pressed.connect(func() -> void: picked.append(n))
		screen._choices.append(reply)
	for code: Key in [KEY_5, KEY_9, KEY_4]:
		screen._input(_key_event(code))
	if picked != [4]:
		problems.append("Only key 4 should choose a reply: %s" % [picked])
	for reply: Button in screen._choices:
		reply.free()
	screen._choices = real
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


func _labels_text(screen: ConversationUI) -> String:
	var out: Array[String] = []
	for node: Node in screen.find_children("*", "Label", true, false):
		out.append((node as Label).text)
	return "\n".join(out)


func _key_event(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.unicode = int(code) if int(code) < 128 else 0
	event.pressed = true
	return event


## Dr. Lin face to face in the dome, the local player in there with her.
func _lin_in_dome(guest: bool, rover_away: bool) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 7.0)
	GameState.npc_rounds.clear()
	GameState._talked_on.clear()
	GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
	GameState.rover_lent = rover_away
	GameState.rover_lent_from = GameState.rover_for(GameState.local_player_id) if rover_away else ""
	GameState.rover_zone = GameState.TUNNELS_ZONE if rover_away else ""
	FarmCommands.guest = guest
	var holder := Node.new()
	tree.root.add_child(holder)
	return { "tree": tree, "holder": holder }


func test_lin_leaving_the_dome_ends_the_talk() -> String:
	var helper := StateHelper.new()
	return await helper._with_state(_check_lin_leaving)


func _check_lin_leaving() -> String:
	var problems: Array[String] = []
	for guest: bool in [false, true]:
		for rover_away: bool in [false, true]:
			var remote_before: Callable = FarmCommands.remote
			var calls: Array = []
			FarmCommands.remote = func(action: StringName, _arguments: Array) -> String:
				calls.append(action)
				return ""
			var setup: Dictionary = _lin_in_dome(guest, rover_away)
			var tree: SceneTree = setup["tree"]
			var holder: Node = setup["holder"]
			if not ConversationUI.open_for(holder, "lin"):
				problems.append("Lin's dome talk did not open (guest %s, rover away %s)." % [guest, rover_away])
				holder.free()
				FarmCommands.remote = remote_before
				continue
			await tree.process_frame
			var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			if screen == null or not screen._face_in_dome:
				problems.append("The dome talk must know it was opened face to face.")
			else:
				if StateHelper.new()._find_button(screen, "More...") != null:
					StateHelper.new()._find_button(screen, "More...").pressed.emit()
				if StateHelper.new()._find_button(screen, "Buy bedding") == null:
					problems.append("Setup: her dome talk must show the shop rows.")
				# She walks out to the farm.
				GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 11.0)
				# Force the departure. A change of hour alone no longer moves her.
				GameState.npc_rounds.erase("lin")
				await tree.process_frame
				await tree.process_frame
				if not screen._left_dome:
					problems.append("The talk must end when Lin leaves the dome (guest %s, rover away %s)." % [guest, rover_away])
				if not _labels_text(screen).contains(screen.leaving_line()):
					problems.append("Her goodbye line must show: %s" % _labels_text(screen))
				if not screen._choices.is_empty() or screen._stops != [screen._close_button]:
					problems.append("Only Close must be left, got %s choices." % screen._choices.size())
				if tree.root.gui_get_focus_owner() != screen._close_button:
					problems.append("Close must be focused once she has left.")
				var reply_before: String = screen._reply
				if not screen._rows.find_children("*", "Button", true, false).is_empty():
					problems.append("No shop row, offer or choice must be left on the ended talk.")
				calls.clear()
				tree.root.push_input(_key_event(KEY_1))
				await tree.process_frame
				if not is_instance_valid(screen) or screen._reply != reply_before or not calls.is_empty():
					problems.append("Number keys must do nothing once she has left.")
				# Back in the dome, the ended talk stays ended.
				GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 7.0)
				await tree.process_frame
				await tree.process_frame
				if is_instance_valid(screen) and not screen._left_dome:
					problems.append("The ended talk must stay ended when she returns.")
				screen._close_button.pressed.emit()
				await tree.process_frame
				if tree.get_first_node_in_group(ConversationUI.GROUP) != null:
					problems.append("Close must close the ended talk.")
			FarmCommands.remote = remote_before
			holder.free()
	# A farm talk is not ended by her leaving the farm.
	var setup: Dictionary = _lin_in_dome(false, false)
	var tree: SceneTree = setup["tree"]
	var holder: Node = setup["holder"]
	GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 11.0)
	GameState.player_places[GameState.local_player_id] = [ZonePresence.FARM, 0]
	if ConversationUI.open_for(holder, "lin"):
		await tree.process_frame
		var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 14.0)
		await tree.process_frame
		await tree.process_frame
		if screen != null and screen._left_dome:
			problems.append("A farm talk must not be ended by her moves.")
		if screen != null:
			screen.close()
			await tree.process_frame
	else:
		problems.append("A farm talk with Lin must open.")
	holder.free()
	return "\n".join(problems)


func test_f11_note_over_the_talk() -> String:
	var helper := StateHelper.new()
	return await helper._with_state(_check_f11_over_talk)


func _check_f11_over_talk() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var notes: Node = tree.root.get_node("PlaytestNotes")
	var holder := Node.new()
	tree.root.add_child(holder)
	var problems: Array[String] = []
	GameState._talked_on.clear()
	ConversationUI.open_for(holder, "lin")
	await tree.process_frame
	var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	if screen == null:
		holder.free()
		return "Setup: the talk did not open."
	tree.root.push_input(_key_event(KEY_F11))
	await tree.process_frame
	if not notes.call("is_open"):
		problems.append("F11 must open the note over the talk.")
	# Typing goes only to the note: a digit must not pick a choice.
	var reply_before: String = screen._reply
	tree.root.push_input(_key_event(KEY_1))
	await tree.process_frame
	if screen._reply != reply_before:
		problems.append("A digit reached the talk under the note.")
	if notes.get("_field").text != "1":
		problems.append("The digit must go to the note, got '%s'." % notes.get("_field").text)
	# A refresh under the note must not grab focus.
	screen._refresh()
	if tree.root.gui_get_focus_owner() != notes.get("_field"):
		problems.append("The talk grabbed focus while the note was open.")
	# Escape closes only the note; then the talk has focus and works.
	tree.root.push_input(_key_event(KEY_ESCAPE))
	await tree.process_frame
	await tree.process_frame
	if notes.call("is_open"):
		problems.append("Escape must close the note.")
	if tree.get_first_node_in_group(ConversationUI.GROUP) == null:
		problems.append("Escape under the note must not close the talk.")
	elif not (tree.root.gui_get_focus_owner() in screen._stops):
		problems.append("After the note the talk must take focus back, got %s." % tree.root.gui_get_focus_owner())
	tree.root.push_input(_key_event(KEY_3 if not GameState.npc_mood_quest("lin").is_empty() else KEY_1))
	await tree.process_frame
	await tree.process_frame
	if screen._reply == reply_before:
		problems.append("After the note closes the talk must work again.")
	# Enter closes only the note too.
	tree.root.push_input(_key_event(KEY_F11))
	await tree.process_frame
	tree.root.push_input(_key_event(KEY_ENTER))
	await tree.process_frame
	await tree.process_frame
	if notes.call("is_open") or tree.get_first_node_in_group(ConversationUI.GROUP) == null:
		problems.append("Enter must close only the note.")
	# A talk ending under a note must not steal the note's focus.
	tree.root.push_input(_key_event(KEY_F11))
	await tree.process_frame
	screen.close()
	await tree.process_frame
	await tree.process_frame
	if not notes.call("is_open") or tree.root.gui_get_focus_owner() != notes.get("_field"):
		problems.append("The ended talk stole the note's focus.")
	tree.root.push_input(_key_event(KEY_ESCAPE))
	await tree.process_frame
	holder.free()
	return "\n".join(problems)


func test_talk_entry_buttons() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	# The buttons are on the phone, which starts in the pocket.
	var away: bool = GameSettings.put_away()
	if away:
		GameSettings.toggle_phone()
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
	if away:
		GameSettings.toggle_phone()
	if remote_tibby:
		return "Tibby should only be available in The Maybe."
	if remote_roz:
		return "Roz should only be available at her claim."
	return "" if found else "Talk entry button missing."


func test_lin_leaving_during_an_action_or_under_a_note() -> String:
	var helper := StateHelper.new()
	return await helper._with_state(_check_lin_leaving_midway)


func _check_lin_leaving_midway() -> String:
	var problems: Array[String] = []
	var setup: Dictionary = _lin_in_dome(false, false)
	var tree: SceneTree = setup["tree"]
	var holder: Node = setup["holder"]
	var notes: Node = tree.root.get_node("PlaytestNotes")
	ConversationUI.open_for(holder, "lin")
	await tree.process_frame
	var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	if screen == null:
		holder.free()
		return "Setup: the dome talk did not open."
	# An action on its way when she walks out finishes first, and its reply shows with her goodbye.
	var answer := Node.new()
	answer.add_user_signal("answered")
	screen._act(func() -> String:
		await Signal(answer, "answered")
		return "", "She nods.")
	GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 11.0)
	# Force the departure. A change of hour alone no longer moves her.
	GameState.npc_rounds.erase("lin")
	await tree.process_frame
	await tree.process_frame
	if screen._left_dome:
		problems.append("The talk must not end while an action is on its way.")
	answer.emit_signal("answered")
	# At once, not a frame later: the full choices never come back.
	if not screen._left_dome or screen._stops != [screen._close_button]:
		problems.append("The answer must land on the ended talk.")
	var text: String = _labels_text(screen)
	if not text.contains("She nods.") or not text.contains(screen.leaving_line()):
		problems.append("The reply and her goodbye must both show, got: %s" % text)
	screen.close()
	await tree.process_frame
	# She leaves while a note is open: the note keeps its focus, then Close has it.
	GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 7.0)
	GameState.npc_rounds.clear()
	ConversationUI.open_for(holder, "lin")
	await tree.process_frame
	screen = tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	tree.root.push_input(_key_event(KEY_F11))
	await tree.process_frame
	GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 11.0)
	# Force the departure. A change of hour alone no longer moves her.
	GameState.npc_rounds.erase("lin")
	await tree.process_frame
	await tree.process_frame
	if not screen._left_dome or tree.root.gui_get_focus_owner() != notes.get("_field"):
		problems.append("The talk must end under the note and leave it the focus.")
	tree.root.push_input(_key_event(KEY_ESCAPE))
	await tree.process_frame
	await tree.process_frame
	if tree.root.gui_get_focus_owner() != screen._close_button:
		problems.append("After the note Close must have the focus, got %s." % tree.root.gui_get_focus_owner())
	screen.close()
	await tree.process_frame
	# A talk that ends under a note hands the focus from before it to the note.
	var before := Button.new()
	holder.add_child(before)
	before.grab_focus()
	GameState.player_places[GameState.local_player_id] = [ZonePresence.FARM, 0]
	ConversationUI.open_for(holder, "lin")
	await tree.process_frame
	screen = tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	tree.root.push_input(_key_event(KEY_F11))
	await tree.process_frame
	screen.close()
	await tree.process_frame
	await tree.process_frame
	if tree.root.gui_get_focus_owner() != notes.get("_field"):
		problems.append("A talk ending under the note must not take the note's focus.")
	tree.root.push_input(_key_event(KEY_ESCAPE))
	await tree.process_frame
	if tree.root.gui_get_focus_owner() != before:
		problems.append("After talk and note the focus must be back where it was, got %s." % tree.root.gui_get_focus_owner())
	answer.free()
	holder.free()
	return "\n".join(problems)


func test_a_character_without_a_leaving_line_still_says_goodbye() -> String:
	var screen := ConversationUI.new()
	screen._character = { "name": "Dr. Lin" }
	var line: String = screen.leaving_line()
	screen.free()
	if line != ConversationUI.LEAVING_FALLBACK or line.strip_edges() == "":
		return "With no line of her own the fallback must show, got '%s'." % line
	var character: Dictionary = NpcMoods.definition("lin").duplicate(true)
	if NpcMoods.problem(character) != "":
		return "Setup: Dr. Lin's data must be good, got: %s" % NpcMoods.problem(character)
	character["leaving_line"] = ""
	return "" if NpcMoods.problem(character).contains("leaving_line") else "An empty leaving_line must be refused."


func test_a_guest_behind_the_host_talks_to_odile() -> String:
	var helper := StateHelper.new()
	return await helper._with_state(_check_odile_guest)


## The host has met Odile and this farm does not know yet: she talks, and no refusal is shown.
## Refused for any other reason, she was not met: the player hears why and the talk closes.
func _check_odile_guest() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var holder := Node.new()
	tree.root.add_child(holder)
	var remote_before: Callable = FarmCommands.remote
	var lake_before: Dictionary = GameState.pucker_state.duplicate()
	var out_before: Dictionary = CoopWalkers.out.duplicate(true)
	var problems: Array[String] = []
	var said: Array[String] = []
	var hear: Callable = func(text: String, _extra: Variant = null) -> void: said.append(text)
	GameState.phone_message.connect(hear)
	CoopWalkers.stand(GameState.local_player_id, Vector3(PuckerCase.ODILE_AT.x, 0.0, PuckerCase.ODILE_AT.y))
	FarmCommands.guest = true
	var refusals: Dictionary[String, String] = {"met already": PuckerCase.line("not_now"), "met now": "", "a passenger": CoopWalkers.RIDING_REFUSAL,
			"no answer": FarmCommands.MAYBE_DONE_TEXT, "too far": PuckerCase.line("too_far")}
	for how: String in ["met already", "still waiting", "met now", "a passenger", "no answer", "too far"]:
		var closes: bool = how in ["a passenger", "no answer", "too far"]
		var asked: Array[StringName] = []
		var answer: String = refusals.get(how, "")
		FarmCommands.remote = func(action: StringName, _arguments: Array) -> String:
			asked.append(action)
			return answer
		GameState.pucker_state = PuckerCase.clean()
		GameState._talked_on[GameState.local_player_id] = {PuckerCase.NPC: GameClock.get_day_index()}
		FarmCommands._waiting = how == "still waiting"
		said.clear()
		ConversationUI.open_for(holder, PuckerCase.NPC)
		await tree.process_frame
		await tree.process_frame
		FarmCommands._waiting = false
		var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		if (&"pucker_do" in asked) != (how != "still waiting"):
			problems.append("%s: the host was asked for %s." % [how, asked])
		if said != ([answer] if closes else []):
			problems.append("%s: the guest was told %s." % [how, said])
		if closes:
			if screen != null and not screen._closing and not screen.is_queued_for_deletion():
				problems.append("%s: the talk stayed open as if she had been met." % how)
		elif screen == null or screen._busy or screen._choices.is_empty():
			problems.append("%s: the talk did not open." % how)
		else:
			var line: String = PuckerCase.line("meet_line") if how == "met now" else PuckerCase.now_line(GameState)
			if not _labels_text(screen).contains(line):
				problems.append("%s: Odile does not say '%s'." % [how, line])
		if screen != null:
			screen.free()
	GameState.phone_message.disconnect(hear)
	FarmCommands.remote = remote_before
	FarmCommands.guest = false
	CoopWalkers.out = out_before
	GameState.pucker_state = lake_before
	holder.free()
	return "\n".join(problems)
