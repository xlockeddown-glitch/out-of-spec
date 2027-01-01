extends CanvasLayer
## Fishing is always closer to shore. Use the same spare key as flat stones.
const ACTION: StringName = &"rover_till"
const Rules: GDScript = preload("res://scripts/world/river_bottles.gd")
const View: GDScript = preload("res://scripts/world/bottle_view.gd")
const Picture: GDScript = preload("res://scripts/ui/bay_picture.gd")
var post: View
var world: PhoneWorldView
var prompt := ScopeTheme.button("", 21)
var page := Control.new()
var center := CenterContainer.new()
var shell := FieldPanel.new()
var hints: Array[Label] = []
var icons: Array[Control] = []
var message := NotebookUI._words("", NotebookSticker.INK, 27)
var bays: Array[Picture] = []
var retry: Button
var close: Button
var held: Dictionary[Vector2i, int] = {}
var day: int = -1
var slot: int = -1
var pick: int = -1
var who: String
var origin: Vector2
var chart: Dictionary
var waiting: bool
var paid: bool
var guard: int
var previous: Control
var generation: int
var expired: bool
var seeded: Array[StringName] = []


func _ready() -> void:
	name = "BottleChart"
	post.usable = _available
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	prompt.theme = ScopeTheme.theme()
	prompt.focus_mode = Control.FOCUS_NONE
	prompt.pressed.connect(open)
	prompt.hide()
	add_child(prompt)
	page.hide()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(page)
	_build_card()
	GameState.bottles_changed.connect(receipt)
	GameState.farm_loaded.connect(_reset)
	CoopSession.lost.connect(dismiss)
	CoopSync.stopped.connect(dismiss.unbind(1))
	CoopWalkers.forgotten.connect(dismiss)


func _build_card() -> void:
	var shade := ColorRect.new()
	shade.color = Color(ScopeTheme.SHADOW, 0.59)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_child(shade)
	page.add_child(center)
	shell.panel = PanelContainer.new()
	var sheet: PanelContainer = shell.panel
	center.add_child(sheet)
	var paper := ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.PAPER_EDGE, 2, 14, 18)
	paper.border_width_bottom = 6
	sheet.add_theme_stylebox_override(&"panel", paper)
	sheet.draw.connect(_stationery)
	shell.body = FieldPanel.stack(sheet, 12)
	var column: VBoxContainer = shell.body
	var title := NotebookUI._words("Which bay?", NotebookSticker.INK, 47)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var notes := _row(column)
	for i: int in 2:
		var slip := PanelContainer.new()
		slip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tint: Color = NotebookSticker.COLOURS[3 if i == 0 else 5]
		slip.add_theme_stylebox_override(&"panel", ScopeTheme.box(tint, tint.darkened(0.13), 1, 9, 5))
		notes.add_child(slip)
		var line := _row(slip)
		var cross := Control.new()
		cross.custom_minimum_size.x = 42
		cross.draw.connect(_strike.bind(cross, i))
		line.add_child(cross)
		line.add_theme_constant_override(&"separation", 5)
		var holder := CenterContainer.new()
		holder.custom_minimum_size = Vector2(94, 58)
		line.add_child(holder)
		var icon := Control.new()
		holder.add_child(icon)
		icons.append(icon)
		var words := NotebookUI._words("", NotebookSticker.INK, 27)
		line.add_child(words)
		hints.append(words)
	var row := _row(column)
	for i: int in 3:
		var bay: Picture = Picture.new()
		bay.pressed.connect(send.bind(i))
		row.add_child(bay)
		bays.append(bay)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(message)
	shell.footer = _row(column)
	shell.footer.alignment = BoxContainer.ALIGNMENT_END
	retry = _key(shell.footer, "Send again", func() -> void: send(pick))
	close = _key(shell.footer, "Close", dismiss)
	FieldPanel.close_badge(close)


func _stationery() -> void:
	var sheet: PanelContainer = shell.panel
	var rim := ScopeTheme.box(NotebookPaper.CLOTH, NotebookPaper.CLOTH_DARK, 3, 22, 0)
	rim.draw_center = false
	rim.set_border_width_all(12)
	sheet.draw_style_box(rim, Rect2(Vector2.ZERO, sheet.size).grow(11))
	for y: float in [88.0, sheet.size.y - 68]:
		sheet.draw_line(Vector2(18, y), Vector2(sheet.size.x - 18, y), NotebookPaper.RULE, 2)
	var stamp := Vector2(sheet.size.x - 62, 47)
	sheet.draw_circle(stamp, 29, NotebookSticker.COLOURS[5], true, -1, true)
	sheet.draw_arc(stamp, 30, 0, TAU, 48, NotebookPaper.CLOTH, 2, true)
	sheet.draw_texture_rect(Picture.BOTTLE, Rect2(stamp - Vector2(18, 24), Vector2(36, 48)), false)
	sheet.draw_set_transform(Vector2(24, 13), -0.55)
	sheet.draw_rect(Rect2(-49, -12, 98, 24), NotebookPaper.TAPE)
	for i: int in 6:
		sheet.draw_line(Vector2(-35 + 15 * i, -12), Vector2(-43 + 15 * i, 12), NotebookPaper.TAPE_STRIPE, 4, true)
	sheet.draw_set_transform(Vector2.ZERO)


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	parent.add_child(row)
	return row


