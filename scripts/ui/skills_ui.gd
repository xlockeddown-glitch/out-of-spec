class_name SkillsUI
extends Control
## The skills view: the lab's level, then each skill under its group's header, with its level, XP,
## what it does, how to train it and its next milestone. K opens and closes it on the farm and in the
## dome. The cards scroll (mouse wheel, up/down between cards, the right stick, the shoulders); CLOSE
## and, while the player holds an XP certificate, the button that opens the picker (XpCertificateUI)
## over it sit below the scroll.
## The cards are made once, a frame at a time before the view is first opened, and stay. A change
## is noted and shown once a frame, and only the card of a skill whose XP moved gets new words.

const TEAL: Color = ScopeTheme.TEAL
const TEXT: Color = ScopeTheme.INK
const DIM: Color = ScopeTheme.INK_MUTED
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
	theme = ScopeTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size = Vector2(980, 0)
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
	title.add_theme_font_size_override(&"font_size", 50)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(title)
	_total_label = ScopeTheme.label("", ScopeTheme.ENAMEL_TOP, 20)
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
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override(&"separation", 12)
	column.add_child(bottom)
	_spend_row = HBoxContainer.new()
	_spend_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_spend_row)
	_close_button = ScopeTheme.button("CLOSE  (%s or %s)" % [Controls.key_label(&"open_skills"), Controls.key_label(&"ui_cancel")], 22)
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.pressed.connect(hide)
	_glyph = ScopeTheme.badge(&"ui_cancel")
	_close_button.add_child(_glyph)
	bottom.add_child(_close_button)
	GameState.skill_xp_changed.connect(_on_xp_changed)
	GameState.lab_xp_changed.connect(_on_xp_changed.bind("", ""))
	GameState.xp_certificates_changed.connect(_on_xp_changed.bind("", ""))
	_picker = XpCertificateUI.new()
	add_child(_picker)
	_picker.visibility_changed.connect(_on_picker_shown_or_hidden)
	hide()


func _process(delta: float) -> void:
	if not visible:
		# Ready before the first press of K.
		if _cards.size() <= _ids.size():
			_make_next_card()
		return
	if _changed:
		_refresh()
	if _laid_out < _cards.size():
		_lay_out(CARDS_A_FRAME)
	ScopeTheme.refresh_badge(_glyph)
	if _picker.visible or PlaytestNotes.is_typing():
		return
	# Any pad plugged in, not only the first: the one tilted most.
	var tilt: float = 0.0
	for device: int in Input.get_connected_joypads():
		var axis: float = Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y)
		if absf(axis) > absf(tilt):
			tilt = axis
	if absf(tilt) > STICK_DEADZONE:
		_scroll.scroll_vertical += roundi(tilt * STICK_SPEED * delta)


func _unhandled_input(event: InputEvent) -> void:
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
			hide()
	elif not _picker.visible:
		var pad := event as InputEventJoypadButton
		if pad != null and pad.pressed and pad.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			# The shoulders page through the cards.
			var page: int = roundi(_scroll.size.y * 0.8)
			_scroll.scroll_vertical += page if pad.button_index == JOY_BUTTON_RIGHT_SHOULDER else -page
	# No key press reaches the farm or the scene swap behind the view. Driving
	# polls Input, so the rover still answers.
	if key != null or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	_picker.hide()
	_shown_player = ""  # Every card is read again: another farm may be open now.
	_refresh()
	if _laid_out == 0:
		_lay_out(FIRST_CARDS)
	show()
	_scroll.scroll_vertical = 0
	_focus_soon(_close_button)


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
func _refresh() -> void:
	_changed = false
	refreshes += 1
	while _cards.size() <= _ids.size():
		_make_next_card()
	_total_label.text = total_level_text()
	if is_inside_tree():
		_scroll.custom_minimum_size.y = roundf(get_viewport_rect().size.y * SCROLL_SHARE)
	_write_card(LAB)
	# A new level can open something that a second skill's card names too, so then all are read.
	var every: bool = _shown_player != GameState.local_player_id
	for id: String in _shown_level:
		every = every or (GameState.skill_xp(id) != _shown_xp[id] and GameState.skill_level(id) != _shown_level[id])
	_shown_player = GameState.local_player_id
	for id: String in _shown_xp:
		if every or GameState.skill_xp(id) != _shown_xp[id]:
			_write_card(id)
	_refresh_spend()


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
	if is_inside_tree():
		# Down from the last card goes to the buttons, and up from them to it.
		last.focus_neighbor_bottom = last.get_path_to(_spend if _spend != null else _close_button)
		_close_button.focus_neighbor_top = _close_button.get_path_to(last)
		if _spend != null:
			_spend.focus_neighbor_top = _spend.get_path_to(last)


