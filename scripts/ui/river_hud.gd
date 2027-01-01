class_name RiverHud
extends Control
## The keys and the track while a player is in Rick's rowboat, or stands on the bank with the stopwatch
## (slice 1212). There are four jobs: a run with one pull on every beat, the stopwatch for somebody else's
## run, holding the boat in one place, and rowing for fun. RiverBoat opens this and shows what it says.
## With the mini-games switched off the boat rows itself and the watch stops itself.

const READ_S: float = 3.4
const PULL_S: float = 0.3  # how long one short pull moves the boat
const TRACK := Vector2(620, 62)
const BEAT_PX: float = 120.0

var boat: RiverBoat
var watches: bool = false
## For the boat while the player moves it by hand.
var m: float
var heading: float = 1.0
var since_pull_s: float = INF
## The stopwatch.
var seconds: float = 0.0
var running: bool = false
var main_key: Button
var turn_key: Button
var away: Button
var _clock: Label
var _caption: Label
var _track := Control.new()
var _tick := AudioStreamPlayer.new()
var _stage: String
var _was_out: bool = false
var _sent: bool = false  # This player has ended the run, so the news about it is no surprise.
var _busy: bool = false
var _said_s: float = 0.0
var _leaving_s: float = 0.0
var _blocked: bool
var _before: Control
var _held_until: int = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
## A run on the beat.
var _beat: int = 0  # the last beat that was heard
var _hit: Dictionary[int, bool] = {}
var _off: Dictionary[int, bool] = {}  # the beats with a mistimed pull near them
var _bad: int = 0
## Holding still and rowing for fun.
var _held_s: float = 0.0
var _speed: float = 0.0  # through the water, down the river
var _turning_s: float = 0.0
var _lap_s: float = -1.0  # below 0 the clock has not started
var _far: bool = false


func _ready() -> void:
	name = "RiverHud"
	add_to_group(QuestsUI.MODAL_GROUP)
	set_meta(PhoneZoom.OWN_FIT, true)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_before = get_viewport().gui_get_focus_owner()
	if _before != null:
		_before.release_focus()
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	_stage = _row().stage
	m = RiverSpeedQuest.tune().post_1_m if _stage == "hold" else RiverSpeedQuest.tune().moor_m
	heading = -1.0 if _stage == "hold" else 1.0
	var plate := PanelContainer.new()
	plate.theme = ScopeTheme.theme()
	var box: StyleBox = ScopeTheme.chip_box(ScopeTheme.GLASS_LINE)
	box.set_content_margin_all(12)
	plate.add_theme_stylebox_override(&"panel", box)
	add_child(plate)
	plate.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, 16)
	plate.grow_horizontal = GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	plate.add_child(column)
	var keys := HBoxContainer.new()
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	keys.add_theme_constant_override(&"separation", 14)
	column.add_child(keys)
	_clock = ScopeTheme.label("", ScopeTheme.AMBER, SwingWatch.size_for(44))
	_clock.autowrap_mode = TextServer.AUTOWRAP_OFF
	_clock.custom_minimum_size.x = SwingWatch.size_for(140)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	keys.add_child(_clock)
	main_key = _key(keys, press)
	turn_key = _key(keys, turn_around)
	turn_key.visible = _stage == "done"
	away = _key(keys, close)
	_track.custom_minimum_size = TRACK * float(SwingWatch.size_for(100)) / 100.0
	_track.size_flags_horizontal = SIZE_SHRINK_CENTER
	_track.visible = not watches
	_track.draw.connect(_draw_track)
	column.add_child(_track)
	_caption = ScopeTheme.label("", ScopeTheme.INK, SwingWatch.size_for(20))
	_caption.custom_minimum_size = Vector2(SwingWatch.size_for(620), SwingWatch.size_for(54))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(_caption)
	_tick.stream = preload("res://assets/sounds/umbra_tick.wav")
	_tick.volume_db = -14.0
	add_child(_tick)
	GameState.farm_loaded.connect(queue_free)
	CoopSession.lost.connect(queue_free)
	_show()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_inside_tree() and _before.is_visible_in_tree():
		_before.grab_focus()


