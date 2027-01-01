class_name SkillsUI
extends Control
## The skills view: the lab's level, then each skill under its group's header, with its level, XP,
## what it does, how to train it and its next milestone. K opens and closes it on the farm and in the
## dome. The cards scroll (mouse wheel, up/down between cards, the right stick, the shoulders); CLOSE
## and, while the player holds an XP certificate, the button that opens the picker (XpCertificateUI)
## over it sit below the scroll.
## The cards are made once, a frame at a time before the view is first opened, and stay. A change
## is noted and shown once a frame, and only the card of a skill whose XP moved gets new words.

const TEXT: Color = PaperTheme.INK
const DIM: Color = PaperTheme.MUTED
## The picture beside each group's heading.
const GROUP_PICTURES: Dictionary[String, StringName] = {
	"Lab": &"dial", "Farm": &"soil", "Field": &"map", "On foot": &"person", "Craft": &"wrench", "Social": &"cup",
}
## The scroll's height, as a share of the screen's [PLACEHOLDER].
const SCROLL_SHARE: float = 0.7
## Pixels a second the right stick scrolls at full tilt [PLACEHOLDER].
const STICK_SPEED: float = 1200.0
const STICK_DEADZONE: float = 0.25
## The lab's card in _cards; the others are there by their skill.
const LAB: String = ""
## Cards laid out when the view first opens (a screenful), and in each frame after it, until all are.
const FIRST_CARDS: int = 6
const CARDS_A_FRAME: int = 2

var _points: Label
var _page: Button
var _paths: MarginContainer
var _panel: PanelContainer
var _fit_queued: bool = false
var _steps: Dictionary[String, Button] = {}
var _tracks: Dictionary[String, PathTrack] = {}
var _path_cards: Array[PanelContainer] = []
var _arrival: Tween
var _rising: Array[Control] = []
var _lift: Dictionary[Control, float] = {}
var _edges: Array[Panel] = []
var _breath: float = 0.0
var _gliding: Array[LevelBar] = []
var _visit: int = 0
var _picked: String = ""
var _hint: Label
var _action: Button
var _pending: bool = false
var _book: int = 0
var _before: Control
var _blocked: bool
var _pushed: Dictionary[int, int] = {}
var _toast: PanelContainer
var _earned: int
var _toast_time: float = 0.0

