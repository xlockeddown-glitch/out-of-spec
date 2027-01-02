class_name UmbraStripUI
extends UmbraPage
## The meter rack (slice 563): meters A and B are put out and taken in here, and the strips they
## have written are read. The page never says how much light was lost, or when the next pass comes.

var _interval: float = UmbraMeters.num("look_every_s")

var _chosen_k: int = -1
## The window each day button stands for, and the strips and posts last drawn.
var _slots: Array[int] = []
var _shown: Array = []
var _since_look: float = 0.0
var _wheres: Array[Label] = []
var _graphs: Array[HBoxContainer] = []
var _plots: Array[Plot] = []
var _sides: Array[Label] = []
var _none: Label
var _light: Label
var _title: Label
var _body: BoxContainer
var _scroll: ScrollContainer
var _scroll_key: Button


static func open_for(from: Node) -> bool:
	return GameState.umbra_stage not in ["", "camped"] and _open(UmbraStripUI.new(), from)


func _spot() -> Vector2:
	return UmbraMeters.rack_at()


func _harmless() -> Button:
	return _buttons["name_0"]


static func _post_word(post: int, key: String) -> String:
	return str(DataManager.get_value(UmbraCase.TABLE, "meters/posts", [])[post][key])


## Where a meter stands. B is beside A until the stage is "blinked".
static func _place(post: int) -> String:
	var beside: bool = UmbraMeters.place_of(GameState.umbra_state, post).is_finite()
	return _post_word(UmbraSky.CAMP if beside else post, "place")


## Where a meter is that is handled at its stone, not here.
static func _far_word(post: int, out: bool) -> String:
	var said: String = UmbraStone.line("out_at") if out else line("on_rack")
	return PlayerText.glue(said.format({ "letter": _post_word(post, "meter"), "name": _post_word(post, "place") }))


func _build(column: VBoxContainer) -> void:
	# The phone scrolls the readings inside the paper, with the title and Close in view.
	get_child(0).set_meta(PhoneZoom.OWN_FIT, true)
	var head: HBoxContainer = _row(column, _layout.rack_gap)
	_title = PaperTheme.head(_text(head, line("strips_title"), _layout.title), &"meter", PaperTheme.BLUE)
	# Beside the title: four graphs and a line of their own don't fit at the largest text.
	_button(head, "now", UmbraQuests.line("open"), _now).size_flags_horizontal = Control.SIZE_SHRINK_END
	_light = _text(head, line("axis_light"), _layout.graph_text)
	_light.size_flags_vertical = Control.SIZE_SHRINK_END
	_scroll = ScrollContainer.new()
	_scroll.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.hide()
	column.add_child(_scroll)
	_body = BoxContainer.new()
	_body.add_theme_constant_override(&"separation", _layout.rack_gap)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_body)
	var rack: VBoxContainer = _column(_body)
	rack.size_flags_horizontal = Control.SIZE_FILL
	rack.custom_minimum_size.x = _layout.rack_width
	for post: int in [UmbraSky.CAMP, UmbraSky.EAST]:
		# The name is a stop that does nothing: the focus can rest there.
		var title_key: Button = _button(rack, "name_%d" % post, line("meter").format({ "letter": _post_word(post, "meter") }), func() -> void: pass)
		title_key.flat = true
		title_key.mouse_default_cursor_shape = Control.CURSOR_ARROW
		title_key.add_theme_color_override(&"font_color", PaperTheme.INK)
		for style: String in ["normal", "hover", "pressed", "hover_pressed"]:
			title_key.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		_wheres.append(_text(rack, ""))
		var keys: HBoxContainer = _row(rack)
		_button(keys, "put_%d" % post, line("put_key"), _put.bind(post, true))
		_button(keys, "take_%d" % post, line("take_key"), _put.bind(post, false))
	for post: int in [UmbraSky.NORTH, UmbraSky.SOUTH]:
		_wheres.append(_text(rack, ""))
	var days := GridContainer.new()
	days.columns = _layout.days_across
	rack.add_child(days)
	for slot: int in UmbraCase.MAX_STRIPS:
		_slots.append(-1)
		_button(days, "pass_%d" % slot, "", _choose.bind(slot))
	var graphs: VBoxContainer = _column(_body)
	graphs.add_theme_constant_override(&"separation", int(_layout.graph_gap))
	_none = _text(graphs, line("no_strip"))
	for i: int in UmbraSky.POSTS:
		var row: HBoxContainer = _row(graphs)
		row.custom_minimum_size.y = _layout.graph_height
		_graphs.append(row)
		var plot := Plot.new()
		plot.layout = _layout
		plot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(plot)
		_plots.append(plot)
		var side: Label = _text(row, "", _layout.graph_text)
		side.add_theme_constant_override(&"line_spacing", 0)
		side.size_flags_horizontal = Control.SIZE_FILL
		side.custom_minimum_size.x = _layout.side_width
		_sides.append(side)


