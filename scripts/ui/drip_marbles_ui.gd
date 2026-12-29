class_name DripMarblesUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const INK := PaperPanel.INK
const PAPER := PaperPanel.PAPER
const PAINT := NotebookSticker.COLOURS
const HELP := "Tap three round drip marbles or use left and right, then roll."

var _slot: int
var _day: int
var _mode: int
var _page_id := -get_instance_id()
var _ticket := 0
var _site: Dictionary = {}
var _row: Dictionary = {}
var _cups: Array[int] = []
var _picks := 1
var _pick := 0
var _age := 0.0
var _roll := -1.0
var _queued := false
var _lost := false
var _retry := false
var _rest := true
var _axes: Dictionary[int, int] = {}
var _go: Button
var _back: Button
var _sound := AudioStreamPlayer.new()

func _init() -> void:
	_cancel = &"marble_cancel"

func start(slot: int, day: int) -> void:
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	var held := Pads.left_stick()
	_axes = {JOY_AXIS_LEFT_X: _way(held.x), JOY_AXIS_LEFT_Y: _way(held.y)}
	add_child(_sound)
	var compact := size.y < 480 or size.x < 650
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	_panel.custom_minimum_size = Vector2(minf(750, size.x * center.anchor_right - 14), minf(546, size.y - 12))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, NotebookPaper.CLOTH, 5, 19, 12 if compact else 22))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 7 if compact else 12)
	_title.get_parent().get_child(1).free()
	_title.text = "Drip marbles"
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 18 if compact else 30)
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_hint.add_theme_color_override(&"font_color", INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if compact else 20)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	_track.clip_contents = true
	_track.mouse_force_pass_scroll_events = false
	_track.gui_input.connect(_point)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	stack.add_child(footer)
	_go = PaperPanel.button("Checking...", _send)
	_back = PaperPanel.button("Close", close)
	for key: Button in [_go, _back]:
		key.custom_minimum_size.y = 36 if compact else 46
		key.add_theme_font_size_override(&"font_size", 15 if compact else 20)
		footer.add_child(key)
	_track.focus_neighbor_bottom = _track.get_path_to(_go)
	_go.focus_neighbor_bottom = _go.get_path_to(_back)
	_request()

func _request() -> void:
	var opening := not _pending
	_pending = true
	_waiting = true
	_retry = false
	_lost = false
	_go.text = "Checking..."
	_hint.text = "Checking the bowl..."
	_cancel_args = [_ticket if _ticket else _page_id]
	var reply: Variant = await FarmCommands.request(&"marble_finish" if _ticket else &"marble_start",
		[_ticket, _picks] if _ticket else [_slot, _day, _mode, _page_id])
	_waiting = false
	if _closed:
		return
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost or not reply.ok:
		_retry = true
		_hint.text = "No reply yet." if _lost else reply.reason
		_go.text = "Ask again" if _lost else "Try again"
		if not _lost:
			_ticket = 0
			_site.clear()
		_go.grab_focus()
	elif _ticket:
		_pending = false
		_go.text = "Cups full!"
		_go.disabled = true
		FieldPanel.says_why(_go)
		_track.focus_neighbor_bottom = _track.get_path_to(_back)
		_hint.text = "Three in a row!  +%d Hand Mining XP" % int(reply.xp)
		_track.grab_focus()
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_mode = reply.mode
		var cell := DripMarbles.place(GameState, _slot, _day)
		if cell != DripMarbles.NONE:
			_site = {"area": DripMarbles.AREAS[_slot], "at": DripMarbles.center(_slot, cell)}
		_row = MarbleRing.deal(GameState.world_seed, _day, _slot, reply.level, _mode)
		_cups.clear()
		_pick = 0
		_age = _row.blur
		_picks = 0 if _mode == Mode.OFF else 1
		_hint.text = "Three round ones for the cups." if _mode == Mode.OFF else HELP
		_go.text = "Gather the marbles" if _mode == Mode.OFF else "Roll"
		if _mode == Mode.OFF:
			(_back if opening else _go).grab_focus()
		else:
			_track.grab_focus()
	_track.queue_redraw()

# A worn stick that only drifts counts as let go.
func _way(value: float) -> int:
	return 0 if absf(value) < DialUI.STICK_REST else int(signf(value))

