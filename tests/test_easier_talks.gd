extends RefCounted

const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Sizes := preload("res://tests/test_text_size.gd")
const Talk := preload("res://scripts/ui/conversation_ui.gd")
var _helper: State = State.new()
var _errors: Array[String] = []


func _talk(id: String, viewport: Viewport = null) -> ConversationUI:
	var who: String = GameState.local_player_id
	GameState._talked_on[who] = {id: GameClock.get_day_index()}
	GameState.harvest_bin.assign([{"crop_id": "lensberry", "in_spec": true}])
	GameState.dome_species_id = &"curlyhair"
	var talk := ConversationUI.new()
	talk.npc_id = id
	talk._character = NpcMoods.definition(id)
	(_helper._tree().root if viewport == null else viewport).add_child(talk)
	return talk


func _names(talk: ConversationUI) -> Array:
	for i: int in mini(4, talk._choices.size()):
		var button: Button = talk._choices[i]
		if button.text != "%d. %s" % [i + 1, button.get_meta(&"stop")]:
			_errors.append(talk.npc_id + " mismatched number on " + button.text)
	return talk._choices.map(func(b: Button) -> String: return b.get_meta(&"stop"))


func _press(talk: ConversationUI, words: String) -> void:
	var button: Button = _helper._find_button(talk, words)
	if button == null:
		_errors.append("Missing %s on %s" % [words, _names(talk)])
	else:
		button.pressed.emit()