var _rows: VBoxContainer
var _scroll: ScrollContainer
## Holds the spend button, beside CLOSE and outside the scroll.
var _spend_row: HBoxContainer
var _total_label: Label
var _close_button: Button
var _picker: XpCertificateUI
var _glyph: Label
var _spend: Button
var _ids: Array[String] = GameState.skill_ids()
## The cards in their order, by skill.
var _cards: Dictionary[String, PanelContainer] = {}
## The XP and the level each card shows.
var _shown_xp: Dictionary[String, int] = {}
var _shown_level: Dictionary[String, int] = {}
## Whose XP that is.
var _shown_player: String = ""
var _laid_out: int = 0
var _changed: bool = false
## How often the view was brought up to date, and how many cards got new words (for tests).
var refreshes: int = 0
var cards_written: int = 0


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = PaperTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	_panel = panel
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size = Vector2(minf(980.0, get_viewport_rect().size.x - 32.0), 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	var header_row := HBoxContainer.new()
	header.add_child(header_row)
	var title := Label.new()
	title.text = "SKILLS"
	title.theme_type_variation = ScopeTheme.TITLE
	header_row.add_child(title)
	PaperTheme.dress_title(title, &"badge", PaperTheme.HONEY)
	_points = ScopeTheme.label("", TEXT, 20)
	_points.autowrap_mode = TextServer.AUTOWRAP_OFF
	_points.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(_points)
	header_row.add_theme_constant_override(&"separation", 24)
	_total_label = ScopeTheme.label("", TEXT, 20)
	_total_label.name = &"TotalLevelLabel"
	_total_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_total_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(_total_label)
	column.add_child(header)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	column.add_child(glass)
	_scroll = ScrollContainer.new()
	_scroll.name = &"SkillsScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.follow_focus = true
	glass.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 8)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	_paths = FieldPanel.ring_room(_scroll)
	_paths.hide()
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override(&"separation", 12)
	column.add_child(bottom)
	_spend_row = HBoxContainer.new()
	_spend_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_spend_row)
	_hint = ScopeTheme.label("", TEXT, 17)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.hide()
	bottom.add_child(_hint)
	_action = ScopeTheme.button("Take", 20)
	PaperTheme.tint(_action, PaperTheme.GREEN)
	_action.hide()
	_action.pressed.connect(_choose)
	FieldPanel.says_why(_action)
	_action.add_theme_color_override(&"font_disabled_color", TEXT)
	bottom.add_child(_action)
	_page = ScopeTheme.button("PATHS")
	_page.pressed.connect(_flip)
	bottom.add_child(_page)
	_close_button = ScopeTheme.button("CLOSE  (%s or %s)" % [Controls.key_label(&"open_skills"), Controls.key_label(&"ui_cancel")], 22)
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.pressed.connect(close)
	_glyph = ScopeTheme.badge(&"ui_cancel")
	PaperTheme.ink_badge(_glyph)
	_close_button.add_child(_glyph)
	bottom.add_child(_close_button)
	var notices := CanvasLayer.new()
	add_child(notices)
	_toast = ScopeTheme.chip("You have a skill point to spend.", PaperTheme.HONEY, TEXT, 20)
	_toast.add_theme_stylebox_override(&"panel", PaperTheme.tag_box(PaperTheme.HONEY))
	notices.add_child(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.position.y = 32
	_toast.hide()
	_earned = SkillPaths.earned(GameState, GameState.local_player_id)
	GameState.farm_loaded.connect(_loaded)
	GameSettings.bus().reduced_effects_changed.connect(_stop_motion.unbind(1))
	GameState.skill_leveled.connect(_level)
	GameState.skill_picks_changed.connect(_on_picks_changed)
	GameState.skill_xp_changed.connect(_on_xp_changed)
	GameState.lab_xp_changed.connect(_on_xp_changed.bind("", ""))
	GameState.xp_certificates_changed.connect(_on_xp_changed.bind("", ""))
	# The footer's words can wrap or widen, and the window can change: size the list again then.
	_hint.minimum_size_changed.connect(_queue_fit)
	_action.minimum_size_changed.connect(_queue_fit)
	get_viewport().size_changed.connect(_queue_fit)
	_picker = XpCertificateUI.new()
	add_child(_picker)
	_picker.visibility_changed.connect(_on_picker_shown_or_hidden)
	hide()


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast.visible = not QuestsUI.other_panel_open(get_tree()) and not PlaytestNotes.is_typing()
		if _toast.visible:
			_toast_time -= delta
			_toast.visible = _toast_time > 0.0
	if not visible:
		# Ready before the first press of K.
		if _cards.size() <= _ids.size():
			_make_next_card()
		elif _toast_time <= 0:
			set_process(false)
		return
	if _changed:
		_refresh(true)
	if _laid_out < _cards.size():
		_lay_out(CARDS_A_FRAME)
	if not GameSettings.reduced_effects():
		_paint(delta)
	ScopeTheme.refresh_badge(_glyph)
	if _picker.visible or PlaytestNotes.is_typing():
		return
	# Any pad plugged in, not only the first: the one tilted most.
	var tilt: float = 0.0
	for device: int in Pads.connected():
		var axis: float = Pads.axis_value(device, JOY_AXIS_RIGHT_Y)
		if absf(axis) > absf(tilt):
			tilt = axis
	if absf(tilt) <= STICK_DEADZONE:
		_pushed.erase(JOY_AXIS_RIGHT_Y)
	elif not _pushed.has(JOY_AXIS_RIGHT_Y):
		_scroll.scroll_vertical += roundi(tilt * STICK_SPEED * delta)


func _unhandled_input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	var key := event as InputEventKey
	var toggled: bool = event.is_action_pressed(&"open_skills")
	if not visible:
		# Not over another panel (the controls guide, a minigame, ...).
		if toggled and not QuestsUI.other_panel_open(get_tree(), self):
			get_viewport().set_input_as_handled()
			open()
		return
	if toggled or event.is_action_pressed(&"ui_cancel"):
		# Esc or K steps back in the picker first: from its question, then out.
		if _picker.visible:
			_picker.step_back()
		else:
			close()
	elif not _picker.visible:
		var pad := event as InputEventJoypadButton
		if pad != null and pad.pressed and pad.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			# The shoulders page through the cards.
			var page: int = roundi(_scroll.size.y * 0.8)
			_scroll.scroll_vertical += page if pad.button_index == JOY_BUTTON_RIGHT_SHOULDER else -page
	# No key press reaches the farm or the scene swap behind the view.
	if key != null or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	set_process(true)
	if not visible:
		_blocked = RoverController.input_blocked
		_before = get_viewport().gui_get_focus_owner()
	RoverController.input_blocked = true
	_toast.hide()
	_pushed.clear()
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_Y]:
		for way: int in [-1, 1]:
			if Pads.leaning(axis, way, STICK_DEADZONE):
				_pushed[axis] = way
	_picker.hide()
	if _paths.visible:
		_flip()
	_shown_player = ""  # Every card is read again: another farm may be open now.
	_refresh()
	if _laid_out == 0:
		_lay_out(FIRST_CARDS)
	show()
	_scroll.scroll_vertical = 0
	_focus_soon(_close_button)
	_arrive()


func _arrive() -> void:
	if GameSettings.reduced_effects():
		return
	_rising.assign(_path_cards if _paths.visible else _cards.values())
	_rise(0.0)
	_arrival = create_tween()
	_arrival.tween_method(_rise, 0.0, 0.32, 0.32)
	_arrival.finished.connect(_rising.clear)