## The keys never hold the focus, so that one key always means the same thing here.
func _key(parent: Control, on_press: Callable) -> Button:
	var key: Button = ScopeTheme.button("", SwingWatch.size_for(24))
	key.custom_minimum_size = Vector2(SwingWatch.size_for(150), maxf(64.0, PhoneZoom.key_height()))
	key.focus_mode = FOCUS_NONE
	key.button_down.connect(on_press)
	parent.add_child(key)
	return key


func _row() -> Dictionary:
	return RiverSpeedQuest.row_of(GameState)


func _mine() -> bool:
	return _row().by == GameState.local_player_id


## Whether the boat is where this page says, and not where the clock says.
func by_hand() -> bool:
	return not watches and _stage in ["hold", "done"]


static func by_itself() -> bool:
	return MinigameSettings.mode() == MinigameSettings.Mode.OFF


static func sweet() -> float:
	return MinigameSettings.sweet_factor(MinigameSettings.mode())


## Whether this player is out on the river now.
func _out() -> bool:
	return boat.gone != INF and _mine() and not RiverSpeedQuest.rick_rows(_row())


func say(words: String, for_s: float = READ_S) -> void:
	if words != "":
		_caption.text = PlayerText.glue(words)
		_said_s = for_s


# --- The keys --------------------------------------------------------------------

func press() -> void:
	if _busy or _leaving_s > 0.0 or Time.get_ticks_msec() < _held_until:
		return
	if (boat.gone == INF) != (boat.under_way_s(_row()) == INF):
		return  # A run has just begun or ended, and the boat hears of it in its next frame.
	if watches:
		_press_watch()
	elif not _out():
		_begin()
	elif not by_itself():
		_pull()


func _begin() -> void:
	_beat = 0
	_hit = {}
	_off = {}
	_bad = 0
	_held_s = 0.0
	_speed = 0.0
	_lap_s = -1.0
	_far = false
	_turning_s = 0.0
	_sent = false
	since_pull_s = INF
	if _stage == "hold":
		m = RiverSpeedQuest.tune().post_1_m
	await _send(RiverSpeedQuest.START, false)


func _pull() -> void:
	match _stage:
		"down", "up":
			if boat.gone < RiverSpeedQuest.tune().ready_s - _reach_s():
				say(RiverSpeedQuest.line("wait_ticks"), 1.0)
				return
			var beat: int = roundi(boat.gone)
			if absf(boat.gone - beat) <= _reach_s() and not _hit.has(beat):
				_hit[beat] = true
			else:
				# A mistimed pull and the beat that it missed are one mistake.
				if _off.has(beat) or _hit.get(beat, true):
					_bad += 1
				_off[beat] = true
		"done":
			if _turning_s > 0.0:
				return
			var full: float = minf(since_pull_s / RiverSpeedQuest.tune().best_pull_s, 1.0)
			_speed += heading * RiverSpeedQuest.tune().pull_ms * full * full
	since_pull_s = 0.0


## How far from a beat a pull may be. Never so far that two beats could claim it.
func _reach_s() -> float:
	return minf(RiverSpeedQuest.tune().beat_off_s * sweet(), 0.42)


func turn_around() -> void:
	if turn_key.visible and _out() and _turning_s <= 0.0 and not _busy:
		_turning_s = 1.0
		heading = -heading


func _press_watch() -> void:
	if running:
		running = false
		# A second tap right away only puts the watch back to zero.
		if seconds < 1.0:
			seconds = 0.0
		else:
			await _send(-float(RiverSpeedQuest.TIMED + clampi(roundi(seconds * 10.0), 1, RiverSpeedQuest.MOST_TENTHS)), true)
	elif boat.gone == INF:
		seconds = 0.0
		await _send(RiverSpeedQuest.RICK_ROWS, false)
	elif not _too_late():
		seconds = 0.0
		running = true


## The boat has passed the first post and nobody started this watch, so the time would be wrong.
func _too_late() -> bool:
	return not running and boat.gone != INF and boat.gone >= RiverSpeedQuest.first_post_s(_stage) + 1.0


