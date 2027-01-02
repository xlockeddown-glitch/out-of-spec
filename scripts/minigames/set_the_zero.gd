class_name SetTheZero
extends Control
## Mini-game 1, Set the Zero (docs/design/quests_levels_story.md section 7.1). A
## needle sweeps a scale with a green sweet spot at zero. The first press stops
## it: the coarse adjust. It then sweeps again, slower, over a narrower scale
## that is as wide as the coarse stop was off. The second press is the fine
## adjust, and the score is how close that stop is to zero.
##
## One button plays it (Space, Enter, a click, or the gamepad's accept). Esc or
## the gamepad's cancel skips it, and so does SKIP. Positions are in scale units:
## the coarse scale runs from -1 to 1. The scoring is in the static functions,
## and advance() and press() play it with no frames.

## The score, 0 to 100, or MinigameScore.SKIPPED.
signal finished(score: int)

enum Stage { IDLE, COARSE, SETTLE, FINE, RESULT }

## One sweep there and back, at Standard. All [PLACEHOLDER].
const COARSE_PERIOD_S: float = 1.6
const FINE_PERIOD_S: float = 2.6
## The fine scale's half-width: as far off as the coarse stop was, within these.
const FINE_MIN: float = 0.15
const FINE_MAX: float = 0.5
## Half the sweet spot's width at Calibration 1 on Standard [PLACEHOLDER].
const BASE_SWEET: float = 0.03
## Section 7.3: the Calibration skill widens the sweet spot by up to this much more.
const SKILL_WIDENING: float = 1.0
## A stop this many sweet-spot half-widths from zero scores 0 [PLACEHOLDER].
const MISS_AT: float = 8.0
## Inside the sweet spot the score runs from 100 at zero down to this at its edge.
const SWEET_SCORE: int = 95
## A press sooner than this after a sweep starts is not taken: no double press.
const ARM_S: float = 0.25
## At the result a press sooner than this is not taken, so a double click on the
## fine stop can't close the result unread.
const RESULT_ARM_S: float = 0.4
## The most one frame may move the game on: a hitch must not jump the needle or
## run a timer out.
const MAX_STEP_S: float = 0.1
## Shown under the sweeps: what SKIP does at the bench.
const SKIP_HINT: String = "%s/Skip calibrates without the game."
const SETTLE_S: float = 0.5
const RESULT_S: float = 1.4
## Stuck needle: when it sticks, how long a light tap frees it into the ordinary sweep,
## and when it comes free by itself. A tap between the two is a hard knock, and
## costs KNOCK_COST points.
const STICK_S: float = 0.26
const TAP_S: float = 0.5
const STUCK_S: float = 1.0
const KNOCK_COST: int = 6

const COLOR_BAR := Color(0.03, 0.06, 0.04)
const COLOR_EDGE := Color(0.3, 0.45, 0.33)
const COLOR_TICK := Color(0.85, 0.95, 0.88, 0.8)
const COLOR_SWEET := Color(ScopeTheme.TEAL, 0.45)
const COLOR_MARK := ScopeTheme.TEAL
const COLOR_NEEDLE := Color(1, 1, 1)
const COLOR_FINE_RANGE := Color(0.85, 0.95, 0.88, 0.12)

## True for the un-scored practice swing before a player's first real round.
var practice: bool = false
## Display name of a co-op helper holding the standard steady, or "" when alone.
var helper_name: String = ""

var move: String = ""
var target: float = 0.0
var stuck: bool = false
var _freed: bool = false
var _returning: bool = false
## True once a press has counted in this round.
var touched: bool = false
## The period of the fine sweep now, and what the seed holds for the moves.
var _fine_period: float = FINE_PERIOD_S
var _return_phase: float = 0.0
var _return_period: float = FINE_PERIOD_S
var _free_phase: float = 0.0
var _free_period: float = FINE_PERIOD_S
var _knocked: bool = false
var _first_stop: float = 0.0
var _tip: String = ""
var _stage: Stage = Stage.IDLE
## Seconds in this stage.
var _time: float = 0.0
var _speed: float = 1.0
var _sweet: float = BASE_SWEET:
	get:
		return _sweet * SkillPaths.factor(GameState, "sweet")
