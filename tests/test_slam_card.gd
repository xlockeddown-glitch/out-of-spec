extends RefCounted
## Slice 428. The town supplies the first encounter. Stand-ins from the farm let us
## exercise a crowd without giving any of the signs or future residents a card.

const Town := preload("res://tests/test_hullabaloo_town.gd")
const Wide := preload("res://tests/test_wide_screens.gd")
const ME := "player_1"
const FRIEND := "player_2"


class Listener extends Node:
	var presses: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_pressed() and not event.is_echo():
			presses += 1


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _local(check: Callable) -> String:
	var path: String = GameSettings.path
	var player: String = GameState.local_player_id
	var scale: float = _tree().root.content_scale_factor
	GameSettings.path = "user://test_slam_cards.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	GameState.local_player_id = ME
	var problem: Variant = await check.call()
	GameState.local_player_id = player
	_tree().root.content_scale_factor = scale
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = path
	GameSettings.reset()
	return problem if problem is String else "The check did not finish."


func _with_card(check: Callable) -> String:
	return await _local(func() -> String:
		var layer := CanvasLayer.new()
		_tree().root.add_child(layer)
		var card := SlamCard.new()
		layer.add_child(card)
		var problem: Variant = await check.call(card)
		layer.free()
		return problem if problem is String else "The card check did not finish.")


func _bunting() -> Dictionary:
	return DataManager.get_record(&"slam_cards", Hullabaloo.BUNTING, "cards")


func _stand_in(id: String) -> Dictionary:
	return {"id": id, "name": NpcFigure.NAMES[id].to_upper(), "line": "Known for: standing in."}


func test_only_the_resident_gets_a_card_at_six_meters() -> String:
	return await _local(func() -> String:
		return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
			var card: SlamCard = hub.slam_card
			# The walking billboard can be within hailing distance of the Field House.
			GameSettings.mark_slam_card_seen(GameState.local_player_id, BigLoud.CARD_ID)
			# Pru works beside its window. test_knob_ui.gd checks her own card.
			GameSettings.mark_slam_card_seen(GameState.local_player_id, Hullabaloo.PRU)
			for key: String in ["Goat", "Gantry", "FieldHouse"]:
				hub.walker.global_position = hub._spots()[key]
				hub._process(0.0)
				if card.visible:
					return "%s is not a person." % key
			hub.walker.global_position = hub.bunting.global_position + Vector3.RIGHT * 6.1
			hub._process(0.0)
			if card.visible:
				return "Too far away."
			hub.walker.global_position = hub.bunting.global_position + Vector3.RIGHT * 5.9
			hub._process(0.0)
			if not card.visible or card._headline.text != "BUNTING OKAFOR-LUND" or card._line.text != "Known for: noise.":
				return "Bunting didn't get the right introduction."
			var view := card._portrait.get_child(0) as SubViewport
			if not view.transparent_bg or not view.own_world_3d:
				return "The cut-out needs a transparent studio."
			var person := view.get_child(0) as NpcFigure
			if person.npc_id != hub.bunting.npc_id or person == hub.bunting or person.has_node("NameTag") or person.has_node("MoodIcon"):
				return "The portrait must be a fresh copy without billboards."
			return ""))


func test_one_per_person_and_player_across_settings_restarts() -> String:
	return await _with_card(func(card: SlamCard) -> String:
		card.offer(_bunting())
		if not card.visible:
			return "Missing first meeting."
		card._process(2.5)
		card.offer(_bunting())
		if card.visible:
			return "Repeated the introduction."
		card.offer(_stand_in("lin"))
		if not card.visible:
			return "A different person should get an introduction."
		card._process(2.5)
		GameSettings.reset()
		card.offer(_bunting())
		card.offer(_stand_in("lin"))
		if card.visible or not card._waiting.is_empty():
			return "Forgot a meeting on restart."
		GameState.local_player_id = FRIEND
		card.offer(_bunting())
		return "" if card.visible else "One player saw another player's history.")


func test_bad_seen_lists_and_entries_are_ignored() -> String:
	return await _local(func() -> String:
		var file := ConfigFile.new()
		file.set_value("slam_cards", ME, ["bunting", 1, false, "ghost", "bunting", ""])
		file.set_value("slam_cards", FRIEND, "bunting")
		file.save(GameSettings.path)
		GameSettings.reset()
		if GameSettings.seen_slam_cards(ME) != ["bunting"] or not GameSettings.seen_slam_cards(FRIEND).is_empty():
			return "Bad settings should neither hide a meeting nor lose a valid one."
		return "")