## Leaving in the middle of a run ends it: RiverBoat hands the boat back when this page is gone.
func close() -> void:
	if Time.get_ticks_msec() < _held_until or is_queued_for_deletion():
		return
	queue_free()


## Tells the host. `ends` is for what may end the run.
func _send(deed: float, ends: bool, words: String = "") -> void:
	_busy = true
	_sent = _sent or ends
	var answer: Variant = await FarmCommands.request(&"side_answer", [RiverSpeedQuest.ID, deed])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	var fine: bool = answer is Dictionary and answer.get("ok", false)
	if not fine or deed not in [RiverSpeedQuest.START, RiverSpeedQuest.RICK_ROWS]:
		say(words if fine and words != "" else WellUI.said_by(answer))


# --- Every frame -----------------------------------------------------------------

func _process(delta: float) -> void:
	if GameClock.paused:
		return
	_said_s -= delta
	since_pull_s += delta
	if _leaving_s > 0.0:
		_leaving_s -= delta
		if _leaving_s <= 0.0:
			queue_free()
		return
	_follow_news()
	if running:
		seconds += delta
	if _leaving_s <= 0.0 and not _busy:
		if watches:
			_watch_itself()
		elif _out():
			match _stage:
				"down", "up": _row_beats()
				"hold": _hold(delta)
				"done": _row_free(delta)
	_show()
	_track.queue_redraw()


## What the host or a friend has changed since the last frame.
func _follow_news() -> void:
	var out: bool = boat.gone != INF
	var now: String = _row().stage
	if now != _stage:
		running = false
		if not _sent:
			say(RiverSpeedQuest.line("friend_timed"))
		_sent = false
		_stage = now
		_hit = {}
		_off = {}
		if now not in ["down", "up"]:
			_leaving_s = READ_S
	elif _was_out and not out:
		running = false
		if not _sent and not _busy and not watches and _stage in ["down", "up"]:
			say(RiverSpeedQuest.line("again"))
		_sent = false
	_was_out = out


func _watch_itself() -> void:
	if not by_itself() or boat.gone == INF:
		return
	var start: float = RiverSpeedQuest.first_post_s(_stage)
	var late: float = boat.gone - start
	if late >= 0.0 and late < 1.0 and not running:
		running = true
		seconds = late
	elif running and seconds >= RiverSpeedQuest.post_s(_stage):
		_press_watch()


func _row_beats() -> void:
	var ready_s: int = int(RiverSpeedQuest.tune().ready_s)
	var last: int = int(RiverSpeedQuest.run_s(_stage))
	var beat: int = int(boat.gone)
	if beat > _beat and beat <= last:
		_beat = beat
		_tick.pitch_scale = 1.3 if beat < ready_s else 1.0
		_tick.play()
		if by_itself() and beat >= ready_s:
			since_pull_s = 0.0
			_hit[beat] = true
	# A beat that nobody pulled on.
	var gone_by: int = int(boat.gone - _reach_s())
	if gone_by >= ready_s and gone_by <= last and not _hit.has(gone_by):
		_hit[gone_by] = false
		if not _off.has(gone_by):
			_bad += 1
	if _bad > int(RiverSpeedQuest.tune().most_misses):
		_send(RiverSpeedQuest.LEFT, true, RiverSpeedQuest.line("uneven"))
	elif boat.gone >= RiverSpeedQuest.run_s(_stage) + RiverSpeedQuest.tune().rick_writes_s:
		_send(RiverSpeedQuest.THERE, true)


func _hold(delta: float) -> void:
	var tune: Dictionary = RiverSpeedQuest.tune()
	if by_itself() and since_pull_s >= 1.0:
		since_pull_s = 0.0
	m += tune.river_ms * delta
	if since_pull_s < PULL_S:
		m -= tune.short_pull_m * delta / PULL_S
	m = clampf(m, tune.moor_m, tune.end_m)
	if absf(m - tune.post_1_m) <= tune.band_m * sweet():
		_held_s += delta
	else:
		if _held_s > 0.0:
			say(RiverSpeedQuest.line("hold_out"))
		_held_s = 0.0
	if _held_s >= tune.hold_s:
		_send(RiverSpeedQuest.HELD, true)
	elif boat.gone >= RiverSpeedQuest.run_s("hold"):
		_send(RiverSpeedQuest.LEFT, true)


