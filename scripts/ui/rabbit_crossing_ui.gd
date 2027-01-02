class_name RabbitCrossingUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const INK := PaperPanel.INK
const PAPER := PaperPanel.PAPER
const PAINT := NotebookSticker.COLOURS
const BOARD := Vector2(720, 212)

var _page_id := -get_instance_id()
var _slot: int
var _day: int
var _at: Vector2
var _ticket := 0
var _mode: int
var _lost := false
var _rest := true
var _axes: Dictionary[int, int] = {}
var _age := 0.0
var _row: Dictionary = {}
var _run := 0
var _bridges := 0
var _swing: Array[float] = []
var _picks := 1
var _hop := -1.0
var _flips: HBoxContainer
var _go: Button
var _back: Button
var _compact: bool
var _sound := AudioStreamPlayer.new()

func _init() -> void:
	_cancel = &"rabbit_cancel"

func start(slot: int, day: int) -> void:
	set_meta(PhoneZoom.WHOLE, true)  # the bridges and their keys are played together
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	_at = RabbitCrossing.place(GameState, slot, day) if FarmBorders.ground_known(GameState.world_seed) else Vector2.INF
	add_child(_sound)
	if not _at.is_finite():
		close.call_deferred(RabbitBridges.LATER)
		return
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(_site_changed)
	_axes = {JOY_AXIS_LEFT_X: int(signf(Pads.left_stick().x)), JOY_AXIS_LEFT_Y: int(signf(Pads.left_stick().y))}
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	_compact = size.y < 480 or size.x < 650
	_panel.custom_minimum_size = Vector2(minf(810, size.x * center.anchor_right - 14), minf(528, size.y - 12))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, NotebookPaper.CLOTH, 5, 19, 12 if _compact else 22))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 6 if _compact else 12)
	_title.get_parent().get_child(1).free()
	_title.text = "Rabbit Right of Way"
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 18 if _compact else 30)
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_hint.add_theme_color_override(&"font_color", INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if _compact else 20)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track.focus_mode = FOCUS_NONE
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	_track.gui_input.connect(_point)
	var row := MarginContainer.new()
	row.custom_minimum_size.y = 32 if _compact else 46
	stack.add_child(row)
	_flips = HBoxContainer.new()
	row.add_child(_flips)
	var footer := HBoxContainer.new()
	stack.add_child(footer)
	for line: HBoxContainer in [_flips, footer]:
		line.add_theme_constant_override(&"separation", 11)
	_go = _button(footer, "Hop", _send)
	_back = _button(footer, "Close", close)
	_request()

func _button(line: Container, words: String, pressed: Callable) -> Button:
	var key := PaperPanel.button(words, pressed)
	key.custom_minimum_size.y = 32 if _compact else 46
	key.add_theme_font_size_override(&"font_size", 15 if _compact else 20)
	line.add_child(key)
	return key

func _site_changed() -> void:
	if _pending and not _closed and (not FarmBorders.ground_known(GameState.world_seed) or RabbitCrossing.place(GameState, _slot, _day) != _at):
		close(RabbitBridges.LATER)

func _request() -> void:
	var opening := not _pending
	_waiting = true
	_pending = true
	_lost = false
	_flips.hide()
	# Keep Close out from under a second press, even if the reply comes right away.
	_go.text = "Checking..."
	_go.grab_focus()
	_hint.text = "Checking the crossing..."
	_cancel_args = [_ticket if _ticket else _page_id]
	var reply: Variant = await FarmCommands.request(&"rabbit_finish" if _ticket else &"rabbit_start",
		[_ticket, _picks] if _ticket else [_slot, _day, _mode, _page_id])
	_waiting = false
	if _closed:
		return
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost or not reply.ok:
		_hint.text = ("No reply yet. They may be across." if _ticket else "No reply yet.") if _lost else reply.reason
		if not _lost and reply.reason == RabbitBridges.LATER:
			_pending = false
			_go.text = "Gone"
			_go.disabled = true
			return
		_go.text = "Ask again" if _lost else "Try again"
		_go.grab_focus()
	elif _ticket:
		_finish(reply)
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_mode = reply.mode
		_row = RabbitBridges.deal(GameState.world_seed, _day, _slot, reply.level)
		_bridges = _row.start
		if _mode == Mode.OFF:
			_hint.text = "Let the rabbits cross together."
			_go.text = "Help them cross"
			_picks = 0
			if opening:
				_back.grab_focus()
			_track.queue_redraw()
			return
		for i: int in _row.count:
			_swing.append(0.0)
			var key := _button(_flips, "Flip %d" % (i + 1), _flip.bind(i))
			key.focus_neighbor_bottom = key.get_path_to(_go)
		_next()