func test_only_one_waits_and_only_shown_cards_count() -> String:
	return await _with_card(func(card: SlamCard) -> String:
		card.offer(_bunting())
		card.offer(_bunting())
		card.offer(_stand_in("lin"))
		card.offer(_stand_in("bram"))
		if GameSettings.seen_slam_cards(ME) != ["bunting"] or card._headline.text != _bunting()["name"]:
			return "A waiting card replaced the current one or counted too early."
		card._process(2.5)
		if not card.visible or card._headline.text != "DR. LIN":
			return "The first waiting card did not follow Bunting."
		card._process(2.5)
		if card.visible or GameSettings.seen_slam_cards(ME).has("bram"):
			return "A third card got through."
		return "")


func test_modal_blocks_and_dismisses() -> String:
	return await _with_card(func(card: SlamCard) -> String:
		var panel := Control.new()
		panel.add_to_group(QuestsUI.MODAL_GROUP)
		card.get_parent().add_child(panel)
		card.offer(_bunting())
		card._process(0.2)
		if card.visible or not GameSettings.seen_slam_cards(ME).is_empty():
			return "A panel hid a first meeting."
		panel.hide()
		card._process(0.1)
		if not card.visible:
			return "The meeting was lost."
		panel.show()
		card._process(0.1)
		if card.visible:
			return "The card stayed over a panel."
		panel.hide()
		card._process(0.1)
		return "" if not card.visible else "The dismissed card came back.")


func test_key_and_pad_skip_without_taking_the_press() -> String:
	return await _with_card(func(card: SlamCard) -> String:
		var listener := Listener.new()
		card.get_parent().add_child(listener)
		var key := InputEventKey.new()
		key.keycode = KEY_F12
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_LEFT_SHOULDER
		for event: InputEvent in [key, pad]:
			var record: Dictionary = _bunting() if event == key else _stand_in("lin")
			card.offer(record)
			_tree().root.push_input(event)
			if not card.visible:
				return "A release skipped the card."
			var before: int = listener.presses
			event.pressed = true
			_tree().root.push_input(event)
			if card.visible or listener.presses != before + 1:
				return "The press must skip and reach gameplay."
			if not card.find_children("*", "SubViewport", true, false).is_empty():
				return "The portrait's little view stayed behind."
			GameSettings.reset()
			if not GameSettings.seen_slam_cards(ME).has(record["id"]):
				return "A skip was forgotten."
		return "")


func test_walking_on_leaves_the_card_up() -> String:
	return await _with_card(func(card: SlamCard) -> String:
		var listener := Listener.new()
		card.get_parent().add_child(listener)
		card.offer(_bunting())
		for action: StringName in SlamCard.WALKING:
			var tried: int = 0
			# A key the player picks later counts as well as the ones the game starts with.
			var picked := InputEventKey.new()
			picked.keycode = KEY_F11
			InputMap.action_add_event(action, picked)
			var events: Array[InputEvent] = InputMap.action_get_events(action)
			for event: InputEvent in events:
				if not (event is InputEventKey or event is InputEventJoypadButton):
					continue
				var press: InputEvent = event.duplicate()
				var before: int = listener.presses
				press.pressed = true
				_tree().root.push_input(press)
				var heard: bool = listener.presses == before + 1
				press.pressed = false
				_tree().root.push_input(press)
				tried += 1
				if not card.visible or not heard:
					InputMap.action_erase_event(action, picked)
					return "%s took the card away." % action if heard else "%s never reached the game." % action
			InputMap.action_erase_event(action, picked)
			if tried < 2:
				return "Setup: %s has no key or button." % action
		return "")


func test_slam_moves_then_stays_for_the_reading() -> String:
	return await _with_card(func(card: SlamCard) -> String:
		card.offer(_bunting())
		var start: Vector2 = card.position
		card._process(0.35)
		if start.x >= card.position.x or is_zero_approx(card.rotation):
			return "The comic card didn't arrive tilted from the side."
		var landed: Vector2 = card.position
		card._process(2.0)
		if not card.visible or not card.position.is_equal_approx(landed):
			return "The card should stay still to read."
		card._process(0.1)
		return "" if not card.visible else "The card outstayed 2.4 s.")


