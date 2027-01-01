class_name AsteriskSaysUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const INK := PaperPanel.INK
const COLORS := [NotebookSticker.COLOURS[0], NotebookSticker.COLOURS[5], NotebookSticker.COLOURS[3]]
const IDLE := "Nobody pressed anything for 3 minutes, so the goat wandered off. Walk up to her to play again."
## A press this long after the last one to the host asks it to hold the turn again. With the
## host's answer wait (10 seconds) on top, its hold then always outlasts this page's.
const HOLD_AGAIN := 10.0

var _page_id := -get_instance_id()
var _slot: int
var _day: int
var _at: Vector2
var _ticket := 0
var _mode: int
var _tier: String
var _rest := true
var _axes: Dictionary[int, int] = {}
var _lost := false
var _age := 0.0  # since the player last pressed something
var _since_host := 0.0  # since the host last started the turn's clock
var _rows: Array[String] = []
var _round := 0
var _phase := ""
var _shown := 0
var _mine := ""
var _picks := 0
## How often the player asked to see the moves again. Each time costs a little XP.
var _looks := 0
var _time := 0.0
var _compact: bool
var _view := SubViewport.new()
var _goat := AsteriskSaysView.Goat.new()
var _strip := Control.new()
var _keys := HBoxContainer.new()
var _go: Button
var _back: Button
var _sound := AudioStreamPlayer.new()

func _init() -> void:
	_cancel = &"asterisk_cancel"

func start(slot: int, day: int) -> void:
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	_at = AsteriskSays.place(GameState, slot, day) if FarmBorders.ground_known(GameState.world_seed) else Vector2.INF
	add_child(_sound)
	add_child(_view)
	_view.add_child(_goat)
	if not _at.is_finite():
		close.call_deferred(GoatSteps.LATER)
		return
	GameState.world_seed_changed.connect(close)
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(_site_changed)
	_axes = {JOY_AXIS_LEFT_X: int(signf(Pads.left_stick().x)), JOY_AXIS_LEFT_Y: int(signf(Pads.left_stick().y))}
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	_compact = size.y < 480 or size.x < 650
	_panel.custom_minimum_size = Vector2(minf(760, size.x * center.anchor_right - 14), minf(620, size.y - 12))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperPanel.PAPER, NotebookPaper.CLOTH, 5, 19, 10 if _compact else 21))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 5 if _compact else 11)
	_title.get_parent().get_child(1).free()
	_title.text = "Asterisk Says"
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 19 if _compact else 30)
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_hint.add_theme_color_override(&"font_color", INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if _compact else 21)
	for line: Label in [_title, _hint]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track.custom_minimum_size.y = 52
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	stack.add_child(_strip)
	_strip.custom_minimum_size.y = 36 if _compact else 68
	_strip.draw.connect(_draw_signs)
	stack.add_child(_keys)
	for i: int in 3:
		var key := _button(_keys, GoatSteps.MOVES[i], _choose.bind(i + 1))
		for state: String in ["normal", "hover"]:
			var face: Color = COLORS[i]
			key.add_theme_stylebox_override(state, ScopeTheme.box(face.lightened(0.2) if state == "hover" else face, PaperPanel.STAMP, 2, 9, 4))
		var sign_card := Control.new()
		sign_card.mouse_filter = MOUSE_FILTER_IGNORE
		key.add_child(sign_card)
		sign_card.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		sign_card.draw.connect(_key_sign.bind(sign_card, i + 1))
	var footer := HBoxContainer.new()
	stack.add_child(footer)
	# Keep Close out of the second click when the action button hides.
	var action := HBoxContainer.new()
	action.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(action)
	_go = _button(action, "", _next)
	_back = _button(footer, "Close", close)
	_request()

func _button(row: HBoxContainer, words: String, pressed: Callable) -> Button:
	row.add_theme_constant_override(&"separation", 10)
	var key := PaperPanel.button(words, pressed)
	key.custom_minimum_size.y = 32 if _compact else 48
	key.add_theme_font_size_override(&"font_size", 15 if _compact else 20)
	row.add_child(key)
	return key

func _picture() -> void:
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_track.add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_view.size = Vector2i(640, 512)
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	picture.texture = _view.get_texture()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.28
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = PaperPanel.PAPER
	camera.environment.ambient_light_energy = 0.7
	_view.add_child(camera)
	camera.position = Vector3(0, 2.15, 4)
	camera.look_at(Vector3.UP * 0.91)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-47, -28, 0)
	light.light_energy = 0.67
	_view.add_child(light)
	_goat.build(_tier)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _site_changed() -> void:
	if _pending and not _closed and (not FarmBorders.ground_known(GameState.world_seed) or AsteriskSays.place(GameState, _slot, _day) != _at):
		close(GoatSteps.LATER)

