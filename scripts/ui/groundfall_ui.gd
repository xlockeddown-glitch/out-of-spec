class_name GroundfallUI
extends CanvasLayer
## The laundry pod's hatch (slice 416): meeting Tamsin, the Air Card, and a word with the
## four once they have camped. Only shared readings appear here, and talking at the camp
## changes nothing. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"groundfall_screen"
const PAPER := NotebookPaper.PAPER
const INK := ScopeTheme.CARD_INK
const REACH_SLACK: float = 1.0
const EDGE: float = 12.0
const SCROLL_STEP: int = 120
const BODY: int = 24
const SMALL: int = 22
const CAPTION: int = 20  # words painted beside a bar or a bottle
const SOUND_DB: float = -8.0  # [PLACEHOLDER]
const SOUNDS: Dictionary[String, AudioStream] = {
	"page": preload("res://assets/sounds/door_wipe.wav"),
	"read": preload("res://assets/sounds/door_hold.wav"),
	"good": preload("res://assets/sounds/door_better.wav"),
	"bad": preload("res://assets/sounds/door_unclear.wav"),
}

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
## Wrong answers this player has paid for, with what was said. Pressing one again is free.
static var _wrong: Dictionary[String, Dictionary] = {}
var _said_step: int = -1
var _stick: Stick = Stick.new()
## Already camped when the screen opened, so it greets instead of showing the landing.
var _camped_before: bool = false
var _panel: PanelContainer = PanelContainer.new()
var _scroll: ScrollContainer = ScrollContainer.new()
var _title: Label
var _talk: Control
var _peas: HBoxContainer
var _said: Label
var _card_page: Control
var _true: Dictionary[String, Label] = {}
var _shown: Dictionary[String, Label] = {}
var _fit_part: Control
var _roomy := false
var _why_part: Control
var _guide: Label
var _bottles: Control
var _limits: Control
var _result: Label
var _message: Label = ScopeTheme.label("", PaperTheme.WARN, SMALL)
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Control] = []
var _close: Button
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()


static func line(key: String) -> String:
	return GroundfallCase.line(key)


static func reach_problem(slack: float = 0.0) -> String:
	return GroundfallCase.reach_problem(GameState, GameState.local_player_id, slack)


static func person_name(who: String) -> String:
	return line("people/" + who)


## Who the local player stands nearest to at the camp.
static func nearest_person() -> String:
	return GroundfallCamp.person_near(ClaimCase.foot_of(GameState, GameState.local_player_id))


