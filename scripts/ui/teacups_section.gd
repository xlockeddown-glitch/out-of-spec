extends NearlySection
## Bettina's shelf (slice 1265): the cups move as far as they do at the speed of the lever. When the quiet speed
## is found, the whole measurement is drawn as a curve.

const CUPS: Array[float] = [70.0, 130.0, 190.0]
## Pixels for one mm.
const BIG: float = 2.6

var _time: float = 0.0
var _turn: float = 0.0


func _row() -> Dictionary:
	return TeacupsQuest.row_of(GameState, TeacupsQuest.ID)


func _range() -> Dictionary:
	if not _row().stage in ["sweep", "night"]:
		return {}
	var start: float = TeacupsQuest.speed_of(_row())
	return {"low": float(TeacupsQuest.tune("fan/low")), "high": float(TeacupsQuest.tune("fan/high")), "step": float(TeacupsQuest.tune("fan/step")), "start": maxf(start, TeacupsQuest.tune("fan/low"))}


func _caption() -> String:
	return TeacupsQuest.line("speed", {"n": TeacupsQuest.n(level)})


func _process(delta: float) -> void:
	if _range().is_empty() or GameSettings.reduced_effects():
		return
	# Slowed down to a fifth, so that the eye can follow it and nothing flashes.
	_time += delta * level / 60.0 * TAU / 2.5
	_turn += delta * level / 60.0 * TAU / 5.0
	_paper.queue_redraw()


func _picture() -> void:
	if _row().stage in ["why", "hang", "quiet"]:
		_draw_curve()
		return
	var far: float = 0.0 if _range().is_empty() else TeacupsQuest.shake(level) * BIG
	var off: float = sin(_time) * far
	_bar(Vector2(34, 104), Vector2(226, 104), P.WOOD_DARK, 7)
	for foot: float in [50.0, 210.0]:
		_bar(Vector2(foot, 106), Vector2(foot, 134), P.WOOD_DARK, 6)
	for nth: int in CUPS.size():
		var at := Vector2(CUPS[nth], 99)
		if far > 0:  # A pale cup at both ends of the swing, so it can be seen without motion too.
			for side: float in [-far, far]:
				_cup(at + Vector2(side, 0), Color([P.CORAL, P.GOLD, P.TEAL][nth], 0.25), 1.5)
		_cup(at + Vector2(off, 0), [P.CORAL, P.GOLD, P.TEAL][nth], 1.5)
	var hub := Vector2(282, 66)
	_paper.draw_circle(hub, 38, P.WOOD, true, -1, true)
	_paper.draw_circle(hub, 32, P.CREAM, true, -1, true)
	for blade: int in 4:
		var way := Vector2.from_angle(_turn + blade * PI / 2)
		_paper.draw_colored_polygon(PackedVector2Array([hub, hub + way.rotated(-0.35) * 28, hub + way * 31, hub + way.rotated(0.2) * 27]), P.TEAL_DARK)
	_paper.draw_circle(hub, 6, P.WOOD_DARK, true, -1, true)
	if far > 0:
		_write(Vector2(130, 32), TeacupsQuest.line("moves", {"mm": SP811.number(TeacupsQuest.shake(level), 1)}), PaperTheme.RUST_INK, 18)


func _draw_curve() -> void:
	var low: float = TeacupsQuest.tune("fan/low")
	var high: float = TeacupsQuest.tune("fan/high")
	var most: float = TeacupsQuest.shake(TeacupsQuest.tune("fan/own"))
	var put := func(speed: float) -> Vector2:
		return Vector2(remap(speed, low, high, 24, _paper.size.x - 24), remap(TeacupsQuest.shake(speed), 0, most, 120, 24))
	_paper.draw_line(Vector2(18, 120), Vector2(_paper.size.x - 18, 120), P.WOOD_DARK, 3, true)
	var line := PackedVector2Array()
	for speed: int in range(int(low), int(high) + 1, 3):
		line.append(put.call(speed))
	_paper.draw_polyline(line, P.CORAL, 4, true)
	for speed: float in [low, float(TeacupsQuest.tune("fan/own")), TeacupsQuest.night_speed(_row())]:
		var at: Vector2 = put.call(speed)
		_paper.draw_circle(at, 6, P.TEAL_DARK, true, -1, true)
		_write(Vector2(at.x, 140), TeacupsQuest.n(speed), PaperTheme.INK, 15)
	_write(put.call(float(TeacupsQuest.tune("fan/own"))) + Vector2(44, 12), TeacupsQuest.line("most", {"mm": SP811.number(most, 1)}), PaperTheme.RUST_INK, 15)
