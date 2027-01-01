class_name HouseCallUI
extends Control
## The page of a house call (slice 1190). On the left the one gauge this player stands at, in the middle
## of the page the sheet both players fill in, and under it the number to write down. When every point is
## read the left side shows the errors against what is allowed, and the three answers take the stepper's
## place. All it knows of the gauges is what the host tells this player about their own.
## The rules are in HouseCall, the words in data/house_calls.json. Sizes are [PLACEHOLDER].

const WIDTH: float = 1520.0
const FACE_SIZE := Vector2(380, 264)
const STICKERS: Dictionary[String, StringName] = { "pressure": &"dial", "scale": &"balance", "bath": &"thermometer" }
## How long after a question that failed the page asks again.
const ASK_AGAIN_S: float = 1.0
const ANSWERS: Array[String] = ["pass", "close", "fail"]

## The farm's verb_target, so the key opens the page only when the house call is the verb shown.
var chooser: Callable = Callable()

var _farm: Node = null
var _commands: Node = null
var _shell: FieldPanel
var _todo: Label
var _heading: Label
var _dial: PressureDial
var _lab: LabReference
var _chart: ErrorChart
var _sheet: VBoxContainer
var _chips: Array[PanelContainer] = []
var _stepper: HBoxContainer
var _steps: Array[Button] = []
var _caption: Label
var _number: Label
var _answers: HBoxContainer
var _ended: Label
## What the host said against the last press, and the sheet it said it about. It takes the place of
## what to do next until something changes.
var _against: String = ""
var _against_at: int = 0
var _against_s: float = 0.0  # how long the "something changed" line still shows
var _keys: Dictionary[String, Button] = {}
var _busy: bool = false
var _looking: bool = false
## The sheet as it was last seen: the end is shown with it after the host has put the call away.
var _place: Dictionary = {}
var _rows: Array = []
var _done: bool = false
## How it ended, from the host's answer or from the farm, whichever came first.
var _result: Dictionary = {}
## Which call this page is about: its `from`. Another one may be open by the time the page hears of the end.
var _visit: int = 0
## The host gave this player a gauge here, which they have not given back.
var _seated: bool = false
## The highest `seen` the host has answered with. The farm may not have come that far here yet.
var _newest: int = 0
## Counts down to asking the host again, for what is still missing then.
var _again_s: float = 0.0
## What the host told this player about their own gauge: what it shows, and the `seen` that was for.
var _told: int = 0
var _shows: float = NAN
var _from: float = 0.0
var _left_s: float = 0.0
var _whole_s: float = 1.0
## The number on the stepper, and the point and side it is for.
var _value: float = 0.0
var _value_for: Array = []


static func install(ui_parent: Node, verb_chooser: Callable) -> HouseCallUI:
	var page := HouseCallUI.new()
	page.name = "HouseCallUI"
	page.chooser = verb_chooser
	ui_parent.add_child(page)
	return page


## The on-foot verb at the gauges, or {}.
static func verb_target(farm: Node = GameState) -> Dictionary:
	if not HouseCall.is_open(farm) or HouseCall.reach_problem(farm, farm.local_player_id) != "":
		return {}
	return { "at": ClaimPatch.ground(HouseCall.spot(HouseCall.row_of(farm))) + Vector3.UP,
		"verb": HouseCall.line("verb").format(HouseCall.words(farm)), "action": &"interact", "house_call": true }


func set_farm(farm: Node, commands: Node = null) -> void:
	_farm = farm
	_commands = commands


func _state() -> Node:
	return _farm if _farm != null else GameState


func _asker() -> Node:
	return _commands if _commands != null else FarmCommands


