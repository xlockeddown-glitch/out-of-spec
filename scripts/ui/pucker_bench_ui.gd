class_name PuckerBenchUI
extends CanvasLayer
## Odile's page (slice 483): the readings so far on the left; the question, its choices and the
## last hint on the right. Everything shown comes from PuckerCase.view, so the later lake quests
## only add their own pages there. Sizes and colors are [PLACEHOLDER].

const GROUP: StringName = &"pucker_bench_screen"
const PAPER := Color("#fff1d3")
const MINT := Color("#d6efdc")
const BLUSH := Color("#f6dcd3")
const INK := ScopeTheme.CARD_INK
const GREEN := Color("#126056")
const RUST := Color("#943e2b")
const NAVY := Color("#2f3d6b")
## The screen stays open this far past Odile's own reach, so a step aside doesn't shut it.
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
const SCROLL_PX: int = 120
const JARS_H: float = 118.0
const JAR_FONT: int = 18
const STICK_PUSH: float = 0.6
const STICK_REST: float = 0.3
## Holding "One drop more": the wait before it runs, then how fast.
const HOLD_WAIT_S: float = 0.4
const HOLD_PER_S: float = 10.0
const GLASS_H: float = 210.0
## [pH, color] of the jar, from sour to past neutral.
const PH_COLORS: Array = [[3.5, Color("#c2402f")], [4.5, Color("#e0802c")], [5.5, Color("#e2bf3c")], [7.0, Color("#55a05f")], [9.6, Color("#4a63ae")]]

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _pushed: Dictionary[int, int] = {}  # stick axis -> the way it is held: -1, 0 or 1
var _panel := PanelContainer.new()
var _title: Label
var _message := PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
var _side: ScrollContainer
var _shown: String = ""
## The page the choices below belong to, and what is picked for each of its questions.
var _page: String = ""
var _chosen: Dictionary[String, Array] = {}
## Nothing picked since my paid miss. Send waits for a pick: no bottles at all is an answer too.
var _starting_over: bool = false
## The host has just refused, free: the next press on a card or the drop leaves its words up.
var _just_refused: bool = false
## The jar page: the drops dripped so far live only here.
var _jar_data: Dictionary = {}
var _taps: int = 0
var _drop: Button
var _glass: Control
var _tube_text: Label
var _ph_text: Label
var _holding := false
var _next_s: float = 0.0


static func line(key: String) -> String:
	return PuckerCase.line(key)


