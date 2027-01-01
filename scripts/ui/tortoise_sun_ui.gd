class_name TortoiseSunUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const INK := PaperPanel.INK
const PAPER := PaperPanel.PAPER
const PAINT := NotebookSticker.COLOURS
const HELP := "Turn the lid or move the light to keep it on the shell."

var _page := -get_instance_id()
var _slot: int
var _day: int
var _at: Vector2
var _mode: int
var _ticket := 0
var _rest := true
var _axes: Dictionary[int, int] = {}
var _finger := -1
var _lost := false
var _retry_in := 0.0
var _targets: Array[int] = []
var _run := 0
var _heat := 0.0
var _picks := 1
var _pick := TortoiseSun.START
var _shuffle := 0.0
var _walk := 0.0
var _view := SubViewport.new()
var _stand := TortoiseSpotsView.Stand.new()
var _suns := Control.new()
var _turn := HBoxContainer.new()
var _go: Button
var _back: Button

func _init() -> void:
	_cancel = &"tortoise_cancel"

func start(slot: int, day: int) -> void:
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	var stick := Pads.left_stick()
	_axes = {JOY_AXIS_LEFT_X: int(signf(stick.x)), JOY_AXIS_LEFT_Y: int(signf(stick.y))}
	_at = TortoiseSpots.place(GameState, slot, day)
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed,
			GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(_site_changed)
	GameState.world_seed_changed.connect(close)
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	var small := size.y < 480 or size.x < 650
	_panel.custom_minimum_size = Vector2(minf(820, size.x * center.anchor_right - 14), minf(506, size.y - 12))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, NotebookPaper.CLOTH, 5, 18, 12 if small else 22))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 6 if small else 12)
	var header := _title.get_parent()
	header.get_child(1).free()
	_title.text = "A Warm Patch"
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 20 if small else 32)
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	header.add_child(_suns)
	_suns.custom_minimum_size = Vector2(110, 32)
	_suns.visible = _mode != Mode.OFF
	_suns.draw.connect(_draw_suns)
	_hint.add_theme_color_override(&"font_color", INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if small else 21)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	_track.gui_input.connect(_point)
	_picture()
	var keys := HBoxContainer.new()
	stack.add_child(keys)
	keys.add_theme_constant_override(&"separation", 14)
	keys.add_child(_turn)
	_turn.size_flags_horizontal = SIZE_EXPAND_FILL
	_turn.add_theme_constant_override(&"separation", 14)
	_go = PaperPanel.button("Checking...", _press)
	FieldPanel.says_why(_go)
	keys.add_child(_go)
	_back = PaperPanel.button("Close", close)
	keys.add_child(_back)
	_back.size_flags_horizontal = SIZE_SHRINK_CENTER
	_back.custom_minimum_size.x = 78 if small else 115
	for d: int in [-1, 1]:
		var key := PaperPanel.button("Left" if d < 0 else "Right", _nudge.bind(d), PAINT[3])
		_turn.add_child(key)
		key.focus_neighbor_bottom = key.get_path_to(_back)
	for key: Button in [_go, _back, _turn.get_child(0), _turn.get_child(1)]:
		key.custom_minimum_size.y = 38 if small else 50
		key.add_theme_font_size_override(&"font_size", 16 if small else 22)
	_pending = true
	_request()

func _picture() -> void:
	add_child(_view)
	_view.size = Vector2i(960, 380)
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	var picture := TextureRect.new()
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture = _view.get_texture()
	_track.add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	picture.offset_bottom = -30
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.52
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = PAPER
	camera.environment.ambient_light_energy = 0.62
	_view.add_child(camera)
	camera.position = Vector3(0, 2.8, 4)
	camera.look_at(Vector3(0, 0.23, 0))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, -28, 0)
	_view.add_child(light)
	_view.add_child(_stand)
	_stand.build(TortoiseSun.deal(GameState.world_seed, _day, _slot, 1).tiny, true)
	_show()

