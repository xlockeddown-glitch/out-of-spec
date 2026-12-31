class_name LongRecalUI
extends Control
## The Long Recal, over the calibration bench (RecoveryChain): what taking it on would tag, with
## what each tag stops; then every instrument from the top of the chain down with what to do
## about it, the standards' trip to OIRM, and the strict audit. It shows the shared state only,
## and every job is a command to the host. It reads papers, never an instrument's error.
## Sizes are [PLACEHOLDER].

signal closed
signal show_instrument(id: String)

const TEXT: Color = ScopeTheme.INK
const DIM: Color = ScopeTheme.INK_MUTED
const ON_CREAM: Color = ScopeTheme.CARD_INK_MUTED
## Leave a margin around the page at all text sizes [PLACEHOLDER].
const PANEL_MARGIN: float = 24.0
## How far a double click may slip, px, and how long repeated presses are still one burst [PLACEHOLDER].
const SLIP_PX: float = 8.0
const BURST_MS: int = 1000

const SIGN_WIDTH: float = 346.0
const SIGN_GAP: int = 36
var _sign := PanelContainer.new()
var _sign_keys: VBoxContainer
var _panel: PanelContainer
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _jobs: VBoxContainer
var _note: Label
var _ring: StyleBoxFlat = ScopeTheme.focus_box()
var _next: Label
var _fuel_seen: Array = []
var _close_button: Button
var _glyph: Label
## Offered only: the instruments the player leaves in use.
var _left: Array[String] = []
## CALL IT OFF was pressed once.
var _sure: bool = false
var _busy: bool = false
var _zone_sure: bool = false
var _zone_up: bool = false
## After an answer the next press on the same spot (mouse, key or pad) does nothing.
var _eaten_ms: int = -BURST_MS
var _answer_at: Vector2 = Vector2.ZERO
var _last_click: Vector2 = Vector2.ZERO
var _zone_expected: int = -1
## Each opening's number: a late answer is not shown in a later one.
var _visit: int = 0
## Each farm's number: a job of several commands goes on after CLOSE, but not on another farm.
var _farm: int = 0


static func line(key: String) -> String:
	return RecoveryChain.line(key)


func _ready() -> void:
	add_to_group(PhoneZoom.GROUP)
	name = "LongRecal"
	theme = ScopeTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	_panel = panel
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size = Vector2(980, 0)
	var pair: HBoxContainer = FieldPanel.side_by_side(center)
	pair.add_theme_constant_override(&"separation", SIGN_GAP)
	pair.add_child(panel)
	_sign.custom_minimum_size.x = SIGN_WIDTH
	_sign.theme_type_variation = ScopeTheme.SHELL
	pair.add_child(_sign)
	var side: VBoxContainer = FieldPanel.stack(_sign, 10)
	var notice := ScrollContainer.new()
	notice.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	notice.size_flags_vertical = Control.SIZE_EXPAND_FILL
	notice.follow_focus = true
	side.add_child(notice)
	var terms: VBoxContainer = FieldPanel.stack(FieldPanel.ring_room(notice), 12)
	terms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key: String in ["sign", "stops", "cost", "back"]:
		var words: String = ZoneSign.line(key)
		var label: Label = _text(terms, words % ZoneSign.MORNINGS if key == "back" else words, ScopeTheme.CARD_INK)
		label.focus_mode = Control.FOCUS_ALL
	_sign_keys = FieldPanel.stack(side, 8)
	get_viewport().size_changed.connect(_fit)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	panel.add_child(column)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	var title := Label.new()
	title.text = line("ui_title")
	title.theme_type_variation = ScopeTheme.TITLE
	title.add_theme_font_size_override(&"font_size", 28)
	header.add_child(title)
	column.add_child(header)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	glass.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(glass)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override(&"separation", 8)
	glass.add_child(inner)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size.y = 60
	inner.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 6)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	FieldPanel.ring_room(_scroll).add_child(_rows)
	_note = ScopeTheme.label("", ScopeTheme.AMBER, 18)
	_note.custom_minimum_size.y = 64
	inner.add_child(_note)
	_jobs = VBoxContainer.new()
	_jobs.add_theme_constant_override(&"separation", 6)
	column.add_child(_jobs)
	_close_button = ScopeTheme.button("%s  (%s)" % [line("ui_close"), Controls.key_label(&"ui_cancel")], 20)
	# A focus shadow would wash the type in teal.
	_ring.shadow_size = 0
	_close_button.add_theme_stylebox_override(&"focus", _ring)
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.set_meta(&"job", "close")
	_close_button.pressed.connect(close)
	_glyph = ScopeTheme.badge(&"ui_cancel")
	_close_button.add_child(_glyph)
	column.add_child(_close_button)
	for changed: Signal in [GameState.recal_changed, GameState.oirm_changed, GameState.drift_exposure_changed, GameState.farm_fuel_changed, GameState.burrow_end_changed]:
		changed.connect(_on_changed)
	GameClock.day_started.connect(_on_changed.unbind(1))
	GameState.calibration_recorded.connect(_on_changed.unbind(1))
	GameState.credits_changed.connect(_on_changed.unbind(1))
	GameState.fuel_changed.connect(_on_dip)
	GameState.farm_loaded.connect(_reset)
	hide()


