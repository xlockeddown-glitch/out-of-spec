extends CanvasLayer

const C := preload("res://scripts/world/play_it_back.gd")

# The hub keeps the finished phrase even if a talk or a menu takes the screen.
class Concert extends RefCounted:
	signal changed
	var day := GameClock.get_day_index()
	var mask := 0
	var count := 0
	var draft := ""
	var slot := 0
	var receipt := ""
	var result := ""
	var expired := false
	var waiting := false
	var unsure := false

	func send(hub: HullabalooHub) -> void:
		if waiting or draft.is_empty() or not hub.by_chimes() or day != GameClock.get_day_index():
			return
		waiting = true
		changed.emit()
		var answer: Dictionary = await FarmCommands.request(&"play_it_back", [day, slot, draft])
		waiting = false
		if not is_instance_valid(hub) or hub.concert == null:
			return
		var reason: String = answer.get("reason", "")
		var saved := bool(answer.ok) or (unsure and reason == C.SAVED)
		var lost := reason in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]
		if day != GameClock.get_day_index():
			expired = true
			hub._toast("Saved for yesterday." if saved else "No answer for yesterday's tune." if lost or unsure else "Yesterday's tune was not saved.")
			return
		if saved:
			mask |= 1 << slot
			count += 1
			receipt = "%d Relationships XP. Buttons in the hat!" % answer.xp if answer.ok else "Saved the first time!"
			unsure = false
			draft = ""
		elif lost or reason == FarmCommands.WAITING_TEXT:
			unsure = unsure or lost
			receipt = "No answer yet." if lost else "Another request is still being sent."
		else:
			draft = ""
			unsure = false
			receipt = ""
			result = "Not saved. " + reason
			hub._toast(result)
		changed.emit()

var trip_end: float
var hub: HullabalooHub
var concert: Concert
var host := Control.new()
var panel: FieldPanel
var status := ScopeTheme.label("", ScopeTheme.INK, 23)
var message := ScopeTheme.label("", ScopeTheme.TEAL, 22)
var keys: Array[Button] = []
var again: Button
var slower: Button
var retry: Button
var close: Button
var played := ""
var tune := ""
var slow := false
var cursor := -1
var delay := 0.0
var lit := -1
var flash := 0.0
var pushed: Dictionary[Vector2i, int] = {}
var held: Dictionary[int, bool] = {}
var voices: Array[AudioStreamPlayer] = []
var next := 0
const HZ := [262, 294, 330, 392, 440]
static var tones: Array[AudioStreamWAV] = []

func _ready() -> void:
	name = "ChimePanel"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	hub = get_parent() as HullabalooHub
	trip_end = GameState.shuttle_trips[GameState.local_player_id].ends_at
	concert = hub.concert
	concert.result = ""
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	host.add_to_group(QuestsUI.MODAL_GROUP)
	panel = FieldPanel.build(host, C.VERB, 860, true)
	panel.title.add_theme_font_size_override(&"font_size", 34)
	panel.body.add_child(status)
	var row := FieldPanel.side_by_side(panel.body)
	for i: int in 5:
		var key := Button.new()
		key.flat = true
		key.custom_minimum_size.y = 222
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.draw.connect(_draw_bar.bind(key, i))
		key.pressed.connect(tap.bind(i))
		row.add_child(key)
		keys.append(key)
	panel.body.add_child(message)
	again = panel.key("Hear it again", replay)
	slower = panel.key("Slow off", _slow)
	retry = panel.key("Send again", _retry)
	close = panel.close_key("Close", queue_free)
	CoopSession.lost.connect(queue_free)
	GameState.farm_loaded.connect(queue_free)
	concert.changed.connect(_start)
	for pad: int in Pads.connected():
		for axis: int in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var lean := Pads.axis_value(pad, axis)
			if absf(lean) >= DialUI.STICK_REST:
				pushed[Vector2i(pad, axis)] = int(signf(lean))
	for code: int in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_ENTER, KEY_SPACE, KEY_E, KEY_TAB, KEY_ESCAPE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]:
		if Pads.is_key_down(code):
			held[code] = true
	if tones.is_empty():
		for hz: float in HZ:
			tones.append(_wood(hz))
		tones.append(_wood(0))
		tones.append(_wood(262, true))
	for i: int in 4:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	_start()

