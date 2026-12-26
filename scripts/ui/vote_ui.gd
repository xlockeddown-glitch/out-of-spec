class_name VoteUI
extends CanvasLayer
## The camp table (slice 418): Quade and Dov, the two ways the ring's vote can go, and the
## shuttle the morning after. A pick takes two presses. Everything here comes from the shared
## card, so a guest sees the pick and who made it. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"vote_screen"
const REACH_SLACK: float = RingUI.REACH_SLACK
const BODY: int = RingUI.BODY
const SMALL: int = RingUI.SMALL
const SOUNDS: Dictionary[String, AudioStream] = GroundfallUI.SOUNDS

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
## The pick pressed once and not yet said out loud, or "".
var _armed: String = ""
## The card's step the message is about. Once a friend moves the card past it, the message is old.
var _said_step: int = -1
var _panel: PanelContainer = PanelContainer.new()
var _title: Label
var _said: Label
var _cards: HBoxContainer
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Button] = []
var _close: Button
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()


static func line(key: String) -> String:
	return VoteCase.line(key)


static func reach_problem(slack: float = 0.0) -> String:
	return VoteCase.reach_problem(GameState, GameState.local_player_id, slack)


## What E does here now.
static func verb() -> String:
	return line("verb_" + { "settled": "after", "morning": "meet" }.get(page(), page()))


## The page on show: the stage, or "morning" once the pick stands and the shuttle waits.
static func page() -> String:
	var stage: String = GameState.vote_stage
	return "morning" if stage == "chosen" and VoteCase.is_final(GameState) else stage


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(VoteUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	_panel.add_child(column)
	_title = _text(column, "", 32, ScopeTheme.INK)
	_said = _text(_card(column), "", BODY)
	_cards = _row(column)
	for choice: String in VoteCase.CHOICES:
		var card: VBoxContainer = _card(_cards)
		card.get_parent().size_flags_vertical = Control.SIZE_FILL
		_text(card, line("ui_head_" + choice), BODY)
		_text(card, _card_text(choice)).size_flags_vertical = Control.SIZE_EXPAND_FILL
		_button(card, choice, "").pressed.connect(_pick.bind(choice))
	var voices: HBoxContainer = _row(column)
	for who: String in VoteCase.VOICES:
		_button(voices, who, "").pressed.connect(_step.bind(who))
	_button(column, "meet", line("ui_meet")).pressed.connect(_step.bind("meet"))
	var footer: HBoxContainer = _row(column)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.custom_minimum_size = Vector2(700, 96)  # Room for three lines before the first layout.
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.groundfall_changed.connect(_changed)
	GameClock.day_started.connect(_changed.unbind(1))  # A guest hears groundfall_changed for the new day.
	_sound.volume_db = RingUI.SOUND_DB
	add_child(_sound)
	_fit()
	_refresh()
	_open_line()


func _fit() -> void:
	_panel.custom_minimum_size.x = minf(get_viewport().get_visible_rect().size.x, 1144.0) - 24.0


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	parent.add_child(row)
	return row


func _card(parent: Control) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(RingUI.PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 14))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	panel.add_child(column)
	return column


func _text(parent: Control, said: String = "", size: int = SMALL, color: Color = RingUI.INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String) -> Button:
	var button: Button = PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = 50.0
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	parent.add_child(button)
	_buttons[key] = button
	return button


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
	if _busy:
		return
	_armed = ""  # What was armed was about the card as it was.
	_refresh()
	if not _closing and (VoteCase.step_of(GameState) > _said_step or page() == "morning"):
		_open_line()


## Where things stand, under the cards. The talk pages say it all above.
func _open_line() -> void:
	match page():
		"heard":
			_message.text = PlayerText.glue(line("ui_heard"))
		"chosen":
			_message.text = PlayerText.glue(line("ui_chosen_" + _choice()) % _picker())
		_:
			_message.text = ""
	_said_step = VoteCase.step_of(GameState)


static func _choice() -> String:
	return str(VoteCase.state_of(GameState).get("choice", ""))


