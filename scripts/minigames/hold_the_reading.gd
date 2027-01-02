class_name HoldTheReading
extends Control
## Mini-game 3, Hold the Reading (docs/design/quests_levels_story.md section
## 7.1). The reading wanders while the standard settles, and the wander calms as
## the run goes on. The player's bracket is as tall as the tolerance band:
## holding the button lifts it, letting go lets it drop. The score is the share
## of the run the reading spent inside the bracket.
##
## One button plays it (Space, Enter, the mouse button, or the gamepad's
## accept). Esc or the gamepad's cancel skips it, and so does SKIP. Nothing
## moves until the first press, and no hold is longer than MAX_HOLD_S: the game
## lets go of a longer one. Positions are in scale units: the chart runs from -1
## to 1. The scoring and the wander are in the static functions, and advance()
## and hold() play it with no frames.

## The score, 0 to 100, or MinigameScore.SKIPPED.
signal finished(score: int)

enum Stage { IDLE, READY, HOLD, RESULT }

## The run, in real seconds, on every setting (section 7.1: 10 to 15 s). All
## the numbers below are [PLACEHOLDER].
const RUN_S: float = 12.0
## The wander: a sum of slow waves, each a share of AMPLITUDE and so many turns a
## second of the wander's own clock.
const AMPLITUDE: float = 0.8
const WAVE_HZ: Array[float] = [0.11, 0.19, 0.31]
const WAVE_SHARE: Array[float] = [0.5, 0.3, 0.2]
## The standard settles: the wander's size falls in a straight line to this share
## of itself by the end of the run.
const CALM_TO: float = 0.35
## Section 7.3: at Uncertainty 99 the wander's clock runs this much slower (half
## speed).
const SKILL_SLOWING: float = 0.5
## Half the bracket's height on Standard. Relaxed and Sharp scale it
## (MinigameSettings.sweet_factor); no skill does.
const BASE_BAND: float = 0.18
## The bracket: pushed up while the button is held, pulled down while it is not,
## and slowed by drag, so it tops out near LIFT / DRAG a second.
const LIFT: float = 5.0
const FALL: float = 5.0
const DRAG: float = 4.0
## Section 7.5 allows no hold longer than 3 s. This game lets go sooner, at
## 2.5 s [PLACEHOLDER].
const MAX_HOLD_S: float = 2.5
const HOLD_CAP_HINT: String = "The hold ran out. Press again to lift."
## At the result a press sooner than this is not taken.
const RESULT_ARM_S: float = 0.4
const RESULT_S: float = 1.6
## The most one frame may move the game on, and the fixed step it is played in:
## the same presses at the same times give the same score at any frame rate.
const MAX_STEP_S: float = 0.1
const STEP_S: float = 1.0 / 60.0
## Rounding slack, so 0.05 s is three steps and not two and a carry.
const STEP_SLACK_S: float = 0.000001
## Shown under the chart: what SKIP does at the bench.
const SKIP_HINT: String = "%s/Skip calibrates without the game."
## How much of the run the chart's trace shows, in seconds.
const TRACE_S: float = 4.0
## A friend at the bench: sits down at the first time, nods off, and wakes to one hold this long. Asleep, the reading nods
## along by this much, or by this many half bands if that is less.
const FRIEND_S: float = 3.0
const DOZE_WARN_S: float = 1.0
const WAKE_HOLD_S: float = 0.3
const NOD_SIZE: float = 0.22
const NOD_BANDS: float = 1.25
const NOD_HZ: float = 0.9

const COLOR_BAR := Color(0.03, 0.06, 0.04)
const COLOR_EDGE := Color(0.3, 0.45, 0.33)
const COLOR_TICK := Color(0.85, 0.95, 0.88, 0.5)
const COLOR_BAND := Color(ScopeTheme.TEAL, 0.45)
const COLOR_TRACE := Color(1, 1, 1)

## True for the un-scored practice swing before a player's first real round.
var practice: bool = false
var skip_hint: String = SKIP_HINT
## Replaces the result line when set, for callers whose reading promises no smaller uncertainty.
var result_line: String = ""
## Display name of a co-op helper holding the standard steady, or "" when alone.
var helper_name: String = ""

