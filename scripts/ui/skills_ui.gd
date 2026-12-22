class_name SkillsUI
extends Control
## The skills view: the lab's level, then each skill under its group's header, with its level, XP,
## what it does, how to train it and its next milestone. K opens and closes it on the farm and in the
## dome. The cards scroll (mouse wheel, up/down between cards, the right stick, the shoulders); CLOSE
## and, while the player holds an XP certificate, the button that opens the picker (XpCertificateUI)
## over it sit below the scroll.

const TEAL: Color = ScopeTheme.TEAL
const TEXT: Color = ScopeTheme.INK
const DIM: Color = ScopeTheme.INK_MUTED
## The scroll's height, as a share of the screen's [PLACEHOLDER].
const SCROLL_SHARE: float = 0.7
## Pixels a second the right stick scrolls at full tilt [PLACEHOLDER].
const STICK_SPEED: float = 1200.0
const STICK_DEADZONE: float = 0.25

var _rows: VBoxContainer
var _scroll: ScrollContainer
## Holds the spend button, beside CLOSE and outside the scroll.
var _spend_row: HBoxContainer
var _total_label: Label
var _close_button: Button
var _picker: XpCertificateUI
var _glyph: Label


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
		return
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
	_refresh()
	show()
	_scroll.scroll_vertical = 0
	_focus_soon(_close_button)


## Focus to `target` a frame later, once a card added in this refresh has been laid
## out (the scroll's follow_focus then brings it into view). `grab_now` also focuses
## immediately, for a control that was already in the tree. Skipped if something
## else took focus, or the view was closed.
func _focus_soon(target: Control, grab_now: bool = true) -> void:
	if grab_now:
		target.grab_focus()
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(target) and target.is_inside_tree() and visible and target.focus_mode != Control.FOCUS_NONE:
		var owner_now: Control = get_viewport().gui_get_focus_owner()
		if owner_now == null or not is_instance_valid(owner_now) or owner_now == target:
			target.grab_focus()


func _on_xp_changed(_player_id: String, _skill_id: String) -> void:
	if visible:
		_refresh()


## While the picker is open the buttons and cards under it take no focus, so no
## key or pad reaches them. When it closes, by Esc or its BACK, focus comes back here.
func _on_picker_shown_or_hidden() -> void:
	_refresh()
	if visible and not _picker.visible:
		_focus_soon(_close_button)


func _refresh() -> void:
	# A card that had focus keeps it, by its place, across the rebuild.
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var focus_at: int = -1
	# The spend button is built again too: focus on it goes to the new one, or to CLOSE.
	var spend_had_focus: bool = focused != null and focused.get_parent() == _spend_row
	var cards: Array[PanelContainer] = []
	for child: Node in _rows.get_children():
		if child is PanelContainer:
			if child == focused:
				focus_at = cards.size()
			cards.append(child as PanelContainer)
	for child: Node in _rows.get_children() + _spend_row.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	cards.clear()
	if _total_label != null:
		_total_label.text = total_level_text()
	if is_inside_tree():
		_scroll.custom_minimum_size.y = roundf(get_viewport_rect().size.y * SCROLL_SHARE)
	var under: Control.FocusMode = Control.FOCUS_NONE if _picker.visible else Control.FOCUS_ALL
	cards.append(_skill_card([GameState.lab_text(), "    " + GameState.lab_effects_text()], under, ScopeTheme.TEAL))
	_rows.add_child(cards[-1])
	var group: String = ""
	for id: String in GameState.skill_ids():
		if GameState.skill_group(id) != group:
			group = GameState.skill_group(id)
			var heading: Label = ScopeTheme.label(group.to_upper(), ScopeTheme.ENAMEL_TOP, 18)
			heading.name = "Group_%s" % group.replace(" ", "_")
			_rows.add_child(heading)
		cards.append(_skill_card([GameState.skill_text(id), "    " + GameState.skill_effects_text(id),
			"    " + GameState.skill_description(id), "    " + GameState.skill_ways_text(id),
			"    " + GameState.skill_milestone_text(id)], under))
		_rows.add_child(cards[-1])
	_close_button.focus_mode = under
	var held: int = _picker.spendable().size()
	var spend: Button = null
	if held > 0:
		spend = ScopeTheme.button("SPEND AN XP CERTIFICATE  (%s held)" % SP811.integer(held), 20)
		spend.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		spend.focus_mode = under
		spend.pressed.connect(_picker.open)
		_spend_row.add_child(spend)
	# Up and down walk the cards in order; down from the last goes to the buttons.
	for i: int in cards.size():
		if i > 0:
			cards[i].focus_neighbor_top = cards[i].get_path_to(cards[i - 1])
		if i < cards.size() - 1:
			cards[i].focus_neighbor_bottom = cards[i].get_path_to(cards[i + 1])
	if is_inside_tree():
		cards[-1].focus_neighbor_bottom = cards[-1].get_path_to(spend if spend != null else _close_button)
		_close_button.focus_neighbor_top = _close_button.get_path_to(cards[-1])
		if spend != null:
			spend.focus_neighbor_top = spend.get_path_to(cards[-1])
		if focus_at >= 0 and focus_at < cards.size() and under == Control.FOCUS_ALL:
			_focus_soon(cards[focus_at], false)
		elif spend_had_focus and under == Control.FOCUS_ALL:
			_focus_soon(spend if spend != null else _close_button, false)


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
		if i > 0 and lines[i].strip_edges() == "":
			continue
		box.add_child(ScopeTheme.label(lines[i], TEXT if i == 0 else (DIM if i != 2 else TEXT), 20 if i == 0 else 16))
	var ring := Panel.new()
	ring.name = &"FocusRing"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override(&"panel", ScopeTheme.focus_box())
	ring.hide()
	card.add_child(ring)
	card.focus_entered.connect(ring.show)
	card.focus_exited.connect(ring.hide)
	return card