var _phase: float = 0.0
var _fine_phase: float = 0.0
var _needle: float = 0.0
var _coarse_stop: float = 0.0
var _fine_stop: float = 0.0
var _score: int = MinigameScore.SKIPPED
## Set by a setup page before play(): what Esc/Skip does there. Empty at the
## bench, where the usual hint and result text stand.
var setup_hint: String = ""
## The real clock at the last frame, in microseconds.
var _last_usec: int = 0
## The cancel key or pad button the hint names now.
var _skip_key: String = "Esc"

var _base_title: String = ""

@onready var _title_label: Label = $Panel/Content/TitleRow/Title
@onready var _subject_label: Label = %SubjectLabel
@onready var _stage_label: Label = %StageLabel
@onready var _scale: Control = %Scale
@onready var _hint_label: Label = %HintLabel
@onready var _stop_button: Button = %StopButton
@onready var _skip_button: Button = %SkipButton


## Where a needle is `seconds` into a sweep: a steady run from one end of
## ±`amplitude` to the other and back each `period_s`. `phase` (0 to 1) is where
## in the sweep it starts.
static func needle_at(seconds: float, amplitude: float, period_s: float, phase: float = 0.0) -> float:
	var turn: float = fposmod(seconds / maxf(period_s, 0.001) + phase, 1.0)
	return amplitude * (4.0 * absf(turn - 0.5) - 1.0)


## Half the width of the fine scale after a coarse stop at `coarse_stop`.
static func fine_amplitude(coarse_stop: float) -> float:
	return clampf(absf(coarse_stop), FINE_MIN, FINE_MAX)


## Half the sweet spot's width. `share` (0 to 1) is how much of the skill's
## widening the player has: twice as wide at 1. `sweet_factor` is the difficulty's.
static func sweet_half_width(share: float, sweet_factor: float = 1.0) -> float:
	return BASE_SWEET * (1.0 + SKILL_WIDENING * clampf(share, 0.0, 1.0)) * maxf(sweet_factor, 0.0)


## The score, 0 to 100, of a fine stop at `fine_stop` with a sweet spot of
## ±`sweet_half`. The coarse stop only bounds where the fine stop can be. Inside
## the sweet spot it is 95 to 100; outside it falls in a straight line to 0 at
## MISS_AT half-widths.
static func score(coarse_stop: float, fine_stop: float, sweet_half: float) -> int:
	var reach: float = fine_amplitude(coarse_stop)
	var off: float = absf(clampf(fine_stop, -reach, reach)) / maxf(sweet_half, 0.000001)
	if off <= 1.0:
		return roundi(MinigameScore.MAX_SCORE - (MinigameScore.MAX_SCORE - SWEET_SCORE) * off)
	return clampi(floori(SWEET_SCORE - (off - 1.0) * SWEET_SCORE / (MISS_AT - 1.0)), 0, SWEET_SCORE - 1)


func _ready() -> void:
	theme = ScopeTheme.calibration_fonts()
	add_to_group(QuestsUI.MODAL_GROUP)
	set_meta(PhoneZoom.WHOLE, true)
	_base_title = _title_label.text
	hide()
	set_process(false)
	_scale.draw.connect(_draw_scale)
	_stop_button.pressed.connect(press)
	_skip_button.pressed.connect(skip)


## Starts a game. `share` is the player's part of the skill's widening (0 to 1),
## `mode` a MinigameSettings.Mode, and `motion_seed` sets where the sweeps start.
func play(share: float, mode: int, motion_seed: int, subject: String = "") -> void:
	if is_playing():
		skip()
	_sweet = sweet_half_width(share, MinigameHelper.sweet_factor(mode, helper_name, practice))
	_speed = MinigameSettings.speed_factor(mode)
	var rng := RandomNumberGenerator.new()
	rng.seed = motion_seed
	_phase = rng.randf()
	_fine_phase = rng.randf()
	_draw_moves(rng)
	touched = false
	_knocked = false
	_fine_period = FINE_PERIOD_S
	_first_stop = 0.0
	_tip = ""
	_score = MinigameScore.SKIPPED
	target = 0.0
	stuck = false
	_freed = false
	_returning = false
	_coarse_stop = 0.0
	_fine_stop = 0.0
	_title_label.text = MinigameScore.practice_title(_base_title, practice)
	# The longer practice title needs the whole row.
	_subject_label.text = "" if practice else subject
	_skip_button.tooltip_text = MinigameScore.practice_hint(_skip_hint(), practice)
	_stop_button.disabled = false
	_stop_button.text = "STOP  [%s]" % Controls.short_prompt(&"ui_accept")
	_begin(Stage.COARSE)
	show()
	_last_usec = Time.get_ticks_usec()
	_name_keys()
	set_process(true)


