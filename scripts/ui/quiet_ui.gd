class_name QuietUI
extends CanvasLayer
## The Quiet House's one panel (slice 422): everyone and everything in the lounge, and the
## honest dial, where the meter is tested, corrected and given an alarm it can ring. What a
## station says and what can be done there comes from QuietCase.page(). The shelter's sign also
## has a dial and, later, the two plans (slice 423). On the night of the storm every station
## shows the night, low on the screen, with the lounge above it. Sizes and colours are
## [PLACEHOLDER].

const GROUP: StringName = &"quiet_screen"
const METER: String = "meter"
const SIGN: String = "sign"
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const BODY: int = 24
const SMALL: int = 22
const SOUND_DB: float = -8.0  # [PLACEHOLDER]
const SOUNDS: Dictionary[String, AudioStream] = {
	"page": preload("res://assets/sounds/door_wipe.wav"),
	"read": preload("res://assets/sounds/door_hold.wav"),
	"good": preload("res://assets/sounds/door_better.wav"),
	"bad": preload("res://assets/sounds/door_unclear.wav"),
	"ring": preload("res://assets/sounds/farm_phone.wav"),
}
## The stages the honest dial is on the meter's screen, and what each asks for ("" is the source).
const DIAL_STAGES: Dictionary[String, String] = { "watch": "", "tested": "dead", "fitted": "most", "solved": "alarm" }
## Each dial's nudges, where it starts and the most it goes to. They all start at 0 or too high.
const NUDGES: Dictionary[String, Array] = { "dead": [-50, -10, 10, 50], "most": [-1000, -100, 100, 1000], "alarm": [-1000, -100, 100, 1000],
	BedsCase.QUESTION: [-10, -1, 1, 10] }
const DIAL_MOST: Dictionary[String, int] = { "dead": 400, "most": 20000, "alarm": 9900, BedsCase.QUESTION: 99 }
const SHADE := Color(0.08, 0.05, 0.08, 0.68)
const NIGHT_SHADE := Color(0.05, 0.05, 0.12, 0.2)
const NIGHT_TOP: float = 0.4  # Where the panel's share of the screen begins that night.

var station: String = METER
var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
## Wrong answers this player has paid for, with what was said. Pressing one again is free.
var _wrong: Dictionary[String, Dictionary] = {}
var _dial: Dictionary[String, int] = { "dead": 0, "most": 10000, "alarm": 6000, BedsCase.QUESTION: roundi(QuietCase.num("PLACES")) }
## The plan pressed once. The second press sends it.
var _armed: String = ""
var _shade: ColorRect = ColorRect.new()
var _center: CenterContainer = CenterContainer.new()
var _title: Label
var _panel: PanelContainer = PanelContainer.new()
var _talk: Control
var _said: Label
var _bench: Control
var _places: Control
var _plans: Control
var _plan_texts: Dictionary[String, Label] = {}
var _plot: Plot
var _rows: Dictionary[String, Label] = {}
var _parts: Dictionary[String, Control] = {}
var _asks: Dictionary[String, Label] = {}
var _dial_labels: Dictionary[String, Label] = {}
var _truth: Label
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Button] = []
var _close: Button
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()


static func line(key: String) -> String:
	return QuietCase.line(key)


static func reach_problem() -> String:
	return QuietCase.inside_problem(GameState, GameState.local_player_id)


static func open_for(from: Node, where: String) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var panel := QuietUI.new()
	panel.station = where
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(panel)
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_to_group(QuestsUI.MODAL_GROUP)
	_shade.theme = ScopeTheme.theme()
	add_child(_shade)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(_center)
	_center.add_child(_panel)
	var column: VBoxContainer = _column(_panel, 10)
	_title = _text(column, "", 32, ScopeTheme.INK)
	_talk = _column(column, 10)
	_said = _text(_card(_talk), "", BODY)
	for job: String in QuietCase.JOBS:
		if job != "enter" and not QuietCase.SPOTS.has(job):  # The front door has no page.
			_button(_talk, job, line("ui_job/" + job)).pressed.connect(_step.bind(job))
	for job: String in BedsCase.JOBS:
		if not job.begins_with("plan_"):  # The plans have their own cards.
			_button(_talk, job, BedsCase.line("ui_job/" + job)).pressed.connect(_step.bind(job))
	if station == METER:
		_build_bench(column)
	elif station == SIGN:
		_build_places(column)
		_build_plans(column)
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
	GameState.quiet_changed.connect(_changed)
	_sound.volume_db = SOUND_DB
	add_child(_sound)
	_fit()
	_refresh()