func _reset() -> void:
	_visit += 1
	_farm += 1
	_left.clear()
	_busy = false
	_note.text = ""
	close()


func _process(_delta: float) -> void:
	if visible:
		ScopeTheme.refresh_badge(_glyph)


## A new deliberate selection is needed after an answer, even when the host replies inline.
func _input(event: InputEvent) -> void:
	if not visible or PlaytestNotes.is_typing():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_last_click = event.position
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if click and event.position.distance_to(_answer_at) <= SLIP_PX or event.is_action_pressed(&"ui_accept"):
		# Only what follows the answer, or the last press eaten, at once: no button may stay dead.
		if Time.get_ticks_msec() - _eaten_ms < BURST_MS:
			_eaten_ms = Time.get_ticks_msec()
			get_viewport().set_input_as_handled()
	elif [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"].any(func(way: StringName) -> bool: return event.is_action_pressed(way)):
		_let_press()


func _let_press() -> void:
	_eaten_ms = -BURST_MS


func _unhandled_input(event: InputEvent) -> void:
	if not visible or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	_visit += 1
	_left.clear()
	_sure = false
	_busy = false
	_note.text = ""
	_zone_sure = false
	_zone_up = ZoneSign.is_up(GameState)
	_zone_expected = -1
	_let_press()
	show()
	_refresh()
	_scroll.scroll_vertical = 0
	_close_button.grab_focus()  # Nothing is taken on or paid for by a second press.


func _fit() -> void:
	var room: Vector2 = get_viewport_rect().size - Vector2.ONE * PANEL_MARGIN
	if _sign.visible:
		room.x -= SIGN_WIDTH + SIGN_GAP
	_panel.custom_minimum_size = Vector2(minf(980.0, room.x), room.y)


func close() -> void:
	if visible:
		_visit += 1
		hide()
		closed.emit()


func _on_dip() -> void:
	if visible and RecoveryChain.is_running(GameState) and _fuel_seen != RecoveryChain.fuel_marks(GameState):
		_on_changed()


func _on_changed() -> void:
	if visible and not _busy:
		if _zone_up != ZoneSign.is_up(GameState):
			_zone_sure = false
			_zone_up = ZoneSign.is_up(GameState)
			if _zone_expected != int(_zone_up):
				_note.text = ZoneSign.line("friend")
			_zone_expected = -1
			_close_button.grab_focus()
		if not _zone_up and not ZoneSign.offered(GameState):
			_zone_sure = false
		_refresh()


## A live button by its job (tests press them), or null.
func button_for(job: String) -> Button:
	for box: VBoxContainer in [_rows, _jobs, _sign_keys]:
		for child: Node in box.find_children("*", "Button", true, false):
			if str(child.get_meta(&"job", "")) == job:
				return child
	return _close_button if job == "close" else null


func _refresh() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var scroll: int = _scroll.scroll_vertical
	var was: String = str(focused.get_meta(&"job", "")) if focused != null and is_ancestor_of(focused) else ""
	for box: VBoxContainer in [_rows, _jobs, _sign_keys]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_sign.visible = _zone_up or ZoneSign.offered(GameState)
	_fit()
	match GameState.recal_stage:
		"offered":
			_build_offer()
		"running", "clean", "asked":
			_build_running(GameState.recal_stage)
		_:
			_build_stamps()
	var allowed: bool = _zone_up or (_sign.visible and not RecoveryChain.is_running(GameState))
	var first: String = ZoneSign.line("take" if _zone_up else "hang")
	_button(_sign_keys, "zone", first if allowed else ZoneSign.line("recal"), allowed)
	var yes: String = ZoneSign.line("yes_take" if _zone_up else "yes_hang")
	_button(_sign_keys, "zone_yes", yes if _zone_sure else "Choose the sign first", _zone_sure and allowed)
	if was != "" and visible:
		var next: Control = button_for(was)
		if focused is Label:
			for label: Node in _rows.find_children("*", "Label", true, false):
				if label.get_meta(&"job", "") == was:
					next = label as Control
					break
		if next == null or (next is Button and next.disabled):
			next = _close_button
		next.grab_focus()
		_scroll.scroll_vertical = scroll


## A line in the list takes the focus, so a pad can walk down it and it scrolls along.
func _text(parent: Control, words: String, color: Color = TEXT, size: int = 17) -> Label:
	var label: Label = ScopeTheme.label(PlayerText.glue(words), color, size)
	if _rows != null and (parent == _rows or _rows.is_ancestor_of(parent)):
		label.set_meta(&"job", "line:" + words)
		label.focus_mode = Control.FOCUS_ALL
	parent.add_child(label)
	return label


func _button(parent: Control, job: String, caption: String, able: bool = true) -> Button:
	var button: Button = ScopeTheme.button(PlayerText.glue(caption), 18)
	button.add_theme_stylebox_override(&"focus", _ring)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.set_meta(&"job", job)
	button.disabled = not able
	if not able:
		FieldPanel.says_why(button)
	button.pressed.connect(_job.bind(job))
	parent.add_child(button)
	return button


func _build_offer() -> void:
	_text(_rows, line("ui_offer"), TEXT, 20)
	var pay: Dictionary = DataManager.get_record(&"quests", RecoveryChain.QUEST, "quests").rewards
	_text(_rows, line("ui_time_pay") % [SP811.integer(pay.lab_xp), SP811.integer(pay.quest_points)], ScopeTheme.TEAL)
	var ids: Array[String] = RecoveryChain.to_tag(GameState)
	_text(_rows, line("ui_offer_none" if ids.is_empty() else "ui_offer_tags"))
	for id: String in ids:
		var left: bool = id in _left
		_button(_rows, "tag:" + id, line("ui_row_leave" if left else "ui_row_tag") % [
			GameState.instrument_name(id, true), RecoveryChain.offer_text(GameState, id)])
		_text(_rows, line("ui_left_text") if left else TagOut.stops(GameState, id), DIM, 16)
	var warning: Label = ScopeTheme.label(ZoneSign.line("start") if ZoneSign.is_up(GameState) else "", ON_CREAM, 16)
	warning.custom_minimum_size.y = 24
	_jobs.add_child(warning)
	_button(_jobs, "start", line("ui_start"))


func _build_running(stage: String) -> void:
	var step: Dictionary = RecoveryChain.next_step(GameState)
	var rows: Dictionary = RecoveryChain.work(GameState)
	_fuel_seen = RecoveryChain.fuel_marks(GameState)
	var card: VBoxContainer = FieldPanel.card(_rows)
	_text(card, "DO THIS NEXT    %d of %d" % [step.step, step.of], ScopeTheme.TEAL)
	_next = _text(card, step.text, TEXT, 21)
	var up: Array[String] = RecoveryChain.to_send(GameState)
	match step.action:
		"tag":
			_button(card, "untag:" + step.instrument, "TAKE THE TAG OFF")
		"bench", "send_one":
			_button(card, "bench:" + step.instrument, "SHOW AT THE BENCH")
		"send":
			_send_button(card, up)
		"ask":
			_button(card, "ask", line("ui_ask") % SP811.integer(RecoveryChain.audit_day(GameState)))
	_text(_rows, RecoveryChain.phone_text(GameState), DIM, 16)
	var groups: Dictionary = {"You can do these now": [], "Waiting": [], "Done": []}
	for id: String in rows:
		var group: String = "You can do these now"
		if rows[id] in RecoveryChain.WAITS:
			group = "Waiting"
		elif rows[id] == "done":
			group = "Done"
		groups[group].append(id)
	for group: String in groups:
		if groups[group].is_empty():
			continue
		_text(_rows, group, ScopeTheme.TEAL, 19)
		for id: String in groups[group]:
			var words: String = RecoveryChain.row_text(GameState, id, rows[id])
			_text(_rows, "%s: %s." % [GameState.instrument_name(id, true), words], DIM if rows[id] == "done" else TEXT)
	var found: Array = GameState.recal_state["found"]
	if not found.is_empty():
		_text(_rows, line("ui_found"), ScopeTheme.AMBER)
		for finding: Dictionary in found:
			_text(_rows, "- " + str(finding["text"]))
	_text(_rows, line("ui_running" if stage == "running" else "ui_hint"), DIM, 16)
	if not up.is_empty() and step.action != "send":
		_send_button(_rows, up)
	if stage == "asked":
		_text(_rows, line("ui_booked") % SP811.integer(int(GameState.recal_state["audit"])))
	else:
		var why: String = RecoveryChain.ask_problem(GameState)
		if why != "":
			_button(_jobs, "ask", "ASK FOR AUDIT   " + why, false)
		elif step.action != "ask":
			# The host takes it, though the guide sees something to put right first.
			_button(_jobs, "ask", line("ui_ask") % SP811.integer(RecoveryChain.audit_day(GameState)))
	_button(_jobs, "stop", line("ui_stop_sure" if _sure else "ui_stop"))


func _send_button(parent: Control, up: Array[String]) -> void:
	if up.size() > 1 and int(GameState.recal_state["one_fee_day"]) < 0:
		_text(parent, line("ui_first_fee"), DIM, 16)
	_button(parent, "send", line("ui_send" if up.size() > 1 else "ui_send_one") % [
		SP811.integer(up.size()), SP811.integer(RecoveryChain.trip_fee(GameState, up.size()))])


func _build_stamps() -> void:
	for day: int in GameState.recal_state["stamps"]:
		_text(_rows, RecoveryChain.stamp_text(day), ScopeTheme.TEAL, 20)


func _job(job: String) -> void:
	if _busy:
		return
	if job.begins_with("bench:"):
		close()
		show_instrument.emit(job.trim_prefix("bench:"))
		return
	if job == "zone":
		if not _zone_up and not ZoneSign.offered(GameState):
			return
		_zone_sure = not _zone_sure
		_refresh()
		return
	if job == "zone_yes" and not _zone_sure:
		return
	if job.begins_with("tag:"):
		var id: String = job.trim_prefix("tag:")
		if id in _left:
			_left.erase(id)
		else:
			_left.append(id)
		_refresh()
		return
	if job == "stop" and not _sure:
		_sure = true
		_refresh()
		return
	_sure = false
	_zone_sure = false
	_busy = true
	_answer_at = _last_click
	var visit: int = _visit
	var on_farm: int = _farm
	var answer: Variant
	match job:
		_ when job.begins_with("untag:"):
			answer = await FarmCommands.request(&"set_tag_out", [job.trim_prefix("untag:"), false])
		"zone_yes":
			_zone_expected = int(not _zone_up)
			answer = await FarmCommands.request(&"burrow_zone_sign", [not _zone_up])
		"start":
			# Should they not all fit in a command's list, the tag comes off the rest after.
			var left: Array[String] = _left.duplicate()
			var packed: Array = RecoveryChain.pack(left)
			_zone_expected = 0 if _zone_up else -1  # It takes the sign down: no friend did.
			answer = await FarmCommands.request(&"recal_start", [packed])
			if on_farm == _farm and answer is Dictionary and answer.get("ok", false):
				for id: String in left:
					if on_farm != _farm:
						return
					if not id in RecoveryChain.unpack(packed):
						await FarmCommands.request(&"set_tag_out", [id, false])
		"send":
			answer = await FarmCommands.request(&"recal_send", [])
		"ask":
			answer = await FarmCommands.request(&"recal_ask", [])
		"stop":
			answer = await FarmCommands.request(&"recal_stop", [])
	if _visit != visit or not is_inside_tree():
		return
	_busy = false
	_zone_up = ZoneSign.is_up(GameState)
	_eaten_ms = Time.get_ticks_msec()
	if _zone_expected == int(_zone_up) or not answer is Dictionary or not answer.get("ok", false):
		_zone_expected = -1
	_close_button.grab_focus()
	_refresh()
	_note.text = PlayerText.glue(WellUI.said_by(answer))
	if (answer is Dictionary and answer.get("ok", false)) or (answer is String and answer == ""):
		_scroll.scroll_vertical = 0
	if get_viewport().gui_get_focus_owner() == null:
		_close_button.grab_focus()