func _next() -> void:
	_flips.show()
	_go.text = "Hop   %d of %d" % [_run + 1, RabbitBridges.RUNS]
	_hint.text = "Flip the bridges to avoid the X marks, then hop across."
	if _run == _row.family:
		_hint.text = "Flip to the wide paths with two dots for the little ones."
	(_flips.get_child(0) as Button).grab_focus()
	_track.queue_redraw()

func _finish(reply: Variant = null) -> void:
	_pending = false
	_lost = false
	_run = RabbitBridges.RUNS
	_go.text = "Across!"
	_go.disabled = true
	var words := "One slept through it." if _row.asleep else "Everyone made it!"
	_hint.text = words + "\n" + Winnings.words(reply)
	_track.queue_redraw()
	_play(5)

func _play(id: int) -> void:
	if GameSettings.sound_volume() > 0:
		_sound.stream = EggRoll.sound(id)
		_sound.play()

func _point(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _flips.visible:
		var local: Vector2 = (event.position - _track.size * 0.5) / _zoom() + BOARD * 0.5
		if local.x >= 88 and local.x < 632 and local.y >= 0 and local.y <= BOARD.y:
			_flip(floori((local.x - 88) / _span()))
			accept_event()

func _flip(i: int) -> void:
	if _rest or _closed or not _flips.visible or _hop >= 0 or i >= _swing.size():
		return
	_bridges = RabbitBridges.flip(_bridges, i)
	_swing[i] = 0.0 if GameSettings.reduced_effects() else 1.0 - _swing[i]
	var ready := _bridges == int(_row.routes[_run])
	var side := "down" if _bridges & (1 << i) else "up"
	_hint.text = "Bridge %d points %s." % [i + 1, side]
	if _mode != Mode.SHARP and ready:
		_hint.text += " Ready to hop!"
	elif _run == _row.family:
		_hint.text += " Look for two dots."
	_track.queue_redraw()
	_play(0)

func _send() -> void:
	if _rest or _closed or _waiting or not _pending or _hop >= 0:
		return
	if not _flips.visible:
		_request()
		return
	if _bridges != _row.routes[_run]:
		_hint.text = "The little ones need the wide paths." if _run == _row.family else "An X blocks the way."
		if _mode != Mode.SHARP:
			for i: int in _row.count:
				if (_bridges ^ int(_row.routes[_run])) & (1 << i):
					_hint.text += " Check bridge %d." % (i + 1)
					break
		return
	_picks = (_picks << 4) | _bridges
	_hop = 0
	_swing.fill(0.0)
	_flips.hide()
	_go.text = "Hopping..."
	_go.grab_focus()
	_hint.text = "Off they go!" if _run == _row.family else "Hop, hop, hop!"
	_play(4)
	_track.queue_redraw()

func _process(delta: float) -> void:
	if _closed or not _back:
		return
	_rest = _rest and Pads.is_anything_down()
	_age += delta
	var who := GameState.local_player_id
	if _lost and _ticket and _day == GameState.rabbit_crossings.get("day") and _slot in GameState.rabbit_crossings.done.get(who, []):
		_finish()
	if _age >= RabbitBridges.WAIT or _day != GameClock.get_day_index() or not OldShapes.near(GameState, who, _at):
		close(RabbitBridges.LATER if _pending else "")
	elif _flips.visible:
		for i: int in _swing.size():
			if _swing[i] > 0:
				_swing[i] = move_toward(_swing[i], 0, delta * 6)
				_track.queue_redraw()
	elif _hop >= 0:
		_hop += delta / RabbitBridges.HOP_SECONDS
		if not GameSettings.reduced_effects():
			_track.queue_redraw()
		if _hop >= 1:
			_hop = -1
			_run += 1
			if _run < RabbitBridges.RUNS:
				_next()
			else:
				_track.queue_redraw()
				_request()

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

# A button takes Space or A but lets it through, and the farm would answer "Get in the rover first."
func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not PlaytestNotes.is_typing() and event.is_action(&"ui_accept"):
		accept_event()

func _zoom() -> float:
	return minf(_track.size.x / BOARD.x, _track.size.y / BOARD.y)

func _span() -> float:
	return 544.0 / _row.count

func _pier(i: int) -> Vector2:
	return Vector2(88 + i * _span(), 106)

func _branch(i: int, mask: int) -> Vector2:
	return _pier(i) + Vector2(_span() * 0.5, 46 if mask & (1 << i) else -46)

func _draw_track() -> void:
	if _row.is_empty():
		return
	var zoom := _zoom()
	_track.draw_set_transform((_track.size - BOARD * zoom) * 0.5, 0, Vector2.ONE * zoom)
	_track.draw_style_box(ScopeTheme.box(PAINT[5], NotebookPaper.RULE, 2, 24), Rect2(Vector2.ZERO, BOARD))
	for x: int in range(120, 630, 76):
		for y: int in [16, 196]:
			_track.draw_line(Vector2(x, y), Vector2(x + 31, y), PAPER, 4, true)
	for x: int in [0, 624]:
		_track.draw_style_box(ScopeTheme.box(PAINT[1], PAINT[1], 0, 24), Rect2(x, 0, 96, BOARD.y))
	var done := _run == RabbitBridges.RUNS
	var family: bool = _run == _row.family
	var route: int = _row.routes[mini(_run, RabbitBridges.RUNS - 1)]
	for i: int in _row.count:
		var pin := _pier(i)
		var open := _branch(i, route)
		var shut := _branch(i, ~route)
		var selected := _branch(i, _bridges)
		var end := selected
		if _flips.visible and _swing[i] > 0:
			var arm := selected - pin
			end = pin + arm.rotated(-2 * arm.angle() * _swing[i])
		var wide := 34 if family else 21
		_plank(open, _pier(i + 1), wide, PAINT[3])
		_plank(shut, _pier(i + 1), 11 if family else 21, PAINT[3])
		_plank(pin, end, wide if selected == open else (11 if family else 21), PAPER)
		_track.draw_circle(pin, 12, INK, true, -1, true)
		_track.draw_circle(pin, 6, PAINT[3], true, -1, true)
		if not done and _mode != Mode.OFF:
			if family:
				for dx: int in [-7, 7]:
					_track.draw_circle(open + Vector2(dx, 0), 5, INK, true, -1, true)
			else:
				_track.draw_circle(shut, 20, PaperPanel.STAMP, true, -1, true)
				for d: int in [-10, 10]:
					_track.draw_line(shut - Vector2(10, d), shut + Vector2(10, d), PAPER, 5, true)
			if _mode == Mode.RELAXED and selected != open:
				_track.draw_circle(open, 23, INK, false, 4, true)
			var label := pin + Vector2(_span() * 0.5, 0)
			_track.draw_circle(label, 19, PAPER, true, -1, true)
			_track.draw_string(ScopeTheme.body_font(), label + Vector2(-18, 9), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 36, 26, INK)
	if done:
		_bunny(Vector2(47, 105), 1, 1)
		_bunny(Vector2(673, 105), 1, -1)
	else:
		var direction := 1 if _run % 2 == 0 else -1
		var goal := Vector2(360 + direction * 310, 106)
		_track.draw_circle(goal, 26, PAPER, true, -1, true)
		_track.draw_colored_polygon(PackedVector2Array([goal + Vector2(-13, -10), goal + Vector2(13, -10), goal + Vector2(0, 19)]), ScopeTheme.TERRA)
		for dx: int in [-9, 9]:
			_track.draw_line(goal + Vector2.UP * 9, goal + Vector2(dx, -20), ScopeTheme.CARD_OK, 6, true)
		if _run + 1 < RabbitBridges.RUNS:
			_bunny(Vector2(goal.x, 64), 0.73, -direction)
		var t := 1.0 if _hop >= 0 and GameSettings.reduced_effects() else maxf(0, _hop)
		_bunny(_travel(minf(1, t * 1.22) if family else t, direction), 1, direction)
		if family:
			for dy: int in [-13, 13]:
				_bunny(_travel(clampf((t - 0.18) / 0.82, 0, 1), direction) + Vector2(-direction * 31, dy), 0.46, direction)
	_track.draw_set_transform((_track.size - BOARD * zoom) * 0.5, 0, Vector2.ONE * zoom)
	if _row.asleep:
		_track.draw_circle(Vector2(48, 173), 32, NotebookPaper.WIRE, true, -1, true)
		_track.draw_circle(Vector2(48, 173), 27, INK, true, -1, true)
		_bunny(Vector2(49, 186), 0.64, 1, true)
	_track.draw_set_transform(Vector2.ZERO, 0)

func _plank(a: Vector2, b: Vector2, width: int, face: Color) -> void:
	_track.draw_line(a, b, INK, width + 5, true)
	_track.draw_line(a, b, face, width, true)
	_track.draw_circle(a, width * 0.5, face, true, -1, true)

# Land on each corner. Reverse the same path for a rabbit from the other bank.
func _travel(t: float, direction: int) -> Vector2:
	var along := (t if direction > 0 else 1 - t) * float(_row.count)
	var i := mini(floori(along), int(_row.count) - 1)
	var a := _pier(i) if i else Vector2(50, 106)
	var b := _pier(i + 1) if i + 1 < _row.count else Vector2(670, 106)
	var mid := _branch(i, _bridges)
	var step := (along - i) * 2
	var p := a.lerp(mid, step) if step <= 1 else mid.lerp(b, step - 1)
	return p + Vector2.UP * (6 + 16 * absf(sin(PI * step)))

func _bunny(at: Vector2, size_by: float, direction: int, asleep: bool = false) -> void:
	var fur := PAPER if direction > 0 else PAINT[3]
	var unit := size_by * _zoom()
	_track.draw_set_transform((_track.size - BOARD * _zoom()) * 0.5 + at * _zoom(), 0, Vector2(direction * unit, unit))
	for x: int in [-7, 6]:
		var tip := Vector2(x * 2, -47) if not asleep else Vector2(-27, -22 + x)
		_track.draw_line(Vector2(6, -25), tip, INK, 14, true)
		_track.draw_line(Vector2(6, -25), tip, PAINT[0], 9, true)
	for p: Vector3 in [Vector3(-22, -9, 7), Vector3(-5, -13, 16), Vector3(10, -21, 15)]:
		var center := Vector2(p.x, p.y)
		_track.draw_circle(center, p.z + 2, INK, true, -1, true)
		_track.draw_circle(center, p.z, fur, true, -1, true)
	_track.draw_circle(Vector2(11, -15), 4, PAINT[0], true, -1, true)
	_track.draw_line(Vector2(11, -23), Vector2(18, -23) if asleep else Vector2(11, -28), INK, 4, true)
	_track.draw_circle(Vector2(24, -19), 3, INK, true, -1, true)
