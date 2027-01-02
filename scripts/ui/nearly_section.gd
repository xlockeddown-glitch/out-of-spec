class_name NearlySection
extends VBoxContainer
## Slice 1265: the picture beside the words in the four quests of Nearly. Where something can be moved, it is
## dragged on the paper with a mouse or a finger, or moved with the two keys below it. What is set here is only
## this player's until it is sent.

const ROOM := Vector2(330, 150)
## Narrower beside the number keys, so that a phone has room for the words.
const NARROW: float = 236.0
const P := preload("res://scripts/world/tryout_corner_props.gd")

var page: SideCardUI
var level: float = 0.0
var _paper := Control.new()
var _label := ScopeTheme.label("", PaperTheme.TEAL_INK, 20)
var _keys := HBoxContainer.new()
var _buttons: Array[Button] = []
var _held: bool = false
var _shown_stage: String = "-"


func _ready() -> void:
	add_theme_constant_override(&"separation", 6)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_paper.custom_minimum_size = ROOM
	_paper.draw.connect(_draw_paper)
	_paper.gui_input.connect(_on_paper)
	add_child(_paper)
	add_child(_keys)
	_keys.add_theme_constant_override(&"separation", 8)
	_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_add_keys()
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	GameState.side_changed.connect(_look)
	_look()


func _add_keys() -> void:
	_key("−", move.bind(-1))
	_keys.add_child(_label)
	_key("+", move.bind(1))


func _key(caption: String, what: Callable) -> void:
	var button: Button = ScopeTheme.button(caption, 26)
	button.custom_minimum_size = Vector2(70, 62)
	_keys.add_child(button)
	if page != null:
		page.dress_key(button)
	button.pressed.connect(what)
	_buttons.append(button)


# --- What each quest says for itself ------------------------------------------------

func _row() -> Dictionary:
	return {}


## {"low", "high", "step", "start"} while something can be moved, or {}.
func _range() -> Dictionary:
	return {}


func _caption() -> String:
	return ""


func _picture() -> void:
	pass


func _wide() -> float:
	return ROOM.x


# --- Moving -------------------------------------------------------------------------

## Keys the page's own focus goes through as well.
func stops() -> Array[Control]:
	var out: Array[Control] = []
	if not _can().is_empty():
		out.assign(_buttons)
	return out


## The range, unless this page is open where the work isn't.
func _can() -> Dictionary:
	return _range() if page == null or NearlyQuest.goes_on_at(page.quest, _row().stage, page.get_meta(&"spot", "")) else {}


func value() -> float:
	return level


func move(way: int) -> void:
	set_level(level + way * float(_can().get("step", 0)))


func set_level(to: float) -> void:
	var can: Dictionary = _can()
	if can.is_empty():
		return
	level = clampf(can.low + roundf((to - can.low) / can.step) * can.step, can.low, can.high)
	_look()


## The level under `at` on the paper, and the other way around.
func level_at(at: Vector2) -> float:
	return remap(at.x, 20, _paper.size.x - 20, _range().low, _range().high)


func place_of(what: float) -> float:
	return remap(what, _range().low, _range().high, 20, _paper.size.x - 20)


func _on_paper(event: InputEvent) -> void:
	if _can().is_empty():
		return
	var press := event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT:
		_held = press.pressed
		if _held:
			_drag(press.position)
		_paper.accept_event()
	elif event is InputEventMouseMotion and _held:
		_drag(event.position)
		_paper.accept_event()


func _drag(at: Vector2) -> void:
	set_level(level_at(at))


func _look() -> void:
	var can: Dictionary = _can()
	if _row().stage != _shown_stage:
		_shown_stage = _row().stage
		_held = false
		level = can.get("start", 0.0)
	_keys.visible = not can.is_empty()
	_label.text = _caption()
	_paper.custom_minimum_size.x = _wide()
	_paper.mouse_default_cursor_shape = Control.CURSOR_HSIZE if _keys.visible else Control.CURSOR_ARROW
	_paper.queue_redraw()


# --- Drawing ------------------------------------------------------------------------

func _draw_paper() -> void:
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = P.PAPER
	sheet.set_corner_radius_all(8)
	sheet.border_color = PaperTheme.RUST_INK
	sheet.set_border_width_all(2)
	_paper.draw_style_box(sheet, Rect2(Vector2.ZERO, _paper.size))
	_picture()


## Words with their middle at `at`, kept on the paper.
func _write(at: Vector2, words: String, color: Color, font_size: int = 15) -> void:
	var font: Font = get_theme_default_font()
	font_size = PhoneZoom.drawn(_paper, font_size)
	var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var from := Vector2(clampf(at.x - wide / 2, 6, maxf(6, _paper.size.x - wide - 6)), at.y)
	# A phone makes the whole page larger, and the letters are blurred unless they are made for that size.
	var large: float = _paper.get_viewport().get_final_transform().get_scale().y * _paper.get_global_transform_with_canvas().get_scale().y
	if large < 0.99:
		large *= PhoneZoom.FINE
	_paper.draw_string(font, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color, TextServer.JUSTIFICATION_KASHIDA | TextServer.JUSTIFICATION_WORD_BOUND, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, large)


## A thick line with round ends.
func _bar(from: Vector2, to: Vector2, color: Color, thick: float) -> void:
	_paper.draw_line(from, to, color, thick, true)
	_paper.draw_circle(from, thick / 2, color, true, -1, true)
	_paper.draw_circle(to, thick / 2, color, true, -1, true)


func _cup(at: Vector2, color: Color, size_of: float = 1.0) -> void:
	_paper.draw_arc(at + Vector2(11, -8) * size_of, 5 * size_of, -PI / 2, PI / 2, 10, color.darkened(0.2), 3 * size_of, true)
	_paper.draw_colored_polygon(PackedVector2Array([at + Vector2(-11, -17) * size_of, at + Vector2(11, -17) * size_of, at + Vector2(8, -3) * size_of, at + Vector2(4, 0) * size_of, at + Vector2(-4, 0) * size_of, at + Vector2(-8, -3) * size_of]), color)
	_paper.draw_line(at + Vector2(-11, -17) * size_of, at + Vector2(11, -17) * size_of, color.lightened(0.4), 3 * size_of, true)


func _wheel(at: Vector2, radius: float, color: Color) -> void:
	_paper.draw_circle(at, radius, color, true, -1, true)
	_paper.draw_circle(at, radius * 0.72, P.CREAM, true, -1, true)
	for spoke: int in 3:
		var way := Vector2.from_angle(spoke * PI / 3 + 0.3) * radius * 0.72
		_paper.draw_line(at - way, at + way, color, maxf(2, radius * 0.12), true)
	_paper.draw_circle(at, radius * 0.2, color, true, -1, true)
