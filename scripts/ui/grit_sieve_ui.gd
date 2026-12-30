class_name GritSieveUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const INK := PaperPanel.INK
const GOLD: Color = ScopeTheme.SKILL_GROUPS["Field"]
const MINT: Color = NotebookSticker.COLOURS[5]
var _page_id := -get_instance_id()
var _site: Dictionary = {}
var _slot: int
var _day: int
var _at: Vector2
var _mode: int
var _ticket := 0
var _lost := false
var _rest := true
var _axes: Dictionary[int, int] = {}
var _age := 0.0
var _row: Dictionary
var _stage := ""
var _stars := 0
var _step := 0
var _picks := 0
var _saved := 1
var _settle := 0.0
var _spring := false
var _buttons: Array[Button] = []
var _back: Button
var _circle := PackedVector2Array()

func _init() -> void:
	_cancel = &"grit_cancel"
	for i: int in 40:
		_circle.append(Vector2.from_angle(i * TAU / 40))

func start(slot: int, day: int, site: Dictionary = {}) -> void:
	_site = site
	_cancel = _site.get("cancel", &"grit_cancel")
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	if _site.is_empty():
		_at = GritSieve.place(GameState, slot, day) if FarmBorders.ground_known(GameState.world_seed) else Vector2.INF
		if not _at.is_finite():
			close.call_deferred(SieveRound.LATER)
			return
		for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed,
				GameState.crops_changed, GameState.nails_changed, GameState.well_changed, GameState.boulders_changed]:
			changed.connect(_site_changed)
	elif _site.place.call(slot, day) != _site.cell:
		close.call_deferred(SieveRound.LATER)
		return
	GameState.world_seed_changed.connect(close)
	_axes = {JOY_AXIS_LEFT_X: int(signf(Pads.left_stick().x)), JOY_AXIS_LEFT_Y: int(signf(Pads.left_stick().y))}
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var stack := _track.get_parent() as VBoxContainer
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_hint.add_theme_color_override(&"font_color", INK)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track.focus_mode = FOCUS_NONE
	_track.custom_minimum_size.y = 60
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	stack.move_child(_hint, 2)
	_back = _title.get_parent().get_child(1) as Button
	_back.text = "Close"
	PaperPanel.style(_back)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override(&"separation", 12)
	stack.add_child(keys)
	for i: int in 3:
		var key := PaperPanel.button("", _press.bind(i))
		key.add_theme_stylebox_override(&"normal", ScopeTheme.box(MINT if i != 1 else PaperPanel.BACKDROP, INK, 2, 11, 6))
		keys.add_child(key)
		key.focus_neighbor_top = key.get_path_to(_back)
		_buttons.append(key)
	_back.focus_neighbor_bottom = _back.get_path_to(_buttons[1])
	resized.connect(_fit)
	_fit()
	_request()

func _fit() -> void:
	var center := _panel.get_parent() as CenterContainer
	center.anchor_right = FieldPhoneHUD.left_anchor(size) if size.x > 1070 else 1.0
	var small := size.y < 480 or size.x < 650
	_panel.custom_minimum_size = Vector2(minf(740, size.x * center.anchor_right - 14), minf(520, size.y - 12))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperPanel.PAPER, NotebookPaper.CLOTH, 5, 19, 12 if small else 20))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 7 if small else 12)
	_title.add_theme_font_size_override(&"font_size", 20 if small else 30)
	_hint.add_theme_font_size_override(&"font_size", 16 if small else 21)
	for key: Button in _buttons:
		key.custom_minimum_size.y = 38 if small else 52
		key.add_theme_font_size_override(&"font_size", 16 if small else 22)

func _site_changed() -> void:
	if _pending and not _closed and (not FarmBorders.ground_known(GameState.world_seed) or GritSieve.place(GameState, _slot, _day) != _at):
		close(SieveRound.MOVED)

func _show_step(stage: String, words: String, button: String = "") -> void:
	var changed := stage != _stage
	_stage = stage
	_hint.text = words
	_title.text = _site.get("title", "Hand sieve") if _row.is_empty() else "%s mesh    Stars %d / 3" % [SieveRound.MESH[_row.mesh], _stars]
	var three := stage in ["rock", "pick"]
	for i: int in 3:
		_buttons[i].visible = three or (i == 1 and button != "")
		_buttons[i].text = SieveRound.DIRECTIONS[i] if three else button
	if stage == "pick":
		_buttons[1].text = "Middle"
	if changed:
		var can_collect := stage == "scoop" and _mode == Mode.OFF
		(_buttons[1] if _buttons[1].visible and not can_collect else _back).grab_focus()
	_track.queue_redraw()

