class_name FrostZippersUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const GUIDE := "Pull left or right along the crack with no gaps."
const MISS := "That crack has a gap. Try the other side."
const ICE: Color = NotebookSticker.COLOURS[5]
const SNOW := ScopeTheme.INK
const EDGE: Color = FrostZippersView.EDGE
const CURL := Vector2(0, 49)
const SIZE := Vector2(480, 250)

var _page_id := -get_instance_id()
var _site: Dictionary = {} # another place this is played (CaveJobView.site_of); empty on the farm
var _slot: int
var _day: int
var _at: Vector2
var _mode: int
var _ticket := 0
var _tier: String
var _base_xp: int
var _path: Array[int] = []
var _pulls: Array[int] = []
var _keys: Array[Button] = []
var _back: Button
var _lift: Button
var _axes: Dictionary[int, int] = {}
var _rest := true
var _lost := false
var _age := 0.0
var _ready_at := 0
var _miss := -1
var _drag := CURL
var _peel := 0.0
var _end := -1.0

func _init() -> void:
	_cancel = &"frost_cancel"

func start(slot: int, day: int, site: Dictionary = {}) -> void:
	_site = site
	_cancel = _site.get("cancel", &"frost_cancel")
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	if _site.is_empty():
		_at = FrostZippers.place(GameState, slot, day) if FarmBorders.ground_known(GameState.world_seed) else Vector2.INF
		if not _at.is_finite():
			close.call_deferred(FrostPeel.LATER)
			return
		for changed: Signal in [GameState.terrain_changed, GameState.structures_changed, GameState.crops_changed,
				GameState.stone_changed, GameState.nails_changed, GameState.well_changed, GameState.world_seed_changed]:
			changed.connect(_site_changed)
	else:
		if _site.place.call(slot, day) != _site.cell:
			close.call_deferred(FrostPeel.LATER)
			return
		GameState.world_seed_changed.connect(close)
	_seed_axes(Pads.left_stick())
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	var small := size.y < 450 or size.x < 650
	_panel.custom_minimum_size = Vector2(minf(740, size.x * center.anchor_right - 14), minf(540, size.y - 14))
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperPanel.PAPER, NotebookPaper.CLOTH, 5, 18, 11 if small else 20))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 6 if small else 12)
	_title.get_parent().get_child(1).free()
	_title.text = _site.get("title", "Frost Zippers")
	_title.add_theme_font_override(&"font", NotebookUI.hand_font())
	_title.add_theme_font_size_override(&"font_size", 20 if small else 30)
	_title.add_theme_color_override(&"font_color", PaperPanel.STAMP)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override(&"font_color", PaperPanel.INK)
	_hint.add_theme_font_size_override(&"font_size", 15 if small else 20)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track.focus_mode = FOCUS_NONE
	_track.custom_minimum_size.y = 56
	_track.size_flags_vertical = SIZE_EXPAND_FILL
	_track.gui_input.connect(_touch)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	stack.add_child(row)
	_keys.append(PaperPanel.button("Pull left", _pull.bind(0)))
	_keys.append(PaperPanel.button("Pull right", _pull.bind(1)))
	_lift = PaperPanel.button("Lift ribbon", _on_lift)
	_back = PaperPanel.button("Close", close)
	for key: Button in [_keys[0], _keys[1], _lift, _back]:
		key.custom_minimum_size.y = 32 if small else 46
		key.add_theme_font_size_override(&"font_size", 15 if small else 20)
		row.add_child(key)
	_request()

func _seed_axes(stick: Vector2) -> void:
	_axes[JOY_AXIS_LEFT_X] = int(signf(stick.x)) if absf(stick.x) >= DialUI.STICK_REST else 0
	_axes[JOY_AXIS_LEFT_Y] = int(signf(stick.y)) if absf(stick.y) >= DialUI.STICK_REST else 0

