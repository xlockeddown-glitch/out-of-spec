class_name PaperPanel
extends PanelContainer
## One sheet on a cloth cover. The caller sizes it and fills the three rows.

const PAPER: Color = NotebookPaper.PAPER
const INK: Color = NotebookSticker.INK
const STAMP: Color = NotebookPaper.CLOTH_DARK
const BUTTON: Color = NotebookPaper.PAPER_EDGE
const RING: Color = ScopeTheme.CARD_INK
const SHADE: Color = Color(ScopeTheme.SHADOW, 0.68)
const BACKDROP: Color = NotebookSticker.COLOURS[3]
## A button that is off: flatter paper, a cool edge, and ink that still reads.
const OFF_FILL_SHARE: float = 0.55
const OFF_INK_SHARE: float = 0.15

var header := HBoxContainer.new()
var title: Label
var body := VBoxContainer.new()
var footer := HBoxContainer.new()


func _init(words: String = "") -> void:
	var sheet: StyleBoxFlat = ScopeTheme.box(PAPER, NotebookPaper.CLOTH, 5, 18, 18)
	sheet.border_width_bottom = 9
	sheet.shadow_color = Color(RING, 0.38)
	sheet.shadow_size = 14
	sheet.shadow_offset = Vector2(2, 5)
	add_theme_stylebox_override(&"panel", sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	add_child(column)
	column.add_child(header)
	title = label(words, 28, STAMP)
	title.add_theme_font_override(&"font", NotebookUI.hand_font())
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var rule := HSeparator.new()
	rule.add_theme_stylebox_override(&"separator", ScopeTheme.box(NotebookPaper.RULE, PAPER, 0, 0, 1))
	column.add_child(rule)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 10)
	column.add_child(body)
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)


static func label(words: String, font_size: int, ink: Color = INK) -> Label:
	var line: Label = ScopeTheme.label(words, ink, font_size)
	line.add_theme_font_override(&"font", ScopeTheme.body_font())
	line.add_theme_constant_override(&"line_spacing", 3)
	return line


static func button(words: String, pressed: Callable, tint: Color = BUTTON) -> Button:
	var key: Button = ScopeTheme.button(words, 22)
	key.add_theme_font_override(&"font", ScopeTheme.body_font())
	key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.custom_minimum_size.y = 48
	key.pressed.connect(pressed)
	var ring: StyleBoxFlat = ScopeTheme.box(Color.TRANSPARENT, RING, 4, 13, 0)
	ring.set_expand_margin_all(5)
	key.add_theme_stylebox_override(&"focus", ring)
	style(key, tint)
	return key


## Every state of a button, the muted one for a button that is off. Nothing here is a preselected choice.
static func style(key: Button, tint: Color = BUTTON) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var face: Color = tint
		var ink: Color = INK
		var edge: Color = STAMP
		if state == "disabled":
			face = off_fill()
			ink = off_ink()
			edge = NotebookPaper.RULE
		elif state.contains("pressed"):
			face = tint.darkened(0.1)
		elif state == "hover":
			face = tint.lightened(0.12)
		key.add_theme_stylebox_override(state, ScopeTheme.box(face, edge, 2, 9, 5))
		key.add_theme_color_override("font_color" if state == "normal" else "font_%s_color" % state, ink)
	key.add_theme_color_override(&"font_focus_color", INK)


static func off_fill() -> Color:
	return BUTTON.lerp(PAPER, OFF_FILL_SHARE)


static func off_ink() -> Color:
	return INK.lerp(PAPER, OFF_INK_SHARE)


## A line the focus can rest on without a button: the ring sits inside, where a scroll box does not cut it.
static func ring_inside(line: Label) -> void:
	line.add_theme_stylebox_override(&"focus", ScopeTheme.box(Color.TRANSPARENT, RING, 3, 8, 0))
