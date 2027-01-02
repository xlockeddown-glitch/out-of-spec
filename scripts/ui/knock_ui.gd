class_name KnockUI
extends GatherPanel

const FULL := "The stores are full. You can still open it."
const SOLID := "That bit's solid. Try another."
var _slot: int
var _day: int
var _at: Vector2
var _mode: int
# Page IDs are negative so they can never collide with host tickets.
var _page_id := -get_instance_id()
var _ticket := 0
var _rows: Array[String] = []
var _item := -1
var _step := 0
var _picks := 0
var _chosen := 0
var _heard: Array[int] = []
var _keys: Array[Button] = []
var _back: Button
var _wedge: Button
var _sound := AudioStreamPlayer.new()
var _rest := true
var _lost := false
var _retry_in := 0.0
var _checked_opening := false
var _age := 0.0
var _end := -1.0
var _effect := 0.0
var _pressed := -1
var _picture: KnockBar.Picture
var _notes: Array[Label] = []
var _pebble: Label
var _compact := false
var _axes: Dictionary[int, int] = {}

func _init() -> void:
	_cancel = &"knock_cancel"

func start(slot: int, day: int) -> void:
	set_meta(PhoneZoom.WHOLE, true)  # the bumps and the wedge are played together
	add_child(_sound)
	_title.text = "Knock-knock stone"
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	if not FarmBorders.ground_known(GameState.world_seed):
		close.call_deferred("You can try the stone again later.")
		return
	_at = KnockStones.place(GameState, slot, day)
	if not _at.is_finite():
		close.call_deferred("You can try the stone again later.")
		return
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(_site_changed)
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 960:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	_panel.custom_minimum_size.x = minf(660, size.x - 24)
	_panel.custom_minimum_size.y = minf(464, size.y - 16)
	_track.custom_minimum_size.y = 48
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	_compact = size.y < 350
	_track.focus_mode = FOCUS_NONE
	if size.y < 430:
		(_track.get_parent() as VBoxContainer).add_theme_constant_override(&"separation", 3)
		_title.add_theme_font_size_override(&"font_size", 20)
		_hint.add_theme_font_size_override(&"font_size", 16)
	var footer := FieldPanel.side_by_side(_track.get_parent())
	_back = _title.get_parent().get_child(1) as Button
	_wedge = ScopeTheme.button("Set the wedge", 18)
	_wedge.size_flags_horizontal = SIZE_EXPAND_FILL
	_wedge.add_theme_stylebox_override(&"focus", _back.get_theme_stylebox(&"focus"))
	_wedge.pressed.connect(_set_wedge)
	footer.add_child(_wedge)
	_back.reparent(footer)
	_back.text = "Close"
	if _compact:
		var shell := _panel.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
		shell.set_content_margin_all(10)
		shell.content_margin_bottom = 14
		_panel.add_theme_stylebox_override(&"panel", shell)
		for button: Button in [_back, _wedge]:
			for state: StringName in [&"normal", &"hover", &"pressed"]:
				var box := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
				box.content_margin_top = 5
				box.content_margin_bottom = 6
				button.add_theme_stylebox_override(state, box)
	_picture = KnockBar.Picture.new()
	_picture.clay = KnockStonesView.CLAY[(_day + _slot) % 4]
	_track.add_child(_picture)
	_picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 0)
	_track.add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for i: int in 5:
		var key := Button.new()
		key.size_flags_horizontal = SIZE_EXPAND_FILL
		key.accessibility_name = "Pebble" if i == 0 else "Bump %d" % i
		for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			key.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		key.pressed.connect(_tap.bind(i))
		for changed: Signal in [key.focus_entered, key.focus_exited, key.mouse_entered, key.mouse_exited]:
			changed.connect(key.queue_redraw)
		row.add_child(key)
		key.draw.connect(_draw_key.bind(i))
		var label := ScopeTheme.label("", ScopeTheme.CARD_INK, 15 if _compact else 18)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.mouse_filter = MOUSE_FILTER_IGNORE
		key.add_child(label)
		_notes.append(label)
		_keys.append(key)
		key.resized.connect(_place_note.bind(i))
		_keys[i].hide()
	_pebble = ScopeTheme.label("Pebble", ScopeTheme.CARD_INK, 14 if _compact else 17)
	_pebble.autowrap_mode = TextServer.AUTOWRAP_OFF
	_pebble.mouse_filter = MOUSE_FILTER_IGNORE
	_keys[0].add_child(_pebble)
	_pebble.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_pebble.position -= Vector2(3, 4 if _compact else 14)
	_axes = {JOY_AXIS_LEFT_X: int(signf(Pads.left_stick().x)), JOY_AXIS_LEFT_Y: int(signf(Pads.left_stick().y))}
	_wedge.hide()
	_back.grab_focus()
	_request()

