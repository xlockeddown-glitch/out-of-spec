extends "res://scripts/ui/lake_job_section.gd"
## Odile's tub, the jug under its spout and the three floats. Once one is thrown: the lake.

const Q := preload("res://scripts/quest/lake_overflow_quest.gd")
const TUB := Vector2(-42, 2)
const JUG := Vector2(72, 28)
const LITER_PX := 15.0


func _draw() -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	draw_set_transform(size * 0.5)
	if row.stage == "lit" or (row.stage == "cast" and row.found & Q.HINT):
		_lake(int(row.value) if row.stage == "lit" else int(row.value) - Q.THROW, row.stage != "lit")
	elif row.stage in ["", "cast"]:
		_ready_to_throw()
	else:
		_overflow(row)


func _overflow(row: Dictionary) -> void:
	var held: bool = bool(row.found & Q.HELD)
	var index: int = Q.selected(row.found)
	var full: bool = bool(row.found & Q.BRIM)
	_oval(Vector2(-4, 46), Vector2(112, 14), SHADE, 0.0)
	# The far rim, the water inside, then the front wall.
	_oval(TUB + Vector2(0, -34), Vector2(58, 15), PaperTheme.TEAL_INK.darkened(0.1))
	var down: float = 0.0 if full or held else 5.0
	_oval(TUB + Vector2(0, -32 + down), Vector2(52 - down * 0.6, 11.5 - down * 0.5), WATER, 0.0)
	if index >= 0 and held:
		_float(index, TUB + Vector2(0, -28), 0.82)
		_oval(TUB + Vector2(0, -28), Vector2(40, 9), Color(WATER, 0.62), 0.0)
	elif index >= 0:
		_float(index, TUB + Vector2(0, -44), 1.0)
		draw_arc(TUB + Vector2(0, -32), 34, 0.15, PI - 0.15, 20, Color.WHITE, 2.0, true)
	var wall := PackedVector2Array()
	for i: int in 17:
		wall.append(TUB + Vector2(0, -34) + Vector2.from_angle(PI * i / 16.0) * Vector2(58, 15))
	for i: int in 17:
		wall.append(TUB + Vector2(0, 38) + Vector2.from_angle(PI - PI * i / 16.0) * Vector2(44, 11))
	_shape(wall, PaperTheme.MINT.darkened(0.22))
	for y: float in [-8.0, 24.0]:
		var wide: float = lerpf(56, 46, (y + 20) / 60.0)
		_bend(TUB + Vector2(-wide, y - 6), TUB + Vector2(0, y + 18), TUB + Vector2(wide, y - 6), BRASS, 4.0)
	# The spout is a notch in the rim. Whatever the float pushes out goes this way.
	_bend(TUB + Vector2(54, -27), TUB + Vector2(74, -28), TUB + Vector2(84, -18), PaperTheme.INK, 11.0)
	_bend(TUB + Vector2(54, -27), TUB + Vector2(74, -28), TUB + Vector2(83, -19), BRASS, 7.0)
	_jug(Q.jug(index, full) if held else maxf(-row.value, 0.0) if index < 0 else 0.0, held)
	for i: int in Q.FLOATS.size():
		if i != index:
			_float(i, Vector2(-78 + 74 * i, 72), 0.72)
			if row.found & (1 << i):
				_tick(Vector2(-54 + 74 * i, 62))


func _jug(liters: float, pouring: bool) -> void:
	var glass := PackedVector2Array([JUG + Vector2(-25, -48), JUG + Vector2(25, -48), JUG + Vector2(22, 14), JUG + Vector2(16, 20),
		JUG + Vector2(-16, 20), JUG + Vector2(-22, 14)])
	_bend(JUG + Vector2(22, -36), JUG + Vector2(48, -18), JUG + Vector2(20, 4), PaperTheme.INK, 7.0)
	_bend(JUG + Vector2(22, -36), JUG + Vector2(48, -18), JUG + Vector2(20, 4), Color.WHITE, 3.5)
	_shape(glass, Color(Color.WHITE, 0.85), 0.0)
	if liters > 0.0:
		var top: float = 18 - liters * LITER_PX
		var wide: float = lerpf(21.0, 24.0, clampf(liters / 4.0, 0.0, 1.0))
		_shape(PackedVector2Array([JUG + Vector2(-wide, top), JUG + Vector2(wide, top), JUG + Vector2(20, 13), JUG + Vector2(15, 18),
			JUG + Vector2(-15, 18), JUG + Vector2(-20, 13)]), WATER, 0.0)
		_oval(JUG + Vector2(0, top), Vector2(wide, 3.5), WATER.lightened(0.35), 0.0)
	if pouring:
		draw_line(JUG + Vector2(-29, -46), JUG + Vector2(-16, 18 - liters * LITER_PX), WATER, 5.0, true)
	for half: int in range(1, 9):
		draw_line(JUG + Vector2(21, 18 - half * LITER_PX * 0.5), JUG + Vector2(12 if half % 2 else 5, 18 - half * LITER_PX * 0.5), PaperTheme.INK, 1.5, true)
	glass.append(glass[0])
	draw_polyline(glass, PaperTheme.INK, 2.0, true)


