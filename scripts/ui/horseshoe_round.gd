extends Control
## Hold the walk stick only during the swing. Interact stays free at the line.
const View := preload("res://scripts/world/horseshoe_view.gd")
const Rules := View.Rules
const ACTION := &"rover_till"
const CALLS := ["Call it", "Ringer", "Leaner"]
const BACK := "The shoe is back on the rack."
const TRIES := 3
const WORDS := 16
const TRY_FOR := 25.0
var pit := View.new()
var world: PhoneWorldView
var busy: Callable
var floor_at: Callable
var held: InputEvent
var waiting := false
var throwing := false
var holding := 0.0
var stray := 0.0
var released := false
var number := 0
var day := 0
var mode := 0
var line := 0
var level := 0
var called := 0
var guess := 0
var age := 0.0
var aim := 0.0
var nudge := 0.0
var power := 0.0
var centered := false
var generation := 0
var words := Label.new()
var note := ""
var last := ""
var dismissed := false


func _ready() -> void:
	hide()
	theme = ScopeTheme.theme()
	mouse_force_pass_scroll_events = false
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_color_override(&"font_color", ScopeTheme.CARD_INK)
	words.add_theme_font_size_override(&"font_size", 17)
	add_child(words)
	for changed: Signal in [GameState.farm_loaded, CoopSession.lost, CoopSession.session_closed, CoopWalkers.forgotten]:
		changed.connect(reset)
	GameClock.day_started.connect(reset.unbind(1))


func reset() -> void:
	generation += 1
	dismissed = false
	if waiting:
		FarmCommands.cancel_wait()
	held = null
	waiting = false
	throwing = false
	released = false
	called = 0
	number = 0
	last = ""
	note = ""
	remove_from_group(QuestsUI.MODAL_GROUP)
	remove_from_group(FarmToolbar.BUSY_GROUP)
	hide()


func close() -> void:
	var n := number
	reset()
	if n > 0:
		FarmCommands.request(&"stop_pitch", [n, day])


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and visible:
		close()


func available() -> bool:
	var me := GameState.local_player_id
	var foot := ClaimCase.foot_of(GameState, me)
	if not pit.center.is_finite() or foot.distance_to(pit.center + Rules.LINE) > 2 or not PetFetch.on_foot(GameState, me):
		return false
	if RoverController.input_blocked or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree(), self):
		return false
	level = GameState.skill_level("stamina", me)
	if not held and not waiting:
		line = int(level >= Rules.TWISTS[1] and foot.y > pit.center.y + Rules.LINE.y + 0.5)
		mode = MinigameSettings.mode()
	var gap := foot.distance_to(pit.center + Rules.LINE + Vector2.DOWN * line)
	return gap <= 0.85 and (held != null or waiting or not busy.call(gap))


# Every farm update is an answer too. When the reply itself is late or lost, go by the
# numbered throw the host already shows.
func _reconcile(r: Dictionary) -> void:
	if waiting and throwing and not Rules.landed(r, number).is_empty():
		_answered()
		note = ""
	elif waiting and not throwing and r.get("number") == number and r.get("held", false):
		_answered()
		if released or mode == MinigameSettings.Mode.OFF:
			_release()


func _answered() -> void:
	generation += 1
	FarmCommands.cancel_wait()
	waiting = false
	throwing = false


# A shoe the host still shows in our hand after we let go of it goes back on the rack.
func _put_back(delta: float, r: Dictionary) -> void:
	stray = stray + delta if r.get("held", false) and not held and not waiting else 0.0
	if stray > 2:
		stray = 0
		FarmCommands.request(&"stop_pitch", [r.number, r.day])


