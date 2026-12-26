class_name BridgeUI
extends CanvasLayer
## The Long Table (slice 421): the three measurements, the two sticks, the two temperatures,
## the cause, the cut, and then whose meter the bridge keeps. Every value here comes from the
## shared state or is this player's own unsent cut. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"bridge_screen"
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
const SOUND_DB: float = -8.0  # [PLACEHOLDER]
const SOUNDS: Dictionary[String, AudioStream] = GroundfallUI.SOUNDS
const NUDGES: Array[int] = [-10, -1, 1, 10]
## The page each stage shows. "talk" has one card and its buttons; "choice" adds the two endings.
const PAGES: Dictionary[String, String] = { "called": "talk", "misfit": "table", "measured": "table", "caused": "table",
	"bridged": "talk", "heard": "choice", "chosen": "choice", "relieved": "talk" }

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
## Wrong answers this player has heard, with what was said. Pressing one again is free.
var _wrong: Dictionary[String, Dictionary] = {}
var _span: int = 0
## The ending pressed once: a second press sends it.
var _armed: String = ""
## The step the message is about. Once a friend moves the state past it, the message is old.
var _said_step: int = -1
var _panel: PanelContainer = PanelContainer.new()
var _title: Label
var _said: Label
var _said_card: Control
var _table: Control
var _choice: Control
var _facts: Dictionary[String, Label] = {}
var _pins: Pins
var _parts: Dictionary[String, Control] = {}
var _span_label: Label
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Button] = []
var _close: Button
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()


static func line(key: String) -> String:
	return BridgeCase.line(key)


static func reach_problem(slack: float = 0.0) -> String:
	return BridgeCase.reach_problem(GameState, GameState.local_player_id, slack)


