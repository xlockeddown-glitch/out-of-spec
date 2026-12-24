class_name UmbraStripUI
extends UmbraPage
## The meter rack (slice 563): meters A and B are put out and taken in here, and the strips they
## have written are read. The page never says how much light was lost, or when the next pass comes.

const LOOK_EVERY_S: float = 0.5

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


static func open_for(from: Node) -> bool:
	return _open(UmbraStripUI.new(), from)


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


func _build(column: VBoxContainer) -> void:
	_text(column, line("strips_title"), 32)
	var body: HBoxContainer = _row(column, 24)
	var rack: VBoxContainer = _column(body)
	rack.size_flags_horizontal = Control.SIZE_FILL
	rack.custom_minimum_size.x = 430
	for post: int in [UmbraSky.CAMP, UmbraSky.EAST]:
		# The name is a stop that does nothing: the focus can rest there.
		_button(rack, "name_%d" % post, line("meter").format({ "letter": _post_word(post, "meter") }), func() -> void: pass)
		_wheres.append(_text(rack, ""))
		var keys: HBoxContainer = _row(rack)
		_button(keys, "put_%d" % post, line("put_key"), _put.bind(post, true))
		_button(keys, "take_%d" % post, line("take_key"), _put.bind(post, false))
	for post: int in [UmbraSky.NORTH, UmbraSky.SOUTH]:
		_text(rack, line("on_rack").format({ "letter": _post_word(post, "meter") }))
	var days: HBoxContainer = _row(rack, 6)
	for slot: int in UmbraCase.MAX_STRIPS:
		_slots.append(-1)
		_button(days, "pass_%d" % slot, "", _choose.bind(slot))
	var graphs: VBoxContainer = _column(body)
	_none = _text(graphs, line("no_strip"))
	for i: int in UmbraSky.POSTS:
		var row: HBoxContainer = _row(graphs)
		row.custom_minimum_size.y = 140
		_graphs.append(row)
		var plot := Plot.new()
		plot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(plot)
		_plots.append(plot)
		var side: Label = _text(row, "", 20)
		side.size_flags_horizontal = Control.SIZE_FILL
		side.custom_minimum_size.x = 290
		_sides.append(side)


static func _strips_now() -> Array:
	var state: Dictionary = UmbraMeters.kept(GameState.umbra_state, GameClock.elapsed_days)
	return [state["strips"].duplicate(), state["strip_posts"].duplicate()]


func _refresh() -> void:
	for post: int in [UmbraSky.CAMP, UmbraSky.EAST]:
		var out: bool = int(GameState.umbra_state["out"]) & (1 << post) != 0
		var stands: bool = UmbraMeters.place_of(GameState.umbra_state, post).is_finite()
		_wheres[post].text = PlayerText.glue(line("where").format({ "place": _place(post), "state": line("out" if out else "in") }))
		_off("put_%d" % post, out or not stands)
		_off("take_%d" % post, not out or not stands)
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
		var day: String = line("day").format({ "day": SP811.integer(floori(UmbraSky.middle_h(_slots[slot]) / 24.0) + 1) })
		button.text = "> %s <" % day if _slots[slot] == _chosen_k else day
		if held >= 0 and _slots[slot] == held:
			button.grab_focus()
	_none.visible = strips.is_empty()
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
			for key: String in ["steady", "bottom"]:
				said.append(line("lowest" if key == "bottom" else key).format({ "lux": SP811.integer(roundi(read[key] / 10.0) * 10) }))
			if timed:
				for key: String in ["down", "up"]:
					marks.append(read[key])
					said.append(line(key).format({ "s": SP811.number(read[key], 1) }))
		_sides[i].text = PlayerText.glue("\n".join(said))
		_plots[i].show_strip(written, marks, timed, _post_word(posts[i], "meter"))


func _choose(slot: int) -> void:
	_chosen_k = _slots[slot]
	_refresh()


func _put(post: int, out: bool) -> void:
	_send(&"umbra_set", [post, out])


func _process(delta: float) -> void:
	super(delta)
	_since_look += delta
	if _closing or _since_look < LOOK_EVERY_S:
		return
	_since_look = 0.0
	if _strips_now() != _shown:
		_refresh()
		_settle()


## One strip as a line: lux up the side, and from "blinked" on the meter's seconds along it.
class Plot extends Control:
	const LEFT: float = 130.0
	const FONT: int = 18

	var seconds := PackedFloat64Array()
	var lux := PackedFloat64Array()
	var marks: Array[float] = []
	var timed: bool = false
	var letter: String = ""


	func show_strip(written: Dictionary, at: Array[float], with_times: bool, meter: String) -> void:
		seconds = written["s"]
		lux = written["lux"]
		marks = at
		timed = with_times
		letter = meter
		queue_redraw()


	func _x(s: float) -> float:
		return lerpf(LEFT, size.x - 8.0, (s - seconds[0]) / (seconds[seconds.size() - 1] - seconds[0]))


	func _draw() -> void:
		var font: Font = get_theme_default_font()
		var bottom: float = size.y - (24.0 if timed else 8.0)
		draw_line(Vector2(LEFT, 8), Vector2(LEFT, bottom), ScopeTheme.INK_MUTED, 2.0)
		draw_line(Vector2(LEFT, bottom), Vector2(size.x - 8.0, bottom), ScopeTheme.INK_MUTED, 2.0)
		var most: float = 1.0
		for value: float in lux:
			most = maxf(most, value)
		var top: float = ceilf(most / 10000.0) * 10000.0
		for share: float in [0.0, 0.5, 1.0]:
			var y: float = lerpf(bottom, 8.0, share)
			draw_string(font, Vector2(0, y + 6), "%s %s" % [SP811.integer(roundi(top * share)), UmbraMeters.line("lux")],
				HORIZONTAL_ALIGNMENT_RIGHT, LEFT - 8.0, FONT, ScopeTheme.INK_MUTED)
		var points := PackedVector2Array()
		for i: int in lux.size():
			points.append(Vector2(_x(seconds[i]), lerpf(bottom, 8.0, lux[i] / top)))
		draw_polyline(points, ScopeTheme.AMBER, 2.0)
		draw_string(font, Vector2(size.x - 30.0, 24), letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22, ScopeTheme.INK)
		if not timed:
			return
		for at: float in marks:
			draw_dashed_line(Vector2(_x(at), 8), Vector2(_x(at), bottom), ScopeTheme.INK, 1.0)
		for end: int in [0, seconds.size() - 1]:
			draw_string(font, Vector2(_x(seconds[end]) - (0.0 if end == 0 else 80.0), size.y - 4.0), SP811.number(seconds[end], 1) + " s",
				HORIZONTAL_ALIGNMENT_LEFT if end == 0 else HORIZONTAL_ALIGNMENT_RIGHT, 80.0, FONT, ScopeTheme.INK_MUTED)
