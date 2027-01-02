class_name UmbraNowUI
extends UmbraPage
## One phone, the shared marks, and the rack's four clocks. Drawing sizes are [PLACEHOLDER].

var _post: int
var _gauge: Control
var _dials: Control
var _watch: Label
var _day: Label
var _notes: Label
var _places: Dictionary[int, Label] = {}
var _next: int = -1
var _pending: int = -1
var _up: bool = false
var _drop: float = 0.0
var _check: float = 0.0
var _sounds := UmbraSounds.new()
## The marks and the match when last looked at: empty on a page just opened.
var _heard: Array = []
var _heard_match: bool = false


static func open_for(from: Node, post: int) -> bool:
	var page := UmbraNowUI.new()
	page._post = post
	return _open(page, from)


func _reach() -> String:
	var who: String = GameState.local_player_id
	if not UmbraStone.is_open(GameState) or CoopWalkers.is_riding(who):
		return line("on_foot")
	if _post == UmbraSky.CAMP and not CoopWalkers.is_in_area(who):
		return UmbraMeters.reach_problem(GameState, who, UmbraMeters.rack_at())
	if UmbraStone.ID.has(_post) and CoopWalkers.is_in_area(who, UmbraStone.id_of(_post)):
		if UmbraQuests.at_card(CoopWalkers.spot(CoopWalkers.in_area[who].pose), _post):
			return ""
	return line("too_far")


func _harmless() -> Button:
	return _buttons.post


func _build(column: VBoxContainer) -> void:
	GameState.farm_loaded.connect(close)
	add_child(_sounds)
	_hold_until = Time.get_ticks_msec() + HOLD_MS
	var head: HBoxContainer = _row(column)
	_button(head, "post", UmbraStone.word(_post, "place"), func() -> void: pass).flat = true
	_watch = _text(head, "", _layout.text, PaperTheme.RUST_INK)
	_text(column, UmbraQuests.line("guide"))
	var row: HBoxContainer = _row(column)
	var ten: Label = _text(row, UmbraQuests.line("ten"))
	ten.autowrap_mode = TextServer.AUTOWRAP_OFF
	ten.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_gauge = _canvas(row, "gauge_height", _needle)
	var now: Button = _button(column, "now", "", _press)
	now.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	now.custom_minimum_size.y = _layout.button_height * 1.4
	now.add_theme_font_size_override(&"font_size", _layout.title)
	var body: HBoxContainer = _row(column, _layout.rack_gap)
	var map: VBoxContainer = _column(body)
	map.size_flags_stretch_ratio = 1.6
	_day = _text(map, "")
	_place(map, UmbraSky.NORTH)
	var across: HBoxContainer = _row(map)
	_place(across, UmbraSky.CAMP)
	_place(across, UmbraSky.EAST)
	_place(map, UmbraSky.SOUTH)
	if _post == UmbraSky.CAMP:
		var rack: VBoxContainer = _column(body)
		_button(rack, "match", UmbraQuests.line("poncho"), _match)
		_dials = _canvas(rack, "dial_height", _clocks)
		_dials.clip_contents = true
		_notes = _text(rack, "")
		# A friend can drop the poncho while our thumb is over NOW.
		_notes.custom_minimum_size.y = 3 * _notes.get_line_height() + 2 * _notes.get_theme_constant(&"line_spacing")


func _canvas(parent: Control, key: String, paint: Callable) -> Control:
	var canvas := Control.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.custom_minimum_size.y = UmbraCase.num("line_test/" + key)
	canvas.draw.connect(paint)
	parent.add_child(canvas)
	return canvas


func _place(parent: Control, post: int) -> void:
	var label: Label = _text(parent, "", _layout.graph_text)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_places[post] = label


func _process(delta: float) -> void:
	super(delta)
	if _closing:
		return
	_gauge.queue_redraw()
	_check -= delta
	if _check <= 0.0:
		_check = UmbraMeters.num("look_every_s")
		_changed()
	if _drop > 0.0:
		_drop = maxf(0.0, _drop - delta)
		_dials.queue_redraw()