var move: String = ""
## True once a press has counted in this round.
var touched: bool = false
## What is held down now: the mouse, and each key and pad button by its own name.
var _mouse: bool = false
var _keys: Dictionary = {}
## When the friend nods off, from the seed, and how long the hold that wakes them
## has lasted. They wake once and stay awake.
var _doze_at: float = 6.0
var _friend_woken: bool = false
var _wake_s: float = 0.0
var _stage: Stage = Stage.IDLE
## Seconds in this stage.
var _time: float = 0.0
## The wander's own clock, and how fast it runs against the real one.
var _wander_s: float = 0.0
var _wander_speed: float = 1.0
var _phases: Array[float] = []
var _band: float = BASE_BAND:
	get:
		return _band * SkillPaths.factor(GameState, "sweet")
var _reading: float = 0.0
var _bracket: float = 0.0
var _bracket_speed: float = 0.0
var _held: bool = false
var _hold_s: float = 0.0
var _inside_s: float = 0.0
## How far the reading has moved in this run, in scale units.
var _travel: float = 0.0
var _trace: PackedFloat32Array = PackedFloat32Array()
var _score: int = MinigameScore.SKIPPED
## The real clock at the last frame, in microseconds.
## Time given to advance() and not yet stepped.
var _carry_s: float = 0.0
var _last_usec: int = 0
## The cancel key or pad button the hint names now.
var _skip_key: String = "Esc"

var _base_title: String = ""

@onready var _title_label: Label = $Panel/Content/TitleRow/Title
@onready var _subject_label: Label = %SubjectLabel
@onready var _stage_label: Label = %StageLabel
@onready var _chart: Control = %Chart
@onready var _hint_label: Label = %HintLabel
@onready var _hold_button: Button = %HoldButton
@onready var _skip_button: Button = %SkipButton


## How fast the wander's clock runs for a player with `share` (0 to 1) of the
## Uncertainty skill's slowing: 1 with none, half speed with all of it.
static func wander_factor(share: float) -> float:
	return 1.0 - SKILL_SLOWING * clampf(share, 0.0, 1.0)


## How big the wander still is `progress` (0 to 1) of the way through the run.
static func calm_at(progress: float) -> float:
	return lerpf(1.0, CALM_TO, clampf(progress, 0.0, 1.0))


## Where the reading is at `wander_s` on the wander's clock, `progress` of the
## way through the run. `phases` (one per wave, 0 to 1) come from the seed.
static func reading_at(wander_s: float, progress: float, phases: Array[float]) -> float:
	var sum: float = 0.0
	for i: int in WAVE_HZ.size():
		var phase: float = phases[i] if i < phases.size() else 0.0
		sum += WAVE_SHARE[i] * sin(TAU * (WAVE_HZ[i] * wander_s + phase))
	return AMPLITUDE * calm_at(progress) * sum


## Half the bracket's height. `sweet_factor` is the difficulty's.
static func band_half(sweet_factor: float = 1.0) -> float:
	return BASE_BAND * maxf(sweet_factor, 0.0)


## The score, 0 to 100: the share of the run the reading was inside the bracket.
static func score(inside_s: float, run_s: float = RUN_S) -> int:
	return clampi(roundi(MinigameScore.MAX_SCORE * inside_s / maxf(run_s, 0.001)), 0, MinigameScore.MAX_SCORE)


## What one frame of `real_seconds` moves the game on by.
static func frame_step(real_seconds: float) -> float:
	return clampf(real_seconds, 0.0, MAX_STEP_S)


func _ready() -> void:
	theme = ScopeTheme.calibration_fonts()
	add_to_group(QuestsUI.MODAL_GROUP)
	set_meta(PhoneZoom.WHOLE, true)
	_base_title = _title_label.text
	hide()
	set_process(false)
	_chart.draw.connect(_draw_chart)
	_hold_button.button_down.connect(_mouse_hold.bind(true))
	_hold_button.button_up.connect(_mouse_hold.bind(false))
	_skip_button.pressed.connect(skip)


