class_name DomeShell
extends RefCounted
## The one frame of the dome's panels: a sheet of the notebook's paper (PaperTheme) with the
## panel's picture by its title, the content, and a foot with the panel's own act on the left and
## CLOSE on the right. It also has their small parts: cards, state chips, row keys, tabs and the
## primary button.
## A state is a word in a chip, never a colour alone. Every size and colour here is a [PLACEHOLDER].

## The panels' widths: one form, a list, two gauges side by side.
const NARROW: float = 640.0
const WIDE: float = 980.0
const WIDER: float = 1240.0
## Under this height (larger text leaves a lower screen) the frame gives its own room to the content.
const LOW_SCREEN: float = 1000.0
## Colours of a chip: good, needs care, bad, and neither.
const GOOD: Color = PaperTheme.GREEN
const CARE: Color = PaperTheme.HONEY
const BAD: Color = PaperTheme.PEACH
const OFF: Color = NotebookPaper.PAPER
const PLAIN: Color = Color.WHITE
## The picture before a row's words, and how far the row's strip of colour goes past it.
const PICTURE_PX: float = 34.0
const STRIP := Vector2(9.0, 3.0)
## The room beside the words of a row's key, as the theme has it.
const KEY_ROOM: float = 10.0

var panel := PanelContainer.new()
## The content.
var body := VBoxContainer.new()
## The panel's own act goes before CLOSE.
var foot := HBoxContainer.new()
var close: CloseKey
var _owner: Control
var _title := Label.new()
## The title's size on a full screen and on a low one.
var _title_sizes := Vector2i(PaperTheme.TITLE_SIZE, 34)
var _outer := VBoxContainer.new()
var _glass_box: StyleBoxFlat
## Lists that scroll: [ScrollContainer, share of the screen, most].
var _lists: Array[Array] = []
## The holder of a panel that stands low (stand_low), and the width it would like.
var _low: MarginContainer
var _wide: float = 0.0


## CLOSE with its key, and the pad's button while a pad is in use.
class CloseKey extends Button:
	var _glyph: Label = ScopeTheme.badge(&"ui_cancel")

	func _init() -> void:
		text = "CLOSE  (%s)" % Controls.key_label(&"ui_cancel")
		name = &"Close"
		add_theme_font_size_override(&"font_size", 20)
		size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
		add_child(_glyph)

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			ScopeTheme.refresh_badge(_glyph)


## Builds the frame in `owner`, a full-screen Control: owner, a CenterContainer, the shell.
## `picture` (a PaperSticker) stands by the title, in `color`.
func _init(owner: Control, title: String, width: float, picture: StringName, color: Color) -> void:
	_owner = owner
	owner.theme = PaperTheme.theme()
	owner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	owner.mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	owner.add_child(center)
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size.x = width
	center.add_child(panel)
	panel.add_child(_outer)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	_title.text = title
	_title.theme_type_variation = ScopeTheme.TITLE
	header.add_child(_title)
	PaperTheme.dress_title(_title, picture, color)
	_outer.add_child(header)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	_glass_box = owner.theme.get_stylebox(&"panel", ScopeTheme.GLASS).duplicate()
	glass.add_theme_stylebox_override(&"panel", _glass_box)
	_outer.add_child(glass)
	glass.add_child(body)
	foot.add_theme_constant_override(&"separation", 12)
	_outer.add_child(foot)
	close = CloseKey.new()
	foot.add_child(close)
	PaperTheme.ink_badge(close._glyph)
	fit()


## Gives the content its room on this screen. Call it from the panel's open(): the text size may
## have changed since.
func fit() -> void:
	var tall: float = _owner.get_viewport_rect().size.y if _owner.is_inside_tree() else LOW_SCREEN
	var low: bool = tall < LOW_SCREEN
	_title.add_theme_font_size_override(&"font_size", _title_sizes.y if low else _title_sizes.x)
	_outer.add_theme_constant_override(&"separation", 8 if low else 12)
	body.add_theme_constant_override(&"separation", 6 if low else 12)
	_glass_box.set_content_margin_all(10 if low else 16)
	for row: Array in _lists:
		var most: float = row[2] if row[2] > 0.0 else (row[0].get_child(0) as Control).get_combined_minimum_size().y
		(row[0] as ScrollContainer).custom_minimum_size.y = minf(roundf(tall * row[1]), most)
	if _low != null:
		_stand()


## Stands the panel low, over the hint line, and no longer in the middle: beside the dome's status
## card where there is one (it is too tall to stand under it), else at the left edge. So the card
## and the tank the camera has gone up to stay in sight (TankCloseup). fit() gives it its place.
func stand_low() -> void:
	var middle: Control = panel.get_parent()
	middle.remove_child(panel)
	_owner.remove_child(middle)
	middle.free()
	_low = MarginContainer.new()
	_low.add_theme_constant_override(&"margin_bottom", int(TankCloseup.PANEL_FOOT_PX))
	_low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_owner.add_child(_low)
	_wide = panel.custom_minimum_size.x
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_low.add_child(panel)
	fit()


