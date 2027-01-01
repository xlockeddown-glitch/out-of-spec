class_name FieldPanel
extends RefCounted
## The notebook sheet (PaperTheme) for the panels of everyday use: the actions menu, the
## controls guide, co-op, the trader, the fabrication bench, pets, the fuel pump, the shuttle,
## Kestrel's case and the small games. It builds the title with its picture, the card under it
## and the row of keys, where CLOSE is always the last one, on the right. The pieces a panel puts
## on the card are here too. Every size and shade is a [PLACEHOLDER].

const TITLE_SIZE: int = 50
const BODY: int = 20
const SMALL: int = 18
## The space a focus ring takes around what it is on.
const RING_ROOM: int = ScopeTheme.FOCUS_BORDER + 5

var panel: PanelContainer
var title: Label
## The picture beside the title. A panel built by build_scope() has none.
var sticker: PaperSticker
## The header's right end: a chip or a short line.
var header: HBoxContainer
## What the panel shows, on the card.
var body: VBoxContainer
## The keys under the card.
var footer: HBoxContainer
## The line left of the keys.
var note: Label


## Fills `host` (a full-screen Control) with the sheet, `width` wide at least. `picture` is the
## PaperSticker beside the title. With `shade` the screen behind it goes dark.
static func build(host: Control, words: String, width: float, shade: bool = false,
		picture: StringName = &"paper", color: Color = PaperTheme.HONEY) -> FieldPanel:
	var made: FieldPanel = _shell(host, PaperTheme.theme(), words, width, shade)
	made.sticker = PaperTheme.dress_title(made.title, picture, color)
	return made


## The same panel in the instrument's enamel and dark glass, for the story's cards: they draw
## their own pictures in light on dark.
static func build_scope(host: Control, words: String, width: float) -> FieldPanel:
	return _shell(host, ScopeTheme.theme(), words, width, true)


static func _shell(host: Control, theme: Theme, words: String, width: float, shade: bool) -> FieldPanel:
	var made := FieldPanel.new()
	host.theme = theme
	if shade:
		var dark := ColorRect.new()
		dark.color = PaperPanel.SHADE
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
	made.note = ScopeTheme.label("", PaperTheme.MUTED, SMALL)
	made.note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.footer.add_child(made.note)
	return made


## A key in the row under the card. CLOSE goes in last.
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
	if button.get_theme_color(&"font_color", &"Label") == PaperTheme.INK:
		PaperTheme.ink_badge(badge)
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


# --- Pieces on the card ----------------------------------------------------------------