# One clock for the whole page, including cards laid out a few frames later.
func _rise(seconds: float) -> void:
	for i: int in _rising.size():
		var card: Control = _rising[i]
		var left: float = 1.0 - smoothstep(0.0, 0.17, seconds - 0.15 * i / maxi(1, _rising.size() - 1))
		card.modulate.a = 1.0 - 0.65 * left
		_offset(card, 7 * left - _lift.get(card, 0.0))


# Move only the paint. Scrolling and clicks use the original rectangle.
func _offset(card: Control, drop: float) -> void:
	RenderingServer.canvas_item_set_transform(card.get_canvas_item(), card.get_transform().translated(Vector2.DOWN * drop))


func _paint(delta: float, settle: bool = false) -> void:
	if _paths.visible:
		_breath = fmod(_breath + delta, 3.2)
		for edge: Panel in _edges:
			edge.modulate.a = 0.5 - 0.5 * cos(TAU * _breath / 3.2)
	var hover: Control = get_viewport().gui_get_hovered_control()
	for source: Control in [get_viewport().gui_get_focus_owner(), hover]:
		var target: Control = source
		while target != null and target != self:
			if (target is PanelContainer and target.get_parent() == _rows) or (target is Button and _paths.is_ancestor_of(target)):
				if not _lift.has(target):
					_lift[target] = 0.0
				break
			target = target.get_parent_control()
	for card: Control in _lift.keys():
		var hot: bool = card.has_focus() or hover == card or (hover != null and card.is_ancestor_of(hover))
		_lift[card] = move_toward(_lift[card], 2.0 if hot else 0.0, 2.0 if settle else delta * 22)
		if card not in _rising:
			_offset(card, -_lift[card])
		if _lift[card] == 0:
			_lift.erase(card)


func _stop_motion() -> void:
	for bar: LevelBar in _gliding:
		bar.glide.kill()
		bar.paint(1.0)
	_gliding.clear()
	for card: Control in _lift:
		_offset(card, 0.0)
	_lift.clear()
	for edge: Panel in _edges:
		edge.modulate.a = 0.0
	_breath = 0.0
	for track: PathTrack in _tracks.values():
		if track.is_processing():
			track.stop()
	if _arrival != null:
		_arrival.kill()
		_arrival = null
		_rise(0.32)
		_rising.clear()


## Focus to `target` now and a frame later, unless something else took it or the view was closed.
func _focus_soon(target: Control) -> void:
	target.grab_focus()
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(target) and target.is_inside_tree() and visible and target.focus_mode != Control.FOCUS_NONE:
		var owner_now: Control = get_viewport().gui_get_focus_owner()
		if owner_now == null or not is_instance_valid(owner_now) or owner_now == target:
			target.grab_focus()


## A friend's or a robot's XP is on no card here. "" is a skill the whole farm shares, or the lab.
func _on_xp_changed(player_id: String, _skill_id: String) -> void:
	if visible and player_id in ["", GameState.local_player_id]:
		_changed = true


## While the picker is open the buttons and cards under it take no focus, so no
## key or pad reaches them. When it closes, by Esc or its BACK, focus comes back here.
func _on_picker_shown_or_hidden() -> void:
	var under: Control.FocusMode = _focus_under()
	for card: PanelContainer in _cards.values():
		card.focus_mode = under
	_close_button.focus_mode = under
	_page.focus_mode = under
	if _picker.visible:
		if _spend != null:
			_spend.focus_mode = under
		return
	_refresh()
	if visible:
		_focus_soon(_close_button)


func _focus_under() -> Control.FocusMode:
	return Control.FOCUS_NONE if _picker.visible else Control.FOCUS_ALL


## Brings the view up to date: the lab's card, the total, the spend button, and the card of each
## skill whose XP is not the one it shows.
func _refresh(live: bool = false) -> void:
	var phase: float = _breath
	_stop_motion()
	_changed = false
	refreshes += 1
	while _cards.size() <= _ids.size():
		_make_next_card()
	_total_label.text = total_level_text()
	var left: int = SkillPaths.left(GameState, GameState.local_player_id)
	var bright: bool = left > 0
	_points.text = "Points to spend: %d" % left
	_points.add_theme_stylebox_override(&"normal", PaperTheme.tag_box(PaperTheme.HONEY if bright else NotebookPaper.PAPER))
	FieldPanel.set_primary(_page, bright and not _paths.visible)
	if _paths.visible:
		_refresh_paths()
	_fit()
	var glide: bool = live and _rows.visible and _shown_player == GameState.local_player_id and not GameSettings.reduced_effects()
	_write_card(LAB, glide)
	# A new level can open something that a second skill's card names too, so then all are read.
	var every: bool = _shown_player != GameState.local_player_id
	for id: String in _shown_level:
		every = every or (GameState.skill_xp(id, GameState.local_player_id) != _shown_xp[id] and GameState.skill_level(id, GameState.local_player_id) != _shown_level[id])
	_shown_player = GameState.local_player_id
	for id: String in _shown_xp:
		if every or GameState.skill_xp(id, GameState.local_player_id) != _shown_xp[id]:
			_write_card(id, glide)
	_refresh_spend()
	# A background update must not restart the pulse or lift the same key twice.
	if visible and not GameSettings.reduced_effects():
		_breath = phase
		_paint(0.0, true)


