class_name SayAgainChetUI
extends GatherPanel

const Mode := MinigameSettings.Mode
const PEOPLE := {"Chet": "chet", "Bram": "bram", "Rick": "rill", "Dr. Lin": "lin", "Tibby": "tibby"}

var _page_id := -get_instance_id()
var _slot: int
var _day: int
var _at: Vector2
var _mode: int
var _ticket := 0
var _lost := false
var _age := 0.0
var _reply_at := 0.0
var _rest := true
var _axes: Dictionary[int, int] = {}
var _call: Dictionary
var _dial := 0
var _first := 0
var _choice := -1
var _compact: bool
var _phone: bool
var _sound := AudioStreamPlayer.new()
var _portrait := NpcPortraitView.new()
var _voice: Label
var _words: Label
var _other: Label
var _turns: HBoxContainer
var _choices: BoxContainer
var _change: Button
var _send: Button
var _back: Button

func _init() -> void:
	_cancel = &"radio_cancel"

func start(slot: int, day: int) -> void:
	_slot = slot
	_day = day
	_mode = MinigameSettings.mode()
	add_child(_sound)
	_build()
	_at = SayAgainChet.place(GameState, slot, day) if FarmBorders.ground_known(GameState.world_seed) else Vector2.INF
	if not _at.is_finite():
		close.call_deferred(RadioTuning.LATER)
		return
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed,
			GameState.crops_changed, GameState.nails_changed, GameState.well_changed, GameState.world_seed_changed]:
		changed.connect(_site_changed)
	var stick := Pads.left_stick()
	_axes = {JOY_AXIS_LEFT_X: int(signf(stick.x)), JOY_AXIS_LEFT_Y: int(signf(stick.y))}
	_request()

func _build() -> void:
	var center := _panel.get_parent() as CenterContainer
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if size.x > 1070:
		center.anchor_right = FieldPhoneHUD.left_anchor(size)
	_compact = size.y < 490 or size.x < 670
	_phone = PhoneZoom.is_small() and not _compact
	_panel.custom_minimum_size = Vector2(minf(780, size.x * center.anchor_right - 12), minf(536, size.y - 12))
	if _phone:
		# PhoneZoom enlarges this page. Keep it low enough that the keys stay on the screen with the words.
		var zoom := clampf((size.x - PhoneZoom.EDGE * 3 - PhoneZoom.KEY / PhoneZoom.pixels()) / 780, 1, PhoneZoom.MOST)
		_panel.custom_minimum_size.y = minf(536, floorf((size.y - PhoneZoom.EDGE * 2) / zoom) - 2)
	_panel.add_theme_stylebox_override(&"panel", PaperTheme.sheet(10 if _compact or _phone else 18))
	var stack := _track.get_parent() as VBoxContainer
	stack.add_theme_constant_override(&"separation", 6)
	_title.text = "Say Again, Chet"
	_title.add_theme_font_size_override(&"font_size", 26 if _compact else 34)
	(_title.get_child(0) as PaperSticker).show_as(&"dish", PaperTheme.PEACH)
	_back = _title.get_parent().get_child(1) as Button
	_back.text = "Close"
	_dress(_back)
	PaperTheme.tint(_back, PaperTheme.BLUE, 12, 12)
	# Only the message scrolls. Turning the wheel must not slide it under the pointer.
	var receiver := FieldPanel.side_by_side(stack)
	receiver.size_flags_vertical = SIZE_EXPAND_FILL
	_track.reparent(receiver)
	_track.focus_mode = FOCUS_NONE
	_track.custom_minimum_size = Vector2(98, 72) if _compact else (Vector2(170, 150) if _phone else Vector2(196, 180))
	_track.mouse_force_pass_scroll_events = false
	_track.gui_input.connect(_wheel_input)
	_track.add_child(_portrait)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.custom_minimum_size = Vector2.ZERO
	_portrait.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_portrait.hide()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	receiver.add_child(scroll)
	var body := FieldPanel.stack(scroll, 5 if _compact or _phone else 8)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.size_flags_vertical = SIZE_EXPAND_FILL
	_hint.reparent(body)
	_hint.add_theme_font_size_override(&"font_size", 16 if _compact else 21)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var card := PanelContainer.new()
	card.size_flags_vertical = SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(&"panel", PaperTheme.card(body, 8 if _compact or _phone else 15, PaperTheme.PEACH.lightened(0.65)))
	body.add_child(card)
	var lines := FieldPanel.stack(card, 3 if _compact else (5 if _phone else 10))
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	_voice = ScopeTheme.label("", PaperTheme.GOOD, 15 if _compact else 21)
	_words = ScopeTheme.label("", PaperTheme.INK, 16 if _compact else 23)
	_other = ScopeTheme.label("", PaperTheme.WARN, 14 if _compact else 18)
	for label: Label in [_voice, _words, _other]:
		lines.add_child(label)
	# The tuning keys stay put as the signal clears or a second voice appears.
	_turns = FieldPanel.side_by_side(stack)
	_key_button(_turns, "Turn left", _turn.bind(-1))
	_key_button(_turns, "Turn right", _turn.bind(1))
	if size.x < 410:
		_choices = FieldPanel.stack(body, 8)
	else:
		_choices = FieldPanel.side_by_side(stack) if _compact or _phone else FieldPanel.stack(stack, 8)
	for i: int in 3:
		var choice := _key_button(_choices, "", _answer.bind(i))
		choice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		PaperTheme.tint(choice, PaperTheme.HONEY, 10, 10)
	var last := FieldPanel.side_by_side(stack)
	last.custom_minimum_size.y = 48
	_turns.resized.connect(func() -> void: last.custom_minimum_size.y = _turns.size.y)
	# Reserve both places, including while waiting for the host or offering a retry.
	_change = _key_button(_place(last), "Change reply", _answer.bind(-1))
	PaperTheme.tint(_change, PaperTheme.PEACH, 12, 12)
	_send = _key_button(_place(last), "Listen", _request)
	FieldPanel.set_primary(_send)
	_choices.visibility_changed.connect(func() -> void: last.visible = not _choices.visible)

