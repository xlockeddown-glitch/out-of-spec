class_name UmbraMeterUI
extends UmbraPage
## The eleven eclipse viewers at the Sun card (slice 563): meter A reads the light behind each, and
## the player marks it. The meter's cap shows its stray light. The page never takes that off a
## reading or shows which viewers pass: that is the question.

## Which viewer is before the meter, and whether its cap is on, belong to this screen alone.
var _chosen: int = 0
var _marks: Array[int]
var _cap: bool = false
var _up: bool = false
var _which: Label
var _reading: Label
var _status: Label


static func open_for(from: Node) -> bool:
	return GameState.umbra_stage != "" and _open(UmbraMeterUI.new(), from)


func _spot() -> Vector2:
	return UmbraMeters.card_at()


func _harmless() -> Button:
	return _buttons["viewer_%d" % _chosen]


func _build(column: VBoxContainer) -> void:
	PaperTheme.head(_text(column, line("viewers_title"), _layout.title), &"lens", PaperTheme.HONEY)
	var viewers: HBoxContainer = _row(column, _layout.viewer_gap)
	for i: int in UmbraCase.VIEWERS:
		PaperTheme.tint(_button(viewers, "viewer_%d" % i, "", _choose.bind(i)), PaperTheme.HONEY, 3.0, 3.0)
	var body: HBoxContainer = _row(column, _layout.card_gap)
	var meter: VBoxContainer = _column(body)
	_which = _text(meter, "")
	_reading = _text(meter, "", _layout.reading)
	_reading.custom_minimum_size.y = _layout.reading_height
	var caps: HBoxContainer = _row(meter)
	_button(caps, "cap_on", line("cap_on"), _put_cap.bind(true))
	_button(caps, "cap_off", line("cap_off"), _put_cap.bind(false))
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.ENAMEL_TOP, ScopeTheme.CARD_INK, 2, 6, int(_layout.card_margin)))
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(paper)
	var card: VBoxContainer = _column(paper)
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	_text(card, line("card_safe").format({ "lux": SP811.number(UmbraCase.num("viewers/safe_lux"), 1) }), _layout.text, ScopeTheme.CARD_INK)
	_text(card, line("card_cap"), _layout.text, ScopeTheme.CARD_INK)
	var keys: HBoxContainer = _row(column)
	_button(keys, "safe", line("safe_key"), _mark.bind(true))
	_button(keys, "unsafe", line("unsafe_key"), _mark.bind(false))
	_status = _text(column, "")
	_status.custom_minimum_size.y = _layout.status_height


func _refresh() -> void:
	_marks = UmbraMeters.marks(GameState.umbra_state)
	for i: int in UmbraCase.VIEWERS:
		var number: String = SP811.integer(i + 1)
		# Angle marks, not a color, say which one is before the meter.
		_buttons["viewer_%d" % i].text = "%s\n%s\n%s" % [line("selected").format({ "name": number }) if i == _chosen else number,
			line("shape_%d" % _marks[i]), line("mark_%d" % _marks[i])]
	_which.text = PlayerText.glue(line("chosen").format({ "n": SP811.integer(_chosen + 1) }))
	_up = UmbraMeters.sunlight(GameState)
	var lux: float = UmbraCase.num("viewers/cap_lux") if _cap else UmbraCase.viewer_lux(_chosen)
	_reading.text = PlayerText.glue(line("reading").format({ "value": SP811.number(lux, 1) }) if _up else line("no_sun"))
	_reading.add_theme_font_size_override(&"font_size", _layout.reading if _up else _layout.title)
	_off("cap_on", _cap)
	_off("cap_off", not _cap)
	var open: bool = GameState.umbra_stage == "camped"
	_off("safe", not open or _marks[_chosen] == UmbraMeters.SAFE)
	_off("unsafe", not open or _marks[_chosen] == UmbraMeters.UNSAFE)
	_status.text = "" if _marks.has(0) else PlayerText.glue(line("all_marked"))


func _choose(i: int) -> void:
	_chosen = i
	_refresh()


func _put_cap(on: bool) -> void:
	_cap = on
	_refresh()
	_settle()


func _mark(pass_it: bool) -> void:
	_send(FarmCommands.request.bind(&"umbra_view", [_chosen, pass_it, _marks[_chosen]]))


func _process(delta: float) -> void:
	super(delta)
	if not _closing and _up != UmbraMeters.sunlight(GameState):
		_refresh()
