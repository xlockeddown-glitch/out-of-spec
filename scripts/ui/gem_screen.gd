class_name GemScreen
extends CanvasLayer
## What the gem instruments' screens share: the paper sheet, the stones from the pouch, the two pages,
## held keys and sticks, and moving the focus. Each screen adds its own middle and its own words.

const Art := preload("res://scripts/ui/gem_instrument_art.gd")
const SHEET := Vector2(1240, 620)
const BODY: int = 22
const KEY_H: float = 79.0
const INK := NotebookSticker.INK
const MINT := NotebookSticker.COLOURS[5]
const PEACH := NotebookSticker.COLOURS[0]
const HONEY := NotebookSticker.COLOURS[3]
const STICK_PUSH: float = 0.6
const STICK_REST: float = 0.3
## A held key or stick steps once, waits, then runs, and runs faster after a while.
const HOLD_WAIT: float = 0.35
const HOLD_FAST: float = 1.2
const SLOW_STEPS: float = 25.0
const FAST_STEPS: float = 120.0
const EMPTY: String = "Your gem pouch is empty. Find a rough stone and bring it here."
const WAITING: String = "Waiting for the host."

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
## The second page, where a player checks the instrument itself.
var _check: bool = false
var _index: int = -1
var _seen: String = ""
var _said: String = ""
var _card_color: Color = NotebookPaper.PAPER.lightened(0.68)
var _panel := PanelContainer.new()
var _list := VBoxContainer.new()
var _chart := VBoxContainer.new()
var _title: Label
var _message: Label
var _calibrated: Label
var _tabs: Array[Button] = []
var _close: Button
var _stones: Array[Button] = []
var _pushed: Dictionary[int, int] = {}
var _held: int = 0
var _held_for: float = 0.0
var _owed: float = 0.0
var _finger: bool = false
## The button that works for as long as it is held, while it is held.
var _holding: Button


## Puts `page` over the scene that `from` is in. True when a screen of this group is open.
static func open_page(from: Node, group: StringName, allowed: Callable, page: Callable) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(group) != null:
		return true
	if QuestsUI.other_panel_open(tree) or not allowed.call() or not _here():
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(page.call())
	return true


static func _here() -> bool:
	return GameState.place_of(GameState.local_player_id) == ZonePresence.DOME


# --- What each screen adds --------------------------------------------------------

func _build_middle(_body: Control) -> void:
	pass


## Back to the start with this stone or this page.
func _reset() -> void:
	_said = ""


func _show_check() -> void:
	pass


func _draw_chart() -> void:
	pass


func _update() -> void:
	pass


## The control that arrows turn while it has the focus.
func _knob() -> Control:
	return null


## True when that control is turned with up and down. Otherwise it is left and right.
func _upright() -> bool:
	return false


func _step(_by: int) -> void:
	pass


## Accept, pressed while the focus is on something that is not a button.
func _accept(_focused: Control) -> void:
	pass


func _stops() -> Array[Control]:
	return []


## Where the focus goes when the button it was on is gone.
func _fallback() -> Control:
	return _tabs[0]


func _dress_stone(button: Button, _row_now: Dictionary, selected: bool) -> void:
	button.add_theme_constant_override(&"icon_max_width", 64)
	button.set_pressed_no_signal(selected)


## The card for one stone. `tail` is extra words on the weight line, such as a cut. The home line is only there once the stone has a name.
func _stone_words(row: Dictionary, tail: String = "") -> String:
	var line := "%s\n%s%s" % [Gems.label(row), Gems.carats(row), tail]
	var home := Gems.home_line(row)
	if home != "":
		line += "\n" + home
	return line


# --- The sheet --------------------------------------------------------------------

