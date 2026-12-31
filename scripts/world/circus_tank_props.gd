class_name CircusTankProps
extends RefCounted
## What stands in the circus tank (slice 1030), drawn with RoundKit: the riveted steel round the
## bottom, the striped canvas over it, the sawdust ring and the Tollivers' things behind the net.
## Angles are in degrees from +X towards +Z, so 180 is the door's side and 270 is behind the net.

const RED := CatchStage.RED
const TEAL := CatchStage.TEAL
const GOLD := CatchStage.GOLD
const WOOD := CatchStage.WOOD
const STEEL := CatchStage.STEEL
const CREAM := CatchStage.CANVAS
const RUST := Color("#a8765a")
const DUST := Color("#d9a562")
const PLUM := Color("#5a3550")
const INK := Color("#3b2a30")

const WALL_R: float = 9.35
const CURB_R: float = 8.85
const STEEL_M: float = 3.0
const EAVES_M: float = 10.6
const TOP_M: float = 14.6
## The walls in the usual view, and the piece that would stand in its way.
const BACK := Vector2(158, 315)
const EAST := Vector2(315, 349)
const DOOR_DEG: float = 166.0


static func on_ring(deg: float, radius: float, high: float = 0.0) -> Vector3:
	return Vector3(cos(deg_to_rad(deg)) * radius, high, sin(deg_to_rad(deg)) * radius)


## Turned so that what faces +Z faces the middle of the ring.
static func inward(deg: float) -> Vector3:
	var way: Vector3 = -on_ring(deg, 1.0)
	return Vector3(0, rad_to_deg(atan2(way.x, way.z)), 0)


static func _arc(span: Vector2, step: float) -> Array[float]:
	var out: Array[float] = []
	var count: int = roundi((span.y - span.x) / step)
	for i: int in count + 1:
		out.append(lerpf(span.x, span.y, float(i) / count))
	return out


## Levels of (radius, height) round part of the ring, one tint for each piece across.
static func _sheet(kit: RoundKit, span: Vector2, step: float, line: Array[Vector2], tints: Array[Color], belly: float = 0.0) -> void:
	var degs: Array[float] = _arc(span, step)
	var rows: Array[PackedVector3Array] = []
	for level: Vector2 in line:
		var row := PackedVector3Array()
		for i: int in degs.size():
			row.append(on_ring(degs[i], level.x + (belly if i % 2 == 1 else 0.0), level.y))
		rows.append(row)
	var across: Array[Color] = []
	for i: int in degs.size() - 1:
		across.append(tints[i % tints.size()])
	kit.skin(rows, across, false, RoundKit.MATTE, false, true, true)