func _can_pick() -> bool:
	return _pending and not (_waiting or _retry or _queued or _closed or _rest) and _roll < 0 and _mode != Mode.OFF

func _step(by: int) -> void:
	if not _can_pick():
		return
	_pick = posmod(_pick + by, _row.bumps.size())
	while _pick in _cups:
		_pick = posmod(_pick + by, _row.bumps.size())
	_hint.text = HELP
	_track.queue_redraw()

func _send() -> void:
	if _closed or _rest or _waiting or not _pending:
		return
	if _retry or _mode == Mode.OFF:
		_request()
	elif _can_pick():
		_queued = true
		_hint.text = "Waiting for calm water..."
		if not _blur():
			_launch()
		_track.queue_redraw()

func _blur() -> bool:
	return fmod(_age, _row.period) < _row.blur

func _launch() -> void:
	_queued = false
	_roll = 0
	_hint.text = "Here it comes..."
	_go.text = "Rolling..."

func _land() -> void:
	_roll = -1
	_go.text = "Roll"
	var round_one: bool = _row.bumps[_pick] == 0
	if GameSettings.sound_volume() > 0:
		_sound.stream = EggRoll.sound(2 if round_one else 3)
		_sound.pitch_scale = 1.7 if round_one else 1.0
		_sound.play()
	if not round_one:
		_hint.text = "That bump caught on the ring. Try another one."
		return
	_cups.append(_pick)
	_picks = (_picks << 3) | _pick
	if _cups.size() == MarbleRing.CUPS:
		_request()
	else:
		_step(1)
		_hint.text = "Tok! A tiny star!" if _cups.back() == _row.star else "Tok! Pick another round one."

func _process(delta: float) -> void:
	if _closed or not _go:
		return
	_rest = _rest and Pads.is_anything_down()
	if _day != GameClock.get_day_index() or (not _site.is_empty() and not DripMarbles.near(CoopWalkers, GameState.local_player_id, _site)):
		close(DripMarbles.OVER if _pending else "")
		return
	if _waiting or _retry or not _pending or _mode == Mode.OFF:
		return
	var blurred := _blur()
	var rolling := _roll >= 0
	_age += delta
	if _roll >= 0:
		_roll += delta / MarbleRing.ROLL_S
		if _roll >= 1.0:
			_land()
	elif _queued and not _blur():
		_launch()
	var falling: bool = fmod(_age, _row.period) > _row.period - 0.48
	if blurred != _blur() or rolling != (_roll >= 0) or ((falling or blurred or rolling) and not GameSettings.reduced_effects()):
		_track.queue_redraw()

