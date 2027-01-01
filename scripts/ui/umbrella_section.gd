extends VBoxContainer
## Beside Nettie's words (slice 1131): the dust meter's paper strip. On it are the night by itself, or the
## whole day with the two marks, which are dragged with a mouse or a finger, or moved with the keys below.
## The marks here are only this player's until the day is replayed with them.
const ROOM := Vector2(330, 132)
## Narrower beside the number keys, so that a phone has room for the words.
const NIGHT_WIDE: float = 236.0
const NIGHT_TOP: int = 32
const NIGHT_LOW: int = 8
const LEFT: float = 34.0
const RIGHT: float = 8.0
const ABOVE: float = 8.0
const BELOW: float = 34.0

var marks: Vector2i
var _paper := Control.new()
var _keys := HBoxContainer.new()
var _names: Array[Label] = []
var _buttons: Array[Button] = []
## Which mark is being dragged, 0 to open and 1 to shut, or -1.
var _held: int = -1


func _ready() -> void:
	add_theme_constant_override(&"separation", 6)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_paper.custom_minimum_size = ROOM
	_paper.draw.connect(_draw_paper)
	_paper.gui_input.connect(_on_paper)
	add_child(_paper)
	add_child(_keys)
	_keys.add_theme_constant_override(&"separation", 12)
	for which: int in 2:
		var side := VBoxContainer.new()
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.add_theme_constant_override(&"separation", 2)
		_keys.add_child(side)
		var label := ScopeTheme.label("", TryoutCornerProps.CORAL.lightened(0.2) if which == 0 else ScopeTheme.TEAL, 20)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		side.add_child(label)
		_names.append(label)
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override(&"separation", 8)
		side.add_child(pair)
		for way: int in [-1, 1]:
			var button: Button = ScopeTheme.button("−" if way < 0 else "+", 26)
			button.custom_minimum_size = Vector2(70, 62)
			button.pressed.connect(move.bind(which, way))
			pair.add_child(button)
			_buttons.append(button)
	marks = UmbrellaQuest.marks_of(_row().value if _row().stage == "marks" else 0.0)
	GameState.side_changed.connect(_look)
	_look()


static func tint(which: int) -> Color:
	return TryoutCornerProps.CORAL.darkened(0.15) if which == 0 else TryoutCornerProps.TEAL_DARK


func _row() -> Dictionary:
	return UmbrellaQuest.row_of(GameState)


## Keys the page's own focus goes through as well.
func stops() -> Array[Control]:
	var out: Array[Control] = []
	if _row().stage == "marks":
		out.assign(_buttons)
	return out


## The answer these marks are.
func value() -> float:
	return UmbrellaQuest.value_of(marks)


## Mark `which` one hole up or down. The other one gives way, so the one to shut at is never above.
func move(which: int, way: int) -> void:
	_set_mark(which, marks[which] + way * int(UmbrellaQuest.tune().step))


func _set_mark(which: int, to: int) -> void:
	var step: int = UmbrellaQuest.tune().step
	var next: Vector2i = marks
	next[which] = clampi(roundi(float(to) / step) * step, step if which == 0 else 0, UmbrellaQuest.TOP - step)
	next[1 - which] = mini(next[1], next[0]) if which == 0 else maxi(next[0], next[1])
	if UmbrellaQuest.can_set(next):
		marks = next
	_look()


func _look() -> void:
	_keys.visible = _row().stage == "marks"
	_paper.custom_minimum_size.x = NIGHT_WIDE if _row().stage == "shake" else ROOM.x
	_names[0].text = UmbrellaQuest.line("opens", {"n": SP811.integer(marks.x)})
	_names[1].text = UmbrellaQuest.line("shuts", {"n": SP811.integer(marks.y)})
	_paper.mouse_default_cursor_shape = Control.CURSOR_VSIZE if _keys.visible else Control.CURSOR_ARROW
	_paper.queue_redraw()


# --- Dragging ---------------------------------------------------------------------

func _on_paper(event: InputEvent) -> void:
	if _row().stage != "marks":
		return
	var press := event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT:
		_held = -1
		if press.pressed:
			var at: float = level_at(press.position.y)
			_held = 0 if absf(at - marks.x) < absf(at - marks.y) or (marks.x == marks.y and at >= marks.x) else 1
			_set_mark(_held, roundi(at))
		_paper.accept_event()
	elif event is InputEventMouseMotion and _held >= 0:
		_set_mark(_held, roundi(level_at(event.position.y)))
		_paper.accept_event()


## The reading at height `y` of the whole day's strip, and back.
func level_at(y: float) -> float:
	return clampf(remap(y, _bottom(), ABOVE, 0, UmbrellaQuest.TOP), 0, UmbrellaQuest.TOP)


func height_of(level: float) -> float:
	return remap(level, 0, UmbrellaQuest.TOP, _bottom(), ABOVE)


func _bottom() -> float:
	return _paper.size.y - BELOW


# --- Drawing ----------------------------------------------------------------------

func _draw_paper() -> void:
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = TryoutCornerProps.PAPER
	sheet.set_corner_radius_all(8)
	sheet.border_color = ScopeTheme.AMBER
	sheet.set_border_width_all(2)
	_paper.draw_style_box(sheet, Rect2(Vector2.ZERO, _paper.size))
	match _row().stage:
		"", "strip":
			_draw_umbrellas()
		"shake":
			_draw_night()
		_:
			_draw_day()


