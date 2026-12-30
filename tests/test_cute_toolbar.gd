extends RefCounted

const Tool = FarmTools.Tool
const AREA := Rect2(0, 0, 760, 576)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _nine() -> FarmToolbar:
	var bar := FarmToolbar.new()
	_tree().root.add_child(bar)
	bar.tools = FarmTools.new()
	bar.tools.refresh(true)
	# Normally the player leaves the tractor tools behind to ride.
	bar.tools.slots.assign(FarmTools.NAMES.keys())
	bar.present(AREA, "", {})
	return bar


func test_each_tool_and_seed_has_its_own_picture() -> String:
	var bar := FarmToolbar.new()
	var pictures: Dictionary[String, Texture2D] = {}
	for tool: Tool in FarmTools.NAMES:
		# The ATV borrows the Trail board's picture until it has its own art.
		if tool == Tool.ATV:
			if bar._picture(tool) != bar._picture(Tool.TRAIL):
				bar.free()
				return "Wrong picture for atv"
		elif tool == Tool.SEEDS:
			for crop: String in GameState.crop_ids():
				bar._crop = crop
				pictures[crop] = bar._picture(tool)
		else:
			var id: String = FarmTools.NAMES[tool].to_lower()
			pictures["trail" if id == "trail board" else id] = bar._picture(tool)
	bar.free()
	var grey: Dictionary[String, PackedByteArray] = {}
	for id: String in pictures:
		var picture: Texture2D = pictures[id]
		if picture == null or picture.resource_path != "res://assets/ui/toolbar/%s.png" % id:
			return "Wrong picture for " + id
		var image: Image = picture.get_image()
		var bounds: Rect2i = image.get_used_rect()
		if not bounds.has_area() or not Rect2i(Vector2i.ZERO, image.get_size()).grow(-1).encloses(bounds):
			return id + " is empty or touches the edge"
		image.resize(44, 44, Image.INTERPOLATE_LANCZOS)
		# Only the electric scooter has a bolt above the back wheel.
		if id in ["scooter", "electric"] and (image.get_pixel(16, 18).a > 0.5) != (id == "electric"):
			return "Wrong scooter silhouette for " + id
		var solid: int = 0
		var sample := PackedByteArray()
		for y: int in 44:
			for x: int in 44:
				var pixel: Color = image.get_pixel(x, y)
				if pixel.a > 0.5:
					solid += 1
				sample.append(roundi(255 * lerpf(0.85, pixel.get_luminance(), pixel.a)))
		if solid < 300:
			return "Hardly any picture for " + id
		for other: String in grey:
			var apart: int = 0
			for i: int in sample.size():
				if absi(sample[i] - grey[other][i]) > 25:
					apart += 1
			if apart < 60:
				return "%s looks like %s in grey" % [id, other]
		grey[id] = sample
	return ""


func _click(bar: FarmToolbar, at: Vector2) -> bool:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = bar.get_global_transform() * at
	return bar.switch(click, AREA, false)


func _targets(bar: FarmToolbar) -> bool:
	for i: int in bar._slots.size():
		var expected := Rect2(i * 104 + 2, 32 if i == 1 else 40, 100, 78)
		if bar.slot_rect(i) != expected:
			return false
		for point: Vector2 in [expected.position + Vector2.ONE, expected.end - Vector2.ONE]:
			if not bar._has_point(point) or bar._slot_at(point) != i + 1:
				return false
		if bar._has_point(expected.position + Vector2(50, -1)) or bar._has_point(expected.end + Vector2(-50, 10)) or bar._has_point(expected.end - Vector2(0, 30)):
			return false
		# Only the picked tool hangs a tab below its tile.
		if bar._has_point(expected.end - Vector2(50, -5)) != (i == 1) or bar._has_point(expected.end - Vector2(10, -5)):
			return false
	return true


