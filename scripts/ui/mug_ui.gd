class_name MugUI
extends GatherPanel

var _page_id := -get_instance_id()
var _slot: int
var _day: int
var _at: Vector2
var _mode: int
var _ticket := 0
var _level := 0
var _row: Dictionary
var _caller: Dictionary
var _step := 0
var _picks := 0
var _chosen := 0
var _heard: Array[int] = []
var _rest := true
var _lost := false
var _retry_in := 0.0
var _age := 0.0
var _thanks := false
var _axes: Dictionary[int, int] = {}
var _portrait: NpcPortraitView
var _sound: AudioStreamPlayer
var _picture: MugCall.Picture
var _keys: Array[Button] = []
var _questions: Array[Button] = []
var _clues: HBoxContainer
var _turn: Button
var _give: Button
var _back: Button
var _compact: bool
var _ask_row: Container
var _size_held := -1
var _size_rel := ""
var _size_icon: Control

func _init() -> void:
	_cancel = &"mug_cancel"

func start(slot: int, day: int) -> void:
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	if not FarmBorders.ground_known(GameState.world_seed):
		close.call_deferred(MugCall.LATER)
		return
	_at = MugTrays.place(GameState, slot, day)
	if not _at.is_finite():
		close.call_deferred(MugCall.LATER)
		return
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(_site_changed)
	_axes = {JOY_AXIS_LEFT_X: int(signf(Pads.left_stick().x)), JOY_AXIS_LEFT_Y: int(signf(Pads.left_stick().y))}
	_sound = AudioStreamPlayer.new()
	_clues = HBoxContainer.new()
	_portrait = NpcPortraitView.new()
	_picture = MugCall.Picture.new()
	add_child(_sound)
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	_compact = size.y < 430 or size.x < 650
	_panel.custom_minimum_size = Vector2(minf(800, size.x * center.anchor_right - 14), minf(535, size.y - 12))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperPanel.PAPER, NotebookPaper.CLOTH, 6, 19, 12 if _compact else 22))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 6 if _compact else 13)
	var header := _title.get_parent() as HBoxContainer
	_back = header.get_child(1)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.custom_minimum_size = Vector2.ONE * (60 if _compact else 112)
	header.add_child(_portrait)
	header.move_child(_portrait, 0)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(words)
	var name_row := HBoxContainer.new()
	words.add_child(name_row)
	_title.reparent(name_row)
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 19 if _compact else 29)
	name_row.add_child(_clues)
	_hint.reparent(words)
	_hint.add_theme_font_size_override(&"font_size", 16 if _compact else 21)
	_track.custom_minimum_size.y = 42
	_track.focus_mode = FOCUS_NONE
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	_track.add_child(_picture)
	_picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_ask_row = HFlowContainer.new()
	stack.add_child(_ask_row)
	for i: int in MugCall.ASK.size():
		_questions.append(_add_button(_ask_row, MugCall.ASK[i], _ask.bind(i)))
	var footer := HBoxContainer.new()
	stack.add_child(footer)
	_turn = _add_button(footer, "Turn it over", _flip)
	_give = _add_button(footer, "Hand it back", _hand)
	_back.free()
	_back = _add_button(footer, "Close", close)
	_back.grab_focus()
	_request()

func _add_button(row: Container, words: String, action: Callable) -> Button:
	for gap: StringName in [&"separation", &"h_separation", &"v_separation"]:
		row.add_theme_constant_override(gap, 8 if _compact else 13)
	var key := PaperPanel.button(words, action)
	key.custom_minimum_size.y = 31 if _compact else 46
	key.add_theme_font_size_override(&"font_size", 15 if _compact else 20)
	if row is HFlowContainer:
		# Whole words keep their width, so the row wraps between buttons and never inside one.
		key.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(key)
	return key

func _site_changed() -> void:
	if not _closed and _pending and (not FarmBorders.ground_known(GameState.world_seed) or MugTrays.place(GameState, _slot, _day) != _at):
		close(MugCall.LATER)

func _active(on: bool) -> void:
	var play := on and _mode != MinigameSettings.Mode.OFF
	_turn.visible = play
	for b: Button in _questions + _keys:
		b.visible = play
	_give.visible = on

