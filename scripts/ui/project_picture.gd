class_name ProjectPicture
extends Control
## A small painting of a station project's place for the project board's page (ProjectBoardUI): what is built is
## in color, and what is still to come is a pale outline.

var id: String = ""
var built: int = 0


func show_place(of: String, stage: int) -> void:
	id = of
	built = stage
	queue_redraw()


func _draw() -> void:
	clip_contents = true
	match id:
		StationProjects.LAMP_LINE:
			_cave()
		StationProjects.KETTLE_ROOM:
			_kettle()
		StationProjects.PICNIC_SPOT:
			_canyon()
		_:
			_river()
	draw_style_box(ScopeTheme.box(Color.TRANSPARENT, ScopeTheme.ENAMEL_LIP, 3, 8, 0), Rect2(Vector2.ZERO, size))


func _at(x: float, y: float) -> Vector2:
	return Vector2(x, y) * size


## A line of the place: full color once `stage` is finished, else dashes.
func _stroke(points: PackedVector2Array, tint: Color, wide: float, stage: int) -> void:
	if built >= stage:
		draw_polyline(points, tint.darkened(0.25), wide + 3.0, true)
		draw_polyline(points, tint, wide, true)
		for end: Vector2 in [points[0], points[-1]]:
			draw_circle(end, wide * 0.5, tint)
		return
	for i: int in points.size() - 1:
		draw_dashed_line(points[i], points[i + 1], ProjectPaints.TO_COME, 2.0, 7.0, false, true)


func _deck(x: float, up: float) -> Vector2:
	var t: float = x * 2.0 - 1.0
	return _at(x, 0.52 - (1.0 - t * t) * 0.13 - up)


func _arch(up: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i: int in 19:
		out.append(_deck(lerpf(0.1, 0.9, i / 18.0), up))
	return out


func _river() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), ProjectPaints.SKY)
	draw_circle(_at(0.82, 0.2), size.y * 0.11, ProjectPaints.SUN)
	draw_colored_polygon(PackedVector2Array([_at(0, 0.34), _at(0.2, 0.26), _at(0.42, 0.36), _at(0.7, 0.27), _at(1, 0.38), _at(1, 1), _at(0, 1)]), ProjectPaints.HILLS)
	draw_rect(Rect2(_at(0, 0.66), _at(1, 0.34)), ProjectPaints.RIVER)
	for i: int in 7:
		var x: float = 0.24 + fmod(i * 0.23, 0.5)
		draw_line(_at(x, 0.74 + i * 0.033), _at(x + 0.07, 0.74 + i * 0.033), ProjectPaints.RIPPLE, 3.0, true)
	for side: float in [0.0, 1.0]:
		var bank: PackedVector2Array = []
		for spot: Vector2 in [Vector2(0, 0.5), Vector2(0.13, 0.5), Vector2(0.18, 0.56), Vector2(0.2, 0.72), Vector2(0.15, 1.0), Vector2(0, 1.0)]:
			bank.append(_at(absf(side - spot.x), spot.y))
		draw_colored_polygon(bank, ProjectPaints.BANK)
	for x: float in [0.35, 0.65]:
		if built >= 1:
			for row: int in 4:
				for s: int in 2:
					draw_circle(_at(x - 0.018 + s * 0.036, 0.52 + row * 0.085), size.y * 0.058, FootbridgeLook.STONE[(row * 2 + s) % 5])
		else:
			_stroke(PackedVector2Array([_at(x - 0.04, 0.46), _at(x - 0.04, 0.84), _at(x + 0.04, 0.84), _at(x + 0.04, 0.46)]), Color.WHITE, 2.0, 1)
	_stroke(_arch(0.0), FootbridgeLook.LOG, 9.0, 2)
	for i: int in 5:
		var x: float = lerpf(0.1, 0.9, i / 4.0)
		_stroke(PackedVector2Array([_deck(x, 0.0), _deck(x, 0.2)]), FootbridgeLook.LOG, 6.0, 3)
	_stroke(_arch(0.05), FootbridgeLook.BOARD[0], 6.0, 3)
	_stroke(_arch(0.17), FootbridgeLook.BOARD[1], 4.0, 3)
	if built >= 3:
		for x: float in [0.1, 0.5, 0.9]:
			draw_circle(_deck(x, 0.235), size.y * 0.085, ProjectPaints.GLOW)
			draw_circle(_deck(x, 0.235), size.y * 0.05, FootbridgeLook.SQUASH)


