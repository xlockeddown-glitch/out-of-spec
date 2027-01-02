class_name UmbraCardUI
extends UmbraPage
## Hester's Shadow Card (slice 567). For each measured pass a round patch slides north and south over
## the lines of North Stone, the camp and South Stone; it goes at the true speed, so the bar it cuts
## from a line is as long as the time it covers that place. Bars that match the measured ones put the
## middle in its place. Two middles make a line; drawn on, it says where to set the flag.
## Only this player's hand moves the patch. The host judges the flag.

const STEPS: Dictionary[String, float] = {"big_south": -3.0, "small_south": -0.5, "small_north": 0.5, "big_north": 3.0}
const FLAG_TAB: int = -1
const HEIGHT: float = 330.0
const ROUND_IT: float = 402.0  # What the page needs above and below the two sheets.
const SIDE: float = 14.0
const POSTS: Dictionary[int, String] = {UmbraSky.NORTH: "north", UmbraSky.CAMP: "camp", UmbraSky.SOUTH: "south"}

var _rows: Array[Dictionary] = []
var _slides: Dictionary[int, float] = {}  # By window: the patch's middle, km north of the camp.
var _tab: int = FLAG_TAB  # A window, or the flag.
var _flag: float = 0.0
var _target: int = 0
var _moving: bool = false  # This player chose to move a flag whose pass was missed.
var _said: Label
var _card: Control
var _graph: Control
var _tabs: HBoxContainer
var _until: float = 0.0


static func open_for(from: Node) -> bool:
	return UmbraQuests.question(GameState) == UmbraQuests.FLAG and _open(UmbraCardUI.new(), from)


static func words(key: String) -> String:
	return UmbraEdge.line("card/" + key)


func _spot() -> Vector2:
	return UmbraQuests.spot(UmbraQuests.HESTER)


func _harmless() -> Button:
	for key: String in ["tab_%d" % _slot(), "close"]:
		if PadPlace.can_press(_buttons[key]):
			return _buttons[key]
	return _buttons.close


# --- What the card knows --------------------------------------------------------------------

func _row_of(k: int) -> Dictionary:
	for row: Dictionary in _rows:
		if row.k == k:
			return row
	return {}


func _slot() -> int:
	for i: int in _rows.size():
		if _rows[i].k == _tab:
			return i
	return UmbraCase.MAX_BARS


func _matched(row: Dictionary) -> bool:
	return absf(_slides.get(row.k, 0.0) - row.middle) <= UmbraEdge.num("match_km") + UmbraCase.SLACK


## The two matched passes nearest to the target; the line goes through their middles.
func _pair() -> Array[Dictionary]:
	var done: Array[Dictionary] = _rows.filter(_matched)
	done.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var near_a: int = absi(a.pass - _target)
		var near_b: int = absi(b.pass - _target)
		return near_a < near_b or (near_a == near_b and a.pass < b.pass))
	return done.slice(0, 2) if done.size() >= 2 and _target > 0 else ([] as Array[Dictionary])


## The line's km at `pass_number`.
static func _along(pair: Array[Dictionary], pass_number: float) -> float:
	var step: float = (pair[1].middle - pair[0].middle) / (pair[1].pass - pair[0].pass)
	return pair[0].middle + step * (pass_number - pair[0].pass)


# --- The page -------------------------------------------------------------------------------

func _build(column: VBoxContainer) -> void:
	_hold_until = Time.get_ticks_msec() + HOLD_MS  # The press that opened the page is still down.
	GameState.farm_loaded.connect(close)
	PaperTheme.head(_text(column, words("title"), _layout.title), &"lens", PaperTheme.PEACH)
	_tabs = _row(column)
	for i: int in UmbraCase.MAX_BARS + 1:
		_button(_tabs, "tab_%d" % i, "", _show_tab.bind(i))
	_said = _text(column, "")
	_said.custom_minimum_size.y = _layout.answer_height
	var sheets: HBoxContainer = _row(column, int(_layout.card_gap))
	_card = _sheet(sheets, _draw_card, _drag_patch)
	_graph = _sheet(sheets, _draw_graph, _drag_flag)
	_card.size_flags_stretch_ratio = 1.25
	var keys: HBoxContainer = _row(column)
	for key: String in STEPS:
		_button(keys, key, words(key), _step.bind(STEPS[key]))
	_button(column, "plant", "", _plant)
	_read()
	if not _stands():
		_first_tab()


## The oldest pass first.
func _first_tab() -> void:
	_tab = _rows.back().k if not _rows.is_empty() else FLAG_TAB


