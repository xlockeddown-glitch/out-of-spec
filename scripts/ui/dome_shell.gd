class_name DomeShell
extends RefCounted
## The one frame of the dome's panels: the ScopeTheme shell with a terracotta header, dark glass
## for the content, and a foot with the panel's own act on the left and CLOSE on the right. It
## also has their small parts: cards, state chips, row keys, tabs and the primary button.
## A state is a word in a chip, never a colour alone. Every size and colour here is a [PLACEHOLDER].
## A panel that gives the shell a picture stands on the notebook's paper instead (PaperTheme).

## The panels' widths: one form, a list, two gauges side by side.
const NARROW: float = 640.0
const WIDE: float = 980.0
const WIDER: float = 1240.0
## Under this height (larger text leaves a lower screen) the frame gives its own room to the content.
const LOW_SCREEN: float = 1000.0
## Colours of a chip: good, needs care, bad, and neither.
const GOOD: Color = ScopeTheme.TEAL
const CARE: Color = ScopeTheme.AMBER
const BAD: Color = ScopeTheme.RED
const OFF: Color = ScopeTheme.INK_DIM
## The primary button's face: the header's terracotta, light enough for dark letters.
const PRIMARY: Color = Color("#D98663")

var panel := PanelContainer.new()
## The content, on the glass.
var body := VBoxContainer.new()
## The panel's own act goes before CLOSE.
var foot := HBoxContainer.new()
var close: CloseKey
var _owner: Control
var _title := Label.new()
## The title's size on a full screen and on a low one.
var _title_sizes := Vector2i(50, 30)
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
## With a `picture` it is a sheet of paper, and the picture stands by the title in `color`.
func _init(owner: Control, title: String, width: float, picture: StringName = &"", color: Color = PaperTheme.HONEY) -> void:
	_owner = owner
	var paper: bool = picture != &""
	owner.theme = PaperTheme.theme() if paper else ScopeTheme.theme()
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
	if paper:
		PaperTheme.dress_title(_title, picture, color)
		_title_sizes = Vector2i(PaperTheme.TITLE_SIZE, 34)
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
	if paper:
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
		(row[0] as ScrollContainer).custom_minimum_size.y = minf(roundf(tall * row[1]), row[2])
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
## Returns its rows' box.
func list(into: Control, share: float, most: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	into.add_child(scroll)
	_lists.append([scroll, share, most])
	fit()
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override(&"separation", 8)
	scroll.add_child(rows)
	return rows


## A card in `into`, with a heading when it has a name. Returns the box for its rows.
static func card(into: Control, heading: String = "", edge: Color = ScopeTheme.GLASS_LINE) -> VBoxContainer:
	var holder := PanelContainer.new()
	holder.theme_type_variation = ScopeTheme.CARD
	if edge != ScopeTheme.GLASS_LINE:
		holder.add_theme_stylebox_override(&"panel", ScopeTheme.card_box(edge))
	into.add_child(holder)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	holder.add_child(box)
	if heading != "":
		box.add_child(head(heading))
	return box


## A card's heading, in the font of the titles.
static func head(text: String) -> Label:
	var out: Label = ScopeTheme.label(text, ScopeTheme.TEAL, 25)
	out.add_theme_font_override(&"font", ScopeTheme.display_font())
	return out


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
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var kind: StringName = button.theme_type_variation if button.theme_type_variation != &"" else &"Button"
		var face: StyleBoxFlat = ScopeTheme.theme().get_stylebox(state, kind).duplicate()
		face.bg_color = PRIMARY.lightened(0.15) if state == &"hover" else PRIMARY.darkened(0.12) if state == &"pressed" else PRIMARY
		face.border_color = ScopeTheme.TERRA_DARK
		button.add_theme_stylebox_override(state, face)
	return button


## A page's tab. The open one is disabled, as the panels' own code has it, and looks open: dark
## glass with a teal edge, not a key that has gone grey.
static func tab(text: String) -> Button:
	var out: Button = ScopeTheme.button(text)
	var face: StyleBoxFlat = ScopeTheme.theme().get_stylebox(&"disabled", &"Button").duplicate()
	face.bg_color = ScopeTheme.GLASS_CARD
	face.border_color = ScopeTheme.TEAL
	out.add_theme_stylebox_override(&"disabled", face)
	out.add_theme_color_override(&"font_disabled_color", ScopeTheme.INK)
	return out


## A state in a word.
static func chip(text: String, tone: Color) -> PanelContainer:
	var out: PanelContainer = ScopeTheme.chip(text, tone)
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return out


## Changes a chip that stays, and only when it says something else. No text hides it.
static func set_chip(holder: PanelContainer, text: String, tone: Color) -> void:
	holder.visible = text != ""
	var words: Label = holder.get_child(0)
	if words.text == text and (holder.get_theme_stylebox(&"panel") as StyleBoxFlat).border_color == tone:
		return
	words.text = text
	holder.add_theme_stylebox_override(&"panel", ScopeTheme.chip_box(tone))