func _key(parent: Control, words: String, action: Callable) -> Button:
	var button := NotebookUI._paper_button(words, NotebookSticker.COLOURS[3], false)
	var ring := ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.CLOTH_DARK, 3, 14, 0)
	ring.draw_center = false
	ring.set_expand_margin_all(4)
	button.add_theme_stylebox_override(&"focus", ring)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _fit() -> void:
	center.size = world.clear_rect().size
	shell.panel.custom_minimum_size.x = minf(884, center.size.x - 44)


func _fill() -> void:
	hints[0].text = "Not by the %s." % Rules.MARKS[chart.no_rock]
	hints[1].text = "Not by %s." % ["", "one tree", "two trees", "three trees"][chart.no_tree]
	Picture.group(icons[0], Picture.ROCKS[chart.no_rock], chart.no_rock + 1, 25, 6)
	Picture.group(icons[1], Picture.TREE, chart.no_tree, 25, 6)
	for i: int in 2:
		var icon: Control = icons[i]
		icon.custom_minimum_size = icon.size
	for i: int in bays.size():
		bays[i].fill(chart.trees[i], chart.rocks[i], pick == i)


func _strike(on: Control, note: int) -> void:
	var at: Vector2 = on.size / 2
	var ink := NotebookPaper.CLOTH_DARK
	if note == 1:
		on.draw_circle(at, 15, ink, false, 3, true)
	else:
		on.draw_line(at - Vector2(11, 11), at + Vector2(11, 11), ink, 4, true)
	on.draw_line(at - Vector2(11, -11), at + Vector2(11, -11), ink, 4, true)


func _reset() -> void:
	generation += 1
	waiting = false
	pick = -1
	day = -1
	paid = false
	held.clear()
	seeded.clear()
	guard = 0
	dismiss()


func dismiss() -> void:
	if page.visible:
		page.hide()
		RoverController.input_blocked = false
		if is_instance_valid(previous) and previous.is_visible_in_tree() and not QuestsUI.other_panel_open(get_tree()):
			previous.grab_focus()


func _exit_tree() -> void:
	if page.visible:
		RoverController.input_blocked = false


func _blocked() -> bool:
	return get_tree().paused or QuestsUI.other_panel_open(get_tree(), page) or get_tree().has_group(ConversationUI.GROUP)


func _available() -> bool:
	return not page.visible and not waiting and not RoverController.input_blocked and not PlaytestNotes.is_typing() and not _blocked()


func _process(_delta: float) -> void:
	if day >= 0 and not expired and day != GameClock.get_day_index():
		expired = true
		if page.visible or pick >= 0:
			GameState.phone_message.emit("New day! The last chart hasn't been confirmed yet." if waiting else "New day. The last chart was not confirmed." if pick >= 0 else "Fresh mail today!")
		dismiss()
		if not waiting:
			pick = -1
	if page.visible:
		if _blocked() or not ClaimCase.foot_of(GameState, who).is_finite() or who != GameState.local_player_id or GameState.place_of(who) != ZonePresence.FARM or CoopWalkers.is_in_area(who) or ClaimCase.foot_of(GameState, who).distance_to(origin) > 0.35:
			dismiss()
		_fit()
		for bay: Picture in bays:
			var ready: bool = not paid and not waiting and not bay.disabled
			bay.highlight(ready and bay.has_focus(), ready and bay.is_hovered())
		return
	prompt.visible = _available() and post.target() >= 0
	if prompt.visible:
		prompt.text = VerbPrompt.text_for("Scoop out the bottle", ACTION)
		var room: Vector2 = world.clear_rect().size
		prompt.size = Vector2(minf(room.x - 20, 390), 48)
		prompt.position = Vector2((room.x - prompt.size.x) * 0.5, room.y - 158)


func open() -> void:
	if not _available() or post.target() < 0:
		return
	var same: bool = day == post.day and slot == post.target() and who == GameState.local_player_id
	if not same:
		pick = -1
	expired = false
	guard = 0
	day = post.day
	slot = post.target()
	who = GameState.local_player_id
	origin = ClaimCase.foot_of(GameState, who)
	previous = get_viewport().gui_get_focus_owner()
	RoverController.input_blocked = true
	held.clear()
	seeded.clear()
	for action: StringName in [&"ui_accept", &"interact", &"ui_left", &"ui_right", &"ui_up", &"ui_down"]:
		if Pads.is_action_down(action):
			seeded.append(action)
	for pad: int in Pads.connected():
		for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var tilt: float = Pads.axis_value(pad, axis)
			if absf(tilt) >= DialUI.STICK_REST:
				held[Vector2i(pad, axis)] = int(signf(tilt))
	chart = Rules.chart(day, slot, GameState.world_seed)
	_fit()
	_fill()
	message.text = "Try as often as you like." if pick < 0 else "No reply yet. Send it again."
	paid = false
	retry.visible = pick >= 0
	prompt.hide()
	page.show()
	(retry if retry.visible else bays[0]).grab_focus()