static func stack(parent: Node, separation: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", separation)
	parent.add_child(column)
	return column


## A card of its own, and the column in it.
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


## Room around what a list scrolls, so the focus ring is not cut off at its edges.
static func ring_room(scroll: ScrollContainer) -> MarginContainer:
	var room := RingRoom.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		room.add_theme_constant_override(side, RING_ROOM)
	scroll.add_child(room)
	return room


## A list that follows the focus stops as soon as the picked thing itself is in view, flush with an
## edge in the middle of the list. This scrolls the last few pixels, so its ring is whole too.
class RingRoom extends MarginContainer:
	# The list listens once it is ready. This comes after it, so it adds to what the list did.
	func _enter_tree() -> void:
		if get_parent().is_node_ready():
			_listen()
		else:
			get_parent().ready.connect(_listen, CONNECT_ONE_SHOT)

	func _listen() -> void:
		if is_inside_tree() and not get_viewport().gui_focus_changed.is_connected(_follow):
			get_viewport().gui_focus_changed.connect(_follow)

	func _exit_tree() -> void:
		if get_viewport().gui_focus_changed.is_connected(_follow):
			get_viewport().gui_focus_changed.disconnect(_follow)

	func _follow(focus: Control) -> void:
		if (get_parent() as ScrollContainer).follow_focus and is_ancestor_of(focus):
			show_ring()

	func show_ring() -> void:
		var focus: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if focus == null or not is_ancestor_of(focus):
			return
		var list := get_parent() as ScrollContainer
		var at: Rect2 = (get_global_transform().affine_inverse() * focus.get_global_transform() * Rect2(Vector2.ZERO, focus.size)).grow(RING_ROOM)
		if at.size.y > list.size.y:
			return
		list.scroll_vertical = clampi(list.scroll_vertical, ceili(at.end.y - list.size.y), floori(at.position.y))


## Shows `lines` in `box`, one label each, and `why` (one of them, or "") in the color that asks
## for care. Labels are made or freed only when their number changes, so a panel that looks again
## twice a second doesn't build its rows each time. `ink` and `loud` are for a box on dark glass.
static func set_lines(box: Container, lines: Array, why: String = "", font_size: int = SMALL,
		ink: Color = PaperTheme.INK, loud: Color = PaperTheme.WARN) -> void:
	while box.get_child_count() > lines.size():
		var last: Node = box.get_child(box.get_child_count() - 1)
		box.remove_child(last)
		last.queue_free()
	while box.get_child_count() < lines.size():
		box.add_child(ScopeTheme.label("", ink, font_size))
	for i: int in lines.size():
		var label := box.get_child(i) as Label
		var color: Color = loud if why != "" and str(lines[i]) == why else ink
		if label.text != str(lines[i]):
			label.text = str(lines[i])
		if label.get_theme_color(&"font_color") != color:
			label.add_theme_color_override(&"font_color", color)


## A small colored label. `set_chip` gives it its words and its color.
static func chip() -> PanelContainer:
	var holder := PanelContainer.new()
	holder.add_child(ScopeTheme.label("", PaperTheme.INK, SMALL))
	(holder.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_OFF
	return holder


## Sets a chip's words and color. Does nothing when they are the same.
static func set_chip(holder: PanelContainer, words: String, color: Color) -> void:
	var label := holder.get_child(0) as Label
	var face := holder.get_theme_stylebox(&"panel") as StyleBoxFlat
	if label.text == words and face != null and face.bg_color == color:
		return
	label.text = words
	holder.add_theme_stylebox_override(&"panel", PaperTheme.tag_box(color))


## A flat key for a long list: the page's other keys are too tall for one.
static func row_key(words: String, height: float = 38.0) -> Button:
	var button: Button = ScopeTheme.button(words)
	button.theme_type_variation = ScopeTheme.ROW_KEY
	button.custom_minimum_size.y = height
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button


## Marks the panel's one main key, or takes the mark off again.
static func set_primary(button: Button, on: bool = true) -> void:
	var was: StringName = button.get_meta(&"plain_kind", &"") if is_primary(button) else button.theme_type_variation
	button.set_meta(&"plain_kind", was)
	button.theme_type_variation = ScopeTheme.MAIN_KEY if on else was


static func is_primary(button: Button) -> bool:
	return button.theme_type_variation == ScopeTheme.MAIN_KEY


## For a key that says itself why it is grey: the reason must stay easy to read.
static func says_why(button: Button) -> void:
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)


## The tabs of a TabContainer, as the notebook's dividers.
static func dress_tabs(tabs: TabContainer) -> void:
	tabs.add_theme_font_override(&"font", ScopeTheme.body_font())
	tabs.add_theme_font_size_override(&"font_size", 22)
	tabs.add_theme_constant_override(&"side_margin", 0)
	tabs.add_theme_stylebox_override(&"panel", ScopeTheme.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0, 0))
	for state: StringName in [&"tab_selected", &"tab_unselected", &"tab_hovered"]:
		var on: bool = state == &"tab_selected"
		var face: StyleBoxFlat = ScopeTheme.box(PaperTheme.PEACH if on else NotebookPaper.PAPER if state == &"tab_unselected" else NotebookUI.HIGHLIGHTER,
			NotebookPaper.CLOTH_DARK if on else NotebookPaper.PAPER_EDGE.darkened(0.16), 3 if on else 2, 12, 6)
		face.content_margin_left = 18
		face.content_margin_right = 18
		tabs.add_theme_stylebox_override(state, face)
	tabs.add_theme_stylebox_override(&"tab_focus", PaperTheme.ring())
	for part: StringName in [&"font_selected_color", &"font_unselected_color", &"font_hovered_color"]:
		tabs.add_theme_color_override(part, PaperTheme.INK)


## A small table: what is needed beside what is held. Each row is
## [name, needed, held, enough]; what falls short has the color that asks for care.
static func fill_needs(grid: GridContainer, rows: Array) -> void:
	for child: Node in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 24)
	for words: String in ["", "NEEDS", "YOU HOLD"]:
		_cell(grid, words, PaperTheme.MUTED, SMALL)
	for row: Array in rows:
		_cell(grid, row[0], PaperTheme.INK, BODY)
		_cell(grid, row[1], PaperTheme.INK, BODY)
		_cell(grid, row[2], PaperTheme.GOOD if row[3] else PaperTheme.WARN, BODY)


static func _cell(grid: GridContainer, words: String, color: Color, font_size: int) -> void:
	var label: Label = ScopeTheme.label(words, color, font_size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_stretch_ratio = 2.0 if grid.get_child_count() % 3 == 0 else 1.0
	grid.add_child(label)
