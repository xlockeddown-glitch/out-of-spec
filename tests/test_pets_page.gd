extends RefCounted
## The page PETS of Kestrel's Long List: two presses to buy, calling a companion out, a poor farm, the
## gamepad, and every row at each text size.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const PanelPad: GDScript = preload("res://tests/test_panel_pad.gd")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Turns `list` to the page and gives it.
func _turn(list: LongListUI) -> PetsPage:
	for i: int in list._pages.size():
		if list._pages[i] is PetsPage:
			list.turn_to(i + 1)
			return list._pages[i]
	return null


## Runs `body` with the page open on a farm that has 100,000 CR and none of these.
func _open(body: Callable) -> String:
	var held: bool = RoverController.input_blocked
	RoverController.input_blocked = false
	var holder := CanvasLayer.new()
	_tree().root.add_child(holder)
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		var pets: Dictionary = GameState.player_pets
		var spiders: Dictionary = GameState.show_tarantulas
		GameState.credits = 100000
		GameState.player_pets = {}
		GameState.show_tarantulas = {}
		GameState.player_places[GameState.local_player_id] = [ZonePresence.FARM, 0]
		var list := LongListUI.new()
		holder.add_child(list)
		list.open()
		var page: PetsPage = _turn(list)
		await _tree().process_frame
		var said: String = "The list needs its page PETS." if page == null else str(await body.call(list, page))
		GameState.player_pets = pets
		GameState.show_tarantulas = spiders
		return said)
	holder.free()
	RoverController.input_blocked = held
	return problem


func test_buying_takes_two_presses() -> String:
	return await _open(func(list: LongListUI, page: PetsPage) -> String:
		page.pick("goliath_birdeater")
		page._act.pressed.emit()
		if GameState.credits != 100000 or not page._act.text.begins_with("PRESS AGAIN") or not page._act.text.contains("3400"):
			return "The first press asks, with the price: '%s'." % page._act.text
		page.pick("tortoise")
		if not page._act.text.begins_with("BUY"):
			return "Another pick takes the question back."
		page.pick("goliath_birdeater")
		page._act.pressed.emit()
		list.step_back()
		if not list.visible or not page._act.text.begins_with("BUY"):
			return "Going back once takes the question back and stays."
		for i: int in 2:
			page._act.pressed.emit()
			await _tree().process_frame
		if not GameState.show_tarantulas.has("goliath_birdeater") or GameState.credits != 96600 or not page._act.disabled:
			return "The second press buys her: '%s', %d CR." % [page._act.text, GameState.credits]
		list.step_back()
		return "" if not list.visible else "With nothing half pressed, back closes the list.")


func test_a_companion_is_called_out_and_sent_home() -> String:
	return await _open(func(_list: LongListUI, page: PetsPage) -> String:
		page.pick("two_rats")
		for i: int in 2:
			page._act.pressed.emit()
			await _tree().process_frame
		if page._act.text != "CALL OUT" or GameState.active_pet() != "":
			return "Bought, they wait to be called: '%s'." % page._act.text
		page._act.pressed.emit()
		await _tree().process_frame
		if GameState.active_pet() != "two_rats" or page._act.text != "SEND HOME" or not page._rows["two_rats"].text.contains("out"):
			return "One press calls them out: '%s'." % page._act.text
		page._act.pressed.emit()
		await _tree().process_frame
		return "" if GameState.active_pet() == "" and GameState.credits == 98500 else "And one sends them home, for nothing.")


func test_a_poor_farm_and_a_friend_who_was_faster() -> String:
	return await _open(func(_list: LongListUI, page: PetsPage) -> String:
		page.pick("gooty_sapphire")
		GameState.credits = 2900
		GameState.credits_changed.emit(2900)
		if not page._act.disabled or not page._state.text.contains("100 CR to go"):
			return "2900 of 3000 CR: '%s'." % page._state.text
		GameState.credits = 100000
		GameState.credits_changed.emit(100000)
		page._act.grab_focus()
		page._act.pressed.emit()
		GameState.buy_pet("gooty_sapphire", "player_2")
		if page._armed or not page._act.disabled:
			return "A friend bought her: no question is left open."
		return "" if _tree().root.gui_get_focus_owner() == page._rows["gooty_sapphire"] else "With the button grey the pad goes to the row.")


func test_the_pad_walks_the_page() -> String:
	return await _open(func(list: LongListUI, _page: PetsPage) -> String:
		return await PanelPad.new()._reaches_all(list, "The page PETS"))


## Every row, bought and not, with the question open and with a refusal under it.
func test_every_row_fits_at_each_text_size() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		var sizes: RefCounted = TextSize.new()
		var problem: String = await sizes._at(size, func() -> String:
			return await _open(func(list: LongListUI, page: PetsPage) -> String:
				for bought: bool in [false, true]:
					for id: String in SpecialPets.ids():
						if bought:
							GameState.buy_pet(id, GameState.local_player_id)
						page.pick(id)
						page._armed = not bought
						page.refresh()
						page._note.text = SpecialPets.line("short") % ["3400", "120"]
						await sizes._frames(2)
						var out: String = sizes._outside(list)
						if out != "":
							return "%s, bought %s: %s" % [id, bought, out]
				return ""))
		if problem != "":
			return "At %s: %s" % [size, problem]
	return ""


## The pets panel of somebody who has every pet there is: it scrolls to the last row.
func test_the_pets_panel_fits_with_every_pet() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		var sizes: RefCounted = TextSize.new()
		var problem: String = await sizes._on_a_farm(size, func(holder: Node) -> String:
			var kept: Dictionary = GameState.player_pets
			var owned: Dictionary = {}
			for row: Dictionary in DataManager.get_records(Pets.TABLE, "species"):
				owned[row["id"]] = "taming"
			GameState.player_pets = { GameState.local_player_id: { "owned": owned, "active": "curlyhair", "help": true, "days": {} } }
			var panel := PetsUI.new()
			holder.add_child(panel)
			var press := InputEventAction.new()
			press.action = &"open_pets"
			press.pressed = true
			panel._input(press)
			await sizes._frames()
			var said: String = "The panel must open." if not panel.visible else sizes._outside(panel)
			var last: Button = panel._rows.get_child(panel._rows.get_child_count() - 1)
			last.grab_focus()
			await sizes._frames(2)
			if said == "" and not panel._scroll.get_global_rect().grow(1.0).encloses(last.get_global_rect()):
				said = "The last row, %s, must scroll into sight." % last.text
			GameState.player_pets = kept
			return said)
		if problem != "":
			return "At %s: %s" % [size, problem]
	return ""