func _queue_fit() -> void:
	if not _fit_queued:
		_fit_queued = true
		_fit.call_deferred()


## The list takes what the screen leaves after the header and the footer as they really are.
func _fit() -> void:
	_fit_queued = false
	if not is_inside_tree() or _panel == null:
		return
	var size: Vector2 = get_viewport_rect().size
	_panel.custom_minimum_size.x = minf(980.0, size.x - 32.0)
	var chrome: float = _panel.get_combined_minimum_size().y - _scroll.custom_minimum_size.y
	var want: float = minf(roundf(size.y * SCROLL_SHARE), maxf(100.0, size.y - chrome))
	if absf(want - _scroll.custom_minimum_size.y) >= 1.0:
		_scroll.custom_minimum_size.y = want


## The button to the picker is there while a certificate is held.
func _refresh_spend() -> void:
	var held: int = _picker.spendable().size()
	if held > 0 and _spend == null:
		_spend = ScopeTheme.button("", 20)
		_spend.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_spend.pressed.connect(_picker.open)
		_spend_row.add_child(_spend)
	elif held == 0 and _spend != null:
		var had_focus: bool = _spend.has_focus()
		_spend_row.remove_child(_spend)
		_spend.queue_free()
		_spend = null
		if had_focus:
			_focus_soon(_close_button)
	var last: PanelContainer = _cards.values()[-1]
	if _spend != null:
		_spend.text = "SPEND AN XP CERTIFICATE  (%s held)" % SP811.integer(held)
		_spend.focus_mode = _focus_under()
	if _paths.visible:
		_close_button.focus_neighbor_top = NodePath()
	elif is_inside_tree():
		# Down from the last card goes to the buttons, and up from them to it.
		last.focus_neighbor_bottom = last.get_path_to(_spend if _spend != null else _close_button)
		_close_button.focus_neighbor_top = _close_button.get_path_to(last)
		if _spend != null:
			_spend.focus_neighbor_top = _spend.get_path_to(last)


## Makes the next card in the list, with its group's heading before it. It is laid out later.
func _make_next_card() -> void:
	var at: int = _cards.size() - 1
	var id: String = LAB if at < 0 else _ids[at]
	var group: String = "Lab" if id == LAB else GameState.skill_group(id)
	var thread: Color = ScopeTheme.SKILL_GROUPS[group]
	if at >= 0 and (at == 0 or group != GameState.skill_group(_ids[at - 1])):
		var heading: Label = PaperTheme.heading(group.to_upper(), GROUP_PICTURES[group], thread.lightened(0.2))
		heading.name = "Group_%s" % group.replace(" ", "_")
		heading.hide()
		_rows.add_child(heading)
	var lines: Array[String] = ["", ""]
	if id != LAB:
		lines.assign(["", "", "    " + GameState.skill_description(id), "    " + GameState.skill_ways_text(id), ""])
	var card: PanelContainer = _skill_card(lines, _focus_under(), thread)
	if id != LAB:
		_dot_ways(card.get_child(0))
	card.hide()
	var before: PanelContainer = _cards.values()[-1] if at >= 0 else null
	_cards[id] = card
	_write_card(id)
	_rows.add_child(card)
	# Up and down walk the cards in order.
	if before != null:
		card.focus_neighbor_top = card.get_path_to(before)
		before.focus_neighbor_bottom = before.get_path_to(card)


## A skill with many ways has a line for each kind. A line that wraps stays beside its dot.
func _dot_ways(words: Node) -> void:
	var line := words.get_child(3) as Label
	var ways: PackedStringArray = line.text.split(TrainingWays.DOT)
	if ways.size() == 1:
		return
	var box: VBoxContainer = FieldPanel.stack(words, 2)
	words.move_child(box, 3)
	line.text = ways[0]
	line.reparent(box, false)
	for i: int in range(1, ways.size()):
		var row := HBoxContainer.new()
		box.add_child(row)
		var dot: Label = ScopeTheme.label(TrainingWays.DOT.trim_prefix("\n").rstrip(" "), DIM, 16)
		dot.autowrap_mode = TextServer.AUTOWRAP_OFF
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(dot)
		var way: Label = ScopeTheme.label(ways[i], DIM, 16)
		way.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(way)


## Shows the next `count` cards. To lay out all of them at once takes longer than a frame has.
func _lay_out(count: int) -> void:
	_laid_out += count
	var cards: int = 0
	for child: Control in _rows.get_children():
		if cards >= _laid_out:
			break
		child.show()
		if child is PanelContainer:
			cards += 1