func _request() -> void:
	_waiting = true
	_pending = true
	_lost = false
	_active(false)
	_back.grab_focus()
	_hint.text = "Still checking..."
	_cancel_args = [_ticket if _ticket else _page_id]
	var reply: Variant = await FarmCommands.request(&"mug_finish" if _ticket else &"mug_start",
		[_ticket, _picks] if _ticket else [_slot, _day, _mode, _page_id])
	if _closed:
		return
	if _ticket and reply is Dictionary and reply.get("wait_ms", 0) > 0:
		_retry_in = reply.wait_ms / 1000.0
		_hint.text = reply.reason
		_give.hide()
		_back.grab_focus()
		return
	_waiting = false
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost or not reply.ok:
		_hint.text = ("No reply yet. They may have the mug." if _ticket else "No reply yet.") if _lost else reply.reason
		if not _lost and reply.reason == MugCall.LATER:
			_pending = false
			_back.grab_focus()
			return
		_give.show()
		_give.text = "Ask again" if _lost else "Try again"
		_give.grab_focus()
	elif _ticket:
		_thank(reply)
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_row = DataManager.get_record(&"mug_cases", reply.id)
		_mode = reply.mode
		_level = reply.level
		_picture.build(_row)
		if _row.has("sizes"):
			_questions.append(_add_button(_ask_row, MugCall.SIZE_ASK, _ask.bind(MugCall.ASK.size())))
		var row := HBoxContainer.new()
		_track.add_child(row)
		_track.resized.connect(_fit.bind(row))
		_fit(row)
		for i: int in _row.mugs.size():
			var key := Button.new()
			key.size_flags_horizontal = SIZE_EXPAND_FILL
			key.accessibility_name = "Mug %d" % (i + 1)
			for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
				key.add_theme_stylebox_override(state, StyleBoxEmpty.new())
			key.pressed.connect(_select.bind(i))
			key.focus_entered.connect(_select.bind(i))
			key.draw.connect(_draw_mug.bind(i))
			row.add_child(key)
			_keys.append(key)
		_next()

func _fit(row: Control) -> void:
	var w := minf(_track.size.x, _track.size.y * _picture.view.size.aspect())
	row.size = Vector2(w, _track.size.y)
	row.position.x = (_track.size.x - w) * 0.5

func _next() -> void:
	_thanks = false
	_caller = _row.calls[_step]
	_heard.clear()
	for icon: Node in _clues.get_children():
		icon.queue_free()
	_size_held = -1
	_size_icon = null
	_chosen = 0
	if _step:
		var gone := int(_row.calls[0].right) - 1
		_picture.cups[gone].hide()
		_picture.view.render_target_update_mode = SubViewport.UPDATE_ONCE
		_keys[gone].focus_mode = FOCUS_NONE
		_keys[gone].mouse_filter = MOUSE_FILTER_IGNORE
		if gone == 0:
			_chosen = 1
	_active(true)
	for key: Button in _keys:
		key.queue_redraw()
	_title.text = NpcFigure.NAMES[_caller.caller]
	if _row.calls.size() > 1 and _mode != MinigameSettings.Mode.OFF:
		_title.text += "   %d of 2" % (_step + 1)
	_portrait.show_person(_caller.caller, _title.text)
	_say(_caller.high if _level >= MugCall.SHARED and _mode != MinigameSettings.Mode.SHARP else _caller.opening)
	_give.text = "Hand it back"
	if MugCall.free_clue(_level, _mode):
		_reveal(0)
		_hint.text += " " + _answer(0)
	(_questions[0] if _turn.visible else _give).grab_focus()
	_play(0)

func _say(line: String) -> void:
	_hint.text = line
	_portrait.speak(NpcTalk.mood_of(_caller.caller), line)

func _play(id: int) -> void:
	if GameSettings.sound_volume() > 0:
		_sound.stream = MugCall.sound(id)
		_sound.play()

func _answer(i: int) -> String:
	return _caller.answers[_row.mugs[int(_caller.right) - 1][i]]

func _reveal(i: int) -> void:
	if i in _heard:
		return
	_heard.append(i)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2.ONE * (26 if _compact else 43)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	icon.draw.connect(MugCall.clue.bind(icon, _row.mugs[int(_caller.right) - 1][i]))
	_clues.add_child(icon)
	for key: Button in _keys:
		key.queue_redraw()

func _ask(i: int) -> void:
	if _rest or not _turn.visible:
		return
	if i == MugCall.ASK.size():
		_reveal_size()
		_say(_caller["size"][_size_rel])
		return
	_reveal(i)
	_say(_answer(i))