func _site_changed() -> void:
	if _pending and not _closed and (not FarmBorders.ground_known(GameState.world_seed) or FrostZippers.place(GameState, _slot, _day) != _at):
		close(FrostPeel.LATER)

func _on_lift() -> void:
	if not _rest and _lift.visible:
		_request()

func _request() -> void:
	if _waiting or _closed:
		return
	_pending = true
	_lost = false
	for key: Button in [_keys[0], _keys[1], _lift]:
		key.hide()
	_back.grab_focus()
	# A quick set of pulls can beat the minimum, especially with motion off.
	var left := _ready_at - Time.get_ticks_msec()
	if left > 0:
		_hint.text = "The last curl is coming loose."
		await get_tree().create_timer(left * 0.001).timeout
		if _closed:
			return
	_waiting = true
	_hint.text = _site.get("checking", "Checking the frost...")
	_cancel_args = [_ticket if _ticket else _page_id]
	var action: StringName = _site.get("finish", &"frost_finish") if _ticket else _site.get("start", &"frost_start")
	var reply: Variant = await FarmCommands.request(action,
		[_ticket, FrostPeel.picks(_pulls)] if _ticket else [_slot, _day, _mode, _page_id])
	_waiting = false
	if _closed:
		return
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost or not reply.ok:
		var lost_finish: String = _site.get("lost_finish", "No reply yet. The frost may be off.")
		_hint.text = (lost_finish if _ticket else "No reply yet.") if _lost else reply.reason
		if not _lost and (reply.reason == FrostPeel.LATER or reply.reason in _site.get("final", [])):
			_pending = false
			return
		_lift.text = "Ask again" if _lost else "Try again"
		_lift.show()
		_lift.grab_focus()
	elif _ticket:
		_finish(reply.get("xp", _base_xp))
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_mode = reply.mode
		var zone: String = _site.get("deal", "")
		_tier = FrostPeel.rarity(GameState.world_seed, _day, _slot, zone)
		_base_xp = int(DataManager.get_record(&"skills", "frost_" + _tier, "xp_sources").xp)
		_path = FrostPeel.forks(GameState.world_seed, _day, _slot, reply.level, _mode, zone)
		_ready_at = Time.get_ticks_msec() + FrostPeel.PULL_MS * _path.size()
		_next()

func _next() -> void:
	var step := _pulls.size()
	var full := step == _path.size()
	_title.text = _site.get("title", "Frost Zippers")
	if not _path.is_empty():
		_title.text += "    %d of %d" % [step, _path.size()]
	_hint.text = _site.get("goal", GUIDE)
	if full:
		_lift.text = "Lift ribbon"
		_hint.text = "Lift the loose ribbon of frost."
	elif _tier == "rare" and step * 2 == _path.size():
		_hint.text = "A second layer! Follow the next crack."
	elif _mode == Mode.RELAXED:
		_hint.text = "Pull left along the solid crack." if not _path[step] else "Pull right along the solid crack."
	for key: Button in _keys:
		key.visible = not full
	_lift.visible = full
	(_lift if full else _keys[0]).grab_focus()
	_track.queue_redraw()

func _pull(side: int) -> void:
	if _rest or _closed or _waiting or not _keys[0].visible:
		return
	_mouse = false
	_peel = 0.0
	_miss = -1
	if side != _path[_pulls.size()]:
		_miss = side
		_hint.text = MISS
		_track.queue_redraw()
		return
	_pulls.append(side)
	if not GameSettings.reduced_effects():
		_peel = 1.0
	_next()

func _finish(xp: int) -> void:
	_pending = false
	_lost = false
	_lift.hide()
	_back.grab_focus()
	_end = 1.0 if GameSettings.reduced_effects() else 0.0
	var prize := "A whole spiral!" if _tier == "legendary" else ("Two ribbons!" if _tier == "rare" else "One long ribbon!")
	_hint.text = "%s  +%d Scavenging XP" % [_site.get("done_line", prize), xp]
	_track.queue_redraw()

