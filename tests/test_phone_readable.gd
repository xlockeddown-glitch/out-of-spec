extends RefCounted
## Opens pages on a screen the size of a phone (844x390) and measures what is on them: keys at
## least 48 pixels high, words at least 12, and nothing off the screen that can't be scrolled to.
## The painted-word test also measures the text drawn by the pages it opens.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const Notebooks: GDScript = preload("res://tests/test_notebook.gd")
const Orders: GDScript = preload("res://tests/test_gem_orders.gd")
const Buyer: GDScript = preload("res://scripts/ui/buyer_page.gd")
const Watch: GDScript = preload("res://scripts/ui/phone_strip.gd")
const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")
const PHONE := Vector2i(844, 390)
const LAPTOP := Vector2i(1280, 720)
## Half a pixel is lost to rounding.
const LEAST_KEY: float = PhoneZoom.KEY - 0.5
const LEAST_WORDS: float = PhoneZoom.WORDS - 0.1

const PAGES: Array[String] = [
	"actions_menu_ui", "audit_report_ui", "cal_bench_ui", "claim_ui", "cooking_ui", "elevator_sheet_ui",
	"farm_map_ui", "farm_pump_ui", "handbook_ui", "key_bindings_ui", "messages_ui",
	"notebook_ui", "pairing_ui", "pause_ui", "picker_ui", "quests_ui", "robots_ui", "shuttle_ui",
	"skills_ui", "snow_page", "star_pictures_ui", "survey_ui", "trader_ui", "umbra_card_ui",
	"umbra_now_ui", "umbra_strip_ui",
]
## Pages that close at once without their story.
const KEPT_OPEN: Array[String] = ["claim_ui", "survey_ui", "umbra_card_ui", "umbra_now_ui", "umbra_strip_ui"]
## Pages that close when the player is not standing at their place, or the sky is not right.
const FROZEN: Array[String] = ["farm_pump_ui", "star_pictures_ui"]


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int) -> void:
	for i: int in count:
		await _tree().process_frame


## PhoneZoom looks a page over again every LOOK_EVERY seconds of process time. A fixed run of
## frames can finish before that on a fast machine, so a measure would land too early. Waits until
## `pages` (and any new root children past `before`) have stopped gaining controls and that look
## has had time to land, then two frames for the layout. `least_ms` is the shortest wait, for a
## fade. A clear line when the limit passes first.
static func _until_the_phone_looks(pages: Array = [], least_ms: int = 0, before: Array = []) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	const LIMIT: float = 2.5
	const POLL: float = 0.05
	var deadline: SceneTreeTimer = tree.create_timer(LIMIT)
	var quiet_since := LIMIT
	var last_n := -1
	while deadline.time_left > 0.0:
		var watching: Array = pages.duplicate()
		if not before.is_empty():
			for child: Node in tree.root.get_children():
				if not before.has(child) and not watching.has(child):
					watching.append(child)
		var n := 0
		for page: Variant in watching:
			if is_instance_valid(page) and page is Node and page.is_inside_tree():
				n += 1 + (page as Node).find_children("*", "Control", true, false).size()
		if n != last_n:
			last_n = n
			quiet_since = deadline.time_left
		if n > 0 and quiet_since - deadline.time_left >= PhoneZoom.LOOK_EVERY + POLL \
				and (LIMIT - deadline.time_left) * 1000.0 >= float(least_ms):
			await tree.process_frame
			await tree.process_frame
			return ""
		await tree.create_timer(POLL).timeout
	return "The page did not open and settle for PhoneZoom within 2.5 seconds."


func _resize(dim: Vector2i) -> void:
	_tree().root.size = dim
	_tree().root.content_scale_size = GameSettings.units_for(dim)