## Called from a screen's _ready(). `tabs` holds a key and the words for each page.
func _build(group: StringName, title_words: String, tabs: Array[Array], list_wide: float, chart_wide: float) -> void:
	add_to_group(group)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(ScopeTheme.GLASS_DEEP, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_force_pass_scroll_events = false
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	Art.paper_panel(_panel)
	shade.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 14)
	column.add_child(header)
	Art.header_badge(header)
	_title = _text(header, title_words, NotebookPaper.CLOTH_DARK, 42)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.draw.connect(Art.flourish.bind(_title))
	for i: int in tabs.size():
		var tab := _button(header, tabs[i][0], tabs[i][1], _turn_page.bind(i))
		tab.toggle_mode = true
		_tabs.append(tab)
	_close = _button(header, "close", "Close", close)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 14)
	column.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = list_wide
	scroll.visible = list_wide > 0.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	Art.paper_scroll(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 8)
	scroll.add_child(_list)
	_build_middle(body)
	_chart.custom_minimum_size.x = chart_wide
	_chart.add_theme_constant_override(&"separation", 5)
	body.add_child(_chart)
	_message = _text(column, "", ScopeTheme.CARD_OK, 25)
	_calibrated = _text(column, "", INK, 20)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_calibrated.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	get_viewport().size_changed.connect(_fit)
	# Refit after wrapped text gets its final width.
	_panel.minimum_size_changed.connect(_fit, CONNECT_DEFERRED)
	GameState.gem_pouch_changed.connect(_refresh)
	GameState.farm_loaded.connect(close)
	CoopSession.lost.connect(close)
	_fit()
	_turn(false)
	(_stones[0] if not _stones.is_empty() else _tabs[-1] if not _tabs.is_empty() and _tabs[-1].visible else _close).grab_focus()


## The canvas is much larger than a phone's window, so the sheet grows to fill it.
func _fit() -> void:
	var extent: Vector2 = get_viewport().get_visible_rect().size
	var room: Vector2 = (extent - Vector2(24, 24)) / SHEET
	_panel.size = SHEET
	_panel.scale = Vector2.ONE * minf(room.x, room.y)
	_panel.position = (extent - SHEET * _panel.scale) / 2.0


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _text(parent: Control, words: String, color: Color = INK, pixels: int = BODY) -> Label:
	var label := NotebookUI._words(PlayerText.glue(words), color, pixels)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _note(parent: Control, words: String) -> Label:
	var note := _text(parent, words, INK, 24)
	note.add_theme_stylebox_override(&"normal", ScopeTheme.box(_card_color, NotebookPaper.PAPER_EDGE, 2, 18, 16))
	return note


func _button(parent: Control, key: String, words: String, action: Callable) -> Button:
	var button := NotebookUI._paper_button(PlayerText.glue(words), NotebookPaper.PAPER, false)
	var card: bool = key.begins_with("stone:") or key.begins_with("gem:")
	Art.paint(button, PEACH if key == "close" else _card_color if card else HONEY)
	Art.focus_ring(button)
	if card:
		button.add_theme_font_size_override(&"font_size", BODY)
	button.custom_minimum_size.y = KEY_H
	button.set_meta(&"station_key", key)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


## A button that steps once, and runs while a finger or the mouse holds it. Keys and pads press it once.
func _run_button(parent: Control, key: String, words: String, by: int) -> Button:
	var button := _button(parent, key, words, func() -> void:
		if not _finger:
			_step(by))
	button.button_down.connect(func() -> void:
		_finger = true
		_start(by))
	button.button_up.connect(_let_go, CONNECT_DEFERRED)
	return button


## A button that works while it is held, by a finger, the mouse, a key or a pad. Each press also calls `begin`.
func _hold_button(parent: Control, key: String, words: String, begin: Callable) -> Button:
	var button := _button(parent, key, words, func() -> void: pass)
	button.set_meta(&"begin", begin)
	button.button_down.connect(_hold.bind(button))
	button.button_up.connect(_let_go, CONNECT_DEFERRED)
	return button


