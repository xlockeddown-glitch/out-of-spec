class_name HoseUI
extends SideCardUI
## The page for "Eleven Hooks for Eleven Coats". A handle moves with up and down, or with a finger
## anywhere in its window. In co-op each player can hold one: the host's row keeps both heights, and
## what this player is holding stays in the hand until it is let go.

const Q := preload("res://scripts/quest/eleven_hooks_quest.gd")
const AGAIN_S := 0.35
const STEP_S := 0.06
const CODES := {"near": Q.HOSE, "hook": Q.HOOK}

var view := HoseView.new()
var _host := Control.new()
var _at: Dictionary = {"near": 0, "hook": 0}
var _handles: Dictionary[String, Button] = {}
## Moves the host has not been sent yet, and the one it is being asked for.
var _unsent: Dictionary[String, bool] = {}
var _asking := ""
var _drag := ""
var _drag_from := Vector2.ZERO
var _way := 0
var _wait := 0.0
## Somebody came back to look at the hooks, and the quest was over already.
var _visit := false


static func show_page(scene: Node) -> void:
	if not QuestsUI.other_panel_open(scene.get_tree()):
		scene.add_child(HoseUI.new())


func _ready() -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		for direction: int in [-1, 1]:
			if Pads.leaning(axis, direction, DialUI.STICK_REST):
				_pushed[axis] = direction
	quest = Q.ID
	layer = 90
	_before = get_viewport().gui_get_focus_owner()
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	add_child(_host)
	_host.add_to_group(QuestsUI.MODAL_GROUP)
	_shell = _paper_shell(_host, Q.line("title"), 820, 34.0)
	_host.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	for part: PanelContainer in [_shell.panel, _shell.header.get_parent(), _shell.body.get_parent()]:
		var face := part.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		face.content_margin_bottom = 12 if part == _shell.panel else 6
		if part != _shell.header.get_parent():
			face.content_margin_left = 12
			face.content_margin_right = 12
		face.content_margin_top = 6
		part.add_theme_stylebox_override("panel", face)
	_shell.title.add_theme_font_size_override("font_size", 25)
	_shell.note.add_theme_font_size_override("font_size", 16)
	_close = _shell.close_key(SideCase.words("close"), queue_free)
	_close.reparent(_shell.header)
	_close.custom_minimum_size.y = 50
	(_shell.footer.get_parent() as VBoxContainer).add_theme_constant_override("separation", 6)
	_shell.body.add_child(_scroll)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var row := FieldPanel.side_by_side(_scroll)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(view)
	view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.gui_input.connect(_touch)
	var side := FieldPanel.stack(row, 8)
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lines = FieldPanel.stack(side, 6)
	_actions = FieldPanel.stack(side, 6)
	get_viewport().size_changed.connect(_fit)
	GameState.side_changed.connect(_refresh)
	GameState.farm_loaded.connect(_loaded)
	_fit()
	_refresh()
	_say("")


func _fit() -> void:
	var room := get_viewport().get_visible_rect().size
	_host.scale = Vector2.ONE * minf(room.x / 844, room.y / 390)
	_host.size = room / _host.scale


## The saved row with the heights this player sees.
func _seen() -> Dictionary:
	var row: Dictionary = GameState.side_state[quest].duplicate()
	if row.stage == "hung":
		row.value = Q.both(_at.near, Q.tune().first_cm)
	elif row.stage != "" and row.value != Q.both(_at.near, _at.hook):
		row.value = Q.both(_at.near, _at.hook)
		row.found &= ~Q.SLIPS  # What was wrong with the last try no longer holds.
	return row


func _mine(handle: String) -> bool:
	return _unsent.has(handle) or _asking == handle or _drag == handle or (_way != 0 and _held_handle() == handle)


func _refresh() -> void:
	var row: Dictionary = GameState.side_state[quest]
	var new_page: bool = _shown != [row.stage, row.pick]
	if new_page:
		_unsent.clear()
		_drag = ""
		_way = 0
	if row.stage == "hung":
		if new_page:
			_at.near = Q.tune().hose_start_cm
	else:
		if new_page or not _mine("near"):
			_at.near = Q.near_of(row)
		if new_page or not _mine("hook"):
			_at.hook = Q.rail_end(row) if row.stage in ["", "level"] else Q.hook_of(row)
	if new_page:
		_visit = _shown.is_empty() and row.stage == "hung"
		if not _shown.is_empty():
			_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
		_shown = [row.stage, row.pick]
		_build(Q.card(row, _friends()))
	_show()


func _friends() -> bool:
	return GameState.players_present().size() > 1