## The card shows the flag where it stands, and nothing on it can be changed by the way.
func _stands() -> bool:
	return GameState.umbra_state.flag_pass > 0 and not _moving


func _fit() -> void:
	super()
	for sheet: Control in [_card, _graph]:
		sheet.custom_minimum_size.y = clampf(get_viewport().get_visible_rect().size.y - ROUND_IT, HEIGHT * 0.6, HEIGHT)


func _sheet(parent: Control, paint: Callable, drag: Callable) -> Control:
	var sheet := Control.new()
	sheet.custom_minimum_size.y = HEIGHT
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.clip_contents = true
	sheet.draw.connect(paint)
	sheet.gui_input.connect(drag)
	parent.add_child(sheet)
	return sheet


func _read() -> void:
	_rows = UmbraEdge.measured(GameState.umbra_state, GameState.world_seed, GameClock.elapsed_days)
	_moving = _moving and UmbraEdge.missed(GameState.umbra_state, GameClock.elapsed_days)
	_target = UmbraEdge.target(GameState.umbra_state, _rows)
	if _stands():
		_target = int(GameState.umbra_state.flag_pass)
		_flag = UmbraSky.middle_km(_target)
	if _tab != FLAG_TAB and _row_of(_tab).is_empty():
		_first_tab()


func _refresh() -> void:
	_read()
	var state: Dictionary = GameState.umbra_state
	var stands: bool = _stands()
	var ready: bool = stands or not _pair().is_empty()
	if not ready and _tab == FLAG_TAB and not _rows.is_empty():
		_tab = _rows.back().k
	for i: int in UmbraCase.MAX_BARS:
		var button: Button = _buttons["tab_%d" % i]
		button.visible = i < _rows.size()
		if button.visible:
			var row: Dictionary = _rows[i]
			_caption(button, words("tab_done" if _matched(row) else "tab").format({"pass": SP811.integer(row.pass), "day": UmbraEdge.when(row.k).day}), row.k == _tab)
	var flag_key: String = "tab_%d" % UmbraCase.MAX_BARS
	_buttons[flag_key].visible = _target > 0
	_caption(_buttons[flag_key], words("tab_flag").format({"pass": SP811.integer(_target)}), _tab == FLAG_TAB)
	_off(flag_key, not ready)
	var on_flag: bool = _tab == FLAG_TAB and ready
	for key: String in STEPS:
		_off(key, _rows.is_empty() or (stands and on_flag))
	var next: int = UmbraEdge.target(state, _rows) if UmbraEdge.missed(state, GameClock.elapsed_days) else 0
	_buttons.plant.visible = next > 0 if stands else _target > 0
	_buttons.plant.text = PlayerText.glue(words("move").format({"pass": SP811.integer(next)}) if stands else words("plant").format({"side": UmbraEdge.side(_flag)}))
	_off("plant", not on_flag or (not stands and UmbraQuests.waiting(state)))
	_said.text = PlayerText.glue(_guide(on_flag))
	_card.queue_redraw()
	_graph.queue_redraw()


func _caption(button: Button, said: String, chosen: bool) -> void:
	button.text = PlayerText.glue(line("selected").format({"name": said}) if chosen else said)


func _guide(on_flag: bool) -> String:
	var state: Dictionary = GameState.umbra_state
	var why: String = "" if _stands() else UmbraEdge.need(state, _rows)
	if on_flag and _stands():
		var now_days: float = GameClock.elapsed_days
		if not UmbraEdge.missed(state, now_days):
			return UmbraEdge.ride(state, now_days)
		return words("missed").format(UmbraEdge._flag_words(state, now_days)) if UmbraEdge.target(state, _rows) > 0 else UmbraEdge.ride(state, now_days) + " " + UmbraEdge.line("another")
	if UmbraQuests.waiting(state):
		return UmbraEdge.last_hint(state) + " " + UmbraQuests._wait(state)
	if on_flag:
		var hint: String = UmbraEdge.last_hint(state)
		if hint != "":
			return hint
		var draw_on: String = words("draw").format({"pass": SP811.integer(_target)})
		return draw_on if state.flag_pass == 0 else words("standing").format({"flagged": SP811.integer(int(state.flag_pass)), "pass": SP811.integer(_target)}) + " " + draw_on
	if _rows.is_empty():
		return why
	var row: Dictionary = _row_of(_tab)
	var now: String = words("slide")
	if _matched(row):
		now = words("slid").format({"pass": SP811.integer(row.pass), "side": UmbraEdge.side(row.middle)})
	return now + " " + why if why != "" else now