func _request() -> void:
	_waiting = true
	_pending = true
	_lost = false
	_show_step("wait", _site.get("checking", "Checking with the host..."))
	_cancel_args = [_ticket if _ticket else _page_id]
	var action: StringName = _site.get("finish", &"grit_finish") if _ticket else _site.get("start", &"grit_start")
	var reply: Variant = await FarmCommands.request(action,
		[_ticket, _picks] if _ticket else [_slot, _day, _mode, _page_id])
	_waiting = false
	if _closed:
		return
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost:
		var lost_finish: String = _site.get("lost_finish", "No reply. The host may have your picks.")
		_show_step("retry", lost_finish if _ticket else "No reply from the host.", "Ask again")
	elif not reply.ok:
		if reply.reason in [SieveRound.LATER, SieveRound.MOVED] or reply.reason in _site.get("final", []):
			_pending = false
		_show_step("retry", reply.reason, "Try again" if _pending else "")
	elif _ticket:
		var prize := "Stores full" if reply.full else "1 " + TradeRules.good_name(reply.good).to_lower()
		_finish("%s. You earned %d Earthworks XP." % [prize, reply.xp])
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_mode = reply.mode
		_row = SieveRound.deal(GameState.world_seed, _day, _slot, reply.level, _mode, _site.get("deal", "sieve"))
		if _mode == Mode.OFF:
			_show_step("scoop", "Scoop the grit to collect your find.", "Scoop")
		else:
			_show_step("scoop", _site.get("goal", "Scoop, rock with each arrow, then pick the star."), "Scoop")

func _finish(words: String) -> void:
	_lost = false
	_pending = false
	_stars = SieveRound.SCOOPS
	_show_step("done", words)

func _next() -> void:
	if _step == _row.rocks:
		_show_step("pick", "Pick the star.")
	else:
		var lead := "Thin flakes! Slowly rock" if _row.beat > 1.5 else "Rock"
		var way: String = SieveRound.DIRECTIONS[_row.moves[_index()]]
		_show_step("rock", "%s %s." % [lead, way.to_lower()])

func _index() -> int:
	return _stars * (_row.rocks + 1) + _step

func _press(i: int) -> void:
	if _rest or _waiting or _closed or not _pending or not _buttons[i].visible:
		return
	if _stage == "retry" or _mode == Mode.OFF:
		_request()
	elif _stage == "scoop":
		_picks = _saved
		_step = 0
		_next()
	elif _stage == "pick":
		if i != _row.moves[_index()]:
			_hint.text = "That's a pebble. Look for points."
			return
		_picks = _picks * 3 + i
		_saved = _picks
		_stars += 1
		if _stars == SieveRound.SCOOPS:
			_request()
		else:
			_show_step("scoop", "One star tucked away. Scoop again.", "Scoop")
	elif _settle > 0 or i != _row.moves[_index()]:
		if _mode == Mode.RELAXED:
			_hint.text = "Let it settle." if _settle > 0 else "Follow the arrow."
			return
		_settle = 0
		_show_step("scoop", "A little spill. Try that scoop again.", "Scoop")
	else:
		_spring = _stars * _row.rocks + _step == _row.spring
		_settle = _row.beat
		_picks = _picks * 3 + i
		_step += 1
		_hint.text = "Boing! There goes a spring." if _spring else "Let the grit settle..."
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
	elif (_rest or event.is_echo()) and (event.is_action(&"ui_accept") or event.is_action(&"interact")):
		accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not PlaytestNotes.is_typing() and event.is_action(&"ui_accept"):
		accept_event()

func _process(delta: float) -> void:
	if _closed or _buttons.is_empty():
		return
	_rest = _rest and Pads.is_anything_down()
	_age += delta
	var who := GameState.local_player_id
	if _lost and _ticket:
		var already_done: bool = _site.done.call(_slot, _day) if not _site.is_empty() \
			else _day == GameState.grit_sieve.get("day") and _slot in GameState.grit_sieve.done.get(who, [])
		if already_done:
			_finish(_site.get("done_line", "The host counted your find. You earned Earthworks XP."))
	var near: bool = OldShapes.near(GameState, who, _at) if _site.is_empty() else _site.near.call(who)
	if _age >= SieveRound.WAIT or _day != GameClock.get_day_index() or not near:
		close(_site.get("later", SieveRound.LATER) if _pending else "")
	elif _settle > 0:
		_settle = maxf(0, _settle - delta)
		if _settle == 0:
			_next()
		elif not GameSettings.reduced_effects():
			_track.queue_redraw()

func _oval(p: Vector2, radii: Vector2, tint: Color) -> void:
	_track.draw_colored_polygon(Transform2D(0, radii, 0, p) * _circle, tint)

func _star(p: Vector2) -> void:
	var points := PackedVector2Array()
	for i: int in 10:
		points.append(p + Vector2.UP.rotated(i * PI / 5) * (32 if i % 2 == 0 else 16))
	_track.draw_colored_polygon(points, GOLD)
	points.append(points[0])
	_track.draw_polyline(points, INK, 3.5, true)
	for side: int in [-1, 1]:
		_track.draw_circle(p + Vector2(side * 6, -2), 2.7, INK)
	_track.draw_arc(p + Vector2.DOWN * 2, 5, 0.2, PI - 0.2, 10, INK, 2, true)

