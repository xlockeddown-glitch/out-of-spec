extends RefCounted
## Paper, gold leaf and cut samples for the two gem instruments.

const HONEY := NotebookSticker.COLOURS[3]
const MINT := NotebookSticker.COLOURS[5]
const CUTS: Dictionary[String, Color] = {
	"ruby": ScopeTheme.CARD_ALERT, "star_sapphire": ScopeTheme.SKILL_GROUPS["Lab"],
	"emerald": ScopeTheme.CARD_OK, "opal": ScopeTheme.GLASS_LINE,
	"alexandrite": ScopeTheme.CARD_OK, "watermelon_tourmaline": NotebookUI.STAMP_INK,
	"cats_eye": ScopeTheme.AMBER, "peridot": ScopeTheme.SKILL_GROUPS["Farm"],
	"dustrose": ScopeTheme.MARS_LIT, "frostlight": NotebookPaper.RULE,
	"duskglass": ScopeTheme.SKILL_GROUPS["Social"], "tidestone": ScopeTheme.TEAL,
	"emberheart": ScopeTheme.TERRA, "ringlight": NotebookUI.STAMP_INK,
}


static func paper_panel(panel: PanelContainer) -> void:
	var paper := ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.CLOTH, 6, 22, 15)
	paper.border_width_bottom = 10
	panel.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	panel.add_theme_stylebox_override(&"panel", paper)


static func header_badge(header: HBoxContainer) -> void:
	var badge := Control.new()
	badge.custom_minimum_size.x = 72
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.draw.connect(_badge.bind(badge))
	header.add_child(badge)


static func paper_scroll(scroll: ScrollContainer) -> void:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override(&"scroll", ScopeTheme.box(NotebookPaper.PAPER_EDGE, NotebookPaper.PAPER, 0, 6, 5))
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		bar.add_theme_stylebox_override(state, ScopeTheme.box(NotebookPaper.CLOTH, NotebookPaper.PAPER, 1, 6, 5))


static func focus_ring(button: Button) -> void:
	var focus := ScopeTheme.box(Color.TRANSPARENT, NotebookPaper.CLOTH_DARK, 4, 14, 0)
	focus.draw_center = false
	button.add_theme_stylebox_override(&"focus", focus)


static func paint(button: Button, face: Color, side: int = 14, left: int = -1) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var selected: bool = state in [&"pressed", &"hover_pressed"]
		var fill: Color = MINT if selected else face
		var rim: Color = ScopeTheme.CARD_OK if fill == MINT else NotebookPaper.PAPER_EDGE.darkened(0.16)
		if state in [&"hover", &"hover_pressed"]:
			fill = fill.lerp(NotebookUI.HIGHLIGHTER, 0.45)
		var style := ScopeTheme.box(fill, rim, 2, 14, 5)
		style.border_width_bottom = 4
		style.content_margin_left = side if left < 0 else left
		style.content_margin_right = side
		button.add_theme_stylebox_override(state, style)


static func _badge(badge: Control) -> void:
	var c: Vector2 = badge.size / 2.0
	badge.draw_circle(c, 35, NotebookPaper.PAPER_EDGE, true, -1, true)
	badge.draw_circle(c, 33, Color.WHITE, true, -1, true)
	badge.draw_circle(c, 29, ScopeTheme.CARD_OK, true, -1, true)
	badge.draw_circle(c, 26, ScopeTheme.GOLD, false, 2, true)
	star(badge, c, 21, NotebookUI.NOTE)
	star(badge, c + Vector2(12, -11), 6, Color.WHITE)


static func flourish(title: Label, room: float = 0.0) -> void:
	var width: float = NotebookUI.hand_font().get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size(&"font_size")).x
	var start := Vector2(room + width + 26, title.size.y / 2.0)
	var end := Vector2(title.size.x - 16, start.y)
	if end.x - start.x < 100:
		return
	var middle := (start + end) / 2.0
	for side: float in [-1.0, 1.0]:
		title.draw_line(middle + Vector2(side * 34, 0), start if side < 0 else end, NotebookPaper.PAPER_EDGE, 2, true)
		star(title, middle + Vector2(side * 22, 0), 6, NotebookPaper.CLOTH)
	star(title, middle, 13, ScopeTheme.GOLD)


static func star(on: Control, center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i: int in 8:
		points.append(center + Vector2.from_angle(i * TAU / 8.0) * radius * (1.0 if i % 2 == 0 else 0.32))
	on.draw_colored_polygon(points, color)


## A cut sample on each chart card. The pouch keeps its pictures of the rough stones.
static func jewel(button: Control, gem: String) -> void:
	var stone: Color = CUTS[gem]
	if gem == "star_sapphire":
		stone = stone.lerp(ScopeTheme.SKILL_GROUPS["Social"], 0.5)
	elif gem == "peridot":
		stone = stone.lerp(NotebookUI.NOTE, 0.25)
	var center := Vector2(35, button.size.y * 0.5)
	button.draw_circle(center, 27.0, NotebookPaper.PAPER_EDGE, true, -1.0, true)
	button.draw_circle(center, 25.0, Color.WHITE, true, -1.0, true)
	var outline := PackedVector2Array()
	if gem == "emerald":
		outline = PackedVector2Array([Vector2(10, 19), Vector2(-10, 19), Vector2(-16, 13), Vector2(-16, -13),
				Vector2(-10, -19), Vector2(10, -19), Vector2(16, -13), Vector2(16, 13)])
	else:
		for i: int in 16:
			var point := Vector2.from_angle(i * TAU / 16.0)
			if gem in ["peridot", "frostlight"]:
				point.x *= 0.84 + 0.32 * point.y
			outline.append(point * Vector2(19, 22))
	for i: int in outline.size():
		var a := outline[i - 1]
		var b := outline[i]
		var color: Color = stone
		if gem == "alexandrite" and a.x + b.x > 0.0:
			color = NotebookUI.STAMP_INK
		elif gem == "watermelon_tourmaline" and a.y + b.y > 0.0:
			color = ScopeTheme.CARD_OK
		elif gem == "opal":
			color = [ScopeTheme.TEAL, ScopeTheme.GLASS_LINE, ScopeTheme.TERRA, ScopeTheme.AMBER][i % 4]
		var flash: Color = color.lightened(0.6) if i % 3 == 0 else color.darkened(0.55)
		var inner := (a + b) * (0.37 if gem == "emerald" else 0.27)
		button.draw_polygon(PackedVector2Array([center, center + a, center + b]),
				PackedColorArray([color.darkened(0.3), color.lightened(0.4), flash]))
		button.draw_polygon(PackedVector2Array([center + a, center + inner, center + b]),
				PackedColorArray([color, flash, color.darkened(0.4)]))
	if gem == "star_sapphire" or gem == "cats_eye":
		for i: int in (3 if gem == "star_sapphire" else 1):
			var ray := Vector2.DOWN.rotated(i * PI / 3.0) * 18.0
			button.draw_line(center - ray, center + ray, NotebookPaper.PAPER, 2, true)
	elif gem == "ringlight":
		for radius: float in [5.0, 10.0, 15.0]:
			button.draw_circle(center, radius, HONEY, false, 1.3, true)
	elif gem == "tidestone":
		button.draw_arc(center + Vector2(-8, 12), 12, -2.4, -0.7, 12, Color.WHITE, 2.0, true)
		button.draw_arc(center + Vector2(8, -6), 12, 0.7, 2.4, 12, Color.WHITE, 2.0, true)
	star(button, center + Vector2(-10, -12), 7, Color.WHITE)