func _show_phase(phase: String, words: String, button: String = "") -> void:
	_phase = phase
	_hint.text = words
	_keys.visible = phase == "copy"
	_go.visible = button != ""
	_go.text = button
	_strip.queue_redraw()
	# A tap still in rhythm must not land on Close while the player waits.
	_track.focus_mode = FOCUS_ALL if phase in ["watch", "matched", "wait"] else FOCUS_NONE
	if _track.focus_mode == FOCUS_ALL:
		_track.grab_focus()
	elif _keys.visible:
		(_keys.get_child(0) as Button).grab_focus()
	else:
		(_go if _go.visible else _back).grab_focus()

func _request() -> void:
	_waiting = true
	_pending = true
	_lost = false
	_show_phase("wait", "Checking with the host...")
	_cancel_args = [_ticket if _ticket else _page_id]
	if not _ticket:
		_since_host = 0
	var reply: Variant = await FarmCommands.request(&"asterisk_finish" if _ticket else &"asterisk_start",
		([_ticket, _picks] + ([_looks] if _looks else [])) if _ticket else [_slot, _day, _mode, _page_id])
	_waiting = false
	if _closed:
		return
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost:
		_show_phase("retry", "No reply yet. She may have counted it." if _ticket else "No reply yet.", "Ask again")
	elif not reply.ok:
		if reply.reason == GoatSteps.LATER:
			_pending = false
			_show_phase("over", reply.reason)
		else:
			_show_phase("retry", reply.reason, "Try again")
	elif _ticket:
		_finish(Winnings.words(reply) + (" You got a little less XP because you needed another try." if _looks else ""))
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_mode = reply.mode
		_tier = GoatSteps.rarity(GameState.world_seed, _day, _slot)
		_rows = GoatSteps.deal(GameState.world_seed, _day, _slot, reply.level, _mode)
		_picture()
		if _mode == Mode.OFF:
			_show_phase("off", "Give the goat a pat.", "Pat her")
		else:
			_show_phase("ready", "Watch the goat and copy two rows of moves.", "Watch")

func _finish(words: String) -> void:
	_lost = false
	_pending = false
	_show_phase("done", words)
	_play(3)

func _play(move: int) -> void:
	if GameSettings.sound_volume() > 0:
		_sound.stream = KnockBar.sound([4, 2, 3, 1][move - 1])
		_sound.play()

func _leading() -> bool:
	return _tier == "legendary" and _round == 1

func _next() -> void:
	if _rest or _closed or not _go.visible:
		return
	if _phase in ["retry", "off"]:
		_age = 0
		_request()  # This press tells the host itself.
	else:
		_touched()
		if _phase == "copy":
			_looks += 1
		_watch()

func _watch() -> void:
	_title.text = "Asterisk Says     %d of 2" % (_round + 1)
	_shown = 0
	_time = 0
	_show_phase("watch", "")
	_beat()

func _beat() -> void:
	_shown += 1
	var move := int(_rows[_round][_shown - 1])
	_hint.text = ("She copies you!  " if _leading() else "Watch her.  ") + GoatSteps.MOVES[move - 1]
	_play(move)
	_strip.queue_redraw()

func _choose(move: int) -> void:
	if _rest or _closed or _phase != "copy":
		return
	_touched()
	var word: String = GoatSteps.MOVES[move - 1]
	if not _leading() and str(move) != _rows[_round][_mine.length()]:
		_looks += 1  # Costs what seeing the moves again does, so trying every key isn't free.
		_hint.text = "%s isn't the one. Try again, or press Show me again." % word
		return
	_mine += str(move)
	_hint.text = "%s! She saw that." % word
	_strip.queue_redraw()
	_play(move)
	if _mine.length() < _rows[_round].length():
		return
	_picks = int(str(_picks) + _mine)
	if _leading():
		_rows[1] = _mine
		_watch()
	else:
		_matched()

## The player is still here. The host counts from the turn's start, so tell it too.
func _touched() -> void:
	_age = 0
	if _pending and _ticket and _since_host >= HOLD_AGAIN:
		_since_host = 0
		FarmCommands.hold_turn(&"asterisk_start", [_slot, _day, _mode, _page_id])

## The move whose sign shows in this place of the row, or 0 for a blank one.
func _sign_at(i: int) -> int:
	if _phase != "watch" and i < _mine.length():
		return int(_mine[i])
	return int(_rows[_round][i]) if _phase == "watch" and i < _shown else 0

func _matched() -> void:
	_time = 0
	_show_phase("matched", "One row down!" if not _round else "Two rows! Both ears up.")

static func _matched_seconds(length: int) -> float:
	# Even a fast copy leaves time to read the two results and clears the host minimum.
	return maxf(1.8, length * 0.51)

