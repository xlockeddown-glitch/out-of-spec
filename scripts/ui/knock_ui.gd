class_name KnockUI
extends GatherPanel

const FULL := "The stores are full. You can still open it."
const SOLID := "That bit's solid. Try another."
var _slot: int
var _day: int
var _at: Vector2
var _mode: int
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
var _shared := false
var _full := false
var _age := 0.0
var _end := -1.0
var _effect := 0.0
var _strike := -1
var _axes: Dictionary[int, int] = {}

func _init() -> void:
	_cancel = &"knock_cancel"

func start(slot: int, day: int) -> void:
	add_child(_sound)
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	if not FarmBorders.ground_known(GameState.world_seed):
		close.call_deferred("The stone will wait.")
		return
	_at = KnockStones.place(GameState, slot, day)
	if not _at.is_finite():
		close.call_deferred("The stone will wait.")
		return
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(_site_changed)
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 960:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	_panel.custom_minimum_size.x = minf(660, size.x - 24)
	_track.custom_minimum_size.y = clampf(size.y - 174, 92, 196)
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
			changed.connect(_track.queue_redraw)
		row.add_child(key)
		_keys.append(key)
		_keys[i].hide()
	_axes = {JOY_AXIS_LEFT_X: int(signf(Pads.left_stick().x)), JOY_AXIS_LEFT_Y: int(signf(Pads.left_stick().y))}
	_wedge.hide()
	_back.grab_focus()
	_request()

# Checking for a building walks the structure table, so do it only when the land changes.
func _site_changed() -> void:
	if not _closed and _end < 0 and (not FarmBorders.ground_known(GameState.world_seed) or KnockStones.place(GameState, _slot, _day) != _at):
		close("The stone will wait.")

func _request() -> void:
	_waiting = true
	_lost = false
	var starting := _ticket == 0
	_hint.text = "Still checking..."
	var reply: Variant = await FarmCommands.request(&"knock_start" if starting else &"knock_finish",
		[_slot, _day, _mode] if starting else [_ticket, _picks])
	_waiting = false
	if _closed:
		return
	_wedge.show()
	if not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		_lost = true
		_hint.text = "No reply yet. This stone may already be open."
		_wedge.text = "Ask again"
		_wedge.grab_focus()
	elif not reply.ok:
		_hint.text = reply.reason
		_wedge.text = "Try again"
		_wedge.grab_focus()
	elif starting:
		var done: Dictionary = KnockStones.today(GameState.knock_stones, _day).get("done", {})
		_shared = done.values().any(func(slots: Array) -> bool: return _slot in slots)
		_ticket = reply.ticket
		_pending = true
		_cancel_args = [_ticket]
		_rows.assign(reply.seams)
		_item = reply.item
		_mode = reply.mode
		_next()
		_full = reply.full
		if _full:
			_hint.text = FULL
	else:
		_open(reply)

func _next() -> void:
	_chosen = 0
	_heard.clear()
	var off := _rows.is_empty()
	_title.text = "Knock-knock stone" if off else "Seam %d of %d" % [_step + 1, _rows.size()]
	_hint.text = "Something hollow?" if off else "Knock the pebble. Find the bump that rings like it."
	_wedge.text = "Open it" if off else "Set the wedge"
	for i: int in _keys.size():
		_keys[i].visible = not off and i < _rows[_step].length()
	(_wedge if off else _keys[0]).grab_focus()
	_track.queue_redraw()

func _play(note: int) -> void:
	_strike = note
	_effect = 0.46
	if GameSettings.sound_volume() > 0:
		_sound.stream = KnockBar.sound(note)
		_sound.play()

func _tap(i: int) -> void:
	if _rest or _waiting or _step >= _rows.size():
		return
	if i > 0:
		_chosen = i
	if i not in _heard:
		_heard.append(i)
	_play(int(_rows[_step][i]))
	_hint.text = "Knock the pebble too." if 0 not in _heard else "Set the wedge on a matching bump."
	_track.queue_redraw()