## The words of a card that can change: its level and XP, what it does, and what comes next.
func _write_card(id: String, glide: bool = false) -> void:
	cards_written += 1
	var words: Node = _cards[id].get_child(0)
	var level: int = GameState.lab_level() if id == LAB else GameState.skill_level(id, GameState.local_player_id)
	var xp: int = GameState.lab_xp if id == LAB else GameState.skill_xp(id, GameState.local_player_id)
	var bar := words.get_node("LevelBar") as LevelBar
	bar.before = bar.ratio
	if level >= GameState.max_skill_level():
		bar.ratio = 1.0
	else:
		var start: int = GameState.xp_for_level(level)
		bar.ratio = float(xp - start) / (GameState.xp_for_level(level + 1) - start)
	if glide and (bar.before != bar.ratio or level > bar.level):
		_gliding.append(bar)
		bar.gained = level > bar.level
		bar.paint(0.0)
		bar.glide = create_tween()
		bar.glide.tween_method(bar.paint, 0.0, 1.0, 0.26)
	bar.level = level
	if id == LAB:
		(words.get_child(0) as Label).text = GameState.lab_text()
		(words.get_child(1) as Label).text = "    " + GameState.lab_effects_text()
		return
	_shown_xp[id] = xp
	_shown_level[id] = level
	(words.get_child(0) as Label).text = GameState.skill_text(id, GameState.local_player_id)
	var effects: String = GameState.skill_effects_text(id, GameState.local_player_id)
	(words.get_child(1) as Label).text = "    " + effects
	var next: Label = words.get_child(4)
	next.text = "    " + GameState.skill_milestone_text(id, GameState.local_player_id)
	next.visible = next.text.strip_edges() not in ["", effects]


## Formatted total-level heading for the SKILLS view, including milestone title when reached.
static func total_level_text(farm: Node = GameState, player_id: String = "") -> String:
	var total: int = Cosmetics.total_level(farm, player_id)
	var title: String = Cosmetics.total_level_title(total, farm.skill_ids().size())
	return "Total level %s  ·  %s" % [SP811.integer(total), title] if title != "" else "Total level %s" % SP811.integer(total)


# The Range and its text already hold the new value. Only the ink lags behind.
class LevelBar extends ProgressBar:
	var before: float
	var level: int
	var gained: bool
	var glide: Tween
	var fraction: float = 1.0

	func paint(t: float) -> void:
		fraction = t
		queue_redraw()

	func _draw() -> void:
		if fraction < 1.0:
			var width: float = lerpf(before, ratio, smoothstep(0, 1, fraction))
			draw_style_box(get_theme_stylebox(&"background"), Rect2(Vector2.ZERO, size))
			if width > 0.0:
				draw_style_box(get_theme_stylebox(&"fill"), Rect2(0, 0, size.x * width, size.y))
			if gained:
				draw_rect(Rect2(Vector2.ZERO, size), Color(NotebookPaper.PAPER, 0.6 * sin(PI * fraction)))


## A card with a strip of its color down the left, and a little of it all over.
func _striped_face(edge: Color) -> StyleBoxFlat:
	var face := PaperTheme.card_box(Color.WHITE.lerp(edge, 0.2))
	face.border_color = edge
	face.set_border_width_all(1)
	face.border_width_left = 8
	face.content_margin_left = 20
	return face