func _key(talk: ConversationUI, code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	talk.get_viewport().push_input(key)


func test_all_actions_and_first_page() -> String:
	_errors.clear()
	return await _helper._with_state(func() -> String:
		GameClock.elapsed_days = _helper._flare_time()
		GameState.npc_moods.bram = {"mood": "cheerful", "strength": 40, "reason": "Test", "fired": {}}
		GameState.npc_moods.lin = {"mood": "pleased", "strength": 40, "reason": "Test", "fired": {}}
		GameState.pucker_state = {"mark": "stocked", "day": 2}
		GameState.quest_state[PuckerCase.QUEST_OPENING] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		GameState.hullabaloo_state = {"stage": "landed", "clock_done": false}
		GameState.downstream_state.marks.append("panel")
		var who: String = GameState.local_player_id
		for id: String in NpcMoods.IDS:
			NpcMoods.bond(GameState, id, who, true).friendship = 12
			var talk: ConversationUI = _talk(id)
			var expected: Array = []
			if id == Hullabaloo.BUNTING:
				expected.append(HullabalooCase.line("ask_landed"))
			if id == DownstreamCase.NPC:
				for topic: Dictionary in DownstreamCase.topics(GameState, who):
					expected.append(topic.text)
			if id == PuckerCase.NPC:
				expected.append(PuckerCase.line("talk_open"))
			if not GameState.npc_mood_quest(id, who).is_empty():
				expected.append_array(["Accept", "Not now"])
			var seen: Array = _names(talk)
			if seen.size() > 4 or talk._stops.size() != seen.size() + 1 or talk._stops.back() != talk._close_button:
				_errors.append(id + " crowded first page")
			if (id in ["bram", "lin"] and seen.slice(0, 2) != ["Accept", "Not now"]) or not expected.all(seen.has):
				_errors.append("%s missing first-page step %s on %s" % [id, expected, seen])
			for choice: Dictionary in NpcMoods.available_choices(GameState, id, who).slice(0, 2):
				expected.append(choice.text)
			expected.append(Talk.GIFT)
			if ShowAndTell.available(GameState, id, who):
				expected.append(Talk.SHOW)
			if id == "lin":
				for row: Dictionary in Substrates.all():
					expected.append("%s (%s CR)" % [row.name, SP811.integer(row.price)])
			if Talk.MORE in seen:
				seen.erase(Talk.MORE)
				_key(talk, KEY_4)
				if talk._path.is_empty():
					_errors.append(id + " key 4 missed More")
					break
				seen.append_array(_names(talk))
			if id == PuckerCase.NPC and not talk._path.is_empty():
				await Sizes.new()._frames()
				var back: Rect2 = _helper._find_button(talk, Talk.BACK).get_global_rect()
				_back(talk, false, Talk.MORE)
				await Sizes.new()._frames()
				if talk._open_button == null or talk._open_button.get_global_rect().intersects(back):
					_errors.append("A second click on Back could open the lake.")
			if Talk.BED in seen:
				seen.erase(Talk.BED)
				_press(talk, Talk.BED)
				seen.append_array(_names(talk))
			seen.sort()
			expected.sort()
			if seen != expected:
				_errors.append("%s expected %s got %s" % [id, expected, seen])
			talk.free()
		return "\n".join(_errors))


func test_bedding_and_back() -> String:
	_errors.clear()
	return await _helper._with_state(func() -> String:
		GameState.credits = 60
		GameState.substrate_stock.clear()
		var talk: ConversationUI = _talk("lin")
		var token: int = talk._token
		for esc: bool in [true, false]:
			_press(talk, Talk.MORE)
			for page: String in [Talk.SHOW, Talk.BED]:
				_press(talk, page)
				if page == Talk.BED and esc:
					_key(talk, KEY_4)
					if GameState.credits != 60 or not talk._choices[0].has_focus():
						_errors.append("Unnumbered key spent money or moved focus.")
					for count: int in [1, 2]:
						_key(talk, KEY_1)
						if not preload("res://tests/test_conversation_ui.gd").new()._labels_text(talk).contains("You have %d." % count):
							_errors.append("Bedding stock did not update.")
					_key(talk, KEY_1)
					if not "Needs 30 CR" in talk._reply or GameState.credits != 0:
						_errors.append("Missing bedding refusal.")
					GameClock.elapsed_days += 1
					talk._refresh()
					if not talk._choices[0].has_focus():
						_errors.append("Day change moved the focus.")
				_back(talk, esc, page)
			_back(talk, esc, Talk.MORE)
			_press(talk, Talk.GIFT)
			_back(talk, esc, Talk.GIFT)
		if talk._token != token:
			_errors.append("Turning pages changed the hold.")
		_press(talk, Talk.GIFT)
		GameState.harvest_bin.clear()
		talk._refresh()
		if not talk._path.is_empty() or not talk._close_button.has_focus():
			_errors.append("An empty bin needs a safe landing.")
		talk.free()
		return "\n".join(_errors))


func _back(talk: ConversationUI, esc: bool, origin: String) -> void:
	if esc:
		_key(talk, KEY_ESCAPE)
	else:
		_press(talk, Talk.BACK)
	var button: Button = _helper._find_button(talk, origin)
	if talk._closing or button == null or not button.has_focus():
		_errors.append("Back from %s lost the talk or focus." % origin)


func test_lost_answer_and_time_up() -> String:
	_errors.clear()
	return await _helper._with_state(func() -> String:
		var talk: ConversationUI = _talk("lin")
		_press(talk, Talk.MORE)
		_press(talk, Talk.BED)
		var send: Callable = FarmCommands.remote
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return null
		FarmCommands.guest = true
		_key(talk, KEY_1)
		FarmCommands.guest = false
		FarmCommands.remote = send
		if talk._reply != FarmCommands.MAYBE_DONE_TEXT or Talk.BED not in talk._path:
			_errors.append("Lost bedding answer: " + talk._reply)
		talk._end_hold()
		talk._process(0.01)
		if not talk._time_up or talk._stops != [talk._close_button] or not talk._close_button.has_focus():
			_errors.append("Time up left a shop open.")
		talk.free()
		return "\n".join(_errors))


func test_long_gifts_and_held_stick() -> String:
	_errors.clear()
	return await _helper._with_state(func() -> String:
		var talk: ConversationUI = _talk("lin")
		for id: String in GameState.crop_ids():
			GameState.harvest_bin.append({"crop_id": id, "in_spec": true})
		if Talk.GIFT not in _names(talk):
			_press(talk, Talk.MORE)
		var pads: Callable = Pads.list
		Pads.list = func() -> Array[int]: return [0]
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_Y
		stick.axis_value = 1.0
		Input.parse_input_event(stick.duplicate())
		Input.flush_buffered_events()
		_press(talk, Talk.GIFT)
		talk._input(stick)
		if not talk._choices[0].has_focus():
			_errors.append("A held stick moved on opening.")
		stick.axis_value = 0.0
		Input.parse_input_event(stick.duplicate())
		Input.flush_buffered_events()
		Pads.list = pads
		var ids: Array = []
		for i: int in GameState.crop_ids().size():
			if talk._choices.size() > 6:
				_errors.append("Crowded gift list.")
			for button: Button in talk._choices:
				if button.has_meta(&"item"):
					ids.append(button.get_meta(&"item"))
			if Talk.MORE not in _names(talk):
				break
			_press(talk, Talk.MORE)
		if not GameState.crop_ids().all(ids.has) or ids.size() != GameState.crop_ids().size():
			_errors.append("Lost a gift or repeated it.")
		talk.free()
		return "\n".join(_errors))


func test_choices_stay_in_view() -> String:
	_errors.clear()
	return await _helper._with_state(func() -> String:
		var sizes := Sizes.new()
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2520, 1080)]:
			for scale: float in GameSettings.TEXT_SIZES:
				var view := SubViewport.new()
				view.size = size
				view.size_2d_override = Vector2i(Vector2(size) / scale)
				view.size_2d_override_stretch = true
				_helper._tree().root.add_child(view)
				var talk: ConversationUI = _talk("lin", view)
				for id: String in GameState.crop_ids():
					GameState.harvest_bin.append({"crop_id": id, "in_spec": true})
				for path: Array in [[], [Talk.MORE], [Talk.GIFT], [Talk.SHOW], [Talk.BED]]:
					talk._path.assign(path)
					talk._reply = "A long answer. ".repeat(80)
					talk._refresh()
					await sizes._frames()
					var where: String = "%s at %s %s" % [path, scale, size]
					var outside: String = sizes._outside(talk)
					if outside != "" or talk._scroll.size.y < 90 or talk._answer.get_theme_font_size(&"font_size") < 24:
						_errors.append(where + " text or panel: " + outside)
					for label: Label in talk._rows.find_children("*", "Label", true, false):
						if label.get_theme_font_size(&"font_size") < 20 or label.get_visible_line_count() < label.get_line_count() or label.size.x > talk._scroll.size.x:
							_errors.append(where + " clipped " + label.text.left(20))
					for b: Button in talk._stops:
						if b.get_theme_font_size(&"font_size") < 22 or b.size.y < maxf(48, b.get_minimum_size().y) or talk._scroll.is_ancestor_of(b) or b.get_global_rect().intersects(talk._scroll.get_global_rect()):
							_errors.append(where + " lost " + b.text)
				view.free()
		return "\n".join(_errors))