## Starts a game. `share` is the player's part of the skill's slowing (0 to 1),
## `mode` a MinigameSettings.Mode, and `motion_seed` sets the wander.
func play(share: float, mode: int, motion_seed: int, subject: String = "") -> void:
	if is_playing():
		skip()
	_drop_holds()
	_band = band_half(MinigameHelper.sweet_factor(mode, helper_name, practice))
	_wander_speed = MinigameSettings.speed_factor(mode) * wander_factor(share)
	var rng := RandomNumberGenerator.new()
	rng.seed = motion_seed
	_phases = []
	for i: int in WAVE_HZ.size():
		_phases.append(rng.randf())
	_doze_at = rng.randf_range(5.0, 7.5)
	_friend_woken = false
	_wake_s = 0.0
	touched = false
	_score = MinigameScore.SKIPPED
	_wander_s = 0.0
	_inside_s = 0.0
	_travel = 0.0
	_held = false
	_hold_s = 0.0
	_reading = reading_at(0.0, 0.0, _phases) + (0.14 if move == "pair" else 0.0)
	# The bracket starts on the reading: the first press is never a chase.
	_bracket = clampf(_reading, -1.0 + _band, 1.0 - _band)
	_bracket_speed = 0.0
	_trace = PackedFloat32Array()
	_title_label.text = MinigameScore.practice_title(_base_title, practice)
	# The longer practice title needs the whole row.
	_subject_label.text = "" if practice else subject
	_hold_button.disabled = false
	_begin(Stage.READY)
	show()
	_carry_s = 0.0
	_last_usec = Time.get_ticks_usec()
	_name_keys()
	set_process(true)


func is_playing() -> bool:
	return _stage != Stage.IDLE


func stage() -> Stage:
	return _stage


func reading() -> float:
	return _reading


func bracket() -> float:
	return _bracket


func band() -> float:
	return _band


## True while the friend sleeps at the bench.
func is_dozing() -> bool:
	return move == "friend" and _stage == Stage.HOLD and not _friend_woken and _time >= _doze_at


func is_held() -> bool:
	return _held


func is_inside() -> bool:
	return absf(_reading - _bracket) <= _band


## How far the reading has moved in this run so far.
## For CoopWatch: how far through the hold the run is, 0 to 1 (display only).
func watch_meter() -> float:
	match _stage:
		Stage.HOLD:
			return clampf(_time / RUN_S, 0.0, 1.0)
		Stage.RESULT:
			return 1.0
	return 0.0


func travel() -> float:
	return _travel


## The hint and the keys name the button of the device the player uses now.
func _name_keys() -> void:
	_skip_key = MinigameScore.name_skip_key(_hint_label, _skip_button, _skip_key)
	MinigameScore.name_key(_hold_button, &"ui_accept")


## Real seconds, not the farm's: a faster or stopped farm clock (Engine.time_scale)
## must not move the game.
func _process(_delta: float) -> void:
	if PlaytestNotes.is_typing():
		_drop_holds()
	var now: int = Time.get_ticks_usec()
	advance(frame_step((now - _last_usec) / 1000000.0))
	_last_usec = now
	_name_keys()


## Moves the game on by `seconds`. Tests call it in place of frames. The game
## moves only in whole steps of STEP_S; what is left of `seconds` is carried to
## the next call, so the frame rate and uneven frames cannot change a score.
func advance(seconds: float) -> void:
	if GameClock.paused:
		return
	_carry_s += maxf(seconds, 0.0)
	while _carry_s >= STEP_S - STEP_SLACK_S and _stage != Stage.IDLE:
		_carry_s = maxf(_carry_s - STEP_S, 0.0)
		_step(STEP_S)
	if _stage == Stage.IDLE:
		_carry_s = 0.0
	if _stage != Stage.IDLE:
		_chart.queue_redraw()


func _step(seconds: float) -> void:
	_time += seconds
	match _stage:
		Stage.HOLD:
			_run(seconds)
		Stage.RESULT:
			if _time >= RESULT_S:
				_finish(_score)


