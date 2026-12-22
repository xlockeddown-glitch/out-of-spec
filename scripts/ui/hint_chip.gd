class_name HintChip
extends Panel
## The dark chip behind a line of hint text, so the words don't lie bare over a sign or a
## road: the same box the Which Way arrow has. It fits the text its label shows, two lines
## too, and is gone with an empty line. View only.

var _label: Label
var _fitted: Array = []


## Puts a chip behind `label`, as its sibling just below it.
static func behind(label: Label) -> HintChip:
	var chip := HintChip.new()
	chip.name = "HintChip"
	chip._label = label
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override(&"panel", ScopeTheme.chip_box(ScopeTheme.GLASS_LINE))
	chip.visible = false
	label.get_parent().add_child(chip)
	label.get_parent().move_child(chip, label.get_index())
	return chip


func _process(_delta: float) -> void:
	visible = _label.text != "" and _label.is_visible_in_tree()
	if not visible:
		return
	var now: Array = [_label.text, _label.get_rect(), _label.get_theme_font_size(&"font_size")]
	if now == _fitted:
		return
	_fitted = now
	var box: StyleBox = get_theme_stylebox(&"panel")
	var words: Rect2 = words_rect()
	position = words.position - Vector2(box.get_margin(SIDE_LEFT), box.get_margin(SIDE_TOP))
	size = words.size + box.get_minimum_size()


## Where the label's words are, in the label's parent.
func words_rect() -> Rect2:
	var text_size: Vector2 = _label.get_theme_font(&"font").get_multiline_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, _label.size.x, _label.get_theme_font_size(&"font_size"))
	text_size.x = minf(text_size.x, _label.size.x)
	# Centred, on the label's foot: as the farm's hint line is set.
	return Rect2(_label.position + Vector2((_label.size.x - text_size.x) * 0.5, _label.size.y - text_size.y), text_size)
