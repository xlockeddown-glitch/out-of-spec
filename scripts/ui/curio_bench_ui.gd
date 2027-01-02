class_name CurioBenchUI
extends CanvasLayer
## The Prove-It Bench on Hullabaloo. The bench holds the player's number only.
## The host judges it and sends back the whole slip, including any change to the shelf.

const GROUP: StringName = &"curio_bench_screen"
const INK := PaperTheme.INK
const GREEN := PaperTheme.GOOD
const RUST := PaperTheme.RUST_INK
const STICK_PUSH := 0.6
const STICK_REST := 0.3

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _seen_trip := false
var _day := -1
var _test_day: int = -1
var _featured: Label
var _pushed: Dictionary[int, int] = {}
var _panel := PanelContainer.new()
var _tray := PanelContainer.new()
var _boasts: Label
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _work := VBoxContainer.new()
var _message: Label
var _close: Button
var _boxes: Dictionary[String, Button] = {}
var _actions: Array[Button] = []
var _curio := ""
var _shown: Dictionary
var _wheels: CurioWheels
var _receipt := false
## Whether the slip on show is Otto's: it says nothing of bags, Boasts or the mountain.
var _from_quest := false
## What the work page of a quest gadget was drawn for; a new answer from the farm draws it again.
var _picked_mode := ""
## A guest can get a reply before the farm update that removes the gadget.
var _gone: Array[String] = []
## The page for an empty tray is up. Later news leaves it, and what it says, alone.
var _idle := false


static func line(key: String) -> String:
	return str(DataManager.get_value(CurioCase.TABLE, "bench/" + key, ""))


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or GameState.place_of(GameState.local_player_id) != Shuttle.HULLABALOO:
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(CurioBenchUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.05, 0.1, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = PaperTheme.theme()
	add_child(shade)
	_panel.theme_type_variation = ScopeTheme.SHELL
	shade.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	_panel.add_child(column)
	var band := PanelContainer.new()
	band.theme_type_variation = ScopeTheme.HEADER
	column.add_child(band)
	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 24)
	band.add_child(header)
	var title := _heading(header, line("title"), PaperTheme.TITLE_INK, 46)
	title.theme_type_variation = ScopeTheme.TITLE
	PaperTheme.dress_title(title, &"lens", PaperTheme.LILAC)
	title.size_flags_horizontal = Control.SIZE_FILL  # The news has the rest of the row.
	var news := VBoxContainer.new()
	news.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(news)
	_boasts = _heading(news, "", INK)
	_featured = _heading(news, "", PaperTheme.MUTED, 24)
	_featured.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boasts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boasts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close = _button(header, "close", line("close"), close)
	_close.custom_minimum_size.x = 132
	PaperTheme.tint(_close, PaperTheme.PEACH)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 14)
	column.add_child(body)
	_tray.theme_type_variation = ScopeTheme.GLASS
	_tray.custom_minimum_size.x = 438
	body.add_child(_tray)
	var side := VBoxContainer.new()
	side.add_theme_constant_override(&"separation", 10)
	_tray.add_child(side)
	_heading(side, line("waiting"), PaperTheme.TITLE_INK)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	side.add_child(_scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 12)
	FieldPanel.ring_room(_scroll).add_child(_list)
	var page := PanelContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_stylebox_override(&"panel", PaperTheme.card_box(NotebookPaper.PAPER.lightened(0.6)))
	body.add_child(page)
	# Give wrapping lines their width before they can ask the shell for more height.
	var space := Control.new()
	page.add_child(space)
	_work.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_work.add_theme_constant_override(&"separation", 8)
	_work.alignment = BoxContainer.ALIGNMENT_CENTER
	space.add_child(_work)
	get_viewport().size_changed.connect(_fit)
	GameState.curios_changed.connect(_refresh)
	GameState.hullabaloo_changed.connect(_refresh)
	GameClock.day_started.connect(_new_day)
	GameClock.guest_time_shown.connect(_new_day)
	_fit()
	_check_trip()
	_refresh()


