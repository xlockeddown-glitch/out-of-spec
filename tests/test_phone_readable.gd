extends RefCounted
## Opens pages on a screen the size of a phone (844x390) and measures what is on them: keys at
## least 48 pixels high, words at least 12, and nothing off the screen that can't be scrolled to.
## Words a page draws itself are not measured.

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
	for order: Dictionary in GemOrders.board(GameState.world_seed, GameClock.get_day_index()):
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
	# A page that slides or fades in has to be there.
	var until: int = Time.get_ticks_msec() + 350
	while Time.get_ticks_msec() < until:
		await _frames(1)
	await _frames(16)
	var pages: Array[Node] = root.get_children().filter(func(it: Node) -> bool: return not before.has(it))
	var said: String = await check.call(pages)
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
		if scroll != null:
			# Up and down it can be scrolled to.
			room = root.get_stretch_transform() * scroll.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, scroll.size)
			if scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				continue
		elif zoom._keys.visible and is_instance_valid(zoom._panel) and zoom._panel.is_ancestor_of(it):
			room = root.get_stretch_transform() * zoom._panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, zoom._panel.size)
		if scroll != null or zoom._keys.visible:
			if rect.position.x < room.position.x - 1.0 or rect.end.x > room.end.x + 1.0:
				bad.append("%s goes off the side" % called)
		elif not room.grow(1.0).encloses(rect):
			bad.append("%s is off the screen" % called)
	if seen == 0:
		return "nothing is on it"
	return ", ".join(bad.slice(0, 4)) + (" and %d more" % (bad.size() - 4) if bad.size() > 4 else "")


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
	return await _on_a_phone(func(zoom: PhoneZoom) -> String:
		var path: String = GameSettings.path
		GameSettings.path = "user://test_phone_readable_settings.cfg"
		DirAccess.remove_absolute(GameSettings.path)
		GameSettings.reset()
		var bad: PackedStringArray = []
		for view: String in ["drive", "tasks", "comms", "no keys", "watch"]:
			GameSettings._config().set_value("phone", "put_away", view == "watch")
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
		DirAccess.remove_absolute(GameSettings.path)
		GameSettings.path = path
		GameSettings.reset()
		return "\n".join(bad))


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
			await _frames(40)
			var narrow: int = sheet.words.get_theme_font_size(&"font_size")
			if narrow >= wide:
				return "a page that is made larger itself kept letters of %d" % narrow
			_resize(LAPTOP)
			await _frames(40)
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
