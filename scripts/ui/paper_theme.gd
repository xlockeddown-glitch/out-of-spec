class_name PaperTheme
extends RefCounted
## The field notebook's paper, for a page that is built like the instrument shell: a cream sheet
## on a cloth cover, hand-lettered titles, pastel keys and dark ink. A page that says
## `theme = PaperTheme.theme()` keeps its panels, its keys and their order, and only looks different.
## The colors are the notebook's (NotebookPaper, NotebookSticker). Every size is a [PLACEHOLDER].

const INK: Color = NotebookSticker.INK
const MUTED: Color = ScopeTheme.CARD_INK_MUTED
const TITLE_INK: Color = NotebookPaper.CLOTH_DARK
const PEACH: Color = NotebookSticker.COLOURS[0]
const GREEN: Color = NotebookSticker.COLOURS[1]
const BLUE: Color = NotebookSticker.COLOURS[2]
const HONEY: Color = NotebookSticker.COLOURS[3]
const LILAC: Color = NotebookSticker.COLOURS[4]
const MINT: Color = NotebookSticker.COLOURS[5]
## How a thing stands, in words on paper: it is well, it needs care, it is wrong.
const GOOD: Color = ScopeTheme.CARD_OK
const WARN: Color = ScopeTheme.CARD_WARN
const BAD: Color = ScopeTheme.CARD_ALERT
## The two colors of a drawing on paper, such as the two sides that are compared. Words in them read too.
const TEAL_INK: Color = NotebookPaper.TEAL_INK
const RUST_INK: Color = NotebookPaper.RUST_INK
const TITLE_SIZE: int = 46
const HEADING_SIZE: int = 26
## The picture beside a title, and the one beside a heading.
const TITLE_STICKER: float = 64.0
const HEADING_STICKER: float = 34.0
const HEAD_STICKER: float = 44.0
## The same on a page that has little height to spare: no higher than the words.
const LOW_HEAD_STICKER: float = 24.0
const RING: int = 4
const STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]

static var _theme: Theme
static var _from: Theme


## The shared theme: ScopeTheme's, with paper where its enamel and glass were.
static func theme() -> Theme:
	if _theme == null or _from != ScopeTheme.theme():
		_from = ScopeTheme.theme()
		_theme = _build(_from)
	return _theme


