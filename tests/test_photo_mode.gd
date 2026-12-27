extends RefCounted
## Postcards from Mars: TAKE A PICTURE (PhotoMode) and the kept cards (Postcard).

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const FARM: String = SceneSwitcher.FARM_SCENE
const DOME: String = SceneSwitcher.DOME_SCENE
const TUNNELS: String = SceneSwitcher.TUNNELS_SCENE
const PHOBOS: String = SceneSwitcher.PHOBOS_SCENE
## Any moment will do; the same one twice is the point.
const MOMENT: Dictionary = { "year": 2026, "month": 12, "day": 22, "hour": 6, "minute": 5, "second": 4 }


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int) -> void:
	for i: int in count:
		await _tree().process_frame


func _folder() -> String:
	return "user://postcards_test_%d" % Time.get_ticks_usec()


func _remove(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func _image(px: Vector2i = Vector2i(64, 40)) -> Image:
	var image := Image.create(px.x, px.y, false, Image.FORMAT_RGB8)
	image.fill(Color.ORANGE_RED)
	return image


func _action(name: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	return event


## Runs `body(scene)` in the real scene at `path`, on day 3 at noon, and puts everything back.
func _in_scene(path: String, body: Callable) -> String:
	var tree: SceneTree = _tree()
	var blocked: bool = RoverController.input_blocked
	return await StateHelper.new()._with_state(func() -> String:
		GameState.player_places.clear()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 12.0)
		RoverController.input_blocked = false
		var scene: Node = (load(path) as PackedScene).instantiate()
		if "_seen_trip" in scene:
			scene.set(&"_seen_trip", true)  # or the hub flies home: there is no trip
		tree.root.add_child(scene)
		await _frames(3)
		# The skills view makes its cards one a frame at first: here they are all made at once.
		for skills: Node in scene.find_children("*", "SkillsUI", true, false):
			(skills as SkillsUI)._refresh()
		var found: Variant = await body.call(scene)
		if is_instance_valid(scene):
			scene.free()
		RoverController.input_blocked = blocked
		return found if found is String else "%s: the body stopped early." % path)


func _menu(scene: Node) -> ActionsMenuUI:
	for node: Node in scene.find_children("*", "ActionsMenuUI", true, false):
		return node as ActionsMenuUI
	return null


## What a player would see change: what is shown, where the HUD is, what is drawn, the cameras.
func _looks(scene: Node) -> Dictionary:
	var seen: Dictionary = {}
	for node: Node in scene.find_children("*", "", true, false):
		var at: Array = []
		for property: StringName in [&"visible", &"layers", &"current", &"h_offset", &"v_offset", &"target", &"environment"]:
			if property in node:
				at.append(node.get(property))
		if node is CanvasLayer:
			at.append((node as CanvasLayer).offset)
		if node is Camera3D:
			at.append((node as Camera3D).size)
		if not at.is_empty():
			seen[str(scene.get_path_to(node))] = at
	return seen


func _difference(before: Dictionary, after: Dictionary) -> String:
	for path: String in before:
		if not after.has(path):
			return "%s is gone" % path
		if before[path] != after[path]:
			return "%s was %s and is %s" % [path, before[path], after[path]]
	for path: String in after:
		if not before.has(path):
			return "%s was left behind" % path
	return ""


func test_it_clears_the_view_and_puts_everything_back() -> String:
	for path: String in [FARM, DOME, TUNNELS, PHOBOS]:
		var problem: String = await _in_scene(path, func(scene: Node) -> String:
			var before: Dictionary = _looks(scene)
			var view: Viewport = scene.get_node_or_null(^"WorldView/WorldViewport") as Viewport
			if view == null:
				view = scene.get_viewport()
			var game: Camera3D = view.get_camera_3d()
			var mode: PhotoMode = PhotoMode.open_from(_menu(scene))
			if mode == null:
				return "It must open."
			if view.get_camera_3d() != mode.eye or not RoverController.input_blocked or not QuestsUI.other_panel_open(_tree()):
				return "It must look through its own camera, hold the rover and count as a panel."
			if game is IsoCamera and (view.get_camera_3d() as IsoCamera).target != (game as IsoCamera).target:
				return "What asks the screen's camera for its target must get the live one."
			mode._move(Vector2(1.0, 1.0))
			await _frames(3)
			if not is_instance_valid(mode) or not mode.is_inside_tree():
				return "Nothing wants the screen, so it must stay open."
			for node: Node in scene.find_children("*", "CanvasLayer", true, false):
				if node != mode and (node as CanvasLayer).offset.y > -10000.0:
					return "%s must be off the screen." % scene.get_path_to(node)
			for node: Node in scene.find_children("*", "Label3D", true, false):
				var label := node as Label3D
				if label.get_viewport() == view and label.billboard != BaseMaterial3D.BILLBOARD_DISABLED and label.layers != 0:
					return "%s must not be drawn." % scene.get_path_to(node)
			var eye: Camera3D = mode.eye
			mode.close()
			if view.get_camera_3d() != game or RoverController.input_blocked:
				return "Closing must give the view and the rover back at once."
			await _frames(3)
			if is_instance_valid(eye) or is_instance_valid(mode):
				return "It must be gone."
			return _difference(before, _looks(scene)))
		if problem != "":
			return "%s: %s" % [path.get_file(), problem]
	return ""


func test_the_menu_has_the_row_and_the_pick_opens_it() -> String:
	return await _in_scene(TUNNELS, func(scene: Node) -> String:
		var menu: ActionsMenuUI = _menu(scene)
		var rows: Array[Dictionary] = menu.rows().filter(func(row: Dictionary) -> bool: return row["action"] == ActionsMenuUI.PICTURE)
		if rows.size() != 1 or rows[0]["label"] != PhotoMode.TITLE:
			return "The menu must have one row for it, got %s." % [rows]
		var sent: Array[StringName] = []
		menu.sender = func(action: StringName) -> void: sent.append(action)
		menu.open()
		for button: Button in menu.buttons():
			if button.get_meta(&"action") == ActionsMenuUI.PICTURE:
				button.pressed.emit()
				break
		var mode := scene.get_node_or_null(^"PhotoMode") as PhotoMode
		if mode == null or menu.visible or not sent.is_empty():
			return "The pick must close the menu and open the photo mode, and send nothing on: %s." % [sent]
		if PhotoMode.open_from(menu) != null:
			return "It must not open twice."
		mode.close()
		return "" if not RoverController.input_blocked else "The rover must be free again.")


func test_a_scene_with_no_camera_says_so() -> String:
	var said: Array[String] = []
	var hear: Callable = func(text: String) -> void: said.append(text)
	GameState.phone_message.connect(hear)
	var bare := Node.new()
	_tree().root.add_child(bare)
	var made: PhotoMode = PhotoMode.open_from(bare)
	bare.free()
	GameState.phone_message.disconnect(hear)
	if _tree().root.get_camera_3d() != null:
		return ""  # something else owns the view: nothing to test here
	return "" if made == null and said == [PhotoMode.NO_VIEW] else "It must say why nothing opened: %s" % [said]


func test_the_pad_and_the_keys_work_it() -> String:
	return await _in_scene(PHOBOS, func(scene: Node) -> String:
		var root: Window = _tree().root
		var folder: String = _folder()
		var mode: PhotoMode = PhotoMode.open_from(_menu(scene))
		mode.folder = folder
		Input.action_press(&"ui_right")
		Input.action_press(&"setpoint_up")
		await _frames(3)
		Input.action_release(&"ui_right")
		Input.action_release(&"setpoint_up")
		if mode.pan.x <= 0.0 or absf(mode.pan.y) > 0.001 or mode.zoom >= 1.0:
			return "Right must move the view right and RB zoom in: %s, %s." % [mode.pan, mode.zoom]
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		var zoom: float = mode.zoom
		mode._on_mouse(wheel)
		var drag := InputEventMouseMotion.new()
		drag.button_mask = MOUSE_BUTTON_MASK_LEFT
		drag.relative = Vector2(40, 0)
		var pan: Vector2 = mode.pan
		mode._on_mouse(drag)
		if mode.zoom >= zoom or mode.pan.x >= pan.x:
			return "The wheel must zoom, and a drag pull the world along."
		root.push_input(_action(&"rover_fill"))
		if mode.page != PhotoMode.Page.ALBUM or not mode._panel_note.text == PhotoMode.EMPTY or not mode._again_button.has_focus():
			return "The postcards' key must open them, with a button in focus for a pad."
		root.push_input(_action(&"ui_cancel"))
		if mode.page != PhotoMode.Page.FRAME or root.gui_get_focus_owner() != null:
			return "Back must come back to the view, with nothing in focus."
		root.push_input(_action(&"ui_cancel"))
		if RoverController.input_blocked or not mode.is_queued_for_deletion():
			return "Back again must close it."
		return "")


func test_the_view_stays_near_the_player_and_never_shows_more() -> String:
	for want: Array in [[FARM, PhotoMode.FARM_M], [DOME, PhotoMode.DOME_M], [TUNNELS, PhotoMode.ZONE_M], [PHOBOS, PhotoMode.HUB_M],
			[SceneSwitcher.POLAR_SCENE, PhotoMode.ZONE_M], [SceneSwitcher.MOON_HUB_SCENE, PhotoMode.HUB_M], [SceneSwitcher.OWN_MOON_SCENE, PhotoMode.HUB_M],
			[SceneSwitcher.HULLABALOO_SCENE, PhotoMode.HUB_M],
			["res://scenes/nowhere.tscn", PhotoMode.ZONE_M]]:
		if PhotoMode.limit_m(want[0]) != want[1]:
			return "%s: the view may move %s m, not %s." % [want[0], want[1], PhotoMode.limit_m(want[0])]
	var held: int = BeltClaim.local_depth
	BeltClaim.local_depth = 1
	var below: float = PhotoMode.limit_m(BeltClaim.SCENE_PATH)
	BeltClaim.local_depth = held
	if below != PhotoMode.ZONE_M:
		return "Below a hub it is a zone's %s m, not %s." % [PhotoMode.ZONE_M, below]
	# The phone is in the pocket until it is taken out, and only then takes room from the view.
	var away: bool = GameSettings.put_away()
	if away:
		GameSettings.toggle_phone()
	var problem: String = await _in_scene(TUNNELS, func(scene: Node) -> String:
		var game := scene.get_node(^"WorldView/WorldViewport/World/IsoCamera") as Camera3D
		var world_view := scene.get_node(^"WorldView") as PhoneWorldView
		var clear: float = world_view.clear_rect().size.x / world_view.size.x
		var mode: PhotoMode = PhotoMode.open_from(_menu(scene))
		for way: Vector2 in [Vector2(500, 0), Vector2(0, -900), Vector2(-700, 700)]:
			mode._move(way)
			if mode.pan.length() > PhotoMode.ZONE_M + 0.001:
				return "It went %s m." % mode.pan.length()
		mode._zoom_by(100.0)
		await _frames(2)
		if clear >= 1.0 or mode.eye.size > game.size * clear + 0.001:
			return "In the dark it must show no wider a view than play does beside the phone: %s of %s." % [mode.eye.size, game.size]
		mode._zoom_by(0.0001)
		var closest: float = mode.zoom
		mode.close()
		return "" if is_equal_approx(closest, PhotoMode.CLOSEST) else "The closest is %s." % closest)
	if away:
		GameSettings.toggle_phone()
	return problem


func test_what_wants_the_screen_closes_it() -> String:
	return await _in_scene(PHOBOS, func(scene: Node) -> String:
		var panel := Control.new()
		panel.add_to_group(QuestsUI.MODAL_GROUP)
		panel.hide()
		(scene.get_node(^"UI") as CanvasLayer).add_child(panel)
		var wants: Dictionary[String, Array] = {
			"a panel": [func() -> void: panel.show(), func() -> void: panel.hide()],
			"02:00": [func() -> void: GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 2.0), Callable()],
			"the next day": [func() -> void: GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 7.0), Callable()],
			"another camera": [func() -> void: (scene.get(&"camera") as Camera3D).make_current(), Callable()],
		}
		for what: String in wants:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 12.0)
			var mode: PhotoMode = PhotoMode.open_from(_menu(scene))
			await _frames(2)
			if not is_instance_valid(mode) or mode.is_queued_for_deletion():
				return "Before %s it must stay open." % what
			(wants[what][0] as Callable).call()
			await _frames(2)
			if is_instance_valid(mode) or RoverController.input_blocked:
				return "%s must close it." % what
			if (scene.get_node(^"UI") as CanvasLayer).offset != Vector2.ZERO:
				return "%s: the HUD must be back." % what
			if (wants[what][1] as Callable).is_valid():
				(wants[what][1] as Callable).call()
		return "")