func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	var target := Vector2(1580, 920) if _tray.visible else Vector2(1300, 308)
	_panel.size = target.min(extent - Vector2(24, 24))
	_panel.position = (extent - _panel.size) / 2


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _process(_delta: float) -> void:
	_check_trip()


func _check_trip() -> void:
	var who := GameState.local_player_id
	var trip: Dictionary = GameState.shuttle_trips.get(who, {})
	# As in the hub, a guest may see the place before its trip has arrived.
	if GameState.place_of(who) != Shuttle.HULLABALOO:
		close()
	elif trip.get("moon", "") == Shuttle.HULLABALOO:
		_seen_trip = true
	elif _seen_trip or not trip.is_empty():
		close()


func _new_day(_index: int = 0) -> void:
	if GameClock.get_day_index() != _day:
		_totals()


func _totals() -> void:
	_day = GameClock.get_day_index()
	_featured.text = CurioCase.announcement(GameState.world_seed, _day)
	if GameState.boasts.get("featured_day", -1) == _day:
		_featured.text += " " + CurioCase.line("marked")
	# Otto's boxes are not Boasts: while his slip is up, the header says nothing of them.
	_boasts.visible = not (_from_quest and _receipt)
	var total: int = CurioCase.boasts_total(GameState.boasts)
	_boasts.text = line("one_boast" if total == 1 else "boasts") % [SP811.number(total, 0),
			SP811.number(CurioCase.boasts_left(GameState.boasts, _day), 0)]


func _heading(parent: Control, words: String, color: Color = GREEN, pixels: int = 32) -> Label:
	var label := ScopeTheme.label(words, color, pixels)
	label.add_theme_font_override(&"font", NotebookUI.hand_font())
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _text(parent: Control, words: String, color: Color = INK) -> Label:
	var label := ScopeTheme.label(PlayerText.glue(words), color, 22)
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, words: String, action: Callable) -> Button:
	var button := ScopeTheme.button(PlayerText.glue(words), 30)
	button.custom_minimum_size.y = 56
	button.set_meta(&"station_key", key)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


# --- The tray --------------------------------------------------------------------

func _refresh() -> void:
	if _closing or _busy:
		return
	_totals()
	var focused := get_viewport().gui_get_focus_owner() as Button
	var id: String = _boxes.find_key(focused) if focused in _boxes.values() else ""
	var scroll := _scroll.scroll_vertical
	_clear(_list)
	_boxes.clear()
	var quest_stage: String = HullabalooCase.stage(GameState.hullabaloo_state)
	for gone: String in _gone.duplicate():
		if gone == "shelf":
			if quest_stage != "gray_done":
				_gone.erase(gone)
		elif gone in HullabalooCase.PIECES:
			if not HullabalooCase.waiting(GameState.hullabaloo_state).any(func(r: Dictionary) -> bool: return r["id"] == gone):
				_gone.erase(gone)
		elif CurioCase.holder_of(GameState.curios, gone) == "":
			_gone.erase(gone)
	for row: Dictionary in HullabalooCase.waiting(GameState.hullabaloo_state):
		if not row.id in _gone:
			_add_quest_box(row)
	if quest_stage in ["three_boxes", "scale_done"]:
		_add_quest_box(HullabalooCase.shown("gray"), true)
	elif quest_stage == "gray_done" and not "shelf" in _gone:
		_add_shelf_box()
	var rows := CurioCase.untested(GameState.curios, GameState.world_seed)
	for mine: bool in [true, false]:
		for row: Dictionary in rows:
			if (row.holder == GameState.local_player_id) == mine and not row.id in _gone:
				_add_box(row, mine)
	if _boxes.is_empty() and _receipt:
		_text(_list, line("quest_empty") if _from_quest else line("empty"))
	_scroll.set_deferred(&"scroll_vertical", scroll)
	if not _receipt and not _boxes.has(_curio):
		if not _idle or not _boxes.is_empty():
			_first(_curio != "")
	elif not _receipt and _curio in HullabalooCase.PIECES and _mode(_curio) != _picked_mode:
		_pick(_curio)
	elif id != "":
		(_boxes.get(id, _close) as Button).grab_focus()


