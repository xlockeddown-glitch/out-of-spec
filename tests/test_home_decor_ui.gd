extends RefCounted
## The page where a tarantula's home is decorated (HomeDecorUI), by key, controller and finger, at every
## size, and the ways to it in the dome.

const StateHelper = preload("res://tests/test_planboard_kestrel_ui.gd")
const CloseupTest = preload("res://tests/test_tank_closeup.gd")
const Click: GDScript = preload("res://tests/helpers/click.gd")
const SENTINEL := "cobalt_sentinel"
const WEAVER := "crystal_weaver"


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _frames(count: int = 3) -> void:
	for i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


## Opens the page for `tank` on a farm with 100 CR and every kind of home. `check` gets the page.
func _with_page(tank: String, check: Callable) -> String:
	return await StateHelper.new()._with_state(func() -> String:
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		GameState.gem_state.erase(HomeDecor.KEY)
		GameState.credits = 100
		for id: String in [SENTINEL, WEAVER, "mexican_redknee"]:
			if String(GameState.dome_species_id) != id:
				GameState.catch_species(id)
		var page: HomeDecorUI = HomeDecorUI.open(_root(), tank)
		if page == null:
			return "No page opened."
		await _frames()
		var problem: String = await check.call(page)
		if is_instance_valid(page):
			page.free()
		return problem)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		_root().push_input(event)
	await _frames()


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		event.pressure = 1.0 if pressed else 0.0
		_root().push_input(event)
	await _frames()


func _finger(control: Control) -> void:
	var at: Vector2 = control.get_global_transform_with_canvas() * (control.size / 2.0)
	Click.half(at, true)
	Click.half(at, false)
	await _frames()


func _tile(page: HomeDecorUI, id: String) -> Button:
	for tile: HomeDecorUI.Tile in page._tiles:
		if tile.id == id:
			return tile
	return null