## What the seed holds for the moves. The way back from above starts early and runs
## fast, or starts late and runs slow, so the two legs never mirror each other.
func _draw_moves(rng: RandomNumberGenerator) -> void:
	if rng.randf() < 0.5:
		_return_phase = rng.randf_range(0.05, 0.08)
		_return_period = rng.randf_range(2.1, 2.35)
	else:
		_return_phase = -rng.randf_range(0.05, 0.1)
		_return_period = rng.randf_range(2.85, 3.1)
	_free_phase = (0.5 if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.06, 0.04)
	_free_period = rng.randf_range(2.2, 2.5)


func is_playing() -> bool:
	return _stage != Stage.IDLE


## For CoopWatch: where the needle is on the scale, 0 to 1 (display only).
func watch_meter() -> float:
	return clampf(_needle / _view() * 0.5 + 0.5, 0.0, 1.0)


func stage() -> Stage:
	return _stage


func needle() -> float:
	return _needle


func sweet_half() -> float:
	return _sweet


## The hint and the keys name the button of the device the player uses now.
func _name_keys() -> void:
	_skip_key = MinigameScore.name_skip_key(_hint_label, _skip_button, _skip_key)


## Real seconds, not the farm's: a faster or stopped farm clock (Engine.time_scale)
## must not move the needle.
func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	advance(frame_step((now - _last_usec) / 1000000.0))
	_last_usec = now
	_name_keys()


## What one frame of `real_seconds` moves the game on by.
static func frame_step(real_seconds: float) -> float:
	return clampf(real_seconds, 0.0, MAX_STEP_S)


## Moves the game on by `seconds`. Tests call it in place of frames.
func advance(seconds: float) -> void:
	if _stage == Stage.IDLE or GameClock.paused:
		return
	_time += seconds
	match _stage:
		Stage.COARSE:
			_needle = needle_at(_time, 1.0, COARSE_PERIOD_S / _speed, _phase)
		Stage.SETTLE:
			if _time >= SETTLE_S:
				_begin(Stage.FINE)
		Stage.FINE:
			_fine_sweep()
		Stage.RESULT:
			if _time >= RESULT_S:
				_finish(_score)
	_scale.queue_redraw()


func _fine_sweep() -> void:
	var reach: float = fine_amplitude(_coarse_stop)
	var elapsed: float = _time * _speed
	if move == "stick" and not _freed and elapsed >= STICK_S:
		stuck = elapsed < STICK_S + STUCK_S
		if stuck:
			elapsed = STICK_S
			_stage_label.text = "TAP THE GLASS LIGHTLY" if _tap_is_light() else "HANDS OFF. LET IT COME FREE"
		else:
			_free_glass(false)
			elapsed = 0.0
	if move == "warm":
		target = reach * 0.24 * needle_at(elapsed, 1.0, 9.0, 0.5)
	_needle = needle_at(elapsed, reach, _fine_period, _fine_phase)
	_stop_button.text = ("STOP" if not stuck else "TAP THE GLASS" if _tap_is_light() else "WAIT") + "  [%s]" % Controls.short_prompt(&"ui_accept")


func _tap_is_light() -> bool:
	return _time * _speed < STICK_S + TAP_S


## The needle jumps to a new place and runs at a new pace: the ordinary one after a
## light tap, else a little faster.
func _free_glass(tapped: bool) -> void:
	_knocked = tapped and not _tap_is_light()
	_fine_period = FINE_PERIOD_S if tapped and not _knocked else _free_period
	_fine_phase = _free_phase
	_freed = true
	stuck = false
	_time = 0.0
	_stage_label.text = "HARD KNOCK. READ IT AGAIN" if _knocked else "FREE AGAIN. FIND THE ZERO"


## The score of both legs: the middle, but never more than the two stops would earn on
## average as ordinary ones.
static func both_score(coarse_stop: float, first: float, second: float, sweet_half: float) -> int:
	var legs: int = score(coarse_stop, first, sweet_half) + score(coarse_stop, second, sweet_half)
	return mini(score(coarse_stop, (first + second) * 0.5, sweet_half), floori(legs * 0.5))