func _run(seconds: float) -> void:
	if _held:
		_hold_s += seconds
		if _hold_s >= MAX_HOLD_S:
			_held = false
			if not _hint_label.text.begins_with(HOLD_CAP_HINT):
				_hint_label.text = HOLD_CAP_HINT + "\n" + _hint_label.text
	_bracket_speed += ((LIFT if _held else -FALL) - DRAG * _bracket_speed) * seconds
	_bracket += _bracket_speed * seconds
	var top: float = 1.0 - _band
	if absf(_bracket) >= top:
		_bracket = clampf(_bracket, -top, top)
		_bracket_speed = 0.0
	_wander_s += seconds * _wander_speed
	var before: float = _reading
	_reading = reading_at(_wander_s, _time / RUN_S, _phases)
	match move:
		"door":
			if _time + STEP_SLACK_S >= 4.0 and _time < 5.0:
				_stage_label.text = "DOOR OPENING. DRAFT WILL LIFT THE READING"
			elif _time >= 5.0:
				_stage_label.text = "DOOR OPEN" if _time < 7.0 else "DOOR CLOSED"
				_reading += 0.24 * sin(PI * clampf((_time - 5.0) / 2.0, 0.0, 1.0))
		"friend":
			_run_friend(seconds)
		"pair":
			_stage_label.text = "FIRST HOLD. HIGH" if _time + STEP_SLACK_S < 6.0 else "SECOND HOLD. LOW"
			_reading += 0.14 if _time + STEP_SLACK_S < 6.0 else -0.14
	_travel += absf(_reading - before)
	if is_inside():
		_inside_s += seconds
	_trace.append(_reading)
	var kept: int = ceili(TRACE_S / STEP_S)
	if _trace.size() > kept:
		_trace = _trace.slice(_trace.size() - kept)
	if _time >= RUN_S:
		_score = score(_inside_s)
		_begin(Stage.RESULT)


func _run_friend(seconds: float) -> void:
	if _time < FRIEND_S:
		return
	if is_dozing():
		# Only one hold begun after the nod counts.
		_wake_s = _wake_s + seconds if _held and _hold_s <= _time - _doze_at + STEP_SLACK_S else 0.0
		if _wake_s >= WAKE_HOLD_S:
			_friend_woken = true
	if is_dozing():
		_reading += minf(NOD_SIZE, NOD_BANDS * band()) * sin(TAU * NOD_HZ * (_time - _doze_at))
		_stage_label.text = "ASLEEP. ONE LONGER HOLD WAKES YOUR FRIEND"
	elif _friend_woken:
		_stage_label.text = "AWAKE AGAIN. YOUR FRIEND WATCHES WITH YOU"
	elif _time >= _doze_at - DOZE_WARN_S:
		_stage_label.text = "YOUR FRIEND IS NODDING OFF"
	else:
		_stage_label.text = 'A FRIEND ASKS, "ROOM FOR ONE MORE?"'


## The one button, down or up. The first press starts the run; in it the hold
## lifts the bracket; at the result a press goes on.
func hold(down: bool) -> void:
	if down and GameClock.paused and _stage != Stage.RESULT:
		return
	if down == _held and _stage == Stage.HOLD:
		return
	if not down:
		_held = false
		return
	match _stage:
		Stage.READY:
			touched = true
			_begin(Stage.HOLD)
			_held = true
			_hold_s = 0.0
		Stage.HOLD:
			_held = true
			_hold_s = 0.0
			if _hint_label.text.begins_with(HOLD_CAP_HINT):
				_hint_label.text = _hint_label.text.trim_prefix(HOLD_CAP_HINT + "\n")
		Stage.RESULT:
			if _time >= RESULT_ARM_S:
				_finish(_score)


## Ends the game with no score. At the result the score stands.
func skip() -> void:
	if _stage != Stage.IDLE:
		_finish(_score if _stage == Stage.RESULT else MinigameScore.SKIPPED)