func _start() -> void:
	if concert.result != "":
		queue_free()
		return
	message.text = concert.receipt
	var pending := not concert.draft.is_empty()
	retry.visible = pending and not concert.waiting
	keys[0].grab_focus()
	if pending:
		status.text = "Clap clap! Saving..." if concert.waiting else "All right. Send it again."
		again.hide()
		slower.hide()
		if retry.visible:
			retry.grab_focus()
		return
	var row: Dictionary = GameState.chimes.get("players", {}).get(GameState.local_player_id, {})
	concert.mask |= C.mask(row, concert.day)
	concert.count = maxi(concert.count, row.get("count", 0))
	tune = ""
	played = ""
	for i: int in 3:
		if not concert.mask & (1 << i):
			concert.slot = i
			tune = C.tune(GameState.world_seed, concert.day, i)
			break
	again.visible = tune != ""
	slower.visible = again.visible
	panel.title.text = C.title(GameState.world_seed, concert.count) if again.visible else "Free play"
	if again.visible:
		panel.note.text = "Tune %d of 3" % (concert.slot + 1)
		replay()
		delay = 0.6 if message.text else 0.25
	else:
		panel.note.text = ""
		status.text = "Play anything you like. There are no more buttons to earn today."

func _slow() -> void:
	if PlaytestNotes.is_typing():
		return
	slow = not slow
	slower.text = "Slow on" if slow else "Slow off"
	replay()

func replay() -> void:
	if PlaytestNotes.is_typing() or tune == "":
		return
	cursor = 0
	delay = 0
	status.text = "A listener hums..."

func _retry() -> void:
	if not PlaytestNotes.is_typing():
		concert.send(hub)

func _marks() -> String:
	return played + "_".repeat(tune.length() - played.length())

func tap(i: int) -> void:
	if cursor >= 0 or concert.draft != "" or is_queued_for_deletion() or not hub.by_chimes() or PlaytestNotes.is_typing() or concert.day != GameClock.get_day_index():
		return
	var digit := str(i + 1)
	var wrong := tune != "" and tune[played.length()] != digit
	_sound(i, wrong)
	if tune == "":
		return
	if wrong:
		status.text = "Bonk! Keep going.   " + _marks()
		return
	played += digit
	status.text = "Play it back   " + _marks()
	if played == tune:
		_sound(5)
		concert.draft = played
		_retry()

func _process(delta: float) -> void:
	if lit >= 0:
		flash = maxf(0, flash - delta)
		keys[lit].queue_redraw()
		if flash <= 0:
			lit = -1
	if concert.day != GameClock.get_day_index():
		if not concert.expired:
			hub._toast("New day. Still waiting for yesterday's answer." if concert.waiting else "New day. No answer for yesterday's tune." if concert.unsure else C.NEW_DAY)
		queue_free()
	elif not hub.by_chimes() or GameState.shuttle_trips[GameState.local_player_id].ends_at != trip_end \
			or get_tree().paused or QuestsUI.other_panel_open(get_tree(), host):
		queue_free()
	elif cursor >= 0:
		delay -= delta
		if delay <= 0:
			if cursor == tune.length():
				cursor = -1
				status.text = "Play it back   " + _marks()
			else:
				_sound(int(tune[cursor]) - 1)
				cursor += 1
				delay = 0.92 if slow else 0.54
				status.text = "A listener hums   %d of %d     %s" % [cursor, tune.length(), _marks()]

# A quick wooden attack and a quieter, longer ring. Zero makes a little crowd of claps.
static func _wood(hz: float, hum: bool = false) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.mix_rate = 22050
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(22050)
	var noise := RandomNumberGenerator.new()
	noise.seed = 753
	for i: int in 11025:
		var t := float(i) / wave.mix_rate
		var a := TAU * hz * t
		var sample := sin(a) * exp(-9 * t) + 0.42 * sin(3.98 * a) * exp(-38 * t)
		if hum:
			a += 0.2 * sin(TAU * 5 * t)
			sample = (sin(a) + 0.22 * sin(2 * a)) * sin(TAU * t) * 0.65
		elif hz == 0:
			sample = noise.randf_range(-1, 1) * exp(-55 * fmod(t, 0.115)) * (1 - t)
		data.encode_s16(i * 2, roundi(18500 * sample * smoothstep(0, 0.003, t) * smoothstep(0, 0.04, 0.5 - t)))
	wave.data = data
	return wave