## Makes the next card in the list, with its group's heading before it. It is laid out later.
func _make_next_card() -> void:
	var at: int = _cards.size() - 1
	var id: String = LAB if at < 0 else _ids[at]
	if at >= 0 and (at == 0 or GameState.skill_group(id) != GameState.skill_group(_ids[at - 1])):
		var group: String = GameState.skill_group(id)
		var heading: Label = ScopeTheme.label(group.to_upper(), ScopeTheme.ENAMEL_TOP, 18)
		heading.name = "Group_%s" % group.replace(" ", "_")
		heading.hide()
		_rows.add_child(heading)
	var lines: Array[String] = ["", ""]
	if id != LAB:
		lines.assign(["", "", "    " + GameState.skill_description(id), "    " + GameState.skill_ways_text(id), ""])
	var card: PanelContainer = _skill_card(lines, _focus_under(), ScopeTheme.TEAL if id == LAB else ScopeTheme.GLASS_LINE)
	card.hide()
	var before: PanelContainer = _cards.values()[-1] if at >= 0 else null
	_cards[id] = card
	_write_card(id)
	_rows.add_child(card)
	# Up and down walk the cards in order.
	if before != null:
		card.focus_neighbor_top = card.get_path_to(before)
		before.focus_neighbor_bottom = before.get_path_to(card)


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
func _write_card(id: String) -> void:
	cards_written += 1
	var words: Node = _cards[id].get_child(0)
	if id == LAB:
		(words.get_child(0) as Label).text = GameState.lab_text()
		(words.get_child(1) as Label).text = "    " + GameState.lab_effects_text()
		return
	_shown_xp[id] = GameState.skill_xp(id)
	_shown_level[id] = GameState.skill_level(id)
	(words.get_child(0) as Label).text = GameState.skill_text(id)
	(words.get_child(1) as Label).text = "    " + GameState.skill_effects_text(id)
	var next: Label = words.get_child(4)
	next.text = "    " + GameState.skill_milestone_text(id)
	next.visible = next.text.strip_edges() != ""


## Formatted total-level heading for the SKILLS view, including milestone title when reached.
static func total_level_text(farm: Node = GameState, player_id: String = "") -> String:
	var total: int = Cosmetics.total_level(farm, player_id)
	var title: String = Cosmetics.total_level_title(total, farm.skill_ids().size())
	return "Total level %s  ·  %s" % [SP811.integer(total), title] if title != "" else "Total level %s" % SP811.integer(total)


## A card of `lines`: the first is the heading, the rest smaller under it. It
## takes focus (`focus`) with a ScopeTheme ring, and lets the wheel reach the scroll.
func _skill_card(lines: Array[String], focus: Control.FocusMode, edge: Color = ScopeTheme.GLASS_LINE) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = ScopeTheme.CARD
	card.focus_mode = focus
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	if edge != ScopeTheme.GLASS_LINE:
		card.add_theme_stylebox_override(&"panel", ScopeTheme.card_box(edge))
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(box)
	for i: int in lines.size():
		var line: Label = ScopeTheme.label(lines[i], TEXT if i == 0 else (DIM if i != 2 else TEXT), 20 if i == 0 else 16)
		line.visible = i < 2 or lines[i].strip_edges() != ""
		box.add_child(line)
	var ring := Panel.new()
	ring.name = &"FocusRing"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override(&"panel", ScopeTheme.focus_box())
	ring.hide()
	card.add_child(ring)
	card.focus_entered.connect(ring.show)
	card.focus_exited.connect(ring.hide)
	return card
