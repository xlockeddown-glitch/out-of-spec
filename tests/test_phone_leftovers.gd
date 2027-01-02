extends RefCounted
## Slice 1291: the last pages and words that did not fit a phone held sideways (844x390). Each check
## reads the sizes on the glass, after PhoneZoom has made the page larger.

const Readable: GDScript = preload("res://tests/test_phone_readable.gd")
const Stones: GDScript = preload("res://tests/test_knock_stones.gd")
const Dome: GDScript = preload("res://tests/test_tank_closeup.gd")
const PHONE := Vector2i(844, 390)
const KEY_PX: float = 48.0
const WORDS_PX: float = 12.0


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _frames(count: int) -> void:
	for i: int in count:
		await _root().get_tree().process_frame


func _px(it: Control) -> Rect2:
	return _root().get_stretch_transform() * it.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, it.size)


func _letters_px(it: Control) -> float:
	return it.get_theme_font_size(&"font_size") * (_root().get_stretch_transform() * it.get_global_transform_with_canvas()).get_scale().y


## What is wrong with these keys on the glass: cut off, too low for a finger, or words too small.
func _bad_keys(keys: Array) -> String:
	var screen := Rect2(Vector2.ZERO, Vector2(_root().size)).grow(0.5)
	for key: Button in keys:
		var box: Rect2 = _px(key)
		if not key.is_visible_in_tree():
			return "%s does not show." % key.text
		if not screen.encloses(box):
			return "%s is not whole on the screen: %s." % [key.text, box]
		if minf(box.size.x, box.size.y) < KEY_PX - 0.5:
			return "%s is too small for a finger: %s." % [key.text, box.size]
		if key.text != "" and _letters_px(key) < WORDS_PX - 0.1:
			return "%s has letters of %.1f px." % [key.text, _letters_px(key)]
	return ""


func _no_scrolling(zoom: PhoneZoom) -> String:
	return "The page must not need the scroll keys." if zoom._keys.visible else ""


func test_the_knock_stone_is_whole_on_a_phone() -> String:
	var help = Readable.new()
	return await help._on_a_phone(func(zoom: PhoneZoom) -> String:
		return await Stones.new()._on_site(func() -> String:
			var page := KnockUI.new()
			_root().add_child(page)
			page.set_process(false)
			page.start(0, 7)
			await _frames(40)
			# A bump the stone does not have stays hidden.
			var keys: Array = page._keys.filter(func(it: Button) -> bool: return it.visible)
			var said: String = "Setup: the stone must show its bumps." if keys.size() < 2 else _no_scrolling(zoom)
			keys.append_array([page._wedge, page._back])
			if said == "":
				said = _bad_keys(keys)
			for note: Label in page._notes:
				if said == "" and note.is_visible_in_tree() and _letters_px(note) < WORDS_PX:
					said = "The ring's words are %.1f px." % _letters_px(note)
			# The largest text: the page is made to fit exactly, and shows no scroll keys.
			_root().content_scale_factor = 1.25
			await _frames(40)
			if said == "":
				said = _no_scrolling(zoom)
			_root().content_scale_factor = 1.0
			page.close()
			await _frames(3)
			return said))


func test_the_rabbit_crossing_is_whole_on_a_phone() -> String:
	var help = Readable.new()
	return await help._on_a_phone(func(zoom: PhoneZoom) -> String:
		var held: Array = [GameClock.elapsed_days, GameClock.paused, GameClock._host_days, GameClock._host_limit]
		GameState.new_farm()
		GameState.gem_state.erase(ShownFirst.KEY)
		GameState.set_world_seed(384)
		FarmBorders.open_ground(384)
		GameClock.paused = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 12)
		GameClock._host_days = GameClock.elapsed_days
		GameClock._host_limit = GameClock.elapsed_days
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			return {"ok": true, "ticket": 77, "mode": args[2], "level": 99} if action == &"rabbit_start" else ""
		var page := RabbitCrossingUI.new()
		_root().add_child(page)
		page.set_process(false)
		page.start(0, 5)
		await _frames(40)
		var said: String = "Setup: the page must deal its bridges." if page._flips == null or page._flips.get_child_count() == 0 else _no_scrolling(zoom)
		if said == "":
			var keys: Array = page._flips.get_children()
			for key: Button in keys:
				if key.find_valid_focus_neighbor(SIDE_BOTTOM) != page._go:
					said = "Down from %s must go to Hop." % key.text
			if said == "":
				said = _bad_keys(keys + [page._go, page._back])
			if said == "" and 26.0 * page._zoom() * page._track.get_global_transform().get_scale().y * PhoneZoom.pixels() < WORDS_PX:
				said = "The bridges' numbers are too small."
			if said == "" and not Rect2(Vector2.ZERO, Vector2(PHONE)).encloses(_px(page._track)):
				said = "The bridges are not whole on the screen: %s." % _px(page._track)
		page.close()
		await _frames(3)
		FarmCommands.guest = false
		FarmCommands.remote = Callable()
		GameClock.elapsed_days = held[0]
		GameClock.paused = held[1]
		GameClock._host_days = held[2]
		GameClock._host_limit = held[3]
		return said)


