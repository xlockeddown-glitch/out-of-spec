extends RefCounted
## The gifts page of Kestrel's Long List, and the tabs that lead to it.

const ListHelper: GDScript = preload("res://tests/test_long_list_ui.gd")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `body` with the list open on the gifts page of a farm with 100,000 CR that has given nothing.
func _open(body: Callable) -> String:
	return await ListHelper.new()._open(func(list: LongListUI) -> String:
		var kept: Dictionary = GameState.station_gifts
		GameState.station_gifts = {}
		var at: int = 1 + list._pages.find_custom(func(page: LongListPage) -> bool: return page is LongListGifts)
		list.turn_to(at)
		var said: String = await body.call(list, list._pages[at - 1] as LongListGifts)
		GameState.station_gifts = kept
		return said)


func test_giving_takes_two_presses_and_says_it_is_for_good() -> String:
	return await _open(func(list: LongListUI, page: LongListGifts) -> String:
		page.pick("market_clock")
		if not page._state.text.contains("Market Square") or not page._state.text.contains("can't be taken back"):
			return "Before any press it says where it goes and that it is for good: '%s'." % page._state.text
		page._act.pressed.emit()
		if GameState.credits != 100000 or not page._act.text.begins_with("PRESS AGAIN") or not page._act.text.contains("3500"):
			return "The first press asks, with the price: '%s'." % page._act.text
		page.pick("science_garden")
		page.pick("market_clock")
		if not page._act.text.begins_with("GIVE"):
			return "Another pick takes the question back."
		page._act.pressed.emit()
		list.step_back()
		if not list.visible or not page._act.text.begins_with("GIVE"):
			return "Going back once takes the question back and stays."
		for i: int in 2:
			page._act.pressed.emit()
			await _tree().process_frame
		if not GameState.station_gifts.has("market_clock") or GameState.credits != 96500 or not page._act.disabled or page._act.text != "GIVEN":
			return "The second press gives it: '%s', %d CR." % [page._act.text, GameState.credits]
		if list._funds.text != "%s CR" % SP811.integer(96500) or page._note.text != StationGifts.word("thanks"):
			return "The wallet and the thanks show: '%s', '%s'." % [list._funds.text, page._note.text]
		list.step_back()
		return "" if not list.visible else "With nothing half pressed BACK closes the list.")


func test_a_poor_farm_and_a_friend() -> String:
	return await _open(func(_list: LongListUI, page: LongListGifts) -> String:
		page.pick("east_shelter")
		page._act.grab_focus()
		page._act.pressed.emit()
		GameState.credits = 5900
		GameState.credits_changed.emit(5900)
		if not page._act.disabled or page._armed or not page._state.text.contains("100 CR to go"):
			return "A friend spent it: the question goes and it says what is to go: '%s'." % page._state.text
		if _tree().root.gui_get_focus_owner() != page._rows["east_shelter"]:
			return "With the button gone grey the pad goes to the row."
		GameState.credits = 6000
		GameState.credits_changed.emit(6000)
		page._act.pressed.emit()
		GameState.give_to_station("east_shelter", "player_2")
		return "" if page._act.text == "GIVEN" and not page._armed else "A friend gave it: '%s'." % page._act.text)


func test_the_tabs_turn_the_page() -> String:
	return await _open(func(list: LongListUI, page: LongListGifts) -> String:
		if not list._tabs.visible or list._yard.visible or not page.is_visible_in_tree():
			return "The gifts are up, and the tabs."
		(list._tabs.get_child(0) as Button).pressed.emit()
		if not list._yard.visible or page.visible or list._model == null or not list._rows.values().has(_tree().root.gui_get_focus_owner()):
			return "The first tab brings the yard back, with a piece on the stand and the pad on a row."
		list.turn_to(list._pages.find(page) + 1)
		list.close()
		list.open()
		return "" if page.is_visible_in_tree() and page._stand._shown != null else "It opens where it was left.")


## With a real pad: every row, the tabs and BACK can be reached from the gifts page.
func test_a_pad_walks_the_gifts_page() -> String:
	var pads: RefCounted = (load("res://tests/test_panel_pad.gd") as GDScript).new()
	return await pads._on_a_farm(func(holder: Node) -> String:
		var list := LongListUI.new()
		holder.add_child(list)
		list.open()
		list.turn_to(1 + list._pages.find_custom(func(page: LongListPage) -> bool: return page is LongListGifts))
		return await pads._reaches_all(list, "Gifts page"))


## The largest letters: every gift's page fits the screen, given or not.
func test_it_fits_at_the_largest_text() -> String:
	var text: RefCounted = (load("res://tests/test_text_size.gd") as GDScript).new()
	return await text._on_a_farm(GameSettings.TEXT_SIZES.back(), func(holder: Node) -> String:
		var list := LongListUI.new()
		holder.add_child(list)
		list.open()
		var page: LongListGifts = list._pages.filter(func(one: LongListPage) -> bool: return one is LongListGifts)[0]
		list.turn_to(list._pages.find(page) + 1)
		var kept: Dictionary = GameState.station_gifts
		var out: String = ""
		for given: bool in [false, true]:
			GameState.station_gifts = {}
			for id: String in StationGifts.ids():
				if given:
					GameState.station_gifts[id] = { "by": "player_2", "day": 12345, "farm": "" }
			for id: String in StationGifts.ids():
				page.pick(id)
				page.refresh()
				page._note.text = StationGifts.word("thanks")
				await text._frames(3)
				if text._outside(list) != "":
					out = "%s: %s" % [id, text._outside(list)]
		GameState.station_gifts = kept
		list.close()
		return out)
