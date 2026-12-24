class_name UmbraMeterUI
extends UmbraPage
## The eleven eclipse viewers at the Sun card (slice 563): meter A reads the light behind each, and
## the player marks it. The meter's cap shows its stray light. The page never takes that off a
## reading or shows which viewers pass: that is the question.

## Which viewer is before the meter, and whether its cap is on, belong to this screen alone.
var _chosen: int = 0
var _cap: bool = false
var _up: bool = false
var _which: Label
var _reading: Label
var _status: Label


static func open_for(from: Node) -> bool:
	return _open(UmbraMeterUI.new(), from)


func _spot() -> Vector2:
	return UmbraMeters.card_at()


func _harmless() -> Button:
	return _buttons["viewer_%d" % _chosen]


func _build(column: VBoxContainer) -> void:
	_text(column, line("viewers_title"), 32)
	var viewers: HBoxContainer = _row(column, 6)
	for i: int in UmbraCase.VIEWERS:
		_button(viewers, "viewer_%d" % i, "", _choose.bind(i))
	var body: HBoxContainer = _row(column, 32)
	var meter: VBoxContainer = _column(body)
	_which = _text(meter, "")
	_reading = _text(meter, "", 56)
	_reading.custom_minimum_size.y = 90
	var caps: HBoxContainer = _row(meter)
	_button(caps, "cap_on", line("cap_on"), _put_cap.bind(true))
	_button(caps, "cap_off", line("cap_off"), _put_cap.bind(false))
	var card: VBoxContainer = _column(body)
	_text(card, line("card_safe").format({ "lux": SP811.number(UmbraCase.num("viewers/safe_lux"), 1) }), SMALL, ScopeTheme.AMBER)
	_text(card, line("card_cap"))
	var keys: HBoxContainer = _row(column)
	_button(keys, "safe", line("safe_key"), _mark.bind(true))
	_button(keys, "unsafe", line("unsafe_key"), _mark.bind(false))
	_status = _text(column, "")
	_status.custom_minimum_size.y = 32


func _refresh() -> void:
	var marks: Array[int] = UmbraMeters.marks(GameState.umbra_state)
	for i: int in UmbraCase.VIEWERS:
		var number: String = SP811.integer(i + 1)
		# Angle marks, not a color, say which one is before the meter.
		_buttons["viewer_%d" % i].text = "%s\n%s\n%s" % ["> %s <" % number if i == _chosen else number,
			line("shape_%d" % marks[i]), line("mark_%d" % marks[i])]
	_which.text = PlayerText.glue(line("chosen").format({ "n": SP811.integer(_chosen + 1) }))
	_up = UmbraMeters.sun_up()
	var lux: float = UmbraCase.num("viewers/cap_lux") if _cap else UmbraCase.viewer_lux(_chosen)
	_reading.text = PlayerText.glue(line("reading").format({ "value": SP811.number(lux, 1) }) if _up else line("no_sun"))
	_reading.add_theme_font_size_override(&"font_size", 56 if _up else 32)
	_off("cap_on", _cap)
	_off("cap_off", not _cap)
	var open: bool = GameState.umbra_stage == "camped"
	_off("safe", not open or marks[_chosen] == UmbraMeters.SAFE)
	_off("unsafe", not open or marks[_chosen] == UmbraMeters.UNSAFE)
	_status.text = "" if marks.has(0) else PlayerText.glue(line("all_marked"))


func _choose(i: int) -> void:
	_chosen = i
	_refresh()


func _put_cap(on: bool) -> void:
	_cap = on
	_refresh()
	_settle()


func _mark(pass_it: bool) -> void:
	_send(&"umbra_view", [_chosen, pass_it, UmbraMeters.marks(GameState.umbra_state)[_chosen]])


func _process(delta: float) -> void:
	super(delta)
	if not _closing and _up != UmbraMeters.sun_up():
		_refresh()