## A pass over the claim, or a suit nearly spent, puts the camera away; one that was there already does not.
func test_a_new_danger_closes_it() -> String:
	return await _in_scene(PHOBOS, func(scene: Node) -> String:
		var me: String = GameState.local_player_id
		var mode: PhotoMode = PhotoMode.open_from(_menu(scene))
		mode._path = SceneSwitcher.ICE_SCENE
		GameState.player_places[me] = [IceDepth.ZONE, 0]
		GameState.cold_since[me] = GameClock.elapsed_days
		if mode.must_close() or not mode.dangers().is_empty():
			return "Fresh from the airlock nothing is wrong: %s." % [mode.dangers()]
		GameState.cold_since[me] = GameClock.elapsed_days - 1.0
		if not mode.must_close() or mode.dangers() != [&"suit"]:
			return "A cold suit must close it: %s of 100." % GameState.cold_of(me)
		mode._known_dangers = mode.dangers()
		if mode.must_close():
			return "Opened in the cold, it must stay."
		GameState.cold_since.erase(me)
		mode._known_dangers.clear()
		mode._path = BeltClaim.SCENE_PATH
		var held: int = BeltClaim.local_depth
		BeltClaim.local_depth = 1
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 0.01
		while not BeltHazards.in_pass(1, GameClock.elapsed_days):
			GameClock.elapsed_days += 0.005
		var close: bool = mode.must_close()
		BeltClaim.local_depth = held
		mode.close()
		return "" if close else "A debris pass must close it.")