func _build(page: Dictionary) -> void:
	_shell.title.text = SideCase.titled(page.title, {"cost": page.cost})
	_stops = []
	_handles = {}
	for child: Node in _actions.get_children() + view.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	var stage: String = _shown[0]
	for handle: String in {"asked": ["hook"], "hose": ["near", "hook"], "middle": ["near", "hook"], "hung": ["near"]}.get(stage, []):
		var grip := Button.new()
		grip.size = Vector2(56, 56)
		grip.flat = true
		grip.mouse_filter = Control.MOUSE_FILTER_IGNORE  # The whole window takes the finger.
		grip.accessibility_name = Q.line("grip_" + handle)
		view.add_child(grip)
		_handles[handle] = grip
		_stops.append(grip)
	for arg: Variant in page.choices:
		_button(_actions, page.choices[arg], _press.bind(page.action, arg))
		PaperTheme.tint(_stops.back() as Button, KEY_FACES[page.choices.keys().find(arg) % KEY_FACES.size()])
	_actions.visible = not page.choices.is_empty()
	_stops.append(_close)
	var ring := PaperTheme.ring()
	for stop: Control in _stops:
		# The rock behind the handles is dark.
		stop.add_theme_stylebox_override("focus", ScopeTheme.focus_box() if stop.get_parent() == view else ring)
		if stop.get_parent() == _actions:
			stop.add_theme_font_size_override("font_size", 18)
			(stop as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			for state: String in ["normal", "hover", "pressed"]:
				var face := stop.get_theme_stylebox(state).duplicate() as StyleBoxFlat
				face.content_margin_top = 6
				face.content_margin_bottom = 6
				stop.add_theme_stylebox_override(state, face)
	(_stops[0] if not _handles.is_empty() else _close).grab_focus()


## Draws the two heights and says what they mean.
func _show() -> void:
	var row := _seen()
	view.show_row(row, _at.near, _at.hook)
	var lines: Array = Q.card(row, _friends()).lines
	if _visit:
		lines[0] = Q.line("coats" if Q.class_is_here(GameState) else "empty")
	FieldPanel.set_lines(_lines, lines, "", 16)
	for label: Label in _lines.get_children():
		label.add_theme_constant_override("line_spacing", 0)
	for handle: String in _handles:
		var at := view.handle_center(handle) + (Vector2(0, 14) if handle == "near" else Vector2.ZERO)
		_handles[handle].position = (at - Vector2(28, 28)).clamp(Vector2(2, 2), HoseView.WIDE - Vector2(58, 58))


func _say(words: String) -> void:
	_shell.note.text = words
	_shell.footer.visible = words != ""


# --- Moving ----------------------------------------------------------------------

func _held_handle() -> String:
	var focused := get_viewport().gui_get_focus_owner()
	for handle: String in _handles:
		if _handles[handle] == focused:
			return handle
	return ""


func _move(handle: String, to: int) -> void:
	var ends: Array = Q.tune().hose_cm if handle == "near" else Q.tune().hook_cm
	to = clampi(to, int(ends[0]), int(ends[1]))
	if to == _at[handle]:
		return
	_at[handle] = to
	if _shown[0] != "hung":
		_unsent[handle] = true
	_say("")
	_show()


func _touch(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_drag = ""
		var handle := view.handle_at(event.position)
		if event.pressed and _handles.has(handle):
			_drag = handle
			_drag_from = Vector2(event.position.y, _at[handle])
			_handles[handle].grab_focus()
	elif event is InputEventMouseMotion and _drag != "":
		_move(_drag, roundi(_drag_from.y + (_drag_from.x - event.position.y) / view.px_per_cm(_drag)))


func _input(event: InputEvent) -> void:
	if _held_handle() != "" and not event is InputEventMouse and not Controls.for_notes(event):
		var up: bool = event.is_action(&"ui_up")
		if (up or event.is_action(&"ui_down")) and not event is InputEventJoypadMotion:
			if event.is_pressed() and not event.is_echo():
				_start(1 if up else -1)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
			if _fresh_push(event):
				_start(-_pushed[JOY_AXIS_LEFT_Y])
			get_viewport().set_input_as_handled()
			return
	super._input(event)


func _start(way: int) -> void:
	_way = way
	_wait = AGAIN_S
	_step()


func _step() -> void:
	var handle := _held_handle()
	_move(handle, _at[handle] + _way * (2 if _shown[0] == "asked" else 1))


func _still_held() -> bool:
	return Input.is_action_pressed(&"ui_up" if _way > 0 else &"ui_down") or _pushed.get(JOY_AXIS_LEFT_Y, 0) == -_way


func _process(delta: float) -> void:
	if _way != 0:
		if _held_handle() == "" or not _still_held():
			_way = 0
		else:
			_wait -= delta
			if _wait <= 0.0:
				_wait += STEP_S
				_step()
	var lit: String = _drag if _drag != "" else _held_handle()
	if view.lit != lit:
		view.lit = lit
		view.queue_redraw()
	if not _busy and not _unsent.is_empty():
		for handle: String in _unsent.keys():
			if _drag != handle and _way == 0:
				_tell(handle)
				return


func _tell(handle: String) -> void:
	_unsent.erase(handle)
	_busy = true
	_asking = handle
	var stage: String = _shown[0]
	var reply: Variant = await FarmCommands.request(&"side_answer", [quest, CODES[handle] - _at[handle]])
	_busy = false
	_asking = ""
	if is_inside_tree() and not is_queued_for_deletion() and not (reply is Dictionary and reply.ok) and _shown[0] == stage:
		_say(WellUI.said_by(reply))
		_refresh()


# --- The buttons -----------------------------------------------------------------

func _press(action: StringName, arg: Variant) -> void:
	if _busy or Time.get_ticks_msec() < _hold_until or is_queued_for_deletion():
		return
	if arg is float:
		if arg == Q.CHECK:
			if not view.still():
				_say(Q.line("wait"))
				return
			arg = Q.check_arg(_seen())
			_unsent.clear()
		elif arg == Q.COAT:
			arg -= _at.hook
			_unsent.clear()
	_busy = true
	_say("")
	var reply: Variant = await FarmCommands.request(action, [quest, arg])
	_busy = false
	if not is_inside_tree() or is_queued_for_deletion():
		return
	# A wrong try has its words on the page already.
	var said := WellUI.said_by(reply)
	var lines: Array = Q.card(_seen(), _friends()).lines
	_say("" if said in lines else said)
	if not (reply is Dictionary and reply.ok):
		_refresh()
