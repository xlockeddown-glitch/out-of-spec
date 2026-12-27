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


func _check(world: RefCounted, card: Chart, map: Dictionary) -> String:
	card.chart = map
	card._fill()
	await world._frames(1)
	for i: int in 3:
		var bay: Picture = card.bays[i]
		var seen: Array[Rect2] = []
		var why: String = _parts(bay.trees, "tree", map.trees[i], bay.get_global_rect(), seen)
		if why == "":
			why = _parts(bay.rocks, ROCK[map.rocks[i]], map.rocks[i] + 1, bay.get_global_rect(), seen)
		if why != "":
			return why
		for tree: Control in bay.trees.get_children():
			for rock: Control in bay.rocks.get_children():
				if tree.get_global_rect().end.y > rock.get_global_rect().position.y:
					return "The rocks belong below the trees."
	var first: String = "Not by the %s." % Rules.MARKS[map.no_rock]
	var second: String = "Not by %s." % ["", "one tree", "two trees", "three trees"][map.no_tree]
	if card.hints[0].text != first or card.hints[1].text != second:
		return "The notes should say %s %s" % [first, second]
	var problem: String = _parts(card.icons[0], ROCK[map.no_rock], map.no_rock + 1, card.icons[0].get_global_rect(), [])
	if problem != "":
		return problem
	problem = _parts(card.icons[1], "tree", map.no_tree, card.icons[1].get_global_rect(), [])
	if problem != "":
		return problem
	for i: int in 2:
		var slip: Control = card.hints[i].get_parent().get_parent()
		if not slip is PanelContainer:
			return "Note %d has no slip." % i
		for part: Control in card.icons[i].get_children():
			if not slip.get_global_rect().encloses(part.get_global_rect()) or part.get_global_rect().end.x > card.hints[i].get_global_rect().position.x:
				return "The picture on note %d is outside its slip or over its words: %s in %s." % [i, part.get_global_rect(), slip.get_global_rect()]
	return ""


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
			var why: String = await _check(world, card, map)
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
		if got.is_processing() == reduced:
			return "The hop should run on after Close, but not with reduced effects."
		var why: String = await _settles(card)
		if why != "":
			return "After closing: " + why
		# Closed in the middle of a shake and opened again at once.
		card.open()
		await world._frames(2)
		FarmCommands.guest = true
		_click(missed)
		FarmCommands.guest = false
		missed.shake = 4.0
		_click(card.close)
		card.open()
		if not card.page.visible or missed.shake or missed.mark != Picture.Mark.OPEN:
			return "Opened again, the old shake is still there."
		await world._frames(1)
		if not reduced and (not card.bays[0].active or not card.bays[0].is_processing()):
			return "Opened again, the focused bay does not move."
		why = await _settles(card)
		if why != "":
			return "Opened again: " + why
		if not card.bays[0].active:
			return "The focus look went away with the motion."
		card.dismiss()
	return ""


# Real frames only: the pictures have to stop by themselves within half a second.
func _settles(card: Chart) -> String:
	var tree: SceneTree = card.get_tree()
	var spent: float = 0
	while spent < 0.5:
		await tree.process_frame
		spent += tree.root.get_process_delta_time()
	for bay: Picture in card.bays:
		if bay.is_processing() or bay.shake or bay.hop or bay.lift or bay.glint:
			return "a bay still moves after half a second."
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
	var why: String = await _small(func() -> String:
		return await River.new()._chart_run(_lost))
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


# The largest text in a small window.
func _small(body: Callable) -> String:
	var sizes: RefCounted = preload("res://tests/test_wide_screens.gd").new()
	return await sizes._shaped(Vector2i(1280, 720), func() -> String:
		return await TextSize.new()._at(1.25, body))