func _process(delta: float) -> void:
	super(delta)
	_until -= delta
	if not _closing and _until <= 0.0:
		_until = UmbraMeters.num("look_every_s")
		if UmbraQuests.question(GameState) != UmbraQuests.FLAG:
			close()
		else:
			_changed()


func _show_tab(i: int) -> void:
	_tab = FLAG_TAB if i == UmbraCase.MAX_BARS else int(_rows[i].k)
	_message.text = ""
	_refresh()


func _step(km: float) -> void:
	if _tab == FLAG_TAB:
		if not _stands():
			_set_flag(_flag + km)
	else:
		_slide(_slides.get(_tab, 0.0) + km)


func _slide(km: float) -> void:
	var most: float = UmbraEdge.num("slide_most_km")
	_slides[_tab] = clampf(snappedf(km, 0.1), -most, most)
	_refresh()


func _set_flag(km: float) -> void:
	var most: float = UmbraEdge.num("flag_most_km")
	_flag = clampf(snappedf(km, 0.1), -most, most)
	_refresh()


func _plant() -> void:
	if _stands():
		# A choice of its own: from here on the card draws the line for the next pass.
		_moving = true
		_flag = 0.0
		_first_tab()
		_message.text = ""
		_hold_until = Time.get_ticks_msec() + HOLD_MS
		_refresh()
		return
	_send(func() -> Dictionary:
		var answer: Variant = await FarmCommands.request(&"umbra_answer", [UmbraQuests.FLAG, _flag, _target])
		var said: String = answer.said if answer is Dictionary and answer.has("said") else WellUI.said_by(answer)
		if answer is Dictionary and answer.get("ok", false):
			return {"line": ""}  # The card itself now says where the flag stands, and when to be there.
		# A paid hint and its wait already stand over the card.
		var shown: bool = UmbraQuests.waiting(GameState.umbra_state) and said.begins_with(UmbraEdge.last_hint(GameState.umbra_state))
		return {"line": "" if shown else said})


# --- The two sheets --------------------------------------------------------------------------

static func _held(event: InputEvent) -> bool:
	return (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)


func _drag_patch(event: InputEvent) -> void:
	if _held(event) and _tab != FLAG_TAB:
		_slide((_card.size.y / 2.0 - event.position.y) / _card_scale())


func _drag_flag(event: InputEvent) -> void:
	if _held(event) and _tab == FLAG_TAB and not _stands() and not _pair().is_empty():
		_set_flag((_graph.size.y / 2.0 - event.position.y) / _graph_scale())


## Pixels to a km. The patch may slide off the edge; the lines never do.
func _card_scale() -> float:
	return _card.size.y / 44.0


func _graph_scale() -> float:
	return (_graph.size.y - 2.0 * SIDE) / 34.0