func _set_wedge() -> void:
	if _waiting or _rest:
		return
	if _end >= 0:
		_end = 3
		_sound.stop()
		_wedge.hide()
		_back.grab_focus()
		_track.queue_redraw()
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
		_hint.text += "\nThe stores already have this one. The view is yours."
	elif answer.get("full", false):
		_hint.text += "\nThe stores are full."
	for key: Button in _keys:
		key.hide()
	_wedge.text = "Skip"
	_wedge.visible = _item == 9 and not GameSettings.reduced_effects()
	(_wedge if _wedge.visible else _back).grab_focus()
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
	if _age >= KnockBar.WAIT:
		close("The stone will wait." if _end < 0 else "")
		return
	var who := GameState.local_player_id
	if _lost and _ticket and _day == GameState.knock_stones.get("day") and _slot in GameState.knock_stones.done.get(who, []):
		_open({"shared": _shared, "full": _full})
	if _end >= 0:
		var before := _end
		_end += delta
		if _item == 9 and _end < 3.1 and not GameSettings.reduced_effects():
			for t: float in [1.35, 1.87, 2.4]:
				if before < t and _end >= t:
					_play(6 if t > 2 else 0)
		if (_end >= 3 or GameSettings.reduced_effects()) and _wedge.visible:
			_wedge.hide()
			_back.grab_focus()
		if (_item >= 7 or before <= 0.26) and not GameSettings.reduced_effects():
			_track.queue_redraw()
	elif _day != GameClock.get_day_index() or not OldShapes.near(GameState, who, _at):
		close("The stone will wait.")
	elif _effect > 0:
		_effect = maxf(0, _effect - delta * MinigameSettings.speed_factor(_mode))
		_track.queue_redraw()

func _oval(p: Vector2, radii: Vector2, tint: Color) -> void:
	var edge := PackedVector2Array()
	for i: int in 64:
		edge.append(p + Vector2.from_angle(i * TAU / 64) * radii)
	_track.draw_colored_polygon(edge, tint)

func _draw_track() -> void:
	_track.draw_set_transform(Vector2.ZERO, 0, Vector2(1, _track.size.y / 196))
	var c := Vector2(_track.size.x * 0.5, 98)
	var clay: Color = KnockStonesView.CLAY[(_day + _slot) % 4]
	var ink := ScopeTheme.CARD_INK
	var fx := 0.0 if GameSettings.reduced_effects() else _effect
	_oval(c + Vector2.DOWN * 64, Vector2(c.x * 0.97, 21), ScopeTheme.ENAMEL_LIP)
	if _end >= 0 and (_rows.is_empty() or _end >= 0.26 or GameSettings.reduced_effects()):
		_reveal(c, clay)
		return
	var row := "" if _rows.is_empty() else _rows[mini(_step, _rows.size() - 1)]
	var gap := c.x * 2 / maxf(1, row.length())
	var mid := c + Vector2(0 if row.is_empty() else gap * 0.46, 27)
	var width := c.x * 0.94 if row.is_empty() else (c.x - gap * 0.5) * 0.98
	_oval(mid, Vector2(width, 56), clay.darkened(0.28))
	_oval(mid + Vector2.UP * 8, Vector2(width, 56), clay)
	_oval(mid + Vector2.DOWN * 22, Vector2(width * 0.93, 28), clay.lightened(0.42))
	for i: int in 19:
		_track.draw_circle(mid + Vector2(sin(i * 2.5) * width * 0.78, 25 + sin(i * 3.7) * 13), 2 + i % 3, clay)
	for i: int in row.length():
		var p := Vector2((i + 0.5) * gap, 127 if i else 134)
		var r := minf(33, gap * 0.36)
		if _keys[i].has_focus() or _keys[i].is_hovered():
			_track.draw_circle(p, r + 6, ink, false, 4, true)
		_track.draw_circle(p, r, clay.darkened(0.4), true, -1, true)
		_track.draw_circle(p - Vector2(0, 4), r - 2, ScopeTheme.ENAMEL_TOP if not i else clay.lightened(0.55), true, -1, true)
		_track.draw_circle(p - Vector2(8, 14), r * 0.24, ScopeTheme.INK)
		if _chosen == i and i:
			_track.draw_colored_polygon(PackedVector2Array([p + Vector2(-13, 17), p + Vector2(13, 17), p + Vector2(0, -9)]), ink)
		if i in _heard:
			var note := int(row[i])
			var ring := Vector2(p.x, 29)
			var tint := ScopeTheme.CARD_INK_MUTED if i else ink
			var radius := (19 if note != 1 else 16) - (fx * 13 if note == _strike else 0.0)
			_track.draw_arc(ring, radius, 0.65 if note == 2 else 0.0, TAU, 48, tint, 4, true)
			if note == 1:
				_track.draw_arc(ring, radius - 7, 0, TAU, 32, tint, 3, true)
			if note == 3:
				_track.draw_circle(ring + Vector2.DOWN * 26, 4, tint)
			_track.draw_string(_title.get_theme_font(&"font"), Vector2(p.x - gap / 2, 79), KnockBar.RINGS[note], HORIZONTAL_ALIGNMENT_CENTER, gap, 18, ink)
		if _strike == 4 and fx > 0 and _chosen == i:
			for j: int in 7:
				_track.draw_circle(p + Vector2.RIGHT.rotated(j * 0.5) * (67 - fx * 76), 13 * fx, ScopeTheme.ENAMEL)
	if _step:
		var seam := PackedVector2Array()
		var growth := 1.0
		if _end >= 0:
			growth = clampf(_end / 0.22, 0, 1)
		elif _strike == 5:
			growth = 1 - fx / 0.46
		for i: int in 2 + int(growth * 13):
			seam.append(mid + Vector2(width * (i - 7) / 8, 34 + (i % 2) * 7))
		_track.draw_polyline(seam, ScopeTheme.INK, 4 + fx * 6, true)

