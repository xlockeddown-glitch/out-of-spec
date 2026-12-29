class_name BotBathUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const HEIGHT := 1.05
const MID := 0.48
var _page := -get_instance_id()
var _ticket := 0
var _day: int
var _mode: int
var _row: Dictionary
var _seconds: float
var _clean := 0
var _part := 0
var _soap := PackedFloat32Array()
var _rest := true
var _point := Vector2.ZERO
var _stick := Vector2.ZERO
var _retry := false
var _action: StringName
var _args: Array
var _end := -1.0
var _bot := BotBathView.Bot.new()
var _sponge := Control.new()

func start(day: int) -> void:
	_day = day
	_mode = MinigameSettings.mode()
	_cancel = &"bath_cancel"
	_cancel_args = [_page]
	_pending = true
	_part = BotBath.PATCHES - 1 if FarmCommands.guest else 0
	_soap.resize(BotBath.PATCHES)
	_soap.fill(0.0)
	GameState.world_seed_changed.connect(close)
	_row = BotBath.deal(GameState.world_seed, day)
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var small := size.y < 470 or size.x < 660
	_panel.custom_minimum_size = Vector2(minf(720, size.x - 14), minf(620, size.y - 14))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperPanel.PAPER, NotebookPaper.CLOTH, 5, 18, 12 if small else 20))
	_track.get_parent().add_theme_constant_override(&"separation", 4 if small else 9)
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 18 if small else 29)
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_title.text = "Bot bath"
	var back := _title.get_parent().get_child(1) as Button
	back.text = "Close"
	back.add_theme_font_size_override(&"font_size", 16 if small else 20)
	PaperPanel.style(back)
	_hint.add_theme_font_size_override(&"font_size", 15 if small else 20)
	_hint.add_theme_color_override(&"font_color", PaperPanel.INK)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	_track.accessibility_name = "Soapy sponge"
	_track.focus_entered.connect(_track.queue_redraw)
	_picture()
	_request(&"bath_start", [day, _mode, _page])

func _picture() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(700, 700)
	view.own_world_3d = true
	view.gui_disable_input = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	add_child(view)
	view.add_child(_bot)
	_bot.build(_row)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = HEIGHT
	camera.position = Vector3(0, MID, 3)
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = PaperPanel.PAPER
	camera.environment.ambient_light_energy = 0.64
	view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, -28, 0)
	light.light_energy = 0.72
	view.add_child(light)
	var picture := TextureRect.new()
	picture.texture = view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	for part: Control in [picture, _sponge]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		_track.add_child(part)
		part.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sponge.draw.connect(_draw_sponge)

func _request(action: StringName, args: Array) -> void:
	_action = action
	_args = args
	_retry = false
	_waiting = true
	_hint.text = "Checking with the host..."
	var reply: Variant = await FarmCommands.request(action, args)
	_waiting = false
	if _closed or not _pending:
		return
	var lost: bool = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if lost or not reply.ok:
		_retry = true
		_rest = true
		_held = false
		_mouse = false
		_hint.text = ("No reply yet." if lost else str(reply.reason)) + " Tap the bot or press %s to check again." % Controls.prompt(&"interact")
		_track.grab_focus()
		return
	if action == &"bath_finish":
		_thanks(reply)
		return
	_ticket = reply.ticket
	_cancel_args = [_ticket]
	_mode = reply.mode
	_seconds = BotBath.seconds(reply.level, _mode)
	_progress(reply.clean)

func _progress(mask: int) -> void:
	_clean |= mask
	_bot.wash(_clean)
	var count := 0
	# Two players holding the button work in from opposite ends.
	for step: int in BotBath.PATCHES:
		var i := BotBath.PATCHES - 1 - step if FarmCommands.guest else step
		if _clean & (1 << i):
			count += 1
		elif _clean & (1 << _part):
			_part = i
	_title.text = "Bot bath   %d / 9" % count
	_hint.text = "Drag over the mud or hold %s or the stick to scrub." % Controls.prompt(&"interact")
	if _mode == Mode.OFF:
		_title.text = "Bot bath"
		_hint.text = "Tap the bot or press %s to rinse it." % Controls.prompt(&"interact")
	_sponge.queue_redraw()

func _thanks(reply: Dictionary) -> void:
	_pending = false
	_retry = false
	_end = 0
	_title.text = "Squeaky clean!"
	var find := TradeRules.good_name(_row.good)
	_hint.text = "You got Robotics XP and %s." % find
	if reply.get("shared", false):
		_hint.text = "You got Robotics XP. The farm shares the find."
	elif reply.get("full", false):
		_hint.text = "You got Robotics XP. Your pack is full."
	elif not reply.has("full"):
		_hint.text = "The host counted your bath. You got Robotics XP."
	_track.grab_focus()
	_sponge.queue_redraw()

