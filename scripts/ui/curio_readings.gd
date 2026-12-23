class_name CurioReadings
extends Control
## The glass above the thumbwheels. Only the readings handed to us by shown(), with
## the reference marks from the question. Sizes and colors are [PLACEHOLDER].

const INK := ScopeTheme.INK
const AQUA := ScopeTheme.TEAL
const GOLD := ScopeTheme.AMBER
const RULE := Color("#536479")
const FACE := ScopeTheme.GLASS_DEEP
const TYPE := 25

var _kind: String
var _reads: Dictionary
var _unit: String
var _digits: int


func _init(shown: Dictionary) -> void:
	_kind = shown.kind
	_reads = shown.readings
	_unit = shown.unit
	_digits = shown.decimals
	custom_minimum_size.y = 184
	resized.connect(queue_redraw)


func _line(key: String) -> String:
	return str(DataManager.get_value(CurioCase.TABLE, "bench/" + key, ""))


func _reading(value: float) -> String:
	return SP811.number(value, _digits) + " " + _unit


func _caption(x: float, y: float, words: String, ink: Color = INK) -> void:
	var font := ScopeTheme.display_font()
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, TYPE).x
	draw_string(font, Vector2(roundf(x - width * 0.5), y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, TYPE, ink)


func _draw() -> void:
	draw_style_box(ScopeTheme.box(FACE, RULE, 3, 10), Rect2(Vector2.ZERO, size))
	match _kind:
		CurioCase.THERMOMETER:
			_baths()
		CurioCase.SCALE:
			_weighings()
		CurioCase.CLOCK:
			_runs()
		CurioCase.NOISEMAKER:
			_meter(size.x * 0.25, _line("reference") + "   " + _reading(CurioCase.CALIBRATOR_DB), _reads.calibrator)
			_meter(size.x * 0.75, _line("gadget"), _reads.gadget)
			draw_line(Vector2(size.x / 2, 20), Vector2(size.x / 2, 164), RULE, 2)


func _baths() -> void:
	# Two dips in the same third bath, in reading order.
	var lane := size.x / 4
	var names := [_line("ice") + "   " + _reading(CurioCase.ICE_C),
			_line("warm") + "   " + _reading(CurioCase.WARM_C), _line("third")]
	for i: int in 3:
		var x := lane * (i + 0.5)
		var width := lane * (2 if i == 2 else 1) - 36
		var tint: Color = [Color("#78cfff"), Color("#ff996b"), AQUA][i]
		var left := x - lane / 2 + 18
		draw_rect(Rect2(left, 91, width, 40), Color(tint, 0.28))
		draw_line(Vector2(left, 91), Vector2(left + width, 91), tint, 3)
		draw_polyline(PackedVector2Array([Vector2(left, 74), Vector2(left, 131),
				Vector2(left + width, 131), Vector2(left + width, 74)]), INK, 4)
		_caption(left + width / 2, 31, names[i], tint)
	for i: int in 4:
		var x := lane * (i + 0.5)
		var key: String = ["ice", "warm", "third", "again"][i]
		var value: float = _reads[key]
		draw_line(Vector2(x, 43), Vector2(x, 111), INK, 14)
		draw_line(Vector2(x, 100 - value), Vector2(x, 111), GOLD, 6)
		draw_circle(Vector2(x, 111), 10, GOLD)
		for y: int in range(50, 90, 10):
			draw_line(Vector2(x + 9, y), Vector2(x + 16, y), INK, 2)
		_caption(x, 165, (_line("again") + "  " if i == 3 else "") + _reading(value))


func _weighings() -> void:
	var values: Array = _reads.weighings
	var mass := CurioCase.MASS_G
	var span := maxf(absf(values.min() - mass), absf(values.max() - mass))
	var lane := (size.x - 150) / values.size()
	_caption(77, 89, _reading(mass), GOLD)
	draw_line(Vector2(150, 82), Vector2(size.x - 22, 82), GOLD, 3)
	for i: int in values.size():
		var x := 150 + lane * (i + 0.5)
		var y: float = 82 - 52 * (values[i] - mass) / span
		draw_line(Vector2(x, 82), Vector2(x, y), RULE, 3)
		draw_circle(Vector2(x, y), 10, FACE)
		draw_circle(Vector2(x, y), 7, AQUA)
		_caption(x, 168, _reading(values[i]))


func _runs() -> void:
	var finish := size.x * 0.62
	_caption(finish, 34, _line("relay") + "   " + SP811.number(CurioCase.RUN_S, 0) + " s", GOLD)
	draw_dashed_line(Vector2(finish, 44), Vector2(finish, 167), GOLD, 3, 7)
	for i: int in 2:
		var y := 78 + 60 * i
		var gain: float = _reads.runs[i]
		var end := Vector2(finish + gain * 26, y)
		_caption(72, y + 7, _line("run") % SP811.number(i + 1, 0))
		draw_line(Vector2(138, y), Vector2(size.x - 150, y), RULE, 3)
		draw_line(Vector2(138, y), end, AQUA, 7)
		draw_circle(end, 11, INK)
		_caption(size.x - 84, y + 7, SP811.signed(gain, 2) + " s", AQUA)


func _meter(x: float, label: String, value: float) -> void:
	_caption(x, 31, label, GOLD)
	var center := Vector2(x, 128)
	draw_arc(center, 78, PI, TAU, 60, RULE, 4, true)
	for i: int in 17:
		var ray := Vector2.from_angle(PI + i * PI / 16)
		draw_line(center + ray * (65 if i % 4 == 0 else 71), center + ray * 78, INK, 2)
	draw_line(center, center + Vector2.from_angle(PI + PI * value / 160) * 65, AQUA, 4, true)
	draw_circle(center, 7, AQUA)
	_caption(x, 166, _reading(value))
