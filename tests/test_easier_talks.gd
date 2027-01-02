extends RefCounted

const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Sizes := preload("res://tests/test_text_size.gd")
const Talk := preload("res://scripts/ui/conversation_ui.gd")
var _helper: State = State.new()
var _errors: Array[String] = []


## Two story topics before the offer push Accept to the second page. The offer has no line of its own.
class TwoTopics extends ConversationUI:
	func _draw_talk(offer: Dictionary, gifts: Array[Dictionary], mood: Dictionary, who: String) -> void:
		for topic: String in ["Topic one", "Topic two"]:
			_add_action(topic, func() -> String: return "", topic)
		var bare: Dictionary = offer.duplicate()
		bare.erase("offer_line")
		super(bare, gifts, mood, who)


class CountingPrompt extends VerbPrompt:
	var calls: int = 0

	func point_at(screen: Vector2, verb: String, action: StringName = &"interact", tail: String = "") -> bool:
		calls += 1
		return super(screen, verb, action, tail)


class SlowHost:
	signal answered
	var asked: bool = false

	func ask(action: StringName, _args: Array) -> Variant:
		if action == &"talk_to_npc":
			asked = true
			await answered
			return ""
		return true if action == &"npc_conversation" else ""


func _talk(id: String, viewport: Viewport = null, talked: bool = true, talk: ConversationUI = null) -> ConversationUI:
	var who: String = GameState.local_player_id
	if talked:
		GameState._talked_on[who] = {id: GameClock.get_day_index()}
	else:
		GameState._talked_on.erase(who)
	GameState.harvest_bin.assign([{"crop_id": "lensberry", "in_spec": true}])
	GameState.dome_species_id = &"curlyhair"
	if talk == null:
		talk = ConversationUI.new()
	talk.npc_id = id
	talk._character = NpcMoods.definition(id)
	(_helper._tree().root if viewport == null else viewport).add_child(talk)
	return talk


