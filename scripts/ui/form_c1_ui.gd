class_name FormC1UI
extends CanvasLayer
## Form C-1 on the corkboard: the form, the sealed capsule, the En result, and what became of
## Sora-7's credential. It shows the shared state only, and every job is a command to the host.
## Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"form_c1_screen"
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const YOURS := Color("#3f7cb0")
const SORAS := Color("#3d8f6a")
const OIRMS := Color("#8a3b12")
const HOLD: PackedScene = preload("res://ui/minigames/hold_the_reading.tscn")
const BODY: int = 24
const SMALL: int = 20

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _shade := ColorRect.new()
var _game: Control = null
var _panel := PanelContainer.new()
var _page := VBoxContainer.new()
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
var _stage: String = ""


static func line(key: String) -> String:
	return FormC1.line(key)


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or GameState.credential_stage == "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(FormC1UI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	_shade.color = Color(0.08, 0.05, 0.08, 0.68)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_to_group(QuestsUI.MODAL_GROUP)
	_shade.theme = ScopeTheme.theme()
	add_child(_shade)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(center)
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	_page.add_theme_constant_override(&"separation", 10)
	column.add_child(_page)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_message.custom_minimum_size = Vector2(640, 94)  # Three lines, so a long reply moves nothing.
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close.set_meta(&"station_key", "close")
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.credential_changed.connect(_changed)
	GameState.calibration_recorded.connect(_changed.unbind(1))
	_fit()
	_refresh()


func _fit() -> void:
	_panel.custom_minimum_size.x = minf(get_viewport().get_visible_rect().size.x, 1144.0) - 24.0


# --- Building -----------------------------------------------------------------

func _card(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 16))
	_page.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	_text(column, title, 28)
	return column