func _row_free(delta: float) -> void:
	var tune: Dictionary = RiverSpeedQuest.tune()
	_turning_s = maxf(_turning_s - delta, 0.0)
	if by_itself():
		if heading > 0.0 and m > tune.post_2_m + 0.5 or heading < 0.0 and m < tune.post_1_m - 2.0:
			turn_around()
		if since_pull_s >= tune.best_pull_s:
			_pull()
	_speed *= exp(-tune.drag * delta)
	var before: float = m
	m = clampf(m + (_speed + tune.river_ms) * delta, tune.moor_m, tune.end_m)
	if _lap_s >= 0.0:
		_lap_s += delta
	if before < tune.post_1_m and m >= tune.post_1_m:
		_lap_s = 0.0
		_far = false
	_far = _far or m >= tune.post_2_m
	if _lap_s > 0.0 and _far and m <= tune.post_1_m:
		var tenths: int = roundi(_lap_s * 10.0)
		_lap_s = -1.0
		_far = false
		if tenths <= RiverSpeedQuest.MOST_TENTHS:
			_send(-float(RiverSpeedQuest.LAP + tenths), false)
	if boat.gone >= RiverSpeedQuest.run_s("done") and not _busy:
		m = tune.moor_m
		heading = 1.0
		_send(RiverSpeedQuest.LEFT, true, RiverSpeedQuest.line("ride_over", {"n": SP811.integer(roundi(tune.ride_s / 60.0))}))


# --- What it shows ---------------------------------------------------------------

func _show() -> void:
	var out: bool = _out()
	var shown: float = seconds
	if not watches:
		shown = _held_s if _stage == "hold" else maxf(_lap_s, 0.0)
	_clock.visible = watches or _stage in ["hold", "done"]
	_clock.text = PlayerText.glue(RiverSpeedQuest.line("seconds", {"s": RiverSpeedQuest.seconds_text(shown)}))
	var does: String = "pull" if out else "push_off"
	if watches:
		does = "watch_stop" if running else "ask_rick" if boat.gone == INF else "watch_start"
	main_key.text = "%s  %s" % [Controls.prompt(&"interact"), RiverSpeedQuest.line(does)]
	main_key.disabled = _busy or _leaving_s > 0.0 or (out and by_itself()) or (watches and _too_late())
	turn_key.text = "%s  %s" % [Controls.prompt(&"get_out_in"), RiverSpeedQuest.line("turn")]
	turn_key.disabled = not out or _turning_s > 0.0
	away.text = "%s  %s" % [Controls.prompt(&"ui_cancel"), RiverSpeedQuest.line("put_away" if watches else "leave")]
	if _said_s <= 0.0 and _leaving_s <= 0.0:
		_caption.text = PlayerText.glue(_job(out))


## What there is to do now.
func _job(out: bool) -> String:
	if watches:
		if boat.gone == INF:
			return RiverSpeedQuest.line("watch_ready")
		if not _too_late():
			var who: String = "Rick" if RiverSpeedQuest.rick_rows(_row()) else CoopUI.player_name(_row().by)
			return RiverSpeedQuest.line("rows", {"who": who}) + " " + RiverSpeedQuest.line("watch_runs")
		return RiverSpeedQuest.line("watch_late")
	match _stage:
		"hold": return RiverSpeedQuest.line("holding" if out else "ready_hold")
		"done": return RiverSpeedQuest.line("ready_free" if not out or _lap_s < 0.0 else "free_back" if _far else "free_down")
	if out:
		return RiverSpeedQuest.line("rowing" if boat.gone < RiverSpeedQuest.run_s(_stage) else "rick_writes")
	return RiverSpeedQuest.line("ready_" + _stage)


func _draw_track() -> void:
	var size_by: float = SwingWatch.size_for(100) / 100.0
	_track.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * size_by)
	var mid: float = TRACK.y * 0.5
	_track.draw_style_box(ScopeTheme.chip_box(ScopeTheme.GLASS_LINE), Rect2(Vector2(0, 6), TRACK - Vector2(0, 12)))
	match _stage:
		"down", "up": _draw_beats(mid)
		"hold": _draw_hold(mid)
		"done": _draw_course(mid)