## What E does here now.
static func verb() -> String:
	match GameState.bridge_stage:
		"called":
			return line("verb_called")
		"misfit", "measured", "caused":
			return line("verb_table")
		"heard":
			return line("verb_choose")
		"chosen":
			return line("verb_choose" if BridgeCase.can_change(GameState, GameClock.get_day_index()) else "verb_sign")
	return line("verb_talk")


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(BridgeUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = _column(_panel, 10)
	_title = _text(column, "", 32, ScopeTheme.INK)
	_said = _text(_card(column), "", BODY)
	_said_card = _said.get_parent().get_parent()
	_build_table(column)
	_build_choice(column)
	_jobs(_row(column), ["look", "hear_b", "hear_s", "sign"])
	var footer: HBoxContainer = _row(column)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.custom_minimum_size = Vector2(700, 96)  # Room for three lines before the first layout.
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.sticks_changed.connect(_changed)
	GameState.groundfall_changed.connect(_refresh)
	GameClock.day_started.connect(_day_turned)
	GameClock.guest_time_shown.connect(_day_turned)
	_sound.volume_db = SOUND_DB
	add_child(_sound)
	_span = roundi(BridgeCase.read_mm())
	_fit()
	_refresh()
	_open_line()


func _jobs(into: Control, jobs: Array[String]) -> void:
	for job: String in jobs:
		_button(into, job, line("ui_job_" + job)).pressed.connect(_step.bind(job))


## What is known, beside what to do about it.
func _build_table(parent: Control) -> void:
	var page: HBoxContainer = _row(parent)
	_table = page
	var left: VBoxContainer = _card(page)
	_text(left, line("ui_facts"), BODY)
	_text(left, line("ui_gap"), SMALL, ScopeTheme.CARD_INK_MUTED)
	_facts["gap"] = _text(left)
	_facts["sticks"] = _text(left)
	_facts["temps"] = _text(left)
	_facts["rule"] = _text(left, line("ui_rule") % [BridgeCase.say(BridgeCase.num("WARM_C")), BridgeCase.say(BridgeCase.num("PPM_PER_C")), BridgeCase.say(BridgeCase.steel_mm())], SMALL, ScopeTheme.CARD_INK_MUTED)
	_pins = Pins.new()
	_pins.custom_minimum_size = Vector2(0, 104)
	_pins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_pins)
	var right: VBoxContainer = _column(page, 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var look: VBoxContainer = _column(right, 8)
	_parts["misfit"] = look
	_text(look, line("ui_do"), SMALL, ScopeTheme.INK)
	_jobs(look, BridgeCase.TABLE_JOBS)
	var why: VBoxContainer = _column(right, 8)
	_parts["measured"] = why
	_text(why, line("ui_why") % BridgeCase.say(BridgeCase.miss_mm()), SMALL, ScopeTheme.INK)
	for cause: String in BridgeCase.CAUSES:
		_button(why, cause, line("ui_cause_" + cause)).pressed.connect(_send.bind("cause", cause))
	var cut: VBoxContainer = _column(right, 8)
	_parts["caused"] = cut
	_text(cut, line("ui_span_ask") % BridgeCase.meters(BridgeCase.read_mm()), SMALL, ScopeTheme.INK)
	_span_label = _text(cut, "", BODY, ScopeTheme.INK)
	var steps: HBoxContainer = _row(cut)
	steps.add_theme_constant_override(&"separation", 6)
	for by: int in NUDGES:
		_button(steps, "span_%d" % by, BridgeCase.say(by) if by < 0 else "+" + BridgeCase.say(by)).pressed.connect(_nudge.bind(by))
	_button(cut, "cut", line("ui_cut")).pressed.connect(_send.bind("span", ""))
	_text(cut, line("ui_cost") % BridgeCase.say(BridgeCase.num("WRONG_H")), SMALL, ScopeTheme.INK)


## Both endings as cards, what each keeps and what it costs, with one button each.
func _build_choice(parent: Control) -> void:
	var page: HBoxContainer = _row(parent)
	_choice = page
	for choice: String in BridgeCase.CHOICES:
		var side: VBoxContainer = _column(page, 8)
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card: VBoxContainer = _card(side)
		card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
		_text(card, line("endings/%s/name" % choice), BODY)
		_text(card, line("endings/%s/what" % choice).replace("%s", BridgeCase.say(BridgeCase.num("WARM_C"))))
		_text(card, line("endings/%s/cost" % choice), SMALL, ScopeTheme.CARD_INK_MUTED)
		_button(side, choice, "").pressed.connect(_choose.bind(choice))


func _fit() -> void:
	_panel.custom_minimum_size.x = minf(get_viewport().get_visible_rect().size.x, 1144.0) - 24.0


func _column(parent: Control, gap: int) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", gap)
	parent.add_child(column)
	return column


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	parent.add_child(row)
	return row


func _card(parent: Control) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 14))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	return _column(panel, 6)


func _text(parent: Control, said: String = "", size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, height: float = 50.0) -> Button:
	var button: Button = PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = height
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	parent.add_child(button)
	_buttons[key] = button
	return button


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _process(_delta: float) -> void:
	if reach_problem(REACH_SLACK) != "":
		close()


## The game day turned: a choice made on it can now be signed, and no longer changed.
func _day_turned(_day: Variant = null) -> void:
	_armed = ""
	if not _busy:
		_refresh()


func _changed() -> void:
	_armed = ""
	if _busy:
		return
	_refresh()
	if not _closing and BridgeCase.step_of(GameState) > _said_step:
		_open_line()


func _open_line() -> void:
	_message.text = PlayerText.glue(_opening())
	_said_step = BridgeCase.step_of(GameState)