## Moods and Odile's opening, so Bram and Lin have an offer and Odile has Open.
func _stage() -> void:
	GameClock.elapsed_days = _helper._flare_time()
	GameState.npc_moods.bram = {"mood": "cheerful", "strength": 40, "reason": "Test", "fired": {}}
	GameState.npc_moods.lin = {"mood": "pleased", "strength": 40, "reason": "Test", "fired": {}}
	for id: String in ["bram", "lin"]:
		NpcMoods.bond(GameState, id, GameState.local_player_id, true).friendship = 12
	GameState.pucker_state = {"mark": "stocked", "day": 2}
	GameState.quest_state[PuckerCase.QUEST_OPENING] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}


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
			# Opening Bunting in town just after landing is the welcome itself, with no button to ask for it.
			var before: Array = []
			if id == Hullabaloo.BUNTING:
				before = [GameState.hullabaloo_state.duplicate(true), GameState.quest_state.duplicate(true),
						GameState.player_places.duplicate(true), GameState.bunting_caller]
				GameState.player_places[who] = [Shuttle.HULLABALOO, 0]
			var talk: ConversationUI = _talk(id)
			var expected: Array = []
			if id == Hullabaloo.BUNTING and (talk._reply != HullabalooCase.line("bunting_landed") or GameState.hullabaloo_stage != "met_bunting"):
				_errors.append("Bunting did not welcome on opening: '%s', stage %s." % [talk._reply, GameState.hullabaloo_stage])
			if id == DownstreamCase.NPC:
				for topic: Dictionary in DownstreamCase.topics(GameState, who):
					expected.append(topic.text)
			if id == PuckerCase.NPC:
				expected.append(PuckerCase.line("talk_open"))
			if not GameState.npc_mood_quest(id, who).is_empty():
				expected.append_array(["Accept", "Not now"])
			var seen: Array = _names(talk)
			var lake: int = 0 if talk._open_button == null or not talk._open_button.is_inside_tree() else 1
			if lake == 1:
				if talk._choices.has(talk._open_button) or talk._open_button.text.begins_with("%d." % (seen.size() + 1)):
					_errors.append(id + " numbered the lake button")
				seen.append(talk._open_button.get_meta(&"stop"))
			if seen.size() > 4 + lake or talk._stops.size() != seen.size() + 1 or talk._stops.back() != talk._close_button:
				_errors.append(id + " crowded first page")
			if (id in ["bram", "lin"] and seen.slice(0, 2) != ["Accept", "Not now"]) or not expected.all(seen.has):
				_errors.append("%s missing first-page step %s on %s" % [id, expected, seen])
			# The answers to a chance talk never stand between other questions: small talk waits.
			var answers: Array = ChanceTalk.topic(GameState, id, who).get("say", []) if ChanceTalk.covers(GameState, id, who) else []
			expected.append_array(answers)
			if seen.slice(0, answers.size()) != answers:
				_errors.append("%s does not start with the answers %s: %s" % [id, answers, seen])
			for choice: Dictionary in NpcMoods.available_choices(GameState, id, who).slice(0, 2 if answers.is_empty() else 0):
				expected.append(choice.text)
			expected.append(Talk.GIFT)
			if ShowAndTell.available(GameState, id, who):
				expected.append(Talk.SHOW)
			if id == "lin":
				for row: Dictionary in Substrates.all():
					expected.append("%s (%s CR)" % [row.name, SP811.integer(row.price)])
			if Talk.MORE in seen:
				seen.erase(Talk.MORE)
				var more_at: int = _names(talk).find(Talk.MORE)
				_key(talk, (KEY_1 + more_at) as Key)
				if talk._path.is_empty():
					_errors.append(id + " number key missed More")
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
			if id == Hullabaloo.BUNTING:
				# The ids after Bunting are read before the welcome moved the town's story on.
				GameState.hullabaloo_state = before[0]
				GameState.quest_state = before[1]
				GameState.player_places = before[2]
				GameState.bunting_caller = before[3]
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
					if GameState.credits != 60 or not _helper._find_button(talk, Talk.BACK).has_focus():
						_errors.append("Unnumbered key spent money or moved focus.")
					for count: int in [1, 2]:
						_key(talk, KEY_1)
						if not preload("res://tests/test_conversation_ui.gd").new()._labels_text(talk).contains("You have %d." % count):
							_errors.append("Bedding stock did not update.")
					_key(talk, KEY_1)
					if not "costs 30 CR" in talk._reply or GameState.credits != 0:
						_errors.append("Missing bedding refusal.")
					GameClock.elapsed_days += 1
					talk._refresh()
					if not _helper._find_button(talk, Talk.BACK).has_focus():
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
		if not _on_page_safe(talk):
			_errors.append("A held stick moved on opening, or a gift had the focus.")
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
				for who: String in ["lin", "bram", PuckerCase.NPC]:
					await _in_view(view, who, scale, size, sizes)
				view.free()
		return "\n".join(_errors))


func _in_view(view: SubViewport, who: String, scale: float, size: Vector2i, sizes: Sizes) -> void:
	_stage()
	var talk: ConversationUI = _talk(who, view)
	for id: String in GameState.crop_ids():
		GameState.harvest_bin.append({"crop_id": id, "in_spec": true})
	var paths: Array = [[], [Talk.MORE], [Talk.GIFT], [Talk.SHOW], [Talk.BED]] if who == "lin" else [[], [Talk.MORE]]
	for path: Array in paths:
		talk._path.assign(path)
		talk._reply = "A long answer. ".repeat(80)
		talk._refresh()
		await sizes._frames()
		var where: String = "%s %s at %s %s" % [who, path, scale, size]
		var outside: String = sizes._outside(talk)
		if outside != "" or talk._scroll.size.y < 90 or talk._answer.get_theme_font_size(&"font_size") < 24:
			_errors.append(where + " text or panel: " + outside)
		for label: Label in talk._rows.find_children("*", "Label", true, false):
			if label.get_theme_font_size(&"font_size") < 20 or label.get_visible_line_count() < label.get_line_count() or label.size.x > talk._scroll.size.x:
				_errors.append(where + " clipped " + label.text.left(20))
		for b: Button in talk._stops:
			if b.get_theme_font_size(&"font_size") < 22 or b.size.y < maxf(48, b.get_minimum_size().y) or talk._scroll.is_ancestor_of(b) or b.get_global_rect().intersects(talk._scroll.get_global_rect()):
				_errors.append(where + " lost " + b.text)
	talk.free()


