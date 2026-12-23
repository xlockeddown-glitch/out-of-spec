class_name CurioWheels
extends HBoxContainer
## One physical stop per wheel. The point never moves. A typed number starts fresh,
## but turning a wheel or moving to a digit lets you edit just that place.

const WHOLE := { CurioCase.THERMOMETER: 2, CurioCase.SCALE: 1, CurioCase.CLOCK: 3, CurioCase.NOISEMAKER: 3 }
const SIZE := Vector2(58, 112)

var keys: Array[Button] = []
var _first: int
var _point: int
var _typed := ""
var _typed_sign := "+"
var _editing := false


func _init(shown: Dictionary) -> void:
	add_theme_constant_override(&"separation", 9)
	var places: int = shown.decimals
	if shown.has("signed_whole"):  # A pair of seconds counters in the Quills' galley.
		_first = 1
		_point = _first + int(shown.signed_whole)
	else:
		_first = int(shown.kind in [CurioCase.SCALE, CurioCase.CLOCK])
		_point = _first + WHOLE[shown.kind]
		places += int(shown.kind == CurioCase.SCALE)
	for i: int in _point + places:
		if i == _point:
			var point := ScopeTheme.label(".", ScopeTheme.INK, 50)
			point.add_theme_font_override(&"font", ScopeTheme.display_font())
			point.autowrap_mode = TextServer.AUTOWRAP_OFF
			point.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			add_child(point)
		var wheel := ScopeTheme.button("+" if i < _first else SP811.number(0, 0), 50)
		wheel.custom_minimum_size = SIZE
		wheel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		wheel.set_meta(&"station_key", "wheel_%d" % i)
		for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
			var face := ScopeTheme.ENAMEL_TOP if state == &"normal" else ScopeTheme.ENAMEL_INSET
			wheel.add_theme_stylebox_override(state, ScopeTheme.box(face, ScopeTheme.ENAMEL_LIP, 3, 7, 3))
		wheel.draw.connect(_chevrons.bind(wheel))
		wheel.gui_input.connect(_mouse.bind(wheel))
		keys.append(wheel)
		add_child(wheel)


func _chevrons(wheel: Button) -> void:
	for way: int in [-1, 1]:
		var at := wheel.size / 2 + Vector2(0, way * 37)
		wheel.draw_polyline(PackedVector2Array([at + Vector2(-8, 0), at + Vector2(0, way * 6),
				at + Vector2(8, 0)]), ScopeTheme.CARD_INK_MUTED, 3, true)


func answer() -> float:
	var value := 0
	for i: int in range(_first, keys.size()):
		value = 10 * value + int(keys[i].text)
	return (-value if keys[0].text == SP811.MINUS else value) / pow(10, keys.size() - _point)


func _mouse(event: InputEvent, wheel: Button) -> void:
	var click := event as InputEventMouseButton
	if wheel.disabled or click == null or not click.pressed:
		return
	match click.button_index:
		MOUSE_BUTTON_LEFT:
			turn(wheel, 1 if click.position.y < wheel.size.y / 2 else -1)
		MOUSE_BUTTON_WHEEL_UP:
			turn(wheel, 1)
		MOUSE_BUTTON_WHEEL_DOWN:
			turn(wheel, -1)
		_:
			return
	wheel.grab_focus()
	wheel.accept_event()


func turn(wheel: Button, step: int) -> void:
	_editing = true
	if keys.find(wheel) < _first:
		wheel.text = SP811.MINUS if wheel.text == "+" else "+"
	else:
		wheel.text = SP811.number(posmod(int(wheel.text) + step, 10), 0)


func moved() -> void:
	_editing = true


func retry() -> void:
	_editing = false
	_typed = ""
	_typed_sign = "+"


func type_key(event: InputEventKey, focused: Button) -> bool:
	if not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return false
	var code: int = event.keycode
	if code >= KEY_KP_0 and code <= KEY_KP_9:
		code = KEY_0 + code - KEY_KP_0
	elif event.unicode >= KEY_0 and event.unicode <= KEY_9:
		code = event.unicode
	elif event.unicode == 43:
		code = KEY_PLUS
	elif event.unicode == 45:
		code = KEY_MINUS
	elif event.unicode in [44, 46]:
		code = KEY_PERIOD
	# Typing from PROVE IT begins a new number, just as typing after a hint does.
	if focused not in keys and (code >= KEY_0 and code <= KEY_9 or code in [KEY_MINUS, KEY_KP_SUBTRACT, KEY_PLUS, KEY_KP_ADD, KEY_PERIOD, KEY_KP_PERIOD]):
		retry()
	if code in [KEY_MINUS, KEY_KP_SUBTRACT, KEY_PLUS, KEY_KP_ADD]:
		if _first == 1:
			_typed_sign = SP811.MINUS if code in [KEY_MINUS, KEY_KP_SUBTRACT] else "+"
			keys[0].text = _typed_sign
			keys[_first].grab_focus()
		return true
	if code in [KEY_PERIOD, KEY_KP_PERIOD]:
		if not _editing and _typed == "":
			_clear_digits()
		_editing = true
		keys[_point].grab_focus()
		return true
	if code < KEY_0 or code > KEY_9:
		return false
	var digit := SP811.number(code - KEY_0, 0)
	var next: int
	if not _editing:
		# Right-align a short whole part, e.g. typing 7.2 on a 000.0 dial.
		if _typed == "":
			_clear_digits()
		_typed += digit
		for i: int in _typed.length():
			keys[_point - _typed.length() + i].text = _typed[i]
		next = _first + _typed.length()
		_editing = next == _point
	else:
		var index := maxi(keys.find(focused), _first)
		keys[index].text = digit
		next = mini(index + 1, keys.size() - 1)
	keys[next].grab_focus()
	return true


func _clear_digits() -> void:
	if _first == 1:
		keys[0].text = _typed_sign
	for i: int in range(_first, keys.size()):
		keys[i].text = SP811.number(0, 0)
