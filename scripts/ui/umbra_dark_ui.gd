extends Control
## Two small panels leave the sky, the benches and the way back to the rope open.

const CHOICE_WAIT_S := 0.6
## Walking this far from where a choice was picked drops the pick. The picking tap itself walks up to about a metre.
const PICK_KEPT_M := 1.5
## On a small window the words are at least this many pixels of the screen.
const SMALL_WORDS := 12.0

var ledge: UmbraLedge
var story: VBoxContainer
var meter: VBoxContainer
var speaker: Label
var speech: Label
var readings: Label
var hint: Label
var dial: HBoxContainer
var keys: Dictionary[String, Button] = {}
var _at := -1
var _step := -1
var _left := 0.0
var _busy := false
var _asked := false
var _asked_s := 0.0
var _picked := false
var _picked_from := Vector2.ZERO
var _pixels := 0.0
var _last: Array = []
var _lines: Array = DataManager.get_value(UmbraCase.TABLE, "dark/lines", [])


func open(place: UmbraLedge, watch: Callable) -> void:
	ledge = place
	theme = ScopeTheme.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	story = _panel(false)
	meter = _panel(true)
	speaker = _label(story, ScopeTheme.AMBER)
	speech = _label(story)
	_key(story, "watch", UmbraDark.line("watch"), watch)
	_key(story, "next", UmbraDark.line("next"), _advance)
	_key(story, "take", UmbraDark.line("take"), _choose.bind(1.0))
	_key(story, "keep", UmbraDark.line("keep"), _choose.bind(2.0))
	readings = _label(meter)
	_key(meter, "on", UmbraMeters.line("cap_on"), _send.bind(UmbraDark.CAP_ON, 0.0))
	_key(meter, "off", UmbraMeters.line("cap_off"), _send.bind(UmbraDark.CAP_OFF, 0.0))
	dial = HBoxContainer.new()
	meter.add_child(dial)
	_key(dial, "whole", "0", _turn.bind("whole"))
	var point := _label(dial)
	point.autowrap_mode = TextServer.AUTOWRAP_OFF
	point.text = "."
	_key(dial, "tenths", "0", _turn.bind("tenths"))
	_key(meter, "tell", UmbraQuests.words("report"), _tell)
	hint = _label(meter, ScopeTheme.AMBER)
	place.scene._hint.offset_top = -36
	place.scene._hint.add_theme_font_size_override(&"font_size", 16)
	resized.connect(_fit)
	_fit()


func _panel(right: bool) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.mouse_force_pass_scroll_events = false
	add_child(frame)
	frame.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.GLASS_LINE, 2, 10, 10))
	frame.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT if right else PRESET_TOP_LEFT)
	frame.grow_horizontal = GROW_DIRECTION_BEGIN if right else GROW_DIRECTION_END
	frame.offset_top = 8
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	frame.add_child(column)
	# A label that was hidden first measures itself with no width. Take that height back.
	column.minimum_size_changed.connect(_shrink.bind(frame), CONNECT_DEFERRED)
	return column


func _shrink(frame: Control) -> void:
	frame.size.y = 0


func _fit() -> void:
	_pixels = PhoneZoom.pixels()
	var small := PhoneZoom.is_small()
	var width := minf(size.x * 0.34, 430.0)
	# A small window needs larger words, so wider panels. The sky between them stays open.
	var wide := minf(size.x * 0.38, 760.0) if small else width
	story.get_parent().offset_left = 8
	story.get_parent().offset_right = wide
	meter.get_parent().offset_right = -8
	meter.get_parent().offset_left = -(minf(size.x * 0.3, 560.0) if small else minf(width, 260.0))
	var words := ceili(SMALL_WORDS / _pixels) if small else 0
	for label: Label in [speaker, speech, readings, hint]:
		label.add_theme_font_size_override(&"font_size", words if small else 18 if size.y < 480 else 23)
	# The keys' pixel font only grows in whole steps, so take the next step up.
	var step := ScopeTheme.display_pixel_size
	var key_words := ceili(float(words) / step) * step if step > 0 else words
	for button: Button in keys.values():
		button.add_theme_font_size_override(&"font_size", key_words if small else 16 if size.y < 480 else 20)
		button.custom_minimum_size.y = maxf(40, PhoneZoom.key_height())
	for column: VBoxContainer in [story, meter]:
		column.get_parent().size.y = 0