func test_hop_keeps_hit_boxes_and_accepts_another_click() -> String:
	var reduced: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var bar: FarmToolbar = _nine()
	bar.tools.pick(Tool.PROBE)
	bar.present(AREA, "", {})
	var ok: bool = _targets(bar) and bar._offset(Tool.PROBE) > 0
	bar._process(0.09)
	ok = ok and _targets(bar) and bar._offset(Tool.PROBE) < 0
	bar._process(0.23)
	ok = ok and _targets(bar) and is_zero_approx(bar._offset(Tool.PROBE))
	bar.tools.pick(Tool.STACK)
	bar.present(AREA, "", {})
	bar._process(0.03)
	ok = ok and _click(bar, bar.slot_rect(8).end - Vector2.ONE) and bar.tools.picked() == Tool.ELECTRIC
	bar.present(AREA, "", {})
	bar._process(0.07)
	ok = ok and bar._press > 0 and bar._offset(Tool.ELECTRIC) > 0
	bar.free()
	GameSettings.set_reduced_effects(reduced)
	return "" if ok else "A hop moved a target, missed a click or lost the press."


func test_reduced_effects_settles_every_motion() -> String:
	var reduced: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var bar: FarmToolbar = _nine()
	_click(bar, bar.slot_rect(1).get_center())
	bar.present(AREA, "", {})
	bar._new = [Tool.BOARD]
	bar._wiggle = FarmToolbar.WIGGLE
	bar._process(0.04)
	var moved: bool = bar._angle(Tool.BOARD) != 0 and bar._offset(Tool.PROBE) != 0
	GameSettings.set_reduced_effects(true)
	bar._process(0.01)
	var still: bool = bar._angle(Tool.BOARD) == 0 and bar._offset(Tool.PROBE) == 0
	_click(bar, bar.slot_rect(7).get_center())
	bar.present(AREA, "", {})
	still = still and bar._press == 0 and bar._hop == 0 and bar._wiggle == 0
	bar.free()
	GameSettings.set_reduced_effects(reduced)
	return "" if moved and still else "Reduced effects left a moving tool."


func test_a_hop_redraws_each_frame_then_stops() -> String:
	var reduced: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var bar: FarmToolbar = _nine()
	bar.set_process(false)
	await _tree().process_frame
	var draws: Array[int] = []
	bar.draw.connect(func() -> void: draws.append(1))
	bar.tools.pick(Tool.SURVEY)
	bar.present(AREA, "", {})
	for i: int in 6:
		bar._process(0.05)
		await _tree().process_frame
	var moving: int = draws.size()
	for i: int in 4:
		bar.present(AREA, "", {})
		bar._process(0.05)
		await _tree().process_frame
	bar.free()
	GameSettings.set_reduced_effects(reduced)
	return "" if moving >= 5 and draws.size() == moving else "Expected a draw for each frame of the hop, then none: %d, %d." % [moving, draws.size()]


func test_nine_tiles_and_their_counts_fit_beside_the_phone() -> String:
	var bar: FarmToolbar = _nine()
	var view := Vector2(1280, 720) / 1.25
	var clear := Rect2(0, 0, view.x * FieldPhoneHUD.left_anchor(view), view.y)
	bar.present(clear, "", {})
	var problems: PackedStringArray = []
	if not clear.encloses(bar.get_global_rect()):
		problems.append("the strip leaves the clear area")
	var strip := Rect2(Vector2.ZERO, bar.size)
	for i: int in bar._slots.size():
		var tool: Tool = bar._slots[i]
		bar._picked = tool
		if not strip.encloses(bar.slot_rect(i)) or not strip.encloses(bar._tab_rect(i)):
			problems.append("%s leaves the strip" % FarmTools.NAMES[tool])
		for count: int in ([0, 12, 999] if tool == Tool.SEEDS else [0]):
			bar._count = count
			var badge: Rect2 = bar._count_badge(tool)
			var title: String = FarmTools.NAMES[tool] + (" " + SP811.integer(count) if count > 0 else "")
			var wide: float = ScopeTheme.body_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var middle: float = 38.0 if badge.has_area() else 50.0
			var words := Rect2(middle - wide * 0.5, 51, wide, 18)
			if badge.has_area() != (tool == Tool.SEEDS and count == 0) or words.intersects(badge) or not Rect2(2, 0, 96, 74).encloses(words):
				problems.append("%s does not fit" % title)
	bar.free()
	return "; ".join(problems)