func _process(delta: float) -> void:
	var r: Dictionary = GameState.pitch_runs.get(GameState.local_player_id, {})
	_reconcile(r)
	_put_back(delta, r)
	if held:
		holding += delta
		if holding >= Rules.HOLD or not waiting and not (r.get("number") == number and r.get("held", false)):
			close()
			note = BACK
	if not available():
		dismissed = false
		if visible:
			close()
		return
	if dismissed:
		return
	r = GameState.pitch_runs.get(GameState.local_player_id, {})
	var row := ""
	if held:
		age += delta * MinigameSettings.speed_factor(mode)
		power = pingpong(age / 2.4, 1)
		var stick := Pads.walk_axes().x
		if absf(stick) < 0.15:
			centered = true
		if centered:
			nudge = clampf(nudge + stick * delta, -0.7, 0.7)
		aim = clampf(nudge + 0.32 * sin(age * 2.15), -1, 1)
		row = "Left or right to aim. Let go in the band."
	elif waiting:
		row = FarmCommands.WAITING_TEXT
	elif note != "":
		row = note
	else:
		row = ("Hold " if mode != MinigameSettings.Mode.OFF else "") + VerbPrompt.text_for("Pitch a horseshoe", ACTION)
		if line:
			row += "   Far line"
	var done := Rules.landed(r, number)
	if r.get("number") == number and r.get("news", -1) >= 0 and (r.held or r.age < Rules.FLIGHT):
		row = Rules.NEWS[r.news]
	elif not done.is_empty():
		if done.age >= Rules.FLIGHT:
			var result := int(done.shots[-1].z)
			last = Rules.RESULTS[result]
			if guess != 0 and (guess == 1 and result >= 3 or guess == 2 and result == 2):
				last += " You called it!"
			if done.age < 3.8 and not held and not waiting and note == "":
				row = pit.comment(result, number)
				if done.shots.size() == 4 and GameState.pitch_book[GameState.local_player_id][1] == Rules.DAILY:
					row = Kites.FUN
	words.text = row
	var room := world.clear_rect().size
	scale = Vector2.ONE * PhoneZoom.words_scale(WORDS)
	size = Vector2(minf(500, (room.x - 12) / scale.x), 132 if held else 86)
	position = Vector2((room.x - size.x * scale.x) * 0.5, room.y - floor_at.call() - size.y * scale.y - 6)
	words.position = Vector2(8, 32)
	words.size = Vector2(size.x - 16, 50)
	show()
	queue_redraw()


## The corner with the X, and how low a tap at the top still counts: wide enough for a finger on a phone.
func _corner() -> float:
	return maxf(35, PhoneZoom.key_height() / scale.x)


func _draw() -> void:
	draw_style_box(ScopeTheme.box(ScopeTheme.ENAMEL_TOP, ScopeTheme.TERRA_DARK, 3, 16, 0), Rect2(Vector2.ZERO, size))
	draw_style_box(ScopeTheme.box(ScopeTheme.TERRA_DARK, ScopeTheme.TERRA_DARK, 0, 12, 0), Rect2(3, 3, size.x - 6, 32))
	var r: Dictionary = GameState.pitch_runs.get(GameState.local_player_id, {})
	var count: int = r.get("shots", []).size()
	for i: int in 4:
		var p := Vector2(20 + i * 23, 18)
		draw_arc(p, 7, -0.7, PI + 0.7, 14, ScopeTheme.SHADOW, 7, true)
		if i >= count:
			draw_arc(p, 7, -0.7, PI + 0.7, 14, View.TINT[i], 4, true)
	var font := get_theme_default_font()
	var can_call: bool = level >= Rules.TWISTS[2]
	var corner := _corner()
	draw_string(font, Vector2(100, 25), last if last != "" else ("Far line" if line else "Horseshoes"), HORIZONTAL_ALIGNMENT_CENTER, size.x - corner - (175 if can_call else 108), WORDS, ScopeTheme.INK)
	if can_call:
		draw_string(font, Vector2(size.x - corner - 72, 25), CALLS[called], HORIZONTAL_ALIGNMENT_CENTER, 71, WORDS, ScopeTheme.INK)
	draw_string(font, Vector2(size.x - corner * 0.5 - 11.5, 25), "X", HORIZONTAL_ALIGNMENT_CENTER, 20, WORDS, ScopeTheme.INK)
	if not held:
		return
	var span := size.x - 40
	var half := Rules.band(mode) * span
	draw_line(Vector2(20, 113), Vector2(20 + span, 113), ScopeTheme.ENAMEL_LIP, 12)
	draw_line(Vector2(20, 113), Vector2(20 + span * power, 113), ScopeTheme.TERRA, 12)
	draw_rect(Rect2(20 + span * 0.6 - half, 105, half * 2, 16), ScopeTheme.CARD_OK)
	draw_circle(Vector2(20 + span * power, 113), 8, ScopeTheme.SHADOW)
	draw_line(Vector2(20, 90), Vector2(size.x - 20, 90), ScopeTheme.ENAMEL_LIP, 3)
	var target := size.x * 0.5 - Rules.wind(GameState.world_seed, day, level, mode) * span * 0.5
	for x: float in [target - half, target + half]:
		draw_line(Vector2(x, 82), Vector2(x, 98), ScopeTheme.CARD_OK, 4)
	draw_circle(Vector2(size.x * 0.5 + aim * span * 0.5, 90), 7, ScopeTheme.TERRA_DARK)