## The host is gone, or the recall takes the player home: the scene goes with the mode open.
func test_the_scene_can_go_at_any_moment() -> String:
	for wait: int in 4:
		var problem: String = await _in_scene(PHOBOS, func(scene: Node) -> String:
			var mode: PhotoMode = PhotoMode.open_from(_menu(scene))
			var folder: String = _folder()
			mode.folder = folder
			if wait > 0:
				mode.take()
			await _frames(wait)
			scene.free()
			await _frames(3)
			_remove(folder)
			return "" if not RoverController.input_blocked and not is_instance_valid(mode) else "Frame %d: the rover must be free." % wait)
		if problem != "":
			return problem
	return ""


func test_a_name_tag_that_comes_later_is_not_in_the_picture() -> String:
	return await _in_scene(PHOBOS, func(scene: Node) -> String:
		var mode: PhotoMode = PhotoMode.open_from(_menu(scene))
		var tag := Label3D.new()
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		scene.add_child(tag)
		var painted := Label3D.new()
		scene.add_child(painted)
		await _frames(2)
		if tag.layers != 0 or painted.layers == 0:
			return "A tag is hidden and a painted sign stays: %d, %d." % [tag.layers, painted.layers]
		tag.hide()  # the scene's own doing, while the picture is framed
		mode.close()
		return "" if tag.layers == 1 and not tag.visible else "The tag must be as the scene left it.")


