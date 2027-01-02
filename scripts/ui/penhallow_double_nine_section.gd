extends NearlySection
## The two pitches, lamps and counters all follow the same crossings. At a match
## keep the completed counts in view through the response window or until verified.
const LIT := 0.17
var job := PenhallowDoubleNine.new()
var sounds: Array[AudioStreamPlayer] = []
var last: Array[int] = [-1, -1]


func _row() -> Dictionary:
	return GameState.side_state[job.id]


func _add_keys() -> void:
	for pitch: float in [0.88, 1.18]:
		var click := AudioStreamPlayer.new()
		click.stream = preload("res://assets/sounds/umbra_tick.wav")
		click.volume_db = -18.0
		click.pitch_scale = pitch
		add_child(click)
		sounds.append(click)


func _can() -> Dictionary:
	return {}


func _process(_delta: float) -> void:
	var row := _row()
	if row.stage not in ["watch", "check"]:
		return
	for i: int in 2:
		var tick := PenhallowDoubleNine.ticks(PenhallowDoubleNine.seconds(row), i == 1, row.stage == "check")
		var count := floori(tick)
		if count != last[i]:
			if fmod(tick, 1.0) < LIT:
				sounds[i].play()
			last[i] = count
	_paper.queue_redraw()


func _picture() -> void:
	var row := _row()
	var fixed: bool = row.stage in ["check", "together"]
	var p: Dictionary = PenhallowDoubleNine.tune().pendulums
	var time: float = 0.0 if row.stage == "" else p.hall
	if row.stage in ["watch", "check"]:
		time = PenhallowDoubleNine.seconds(row)
	var lap := fmod(time, p.hall)
	var matched: bool = time >= p.hall and (fixed or lap <= p.tap_seconds)
	for i: int in 2:
		var tick := PenhallowDoubleNine.ticks(time, i == 1, fixed)
		var count := floori(PenhallowDoubleNine.ticks(p.hall if matched else lap, i == 1, fixed))
		var x := 83.0 + i * 164.0
		var center := Vector2(x, 45)
		_write(Vector2(x, 20), job.line("hall" if i == 0 else "dining"), PaperTheme.INK, 16)
		_bar(center, Vector2(x, 106), P.WOOD_DARK, 42)
		_bar(center, Vector2(x, 106), P.WOOD, 35)
		var angle := 0.0 if GameSettings.reduced_effects() else sin(tick * PI) * 0.46
		var bob := center + Vector2.DOWN.rotated(angle) * 57 * PenhallowDoubleNine.bob_length(i == 1, fixed)
		_bar(center, bob + Vector2.DOWN * 12, P.CREAM, 4)
		_paper.draw_circle(bob, 10, P.GOLD, true, -1, true)
		_paper.draw_circle(center, 22, P.WOOD_DARK, true, -1, true)
		_paper.draw_circle(center, 19, P.CREAM, true, -1, true)
		_bar(center + Vector2.LEFT * 11, center, PaperTheme.INK, 3)
		_bar(center, center + Vector2.UP.rotated(tick * TAU / 3600.0) * 14, PaperTheme.INK, 3)
		_bar(center, center + Vector2.UP.rotated(tick * TAU / 60.0) * 16, P.TEAL_DARK, 2)
		var lamp := center + Vector2(34, 0)
		_paper.draw_circle(lamp, 11, P.WOOD_DARK)
		_paper.draw_circle(lamp, 8, P.GOLD if fmod(tick, 1.0) < LIT else P.TEAL_DARK)
		_write(Vector2(x, 144), job.line("one" if count == 1 else "ticks", {"n": SP811.integer(count)}), PaperTheme.INK, 17)
	if matched:
		_bar(Vector2(144, 78), Vector2(156, 92), P.TEAL_DARK, 6)
		_bar(Vector2(156, 92), Vector2(182, 60), P.TEAL_DARK, 6)
