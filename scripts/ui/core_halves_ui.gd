class_name CoreHalvesUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const Art := preload("res://scripts/world/core_halves_view.gd")
const GOAL := "Turn the marked piece until the bands line up, then slide it left."
const SLIDE_S := 0.45

var _page_id := -get_instance_id()
var _site: Dictionary = {}
var _slot: int
var _day: int
var _at: Vector2
var _ticket := 0
var _mode: int
var _row: Dictionary
var _cut := 0
var _turns := 0
var _picks := 0
var _age := 0.0
var _earliest := 0.0
var _settling := false
var _slide := 0.0
var _rolling := 0.0
var _rest := true
var _lost := false
var _retry := false
var _won := false
var _axes: Dictionary[int, int] = {}
var _up: Button
var _down: Button
var _join: Button
var _back: Button
var _sound := AudioStreamPlayer.new()

func _init() -> void:
	_cancel = &"core_cancel"

func start(slot: int, day: int, site: Dictionary = {}) -> void:
	_site = site
	_cancel = &"core_cancel" if _site.is_empty() else &"cave_core_cancel"
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	add_child(_sound)
	if _site.is_empty():
		_at = CoreHalves.place(GameState, slot, day) if FarmBorders.ground_known(GameState.world_seed) else Vector2.INF
		if not _at.is_finite():
			close.call_deferred(CoreRoll.LATER)
			return
	elif _site.has("place") and _site.place.call(slot, day) != _site.cell:
		close.call_deferred(CoreRoll.LATER)
		return
	GameState.world_seed_changed.connect(close)
	if _site.is_empty():
		for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed,
				GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
			changed.connect(_site_changed)
	_axes = {JOY_AXIS_LEFT_X: int(signf(Pads.left_stick().x)), JOY_AXIS_LEFT_Y: int(signf(Pads.left_stick().y))}
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	var small := size.y < 460 or size.x < 650
	_panel.custom_minimum_size = Vector2(minf(800, size.x * center.anchor_right - 14), minf(480, size.y - 12))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperPanel.PAPER, NotebookPaper.CLOTH, 6, 19, 12 if small else 22))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 7 if small else 13)
	_title.get_parent().get_child(1).free()
	_title.text = _site.title if _site.has("title") else "A Core in Two Places"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 20 if small else 31)
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_hint.add_theme_color_override(&"font_color", PaperPanel.INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if small else 20)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track.focus_mode = FOCUS_NONE
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override(&"separation", 10)
	stack.add_child(keys)
	_up = PaperPanel.button("Turn up", _turn.bind(-1))
	_down = PaperPanel.button("Turn down", _turn.bind(1))
	_join = PaperPanel.button("Slide left", _press)
	FieldPanel.says_why(_join)
	_back = PaperPanel.button("Close", close)
	for key: Button in [_up, _down, _join, _back]:
		keys.add_child(key)
		key.custom_minimum_size.y = 36 if small else 48
		key.add_theme_font_size_override(&"font_size", 15 if small else 20)
	_request()

func _site_changed() -> void:
	if _site.is_empty() and _pending and not _closed and (not FarmBorders.ground_known(GameState.world_seed) or CoreHalves.place(GameState, _slot, _day) != _at):
		close(CoreRoll.LATER)

func _request() -> void:
	_pending = true
	_waiting = true
	_lost = false
	_retry = false
	_up.hide()
	_down.hide()
	_join.hide()
	_back.grab_focus()
	_hint.text = _site.checking if _site.has("checking") else "Checking the core..."
	_cancel_args = [_ticket if _ticket else _page_id]
	var action: StringName = &"core_finish" if _ticket else &"core_start"
	if not _site.is_empty(): # the other place this screen is used: the mine's cores
		action = &"cave_core_finish" if _ticket else &"cave_core_start"
	var reply: Variant = await FarmCommands.request(action, [_ticket, _picks] if _ticket else [_slot, _day, _mode, _page_id])
	_waiting = false
	if _closed:
		return
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost or not reply.ok:
		var lost_finish: String = _site.lost_finish if _site.has("lost_finish") else "No reply yet. The core may be whole."
		_hint.text = (lost_finish if _ticket else "No reply yet.") if _lost else reply.reason
		if not _lost and (reply.reason == CoreRoll.LATER or reply.reason in _site.get("final", [])):
			_pending = false
			return
		_retry = true
		_join.text = "Ask again" if _lost else "Try again"
		_join.disabled = false
		_join.show()
		_join.grab_focus()
	elif _ticket:
		_finish()
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_mode = reply.mode
		_row = CoreRoll.deal(GameState.world_seed, _day, _slot, reply.level, _mode, _site.get("deal", "core"))
		_earliest = _age + CoreRoll.MIN_MS * _row.starts.size() / 1000.0
		_join.show()
		if _mode == Mode.OFF:
			_hint.text = _site.off_hint if _site.has("off_hint") else "Slide the pieces together."
			_join.text = "Slide left"
			_join.grab_focus()
		else:
			_up.show()
			_down.show()
			_up.grab_focus()
			_feedback(_site.goal if _site.has("goal") else GOAL)
		_track.queue_redraw()