func test_a_tool_gained_behind_a_screen_wiggles_when_it_closes() -> String:
	var reduced: bool = GameSettings.reduced_effects()
	var blocks: Dictionary[Vector2i, bool] = GameState.found_blocks
	var problems: PackedStringArray = []
	for off: bool in [false, true]:
		GameSettings.set_reduced_effects(false)
		GameState.found_blocks = {}
		FarmTools._players.erase(GameState.local_player_id)
		var bar := FarmToolbar.new()
		_tree().root.add_child(bar)
		bar.set_process(false)
		bar.sync(true)
		bar.present(AREA, "", {})
		var screen := Control.new()
		screen.add_to_group(QuestsUI.MODAL_GROUP)
		_tree().root.add_child(screen)
		bar._process(0.05)
		GameState.found_blocks = {LowExpansionBlocks.cells(Shuttle.PHOBOS)[0]: true}
		for i: int in 20:
			bar.sync(true)
			bar.present(AREA, "", {})
			bar._process(0.05)
		if bar.visible or not bar._new.has(Tool.CHECK):
			problems.append("the screen should hide the bar with a new tool waiting")
		# The setting can change while the bar is hidden.
		GameSettings.set_reduced_effects(off)
		bar._process(0.05)
		GameSettings.set_reduced_effects(false)
		screen.free()
		bar._process(0.06)
		if not bar.visible or (bar._angle(Tool.CHECK) != 0) == off:
			problems.append("wrong motion after the screen closed, reduced %s" % off)
		for i: int in 5:
			bar._process(0.05)
		if bar._wiggle != 0 or bar._angle(Tool.CHECK) != 0 or bar._offset(Tool.CHECK) != 0 or bar._new.is_empty():
			problems.append("the wiggle should end by itself, before the banner")
		bar.free()
	FarmTools._players.erase(GameState.local_player_id)
	GameState.found_blocks = blocks
	GameSettings.set_reduced_effects(reduced)
	return "; ".join(problems)


func test_a_remembered_tool_rests_on_a_new_bar() -> String:
	var reduced: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var bar := FarmToolbar.new()
	_tree().root.add_child(bar)
	bar.tools = FarmTools.new()
	bar.tools.refresh(true)
	bar.tools.pick(Tool.SURVEY)
	bar.present(AREA, "", {})
	var rests: bool = bar._picked == Tool.SURVEY and bar._hop == 0 and bar._offset(Tool.SURVEY) == 0
	bar.tools.pick(Tool.HANDS)
	bar.present(AREA, "", {})
	var hops: bool = bar._hop > 0
	bar.free()
	GameSettings.set_reduced_effects(reduced)
	return "" if rests and hops else "Only a fresh pick should hop: rests %s, hops %s." % [rests, hops]


func test_a_click_on_the_picked_tab_stays_on_the_bar() -> String:
	var bar: FarmToolbar = _nine()
	bar.tools.pick(Tool.STACK)
	bar.present(AREA, "", {})
	var dot: Vector2 = bar.slot_rect(4).position + Vector2(50, 81)
	var ok: bool = _click(bar, dot) and bar.tools.picked() == Tool.STACK
	# The same spot under a tool that is not picked is still open ground.
	ok = ok and not _click(bar, bar.slot_rect(5).position + Vector2(50, 81)) and bar.tools.picked() == Tool.STACK
	bar.free()
	return "" if ok else "The picked tool's tab let a click through, or another tool grew one."


func test_only_a_low_or_flat_battery_shows_the_mark() -> String:
	var bar: FarmToolbar = _nine()
	var used: Variant = GameState.ride_used.get(GameState.local_player_id)
	var problems: PackedStringArray = []
	for part: float in [0.0, 0.7, 0.8, 1.0]:
		GameState.ride_used[GameState.local_player_id] = FirstWheels.RANGE_M * part
		bar.present(AREA, "", {})
		if bar._low_battery(Tool.ELECTRIC) != (part >= 0.8) or bar._low_battery(Tool.SCOOTER):
			problems.append("wrong mark at %s used (%d%%)" % [part, bar._charge])
	if used == null:
		GameState.ride_used.erase(GameState.local_player_id)
	else:
		GameState.ride_used[GameState.local_player_id] = used
	bar.free()
	return "; ".join(problems)


