extends RefCounted
## Kestrel's Long List panel: BUY takes two presses, a poor farm sees what is to go, a bought piece
## is handed to build mode, and the gamepad never comes to rest on something that spends.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `body` with an open list on a farm that has 100,000 CR and no showpieces.
func _open(body: Callable) -> String:
	var held: bool = RoverController.input_blocked
	RoverController.input_blocked = false
	var holder := CanvasLayer.new()
	_tree().root.add_child(holder)
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.credits = 100000
		GameState.showpieces = {}
		GameState.structures = {}
		var list := LongListUI.new()
		holder.add_child(list)
		list.open()
		await _tree().process_frame
		return await body.call(list))
	holder.free()
	RoverController.input_blocked = held
	return problem


func test_buying_takes_two_presses() -> String:
	return await _open(func(list: LongListUI) -> String:
		list.pick("moon_clock")
		list._act.pressed.emit()
		if GameState.credits != 100000 or not list._act.text.begins_with("PRESS AGAIN") or not list._act.text.contains("8000"):
			return "The first press asks, with the price: '%s'." % list._act.text
		list.pick("fountain")
		if not list._act.text.begins_with("BUY"):
			return "Another pick takes the question back."
		list.pick("moon_clock")
		list._act.pressed.emit()
		list.step_back()
		if not list.visible or not list._act.text.begins_with("BUY"):
			return "Going back once takes the question back and stays."
		for i: int in 2:
			list._act.pressed.emit()
			await _tree().process_frame
		if not GameState.showpieces.has("moon_clock") or GameState.credits != 92000 or list._act.text != "PUT IT UP":
			return "The second press buys it: '%s', %d CR." % [list._act.text, GameState.credits]
		return "")


func test_a_poor_farm_is_told_what_is_to_go() -> String:
	return await _open(func(list: LongListUI) -> String:
		GameState.credits = 1400
		GameState.credits_changed.emit(1400)
		list.pick("farm_sign")
		if not list._act.disabled or not list._state.text.contains("100 CR to go"):
			return "1400 of 1500 CR: '%s', '%s'." % [list._act.text, list._state.text]
		GameState.credits = 1500
		GameState.credits_changed.emit(1500)
		return "" if not list._act.disabled else "The exact price is enough.")


func test_put_it_up_closes_and_hands_it_over() -> String:
	return await _open(func(list: LongListUI) -> String:
		var asked: Array[String] = []
		list.put_up.connect(func(id: String) -> void: asked.append(id))
		GameState.buy_showpiece("the_click", GameState.local_player_id)
		list.pick("the_click")
		list._act.pressed.emit()
		if asked != (["the_click"] as Array[String]) or list.visible or RoverController.input_blocked:
			return "It closes, gives the keys back and names the piece: %s." % [asked]
		GameState.structures = { Vector2i(3, 3): { "kind": "the_click", "rot": 0, "by": "" } }
		list.open()
		list.pick("the_click")
		return "" if list._act.disabled and list._act.text == "IT IS UP" else "One that stands can't go up twice: '%s'." % list._act.text)


## A friend spends the money, or buys the same piece, while this player is on BUY.
func test_a_friends_purchase_never_leaves_the_pad_on_a_buy() -> String:
	return await _open(func(list: LongListUI) -> String:
		list.pick("fountain")
		list._act.grab_focus()
		list._act.pressed.emit()
		GameState.buy_showpiece("fountain", "player_2")
		if list._armed or list._act.text.begins_with("PRESS"):
			return "A friend bought it: no question is left open."
		list.pick("moon_clock")
		list._act.grab_focus()
		GameState.credits = 10
		GameState.credits_changed.emit(10)
		var on: Control = _tree().root.gui_get_focus_owner()
		if on != list._rows["moon_clock"]:
			return "With BUY gone grey the pad goes to the row, went to %s." % on
		return "")


func test_the_key_opens_and_closes_it() -> String:
	return await _open(func(list: LongListUI) -> String:
		var press := InputEventAction.new()
		press.action = LongListUI.ACTION
		press.pressed = true
		list._unhandled_input(press)
		if list.visible:
			return "The key closes it."
		list._unhandled_input(press)
		if not list.visible or list._model == null:
			return "The key opens it, with a piece on the stand."
		var actions: Array = ActionsMenuUI.farm_actions()
		return "" if str(actions).contains("open_long_list") else "The actions menu must list it.")


func test_the_pads_button_does_not_cover_the_word_back() -> String:
	var held: Array = [Controls.last_device, Controls.pad_present_override]
	Controls.last_device = Controls.Device.PAD
	Controls.pad_present_override = true
	Controls.reset_shown()
	var problem: String = await _open(func(list: LongListUI) -> String:
		for i: int in 3:
			await _tree().process_frame
		var key: Button = list._close_button
		var badge: Label = key.get_node("PadGlyph")
		var wide: float = key.get_theme_font(&"font").get_string_size(key.text, HORIZONTAL_ALIGNMENT_LEFT, -1, key.get_theme_font_size(&"font_size")).x
		var starts: float = (key.size.x - wide) / 2
		if not badge.is_visible_in_tree() or badge.text != "B":
			return "On a pad the key wears B, got '%s'." % badge.text
		return "" if badge.get_rect().end.x < starts else "The badge ends at %s and the words start at %s." % [badge.get_rect().end.x, starts])
	Controls.last_device = held[0]
	Controls.pad_present_override = held[1]
	Controls.reset_shown()
	return problem
