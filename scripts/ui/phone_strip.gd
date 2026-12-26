extends VBoxContainer
## A corner of the case and two reusable slips below it. Only the case takes clicks.

signal opened
const SECONDS: float = 5.0 # [PLACEHOLDER]
var face := PanelContainer.new()
var rows := VBoxContainer.new()
var heading := ScopeTheme.label("", ScopeTheme.CARD_INK, 18)
var step := ScopeTheme.label("", ScopeTheme.CARD_INK, 17)
var job := ScopeTheme.label("", ScopeTheme.CARD_INK, 16)
var warning := ScopeTheme.label("", ScopeTheme.CARD_ALERT, 16)
var choice := ScopeTheme.label("", ScopeTheme.CARD_INK_MUTED, 16)
var slips: Array[Label] = []
var missed: int = 0
var _clock: String
var _lines: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_TOP_RIGHT)
	offset_right = -10
	offset_left = -390
	offset_top = 10
	grow_vertical = GROW_DIRECTION_END
	face.add_theme_stylebox_override("panel", ScopeTheme.chip_box(ScopeTheme.TERRA, ScopeTheme.ENAMEL_TOP))
	face.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	face.gui_input.connect(_click)
	add_child(face)
	face.add_child(rows)
	rows.mouse_filter = MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 1)
	for label: Label in [heading, step, job, warning, choice]:
		rows.add_child(label)
		label.max_lines_visible = 1 if label == job else 2
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = MOUSE_FILTER_IGNORE
	for i: int in 2:
		var slip := ScopeTheme.label("", ScopeTheme.INK, 17)
		slip.add_theme_stylebox_override("normal", ScopeTheme.chip_box(ScopeTheme.GLASS_LINE))
		slip.max_lines_visible = 4
		slip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		slip.mouse_filter = MOUSE_FILTER_IGNORE
		slips.append(slip)
		add_child(slip)
	clear()


func _click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		face.accept_event()
		opened.emit()


## Where the case and any slips are, so a label in the world can keep clear of them.
func corner_rect() -> Rect2:
	if not is_visible_in_tree():
		return Rect2()
	var area: Rect2 = face.get_global_rect()
	for slip: Label in slips:
		if slip.visible:
			area = area.merge(slip.get_global_rect())
	return area


## The jobs already taken have a line of their own, so a long pinned step cannot push them out.
func tell(time: String, next: String, alert: String, offers: String, taken: String = "") -> void:
	if time == _clock and next == step.text and alert == warning.text and offers == choice.text and taken == job.text:
		return
	_clock = time
	_name_clock()
	step.text = next
	step.visible = next != ""
	job.text = taken
	job.visible = taken != ""
	warning.text = alert
	warning.visible = alert != ""
	choice.text = offers
	choice.visible = offers != ""


func _name_clock() -> void:
	heading.text = _clock + ("   +%d in log" % missed if missed else "")


func clear() -> void:
	_lines.clear()
	missed = 0
	_draw_slips()


func post(line: String, urgent: bool) -> void:
	for entry: Dictionary in _lines:
		if entry.text == line:
			# The same words again: they stay up the full time, and keep any urgency.
			entry.left = SECONDS
			entry.urgent = entry.urgent or urgent
			_draw_slips()
			return
	_lines.push_front({"text": line, "urgent": urgent, "left": SECONDS, "seen": false})
	if _lines.size() > 2:
		# Two urgent slips stay up: a plain line that arrives behind them is not shown, and
		# is counted in "+N in log". With an older plain slip, that one goes instead.
		var drop: int = 2
		while drop >= 0 and _lines[drop].urgent:
			drop -= 1
		var lost: Dictionary = _lines.pop_at(drop if drop >= 0 else 2)
		if not lost.seen:
			missed += 1
	_draw_slips()


func _draw_slips() -> void:
	_name_clock()
	for i: int in slips.size():
		slips[i].visible = i < _lines.size()
		if slips[i].visible:
			slips[i].text = _lines[i].text
			slips[i].add_theme_color_override("font_color", ScopeTheme.AMBER if _lines[i].urgent else ScopeTheme.INK)
	set_process(not _lines.is_empty())


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	for i: int in range(_lines.size() - 1, -1, -1):
		_lines[i].seen = true
		_lines[i].left -= delta
		if _lines[i].left <= 0:
			_lines.remove_at(i)
			_draw_slips()