func _on_safe(talk: ConversationUI) -> bool:
	var focused: Control = talk.get_viewport().gui_get_focus_owner()
	return focused is Button and focused in talk._stops and focused.has_meta(&"safe") and focused != talk._close_button and focused != talk._open_button \
		and focused.get_meta(&"stop", "") not in ["Accept", "Not now"]


## Every page opens on Back or on a button that only turns the page.
func _on_page_safe(talk: ConversationUI) -> bool:
	var focused: Control = talk.get_viewport().gui_get_focus_owner()
	return focused is Button and focused in talk._stops and focused.get_meta(&"stop", "") in [Talk.BACK, Talk.MORE]


## A guest's first talk waits for the host. Goodbye holds the focus until then, and a plain choice after.
func test_late_answer_lands_on_a_plain_choice() -> String:
	_errors.clear()
	return await _helper._with_state(func() -> String:
		_stage()
		var send: Callable = FarmCommands.remote
		for id: String in ["bram", "lin"]:
			var host := SlowHost.new()
			FarmCommands.remote = host.ask
			FarmCommands.guest = true
			var talk: ConversationUI = _talk(id, null, false)
			await Sizes.new()._frames()
			if not host.asked or not talk._busy or not talk._close_button.has_focus():
				_errors.append(id + " should wait on Goodbye")
			GameState._talked_on[GameState.local_player_id] = {id: GameClock.get_day_index()}
			host.answered.emit()
			await Sizes.new()._frames()
			if not is_instance_valid(talk) or talk._busy:
				_errors.append(id + " closed or still waits after the answer")
			elif not "Accept" in _names(talk) or not _on_safe(talk):
				_errors.append("%s after the wait: %s" % [id, talk.get_viewport().gui_get_focus_owner()])
			if is_instance_valid(talk):
				talk.free()
			FarmCommands.guest = false
			FarmCommands.remote = send
		return "\n".join(_errors))


func test_first_focus_is_safe() -> String:
	_errors.clear()
	return await _helper._with_state(func() -> String:
		_stage()
		for id: String in ["bram", "lin", PuckerCase.NPC]:
			for talked: bool in ([true] if id == PuckerCase.NPC else [false, true]):
				var talk: ConversationUI = _talk(id, null, talked)
				await _helper._tree().process_frame
				await _helper._tree().process_frame
				if not is_instance_valid(talk):
					_errors.append("%s (talked %s) closed itself" % [id, talked])
					continue
				if not _on_safe(talk):
					_errors.append("%s (talked %s) did not open on a plain choice: %s" % [id, talked, talk.get_viewport().gui_get_focus_owner()])
				# Focus the player moved is not taken back.
				var moved: Button = talk._stops[talk._stops.size() - 1]
				moved.grab_focus()
				talk._refresh()
				if not talk.get_viewport().gui_get_focus_owner() is Button or talk.get_viewport().gui_get_focus_owner().get_meta(&"stop", "") != moved.get_meta(&"stop", ""):
					_errors.append(id + " refresh took the focus the player moved")
				talk.free()
		return "\n".join(_errors))


func test_back_while_busy_and_spacer() -> String:
	_errors.clear()
	return await _helper._with_state(func() -> String:
		_stage()
		var talk: ConversationUI = _talk("lin")
		await _helper._tree().process_frame
		await _helper._tree().process_frame
		var goodbye_before: Rect2 = talk._close_button.get_global_rect()
		_press(talk, Talk.MORE)
		await _helper._tree().process_frame
		await _helper._tree().process_frame
		if talk._close_button.get_global_rect() != goodbye_before:
			_errors.append("Goodbye moved on a page")
		var back: Button = _helper._find_button(talk, Talk.BACK)
		if back == null:
			_errors.append("No Back on a page")
		elif back.get_global_rect().intersects(talk._close_button.get_global_rect()) and talk._close_button.visible:
			_errors.append("Back and Goodbye share a place")
		_press(talk, Talk.BED)
		talk._busy = true
		_key(talk, KEY_ESCAPE)
		if not talk._closing:
			_errors.append("Esc while busy on a page did not leave")
		talk.free()
		return "\n".join(_errors))