func _draw_beats(mid: float) -> void:
	var ring_x: float = 150.0
	var gone: float = boat.gone if _out() else 0.0
	var wide: float = maxf(_reach_s() * BEAT_PX, 15.0)
	_track.draw_line(Vector2(14, mid), Vector2(TRACK.x - 14, mid), ScopeTheme.INK_MUTED, 3)
	for beat: int in range(1, int(RiverSpeedQuest.run_s(_stage)) + 1):
		var x: float = ring_x + (beat - gone) * BEAT_PX
		if x < 18.0 or x > TRACK.x - 18.0:
			continue
		if beat < int(RiverSpeedQuest.tune().ready_s):
			_track.draw_circle(Vector2(x, mid), 5, ScopeTheme.INK_MUTED, true, -1, true)
		elif _hit.has(beat):
			_track.draw_circle(Vector2(x, mid), 11, ScopeTheme.TEAL if _hit[beat] else ScopeTheme.TERRA, _hit[beat], -1 if _hit[beat] else 4, true)
		else:
			_track.draw_circle(Vector2(x, mid), 11, ScopeTheme.AMBER, true, -1, true)
	_track.draw_arc(Vector2(ring_x, mid), wide, 0, TAU, 40, ScopeTheme.INK, 4, true)


func _draw_hold(mid: float) -> void:
	var px: float = 130.0
	var middle := Vector2(TRACK.x * 0.5, mid)
	var band: float = RiverSpeedQuest.tune().band_m * sweet() * px
	_track.draw_line(Vector2(14, mid), Vector2(TRACK.x - 14, mid), ScopeTheme.INK_MUTED, 3)
	_track.draw_line(middle - Vector2(band, 0), middle + Vector2(band, 0), ScopeTheme.TEAL, 9)
	for side: float in [-1.0, 1.0]:
		_track.draw_circle(middle + Vector2(side * (band + 9.0), 0), 10, ScopeTheme.TERRA, true, -1, true)
	_boat_at(Vector2(clampf(middle.x + (m - RiverSpeedQuest.tune().post_1_m) * px, 24.0, TRACK.x - 24.0), mid), -1.0)


func _draw_course(mid: float) -> void:
	var tune: Dictionary = RiverSpeedQuest.tune()
	var to_x: Callable = func(at: float) -> float: return remap(at, tune.moor_m, tune.end_m, 30.0, TRACK.x - 30.0)
	_track.draw_line(Vector2(14, mid), Vector2(TRACK.x - 14, mid), ScopeTheme.INK_MUTED, 3)
	for post: float in [tune.post_1_m, tune.post_2_m]:
		_track.draw_line(Vector2(to_x.call(post), 14), Vector2(to_x.call(post), TRACK.y - 14), ScopeTheme.TEAL, 5)
	_boat_at(Vector2(to_x.call(m), mid), heading)


## A little boat seen from above, with its bow to the right for 1.
func _boat_at(at: Vector2, way: float) -> void:
	var shape := PackedVector2Array()
	for i: int in 9:
		var along: float = i / 8.0
		shape.append(at + Vector2(lerpf(-17.0, 21.0, along) * way, -10.0 * pow(1.0 - pow(absf(along * 1.7 - 0.7), 3.0), 0.6)))
	for i: int in range(7, 0, -1):
		var along: float = i / 8.0
		shape.append(at + Vector2(lerpf(-17.0, 21.0, along) * way, 10.0 * pow(1.0 - pow(absf(along * 1.7 - 0.7), 3.0), 0.6)))
	_track.draw_colored_polygon(shape, ScopeTheme.AMBER)
	_track.draw_line(at + Vector2(-3, -7), at + Vector2(-3, 7), ScopeTheme.TERRA, 4)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag or Controls.for_notes(event) or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		press()
	elif event.is_action_pressed(&"get_out_in"):
		turn_around()
	elif event.is_action_pressed(&"ui_cancel"):
		close()
	else:
		return
	get_viewport().set_input_as_handled()