func _finish() -> void:
	_lost = false
	_pending = false
	_won = true
	_join.hide()
	_back.grab_focus()
	var source := DataManager.get_record(GameState.SKILLS_TABLE, "core_" + _row.rarity, "xp_sources")
	var find: String = str(_site.done_line) if _site.has("done_line") else {"common": "A whole core!", "uncommon": "A striped core!", "rare": "Forked veins!",
		"legendary": "A perfect hex bolt!"}[_row.rarity]
	_hint.text = "%s   +%d Earthworks XP" % [find, source.xp]
	_track.queue_redraw()
	_play(2)

func _play(id: int) -> void:
	if GameSettings.sound_volume() > 0:
		_sound.stream = KnockBar.sound(id)
		_sound.play()

func _feedback(words: String) -> void:
	var fits := CoreRoll.aligned(_row, _cut, _turns)
	_hint.text = "The bands line up! Slide left." if fits else words
	_join.disabled = not fits
	_join.text = "Slide left" if fits else "Align first"
	_track.queue_redraw()

func _turn(step: int) -> void:
	if _closed or _rest or not _up.visible or _slide > 0:
		return
	_turns = posmod(_turns + step, _row.bands.size())
	_rolling = 0.0 if GameSettings.reduced_effects() else -float(step)
	var offset: int = (_row.starts[_cut] + _turns) % _row.bands.size()
	var hint := "Look for the wide band with dots."
	if _mode == Mode.RELAXED or offset in [1, _row.bands.size() - 1]:
		hint = "Nearly there. Turn up." if offset * 2 < _row.bands.size() else "Nearly there. Turn down."
	_feedback(hint)
	_play(4)

func _press() -> void:
	if _closed or _rest or _waiting or not _join.visible or _join.disabled or _slide > 0:
		return
	if _retry:
		_request()
		return
	if _mode != Mode.OFF:
		_picks = _picks * 10 + _turns
	_rolling = 0.0
	_slide = SLIDE_S
	_hint.text = "A snug fit!"
	_play(5)
	if GameSettings.reduced_effects():
		_advance(SLIDE_S)

func _advance(delta: float) -> void:
	_slide = maxf(0, _slide - delta)
	_track.queue_redraw()
	if _slide > 0:
		return
	_cut += 1
	if _cut < _row.starts.size():
		_turns = 0
		_up.grab_focus()
		_feedback("One more piece. Match the last break.")
	elif _mode == Mode.OFF or _age >= _earliest:
		_request()
	else:
		# A quick match still gets its full settling time on the host.
		_settling = true
		_up.hide()
		_down.hide()
		_join.hide()
		_back.grab_focus()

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

func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not PlaytestNotes.is_typing() and event.is_action(&"ui_accept"):
		accept_event()

func _process(delta: float) -> void:
	if _closed or not _back:
		return
	_rest = _rest and Pads.is_anything_down()
	_age += delta
	var who := GameState.local_player_id
	var already_done: bool = _site.done.call(_slot, _day) if _site.has("done") else (_day == GameState.core_halves.get("day") and _slot in GameState.core_halves.done.get(who, []))
	if _lost and _ticket and already_done:
		_finish()
	var still_near: bool = _site.near.call(who) if _site.has("near") else OldShapes.near(GameState, who, _at)
	if _age >= CoreRoll.WAIT or _day != GameClock.get_day_index() or not still_near:
		close(CoreRoll.LATER if _pending else "")
	elif _settling and _age >= _earliest:
		_settling = false
		_request()
	elif _slide > 0:
		_advance(SLIDE_S if GameSettings.reduced_effects() else delta)
	elif _rolling != 0:
		_rolling = 0.0 if GameSettings.reduced_effects() else move_toward(_rolling, 0, delta * 7)
		_track.queue_redraw()