func _site_changed() -> void:
	if _pending and not _closed and TortoiseSpots.place(GameState, _slot, _day) != _at and not _lost and not _waiting:
		_refused(TortoiseSun.MOVED)

func _press() -> void:
	if _pending and not _closed and not _waiting and not _rest:
		if not _ticket:
			_at = TortoiseSpots.place(GameState, _slot, _day)
		_request()

func _request() -> void:
	_waiting = true
	_lost = false
	# A release can land after the turn row has gone, so no press is carried over.
	_mouse = false
	_finger = -1
	_back.focus_neighbor_top = NodePath()
	_turn.hide()
	_go.show()
	_go.disabled = true
	_go.text = "Checking..."
	_focus(_track)
	_cancel_args = [_ticket if _ticket else _page]
	var reply: Variant = await FarmCommands.request(&"tortoise_finish" if _ticket else &"tortoise_start",
		[_ticket, _picks] if _ticket else [_slot, _day, _mode, _page])
	_waiting = false
	if _closed:
		return
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost:
		_retry_in = 1.5
		_refused("No reply yet. The host may have counted it." if _ticket else "No reply yet.")
	elif not reply.ok:
		_refused(reply.reason)
	elif _ticket:
		_pending = false
		_run = TortoiseSun.RUNS
		_go.text = "All warm!"
		_hint.text = ("Even the little one woke up!" if _stand.baby else "A stretch and a very long blink.") + "  +%d Husbandry XP" % reply.xp
		_show()
		_back.grab_focus()
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_mode = reply.mode
		_go.disabled = false
		_suns.visible = _mode != Mode.OFF
		if _mode == Mode.OFF:
			_picks = 0
			_hint.text = "Give the tortoise a warm patch of light."
			_go.text = "Warm it up"
			_focus(_go)
		else:
			_targets.assign(TortoiseSun.deal(GameState.world_seed, _day, _slot, reply.level).targets)
			_turn.show()
			_go.hide()
			_back.focus_neighbor_top = _back.get_path_to(_turn.get_child(0))
			_focus(_turn.get_child(0))
			_hint.text = HELP
		_show()
		_site_changed()

# The screen asks again by itself, so it never pulls a player off Close.
func _focus(key: Control) -> void:
	if not _back.has_focus():
		key.grab_focus()

func _refused(why: String) -> void:
	if not _lost and _ticket and why != TortoiseSun.MOMENT:
		FarmCommands.request(_cancel, [_ticket])
		_ticket = 0
		_run = 0
		_heat = 0
		_picks = 1
		_shuffle = 0
		_targets.clear()
		_cancel_args = [_page]
	_back.focus_neighbor_top = NodePath()
	_turn.hide()
	_go.show()
	_go.disabled = false
	_go.text = "Ask again" if _lost else "Try again"
	_focus(_go)
	_hint.text = why
	_show()

func _process(delta: float) -> void:
	if _closed or not _back:
		return
	_rest = _rest and Pads.is_anything_down()
	var lit := _stand.lamp.visible
	_stand.light()
	if lit != _stand.lamp.visible:
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _day != GameClock.get_day_index():
		close(TortoiseSun.LATER if _pending else "")
	elif _pending and not _lost and not _waiting and _ticket and not OldShapes.near(GameState, GameState.local_player_id, _at):
		_refused("Move closer to the stand.")
	elif _lost:
		_retry_in -= delta
		if _retry_in <= 0:
			_request()
	elif not _pending and _walk < 1:
		_walk = 1.0 if GameSettings.reduced_effects() else minf(1, _walk + delta * 0.4)
		_show()
	elif _turn.visible:
		if _shuffle > 0:
			_shuffle = maxf(0, _shuffle - delta / 1.4)
			_show()
		elif _warm():
			_heat += delta
			if _heat >= TortoiseSun.HOLD:
				_picks = (_picks << 4) | _pick
				_heat = 0
				_run += 1
				if _run == TortoiseSun.RUNS:
					_show()
					_request()
					return
				_shuffle = 0 if GameSettings.reduced_effects() else 1
				_hint.text = "One leg out! Aim at the shell again." if _run == 1 else "One more warm patch."
			_show()