## A card of `lines`: the first is the heading, the rest smaller under it. It
## takes focus (`focus`) with a ring, and lets the wheel reach the scroll.
func _skill_card(lines: Array[String], focus: Control.FocusMode, edge: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = ScopeTheme.CARD
	card.focus_mode = focus
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override(&"panel", _striped_face(edge))
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(box)
	for i: int in lines.size():
		var line: Label = ScopeTheme.label(lines[i], TEXT if i == 0 else (DIM if i != 2 else TEXT), 20 if i == 0 else 16)
		line.visible = i < 2 or lines[i].strip_edges() != ""
		box.add_child(line)
	var bar := LevelBar.new()
	bar.name = &"LevelBar"
	bar.show_percentage = false
	bar.step = 0.0
	bar.custom_minimum_size.y = 9
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override(&"background", ScopeTheme.box(Color.WHITE, _line_of(edge), 1, 4, 0))
	bar.add_theme_stylebox_override(&"fill", ScopeTheme.box(edge, _line_of(edge), 1, 4, 0))
	box.add_child(bar)
	# The list cuts off what is outside a card, so its ring lies on its edge.
	var ring: Panel = _add_ring(card)
	var around := ring.get_theme_stylebox(&"panel") as StyleBoxFlat
	var face := card.get_theme_stylebox(&"panel") as StyleBoxFlat
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		around.set_expand_margin(side, face.get_margin(side))
	card.focus_entered.connect(ring.show)
	card.focus_exited.connect(ring.hide)
	return card


func _exit_tree() -> void:
	# An answer still on its way finds the screen gone.
	_book += 1
	if visible:
		RoverController.input_blocked = _blocked


func close() -> void:
	_visit += 1
	_stop_motion()
	hide()
	set_process(_toast_time > 0)
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_visible_in_tree():
		_before.grab_focus()


func _on_picks_changed() -> void:
	# A path changes the skill card's numbers even when XP stays put.
	_shown_player = ""
	_changed = true


func _loaded() -> void:
	_book += 1
	_pending = false
	_hint.text = ""
	_earned = SkillPaths.earned(GameState, GameState.local_player_id)
	_toast_time = 0.0
	_toast.hide()
	if visible:
		close()


func _level(player: String, _skill: String, _now: int) -> void:
	if player in ["", GameState.local_player_id]:
		var total: int = SkillPaths.earned(GameState, GameState.local_player_id)
		if total > _earned:
			_toast_time = 3.0
			set_process(true)
		_earned = total


## Seeded on open so the push that got here can't choose a step too.
func _input(event: InputEvent) -> void:
	if not visible or _picker.visible or PlaytestNotes.is_typing() or not event is InputEventJoypadMotion:
		return
	var motion := event as InputEventJoypadMotion
	if motion.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		return
	var way: int = int(signf(motion.axis_value))
	if absf(motion.axis_value) < DialUI.STICK_REST:
		_pushed.erase(motion.axis)
	elif absf(motion.axis_value) < DialUI.STICK_PUSH or _pushed.get(motion.axis) == way:
		get_viewport().set_input_as_handled()
	else:
		_pushed[motion.axis] = way


func _flip() -> void:
	_visit += 1
	var paths: bool = not _paths.visible
	if paths and _steps.is_empty():
		_build_paths()
	_paths.visible = paths
	_rows.visible = not paths
	_spend_row.visible = not paths
	_action.visible = paths
	_hint.visible = paths
	_page.text = "SKILLS" if paths else "PATHS"
	_scroll.scroll_vertical = 0
	_refresh()
	if visible:
		_focus_soon(_steps.values()[0] if paths else _page)
		_arrive()


## A thread dark enough to follow on paper.
static func _line_of(thread: Color) -> Color:
	return thread.darkened(0.4)


func _add_ring(parent: Control) -> Panel:
	var ring := Panel.new()
	ring.name = &"FocusRing"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override(&"panel", PaperTheme.ring())
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.hide()
	parent.add_child(ring)
	return ring


## The display font has no check mark. Leave it clear of the cost in the top right.
class HeldMark extends Control:

	func _init() -> void:
		name = &"HeldMark"
		pivot_offset = Vector2(10, 10)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_TOP_RIGHT)
		offset_left = -30
		offset_right = -10
		offset_top = 10
		offset_bottom = 30

	func _draw() -> void:
		var points := PackedVector2Array([Vector2(2, 9), Vector2(8, 15), Vector2(18, 3)])
		draw_polyline(points, PaperTheme.INK, 4, true)