static func walls(kit: RoundKit, span: Vector2) -> void:
	# Old steel: plates of slightly different age, seams, bands and rivets.
	_sheet(kit, span, 4.0, [Vector2(WALL_R, 0), Vector2(WALL_R, STEEL_M * 0.5), Vector2(WALL_R, STEEL_M)] as Array[Vector2],
		[STEEL, STEEL, STEEL.lightened(0.07), STEEL.lightened(0.07), RUST.lerp(STEEL, 0.55), RUST.lerp(STEEL, 0.55), STEEL.darkened(0.06), STEEL.darkened(0.06)] as Array[Color])
	for high: float in [0.12, 1.55, STEEL_M]:
		var band: Array[Vector3] = []
		for deg: float in _arc(span, 3.0):
			band.append(on_ring(deg, WALL_R - 0.05, high))
		kit.tube(band, 0.09 if high != 1.55 else 0.05, STEEL.darkened(0.18), 6)
	for deg: float in _arc(span, 4.0):
		for high: float in [0.36, 1.32, 1.78, 2.72]:
			kit.ball(Vector3.ONE * 0.09, STEEL.lightened(0.18), on_ring(deg, WALL_R - 0.03, high), Vector3.ZERO, 6)
	# Canvas from the steel to the eaves, then in to the king pole.
	var stripes: Array[Color] = [RED, RED, CREAM, CREAM]
	_sheet(kit, span, 2.6, [Vector2(WALL_R + 0.1, STEEL_M), Vector2(WALL_R + 0.24, STEEL_M + 2.4), Vector2(WALL_R + 0.24, EAVES_M - 2.4), Vector2(WALL_R, EAVES_M)] as Array[Vector2], stripes, 0.12)
	_sheet(kit, span, 2.6, [Vector2(WALL_R, EAVES_M), Vector2(WALL_R * 0.62, EAVES_M + 1.7), Vector2(WALL_R * 0.3, EAVES_M + 3.1), Vector2(0.4, TOP_M)] as Array[Vector2], stripes)
	# A scalloped edge hides where the canvas is laced to the steel.
	var i: int = 0
	for deg: float in _arc(span, 5.2):
		var tint: Color = GOLD if i % 2 == 0 else TEAL
		kit.ball(Vector3(0.84, 0.62, 0.10), tint, on_ring(deg, WALL_R - 0.10, STEEL_M - 0.06), inward(deg), 10)
		kit.ball(Vector3.ONE * 0.12, CREAM, on_ring(deg, WALL_R - 0.17, STEEL_M - 0.34), Vector3.ZERO, 8)
		i += 1
	var rope: Array[Vector3] = []
	for deg: float in _arc(span, 3.0):
		rope.append(on_ring(deg, WALL_R - 0.16, STEEL_M + 0.18))
	kit.tube(rope, 0.06, CREAM, 6)
	# Poles behind the canvas seams, and lights hung between them.
	var poles: Array[float] = _arc(span, 17.0)
	for deg: float in poles:
		kit.rod(on_ring(deg, WALL_R - 0.12, STEEL_M), on_ring(deg, WALL_R - 0.12, EAVES_M), 0.075, WOOD, 8)
		kit.ball(Vector3.ONE * 0.24, GOLD, on_ring(deg, WALL_R - 0.14, 5.4), Vector3.ZERO, 10)
	for n: int in poles.size() - 1:
		var wire: Array[Vector3] = []
		for s: int in 9:
			var k: float = s / 8.0
			var at: Vector3 = on_ring(lerpf(poles[n], poles[n + 1], k), WALL_R - 0.24, 5.35 - sin(k * PI) * 0.62)
			wire.append(at)
			if s % 2 == 1:
				kit.can(0.05, 0.035, 0.09, INK, at + Vector3.DOWN * 0.07, Vector3.ZERO, 6)
				kit.ball(Vector3(0.17, 0.20, 0.17), Color("#ffe3a0"), at + Vector3.DOWN * 0.15, Vector3.ZERO, 8, RoundKit.GLOW)
		kit.tube(wire, 0.018, INK, 4)