## The one button: stops the needle, and at the result goes on.
func press() -> void:
	if GameClock.paused and _stage != Stage.RESULT:
		return
	match _stage:
		Stage.COARSE:
			if _time >= ARM_S:
				touched = true
				_coarse_stop = _needle
				_begin(Stage.SETTLE)
		Stage.FINE:
			if stuck:
				_free_glass(true)
			elif _time >= ARM_S:
				if move == "both" and not _returning:
					_first_stop = _needle
					_returning = true
					_begin(Stage.FINE)
					return
				if _returning:
					_score = both_score(_coarse_stop, _first_stop, _needle, _sweet)
					_fine_stop = (_first_stop + _needle) * 0.5
				else:
					_fine_stop = _needle - target
					_score = maxi(0, score(_coarse_stop, _fine_stop, _sweet) - (KNOCK_COST if _knocked else 0))
				_needle = _fine_stop + target
				_begin(Stage.RESULT)
		Stage.RESULT:
			if _time >= RESULT_ARM_S:
				_finish(_score)


## Ends the game with no score. At the result the score stands.
func skip() -> void:
	if _stage != Stage.IDLE:
		_finish(_score if _stage == Stage.RESULT else MinigameScore.SKIPPED)


func _skip_hint() -> String:
	return setup_hint if setup_hint != "" else SKIP_HINT


func _begin(next: Stage) -> void:
	_stage = next
	_time = 0.0
	match next:
		Stage.COARSE:
			_needle = needle_at(0.0, 1.0, COARSE_PERIOD_S / _speed, _phase)
			_stage_label.text = "STEP 1 OF 3: COARSE ADJUST" if move == "both" else "STEP 1 OF 2: COARSE ADJUST"
			_hint_label.text = "Stop the needle as near zero as you can. Nearer leaves a narrower scale for the fine adjust.\n" + MinigameHelper.with_hint(MinigameScore.practice_hint(_skip_hint(), practice), helper_name, practice)
		Stage.SETTLE:
			_stage_label.text = "COARSE STOP TAKEN"
			_hint_label.text = "Now the fine adjust."
		Stage.FINE:
			if move == "stick":
				_fine_phase = 0.5
			elif move == "both":
				if not _returning:
					# Read out in this step, so a round left earlier does not use it up.
					_tip = BenchMoves.lesson("both", GameState.local_player_id, practice)
				_fine_phase = _return_phase if _returning else 0.5
				_fine_period = _return_period if _returning else FINE_PERIOD_S
			_fine_sweep()
			_stage_label.text = "STEP 2 OF 2: FINE ADJUST"
			_hint_label.text = "Stop the needle inside the marked sweet spot at zero.\n" + MinigameHelper.with_hint(MinigameScore.practice_hint(_skip_hint(), practice), helper_name, practice)
			match move:
				"stick":
					_stage_label.text = "THE NEEDLE STICKS AT THE NOTCH"
				"warm":
					_stage_label.text = "WARMING UP. FOLLOW THE ZERO"
				"both":
					_stage_label.text = "FROM ABOVE. WE TAKE THE MIDDLE" if _returning else "FIRST FROM BELOW, THEN FROM ABOVE"
					if _tip != "":
						_hint_label.text = _tip + "\n" + _hint_label.text
		Stage.RESULT:
			_stage_label.text = "ZERO SET"
			_hint_label.text = MinigameScore.practice_result(_score, MinigameScore.setup_result_text(_score) if setup_hint != "" else MinigameScore.result_text(_score), practice)
			_stop_button.disabled = true
	_scale.queue_redraw()


func _finish(with_score: int) -> void:
	_stage = Stage.IDLE
	set_process(false)
	hide()
	finished.emit(with_score)


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if _stage == Stage.IDLE or not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_accept"):
		if BenchMoves.close_has_focus(self):
			return
		get_viewport().set_input_as_handled()
		press()
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		skip()


## A click anywhere off the two buttons is the one button too.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		press()


## Half the width of what the scale shows now.
func _view() -> float:
	return fine_amplitude(_coarse_stop) if _stage in [Stage.FINE, Stage.RESULT] else 1.0