func _process(delta: float) -> void:
	if _closed or not _back:
		return
	_age += delta
	_rest = _rest and Pads.is_anything_down()
	var who := GameState.local_player_id
	var still_near: bool = OldShapes.near(GameState, who, _at) if _site.is_empty() else _site.near.call(who)
	if _age >= FrostPeel.WAIT or _day != GameClock.get_day_index() or not still_near:
		close(_site.get("later", "The frost will wait.") if _pending else "")
		return
	var already_done: bool = _site.done.call(_slot, _day) if not _site.is_empty() \
			else _day == GameState.frost_zippers.get("day") and _slot in GameState.frost_zippers.done.get(who, [])
	if _lost and _ticket and already_done:
		_finish(_base_xp)
	if _end >= 0 and _end < 1:
		_end = 1.0 if GameSettings.reduced_effects() else minf(1, _end + delta * 1.3)
		_track.queue_redraw()
	elif _peel > 0:
		_peel = 0.0 if GameSettings.reduced_effects() else maxf(0, _peel - delta * 2.3)
		_track.queue_redraw()

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
		return
	if event is InputEventJoypadMotion:
		var way := int(signf(event.axis_value))
		var held: int = _axes.get(event.axis, 0)
		if absf(event.axis_value) < DialUI.STICK_REST:
			_axes[event.axis] = 0
		elif absf(event.axis_value) >= DialUI.STICK_PUSH:
			_axes[event.axis] = way
		if _rest or absf(event.axis_value) < DialUI.STICK_PUSH or held == way:
			accept_event()
			return
	if _rest and (event.is_action(&"ui_accept") or event.is_action(&"interact") or event.is_action(&"ui_left") or event.is_action(&"ui_right")):
		accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not PlaytestNotes.is_typing() and event.is_action(&"ui_accept"):
		accept_event()

func _fit() -> float:
	return minf(_track.size.x / SIZE.x, _track.size.y / SIZE.y)

# Catch the corner and drag up either branch, or tap a branch directly.
func _touch(event: InputEvent) -> void:
	if _rest or _closed or not _keys[0].visible or _fit() <= 0 or PlaytestNotes.is_typing():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = (event.position - _track.size * 0.5) / _fit()
		if event.pressed:
			_mouse = true
			_drag = p
		elif _mouse:
			_mouse = false
			if absf(p.x) > 32:
				_pull(int(p.x > 0))
		_track.queue_redraw()
	elif event is InputEventMouseMotion and _mouse:
		_drag = (event.position - _track.size * 0.5) / _fit()
		_track.queue_redraw()

# The next fork is playable as soon as the pull counts, even while the ribbon curls.
func _gap(side: int) -> float:
	if side == _path[_pulls.size()]:
		return 0.0
	return 0.18 if _mode == Mode.SHARP else 0.35