# Checking for a building walks the structure table, so do it only when the land changes.
func _site_changed() -> void:
	if not _closed and _end < 0 and (not FarmBorders.ground_known(GameState.world_seed) or KnockStones.place(GameState, _slot, _day) != _at):
		close("You can try the stone again later.")

func _request() -> void:
	_waiting = true
	_lost = false
	var starting := _ticket == 0
	if starting:
		_pending = true
		_cancel_args = [_page_id]
	_hint.text = "Still checking..."
	var reply: Variant = await FarmCommands.request(&"knock_start" if starting else &"knock_finish",
		[_slot, _day, _mode, _page_id] if starting else [_ticket, _picks])
	if _closed:
		return
	if _ticket and reply is Dictionary and reply.get("wait_ms", 0) > 0:
		_retry_in = reply.wait_ms / 1000.0
		_hint.text = reply.reason
		_wedge.hide()
		_back.grab_focus()
		return
	_waiting = false
	_wedge.show()
	if not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		_lost = true
		_hint.text = "No reply yet. This stone may already be open."
		_wedge.text = "Ask again"
		_wedge.grab_focus()
	elif not reply.ok:
		_hint.text = reply.reason
		if starting and not reply.get("no_answer", false):
			_pending = false
		if not starting and reply.reason == KnockBar.OVER:
			_pending = false
			_wedge.hide()
			for key: Button in _keys:
				key.hide()
			_picture.count = 0
			_picture.offset_top = 0
			_picture.queue_redraw()
			_track.queue_redraw()
			_back.grab_focus()
		else:
			_wedge.text = "Try again"
			_wedge.grab_focus()
	elif starting:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_rows.assign(reply.seams)
		_item = reply.item
		_mode = reply.mode
		_next()
		if reply.full:
			_hint.text = FULL
	else:
		_open(reply)

func _next() -> void:
	_chosen = 0
	_effect = 0
	_heard.clear()
	var off := _rows.is_empty()
	_title.text = "Knock-knock stone" if off else "Seam %d of %d" % [_step + 1, _rows.size()]
	_hint.text = "Something hollow?" if off else "Knock the pebble. Match its ring."
	_picture.count = 0 if off else _rows[_step].length() - 1
	_picture.offset_top = 0 if off else (38 if _compact else (45 if size.y < 430 else 58))
	_picture.seam = _step > 0
	_picture.queue_redraw()
	_wedge.text = "Open it" if off else "Set the wedge"
	for i: int in _keys.size():
		_notes[i].text = ""
		_keys[i].queue_redraw()
		_keys[i].visible = not off and i < _rows[_step].length()
	(_wedge if off else _keys[0]).grab_focus()
	_track.queue_redraw()

func _play(note: int) -> void:
	if GameSettings.sound_volume() > 0:
		_sound.stream = KnockBar.sound(note)
		_sound.play()