## "" when the local player is by Odile's chair, on foot or in a rover, and she has a page to
## show; or why the screen stays shut.
static func reach_problem(slack: float = 0.0) -> String:
	if not PuckerCase.bench_open(GameState):
		return line("not_asked")
	var at: Variant = GameState.standing_at(GameState.local_player_id)
	if not at is Vector3 or Vector2(at.x, at.z).distance_to(PuckerCase.ODILE_AT) > PuckerCase.TALK_M + slack:
		return line("bench_far")
	return ""


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(PuckerBenchUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.05, 0.1, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style := PlanBoardUI._panel_style()
	style.bg_color = Color("#232937")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	shade.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	# One line: text that wraps asks for a very tall panel before it has a width.
	_title = _text(column, "", 30, ScopeTheme.INK, false)
	_side = ScrollContainer.new()
	_side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_side)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("bench_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.set_meta(&"station_key", "close")
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.pucker_changed.connect(_changed)
	_fit()
	_refresh()


func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	_panel.size = Vector2(minf(1240, extent.x - 24), minf(960, extent.y - 24))
	_panel.position = (extent - _panel.size) * 0.5


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		_let_go()
		queue_free()


func _process(delta: float) -> void:
	if reach_problem(REACH_SLACK) != "":
		close()
	elif _holding:
		_run_hold(delta)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if what == NOTIFICATION_PAUSED or not Pads.outlasts_focus():
			_let_go()


## A friend answered, or this player did: drawn again only when it would look different.
func _changed() -> void:
	if not _busy and _shown != str(GameState.pucker_state):
		_message.text = ""
		_refresh()


## `pressed`: the station_key of the button that asked. `missed`: my own answer here was wrong and
## cost its hour, so the page starts over.
func _refresh(pressed: String = "", missed: bool = false) -> void:
	if _closing or not is_inside_tree():
		return
	_shown = str(GameState.pucker_state)
	var view: Dictionary = PuckerCase.view(GameState.pucker_state)
	# The view knows only the state: the next page may belong to a quest that isn't open yet.
	if view.page == "" or not PuckerCase.bench_open(GameState):
		close()  # that was the last page for now: the lake shows the rest
		return
	var turned: bool = view.page != _page
	if turned:
		_page = view.page
	var starts: bool = turned or missed
	if starts:
		_chosen.clear()
		_starting_over = missed and not turned
	if turned:
		_just_refused = false
		_taps = 0
		_message.text = ""
	_title.text = PlayerText.glue(view.title)
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = pressed
	if key == "" and focused != null:
		key = focused.get_meta(&"station_key", "")
	var scrolled: int = _side.scroll_vertical
	_let_go()
	_drop = null
	for child: Node in _side.get_children():
		if child is HBoxContainer:
			_side.remove_child(child)
			child.queue_free()
	_stops.clear()
	var page := HBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override(&"separation", 14)
	_side.add_child(page)
	_readings(_half(page), view)
	_questions(_half(page), view)
	# A new page starts at its first choice, which never answers it alone: a press meant for the
	# page before must not land on the right one. After a paid miss it starts there again. Never a
	# neighbor by index, and never Close.
	var target: Button = _stops[0] if not _stops.is_empty() else _close
	for button: Button in _stops:
		if not starts and button.get_meta(&"station_key", "") == key:
			target = button
	_stops.append(_close)
	target.grab_focus()
	_side.set_deferred(&"scroll_vertical", 0 if starts else scrolled)


func _half(page: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Neither side asks for more than the other: they share the page evenly.
	column.custom_minimum_size.x = 560
	column.add_theme_constant_override(&"separation", 10)
	page.add_child(column)
	return column


func _card(parent: Control, color: Color = PAPER) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(color, ScopeTheme.ENAMEL_LIP, 2, 10, 14))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	return column


func _text(parent: Control, said: String, size: int = BODY, color: Color = INK, wraps: bool = true) -> Label:
	var label := PlanBoardUI._label(PlayerText.glue(said), color, size)
	if not wraps:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, action: Callable) -> Button:
	var button := PlanBoardUI._button(PlayerText.glue(caption))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 52
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta(&"station_key", key)
	parent.add_child(button)
	button.pressed.connect(action)
	_stops.append(button)
	return button


# --- The left side: what there is to go on ----------------------------------------

func _readings(parent: Control, view: Dictionary) -> void:
	var card := _card(parent)
	_text(card, line("bench_readings"), 26, GREEN, false)
	_text(card, view.lead, SMALL)
	_rows(card, view.rows)
	if not (view.after as Dictionary).is_empty():
		var after := _card(parent, BLUSH)
		_text(after, view.after.title, SMALL, RUST)
		_rows(after, view.after.rows)
	if not (view.jars as Array).is_empty():
		var shelf := _card(parent)
		_text(shelf, view.jars_title, SMALL)
		var jars := Control.new()
		jars.name = "Jars"
		jars.custom_minimum_size.y = JARS_H
		jars.draw.connect(_draw_jars.bind(jars, view.jars))
		shelf.add_child(jars)


## A row is its name over its note, with the number big at the end.
func _rows(card: Control, rows: Array) -> void:
	for row: Dictionary in rows:
		var line_box := HBoxContainer.new()
		line_box.add_theme_constant_override(&"separation", 10)
		card.add_child(line_box)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override(&"separation", 0)
		line_box.add_child(words)
		_text(words, row.name, BODY)
		if row.note != "":
			_text(words, row.note, SMALL, ScopeTheme.CARD_INK_MUTED)
		var value := _text(line_box, row.value, BODY, NAVY, false)
		value.size_flags_horizontal = Control.SIZE_SHRINK_END