func _text(parent: Control, words: String, size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(words), color, size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	parent.add_child(row)
	return row


func _button(parent: Control, key: String, caption: String) -> Button:
	var button: Button = PlanBoardUI._button(PlayerText.glue(caption))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = 48
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta(&"station_key", key)
	button.pressed.connect(_job.bind(key))
	parent.add_child(button)
	_stops.append(button)
	return button


## Draws the page afresh from the state. Focus stays on the same job. A new page, or
## one without that job, starts on Close, the button that changes nothing.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var stage: String = GameState.credential_stage
	if stage == "":
		close()
		return
	var index: int = -1 if stage != _stage else PadPlace.button_index(_stops, get_viewport().gui_get_focus_owner())
	var was: String = str(_stops[index].get_meta(&"station_key", "")) if index >= 0 else ""
	_stops.clear()
	for child: Node in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	match stage:
		FormC1.POSTED, FormC1.LOCKED:
			_build_form(stage)
		FormC1.EXAM:
			_build_exam()
		FormC1.SPONSORED:
			_build_sponsored()
		FormC1.SUSPENDED:
			_build_suspended()
	_stops.append(_close)
	if stage != _stage:
		_stage = stage
		_message.text = ""
	var next: Button = button_for(was)
	(next if next != null else _close).grab_focus()


## POSTED and LOCKED: the form itself. What each answer means stands above the buttons.
func _build_form(stage: String) -> void:
	var state: Dictionary = GameState.credential_state
	var card: VBoxContainer = _card(line("ui_form"))
	_text(card, line("ui_form_body"))
	if stage == FormC1.POSTED:
		_text(card, line("ui_form_note"), SMALL, ScopeTheme.CARD_INK_MUTED)
	else:
		_text(card, line("ui_locked") % SP811.integer(state.looks), BODY)
	_text(card, line("ui_sponsor_means") % SP811.number(FormC1.num("LOOK_EVERY"), 0))
	_text(card, line("ui_lock_means") % SP811.number(FormC1.num("LOOK_XP"), 0))
	_text(card, line("ui_no_revoke"))
	var signed: Array = state.signed
	_text(card, line("ui_signatory") % (line("ui_blank") if signed.is_empty() else _names(signed)), BODY)
	var left: Array[String] = FormC1.unsigned(GameState)
	if not signed.is_empty() and not left.is_empty():
		_text(card, line("ui_waiting") % _names(left))
	var answers: HBoxContainer = _row(card)
	if GameState.local_player_id not in signed:
		_button(answers, "sponsor", line("ui_sign"))
	if stage == FormC1.POSTED or not signed.is_empty():
		_button(answers, "lock", line("ui_lock"))


static func _names(ids: Array) -> String:
	return ", ".join(ids.map(func(id: String) -> String: return CoopUI.player_name(id)))


static func _torque(value: float) -> String:
	return SP811.number(value, 2)


## EXAM: the last result if it failed, then the capsule, the reading and the player's U.
func _build_exam() -> void:
	var state: Dictionary = GameState.credential_state
	var card: VBoxContainer = _card(line("ui_exam"))
	var reading: Dictionary = state.reading
	if reading.is_empty():
		if not state.result.is_empty():
			_result(card, state.result)
		else:
			_text(card, line("ui_exam_body"))
			_text(card, line("ui_en"))
		if FormC1.has_capsule(GameState):
			_button(card, "measure", line("ui_measure") % Shuttle.span_text(FormC1.num("HOURS")))
		else:
			_text(card, line("ui_coming") % SP811.integer(state.arrive_day), BODY)
		return
	_text(card, line("ui_read") % [CoopUI.player_name(reading.by), _torque(reading.x)], BODY)
	_text(card, line("ui_budget") % [_torque(FormC1.u_standard(GameState)), _torque(reading.u_hand), _torque(FormC1.u_display())])
	_text(card, line("ui_en"))
	_text(card, line("ui_choose") % SP811.number(FormC1.num("U_LIMIT"), 1))
	for choice: String in FormC1.CHOICES:
		_button(card, "submit:" + choice, line("ui_u_" + choice) % _torque(FormC1.stated_u(GameState, choice)))


## En, the two bars with their whiskers, and what OIRM says of each.
func _result(card: Control, result: Dictionary) -> void:
	var en: float = FormC1.en_of(result)
	var good: bool = EnScore.passes(en)
	_text(card, line("ui_result") % EnScore.text(en), BODY)
	_text(card, line("ui_result_good" if good else "ui_result_bad"))
	var rows: Array[Dictionary] = [
		{ "who": line("ui_you") if result.by == GameState.local_player_id else CoopUI.player_name(result.by), "x": result.you, "u": result.u_you, "color": YOURS },
		{ "who": line("ui_sora"), "x": result.sora, "u": result.u_sora, "color": SORAS },
	]
	var low: float = result.ref - result.u_ref
	var high: float = result.ref + result.u_ref
	for row: Dictionary in rows:
		low = minf(low, row.x - row.u)
		high = maxf(high, row.x + row.u)
	var pad: float = (high - low) * 0.12
	var chart := VBoxContainer.new()
	chart.add_theme_constant_override(&"separation", 0)  # OIRM's line runs through both bars unbroken.
	card.add_child(chart)
	for row: Dictionary in rows:
		var bar := HBoxContainer.new()
		bar.add_theme_constant_override(&"separation", 14)
		chart.add_child(bar)
		var who: Label = _text(bar, row.who)
		who.size_flags_horizontal = Control.SIZE_FILL
		who.custom_minimum_size.x = 150
		who.autowrap_mode = TextServer.AUTOWRAP_OFF
		who.name = "Who"
		var track := Control.new()
		track.name = "Track"
		track.custom_minimum_size = Vector2(200, 46)
		track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track.draw.connect(_draw_bar.bind(track, row, result.ref, low - pad, high + pad))
		bar.add_child(track)
		var value: Label = _text(bar, line("ui_value") % [_torque(row.x), _torque(row.u)])
		value.size_flags_horizontal = Control.SIZE_FILL
		value.custom_minimum_size.x = 230
	_text(chart, line("ui_ref") % _torque(result.ref), SMALL, OIRMS).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text(card, line(FormC1.note_of(result)))
	if good and result.u_choice == "wide":
		_text(card, line("note_wide"))


## One result: a bar up to its value, a whisker of U each way, and OIRM's value as a line across.
static func _draw_bar(track: Control, row: Dictionary, ref: float, low: float, high: float) -> void:
	var at := func(value: float) -> float: return (value - low) / maxf(high - low, 0.001) * track.size.x
	var middle: float = track.size.y / 2.0
	track.draw_rect(Rect2(0.0, middle - 11.0, at.call(row.x), 22.0), row.color)
	var left: float = at.call(row.x - row.u)
	var right: float = at.call(row.x + row.u)
	track.draw_line(Vector2(left, middle), Vector2(right, middle), INK, 3.0)
	for end: float in [left, right]:
		track.draw_line(Vector2(end, middle - 9.0), Vector2(end, middle + 9.0), INK, 3.0)
	track.draw_line(Vector2(at.call(ref), 0.0), Vector2(at.call(ref), track.size.y), OIRMS, 3.0)


func _build_sponsored() -> void:
	var state: Dictionary = GameState.credential_state
	var card: VBoxContainer = _card(line("ui_sponsored"))
	var about: String = line("ui_sponsored_body") % SP811.integer(state.round_day)
	if state.last_round >= 0.0:
		about += " " + line("ui_round") % EnScore.text(state.last_round)
	_text(card, about)
	var concern: Dictionary = state.concern
	if concern.is_empty():
		_text(card, line("ui_concern_none") % SP811.integer(state.bench / int(FormC1.num("LOOK_EVERY"))))
		_result(card, state.result)
		return
	_text(card, line("ui_concern") % [GameState.instrument_name(concern.unit, true), line("ui_tell_" + concern.tell)], BODY)
	_text(card, line("ui_concern_how"))
	_button(card, "keep", line("ui_keep"))


func _build_suspended() -> void:
	var card: VBoxContainer = _card(line("ui_suspended"))
	_text(card, line("ui_why_" + GameState.credential_state.why), BODY)
	_text(card, line("ui_way_back"))
	var problem: String = FormC1.back_problem(GameState)
	if problem == "":
		_button(card, "retake", line("ui_retake"))
	else:
		_text(card, problem)


# --- Doing --------------------------------------------------------------------

## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			return button
	return null


## Locks the jobs while the host answers.
func _job(key: String) -> void:
	if _busy or _closing or button_for(key) == null:
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var job: String = key.get_slice(":", 0)
	var answer: Variant
	match job:
		"sponsor":
			answer = await FarmCommands.request(&"credential_sponsor", [])
		"lock":
			answer = await FarmCommands.request(&"credential_lock", [])
		"measure":
			var score: int = await _play_hold()
			if _closing or not is_inside_tree():
				return
			answer = await FarmCommands.request(&"credential_measure", [score])
		"submit":
			answer = await FarmCommands.request(&"credential_submit", [key.trim_prefix("submit:")])
		"retake":
			answer = await FarmCommands.request(&"credential_retake", [])
		"keep":
			answer = await FarmCommands.request(&"credential_keep", [])
	if _closing or not is_inside_tree():
		return
	_busy = false
	_refresh()
	_message.text = PlayerText.glue(WellUI.said_by(answer))


## Hold the Reading, as at the bench: a practice go the first time, none at all if games are off.
func _play_hold() -> int:
	if MinigameSettings.mode() == MinigameSettings.Mode.OFF:
		return MinigameScore.SKIPPED
	var share: float = MinigameScore.sweet_share(GameState, GameState.local_player_id, MinigameScore.HOLD_SKILL)
	var subject: String = line("ui_subject") % SP811.number(FormC1.num("NOMINAL"), 0)
	var motion_seed: int = hash([subject, Time.get_ticks_usec()])
	_game = HOLD.instantiate()
	_shade.add_child(_game)
	_panel.hide()
	if not MinigameSettings.practiced(MinigameScore.HOLD_THE_READING):
		_game.practice = true
		_game.play(share, MinigameSettings.mode(), motion_seed, subject)
		await _game.finished
		MinigameSettings.mark_practiced(MinigameScore.HOLD_THE_READING)
		_game.practice = false
		motion_seed = hash([motion_seed, 1])
	_game.play(share, MinigameSettings.mode(), motion_seed, subject)
	var score: int = await _game.finished
	_game.queue_free()
	_game = null
	_panel.show()
	return score


func _changed() -> void:
	if not _busy:
		_refresh()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


# --- Keys and pad -------------------------------------------------------------

var _stick_push := Controls.Stick.new()


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	if is_instance_valid(_game) and _game.is_playing():
		_stick_push.repeat(event)  # Still watched: a stick let go now must count as let go.
		return  # Its keys now. What it leaves, _unhandled_input takes.
	get_viewport().set_input_as_handled()
	if _stick_push.repeat(event):
		return
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var direction: int = 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