func _tap(i: int) -> void:
	if _rest or _waiting or _step >= _rows.size():
		return
	if i > 0:
		_keys[_chosen].queue_redraw()
		_chosen = i
	if i not in _heard:
		_heard.append(i)
	var note := int(_rows[_step][i])
	_notes[i].text = KnockBar.RINGS[note]
	_notes[i].reset_size()
	_place_note(i)
	_play(note)
	if _pressed >= 0:
		_keys[_pressed].queue_redraw()
	_pressed = i
	_effect = 0.24 if not GameSettings.reduced_effects() else 0.0
	_keys[i].queue_redraw()
	_hint.text = "Knock the pebble too." if 0 not in _heard else "Set the wedge on a matching bump."

func _set_wedge() -> void:
	if _waiting or _rest or not _wedge.visible:
		return
	if _end >= 0:
		_picture.reveal(3)
		_end = 3
		_sound.stop()
		_wedge.hide()
		_back.grab_focus()
		return
	if _step < _rows.size():
		if not _chosen or 0 not in _heard:
			_hint.text = "Knock the pebble and a bump first."
			_keys[_chosen].grab_focus()
			return
		if _rows[_step][_chosen] != _rows[_step][0]:
			_play(4)
			_hint.text = SOLID
			_keys[_chosen].grab_focus()
			return
		_play(5)
		_step += 1
		_picks = _picks * 10 + _chosen
		if _step < _rows.size():
			_next()
			return
	_request()

func _open(answer: Dictionary) -> void:
	_pending = false
	_lost = false
	_end = 0
	var find: Array = KnockStones.FINDS[_item]
	_title.text = "%s   %s" % [find[0], str(find[1]).capitalize()]
	_hint.text = find[3]
	if answer.get("shared", false):
		_hint.text += "\nThe stores already have this one, but you still get to look at it."
	elif answer.get("full", false):
		_hint.text += "\nThe stores are full."
	_hint.text += "\n" + Winnings.words(answer)
	for key: Button in _keys:
		key.hide()
	_wedge.text = "Skip"
	_wedge.visible = _item == 9 and not GameSettings.reduced_effects()
	(_wedge if _wedge.visible else _back).grab_focus()
	_picture.offset_top = 0
	_picture.item = _item
	if _item == 9:
		_picture.reveal(3.0 if GameSettings.reduced_effects() else 0.0)
	_picture.queue_redraw()
	_play(6)
	_track.queue_redraw()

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
	if _closed or _wedge == null:
		return
	_rest = _rest and Pads.is_anything_down()
	_age += delta
	if _retry_in > 0:
		_retry_in -= delta
		if _retry_in <= 0:
			_request()
	if _age >= KnockBar.WAIT:
		close("You can try the stone again later." if _end < 0 else "")
		return
	var who := GameState.local_player_id
	if _lost and not _checked_opening and _ticket and _day == GameState.knock_stones.get("day") and _slot in GameState.knock_stones.done.get(who, []):
		# The farm confirms the opening. Replay its ticket once for the host's receipt.
		_checked_opening = true
		_request()
	if _end >= 0:
		var before := _end
		_end += delta
		if _item == 9 and _end < 3.1 and not GameSettings.reduced_effects():
			_picture.reveal(_end)
			for t: float in KnockBar.Picture.TAPS:
				if before < t and _end >= t:
					_play(6 if t > 2 else 0)
		if (_end >= 3 or GameSettings.reduced_effects()) and _wedge.visible:
			_picture.reveal(3)
			_wedge.hide()
			_back.grab_focus()
	elif _checked_opening and _waiting:
		return
	elif _day != GameClock.get_day_index() or not OldShapes.near(GameState, who, _at):
		close("You can try the stone again later.")
	elif _effect > 0:
		_effect = 0.0 if GameSettings.reduced_effects() else maxf(0, _effect - delta * MinigameSettings.speed_factor(_mode))
		_keys[_pressed].queue_redraw()