func _cave() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), ProjectPaints.CAVE)
	for i: int in 8:
		var x: float = i / 7.0
		draw_colored_polygon(PackedVector2Array([_at(maxf(x - 0.07, 0.0), 0), _at(minf(x + 0.07, 1.0), 0), _at(minf(x + 0.01, 1.0), 0.13 + 0.07 * (i % 3)), _at(maxf(x - 0.01, 0.0), 0.13 + 0.07 * (i % 3))]), ProjectPaints.ICICLE)
	draw_colored_polygon(PackedVector2Array([_at(0, 0.78), _at(0.3, 0.74), _at(0.65, 0.78), _at(1, 0.74), _at(1, 1), _at(0, 1)]), ProjectPaints.SNOW)
	var hooks: Array[float] = [0.14, 0.38, 0.62, 0.86]
	for i: int in 3:
		var line: PackedVector2Array = []
		for s: int in 9:
			line.append(_at(lerpf(hooks[i], hooks[i + 1], s / 8.0), 0.36 + sin(PI * s / 8.0) * 0.13))
		_stroke(line, LampLineLook.CABLE, 4.0, 2)
	for x: float in hooks:
		_stroke(PackedVector2Array([_at(x, 0.8), _at(x, 0.32), _at(x + 0.012, 0.25), _at(x + 0.035, 0.23), _at(x + 0.055, 0.27)]), LampLineLook.POST, 7.0, 1)
		if built >= 1:
			draw_circle(_at(x, 0.81), size.y * 0.055, LampLineLook.FOOT[0])
		if built >= 3:
			draw_circle(_at(x + 0.055, 0.37), size.y * 0.17, ProjectPaints.GLOW)
			draw_circle(_at(x + 0.055, 0.35), size.y * 0.075, LampLineLook.SHADE)
			draw_circle(_at(x + 0.055, 0.395), size.y * 0.045, LampLineLook.WARM)
		else:
			draw_arc(_at(x + 0.055, 0.36), size.y * 0.07, 0, TAU, 14, ProjectPaints.TO_COME, 2.0, true)


## A filled shape of the place once `stage` is finished, else its outline in dashes.
func _solid(points: PackedVector2Array, tint: Color, stage: int) -> void:
	if built >= stage:
		_shape(self, points, tint, tint.darkened(0.3))
		return
	for i: int in points.size():
		draw_dashed_line(points[i], points[(i + 1) % points.size()], ProjectPaints.TO_COME, 2.0, 7.0, false, true)