func _hold(button: Button) -> void:
	if not _busy and not _closing:
		_holding = button
		(button.get_meta(&"begin") as Callable).call()


func _let_go() -> void:
	_finger = false
	_holding = null
	_held = 0


func _notification(what: int) -> void:
	# A key let go in another window is never heard of.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_let_go()


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


# --- The two pages ----------------------------------------------------------------

func _turn(check: bool) -> void:
	_turn_page(int(check))


func _turn_page(page: int) -> void:
	if _busy or _closing:
		return
	_check = page == 1
	_let_go()
	for i: int in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == page)
	_reset()
	_refresh()


## Builds the stones and the chart again, and keeps the focus where it was.
func _refresh() -> void:
	if _busy or _closing:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var key: String = str(focused.get_meta(&"station_key", "")) if focused != null and _panel.is_ancestor_of(focused) else ""
	_clear(_list)
	_stones.clear()
	if _check:
		_show_check()
	else:
		_list_stones()
	_draw_chart()
	_update()
	if key != "" and (not is_instance_valid(focused) or not focused.is_inside_tree() or not focused.is_visible_in_tree()):
		for stop: Control in _stops():
			if stop.get_meta(&"station_key", "") == key:
				stop.grab_focus()
				return
		_fallback().grab_focus()


func _list_stones() -> void:
	var rows: Array = Gems.pouch(GameState, GameState.local_player_id)
	# A sale or a find can move the picked stone along the pouch.
	if _index < 0 or _index >= rows.size() or Gems.base_stamp(rows[_index]) != _seen:
		var before: String = _seen
		_index = mini(0, rows.size() - 1)
		for i: int in rows.size():
			if Gems.base_stamp(rows[i]) == _seen:
				_index = i
				break
		_seen = Gems.base_stamp(rows[_index]) if _index >= 0 else ""
		if _seen != before:
			_reset()
	for i: int in rows.size():
		_stone_button(rows[i], i, _stone_words(rows[i]), i == _index)
	if rows.is_empty():
		_note(_list, EMPTY)


func _stone_button(row: Dictionary, index: int, words: String, selected: bool) -> void:
	var button := _button(_list, "stone:%d" % index, words, _pick.bind(index))
	button.icon = Gems.picture_of(row)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.toggle_mode = true
	_dress_stone(button, row, selected)
	_stones.append(button)


func _pick(index: int) -> void:
	if _busy or _closing:
		return
	_index = index
	_seen = Gems.base_stamp(_row())
	_reset()
	var rows: Array = Gems.pouch(GameState, GameState.local_player_id)
	for i: int in _stones.size():
		_dress_stone(_stones[i], rows[i], i == index)
	_draw_chart()
	_update()


func _row() -> Dictionary:
	var rows: Array = Gems.pouch(GameState, GameState.local_player_id)
	return rows[_index] if _index >= 0 and _index < rows.size() else {}


func _changed() -> void:
	_said = ""
	_update()


## Asks the host, and returns its answer. The caller refreshes and shows it.
## Returns null when the screen closed while it waited.
func _ask(command: StringName, args: Array) -> Variant:
	_busy = true
	_let_go()
	_update()
	_message.text = WAITING if FarmCommands.guest else ""
	var answer: String = str(await FarmCommands.request(command, args))
	if not is_inside_tree() or _closing:
		return null
	_busy = false
	return answer


## Shows the host's answer. A refresh can start the page over, so the words go in after it.
func _tell(words: String) -> void:
	_refresh()
	_said = words
	_update()


# --- Keys and pad -----------------------------------------------------------------

func _start(by: int) -> void:
	_held = by
	_held_for = 0.0
	_owed = 0.0
	_step(by)