## What E does here now.
static func verb() -> String:
	match GameState.groundfall_stage:
		"called":
			return line("verb_called")
		"landed":
			return line("verb_talk") % person_name(nearest_person())
	return line("verb_card")


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(GroundfallUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(ScopeTheme.GLASS_DEEP, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = PaperTheme.theme()
	add_child(shade)
	var style: StyleBoxFlat = PaperTheme.sheet(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	# The card is centred. The title and the footer stay put; when the largest text makes the card
	# taller than the screen, only the body between them scrolls.
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = _column(_panel, 10)
	_title = PaperTheme.head(_text(column, "", 32, PaperTheme.TITLE_INK), &"rocket", PaperTheme.PEACH)
	safe_focus(_title)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	var body: VBoxContainer = _column(_scroll, 10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.minimum_size_changed.connect(_fit)  # Wrapped text only knows its height once it has its width.
	_build_talk(body)
	_build_card(body)
	var footer: HBoxContainer = _row(column)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.custom_minimum_size = Vector2(700, 96)  # Room for three lines before the first layout.
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_close = ScopeTheme.button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close.pressed.connect(close)
	outline(_close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.groundfall_changed.connect(_changed)
	GameState.quests_changed.connect(_refresh_offer)
	GameState.farm_loaded.connect(close)
	if not GameState.farm_loaded.is_connected(_forget):
		GameState.farm_loaded.connect(_forget)
	if GameState.groundfall_stage == "called":
		_forget()
	_sound.volume_db = SOUND_DB
	add_child(_sound)
	_camped_before = GameState.groundfall_stage == "landed"
	if _camped_before:
		_say(nearest_person())
	_refresh()
	_fit()
	_said_step = _card_step()
	var last: Dictionary = _wrong.get("last", {})
	_message.text = PlayerText.glue(_hint_text(last.line) if last.get("step", -1) == _card_step() else _opening())


## The hatch before the card, and the camp after it: one page of talk.
func _build_talk(parent: Control) -> void:
	var page: VBoxContainer = _column(parent, 12)
	_talk = page
	_said = _text(_card(page), "", BODY)
	_button(page, "meet", line("ui_meet")).pressed.connect(_step.bind("meet"))
	var people: HBoxContainer = _row(page)
	for who: String in GroundfallCase.PEOPLE:
		_button(people, who, person_name(who)).pressed.connect(_say.bind(who))
	_peas = _row(page)
	_button(_peas, GeraldQuest.ID, GeraldQuest.line("ask")).pressed.connect(_ask_posy.bind(GeraldQuest.open_home))
	_button(_peas, PeaLampQuest.ID, PeaLampQuest.line("ask")).pressed.connect(_ask_posy.bind(PeaLampQuest.open_home))
	var jobs := _row(page)
	_button(jobs, SorryBoltQuest.ID, SorryBoltQuest.line("ask")).pressed.connect(_open_card.bind(SorryBoltQuest.ID, SorryBoltQuest.card.bind(true)))
	_button(jobs, TankQuest.ID, TankQuest.line("ask")).pressed.connect(_open_card.bind(TankQuest.ID, TankQuest.card))
	var camp_jobs := _row(page)
	_button(camp_jobs, Bed114Quest.ID, Bed114Quest.line("ask")).pressed.connect(_open_card.bind(Bed114Quest.ID, Bed114Quest.card))
	_button(camp_jobs, BeanbagQuest.ID, BeanbagQuest.line("ask")).pressed.connect(_open_card.bind(BeanbagQuest.ID, BeanbagQuest.card))
	_button(camp_jobs, CloudQuest.ID, CloudQuest.line("ask")).pressed.connect(_open_card.bind(CloudQuest.ID, CloudQuest.card))
	_button(camp_jobs, BlanketQuest.ID, BlanketQuest.line("ask")).pressed.connect(_open_card.bind(BlanketQuest.ID, BlanketQuest.card))
	var field_day := _row(page)
	_button(field_day, RopeScaleQuest.ID, RopeScaleQuest.line("ask")).pressed.connect(_open_card.bind(RopeScaleQuest.ID, RopeScaleQuest.card))
	_button(field_day, SlideQuest.ID, SlideQuest.line("ask")).pressed.connect(_open_card.bind(SlideQuest.ID, SlideQuest.card))
	_button(field_day, SnailTrailQuest.ID, SnailTrailQuest.line("ask")).pressed.connect(_open_card.bind(SnailTrailQuest.ID, SnailTrailQuest.card))
	_button(field_day, CatchStickQuest.ID, CatchStickQuest.line("ask")).pressed.connect(_open_card.bind(CatchStickQuest.ID, CatchStickQuest.card))


func _open_card(id: String, card: Callable) -> void:
	tree_exited.connect(_hand_on.bind(SideCardUI.open_for.bind(id, card), get_parent()), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	close()


func _refresh_offer() -> void:
	if _talk.visible:
		_refresh()


# `room` stays untyped: a room freed with its page cannot be passed to a Node.
static func _hand_on(open: Callable, room: Variant) -> void:
	if is_instance_valid(room):
		open.call(room)


func _ask_posy(open: Callable) -> void:
	tree_exited.connect(_hand_on.bind(open, get_parent()), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	close()


func _build_card(parent: Control) -> void:
	var page: HBoxContainer = _row(parent)
	_card_page = page
	var left: VBoxContainer = _card(page)
	_text(left, line("ui_head") % SP811.number(GroundfallCase.num("LIMIT_PPM"), 0), BODY)
	var table: GridContainer = GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override(&"h_separation", 12)
	table.add_theme_constant_override(&"v_separation", 4)
	left.add_child(table)
	for head: String in ["what", "true", "shown"]:
		_text(table, line("ui_col_" + head), SMALL, ScopeTheme.CARD_INK_MUTED)
	for what: String in GroundfallCase.reads_all():
		_text(table, line("ui_row_" + what))
		_true[what] = _text(table)
		var cell: HBoxContainer = _row(table)
		cell.custom_minimum_size.y = 46
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_shown[what] = _text(cell)
		_shown[what].size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_button(cell, what, line("ui_take"), 46).pressed.connect(_step.bind(what))
	_text(left, line("ui_doubt") % SP811.number(GroundfallCase.num("U_READ_PPM"), 0), SMALL, ScopeTheme.CARD_INK_MUTED)
	var right: VBoxContainer = _column(page, 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result = _text(right, "", BODY, PaperTheme.INK)
	_limits = picture(right, 60, _draw_limits)
	_guide = _text(right, "", BODY, PaperTheme.INK)
	_bottles = picture(right, 110, _draw_bottles)
	_fit_part = _column(right, 8)
	for choice: String in GroundfallCase.FITS:
		var row: HBoxContainer = _row(_fit_part)
		picture(row, 50, _draw_pick.bind(choice), 96)
		_button(row, choice, line("ui_" + choice)).pressed.connect(_answer.bind("fit", choice))
	_why_part = _column(right, 8)
	_text(_why_part, line("ui_why"), SMALL, PaperTheme.INK)
	picture(_why_part, 60, _draw_pressure)
	for why: String in GroundfallCase.WHYS:
		_button(_why_part, why, line("ui_why_" + why)).pressed.connect(_answer.bind("why", why))
	for part: Control in [_fit_part, _why_part]:
		_text(part, line("ui_cost") % Shuttle.span_text(GroundfallCase.num("WRONG_H")), SMALL, PaperTheme.INK)
	_button(right, "sign", line("ui_sign")).pressed.connect(_step.bind("sign"))


## Both cards use the same quiet focus stop when a page turns.
static func safe_focus(title: Label) -> void:
	title.focus_mode = Control.FOCUS_ALL
	title.focus_entered.connect(title.queue_redraw)
	title.focus_exited.connect(title.queue_redraw)
	title.draw.connect(func() -> void:
		if title.has_focus():
			title.draw_line(Vector2(0, title.size.y), title.size, PaperTheme.TEAL_INK, 3.0)
	)


static func outline(button: Button) -> void:
	var ring: StyleBoxFlat = PaperTheme.ring()
	ring.shadow_size = 0
	ring.draw_center = false
	button.add_theme_stylebox_override(&"focus", ring)


class Stick:
	var held: Vector2 = Pads.left_stick()

	func fresh(event: InputEventJoypadMotion) -> bool:
		var axis: int = event.axis
		if axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return false
		if absf(event.axis_value) < DialUI.STICK_REST:
			held[axis] = 0.0
		if absf(event.axis_value) < DialUI.STICK_PUSH or held[axis] * signf(event.axis_value) >= DialUI.STICK_REST:
			return false
		held[axis] = event.axis_value
		return true


static func picture(parent: Control, height: float, paint: Callable, width: float = 0) -> Control:
	var art := Control.new()
	art.custom_minimum_size = Vector2(width, height)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func() -> void:
		var grown: float = _grown(art)
		art.custom_minimum_size = Vector2(width, height) * grown
		art.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * grown)
		paint.call(art))
	if width == 0:
		art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(art)
	return art


## How much larger a picture is painted, so its words can be read on a small screen.
static func _grown(art: Control) -> float:
	return PhoneZoom.drawn(art, CAPTION) / float(CAPTION)


static func _wide(art: Control) -> float:
	return art.size.x / _grown(art)


static func bar(art: Control, y: float, caption: String, fraction: float, tint: Color) -> void:
	art.draw_string(art.get_theme_default_font(), Vector2(0, y + 18), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, CAPTION, PaperTheme.INK)
	var track := Rect2(130, y + 4, _wide(art) - 140, 16)
	art.draw_rect(track, NotebookPaper.PAPER_EDGE)
	track.size.x *= fraction
	art.draw_rect(track, tint)


func _draw_limits(art: Control) -> void:
	var before: float = GroundfallCase.shown_ppm("shelter")
	bar(art, 0, "Before", 1.0, PaperTheme.BAD)
	bar(art, 30, "After", float(GameState.groundfall_state.air) / before, PaperTheme.TEAL_INK)
	var x: float = 130 + (_wide(art) - 140) * GroundfallCase.num("LIMIT_PPM") / before
	art.draw_line(Vector2(x, 0), Vector2(x, 56), PaperTheme.INK, 4)


func _draw_pressure(art: Control) -> void:
	for i: int in 2:
		bar(art, i * 30, "Here" if i == 0 else "On the pod", GroundfallCase.kpa(GroundfallCase.PRESSURE_READS[i]) / GroundfallCase.kpa("here"), PaperTheme.TEAL_INK)


func _draw_bottles(art: Control) -> void:
	for i: int in 2:
		var x: float = _wide(art) * (0.25 + i * 0.5)
		var read: bool = GroundfallCase.has_read(GameState.groundfall_state, "zero" if i == 0 else "span")
		art.draw_rect(Rect2(x - 13, 3, 26, 10), NotebookPaper.PAPER_EDGE)
		art.draw_rect(Rect2(x - 26, 14, 52, 60), PaperTheme.INK, false, 3)
		if i == 1 and read:
			art.draw_rect(Rect2(x - 22, 20, 44, 51), NotebookPaper.CLOTH)
		var mark: float = 71 - i * 51 * GroundfallCase.num("SPAN_PPM") / GroundfallCase.shown_ppm("span")
		art.draw_line(Vector2(x - 33, mark), Vector2(x + 33, mark), PaperTheme.INK, 4)
		var words: String = "Empty: right" if i == 0 else "Test: too high"
		if not read:
			words = "Empty: ?" if i == 0 else "Test: ?"
		art.draw_string(art.get_theme_default_font(), Vector2(x - 100, 101), words, HORIZONTAL_ALIGNMENT_CENTER, 200, CAPTION, PaperTheme.INK)


func _draw_pick(art: Control, choice: String) -> void:
	for i: int in 2:
		var x: int = 10 + 46 * i
		art.draw_rect(Rect2(x, 44 - 24 * i, 28, 24 * i), NotebookPaper.PAPER_EDGE)
		if i == 1 or choice == "offset":
			art.draw_rect(Rect2(x, 32 - 24 * i, 28, 12), NotebookPaper.CLOTH)
		art.draw_line(Vector2(x - 4, 44), Vector2(x + 32, 44), PaperTheme.INK, 3)


## A page that offers a side quest needs bigger words and keys on a phone.
func _has_offer() -> bool:
	return _talk.visible and (_buttons[SorryBoltQuest.ID].visible or _buttons[TankQuest.ID].visible or _buttons[Bed114Quest.ID].visible or _buttons[BeanbagQuest.ID].visible or _buttons[CloudQuest.ID].visible or _buttons[BlanketQuest.ID].visible or _peas.visible \
		or FieldDay.GIVERS.keys().any(func(id: String) -> bool: return _buttons[id].visible))


func _fit() -> void:
	if not is_inside_tree() or _close == null or _said == null:
		return
	var size := get_viewport().get_visible_rect().size
	_roomy = _has_offer()
	var zoom := get_viewport().get_screen_transform().get_scale().y
	var words: int = ceili(15 / zoom) if _roomy else 0
	var tall: float = ceilf(49.0 / zoom) if _roomy else 0.0
	for key: String in GroundfallCase.PEOPLE + ["meet", SorryBoltQuest.ID, GeraldQuest.ID, PeaLampQuest.ID, TankQuest.ID, Bed114Quest.ID, BeanbagQuest.ID, CloudQuest.ID, BlanketQuest.ID] + FieldDay.GIVERS.keys():
		_buttons[key].custom_minimum_size.y = maxf(50, tall)
		_buttons[key].add_theme_font_size_override(&"font_size", maxi(SMALL, words))
	_close.custom_minimum_size.y = maxf(52, tall)
	_close.add_theme_font_size_override(&"font_size", maxi(BODY, words))
	_said.add_theme_font_size_override(&"font_size", maxi(BODY, words))
	_panel.custom_minimum_size.x = minf(size.x - 24, 780 / zoom) if _roomy else minf(size.x, 1144.0) - 24.0
	# The body gets the height it needs, up to what the screen has left beside the title and footer.
	_scroll.custom_minimum_size.y = 0.0
	var around: float = _panel.get_combined_minimum_size().y
	var room: float = get_viewport().get_visible_rect().size.y - 2.0 * EDGE - around
	_scroll.custom_minimum_size.y = maxf(80.0, minf(_scroll.get_child(0).get_combined_minimum_size().y, room))
	_show_focus.call_deferred()


## A body that has just grown or shrunk may have left the focused button where follow_focus could not reach it.
func _show_focus() -> void:
	if _closing or not is_inside_tree():
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and _scroll.is_ancestor_of(focused):
		_scroll.ensure_control_visible(focused)


func _column(parent: Control, gap: int) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", gap)
	parent.add_child(column)
	return column


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	parent.add_child(row)
	return row


func _card(parent: Control) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", PaperTheme.card(parent, 14))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	return _column(panel, 6)


func _text(parent: Control, said: String = "", size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = ScopeTheme.label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, height: float = 50.0) -> Button:
	var button: Button = ScopeTheme.button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = height
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	outline(button)
	parent.add_child(button)
	_buttons[key] = button
	return button


static func _forget() -> void:
	_wrong.clear()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _process(_delta: float) -> void:
	if reach_problem(REACH_SLACK) != "":
		close()


func _changed() -> void:
	if not _busy:
		_refresh()
		if _card_step() > _said_step:
			_said_step = _card_step()
			_message.text = PlayerText.glue(_opening())


## The first line on the screen: what to do next. Talk pages say it all above.
static func _opening() -> String:
	match GameState.groundfall_stage:
		"called", "landed":
			return ""
		"read":
			return line("ui_met")
		"solved" when not GroundfallCase.has_read(GameState.groundfall_state, "here") or not GroundfallCase.has_read(GameState.groundfall_state, "card"):
			return line("ui_solved_unread")
	return line("ui_" + GameState.groundfall_stage)


static func _lines(key: String) -> String:
	return "\n".join(PackedStringArray(DataManager.get_value(GroundfallCase.TABLE, key, [])))


static func _ppm_text(ppm: float) -> String:
	return line("ui_ppm") % SP811.number(ppm, 0)


## A tuned monitor must not replace the reading already on the card.
static func _saved_band() -> String:
	var result: Dictionary = GroundfallCase.as_gain()
	result.air = GameState.groundfall_state.get("air", 0)
	return GroundfallCase.band_text(result)


static func true_text(what: String) -> String:
	match what:
		"shelter":
			return line("ui_ppm") % _saved_band() if int(GameState.groundfall_state.get("air", 0)) > 0 else line("ui_unknown")
		"zero":
			return _ppm_text(0.0)
		"span":
			return line("ui_span_true") % [SP811.number(GroundfallCase.num("SPAN_PPM"), 0), SP811.number(GroundfallCase.bottle_doubt(), 0)]
	return line("ui_blank")


static func shown_text(what: String) -> String:
	if what in GroundfallCase.PRESSURE_READS:
		return line("ui_kpa") % SP811.number(GroundfallCase.kpa(what), 0)
	return _ppm_text(GroundfallCase.shown_ppm(what))


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var stage: String = GameState.groundfall_stage
	if stage == "":
		close()
		return
	var state: Dictionary = GameState.groundfall_state
	var focused: Control = get_viewport().gui_get_focus_owner()
	var talking: bool = stage == "called" or stage == "landed"
	_title.text = line("ui_title_hatch" if stage == "called" else "ui_title_camp" if stage == "landed" else "ui_title")
	_talk.visible = talking
	_card_page.visible = not talking
	if stage == "called":
		_said.text = PlayerText.glue(_lines("ui_hatch"))
	elif stage == "landed" and not _camped_before:
		_camped_before = true
		_said.text = PlayerText.glue(_lines("ui_landed"))
	_bottles.queue_redraw()
	for what: String in GroundfallCase.reads_all():
		_true[what].text = PlayerText.glue(true_text(what))
		_shown[what].text = PlayerText.glue(shown_text(what))
		_shown[what].visible = GroundfallCase.has_read(state, what)
	var can_fit: bool = stage in ["read", "spanned"] and GroundfallCase.has_read(state, "span")
	_fit_part.visible = can_fit
	_why_part.visible = stage == "solved" and GroundfallCase.has_read(state, "here") and GroundfallCase.has_read(state, "card")
	_result.visible = stage in ["solved", "explained"]
	_result.text = PlayerText.glue(line("ui_result") % _saved_band())
	_limits.visible = _result.visible
	_bottles.visible = not _result.visible
	_guide.visible = _bottles.visible or (stage == "solved" and not _why_part.visible)
	_guide.text = line("ui_fit" if can_fit else "ui_solved_unread" if _result.visible else "ui_met")
	_stops.clear()
	_stops.append(_title)
	for key: String in _buttons:
		var button: Button = _buttons[key]
		button.disabled = false
		if key == "meet":
			button.visible = stage == "called"
		elif key == PeaLampQuest.ID:
			button.visible = stage == "landed" and PeaLampQuest.can_ask()
		elif key == GeraldQuest.ID:
			button.visible = stage == "landed" and GeraldQuest.can_ask()
		elif key == Bed114Quest.ID:
			button.visible = stage == "landed" and Bed114Quest.offered(GameState) \
				and HillQuests.is_at(GameState, GameState.local_player_id, "tamsin")
		elif key == BlanketQuest.ID:
			button.visible = BlanketQuest.offered(GameState) and HillQuests.is_at(GameState, GameState.local_player_id, "tamsin")
		# Dov and Posy stand close together, so each job shows only beside the nearer of the two.
		elif key == CloudQuest.ID:
			button.visible = CloudQuest.offered(GameState) and HillQuests.is_at(GameState, GameState.local_player_id, "posy") \
				and GroundfallCamp.person_near(ClaimCase.foot_of(GameState, GameState.local_player_id)) == "posy"
		elif key == BeanbagQuest.ID:
			button.text = PlayerText.glue(BeanbagQuest.line("again" if BeanbagQuest.open_daily(GameState) else "ask"))
			button.visible = (BeanbagQuest.offered(GameState) or BeanbagQuest.open_daily(GameState)) \
				and HillQuests.is_at(GameState, GameState.local_player_id, "dov") \
				and GroundfallCamp.person_near(ClaimCase.foot_of(GameState, GameState.local_player_id)) == "dov"
		elif key in FieldDay.GIVERS:
			var daily: bool = FieldDay.is_open_daily(GameState, key)
			var giver: String = FieldDay.GIVERS[key]
			button.text = PlayerText.glue(FieldDay.words_of(key, "again" if daily else "ask"))
			button.visible = (FieldDay.is_offered(GameState, key) or daily) and HillQuests.is_at(GameState, GameState.local_player_id, giver) \
				and (giver != "dov" or GroundfallCamp.person_near(ClaimCase.foot_of(GameState, GameState.local_player_id)) == giver)
		elif key in [SorryBoltQuest.ID, TankQuest.ID]:
			var offered := SorryBoltQuest.offered(GameState) if key == SorryBoltQuest.ID else TankQuest.offered(GameState)
			button.visible = stage == "landed" and offered \
				and HillQuests.is_at(GameState, GameState.local_player_id, "ferro")
		elif key in GroundfallCase.PEOPLE:
			button.visible = stage == "landed"
		elif key in GroundfallCase.reads_all():
			button.visible = not talking and not GroundfallCase.has_read(state, key)
		elif key in GroundfallCase.WHYS:
			button.visible = _why_part.visible
		elif key == "sign":
			button.visible = stage == "explained"
		else:
			button.visible = can_fit
		if button.visible and not button.disabled:
			_stops.append(button)
	_peas.visible = _buttons[GeraldQuest.ID].visible or _buttons[PeaLampQuest.ID].visible
	_stops.append(_close)
	if _roomy != _has_offer():
		_fit()
	if focused not in _stops:
		_title.grab_focus()


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	var button: Button = _buttons.get(key)
	return button if button in _stops and not button.disabled else null


## A line from one of the four. Only this player hears it.
func _say(who: String) -> void:
	_said.text = PlayerText.glue(VoteCase.daily_line(GameState, who, GameClock.get_day_index()))


func _step(job: String) -> void:
	_ask(FarmCommands.request.bind(&"groundfall_step", [job, _card_step()]))


## Reading the empty bottle changes the hint. Reading a pressure doesn't.
func _answer(question: String, choice: String) -> void:
	if _busy or _closing:
		return
	var tried: String = "%s %s %s" % [question, choice, GroundfallCase.has_read(GameState.groundfall_state, "zero")]
	if _wrong.has(tried):
		_show_answer(_wrong[tried])
	else:
		_ask(FarmCommands.request.bind(&"groundfall_answer", [question, choice, 0, _card_step()]), tried)


## Which card the player acted on: the host refuses a press on an older one.
func _card_step() -> int:
	return int(GameState.groundfall_state.get("step", 0))


## The jobs wait while the host answers.
func _ask(request: Callable, tried: String = "") -> void:
	if _busy or _closing:
		return
	_busy = true
	_message.text = FarmCommands.WAITING_TEXT
	for button: Button in _buttons.values():
		button.disabled = true
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	if tried != "" and answer is Dictionary and answer.get("sound", "") == "bad":
		_wrong[tried] = answer
		_wrong["last"] = answer
	_show_answer(answer)
	_refresh()


static func _hint_text(said: String) -> String:
	return said + " " + line("ui_why_hint") if said in [line("why_battery"), line("why_ground")] else said


func _show_answer(answer: Variant) -> void:
	_said_step = maxi(_card_step(), int(answer.get("step", -1)) if answer is Dictionary else -1)
	var said: String = _hint_text(WellUI.said_by(answer))
	_message.text = PlayerText.glue("No reply. Check the card. The hour may have been spent." if said in [FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER] else said)
	if answer is Dictionary and SOUNDS.has(answer.get("sound", "")):
		_sound.stream = SOUNDS[answer.sound]
		_sound.play()


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if _scroll_by(event) or (event is InputEventJoypadMotion and not _stick.fresh(event)):
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var direction: int = 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused is Button and focused in _stops and not focused.disabled:
		focused.pressed.emit()


## Page Up, Page Down, Home, End and the phone's scroll actions move the body, which no button may be showing.
func _scroll_by(event: InputEvent) -> bool:
	if event.is_action_pressed(&"phone_scroll_up", true) or (event is InputEventKey and event.pressed and event.keycode == KEY_PAGEUP):
		_scroll.scroll_vertical -= SCROLL_STEP
	elif event.is_action_pressed(&"phone_scroll_down", true) or (event is InputEventKey and event.pressed and event.keycode == KEY_PAGEDOWN):
		_scroll.scroll_vertical += SCROLL_STEP
	elif event is InputEventKey and event.pressed and event.keycode == KEY_HOME:
		_scroll.scroll_vertical = 0
	elif event is InputEventKey and event.pressed and event.keycode == KEY_END:
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
	else:
		return false
	return true


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