func _draw_track() -> void:
	if not _picture or _picture.count == 0 or _end >= 0:
		return
	var gap := _track.size.x / (_picture.count + 1)
	var paper := ScopeTheme.ENAMEL_TOP
	var strip := Rect2(gap + 6, 0, _track.size.x - gap - 6, _picture.offset_top - 8)
	_track.draw_style_box(ScopeTheme.box(paper, paper, 0, 12), strip)
	_track.draw_style_box(ScopeTheme.box(paper, ScopeTheme.ENAMEL_LIP, 2, 14),
		Rect2(0, 0, gap - 6, _track.size.y))
	for i: int in range(2, _picture.count + 1):
		_track.draw_line(Vector2(i * gap, 6), Vector2(i * gap, strip.size.y - 6), ScopeTheme.ENAMEL_INSET, 2)

func _ring_rect(i: int) -> Rect2:
	var label := _notes[i]
	var diameter := 17 if _compact else 29
	var x := (_keys[i].size.x - diameter - 7 - label.size.x) * 0.5
	if not i:
		x -= 3
	var y := (_picture.offset_top - 8 - diameter) * 0.5
	return Rect2(x, y, diameter, diameter)

func _place_note(i: int) -> void:
	var rect := _ring_rect(i)
	_notes[i].position = Vector2(rect.end.x + 7, rect.get_center().y - _notes[i].size.y * 0.5).round()

func _draw_key(i: int) -> void:
	if _end >= 0 or not _picture.count:
		return
	var key := _keys[i]
	var height := _picture.size.y
	var x := key.size.x * 0.5
	var outer := absf(i - (_picture.count + 1) * 0.5)
	var radius := minf(key.size.x * 0.25, height * 0.19)
	var p := Vector2(x, _picture.offset_top + height * (0.25 + outer * 0.055))
	if i == 0:
		var space := _pebble.position.y - _picture.offset_top
		p = Vector2(x - 3, _picture.offset_top + space * 0.5)
		radius = minf(radius * 1.22, space * 0.3)
		key.draw_circle(p, radius + minf(12, space * 0.16), KnockStonesView.SAND, true, -1, true)
	var ink := ScopeTheme.CARD_INK
	if key.has_focus() or key.is_hovered():
		key.draw_circle(p, radius + minf(9, height * 0.065), ink, false, 3, true)
	var dip := sin(PI * _effect / 0.24) if _pressed == i else 0.0
	key.draw_set_transform(p + Vector2.DOWN * radius * 0.13 * dip, 0, Vector2(1 + 0.08 * dip, 1 - 0.17 * dip))
	_picture.pearl(key, Vector2.ZERO, radius)
	key.draw_set_transform(Vector2.ZERO, 0)
	if i and i == _chosen:
		var wedge := PackedVector2Array([p + Vector2(0, -0.48) * radius,
			p + Vector2(0.48, 0.42) * radius, p + Vector2(-0.48, 0.42) * radius])
		key.draw_colored_polygon(wedge, ink)
	if i not in _heard:
		var dot := Vector2(x - (3 if not i else 0), (_picture.offset_top - 8) * 0.5)
		for j: int in [-1, 0, 1]:
			key.draw_circle(dot + Vector2.RIGHT * j * 9, 2.5, ScopeTheme.ENAMEL_LIP, true, -1, true)
		return
	var note := int(_rows[mini(_step, _rows.size() - 1)][i])
	var rect := _ring_rect(i)
	var ring := rect.get_center()
	var r := rect.size.x * 0.42
	if note == 3:
		ring.y -= r * 0.25
		r *= 0.8
		key.draw_circle(ring + Vector2.DOWN * r * 1.53, r * 0.26, ink, true, -1, true)
	key.draw_arc(ring, r, 0.88 if note == 2 else 0.0, TAU, 40, ink, 2 if _compact else 3, true)
	if note == 1:
		key.draw_arc(ring, r * 0.51, 0, TAU, 32, ink, 2, true)