static func _build(from: Theme) -> Theme:
	var t := from.duplicate() as Theme
	var sheet: StyleBoxFlat = ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.CLOTH, 6, 22, 18)
	sheet.border_width_bottom = 10
	sheet.shadow_color = Color(ScopeTheme.CARD_INK, 0.38)
	sheet.shadow_size = 14
	sheet.shadow_offset = Vector2(2, 5)
	t.set_stylebox(&"panel", ScopeTheme.SHELL, sheet)
	var head: StyleBoxFlat = ScopeTheme.box(Color.TRANSPARENT, NotebookPaper.RULE, 0, 0, 4)
	head.border_width_bottom = 3
	t.set_stylebox(&"panel", ScopeTheme.HEADER, head)
	for kind: StringName in [ScopeTheme.GLASS, ScopeTheme.CARD]:
		t.set_stylebox(&"panel", kind, card_box(NotebookPaper.PAPER.lightened(0.6)))
	t.set_font(&"font", ScopeTheme.TITLE, NotebookUI.hand_font())
	t.set_color(&"font_color", ScopeTheme.TITLE, TITLE_INK)
	t.set_constant(&"outline_size", ScopeTheme.TITLE, 0)
	t.set_color(&"font_color", &"Label", INK)
	t.set_color(&"font_color", ScopeTheme.CAPTION, MUTED)
	for kind: StringName in [&"Button", &"OptionButton", &"CheckButton"]:
		t.set_font(&"font", kind, ScopeTheme.body_font())
		for state: StringName in STATES:
			t.set_stylebox(state, kind, _key(state, HONEY, 22.0, 22.0))
		t.set_stylebox(&"focus", kind, ring())
		for part: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
			t.set_color(part, kind, INK)
		t.set_color(&"font_disabled_color", kind, PaperPanel.off_ink())
	# A flat key for a long list, the page's one main key, and the small key of a phone or a card.
	for state: StringName in STATES:
		var row: StyleBoxFlat = _key(state, NotebookPaper.PAPER, 14.0, 14.0)
		row.border_width_bottom = mini(row.border_width_bottom, 4)
		t.set_stylebox(state, ScopeTheme.ROW_KEY, row)
		t.set_stylebox(state, ScopeTheme.MAIN_KEY, _main(state))
		t.set_stylebox(state, ScopeTheme.PHONE_KEY, _key(state, HONEY, 10.0, 10.0))
	for kind: StringName in [ScopeTheme.ROW_KEY, ScopeTheme.MAIN_KEY, ScopeTheme.PHONE_KEY]:
		t.set_font(&"font", kind, ScopeTheme.body_font())
		for part: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
			t.set_color(part, kind, INK)
		t.set_color(&"font_disabled_color", kind, PaperPanel.off_ink())
	# A place to write in, and the list that drops down.
	t.set_stylebox(&"normal", &"LineEdit", ScopeTheme.box(Color.WHITE, NotebookPaper.PAPER_EDGE.darkened(0.3), 2, 12, 10))
	t.set_stylebox(&"read_only", &"LineEdit", ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.PAPER_EDGE, 2, 12, 10))
	t.set_stylebox(&"focus", &"LineEdit", ring())
	t.set_color(&"font_color", &"LineEdit", INK)
	for part: StringName in [&"font_placeholder_color", &"font_uneditable_color"]:
		t.set_color(part, &"LineEdit", MUTED)
	t.set_color(&"caret_color", &"LineEdit", TITLE_INK)
	t.set_color(&"selection_color", &"LineEdit", Color(HONEY, 0.7))
	t.set_icon(&"arrow", &"OptionButton", _arrow())
	for way: String in ["up", "down"]:
		for state: String in ["", "_hover", "_pressed"]:
			t.set_color(way + state + "_icon_modulate", &"SpinBox", TITLE_INK)
		t.set_color(way + "_disabled_icon_modulate", &"SpinBox", PaperPanel.off_ink())
	t.set_stylebox(&"panel", &"PopupMenu", ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.CLOTH, 3, 10, 8))
	t.set_stylebox(&"hover", &"PopupMenu", ScopeTheme.box(NotebookUI.HIGHLIGHTER, NotebookPaper.CLOTH, 0, 8, 4))
	for part: StringName in [&"font_color", &"font_hover_color"]:
		t.set_color(part, &"PopupMenu", INK)
	# A switch: a card with the slide of the switch on it, green when it is on.
	for state: StringName in STATES:
		var face: Color = NotebookPaper.PAPER if state in [&"normal", &"pressed"] else NotebookUI.HIGHLIGHTER
		t.set_stylebox(state, &"CheckButton", _flat(face, NotebookPaper.PAPER_EDGE.darkened(0.16), 2, 14.0, 14.0))
	for on: bool in [true, false]:
		var slide: Texture2D = _switch(on)
		t.set_icon(&"checked" if on else &"unchecked", &"CheckButton", slide)
		t.set_icon(&"checked_disabled" if on else &"unchecked_disabled", &"CheckButton", slide)
	t.set_stylebox(&"slider", &"HSlider", ScopeTheme.box(NotebookPaper.PAPER_EDGE, NotebookPaper.PAPER_EDGE.darkened(0.16), 1, 7, 6))
	for part: StringName in [&"grabber_area", &"grabber_area_highlight"]:
		t.set_stylebox(part, &"HSlider", ScopeTheme.box(NotebookPaper.CLOTH, NotebookPaper.CLOTH_DARK, 1, 7, 6))
	for part: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		t.set_icon(part, &"HSlider", _knob())
	t.set_stylebox(&"scroll", &"VScrollBar", ScopeTheme.box(NotebookPaper.PAPER_EDGE, NotebookPaper.PAPER, 0, 6, 5))
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		t.set_stylebox(state, &"VScrollBar", ScopeTheme.box(NotebookPaper.CLOTH, NotebookPaper.PAPER, 1, 6, 5))
	return t


# --- Pieces ---------------------------------------------------------------------------

static func card_box(fill: Color) -> StyleBoxFlat:
	return ScopeTheme.box(fill, NotebookPaper.PAPER_EDGE, 2, 16, 14)


## The ring around what the keys or the pad are on.
static func ring() -> StyleBoxFlat:
	var out: StyleBoxFlat = ScopeTheme.box(Color.TRANSPARENT, NotebookPaper.CLOTH_DARK, RING, 17, 0)
	out.draw_center = false
	out.set_expand_margin_all(4)
	return out


static func _flat(face: Color, edge: Color, under: int, left: float, right: float) -> StyleBoxFlat:
	var out: StyleBoxFlat = ScopeTheme.box(face, edge, 2, 14, 7)
	out.border_width_bottom = under
	out.content_margin_left = left
	out.content_margin_right = right
	return out


static func _key(state: StringName, face: Color, left: float, right: float) -> StyleBoxFlat:
	var fill: Color = face
	var edge: Color = face.darkened(0.28)
	match state:
		&"disabled":
			fill = PaperPanel.off_fill()
			edge = NotebookPaper.PAPER_EDGE
		&"pressed", &"hover_pressed":
			fill = MINT
			edge = ScopeTheme.CARD_OK
		&"hover":
			fill = face.lerp(NotebookUI.HIGHLIGHTER, 0.45)
	return _flat(fill, edge, 2 if state == &"disabled" else 5, left, right)