func _me() -> String:
	return _state().local_player_id


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_meta(PhoneZoom.WHOLE, true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_shell = FieldPanel.build(self, HouseCall.line("sign"), WIDTH, false, &"dial", PaperTheme.HONEY)
	_shell.body.add_theme_constant_override(&"separation", 8)
	var top: VBoxContainer = FieldPanel.card(_shell.body, 2)
	PaperTheme.paint(top, PaperTheme.HONEY)
	_todo = ScopeTheme.label("", PaperTheme.INK, FieldPanel.BODY)
	_todo.name = "Todo"
	top.add_child(_todo)
	var middle: HBoxContainer = FieldPanel.side_by_side(_shell.body)
	_build_gauge(middle)
	_build_sheet(middle)
	_key("back", HouseCall.line("key_back"), _step.bind("back"))
	_key("swap", HouseCall.line("key_swap"), _step.bind("swap"))
	_key("friend", HouseCall.line("key_friend"), _step.bind("friend"))
	_key("next", HouseCall.line("key_next"), _step.bind("next"))
	_keys["leave"] = _shell.close_key("%s  (%s)" % [HouseCall.line("key_leave"), Controls.key_label(&"ui_cancel")], hide)
	hide()
	hidden.connect(_on_hidden)
	_state().second_changed.connect(_on_changed)


func _key(id: String, text: String, pressed: Callable) -> void:
	_keys[id] = _shell.key(text, pressed)
	_keys[id].name = "House_" + id


func _build_gauge(parent: Node) -> void:
	var side: VBoxContainer = FieldPanel.card(parent, 6)
	(side.get_parent() as Control).size_flags_horizontal = Control.SIZE_FILL
	PaperTheme.paint(side, PaperTheme.BLUE)
	_heading = PaperTheme.heading("", &"lens", PaperTheme.BLUE)
	side.add_child(_heading)
	_dial = PressureDial.new()
	_lab = LabReference.new()
	_chart = ErrorChart.new()
	for face: Control in [_dial, _lab, _chart]:
		face.custom_minimum_size = FACE_SIZE
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.add_child(face)
	_chips.append(FieldPanel.chip())
	side.add_child(_chips[0])
	_chips[0].size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _build_sheet(parent: Node) -> void:
	var side: VBoxContainer = FieldPanel.card(parent, 7)
	_sheet = FieldPanel.stack(side, 1)
	_sheet.name = "Sheet"
	var limits := HFlowContainer.new()
	limits.add_theme_constant_override(&"h_separation", 8)
	limits.add_theme_constant_override(&"v_separation", 4)
	side.add_child(limits)
	for i: int in 3:
		_chips.append(FieldPanel.chip())
		limits.add_child(_chips[i + 1])
	_stepper = FieldPanel.side_by_side(side)
	_stepper.add_theme_constant_override(&"separation", 8)
	for i: int in 4:
		var button: Button = ScopeTheme.button("", FieldPanel.BODY)
		button.name = "Step%d" % i
		button.custom_minimum_size = Vector2(72, 56)
		button.pressed.connect(_nudge.bind(i))
		_steps.append(button)
	var shown: VBoxContainer = VBoxContainer.new()
	shown.add_theme_constant_override(&"separation", 0)
	shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shown.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_caption = ScopeTheme.label("", PaperTheme.MUTED, 17)
	_number = ScopeTheme.label("", PaperTheme.INK, 27)
	_number.name = "Number"
	for label: Label in [_caption, _number]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		shown.add_child(label)
	for piece: Control in [_steps[0], _steps[1], shown, _steps[2], _steps[3]]:
		_stepper.add_child(piece)
	_keys["write"] = ScopeTheme.button(HouseCall.line("key_write"), FieldPanel.BODY)
	_keys["write"].name = "House_write"
	_keys["write"].pressed.connect(_write)
	_stepper.add_child(_keys["write"])
	_answers = FieldPanel.side_by_side(side)
	var colors: Array[Color] = [PaperTheme.GREEN, PaperTheme.HONEY, PaperTheme.PEACH]
	for i: int in ANSWERS.size():
		var button: Button = ScopeTheme.button(HouseCall.line("key_" + ANSWERS[i]), FieldPanel.BODY)
		button.name = "House_" + ANSWERS[i]
		button.custom_minimum_size.y = 56
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		PaperTheme.tint(button, colors[i])
		button.pressed.connect(_step.bind(ANSWERS[i]))
		_answers.add_child(button)
		_keys[ANSWERS[i]] = button
	_ended = ScopeTheme.label("", PaperTheme.INK, FieldPanel.BODY)
	_ended.name = "Ended"
	side.add_child(_ended)


func _process(delta: float) -> void:
	_again_s -= delta
	if not visible:
		if _again_s <= 0.0:  # A gauge that came late, or a leave that got lost.
			_again_s = ASK_AGAIN_S
			_on_hidden()
		return
	if not _done and not can_open():
		hide()
		return
	if _against_s > 0.0:
		_against_s -= delta
		if _against_s <= 0.0 and _against == HouseCall.line("moved_on"):
			_against = ""
			_refresh()
	if _again_s <= 0.0 and not _done and not _busy and not _looking:
		if _seated:
			_see()
		else:
			_step("open")
	if _left_s > 0.0:
		_left_s = maxf(_left_s - delta, 0.0)
		_show_reading()
		if _left_s == 0.0:
			_refresh()
			_focus_on("write")


func _unhandled_input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if visible:
		if event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
			hide()
		elif event.is_pressed() and (event is InputEventKey or event is InputEventJoypadButton):
			get_viewport().set_input_as_handled()  # No farm shortcut works behind the page.
	elif event.is_action_pressed(&"interact") and _is_chosen() and not QuestsUI.other_panel_open(get_tree(), self):
		get_viewport().set_input_as_handled()
		open()


func can_open() -> bool:
	return HouseCall.is_open(_state()) and HouseCall.reach_problem(_state(), _me(), HouseCall.num("slack_m") if visible else 0.0) == ""


func _is_chosen() -> bool:
	return can_open() and (not chooser.is_valid() or (chooser.call() as Dictionary).has("house_call"))


func open() -> bool:
	if visible or not can_open():
		return false
	_done = false
	_result = {}
	_visit = int(HouseCall.call_of(_state()).from)
	_seated = false
	_newest = 0
	_again_s = ASK_AGAIN_S
	_told = 0
	_shows = NAN
	_from = 0.0
	_left_s = 0.0
	_value_for = []
	_against = ""
	_refresh()
	show()
	_keys["leave"].grab_focus()
	_step("open")
	return true


## However the page goes away, the gauge is free for somebody else. While a question is on its way, its
## answer comes first: it may be the one that gives this player a gauge.
func _on_hidden() -> void:
	if not _busy and not _looking:
		_leave()


func _leave() -> void:
	if not _done and (_seated or HouseCall.side_of(_state(), _me()) != ""):
		_seated = false
		_asker().request(&"house_call_step", ["leave", maxi(_stamp(), _newest)])


func _on_changed() -> void:
	if not visible or _done:
		return
	if _stamp() > _against_at:
		_against = ""
	_see()
	_refresh()


## Keeps the sheet, notices the end, and asks what this player's gauge shows whenever something moved.
func _see() -> void:
	var farm: Node = _state()
	if not HouseCall.is_open(farm) or int(HouseCall.call_of(farm).from) != _visit:
		_end(farm.house_call_state.ended)
		return
	_place = HouseCall.row_of(farm)
	_rows = (HouseCall.call_of(farm).rows as Array).duplicate(true)
	if _busy or _looking or HouseCall.side_of(farm, _me()) == "" or HouseCall.is_judging(farm):
		return
	if _told >= _stamp():
		return  # Also when the host's answer came before its news.
	_looking = true
	var answer: Variant = await _asker().request(&"house_call_step", ["look", _stamp()])
	_looking = false
	if not is_inside_tree():
		return
	_hear(answer)
	if not visible:
		_leave()
	elif not _done:
		if not answer is Dictionary or not (answer as Dictionary).has("shows"):
			_shows = NAN  # What it showed before says nothing about now.
			_left_s = 0.0
			_again_s = ASK_AGAIN_S
			_refresh()
		else:
			_on_changed()


func _stamp() -> int:
	return HouseCall.seen_of(_state())


## The host's word on what this player's own gauge shows.
func _hear(answer: Variant) -> void:
	if not answer is Dictionary or int(answer.get("seen", 0)) < _newest:
		return
	_newest = int(answer.get("seen", _newest))
	if not (answer as Dictionary).has("shows"):
		return
	_told = _newest
	var shows: float = float(answer.shows)
	var moving: float = int(answer.still_ms) / 1000.0
	if shows != _shows or moving > _left_s + 0.5:
		_from = 0.0 if is_nan(_shows) else _needle()
		_shows = shows
		_whole_s = maxf(moving, 0.01)
		_left_s = moving
	_show_reading()


## Where the needle is now: it swings past the new reading a few times and comes to rest on it.
func _needle() -> float:
	if is_nan(_shows):
		return 0.0
	var t: float = 1.0 - _left_s / _whole_s
	return _shows if _left_s <= 0.0 else _shows + (_from - _shows) * pow(1.0 - t, 2.5) * cos(t * 16.0)


func _show_reading() -> void:
	_dial.set_reading(_needle(), 0.0, 0.0)
	_lab.set_reading(_needle(), str(_place.get("unit", "")), is_nan(_shows), _left_s > 0.0)


func _end(ended: Dictionary) -> void:
	_done = true
	_result = ended.duplicate()
	_left_s = 0.0


# --- Keys -------------------------------------------------------------------------------

func _step(job: String) -> void:
	await _ask(&"house_call_step", [job, _stamp()])
	if not visible or not is_inside_tree() or job == "open" and not _seated:
		return
	match job:
		"open", "next", "back", "swap", "friend":
			_focus_on("write")
		_:
			_focus_on("back")


func _write() -> void:
	var was: float = float(HouseCall.row_now(_state()).get(HouseCall.writes(_state(), _me()), -1.0))
	await _ask(&"house_call_write", [_value, was, _stamp()])
	if visible and is_inside_tree():
		_focus_on("next")


func _ask(action: StringName, arguments: Array) -> void:
	if _busy:
		return
	_busy = true
	_again_s = ASK_AGAIN_S
	_refresh()
	var answer: Variant = await _asker().request(action, arguments)
	_busy = false
	if not is_inside_tree():
		return
	_hear(answer)
	var ok: bool = answer is Dictionary and bool(answer.get("ok", false))
	if ok and arguments[0] is String and arguments[0] == "open":
		_seated = true
	if ok and answer.has("ended") and not _done:
		_end(answer.ended)
	if not visible:
		_leave()
		return
	if not _done:
		_see()
		_against = "" if ok else WellUI.said_by(answer)
		_against_at = maxi(_newest, _stamp())
		_against_s = HouseCall.num("changed_note_s") if _against == HouseCall.line("moved_on") else 0.0
	_refresh()


func _nudge(which: int) -> void:
	_value = clampf(snappedf(_value + _jumps()[which], HouseCall.REF_STEP), 0.0, 2.0 * float(_place.full))
	_refresh()


## The four step keys: a big and a small step each way.
func _jumps() -> Array[float]:
	var small: float = HouseCall.REF_STEP
	var big: float = 1.0
	if HouseCall.writes(_state(), _me()) == HouseCall.GAUGE:
		small = float(_place.step)
		big = 5.0 * small
	return [-big, -small, small, big]


## The key a press of Enter should meet next. Never an answer: a player picks that one.
func _focus_on(id: String) -> void:
	var order: Array[String] = [id, "next", "write", "back", "leave"]
	if _done:
		order = ["leave"]
	for each: String in order:
		if _keys[each].is_visible_in_tree() and not _keys[each].disabled:
			_keys[each].grab_focus()
			return


# --- What the page shows ------------------------------------------------------------------

func _refresh() -> void:
	var farm: Node = _state()
	if not _done and HouseCall.is_open(farm):
		_place = HouseCall.row_of(farm)
		_rows = (HouseCall.call_of(farm).rows as Array).duplicate(true)
	if _place.is_empty():
		return
	var focus: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	_shell.title.text = str(_place.title)
	var side: String = "" if _done else HouseCall.side_of(farm, _me())
	var judging: bool = not _done and HouseCall.is_judging(farm)
	var moving: bool = _left_s > 0.0
	_refresh_gauge(side, judging)
	_refresh_sheet(-1 if _done or judging else int(HouseCall.call_of(farm).point))
	_answers.visible = judging and side != ""
	_stepper.visible = not judging and side != ""
	_ended.visible = _done
	if _done:
		_refresh_end()
	elif _against != "":
		_todo.text = PlayerText.glue(_against)
	else:
		_todo.text = PlayerText.glue(HouseCall.job_line(farm) if side == "" and _busy else HouseCall.todo(farm, _me(), moving, _seated and _stamp() >= _newest))
	_todo.add_theme_color_override(&"font_color", PaperTheme.WARN if _against != "" and not _done else PaperTheme.INK)
	if _stepper.visible:
		_refresh_stepper(farm)
	var partner: bool = side != "" and HouseCall.holder(farm, HouseCall.other(side)) != ""
	var ready: bool = side != "" and not judging and HouseCall.both_written(farm)
	_keys["back"].visible = side != "" and int(HouseCall.call_of(farm).point) > 0
	_keys["swap"].visible = side != "" and not judging and HouseCall.is_fresh(farm)
	_keys["friend"].visible = partner
	_keys["friend"].text = HouseCall.line("key_friend").format({ "friend": str(_place.friend).to_upper() })
	_keys["next"].visible = side != "" and not judging
	_keys["next"].text = HouseCall.line("key_judge" if int(HouseCall.call_of(farm).get("point", 0)) == _rows.size() - 1 else "key_next")
	_keys["next"].disabled = not ready or _busy
	for id: String in ["back", "swap", "friend", "pass", "close", "fail"]:
		_keys[id].disabled = _busy
	_keys["write"].disabled = _busy or moving or is_nan(_shows) or _told != _stamp()
	FieldPanel.set_primary(_keys["next"], ready)
	FieldPanel.set_primary(_keys["write"], not ready)
	# While the host answers every key is grey; the press that waits for it hands the focus on.
	if visible and not _busy and focus is Button and is_ancestor_of(focus) and ((focus as Button).disabled or not focus.is_visible_in_tree()):
		_focus_on("write")


func _refresh_gauge(side: String, judging: bool) -> void:
	var chart: bool = judging or _done
	_chart.visible = chart
	_lab.visible = not chart and side == HouseCall.REF
	_dial.visible = not chart and side != HouseCall.REF
	_dial.modulate.a = 1.0 if side != "" else 0.35
	_dial.full_scale = float(_place.full)
	_dial.major = float(_place.big_mark)
	_dial.minor = float(_place.mark)
	_dial.unit = str(_place.unit)
	_show_reading()
	if chart:
		_heading.text = HouseCall.line("errors")
		_chart.set_sheet(_place, _rows, _done)
		return
	_heading.text = HouseCall.line("read_ref" if side == HouseCall.REF else "read_gauge" if side != "" else "gauges")


func _refresh_sheet(now: int) -> void:
	while _sheet.get_child_count() < _rows.size() + 1:
		var holder := PanelContainer.new()
		_sheet.add_child(holder)
		var across := HBoxContainer.new()
		holder.add_child(across)
		for i: int in 4:
			var label: Label = ScopeTheme.label("", PaperTheme.INK, FieldPanel.BODY)
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.size_flags_stretch_ratio = 1.25 if i == 0 else 1.0
			label.custom_minimum_size.x = 60
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			across.add_child(label)
	while _sheet.get_child_count() > _rows.size() + 1:
		var last: Node = _sheet.get_child(-1)
		_sheet.remove_child(last)
		last.queue_free()
	_fill(0, [HouseCall.line("col_point"), HouseCall.line("col_gauge"), HouseCall.line("col_ref"), HouseCall.line("col_error")], PaperTheme.MUTED, false)
	for i: int in _rows.size():
		var each: Dictionary = _rows[i]
		var cells: Array = ["%d.  %s %s %s" % [i + 1, HouseCall.line("down_to" if HouseCall.goes_down(_place, i) else "up_to"),
			SP811.number(float(_place.points[i]), 0), _place.unit], _cell(each, HouseCall.GAUGE), _cell(each, HouseCall.REF), ""]
		if each.size() == 2:
			cells[3] = HouseCall.signed(HouseCall.error_of(float(each.gauge), float(each.ref)))
		_fill(i + 1, cells, PaperTheme.INK, i == now)
	var chips: Array[String] = HouseCall.limit_lines(_place)
	var colors: Array[Color] = [PaperTheme.GREEN, PaperTheme.HONEY, PaperTheme.PEACH]
	FieldPanel.set_chip(_chips[0], chips[1], PaperTheme.BLUE)
	for i: int in 3:
		FieldPanel.set_chip(_chips[i + 1], chips[i + 2], colors[i])


func _cell(each: Dictionary, side: String) -> String:
	return SP811.number(float(each[side]), 1) if each.has(side) else "…"


func _fill(index: int, cells: Array, color: Color, now: bool) -> void:
	var holder := _sheet.get_child(index) as PanelContainer
	var box: StyleBoxFlat = PaperTheme.tag_box(PaperTheme.HONEY if now else Color.TRANSPARENT)
	box.content_margin_top = 1
	box.content_margin_bottom = 1
	holder.add_theme_stylebox_override(&"panel", box)
	for i: int in cells.size():
		var label := holder.get_child(0).get_child(i) as Label
		label.text = str(cells[i])
		label.add_theme_color_override(&"font_color", color)


func _refresh_stepper(farm: Node) -> void:
	var writes: String = HouseCall.writes(farm, _me())
	var point: int = int(HouseCall.call_of(farm).point)
	var for_now: Array = [_stamp(), writes]
	if for_now != _value_for:
		_value_for = for_now
		_value = float((_rows[point] as Dictionary).get(writes, _place.points[point]))
	_caption.text = HouseCall.line("write_" + writes)
	_number.text = HouseCall.amount(_place, _value)
	for i: int in _steps.size():
		_steps[i].text = HouseCall.signed(_jumps()[i]).trim_suffix(".0")
		_steps[i].disabled = _busy


func _refresh_end() -> void:
	_todo.text = PlayerText.glue(HouseCall.end_line(_result))
	_heading.text = HouseCall.line("done_" + str(_result.get("verdict", "pass")))
	_ended.text = "%s\n%s" % [HouseCall.line("done_worst").format({ "worst": HouseCall.signed(float(_result.get("worst", 0.0))) + " " + str(_place.unit),
		"allowed": HouseCall.amount(_place, float(_place.allowed)) }), HouseCall.line("done_pay").format({ "pay": SP811.integer(int(_result.get("pay", 0))) })]


## The lab's own reference: a rounded orange case with a display that reads in tenths.
class LabReference extends Control:
	const CASE: Color = HouseCallProps.ORANGE
	const RIM: Color = HouseCallProps.RUST
	const SCREEN: Color = HouseCallProps.SCREEN
	const DIGITS: Color = HouseCallProps.DIGITS
	const DIM: Color = HouseCallProps.DIGITS_DIM

	var _text: String = ""
	var _unit: String = ""
	var _moving: bool = false

	func set_reading(value: float, unit: String, unknown: bool, moving: bool) -> void:
		var text: String = "---" if unknown else SP811.number(maxf(value, 0.0), 1)
		if text == _text and unit == _unit and moving == _moving:
			return
		_text = text
		_unit = unit
		_moving = moving
		queue_redraw()

	func _draw() -> void:
		var body := Rect2(Vector2(14, 20), size - Vector2(28, 44))
		for x: float in [body.position.x + 34.0, body.end.x - 74.0]:
			draw_style_box(ScopeTheme.box(ScopeTheme.SHADOW, ScopeTheme.SHADOW, 0, 8, 0), Rect2(x, body.end.y - 8.0, 40, 20))
		draw_style_box(ScopeTheme.box(CASE, RIM, 5, 34, 0), body)
		var glass := Rect2(body.position + Vector2(26, 50), body.size - Vector2(52, 98))
		draw_style_box(ScopeTheme.box(SCREEN, RIM, 4, 18, 0), glass)
		var font: Font = ScopeTheme.display_font()
		_centered(font, HouseCall.line("lab_reference"), Vector2(size.x * 0.5, body.position.y + 36.0), PhoneZoom.drawn(self, 19), ScopeTheme.SHADOW)
		_centered(font, _text, Vector2(size.x * 0.5, glass.get_center().y + 20.0), 68, DIM if _moving else DIGITS)
		_centered(font, _unit, Vector2(size.x * 0.5, glass.end.y - 12.0), PhoneZoom.drawn(self, 20), DIGITS)
		for i: int in 3:
			draw_circle(Vector2(size.x * 0.5 + (i - 1) * 46.0, body.end.y - 25.0), 11.0, RIM)
			draw_circle(Vector2(size.x * 0.5 + (i - 1) * 46.0, body.end.y - 27.0), 9.0, [PaperTheme.GREEN, PaperTheme.HONEY, PaperTheme.BLUE][i])

	func _centered(font: Font, words: String, at: Vector2, px: int, color: Color) -> void:
		var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(font, at - Vector2(wide * 0.5, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## The error at every point, between the two lines of what is allowed. The bands of the three answers
## are only painted once the answer is given.
class ErrorChart extends Control:
	var _place: Dictionary = {}
	var _rows: Array = []
	var _bands: bool = false

	func set_sheet(place: Dictionary, rows: Array, bands: bool) -> void:
		_place = place
		_rows = rows
		_bands = bands
		queue_redraw()

	func _draw() -> void:
		if _place.is_empty():
			return
		var px: int = PhoneZoom.drawn(self, 17)
		var font: Font = get_theme_default_font()
		var left: float = font.get_string_size("−0.0", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 12.0
		var box := Rect2(left, 6, size.x - left - 8.0, size.y - px - 20.0)
		draw_style_box(ScopeTheme.box(HouseCallProps.SHEET, PaperTheme.BLUE.darkened(0.2), 2, 12, 0), box)
		var allowed: float = float(_place.allowed)
		var limit: float = HouseCall.limit(_place)
		var most: float = allowed * 1.5
		for each: Dictionary in _rows:
			if each.size() == 2:
				most = maxf(most, absf(HouseCall.error_of(float(each.gauge), float(each.ref))) * 1.15)
		var tall: float = box.size.y * 0.5 - 6.0
		var middle: float = box.get_center().y
		if _bands:
			for band: Array in [[most, PaperTheme.PEACH], [allowed, PaperTheme.HONEY], [limit, PaperTheme.GREEN]]:
				var half: float = float(band[0]) / most * tall
				draw_rect(Rect2(box.position.x + 4, middle - half, box.size.x - 8, half * 2.0), (band[1] as Color).lerp(Color.WHITE, 0.35))
		for mark: float in [allowed, 0.0, -allowed]:
			var y: float = middle - mark / most * tall
			if mark == 0.0:
				draw_line(Vector2(box.position.x + 4, y), Vector2(box.end.x - 4, y), PaperTheme.INK, 2.0)
			else:
				draw_dashed_line(Vector2(box.position.x + 4, y), Vector2(box.end.x - 4, y), PaperTheme.BAD, 3.0, 10.0)
			var words: String = HouseCall.signed(mark) if mark != 0.0 else "0"
			var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(font, Vector2(left - wide - 6.0, y + px * 0.35), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, PaperTheme.INK)
		var before: Vector2 = Vector2.INF
		var dots: Array[Vector2] = []
		for i: int in _rows.size():
			var x: float = box.position.x + box.size.x * (i + 0.5) / _rows.size()
			draw_string(font, Vector2(x - px * 0.3, size.y - 6.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, px, PaperTheme.INK)
			if (_rows[i] as Dictionary).size() < 2:
				continue
			var off: float = HouseCall.error_of(float(_rows[i].gauge), float(_rows[i].ref))
			var at := Vector2(x, middle - off / most * tall)
			if before.is_finite():
				draw_line(before, at, PaperTheme.BLUE.darkened(0.25), 3.0, true)
			before = at
			dots.append(at)
		for at: Vector2 in dots:
			draw_circle(at, 9.0, PaperTheme.INK)
			draw_circle(at, 6.0, PaperTheme.BLUE)