## The first line on the screen: what to do next. Talk pages say it all above.
static func _opening() -> String:
	var stage: String = GameState.bridge_stage
	return line("ui_" + stage) if PAGES.get(stage, "") == "table" else ""


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var stage: String = GameState.bridge_stage
	if stage == "":
		close()
		return
	var state: Dictionary = BridgeCase.state_of(GameState)
	var day: int = GameClock.get_day_index()
	var focused: Control = get_viewport().gui_get_focus_owner()
	var index: int = PadPlace.button_index(_stops, focused)
	var page: String = PAGES[stage]
	var change: bool = BridgeCase.can_change(GameState, day)
	_title.text = line("ui_title_after" if stage == "relieved" else ("ui_title_bridge" if BridgeCase.is_built(GameState) else "ui_title"))
	_said_card.visible = page != "table"
	_table.visible = page == "table"
	_choice.visible = stage == "heard" or change
	if page != "table":
		_said.text = PlayerText.glue(BridgeCase.talk(GameState, day, CoopUI.player_name(str(state.get("by", "")), GameState)))
	else:
		_show_facts(state)
		for part: String in _parts:
			_parts[part].visible = part == stage
	_span_label.text = PlayerText.glue(line("ui_span") % BridgeCase.meters(_span))
	_stops.clear()
	for key: String in _buttons:
		var button: Button = _buttons[key]
		button.disabled = _busy
		match key:
			"look":
				button.visible = stage == "called"
			"hear_b", "hear_s":
				button.visible = stage == "bridged" and not state[key.replace("hear", "heard")]
			"sign":
				button.visible = stage == "chosen" and not change
			"gap":
				button.text = PlayerText.glue(line("ui_job_gap") % [BridgeCase.say(state.get("gaps", 0)), BridgeCase.say(BridgeCase.GAPS)])
				button.disabled = _busy or state.get("gaps", 0) >= BridgeCase.GAPS
			"match":
				button.disabled = _busy or state.get("matched", false)
			"temps":
				button.disabled = _busy or state.get("temps", false)
			"bar", "cards":
				var picked: bool = key == GameState.bridge_choice
				var ending: String = line("endings/%s/name" % key)
				button.disabled = _busy or picked
				button.text = line("ui_picked") % ending if picked else (line("ui_sure") if _armed == key else ending)
		if button.is_visible_in_tree() and not button.disabled:
			_stops.append(button)
	_stops.append(_close)
	if focused not in _stops:
		_stops[clampi(index, 0, _stops.size() - 1)].grab_focus()


## What anybody has measured so far, and how the beam lies on its pins.
func _show_facts(state: Dictionary) -> void:
	var gaps: int = state.gaps
	var shown: PackedStringArray = []
	for i: int in gaps:
		shown.append(BridgeCase.meters(BridgeCase.repeats()[i]))
	_facts["gap"].text = PlayerText.glue(", ".join(shown) if gaps > 0 else line("ui_gap_none") % BridgeCase.meters(BridgeCase.read_mm()))
	var apart: String = line("ui_sticks_known") % BridgeCase.say(BridgeCase.num("STICKS_APART_MM"), 1) if state.matched else line("ui_unknown")
	_facts["sticks"].text = PlayerText.glue(line("ui_sticks") % apart)
	var temps: Array[String] = []
	for key: String in ["WARM_C", "COLD_C"]:
		temps.append(line("ui_temp") % [BridgeCase.say(BridgeCase.num(key)), BridgeCase.say(BridgeCase.num("U_TEMP_C"))] if state.temps else line("ui_unknown"))
	_facts["temps"].text = PlayerText.glue(line("ui_temps") % temps)
	_facts["rule"].visible = state.temps
	_pins.off_mm = state.cut - BridgeCase.true_mm()
	_pins.queue_redraw()


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	var button: Button = _buttons.get(key)
	return button if button in _stops and not button.disabled else null


func _nudge(by: int) -> void:
	_span = clampi(_span + by, BridgeCase.LEAST_MM, BridgeCase.MOST_MM)
	_refresh()


func _step(job: String) -> void:
	_ask(FarmCommands.request.bind(&"bridge_step", [job, BridgeCase.step_of(GameState)]))


