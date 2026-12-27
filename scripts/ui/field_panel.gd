class_name FieldPanel
extends RefCounted
## The instrument shell (ScopeTheme) for the panels of everyday use: the actions menu, the
## controls guide, co-op, the trader, the fabrication bench, pets, the fuel pump, the shuttle
## and Kestrel's case. It builds the terracotta header, the dark glass and the row of keys
## under it, where CLOSE is always the last one, on the right. The pieces a panel puts on the
## glass are here too. Every size and shade is a [PLACEHOLDER].

const TITLE_SIZE: int = 50
const BODY: int = 20
const SMALL: int = 18
## A label on the putty beside the keys: the light INK would vanish there.
const ON_PUTTY: Color = ScopeTheme.CARD_INK_MUTED

var panel: PanelContainer
var title: Label
## The header's right end: a chip or a short line.
var header: HBoxContainer
## What the panel shows, on the glass.
var body: VBoxContainer
## The keys under the glass.
var footer: HBoxContainer
## The line left of the keys.
var note: Label

static var _faces: Dictionary[StringName, StyleBoxFlat] = {}


## Fills `host` (a full-screen Control) with the shell, `width` wide at least. With `shade`
## the screen behind it goes dark.
static func build(host: Control, words: String, width: float, shade: bool = false) -> FieldPanel:
	var made := FieldPanel.new()
	host.theme = ScopeTheme.theme()
	if shade:
		var dark := ColorRect.new()
		dark.color = Color(0, 0, 0, 0.55)
		dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		host.add_child(dark)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(center)
	made.panel = PanelContainer.new()
	made.panel.theme_type_variation = ScopeTheme.SHELL
	made.panel.custom_minimum_size.x = width
	center.add_child(made.panel)
	var column: VBoxContainer = stack(made.panel, 10)
	var plate := PanelContainer.new()
	plate.theme_type_variation = ScopeTheme.HEADER
	column.add_child(plate)
	made.header = HBoxContainer.new()
	made.header.add_theme_constant_override(&"separation", 16)
	plate.add_child(made.header)
	made.title = Label.new()
	made.title.text = words
	made.title.theme_type_variation = ScopeTheme.TITLE
	made.title.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	made.title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.header.add_child(made.title)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	column.add_child(glass)
	made.body = stack(glass, 10)
	made.footer = HBoxContainer.new()
	made.footer.add_theme_constant_override(&"separation", 12)
	column.add_child(made.footer)
	made.note = ScopeTheme.label("", ON_PUTTY, SMALL)
	made.note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.footer.add_child(made.note)
	return made


## A key in the row under the glass. CLOSE goes in last.
func key(words: String, pressed: Callable) -> Button:
	var button: Button = ScopeTheme.button(words)
	button.pressed.connect(pressed)
	footer.add_child(button)
	return button


## The CLOSE key. On a pad it wears the badge of the button that does the same.
func close_key(words: String, pressed: Callable) -> Button:
	var button: Button = key(words, pressed)
	close_badge(button)
	return button


static func close_badge(button: Button) -> void:
	var badge: Label = ScopeTheme.badge(&"ui_cancel")
	button.add_child(badge)
	button.add_child(BadgeKeeper.new(badge))
	# Keep the same space as devices change so the keys beside Close stay put.
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
		var face: StyleBox = button.get_theme_stylebox(state).duplicate()
		face.content_margin_left = maxf(face.content_margin_left, 38)
		face.content_margin_right = maxf(face.content_margin_right, 38)
		button.add_theme_stylebox_override(state, face)


## Keeps a badge up to date while its key can be seen, so no panel has to.
class BadgeKeeper extends Node:
	var _badge: Label

	func _init(badge: Label) -> void:
		_badge = badge

	func _process(_delta: float) -> void:
		if (get_parent() as CanvasItem).is_visible_in_tree():
			ScopeTheme.refresh_badge(_badge)


# --- Pieces on the glass ---------------------------------------------------------------