func _draw_scale() -> void:
	var view: float = _view()
	var w: float = _scale.size.x
	var h: float = _scale.size.y
	var top: float = h * 0.3
	var bar_h: float = h * 0.4
	var mid: float = w * 0.5
	var per_unit: float = (w * 0.5 - 6.0) / view
	_scale.draw_rect(Rect2(0, top, w, bar_h), COLOR_BAR)
	_scale.draw_rect(Rect2(0, top, w, bar_h), COLOR_EDGE, false, 2.0)
	if _stage in [Stage.COARSE, Stage.SETTLE]:
		# Where a coarse stop leaves the narrowest fine scale.
		_scale.draw_rect(Rect2(mid - FINE_MIN * per_unit, top, 2.0 * FINE_MIN * per_unit, bar_h), COLOR_FINE_RANGE)
	var center: float = mid + target * per_unit
	if _stage == Stage.FINE:
		if move == "stick" and not _freed:
			var notch := Vector2(mid - view * 0.6 * per_unit, top + bar_h + 10)
			_scale.draw_arc(notch, 8, 0, TAU, 16, ScopeTheme.AMBER, 4)
			if stuck and not _tap_is_light():
				# Crossed out: no tap now.
				_scale.draw_line(notch + Vector2(-12, 12), notch + Vector2(12, -12), ScopeTheme.RED, 4)
		elif move == "warm":
			var way: float = 1.0 if fposmod(_time * _speed, 9.0) < 4.5 else -1.0
			var tip := Vector2(center + way * 36, top - 18)
			_scale.draw_line(tip - Vector2(way * 48, 0), tip, ScopeTheme.TEAL, 3)
			_scale.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-way * 12, -7), tip + Vector2(-way * 12, 7)]), ScopeTheme.TEAL)
		elif _returning:
			_scale.draw_rect(Rect2(mid + _first_stop * per_unit - 4, top + bar_h + 5, 8, 10), ScopeTheme.INK)
	# The sweet spot: filled, and bracketed above and below, so colour alone does not tell it.
	var sweet_px: float = maxf(_sweet * per_unit, 2.0)
	_scale.draw_rect(Rect2(center - sweet_px, top, 2.0 * sweet_px, bar_h), COLOR_SWEET)
	for side: float in [-1.0, 1.0]:
		var edge_x: float = center + side * sweet_px
		_scale.draw_line(Vector2(edge_x, top - 10.0), Vector2(edge_x, top + bar_h + 10.0), COLOR_MARK, 2.0)
		_scale.draw_line(Vector2(edge_x, top - 10.0), Vector2(edge_x - side * 6.0, top - 10.0), COLOR_MARK, 2.0)
		_scale.draw_line(Vector2(edge_x, top + bar_h + 10.0), Vector2(edge_x - side * 6.0, top + bar_h + 10.0), COLOR_MARK, 2.0)
	for i: int in range(-10, 11):
		var tick_x: float = mid + i * 0.1 * view * per_unit
		var is_long: bool = i % 5 == 0
		_scale.draw_line(Vector2(tick_x, top + bar_h), Vector2(tick_x, top + bar_h - (14.0 if is_long else 7.0)),
			COLOR_TICK, 2.0 if is_long else 1.0)
	var font: Font = _scale.get_theme_default_font()
	_scale.draw_string(font, Vector2(center - 20.0, h - 2.0), "0", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 20, COLOR_MARK)
	if _stage == Stage.FINE or _stage == Stage.RESULT:
		# Where the coarse stop was: the end of the fine scale it set.
		var coarse_x: float = mid + signf(_coarse_stop) * view * per_unit
		_scale.draw_line(Vector2(coarse_x, top), Vector2(coarse_x, top + bar_h), COLOR_TICK, 3.0)
	var needle_x: float = mid + clampf(_needle, -view, view) * per_unit
	_scale.draw_line(Vector2(needle_x, top - 16.0), Vector2(needle_x, top + bar_h + 4.0), COLOR_NEEDLE, 4.0)
	_scale.draw_colored_polygon(PackedVector2Array([
		Vector2(needle_x - 9.0, top - 24.0), Vector2(needle_x + 9.0, top - 24.0), Vector2(needle_x, top - 8.0)]), COLOR_NEEDLE)