## Ten jars of the same water, each thinner than the last, with the streams' names under theirs.
func _draw_jars(shelf: Control, jars: Array) -> void:
	var font: Font = shelf.get_theme_default_font()
	var wide: float = shelf.size.x / jars.size()
	for i: int in jars.size():
		var jar: Dictionary = jars[i]
		var box := Rect2(i * wide + 6.0, 6.0, wide - 12.0, 52.0)
		shelf.draw_rect(Rect2(box.position + Vector2(0, 12), box.size - Vector2(0, 12)), RUST.lerp(Color.WHITE, float(jar.thin)))
		shelf.draw_rect(box, NAVY, false, 3.0 if jar.mark != "" else 1.5)
		shelf.draw_string(font, Vector2(i * wide, 80), jar.label, HORIZONTAL_ALIGNMENT_CENTER, wide, JAR_FONT, INK)
		if jar.mark != "":
			# A name is wider than its jar; the jars beside a named one have none.
			var mark_w: float = font.get_string_size(jar.mark, HORIZONTAL_ALIGNMENT_LEFT, -1, JAR_FONT).x
			var left: float = clampf((i + 0.5) * wide - mark_w * 0.5, 0.0, maxf(0.0, shelf.size.x - mark_w))
			shelf.draw_string(font, Vector2(left, 106), jar.mark, HORIZONTAL_ALIGNMENT_LEFT, -1, JAR_FONT, GREEN)


# --- The right side: the question --------------------------------------------------

func _questions(parent: Control, view: Dictionary) -> void:
	for pick: Dictionary in view.picks:
		var card := _card(parent)
		_text(card, pick.question, BODY, GREEN)
		var grid := GridContainer.new()
		grid.columns = 3 if (pick.choices as Array).size() == 3 else 2
		grid.add_theme_constant_override(&"h_separation", 10)
		grid.add_theme_constant_override(&"v_separation", 10)
		card.add_child(grid)
		for choice: Dictionary in pick.choices:
			var picked: bool = choice.id in _chosen.get(pick.id, [])
			var caption: String = choice.text
			if picked:
				caption = line("bench_picked").format({"text": caption})
			if choice.note != "":
				caption += "\n" + str(choice.note)
			var button := _button(grid, "%s_%s" % [pick.id, choice.id], caption, _pick.bind(pick, choice.id))
			if picked:
				for look: StringName in [&"normal", &"hover", &"pressed"]:
					button.add_theme_stylebox_override(look, ScopeTheme.box(MINT, GREEN, 5, 10, 8))
	if not (view.jar as Dictionary).is_empty():
		_jar(parent, view.jar)
	if not (view.send as Dictionary).is_empty():
		_button(_card(parent), "send", view.send.text, _send)
	if view.hint != "":
		_text(_card(parent, BLUSH), view.hint, BODY, RUST)


# --- The jar: base dripped into a jar of lake, a tap at a time ---------------------

func _jar(parent: Control, jar: Dictionary) -> void:
	_jar_data = jar
	var card := _card(parent)
	_tube_text = _text(card, "", BODY, NAVY)
	_glass = Control.new()
	_glass.name = "Glass"
	_glass.custom_minimum_size.y = GLASS_H
	_glass.draw.connect(_draw_glass.bind(_glass))
	card.add_child(_glass)
	_ph_text = _text(card, "", 30, INK)
	_drop = _button(card, "drop", line("jar_drop"), _drip)
	# A mouse drips as it goes down, and runs while it stays down.
	_drop.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_drop.button_down.connect(_hold)
	_drop.button_up.connect(_let_go)
	_drop.focus_exited.connect(_let_go)
	_button(card, "fresh", line("jar_fresh"), _fresh_jar)
	_button(card, "end", jar.send, _end_jar)
	_show_jar()


## mL of base in the jar, and what the tube reads now.
func _used_ml() -> float:
	return _taps * float(_jar_data.step)