func _add_quest_box(row: Dictionary, locked: bool = false) -> void:
	var words := line("otto_box") % PlayerText.clean(str(row.name))
	words += "\n" + (line("gray_locked") if locked else PlayerText.clean(str(row.claim)))
	_add_tray_box(row.id, words, row.color)


func _add_shelf_box() -> void:
	var row := HullabalooCase.shown("gray")
	_add_tray_box("shelf", line("otto_box") % PlayerText.clean(str(row.name)) + "\n" + line("pin_shelf"), row.color)


func _add_box(row: Dictionary, mine: bool) -> void:
	var words := line("box") % [row.rarity_name, row.kind_name]
	if not mine:
		words += "\n" + line("carrier") % CoopUI.player_name(row.holder)
	words += "\n" + str(row.claim)
	_add_tray_box(row.id, words, row.color)


## One entry of the tray: the same paper slip for finds and for Otto's boxes.
func _add_tray_box(id: String, words: String, color: Color) -> void:
	var box := _button(_list, id, words, _pick.bind(id))
	box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_theme_font_size_override(&"font_size", 25)
	box.toggle_mode = true
	box.button_pressed = id == _curio
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var face: Color = PaperTheme.MINT if state in [&"pressed", &"hover_pressed"] else NotebookPaper.PAPER
		var style := ScopeTheme.box(face.lerp(NotebookUI.HIGHLIGHTER, 0.45) if state == &"hover" else face, color, 3, 12, 12)
		style.border_width_left = 14
		style.content_margin_left = 24
		box.add_theme_stylebox_override(state, style)
	_boxes[id] = box