## The same three shapes as on the beach: a smooth one, a small one and the lumpy waterlogged one.
func _float(index: int, at: Vector2, big: float) -> void:
	var half: Vector2 = [Vector2(27, 17), Vector2(23, 14), Vector2(32, 19)][index] * big
	var tint: Color = LakeJobProps.FLOAT_COLORS[index]
	_oval(at, half, tint)
	_oval(at + Vector2(-half.x * 0.25, -half.y * 0.42), half * Vector2(0.42, 0.22), tint.lightened(0.4), 0.0)
	for side: float in [-0.42, 0.42]:
		_bend(at + Vector2(half.x * side, -half.y * 0.88), at + Vector2(half.x * side * 1.5, 0), at + Vector2(half.x * side, half.y * 0.88), PAPER, 3.0 * big)
	draw_arc(at + Vector2(half.x + 4 * big, 0), 5 * big, 0, TAU, 14, BRASS.darkened(0.25), 3.0 * big, true)
	if index == 2:
		for drop: float in [-0.5, 0.1, 0.55]:
			_oval(at + Vector2(half.x * drop, half.y * 1.25), Vector2(2.5, 4) * big, WATER.darkened(0.2), 0.0)


func _lantern(at: Vector2, lit: bool) -> void:
	if lit:
		draw_circle(at, 30, Color(FLAME, 0.25), true, -1, true)
	draw_arc(at + Vector2(0, -17), 7, PI, TAU, 12, PaperTheme.INK, 3.0, true)
	_slab(Rect2(at - Vector2(11, 14), Vector2(22, 29)), FLAME if lit else PAPER, 7)
	_oval(at + Vector2(0, 3), Vector2(4, 7), Color.WHITE if lit else BRASS, 0.0)
	_slab(Rect2(at + Vector2(-14, -19), Vector2(28, 8)), BRASS, 4)
	_slab(Rect2(at + Vector2(-14, 11), Vector2(28, 8)), BRASS, 4)


## Three floats on the sand and the lamp and chain they have to hold up.
func _ready_to_throw() -> void:
	_oval(Vector2(0, 58), Vector2(106, 22), SHADE, 0.0)
	for i: int in 3:
		_float(i, Vector2(-74 + 74 * i, 50 if i != 1 else 62), 1.0)
	for i: int in 5:
		draw_arc(Vector2(24 + i * 10, -8 + absf(i - 2) * -3), 6, 0, TAU, 14, PaperTheme.INK, 3.0, true)
	_lantern(Vector2(0, -26), true)
	_text(Vector2(0, -66), SP811.number(float(Q.tune(Q.ID, "load_kg")), 1) + " kg")


func _lake(index: int, sunk: bool) -> void:
	_slab(Rect2(-112, -84, 224, 168), PaperTheme.LILAC.lightened(0.25) if sunk else PaperTheme.LILAC.darkened(0.45), 18, 0)
	var at := Vector2(-8, 26 if sunk else 2)
	_float(index, at, 1.35)
	_lantern(at + Vector2(0, -40), true)
	var surface: float = -12.0 if sunk else 14.0
	var lake := PackedVector2Array()
	for i: int in 29:
		lake.append(Vector2(-112 + i * 8, surface + 3.0 * sin(i * 0.9)))
	lake.append_array([Vector2(112, 70), Vector2(98, 84), Vector2(-98, 84), Vector2(-112, 70)])
	_shape(lake, Color(WATER.darkened(0.12 if sunk else 0.35), 0.78), 0.0)
	draw_polyline(lake.slice(0, 29), Color.WHITE, 3.0, true)
	_bend(at + Vector2(44, 2), Vector2(70, surface + 20), Vector2(110, surface - 22), CARD.darkened(0.2), 4.0)
	if sunk:
		for bubble: Vector2 in [Vector2(-38, 12), Vector2(-48, -2), Vector2(30, 4)]:
			draw_arc(bubble, 4, 0, TAU, 12, Color.WHITE, 2.0, true)
	else:
		for i: int in 3:
			_oval(at + Vector2(0, 34 + i * 13), Vector2(28 - i * 7, 3), Color(FLAME, 0.7), 0.0)
		for star: Vector2 in [Vector2(-84, -62), Vector2(-52, -72), Vector2(52, -66), Vector2(86, -48)]:
			draw_circle(star, 2.2, Color.WHITE, true, -1, true)