func _input(event: InputEvent) -> void:
	if _closed or not _go or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
		return
	if event is InputEventJoypadMotion:
		var way := int(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_REST:
			_axes[event.axis] = 0
		elif _rest:
			_axes[event.axis] = way
		if _rest or absf(event.axis_value) < DialUI.STICK_PUSH or _axes.get(event.axis) == way:
			accept_event()
			return
		_axes[event.axis] = way
		if event.axis == JOY_AXIS_LEFT_X and _mode != Mode.OFF and not _back.has_focus():
			accept_event()
			_step(way)
			return
	if _rest and (event.is_action(&"ui_accept") or event.is_action(&"interact")):
		accept_event()
	elif _mode != Mode.OFF and not _back.has_focus() and (event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right")):
		accept_event()
		_step(1 if event.is_action_pressed(&"ui_right") else -1)
	elif _track.has_focus() and (event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact")):
		accept_event()
		_send()

func _point(event: InputEvent) -> void:
	if not _can_pick():
		return
	var at: Vector2
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		at = event.position
	elif event is InputEventScreenTouch and event.pressed:
		at = event.position
	else:
		return
	for i: int in _row.bumps.size():
		if i not in _cups and Rect2(_spot(i) - _tile() * 0.5, _tile()).has_point(at):
			_pick = i
			_track.grab_focus()
			_send()
			accept_event()
			return

func _tile() -> Vector2:
	return Vector2(_track.size.x * 2 / _row.bumps.size(), _track.size.y / 3)

func _spot(i: int) -> Vector2:
	var cols: int = _row.bumps.size() / 2
	return _tile() * Vector2(i % cols + 0.5, i / cols + 1.5)

func _draw_track() -> void:
	if _row.is_empty():
		return
	var still := GameSettings.reduced_effects()
	var wet := _pending and _mode != Mode.OFF and _blur()
	var water := PAINT[5].darkened(0.19) if wet else PAINT[5]
	var tile := _tile()
	var r := minf(minf(tile.x, tile.y) * 0.31, _track.size.x * 0.075)
	var ring := Vector2(_track.size.x * 0.24, tile.y * 0.5)
	_track.draw_style_box(ScopeTheme.box(water, NotebookPaper.RULE, 3, 24), Rect2(Vector2.ZERO, _track.size))
	_track.draw_circle(ring, r * 1.27, INK, true, -1, true)
	_track.draw_circle(ring, r * 1.11, PAINT[3], false, r * 0.2, true)
	for i: int in MarbleRing.CUPS:
		var cup := Vector2(_track.size.x * 0.69 + (i - 1) * 2.7 * r, ring.y)
		_track.draw_arc(cup + Vector2.DOWN * r * 0.15, r, 0, PI, 20, PaperPanel.STAMP, r * 0.26, true)
		_track.draw_circle(cup, r, PAPER, true, -1, true)
		_track.draw_arc(cup, r, 0, TAU, 40, INK, 2.5, true)
		if i < _cups.size():
			_stone(_cups[i], cup, r * 0.8)
		elif not _pending:
			_track.draw_circle(cup, r * 0.72, PAINT[i], true, -1, true)
	# Draw the rolling one last as it passes over the other row.
	for j: int in _row.bumps.size():
		var i := posmod(_pick + 1 + j, _row.bumps.size())
		if i in _cups or (_mode == Mode.OFF and not _pending):
			continue
		var at := _spot(i)
		if _mode != Mode.OFF and i == _pick and _roll < 0 and _pending:
			_track.draw_arc(at, r * 1.5, 0, TAU, 44, PaperPanel.STAMP, 3, true)
		if i == _pick and _roll >= 0 and not still:
			var t := smoothstep(0, 0.6, _roll)
			var scale_by := 1.0
			if _row.bumps[i] == 0:
				scale_by -= smoothstep(0.64, 0.98, _roll)
			else:
				t -= smoothstep(0.74, 1, _roll)
				at.x += r * 0.38 * sin(30 * _roll)
			_stone(i, at.lerp(ring, t), r * scale_by, TAU * _roll)
		elif wet and not still:
			for dx: int in [-1, 0, 1]:
				_track.draw_circle(at + Vector2.RIGHT * dx * r * 0.3, r, PAINT[i % 5].lerp(water, 0.4), true, -1, true)
		else:
			_stone(i, at, r)
	if wet and not still:
		var wave: float = fmod(_age, _row.period) / _row.blur
		for i: int in 3:
			_track.draw_arc(_track.size * 0.5, (i + wave * 3) * r * 1.7, 0, TAU, 64, PAPER, 3, true)
	elif not still and _pending and _mode != Mode.OFF:
		var fall := smoothstep(_row.period - 0.48, _row.period, fmod(_age, _row.period))
		var bead := _track.size * Vector2(0.5, 0.56 * fall * fall - 0.06)
		_track.draw_circle(bead, r * 0.36, NotebookPaper.RULE, true, -1, true)
		_track.draw_circle(bead + Vector2.UP * r * 0.1, r * 0.16, PAPER, true, -1, true)

func _stone(i: int, at: Vector2, r: float, spin: float = 0) -> void:
	if r < 1:
		return
	var face: Color = PAINT[i % 5]
	var lump := Vector2.from_angle(_row.bumps[i] * TAU / 12 + spin) * r * (0.84 if _mode == Mode.SHARP else 1.02)
	for edge: int in [1, 0]:
		var tint := INK if edge else face
		_track.draw_circle(at, r + edge * 2, tint, true, -1, true)
		if _row.bumps[i]:
			_track.draw_circle(at + lump, r * 0.39 + edge * 2, tint, true, -1, true)
	_track.draw_arc(at, r * 0.72, 3.64, 4.64, 12, PAPER, r * 0.16, true)
	if i == _row.star:
		var star := PackedVector2Array()
		for j: int in 10:
			star.append(at + Vector2.from_angle(j * PI / 5 - PI / 2 + spin) * r * (0.28 if j % 2 else 0.63))
		_track.draw_colored_polygon(star, INK)