func _first(removed: bool = false) -> void:
	_receipt = false
	_totals()
	_tray.visible = not _boxes.is_empty()
	_fit()
	if _boxes.is_empty():
		_curio = ""
		_reset_work()
		if removed:
			_text(_work, line("gone"), GREEN)
		_text(_work, line("quest_empty") if _from_quest else line("empty")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_idle = true
		_close.grab_focus()
	else:
		_pick(_boxes.keys()[0])
		if removed:
			_message.text = line("gone")
		_boxes[_curio].grab_focus()
	_scroll.set_deferred(&"scroll_vertical", 0)


## How a quest gadget's page reads right now: the Whisperer by stage, the gray box open or taped.
func _mode(id: String) -> String:
	var now: String = HullabalooCase.stage(GameState.hullabaloo_state)
	if id == "whisperer":
		return now if now in ["sampled", "read_two"] else "test"
	if id == "gray":
		return "locked" if now in ["three_boxes", "scale_done"] else "test"
	return "test"


func _reset_work() -> void:
	_clear(_work)
	_actions.clear()
	_wheels = null
	_message = null
	_idle = false


func _pick(id: String) -> void:
	if _busy or _closing:
		return
	_receipt = false
	_from_quest = false
	_boasts.visible = true
	_curio = id
	_test_day = _day
	for other: String in _boxes:
		_boxes[other].set_pressed_no_signal(other == id)
	_reset_work()
	_from_quest = id == "shelf" or id in HullabalooCase.PIECES
	_picked_mode = _mode(id)
	if id == "shelf":
		var gray := HullabalooCase.shown("gray")
		var verdict := HullabalooCase.verdict("gray")
		_heading(_work, line("otto_box") % PlayerText.clean(str(gray.name)), GREEN, 50)
		_text(_work, verdict.text)
		_text(_work, line("quest_note"), GREEN)
		_actions.append(_button(_work, "pin_shelf", line("pin_shelf"), _take.bind("shelf")))
		_message = _text(_work, "", RUST)
		_actions.front().grab_focus()
		return
	if id in HullabalooCase.PIECES:
		_shown = HullabalooCase.shown(id)
		_heading(_work, line("otto_box") % PlayerText.clean(str(_shown.name)), GREEN, 50)
		_text(_work, str(_shown.claim))
		_text(_work, line("quest_note"), GREEN)
		var quest_stage: String = HullabalooCase.stage(GameState.hullabaloo_state)
		if id == "gray" and quest_stage in ["three_boxes", "scale_done"]:
			_text(_work, line("gray_locked"), RUST)
			_message = _text(_work, "", RUST)
			return
		if id == "whisperer" and quest_stage == "sampled":
			_text(_work, line("baths_need"), RUST)
			_actions.append(_button(_work, "read_baths", line("read_baths"), _take.bind("whisperer")))
			_message = _text(_work, "", RUST)
			_actions.front().grab_focus()
			return
		if id == "whisperer" and quest_stage == "read_two":
			_text(_work, line("baths_done") % [
				SP811.number(CurioCase.ICE_C, 2), SP811.number(_shown.readings.ice, 2),
				SP811.number(CurioCase.WARM_C, 2), SP811.number(_shown.readings.warm, 2)], GREEN)
		_heading(_work, line("choose"), RUST)
		for test_id: String in CurioCase.test_ids():
			_actions.append(_button(_work, test_id, CurioCase.test(test_id).name, _choose.bind(test_id)))
		_message = _text(_work, "", RUST)
		_actions.front().grab_focus()
		return
	var box := CurioCase.box(GameState.world_seed, id)
	_shown = CurioCase.shown(GameState.world_seed, id)
	_heading(_work, line("box") % [box.rarity_name, box.kind_name], GREEN, 50)
	_text(_work, box.claim)
	_heading(_work, line("choose"), RUST)
	for test_id: String in CurioCase.test_ids():
		_actions.append(_button(_work, test_id, CurioCase.test(test_id).name, _choose.bind(test_id)))
	_message = _text(_work, "", RUST)
	_actions.front().grab_focus()


func _choose(test_id: String) -> void:
	if _busy or _closing:
		return
	if test_id != _shown.test:
		_ask(test_id, 0.0)  # The host refuses the test before looking at the number.
		return
	_reset_work()
	_heading(_work, _shown.test_name)
	_work.add_child(CurioReadings.new(_shown))
	_text(_work, _shown.text)
	_answer_panel()
	_message = _text(_work, "", RUST)
	_actions.front().grab_focus()


func _answer_panel() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", PaperTheme.pastel_box(PaperTheme.LILAC))
	_work.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation", 6)
	panel.add_child(stack)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	stack.add_child(row)
	_wheels = CurioWheels.new(_shown)
	row.add_child(_wheels)
	# The point between the wheels is white for the dark pages that share them.
	for point: Node in _wheels.get_children():
		if point is Label:
			(point as Label).add_theme_color_override(&"font_color", PaperTheme.TITLE_INK)
	_actions.append_array(_wheels.keys)
	_heading(row, _shown.unit, PaperTheme.TEAL_INK)
	var help := _text(row, line("wheels"))
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bottom := HBoxContainer.new()
	stack.add_child(bottom)
	var cost := _text(bottom, line("cost") % SP811.number(CurioCase.wrong_minutes() / 60, 0), PaperTheme.WARN)
	cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var prove := _button(bottom, "prove", line("prove"), _prove)
	prove.custom_minimum_size.x = 246
	FieldPanel.set_primary(prove)
	_actions.append(prove)


func _prove() -> void:
	_ask(_shown.test, _wheels.answer())


## Otto's two host requests: both baths for the Whisperer ("whisperer"), the pin on the shelf ("shelf").
func _take(id: String) -> void:
	if _busy or _closing:
		return
	_busy = true
	var asked := _curio
	var mode := _picked_mode
	for button: Button in _boxes.values() + _actions:
		button.disabled = true
	var err: String = str(await HullabalooCase.ask_take(id))
	if not is_inside_tree() or _closing:
		return
	_busy = false
	if err == "" and id == "shelf":
		_gone.append(id)
		_curio = ""
	_refresh()
	# A friend got there first: the page has moved on, so the refusal is old news.
	if err != "" and (asked != _curio or mode != _picked_mode):
		return
	if err == "" and id == "shelf":
		if _boxes.is_empty():
			_text(_work, line("pinned"), GREEN)
		elif _message != null:
			_message.text = PlayerText.glue(line("pinned"))
	elif err != "":
		for button: Button in _boxes.values() + _actions:
			button.disabled = false
		if _message != null:
			_message.text = PlayerText.glue(err)


func _ask(test_id: String, answer: float) -> void:
	if _busy or _closing:
		return
	_busy = true
	var previous := get_viewport().gui_get_focus_owner() as Button
	for button: Button in _boxes.values() + _actions:
		button.disabled = true
	var reply: Dictionary
	if _curio in HullabalooCase.PIECES:
		reply = await HullabalooCase.ask_test(_curio, test_id, answer)
	else:
		reply = await CurioCase.ask_test(_curio, test_id, answer, _test_day)
	if not is_inside_tree() or _closing:
		return
	_busy = false
	_check_trip()
	if _closing:
		return
	if reply.get("right", false):
		_from_quest = _curio in HullabalooCase.PIECES
		_gone.append(_curio)
		_curio = ""
		_receipt = true
		_refresh()
		_stamp(reply)
		return
	if reply.get("reason", "") == CurioCase.line("fresh"):
		_totals()
		_pick(_curio)
	if reply.get("reason", "") in [CurioCase.line("no_curio"), CurioCase.line("already")]:
		_gone.append(_curio)
	var asked := _curio
	_refresh()
	if asked != _curio:
		if reply.get("reason", "") == CurioCase.line("already"):
			_featured.text = CurioCase.line("already")
		return
	for button: Button in _actions:
		button.disabled = false
	_message.text = PlayerText.glue(reply.get("text", reply.get("reason", "")))
	if _wheels != null:
		_wheels.retry()
		_wheels.keys.front().grab_focus()
	elif previous in _actions:
		previous.grab_focus()


func _stamp(reply: Dictionary) -> void:
	_reset_work()
	var ink := GREEN if reply.lives_up else RUST
	# Keep the stamp in its own slot so a container sorting its children mid-drop
	# can't move the stamp or the verdict underneath it.
	var slot := Control.new()
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_work.add_child(slot)
	var seal := _heading(slot, reply.stamp, ink, 54)
	seal.name = "Stamp"
	seal.add_theme_stylebox_override(&"normal", ScopeTheme.box(Color(ink, 0.07), ink, 5, 8, 16))
	slot.custom_minimum_size = seal.get_combined_minimum_size()
	_text(_work, reply.text)
	var next := _button(_work, "next", line("next"), _first)
	_actions.append(next)
	next.grab_focus()
	if not GameSettings.reduced_effects():
		seal.position.y = -42
		seal.create_tween().tween_property(seal, "position:y", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


# --- Keys and pad ----------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _closing or (event is InputEventJoypadMotion and not _fresh_push(event)):
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	if _busy:
		_close.grab_focus()
		if focused == _close and event.is_action_pressed(&"ui_accept"):
			close()
		return
	var vertical := int(event.is_action_pressed(&"ui_down", true)) - int(event.is_action_pressed(&"ui_up", true))
	var horizontal := int(event.is_action_pressed(&"ui_right", true)) - int(event.is_action_pressed(&"ui_left", true))
	if _wheels != null and focused in _actions:
		if event is InputEventKey and _wheels.type_key(event, focused):
			return
		if focused in _wheels.keys:
			if vertical != 0:
				_wheels.turn(focused, -vertical)
				return
			if event.is_action_pressed(&"ui_accept"):
				_prove()
				return
			if horizontal != 0:
				_wheels.moved()
	var stops: Array = _boxes.values() + _actions + [_close]
	var step := int(event.is_action_pressed(&"ui_focus_next", false, true)) - int(event.is_action_pressed(&"ui_focus_prev", false, true))
	if step == 0:
		step = vertical if vertical != 0 else horizontal
	if step != 0:
		var next: Button = stops[posmod(stops.find(focused) + step, stops.size())]
		next.grab_focus()
		if _list.is_ancestor_of(next):
			_scroll.ensure_control_visible(next)
	elif event.is_action_pressed(&"ui_accept") and focused in stops:
		focused.pressed.emit()


func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var held: int = _pushed.get(motion.axis, 0)
	if absf(motion.axis_value) < STICK_REST:
		_pushed[motion.axis] = 0
	elif absf(motion.axis_value) >= STICK_PUSH and held == 0:
		_pushed[motion.axis] = int(signf(motion.axis_value))
		return true
	return false


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