func _kettle() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), ProjectPaints.SPACE)
	for i: int in 16:
		draw_circle(_at(fmod(i * 0.377 + 0.05, 1.0), fmod(i * 0.219 + 0.04, 0.5)), 1.5 + i % 3, ProjectPaints.STAR)
	draw_circle(_at(0.86, 0.2), size.y * 0.1, ProjectPaints.ROCK_FAR)
	draw_circle(_at(0.12, 0.32), size.y * 0.06, ProjectPaints.ROCK_FAR)
	draw_colored_polygon(_round(_at(0.5, 0.86), Vector2(0.44 * size.x, 0.17 * size.y)), ProjectPaints.FLOOR)
	# The wall behind, higher in the middle, then the bench in front of it.
	var wall: PackedVector2Array = [_at(0.14, 0.8)]
	for i: int in 13:
		var t: float = i / 12.0
		wall.append(_at(lerpf(0.14, 0.86, t), 0.56 - sin(PI * t) * 0.22))
	wall.append_array([_at(0.86, 0.8), _at(0.5, 0.74)])
	_solid(wall, KettleRoomLook.REED[0], 2)
	if built >= 2:
		for band: int in 3:
			var line: PackedVector2Array = []
			for i: int in 13:
				var t: float = i / 12.0
				line.append(_at(lerpf(0.15, 0.85, t), 0.62 + band * 0.055 - sin(PI * t) * (0.18 - band * 0.05)))
			draw_polyline(line, KettleRoomLook.REED[1], 3.0, true)
	_solid(_box(_at(0.7, 0.8), Vector2(0.13 * size.x, 0.035 * size.y)), FootbridgeLook.BOARD[0], 2)
	if built >= 2:
		for i: int in 3:
			_blob(self, _at(0.62 + i * 0.08, 0.72), Vector2(0.036 * size.x, 0.055 * size.y), KettleRoomLook.CUSHIONS[i], KettleRoomLook.CUSHIONS[i].darkened(0.3))
	_solid(_box(_at(0.34, 0.36), Vector2(0.018 * size.x, 0.2 * size.y)), KettleRoomLook.PIPE, 1)
	_solid(_round(_at(0.37, 0.72), Vector2(0.1 * size.x, 0.18 * size.y)), KettleRoomLook.PLASTER, 1)
	_solid(_round(_at(0.4, 0.5), Vector2(0.05 * size.x, 0.075 * size.y)), KettleRoomLook.KETTLE, 1)
	if built >= 3:
		draw_circle(_at(0.37, 0.75), size.y * 0.15, ProjectPaints.GLOW)
		for i: int in 3:
			draw_circle(_at(0.47 + i * 0.022, 0.4 - i * 0.085), size.y * (0.026 + i * 0.01), ProjectPaints.SHINE)
	if built >= 1:
		_blob(self, _at(0.37, 0.75), Vector2.ONE * size.y * 0.075, KettleRoomLook.FLAME if built >= 3 else KettleRoomLook.COLD, KettleRoomLook.BRASS.darkened(0.2))
	for i: int in 5:
		var spot: Vector2 = _at(0.5 + i * 0.07, 0.43 + i * i * 0.006)
		if built >= 3:
			draw_circle(spot, size.y * 0.06, ProjectPaints.GLOW)
			draw_circle(spot, size.y * 0.028, LampLineLook.WARM)
		else:
			draw_arc(spot, size.y * 0.026, 0, TAU, 12, ProjectPaints.TO_COME, 2.0, true)


func _canyon() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), ProjectPaints.CANYON_SKY)
	draw_circle(_at(0.2, 0.18), size.y * 0.09, ProjectPaints.SUN)
	for layer: int in 3:
		var y: float = 0.22 + layer * 0.14
		draw_colored_polygon(PackedVector2Array([_at(0, y), _at(0.16, y + 0.02), _at(0.22, y + 0.16), _at(0.42, y + 0.2), _at(0.62, y + 0.17), _at(0.72, y + 0.01), _at(1, y - 0.05), _at(1, 1), _at(0, 1)]), ProjectPaints.CANYON[layer])
	draw_colored_polygon(PackedVector2Array([_at(0, 0.76), _at(0.5, 0.71), _at(1, 0.76), _at(1, 1), _at(0, 1)]), ProjectPaints.SAND)
	for x: float in [0.27, 0.73]:
		_stroke(PackedVector2Array([_at(x, 0.84), _at(x, 0.3)]), PicnicSpotLook.POLE, 5.0, 2)
		var out: float = -0.12 if x < 0.5 else 0.12
		_stroke(PackedVector2Array([_at(x, 0.32), _at(x + out, 0.86)]), PicnicSpotLook.ROPE, 2.0, 2)
	for i: int in 8:
		var left: float = 0.23 + i * 0.0675
		var top: float = 0.28 + i * 0.0575
		_solid(PackedVector2Array([_at(top, 0.2), _at(top + 0.0575, 0.2), _at(left + 0.0675, 0.4), _at(left + 0.034, 0.445), _at(left, 0.4)]), PicnicSpotLook.CLOTH if i % 2 == 0 else PicnicSpotLook.CREAM, 2)
	_solid(_box(_at(0.5, 0.78), Vector2(0.03 * size.x, 0.1 * size.y)), FootbridgeLook.STONE[2], 1)
	_solid(_round(_at(0.5, 0.68), Vector2(0.15 * size.x, 0.045 * size.y)), PicnicSpotLook.TOP, 1)
	for i: int in 2:
		_solid(_round(_at(0.3 + i * 0.4, 0.84), Vector2(0.06 * size.x, 0.07 * size.y)), PicnicSpotLook.SEAT[i], 1)
	_solid(_box(_at(0.46, 0.6), Vector2(0.045 * size.x, 0.055 * size.y)), PicnicSpotLook.WEAVE[0], 3)
	_solid(_round(_at(0.57, 0.645), Vector2(0.045 * size.x, 0.028 * size.y)), PicnicSpotLook.FILLING, 3)