func _input(event: InputEvent) -> void:
	if not visible or PlaytestNotes.is_typing():
		return
	var click: bool = event is InputEventMouseButton and event.pressed and get_global_rect().has_point(event.position)
	var p: Vector2 = (event.position - global_position) / scale if click else Vector2.ZERO
	var corner := _corner()
	if event.is_action_pressed(&"ui_cancel") or click and (event.button_index == MOUSE_BUTTON_RIGHT or p.y < corner and p.x > size.x - corner):
		accept_event()
		close()
		dismissed = true
	elif not available():
		return
	elif level >= Rules.TWISTS[2] and not released and (click and p.y < corner and p.x >= size.x - corner - 73 or event.is_action_pressed(&"ui_up") and (held != null or event is InputEventJoypadButton) and not event is InputEventJoypadMotion):
		accept_event()
		called = (called + 1) % 3
	elif held:
		if event is InputEventMouseMotion and held is InputEventMouseButton:
			nudge = clampf(nudge + event.relative.x / 160.0, -0.7, 0.7)
		if not event.is_pressed() and event.device == held.device and held.is_match(event, false):
			accept_event()
			_release()
	elif not waiting and (event.is_action_pressed(ACTION) or click and event.button_index == MOUSE_BUTTON_LEFT):
		accept_event()
		var r: Dictionary = GameState.pitch_runs.get(GameState.local_player_id, {})
		if Rules.busy(r):
			return
		day = GameClock.get_day_index()
		number = r.get("number", 0) + 1
		note = ""
		held = event
		age = 0
		holding = 0
		nudge = 0
		power = 0
		aim = 0
		centered = absf(Pads.walk_axes().x) < 0.15
		add_to_group(QuestsUI.MODAL_GROUP)
		add_to_group(FarmToolbar.BUSY_GROUP)
		waiting = true
		var token := generation
		var reply: String = await FarmCommands.request(&"swing_shoe", [number, day, line, mode])
		if generation != token or not is_inside_tree():
			return
		waiting = false
		if reply != "":
			_give_up(reply)
		elif released or mode == MinigameSettings.Mode.OFF:
			_release()


func _release() -> void:
	held = null
	remove_from_group(QuestsUI.MODAL_GROUP)
	remove_from_group(FarmToolbar.BUSY_GROUP)
	released = waiting
	if waiting:
		return
	guess = called
	waiting = true
	throwing = true
	var token := generation
	var throw := [number, day, aim, power, line, mode]
	var until := Time.get_ticks_msec() + int(TRY_FOR * 1000)
	var tries := 0
	var reply := ""
	# The host takes each number once, so the same throw can be sent again safely.
	while tries < TRIES and Time.get_ticks_msec() < until:
		reply = await FarmCommands.request(&"pitch_shoe", throw)
		if token != generation or not is_inside_tree():
			return
		if reply in ["", Rules.COUNTED] or not Rules.landed(GameState.pitch_runs.get(GameState.local_player_id, {}), number).is_empty():
			waiting = false
			throwing = false
			note = ""
			return
		if reply == FarmCommands.WAITING_TEXT:
			await get_tree().create_timer(0.25).timeout
			if token != generation or not is_inside_tree():
				return
		elif reply == FarmCommands.MAYBE_DONE_TEXT or reply == ZonePresence.NO_ANSWER:
			tries += 1
		else:
			break
	_give_up(reply)


func _give_up(reply: String) -> void:
	var n := number
	waiting = false
	reset()
	note = reply
	FarmCommands.request(&"stop_pitch", [n, day])
