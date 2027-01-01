class_name SnowPage
extends Control

var slot: int
var picks := PackedStringArray(["Round", "None", "Smile", "Twigs"])
var game: SnowStack
var keys: Array[Button] = []
var paper := NotebookPaper.new()
var preview := MeshInstance3D.new()
var _picture := SubViewportContainer.new()
var _hint := NotebookUI._words("", NotebookSticker.INK, 32)
var _drop: Button
var _build: Button
var _back: Button
var _held := Pads.left_stick()
var _before: Control
var _block: bool
var _closed := false
var _waiting := false
var _ticket := 0
var _lost: Array = []
var _age := 0.0

func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	_before = get_viewport().gui_get_focus_owner()
	_block = RoverController.input_blocked
	RoverController.input_blocked = true
	mouse_force_pass_scroll_events = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(paper)
	resized.connect(_fit)
	_fit()
	GameState.farm_loaded.connect(close)
	CoopSession.late_answer.connect(_late)
	_label("Build a snow friend", Vector2(58, 69), 48)
	_label("Snow test", Vector2(660, 69), 48)
	for i: int in 4:
		var y := 150 + i * 137
		_label(["Body", "Hat", "Face", "Arms"][i], Vector2(58, y - (12 if PhoneZoom.is_small() else 6)), 32)
		var options: Array = SnowPlay.PARTS[i]
		var group := ButtonGroup.new()
		var width := 480.0 / options.size()
		for j: int in options.size():
			var word: String = options[j]
			var key := _key(word, Vector2(54 + j * width, y + 37), width - 8, _choose.bind(i, word))
			key.add_theme_font_size_override(&"font_size", 22 if i == 1 else 28)
			for state: StringName in [&"normal", &"pressed", &"hover", &"hover_pressed"]:
				var face := key.get_theme_stylebox(state) as StyleBoxFlat
				face.content_margin_top = 38
				face.content_margin_left = 2
				face.content_margin_right = 2
			key.size.y = 88
			key.toggle_mode = true
			key.button_group = group
			key.button_pressed = picks[i] == word
			key.draw.connect(_icon.bind(key, i, j))
			keys.append(key)
	_picture.position = Vector2(653, 151)
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	paper.add_child(_picture)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.size = Vector2i(426, 342)
	_picture.add_child(view)
	view.add_child(preview)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.18
	camera.position = Vector3(0, 1.62, 4)
	camera.rotation.x = -0.18
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	sun.light_energy = 0.88
	view.add_child(sun)
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = NotebookPaper.PAPER
	camera.environment.ambient_light_energy = 0.46
	_choose(0, picks[0])
	_hint.position = Vector2(641, 502)
	_hint.size = Vector2(452, 88)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paper.add_child(_hint)
	_build = _key("Build it", Vector2(653, 616), 200, _ask)
	_drop = _key("Stack", Vector2(653, 616), 200, _press)
	_drop.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	# A nudged stick stays on Stack. Not now still takes a click, and Esc or B leaves.
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_drop.set_focus_neighbor(side, ^".")
	_drop.focus_next = ^"."
	_drop.focus_previous = ^"."
	_drop.hide()
	_back = _key("Not now", Vector2(883, 616), 200, close)
	_back.grab_focus()
	paper.draw.connect(_stack)

func _fit() -> void:
	var room := Vector2(size.x * FieldPhoneHUD.left_anchor(size), size.y)
	paper.scale = Vector2.ONE * minf(room.x / (NotebookPaper.SIZE.x + 36), room.y / (NotebookPaper.SIZE.y + 36))
	paper.position = (room - NotebookPaper.SIZE * paper.scale) / 2

func _label(words: String, at: Vector2, points: int) -> void:
	var label := NotebookUI._words(words, NotebookSticker.INK, points)
	label.position = at
	paper.add_child(label)

func _key(words: String, at: Vector2, wide: float, press: Callable) -> Button:
	var key := NotebookUI._paper_button(words, NotebookSticker.COLOURS[2], false)
	key.add_theme_font_size_override(&"font_size", 28)
	var ring := ScopeTheme.focus_box(12)
	ring.shadow_size = 0
	ring.draw_center = false
	ring.border_color = NotebookSticker.INK
	key.add_theme_stylebox_override(&"focus", ring)
	key.position = at
	key.size = Vector2(wide, 72)
	key.pressed.connect(press)
	paper.add_child(key)
	PhoneZoom.tall(key)
	return key

func _icon(key: Button, row: int, choice: int) -> void:
	var ink := NotebookSticker.INK
	var p := Vector2(key.size.x / 2, 16)
	if key.button_pressed:
		key.draw_rect(Rect2(Vector2.ONE * 4, key.size - Vector2.ONE * 8), NotebookPaper.CLOTH, false, 4)
		key.draw_polyline(PackedVector2Array([Vector2(9, 16), Vector2(16, 22), Vector2(25, 10)]), ink, 4)
	if row == 0:
		key.draw_circle(p, [9, 13, 6][choice], ink)
		if choice == 0:
			key.draw_circle(p + Vector2.DOWN * 9, 7, ink)
	elif key.text == "None":
		key.draw_line(p - Vector2(10, 0), p + Vector2(10, 0), ink, 3)
	elif row == 1:
		key.draw_rect(Rect2(p - Vector2(11, 6), Vector2(22, 15)), ink)
		if choice == 3:
			key.draw_circle(p + Vector2.UP * 8, 6, ink)
		else:
			key.draw_arc(p, 14, 0, PI if choice == 1 else 0.3, 12, ink, 4)
	elif row == 2:
		for side: int in [-1, 1]:
			key.draw_circle(p + Vector2(side * 10, -3), 3, ink)
		key.draw_arc(p + Vector2.DOWN * 4, 6, 0, [PI, TAU, 0.6][choice], 12, ink, 3)
	else:
		key.draw_line(p + Vector2(-10, 10), p + Vector2(7, -7), ink, 4)
		if choice == 0:
			key.draw_line(p, p - Vector2(5, 9), ink, 4)
		else:
			key.draw_arc(p + Vector2(7, -7), 6, 0, TAU, 10, ink, 3)