func _ready() -> void:
	super()
	var footer := _message.get_parent() as HBoxContainer
	var close_key: Button = _buttons.close
	_buttons.erase("close")
	_scroll_key = _button(footer, "scroll", line("scroll_more"), _scroll_more)
	_scroll_key.custom_minimum_size.y = close_key.custom_minimum_size.y
	_scroll_key.size_flags_horizontal = Control.SIZE_SHRINK_END
	footer.move_child(_scroll_key, close_key.get_index())
	_buttons["close"] = close_key
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	bar.changed.connect(_show_scroll_key)
	bar.value_changed.connect(_show_scroll_key)
	bar.changed.connect(_keep_focus_seen, CONNECT_DEFERRED)
	_show_scroll_key()
	for button: Button in _buttons.values():
		PhoneZoom.over_world(button)
	for label: Node in _panel.find_children("*", "Label", true, false):
		PhoneZoom.over_world(label as Label)


func _fit() -> void:
	super()
	var room: Vector2 = get_viewport().get_visible_rect().size
	var graph_space: float = _layout.graph_height * UmbraSky.POSTS
	var phone: bool = PhoneZoom.is_small() or room.y < graph_space + _layout.answer_height + _layout.inset
	# The words beside a graph are made larger on a phone, so their column is made wider too.
	var side_width: float = _layout.side_width * (PhoneZoom.words_scale(_layout.graph_text) if phone else 1.0)
	for side: Label in _sides:
		side.custom_minimum_size.x = side_width
	var across: float = 2.0 * _layout.rack_width + side_width + _layout.rack_gap
	var stack: bool = phone and room.x - _layout.inset < across
	_body.vertical = stack
	_title.custom_minimum_size.x = 0.0 if stack else float(_layout.rack_width)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL if stack else Control.SIZE_FILL
	if phone:
		_panel.custom_minimum_size = room - Vector2.ONE * float(_layout.inset)
	else:
		_panel.custom_minimum_size.y = 0.0
	var key_height: float = _layout.button_height
	if phone:
		key_height = maxf(key_height, ceilf(PhoneZoom.KEY / maxf(PhoneZoom.TINY, PhoneZoom.pixels())))
	for button: Button in _buttons.values():
		button.custom_minimum_size.y = key_height
	# A wide bar for a finger. The margins, not a minimum size: only those keep the readings clear of it.
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	var track := bar.get_theme_stylebox(&"scroll").duplicate() as StyleBox
	track.content_margin_left = maxf(_layout.inset, PhoneZoom.key_height() / 2.0) / 2.0
	track.content_margin_right = track.content_margin_left
	bar.add_theme_stylebox_override(&"scroll", track)
	for plot: Plot in _plots:
		plot.phone = phone
		plot.queue_redraw()
	if phone != _scroll.visible:
		var focus: Control = get_viewport().gui_get_focus_owner()
		_scroll.visible = phone
		if phone:
			_body.reparent(_scroll, false)
		else:
			var column: Node = _scroll.get_parent()
			_body.reparent(column, false)
			column.move_child(_body, _scroll.get_index() + 1)
		if focus != null and _body.is_ancestor_of(focus):
			focus.grab_focus()
	_show_scroll_key()


## The window or the words changed size under the focus.
func _keep_focus_seen() -> void:
	var focus: Control = get_viewport().gui_get_focus_owner()
	if _scroll.visible and focus != null and _body.is_ancestor_of(focus):
		_scroll.ensure_control_visible(focus)


func _show_scroll_key(_value: float = 0.0) -> void:
	if _scroll_key == null:
		return
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	var show_key: bool = _scroll.visible and bar.max_value > bar.page
	if not show_key and _scroll_key.has_focus():
		_buttons.close.grab_focus()
	_scroll_key.visible = show_key
	_scroll_key.text = line("scroll_top" if _at_end() else "scroll_more")


func _at_end() -> bool:
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	return bar.value + bar.page >= bar.max_value - 1.0