## Sawdust raked in circles, a little higher where nobody walks, and the painted curb round it.
static func ring(kit: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	var rakes: int = 44
	for i: int in rakes + 1:
		var r: float = maxf(WALL_R * float(i) / rakes, 0.002)
		var row := PackedVector3Array()
		for j: int in 73:
			var a: float = TAU * j / 72.0
			var wave: float = sin(a * 5.0 + r * 1.3) * 0.5 + sin(a * 3.0 - r * 2.1) * 0.5
			row.append(Vector3(cos(a) * r, 0.018 * (i % 2) + 0.022 * wave - 0.018 + 0.10 * smoothstep(8.35, 8.9, r), sin(a) * r))
		rows.append(row)
		var worn: float = smoothstep(1.6, 5.2, r) * (1.0 - smoothstep(6.6, 8.6, r))
		tints.append(DUST.lightened(0.13 * worn).darkened(0.05 * (i % 2) + 0.05 * (1.0 - worn)))
	tints.pop_back()
	kit.skin(rows, tints, false, RoundKit.MATTE, false, true)
	var blocks: int = 48
	for i: int in blocks:
		var deg: float = (i + 0.5) * 360.0 / blocks
		if absf(angle_difference(deg_to_rad(deg), deg_to_rad(DOOR_DEG))) < deg_to_rad(8.5):
			continue
		var tint: Color = RED if i % 2 == 0 else CREAM
		kit.box(Vector3(1.13, 0.34, 0.42), tint, on_ring(deg, CURB_R, 0.17), inward(deg), 0.06, 0.06)
		kit.box(Vector3(1.15, 0.09, 0.50), GOLD, on_ring(deg, CURB_R, 0.37), inward(deg), 0.06, 0.035)
	# Curls of shavings swept against the curb.
	for i: int in 90:
		var deg: float = i * 137.508
		var r: float = 8.45 - fposmod(i * 0.618, 1.0) * 0.55
		kit.ball(Vector3(0.13, 0.05, 0.08), DUST.lightened(0.10 + 0.12 * (i % 3)), on_ring(deg, r, 0.045 + 0.05 * smoothstep(8.35, 8.9, r)), Vector3(0, i * 47.0, 0), 6)


## The tank's own round hatch, with a rug in front.
static func door(kit: RoundKit) -> void:
	kit.ring(1.12, 0.17, STEEL.lightened(0.10), Vector3(0, 1.24, 0), Vector3(90, 0, 0), 32)
	kit.can(1.06, 1.06, 0.12, TEAL, Vector3(0, 1.24, -0.10), Vector3(90, 0, 0), 32)
	kit.ring(0.80, 0.045, TEAL.lightened(0.16), Vector3(0, 1.24, 0.05), Vector3(90, 0, 0), 28)
	kit.ring(0.34, 0.05, GOLD, Vector3(0, 1.24, 0.20), Vector3(90, 0, 0), 24)
	for i: int in 3:
		var spoke := Vector3(cos(TAU * i / 3.0), sin(TAU * i / 3.0), 0) * 0.34
		kit.rod(Vector3(0, 1.24, 0.20), Vector3(0, 1.24, 0.20) + spoke, 0.032, GOLD, 8)
	kit.ball(Vector3.ONE * 0.16, RED, Vector3(0, 1.24, 0.23))
	for i: int in 14:
		var way := Vector3(cos(TAU * i / 14.0), sin(TAU * i / 14.0), 0)
		kit.ball(Vector3.ONE * 0.10, STEEL.lightened(0.3), Vector3(0, 1.24, 0.15) + way * 1.12, Vector3.ZERO, 8)
	for side: float in [-1.0, 1.0]:  # Curtains tied back on both sides.
		for fold: int in 4:
			kit.tube([Vector3(side * (0.55 + fold * 0.24), 2.86, 0.12), Vector3(side * (1.18 + fold * 0.10), 1.9, 0.24), Vector3(side * (1.42 + fold * 0.05), 1.2, 0.20), Vector3(side * (1.24 + fold * 0.14), 0.12, 0.16)] as Array[Vector3], 0.14, RED if fold % 2 == 0 else RED.darkened(0.10), 8)
		kit.ring(0.24, 0.05, GOLD, Vector3(side * 1.50, 1.2, 0.20), Vector3(0, 0, side * 14.0), 16)
	kit.rod(Vector3(-1.75, 2.90, 0.12), Vector3(1.75, 2.90, 0.12), 0.06, GOLD, 10)
	kit.box(Vector3(1.5, 0.05, 1.1), PLUM, Vector3(0, 0.04, 1.0), Vector3.ZERO, 0.5, 0.02)
	kit.box(Vector3(1.16, 0.05, 0.78), GOLD, Vector3(0, 0.055, 1.0), Vector3.ZERO, 0.36, 0.02)


static func trunk(kit: RoundKit, tint: Color, size: Vector3) -> void:
	kit.box(size * Vector3(1, 0.68, 1), tint, Vector3.UP * size.y * 0.34, Vector3.ZERO, 0.06, 0.05)
	kit.box(Vector3(size.x * 1.02, size.y * 0.34, size.z * 1.02), tint.lightened(0.08), Vector3.UP * size.y * 0.84, Vector3.ZERO, 0.07, 0.12)
	for x: float in [-0.32, 0.32]:
		kit.box(Vector3(0.10, size.y * 1.03, size.z * 1.05), WOOD, Vector3(x * size.x, size.y * 0.51, 0), Vector3.ZERO, 0.03, 0.03)
	kit.box(Vector3(0.18, 0.16, 0.05), GOLD, Vector3(0, size.y * 0.68, size.z * 0.52), Vector3.ZERO, 0.03, 0.02)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.ball(Vector3.ONE * 0.12, GOLD, Vector3(x * size.x * 0.48, size.y * 0.07, z * size.z * 0.48), Vector3.ZERO, 8)


## A rail of costumes on wheels.
static func rail(kit: RoundKit) -> void:
	for x: float in [-1.2, 1.2]:
		kit.rod(Vector3(x, 0.12, 0), Vector3(x, 1.95, 0), 0.035, GOLD, 10)
		kit.rod(Vector3(x, 0.16, -0.32), Vector3(x, 0.16, 0.32), 0.035, GOLD, 8)
		for z: float in [-0.32, 0.32]:
			kit.ball(Vector3(0.09, 0.16, 0.16), INK, Vector3(x, 0.08, z))
	kit.rod(Vector3(-1.2, 1.95, 0), Vector3(1.2, 1.95, 0), 0.035, GOLD, 10)
	var tints: Array[Color] = [RED, TEAL, CREAM, PLUM, GOLD, RED, TEAL]
	for i: int in tints.size():
		var x: float = -0.93 + i * 0.31
		var tint: Color = tints[i]
		var long: float = 0.98 + 0.14 * ((i * 5) % 3)
		kit.lathe([Vector2(0.17, -long), Vector2(0.18, -long + 0.05), Vector2(0.12, -long * 0.5), Vector2(0.15, -0.24), Vector2(0.13, -0.13), Vector2(0.03, -0.08)] as Array[Vector2],
			[tint.darkened(0.12), tint, tint, tint, tint.lightened(0.05)] as Array[Color], Vector3(x, 1.90, 0), Vector3.ZERO, 12)
		for side: float in [-1.0, 1.0]:
			kit.tube([Vector3(x, 1.76, side * 0.10), Vector3(x, 1.62, side * 0.22), Vector3(x, 1.30, side * 0.25)] as Array[Vector3], 0.055, tint.lightened(0.04), 8)
		kit.ring(0.128, 0.022, GOLD if tint != GOLD else RED, Vector3(x, 1.90 - long * 0.5, 0), Vector3.ZERO, 12)


## A mirror with bulbs round it, on a small table.
static func mirror(kit: RoundKit) -> void:
	kit.box(Vector3(1.4, 0.08, 0.6), WOOD, Vector3(0, 0.76, 0), Vector3.ZERO, 0.10, 0.03)
	for x: float in [-0.58, 0.58]:
		for z: float in [-0.2, 0.2]:
			kit.rod(Vector3(x, 0, z), Vector3(x * 0.96, 0.74, z), 0.045, WOOD.darkened(0.1), 8)
	kit.box(Vector3(1.14, 1.0, 0.09), GOLD, Vector3(0, 1.36, -0.2), Vector3.ZERO, 0.04, 0.12)
	kit.box(Vector3(0.90, 0.76, 0.05), Color("#bfe0e6"), Vector3(0, 1.36, -0.16), Vector3.ZERO, 0.02, 0.10)
	for i: int in 4:
		for side: float in [-1.0, 1.0]:
			kit.ball(Vector3.ONE * 0.11, Color("#ffe3a0"), Vector3(side * 0.51, 1.0 + i * 0.24, -0.13), Vector3.ZERO, 8, RoundKit.GLOW)
	kit.can(0.07, 0.06, 0.13, RED, Vector3(-0.4, 0.8, 0.08))
	kit.can(0.05, 0.05, 0.18, TEAL, Vector3(-0.22, 0.8, 0.12))
	kit.ball(Vector3(0.2, 0.14, 0.2), CREAM, Vector3(0.36, 0.86, 0.1))


## Two painted tubs, one on the other, and the ball that goes on top.
static func tubs(kit: RoundKit) -> void:
	for n: int in 2:
		var r: float = 0.66 - n * 0.17
		var y: float = n * 0.52
		kit.can(r, r * 0.86, 0.48, [TEAL, RED][n], Vector3(0, y, 0), Vector3.ZERO, 24)
		kit.ring(r, 0.045, GOLD, Vector3(0, y + 0.05, 0), Vector3.ZERO, 24)
		kit.ring(r * 0.87, 0.05, GOLD, Vector3(0, y + 0.47, 0), Vector3.ZERO, 24)
		for i: int in 8:
			kit.ball(Vector3(0.19, 0.26, 0.06), CREAM, on_ring(i * 45.0, r * 0.94, y + 0.25), Vector3(0, 90.0 - i * 45.0, 0), 8)
	var gores: int = 12
	for i: int in gores:
		var rows: Array[PackedVector3Array] = []
		for up: int in 9:
			var row := PackedVector3Array()
			for j: int in 4:
				var lat: float = lerpf(-PI * 0.5, PI * 0.5, up / 8.0) * 0.98
				var a: float = (i + j / 3.0) * TAU / gores
				row.append(Vector3(cos(a) * cos(lat), sin(lat), sin(a) * cos(lat)) * 0.44)
			rows.append(row)
		kit.skin_from(_lifted(rows, 1.44), [CREAM if i % 2 == 0 else GOLD] as Array[Color], Vector3(0, 1.44, 0))


static func _lifted(rows: Array[PackedVector3Array], high: float) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for row: PackedVector3Array in rows:
		out.append(Transform3D(Basis.IDENTITY, Vector3.UP * high) * row)
	return out


## Gus's bass drum on its stand.
static func drum(kit: RoundKit) -> void:
	kit.can(0.62, 0.62, 0.50, RED, Vector3(0, 0.82, -0.25), Vector3(90, 0, 0), 28)
	for z: float in [-0.25, 0.25]:
		kit.ring(0.62, 0.045, WOOD, Vector3(0, 0.82, z), Vector3(90, 0, 0), 28)
	kit.can(0.58, 0.58, 0.03, CREAM, Vector3(0, 0.82, 0.245), Vector3(90, 0, 0), 28)
	kit.ball(Vector3(0.5, 0.5, 0.03), GOLD, Vector3(0, 0.82, 0.285), Vector3.ZERO, 16)
	for i: int in 10:
		var way := Vector3(cos(TAU * i / 10.0), sin(TAU * i / 10.0), 0) * 0.64
		kit.rod(Vector3(0, 0.82, -0.22) + way, Vector3(0, 0.82, 0.22) + way.rotated(Vector3.BACK, 0.18), 0.014, CREAM, 5)
	for x: float in [-0.42, 0.42]:
		kit.rod(Vector3(x * 1.3, 0, 0.30), Vector3(x, 0.45, 0), 0.035, WOOD, 8)
		kit.rod(Vector3(x * 1.3, 0, -0.30), Vector3(x, 0.45, 0), 0.035, WOOD, 8)


static func poster(kit: RoundKit, tint: Color) -> void:
	kit.box(Vector3(1.04, 1.40, 0.05), WOOD, Vector3.ZERO, Vector3.ZERO, 0.02, 0.05)
	kit.box(Vector3(0.92, 1.28, 0.05), CREAM, Vector3(0, 0, 0.02), Vector3.ZERO, 0.02, 0.04)
	kit.ball(Vector3(0.66, 0.66, 0.04), tint, Vector3(0, -0.10, 0.045), Vector3.ZERO, 20)
	# A flyer on a bar.
	for x: float in [-0.13, 0.13]:
		kit.rod(Vector3(x, 0.38, 0.07), Vector3(x, 0.10, 0.07), 0.008, INK, 4)
	kit.rod(Vector3(-0.17, 0.10, 0.07), Vector3(0.17, 0.10, 0.07), 0.015, WOOD, 6)
	kit.ball(Vector3(0.13, 0.13, 0.05), Color("#f0c49a"), Vector3(0, -0.02, 0.075), Vector3.ZERO, 10)
	kit.ball(Vector3(0.14, 0.24, 0.05), INK if tint == GOLD else GOLD, Vector3(0.02, -0.17, 0.075), Vector3(0, 0, 14), 10)
	for x: float in [-0.10, 0.10]:
		kit.rod(Vector3(x, 0.10, 0.075), Vector3(x * 0.5, -0.09, 0.075), 0.018, Color("#f0c49a"), 6)
	kit.rod(Vector3(0.03, -0.26, 0.075), Vector3(0.17, -0.38, 0.075), 0.03, INK if tint == GOLD else GOLD, 6)