func _choose(i: int, word: String) -> void:
	picks[i] = word
	preview.mesh = SnowPlayView.friend_mesh("/".join(picks))
	_hint.text = " • ".join(picks)

func _ask() -> void:
	if _waiting or _closed or _ticket:
		return
	_waiting = true
	_back.grab_focus()
	_build.hide()
	for key: Button in keys:
		key.focus_mode = FOCUS_NONE
		key.mouse_filter = MOUSE_FILTER_IGNORE
	_hint.text = "Checking the stand..."
	var mode := MinigameSettings.Mode.OFF if GameSettings.reduced_effects() else MinigameSettings.mode()
	var reply: Dictionary = await FarmCommands.request(&"snow_start", [slot, GameClock.get_day_index(), "/".join(picks), mode])
	if _closed:
		return
	_waiting = false
	if not reply.ok:
		if reply.get("reason") == ZonePresence.NO_ANSWER:
			FarmCommands.request(&"snow_cancel", [0])
		_answer(reply)
		return
	_ticket = reply.ticket
	if mode in [MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.OFF]:
		_finish(3)
		return
	game = SnowStack.new(mode)
	_picture.hide()
	_drop.show()
	_drop.grab_focus()
	_hint.text = "Stack each ball in the middle."

func _land() -> void:
	SnowPlayView.sound(self, preload("res://assets/sounds/farm_snowball.wav"))

func _press() -> void:
	if game and not GameClock.paused and game.step(0, true):
		_land()

func _stack() -> void:
	if not game:
		return
	var center := Vector2(863, 445)
	paper.draw_line(center, center - Vector2(0, 275), NotebookPaper.CLOTH, 5)
	var count := floori(game.elapsed / 2) + int(game.landed)
	for i: int in 3:
		if i > count:
			break
		var p := center - Vector2(0, i * 76) if i < count else center + Vector2(game.sway() * 155, -245)
		paper.draw_circle(p, 50 - i * 5, NotebookSticker.INK)
		paper.draw_circle(p, 46 - i * 5, NotebookSticker.COLOURS[5])

func _process(delta: float) -> void:
	if _closed or PlaytestNotes.is_typing() or GameClock.paused:
		return
	if game:
		if game.step(delta, false):
			_land()
		paper.queue_redraw()
		if game.elapsed >= 6:
			_finish(game.hits)
	elif not GameSettings.reduced_effects():
		_age += delta
		preview.rotation.y = 0.56 * sin(_age)

func _finish(hits: int) -> void:
	game = null
	paper.queue_redraw()
	_picture.show()
	_drop.hide()
	_back.grab_focus()
	_waiting = true
	_hint.text = "Checking..."
	var reply: Dictionary = await FarmCommands.request(&"snow_finish", [_ticket, hits])
	if _closed:
		return
	_waiting = false
	if reply.get("reason") in [FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER]:
		_lost = [_ticket, hits]
		_hint.text = "No reply yet. It may be built."
	else:
		_answer(reply)

func _late(action: StringName, args: Array, answer: Variant) -> void:
	if not _closed and action == &"snow_finish" and not _lost.is_empty() and args == _lost and answer is Dictionary:
		_answer(answer)

func _answer(reply: Dictionary) -> void:
	_lost.clear()
	_ticket = 0
	if reply.ok:
		SnowPlayView.sound(get_parent(), preload("res://assets/sounds/farm_snow_friend.wav"))
		_build.hide()
		_drop.hide()
		_picture.show()
		_hint.text = "Your snow friend is built. " + Winnings.words(reply)
		_back.text = "Done"
		_back.grab_focus()
		return
	_hint.text = reply.reason
	_build.show()
	for key: Button in keys:
		key.focus_mode = FOCUS_ALL
		key.mouse_filter = MOUSE_FILTER_STOP

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
	elif event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		if absf(event.axis_value) < DialUI.STICK_REST:
			_held[event.axis] = 0
		if _held[event.axis] or absf(event.axis_value) < DialUI.STICK_PUSH:
			accept_event()
		else:
			_held[event.axis] = event.axis_value
	elif event.is_action_pressed(&"ui_accept"):
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused and is_ancestor_of(focused):
			accept_event()
			if focused.toggle_mode:
				focused.button_pressed = true
			focused.pressed.emit()
	elif event.is_action_pressed(&"interact"):
		accept_event()

func close() -> void:
	if _closed:
		return
	_closed = true
	if _waiting:
		FarmCommands.cancel_wait()
	if _ticket or _waiting:
		FarmCommands.request(&"snow_cancel", [_ticket])
	RoverController.input_blocked = _block
	hide()
	if is_instance_valid(_before) and _before.is_visible_in_tree():
		_before.grab_focus()
	queue_free()

func _exit_tree() -> void:
	close()