func _write(sheet: Control, at: Vector2, said: String, color: Color, middle: bool = false) -> void:
	var font: Font = _said.get_theme_font(&"font")
	var size: int = PhoneZoom.drawn(sheet, _layout.graph_text)
	var wide: float = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	sheet.draw_string(font, at + Vector2(-wide / 2.0 if middle else 0.0, size * 0.36), said, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _paper(sheet: Control) -> void:
	sheet.draw_style_box(ScopeTheme.box(ScopeTheme.ENAMEL_TOP, ScopeTheme.ENAMEL_LIP, 2, 10, 0), Rect2(Vector2.ZERO, sheet.size))


func _draw_card() -> void:
	_paper(_card)
	var row: Dictionary = _row_of(_tab)
	if row.is_empty():
		row = _pair()[0] if not _pair().is_empty() else {}
	var scale: float = _card_scale()
	var slide: float = _slides.get(row.get("k", -1), 0.0)
	var reach: float = UmbraSky.bar_seconds(0.0) * UmbraSky.num("sky/speed_km_s") / 2.0
	var center := Vector2(_card.size.x * 0.42, _card.size.y / 2.0)
	var patch: Vector2 = center - Vector2(0.0, slide * scale)
	_card.draw_circle(patch, reach * scale, Color(ScopeTheme.SHADOW, 0.62), true, -1.0, true)
	_card.draw_arc(patch, reach * scale, 0.0, TAU, 96, ScopeTheme.AMBER, 3.0, true)
	_card.draw_line(patch - Vector2(9, 0), patch + Vector2(9, 0), ScopeTheme.AMBER, 3.0)
	_card.draw_line(patch - Vector2(0, 9), patch + Vector2(0, 9), ScopeTheme.AMBER, 3.0)
	for post: int in POSTS:
		var north: float = UmbraSky._post(post, "north_km")
		var y: float = center.y - north * scale
		_card.draw_line(Vector2(SIDE, y), Vector2(_card.size.x - SIDE, y), Color(ScopeTheme.CARD_INK, 0.55), 2.0)
		_write(_card, Vector2(SIDE, y - 16.0), words(POSTS[post]), ScopeTheme.CARD_INK)
		if row.is_empty():
			continue
		var cut: float = UmbraSky.bar_seconds(north - slide)
		var timed: float = row[POSTS[post]]
		var half: float = UmbraSky.num("sky/speed_km_s") * scale / 2.0
		_card.draw_line(Vector2(center.x - cut * half, y), Vector2(center.x + cut * half, y), ScopeTheme.TEAL, 9.0)
		if timed > 0.0:
			# The measured bar lies under the cut one, with an upright at each end: a shape, not only a color.
			var left := Vector2(center.x - timed * half, y + 13.0)
			var right := Vector2(center.x + timed * half, y + 13.0)
			_card.draw_line(left, right, ScopeTheme.AMBER, 5.0)
			for end: Vector2 in [left, right]:
				_card.draw_line(end - Vector2(0, 8), end + Vector2(0, 8), ScopeTheme.AMBER, 4.0)
		var x: float = _card.size.x * 0.75
		_write(_card, Vector2(x, y - 16.0), words("cut").format({"cut": SP811.number(cut, 1)}), ScopeTheme.CARD_OK)
		_write(_card, Vector2(x, y + 14.0), words("timed").format({"timed": SP811.number(timed, 1)}) if timed > 0.0 else words("untimed"), ScopeTheme.CARD_WARN)
	if not row.is_empty():
		_write(_card, Vector2(SIDE, SIDE + 4.0), words("patch").format({"side": UmbraEdge.side(slide)}), ScopeTheme.CARD_INK)
		_write(_card, Vector2(_card.size.x * 0.75, SIDE + 4.0), words("same" if _matched(row) else "not_same"), ScopeTheme.CARD_OK if _matched(row) else ScopeTheme.CARD_INK_MUTED)


func _draw_graph() -> void:
	_paper(_graph)
	var left: float = 64.0
	var wide: float = (_graph.size.x - left - SIDE) / UmbraCase.PASSES
	var spot: Callable = func(pass_number: float, km: float) -> Vector2:
		return Vector2(left + (pass_number - 0.5) * wide, _graph.size.y / 2.0 - km * _graph_scale())
	_write(_graph, Vector2(SIDE, SIDE + 4.0), words("graph"), ScopeTheme.CARD_INK)
	for km: int in range(-10, 11, 5):
		var y: float = spot.call(1.0, km).y
		_graph.draw_line(Vector2(left, y), Vector2(_graph.size.x - SIDE, y), Color(ScopeTheme.CARD_INK, 0.6 if km == 0 else 0.25), 2.0)
		_write(_graph, Vector2(SIDE, y), SP811.signed(km, 0) if km else "0", ScopeTheme.CARD_INK)
	for number: int in range(1, UmbraCase.PASSES + 1):
		var foot: Vector2 = spot.call(number, -15.0)
		if number == _target:
			_graph.draw_rect(Rect2(foot.x - wide / 2.0 + 2.0, SIDE + 18.0, wide - 4.0, foot.y - SIDE - 4.0), Color(ScopeTheme.TERRA, 0.22))
		_write(_graph, foot, SP811.integer(number), ScopeTheme.CARD_INK, true)
	var pair: Array[Dictionary] = _pair()
	if not pair.is_empty():
		var ends: Array[float] = [pair[0].pass, pair[1].pass, _target]
		var first: float = ends.min()
		var last: float = ends.max()
		_graph.draw_dashed_line(spot.call(first, _along(pair, first)), spot.call(last, _along(pair, last)), ScopeTheme.CARD_OK, 4.0, 10.0)
	for row: Dictionary in _rows:
		if _matched(row):
			_graph.draw_circle(spot.call(row.pass, row.middle), 9.0, ScopeTheme.CARD_OK, true, -1.0, true)
	if _stands() or not pair.is_empty():
		# The flag's foot is the place it stands for.
		var at: Vector2 = spot.call(_target, _flag)
		_graph.draw_circle(at, 5.0, ScopeTheme.CARD_INK, true, -1.0, true)
		_graph.draw_line(at, at - Vector2(0, 40), ScopeTheme.CARD_INK, 3.0)
		_graph.draw_colored_polygon(PackedVector2Array([at - Vector2(0, 40), at + Vector2(28, -31), at - Vector2(0, 22)]), ScopeTheme.TERRA)