func _draw_track() -> void:
	if _row.is_empty():
		return
	var fit := minf(_track.size.x / 540, _track.size.y / 300)
	var center := _track.size * 0.5
	var t: float = 1.0 if GameSettings.reduced_effects() else 1.0 - _settle / _row.beat
	var sway := 0.0 if GameSettings.reduced_effects() or _settle == 0 else sin(t * PI)
	var way: Vector2 = [Vector2.LEFT, Vector2.UP, Vector2.RIGHT][_picks % 3]
	_track.draw_set_transform(center, 0, Vector2.ONE * fit)
	_oval(Vector2(0, 64), Vector2(204, 68), PaperPanel.BUTTON)
	_track.draw_set_transform(center + way * sway * 20 * fit, way.x * sway * 0.18, Vector2(1, 1 + way.y * sway * 0.22) * fit)
	for side: int in [-1, 1]:
		var grip := Rect2(side * 193 - 44, -26, 88, 64)
		_track.draw_style_box(ScopeTheme.box(GOLD, INK, 4, 24, 0), grip)
		_track.draw_style_box(ScopeTheme.box(PaperPanel.PAPER, INK, 3, 13, 0), grip.grow(-14))
	_oval(Vector2.DOWN * 16, Vector2(194, 108), INK)
	_oval(Vector2.DOWN * 14, Vector2(190, 106), GritSieveView.EDGE)
	_oval(Vector2.ZERO, Vector2(194, 108), INK)
	_oval(Vector2.ZERO, Vector2(190, 104), MINT)
	_oval(Vector2.ZERO, Vector2(169, 85), GritSieveView.EDGE)
	_oval(Vector2.DOWN * 4, Vector2(164, 79), NotebookPaper.WIRE_SHINE)
	var cells: int = 7 + 4 * _row.mesh
	for i: int in range(1 - cells, cells):
		var d := float(i) / cells
		var w := sqrt(1 - d * d)
		_track.draw_line(Vector2(164 * d, 4 - 79 * w), Vector2(164 * d, 4 + 79 * w), NotebookPaper.WIRE, 1.6, true)
		_track.draw_line(Vector2(-164 * w, 4 + 79 * d), Vector2(164 * w, 4 + 79 * d), NotebookPaper.WIRE, 1.6, true)
	if _stage == "rock":
		var shift := way * sway * 26
		var sand := GritSieveView.SAND
		var fill: float = 1.0 - (_step - (1.0 - t)) / _row.rocks
		if fill > 0:
			_oval(shift, Vector2(133, 61) * sqrt(fill), sand)
		# A finer mesh catches the points sooner, before the last shake.
		if _step > 0 and _row.mesh > 0 and _row.rocks - _step <= _row.mesh:
			var star_at: int = _row.moves[_index() + _row.rocks - _step]
			_star(Vector2((star_at - 1) * 93, 32) + shift)
		for i: int in ceili(fill * 65):
			var p := shift + Vector2.from_angle(i * 2.4) * Vector2(16, 7.5) * sqrt(i)
			_oval(p, Vector2(8, 6), sand.lightened(0.25) if i % 2 else sand.darkened(0.17))
		if _settle == 0:
			var arrow := PackedVector2Array([Vector2(-20, 34), Vector2(-20, 0), Vector2(-42, 0), Vector2(0, -42),
				Vector2(42, 0), Vector2(20, 0), Vector2(20, 34)])
			arrow = Transform2D((_row.moves[_index()] - 1) * PI / 2, Vector2.ZERO) * arrow
			_track.draw_colored_polygon(arrow, PaperPanel.PAPER)
			arrow.append(arrow[0])
			_track.draw_polyline(arrow, INK, 5, true)
		elif _spring:
			var coil := PackedVector2Array()
			for i: int in 65:
				coil.append(Vector2(178 * t + 19 * cos(i * 0.4), i * 0.7 - 30 - 97 * sway + 6 * sin(i * 0.4)))
			_track.draw_polyline(coil, INK, 9, true)
			_track.draw_polyline(coil, GOLD, 4, true)
	elif _stage in ["pick", "done", "scoop"]:
		for i: int in 3:
			var p := Vector2((i - 1) * 93, 0)
			if (_stage == "pick" and i == _row.moves[_index()]) or (_stage != "pick" and i < _stars):
				_star(p)
			elif _stage == "pick":
				_oval(p, Vector2(28, 22), INK)
				_oval(p - Vector2.DOWN * 2, Vector2(25, 18), NotebookSticker.COLOURS[4])
				_oval(p - Vector2(8, 9), Vector2(7, 4), PaperPanel.PAPER)
