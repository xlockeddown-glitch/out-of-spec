extends CanvasLayer
## The modal group holds the walker and pad. It leaves no input lock to restore over a talk.

const L := preload("res://scripts/world/lamp_strings.gd")
var hub: HullabalooHub
var day: int
var slot: int
var job: L
var host := Control.new()
var board := Control.new()
var panel: FieldPanel
var status := ScopeTheme.label("", PaperTheme.INK, 23)
var result := ScopeTheme.label("", PaperTheme.GOOD, 23)
var close: Button
var index := 8
var testing := true
var won := false
var waiting := false
## An earlier send got no answer, so the host may have the string already.
var unsure := false
var _pushed: Dictionary[int, int] = {}
var _hold_until := 0

func _ready() -> void:
	name = "LampRepair"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	hub = get_parent() as HullabalooHub
	day = GameClock.get_day_index()
	job = L.new(L.draw(GameState.world_seed, day, slot))
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	host.add_to_group(QuestsUI.MODAL_GROUP)
	panel = FieldPanel.build(host, L.VERB, 900, true, &"lamp", PaperTheme.HONEY)
	PaperTheme.paint(panel.body, PaperTheme.HONEY)
	panel.title.add_theme_font_size_override(&"font_size", 38)
	panel.body.add_child(status)
	board.focus_mode = Control.FOCUS_ALL
	board.custom_minimum_size.y = 160
	board.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	board.draw.connect(_paint)
	board.gui_input.connect(_mouse)
	panel.body.add_child(board)
	panel.body.add_child(result)
	panel.body.add_child(ScopeTheme.label("Test a gap above the wire. Move down to swap a lamp. A miss counts as one touch.", PaperTheme.MUTED, 20))
	close = panel.close_key("Close", queue_free)
	board.focus_exited.connect(board.queue_redraw)
	board.focus_entered.connect(board.queue_redraw)
	CoopSession.lost.connect(queue_free)
	GameState.farm_loaded.connect(queue_free)
	get_viewport().size_changed.connect(_fit)
	_fit()
	# A stick still pushed from the walk here counts once it has come back to rest.
	for pad: int in Pads.connected():
		for axis: int in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var lean := Input.get_joy_axis(pad, axis)
			if absf(lean) >= DialUI.STICK_REST:
				_pushed[axis] = int(signf(lean))
	board.grab_focus()
	_refresh()

func _fit() -> void:
	panel.panel.custom_minimum_size.x = minf(980, get_viewport().get_visible_rect().size.x - 32)

func _process(_delta: float) -> void:
	if GameClock.get_day_index() != day:
		hub._toast(L.NEW_DAY)
		queue_free()
	elif not hub.can_mend() or get_tree().paused or QuestsUI.other_panel_open(get_tree(), host):
		queue_free()

func _tidy_neat() -> bool:
	return GameState.skill_perk("tidy_neat", GameState.local_player_id) > 0


## The touches over the limit that still count as neat.
func _spare() -> int:
	return int(GameState.skill_perk("spare_touch", GameState.local_player_id))

func _refresh() -> void:
	status.text = "String %d of %d     %d dead     Touches %d     Neat within %d" % [
		slot + 1, L.daily(GameState, GameState.local_player_id), job.dead.size(), job.touches, job.neat_limit(_tidy_neat(), _spare())]
	var action := "Test after lamp %d" % index if testing else "Swap lamp %d" % (index + 1)
	panel.note.text = "All lit!" if won else "Saving..." if waiting else "Send it again" if job.dead.is_empty() else action
	result.text = job.message
	board.queue_redraw()

func point(i: int, gap: bool) -> Vector2:
	var t := (i - (0.5 if gap else 0.0)) / 15.0
	return Vector2(lerpf(28, board.size.x - 28, t), 32 + 144 * t * (1 - t) + (0 if gap else 46))

## 1 where power is known to reach, -1 where it is known not to, 0 untested.
func gap_mark(i: int) -> int:
	return 1 if job.dead.is_empty() or i <= job.low else -1 if i >= job.high else 0