## A phone-sized screen with one PhoneZoom, on a farm where the lists have rows.
func _on_a_phone(body: Callable) -> String:
	var root: Window = _tree().root
	var size: Vector2i = root.size
	var units: Vector2i = root.content_scale_size
	_resize(PHONE)
	# The game's own one would work on the same page.
	var others: Array[Node] = root.find_children("*", "CanvasLayer", true, false).filter(func(it: Node) -> bool: return it is PhoneZoom)
	for other: Node in others:
		other.process_mode = Node.PROCESS_MODE_DISABLED
	var zoom := PhoneZoom.new()
	root.add_child(zoom)
	var said: String = await StateHelper.new()._with_state(func() -> String:
		_seed()
		return await body.call(zoom))
	zoom.free()
	for other: Node in others:
		other.process_mode = Node.PROCESS_MODE_ALWAYS
	root.size = size
	root.content_scale_size = units
	await _frames(1)
	return said


func _seed() -> void:
	GameState.new_farm()
	GameClock.paused = true
	GameClock.elapsed_days = 24
	GameState.credits = 48250
	var me: String = GameState.local_player_id
	Notebooks.new()._find_one_of_each(GameState, me)
	var stones: Array = []
	for order: Dictionary in GemOrders.board_for(GameState, GameClock.get_day_index()):
		stones.append(Orders.new().stone(order.gem))
	GameState.gem_state = {me: {"stones": stones}}
	for quest: Dictionary in QuestEngine.quests().slice(0, 40):
		if str(quest.get("kind", "")) in ["personal", "first", "side", ""]:
			QuestEngine.accept_offer(GameState, quest, me)


func _made(file: String) -> Node:
	var scene: String = "res://ui/%s.tscn" % file
	if ResourceLoader.exists(scene):
		return (load(scene) as PackedScene).instantiate()
	var script := load("res://scripts/ui/%s.gd" % file) as GDScript
	return (_kept_open(script, file) if file in KEPT_OPEN else script).new()


## The page with a close() that does nothing.
func _kept_open(script: GDScript, file: String) -> GDScript:
	var source: String = "extends \"res://scripts/ui/%s.gd\"\n" % file
	for method: Dictionary in script.get_script_method_list():
		if method.name == "close" or method.name == "_close":
			source += "func %s() -> void:\n\tpass\n" % method.name
	var kept := GDScript.new()
	kept.source_code = source
	return kept if kept.reload() == OK else script


## Runs `check` on the page `open` puts up, and takes away all it left on the screen.
func _with_page(open: Callable, check: Callable) -> String:
	var root: Window = _tree().root
	var before: Array[Node] = root.get_children()
	open.call()
	# A page that slides or fades in has to be there, and PhoneZoom has to have looked it over.
	var late: String = await _until_the_phone_looks([], 350, before)
	var pages: Array[Node] = root.get_children().filter(func(it: Node) -> bool: return not before.has(it))
	var said: String = late if late != "" else await check.call(pages)
	for page: Variant in pages:
		if is_instance_valid(page):
			page.free()
	RoverController.input_blocked = false
	_tree().paused = false
	await _frames(2)
	return said


func _open(file: String) -> void:
	var page: Node = _made(file)
	_tree().root.add_child(page)
	if file in FROZEN:
		page.set_process(false)
	for method: Dictionary in page.get_method_list():
		if method.name in ["open", "open_page"] and method.args.size() == method.default_args.size():
			page.call(method.name)
			break
	if page is CanvasItem or page is CanvasLayer:
		page.visible = true


func test_painted_words_fit_on_a_phone_and_keep_their_desktop_sizes() -> String:
	return await _on_a_phone(func(_zoom: PhoneZoom) -> String:
		var bad: PackedStringArray = []
		var cases: Array[Dictionary] = [
			{"name": "Door grease", "open": _open_loss_plot,
				"art": func(page: DoorGreaseUI) -> Control: return page._plot,
				"count": 3, "sizes": []},
			{"name": "Glove stopwatch", "open": _open_glove_watch,
				"art": _glove_watch_art, "count": 6, "sizes": [10]},
			{"name": "Hats in three rows", "open": _open_hats.bind("both"),
				"art": func(page: HatUI) -> Control: return page.view,
				"count": 9, "sizes": [15]},
			{"name": "Hats after sorting", "open": _open_hats.bind("sorted"),
				"art": func(page: HatUI) -> Control: return page.view,
				"count": 9, "sizes": [15]},
		]
		for entry: Dictionary in cases:
			_resize(LAPTOP)
			var problem: String = await _with_page(entry.open, _check_painted_page.bind(entry))
			if problem != "":
				bad.append("%s: %s" % [entry.name, problem])
		_resize(PHONE)
		return "\n".join(bad))