## A branch ends at each key's centre. The short lead-in belongs to the first step.
class PathTrack extends Control:
	var path: Dictionary
	var thread: Color
	var line: Color
	var pin := Control.new()
	var stitch: StyleBoxFlat
	var keys: Array[Button] = []
	var ends := PackedVector2Array()
	var count: int = 0
	var pulse: float = 0.0
	var moving: int = -1
	var progress: float = 0.0
	var card: PanelContainer
	var mark: HeldMark
	var stitches: Array[Vector2] = []
	var outline: StyleBoxFlat
	var solid: StyleBoxFlat

	func _init(data: Dictionary) -> void:
		path = data
		thread = Color(path.color)
		line = SkillsUI._line_of(thread)
		custom_minimum_size.y = 12
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pin.custom_minimum_size = Vector2(24, 28)
		pin.draw.connect(_draw_pin)
		stitch = ScopeTheme.box(thread, line, 1, 2, 0)
		solid = stitch.duplicate() as StyleBoxFlat
		stitch.draw_center = false
		outline = stitch.duplicate() as StyleBoxFlat
		for y: int in path.shape.size():
			for x: int in path.shape[y].length():
				if path.shape[y][x] == "1":
					stitches.append(Vector2(x, y) * 7)
		visibility_changed.connect(stop)
		stop()

	func update_steps(held: Array) -> void:
		var now: int = 0
		for id: String in path.steps:
			if id not in held:
				break
			now += 1
		if count != now:
			stop()
			count = now
			stitch.draw_center = count == path.steps.size()
			pin.queue_redraw()
			queue_redraw()

	func _draw_pin() -> void:
		var origin := (pin.size - Vector2(3, path.shape.size()) * 7) * 0.5
		var sewing: bool = moving == keys.size() - 1 and moving >= 0
		var sewn: int = roundi(stitches.size() * smoothstep(0.4, 0.85, progress))
		for i: int in stitches.size():
			var box: StyleBoxFlat = (solid if i < sewn else outline) if sewing else stitch
			pin.draw_style_box(box, Rect2(origin + stitches[i], Vector2(6, 6)))
		if sewing and pulse > 0 and progress > 0.7:
			var tip := Vector2(pin.size.x, 3)
			var ray: float = 5 * sin(PI * (progress - 0.7) / 0.3)
			for axis: Vector2 in [Vector2.RIGHT, Vector2.UP]:
				pin.draw_line(tip - axis * ray, tip + axis * ray, line, 2)

	func segment_color(index: int) -> Color:
		return line if index < count else NotebookPaper.PAPER_EDGE.darkened(0.1)

	# The row can finish distributing its space after the first draw.
	func align_keys() -> void:
		ends.clear()
		for key: Button in keys:
			ends.append(Vector2(key.get_rect().get_center().x, 5))
		queue_redraw()

	func _draw() -> void:
		var start := Vector2(0, 5)
		for i: int in ends.size():
			var end: Vector2 = ends[i]
			var ink: Color = segment_color(i)
			if i == moving:
				var spot := start.lerp(end, smoothstep(0.0, 0.48, progress))
				draw_line(start, spot, line, 4)
				draw_line(spot, end, segment_color(count), 4)
				ink = line if progress >= 0.48 else segment_color(count)
				if pulse > 0 and progress < 0.48:
					draw_circle(spot, 5, PaperTheme.INK, true, -1, true)
			else:
				draw_line(start, end, ink, 4)
			draw_line(end, end + Vector2(0, 13), ink, 4)
			draw_circle(end, 5, ink, true, -1, true)
			start = end + Vector2(4, 0)

	func flash(reverse: bool = false) -> void:
		moving = count if reverse else count - 1
		progress = 1.0 if reverse else 0.0
		pulse = 1.0 - progress
		if reverse:
			# The real mark is already off. Lift its imprint from the paper.
			mark = HeldMark.new()
			keys[moving].add_child(mark)
		else:
			mark = keys[moving].get_node("HeldMark") as HeldMark
		set_process(true)
		_process(0.0)

	func stop() -> void:
		if moving >= 0:
			card.scale = Vector2.ONE
			mark.scale = Vector2.ONE
			mark.modulate.a = 1.0
			if moving == count:
				mark.free()
				mark = null
			moving = -1
			pin.queue_redraw()
		progress = 0.0
		pulse = 0.0
		set_process(false)
		queue_redraw()

	func _process(delta: float) -> void:
		var reverse: bool = moving == count
		progress += -delta / 0.18 if reverse else delta / 0.36
		if moving < 0 or (progress <= 0 if reverse else progress >= 1) or GameSettings.reduced_effects():
			stop()
			return
		pulse = 0.0 if reverse else 1.0 - progress
		var pop: float = sin(PI * smoothstep(0.32, 0.92, progress))
		card.scale = Vector2.ONE * (1.0 + pop * (-0.008 if reverse else 0.008))
		mark.modulate.a = smoothstep(0.32, 0.5, progress)
		mark.scale = Vector2.ONE * (1.0 + 0.45 * (1.0 - smoothstep(0.4, 0.68, progress)))
		if moving == keys.size() - 1:
			pin.queue_redraw()
		queue_redraw()


func _build_paths() -> void:
	var column := FieldPanel.stack(_paths, 12)
	column.add_child(ScopeTheme.label("Every %d levels earn a point, up to %d. Mix paths and give back the last step for free." % [
		SkillPaths.book().levels_per_point, SkillPaths.book().max_points], TEXT))
	for path: Dictionary in SkillPaths.book().paths:
		var card := FieldPanel.card(column)
		_path_cards.append(card.get_parent() as PanelContainer)
		var track := PathTrack.new(path)
		track.card = _path_cards.back()
		track.card.pivot_offset_ratio = Vector2.ONE * 0.5
		_tracks[path.name] = track
		track.card.add_theme_stylebox_override(&"panel", _striped_face(track.thread))
		var title := FieldPanel.side_by_side(card)
		title.add_child(track.pin)
		var words := ScopeTheme.label(path.name, PaperTheme.ink_of(track.thread), 26)
		words.add_theme_font_override(&"font", NotebookUI.hand_font())
		words.autowrap_mode = TextServer.AUTOWRAP_OFF
		title.add_child(words)
		var purpose := ScopeTheme.label("·   " + path.purpose, TEXT, 18)
		purpose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.add_child(purpose)
		card.add_child(track)
		var row := FieldPanel.side_by_side(card)
		row.sort_children.connect(track.align_keys)
		for id: String in path.steps:
			var key := FieldPanel.row_key("", 88)
			key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			key.add_theme_font_size_override(&"font_size", 16)
			key.add_child(HeldMark.new())
			var edge := Panel.new()
			edge.name = &"ReadyEdge"
			edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			edge.add_theme_stylebox_override(&"panel", ScopeTheme.box(Color.TRANSPARENT, track.thread, 4, 12, 0))
			key.add_child(edge)
			# Keep the ring when focus moves down to Take.
			_add_ring(key)
			key.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
			key.focus_entered.connect(_select.bind(id))
			key.focus_entered.connect(_show_whole_path.bind(track.card, key))
			key.pressed.connect(_inspect.bind(id))
			row.add_child(key)
			track.keys.append(key)
			_steps[id] = key
	_picked = _steps.keys()[0]