## A small picture of something a stage needs, on `on`, about 2 * `r` across.
static func icon(on: CanvasItem, item: String, mid: Vector2, r: float) -> void:
	var ink := ProjectPaints.INK
	match item:
		"stone":
			for rock: Array in [[-0.42, 0.34, 0.5, 2], [0.42, 0.38, 0.46, 0], [0.02, -0.2, 0.54, 3]]:
				_blob(on, mid + Vector2(rock[0], rock[1]) * r, Vector2(rock[2], rock[2] * 0.82) * r, FootbridgeLook.STONE[rock[3]], ink)
		"crystal_ore":
			for shard: Array in [[-0.45, 0.24, -22.0, 0], [0.45, 0.2, 24.0, 1], [0.0, 0.3, 0.0, 2]]:
				var turned := Transform2D(deg_to_rad(shard[2]), mid + Vector2(shard[0] * 0.7, 0.75) * r)
				var tall: float = (1.75 if shard[2] == 0.0 else 1.25) * r
				var wide: float = shard[1] * r
				_shape(on, turned * PackedVector2Array([Vector2(-wide, 0), Vector2(-wide, -tall * 0.68), Vector2(0, -tall), Vector2(wide, -tall * 0.68), Vector2(wide, 0)]), ProjectPaints.CRYSTAL[shard[3]], ink)
				on.draw_line(turned * Vector2(-wide * 0.3, -tall * 0.72), turned * Vector2(-wide * 0.3, -tall * 0.15), ProjectPaints.SHINE, r * 0.12, true)
			_blob(on, mid + Vector2(0, 0.74) * r, Vector2(0.86, 0.26) * r, ProjectPaints.ORE_ROCK, ink)
		"silk":
			_shape(on, _box(mid, Vector2(0.58, 0.62) * r), ProjectPaints.SILK, ink)
			for i: int in 4:
				var y: float = mid.y + (-0.42 + i * 0.28) * r
				on.draw_line(Vector2(mid.x - r * 0.52, y), Vector2(mid.x + r * 0.52, y + r * 0.1), ProjectPaints.SILK_LINE, r * 0.09, true)
			for end: float in [-0.72, 0.72]:
				_blob(on, mid + Vector2(0, end) * r, Vector2(0.84, 0.25) * r, ProjectPaints.SPOOL, ink)
		"ice_core":
			_shape(on, _box(mid, Vector2(0.42, 0.72) * r), ProjectPaints.ICE, ink)
			for y: float in [-0.25, 0.2]:
				on.draw_line(mid + Vector2(-0.38, y) * r, mid + Vector2(0.38, y) * r, ProjectPaints.ICE_LINE, r * 0.1, true)
			_blob(on, mid + Vector2(0, -0.72) * r, Vector2(0.46, 0.2) * r, ProjectPaints.ICE_TOP, ink)
		"biscuit_reed":
			for stalk: Array in [[-0.5, -14.0], [0.5, 14.0], [0.0, 0.0]]:
				var foot: Vector2 = mid + Vector2(stalk[0] * 0.3, 0.95) * r
				var tip: Vector2 = foot + Vector2(0, -1.75 * r).rotated(deg_to_rad(stalk[1]))
				on.draw_line(foot, tip, ProjectPaints.REED, r * 0.14, true)
				for i: int in 4:
					_blob(on, foot.lerp(tip, 0.55 + i * 0.15), Vector2(0.24, 0.19) * r, ProjectPaints.BISCUIT, ink)
		"dust_turnip":
			for leaf: float in [-32.0, 0.0, 32.0]:
				_leaf(on, mid + Vector2(0, -0.25) * r, leaf, r * 0.8)
			_shape(on, _round(mid + Vector2(0, 0.25) * r, Vector2(0.7, 0.6) * r, 0.22), ProjectPaints.TURNIP, ink)
			_blob(on, mid + Vector2(-0.24, 0.1) * r, Vector2(0.17, 0.12) * r, ProjectPaints.SHINE, Color.TRANSPARENT)
		"bubble_pods":
			_leaf(on, mid + Vector2(0.1, -0.35) * r, 40.0, r * 0.75)
			for pod: Array in [[-0.45, -0.15, 0.4], [0.42, 0.05, 0.42], [-0.1, 0.5, 0.46]]:
				_blob(on, mid + Vector2(pod[0], pod[1]) * r, Vector2(pod[2], pod[2]) * r, ProjectPaints.POD, ink)
				_blob(on, mid + Vector2(pod[0] - 0.12, pod[1] - 0.14) * r, Vector2(0.12, 0.1) * r, ProjectPaints.SHINE, Color.TRANSPARENT)
		"lensberry":
			_leaf(on, mid + Vector2(-0.05, -0.3) * r, -48.0, r * 0.7)
			_leaf(on, mid + Vector2(0.05, -0.3) * r, 42.0, r * 0.7)
			for berry: Array in [[-0.42, 0.02], [0.42, 0.02], [0.0, 0.5]]:
				_blob(on, mid + Vector2(berry[0], berry[1]) * r, Vector2(0.42, 0.42) * r, ProjectPaints.BERRY, ink)
				_blob(on, mid + Vector2(berry[0], berry[1]) * r, Vector2(0.2, 0.2) * r, ProjectPaints.BERRY_DARK, Color.TRANSPARENT)
				_blob(on, mid + Vector2(berry[0] - 0.14, berry[1] - 0.16) * r, Vector2(0.11, 0.09) * r, ProjectPaints.SHINE, Color.TRANSPARENT)
		"suncatch_squash":
			_leaf(on, mid + Vector2(0, -0.45) * r, 55.0, r * 0.65)
			on.draw_line(mid + Vector2(0, -0.35) * r, mid + Vector2(-0.08, -0.85) * r, ProjectPaints.STALK, r * 0.2, true)
			for lobe: Array in [[-0.5, 0.4], [0.5, 0.4], [0.0, 0.44]]:
				_blob(on, mid + Vector2(lobe[0], 0.2) * r, Vector2(lobe[1], 0.6) * r, ProjectPaints.SQUASH, ink)
			_blob(on, mid + Vector2(-0.12, -0.05) * r, Vector2(0.1, 0.2) * r, ProjectPaints.SHINE, Color.TRANSPARENT)