func test_keys_and_controller_buy_and_place_a_mushroom() -> String:
	for pad: bool in [false, true]:
		var problem: String = await _with_page("mexican_redknee", func(page: HomeDecorUI) -> String:
			var go: Callable = func(key: Key, button: JoyButton) -> void:
				if pad:
					await _pad(button)
				else:
					await _key(key)
			if _root().gui_get_focus_owner() != _tile(page, ""):
				return "The page must begin at what is in the home now."
			await go.call(KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
			if page.marked != "mushroom" or page._home.get_node_or_null(HomeDress.NODE % "hide") == null:
				return "The mushroom is not shown in the home: '%s'." % page.marked
			if GameState.gem_state.has(HomeDecor.KEY):
				return "Only looking changed the farm."
			await go.call(KEY_ENTER, JOY_BUTTON_A)
			if GameState.credits != 100 or _root().gui_get_focus_owner() != page._main:
				return "One press must only go to the key that buys."
			await go.call(KEY_ENTER, JOY_BUTTON_A)
			if GameState.credits != 70 or HomeDecor.picks(GameState, "mexican_redknee") != {"hide": "mushroom"}:
				return "Not bought and placed: %d CR, %s" % [GameState.credits, HomeDecor.picks(GameState, "mexican_redknee")]
			if _root().gui_get_focus_owner() != _tile(page, "mushroom"):
				return "The focus is lost after the key turns off."
			await go.call(KEY_UP, JOY_BUTTON_DPAD_UP)
			await go.call(KEY_UP, JOY_BUTTON_DPAD_UP)
			await go.call(KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
			await go.call(KEY_ENTER, JOY_BUTTON_A)
			if page.kind != "plants":
				return "The arrows don't reach the plants: " + page.kind
			await go.call(KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
			await go.call(KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
			await go.call(KEY_ENTER, JOY_BUTTON_A)
			if HomeDecor.picks(GameState, "mexican_redknee").get("plants") != "potted":
				return "One press must put in plants the farm has."
			await go.call(KEY_ESCAPE, JOY_BUTTON_B)
			return "" if not is_instance_valid(page) or page.is_queued_for_deletion() else "It does not close.")
		if problem != "":
			return ("Controller: " if pad else "Keys: ") + problem
	return ""


func test_a_finger_reaches_all_of_it_at_every_size() -> String:
	var root: Window = _root()
	var held: Array = [root.size, root.content_scale_factor, root.content_scale_size]
	var bad: Array[String] = []
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		for words: float in GameSettings.TEXT_SIZES:
			root.size = size
			root.content_scale_size = GameSettings.units_for(size)
			root.content_scale_factor = words
			await _frames()
			for tank: String in [SENTINEL, WEAVER, "mexican_redknee"]:
				var problem: String = await _with_page(tank, func(page: HomeDecorUI) -> String:
					var screen: Rect2 = root.get_visible_rect()
					var to_pixels: float = root.get_final_transform().get_scale().x
					for kind: String in HomeDecor.kinds():
						await _finger(page._tabs[kind])
						if page.kind != kind:
							return "The %s tab does not open." % kind
						var all: Array = page._tiles + [page._main, page._close, page._about, page._money] + page._tabs.values()
						for control: Control in all:
							var on: Rect2 = control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
							if not screen.grow(1.0).encloses(on):
								return "%s is cut off: %s of %s" % [control.name, on, screen]
							if control is Button and size.y < 700 and on.size.y * to_pixels < PhoneZoom.KEY - 0.5:
								return "%s is only %.0f px high." % [control.name, on.size.y * to_pixels]
						for tile: HomeDecorUI.Tile in page._tiles:
							if tile.words.get_minimum_size().x > tile.size.x - 8.0:
								return "The words on %s are wider than it." % tile.name
							await _finger(tile)
							if page.marked != tile.id:
								return "A press on %s does not choose it." % tile.name
							if page._about.get_line_count() * page._about.get_line_height() > page._about.size.y + 1.0:
								return "The words about %s are cut off." % tile.name
					await _finger(page._close)
					return "" if not is_instance_valid(page) or page.is_queued_for_deletion() else "CLOSE does not close it.")
				if problem != "":
					bad.append("%s, words %s, %s: %s" % [size, words, tank, problem])
	root.size = held[0]
	root.content_scale_factor = held[1]
	root.content_scale_size = held[2]
	return "" if bad.is_empty() else "; ".join(bad.slice(0, 4))


func test_the_page_tells_prices_and_ways_plainly() -> String:
	return await _with_page(SENTINEL, func(page: HomeDecorUI) -> String:
		GameState.credits = 5
		page.mark("teapot")
		if not page._main.disabled or page._about.text != "This costs 40 CR. You have 5 CR.":
			return "Too dear: " + page._about.text
		page.show_kind("plants")
		page.mark("blossoms")
		if page._main.text != HomeDecorUI.NOT_YET or not page._main.disabled or not page._about.text.contains("25"):
			return "Not yet: %s, %s" % [page._main.text, page._about.text]
		page.show_kind("soil")
		GameState.tank_substrates[SENTINEL] = "frontier_moss"
		page.mark("bark")
		if not page._about.text.contains(HomeDecorUI.BED_STAYS):
			return "It does not say that her care bed stays."
		# The other player's change shows at once, and the page ends when her home does.
		HomeDecor.put(GameState, SENTINEL, "soil", "bark")
		if not page._main.disabled or page._main.text != HomeDecorUI.IN_HERE:
			return "The other player's choice is not shown."
		GameState.enclosures.erase(SENTINEL)
		GameState.enclosures_changed.emit()
		return "" if page.is_queued_for_deletion() else "The page stays when nobody lives there.")


func test_the_dome_opens_it_and_shows_the_change() -> String:
	var dome := CloseupTest.new()
	return await dome._in_dome(func() -> String:
		GameState.gem_state.erase(HomeDecor.KEY)
		GameState.substrate_stock = {}
		var look: TankCloseup = dome._look
		dome._dome.find_child("RedkneeTank", true, false).get_node("Inspect").activate()
		await dome._settle()
		if not look._decorate.visible or look.home_shown() != "mexican_redknee":
			return "No DECORATE key at the redknee's home: '%s'." % look.home_shown()
		look._decorate.pressed.emit()
		await _frames()
		if look._page == null or look._page.tank != "mexican_redknee" or look._decorate.visible:
			return "The key does not open her page."
		if HomeDecorUI.open(_root(), SENTINEL) != null:
			return "A second page opened over it."
		var problem: String = await FarmCommands.request(&"set_home_piece", ["mexican_redknee", "hide", "clay_pot"])
		if problem != "" or dome._dome.find_child("RedkneeTank", true, false).find_child(HomeDress.NODE % "hide", true, false) == null:
			return "The home in the dome did not change. " + problem
		look._page.close()
		await dome._settle()
		if not look.is_away() or not look._decorate.visible:
			return "The closer look must go on after the page."
		look.leave()
		if look._decorate.visible:
			return "The key stays after the closer look."
		# With a care bed in stock its own panel opens instead, and has a key to the page.
		GameState.substrate_stock = {"frontier_moss": 1}
		dome._dome._sentinel_click.activate()
		await dome._settle()
		var panel: SubstratePanel = dome._dome._substrates
		if not panel.visible:
			return "The care bed's panel did not open."
		panel._decorate.pressed.emit()
		await _frames()
		if panel.visible or look._page == null or look._page.tank != SENTINEL:
			return "Its key does not open the page."
		look._page.close()
		await _frames()
		return "")