func _in_bounds(page: Control, close: Button) -> String:
	if not is_equal_approx(page.get_tree().root.content_scale_factor, 1.25):
		return "The text is not at its largest."
	var footer: Control = close.get_parent()
	var panel: Control = footer
	while panel != page and not (panel is PanelContainer and panel.theme_type_variation == ScopeTheme.SHELL):
		panel = panel.get_parent()
	if panel == page:
		return "Close is not on a panel."
	var screen: Rect2 = page.get_viewport_rect()
	if not screen.encloses(panel.get_global_rect()):
		return "The panel at %s leaves the screen %s." % [panel.get_global_rect(), screen]
	if not panel.get_global_rect().encloses(footer.get_global_rect()):
		return "The footer at %s leaves the panel %s." % [footer.get_global_rect(), panel.get_global_rect()]
	for key: Node in footer.get_children():
		if key is Control and key.visible and not footer.get_global_rect().grow(0.5).encloses(key.get_global_rect()):
			return "%s leaves the footer." % key
	return ""


func test_two_other_close_keys() -> String:
	var pads: RefCounted = Panels.new()
	var before: Controls.Device = Controls.last_device
	var pad: bool = Controls.pad_present_override
	var why: String = ""
	for panel: String in ["Trader", "Controls guide"]:
		why = await _small(func() -> String: return await pads._on_a_late_farm(func(holder: Node) -> String:
			Controls.pad_present_override = true
			Controls.last_device = Controls.Device.PAD
			Controls.reset_shown()
			var page: Control = await pads._open(panel, holder)
			await pads._frames()
			for button: Button in page.find_children("*", "Button", true, false):
				if button.text.begins_with("CLOSE") and button.is_visible_in_tree():
					var badge: String = _clear_key(button)
					return badge if badge != "" else _in_bounds(page, button)
			return "No Close on " + panel))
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


# Every mark on the card, by bay.
func _marks(card: Chart) -> Array[int]:
	var out: Array[int] = []
	for bay: Picture in card.bays:
		out.append(bay.mark)
	return out


func _only_right(right: int) -> Array[int]:
	var out: Array[int] = [Picture.Mark.OPEN, Picture.Mark.OPEN, Picture.Mark.OPEN]
	out[right] = Picture.Mark.RIGHT
	return out


func _letters() -> int:
	return Rules.receipts(GameState.bottle_post, GameState.local_player_id).size()


## The first try was right but its answer got lost. Its receipt lands while another bay is on its way.
func test_a_changed_pick_and_the_first_receipt() -> String:
	var river: River = River.new()
	return await river._chart_run(func(world: RefCounted, _farm: Node, card: Chart, said: Array) -> String:
		card.open()
		await world._frames(3)
		var right: int = river._right(card)
		var other: int = (right + 1) % 3
		var before: int = _letters()
		var asked: Array[int] = []
		FarmCommands.remote = func(_action: StringName, args: Array) -> String:
			asked.append(args[2])
			if asked.size() == 1:
				return ZonePresence.NO_ANSWER
			await river.released
			return GameState.read_bottle(args[0], args[1], args[2], GameState.local_player_id)
		FarmCommands.guest = true
		_click(card.bays[right])
		_click(card.bays[other])
		FarmCommands.guest = false
		if asked != [right, other] or card.bays[other].mark != Picture.Mark.WAITING or card.bays[right].mark != Picture.Mark.OPEN:
			return "The second pick: sent %s, marks %s." % [asked, _marks(card)]
		# The host did hear the first try.
		var got: String = GameState.read_bottle(card.day, card.slot, right, GameState.local_player_id)
		if got != "" or _marks(card) != _only_right(right) or not card.close.has_focus():
			return "The first receipt ('%s') left marks %s, right is %d." % [got, _marks(card), right]
		var letter: String = card.message.text
		if letter not in Rules.LETTERS:
			return "No letter, but '%s'." % letter
		river.released.emit()
		GameState.bottles_changed.emit()
		if card.waiting or _marks(card) != _only_right(right) or card.message.text != letter or card.retry.visible:
			return "The second answer changed the card: '%s', marks %s." % [card.message.text, _marks(card)]
		if asked.size() != 2 or _letters() != before + 1 or not said.is_empty():
			return "%d requests, %d letters, said %s." % [asked.size(), _letters() - before, said]
		return "")


func test_already_marks_the_right_bay() -> String:
	var river: River = River.new()
	return await river._chart_run(func(world: RefCounted, _farm: Node, card: Chart, _said: Array) -> String:
		card.open()
		await world._frames(3)
		var right: int = river._right(card)
		FarmCommands.remote = river._later(Rules.ALREADY)
		FarmCommands.guest = true
		_click(card.bays[(right + 1) % 3])
		FarmCommands.guest = false
		return "" if _marks(card) == _only_right(right) else "Marks %s, right is %d." % [_marks(card), right])