func _scroll_more() -> void:
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	bar.value = 0.0 if _at_end() else bar.value + bar.page - _layout.gap


static func _strips_now() -> Array:
	var state: Dictionary = UmbraMeters.kept(GameState.umbra_state, GameClock.elapsed_days)
	return [state["strips"].duplicate(), state["strip_posts"].duplicate()]


func _now() -> void:
	if _busy or _closing or Time.get_ticks_msec() < _hold_until:
		return
	tree_exited.connect(_hand_on.bind(UmbraNowUI.open_for.bind(UmbraSky.CAMP), get_parent()), CONNECT_DEFERRED)
	close()


func _refresh() -> void:
	_buttons.now.visible = UmbraStone.is_open(GameState)
	for post: int in [UmbraSky.CAMP, UmbraSky.EAST]:
		var out: bool = int(GameState.umbra_state["out"]) & (1 << post) != 0
		var stands: bool = UmbraMeters.place_of(GameState.umbra_state, post).is_finite()
		_wheres[post].text = PlayerText.glue(line("where").format({ "place": _place(post), "state": line("out" if out else "in") })) \
				if stands else _far_word(post, out)
		_off("put_%d" % post, out or not stands)
		_off("take_%d" % post, not out or not stands)
	for post: int in [UmbraSky.NORTH, UmbraSky.SOUTH]:
		_wheres[post].text = _far_word(post, int(GameState.umbra_state["out"]) & (1 << post) != 0)
	_shown = _strips_now()
	var strips: Array = _shown[0]
	if not strips.has(_chosen_k):
		_chosen_k = -1 if strips.is_empty() else int(strips.back())
	# A new strip may push the days along: the focus goes with its day.
	var focus: Control = get_viewport().gui_get_focus_owner()
	var held: int = -1
	for slot: int in _slots.size():
		if focus == _buttons["pass_%d" % slot]:
			held = _slots[slot]
	for slot: int in _slots.size():
		var button: Button = _buttons["pass_%d" % slot]
		button.visible = slot < strips.size()
		_slots[slot] = int(strips[slot]) if button.visible else -1
		if not button.visible:
			continue
		var day: String = line("day").format({ "day": SP811.integer(floori(UmbraSky.middle_h(_slots[slot]) / GameClock.HOURS_PER_DAY) + 1) })
		button.text = line("selected").format({ "name": day }) if _slots[slot] == _chosen_k else day
		if held >= 0 and _slots[slot] == held:
			button.grab_focus()
	_none.visible = strips.is_empty()
	_light.visible = not _none.visible
	_draw_strips()


func _draw_strips() -> void:
	var bits: int = 0 if _chosen_k < 0 else int(_shown[1][_shown[0].find(_chosen_k)])
	var posts: Array[int] = []
	for post: int in UmbraSky.POSTS:
		if bits & (1 << post) != 0:
			posts.append(post)
	# Before "blinked" B stands beside A but writes for the East Stone, 12 s later: times would mislead.
	var timed: bool = UmbraMeters.stage_index(GameState.umbra_state) >= UmbraCase.ORDER.find("blinked")
	for i: int in _graphs.size():
		_graphs[i].visible = i < posts.size()
		if not _graphs[i].visible:
			continue
		var written: Dictionary = UmbraSky.strip(GameState.world_seed, _chosen_k, posts[i])
		var read: Dictionary = UmbraSky.read_strip(written)
		var said := PackedStringArray([line("label").format({ "letter": _post_word(posts[i], "meter"), "place": _place(posts[i]) })])
		var marks: Array[float] = []
		if read.is_empty():
			said.append(line("no_reading"))
		else:
			var step: float = UmbraMeters.num("round_lux")
			for key: String in ["steady", "bottom"]:
				said.append(line("lowest" if key == "bottom" else key).format({ "lux": SP811.integer(roundi(snappedf(read[key], step))) }))
			if timed:
				for key: String in ["down", "up"]:
					marks.append(read[key])
					said.append(line(key).format({ "s": SP811.number(read[key], 1) }))
		_sides[i].text = PlayerText.glue("\n".join(said))
		_plots[i].show_strip(written, marks, timed)


func _choose(slot: int) -> void:
	_chosen_k = _slots[slot]
	_refresh()


func _put(post: int, out: bool) -> void:
	_send(FarmCommands.request.bind(&"umbra_set", [post, out]))


