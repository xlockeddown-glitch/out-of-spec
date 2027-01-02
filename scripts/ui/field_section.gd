class_name FieldSection
extends VBoxContainer
## Beside the words of a Field Day quest (slice 1264): a picture to work in, and a row of keys under it that the
## page's own focus goes through as well. Each quest has a section of its own on top of this one.
const ROOM := Vector2(340, 160)
const SKY := Color("#f8dcb4")
const DUST := Color("#dc9460")
const DUST_DARK := Color("#b96f45")
const WOOD := Color("#c98a4b")
const DARK := Color("#7a4d33")
const CREAM := Color("#fff1ca")
const TERRACOTTA := Color("#e0714f")
const GOLD := Color("#ffbf35")
const BLUE := Color("#5ba7cf")
const TEAL := Color("#45b7ad")
const INK := Color("#3a2414")
const SKIN: Array[Color] = [Color("#8a5a3c"), Color("#e8b48c"), Color("#f3cba6"), Color("#b97a52")]
const HAIR: Array[Color] = [Color("#2f2018"), Color("#5a3420"), Color("#d98a3a"), Color("#3b2a22")]

var page: SideCardUI
var _paper := Control.new()
var _keys := HBoxContainer.new()
var _buttons: Array[Button] = []
## Something the player has done here that the farm still has to hear about.
var _outbox: Array[float] = []
var _holding: bool = false


func _ready() -> void:
	add_theme_constant_override(&"separation", 8)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_paper.custom_minimum_size = ROOM
	_paper.clip_contents = true
	_paper.draw.connect(_draw_paper)
	_paper.gui_input.connect(_on_paper)
	add_child(_paper)
	_keys.add_theme_constant_override(&"separation", 8)
	add_child(_keys)
	_make_keys()
	GameState.side_changed.connect(_changed)
	_changed()


func _process(delta: float) -> void:
	tick(delta)
	if not _outbox.is_empty() and page != null and not page._busy and Time.get_ticks_msec() >= page._hold_until:
		_post(_outbox.pop_front())


# --- For each quest's own section ---------------------------------------------------

func quest() -> String:
	return ""


func _make_keys() -> void:
	pass


## The farm has changed.
func _changed() -> void:
	_paper.queue_redraw()


func tick(_delta: float) -> void:
	pass


func _draw_paper() -> void:
	pass


func _on_paper(_event: InputEvent) -> void:
	pass


## The key that works for as long as it is held, or null.
func hold_key() -> Button:
	return null


# --- Keys ---------------------------------------------------------------------------

func row() -> Dictionary:
	return GameState.side_state[quest()]


func stops() -> Array[Control]:
	var out: Array[Control] = []
	for button: Button in _buttons:
		if button.visible:
			out.append(button)
	return out


func add_key(text: String, press: Callable, wide: bool = true) -> Button:
	var button: Button = ScopeTheme.button(PlayerText.glue(text), 19)
	button.custom_minimum_size = Vector2(66, 62)
	if wide:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if press.is_valid():
		button.pressed.connect(press)
	_keys.add_child(button)
	_buttons.append(button)
	return button


func let_hold(button: Button) -> void:
	button.button_down.connect(hold.bind(true))
	button.button_up.connect(hold.bind(false))


func hold(on: bool) -> void:
	_holding = on


## The page presses a key once. A key that is held needs the release as well, so it is caught here first.
func _input(event: InputEvent) -> void:
	var key: Button = hold_key()
	if key == null or event is InputEventMouse or event is InputEventScreenTouch or not event.is_action(&"ui_accept"):
		return
	if event.is_action_released(&"ui_accept"):
		if _holding:
			hold(false)
			get_viewport().set_input_as_handled()
	elif key.has_focus():
		if not event.is_echo():
			hold(true)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		hold(false)


## Tells the farm, as soon as the page is ready for it.
func send(value: float) -> void:
	_outbox.append(value)


func _post(value: float) -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	await page._send(&"side_answer", value)
	# The page moves on to Close after every answer. Here the same key is wanted again.
	if is_inside_tree() and is_instance_valid(focused) and focused.is_visible_in_tree() and focused in page._stops:
		focused.grab_focus()


# --- Drawing ------------------------------------------------------------------------

func sheet(color: Color = SKY) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(10)
	box.border_color = PaperTheme.RUST_INK
	box.set_border_width_all(2)
	_paper.draw_style_box(box, Rect2(Vector2.ZERO, _paper.size))


## A low hill of dust along the bottom, `top` down from the edge.
func dust(top: float) -> void:
	var shape := PackedVector2Array([Vector2(2, _paper.size.y - 3)])
	for i: int in 21:
		var x: float = lerpf(2, _paper.size.x - 2, i / 20.0)
		shape.append(Vector2(x, top + sin(i * 0.9) * 2.0))
	shape.append(Vector2(_paper.size.x - 2, _paper.size.y - 3))
	_paper.draw_colored_polygon(shape, DUST)