func test_off_and_reduced_effects_fade_in_place() -> String:
	for reduced: bool in [true, false]:
		var problem: String = await _with_card(func(card: SlamCard) -> String:
			GameSettings.set_comic_look(ComicLook.Level.FULL if reduced else ComicLook.Level.OFF)
			GameSettings.set_reduced_effects(reduced)
			card.offer(_bunting())
			var start: Transform2D = card.get_transform()
			card._process(0.08)
			var early: float = card.modulate.a
			card._process(0.12)
			if not card.get_transform().is_equal_approx(start) or not is_zero_approx(card.rotation) or early >= card.modulate.a:
				return "The plain card must fade in without movement."
			card._process(0.95)
			if not card.visible or card.modulate.a >= 1.0 or not card.get_transform().is_equal_approx(start):
				return "The plain card must fade out in place."
			card._process(0.1)
			return "" if not card.visible else "The fade outstayed 1.2 s.")
		if problem != "":
			return problem
	return ""


func test_meeting_does_not_change_the_farm_file() -> String:
	return await _with_card(func(card: SlamCard) -> String:
		var before: Dictionary = SaveGame.snapshot().duplicate(true)
		card.offer(_bunting())
		var after: Dictionary = SaveGame.snapshot()
		if not card.visible or before != after or JSON.stringify(after).contains("slam_card"):
			return "A local introduction changed the farm file."
		return "")


func test_every_card_names_someone_in_town_or_waits_for_later() -> String:
	return await _local(func() -> String:
		return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
			var records: Array = DataManager.get_value(&"slam_cards", "cards", [])
			if records.is_empty() or records.size() != DataManager.get_records(&"slam_cards", "cards").size():
				return "A card is missing or could not be indexed."
			for record: Dictionary in records:
				if record.get("later", false):
					hub.slam_card.offer(record)
					if hub.slam_card.visible:
						return "A future resident appeared early."
				elif record["id"] == BigLoud.CARD_ID:
					if hub.big_loud == null or record["name"] != BigLoud.CARD_ID.to_upper().replace("_", " "):
						return "BIG LOUD's card has no walking billboard in town."
				else:
					var person: NpcFigure = hub.people.get(record["id"])
					if person == null:
						return "%s has no such figure in town." % record["name"]
					# The plate may carry a short form of the name: every word of it is in the full name.
					var full: PackedStringArray = NpcFigure.NAMES[record["id"]].to_upper().replace("“", "").replace("”", "").split(" ")
					for word: String in str(record["name"]).split(" "):
						if word not in full:
							return "%s on the card is not in the name of %s." % [record["name"], record["id"]]
			return ""))


func _fit_problem(card: SlamCard, record: Dictionary) -> String:
	card._set_words(record)
	var plate := Rect2(Vector2.ZERO, card.size)
	for words: Label in [card._headline, card._line]:
		if words.text.is_empty() or words.text.contains(PlayerText.TAG) or words.get_line_count() != 1:
			return "Expected one clean line, got '%s'." % words.text
		var font: Font = words.get_theme_font(&"font")
		for i: int in words.text.length():
			if not font.has_char(words.text.unicode_at(i)):
				return "The font lacks '%s'." % words.text[i]
		if not plate.encloses(words.get_rect()) or not words.get_rect().size.is_equal_approx(words.get_combined_minimum_size()):
			return "The plate clips '%s' at %s." % [words.text, words.get_rect()]
		var drawn: Rect2 = words.get_global_transform() * Rect2(Vector2.ZERO, words.size)
		if not card.get_viewport_rect().encloses(drawn):
			return "'%s' runs off screen." % words.text
	if card._headline.get_rect().intersects(card._line.get_rect()):
		return "The name covers the line."
	return ""


func test_all_words_fit_and_clicks_pass_at_large_text() -> String:
	return await Wide.new()._shaped(Vector2i(1280, 720), func() -> String:
		for plain: bool in [false, true]:
			var problem: String = await _with_card(func(card: SlamCard) -> String:
				GameSettings.set_text_size(1.25)
				GameSettings.set_reduced_effects(plain)
				card.offer(_bunting())
				card._process(0.4)
				if not card.visible or card.mouse_filter != Control.MOUSE_FILTER_IGNORE:
					return "Expected a click-through card."
				for control: Control in card.find_children("*", "Control", true, false):
					if control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
						return "%s takes clicks." % control.name
				for record: Dictionary in DataManager.get_records(&"slam_cards", "cards"):
					var issue: String = _fit_problem(card, record)
					if issue != "":
						return issue
				return "")
			if problem != "":
				return problem
		return "")