func test_without_a_screen_it_says_so() -> String:
	if DisplayServer.get_name() != "headless":
		return ""
	return await _in_scene(PHOBOS, func(scene: Node) -> String:
		var mode: PhotoMode = PhotoMode.open_from(_menu(scene))
		mode.folder = _folder()
		mode.take()
		mode.take()  # pressed twice
		await _frames(PhotoMode.DRAW_FRAMES + 2)
		var said: String = mode._panel_note.text
		var made: bool = DirAccess.dir_exists_absolute(mode.folder)
		var ready: bool = mode.page == PhotoMode.Page.CARD and mode._again_button.has_focus() and not mode._shown_card.visible
		mode.close()
		return "" if said == Postcard.NO_PICTURE and ready and not made else "It must say there is no picture, got '%s'." % said)


func test_a_card_is_kept_shown_and_listed() -> String:
	return await _in_scene(PHOBOS, func(scene: Node) -> String:
		var mode: PhotoMode = PhotoMode.open_from(_menu(scene))
		mode.folder = _folder()
		mode._keep(_image(Postcard.CARD_PX))
		var kept: PackedStringArray = Postcard.all(mode.folder)
		var problem: String = ""
		if kept.size() != 1 or mode._panel_note.text != PhotoMode.SAVED % kept[0].get_file() or not mode._shown_card.visible:
			problem = "The card must be kept, shown and named: %s, '%s'." % [kept, mode._panel_note.text]
		for i: int in PhotoMode.ALBUM_SHOWN + 1:
			Postcard.save(_image(), mode.folder, MOMENT)
		var broken := FileAccess.open(mode.folder.path_join("postcard_99999999_000000.png"), FileAccess.WRITE)
		broken.store_string("not a picture")
		broken.close()
		mode._show_page(PhotoMode.Page.ALBUM)
		var shown: Array[Node] = mode._grid.get_children()
		if problem == "" and (shown.size() != PhotoMode.ALBUM_SHOWN or not (shown[0] as Button).has_focus()):
			problem = "The album shows the last %d that are pictures, the first in focus, got %d." % [PhotoMode.ALBUM_SHOWN, shown.size()]
		if problem == "":
			(shown[0] as Button).pressed.emit()
			if mode.page != PhotoMode.Page.CARD or not mode._shown_card.visible:
				problem = "A pick must show the card."
		_remove(mode.folder)
		mode.close()
		return problem)