## The first press asks, the second sends.
func _choose(choice: String) -> void:
	if _busy or _closing:
		return
	if _armed != choice:
		_armed = choice
		_refresh()
		return
	_armed = ""
	_ask(FarmCommands.request.bind(&"bridge_choose", [choice, BridgeCase.step_of(GameState)]))


## Sends this player's answer, unless they have already heard what is wrong with that one.
func _send(question: String, pick: String) -> void:
	if _busy or _closing:
		return
	var mm: int = _span if question == "span" else 0
	var tried: String = "%s %s %d" % [question, pick, mm]
	if _wrong.has(tried):
		_show_answer(_wrong[tried])
	else:
		_ask(FarmCommands.request.bind(&"bridge_answer", [question, pick, mm, BridgeCase.step_of(GameState)]), tried)


## The jobs wait while the host answers.
func _ask(request: Callable, tried: String = "") -> void:
	if _busy or _closing:
		return
	_busy = true
	for button: Button in _buttons.values():
		button.disabled = true
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	if tried != "" and answer is Dictionary and answer.get("sound", "") == "bad":
		_wrong[tried] = answer
	_show_answer(answer)
	_refresh()


func _show_answer(answer: Variant) -> void:
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	# A guest can hear back before the new state arrives, so the answer names its step.
	_said_step = maxi(BridgeCase.step_of(GameState), int(answer.get("step", -1)) if answer is Dictionary else -1)
	if answer is Dictionary and SOUNDS.has(answer.get("sound", "")):
		_sound.stream = SOUNDS[answer.sound]
		_sound.play()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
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


## The near end from the side, to scale: the pin hole and where the beam's end lies.
class Pins extends Control:
	const FONT_PX: int = 18
	const SPAN_MM: float = 240.0
	const HOLE_X: float = 0.5
	const BEAM := Color("#2b2d33")
	const PIN := Color("#c98a1b")
	const OFF := Color("#b23a2e")
	var off_mm: float = 0.0

	func _draw() -> void:
		var font: Font = get_theme_default_font()
		var hole: float = size.x * HOLE_X
		var end: float = clampf(hole + off_mm * size.x / SPAN_MM, 8.0, size.x - 8.0)
		var top: float = 34.0
		draw_rect(Rect2(0, top, end, 26), BEAM)
		draw_line(Vector2(hole, top - 8), Vector2(hole, top + 42), PIN, 5.0)
		draw_line(Vector2(minf(hole, end), top + 34), Vector2(maxf(hole, end), top + 34), OFF, 3.0)
		var said: String = BridgeUI.line("ui_pins_long" if off_mm > 0.0 else "ui_pins_short") % SP811.number(absf(off_mm), 0)
		draw_string(font, Vector2(0, top - 14), said, HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_PX, OFF)
		var beam_right: bool = off_mm > 0.0
		# Each name by its own end, moved in just enough to be read whole.
		var left: String = BridgeUI.line("ui_pins_hole" if beam_right else "ui_pins_beam")
		var right: String = BridgeUI.line("ui_pins_beam" if beam_right else "ui_pins_hole")
		var from: float = maxf(hole, end) + 28.0 if absf(end - hole) < 12.0 else maxf(hole, end) - 6.0
		draw_string(font, Vector2(left_x(minf(hole, end) + 20.0, _wide(font, left)), top + 62), left, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX, BridgeUI.INK)
		draw_string(font, Vector2(right_x(from, _wide(font, right), size.x), top + 62), right, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX, BridgeUI.INK)

	static func _wide(font: Font, said: String) -> float:
		return font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x

	## Where a name `wide` starts so that it ends at `to`, but never off the left edge.
	static func left_x(to: float, wide: float) -> float:
		return maxf(to - wide, 0.0)

	## Where a name `wide` starts so that it begins at `from`, but never runs off the right edge.
	static func right_x(from: float, wide: float, room: float) -> float:
		return maxf(minf(from, room - wide), 0.0)