func test_hidden_tractor_keys() -> String:
	var errand := preload("res://tests/test_earn_tractor.gd").new()
	return errand._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var rid: String = GameState.ROVER
		GameState.rover_grades.clear()
		GameState.rover_cans[rid] = RoverFuel.CAN_L
		GameState.rover_fuel[rid] = 0.0
		GameState.wheel_meters = GameState.wheel_service_due_m()
		farm._world_camera.look_at_from_position(Vector3(-10, 14, 10), Vector3(-19, 0, 0))
		errand._stand(farm, Vector3(-22, 0.05, 0))
		farm._dipped_rover = rid
		var extras: Array[VerbPrompt] = [farm._fuel_prompt, farm._calibrate_prompt, farm._setup_prompt, farm._dip_prompt]
		for i: int in extras.size():
			if i == 1:
				GameState.rover_fuel[rid] = RoverFuel.CAN_L
			if i == 2:
				farm._dipped_rover = ""
			if i == 3:
				GameState.wheel_meters = 0
			farm._update_verb_prompt(100)
			if not farm._verb_prompt.visible or not extras[i].visible or extras.filter(func(p: VerbPrompt) -> bool: return p.visible).size() != 1:
				return "Prompt priority or count at step %d" % i
		farm._update_verb_prompt(1599)
		if not "+2 more" in farm._dip_prompt.text:
			return "Expanded early or wrong count."
		farm._update_verb_prompt(1600)
		for action: StringName in [&"wheel_service", &"fuel_can"]:
			if not ("[%s]" % Controls.prompt(action)) in farm._dip_prompt.text:
				return "Missing key for " + action
		errand._stand(farm, Vector3(-21.9, 0.05, 0))
		farm._update_verb_prompt(1700)
		if not "+2 more" in farm._dip_prompt.text:
			return "Moving did not fold the list."
		var remote: Callable = FarmCommands.remote
		var asked: Array[StringName] = []
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, _args: Array) -> String:
			asked.append(action)
			return "Test refusal"
		for code: Key in [KEY_BACKSLASH, KEY_MINUS, KEY_0, KEY_F]:
			errand._said_after(farm, code)
		FarmCommands.guest = false
		FarmCommands.remote = remote
		if asked != [&"pour_fuel", &"dip_fuel_tank", &"calibrate_fuel_gauge", &"get_into_rover"]:
			return "Missing tractor request: " + str(asked)
		errand._said_after(farm, KEY_Y)
		return "" if farm.has_node("HUDLayer/TractorSetup") else "Hidden wheel key did nothing.")


func test_rack_only_closes_when_set() -> String:
	var rack := preload("res://tests/test_elevator_rack_ui.gd").new()
	return await rack._in_room("called", func(scene: WalkAreaScene) -> String:
		for how: String in ["before", "friend", "mine"]:
			GameState.elevator_state = rack._state("running" if how == "before" else "called")
			if how == "before":
				GameState.elevator_state.weights = ElevatorCase.WEIGHT_RIGHT
			var page: ElevatorRackUI = await rack._open(scene)
			if how == "friend":
				GameState.elevator_state.weights = ElevatorCase.WEIGHT_RIGHT
				GameState.elevator_state.stage = "running"
				GameState.elevator_changed.emit()
			if how == "mine":
				page._total = ElevatorCase.WEIGHT_RIGHT
				await rack._press(page, "set")
			if not page._message.text.begins_with("Already set. Nothing to do here.") or not page._close.has_focus():
				return "No clear end at the rack: " + how
			for key: String in ["less", "more", "set"]:
				if page._buttons[key].is_visible_in_tree():
					return "Still offering " + key
			await rack._again(how == "friend")
			if rack._page(scene) != null:
				return "Accept did not close the rack."
		return "")


func test_focus_outside_button_list() -> String:
	var field := LineEdit.new()
	_helper._tree().root.add_child(field)
	field.grab_focus()
	var buttons: Array[Button] = [Button.new()]
	var ok: bool = field.has_focus() and PadPlace.button_index(buttons, field.get_viewport().gui_get_focus_owner()) == -1
	ok = ok and PadPlace.button_index(buttons, null) == -1 and PadPlace.button_index(buttons, buttons[0]) == 0
	field.free()
	buttons[0].free()
	return "" if ok else "A text field cannot be a button stop."