func _open_loss_plot() -> void:
	GameState.marmalade_state = {"sheet": MarmaladeRun.sheet_for(400.0, 400.0, 0.02)}
	GameState.door_state = {"done": true,
		"before": {"hours": 4.0, "p1": 100.0, "t1": 20.0, "p2": 99.72, "t2": 20.0},
		"after": {"hours": 4.0, "p1": 100.0, "t1": 20.0, "p2": 99.98, "t2": 20.0}}
	var page := DoorGreaseUI.new()
	_tree().root.add_child(page)
	# The plot is open at the door. This test has no walker.
	page.set_process(false)


func _open_glove_watch() -> void:
	var row: Dictionary = GameState.side_state[WarmerQuest.ID]
	row.stage = "asked"
	row.found = 3
	SideCardUI.open_for(_tree().root, WarmerQuest.ID, WarmerQuest.card)


func _glove_watch_art(page: SideCardUI) -> Control:
	for child: Node in page.find_children("*", "Control", true, false):
		if child is HandWork.Bench:
			return child as Control
	return null


func _open_hats(stage: String) -> void:
	var row: Dictionary = GameState.side_state[HatUI.Q.ID]
	row.stage = stage
	row.value = 0.0
	for hat: int in HatUI.Q.count():
		row.value = HatUI.Q.moved(row.value, hat, hat % 3)
	HatUI.show_page(_tree().root, "lamp")


func _check_painted_page(pages: Array[Node], entry: Dictionary) -> String:
	if pages.size() != 1:
		return "Expected one page, got %d." % pages.size()
	var art: Control = entry.art.call(pages[0])
	if not is_instance_valid(art):
		return "The drawing did not open."
	var old: Dictionary = await _painted_words(art)
	if old.size() != entry.count:
		return "Expected %d painted words, got %d on a normal window." % [entry.count, old.size()]
	var normal_sizes: Array = entry.sizes if not entry.sizes.is_empty() else [art.get_theme_default_font_size()]
	for word: String in old:
		if old[word].px not in normal_sizes:
			return "%s was size %d on a normal window, expected %s." % [word, old[word].px, normal_sizes]
	var hats := pages[0] as HatUI
	var hit_boxes: Array = []
	if hats != null:
		hit_boxes = hats._hats.map(func(key: Button) -> Rect2: return key.get_rect())

	_resize(PHONE)
	var late: String = await _until_the_phone_looks(pages)
	if late != "":
		return late
	var small: Dictionary = await _painted_words(art)
	var bad: PackedStringArray = []
	if hats != null and hats._hats.map(func(key: Button) -> Rect2: return key.get_rect()) != hit_boxes:
		bad.append("The hat hit areas moved or changed size.")
	if small.size() != old.size():
		bad.append("Expected %d painted words, got %d on the phone." % [old.size(), small.size()])
	var placed: Array[Rect2] = []
	for word: String in old:
		if not small.has(word):
			bad.append("%s is missing." % word)
			continue
		var one: Dictionary = small[word]
		if one.pixels < PhoneZoom.WORDS - 0.01:
			bad.append("%s is %.2f pixels tall." % [word, one.pixels])
		var box: Rect2 = one.box
		if not Rect2(Vector2.ZERO, art.size).grow(0.01).encloses(box) or one.clipped:
			bad.append("%s is outside its control or clipped." % word)
		if placed.any(func(other: Rect2) -> bool: return other.intersects(box)):
			bad.append("%s overlaps another word." % word)
		placed.append(box)

	_resize(LAPTOP)
	late = await _until_the_phone_looks(pages)
	if late != "":
		return late
	if await _painted_words(art) != old:
		bad.append("The original desktop drawing did not come back.")
	return " ".join(bad)