## At every text size, also after the page for the home's look was open and the window was a desktop's.
func test_the_close_up_keys_are_large_enough_on_a_phone() -> String:
	var help = Readable.new()
	var dome = Dome.new()
	return await help._on_a_phone(func(_zoom: PhoneZoom) -> String:
		for text: float in GameSettings.TEXT_SIZES:
			var said: String = await dome._in_dome(func() -> String:
				help._resize(Vector2i(1920, 1080))
				dome._guest("brass_glint_reticle").activate()
				await dome._settle()
				await _frames(4)
				var keys: Array = [dome._look._back, dome._look._decorate]
				help._resize(PHONE)
				await _frames(20)
				var bad: String = _bad_keys(keys)
				# The display font looks small for its size, so these ask for more than the least.
				if bad == "" and _letters_px(keys[0]) < WORDS_PX + 3.0:
					bad = "BACK has letters of %.1f px." % _letters_px(keys[0])
				if bad != "":
					return bad
				dome._look._decorate.pressed.emit()
				await _frames(20)
				if not is_instance_valid(dome._look._page):
					return "Setup: the page for the home's look must open."
				var cancel := InputEventAction.new()
				cancel.action = &"ui_cancel"
				cancel.pressed = true
				_root().push_input(cancel)
				await _frames(20)
				return _bad_keys(keys), text)
			if said != "":
				return "Text %s: %s" % [text, said]
		return "")


func test_the_level_card_leaves_the_dome_readings_in_view() -> String:
	var help = Readable.new()
	var dome = Dome.new()
	return await help._on_a_phone(func(_zoom: PhoneZoom) -> String:
		for text: float in GameSettings.TEXT_SIZES:
			var said: String = await dome._in_dome(func() -> String:
				var strip: Control = load("res://scripts/ui/phone_strip.gd").new()
				dome._dome.get_node("UI").add_child(strip)
				strip.tell("DAY 2  09:30", "240 CR", false, "", "", "", "P")
				var readings: Control = dome._dome._status_card
				dome._dome.set_process(false)  # it folds the readings while nothing points at the main tank
				var moved: bool = false
				var bad: String = ""
				for open: bool in [false, true]:
					dome._dome._fold_card(open)
					await _frames(6)
					var level := LevelCard.make("calibration", 30, "Bench time is 36 % shorter, and the error left after it is 23 % smaller. 1 more reward.", LevelSpark.TENTH, false, 99.0)
					level.middle_px = LevelUps._middle_px()
					_root().add_child(level)
					level._age_s = 1.0
					await _frames(6)
					var box: Rect2 = _px(level.card)
					if bad == "" and (box.intersects(_px(readings)) or box.intersects(_px(strip))):
						bad = "The level card at %s covers the readings %s or the watch %s." % [box, _px(readings), _px(strip)]
					if bad == "" and not Rect2(Vector2.ZERO, Vector2(PHONE)).encloses(box):
						bad = "The level card is not whole on the screen: %s." % box
					if bad == "" and minf(_letters_px(level.words), _letters_px(level.news)) < WORDS_PX - 0.1:
						bad = "The level card's words are too small."
					# With nothing in its way it stands where it always did.
					readings.hide()
					await _frames(3)
					var usual: float = level.card.get_viewport_rect().size.y * LevelCard.DOWN
					moved = moved or box.get_center().y > _px(level.card).get_center().y + 0.5
					if bad == "" and absf(level.card.get_global_rect().get_center().y - usual) > 1.0:
						bad = "The card must go back to its place."
					readings.show()
					level.free()
				strip.free()
				return bad if bad != "" or moved else "Setup: the open readings must reach the card's place.", text)
			if said != "":
				return "Text %s: %s" % [text, said]
		return "")