func test_a_second_submit_after_waiting() -> String:
	var river: River = River.new()
	return await river._chart_run(func(world: RefCounted, _farm: Node, card: Chart, said: Array) -> String:
		card.open()
		await world._frames(3)
		var right: int = river._right(card)
		var before: int = _letters()
		var asked: Array[int] = []
		FarmCommands.remote = func(_action: StringName, args: Array) -> String:
			asked.append(args[2])
			if asked.size() == 1:
				await river.released
				return ZonePresence.NO_ANSWER
			FarmCommands.guest = false
			return GameState.read_bottle(args[0], args[1], args[2], GameState.local_player_id)
		FarmCommands.guest = true
		_click(card.bays[right])
		_click(card.bays[right])
		_click(card.bays[(right + 1) % 3])
		FarmCommands.guest = false
		if asked != [right] or card.bays[right].mark != Picture.Mark.WAITING:
			return "While waiting: sent %s, marks %s." % [asked, _marks(card)]
		_click(card.close)
		card.open()
		if card.page.visible:
			return "Opened again before the answer."
		river.released.emit()
		said.clear()
		await world._frames(2)
		card.open()
		if not card.retry.has_focus() or card.bays[right].mark != Picture.Mark.PICKED:
			return "Opened again: marks %s, Send again visible %s." % [_marks(card), card.retry.visible]
		FarmCommands.guest = true
		_click(card.retry)
		FarmCommands.guest = false
		GameState.bottles_changed.emit()
		if asked != [right, right] or _letters() != before + 1 or _marks(card) != _only_right(right) or card.message.text not in Rules.LETTERS or not said.is_empty():
			return "Sent %s, %d letters, marks %s, '%s', said %s." % [asked, _letters() - before, _marks(card), card.message.text, said]
		return "")


func test_a_refusal_after_send_again_keeps_the_focus() -> String:
	var river: River = River.new()
	return await river._chart_run(func(world: RefCounted, _farm: Node, card: Chart, _said: Array) -> String:
		card.open()
		await world._frames(3)
		FarmCommands.guest = true
		FarmCommands.remote = river._later(ZonePresence.NO_ANSWER)
		_click(card.bays[2])
		FarmCommands.remote = river._later("Stand on the riverbank.")
		var had: bool = card.retry.has_focus()
		card.retry.pressed.emit()
		FarmCommands.guest = false
		if not had or card.retry.visible:
			return "Send again: focused before %s, still visible %s." % [had, card.retry.visible]
		var focus: Control = card.get_viewport().gui_get_focus_owner()
		if focus != card.bays[2] or card.bays[2].disabled:
			return "The focus went to %s." % focus
		return "")


## A resting mouse and the focus on different bays: only the one Accept sends wears the ring.
func test_the_focused_bay_stands_out_from_the_mouse() -> String:
	return await River.new()._chart_run(func(world: RefCounted, _farm: Node, card: Chart, _said: Array) -> String:
		card.open()
		await world._frames(3)
		var root: Window = card.get_tree().root
		var move := InputEventMouseMotion.new()
		move.position = card.bays[2].get_global_rect().get_center()
		move.global_position = move.position
		root.push_input(move, true)
		card._input(world._press(KEY_RIGHT))
		await world._frames(2)
		var over: bool = card.bays[2].is_hovered()
		var lines: Array[int] = []
		var edges: Array[int] = []
		for bay: Picture in card.bays:
			var frames: Array[StyleBoxFlat] = bay.frames()
			lines.append(frames.size())
			edges.append(frames[0].border_width_left)
		var asked: Array[int] = []
		FarmCommands.remote = func(_action: StringName, args: Array) -> String:
			asked.append(args[2])
			return ZonePresence.NO_ANSWER
		FarmCommands.guest = true
		card._input(world._press(KEY_ENTER))
		FarmCommands.guest = false
		move = move.duplicate()
		move.position = Vector2(-10, -10)
		move.global_position = move.position
		root.push_input(move, true)
		if not over:
			return "The mouse is not over the last bay."
		if asked != [1] or lines != [1, 2, 1] or edges[1] <= edges[2]:
			return "Accept sent %s, lines %s, edges %s." % [asked, lines, edges]
		return "")