# On a small window the line saying who is in is large, so the panels start under it.
func _make_room() -> void:
	var top := 8.0
	if PhoneZoom.is_small() and ledge.coop.strip_bottom() > 0.0:
		top = ledge.coop.strip_bottom() + 8.0
	for column: VBoxContainer in [story, meter]:
		var frame: Control = column.get_parent()
		if not is_equal_approx(frame.offset_top, top):
			frame.offset_top = top
			frame.size.y = 0


func _label(parent: Control, color: Color = ScopeTheme.INK) -> Label:
	var label := ScopeTheme.label("", color)
	parent.add_child(label)
	return label


func _key(parent: Control, id: String, text: String, act: Callable) -> void:
	var button := ScopeTheme.button(text)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_stylebox_override(&"focus", ScopeTheme.box(Color.TRANSPARENT, ScopeTheme.TEAL, 3, 8, 0))
	if id == "keep":
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(act)
	parent.add_child(button)
	keys[id] = button


func _turn(id: String) -> void:
	keys[id].text = str((int(keys[id].text) + 1) % 10)


func _tell() -> void:
	_send(UmbraDark.LUX, float(keys.whole.text) + float(keys.tenths.text) / 10.0)


# A tap meant for the line before must not answer for the whole farm.
func _choose(choice: float) -> void:
	if _asked_s >= CHOICE_WAIT_S:
		_send(UmbraDark.OFFER, choice)


func _advance() -> void:
	_send(_at, 0.0)


func _send(at: int, value: float) -> void:
	if _busy or ledge.scene._leaving:
		return
	_busy = true
	if at >= 0:
		_left = 1.0
	var answer: Dictionary = await FarmCommands.request(&"umbra_dark", [at, value])
	if not is_inside_tree():
		return
	_busy = false
	var said: String = UmbraGlobeUI.InstrumentSky.reply(answer).line
	if at == UmbraDark.LUX:
		hint.text = said
		hint.visible = said != ""
		meter.get_parent().size.y = 0
	elif said != "":
		ledge.scene._toast(said)


func tick(delta: float, at: int, watching: bool) -> void:
	if PhoneZoom.pixels() != _pixels:
		_fit()
	_make_room()
	# The arrows walk too, so a pick made on the way past must not answer later.
	if _picked and _spot().distance_to(_picked_from) > PICK_KEPT_M:
		_picked = false
		var held := get_viewport().gui_get_focus_owner()
		if held in [keys.take, keys.keep]:
			held.release_focus()
	var light := ledge.ring.light
	var live := UmbraDark.ready(at, light) and watching
	var lamp: int = GameState.umbra_state.lamp
	var step: int = GameState.umbra_state.lux_step
	var state := [at, watching, live, lamp, step, light.dark, light.phase >= 1.0]
	if state != _last:
		if at != _at or _last.is_empty() or live != _last[2]:
			_left = 5.0
		_last = state
		_at = at
		_step = step
		_refresh(live, watching, lamp)
	var room := ledge.scene
	room._readout.visible = not (watching and at < UmbraDark.END) and not keys.watch.visible
	ledge.ring.counter.visible = light.active and room._readout.visible
	if not room._readout.visible or meter.get_parent().visible:
		if room._toast_left <= 0 and not _at_rope():
			room._hint.text = ""
	if _asked:
		_asked_s += delta
	if not live or keys.take.visible or _busy or RoverController.input_blocked or QuestsUI.other_panel_open(get_tree()):
		return
	_left -= delta
	if _left <= 0.0:
		_advance()