func test_offer_stays_with_accept_and_answers_stay() -> String:
	_errors.clear()
	return await _helper._with_state(func() -> String:
		_stage()
		var talk: ConversationUI = _talk("bram")
		var stops: Array[Button] = [Button.new(), Button.new(), Button.new()]
		stops[0].set_meta(&"stop", "x")
		stops[1].set_meta(&"stop", "Accept")
		stops[2].set_meta(&"stop", "Not now")
		if talk._take(stops, 0, 2) != 1 or talk._take(stops, 0, 3) != 3 or talk._take(stops, 1, 1) != 1:
			_errors.append("Accept must stay with Not now")
		for b: Button in stops:
			b.free()
		await _helper._tree().process_frame
		if not _names(talk).has("Accept") or (not _names(talk).has("Not now") or talk._offer_labels.is_empty() or not talk._offer_labels.all(func(l: Label) -> bool: return is_instance_valid(l) and l.is_inside_tree())):
			_errors.append("The offer text must stay with Accept")
		talk.free()
		talk = _talk("lin")
		talk._reply = "Kept answer"
		_press(talk, Talk.MORE)
		if talk._reply != "Kept answer":
			_errors.append("Turning a page cleared the answer")
		_key(talk, KEY_ESCAPE)
		await _helper._tree().process_frame
		if talk._reply != "Kept answer":
			_errors.append("Esc cleared the answer")
		talk.free()
		return "\n".join(_errors))


func _offer_words(talk: ConversationUI) -> int:
	var title: String = PlayerText.glue(str(GameState.npc_mood_quest(talk.npc_id, GameState.local_player_id).title))
	return talk._rows.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == title).size()


func test_accept_on_second_page() -> String:
	_errors.clear()
	return await _helper._with_state(func() -> String:
		_stage()
		var talk: ConversationUI = _talk("bram", null, true, TwoTopics.new())
		await Sizes.new()._frames()
		if _names(talk) != ["Topic one", "Topic two", Talk.MORE] or _offer_words(talk) != 0 or not talk._offer_labels.is_empty():
			_errors.append("Page 1 should have no Accept and no offer text: %s" % [_names(talk)])
		_press(talk, Talk.MORE)
		await Sizes.new()._frames()
		if _names(talk).slice(0, 2) != ["Accept", "Not now"] or _offer_words(talk) != 1 or talk._offer_labels.size() != 2:
			_errors.append("Page 2 should have Accept with its text: %s" % [_names(talk)])
		if not _on_safe(talk):
			_errors.append("Page 2 opened on %s" % talk.get_viewport().gui_get_focus_owner())
		# With no plain choice on the page, it is Back.
		for button: Button in talk._stops:
			button.remove_meta(&"safe")
		if talk._safe_stop().get_meta(&"stop", "") != Talk.BACK:
			_errors.append("A page with no plain choice should rest on Back")
		_press(talk, Talk.BACK)
		if _offer_words(talk) != 0 or talk.get_viewport().gui_get_focus_owner().get_meta(&"stop", "") != Talk.MORE:
			_errors.append("Back should return to More and take the offer text away")
		talk.free()
		return "\n".join(_errors))


func _offer_in_view(talk: ConversationUI) -> bool:
	var view: Rect2 = talk._scroll.get_global_rect().grow(1)
	var first: Rect2 = talk._offer_labels[0].get_global_rect()
	var last: Rect2 = talk._offer_labels[-1].get_global_rect()
	return first.position.y >= view.position.y and first.end.y <= view.end.y \
		and (last.end.y <= view.end.y or last.end.y - first.position.y > talk._scroll.size.y)


