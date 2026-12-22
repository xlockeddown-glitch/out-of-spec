class_name HintPlate
extends Panel
## Slice 444: the soft plate behind the farm's bottom hint line, so the words read over
## roads, signs and the field. It hugs the text (one line or two) and hides when there is none.

## Space between the words and the plate's edge, px.
const PAD_X: float = 18.0
const PAD_Y: float = 8.0
## The plate's fill is the Scope glass at this opacity: soft, the world still shows through.
const FILL_ALPHA: float = 0.78


func _init() -> void:
	name = "HintPlate"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override(&"panel", ScopeTheme.box(Color(ScopeTheme.GLASS_DEEP, FILL_ALPHA), ScopeTheme.GLASS_LINE, 2, 12, 0))
	visible = false


## The rect the plate takes behind `label`'s current words, in the label's parent space.
static func rect_for(label: Label) -> Rect2:
	if label.text.strip_edges() == "":
		return Rect2()
	var font: Font = label.get_theme_font(&"font")
	var font_size: int = label.get_theme_font_size(&"font_size")
	var words: Vector2 = font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, label.size.x, font_size)
	var size := Vector2(minf(words.x, label.size.x) + PAD_X * 2.0, words.y + PAD_Y * 2.0)
	var centre_x: float = label.position.x + label.size.x * 0.5
	var bottom: float = label.position.y + label.size.y + PAD_Y * 0.5
	return Rect2(Vector2(centre_x - size.x * 0.5, bottom - size.y), size)


## Fits the plate to `label` (call whenever its text changes).
func fit(label: Label) -> void:
	var rect: Rect2 = rect_for(label)
	visible = rect.size != Vector2.ZERO
	position = rect.position
	size = rect.size