# These four one-shots belong only to the panel. Town voices stay where they are.
func _sound(i: int, bonk: bool = false) -> void:
	if i < 5:
		if lit >= 0:
			keys[lit].queue_redraw()
		lit = i
		flash = 0.38
		keys[i].queue_redraw()
	var voice := voices[next]
	next = (next + 1) % 4
	var hum := cursor >= 0 and i < 5
	voice.stream = tones[6 if hum else 0 if bonk else i]
	voice.pitch_scale = HZ[i] / 262.0 if hum else 0.49 if bonk else 1.0
	voice.volume_db = -19 if bonk or i == 5 else -13
	voice.play()

func _exit_tree() -> void:
	for voice: AudioStreamPlayer in voices:
		voice.stop()

func _draw_bar(key: Button, i: int) -> void:
	var active := lit == i
	var hop := 14 * sin(PI * flash / 0.38) if active and not GameSettings.reduced_effects() else 0.0
	var p := Vector2(key.size.x / 2, 56 - hop)
	var end := p + Vector2.DOWN * (125 - i * 15)
	var ink := HullabalooTown.INK
	var paint: Color = Color.WHITE if active else HullabalooTown.ENAMEL[i]
	for r: int in [37, 32]:
		var color := ink if r == 37 else paint
		key.draw_line(p, end, color, r * 2)
		key.draw_circle(p, r, color)
		key.draw_circle(end, r, color)
	key.draw_string(key.get_theme_default_font(), end + Vector2(-30, 10), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 60, 31, ink)
	# Sun, crescent, flower, star and a surprised face.
	if i == 3:
		var star := PackedVector2Array()
		for j: int in 10:
			star.append(p + Vector2.UP.rotated(j * PI / 5) * (9 if j % 2 else 22))
		key.draw_colored_polygon(star, ink)
	elif i == 2 or i == 0:
		for j: int in 8:
			key.draw_circle(p + Vector2.UP.rotated(j * PI / 4) * 16, 6 if i else 3, ink)
		key.draw_circle(p, 7 if i else 10, ink)
	else:
		key.draw_circle(p, 17, ink)
		if i == 1:
			key.draw_circle(p + Vector2(8, -6), 14, paint)
		else:
			for x: int in [-6, 6]:
				key.draw_circle(p + Vector2(x, -5), 3, paint)
			key.draw_circle(p + Vector2(0, 7), 5, paint)
	if key.has_focus():
		key.draw_rect(Rect2(Vector2.ZERO, key.size).grow(-2), ScopeTheme.AMBER, false, 3)

func _input(event: InputEvent) -> void:
	if is_queued_for_deletion() or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree(), host) or event is InputEventMouse:
		return
	var code: int = 0
	if event is InputEventKey:
		code = event.keycode if event.keycode else event.physical_keycode
		if code == KEY_F11 or event.physical_keycode == KEY_F11:
			return
		if not event.pressed:
			held.erase(code)
			return
	if event is InputEventJoypadMotion:
		if event.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
			return
		get_viewport().set_input_as_handled()
		var axis := Vector2i(event.device, event.axis)
		if absf(event.axis_value) < DialUI.STICK_REST:
			pushed.erase(axis)
		if absf(event.axis_value) < DialUI.STICK_PUSH or pushed.get(axis, 0) == signf(event.axis_value):
			return
		pushed[axis] = int(signf(event.axis_value))
	elif not event.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if event.is_echo() or held.has(code):
		return
	var focus := get_viewport().gui_get_focus_owner() as Button
	var stops: Array[Button] = keys.duplicate()
	for b: Button in [again, slower, retry, close]:
		if b.visible:
			stops.append(b)
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"open_pause"):
		queue_free()
	elif code >= KEY_1 and code <= KEY_5:
		keys[code - KEY_1].grab_focus()
		tap(code - KEY_1)
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact"):
		if focus in stops:
			focus.pressed.emit()
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down"):
		stops[5 if focus in keys else 0].grab_focus()
	else:
		var step := int(event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next", false, true)) - int(event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev", false, true))
		if step:
			stops[posmod(stops.find(focus) + step, stops.size())].grab_focus()
