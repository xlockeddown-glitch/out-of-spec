class_name HatUI
extends SideCardUI
## The page for "Noor and the Nine Green Hats". Every hat has a column of its own: pressing it moves the
## hat to the next row. In co-op both players move the same hats, each in the light of their own place.

const Q := preload("res://scripts/quest/green_hats_quest.gd")

var light := "lamp"
var view := HatView.new()
var _host := Control.new()
var _bottom := BoxContainer.new()
var _hats: Array[Button] = []
## Rows this player has picked that the host hasn't confirmed: {hat: row}.
var _moves: Dictionary[int, int] = {}
var _own := 0.0
## A check that waits for this player's own moves to reach the host, or null.
var _check: Variant = null


static func show_page(scene: Node, in_light: String) -> void:
	if not QuestsUI.other_panel_open(scene.get_tree()):
		var page := HatUI.new()
		page.light = in_light
		scene.add_child(page)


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
		face.content_margin_bottom = 10 if part == _shell.panel else 5
		face.content_margin_top = 5
		part.add_theme_stylebox_override("panel", face)
	_shell.title.add_theme_font_size_override("font_size", 26)
	_shell.note.add_theme_font_size_override("font_size", 16)
	_close = _shell.close_key(SideCase.words("close"), queue_free)
	_close.reparent(_shell.header)
	_close.custom_minimum_size.y = 50
	_shell.body.add_child(_scroll)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var column := FieldPanel.stack(_scroll, 6)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(view)
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.gui_input.connect(_touch)
	_bottom.add_theme_constant_override("separation", 10)
	column.add_child(_bottom)
	_lines = FieldPanel.stack(_bottom, 2)
	_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_actions = FieldPanel.stack(_bottom, 6)
	_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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


## The saved row with the rows this player sees.
func _seen() -> Dictionary:
	var row: Dictionary = GameState.side_state[quest].duplicate()
	if row.stage == "given":
		row.value = _own
	for hat: int in _moves:
		if Q.row_of(row.value, hat) != _moves[hat]:
			row.value = Q.moved(row.value, hat, _moves[hat])
			row.found &= ~Q.SLIP  # What was wrong with the last try no longer holds.
	return row


func _here(row: Dictionary) -> bool:
	return Q.needs(row.stage) in ["", light]


func _can_move(row: Dictionary) -> bool:
	return _here(row) and (Q.has_rows(row.stage) or row.stage == "given")


func _refresh() -> void:
	var row: Dictionary = GameState.side_state[quest]
	if _shown != [row.stage, row.pick]:
		_moves.clear()
		_check = null
		_own = row.value
		if not _shown.is_empty():
			_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
		_shown = [row.stage, row.pick]
		_build(row)
	_show()


func _friends() -> bool:
	return GameState.players_present().size() > 1


func _build(row: Dictionary) -> void:
	var page := Q.card(row, light, _friends())
	_shell.title.text = SideCase.titled(page.title, {"cost": page.cost})
	_stops = []
	_hats = []
	for child: Node in _actions.get_children() + view.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	# One button stands beside the words. More of them go in a row below.
	_bottom.vertical = page.choices.size() > 1
	var keys: Control = FieldPanel.side_by_side(_actions) if _bottom.vertical else _actions
	if _can_move(row):
		for hat: int in Q.count():
			var grip := Button.new()
			var area := HatView.column(hat).grow(-3)
			grip.position = area.position
			grip.size = area.size
			grip.flat = true
			grip.mouse_filter = Control.MOUSE_FILTER_IGNORE  # The picture takes the finger.
			grip.accessibility_name = Q.line("hat", {"n": SP811.integer(hat + 1)})
			grip.pressed.connect(_next_row.bind(hat))
			view.add_child(grip)
			_hats.append(grip)
			_stops.append(grip)
	for arg: Variant in page.choices:
		_button(keys, page.choices[arg], _press.bind(page.action, arg))
		PaperTheme.tint(_stops.back() as Button, KEY_FACES[page.choices.keys().find(arg) % KEY_FACES.size()])
	# The one button keeps its room when it comes back after a page that had none.
	_actions.custom_minimum_size.x = 190.0 if page.choices.size() == 1 else 0.0
	_actions.visible = not page.choices.is_empty()
	_stops.append(_close)
	var ring := PaperTheme.ring()
	for stop: Control in _stops:
		# The passage behind the hats is dark.
		stop.add_theme_stylebox_override("focus", ScopeTheme.focus_box() if stop.get_parent() == view else ring)
		if stop.get_parent() == keys:
			stop.add_theme_font_size_override("font_size", 18)
			if _bottom.vertical:
				stop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			else:
				stop.custom_minimum_size.x = 190
	(_stops[0] if not _hats.is_empty() else _close).grab_focus()