func _select(id: String) -> void:
	(_steps[_picked].get_node("FocusRing") as Panel).hide()
	_picked = id
	(_steps[id].get_node("FocusRing") as Panel).show()
	_hint.text = ""
	_refresh_action()


## Following focus shows only the step, which can leave its path's name and line above the edge.
## A mouse press must not move the step out from under the pointer.
func _show_whole_path(card: Control, key: Control) -> void:
	if Pads.is_mouse_down(MOUSE_BUTTON_LEFT):
		return
	_scroll.ensure_control_visible.call_deferred(card)
	_scroll.ensure_control_visible.call_deferred(key)


func _inspect(id: String) -> void:
	_select(id)
	if not _action.disabled:
		_action.grab_focus()


func _refresh_paths() -> void:
	_edges.clear()
	var held: Array = GameState.skill_picks.get(GameState.local_player_id, [])
	for track: PathTrack in _tracks.values():
		track.update_steps(held)
	for id: String in _steps:
		var step: Array = SkillPaths.book().steps[id]
		var cost: int = SkillPaths.cost(id)
		var taken: bool = id in held
		var available: bool = not taken and SkillPaths.reason(GameState, GameState.local_player_id, id, true) == ""
		var state: String = "Held" if taken else ("Ready" if available else "Not held")
		var key: Button = _steps[id]
		var edge := key.get_node("ReadyEdge") as Panel
		edge.modulate.a = 0.0
		if available:
			_edges.append(edge)
		var words: String = "%d point%s  %s\n%d %% %s" % [cost, "" if cost == 1 else "s",
			state, absi(int(step[0])), str(step[1]).left(1).to_lower() + str(step[1]).substr(1)]
		if key.text != words:
			key.text = words
			(key.get_node("HeldMark") as HeldMark).visible = taken
			_step_face(key, _tracks[SkillPaths.path_for(id).name].thread, taken, available)
	_refresh_action()


func _step_face(key: Button, thread: Color, taken: bool, available: bool) -> void:
	var ink: Color = TEXT if taken or available else DIM
	var fill: Color = thread.lightened(0.5) if taken else NotebookPaper.PAPER
	var edge: Color = _line_of(thread) if taken or available else NotebookPaper.PAPER_EDGE.darkened(0.16)
	var face := ScopeTheme.box(fill, edge, 3 if taken or available else 1, 12, 6)
	face.content_margin_left = 12
	# The check mark sits in this corner.
	face.content_margin_right = 34 if taken else 12
	var hover := face.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lerp(NotebookUI.HIGHLIGHTER, 0.45)
	for state: StringName in [&"normal", &"pressed", &"hover", &"hover_pressed"]:
		key.add_theme_stylebox_override(state, hover if state in [&"hover", &"hover_pressed"] else face)
	for color: StringName in [&"font_color", &"font_focus_color", &"font_pressed_color", &"font_hover_color", &"font_hover_pressed_color"]:
		key.add_theme_color_override(color, ink)


func _refresh_action() -> void:
	var who: String = GameState.local_player_id
	var take: bool = _picked not in GameState.skill_picks.get(who, [])
	var why: String = SkillPaths.reason(GameState, who, _picked, take)
	_action.disabled = _pending or why != ""
	_action.text = "Waiting for host" if _pending else (why if why != "" else ("Take" if take else "Give back"))
	if _hint.text == "":
		var path: Dictionary = SkillPaths.path_for(_picked)
		_hint.text = "%s, step %d. Finish for a %s pin." % [path.name, path.steps.find(_picked) + 1, str(path.pin).to_lower()]


func _choose() -> void:
	if _pending or _action.disabled:
		return
	var id: String = _picked
	var book: int = _book
	var visit: int = _visit
	var who: String = GameState.local_player_id
	var held: bool = id in GameState.skill_picks.get(who, [])
	_steps[id].grab_focus()
	_pending = true
	_refresh_action()
	var answer: String = await FarmCommands.request(&"return_skill_step" if held else &"take_skill_step", [id])
	if not is_inside_tree() or _book != book:
		return
	_pending = false
	if _picked == id:
		_hint.text = answer
	_refresh_action()
	if _picked != id and answer != "":
		# Focus moved on while waiting: say which step the refusal is about.
		var path: Dictionary = SkillPaths.path_for(id)
		_hint.text = "%s, step %d: %s" % [path.name, path.steps.find(id) + 1, answer]
	if visible:
		_refresh()
	if visible and answer == "" and visit == _visit and who == GameState.local_player_id and not GameSettings.reduced_effects():
		var track: PathTrack = _tracks[SkillPaths.path_for(id).name]
		# A newer host snapshot may have moved the end of the line again.
		if track.path.steps.find(id) == (track.count if held else track.count - 1):
			track.flash(held)