## Runs a held key, stick or finger. Called from each screen's _process().
func _run(delta: float) -> void:
	if _held == 0 or _busy or not (_finger or (_knob() != null and _knob().has_focus())):
		_held = 0
		return
	_held_for += delta
	if _held_for < HOLD_WAIT:
		return
	_owed += delta * (FAST_STEPS if _held_for > HOLD_FAST else SLOW_STEPS)
	var whole: int = int(_owed)
	_owed -= whole
	if whole > 0:
		_step(_held * whole)


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _closing or event.is_echo():
		return
	if event is InputEventJoypadMotion:
		if not _fresh_push(event):
			return
	elif event.is_action_released(&"ui_down" if _upright() else &"ui_left") or event.is_action_released(&"ui_up" if _upright() else &"ui_right"):
		_held = 0
		return
	if event.is_action_released(&"ui_accept"):
		_holding = null
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	if _busy:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var push := Vector2i(int(event.is_action_pressed(&"ui_right")) - int(event.is_action_pressed(&"ui_left")),
		int(event.is_action_pressed(&"ui_down")) - int(event.is_action_pressed(&"ui_up")))
	var along: int = -push.y if _upright() else push.x
	# Shift+Tab also matches ui_focus_next, so ui_focus_prev is checked first.
	var tab: int = -1 if event.is_action_pressed(&"ui_focus_prev") else int(event.is_action_pressed(&"ui_focus_next"))
	if tab != 0:
		var stops: Array[Control] = _stops()
		stops[posmod(stops.find(focused) + tab, stops.size())].grab_focus()
	elif focused != null and focused == _knob() and along != 0:
		_start(along)
	elif push != Vector2i.ZERO:
		_go(focused, push)
	elif event.is_action_pressed(&"ui_accept"):
		if focused is Button and focused.has_meta(&"begin"):
			_hold(focused)
		elif focused is Button and _panel.is_ancestor_of(focused):
			(focused as Button).pressed.emit()
		else:
			_accept(focused)


## Moves the focus to the nearest stop on that side.
func _go(from: Control, push: Vector2i) -> void:
	if from == null or not _panel.is_ancestor_of(from) or not from.is_visible_in_tree():
		_stops()[0].grab_focus()
		return
	var here: Rect2 = from.get_global_rect()
	var best: Control = null
	var least: float = INF
	for stop: Control in _stops():
		var there: Rect2 = stop.get_global_rect()
		var gap: Vector2 = there.get_center() - here.get_center()
		var ahead: float = gap.dot(Vector2(push))
		# Past this control's own side, so a sideways push never lands in the same column.
		var clear: bool = (there.position.x >= here.end.x - 2.0 or there.end.x <= here.position.x + 2.0) if push.x != 0 \
			else (there.position.y >= here.end.y - 2.0 or there.end.y <= here.position.y + 2.0)
		if stop == from or ahead <= 0.0 or not clear:
			continue
		# How far it lies to the side. A wide control right above or below is 0 away.
		var aside: float = maxf(there.position.y - here.end.y, here.position.y - there.end.y) if push.x != 0 \
			else maxf(there.position.x - here.end.x, here.position.x - there.end.x)
		var off: float = maxf(there.position.x - here.end.x, here.position.x - there.end.x) if push.x != 0 \
			else maxf(there.position.y - here.end.y, here.position.y - there.end.y)
		var far: float = maxf(off, 0.0) + 2.0 * maxf(aside, 0.0) + 0.25 * absf(gap.dot(Vector2(push.y, push.x)))
		if far < least:
			least = far
			best = stop
	if best != null:
		best.grab_focus()


## True when this moves a stick from rest to a full push. A stick that drifts a little at rest
## never lets go of a button that something else is holding.
func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var held: int = _pushed.get(motion.axis, 0)
	if absf(motion.axis_value) < STICK_REST:
		_pushed[motion.axis] = 0
		if held != 0 and motion.axis in ([JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_Y] if _upright() else [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X]):
			_held = 0
	elif absf(motion.axis_value) >= STICK_PUSH and held == 0:
		_pushed[motion.axis] = int(signf(motion.axis_value))
		return true
	return false


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
