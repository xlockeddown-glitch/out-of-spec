extends CanvasLayer
## Fishing is always closer to shore. Use the same spare key as flat stones.
const ACTION: StringName = &"rover_till"
const Rules: GDScript = preload("res://scripts/world/river_bottles.gd")
const View: GDScript = preload("res://scripts/world/bottle_view.gd")
var post: View
var world: PhoneWorldView
var prompt := ScopeTheme.button("", 21)
var page := Control.new()
var shell: FieldPanel
var hints := ScopeTheme.label("", ScopeTheme.INK, 22)
var message := ScopeTheme.label("", ScopeTheme.INK, 22)
var bays: Array[Button] = []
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
	shell = FieldPanel.build(page, "Which bay?", 720, true)
	shell.body.add_child(hints)
	var row := HBoxContainer.new()
	shell.body.add_child(row)
	for i: int in 3:
		var bay := Button.new()
		bay.custom_minimum_size.y = 142
		bay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bay.draw.connect(_draw_bay.bind(bay, i))
		bay.pressed.connect(send.bind(i))
		row.add_child(bay)
		bays.append(bay)
	shell.body.add_child(message)
	retry = shell.key("Send again", func() -> void: send(pick))
	close = shell.close_key("Close", dismiss)
	GameState.bottles_changed.connect(receipt)
	GameState.farm_loaded.connect(_reset)
	CoopSession.lost.connect(dismiss)
	CoopSync.stopped.connect(dismiss.unbind(1))
	CoopWalkers.forgotten.connect(dismiss)


func _reset() -> void:
	generation += 1
	waiting = false
	pick = -1
	day = -1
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
			GameState.phone_message.emit("New day! The last chart still awaits word." if waiting else "New day. The last chart was not confirmed." if pick >= 0 else "Fresh mail today!")
		dismiss()
		if not waiting:
			pick = -1
	if page.visible:
		if _blocked() or not ClaimCase.foot_of(GameState, who).is_finite() or who != GameState.local_player_id or GameState.place_of(who) != ZonePresence.FARM or CoopWalkers.is_in_area(who) or ClaimCase.foot_of(GameState, who).distance_to(origin) > 0.35:
			dismiss()
		shell.panel.custom_minimum_size.x = minf(720, page.size.x - 32)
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
	day = post.day
	slot = post.target()
	who = GameState.local_player_id
	origin = ClaimCase.foot_of(GameState, who)
	previous = get_viewport().gui_get_focus_owner()
	RoverController.input_blocked = true
	held.clear()
	seeded.clear()
	for action: StringName in [&"ui_accept", &"interact", &"ui_left", &"ui_right", &"ui_up", &"ui_down"]:
		if Input.is_action_pressed(action):
			seeded.append(action)
	for pad: int in Pads.connected():
		for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var tilt: float = Pads.axis_value(pad, axis)
			if absf(tilt) >= DialUI.STICK_REST:
				held[Vector2i(pad, axis)] = int(signf(tilt))
	chart = Rules.chart(day, slot, GameState.world_seed)
	hints.text = "Not by the %s. Not by %s." % [Rules.MARKS[chart.no_rock], ["", "one tree", "two trees", "three trees"][chart.no_tree]]
	message.text = "Try as often as you like." if pick < 0 else "No reply yet. Send it again."
	paid = false
	for bay: Button in bays:
		bay.disabled = false
		bay.queue_redraw()
	retry.visible = pick >= 0
	prompt.hide()
	page.show()
	(retry if retry.visible else bays[0]).grab_focus()


func send(bay: int) -> void:
	if not page.visible or waiting or paid or bay < 0 or bay >= 3 or PlaytestNotes.is_typing() or _blocked() or bays[bay].disabled:
		return
	waiting = true
	pick = bay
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
	paid = true
	pick = -1
	retry.hide()
	message.text = letter
	if page.visible and day == GameClock.get_day_index():
		guard = Time.get_ticks_msec() + 450
		close.grab_focus()
	else:
		GameState.phone_message.emit("Bottle saved. " + letter)


func reply(answer: String) -> void:
	waiting = false
	receipt()
	if paid:
		return
	if answer in ["", Rules.ALREADY]:
		message.text = "Saved. Waiting for the letter."
		paid = true
		retry.hide()
		if page.visible:
			close.grab_focus()
	elif answer in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
		message.text = "No reply yet. Send it again."
		retry.show()
		if page.visible:
			retry.grab_focus()
	else:
		if answer == Rules.WRONG:
			bays[pick].disabled = true
			bays[pick].queue_redraw()
			message.text = answer
			if page.visible:
				for bay: Button in bays:
					if not bay.disabled:
						bay.grab_focus()
						guard = Time.get_ticks_msec() + 350
						break
		else:
			message.text = "This try wasn't saved. " + answer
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
		var stops: Array = bays.filter(func(b: Button) -> bool: return not b.disabled)
		if retry.visible:
			stops.append(retry)
		stops.append(close)
		stops[posmod(stops.find(get_viewport().gui_get_focus_owner()) + step, stops.size())].grab_focus()


func _draw_bay(bay: Button, i: int) -> void:
	var mid: Vector2 = bay.size / 2
	var shore := PackedVector2Array()
	for j: int in range(-14, 15):
		shore.append(mid + Vector2(j * 5, -26 + 57 * cos(j * 0.11) + 2 * sin(j * 2 + i)))
	bay.draw_colored_polygon(shore, Color("#48a99c"))
	bay.draw_polyline(shore, View.PAPER, 4, true)
	for j: int in chart.trees[i]:
		var root: Vector2 = mid + Vector2((j - 1) * 23, -39)
		bay.draw_line(root, root + Vector2.DOWN * 9, View.CORK, 5)
		bay.draw_circle(root, 10, Color("#bada60"))
	for j: int in chart.rocks[i] + 1:
		var rock: Vector2 = mid + Vector2((j - chart.rocks[i] * 0.5) * 24, 46)
		bay.draw_line(rock, rock + Vector2.UP * (31 if chart.rocks[i] == 0 else 14), Color("#a89dbc"), 17)
	if bay.disabled:
		for sign_x: int in [-1, 1]:
			var arm := Vector2(52 * sign_x, 50)
			bay.draw_line(mid - arm, mid + arm, View.CORAL, 7, true)