func test_lift_empty_count_and_stop_disc_have_separate_shapes() -> String:
	var bar: FarmToolbar = _nine()
	var pick: Rect2 = bar._face_rect(Tool.HANDS)
	var other: Rect2 = bar._face_rect(Tool.PROBE)
	var ok: bool = pick.encloses(other) and pick.size != other.size and bar.slot_rect(0).position.y < bar.slot_rect(1).position.y
	bar._count = 0
	var count: Rect2 = bar._count_badge(Tool.SEEDS)
	ok = ok and count.has_area() and not bar._stop_badge(Tool.SEEDS).has_area()
	bar._off[Tool.SEEDS] = "Needs tilled soil"
	var stop: Rect2 = bar._stop_badge(Tool.SEEDS)
	ok = ok and stop.has_area() and not stop.intersects(count) and other.encloses(stop) and other.encloses(count)
	bar._count = 2
	ok = ok and not bar._count_badge(Tool.SEEDS).has_area() and bar._stop_badge(Tool.SEEDS) == stop
	bar.free()
	return "" if ok else "Selection, zero seeds and unavailable need distinct shapes."


## Sends a real note through the box; `fails` makes the save fail. Returns where the message landed.
func _send_note(folder: String, fails: bool) -> Rect2:
	var toast: Label = PlaytestNotes._toast
	# A file cannot hold a folder.
	PlaytestNotes.base_dir = folder.path_join("block/in") if fails else folder.path_join("notes")
	toast.position = PlaytestNotes.TOAST_AT
	PlaytestNotes._open()
	PlaytestNotes._field.text = "hello"
	PlaytestNotes._close(true)
	return toast.get_global_rect()


func _note_folder() -> String:
	var folder: String = "user://cute_toolbar_notes_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(folder)
	FileAccess.open(folder.path_join("block"), FileAccess.WRITE).close()
	return folder


func _drop_notes(folder: String, base: String, scene: Node) -> void:
	PlaytestNotes._toast.hide()
	PlaytestNotes.base_dir = base
	_tree().current_scene = scene
	for file: String in DirAccess.get_files_at(folder.path_join("notes")):
		DirAccess.remove_absolute(folder.path_join("notes").path_join(file))
	for path: String in [folder.path_join("notes"), folder.path_join("block"), folder]:
		DirAccess.remove_absolute(path)


## Every name in `items` that the message covers, and "the edge" when it leaves the window.
func _covered(box: Rect2, items: Array) -> PackedStringArray:
	var bad: PackedStringArray = []
	if not _tree().root.get_visible_rect().encloses(box.grow(6)):
		bad.append("the edge")
	for item: Control in items:
		if item.is_visible_in_tree() and box.grow(6).intersects(item.get_global_rect()):
			bad.append(item.name)
	return bad


func test_note_and_error_clear_the_farm_even_with_tools_hidden() -> String:
	var fixture := preload("res://tests/test_look_closer.gd").new()
	return await fixture._on_farm(func(farm: Node) -> String:
		var window: Window = _tree().root
		var before: Vector2i = window.size
		var scale: float = window.content_scale_factor
		var scene: Node = _tree().current_scene
		var base: String = PlaytestNotes.base_dir
		var folder: String = _note_folder()
		_tree().current_scene = farm
		var toast: Label = PlaytestNotes._toast
		var was_away: bool = GameSettings.put_away()
		var bar: FarmToolbar = farm._toolbar
		var problems: PackedStringArray = []
		# The prompt and the bar stay where the test puts them.
		farm.set_process(false)
		farm.set_physics_process(false)
		bar.set_process(false)
		for pixels: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 1024), Vector2i(2560, 1080)]:
			window.size = pixels
			for zoom: float in [1.0, 1.25]:
				window.content_scale_factor = zoom
				for away: bool in [false, true]:
					GameSettings._config().set_value("phone", "put_away", away)
					farm._hud._switch(false)
					await fixture._frames(3)
					var phone: Control = farm._hud.strip.face if away else farm._hud
					for hidden: bool in [false, true]:
						bar.visible = not hidden
						for fails: bool in [false, true]:
							farm._verb_prompt.point_at(Vector2(125, 60), "Talk")
							var box: Rect2 = _send_note(folder, fails)
							if not toast.visible or toast.text.begins_with("Note NOT") != fails:
								problems.append("Wrong message: " + toast.text)
							for item: String in _covered(box, [bar, farm._hover_hint, phone, farm._verb_prompt]):
								problems.append("Note covers %s at %s" % [item, pixels])
		GameSettings._config().set_value("phone", "put_away", was_away)
		_drop_notes(folder, base, scene)
		window.content_scale_factor = scale
		window.size = before
		return "; ".join(problems))