# "Small like this one?" is asked about the mug in hand, so a new try replaces the last picture.
func _reveal_size() -> void:
	_size_held = _chosen
	_size_rel = MugCall.relation(_row, _caller, _chosen)
	if _size_icon:
		_clues.remove_child(_size_icon)
		_size_icon.queue_free()
	if 4 not in _heard:
		_heard.append(4)
	_size_icon = Control.new()
	_size_icon.custom_minimum_size = Vector2.ONE * (26 if _compact else 43)
	_size_icon.size_flags_vertical = SIZE_SHRINK_CENTER
	_size_icon.draw.connect(MugCall.size_clue.bind(_size_icon, _row.sizes[_chosen], _size_rel))
	_clues.add_child(_size_icon)
	for key: Button in _keys:
		key.queue_redraw()

func _select(i: int) -> void:
	if _rest or not _turn.visible or _keys[i].focus_mode == FOCUS_NONE:
		return
	if _chosen == i:
		return
	_keys[_chosen].queue_redraw()
	_chosen = i
	_keys[i].queue_redraw()
	_play(1)

func _flip() -> void:
	if not _rest and _turn.visible:
		_picture.turn(_chosen)
		_play(2)

func _hand() -> void:
	if _rest or _waiting or not _give.visible:
		return
	if _thanks:
		_step += 1
		_next()
		return
	if not _ticket or _step == _row.calls.size():
		_request()
		return
	if _mode != MinigameSettings.Mode.OFF:
		if _chosen + 1 != _caller.right:
			_say(_caller.wrong)
			_play(3)
			var more := range(MugCall.ASK.size()).filter(func(i: int) -> bool: return i not in _heard)
			if not more.is_empty():
				_reveal(more[0])
			elif _row.has("sizes") and _size_held != _chosen:
				_reveal_size()
			_keys[_chosen].grab_focus()
			return
		_picks = _picks * 10 + _chosen + 1
		if _step + 1 < _row.calls.size():
			_thank()
			return
	_step = _row.calls.size()
	_request()

func _thank(reply: Variant = null) -> void:
	_active(false)
	_thanks = true
	_lost = false
	_pending = _step < _row.calls.size()
	_say(_caller.thanks)
	if not _pending: # That was the last call, so say what it paid.
		_hint.text += "\n" + Winnings.words(reply)
	_play(4)
	if _portrait.figure and not GameSettings.reduced_effects():
		_portrait.figure.act(FigurePoses.WAVE)
	if _pending:
		_give.text = "Next call"
		_give.show()
		_give.grab_focus()
	else:
		_back.grab_focus()

func _draw_mug(i: int) -> void:
	var key := _keys[i]
	if key.focus_mode == FOCUS_NONE:
		return
	var mid := key.size * 0.5
	if i == _chosen or key.has_focus() or key.is_hovered():
		var box := ScopeTheme.box(Color.TRANSPARENT, PaperPanel.STAMP if i == _chosen else NotebookPaper.WIRE, 3, 15, 0)
		key.draw_style_box(box, Rect2(Vector2.ZERO, key.size).grow(-2))
		if i == _chosen:
			key.draw_colored_polygon(PackedVector2Array([Vector2(mid.x - 9, 3), Vector2(mid.x + 9, 3), Vector2(mid.x, 14)]), PaperPanel.STAMP)
	if _mode == MinigameSettings.Mode.RELAXED:
		for j: int in _heard:
			if (MugCall.compare(_row, i, _size_held) != _size_rel) if j == MugCall.ASK.size() else (_row.mugs[i][j] != _row.mugs[int(_caller.right) - 1][j]):
				key.draw_line(Vector2(10, 15), Vector2(23, 15), PaperPanel.STAMP, 4)
				break

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
	elif event is InputEventJoypadMotion:
		var way := int(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_REST:
			_axes[event.axis] = 0
		if _rest or absf(event.axis_value) < DialUI.STICK_PUSH or _axes.get(event.axis) == way:
			accept_event()
		else:
			_axes[event.axis] = way
	elif _rest and (event.is_action(&"ui_accept") or event.is_action(&"interact")):
		accept_event()

func _process(delta: float) -> void:
	if _closed or not _give:
		return
	_rest = _rest and Pads.is_anything_down()
	_age += delta
	if _retry_in > 0:
		_retry_in -= delta
		if _retry_in <= 0:
			_request()
	var who := GameState.local_player_id
	if _lost and _ticket and _day == GameState.mug_trays.get("day") and _slot in GameState.mug_trays.done.get(who, []):
		_thank()
	if _age >= MugCall.WAIT or _day != GameClock.get_day_index() or not OldShapes.near(GameState, who, _at):
		close(MugCall.LATER if _pending else "")