func _begin(next: Stage) -> void:
	_stage = next
	_time = 0.0
	# A hold never carries into a stage: each takes a press of its own.
	_held = false
	match next:
		Stage.READY:
			_stage_label.text = "THE STANDARD IS SETTLING"
			_hint_label.text = "Hold to lift your bracket, let go to let it drop. Keep the reading inside it. Press to start.\n" + MinigameHelper.with_hint(MinigameScore.practice_hint(skip_hint, practice), helper_name, practice)
		Stage.HOLD:
			_stage_label.text = "FIRST HOLD. HIGH" if move == "pair" else "HOLD THE READING"
			_hint_label.text = "Hold to lift, let go to drop. The reading calms as the standard settles.\n" + MinigameHelper.with_hint(MinigameScore.practice_hint(skip_hint, practice), helper_name, practice)
		Stage.RESULT:
			_stage_label.text = "READING TAKEN"
			_hint_label.text = MinigameScore.practice_result(_score, result_line if result_line != "" else MinigameScore.result_text(_score, MinigameScore.HOLD_THE_READING), practice)
			_hold_button.disabled = true
	_chart.queue_redraw()


func _finish(with_score: int) -> void:
	_stage = Stage.IDLE
	_drop_holds()
	set_process(false)
	hide()
	finished.emit(with_score)


func _drop_holds() -> void:
	_mouse = false
	_keys.clear()
	_held = false


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_drop_holds()
	elif what == NOTIFICATION_WM_MOUSE_EXIT and _mouse:
		# Only the mouse button's release can't arrive now.
		_mouse_hold(false)


func _mouse_hold(down: bool) -> void:
	if PlaytestNotes.is_typing():
		_drop_holds()
		return
	_mouse = down
	if down or _keys.is_empty():
		hold(down)