func _reading() -> float:
	return float(_jar_data.start) + _used_ml()


func _show_jar() -> void:
	_tube_text.text = PlayerText.glue(line("jar_tube").format({"ml": SP811.number(_reading(), 2)}))
	_ph_text.text = PlayerText.glue(line("jar_ph").format({"ph": SP811.number(PuckerCase.jar_ph(_used_ml(), _jar_data.curve), 1)}))
	_glass.queue_redraw()


func _drip() -> void:
	if _busy or _closing:
		return
	_taps = mini(_taps + 1, roundi(float(_jar_data.most) / float(_jar_data.step)))
	if not _just_refused:
		_message.text = ""
	_just_refused = false
	_show_jar()


func _fresh_jar() -> void:
	if _busy or _closing:
		return
	_taps = 0
	_message.text = ""
	_show_jar()


## The host gets only the tube's end reading.
func _end_jar() -> void:
	if _busy or _closing or PuckerCase.view(GameState.pucker_state).page != _page:
		return
	_let_go()
	_ask("end", FarmCommands.request.bind(&"pucker_do", [_jar_data.job, "%.1f" % _reading()]))


func _hold() -> void:
	_holding = true
	_next_s = HOLD_WAIT_S


func _let_go() -> void:
	_holding = false


func _run_hold(delta: float) -> void:
	if get_tree().paused or _busy:
		_let_go()
		return
	_next_s -= delta
	while _next_s <= 0.0001:
		_next_s += 1.0 / HOLD_PER_S
		_drip()
		if _used_ml() >= float(_jar_data.most):
			_let_go()
			break


func _ph_color(ph: float) -> Color:
	for i: int in range(1, PH_COLORS.size()):
		if ph <= PH_COLORS[i][0]:
			var low: Array = PH_COLORS[i - 1]
			return (low[1] as Color).lerp(PH_COLORS[i][1], clampf(inverse_lerp(low[0], PH_COLORS[i][0], ph), 0.0, 1.0))
	return PH_COLORS[-1][1]


## The glass tube, its level falling past a mark at each mL, and the jar under its tip.
func _draw_glass(glass: Control) -> void:
	var full: float = float(_jar_data.start) + float(_jar_data.most)
	var mid: float = glass.size.x * 0.5
	var tube := Rect2(mid - 17.0, 6.0, 34.0, 120.0)
	var level: float = tube.position.y + tube.size.y * clampf(_reading() / full, 0.0, 1.0)
	glass.draw_rect(Rect2(tube.position.x, level, tube.size.x, tube.end.y - level), Color("#a9cfe0"))
	glass.draw_rect(tube, NAVY, false, 2.0)
	for ml: int in int(full) + 1:
		var y: float = tube.position.y + tube.size.y * ml / full
		glass.draw_line(Vector2(tube.end.x, y), Vector2(tube.end.x + (16.0 if ml % 5 == 0 else 8.0), y), NAVY, 1.5)
	glass.draw_line(Vector2(mid, tube.end.y), Vector2(mid, tube.end.y + 14.0), NAVY, 4.0)
	var jar := Rect2(mid - 55.0, tube.end.y + 18.0, 110.0, GLASS_H - tube.end.y - 22.0)
	glass.draw_rect(Rect2(jar.position.x, jar.position.y + 14.0, jar.size.x, jar.size.y - 14.0), _ph_color(PuckerCase.jar_ph(_used_ml(), _jar_data.curve)))
	glass.draw_rect(jar, NAVY, false, 2.5)


## One press on a choice. A question that takes one swaps it; one that takes more turns it on and off.
func _pick(pick: Dictionary, id: String) -> void:
	if _busy or _closing:
		return
	var now: Array = _chosen.get(pick.id, []).duplicate()
	if int(pick.most) == 1:
		now = [id]
	elif id in now:
		now.erase(id)
	elif now.size() >= int(pick.most):
		_message.text = PlayerText.glue(line("two_most"))
		return
	else:
		now.append(id)
	_chosen[pick.id] = now
	if not _starting_over and not _just_refused:
		_message.text = ""
	_starting_over = false
	_just_refused = false
	_refresh()