func _warm() -> bool:
	return _run < _targets.size() and TortoiseSun.warm(_targets[_run], _pick, _mode)

func _show() -> void:
	var target := 6.0
	var stride := 0.0
	if not _targets.is_empty():
		target = _targets[mini(_run, TortoiseSun.RUNS - 1)]
		if _shuffle > 0:
			target = lerpf(target, _targets[_run - 1], smoothstep(0, 1, _shuffle))
			stride = sin(TAU * 2 * _shuffle)
	_stand.aim(_pick)
	_stand.pose(target, _run + _heat / TortoiseSun.HOLD, _walk, stride)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_track.queue_redraw()
	_suns.queue_redraw()

func _nudge(d: int) -> void:
	_aim(_pick + d)

func _aim(to: int) -> void:
	if _closed or _rest or not _turn.visible:
		return
	_pick = clampi(to, 0, TortoiseSun.NOTCHES - 1)
	if _warm():
		_hint.text = "Warm! Hold it there."
	else:
		var way := "left" if _pick > _targets[_run] else "right"
		_hint.text = ("That's the edge. " if to != _pick else "") + "Turn %s toward the shell." % way
	_show()

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing() or not Pads.passes(event):
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
	elif _rest and (event.is_action(&"ui_accept") or event.is_action(&"interact")):
		accept_event()
	elif event is InputEventJoypadMotion:
		var d := int(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_REST:
			_axes[event.axis] = 0
		if absf(event.axis_value) < DialUI.STICK_PUSH or d == _axes.get(event.axis):
			accept_event()
		else:
			_axes[event.axis] = d
			if _rest:
				accept_event()
			elif _turn.visible and event.axis == JOY_AXIS_LEFT_X:
				_nudge(d)
				accept_event()
	elif _turn.visible and (event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"ui_right", true)):
		_nudge(-1 if event.is_action(&"ui_left") else 1)
		accept_event()

func _point(event: InputEvent) -> void:
	if not _turn.visible or _rest or not Pads.passes(event):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse = event.pressed
	elif event is InputEventScreenTouch:
		_finger = event.index if event.pressed else -1
	elif not ((event is InputEventMouseMotion and _mouse) or (event is InputEventScreenDrag and event.index == _finger)):
		return
	if _mouse or _finger >= 0:
		_aim(roundi((event.position.x - _track.size.x * 0.5) / _spacing()) + 6)
	accept_event()

func _spacing() -> float:
	return TortoiseSpotsView.Stand.STEP * minf(_track.size.x / 3.84, (_track.size.y - 30) / 1.52)

func _draw_track() -> void:
	_track.draw_style_box(ScopeTheme.box(PAINT[0].lerp(PAPER, 0.48), NotebookPaper.RULE, 2, 20), Rect2(Vector2.ZERO, _track.size))
	if _turn.visible:
		for i: int in TortoiseSun.NOTCHES:
			var p := Vector2(_track.size.x * 0.5 + (i - 6) * _spacing(), _track.size.y - 17)
			if TortoiseSun.warm(_targets[_run], i, _mode):
				_track.draw_circle(p, 7, INK, false, 2, true)
			if i == _pick:
				_track.draw_line(p + Vector2.UP * 11, p + Vector2.DOWN * 9, PaperPanel.STAMP, 6, true)
			else:
				_track.draw_circle(p, 2, INK, true, -1, true)

func _draw_suns() -> void:
	for i: int in TortoiseSun.RUNS:
		var at := Vector2(18 + i * 36, _suns.size.y * 0.5)
		_suns.draw_circle(at, 9, INK, true, -1, true)
		_suns.draw_circle(at, 7, PAINT[3] if i < _run else PAPER, true, -1, true)
		var rays := 8 if i < _run else (ceili(8 * _heat / TortoiseSun.HOLD) if i == _run else 0)
		for j: int in rays:
			var way := Vector2.UP.rotated(j * TAU / 8)
			_suns.draw_line(at + way * 11, at + way * 15, INK, 2, true)
