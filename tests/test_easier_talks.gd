extends RefCounted

const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Sizes := preload("res://tests/test_text_size.gd")
const Talk := preload("res://scripts/ui/conversation_ui.gd")
var _helper: State = State.new()
var _errors: Array[String] = []


func _talk(id: String) -> ConversationUI:
	var who: String = GameState.local_player_id
	GameState._talked_on[who] = {id: GameClock.get_day_index()}
	GameState.harvest_bin.assign([{"crop_id": "lensberry", "in_spec": true}])
	GameState.dome_species_id = &"curlyhair"
	var talk := ConversationUI.new()
	talk.npc_id = id
	talk._character = NpcMoods.definition(id)
	_helper._tree().root.add_child(talk)
	return talk


func _names(talk: ConversationUI) -> Array:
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
	return await _helper._with_state(func() -> String:
		GameClock.elapsed_days = _helper._flare_time()
		GameState.npc_moods.bram = {"mood": "cheerful", "strength": 40, "reason": "Test", "fired": {}}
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
			for i: int in seen.size():
				if talk._choices[i].text != "%d. %s" % [i + 1, seen[i]]:
					_errors.append(id + " mismatched number")
			if seen.size() > 4 or talk._stops.size() != seen.size() + 1 or talk._stops.back() != talk._close_button:
				_errors.append(id + " crowded first page")
			if (id == "bram" and "Accept" not in seen) or not expected.all(seen.has):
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
		Input.parse_input_event(stick)
		Input.flush_buffered_events()
		_press(talk, Talk.GIFT)
		talk._input(stick)
		if not talk._choices[0].has_focus():
			_errors.append("A held stick moved on opening.")
		stick.axis_value = 0.0
		Input.parse_input_event(stick)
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
