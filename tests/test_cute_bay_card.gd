extends RefCounted

const River: GDScript = preload("res://tests/test_river_bottles_chart.gd")
const Rules: GDScript = preload("res://scripts/world/river_bottles.gd")
const Chart: GDScript = preload("res://scripts/ui/bottle_chart.gd")
const Picture: GDScript = preload("res://scripts/ui/bay_picture.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const Panels: GDScript = preload("res://tests/test_pad_stays.gd")
const ROCK: Array[String] = ["tall", "twin", "three"]


func _parts(holder: Control, id: String, count: int, bounds: Rect2, seen: Array[Rect2]) -> String:
	var pictures: Array[Node] = holder.find_children("*", "TextureRect", false, false)
	if pictures.size() != count:
		return "Expected %d %s, drew %d." % [count, id, pictures.size()]
	for part: TextureRect in pictures:
		if not part.visible or part.texture.resource_path != "res://assets/ui/bottle_chart/%s.png" % id:
			return "Expected %s, saw %s." % [id, part.texture]
		var box: Rect2 = part.get_global_rect()
		if not bounds.encloses(box) or box.size.x < 18:
			return "%s is too small or outside its card: %s in %s." % [id, box, bounds]
		for other: Rect2 in seen:
			if other.intersects(box):
				return "%s overlaps another mark." % id
		seen.append(box)
	return ""


func _check(card: Chart, map: Dictionary) -> String:
	card.chart = map
	card._fill()
	for i: int in 3:
		var bay: Picture = card.bays[i]
		var seen: Array[Rect2] = []
		var why: String = _parts(bay.trees, "tree", map.trees[i], bay.get_global_rect(), seen)
		if why == "":
			why = _parts(bay.rocks, ROCK[map.rocks[i]], map.rocks[i] + 1, bay.get_global_rect(), seen)
		if why != "":
			return why
	var first: String = "Not by the %s." % Rules.MARKS[map.no_rock]
	var second: String = "Not by %s." % ["", "one tree", "two trees", "three trees"][map.no_tree]
	if card.hints[0].text != first or card.hints[1].text != second:
		return "The notes should say %s %s" % [first, second]
	var problem: String = _parts(card.icons[0], ROCK[map.no_rock], map.no_rock + 1, card.icons[0].get_global_rect(), [])
	if problem != "":
		return problem
	return _parts(card.icons[1], "tree", map.no_tree, card.icons[1].get_global_rect(), [])


func test_every_chart_and_both_notes() -> String:
	return await River.new()._chart_run(func(world: RefCounted, _farm: Node, card: Chart, _said: Array) -> String:
		card.open()
		await world._frames(4)
		var seen: Dictionary[String, bool] = {}
		# Six orders of each row and two different bays ruled out, in order.
		for value: int in 10000:
			var map: Dictionary = Rules.chart(1, 0, value)
			if seen.has(str(map)):
				continue
			seen[str(map)] = true
			var why: String = _check(card, map)
			if why != "":
				return "%s %s" % [map, why]
			if seen.size() == 216:
				return ""
		return "Only %d of 216 charts covered." % seen.size())


func test_rock_outlines() -> String:
	# Measure the opaque silhouettes even under the headless renderer.
	var last: float = INF
	for rock: Texture2D in Picture.ROCKS:
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(rock.resource_path)) != OK:
			return "Cannot read " + rock.resource_path
		var size: Vector2 = image.get_used_rect().size
		var aspect: float = size.y / size.x
		if last - aspect < 0.15:
			return "Rock outlines are too alike: %s and %s." % [last, aspect]
		last = aspect
	return ""


func _click(key: Button) -> void:
	for down: bool in [true, false]:
		var press := InputEventMouseButton.new()
		press.position = key.get_global_rect().get_center()
		press.global_position = press.position
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = down
		key.get_viewport().push_input(press, true)


func test_immediate_requests_and_close() -> String:
	return await TextSize.new()._at(1.25, func() -> String:
		return await River.new()._chart_run(_answers))


func _answers(world: RefCounted, _farm: Node, card: Chart, _said: Array) -> String:
	var right: int = Rules.answer(card.post.day, card.post.target(), GameState.world_seed)
	var wrong: int = (right + 1) % 3
	var sent: Array[int] = []
	FarmCommands.remote = func(action: StringName, args: Array) -> String:
		if action == &"read_bottle":
			sent.append(args[2])
		return "" if args[2] == right else Rules.WRONG
	for reduced: bool in [false, true]:
		GameSettings.set_reduced_effects(reduced)
		card.open()
		await world._frames(4)
		var first: Picture = card.bays[0]
		first.highlight(false)
		first.highlight(true)
		first._process(0.1)
		if (first.lift > 0 and first.glint > 0) == reduced:
			return "Focus lift or glint disagrees with reduced effects."
		sent.clear()
		FarmCommands.guest = true
		_click(card.bays[wrong])
		var missed: Picture = card.bays[wrong]
		missed._process(0.04)
		if sent != [wrong] or missed.mark != Picture.Mark.WRONG or (missed.shake != 0) == reduced:
			return "Wrong bay: request delayed or shake missing. Sent %s." % [sent]
		_click(card.bays[right])
		FarmCommands.guest = false
		var got: Picture = card.bays[right]
		got._process(0.08)
		if sent != [wrong, right] or got.mark != Picture.Mark.RIGHT or (got.hop > 0) == reduced:
			return "Right bay: request delayed or hop missing. Sent %s." % [sent]
		_click(card.close)
		if card.page.visible:
			return "The hop held Close."
		for bay: Picture in card.bays:
			if reduced and bay.is_processing():
				return "Still moving with reduced effects."
			bay._process(0.49)
			if bay.is_processing() or bay.shake or bay.hop or bay.lift or bay.glint:
				return "Motion lasted half a second."
	return ""