func test_offer_text_in_view_after_a_long_answer() -> String:
	_errors.clear()
	return await _helper._with_state(func() -> String:
		var sizes := Sizes.new()
		for scale: float in GameSettings.TEXT_SIZES:
			var view := SubViewport.new()
			view.size = Vector2i(1280, 720)
			view.size_2d_override = Vector2i(Vector2(view.size) / scale)
			view.size_2d_override_stretch = true
			_helper._tree().root.add_child(view)
			_stage()
			var talk: ConversationUI = _talk("bram", view)
			await sizes._frames()
			if not _offer_in_view(talk):
				_errors.append("Offer out of view on opening at %s" % scale)
			talk._act(func() -> String: return "", "A long answer. ".repeat(80))
			await sizes._frames()
			if not _offer_in_view(talk):
				_errors.append("Offer out of view after the answer at %s" % scale)
			talk._scroll.scroll_vertical = 0
			await sizes._frames()
			if _offer_in_view(talk):
				_errors.append("This check needs an answer that hides the offer at %s" % scale)
			_helper._find_button(talk, "Accept").grab_focus()
			await sizes._frames()
			if not _offer_in_view(talk):
				_errors.append("Offer out of view with the focus on Accept at %s" % scale)
			# A farm change redraws the page: the player's own scrolling stays.
			talk._scroll.scroll_vertical = 0
			talk._refresh()
			await sizes._frames()
			var held: Control = view.gui_get_focus_owner()
			if held == null or held.get_meta(&"stop", "") != "Accept":
				_errors.append("The redraw should leave the focus on Accept at %s" % scale)
			if talk._scroll.scroll_vertical != 0:
				_errors.append("A redraw scrolled the text away from the player at %s" % scale)
			view.free()
		return "\n".join(_errors))