func test_note_clears_prompts_and_readouts_away_from_the_farm() -> String:
	var root: Window = _tree().root
	var scene: Node = _tree().current_scene
	var base: String = PlaytestNotes.base_dir
	var folder: String = _note_folder()
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var picking: bool = root.physics_object_picking
	var blocked: bool = RoverController.input_blocked
	var problems: PackedStringArray = []
	# The readout each scene keeps at the top left.
	var places: Dictionary[String, String] = {
		SceneSwitcher.DOME_SCENE: "UI/StatusPanel", SceneSwitcher.PHOBOS_SCENE: "UI/ClockLabel",
		PhobosServiceTunnel.SCENE_PATH: "UI/ClockLabel", PhobosDeep.SCENE_PATH: "UI/ClockLabel",
		PhobosDeep2.SCENE_PATH: "UI/ClockLabel", DeimosDeep.SCENE_PATH: "UI/ClockLabel",
	}
	for path: String in places:
		var moon: String = Shuttle.DEIMOS if path == DeimosDeep.SCENE_PATH else Shuttle.PHOBOS
		GameState.shuttle_trips[GameState.local_player_id] = {"moon": moon, "ends_at": GameClock.elapsed_days + 5.0}
		var place: Node = (load(path) as PackedScene).instantiate()
		root.add_child(place)
		place.process_mode = Node.PROCESS_MODE_DISABLED
		_tree().current_scene = place
		var readout: Control = place.get_node(places[path])
		if readout is Label:
			# The frozen scene never writes its clock.
			readout.text = "Sol 12, 14:30"
		await _tree().process_frame
		if not readout.is_visible_in_tree() or not readout.get_global_rect().intersects(Rect2(PlaytestNotes.TOAST_AT, Vector2(200, 25))):
			problems.append("Test setup: no readout at the top left of " + path.get_file())
		var items: Array = [readout]
		var prompt: VerbPrompt = place.get(&"_verb_prompt") if &"_verb_prompt" in place else null
		if prompt != null:
			prompt.point_at(Vector2(125, readout.get_global_rect().end.y + 100), "Talk")
			items.append(prompt)
		for item: String in _covered(_send_note(folder, false), items):
			problems.append("Closing the box in %s covers %s" % [path.get_file(), item])
		if prompt != null:
			# The prompt moves onto the message while it shows.
			prompt.point_at(PlaytestNotes._toast.get_global_rect().get_center() + Vector2(0, 70), "Talk")
			if not prompt.get_global_rect().intersects(PlaytestNotes._toast.get_global_rect()):
				problems.append("Test setup: the prompt missed the message in " + path.get_file())
			await _tree().process_frame
			await _tree().process_frame
			for item: String in _covered(PlaytestNotes._toast.get_global_rect(), items):
				problems.append("A moving prompt in %s: covers %s" % [path.get_file(), item])
			if not prompt.visible or not PlaytestNotes._toast.visible:
				problems.append("Test setup: the prompt or the message went away in " + path.get_file())
		root.remove_child(place)
		place.free()
	GameState.shuttle_trips = trips
	root.physics_object_picking = picking
	RoverController.input_blocked = blocked
	Clickable.hovered = null
	_drop_notes(folder, base, scene)
	# A closed box still counts as typing until the next frame.
	await _tree().process_frame
	await _tree().process_frame
	return "; ".join(problems)