func _painted_words(art: Control) -> Dictionary:
	var words: Dictionary = {}
	PhoneZoom.word_probe = func(on: Control, font: Font, at: Vector2, said: String,
			align: HorizontalAlignment, wide: float, px: int, pose: Transform2D) -> void:
		if on != art:
			return
		var extent: Vector2 = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		var x: float = at.x
		if wide >= 0:
			if align == HORIZONTAL_ALIGNMENT_CENTER:
				x += (wide - extent.x) * 0.5
			elif align == HORIZONTAL_ALIGNMENT_RIGHT:
				x += wide - extent.x
		var box: Rect2 = pose * Rect2(Vector2(x, at.y - font.get_ascent(px)), extent)
		var scale_on_screen: Vector2 = (_tree().root.get_stretch_transform() * art.get_global_transform() * pose).get_scale()
		words[said] = {"px": px, "pixels": px * scale_on_screen.y, "box": box,
			"clipped": wide >= 0 and extent.x > wide, "control": art.size}
	art.queue_redraw()
	await _frames(4)
	PhoneZoom.word_probe = Callable()
	return words


static func _shown(it: Control) -> bool:
	if not it.is_visible_in_tree():
		return false
	var up: Node = it
	while up != null:
		if up is CanvasLayer and not (up as CanvasLayer).visible or up is CanvasItem and (up as CanvasItem).modulate.a < 0.05:
			return false
		up = up.get_parent()
	return true


static func _scroll_of(it: Node) -> ScrollContainer:
	var up: Node = it.get_parent()
	while up != null and not up is ScrollContainer:
		up = up.get_parent()
	return up as ScrollContainer


## What is too small or can't be reached. A page with nothing on it is wrong too: it would pass for ever.
func _wrong(pages: Array[Node], zoom: PhoneZoom) -> String:
	var root: Window = _tree().root
	var bad: PackedStringArray = []
	var seen: int = 0
	var parts: Array[Node] = []
	for page: Node in pages:
		parts.append(page)
		parts.append_array(page.find_children("*", "Control", true, false))
	for node: Node in parts:
		var it := node as Control
		if it == null or it.get_viewport() != root or not _shown(it) or it.size.x <= 0.0:
			continue
		var place: Transform2D = root.get_stretch_transform() * it.get_global_transform_with_canvas()
		var words: String = it.get_parsed_text() if it is RichTextLabel else it.text if it is Label or it is Button or it is LineEdit else ""
		words = words.strip_edges()
		var is_key: bool = (it is BaseButton or it is LineEdit or it is Slider) and it.mouse_filter != Control.MOUSE_FILTER_IGNORE
		if words == "" and not is_key:
			continue
		seen += 1
		var called: String = "\"%s\"" % words.left(24) if words != "" else str(it.name)
		if is_key and it.size.y * place.get_scale().y < LEAST_KEY:
			bad.append("%s is a key %.1f pixels high" % [called, it.size.y * place.get_scale().y])
		if words != "":
			var letters: int = it.get_theme_font_size(&"normal_font_size" if it is RichTextLabel else &"font_size")
			if it is Label and (it as Label).label_settings != null:
				letters = (it as Label).label_settings.font_size
			if letters * place.get_scale().y < LEAST_WORDS:
				bad.append("%s has letters of %.1f pixels" % [called, letters * place.get_scale().y])
		var rect: Rect2 = place * Rect2(Vector2.ZERO, it.size)
		var room := Rect2(Vector2.ZERO, PHONE)
		var scroll: ScrollContainer = _scroll_of(it)
		# The arrows move only the page they are for. Anything else has to be on the screen as it is.
		var moves: bool = zoom._keys.visible and is_instance_valid(zoom._panel) and zoom._panel.is_ancestor_of(it)
		if scroll != null:
			# Up and down it can be scrolled to.
			room = root.get_stretch_transform() * scroll.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, scroll.size)
			if not moves and (room.position.y < -1.0 or room.end.y > PHONE.y + 1.0):
				bad.append("the list with %s is off the screen" % called)
			if scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				continue
		elif moves:
			room = root.get_stretch_transform() * zoom._panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, zoom._panel.size)
		if scroll != null or moves:
			if rect.position.x < room.position.x - 1.0 or rect.end.x > room.end.x + 1.0:
				bad.append("%s goes off the side" % called)
		elif not room.grow(1.0).encloses(rect):
			bad.append("%s is off the screen" % called)
	if seen == 0:
		return "nothing is on it"
	var missed: String = await ends_missed(zoom)
	if missed != "":
		bad.append(missed)
	return ", ".join(bad.slice(0, 4)) + (" and %d more" % (bad.size() - 4) if bad.size() > 4 else "")