## The main key: green with a dark edge, so it stands out among the honey ones without its color too.
static func _main(state: StringName) -> StyleBoxFlat:
	var out: StyleBoxFlat = _key(state, GREEN, 22.0, 22.0)
	if state != &"disabled":
		out.border_color = GOOD
		out.set_border_width_all(3)
		out.border_width_bottom = 6
	return out


## Gives one key its own color. `left` and `right` are the room beside its words.
static func tint(button: Button, face: Color, left: float = 22.0, right: float = 22.0) -> void:
	for state: StringName in STATES:
		button.add_theme_stylebox_override(state, _key(state, face, left, right))
	for part: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		button.add_theme_color_override(part, INK)
	button.add_theme_color_override(&"font_disabled_color", PaperPanel.off_ink())


## The same, with a dark edge around the one of several that is picked.
static func mark(button: Button, face: Color, on: bool, left: float = 22.0, right: float = 22.0) -> void:
	tint(button, face, left, right)
	if on:
		for state: StringName in STATES:
			var edge := button.get_theme_stylebox(state) as StyleBoxFlat
			edge.border_color = NotebookPaper.CLOTH_DARK
			edge.set_border_width_all(4)


## For a key that is off because its choice is the one in use: it keeps its color, and a dark edge.
static func keep_on(button: Button, face: Color) -> void:
	var used: StyleBoxFlat = _flat(face, NotebookPaper.CLOTH_DARK, 4, 14.0, 14.0)
	used.set_border_width_all(4)
	button.add_theme_stylebox_override(&"disabled", used)
	button.add_theme_color_override(&"font_disabled_color", INK)


## A light color made for the dark glass, as words on paper: the same hue, dark enough to read.
static func ink_of(color: Color) -> Color:
	return color.darkened(0.62)


## The pad's button on a key, in ink: the shell's teal letters have a dark edge made for enamel.
static func ink_badge(badge: Label) -> void:
	badge.add_theme_color_override(&"font_color", TITLE_INK)
	badge.add_theme_constant_override(&"outline_size", 0)


## A picture in front of a page's title, and the title in the hand that wrote the notebook.
static func dress_title(title: Label, picture: StringName, color: Color) -> PaperSticker:
	title.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.draw.connect(preload("res://scripts/ui/gem_instrument_art.gd").flourish.bind(title))
	var row := title.get_parent() as Control
	if not row is HBoxContainer:
		var made := HBoxContainer.new()
		made.add_theme_constant_override(&"separation", 14)
		row.add_child(made)
		title.reparent(made, false)
		row = made
	var sticker := PaperSticker.new(picture, color, TITLE_STICKER)
	row.add_child(sticker)
	row.move_child(sticker, 0)
	return sticker


## A heading in a list, hand-lettered, with its picture.
static func heading(words: String, picture: StringName, color: Color) -> Label:
	var out: Label = ScopeTheme.label(words, TITLE_INK, HEADING_SIZE)
	out.add_theme_font_override(&"font", NotebookUI.hand_font())
	out.autowrap_mode = TextServer.AUTOWRAP_OFF
	out.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	out.custom_minimum_size.y = HEADING_STICKER + 8.0
	var room := StyleBoxEmpty.new()
	room.content_margin_left = HEADING_STICKER + 10.0
	out.add_theme_stylebox_override(&"normal", room)
	pin(out, PaperSticker.new(picture, color, HEADING_STICKER), 0.0)
	return out


## A bigger picture on a heading, for a page that draws its title larger than a list does.
static func heading_picture(title: Label, side: float) -> void:
	var sticker := title.get_child(0) as Control
	sticker.custom_minimum_size = Vector2(side, side)
	sticker.offset_right = sticker.offset_left + side
	sticker.offset_top = -side / 2.0
	sticker.offset_bottom = side / 2.0
	title.get_theme_stylebox(&"normal").content_margin_left = side + 10.0
	title.custom_minimum_size.y = maxf(title.custom_minimum_size.y, side)
	sticker.queue_redraw()


## Puts a picture at the left end of a label or a key, `x` from its edge.
static func pin(on: Control, sticker: Control, x: float) -> void:
	on.add_child(sticker)
	sticker.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	var side: Vector2 = sticker.custom_minimum_size
	sticker.offset_left = x
	sticker.offset_right = x + side.x
	sticker.offset_top = -side.y / 2.0
	sticker.offset_bottom = side.y / 2.0


## The cream sheet on its cloth cover, for a page that puts its own panel together.
static func sheet(margin: int = 30) -> StyleBoxFlat:
	var out: StyleBoxFlat = ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.CLOTH, 5, 20, margin)
	out.border_width_bottom = 8
	out.shadow_color = Color(ScopeTheme.CARD_INK, 0.38)
	out.shadow_size = 12
	out.shadow_offset = Vector2(2, 4)
	return out