## Right of the status card, and no wider than the screen has room for there.
func _stand() -> void:
	var left: float = TankCloseup.PANEL_EDGE_PX
	var card: Control = TankCloseup.status_card(_owner) if _owner.is_inside_tree() else null
	if card != null:
		left = card.get_global_rect().end.x + TankCloseup.GAP_PX
	var wide: float = _wide
	if _owner.is_inside_tree():
		wide = minf(_wide, _owner.get_viewport_rect().size.x - left - TankCloseup.PANEL_EDGE_PX)
	if int(left) != _low.get_theme_constant(&"margin_left"):
		_low.add_theme_constant_override(&"margin_left", int(left))
	if not is_equal_approx(panel.custom_minimum_size.x, wide):
		panel.custom_minimum_size.x = wide


## Puts the panel's own act in the foot, left of CLOSE.
func act(button: Button) -> void:
	foot.add_child(button)
	foot.move_child(button, close.get_index())


## A list in `into` that scrolls and follows the focus: `share` of the screen high, at most `most`.
## With `most` 0 it is never higher than its rows.
## Returns its rows' box.
func list(into: Control, share: float, most: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	into.add_child(scroll)
	var room: MarginContainer = FieldPanel.ring_room(scroll)
	_lists.append([scroll, share, most])
	if most <= 0.0:
		room.minimum_size_changed.connect(fit)
	fit()
	return FieldPanel.stack(room, 8)


## A card in `into`, in a pastel of `color`, with a heading and its `picture` when it has a name.
## Returns the box for its rows. A card of strips stays PLAIN, so their colours stand out.
static func card(into: Control, color: Color = PLAIN, heading: String = "", picture: StringName = &"") -> VBoxContainer:
	var holder := PanelContainer.new()
	holder.theme_type_variation = ScopeTheme.CARD
	if color != PLAIN:
		PaperTheme.paint(holder, color)
	into.add_child(holder)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	holder.add_child(box)
	if heading != "":
		box.add_child(head(heading, picture, color))
	return box


## A card's heading in the notebook's hand, with its picture. A long one takes a second line.
static func head(text: String, picture: StringName, color: Color) -> Label:
	var out: Label = PaperTheme.heading(text, picture, color)
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return out


## A row's words with a picture before them.
static func words(text: String, picture: StringName, color: Color, font_size: int = 20) -> Label:
	var out: Label = ScopeTheme.label(text, PaperTheme.INK, font_size)
	var room := StyleBoxEmpty.new()
	room.content_margin_left = PICTURE_PX + 10.0
	out.add_theme_stylebox_override(&"normal", room)
	out.custom_minimum_size.y = PICTURE_PX
	out.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	PaperTheme.pin(out, PaperSticker.new(picture, color, PICTURE_PX), 0.0)
	return out


## Lays a row on a strip of its own pastel. The strip goes a little past the row, so a list of them
## needs at least 10 pixels between its rows.
static func strip(line: Control, color: Color) -> Control:
	var face: StyleBoxFlat = PaperTheme.pastel_box(color)
	line.draw.connect(func() -> void: line.draw_style_box(face, Rect2(-STRIP, line.size + STRIP * 2.0)))
	return line


## A row: `label` takes the room, `after` stand behind it, in the middle of its height.
static func row(label: Label, after: Array[Control]) -> HBoxContainer:
	var out := HBoxContainer.new()
	out.add_theme_constant_override(&"separation", 10)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.add_child(label)
	for part: Control in after:
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		out.add_child(part)
	return out


## The key of one row: smaller than the panel's own buttons, so a list stays short.
static func key(text: String) -> Button:
	var out: Button = ScopeTheme.button(text)
	out.theme_type_variation = ScopeTheme.PHONE_KEY
	return out


## A key over the whole width whose words may need a second line.
static func long_key(text: String) -> Button:
	var out: Button = key(text)
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return out


## Makes `button` the one that stands out. For the act a panel is for, not for each row of a list.
static func primary(button: Button) -> Button:
	if button.theme_type_variation == &"":
		button.theme_type_variation = ScopeTheme.MAIN_KEY
		return button
	PaperTheme.tint(button, PaperTheme.GREEN, KEY_ROOM, KEY_ROOM)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		var face := button.get_theme_stylebox(state) as StyleBoxFlat
		face.border_color = PaperTheme.GOOD
		face.set_border_width_all(3)
		face.border_width_bottom = 5
	return button


## A row's key in the green of a choice that goes ahead.
static func go(button: Button) -> Button:
	PaperTheme.tint(button, PaperTheme.GREEN, KEY_ROOM, KEY_ROOM)
	return button


## A page's tab in its own colour. The open one is disabled, as the panels' own code has it, and looks
## open: it keeps its colour and has a dark edge, and is not a key that has gone grey.
static func tab(text: String, color: Color) -> Button:
	var out: Button = ScopeTheme.button(text)
	PaperTheme.tint(out, color, 14.0, 14.0)
	PaperTheme.keep_on(out, color)
	return out


## A state in a word.
static func chip(text: String, tone: Color) -> PanelContainer:
	var out: PanelContainer = FieldPanel.chip()
	FieldPanel.set_chip(out, text, tone)
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return out


## Changes a chip that stays, and only when it says something else. No text hides it.
static func set_chip(holder: PanelContainer, text: String, tone: Color) -> void:
	holder.visible = text != ""
	FieldPanel.set_chip(holder, text, tone)