## A name for the key or pad button behind an event, so each is held by itself.
static func _input_name(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		return "key %d" % (key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	if event is InputEventJoypadButton:
		return "pad %d %d" % [event.device, (event as InputEventJoypadButton).button_index]
	if event is InputEventJoypadMotion:
		return "axis %d %d" % [event.device, (event as InputEventJoypadMotion).axis]
	return "action"


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		_drop_holds()
		return
	if _stage == Stage.IDLE or not is_visible_in_tree() or event.is_echo():
		return
	if event.is_action_pressed(&"ui_accept"):
		if BenchMoves.close_has_focus(self):
			return
		get_viewport().set_input_as_handled()
		var name_down: String = _input_name(event)
		# A trigger or stick reports again while it moves: still one press.
		if event is InputEventJoypadMotion and _keys.has(name_down):
			return
		_keys[name_down] = true
		hold(true)
	elif event.is_action_released(&"ui_accept"):
		# A press that went to CLOSE lets go there too.
		if BenchMoves.close_has_focus(self) and not _keys.has(_input_name(event)):
			return
		get_viewport().set_input_as_handled()
		_keys.erase(_input_name(event))
		if not _mouse and _keys.is_empty():
			hold(false)
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		skip()


## Off the two buttons, the mouse button is the one button too.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_mouse_hold(event.pressed)


func _draw_chart() -> void:
	var w: float = _chart.size.x
	var h: float = _chart.size.y
	var time_h: float = 10.0
	var plot_h: float = h - time_h - 6.0
	var mid: float = plot_h * 0.5
	var per_unit: float = (plot_h * 0.5 - 4.0)
	# The reading's place: the trace runs up to it from the left.
	var now_x: float = w - 150.0
	_chart.draw_rect(Rect2(0, 0, w, plot_h), COLOR_BAR)
	_chart.draw_rect(Rect2(0, 0, w, plot_h), COLOR_EDGE, false, 2.0)
	for i: int in range(-2, 3):
		var tick_y: float = mid - i * 0.5 * per_unit
		_chart.draw_line(Vector2(0, tick_y), Vector2(now_x, tick_y), COLOR_TICK, 2.0 if i == 0 else 1.0)
	var inside: bool = is_inside()
	var mark: Color = ScopeTheme.TEAL if inside else (ScopeTheme.AMBER if absf(_reading - _bracket) <= 1.5 * _band else ScopeTheme.RED)
	if _stage == Stage.HOLD:
		if move == "door" and _time + STEP_SLACK_S >= 4.0 and _time < 7.0:
			for i: int in 3:
				_chart.draw_arc(Vector2(w - 70 + 14 * i, 23), 9, -PI, 0, 10, ScopeTheme.AMBER, 3)
		elif move == "friend" and _time >= FRIEND_S:
			# Two eyes: open circles, or closed lines when the friend sleeps.
			for side: int in [-1, 1]:
				var eye := Vector2(w - 60 + side * 11, 20)
				if is_dozing():
					_chart.draw_line(eye - Vector2(7, 0), eye + Vector2(7, 0), ScopeTheme.AMBER, 4)
				else:
					_chart.draw_circle(eye, 6, ScopeTheme.TEAL)
			if is_dozing():
				_chart.draw_rect(Rect2(w - 85, 36, 50, 8), ScopeTheme.INK, false, 2)
				_chart.draw_rect(Rect2(w - 85, 36, 50 * clampf(_wake_s / WAKE_HOLD_S, 0, 1), 8), ScopeTheme.AMBER)
		elif move == "pair":
			_chart.draw_line(Vector2(w / 2, h - 16), Vector2(w / 2, h), ScopeTheme.INK, 3)
			_chart.draw_string(_chart.get_theme_default_font(), Vector2(w - 70, 26), "1/2" if _time + STEP_SLACK_S < 6.0 else "2/2", 0, -1, 20)
	# The bracket: a filled band with a square bracket at each side, so colour
	# alone does not tell it.
	var band_top: float = mid - (_bracket + _band) * per_unit
	var band_h: float = 2.0 * _band * per_unit
	var left_x: float = now_x - 26.0
	var right_x: float = now_x + 26.0
	_chart.draw_rect(Rect2(left_x, band_top, right_x - left_x, band_h), COLOR_BAND)
	for side: float in [-1.0, 1.0]:
		var edge_x: float = now_x + side * 26.0
		_chart.draw_line(Vector2(edge_x, band_top), Vector2(edge_x, band_top + band_h), mark, 3.0)
		_chart.draw_line(Vector2(edge_x, band_top), Vector2(edge_x - side * 9.0, band_top), mark, 3.0)
		_chart.draw_line(Vector2(edge_x, band_top + band_h), Vector2(edge_x - side * 9.0, band_top + band_h), mark, 3.0)
	# The trace of the reading, oldest at the left.
	var shown: int = ceili(TRACE_S / STEP_S)
	var per_sample: float = now_x / shown
	if _trace.size() >= 2:
		var points := PackedVector2Array()
		for i: int in _trace.size():
			points.append(Vector2(now_x - (_trace.size() - 1 - i) * per_sample, mid - _trace[i] * per_unit))
		_chart.draw_polyline(points, COLOR_TRACE, 2.0)
	var reading_y: float = mid - _reading * per_unit
	_chart.draw_colored_polygon(PackedVector2Array([
		Vector2(now_x - 7.0, reading_y), Vector2(now_x, reading_y - 7.0),
		Vector2(now_x + 7.0, reading_y), Vector2(now_x, reading_y + 7.0)]), COLOR_TRACE)
	# In words too.
	var font: Font = _chart.get_theme_default_font()
	if _stage == Stage.HOLD:
		_chart.draw_string(font, Vector2(right_x + 14.0, mid + 9.0), "IN" if inside else "OUT",
			HORIZONTAL_ALIGNMENT_LEFT, 100.0, 26, mark)
	# How much of the run is left.
	var left: float = 1.0
	if _stage == Stage.HOLD:
		left = 1.0 - clampf(_time / RUN_S, 0.0, 1.0)
	elif _stage == Stage.RESULT:
		left = 0.0
	_chart.draw_rect(Rect2(0, h - time_h, w, time_h), COLOR_BAR)
	_chart.draw_rect(Rect2(0, h - time_h, w * left, time_h), COLOR_EDGE)