func _paint() -> void:
	var mended := job.dead.is_empty()
	var radius := minf(18, board.size.x / 44)
	for i: int in L.SIZE:
		var at := point(i, false)
		var wire := at - Vector2(0, 46)
		var lit := mended or i < job.low
		var ink := PaperTheme.GOOD if lit else PaperTheme.BAD if i >= job.high else PaperTheme.MUTED
		if i > 0:
			var gap := point(i, true)
			var mark := gap_mark(i)
			var tone := PaperTheme.GOOD if mark > 0 else PaperTheme.BAD if mark < 0 else PaperTheme.MUTED
			board.draw_line(point(i - 1, false) - Vector2(0, 46), wire, tone, 4, true)
			board.draw_circle(gap, 11, Color.WHITE)
			board.draw_circle(gap, 10, tone, false, 2, true)
			if mark > 0:
				board.draw_circle(gap, 5, tone)
			elif mark < 0:
				for side: int in [-1, 1]:
					var slash := Vector2(5, side * 5)
					board.draw_line(gap - slash, gap + slash, tone, 3)
		board.draw_line(wire, at, ink, 3, true)
		board.draw_rect(Rect2(at - Vector2(8, radius + 9), Vector2(16, 13)), ink)
		board.draw_circle(at, radius, ScopeTheme.AMBER if mended else Color.WHITE, true, -1, true)
		board.draw_circle(at, radius, ink, false, 3, true)
		board.draw_circle(at - Vector2(5, 5), 3, Color.WHITE if mended else NotebookPaper.PAPER_EDGE)
		board.draw_string(board.get_theme_default_font(), at + Vector2(-20, radius + 22), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 40, 18, PaperTheme.INK)
	if board.has_focus() and mended and not won:
		board.draw_rect(Rect2(Vector2.ONE * 2, board.size - Vector2.ONE * 4), NotebookPaper.CLOTH_DARK, false, 4)
	elif board.has_focus() and not won:
		board.draw_circle(point(index, testing), 17 if testing else radius + 6, NotebookPaper.CLOTH_DARK, false, 4, true)

func _mouse(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT or waiting or won:
		return
	if job.dead.is_empty():
		board.grab_focus()
		_use()
		return
	for gap: bool in [true, false]:
		for i: int in range(int(gap), L.SIZE):
			if point(i, gap).distance_to(event.position) <= 22:
				index = i
				testing = gap
				board.grab_focus()
				_use()
				return

func _use() -> void:
	if waiting or won or is_queued_for_deletion() or Time.get_ticks_msec() < _hold_until or not hub.can_mend():
		return
	if job.dead.is_empty():
		_send()
		return
	if testing:
		job.touch(index)
	else:
		job.swap(index)
		_hold_until = Time.get_ticks_msec() + 300
		if job.dead.is_empty():
			_send()
			return
	_refresh()

## The finished log stays here until the host has said yes or no to it.
func _send() -> void:
	waiting = true
	job.message = "All lit. Saving it."
	_refresh()
	var answer: Dictionary = await FarmCommands.request(&"mend_lamps", [day, slot, job.history, job.grade(_tidy_neat(), _spare())])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	waiting = false
	_hold_until = Time.get_ticks_msec() + 300
	if answer.ok or (unsure and answer.reason == L.GONE):
		won = true
		(hub.get_node("PlaceSounds") as PlaceSounds).lamp_crackle()
		job.message = "%s!  %d Electrics XP" % [str(answer.grade).capitalize(), answer.xp] if answer.ok else "It was saved the first time."
	elif answer.reason == FarmCommands.WAITING_TEXT:
		job.message = "Not saved yet: something else is still being sent. Press again."
	elif answer.reason in [FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER]:
		unsure = true
		job.message = "No answer from the host yet. Press again to send it."
	else:
		hub._toast("Not saved. " + answer.reason)
		queue_free()
		return
	_refresh()

func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing() or (event is InputEventKey and event.physical_keycode == KEY_F11):
		return
	if event is InputEventMouse or is_queued_for_deletion():
		return
	get_viewport().set_input_as_handled()
	# A resize can release keyboard focus while leaving the board up.
	if not board.has_focus() and not close.has_focus():
		board.grab_focus()
	if event is InputEventJoypadMotion:
		var axis: int = event.axis
		var held: int = _pushed.get(axis, 0)
		var strength: float = event.axis_value
		if absf(strength) < DialUI.STICK_REST:
			_pushed[axis] = 0
		if absf(strength) < DialUI.STICK_PUSH or signf(strength) == held:
			return
		_pushed[axis] = int(signf(strength))
	var down := event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next", false, true)
	var up := event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_prev")
	var move := int(event.is_action_pressed(&"ui_right", true)) - int(event.is_action_pressed(&"ui_left", true))
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"open_pause"):
		queue_free()
	elif event.is_action_pressed(&"ui_accept"):
		if close.has_focus():
			queue_free()
		else:
			_use()
	elif down or up or move:
		if close.has_focus():
			board.grab_focus()
		elif (down and (not testing or job.dead.is_empty())) or (up and (testing or job.dead.is_empty())):
			close.grab_focus()
		elif down or up:
			testing = up
			index = clampi(index + (-1 if down else 1), int(testing), 15)
		else:
			index = clampi(index + move, int(testing), 15)
		_refresh()