func test_two_in_one_second_are_two_files() -> String:
	var folder: String = _folder()
	var paths: PackedStringArray = []
	for i: int in 3:
		var kept: Dictionary = Postcard.save(_image(Vector2i(64 + i, 40)), folder, MOMENT)
		if kept["problem"] != "":
			return "It must be kept: %s" % kept["problem"]
		paths.append(kept["path"])
	var listed: PackedStringArray = Postcard.all(folder)
	var problem: String = ""
	if paths[0].get_file() != "postcard_20261222_060504.png" or paths[0] == paths[1] or paths[1] == paths[2]:
		problem = "Each needs a name of its own: %s." % [paths]
	paths.reverse()
	if problem == "" and listed != paths:
		problem = "The newest comes first: %s." % [listed]
	for i: int in 3:
		var image: Image = Postcard.read(paths[i])
		if problem == "" and (image == null or image.get_size() != Vector2i(66 - i, 40)):
			problem = "%s must open as the picture it was." % paths[i]
	_remove(folder)
	return problem


func test_a_folder_that_cannot_be_written_gets_a_plain_message() -> String:
	if Postcard.save(null)["problem"] != Postcard.NO_PICTURE:
		return "No picture must say so."
	var in_the_way: String = _folder()
	var file := FileAccess.open(in_the_way, FileAccess.WRITE)
	file.store_string("a file where the folder should be")
	file.close()
	var kept: Dictionary = Postcard.save(_image(), in_the_way.path_join("cards"), MOMENT)
	DirAccess.remove_absolute(in_the_way)
	if kept["path"] != "" or kept["problem"] != Postcard.NO_FOLDER:
		return "It must say that the folder could not be made, got %s." % [kept]
	return "" if Postcard.all("user://no_such_postcards").is_empty() else "No folder holds no cards."


## Only the place, the time and the joke are on it, and they fit.
func test_the_card_says_where_and_when_and_nothing_else() -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 14.0)
	var when: String = Postcard.when_text()
	GameClock.elapsed_days = held
	if when != "Day 3, 14:00":
		return "The time reads '%s'." % when
	if Postcard.place_text(FARM) != Postcard.FARM_NAME or Postcard.place_text(PHOBOS) != "Phobos" or Postcard.place_text("res://scenes/nowhere.tscn") != Postcard.SOMEWHERE:
		return "The places read '%s', '%s'." % [Postcard.place_text(FARM), Postcard.place_text(PHOBOS)]
	var places: Array[String] = [Postcard.FARM_NAME, "Abandoned Colony Mine, depth 10"]
	for i: int in Postcard.LINES.size():
		var place: String = places[i % 2]
		var card: Control = Postcard.card(null, place, when, Postcard.line_for(i))
		_tree().root.add_child(card)
		await _frames(1)
		var texts: Array[String] = []
		var problem: String = ""
		for node: Node in card.find_children("*", "Label", true, false):
			var label := node as Label
			texts.append(label.text)
			var needs: float = label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
			if needs > label.size.x or not card.get_global_rect().encloses(label.get_global_rect()):
				problem = "'%s' does not fit the card." % label.text
		card.free()
		if problem != "":
			return problem
		if texts != [place, when, Postcard.LINES[i], "MARS"]:
			return "The card must say only this: %s." % [texts]
	return "" if Postcard.line_for(Postcard.LINES.size()) == Postcard.LINES[0] else "The lines take turns."