func test_the_next_line_is_whole_in_a_window_of_1280_by_720() -> String:
	var help = Readable.new()
	return await help._on_a_phone(func(_zoom: PhoneZoom) -> String:
		help._resize(Vector2i(1920, 1080))
		var watch: Control = load("res://scripts/ui/phone_strip.gd").new()
		_root().add_child(watch)
		var line: Label = watch.suggestion
		watch.tell("DAY 2  09:30", "240 CR", false, "", "", "", "P")
		var bare: float = watch.size.y
		watch.suggest("NEXT: First Calibration")
		await _frames(3)
		var said: String = ""
		if watch.size.y != bare or line.position != Vector2(95, watch.key.position.y):
			said = "At 1920x1080 the line stays at the end of the PHONE row."
		for dim: Vector2i in [Vector2i(1280, 720), PHONE]:
			help._resize(dim)
			for news: bool in [false, true]:
				if said != "":
					break
				if news:
					watch.notify_line("Lin", "Hello there.")
				await _frames(20)
				var face: Rect2 = _px(watch.face)
				var drawn: int = line.get_theme_font_size(&"font_size")
				var wide: float = line.get_theme_font(&"font").get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, drawn).x
				if not Rect2(Vector2.ZERO, Vector2(dim)).grow(0.5).encloses(face) or minf(face.size.x, face.size.y) < KEY_PX - 0.5:
					said = "The watch must fit on screen and be large enough to tap: %s." % face
				elif not line.is_visible_in_tree() or line.size.x < wide + 4.0:
					said = "The line is cut: %s of %s." % [line.size.x, wide]
				elif drawn * line.scale.x < watch.SMALLEST:
					said = "The line's letters are %s units." % (drawn * line.scale.x)
				elif not face.encloses(_px(line)) or _px(line).intersects(_px(watch.key)) or news and _px(line).intersects(_px(watch.sender)):
					said = "The line needs a place of its own on the watch."
				if said != "":
					said = "%s, news %s: %s" % [dim, news, said]
			watch.clear()
		watch.free()
		return said)


func test_the_ground_page_is_whole_on_a_phone() -> String:
	var help = Readable.new()
	var dome = Dome.new()
	return await help._on_a_phone(func(zoom: PhoneZoom) -> String:
		return await dome._in_dome(func() -> String:
			GameState.substrate_stock = {}
			for row: Dictionary in Substrates.all():
				GameState.substrate_stock[row.id] = 2
			dome._dome._terrarium_click.activate()
			await dome._settle()
			await _frames(40)
			var panel: SubstratePanel = dome._dome._substrates
			if not panel.visible:
				return "Setup: the page must open."
			var keys: Array = panel._rows.get_children().filter(func(it: Node) -> bool: return it is Button)
			keys.append_array([panel._decorate, panel._close])
			var said: String = _no_scrolling(zoom)
			if said == "":
				said = _bad_keys(keys)
			if said == "" and not _px(panel._scroll).grow(0.5).encloses(_px(keys[keys.size() - 3])):
				said = "The last ground is cut off by its list."
			if said == "" and (_px(panel._status).end.x > _px(panel._scroll).position.x or _letters_px(panel._status) < WORDS_PX - 0.1):
				said = "The words about the tank must stand beside the keys, large enough to read."
			if said == "" and not keys[0].has_focus():
				said = "The first ground must be picked as the page opens."
			for i: int in keys.size() - 1:
				if said == "" and keys[i].find_valid_focus_neighbor(SIDE_BOTTOM) != keys[i + 1]:
					said = "Down from %s must go to %s." % [keys[i].text, keys[i + 1].text]
			if said == "" and (panel._box.get_global_rect().intersects(dome._dome._status_card.get_global_rect())):
				said = "The page must not cover the dome's readings."
			var first: float = keys[0].get_theme_font(&"font").get_string_size(keys[0].text.get_slice("\n", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, keys[0].get_theme_font_size(&"font_size")).x
			if said == "" and first + keys[0].get_theme_stylebox(&"normal").get_minimum_size().x > keys[0].size.x:
				said = "The name of a ground must not break inside its first line."
			# A larger window gets the old page back.
			help._resize(Vector2i(1920, 1080))
			await _frames(6)
			if said == "" and (panel._status.get_parent() != panel._rows or panel._status.get_index() != 0 or panel._scroll.custom_minimum_size.x != 500.0):
				said = "On a desktop the words must be the first thing in the list."
			panel.close()
			return said))