func _draw_track() -> void:
	if not _ticket or _fit() <= 0:
		return
	_track.draw_set_transform(_track.size * 0.5, 0, Vector2.ONE * _fit())
	var slab := Rect2(-235, -120, 470, 216)
	var second := _tier == "rare" and _pulls.size() * 2 >= _path.size()
	var tint: Color = NotebookSticker.COLOURS[2] if second else ICE
	_track.draw_style_box(ScopeTheme.box(EDGE, EDGE, 2, 36), Rect2(slab.position + Vector2.DOWN * 7, slab.size))
	_track.draw_style_box(ScopeTheme.box(tint, SNOW, 5, 36), slab)
	for i: int in 26:
		var p := Vector2(202 * sin(i * 2.42), 78 * cos(i * 4.31) - 10)
		_track.draw_circle(p, 2 + i % 3, SNOW, true, -1, true)
	for i: int in _path.size():
		var x := (i - (_path.size() - 1) * 0.5) * minf(23, 430.0 / _path.size())
		_track.draw_circle(Vector2(x, 116), 5, EDGE, true, -1, true)
		if i >= _pulls.size():
			_track.draw_circle(Vector2(x, 116), 3, PaperPanel.PAPER, true, -1, true)
	if _end >= 0 or _pulls.size() == _path.size():
		var spring := 0.0 if _end < 0 else sin(PI * _end)
		var gold := _tier == "legendary"
		for side: int in ([-1, 1] if second else [0]):
			_ribbon(Vector2(side * 103, -14), (63 if second else 77) + spring * 15, 2.65 if gold else 1.55, _end * TAU if gold else spring * 0.7)
		if gold:
			for i: int in 10:
				_flake(Vector2.from_angle(i * TAU / 10) * Vector2(157 + spring * 31, 84), 10)
		return
	for side: int in 2:
		var dir := side * 2 - 1
		var tip := Vector2(dir * 156, -66)
		var bend := 16.0 * sin(_pulls.size() * 2.4 + side)
		var seam := PackedVector2Array([CURL, Vector2(0, 13), Vector2(dir * 57, -19 + bend), Vector2(dir * 74, -10 + bend), tip])
		# Both ends wear a snowflake. Only one seam reaches it without a gap.
		var start := seam[3]
		var gap := _gap(side)
		if gap > 0:
			seam[4] = start.lerp(tip, 0.47 - gap)
			_track.draw_line(start.lerp(tip, 0.47 + gap), tip, PaperPanel.INK, 6, true)
		_track.draw_polyline(seam, PaperPanel.INK, 6, true)
		_flake(tip, 29)
		if _miss == side:
			for way: int in [-1, 1]:
				var arm := Vector2(14, way * 14)
				_track.draw_line(start.lerp(tip, 0.47) - arm, start.lerp(tip, 0.47) + arm, ScopeTheme.CARD_ALERT, 8, true)
	var hand := CURL
	if _mouse and not GameSettings.reduced_effects():
		hand = _drag.clamp(Vector2(-158, -65), Vector2(158, 51))
	elif _peel > 0:
		# Sweep the loose end below both branches so the mitten can't cover a gap.
		hand = CURL.lerp(Vector2((_pulls[-1] * 2 - 1) * 136, 32), sin(PI * _peel))
	if hand != CURL:
		_track.draw_line(CURL, hand, EDGE, 22, true)
		_track.draw_line(CURL, hand, SNOW, 15, true)
	_ribbon(hand, 23 + 0.42 * _pulls.size(), 1.3, _peel * PI)
	var palm := hand + Vector2(23, 14)
	for r: int in [23, 19]:
		var fill := PaperPanel.STAMP if r == 23 else ScopeTheme.TERRA
		_track.draw_circle(palm, r, fill, true, -1, true)
		_track.draw_circle(palm + Vector2(-19, 2), r - 10, fill, true, -1, true)
	_track.draw_line(palm + Vector2(-9, 18), palm + Vector2(18, 10), SNOW, 9, true)

func _flake(p: Vector2, r: float) -> void:
	_track.draw_circle(p, r, EDGE, true, -1, true)
	for i: int in 3:
		var arm := Vector2.from_angle(PI / 6 + i * PI / 3) * r * 0.76
		_track.draw_line(p - arm, p + arm, SNOW, r * 0.18, true)
	_track.draw_circle(p, 0.22 * r, ScopeTheme.GOLD, true, -1, true)

func _ribbon(p: Vector2, radius: float, turns: float, angle: float) -> void:
	var strip := PackedVector2Array()
	for i: int in 91:
		var t := i / 90.0
		strip.append(p + Vector2.from_angle(angle + TAU * turns * t) * radius * (1 - 0.92 * t))
	var w := radius * 0.55 / turns
	_track.draw_polyline(strip, EDGE, w + 6, true)
	_track.draw_polyline(strip, ScopeTheme.GOLD if _tier == "legendary" else SNOW, w, true)