func send(bay: int) -> void:
	if not page.visible or waiting or paid or bay < 0 or bay >= 3 or PlaytestNotes.is_typing() or _blocked() or bays[bay].disabled:
		return
	if pick >= 0 and pick != bay:
		bays[pick].show_mark(Picture.Mark.OPEN)
	waiting = true
	pick = bay
	bays[bay].show_mark(Picture.Mark.WAITING)
	var stamp: int = generation
	message.text = "Sending…"
	var answer: String = await FarmCommands.request(&"read_bottle", [day, slot, bay])
	if is_inside_tree() and stamp == generation:
		reply(answer)


func receipt() -> void:
	if day < 0 or pick < 0 or who != GameState.local_player_id:
		return
	var letter: String = Rules.letter(Rules.receipts(GameState.bottle_post, who), day, slot)
	if letter.is_empty():
		return
	if not paid:
		_mark_right()
	paid = true
	pick = -1
	retry.hide()
	message.text = letter
	if page.visible and day == GameClock.get_day_index():
		guard = Time.get_ticks_msec() + 450
		close.grab_focus()
	else:
		GameState.phone_message.emit("Bottle saved. " + letter)


# A receipt can belong to an earlier try, so the rules say which bay it was, not the newest pick.
func _mark_right() -> void:
	var right: int = Rules.answer(day, slot, GameState.world_seed)
	for i: int in bays.size():
		if i == right:
			bays[i].show_mark(Picture.Mark.RIGHT)
		elif bays[i].mark in [Picture.Mark.PICKED, Picture.Mark.WAITING]:
			bays[i].show_mark(Picture.Mark.OPEN)


func reply(answer: String) -> void:
	waiting = false
	receipt()
	if paid:
		return
	if answer in ["", Rules.ALREADY]:
		message.text = "Saved. Waiting for the letter."
		_mark_right()
		paid = true
		retry.hide()
		if page.visible:
			close.grab_focus()
	elif answer in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
		message.text = "No reply yet. Send it again."
		bays[pick].show_mark(Picture.Mark.PICKED)
		retry.show()
		if page.visible:
			retry.grab_focus()
	else:
		if answer == Rules.WRONG:
			bays[pick].disabled = true
			bays[pick].show_mark(Picture.Mark.WRONG)
			message.text = answer
			if page.visible:
				for bay: Button in bays:
					if not bay.disabled:
						bay.grab_focus()
						guard = Time.get_ticks_msec() + 350
						break
		else:
			bays[pick].show_mark(Picture.Mark.OPEN)
			message.text = "This try wasn't saved. " + answer
			# Send again is about to hide, and a hidden key would take the focus with it.
			if page.visible and retry.has_focus():
				bays[pick].grab_focus()
				guard = Time.get_ticks_msec() + 350
		retry.hide()
		pick = -1
	if expired and not paid:
		message.text = "New day. The last chart was not confirmed." if pick >= 0 else "New day. The last chart wasn't saved."
		pick = -1
	if not page.visible or expired:
		GameState.phone_message.emit(message.text)


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing() or event is InputEventMouse:
		return
	if not page.visible:
		if event.is_action_pressed(ACTION) and _available() and post.target() >= 0:
			get_viewport().set_input_as_handled()
			open()
		return
	for action: StringName in seeded.duplicate():
		if event.is_action_released(action):
			seeded.erase(action)
		elif event.is_action_pressed(action, true):
			get_viewport().set_input_as_handled()
			return
	var step: int = 0
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		var key := Vector2i(event.device, event.axis)
		if absf(event.axis_value) < DialUI.STICK_REST:
			held.erase(key)
			return
		step = int(signf(event.axis_value))
		get_viewport().set_input_as_handled()
		if absf(event.axis_value) < DialUI.STICK_PUSH or held.get(key) == step:
			return
		held[key] = step
	elif not event.is_pressed() or event is InputEventKey and (event.keycode == KEY_F11 or event.physical_keycode == KEY_F11):
		return
	else:
		for action: StringName in [&"open_pause", &"open_actions", &"open_quests", &"open_coop", &"open_skills", &"open_controls", &"inventory", &"open_picker", &"open_tags"]:
			if event.is_action_pressed(action) and not event.is_action_pressed(&"ui_cancel"):
				dismiss()
				return
		get_viewport().set_input_as_handled()
		if event.is_echo():
			return
		if event.is_action_pressed(&"ui_cancel"):
			dismiss()
		elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_prev"):
			step = -1
		elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next"):
			step = 1
		elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact"):
			var focus := get_viewport().gui_get_focus_owner() as Button
			if focus and page.is_ancestor_of(focus) and not focus.disabled and Time.get_ticks_msec() >= guard:
				focus.pressed.emit()
	if step and not waiting and not paid:
		guard = 0
		var stops: Array[Button] = []
		for bay: Picture in bays:
			if not bay.disabled:
				stops.append(bay)
		if retry.visible:
			stops.append(retry)
		stops.append(close)
		stops[posmod(stops.find(get_viewport().gui_get_focus_owner()) + step, stops.size())].grab_focus()