func _held(pad: bool, down: bool, echo: bool = false) -> void:
	var event: InputEvent
	if pad:
		event = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
	else:
		event = InputEventKey.new()
		event.keycode = KEY_SPACE
		event.physical_keycode = KEY_SPACE
		event.echo = echo
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _right_key() -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_RIGHT
		event.physical_keycode = KEY_RIGHT
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


## Holding Accept across the open, the answer and the way out never presses what comes next.
func test_held_accept_needs_a_fresh_press() -> String:
	for pad: bool in [false, true]:
		var why: String = await River.new()._chart_run(_hold.bind(pad))
		_held(pad, false)
		if why != "":
			return "%s: %s" % ["Pad A" if pad else "Space", why]
	return ""


func _hold(world: RefCounted, _farm: Node, card: Chart, _said: Array, pad: bool) -> String:
	var under := Button.new()
	card.add_child(under)
	var under_pressed: Array[bool] = []
	under.pressed.connect(func() -> void: under_pressed.append(true))
	var right: int = Rules.answer(card.post.day, card.post.target(), GameState.world_seed)
	var asked: Array[int] = []
	FarmCommands.remote = func(_action: StringName, args: Array) -> String:
		asked.append(args[2])
		# The real answer, so this bottle is gone from the river after.
		FarmCommands.guest = false
		return GameState.read_bottle(args[0], args[1], args[2], GameState.local_player_id)
	under.grab_focus()
	# Space is also the scoop key, so this press may open the card by itself.
	_held(pad, true)
	if not Input.is_action_pressed(&"ui_accept"):
		return "The button is not held."
	card.open()
	await world._frames(2)
	FarmCommands.guest = true
	# A held key repeats, and a second press can come without a release.
	_held(pad, true, true)
	_held(pad, true)
	FarmCommands.guest = false
	if not card.page.visible or not asked.is_empty():
		return "Held since before the card opened, it sent %s." % [asked]
	_held(pad, false)
	var wrong: int = (right + 1) % 3
	card.bays[wrong].grab_focus()
	FarmCommands.guest = true
	_held(pad, true)
	if asked != [wrong]:
		FarmCommands.guest = false
		return "A fresh press sent %s, not %d." % [asked, wrong]
	_held(pad, true, true)
	FarmCommands.guest = false
	if asked != [wrong] or card.bays[wrong].has_focus():
		return "Held through the answer, it sent %s." % [asked]
	_held(pad, false)
	if Time.get_ticks_msec() < card.guard:
		_right_key()
		if card.guard:
			return "Moving to another bay should end the short pause."
	else:
		return "The answer should start a short pause."
	card.guard = Time.get_ticks_msec() + 60000
	card.dismiss()
	card.open()
	card.bays[right].grab_focus()
	FarmCommands.guest = true
	_held(pad, true)
	FarmCommands.guest = false
	_held(pad, true, true)
	if asked != [wrong, right] or not card.page.visible or not card.close.has_focus():
		return "Held through the right answer: sent %s, open %s." % [asked, card.page.visible]
	_held(pad, false)
	card.guard = 0
	_held(pad, true)
	if card.page.visible or not under.has_focus():
		return "A fresh press should close the card and give the focus back: open %s, focus %s." % [card.page.visible, card.get_viewport().gui_get_focus_owner()]
	if not pad:
		_held(pad, true, true)
	_held(pad, false)
	if not under_pressed.is_empty() or card.page.visible:
		return "Held through the way out, it pressed what is below."
	_held(pad, true)
	_held(pad, false)
	if asked != [wrong, right]:
		return "The last press sent %s." % [asked]
	# Space scoops the next bottle by the reeds. Pad A presses the button below.
	if not pad:
		return "" if card.page.visible and under_pressed.is_empty() else "A fresh Space should open the next bottle."
	return "" if under_pressed == [true] else "A fresh press should reach the button below once, got %s." % [under_pressed]