static func stack(parent: Node, separation: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", separation)
	parent.add_child(column)
	return column


## A card on the glass, and the column in it.
static func card(parent: Node, separation: int = 6) -> VBoxContainer:
	var holder := PanelContainer.new()
	holder.theme_type_variation = ScopeTheme.CARD
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(holder)
	return stack(holder, separation)


## A row for cards that stand side by side.
static func side_by_side(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	parent.add_child(row)
	return row


static func heading(words: String) -> Label:
	return ScopeTheme.label(words, ScopeTheme.TEAL, SMALL)


## Room around what a list scrolls, so the focus ring is not cut off at its edges.
static func ring_room(scroll: ScrollContainer) -> MarginContainer:
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		room.add_theme_constant_override(side, ScopeTheme.FOCUS_BORDER + 5)
	scroll.add_child(room)
	return room


## Shows `lines` in `box`, one label each, and `why` (one of them, or "") in amber. Labels are
## made or freed only when their number changes, so a panel that looks again twice a second
## doesn't build its rows each time.
static func set_lines(box: Container, lines: Array, why: String = "", font_size: int = SMALL) -> void:
	while box.get_child_count() > lines.size():
		var last: Node = box.get_child(box.get_child_count() - 1)
		box.remove_child(last)
		last.queue_free()
	while box.get_child_count() < lines.size():
		box.add_child(ScopeTheme.label("", ScopeTheme.INK, font_size))
	for i: int in lines.size():
		var label := box.get_child(i) as Label
		var color: Color = ScopeTheme.AMBER if why != "" and str(lines[i]) == why else ScopeTheme.INK
		if label.text != str(lines[i]):
			label.text = str(lines[i])
		if label.get_theme_color(&"font_color") != color:
			label.add_theme_color_override(&"font_color", color)


## Sets a chip's words and colour. Does nothing when they are the same.
static func set_chip(chip: PanelContainer, words: String, color: Color) -> void:
	var label := chip.get_child(0) as Label
	if label.text == words and label.get_theme_color(&"font_color") == color:
		return
	label.text = words
	label.add_theme_color_override(&"font_color", color)
	chip.add_theme_stylebox_override(&"panel", ScopeTheme.chip_box(color))


## A flat key for the dark glass: the putty keys are too tall for a long list.
static func row_key(words: String, height: float = 38.0) -> Button:
	var button: Button = ScopeTheme.button(words)
	button.custom_minimum_size.y = height
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		button.add_theme_stylebox_override(state, _face(&"row_" + state))
	for color_name: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		button.add_theme_color_override(color_name, ScopeTheme.INK)
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.INK_MUTED)
	return button


## Marks the panel's one main key, or takes the mark off again.
static func set_primary(button: Button, on: bool = true) -> void:
	if on == button.has_theme_stylebox_override(&"normal"):
		return
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		if on:
			button.add_theme_stylebox_override(state, _face(&"main_" + state))
		else:
			button.remove_theme_stylebox_override(state)
	for color_name: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		if on:
			button.add_theme_color_override(color_name, ScopeTheme.ENAMEL_TOP)
		else:
			button.remove_theme_color_override(color_name)


## For a key that says itself why it is grey: the reason must stay easy to read.
static func says_why(button: Button) -> void:
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)


static func _face(kind: StringName) -> StyleBoxFlat:
	if _faces.is_empty():
		var fills: Dictionary = { &"row_normal": ScopeTheme.GLASS_CARD, &"row_hover": ScopeTheme.GLASS_LINE,
			&"row_pressed": ScopeTheme.GLASS_DEEP, &"row_disabled": ScopeTheme.SHADOW }
		for name: StringName in fills:
			var face: StyleBoxFlat = ScopeTheme.box(fills[name], ScopeTheme.GLASS_LINE, 1, 6, 4)
			face.border_width_bottom = 3 if name in [&"row_normal", &"row_hover"] else 1
			face.content_margin_left = 14
			face.content_margin_right = 14
			_faces[name] = face
		for state: StringName in [&"normal", &"hover", &"pressed"]:
			var face: StyleBoxFlat = ScopeTheme.theme().get_stylebox(state, &"Button").duplicate() as StyleBoxFlat
			face.bg_color = ScopeTheme.TERRA_DARK.lightened(0.1) if state == &"hover" else ScopeTheme.TERRA_DARK
			face.border_color = ScopeTheme.TERRA_DARK.darkened(0.4)
			_faces[&"main_" + state] = face
	return _faces[kind]


## The two tabs of a TabContainer, as keys on the glass.
static func dress_tabs(tabs: TabContainer) -> void:
	tabs.add_theme_font_override(&"font", ScopeTheme.display_font())
	tabs.add_theme_font_size_override(&"font_size", 22)
	tabs.add_theme_constant_override(&"side_margin", 0)
	tabs.add_theme_stylebox_override(&"panel", ScopeTheme.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0, 0))
	for state: StringName in [&"tab_selected", &"tab_unselected", &"tab_hovered"]:
		var on: bool = state == &"tab_selected"
		var face: StyleBoxFlat = ScopeTheme.box(ScopeTheme.ENAMEL_INSET if on else ScopeTheme.GLASS_CARD,
			ScopeTheme.ENAMEL_LIP if on else ScopeTheme.GLASS_LINE, 2, 6, 6)
		face.content_margin_left = 18
		face.content_margin_right = 18
		tabs.add_theme_stylebox_override(state, face)
	tabs.add_theme_stylebox_override(&"tab_focus", ScopeTheme.focus_box(6))
	tabs.add_theme_color_override(&"font_selected_color", ScopeTheme.SHADOW)
	tabs.add_theme_color_override(&"font_unselected_color", ScopeTheme.INK)
	tabs.add_theme_color_override(&"font_hovered_color", ScopeTheme.INK)


## A small table: what is needed beside what is held. Each row is
## [name, needed, held, enough]; what falls short is amber.
static func fill_needs(grid: GridContainer, rows: Array) -> void:
	for child: Node in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 24)
	for words: String in ["", "NEEDS", "YOU HOLD"]:
		_cell(grid, words, ScopeTheme.INK_MUTED, SMALL)
	for row: Array in rows:
		_cell(grid, row[0], ScopeTheme.INK, BODY)
		_cell(grid, row[1], ScopeTheme.INK, BODY)
		_cell(grid, row[2], ScopeTheme.TEAL if row[3] else ScopeTheme.AMBER, BODY)


static func _cell(grid: GridContainer, words: String, color: Color, font_size: int) -> void:
	var label: Label = ScopeTheme.label(words, color, font_size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_stretch_ratio = 2.0 if grid.get_child_count() % 3 == 0 else 1.0
	grid.add_child(label)
