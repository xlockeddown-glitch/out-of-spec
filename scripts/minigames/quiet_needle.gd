class_name QuietNeedle
extends BenchGame
## The day's real game still decides which part of the calibration a score affects.

## Each step comes to rest once. The seed sets how long that takes, and whether it
## stops for a moment on the way. In seconds at Standard.
const BEAT_MIN: float = 1.0
const BEAT_MAX: float = 1.35
const PAUSE_MIN: float = 0.25
const PAUSE_MAX: float = 0.4
## A step with no press by this long after the still moment is missed.
const LATE: float = 0.6
var ordinary: String = MinigameScore.SET_THE_ZERO
var _beat: float = BEAT_MIN
var _pause_at: float = 0.0
var _pause: float = 0.0
var _hum := AudioStreamPlayer.new()


func _ready() -> void:
	super._ready()
	_hum.stream = preload("res://assets/sounds/place_hum.wav")
	_hum.volume_db = -24
	add_child(_hum)


func game_id() -> String:
	return ordinary


func game_name() -> String:
	return "The Quiet Needle"


func point_count() -> int:
	return 3


func action_word() -> String:
	return ["LOCK", "READ", "SEAL"][_point]


func _start_point(index: int) -> void:
	_beat = _rng.randf_range(BEAT_MIN, BEAT_MAX)
	_pause_at = _beat * _rng.randf_range(0.35, 0.5)
	_pause = _rng.randf_range(PAUSE_MIN, PAUSE_MAX) if _rng.randf() < 0.5 else 0.0
	if index == 0:
		_hum.play()
		_title_label.text = "THE NEEDLE HUMS"
	else:
		_hum.stop()
		_title_label.text = game_name().to_upper()
	_stage_label.text = ["1 OF 3. LOCK THE NEEDLE", "2 OF 3. THE STILL MOMENT", "3 OF 3. SET THE SEAL"][index]
	_refresh_prompts()


func _point_hint() -> String:
	return ["Press when the noise falls silent.", "Press as the needle rests at the center.",
		"Press as the stamp meets the line."][_point]


## Seconds from the still moment, `elapsed` into the step: below 0 before it.
func offset_at(elapsed: float) -> float:
	return elapsed - clampf(elapsed - _pause_at, 0.0, _pause) - _beat


func _process(delta: float) -> void:
	_hum.stream_paused = GameClock.paused
	super._process(delta)


func _step(_seconds: float) -> void:
	var offset: float = offset_at(_time * _speed)
	if _point == 0:
		_hum.volume_linear = db_to_linear(-24.0) * clampf(absf(offset), 0.0, 1.0)
	if offset >= LATE:
		# A missed step is a started round: leaving must not draw it again.
		touched = true
		_point_done(0)


func _press_play() -> void:
	if _time < ARM_S:
		return
	touched = true
	_point_done(FixedPoints.read_score(offset_at((_time + _press_lag()) * _speed), _sweet * 1.8))


func _finish(with_score: int) -> void:
	_hum.stop()
	super._finish(with_score)


func _draw_scale() -> void:
	if _stage == Stage.IDLE:
		return
	var mid: Vector2 = _scale.size * 0.5
	var offset: float = offset_at(_time * _speed)
	var half: float = _sweet * 1.8
	var ink: Color = ScopeTheme.TEAL if absf(offset) <= half else (ScopeTheme.AMBER if absf(offset) < half * 3 else ScopeTheme.RED)
	_scale.draw_rect(Rect2(Vector2.ZERO, _scale.size), ScopeTheme.GLASS_DEEP)
	# A little enamel shade and a warm bulb above the dial.
	var lamp := Vector2(mid.x - 170, 12)
	_scale.draw_circle(lamp, 10, ScopeTheme.GOLD)
	_scale.draw_circle(lamp, 6, ScopeTheme.ENAMEL_TOP)
	_scale.draw_rect(Rect2(lamp - Vector2(19, 10), Vector2(38, 9)), ScopeTheme.TERRA)
	if _stage == Stage.SETTLE or _stage == Stage.RESULT:
		var value: int = _point_scores.back()
		_scale.draw_string(_scale.get_theme_default_font(), mid + Vector2(-150, 8), "%d of 100" % value, HORIZONTAL_ALIGNMENT_CENTER, 300, 28, ScopeTheme.INK)
		return
	if _point == 0:
		# The noise: tall bars far from the silence, a flat line at it.
		var loud: float = maxf(0.0, absf(offset) - half * 0.4) * 5.0
		for i: int in range(-18, 19):
			var size_y: float = 2 + loud * (3 + absi(i * 7) % 6)
			_scale.draw_rect(Rect2(mid.x + i * 14 - 3, mid.y - size_y, 6, size_y * 2), ink)
		_scale.draw_string(_scale.get_theme_default_font(), Vector2(mid.x - 60, 24), "SILENT" if absf(offset) <= half else "FADING" if offset < 0 else "RISING", HORIZONTAL_ALIGNMENT_CENTER, 120, 22, ink)
	elif _point == 1:
		var width: float = mid.x * 0.85 / BEAT_MAX
		var x: float = mid.x + signf(offset) * maxf(0, absf(offset) - half * 0.4) * width
		_scale.draw_rect(Rect2(mid.x - half * width, 29, half * width * 2, 92), Color(ScopeTheme.TEAL, 0.45))
		for i: int in range(-10, 11):
			var tick: float = mid.x + i * width * 0.1
			_scale.draw_line(Vector2(tick, 92), Vector2(tick, 106 if i % 5 else 118), ScopeTheme.INK_MUTED, 2)
		_scale.draw_line(Vector2(x, 34), Vector2(x, 112), ScopeTheme.INK, 4)
		_scale.draw_circle(Vector2(x, 38), 9, ink)
		_scale.draw_string(_scale.get_theme_default_font(), Vector2(mid.x + 70, 64), "STILL" if absf(offset) <= half else "EARLY" if offset < 0 else "LATE", 0, -1, 22, ink)
	else:
		var y: float = 84 + offset * 33
		_scale.draw_rect(Rect2(mid.x - 125, 84 - half * 33, 250, half * 66), ScopeTheme.TEAL)
		_scale.draw_rect(Rect2(mid.x - 12, y - 24, 24, 23), ScopeTheme.TERRA)
		_scale.draw_circle(Vector2(mid.x, y - 24), 15, ScopeTheme.TERRA)
		_scale.draw_rect(Rect2(mid.x - 50, y - 9, 100, 9), ScopeTheme.ENAMEL)
		_scale.draw_rect(Rect2(mid.x - 47, y - 3, 94, 4), ink)