func _place(row: HBoxContainer) -> MarginContainer:
	var place := MarginContainer.new()
	place.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(place)
	return place

func _dress(button: Button) -> void:
	button.add_theme_stylebox_override(&"focus", _back.get_theme_stylebox(&"focus"))
	button.add_theme_font_size_override(&"font_size", 17 if _compact else 22)
	button.custom_minimum_size.y = 48

func _key_button(parent: Container, words: String, action: Callable) -> Button:
	var key := ScopeTheme.button(words)
	key.size_flags_horizontal = SIZE_EXPAND_FILL
	key.pressed.connect(action)
	parent.add_child(key)
	_dress(key)
	return key

func _hide_keys() -> void:
	for part: Control in [_turns, _choices, _change, _send]:
		part.hide()
	_back.grab_focus()

func _request() -> void:
	if _closed or _waiting or _age < _reply_at or (_rest and _pending):
		return
	_hide_keys()
	_waiting = true
	_pending = true
	_lost = false
	_hint.text = "Listening for the host..."
	_cancel_args = [_ticket if _ticket else _page_id]
	var reply: Variant = await FarmCommands.request(&"radio_finish" if _ticket else &"radio_start",
		[_ticket, _first, _choice, _dial] if _ticket else [_slot, _day, _mode, _page_id])
	_waiting = false
	if _closed:
		return
	_lost = not reply is Dictionary or reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
	if _lost or not reply.ok:
		_hint.text = ("No reply yet. Your call may be through." if _ticket else "No reply from the host.") if _lost else reply.reason
		if not _lost and reply.reason == RadioTuning.LATER:
			_pending = false
			return
		_send.text = "Check again" if _lost else "Try again"
		_send.show()
		_send.grab_focus()
	elif _ticket:
		_choice = reply.choice
		_finish(reply)
	else:
		_ticket = reply.ticket
		_cancel_args = [_ticket]
		_mode = reply.mode
		_call = RadioTuning.deal(GameState.world_seed, _day, _slot, reply.level, _mode)
		var row: Dictionary = _call.row
		_portrait.show_person(PEOPLE[row.caller], row.caller)
		for i: int in 3:
			(_choices.get_child(i) as Button).text = row.choices[i].text
		_show_signal()

func _play(note: int) -> void:
	if GameSettings.sound_volume() > 0:
		_sound.stream = MugCall.sound(note)
		_sound.play()

func _answer(index: int) -> void:
	if _rest or _closed or _age < _reply_at or not (_choices.visible if index >= 0 else _change.visible):
		return
	if index >= 0:
		_first = _dial
	else:
		_dial = _first
	_choice = index
	_play(1)
	_show_signal()

func _turn(step: int) -> void:
	if _rest or _closed or not _turns.visible:
		return
	_dial = posmod(_dial + step, _call.steps)
	if _gap() == 0:
		_reply_at = _age + 0.25
	_show_signal()
	_play(2 if _turns.visible else 4)

func _gap() -> int:
	return RadioTuning.gap(_dial, _call.first if _choice < 0 else _call.last, _call.steps)