func _reveal(c: Vector2, clay: Color) -> void:
	var t := 3.0 if GameSettings.reduced_effects() else _end
	var tint: Color = KnockStones.FINDS[_item][2]
	for side: int in [-1, 1]:
		var p := c + Vector2(side * c.x * 0.52, 30)
		_oval(p, Vector2(c.x * 0.32, 47), clay)
		_oval(p - Vector2.DOWN * 15, Vector2(c.x * 0.29, 34), clay.lightened(0.5))
		_oval(p - Vector2.DOWN * 16, Vector2(c.x * 0.25, 27), clay.darkened(0.5))
		for j: int in 7:
			_track.draw_circle(p + Vector2(c.x * 0.19 * sin(j * 4), -14 + 14 * cos(j * 3)), 4 + j % 4, tint)
	if _item == 9:
		var hammer := c + Vector2(61, 8)
		_track.draw_line(hammer, hammer + Vector2(34, 57), ScopeTheme.CARD_WARN, 12)
		_track.draw_rect(Rect2(hammer - Vector2(26, 14), Vector2(53, 28)), ScopeTheme.CARD_INK)
		var roll := smoothstep(0.22, 1.2, t)
		var tap := maxf(0, 1 - minf(absf(t - 1.35), absf(t - 1.87)) * 6)
		var tiny := c + Vector2(lerpf(-c.x * 0.52, 0, roll) + tap * 12, 5 - sin(roll * PI) * 40)
		for side: int in [-1, 1]:
			_track.draw_circle(tiny + Vector2(side * (7 + smoothstep(2.24, 2.5, t) * 15), 0), 16, tint)
		_track.draw_circle(tiny + Vector2.UP.rotated(roll * TAU) * 12, 5, clay)
		if t < 2.4:
			return
		_track.draw_set_transform(Vector2(c.x, 37 * _track.size.y / 196), 0, Vector2(0.55, 0.55 * _track.size.y / 196))
		c = Vector2.ZERO
	for i: int in 3 + _item % 3:
		var lean := i - (2 + _item % 3) * 0.5
		var p := c + Vector2(lean * 23, absf(lean) * 8)
		if _item == 2:
			var face := Rect2(p - Vector2(19, 13), Vector2(38, 37))
			_track.draw_rect(face, tint.darkened(0.25))
			_track.draw_rect(Rect2(face.position + Vector2.UP * 9, face.size), tint)
			_track.draw_rect(Rect2(p - Vector2(19, 22), Vector2(38, 10)), tint.lightened(0.4))
		elif _item == 3:
			_oval(p + Vector2(lean * 9, -12), Vector2(16, 40 - absf(lean) * 11), tint)
		elif _item == 4:
			for layer: int in 4:
				_oval(p + Vector2.DOWN * layer * 10, Vector2(18 - layer * 2, 15), tint.lightened(0.13 * layer))
		elif _item in [5, 7]:
			_oval(p, Vector2(20, 36 - absf(lean) * 8), tint.darkened(0.2))
			_oval(p - Vector2(2, 6), Vector2(16, 26 - absf(lean) * 7), tint)
		else:
			var tip := p + Vector2(lean * 11, -56 + _item % 4 * 8)
			var foot := p + Vector2.DOWN * 27
			_track.draw_colored_polygon(PackedVector2Array([tip, p + Vector2.LEFT * 20, foot, p + Vector2.RIGHT * 20]), tint)
			_track.draw_colored_polygon(PackedVector2Array([tip, p + Vector2.RIGHT * 20, foot]), tint.darkened(0.25))
	if _item >= 7:
		var star := c + Vector2(35 * sin(3 * t), -43)
		for i: int in 6:
			_track.draw_circle(star, 5 + 3 * i, Color(ScopeTheme.INK, 0.1))
		for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			_track.draw_line(star - axis * 13, star + axis * 13, ScopeTheme.INK, 4, true)