static func _round(mid: Vector2, half: Vector2, point: float = 0.0) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i: int in 24:
		var way := Vector2.from_angle(TAU * i / 24.0)
		out.append(mid + way * half + Vector2(0, maxf(way.y - 0.75, 0.0) * 4.0 * half.y * point))
	return out


static func _box(mid: Vector2, half: Vector2) -> PackedVector2Array:
	return PackedVector2Array([mid - half, mid + Vector2(half.x, -half.y), mid + half, mid + Vector2(-half.x, half.y)])


static func _shape(on: CanvasItem, points: PackedVector2Array, tint: Color, ink: Color) -> void:
	on.draw_colored_polygon(points, tint)
	if ink.a > 0.0:
		var around: PackedVector2Array = points.duplicate()
		around.append(points[0])
		on.draw_polyline(around, ink, 2.0, true)


static func _blob(on: CanvasItem, mid: Vector2, half: Vector2, tint: Color, ink: Color) -> void:
	_shape(on, _round(mid, half), tint, ink)


static func _leaf(on: CanvasItem, foot: Vector2, turn: float, tall: float) -> void:
	var turned := Transform2D(deg_to_rad(turn), foot)
	_shape(on, turned * PackedVector2Array([Vector2.ZERO, Vector2(-tall * 0.2, -tall * 0.4), Vector2(-tall * 0.13, -tall * 0.8), Vector2(0, -tall), Vector2(tall * 0.13, -tall * 0.8), Vector2(tall * 0.2, -tall * 0.4)]), ProjectPaints.LEAF, ProjectPaints.LEAF_EDGE)