func _process(delta: float) -> void:
	super(delta)
	_since_look += delta
	if _closing or _since_look < _interval:
		return
	_since_look = 0.0
	if _strips_now() != _shown:
		_refresh()
		_settle()


## One strip as a line: lux up the side, and from "blinked" on the meter's seconds along it.
class Plot extends Control:
	var layout: Dictionary
	var phone: bool = false

	var seconds := PackedFloat64Array()
	var lux := PackedFloat64Array()
	var marks: Array[float] = []
	var timed: bool = false


	func show_strip(written: Dictionary, at: Array[float], with_times: bool) -> void:
		seconds = written["s"]
		lux = written["lux"]
		marks = at
		timed = with_times
		queue_redraw()


	func _x(s: float, left: float) -> float:
		return lerpf(left, size.x - layout.edge, (s - seconds[0]) / (seconds[seconds.size() - 1] - seconds[0]))


	func _top() -> float:
		var step: float = UmbraMeters.num("axis_step_lux")
		return ceilf(float(Array(lux).max()) / step) * step


	func words() -> PackedStringArray:
		var labels := PackedStringArray()
		var top: float = _top()
		for share: float in layout.lux_ticks:
			labels.append(UmbraMeters.line("reading").format({ "value": SP811.integer(roundi(top * share)) }))
		if timed:
			labels.append(UmbraMeters.line("axis_seconds"))
			for end: int in [0, seconds.size() - 1]:
				labels.append(UmbraMeters.line("seconds").format({ "s": SP811.number(seconds[end], 1) }))
		return labels


	func _draw() -> void:
		var font: Font = get_theme_default_font()
		var edge: float = layout.edge
		var left: float = layout.left
		var px: int = PhoneZoom.drawn(self, layout.graph_text)
		var bottom: float = size.y - float(layout.seconds_height)
		var labels: PackedStringArray = words()
		if phone:
			bottom = size.y - maxf(layout.seconds_height, font.get_height(px))
			for i: int in layout.lux_ticks.size():
				left = maxf(left, font.get_string_size(labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + edge)
		draw_line(Vector2(left, edge), Vector2(left, bottom), PaperTheme.MUTED, layout.stroke)
		draw_line(Vector2(left, bottom), Vector2(size.x - edge, bottom), PaperTheme.MUTED, layout.stroke)
		var top: float = _top()
		for i: int in layout.lux_ticks.size():
			var share: float = layout.lux_ticks[i]
			# A number is level with its line; the zero stands on the axis, clear of the time below.
			var y: float = lerpf(bottom, edge, share)
			var tick: String = labels[i]
			draw_line(Vector2(left, y), Vector2(size.x - edge, y), Color(PaperTheme.MUTED, layout.grid_alpha), 1.0)
			var baseline: float = y + (font.get_ascent(px) * layout.tick_drop if share > 0.0 else 0.0)
			if phone:
				baseline = maxf(baseline, font.get_ascent(px))
			draw_string(font, Vector2(0, baseline), tick, HORIZONTAL_ALIGNMENT_RIGHT, left - edge, px, PaperTheme.MUTED)
		var points := PackedVector2Array()
		for i: int in lux.size():
			points.append(Vector2(_x(seconds[i], left), lerpf(bottom, edge, lux[i] / top)))
		draw_polyline(points, PaperTheme.RUST_INK, layout.line)
		if not timed:
			return
		var foot: float = size.y - font.get_descent(px)
		# The words for the two ends of the time line. On a phone they are larger, and need more room.
		var width: float = layout.seconds_width
		var between: bool = true
		if phone:
			for label: String in [labels[-2], labels[-1]]:
				width = maxf(width, ceilf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x))
			between = font.get_string_size(labels[-3], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= size.x - edge - left - 2.0 * width
		if between:
			draw_string(font, Vector2(left, foot), labels[-3], HORIZONTAL_ALIGNMENT_CENTER, size.x - edge - left, px, PaperTheme.MUTED)
		for at: float in marks:
			var x: float = _x(at, left)
			draw_dashed_line(Vector2(x, edge), Vector2(x, bottom), PaperTheme.INK)
		for end: int in [0, seconds.size() - 1]:
			var label: String = labels[-2 if end == 0 else -1]
			var pos := Vector2(_x(seconds[end], left) - (0.0 if end == 0 else width), foot)
			draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT if end == 0 else HORIZONTAL_ALIGNMENT_RIGHT, width, px, PaperTheme.MUTED)