func _clear_key(button: Button) -> String:
	var badge: Label = button.get_node("PadGlyph")
	var font: Font = button.get_theme_font(&"font")
	var width: float = font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size")).x
	var left: float = (button.size.x - width) / 2
	if not badge.is_visible_in_tree() or badge.text != "B" or badge.get_rect().end.x + 6 >= left:
		return "%s badge ends at %s, words start at %s." % [button.text, badge.get_rect().end.x, left]
	return ""


func test_phone_and_lost_reply() -> String:
	var sizes: RefCounted = preload("res://tests/test_wide_screens.gd").new()
	var why: String = await sizes._shaped(Vector2i(1280, 720), func() -> String:
		return await TextSize.new()._at(1.25, func() -> String:
			return await River.new()._chart_run(_lost)))
	Controls.reset_shown()
	return why


func _lost(world: RefCounted, _farm: Node, card: Chart, _said: Array) -> String:
	Controls.last_device = Controls.Device.PAD
	Controls.pad_present_override = true
	Controls.reset_shown()
	card.open()
	await world._frames(4)
	var why: String = _clear_key(card.close)
	if why != "":
		return why
	var asked: Array[Array] = []
	FarmCommands.remote = func(_action: StringName, args: Array) -> String:
		asked.append(args)
		return ZonePresence.NO_ANSWER
	FarmCommands.guest = true
	_click(card.bays[1])
	FarmCommands.guest = false
	await world._frames(4)
	if not card.retry.is_visible_in_tree() or not card.retry.has_focus() or card.retry.text != "Send again" or card.bays[1].mark != Picture.Mark.PICKED:
		return "Lost reply did not keep the pick and offer Send again."
	var room: Rect2 = card.world.clear_rect()
	if room.size.x >= card.page.size.x or not room.encloses(card.shell.panel.get_global_rect().grow(12)):
		return "With the phone open: %s in %s." % [card.shell.panel.get_global_rect(), room]
	FarmCommands.guest = true
	_click(card.retry)
	FarmCommands.guest = false
	var attempt: Array = [card.day, card.slot, 1]
	if asked != [attempt, attempt]:
		return "Send again sent %s." % [asked]
	return ""


func test_two_other_close_keys() -> String:
	var pads: RefCounted = Panels.new()
	var before: Controls.Device = Controls.last_device
	var pad: bool = Controls.pad_present_override
	var why: String = ""
	for panel: String in ["Trader", "Controls guide"]:
		why = await pads._on_a_late_farm(func(holder: Node) -> String:
			Controls.pad_present_override = true
			Controls.last_device = Controls.Device.PAD
			Controls.reset_shown()
			var page: Control = await pads._open(panel, holder)
			await pads._frames()
			for button: Button in page.find_children("*", "Button", true, false):
				if button.text.begins_with("CLOSE") and button.is_visible_in_tree():
					return _clear_key(button)
			return "No Close on " + panel)
		if why != "":
			break
	Controls.last_device = before
	Controls.pad_present_override = pad
	Controls.reset_shown()
	return why


func test_waiting_keeps_all_three_ways_out() -> String:
	var river: River = River.new()
	return await river._chart_run(func(world: RefCounted, _farm: Node, card: Chart, said: Array) -> String:
		for way: int in 3:
			card.open()
			await world._frames(3)
			var right: int = river._right(card)
			FarmCommands.guest = true
			FarmCommands.remote = func(_action: StringName, _args: Array) -> String:
				await river.released
				return ZonePresence.NO_ANSWER
			_click(card.bays[right])
			FarmCommands.guest = false
			if not card.waiting or card.bays[right].mark != Picture.Mark.WAITING:
				return "No waiting mark before the reply."
			match way:
				0:
					_click(card.close)
				1:
					card._input(world._press(KEY_ESCAPE))
				2:
					var back := InputEventJoypadButton.new()
					back.button_index = JOY_BUTTON_B
					back.pressed = true
					card._input(back)
			if card.page.visible or RoverController.input_blocked:
				return "Cannot leave while waiting with way %d." % way
			said.clear()
			river.released.emit()
			if card.page.visible or said != ["No reply yet. Send it again."]:
				return "The late answer changed: %s." % [said]
		return "")