func _stop_game() -> void:
	_stick = Vector2.ZERO
	_rest = true

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
		return
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		_stick[event.axis] = event.axis_value
		accept_event()
		return
	if event is InputEventMouseMotion and _mouse:
		_point = event.position - _track.global_position
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse = false
		if not event.pressed or not _track.get_global_rect().has_point(event.position):
			return
		_point = event.position - _track.global_position
		_track.grab_focus()
		_mouse = not _rest
	elif event.is_action(&"interact") or event.is_action(&"ui_accept"):
		_held = false
		if not _track.has_focus():
			return
		_held = event.is_pressed() and not _rest
		if not _held or event.is_echo():
			accept_event()
			return
	else:
		return
	accept_event()
	if not _rest and _pending and not _waiting:
		if _retry:
			_request(_action, _args)
		elif _mode == Mode.OFF:
			_request(&"bath_finish", [_ticket, 0])

func _center(i: int) -> Vector2:
	var p := _bot.patches[i].position
	return _track.size * 0.5 + Vector2(p.x, MID - p.y) * _scale_px()

func _scale_px() -> float:
	return minf(_track.size.x, _track.size.y) / HEIGHT

func _process(delta: float) -> void:
	if _closed or not _row:
		return
	if _day != GameClock.get_day_index() or (not FarmCommands.guest and GameState.place_of(GameState.local_player_id) != ZonePresence.DOME):
		close(BotBath.LATER if _pending else "")
		return
	if not _pending:
		_end += delta
		_bot.leave(_end, true)
		return
	if _retry and _action == &"bath_finish" and BotBath.done(GameState.bot_baths, _day, GameState.local_player_id):
		_thanks({})
		return
	if _rest:
		_rest = Pads.is_anything_down() or Pads.left_stick().length() > DialUI.STICK_REST or _stick.length() > DialUI.STICK_REST
		return
	if _waiting or _retry or _mode == Mode.OFF or not _ticket or PlaytestNotes.is_typing():
		return
	var pose: Dictionary = CoopWalkers.bath_poses.get(GameState.local_player_id, {})
	if pose.get("phase") == "rub" and (int(pose.clean) | _clean) != _clean:
		_progress(pose.clean)
	if _clean == BotBath.CLEAN:
		_request(&"bath_finish", [_ticket, _clean])
		return
	var stick := _stick.length() >= DialUI.STICK_PUSH
	if not _mouse and not ((_held or stick) and _track.has_focus()):
		return
	if _mouse or stick:
		var near := maxf(30, _scale_px() * 0.19) if _mouse else INF
		var aim := _point if _mouse else _track.size * 0.5 + _stick * _scale_px() * 0.28
		var best := -1
		for i: int in BotBath.PATCHES:
			var gap := aim.distance_to(_center(i))
			if not (_clean & (1 << i)) and gap < near:
				near = gap
				best = i
		if best < 0:
			return
		_part = best
	_soap[_part] = minf(1, _soap[_part] + delta / _seconds)
	var left := 1.0 if GameSettings.reduced_effects() else 1 - 0.83 * _soap[_part]
	_bot.patches[_part].scale = Vector3(left, left, 1)
	_sponge.queue_redraw()
	if _soap[_part] >= 1:
		_request(&"bath_rub", [_ticket, _part])

func _draw_track() -> void:
	var rim := PaperPanel.STAMP if _track.has_focus() else NotebookPaper.WIRE
	_track.draw_style_box(ScopeTheme.box(NotebookSticker.COLOURS[5], rim, 3, 16, 0), Rect2(Vector2.ZERO, _track.size))

func _draw_sponge() -> void:
	if not _ticket or not _pending or _clean == BotBath.CLEAN or _mode == Mode.OFF:
		return
	var radius := _scale_px() * 0.14
	var p := _center(_part)
	var t := _soap[_part]
	_sponge.draw_arc(p, radius, 0, TAU, 48, PaperPanel.INK, 6, true)
	if t > 0:
		_sponge.draw_arc(p, radius, -PI / 2, TAU * t - PI / 2, 48, BotBathView.FOAM, 4, true)
	p += Vector2(0.58 if GameSettings.reduced_effects() else 0.58 + 0.56 * sin(t * 28), 0.61) * radius
	var half := Vector2(0.77, 0.45) * radius
	_sponge.draw_style_box(ScopeTheme.box(BotBathView.HONEY, PaperPanel.INK, 2, 9, 0), Rect2(p - half, half * 2))
	for i: int in 5:
		var offset := Vector2(-0.57 + i * 0.27, -0.4 - (i % 2) * 0.11)
		_sponge.draw_circle(p + offset * radius, (0.16 + i * 0.015) * radius, BotBathView.FOAM)
		_sponge.draw_circle(p + Vector2(offset.x, sin(i) * 0.12) * radius, radius * 0.062, PaperPanel.STAMP)