static func _pause(tier: String, length: int, shown: int) -> float:
	return GoatSteps.PAUSE if tier == "rare" and shown == length / 2 else 0.0

func _advance(delta: float) -> void:
	_time += delta
	if _phase == "matched":
		if _time < _matched_seconds(_rows[_round].length()):
			return
		if _round:
			_request()
			return
		_round = 1
		_mine = ""
		if _leading():
			_title.text = "Asterisk Says     2 of 2"
			_show_phase("copy", "Your turn to lead! Pick any moves.")
		else:
			_watch()
		return
	var row := _rows[_round]
	var beat := GoatSteps.beat(_mode)
	var pause := _pause(_tier, row.length(), _shown)
	if not GameSettings.reduced_effects():
		_goat.act(int(row[_shown - 1]), minf(1, _time / beat))
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _time < beat:
		return
	if _time < beat + pause:
		_hint.text = "Wait for her next step."
		return
	_time = 0
	if _shown < row.length():
		_beat()
	elif _leading():
		_matched()
	else:
		_show_phase("copy", "Now do her moves from memory. A wrong press, or seeing them again, means a little less XP.", "Show me again")

# A cut-paper sunset behind the rock. Leave the signs on clear paper.
func _draw_track() -> void:
	var h := minf(_track.size.y, _track.size.x * 0.55)
	var mid := _track.size * 0.5
	var sun := mid + Vector2(-minf(_track.size.x * 0.3, h * 0.74), -0.16 * h)
	_track.draw_circle(sun, h * 0.21, NotebookSticker.COLOURS[3], true, -1, true)
	for side: int in [-1, 1]:
		for i: int in 3:
			var base := mid + Vector2(side * _track.size.x * (0.19 + 0.078 * i), h * (0.28 - 0.05 * i))
			var span := Vector2.RIGHT * _track.size.x * 0.091
			_track.draw_line(base - span, base + span, NotebookSticker.COLOURS[0], maxf(2, h * 0.028), true)

func _key_sign(key: Control, move: int) -> void:
	if key.size.x >= 106:
		_sign(key, Vector2(key.size.y * 0.59, key.size.y * 0.5), key.size.y * 0.35, move)

func _draw_signs() -> void:
	if _rows.is_empty():
		return
	var row := _rows[_round]
	var gap := minf(_strip.size.y * 1.28, _strip.size.x / row.length())
	var r := gap * 0.32
	for i: int in row.length():
		var pos := _strip.size * 0.5 + Vector2.RIGHT * gap * (i - (row.length() - 1) * 0.5)
		var watch := _phase == "watch"
		var hit := not watch and i < _mine.length()
		var next := (watch and i == _shown - 1) or (_phase == "copy" and i == _mine.length())
		var move := _sign_at(i)
		_strip.draw_circle(pos, r, COLORS[move - 1] if move else PaperPanel.off_fill(), true, -1, true)
		_strip.draw_circle(pos, r, INK if next else NotebookPaper.RULE, false, 3 if next else 1, true)
		if hit:
			_strip.draw_polyline(PackedVector2Array([pos + Vector2(0.52, 0.68) * r, pos + Vector2(0.85, 1.04) * r,
				pos + Vector2(1.42, 0.22) * r]), INK, 3, true)
		if move:
			_sign(_strip, pos, r, move)

func _sign(on: Control, pos: Vector2, radius: float, move: int) -> void:
	on.draw_set_transform(pos, 0, Vector2.ONE * radius / 16)
	match move:
		1:
			for x: int in [-4, 4]:
				on.draw_line(Vector2(x, -8), Vector2(x, 3), INK, 5, true)
			on.draw_line(Vector2(-10, 8), Vector2(10, 8), INK, 3, true)
		2:
			on.draw_arc(Vector2.ZERO, 9, 0.3, 5.95, 24, INK, 3, true)
			on.draw_polyline(PackedVector2Array([Vector2(1, -5), Vector2(10, -2), Vector2(10, -11)]), INK, 3, true)
		3:
			on.draw_polyline(PackedVector2Array([Vector2(-11, -5), Vector2(0, 7), Vector2(11, -5)]), INK, 4, true)
	on.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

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

func _process(delta: float) -> void:
	if _closed or not _go:
		return
	_rest = _rest and Pads.is_anything_down()
	_age += delta
	_since_host += delta
	var who := GameState.local_player_id
	if _lost and _ticket and _day == GameState.asterisk_says.get("day") and _slot in GameState.asterisk_says.done.get(who, []):
		_finish(Winnings.LOST)
	if _day != GameClock.get_day_index() or not OldShapes.near(GameState, who, _at):
		close(GoatSteps.LATER if _pending else "")
	elif _age >= GoatSteps.WAIT:
		close(IDLE if _pending else "")
	elif _phase in ["watch", "matched"]:
		_advance(delta)