func test_emptied_second_gift_page_goes_back_one() -> String:
	_errors.clear()
	return await _helper._with_state(func() -> String:
		var talk: ConversationUI = _talk("lin")
		var held: Dictionary = GameState.dishes_held.duplicate(true)
		GameState.dishes_held[GameState.local_player_id] = {}
		for id: String in Cooking.recipe_ids().slice(0, 4):
			GameState.dishes_held[GameState.local_player_id][id] = 1
		for id: String in GameState.crop_ids():
			GameState.harvest_bin.append({"crop_id": id, "in_spec": true})
		if Talk.GIFT not in _names(talk):
			_press(talk, Talk.MORE)
		var root: Array = talk._path.duplicate()
		_press(talk, Talk.GIFT)
		if Talk.MORE not in _names(talk):
			_errors.append("Need a second gift page for this check %s %s" % [talk._path, _names(talk)])
		else:
			_press(talk, Talk.MORE)
			var on: Array = talk._path.duplicate()
			GameState.harvest_bin.assign([{"crop_id": "lensberry", "in_spec": true}])
			GameState.dishes_held[GameState.local_player_id] = {}
			talk._refresh()
			if talk._path != on.slice(0, on.size() - 1) or Talk.GIFT not in talk._path:
				_errors.append("An emptied page 2 should go back one page: %s from %s (root %s)" % [talk._path, on, root])
			var focused: Control = talk.get_viewport().gui_get_focus_owner()
			if focused == null or focused.get_meta(&"stop", "") != Talk.BACK:
				_errors.append("An emptied page 2 should rest on Back, not %s" % focused)
		talk.free()
		GameState.dishes_held.assign(held)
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
		var extras: Array[VerbPrompt] = [farm._fuel_prompt, farm._calibrate_prompt, farm._setup_prompt, farm._dip_prompt]
		for i: int in extras.size():
			if i == 1:
				GameState.rover_fuel[rid] = RoverFuel.CAN_L
				farm._use_fuel_gauge(&"dip_fuel_tank")
			if i == 2:
				farm._use_fuel_gauge(&"calibrate_fuel_gauge")
			if i == 3:
				GameState.wheel_meters = 0
			farm._update_verb_prompt(100)
			if not farm._verb_prompt.visible or not extras[i].visible or extras.filter(func(p: VerbPrompt) -> bool: return p.visible).size() != 1:
				return "Prompt priority or count at step %d" % i
		farm._update_verb_prompt(1599)
		if not "+2 more" in farm._dip_prompt.text:
			return "Expanded early or wrong count."
		farm._update_verb_prompt(1600)
		if farm._dip_prompt.text.contains("\n") or not ("+2 more [%s]" % Controls.prompt(&"open_actions")) in farm._dip_prompt.text:
			return "Standing still must not add prompts: " + farm._dip_prompt.text
		for action: StringName in [&"wheel_service", &"fuel_can"]:
			if not ActionsMenuUI.ENTRIES.any(func(row: Dictionary) -> bool: return row.action == action):
				return "Not in the actions menu: " + action
		errand._stand(farm, Vector3(-21.9, 0.05, 0))
		farm._update_verb_prompt(1700)
		if not "+2 more" in farm._dip_prompt.text:
			return "Moving changed the count."
		var main_rect: Rect2 = farm._verb_prompt.get_rect()
		farm._update_verb_prompt(3400)
		if farm._dip_prompt.get_rect().intersects(main_rect) and farm._verb_prompt.visible:
			return "The offer covers the main prompt."
		# On a pad the menu path can spell the verb out: the first line must not say it twice.
		var shown: Array = [Controls.last_device, Controls.pad_present_override]
		Controls.pad_present_override = true
		Controls.last_device = Controls.Device.PAD
		Controls.reset_shown()
		errand._stand(farm, Vector3(-21.8, 0.05, 0))
		var bad: String = ""
		for at: int in [4000, 4100, 5800]:
			farm._update_verb_prompt(at)
			var prompt: VerbPrompt = farm._dip_prompt
			var verb_line: String = VerbPrompt.text_for(prompt._shown_verb, prompt._shown_action)
			if not prompt.visible or not prompt.text.begins_with(verb_line) or prompt.text.split("\n")[0].to_lower().count(prompt._shown_verb.to_lower()) > 1 or not prompt.text.contains("more"):
				bad = "Pad prompt repeats its first verb: '%s'" % prompt.text
				break
		Controls.last_device = shown[0]
		Controls.pad_present_override = shown[1]
		Controls.reset_shown()
		if bad != "":
			return bad
		farm._update_verb_prompt(5300)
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


## On a short view the offer keeps off the main verb too.
func test_low_offer_stays_off_the_main_verb() -> String:
	var errand := preload("res://tests/test_earn_tractor.gd").new()
	return errand._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var rid: String = GameState.ROVER
		GameState.rover_grades.clear()
		GameState.rover_cans[rid] = RoverFuel.CAN_L
		GameState.rover_fuel[rid] = RoverFuel.CAN_L
		GameState.wheel_meters = 0
		farm._world_camera.look_at_from_position(Vector3(-10, 14, 10), Vector3(-19, 0, 0))
		errand._stand(farm, Vector3(-22, 0.05, 0))
		var counting := CountingPrompt.new()
		counting.floor_px = farm._dip_prompt.floor_px
		farm._dip_prompt.get_parent().add_child(counting)
		farm._dip_prompt = counting
		farm._update_verb_prompt(100)
		farm._update_verb_prompt(1700)
		if not counting.visible or counting.text.contains("\n"):
			return "One offer, never the list: " + counting.text
		farm._world_view.set_anchors_preset(Control.PRESET_TOP_LEFT)
		# Prompts also keep off the tools at the foot of the view (slice 784): the same room above them.
		farm._world_view.size = Vector2(900, 300 + FarmToolbar.HEIGHT)
		counting.calls = 0
		farm._update_verb_prompt(1800)
		var main: Rect2 = farm._verb_prompt.get_rect()
		if not farm._verb_prompt.visible or not counting.visible:
			return "Both prompts should show."
		if counting.text.contains("\n") or not "+2 more" in counting.text:
			return "The offer should be one line on a short view: %s at %s, main %s" % [counting.text, counting.get_rect(), main]
		if main.intersects(counting.get_rect()):
			return "The folded line covers the main verb: %s on %s" % [counting.get_rect(), main]
		return "" if counting.calls <= 2 else "The prompt was placed %d times in one frame." % counting.calls)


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