## The honest dial: the plot on the left, the readings and the one question of now on the right.
func _build_bench(parent: Control) -> void:
	var page: HBoxContainer = _row(parent)
	_bench = page
	var left: VBoxContainer = _card(page)
	_plot = Plot.new()
	_plot.custom_minimum_size = Vector2(0, 330)
	_plot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_plot)
	_text(left, line("ui_plot_key"), SMALL, ScopeTheme.CARD_INK_MUTED)
	var right: VBoxContainer = _column(page, 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for spot: String in QuietCase.SPOTS:
		_rows[spot] = _text(right, "", SMALL, ScopeTheme.INK)
	_parts[""] = _column(right, 8)
	_text(_parts[""], line("ui_bench"), SMALL, ScopeTheme.INK)
	for spot: String in QuietCase.SPOTS:
		_button(_parts[""], spot, line("ui_job/" + spot)).pressed.connect(_step.bind(spot))
	for question: String in QuietCase.ASKED_AT:
		var part: VBoxContainer = _column(right, 8)
		_parts[question] = part
		_asks[question] = _text(part, "", SMALL, ScopeTheme.INK)
		_dial_labels[question] = _text(part, "", BODY, ScopeTheme.INK)
		if question == "alarm":
			_truth = _text(part, "", SMALL, ScopeTheme.INK)
		_dial_keys(part, question, line("ui_%s_send" % question))


## The nudges, the button that sends, and what a wrong answer costs.
func _dial_keys(part: Control, question: String, send: String) -> void:
	var steps: HBoxContainer = _row(part)
	steps.add_theme_constant_override(&"separation", 6)
	for by: int in NUDGES[question]:
		_button(steps, "%s_%d" % [question, by], QuietCase.say(by) if by < 0 else "+" + QuietCase.say(by)).pressed.connect(_nudge.bind(question, by))
	_button(part, question, send).pressed.connect(_send.bind(question))
	_text(part, line("ui_cost") % QuietCase.say(QuietCase.num("WRONG_H")), SMALL, ScopeTheme.INK)


## How many people the shelter's air can keep.
func _build_places(parent: Control) -> void:
	_places = _column(parent, 8)
	_text(_places, BedsCase.line("ui_places_ask"), SMALL, ScopeTheme.INK)
	_dial_labels[BedsCase.QUESTION] = _text(_places, "", BODY, ScopeTheme.INK)
	_dial_keys(_places, BedsCase.QUESTION, BedsCase.line("ui_places_send"))


## The two plans side by side, each with what it means, what it costs and its button.
func _build_plans(parent: Control) -> void:
	_plans = _row(parent)
	for plan: String in BedsCase.PLANS:
		var card: VBoxContainer = _card(_plans)
		_text(card, BedsCase.line("plan_title/" + plan), 28)
		_plan_texts[plan] = _text(card, "", SMALL)
		_plan_texts[plan].size_flags_vertical = Control.SIZE_EXPAND_FILL
		_plan_texts[plan].vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_button(card, "plan_" + plan, "").pressed.connect(_pick.bind(plan))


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
	if reach_problem() != "":
		close()


func _changed() -> void:
	_armed = ""
	if not _busy:
		_refresh()


## The deaf time every reading is corrected for now: the found one, or this player's own dial.
static func _dead_now(state: Dictionary, dialled: int) -> float:
	return float(state.dead) if int(state.dead) > 0 else float(dialled)


## One line for each distance: the dial, the corrected count, and how many times the last it is.
static func row_text(state: Dictionary, spot: String, dialled: int) -> String:
	var metres: String = QuietCase.say(QuietCase.SPOTS[spot])
	var shown: int = QuietCase.taken(state, spot)
	if shown < 0:
		return line("ui_row_none") % metres
	var dead: float = _dead_now(state, dialled)
	var truth: float = QuietCase.corrected(shown, dead)
	var said: String = line("ui_row") % [metres, QuietCase.say(shown)]
	if dead > 0.0:
		said = line("ui_row_corrected") % [metres, QuietCase.say(shown), QuietCase.say(truth) if is_finite(truth) else line("ui_beyond")]
	var spots: Array = QuietCase.SPOTS.keys()
	var last: int = spots.find(spot) - 1
	if last >= 0 and bool(state.get(spots[last], false)) and is_finite(truth):
		said += line("ui_row_ratio") % QuietCase.say(QuietCase.ratio(spots[last], spot, dead), 2)
	return said


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var state: Dictionary = GameState.quiet_state
	var stage: String = GameState.quiet_stage
	var page: Dictionary = QuietCase.page(GameState, station, GameClock.get_day_index())
	var on_bench: bool = station == METER and DIAL_STAGES.has(stage)
	_talk.visible = not on_bench
	_said.text = PlayerText.glue(str(page.said))
	var night: bool = BedsCase.is_night(state)
	var lived: String = BedsCase.lived(state)
	var title: String = BedsCase.line("ui_night") if night else line("ui_title/" + station)
	if station == "board" and lived != "" and not night:
		title = BedsCase.line("ui_board_" + lived)  # The same words as on the wall.
	_title.text = PlayerText.glue(title)
	_shade.color = NIGHT_SHADE if night else SHADE
	_center.anchor_top = NIGHT_TOP if night else 0.0
	if station == SIGN:
		_places.visible = GameState.beds_stage == "counted"
		_dial_labels[BedsCase.QUESTION].text = PlayerText.glue(BedsCase.line("ui_places").format({ "n": QuietCase.say(_dial[BedsCase.QUESTION]) }))
		_plans.visible = "plan_one" in page.jobs
		for plan: String in BedsCase.PLANS:
			_plan_texts[plan].text = PlayerText.glue(BedsCase.plan_text(GameState, plan))
			_buttons["plan_" + plan].text = BedsCase.line("ui_sure" if _armed == plan else "ui_plan/" + plan)
	if _bench != null:
		_bench.visible = on_bench
		if on_bench:
			_refresh_bench(state, DIAL_STAGES[stage])
	var focused: Control = get_viewport().gui_get_focus_owner()
	var index: int = PadPlace.button_index(_stops, focused)
	_stops.clear()
	for key: String in _buttons:
		var button: Button = _buttons[key]
		button.disabled = false
		if QuietCase.SPOTS.has(key):
			button.visible = not bool(state.get(key, false))
		elif key in QuietCase.JOBS or BedsCase.JOBS.has(key):
			button.visible = key in page.jobs
		if key == "ask":
			button.text = line("ui_ask_again" if int(state.get("asks", 0)) > 0 else "ui_job/ask")
		if button.is_visible_in_tree():
			_stops.append(button)
	_stops.append(_close)
	if focused not in _stops:
		_stops[clampi(index, 0, _stops.size() - 1)].grab_focus()


func _refresh_bench(state: Dictionary, question: String) -> void:
	for spot: String in _rows:
		_rows[spot].text = PlayerText.glue(row_text(state, spot, _dial["dead"] if question == "dead" else 0))
	for part: String in _parts:
		_parts[part].visible = part == question
	for dial: String in QuietCase.ASKED_AT:
		_dial_labels[dial].text = PlayerText.glue(line("ui_" + dial) % QuietCase.say(_dial[dial]))
	_asks["dead"].text = PlayerText.glue(line("ui_dead_ask"))
	_asks["most"].text = PlayerText.glue(line("ui_most_ask") % QuietCase.say(state.dead))
	_asks["alarm"].text = PlayerText.glue(line("ui_alarm_ask"))
	var truth: float = QuietCase.corrected(_dial["alarm"], float(state.dead))
	_truth.text = PlayerText.glue(line("ui_alarm_truth") % QuietCase.say(snappedf(truth, 100.0)) if is_finite(truth) else line("ui_alarm_unknown"))
	_plot.state = state
	_plot.dead = _dead_now(state, _dial["dead"] if question == "dead" else 0)
	_plot.queue_redraw()


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	var button: Button = _buttons.get(key)
	return button if button in _stops and not button.disabled else null


func _nudge(dial: String, by: int) -> void:
	_dial[dial] = clampi(_dial[dial] + by, 0, DIAL_MOST[dial])
	_refresh()


func _step(job: String) -> void:
	_ask(FarmCommands.request.bind(&"quiet_step", [job, int(GameState.quiet_state.get("step", 0))]))


## A plan is for good, so it takes two presses, and the first says so.
func _pick(plan: String) -> void:
	if _busy or _closing:
		return
	if _armed == plan:
		_armed = ""
		_step("plan_" + plan)
		return
	_armed = plan
	_message.text = PlayerText.glue(BedsCase.line("ui_armed"))
	_refresh()


## Sends this player's answer to `question`, unless they have already paid for that one.
func _send(question: String) -> void:
	if _busy or _closing:
		return
	var tried: String = "%s %d" % [question, _dial[question]]
	if _wrong.has(tried):
		_show_answer(_wrong[tried])
	else:
		_ask(FarmCommands.request.bind(&"quiet_answer", [question, _dial[question], int(GameState.quiet_state.get("step", 0))]), tried)


## The buttons wait while the host answers.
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


## Count against distance, both on a log scale, so "four times per halving" is a straight line.
class Plot extends Control:
	const LEFT: float = 92.0
	const BOTTOM: float = 56.0
	const TOP: float = 26.0
	const FROM_M: float = 5.0
	const TO_M: float = 0.8
	const LEAST: float = 500.0
	const MOST: float = 40000.0
	const FONT_PX: int = 18
	const LINE := Color("#2f6f8f")
	const DOT := Color("#b23a2e")
	const FAINT := Color(0.85, 0.78, 0.62)
	var state: Dictionary = {}
	var dead: float = 0.0

	func at(metres: float, rate: float) -> Vector2:
		return Vector2(remap(log(metres), log(FROM_M), log(TO_M), LEFT, size.x - 8.0), remap(log(clampf(rate, LEAST, MOST)), log(LEAST), log(MOST), size.y - BOTTOM, TOP))

	func _draw() -> void:
		var font: Font = get_theme_default_font()
		draw_string(font, Vector2(0, 16), QuietUI.line("ui_plot_y"), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX, QuietUI.INK)
		for rate: float in [1000.0, 2000.0, 5000.0, 10000.0, 20000.0]:
			draw_line(at(FROM_M, rate), at(TO_M, rate), FAINT, 1.0)
			draw_string(font, Vector2(0, at(FROM_M, rate).y + 6.0), QuietCase.say(rate), HORIZONTAL_ALIGNMENT_RIGHT, LEFT - 8.0, FONT_PX, QuietUI.INK)
		for metres: float in QuietCase.SPOTS.values():
			var foot: Vector2 = at(metres, LEAST)
			draw_line(foot, foot + Vector2(0, 5), QuietUI.INK, 1.0)
			draw_string(font, foot + Vector2(-40, 23), QuietCase.say(metres) + "\u00a0m", HORIZONTAL_ALIGNMENT_CENTER, 80, FONT_PX, QuietUI.INK)
		draw_string(font, Vector2(LEFT, size.y - 8.0), QuietUI.line("ui_plot_axis"), HORIZONTAL_ALIGNMENT_CENTER, size.x - LEFT, FONT_PX, QuietUI.INK)
		var first: int = QuietCase.taken(state, "m4")
		if first < 0:
			return
		# The guide starts at the farthest point as corrected now: four times for every halving.
		var start: float = QuietCase.corrected(first, dead)
		if is_finite(start):
			var far: float = QuietCase.SPOTS["m4"]
			draw_line(at(far, start), at(1.0, start * far * far), LINE, 2.0, true)
			var middle: Vector2 = at(2.0, start * 4.0)
			draw_string(font, middle + Vector2(-210, -14), QuietUI.line("ui_plot_guide"), HORIZONTAL_ALIGNMENT_RIGHT, 200, FONT_PX, LINE)
		for spot: String in QuietCase.SPOTS:
			var shown: int = QuietCase.taken(state, spot)
			if shown < 0:
				continue
			var metres: float = QuietCase.SPOTS[spot]
			var truth: float = QuietCase.corrected(shown, dead)
			draw_arc(at(metres, shown), 7.0, 0.0, TAU, 24, QuietUI.INK, 2.0, true)
			if dead > 0.0 and is_finite(truth):
				draw_line(at(metres, shown), at(metres, truth), Color(DOT, 0.4), 2.0)
				draw_circle(at(metres, truth), 6.0, DOT)