func _show_signal() -> void:
	var row: Dictionary = _call.row
	var gap := _gap()
	var returning := _choice >= 0
	_turns.visible = gap != 0
	_choices.visible = gap == 0 and not returning
	_change.visible = returning
	_send.visible = gap == 0 and returning
	_portrait.visible = gap == 0
	_track.queue_redraw()
	_other.hide()
	_voice.add_theme_color_override(&"font_color", PaperTheme.GOOD if gap == 0 else PaperTheme.WARN)
	if gap != 0:
		_hint.text = "Turn again to hear how it went." if returning else "Turn the wheel until the words are clear."
		var direction := "left" if gap < 0 else "right"
		var strength := "Faint" if absi(gap) > 4 else ("Close" if absi(gap) > 1 else "Almost clear")
		_voice.text = "%s   /   %s" % [row.caller, strength]
		if _mode != Mode.SHARP:
			_voice.text += "   /   Turn " + direction
		_words.text = RadioTuning.broken(row.choices[_choice].reply if returning else row.opening, absi(gap))
		if _call.cross:
			_other.text = RadioTuning.broken(row.line, maxi(0, 6 - absi(gap)))
			_other.show()
		if get_viewport().gui_get_focus_owner() not in _turns.get_children():
			(_turns.get_child(0) as Button).grab_focus()
		return
	_voice.text = row.caller + "   /   Clear"
	if returning:
		_hint.text = "The caller is back. Listen to the answer."
		_words.text = "You said: " + row.choices[_choice].text
		_send.text = "Listen"
		_send.grab_focus()
	else:
		_hint.text = "Pick a reply to send over the radio."
		_words.text = row.opening
		if row.band == "double":
			_other.text = row.line
			_other.show()
		_portrait.speak("neutral", row.opening)
		(_choices.get_child(0) as Button).grab_focus()

func _finish(reply: Variant = null) -> void:
	_pending = false
	_lost = false
	_hide_keys()
	_voice.text = _call.row.caller
	_words.text = _call.row.choices[_choice].reply
	_hint.text = "Call complete. " + Winnings.words(reply)
	_portrait.speak("neutral", _words.text)
	_play(4)

func _site_changed() -> void:
	if _pending and not _closed and (not FarmBorders.ground_known(GameState.world_seed) or SayAgainChet.place(GameState, _slot, _day) != _at):
		close(RadioTuning.LATER)

func _process(delta: float) -> void:
	if _closed or not _back:
		return
	_rest = _rest and Pads.is_anything_down()
	_age += delta
	var who := GameState.local_player_id
	if _lost and _ticket and GameState.say_again_chet.get("day") == _day and _slot in GameState.say_again_chet.done.get(who, []):
		_finish()
	if _day != GameClock.get_day_index() or not OldShapes.near(GameState, who, _at) or (_pending and _age >= RadioTuning.WAIT):
		close(RadioTuning.LATER if _pending else "")

func _wheel_input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing() or not _turns.visible or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		_turn(-1 if event.position.x < _track.size.x * 0.5 else 1)
	elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_turn(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
	accept_event()

func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
		return
	if event is InputEventJoypadMotion:
		var way := int(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_REST:
			_axes[event.axis] = 0
		if _rest or absf(event.axis_value) < DialUI.STICK_PUSH or _axes.get(event.axis) == way:
			accept_event()
			return
		_axes[event.axis] = way
	if _rest and (event.is_action(&"ui_accept") or event.is_action(&"interact")):
		accept_event()
	elif _turns and _turns.visible:
		var step := int(event.is_action_pressed(&"ui_right", true)) - int(event.is_action_pressed(&"ui_left", true))
		if step:
			accept_event()
			if not _rest:
				(_turns.get_child(int(step > 0)) as Button).grab_focus()
				_turn(step)

func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not PlaytestNotes.is_typing() and event.is_action(&"ui_accept"):
		accept_event()

func _draw_track() -> void:
	if _call.is_empty() or _portrait.visible:
		return
	var fit := minf(_track.size.x, _track.size.y) / 200
	_track.draw_set_transform(_track.size * 0.5, 0, Vector2.ONE * fit)
	var ink := ScopeTheme.CARD_INK
	var light := ScopeTheme.ENAMEL_TOP
	_track.draw_circle(Vector2.ZERO, 98, ScopeTheme.ENAMEL_LIP, true, -1, true)
	_track.draw_circle(Vector2.ZERO, 93, ink, true, -1, true)
	for i: int in _call.steps:
		var d := Vector2.UP.rotated(TAU * i / _call.steps)
		var gap := absi(RadioTuning.gap(i, _dial + _gap(), _call.steps))
		if _mode == Mode.RELAXED and gap == 0:
			_track.draw_circle(d * 81, 12, ScopeTheme.TEAL, true, -1, true)
		_track.draw_line(d * 74, d * 88, light, 4, true)
	_track.draw_circle(Vector2.ZERO, 66, ScopeTheme.TERRA_DARK, true, -1, true)
	_track.draw_circle(Vector2.UP * 4, 62, ScopeTheme.TERRA, true, -1, true)
	var pointer := Vector2.UP.rotated(TAU * _dial / _call.steps)
	_track.draw_line(pointer * 38, pointer * 70, light, 10, true)
	_track.draw_circle(Vector2.ZERO, 34, ink, true, -1, true)
	for i: int in 5:
		var h := 9 + 5 * i
		var lit := i < maxi(1, 6 - absi(_gap()))
		_track.draw_rect(Rect2(-21 + 9 * i, 14 - h, 6, h), ScopeTheme.TEAL if lit else ScopeTheme.INK_DIM)