func _refresh() -> void:
	if not UmbraStone.is_open(GameState):
		close()
		return
	var state: Dictionary = GameState.umbra_state
	_hear(state)
	var days: float = GameClock.elapsed_days
	_next = UmbraMeters._nearest(days)
	while _next <= UmbraCase.MAX_K and (not UmbraSky.pass_of(_next) or UmbraPass._seconds_from(_next, days) > UmbraCase.MAX_PRESS_S):
		_next += 1
	var hour: int = roundi(UmbraSky.middle_h(_next) + GameClock.DAY_START_HOUR)
	_watch.text = UmbraQuests.line("watch").format({"day": _date(_next), "hour": "%02d" % (hour % 24)})
	var current: bool = UmbraPass._seconds_from(_next, days) >= -UmbraCase.MAX_PRESS_S
	var k: int = _next if current else state.now_pass
	_day.text = UmbraQuests.line("marks").format({"day": _date(k if k >= 0 else _next)})
	var marks: Array = state.now if k == state.now_pass else UmbraCase.clean().now
	for post: int in _places:
		var down: float = marks[2 * post]
		var up: float = marks[2 * post + 1]
		var count: int = int(down != UmbraCase.EMPTY) + int(up != UmbraCase.EMPTY)
		var shape: String = UmbraQuests.line(["waiting", "half", "done"][count])
		_places[post].text = "%s   %s\n%s     %s" % [UmbraStone.word(post, "place"), shape, _time(down), _time(up)]
		_places[post].add_theme_color_override(&"font_color", [PaperTheme.MUTED, PaperTheme.WARN, PaperTheme.TEAL_INK][count])
	var i: int = 2 * _post
	_up = current and marks[i] != UmbraCase.EMPTY
	if _pending != _next or (_up and state.now_owner[_post] == GameState.local_player_id):
		_pending = -1
	_buttons.now.text = UmbraQuests.line("rise" if _up else "fall")
	_off("now", _pending >= 0 or (current and (marks[i + 1] != UmbraCase.EMPTY or (_up and state.now_owner[_post] != GameState.local_player_id))))
	if _post == UmbraSky.CAMP:
		_notes.text = _differences() if state.matched else UmbraQuests.line("invite")
		_dials.queue_redraw()


## A friend's press and drop arrive with the state, so everyone on this page hears them.
func _hear(state: Dictionary) -> void:
	if not _heard.is_empty():
		for i: int in state.now.size():
			if state.now[i] != UmbraCase.EMPTY and state.now[i] != _heard[i]:
				_sounds.ask(StringName("now_%d" % (i >> 1)))
		if _post == UmbraSky.CAMP and state.matched and not _heard_match:  # only this page draws the drop
			_sounds.ask(&"poncho")
			_drop = UmbraCase.num("line_test/drop_s")
	_heard = state.now.duplicate()
	_heard_match = state.matched


func _date(k: int) -> String:
	return SP811.integer(floori(UmbraMeters._middle(k)) + 1)


func _time(seconds: float) -> String:
	return "…" if seconds == UmbraCase.EMPTY else line("seconds").format({"s": SP811.number(seconds)})


func _press() -> void:
	var at: float = GameClock.elapsed_days
	_send(_stamp.bind(_up, at))


func _stamp(up: bool, at: float) -> Dictionary:
	var answer: Dictionary = await FarmCommands.request(&"umbra_now", [up, at])
	if answer.get("ok", false) and not up:
		_pending = UmbraMeters._nearest(at)
	return answer


func _match() -> void:
	_send(_compare)


func _compare() -> Dictionary:
	var answer: Dictionary = await FarmCommands.request(&"umbra_match")
	if answer.get("ok", false):
		_drop = UmbraCase.num("line_test/drop_s")
	return answer


func _differences() -> String:
	var readings := PackedStringArray()
	var offsets: Array[float] = UmbraSky.clock_offsets()
	for post: int in UmbraSky.POSTS:
		var value: String = SP811.number(offsets[post], 1) if post == 0 else SP811.signed(offsets[post], 1)
		readings.append(UmbraQuests.line("record").format({"meter": UmbraStone.word(post, "meter"), "time": value}))
	return "%s\n%s      %s\n%s      %s" % [UmbraQuests.line("clocks"), readings[0], readings[1], readings[2], readings[3]]


func _needle() -> void:
	var size: Vector2 = _gauge.size
	var light: float = UmbraPass.share(GameClock.elapsed_days, _post)
	var y: float = size.y * (0.05 + 2.5 * (1.0 - light))
	var mark: float = size.y * (0.05 + 2.5 * (1.0 - UmbraSky.num("meters/mark_share")))
	_gauge.draw_rect(Rect2(Vector2.ZERO, size), ScopeTheme.GLASS_DEEP)
	_gauge.draw_line(Vector2(0, mark), Vector2(size.x, mark), ScopeTheme.AMBER, 4.0)
	_gauge.draw_line(Vector2(size.x * 0.1, y), Vector2(size.x * 0.9, y), ScopeTheme.TEAL, 6.0)


func _clocks() -> void:
	var size: Vector2 = _dials.size
	for post: int in UmbraSky.POSTS:
		var center: Vector2 = Vector2(size.x * (post + 0.5) / UmbraSky.POSTS, size.y * 0.55)
		_dials.draw_circle(center, 26.0, ScopeTheme.ENAMEL_TOP, true, -1.0, true)
		var hand: Vector2 = Vector2.UP
		if GameState.umbra_state.matched:
			hand = hand.rotated(UmbraSky.clock_offsets()[post] * TAU / 60.0)
		_dials.draw_line(center, center + hand * 20.0, ScopeTheme.CARD_INK, 3.0, true)
	if _drop > 0.0:
		var y: float = size.y * (1.0 - _drop / UmbraCase.num("line_test/drop_s"))
		_dials.draw_colored_polygon(PackedVector2Array([Vector2(0, y), Vector2(size.x * 0.42, y - 32),
			Vector2(size.x * 0.5, y - 48), Vector2(size.x * 0.58, y - 32), Vector2(size.x, y),
			Vector2(size.x * 0.5, y + 6)]), ScopeTheme.TERRA)
