extends NearlySection
## A local stopwatch, like a draft on a number card. Only completed readings
## between the marks go into the shared book.
const RUN_IN := 14.0
const SPAN := 42.0
var job := PenhallowWindowJam.new()
var jar := -1
var elapsed := 0.0
var from_lid := false
var _drop_key: WeakRef


func _row() -> Dictionary:
	return GameState.side_state[job.id]


func _range() -> Dictionary:
	if _row().stage in ["cold", "warm"] and job.minutes_left(_row()) <= 0:
		return {"low": 0.0, "high": 1.0, "step": 1.0, "start": 1.0 if _row().stage == "warm" else 0.0}
	return {}


func _can() -> Dictionary:
	return _range()


func _add_keys() -> void:
	_key(job.line("lid"), set_level.bind(0.0))
	_key(job.line("mark"), set_level.bind(1.0))


func set_level(to: float) -> void:
	if jar < 0:
		if to != level:
			page._shell.note.text = ""
		super.set_level(to)


func drop(which: int) -> void:
	if jar >= 0:
		page._shell.note.text = job.line("running")
		return
	jar = which
	elapsed = 0.0
	from_lid = level == 0
	_drop_key = weakref(page._pressed_key) if is_instance_valid(page._pressed_key) else null
	page._shell.note.text = ""


## Accelerate from rest to the between-marks speed. The mean speed on the way
## to the first mark is half that speed.
static func approach(duration: float) -> float:
	return 2.0 * RUN_IN * duration / SPAN


func _process(delta: float) -> void:
	if jar < 0:
		# The bath has done its work while the page was open.
		if _keys.visible == _can().is_empty():
			_shown_stage = "-"
			_look()
		return
	var row := _row()
	if row.stage != ("warm" if jar >= 3 else "cold") or row.found & (1 << jar):
		jar = -1
		_paper.queue_redraw()
		return
	elapsed += delta
	_paper.queue_redraw()
	var full := PenhallowWindowJam.duration(jar % 3, jar >= 3)
	if elapsed < approach(full) + full:
		return
	var finished := jar
	jar = -1
	var key: Button = _drop_key.get_ref() as Button if _drop_key != null else null
	_drop_key = null
	if from_lid:
		page._shell.note.text = job.line("too_soon")
		ScopeTheme.key_verdict(key, false)
	else:
		page._press_key(key, page._send.bind(&"side_read", finished))


func _picture() -> void:
	var row := _row()
	var warm: bool = row.stage in ["warm", "recipe", "pouring"]
	for i: int in 3:
		var x := 55.0 + 110 * i
		var at := i + (3 if warm else 0)
		var fruit := P.CORAL if i != 1 else PaperTheme.LILAC.darkened(0.32)
		_write(Vector2(x, 19), job.line(PenhallowWindowJam.JARS[i]), PaperTheme.INK, 16)
		_glass(Rect2(x - 30, 29, 60, 77), P.TEAL_DARK, 17)
		_glass(Rect2(x - 27, 32, 54, 71), fruit, 14)
		_bar(Vector2(x - 21, 30), Vector2(x + 21, 30), P.WOOD_DARK, 10)
		for y: float in [38.0 + RUN_IN, 38.0 + RUN_IN + SPAN]:
			_bar(Vector2(x - 28, y), Vector2(x + 28, y), P.CREAM, 3)
		if not _range().is_empty():
			var start := Vector2(x - 29, 38.0 + RUN_IN * level)
			_paper.draw_circle(start, 7, PaperTheme.INK)
			_paper.draw_circle(start, 4, P.GOLD)
		var done: bool = row.stage == "pouring" or (row.found & (1 << at)) != 0
		var duration := PenhallowWindowJam.duration(i, warm)
		var watch := duration if done else 0.0
		var distance := RUN_IN + SPAN if done else 0.0
		if jar == at:
			var entry := approach(duration)
			watch = elapsed if from_lid else maxf(0, elapsed - entry)
			distance = RUN_IN * pow(elapsed / entry, 2) if elapsed < entry else RUN_IN + SPAN * (elapsed - entry) / duration
		var bead := Vector2(x, 38 + distance)
		_paper.draw_circle(bead, 7, PaperTheme.INK)
		_paper.draw_circle(bead, 5, Color.WHITE)
		_write(Vector2(x, 123), job.line("plum" if i == 1 else "apricot"), PaperTheme.INK, 15)
		if done or jar == at:
			_write(Vector2(x, 142), job.line("time_of", {"n": SP811.number(watch, 1 if jar == at else 0)}), PaperTheme.TEAL_INK, 15)


func _glass(where: Rect2, color: Color, corner: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(corner)
	_paper.draw_style_box(box, where)
