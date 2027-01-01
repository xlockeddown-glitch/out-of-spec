class_name MessagesUI
extends CanvasLayer
## What people said on the phone, to read again (Letters): newest first, under the day it came. The names
## on top show one person at a time. It shows the farm's list and changes nothing, so a guest reads the
## host's, without what was for somebody else alone.
## The actions menu opens it. Left and right move along the names to CLOSE, and the name the ring is on is
## the one shown; up and down scroll. Words, sizes and speeds are [PLACEHOLDER].

const GROUP: StringName = &"messages_screen"
const TITLE: String = "MESSAGES (what people wrote)"
const ALL: String = "ALL"
const EMPTY: String = "Nobody has written yet."
const EARLIER: String = "EARLIER"
const HINT: String = "%s and %s scroll, %s and %s pick a name, %s closes."
const WIDTH: float = 1180.0
## How wide the names stand beside the words, px.
const NAME_PX: float = 170.0
## What the page needs beside its list, and the edge it keeps clear, px.
const CHROME_PX: float = 330.0
const LIST_MAX_PX: float = 720.0
## A press scrolls this far, px. Held for HOLD_S, it goes on at SPEED, px per second.
const STEP: float = 80.0
const HOLD_S: float = 0.3
const SPEED: float = 1100.0

## Whose messages show, "" for everybody's.
var shown_who: String = ""

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _held_s: float = 0.0
var _root := Control.new()
var _shell: FieldPanel
var _names := HFlowContainer.new()
var _scroll := ScrollContainer.new()
var _list: VBoxContainer
var _close: Button


## Not over another panel.
static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree):
		return false
	(tree.current_scene if tree.current_scene != null else from).add_child(MessagesUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(_root)
	_shell = FieldPanel.build(_root, "MESSAGES", WIDTH, true)
	(_root.get_child(0) as ColorRect).color = PaperPanel.SHADE
	PaperTheme.dress(_root, _shell, &"letter", PaperTheme.BLUE)
	_names.add_theme_constant_override(&"h_separation", 8)
	_names.add_theme_constant_override(&"v_separation", 8)
	_shell.body.add_child(_names)
	# How many rows the names take is known only once they have their width.
	_names.minimum_size_changed.connect(_fit)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shell.body.add_child(_scroll)
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_theme_constant_override(&"margin_right", 10)  # clear of the scroll bar
	_scroll.add_child(room)
	_list = FieldPanel.stack(room, 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close = _shell.close_key("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"), close)
	PaperTheme.tint(_close, PaperTheme.PEACH, 38, 38)
	PaperTheme.ink_badge(_close.get_node(^"PadGlyph") as Label)
	get_viewport().size_changed.connect(_fit)
	GameState.letters_changed.connect(_refresh)
	GameState.farm_loaded.connect(_refresh)
	_refresh()
	name_keys()[0].grab_focus()


## As tall as the window leaves room for, so the page keeps its size from one name to the next.
func _fit() -> void:
	_scroll.custom_minimum_size.y = clampf(get_viewport().get_visible_rect().size.y - CHROME_PX - _names.get_combined_minimum_size().y, 120.0, LIST_MAX_PX)


# --- The page -------------------------------------------------------------------------

## The keys of the names: ALL, then whoever wrote.
func name_keys() -> Array[Button]:
	var found: Array[Button] = []
	for child: Node in _names.get_children():
		found.append(child as Button)
	return found


## Draws the page afresh. The name, the ring and the scroll stay where they are.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var rows: Array[Dictionary] = Letters.of(GameState, GameState.local_player_id)
	var who: Array[String] = Letters.names(rows)
	who.sort()
	who.push_front("")
	if not shown_who in who:
		shown_who = ""
	if name_keys().map(func(key: Button) -> String: return key.get_meta(&"who")) != who:
		_make_names(who)
	for key: Button in name_keys():
		var who_key: String = key.get_meta(&"who")
		PaperTheme.mark(key, PaperTheme.HONEY if who_key == "" else Letters.color(who_key), who_key == shown_who)
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var day: Variant = null
	for row: Dictionary in rows:
		if shown_who != "" and row["who"] != shown_who:
			continue
		if day == null or day != row["day"]:
			day = row["day"]
			_list.add_child(_day_slip(EARLIER if day == Letters.EARLIER else "DAY %d" % day))
		_add_row(row)
	if rows.is_empty():
		_list.add_child(ScopeTheme.label(EMPTY, PaperTheme.MUTED, FieldPanel.BODY))
	_fit()


func _make_names(who: Array[String]) -> void:
	var held: Button = get_viewport().gui_get_focus_owner() as Button
	var ring: bool = held != null and _names.is_ancestor_of(held)
	for child: Node in _names.get_children():
		_names.remove_child(child)
		child.queue_free()
	for name: String in who:
		var key: Button = ScopeTheme.button(ALL if name == "" else name.to_upper())
		key.set_meta(&"who", name)
		key.focus_entered.connect(_show_only.bind(name))
		_names.add_child(key)
		if ring and name == shown_who:
			key.grab_focus()


func _show_only(who: String) -> void:
	if who == shown_who:
		return
	shown_who = who
	_refresh()
	_scroll.scroll_vertical = 0


func _add_row(row: Dictionary) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 14)
	_list.add_child(line)
	var name: Label = ScopeTheme.label(row["who"], PaperTheme.INK, FieldPanel.BODY)
	name.custom_minimum_size.x = NAME_PX
	name.size_flags_vertical = Control.SIZE_SHRINK_BEGIN  # beside the first of several lines
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# A pill in the color the name has everywhere else.
	name.add_theme_stylebox_override(&"normal", _bubble(Letters.color(row["who"]), 6.0))
	line.add_child(name)
	var words: Label = ScopeTheme.label(PlayerText.glue(row["text"]), PaperTheme.INK, FieldPanel.BODY)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_stylebox_override(&"normal", _bubble(Color.WHITE.lerp(Letters.color(row["who"]), 0.3), 9.0))
	line.add_child(words)