# Each cut shows the same rows wrapped around a different starting point.
# The curve comes back to its original height at both ends of every piece.
func _draw_track() -> void:
	if _row.is_empty():
		return
	var fit := minf(_track.size.x / 620, _track.size.y / 270)
	_track.draw_set_transform(_track.size * 0.5, 0, Vector2.ONE * fit)
	var count: int = _row.starts.size() + 1
	var width := (570.0 - 36 * (count - 1)) / count
	var moved := 1.0 - smoothstep(0, SLIDE_S, _slide) if _slide > 0 else 0.0
	var first := -285.0 + 18 * (_cut + moved)
	var rail := Rect2(-303, 88, 606, 35)
	_track.draw_style_box(ScopeTheme.box(NotebookPaper.PAPER_EDGE, PaperPanel.STAMP, 3, 15), rail)
	for i: int in 29:
		var p := Vector2(-280 + 20 * i, 117)
		_track.draw_line(p, p + Vector2.UP * (12 if i % 4 == 0 else 6), PaperPanel.STAMP, 2, true)
	for i: int in count:
		var x := first + width * i + 36 * maxf(0, i - _cut - moved)
		var active := i == _cut + 1
		var shift := 0.0
		if i > _cut and _mode != Mode.OFF:
			shift = _row.starts[i - 1] + (_turns + _rolling if active else 0.0)
		_piece(x, width, shift, active)
	if _won and _row.rarity == "legendary":
		_bolt()

func _piece(x: float, width: float, shift: float, active: bool) -> void:
	var rect := Rect2(x, -96, width, 196)
	var mid := x + width * 0.5
	if active:
		_track.draw_style_box(ScopeTheme.box(Art.HONEY, PaperPanel.INK, 3, 25), rect.grow(7))
		_track.draw_colored_polygon(PackedVector2Array([Vector2(mid - 18, -132), Vector2(mid + 18, -132), Vector2(mid, -108)]), PaperPanel.INK)
	_track.draw_style_box(ScopeTheme.box(Art.ROCK.darkened(0.28), PaperPanel.INK, 3, 19), rect)
	_track.draw_style_box(ScopeTheme.box(Art.ROCK, Art.ROCK, 0, 16), rect.grow_individual(-3, -4, -3, -17))
	_track.draw_line(Vector2(x + 16, -87), Vector2(x + width - 16, -87), Art.ROCK.lightened(0.43), 5, true)
	for i: int in 11:
		var p := Vector2(x + width * (i + 1) / 12, -76 + (i * 73) % 149)
		_track.draw_circle(p, 2 + i % 3, Art.ROCK.darkened(0.2), true, -1, true)
	var steps: int = _row.bands.size()
	for i: int in steps:
		var mark: int = _row.bands[i]
		if mark < 0:
			continue
		var pos := fposmod(i + shift + 0.5, steps)
		var y := (pos / steps - 0.5) * 166
		var weight := minf(1, minf(pos, steps - pos) * 2)
		if weight > 0.05:
			_band(Vector2(x, y), width, mark, weight)

func _band(start: Vector2, width: float, mark: int, weight: float) -> void:
	var line := PackedVector2Array()
	var tint: Color = [Art.HONEY, Art.MINT, Art.MILK, Art.ROSE][mark]
	var thick: float = [18, 13, 6, 10][mark] * weight
	for j: int in 25:
		var t := j / 24.0
		line.append(start + Vector2(t * width, 4 * sin(TAU * t)))
	_track.draw_polyline(line, PaperPanel.INK, thick + 2, true)
	_track.draw_polyline(line, tint, thick, true)
	if mark == 0:
		for j: int in range(2, 24, 4):
			_track.draw_circle(line[j], 4.6 * weight, PaperPanel.INK, true, -1, true)
			_track.draw_circle(line[j], 3.1 * weight, Art.MILK, true, -1, true)
	elif mark == 1:
		_track.draw_polyline(line, PaperPanel.INK, 4 * weight, true)
	elif mark == 2 and _row.rarity == "rare":
		var fork := (Vector2.UP if start.y > -60 else Vector2.DOWN) * 14 * weight
		for side: int in [0, 24]:
			var branch := PackedVector2Array([line[side] + fork, line[side + (4 if side == 0 else -4)] + fork, line[12]])
			_track.draw_polyline(branch, tint, 4 * weight, true)
	elif mark == 3:
		for j: int in range(1, 24, 3):
			_track.draw_line(line[j], line[j+1], PaperPanel.INK, 4 * weight, true)

# A bolt hidden inside the middle of the core.
func _bolt() -> void:
	_track.draw_circle(Vector2.ZERO, 56, PaperPanel.INK, true, -1, true)
	_track.draw_circle(Vector2.ZERO, 51, Art.ROCK.darkened(0.43), true, -1, true)
	for layer: int in 3:
		var shape := PackedVector2Array()
		for j: int in 6:
			shape.append(Vector2.from_angle(j * TAU / 6) * (44 - 7 * layer) + Vector2.UP * layer * 3)
		_track.draw_colored_polygon(shape, [ScopeTheme.GOLD.darkened(0.4), Art.HONEY, Art.MILK][layer])
	_track.draw_circle(Vector2(0, -6), 15, ScopeTheme.GOLD, true, -1, true)
	_track.draw_arc(Vector2(0, -6), 15, PI, 1.6 * PI, 18, PaperPanel.INK, 3, true)
