extends RefCounted
## Slice 1271: what a new player sees first. The title is paper over a picture of the farm with one
## clear main key, the first-days sheet shows two steps, and the beam, the square and the clock say
## once what they mean.

const TitleScene: PackedScene = preload("res://scenes/title_menu.tscn")
const Earn: GDScript = preload("res://tests/test_earn_tractor.gd")
const Watch: GDScript = preload("res://tests/test_phone_watch.gd")
const Phone: GDScript = preload("res://tests/test_phone_readable.gd")
const HOST: String = "player_1"


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _frames(count: int = 3) -> void:
	for i: int in count:
		await _root().get_tree().process_frame


func _with_title(body: Callable) -> String:
	var held: Array = [GameClock.paused, GameClock.seconds_per_day, CoopScenes._note]
	var size: Vector2i = _root().size
	var title: Control = TitleScene.instantiate() as Control
	_root().add_child(title)
	var problem: Variant = await body.call(title)
	title.free()
	_root().size = size
	GameClock.paused = held[0]
	GameClock.seconds_per_day = held[1]
	CoopScenes._note = held[2]
	return problem if problem is String else "The test stopped early."


func test_the_title_has_one_main_key() -> String:
	return await _with_title(func(title: Control) -> String:
		for day: int in [0, 4]:
			title._save = {"day": day} if day > 0 else {}
			for child: Node in title.get_children():
				if child != title._scenery:
					child.free()
			title._build()
			title._show_main()
			var first := title._main_buttons.get_child(0) as Button
			var main: Array = title._main_buttons.get_children().filter(func(key: Node) -> bool: return key is Button and key.theme_type_variation == ScopeTheme.MAIN_KEY)
			if main != [first] or not first.has_focus() or first.text.begins_with("CONTINUE") != (day > 0) or (day == 0 and first.text != "NEW FARM"):
				return "With day %d saved the main key is '%s' of %s." % [day, first.text, main]
		return "")


func test_the_picture_stays_when_the_menu_is_built_again() -> String:
	return await _with_title(func(title: Control) -> String:
		var picture: TitleScenery = title._scenery
		title._rebuild()
		await _frames()
		if title._scenery != picture or not is_instance_valid(picture) or title.find_children("*", "SubViewport", true, false).size() + picture.find_children("*", "SubViewport", true, false).size() < 1:
			return "The picture was built twice or lost."
		if picture.layer >= 0:
			return "The picture must be behind the menu, on a layer of its own."
		return "" if picture._people.size() == TitleScenery.PLACES.size() else "%d people in the picture." % picture._people.size())


func test_on_a_phone_every_key_of_the_menu_shows() -> String:
	return await _with_title(func(title: Control) -> String:
		_root().size = Vector2i(844, 390)
		var late: String = await Phone._until_the_phone_looks([title])
		if late != "":
			return late
		if not PhoneZoom.is_small():
			return ""  # No window to make small here.
		var room := Rect2(Vector2.ZERO, title.get_viewport().get_visible_rect().size).grow(1.0)
		for key: Node in title._main_buttons.get_children():
			var box: Rect2 = (key as Control).get_global_transform_with_canvas() * Rect2(Vector2.ZERO, (key as Control).size)
			if (key as Control).visible and not room.encloses(box):
				return "'%s' is at %s in %s." % [key.get("text"), box, room]
		return "")


func _with_sheet(body: Callable) -> String:
	var held: Array = [QuickStart.path, GameState.tractor_job, GameState.tilled_cells, GameState.plantings, GameState.action_counts, GameState.local_player_id, GameClock.elapsed_days, RoverController.input_blocked]
	QuickStart.path = "user://test_title_sheet.cfg"
	GameState.tilled_cells = {}
	GameState.plantings = {}
	GameState.action_counts = {}
	GameState.local_player_id = HOST
	GameState.tractor_job = GameState.TRACTOR_JOB_WALK
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 8.0)
	var problem: Variant = await body.call()
	DirAccess.remove_absolute(QuickStart.path)
	QuickStart.path = held[0]
	GameState.tractor_job = held[1]
	GameState.tilled_cells = held[2]
	GameState.plantings = held[3]
	GameState.action_counts = held[4]
	GameState.local_player_id = held[5]
	GameClock.elapsed_days = held[6]
	RoverController.input_blocked = held[7]
	return problem if problem is String else "The test stopped early."