func _write(at: Vector2, words: String, color: Color, font_size: int = 15, width: float = 30, side: HorizontalAlignment = HORIZONTAL_ALIGNMENT_RIGHT) -> void:
	_paper.draw_string_outline(get_theme_default_font(), at, words, side, width, font_size, 7, TryoutCornerProps.PAPER)
	_paper.draw_string(get_theme_default_font(), at, words, side, width, font_size, color)


func _draw_line_of(from_h: float, to_h: float, low: float, top: float) -> void:
	var line := PackedVector2Array()
	for i: int in UmbrellaQuest.READINGS:
		var hour: float = UmbrellaQuest.hour_of(i)
		if hour >= from_h and hour <= to_h:
			line.append(Vector2(remap(hour, from_h, to_h, LEFT, _paper.size.x - RIGHT), remap(UmbrellaQuest.strip()[i], low, top, _bottom(), ABOVE)))
	_paper.draw_polyline(line, TryoutCornerProps.INK, 1.6, true)


func _draw_hours(from_h: float, to_h: float, every: int) -> void:
	for hour: int in range(ceili(from_h), int(to_h) + 1, every):
		var x: float = remap(hour, from_h, to_h, LEFT, _paper.size.x - RIGHT)
		_paper.draw_line(Vector2(x, ABOVE), Vector2(x, _bottom()), Color(ScopeTheme.AMBER, 0.35), 1)
		if hour < GameClock.HOURS_PER_DAY:
			_write(Vector2(clampf(x - 29, 0, _paper.size.x - 60), _paper.size.y - 5), CoffeeTruck.clock_text(hour), ScopeTheme.CARD_INK, 18, 58, HORIZONTAL_ALIGNMENT_CENTER)


## Midnight to six, drawn large, with a line at the lowest and the highest reading.
func _draw_night() -> void:
	_draw_hours(0, 6, 2)
	var night: Vector2i = UmbrellaQuest.night()
	for which: int in 2:
		var y: float = remap(night[1 - which], NIGHT_LOW, NIGHT_TOP, _bottom(), ABOVE)
		_paper.draw_dashed_line(Vector2(LEFT, y), Vector2(_paper.size.x - RIGHT, y), tint(which), 2, 7)
		_write(Vector2(0, y + 6), SP811.integer(night[1 - which]), tint(which), 20)
	_draw_line_of(0, 6, NIGHT_LOW, NIGHT_TOP)


## The whole day, the marks, and a bar under it for the time the umbrellas are open.
func _draw_day() -> void:
	_draw_hours(0, 24, 6)
	for level: int in [0, 40, 80]:
		_write(Vector2(0, maxf(height_of(level) + 6, 20)), SP811.integer(level), ScopeTheme.CARD_INK, 18)
	_draw_line_of(0, 24, 0, UmbrellaQuest.TOP)
	var mine: bool = _row().stage == "marks"
	var shown: Vector2i = marks if mine else UmbrellaQuest.marks_of(_row().value)
	for which: int in [1, 0]:
		var y: float = height_of(shown[which])
		_paper.draw_line(Vector2(LEFT, y), Vector2(_paper.size.x - RIGHT, y), tint(which), 3, true)
		_write(Vector2(LEFT + 3, y + (-4 if which == 0 else 17)), ["open", "shut"][which], tint(which), 18, 50, HORIZONTAL_ALIGNMENT_LEFT)
		_paper.draw_circle(Vector2(_paper.size.x - RIGHT - 7, y + (-5 if which == 0 else 5)), 7, tint(which), true, -1, true)
	# What the last replay did. Before the first, that is a day with Tibby's one mark.
	var from: float = -1.0
	var bar := Rect2(0, _bottom() + 4, 0, 10)
	_paper.draw_rect(Rect2(LEFT, bar.position.y, _paper.size.x - RIGHT - LEFT, 10), Color(ScopeTheme.AMBER, 0.25))
	for turn: Vector2i in UmbrellaQuest.replay(UmbrellaQuest.marks_of(_row().value)) + ([Vector2i(UmbrellaQuest.READINGS, 0)] as Array[Vector2i]):
		var x: float = remap(turn.x, 0, UmbrellaQuest.READINGS, LEFT, _paper.size.x - RIGHT)
		if turn.y == 1:
			from = x
		elif from >= 0.0:
			_paper.draw_rect(Rect2(from, bar.position.y, maxf(x - from, 1.0), 10), tint(0))
			from = -1.0


## Three umbrellas: one open, one shutting and one shut.
func _draw_umbrellas() -> void:
	for i: int in 3:
		var at := Vector2(_paper.size.x * (i + 0.5) / 3.0, 22)
		var half: float = [44.0, 26.0, 9.0][i]
		var deep: float = [26.0, 42.0, 62.0][i]
		_paper.draw_line(at, at + Vector2(0, 92), TryoutCornerProps.WOOD_DARK, 4, true)
		for part: int in 4:
			var a: float = lerpf(-half, half, part / 4.0)
			var b: float = lerpf(-half, half, (part + 1) / 4.0)
			_paper.draw_colored_polygon(PackedVector2Array([at, at + Vector2(a, deep), at + Vector2((a + b) * 0.5, deep - 4), at + Vector2(b, deep)]), SquareUmbrellas.CLOTH[i] if part % 2 else TryoutCornerProps.CREAM)
		_paper.draw_circle(at, 4, TryoutCornerProps.GOLD, true, -1, true)
		_paper.draw_line(at + Vector2(-20, 92), at + Vector2(20, 92), TryoutCornerProps.WOOD, 5, true)