## A card on such a sheet. Without a color of its own it takes the next pastel, so that two beside
## each other differ and a card keeps its color when the page is built again.
static func card(parent: Node, margin: int, fill: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var out: StyleBoxFlat = card_box(fill)
	if fill == Color.TRANSPARENT:
		var turn: int = parent.get_child_count() + (parent.get_index() if parent.is_inside_tree() else 0)
		out = pastel_box([HONEY, BLUE, PEACH, GREEN, LILAC, MINT][posmod(turn, 6)])
	else:
		out.border_color = fill.darkened(0.16)
	out.set_content_margin_all(margin)
	return out


## Dresses a title that stays where it is: hand-lettered, its picture in front and the line with stars
## behind it. Gives the label back.
static func head(title: Label, picture: StringName, color: Color, side: float = HEAD_STICKER) -> Label:
	title.add_theme_font_override(&"font", NotebookUI.hand_font())
	title.add_theme_font_size_override(&"font_size", title.get_theme_font_size(&"font_size") + 8)
	title.add_theme_color_override(&"font_color", TITLE_INK)
	title.add_theme_constant_override(&"line_spacing", -8)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.custom_minimum_size.y = maxf(title.custom_minimum_size.y, side)
	var room := StyleBoxEmpty.new()
	room.content_margin_left = side + 12.0
	title.add_theme_stylebox_override(&"normal", room)
	pin(title, PaperSticker.new(picture, color, side), 0.0)
	title.draw.connect(preload("res://scripts/ui/gem_instrument_art.gd").flourish.bind(title, room.content_margin_left))
	return title


## Gives a card FieldPanel.card() made, or any panel, a pastel of its own. `inside` may be the column in it.
static func paint(inside: Control, color: Color) -> void:
	var holder := (inside if inside is PanelContainer else inside.get_parent()) as PanelContainer
	holder.add_theme_stylebox_override(&"panel", pastel_box(color))


static func pastel_box(color: Color) -> StyleBoxFlat:
	var out: StyleBoxFlat = card_box(color.lerp(Color.WHITE, 0.62))
	out.border_color = color.darkened(0.12)
	return out


## A small colored label, like the sticker on an instrument.
static func tag_box(fill: Color) -> StyleBoxFlat:
	var out: StyleBoxFlat = ScopeTheme.box(fill, fill.darkened(0.28), 2, 9, 5)
	out.content_margin_left = 12
	out.content_margin_right = 12
	return out


# --- The switch's slide, the slider's knob and the list's arrow ------------------------------------------

## Drawn once, in code, at twice the size it is shown.
static func _switch(on: bool) -> Texture2D:
	var size := Vector2(60, 32)
	return _drawn(size, func(at: Vector2) -> Color:
		var r: float = size.y / 2.0
		var body: float = Vector2(at.x - clampf(at.x, r, size.x - r), at.y - r).length() - (r - 1.0)
		var knob: float = at.distance_to(Vector2(size.x - r if on else r, r)) - (r - 5.0)
		var fill: Color = ScopeTheme.CARD_OK if on else NotebookSticker.PENCIL
		if knob < 1.0:
			fill = fill.lerp(Color.WHITE, clampf(0.5 - knob, 0.0, 1.0))
		return Color(fill, clampf(0.5 - body, 0.0, 1.0)))


## The small point on a key that drops a list down.
static func _arrow() -> Texture2D:
	return _drawn(Vector2(24, 24), func(at: Vector2) -> Color:
		var side: float = absf(at.x - 12.0)
		var far: float = at.distance_to(Vector2(12.0 + signf(at.x - 12.0) * clampf((side - at.y + 16.0) / 2.0, 0.0, 7.0), 16.0 - clampf((side - at.y + 16.0) / 2.0, 0.0, 7.0)))
		return Color(TITLE_INK, clampf(2.4 - far, 0.0, 1.0)))


static func _knob() -> Texture2D:
	return _drawn(Vector2(30, 30), func(at: Vector2) -> Color:
		var far: float = at.distance_to(Vector2(15, 15))
		return Color(NotebookPaper.CLOTH_DARK.lerp(HONEY, clampf(11.0 - far, 0.0, 1.0)), clampf(14.5 - far, 0.0, 1.0)))


static func _drawn(size: Vector2, paint: Callable) -> Texture2D:
	var image := Image.create_empty(int(size.x) * 2, int(size.y) * 2, false, Image.FORMAT_RGBA8)
	for y: int in image.get_height():
		for x: int in image.get_width():
			image.set_pixel(x, y, paint.call(Vector2(x + 0.5, y + 0.5) / 2.0))
	var out: ImageTexture = ImageTexture.create_from_image(image)
	out.set_size_override(Vector2i(size))
	return out