## The arrows have to show both the top and the end of the page they move. Empty when they do.
static func ends_missed(zoom: PhoneZoom) -> String:
	if not zoom._keys.visible:
		return ""
	var tree := Engine.get_main_loop() as SceneTree
	var high: float = tree.root.get_visible_rect().size.y
	for end: Array in [["end", zoom._down_key, 1.0], ["top", zoom._up_key, -1.0]]:
		for press: int in 30:
			if end[1].disabled:
				break
			zoom.move(end[2])
			await tree.process_frame
			await tree.process_frame
		var box: Rect2 = zoom._panel.get_global_rect()
		var past: bool = box.end.y > high + 1.0 if end[2] > 0.0 else box.position.y < -1.0
		if past:
			return "the arrows don't reach the %s of the page (%s of %.0f)" % [end[0], box, high]
	return ""


func test_pages_can_be_read_and_pressed() -> String:
	return await _on_a_phone(func(zoom: PhoneZoom) -> String:
		var bad: PackedStringArray = []
		for file: String in PAGES:
			var said: String = await _with_page(_open.bind(file), _wrong.bind(zoom))
			if said != "":
				bad.append("%s: %s" % [file, said])
		return "\n".join(bad))


func test_what_a_buyer_takes_can_be_read_and_pressed() -> String:
	return await _on_a_phone(func(zoom: PhoneZoom) -> String:
		var root: Window = _tree().root
		var views: Dictionary[String, Callable] = {
			"fish": func(_page: Node) -> void: pass,
			"dishes": func(page: Node) -> void: page._turn(true, 0),
			"gems": func(page: Node) -> void: page._turn(false, 0, true),
			"orders": func(page: Node) -> void: page._show_orders(""),
		}
		for view: String in views:
			var said: String = await _with_page(func() -> void:
				Buyer.open(root, "diner")
				var page: Node = root.get_child(-1)
				page.set_process(false)  # it closes when nobody stands at the hatch
				views[view].call(page), _wrong.bind(zoom))
			if said != "":
				return "%s: %s" % [view, said]
		return "")


## An open field phone, with the keys in it and without, and the watch it leaves when it is put away.
func test_the_field_phone_and_its_watch_can_be_read() -> String:
	return await _on_a_phone(_own_settings.bind(func(zoom: PhoneZoom) -> String:
		var bad: PackedStringArray = []
		for view: String in ["drive", "tasks", "comms", "no keys", "watch"]:
			GameSettings._config().set_value("phone", "put_away_small", view == "watch")
			var said: String = await _with_page(func() -> void:
				var hud: FieldPhoneHUD = HudScene.instantiate()
				_tree().root.add_child(hud)
				hud.set_clock("DAY 2  09:30")
				hud.set_credits(48250)
				var page: int = ["drive", "tasks", "comms"].find(view)
				if page >= 0:
					hud.enter_keys()
					hud.set_page(page, false), _wrong.bind(zoom))
			if said != "":
				bad.append("%s: %s" % [view, said])
		return "\n".join(bad)))


## Runs `body` with a settings file of its own, so the player's is left alone.
func _own_settings(zoom: PhoneZoom, body: Callable) -> String:
	var path: String = GameSettings.path
	GameSettings.path = "user://test_phone_readable_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var said: String = await body.call(zoom)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = path
	GameSettings.reset()
	return said