func _shown(sheet: QuickStart) -> Array[int]:
	var out: Array[int] = []
	for i: int in sheet._lines.size():
		if sheet._lines[i].is_visible_in_tree():
			out.append(i)
	return out


func test_the_sheet_shows_this_step_and_the_next() -> String:
	return await _with_sheet(func() -> String:
		var asks: Array[Callable] = [
			func() -> void: pass,
			func() -> void: GameState.tractor_job = GameState.TRACTOR_JOB_DONE,
			func() -> void: GameState.tilled_cells[Vector3i(1, 0, 1)] = true,
			func() -> void: GameState.action_counts = {HOST: {"plant_crop": {"count": 1}}},
			func() -> void: GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 8.0),
		]
		var want: Array = [[0, 1], [2, 3], [3, 4], [4, 5], [5, 6]]
		for i: int in asks.size():
			asks[i].call()
			var sheet := QuickStart.new()
			_root().add_child(sheet)
			await _frames()
			var got: Array[int] = _shown(sheet)
			sheet._dismiss()
			await _frames()
			if got != Array(want[i], TYPE_INT, &"", null):
				return "At point %d the sheet shows %s." % [i, got]
		return "")


func test_the_rest_of_the_sheet_opens_with_a_key_or_a_click() -> String:
	return await _with_sheet(func() -> String:
		var sheet := QuickStart.new()
		_root().add_child(sheet)
		await _frames()
		for press: StringName in [&"ui_up", &"ui_accept"]:
			var event := InputEventAction.new()
			event.action = press
			event.pressed = true
			sheet._input(event)
		if not sheet.visible or _shown(sheet).size() != 7:
			return "Up and accept show %s." % [_shown(sheet)]
		await _frames()
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = sheet._more.get_global_transform_with_canvas() * (sheet._more.size * 0.5)
			sheet._input(click)
		if not sheet.visible or _shown(sheet).size() != 2:
			return "A click on the key shows %s." % [_shown(sheet)]
		sheet._close.grab_focus()
		var close := InputEventAction.new()
		close.action = &"ui_accept"
		close.pressed = true
		sheet._input(close)
		return "" if not sheet.visible else "Close no longer closes it.")


func test_the_beam_and_the_square_are_explained_once() -> String:
	var held: Array = [FirstLook.path, FirstLook.on]
	FirstLook.path = "user://test_first_looks.cfg"
	DirAccess.remove_absolute(FirstLook.path)
	var out: String = Earn.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var rover: RoverController = farm._rover
		var beam := rover.get_node("Antenna/UplinkBeam") as UplinkBeam
		var square := TillOutline.new()
		beam.visible = true
		rover.has_line_of_sight = true
		FirstLook.on = true
		if FirstLook.due(rover, square) != "":
			return "Explained to somebody on foot."
		CoopWalkers.out.erase(HOST)
		FirstLook.on = false
		if FirstLook.due(rover, square) != "":
			return "Explained on a farm no title menu opened."
		FirstLook.on = true
		square.visible = false
		var said: Array[String] = [FirstLook.due(rover, square), FirstLook.due(rover, square)]
		square.visible = true
		said.append_array([FirstLook.due(rover, square), FirstLook.due(rover, square)] as Array[String])
		FirstLook._read = ""  # As after a restart.
		said.append(FirstLook.due(rover, square))
		square.free()
		var want: Array[String] = [FirstLook.words("beam"), "", FirstLook.words("square"), "", ""]
		return "" if said == want else "Said %s." % [said])
	DirAccess.remove_absolute(FirstLook.path)
	FirstLook.path = held[0]
	FirstLook.on = held[1]
	FirstLook._read = ""
	return out


func test_the_clock_says_why_when_it_changes() -> String:
	return await Watch.new()._with_watch(func(hud: FieldPhoneHUD) -> String:
		hud.strip.clear()
		hud.push_log("BRAM: Good morning.")
		hud.push_log("NANA: Good morning.")
		hud._clock_noted_day = -1
		hud._clock_cause = ""
		hud._hedge_for("relay_timebase")
		var said: String = hud.strip.body.text
		if not said.contains("guess the time") or not said.contains("Calibrate the Relay Mast Timebase") or said.count(".") != 1:
			return "The phone says '%s' when the clock changes." % said
		return "")
