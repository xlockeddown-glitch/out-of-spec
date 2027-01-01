class_name HopWatch
extends PanelContainer
## The stopwatch for the moon mouse (MoonMouse): a dial, the seconds, and the key that stops it. It hangs over the
## words at the bottom, with a key large enough for a finger on a small screen (PhoneZoom).

signal stopped

const DIAL: float = 104.0
const FOOT: float = 92.0
const CASE := Color("#ffcf5c")
const FACE := Color("#fff6df")
const HAND := Color("#e2413e")
const INK := Color("#3a2c3c")
const GREEN := Color("#2f9e6e")

var seconds: float = 0.0
var running: bool = false
var button: Button
var _digits: Label
var _dial: Control


func _init() -> void:
	name = "HopWatch"
	visible = false
	theme = ScopeTheme.theme()
	var back := ScopeTheme.box(Color("#2b3560f2"), CASE, 4, 26, 16)
	add_theme_stylebox_override(&"panel", back)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	add_child(row)
	_dial = Control.new()
	_dial.draw.connect(_draw_dial)
	_dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_dial)
	_digits = Label.new()
	_digits.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_digits.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_digits.add_theme_color_override(&"font_color", FACE)
	row.add_child(_digits)
	button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(stopped.emit)
	row.add_child(button)


func open(words: String) -> void:
	button.text = VerbPrompt.text_for(words)
	show_time(0.0, false)
	button.disabled = true
	visible = true
	fit()


func close() -> void:
	visible = false


func show_time(at_s: float, is_running: bool) -> void:
	seconds = at_s
	running = is_running
	button.disabled = not is_running
	_digits.text = "%s s" % SP811.number(at_s, 1)
	_dial.queue_redraw()


func _process(_delta: float) -> void:
	if visible:
		fit()


## In the middle at the bottom, over the hint. On a small screen everything on it grows with its key.
func fit() -> void:
	var tall := maxf(76.0, PhoneZoom.key_height() + 4.0)
	var more := tall / 76.0
	button.custom_minimum_size = Vector2(290.0 * more, tall)
	button.add_theme_font_size_override(&"font_size", roundi(30.0 * more))
	_digits.custom_minimum_size.x = 128.0 * more
	_digits.add_theme_font_size_override(&"font_size", roundi(46.0 * more))
	_dial.custom_minimum_size = Vector2.ONE * DIAL * more
	size = get_combined_minimum_size()
	var room := get_viewport_rect().size
	position = Vector2((room.x - size.x) * 0.5, room.y - FOOT - size.y)


func _draw_dial() -> void:
	var r := _dial.size.x * 0.5
	var mid := _dial.size * 0.5 + Vector2(0, r * 0.08)
	r *= 0.86
	_dial.draw_rect(Rect2(mid + Vector2(-r * 0.16, -r * 1.24), Vector2(r * 0.32, r * 0.34)), CASE)
	_dial.draw_circle(mid, r, CASE, true, -1.0, true)
	_dial.draw_circle(mid, r * 0.82, FACE, true, -1.0, true)
	# One time around is ten seconds, longer than any hop.
	if seconds > 0.0:
		var pie := PackedVector2Array([mid])
		for i: int in 25:
			pie.append(mid + Vector2.UP.rotated(TAU * minf(seconds, 9.99) / 10.0 * i / 24.0) * r * 0.62)
		_dial.draw_colored_polygon(pie, Color(GREEN, 0.35))
	for i: int in 10:
		var way := Vector2.UP.rotated(TAU * i / 10.0)
		_dial.draw_line(mid + way * r * 0.64, mid + way * r * 0.76, INK, r * 0.06, true)
	_dial.draw_line(mid, mid + Vector2.UP.rotated(TAU * seconds / 10.0) * r * 0.66, HAND, r * 0.09, true)
	_dial.draw_circle(mid, r * 0.11, HAND, true, -1.0, true)