## The open field phone is higher than a small screen: a row below the edge is not in view.
func test_a_row_of_the_phone_is_shown_before_it_acts() -> String:
	return await _on_a_phone(_own_settings.bind(func(zoom: PhoneZoom) -> String:
		GameSettings._config().set_value("phone", "put_away_small", false)
		return await _with_page(func() -> void:
			var hud: FieldPhoneHUD = HudScene.instantiate()
			_tree().root.add_child(hud)
			hud.set_page(FieldPhoneHUD.Page.TASKS, false), func(pages: Array[Node]) -> String:
			var hud: FieldPhoneHUD = pages[0]
			var screen := Rect2(Vector2.ZERO, _tree().root.get_visible_rect().size)
			var low: Control = null
			for row: Control in hud._open_quests_box.get_children():
				var box: Rect2 = row.get_global_rect()
				var window: Rect2 = hud._page_scroll.get_global_rect()
				if box.end.y > screen.end.y + 4.0 and box.end.y <= window.end.y:
					low = row
			if low == null:
				return "no quest row is below the edge of the screen, so nothing is tested"
			if hud._row_in_view(low):
				return "a row below the edge of the screen counts as in view"
			# A long one that fills all of the page the screen shows, with its end below the edge.
			var own: Vector2 = low.custom_minimum_size
			low.custom_minimum_size.y = hud._page_scroll.size.y
			await _frames(4)
			hud._page_scroll.scroll_vertical += int((low.global_position.y - hud._page_scroll.global_position.y) / hud._page_scroll.get_global_transform().get_scale().y)
			await _frames(2)
			var long: Rect2 = low.get_global_rect()
			if absf(long.position.y - hud._page_scroll.get_global_rect().position.y) > 4.0 or long.end.y < screen.end.y + 40.0:
				return "the long row is at %s, so nothing is tested" % long
			if hud._row_in_view(low):
				return "a long row with its end off the screen counts as in view"
			low.custom_minimum_size = own
			await _frames(4)
			await hud._focus_row(hud._page_scroll, low)
			await _frames(4)
			if not hud._row_in_view(low) or not screen.encloses(low.get_global_rect()):
				return "the row was not brought onto the screen, it is at %s" % low.get_global_rect()
			zoom._down = 0.0
			await _frames(2)
			hud._scroll_log_by(100000)
			await _frames(4)
			if not zoom._down_key.disabled:
				return "scrolling to the end leaves the end of the phone below the screen"
			hud._scroll_log_by(-200000)
			await _frames(4)
			return "" if zoom._up_key.disabled else "scrolling back leaves the top of the phone above the screen")))


func test_a_large_windows_open_phone_is_put_away_on_a_small_one() -> String:
	return await _on_a_phone(_own_settings.bind(func(_zoom: PhoneZoom) -> String:
		_resize(LAPTOP)
		GameSettings._config().set_value("phone", "put_away", false)
		return await _with_page(func() -> void: _tree().root.add_child(HudScene.instantiate()), func(pages: Array[Node]) -> String:
			var hud: FieldPhoneHUD = pages[0]
			if hud.put_away:
				return "the phone is put away on a large window where it was open"
			_resize(PHONE)
			await _frames(4)
			if not hud.put_away or not hud.strip.visible:
				return "the open phone covers the small window"
			GameSettings.toggle_phone()
			if hud.put_away:
				return "the player can't open it on a small window"
			GameSettings.toggle_phone()
			_resize(LAPTOP)
			await _frames(4)
			var said: String = "the large window lost its choice" if hud.put_away else ""
			_resize(PHONE)
			return said)))


class Sheet extends Control:
	var panel := PanelContainer.new()
	var words := Label.new()
	var close_key := Button.new()

	func _init(wide: float, group: StringName) -> void:
		add_to_group(group)
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var column := VBoxContainer.new()
		panel.custom_minimum_size = Vector2(wide, 300)
		words.text = "Small words"
		words.add_theme_font_size_override(&"font_size", 14)
		close_key.text = "Close"
		column.add_child(words)
		column.add_child(close_key)
		panel.add_child(column)
		add_child(panel)