func write(at: Vector2, words: String, color: Color = INK, font_size: int = 18, width: float = 100, side: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, back: Color = CREAM) -> void:
	_paper.draw_string_outline(get_theme_default_font(), at, words, side, width, font_size, 7, back)
	_paper.draw_string(get_theme_default_font(), at, words, side, width, font_size, color)


func dot(at: Vector2, radius: float, color: Color) -> void:
	_paper.draw_circle(at, radius, color, true, -1, true)


func line(from: Vector2, to: Vector2, color: Color, thick: float) -> void:
	_paper.draw_line(from, to, color, thick, true)
	dot(from, thick * 0.5, color)
	dot(to, thick * 0.5, color)


func box(rect: Rect2, color: Color, radius: int = 6, turn: float = 0.0) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	_paper.draw_set_transform(rect.get_center(), turn)
	_paper.draw_style_box(style, Rect2(-rect.size * 0.5, rect.size))
	_paper.draw_set_transform(Vector2.ZERO)


func oval(at: Vector2, half: Vector2, color: Color, turn: float = 0.0) -> void:
	_paper.draw_set_transform(at, turn, half / 10.0)
	_paper.draw_circle(Vector2.ZERO, 10.0, color, true, -1, true)
	_paper.draw_set_transform(Vector2.ZERO)


## One of the camp, small and round, with both feet at `at`. Leaning back, or sitting in the dust.
func person(at: Vector2, which: int, shirt: Color, face: float = 1.0, lean: float = 0.0, sits: bool = false, size: float = 1.0) -> void:
	var up := Vector2(0, -1).rotated(lean)
	var hip: Vector2 = at + Vector2(0, -5 if sits else -11) * size
	for side: float in [-1.0, 1.0]:
		var foot: Vector2 = at + Vector2(face * (17 + side * 2), -2) * size if sits else at + Vector2(side * 5, -2) * size
		line(hip + Vector2(side * 3, 0) * size, foot, DARK, 6 * size)
		oval(foot + Vector2(face * 2, 0) * size, Vector2(5.5, 3.5) * size, INK)
	var chest: Vector2 = hip + up * 9 * size
	oval(chest, Vector2(10.5, 13) * size, shirt, lean)
	var head: Vector2 = chest + up * 20 * size
	dot(head - Vector2(face * 1.5, 2.5) * size, 12.5 * size, HAIR[which % 4])
	dot(head + Vector2(face * 1.5, 1.5) * size, 10.5 * size, SKIN[which % 4])
	for eye: float in [-3.0, 4.5]:
		dot(head + Vector2(face * (2 + eye), 1) * size, 1.6 * size, INK)
	oval(head + Vector2(face * 8.5, 4.5) * size, Vector2(2.2, 1.5) * size, Color(TERRACOTTA, 0.5))
	oval(head + Vector2(-face * 1.5, 4.5) * size, Vector2(2.2, 1.5) * size, Color(TERRACOTTA, 0.5))
	if sits:
		dot(head + Vector2(face * 3, 6) * size, 2.0 * size, DARK)
	else:
		_paper.draw_arc(head + Vector2(face * 3, 3.5) * size, 3.0 * size, 0.3, PI - 0.3, 8, DARK, 1.5 * size, true)


## A snail crawling along, with its foot at `at`. `wide` is its whole length.
func snail(at: Vector2, wide: float, turn: float = 0.0, out: float = 1.0, shell: Color = TERRACOTTA) -> void:
	var s: float = wide / 40.0
	_paper.draw_set_transform(at, turn, Vector2(s, s))
	var body := Color("#f0c98e")
	for part: Array in [[-14.0, 3.0], [-7.0, 4.5], [1.0, 5.0], [9.0, 5.0], [14.0 * out, 5.5]]:
		_paper.draw_circle(Vector2(part[0], -part[1]), part[1], body, true, -1, true)
	if out > 0.5:
		_paper.draw_circle(Vector2(16, -11), 6, body, true, -1, true)
		for stalk: float in [13.0, 19.0]:
			_paper.draw_line(Vector2(16, -13), Vector2(stalk + 1, -22), body, 2.5, true)
			_paper.draw_circle(Vector2(stalk + 1, -23), 2.8, Color.WHITE, true, -1, true)
			_paper.draw_circle(Vector2(stalk + 1.8, -23), 1.5, INK, true, -1, true)
		_paper.draw_arc(Vector2(18, -9.5), 2.5, 0.2, PI - 0.4, 8, DARK, 1.3, true)
	_paper.draw_circle(Vector2(-3, -15), 12.5, shell.darkened(0.25), true, -1, true)
	_paper.draw_circle(Vector2(-3, -15), 11, shell, true, -1, true)
	var curl := PackedVector2Array()
	for i: int in 22:
		curl.append(Vector2(-3, -15) + Vector2.from_angle(i * 0.5 + 0.6) * (9.0 - i * 0.4))
	_paper.draw_polyline(curl, CREAM, 2.0, true)
	_paper.draw_set_transform(Vector2.ZERO)