## The day, hand-lettered on a slip of yellow paper.
static func _day_slip(words: String) -> Label:
	var out: Label = ScopeTheme.label(words, PaperTheme.TITLE_INK, PaperTheme.HEADING_SIZE)
	out.add_theme_font_override(&"font", NotebookUI.hand_font())
	out.autowrap_mode = TextServer.AUTOWRAP_OFF
	out.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	out.add_theme_stylebox_override(&"normal", PaperTheme.tag_box(NotebookUI.NOTE))
	return out


static func _bubble(fill: Color, high: float) -> StyleBoxFlat:
	var out: StyleBoxFlat = ScopeTheme.box(fill, fill.darkened(0.2), 2, 16, high)
	out.content_margin_left = 14
	out.content_margin_right = 14
	return out


# --- Keys and pad ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_name_the_keys()
	var axis: float = 0.0 if _closing or PlaytestNotes.is_typing() else Input.get_axis(&"ui_up", &"ui_down")
	_held_s = 0.0 if is_zero_approx(axis) else _held_s + delta
	if _held_s > HOLD_S:
		_scroll.scroll_vertical += roundi(axis * SPEED * delta)


func _name_the_keys() -> void:
	var text: String = HINT % [Controls.prompt(&"ui_up"), Controls.prompt(&"ui_down"), Controls.prompt(&"ui_left"),
		Controls.prompt(&"ui_right"), Controls.prompt(&"ui_cancel")]
	if _shell.note.text != text:
		_shell.note.text = text


## Every key and pad press stays on the page.
func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
	elif event.is_action_pressed(&"ui_down"):
		_scroll.scroll_vertical += roundi(STEP)
	elif event.is_action_pressed(&"ui_up"):
		_scroll.scroll_vertical -= roundi(STEP)
	elif event.is_action_pressed(&"ui_page_down"):
		_scroll.scroll_vertical += roundi(_scroll.size.y * 0.9)
	elif event.is_action_pressed(&"ui_page_up"):
		_scroll.scroll_vertical -= roundi(_scroll.size.y * 0.9)
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		_step(-1)
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		_step(1)
	elif event.is_action_pressed(&"ui_accept") and get_viewport().gui_get_focus_owner() == _close:
		close()


## Along the names, then CLOSE. It stops at the ends.
func _step(by: int) -> void:
	var stops: Array[Button] = name_keys()
	stops.append(_close)
	var at: int = stops.find(get_viewport().gui_get_focus_owner() as Button)
	stops[0 if at < 0 else clampi(at + by, 0, stops.size() - 1)].grab_focus()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()