func _show() -> void:
	var row := _seen()
	var wrong: Array[int] = []
	if row.found & Q.SLIP:
		wrong = Q.wrong_pair(row.value, row.stage)
	view.show_hats(row.value, Q.rows_in(row.stage), light, wrong, row.stage == "given" or (row.stage in ["both", "sorted"] and light == "lamp"), not _here(row), not _can_move(row))
	FieldPanel.set_lines(_lines, Q.card(row, light, _friends()).lines, "", 16)


func _say(words: String) -> void:
	_shell.note.text = words
	_shell.footer.visible = words != ""


# --- Moving ----------------------------------------------------------------------

func _touch(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not _hats.is_empty():
		var hat := HatView.hat_at(event.position)
		_hats[hat].grab_focus()
		_next_row(hat)


func _next_row(hat: int) -> void:
	if Time.get_ticks_msec() < _hold_until:
		return
	var row := _seen()
	var to: int = (Q.row_of(row.value, hat) + 1) % Q.rows_in(row.stage)
	_say("")
	_check = null  # The rows changed after the press: this player checks again.
	if row.stage == "given":
		_own = Q.moved(_own, hat, to)
	else:
		_moves[hat] = to
	_show()


func _input(event: InputEvent) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var on_hat: bool = focused in _hats
	if not _hats.is_empty() and not event is InputEventMouse and not event is InputEventJoypadMotion and not Controls.for_notes(event):
		# Left and right go along the hats, up and down between the hats and the buttons.
		if on_hat and event.is_action_pressed(&"ui_down", true):
			_stops[_hats.size()].grab_focus()
			get_viewport().set_input_as_handled()
			return
		if focused == _stops[_hats.size()] and event.is_action_pressed(&"ui_up", true):
			_hats[maxi(view.lit, 0)].grab_focus()
			get_viewport().set_input_as_handled()
			return
	super._input(event)


func _process(_delta: float) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var hat: int = _hats.find(focused)
	if hat >= 0 and view.lit != hat:
		view.lit = hat
		view.queue_redraw()
	if _busy:
		return
	if not _moves.is_empty():
		_tell(_moves.keys()[0])
	elif _check != null:
		var arg: Variant = _check
		_check = null
		_send(&"side_answer", arg)


func _tell(hat: int) -> void:
	var to: int = _moves[hat]
	_busy = true
	var stage: String = _shown[0]
	var reply: Variant = await FarmCommands.request(&"side_answer", [quest, Q.MOVE - (hat * Q.ROWS + to)])
	_busy = false
	if not is_inside_tree() or is_queued_for_deletion() or _shown[0] != stage:
		return
	if _moves.get(hat) == to:
		_moves.erase(hat)
	if not (reply is Dictionary and reply.ok):
		_moves.clear()
		_check = null
		_say(WellUI.said_by(reply))
	_refresh()


# --- The buttons -----------------------------------------------------------------

func _press(action: StringName, arg: Variant) -> void:
	if Time.get_ticks_msec() < _hold_until or is_queued_for_deletion():
		return
	if arg is float:
		arg = Q.check_arg(_seen().value)  # The rows as they are on the screen at the press.
		if not _moves.is_empty():
			_check = arg
			return
	_send(action, arg)


func _send(action: StringName, arg: Variant) -> void:
	if _busy:
		return
	_busy = true
	_say("")
	var reply: Variant = await FarmCommands.request(action, [quest, arg])
	_busy = false
	if not is_inside_tree() or is_queued_for_deletion():
		return
	# A wrong try has its words on the page already.
	var said := WellUI.said_by(reply)
	_say("" if said in Q.card(_seen(), light, _friends()).lines else said)
	_refresh()