## The value the host is asked with: each question's choices in the order shown, then joined.
func _send() -> void:
	var view: Dictionary = PuckerCase.view(GameState.pucker_state)
	if view.page != _page or _busy or _closing:
		return
	if _starting_over:
		_message.text = PlayerText.glue(line("bench_took") + " " + line("bench_pick"))
		return
	var parts: PackedStringArray = []
	for pick: Dictionary in view.picks:
		var chosen: PackedStringArray = []
		for choice: Dictionary in pick.choices:
			if choice.id in _chosen.get(pick.id, []):
				chosen.append(choice.id)
		if chosen.size() < int(pick.least):
			_message.text = PlayerText.glue(line("bench_pick"))
			return
		parts.append(str(pick.join).join(chosen))
	_ask("send", FarmCommands.request.bind(&"pucker_do", [view.send.job, str(view.send.join).join(parts)]))


## `pressed` is the station_key of the button that asks.
func _ask(pressed: String, request: Callable) -> void:
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var asked_at: float = GameClock.elapsed_days
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	var said: String = WellUI.said_by(answer)
	var taken: bool = said == ""
	if said == "" and GameState.pucker_state.has("miss") and PuckerCase.miss_costs_time(str(GameState.pucker_state["miss"])):
		said = line("bench_took")  # the same mistake twice costs an hour twice, and says so twice
	_message.text = PlayerText.glue(said)
	# No refusal and the same page: my answer was wrong. The host's clock comes before its answer, so
	# it says whether that cost the hour (half of one is enough: a guest's clock runs a little ahead).
	# Then a second press of Send has nothing to send. A friend's miss alone never gets here with "".
	var spent: float = (GameClock.elapsed_days - asked_at) * GameClock.HOURS_PER_DAY
	# At the last bench even a refusal returns to a card or the drop, never to Send. It is the card
	# already picked, so that a second press changes nothing, and that press leaves the words up.
	if _page in ["q6", "jars", "poured"]:
		pressed = _stops[0].get_meta(&"station_key")
		for id: String in _chosen:
			pressed = "%s_%s" % [id, _chosen[id][0]]
		_just_refused = not taken
	_refresh(pressed, taken and spent > PuckerCase.WRONG_HOURS * 0.5)


# --- Keys and pad -----------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if _holding and event.is_action_released(&"ui_accept"):
		_let_go()
		return
	if event is InputEventJoypadMotion and not _fresh_push(event as InputEventJoypadMotion):
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	if _busy:
		return  # Keep focus on the pressed button until the host replies.
	var focused := get_viewport().gui_get_focus_owner() as Button
	var direction := 0
	if event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down", true) or event.is_action_pressed(&"ui_right", true) or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _stops.size() == 1:
		_side.scroll_vertical += direction * SCROLL_PX
	elif direction != 0:
		_go_to(_stops[posmod(_stops.find(focused) + direction, _stops.size())])
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()
		if focused == _drop:
			_hold()


## A stick sends a run of events on its way out and back. Only the first one past STICK_PUSH
## counts, and it must come back inside STICK_REST before it counts again: one push, one step.
func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var held: int = _pushed.get(motion.axis, 0)
	var way: int = held
	if absf(motion.axis_value) < STICK_REST:
		way = 0
	elif absf(motion.axis_value) >= STICK_PUSH:
		way = signi(int(signf(motion.axis_value)))
	_pushed[motion.axis] = way
	return way != 0 and way != held


## Moves on to a button and brings it into sight. The first one shows the top of the page and
## Close shows the end, so nothing on the screen needs a mouse to be read.
func _go_to(button: Button) -> void:
	button.grab_focus()
	if button == _stops[0] and button != _close:
		_side.scroll_vertical = 0
	elif button == _close:
		_side.scroll_vertical = int(_side.get_v_scroll_bar().max_value)
	else:
		_side.ensure_control_visible(button)


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
