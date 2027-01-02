class_name PimMapUI
extends SideCardUI
## Keep the whole notebook beside the answer keys, including on a phone.

const Q := preload("res://scripts/quest/pim_map_quest.gd")
var mark := -1
var _host := Control.new()
var _grid := GridContainer.new()
var _map := Control.new()

static func show_page(scene: Node, stop: int = -1) -> void:
	if not QuestsUI.other_panel_open(scene.get_tree()):
		var page := PimMapUI.new()
		page.mark = stop
		scene.add_child(page)

func _ready() -> void:
	quest = Q.ID
	layer = 90
	set_process(false)
	_before = get_viewport().gui_get_focus_owner()
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	add_child(_host)
	_host.add_to_group(QuestsUI.MODAL_GROUP)
	_shell = _paper_shell(_host, Q.line("title"), 816, 34.0)
	_host.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	for part: PanelContainer in [_shell.panel, _shell.header.get_parent(), _shell.body.get_parent()]:
		var face := part.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		face.content_margin_bottom = 12 if part == _shell.panel else 6
		face.content_margin_top = 6
		part.add_theme_stylebox_override("panel", face)
	_shell.title.add_theme_font_size_override("font_size", 26)
	_shell.note.add_theme_font_size_override("font_size", 16)
	_close = _shell.close_key(SideCase.words("close"), queue_free)
	_close.reparent(_shell.header)
	_close.custom_minimum_size.y = 50
	_shell.body.add_child(_scroll)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var row := FieldPanel.side_by_side(_scroll)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_map)
	_map.custom_minimum_size = Vector2(435, 225)
	var left := FieldPanel.stack(row, 6)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 32)
	_grid.add_theme_constant_override("v_separation", 0)
	left.add_child(_grid)
	_lines = FieldPanel.stack(left, 3)
	_actions = FieldPanel.stack(row, 6)
	_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	get_viewport().size_changed.connect(_fit)
	GameState.side_changed.connect(_refresh)
	GameState.farm_loaded.connect(_loaded)
	_fit()
	_refresh()

func _fit() -> void:
	var room := get_viewport().get_visible_rect().size
	_host.scale = Vector2.ONE * minf(room.x / 844, room.y / 390)
	_host.size = room / _host.scale
	_scroll.custom_minimum_size.y = 150

func _refresh() -> void:
	var row: Dictionary = GameState.side_state[quest]
	var page := Q.card(row, mark)
	var same: bool = _shown == [row.stage, row.found & Q.ALL, row.pick]
	# News that leaves this page as it was must not wipe a message the player is reading.
	if not same or page.hint != _notice:
		_notice = page.hint
		_shell.note.text = page.hint
		_shell.footer.visible = page.hint != ""
	if same:
		return
	if not _shown.is_empty():
		_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
	_shown = [row.stage, row.found & Q.ALL, row.pick]
	_shell.title.text = SideCase.titled(Q.line("title"), page)
	_number = null
	_stops = [_close]
	for child: Node in _grid.get_children() + _actions.get_children() + _map.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	_map.visible = row.stage == "named" and mark >= 0
	if _map.visible:
		var drawing := PimChalk.Drawing.new(PimChalk.BOARD, row.pick)
		drawing.scale = Vector2.ONE * 0.75
		_map.add_child(drawing)
		page.table = []
	for i: int in page.table.size():
		var cell := ScopeTheme.label(page.table[i], PaperTheme.RUST_INK if i < 3 else PaperTheme.TEAL_INK, 16)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.autowrap_mode = TextServer.AUTOWRAP_OFF
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i % 3 == 0 else HORIZONTAL_ALIGNMENT_CENTER
		_grid.add_child(cell)
	_grid.visible = not page.table.is_empty()
	FieldPanel.set_lines(_lines, page.lines, "", 16)
	_actions.visible = page.has("unit") or not page.choices.is_empty()
	if page.has("unit"):
		var entry := FieldPanel.side_by_side(_actions)
		_number = LineEdit.new()
		_number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_number.custom_minimum_size.y = 50
		_number.add_theme_font_size_override("font_size", 19)
		_number.virtual_keyboard_enabled = false
		entry.add_child(_number)
		_stops.append(_number)
		var unit := ScopeTheme.label(page.unit, PaperTheme.TEAL_INK, 26)
		unit.autowrap_mode = TextServer.AUTOWRAP_OFF
		entry.add_child(unit)
		var pad := GridContainer.new()
		pad.columns = 5
		_actions.add_child(pad)
		for digit: String in "1234567890":
			_button(pad, digit, func() -> void: _number.text += digit)
		var keys := FieldPanel.side_by_side(_actions)
		_button(keys, ".", func() -> void: _number.text += ".")
		_button(keys, SideCase.words("clear"), _number.clear)
		_button(keys, SideCase.words("answer"), _answer)
		FieldPanel.set_primary(_stops.back() as Button)
	for arg: Variant in page.choices:
		_button(_actions, page.choices[arg], _send.bind(page.get("action", &"side_choose"), arg))
		PaperTheme.tint(_stops.back() as Button, KEY_FACES[page.choices.keys().find(arg) % KEY_FACES.size()])
	var ring := PaperTheme.ring()
	for stop: Control in _stops:
		stop.add_theme_stylebox_override("focus", ring)
		if stop is Button:
			for state: String in ["normal", "hover", "pressed"]:
				var face := stop.get_theme_stylebox(state).duplicate() as StyleBoxFlat
				face.content_margin_top = 6
				face.content_margin_bottom = 6
				stop.add_theme_stylebox_override(state, face)
	_close.grab_focus()
	_scroll.scroll_vertical = 0

func _answer() -> void:
	_shell.footer.show()
	super._answer()

func _send(action: StringName, arg: Variant) -> void:
	if _busy or Time.get_ticks_msec() < _hold_until or is_queued_for_deletion():
		return
	_busy = true
	var reply: Variant = await FarmCommands.request(action, [quest, arg])
	_busy = false
	if not is_inside_tree():
		return
	if not (reply is Dictionary and reply.ok):
		_shell.note.text = WellUI.said_by(reply)
		_shell.footer.show()
	_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