func test_letters_are_only_as_large_as_they_have_to_be() -> String:
	return await _on_a_phone(func(zoom: PhoneZoom) -> String:
		return await _with_page(func() -> void:
			_tree().root.add_child(Sheet.new(1900, QuestsUI.MODAL_GROUP)), func(pages: Array[Node]) -> String:
			var sheet: Sheet = pages[0]
			var wide: int = sheet.words.get_theme_font_size(&"font_size")
			if wide <= 14:
				return "the letters of a wide page stayed %d" % wide
			sheet.panel.custom_minimum_size.x = 1100
			sheet.panel.size.x = 1100
			var late: String = await _until_the_phone_looks([sheet])
			if late != "":
				return late
			var narrow: int = sheet.words.get_theme_font_size(&"font_size")
			if narrow >= wide:
				return "a page that is made larger itself kept letters of %d" % narrow
			_resize(LAPTOP)
			late = await _until_the_phone_looks([sheet])
			if late != "":
				return late
			if sheet.words.get_theme_font_size(&"font_size") != 14:
				return "the page's own letters did not come back on a larger window"
			if sheet.close_key.has_theme_font_size_override(&"font_size"):
				return "a key kept letters of its own on a larger window"
			_resize(PHONE)
			return "" if zoom != null else "no zoom"))


func test_a_page_over_the_game_comes_before_the_open_phone() -> String:
	return await _on_a_phone(func(zoom: PhoneZoom) -> String:
		return await _with_page(func() -> void:
			_tree().root.add_child(Sheet.new(900, QuestsUI.MODAL_GROUP))
			_tree().root.add_child(Sheet.new(460, PhoneZoom.GROUP)), func(pages: Array[Node]) -> String:
			return "" if zoom._panel == (pages[0] as Sheet).panel else "the phone was made larger and not the page"))


func test_the_watch_is_its_own_size_again_on_a_larger_window() -> String:
	return await _on_a_phone(func(_zoom: PhoneZoom) -> String:
		return await _with_page(func() -> void:
			var watch: Control = Watch.new()
			_tree().root.add_child(watch)
			watch.tell("DAY 2  09:30", "240 CR", false, "NEXT: Pick crops", "", "", "Home"), func(pages: Array[Node]) -> String:
			var watch: Control = pages[0]
			var words: Label = watch.priority
			if watch.scale.x <= 2.0 or words.get_theme_font_size(&"font_size") <= 15:
				return "the watch stayed small on a phone"
			_resize(LAPTOP)
			await _frames(4)
			if watch.scale != Vector2.ONE or words.get_theme_font_size(&"font_size") != 15:
				return "on a larger window the watch is %s times its size with letters of %d" % [watch.scale, words.get_theme_font_size(&"font_size")]
			_resize(PHONE)
			return ""))


func test_the_phone_keeps_its_place_while_a_page_is_over_it() -> String:
	return await _on_a_phone(func(zoom: PhoneZoom) -> String:
		return await _with_page(func() -> void:
			var phone := Sheet.new(460, PhoneZoom.GROUP)
			phone.panel.custom_minimum_size.y = 900
			_tree().root.add_child(phone), func(pages: Array[Node]) -> String:
			zoom.move(1.0)
			await _frames(2)
			var down: float = zoom._down
			if down <= 0.0:
				return "the phone did not move"
			var page := Sheet.new(900, QuestsUI.MODAL_GROUP)
			_tree().root.add_child(page)
			await _frames(4)
			var over: Control = zoom._panel
			page.free()
			await _frames(4)
			if over == (pages[0] as Sheet).panel or zoom._panel != (pages[0] as Sheet).panel:
				return "the page never came over the phone, or never left"
			return "" if is_equal_approx(zoom._down, down) else "the phone was %.0f down and is %.0f now" % [down, zoom._down]))
