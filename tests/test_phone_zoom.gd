extends RefCounted
## PhoneZoom: on a small window a page fills the width, its keys are tall enough for a finger,
## and every key can be reached. On a larger window nothing changes.

const PHONE := Vector2i(844, 390)
const LAPTOP := Vector2i(1280, 720)


class Page extends Control:
	var shell: FieldPanel
	var last: Button
	var closed: int = 0

	func _ready() -> void:
		add_to_group(QuestsUI.MODAL_GROUP)
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shell = FieldPanel.build(self, "A PAGE", 900, true)
		for i: int in 12:
			shell.body.add_child(ScopeTheme.button("Choice %d" % i))
		last = shell.close_key("CLOSE", func() -> void: closed += 1)

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed(&"ui_cancel"):
			closed += 1


func _on(dim: Vector2i, body: Callable) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var root: Window = tree.root
	var size: Vector2i = root.size
	var units: Vector2i = root.content_scale_size
	_resize(root, dim)
	# The game's own one would work on the same page.
	var others: Array[Node] = root.find_children("*", "CanvasLayer", true, false).filter(func(it: Node) -> bool: return it is PhoneZoom)
	for other: Node in others:
		other.process_mode = Node.PROCESS_MODE_DISABLED
	var zoom := PhoneZoom.new()
	root.add_child(zoom)
	var page := Page.new()
	root.add_child(page)
	for i: int in 4:
		await tree.process_frame
	var said: String = await body.call(tree, zoom, page)
	page.free()
	zoom.free()
	for other: Node in others:
		other.process_mode = Node.PROCESS_MODE_ALWAYS
	root.size = size
	root.content_scale_size = units
	await tree.process_frame
	if said == "" and root.oversampling_override != 0.0:
		return "the letters stayed sharpened after the page was gone"
	return said


func _resize(root: Window, dim: Vector2i) -> void:
	root.size = dim
	root.content_scale_size = GameSettings.units_for(dim)


func _rect(root: Window, it: Control) -> Rect2:
	return root.get_stretch_transform() * it.get_global_rect()


func test_a_phone_gets_wide_pages_with_tall_keys() -> String:
	return await _on(PHONE, func(tree: SceneTree, zoom: PhoneZoom, page: Page) -> String:
		var panel: Rect2 = _rect(tree.root, page.shell.panel)
		if panel.position.x < 0.0 or panel.end.x > PHONE.x or panel.size.x < PHONE.x * 0.85:
			return "the page is at %s on a screen %s" % [panel, PHONE]
		for key: Node in page.find_children("*", "BaseButton", true, false):
			var high: float = _rect(tree.root, key).size.y
			if high < 47.5:
				return "%s is %.1f pixels high" % [(key as Button).text, high]
		if not zoom._keys.visible:
			return "a page taller than the screen has no arrows"
		if zoom._keys.get_global_rect().intersects(page.shell.panel.get_global_rect()):
			return "the arrows cover the page"
		return "")


func test_the_arrows_reach_both_ends() -> String:
	return await _on(PHONE, func(tree: SceneTree, zoom: PhoneZoom, page: Page) -> String:
		var screen := Rect2(Vector2.ZERO, PHONE)
		if not zoom._up_key.disabled:
			return "it can go up from the top"
		for i: int in 20:
			if zoom._down_key.disabled:
				break
			zoom._down_key.pressed.emit()
			await tree.process_frame
		if not screen.encloses(_rect(tree.root, page.last)):
			return "CLOSE is still at %s" % _rect(tree.root, page.last)
		for i: int in 20:
			zoom._up_key.pressed.emit()
			await tree.process_frame
		if _rect(tree.root, page.shell.panel).position.y < 0.0:
			return "it does not come back to the top"
		return "")


func test_the_page_follows_the_picked_key() -> String:
	return await _on(PHONE, func(tree: SceneTree, zoom: PhoneZoom, page: Page) -> String:
		var press := InputEventKey.new()
		press.keycode = KEY_F9
		press.pressed = true
		zoom._input(press)
		page.last.grab_focus()
		await tree.process_frame
		await tree.process_frame
		if not Rect2(Vector2.ZERO, PHONE).encloses(_rect(tree.root, page.last)):
			return "the picked key is at %s" % _rect(tree.root, page.last)
		return "")


func test_a_page_opens_at_its_top() -> String:
	return await _on(PHONE, func(tree: SceneTree, zoom: PhoneZoom, page: Page) -> String:
		page.last.grab_focus()
		for i: int in 3:
			await tree.process_frame
		return "" if zoom._down == 0.0 else "it starts %.0f down" % zoom._down)


func test_the_close_key_does_what_esc_does() -> String:
	return await _on(PHONE, func(tree: SceneTree, zoom: PhoneZoom, page: Page) -> String:
		zoom._close_key.pressed.emit()
		for i: int in 3:
			await tree.process_frame
		return "" if page.closed == 1 else "it closed %d times" % page.closed)


func test_a_larger_window_changes_nothing() -> String:
	return await _on(LAPTOP, func(_tree: SceneTree, zoom: PhoneZoom, page: Page) -> String:
		if page.scale != Vector2.ONE or page.position != Vector2.ZERO or zoom._keys.visible:
			return "the page is at %s, scale %s" % [page.position, page.scale]
		return "" if page.last.custom_minimum_size.y < 60.0 else "its keys grew")


func test_it_all_goes_back_when_the_window_grows() -> String:
	return await _on(PHONE, func(tree: SceneTree, zoom: PhoneZoom, page: Page) -> String:
		_resize(tree.root, LAPTOP)
		for i: int in 3:
			await tree.process_frame
		if page.scale != Vector2.ONE or page.position != Vector2.ZERO or zoom._keys.visible:
			return "the page is at %s, scale %s" % [page.position, page.scale]
		return "" if page.last.custom_minimum_size.y < 60.0 else "its keys stayed tall")


func test_a_page_with_its_own_fit_is_left_alone() -> String:
	return await _on(PHONE, func(tree: SceneTree, zoom: PhoneZoom, page: Page) -> String:
		zoom._let_go()
		page.scale = Vector2.ONE * 1.5
		for i: int in 30:
			await tree.process_frame
		return "" if page.scale == Vector2.ONE * 1.5 else "its scale became %s" % page.scale)