func _refresh(live: bool, watching: bool, lamp: int) -> void:
	var light := ledge.ring.light
	var ask := live and _at == UmbraDark.OFFER and lamp == 0
	var words := live and _at != UmbraDark.QUIET
	# A new offer starts with nothing in focus, so mashing through the lines can't answer it.
	if ask and not _asked:
		_asked_s = 0.0
		_picked = false
		var held := get_viewport().gui_get_focus_owner()
		if held != null and is_ancestor_of(held):
			held.release_focus()
	_asked = ask
	keys.watch.visible = not watching and _at < UmbraDark.END
	keys.next.visible = live and not ask
	keys.take.visible = ask
	keys.keep.visible = ask
	speaker.visible = words
	speech.visible = words
	if words:
		var row: Dictionary = _lines[_at]
		speaker.text = row.keys()[0]
		speech.text = row[speaker.text][lamp - 1] if _at == UmbraDark.REPLY else UmbraTalk.dark_line(GameState, GameState.local_player_id, _at, row[speaker.text])
	story.get_parent().visible = live or keys.watch.visible
	var missed: bool = light.phase >= 1.0 and (_step != UmbraDark.READ or (watching and _at < UmbraDark.REPLY))
	meter.get_parent().visible = missed or (light.dark and _step != UmbraDark.READ)
	keys.on.visible = _step == UmbraDark.UNREAD and light.dark
	keys.off.visible = _step == UmbraDark.CAPPED and light.dark
	dial.visible = _step == UmbraDark.OPEN and light.dark
	keys.tell.visible = dial.visible
	if not dial.visible:
		hint.hide()
	var cap := UmbraCase.num("viewers/cap_lux")
	var shown := UmbraMeters.line("reading")
	readings.text = UmbraMeters.line("strips_title")
	if missed:
		readings.text = UmbraDark.line("light")
	elif _step >= UmbraDark.CAPPED:
		readings.text = UmbraMeters.line("cap_on") + "   " + shown.format({"value": SP811.number(cap, 1)})
		if _step == UmbraDark.OPEN:
			readings.text += "\n" + UmbraMeters.line("cap_off") + "   " + shown.format({"value": SP811.number(cap + light.lux, 1)})
			readings.text += "\n" + UmbraDark.line("difference")
	for column: VBoxContainer in [story, meter]:
		column.get_parent().size.y = 0
	if not QuestsUI.other_panel_open(get_tree()):
		var focus := get_viewport().gui_get_focus_owner()
		if focus == null and not ask:
			for key: Button in keys.values():
				if key.is_visible_in_tree():
					key.grab_focus()
					break


func _spot() -> Vector2:
	return Vector2(ledge.scene.walker.position.x, ledge.scene.walker.position.z)


func _pick(button: Button) -> void:
	button.grab_focus()
	_picked = true
	_picked_from = _spot()


func _at_rope() -> bool:
	return ledge.scene._dist(ledge.scene._side_door_clicks[UmbraLedge.DOOR].position) <= WalkArea.REACH_M


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event) or RoverController.input_blocked or QuestsUI.other_panel_open(get_tree()):
		return
	var stops: Array[Button] = []
	for button: Button in keys.values():
		if button.is_visible_in_tree():
			stops.append(button)
	if stops.is_empty():
		return
	var index := PadPlace.button_index(stops, get_viewport().gui_get_focus_owner())
	if event is InputEventJoypadMotion:
		return
	# The tether keeps its button while this is open. Left to pass, it could also be one of the GUI's.
	if event is InputEventJoypadButton and event.is_action(&"moon_tether"):
		if event.is_action_pressed(&"moon_tether"):
			ledge.scene.walker.set_tether(not PhobosWalker.tethered)
			get_viewport().set_input_as_handled()
		return
	var press := event.is_action(&"ui_accept") or event.is_action(&"interact")
	# Space is also the moon hop. The walker polls Input, so taking the event here keeps the hop.
	# A pad button shared with E still presses, or pad players couldn't.
	if event.is_action(&"rover_till") and not (event is InputEventJoypadButton and event.is_action(&"interact")):
		if press:
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_prev"):
		_pick(stops[posmod(maxi(index, 0) - 1, stops.size())])
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next"):
		_pick(stops[posmod(index + 1, stops.size())])
	elif press:
		# Releases and repeats are taken too, so a focused button never presses itself.
		get_viewport().set_input_as_handled()
		if not event.is_pressed() or event.is_echo():
			return
		if event.is_action(&"interact") and _at_rope():
			ledge.back()
			return
		var button: Button = null
		if index >= 0:
			button = stops[index]
		elif not keys.take.is_visible_in_tree():
			button = stops[0]
		if button != null and (_picked or button not in [keys.take, keys.keep]):
			button.pressed.emit()
		return
	else:
		return
	get_viewport().set_input_as_handled()