static func _picker() -> String:
	return CoopUI.player_name(str(VoteCase.state_of(GameState).get("who", "")))


static func _lines(key: String) -> String:
	return "\n".join(PackedStringArray(DataManager.get_value(VoteCase.TABLE, key, [])))


static func _card_text(choice: String) -> String:
	if choice == VoteCase.DOWN:
		return _lines("ui_card_down") % VoteCase.say(RingCase.num("PEOPLE"))
	return _lines("ui_card_stay") % [VoteCase.say(VoteCase.leaving(GameState)), VoteCase.say(VoteCase.staying(GameState))]


static func _talk_text(shown: String) -> String:
	var each: String = VoteCase.say(VoteCase.num("VOTES_EACH"))
	match shown:
		"called":
			return _lines("ui_tie") % [VoteCase.say(VoteCase.staying(GameState)), VoteCase.say(RingCase.num("PEOPLE")),
				VoteCase.say(VoteCase.leaving(GameState)), each, each, VoteCase.say(VoteCase.num("ASLEEP"))]
		"morning":
			return _lines("ui_morning_" + _choice()) % _picker()
		"settled":
			var day: int = GameClock.get_day_index()
			return VoteCase.daily_line(GameState, "quade", day) + "\n" + VoteCase.daily_line(GameState, "dov", day)
	return line("ui_tie_short") % each


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var shown: String = page()
	if shown == "":
		close()
		return
	var state: Dictionary = VoteCase.state_of(GameState)
	var focused: Control = get_viewport().gui_get_focus_owner()
	var index: int = PadPlace.button_index(_stops, focused)
	_title.text = line("ui_title_after" if shown == "settled" else "ui_title")
	_said.text = PlayerText.glue(_talk_text(shown))
	_cards.visible = shown in ["heard", "chosen"]
	for choice: String in VoteCase.CHOICES:
		var picked: bool = _choice() == choice
		_buttons[choice].disabled = picked
		_buttons[choice].text = line("ui_sure") if _armed == choice else (line("ui_is_pick") % line("ui_pick_" + choice) if picked else line("ui_pick_" + choice))
	for who: String in VoteCase.VOICES:
		_buttons[who].disabled = false
		_buttons[who].visible = shown in ["called", "heard", "chosen"]
		_buttons[who].text = line(("ui_again_" if state.get(who, false) else "ui_hear_") + who)
	_buttons["meet"].disabled = false
	_buttons["meet"].visible = shown == "morning"
	_stops.clear()
	for button: Button in _buttons.values():
		if button.is_visible_in_tree() and not button.disabled:
			_stops.append(button)
	_stops.append(_close)
	if focused not in _stops:
		_stops[clampi(index, 0, _stops.size() - 1)].grab_focus()


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	var button: Button = _buttons.get(key)
	return button if button in _stops and not button.disabled else null


func _step(job: String) -> void:
	_armed = ""
	_ask(FarmCommands.request.bind(&"vote_step", [job, VoteCase.step_of(GameState)]))


## The first press asks; the second, on the same one, says it.
func _pick(choice: String) -> void:
	if _busy or _closing:
		return
	if _armed != choice:
		_armed = choice
		_message.text = PlayerText.glue(line("ui_armed"))
		_refresh()
		return
	_armed = ""
	_ask(FarmCommands.request.bind(&"vote_choose", [choice, VoteCase.step_of(GameState)]))


## The jobs wait while the host answers.
func _ask(request: Callable) -> void:
	if _busy or _closing:
		return
	_busy = true
	for button: Button in _buttons.values():
		button.disabled = true
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	# A guest can hear back before the new state arrives, so the answer names its step.
	_said_step = maxi(VoteCase.step_of(GameState), int(answer.get("step", -1)) if answer is Dictionary else -1)
	if answer is Dictionary and SOUNDS.has(answer.get("sound", "")):
		_sound.stream = SOUNDS[answer.sound]
		_sound.play()
	_refresh()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var direction: int = 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
