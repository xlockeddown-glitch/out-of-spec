class_name CrawlMarks
extends RefCounted
## One shared drawing per mark, with the floor at local zero.

const PAINT := {"ore": Color(0.79, 0.58, 0.43), "crystal": Color(0.65, 0.54, 0.87), "ice": Color(0.56, 0.86, 0.92)}
const DARK := Color("394455")
const GOLD := Color("ffcf41")
static var _made: Dictionary[String, ArrayMesh] = {}


static func hatch() -> ArrayMesh:
	if _made.has("hatch"):
		return _made.hatch
	var k := MoonProps.Contour.new(GOLD)
	k.point(Vector3.UP * 0.052, GOLD)
	k.row(1, true)
	# A continuous rolled collar, with a narrow dark gasket inside the stripes.
	for band: Vector3 in [Vector3(0.51, 0.052, 0), Vector3(0.55, 0.032, 1), Vector3(0.58, 0.032, 1),
			Vector3(0.62, 0.069, 0), Vector3(0.75, 0.069, 0), Vector3(0.79, 0.03, 2), Vector3(0.79, -0.016, 1)]:
		for i: int in 40:
			var a: float = TAU * i / 40
			var r: float = band.x / pow(pow(absf(cos(a)), 5) + pow(absf(sin(a)), 5), 0.2)
			k.point(Vector3(r * cos(a), band.y, r * sin(a)), [GOLD, DARK, WalkAreaScene.HATCH_COLOR][int(band.z)])
		k.row(40)
	for i: int in 4:
		for j: int in range(-2, 3):
			var at := Vector3(0.196 * j, 0.069, 0.68 - 0.005 * j * j).rotated(Vector3.UP, i * PI / 2)
			k.box(at, Vector3(0.079, 0.006, 0.156), DARK, 0.002, 90 * i + 30)
	var pivot := Vector3(0, 0.083, -0.08)
	k.lathe(pivot, PackedVector2Array([Vector2(0.15, 0), Vector2(0.18, -0.029), Vector2(0.21, 0),
		Vector2(0.18, 0.029), Vector2(0.15, 0)]), DARK, [], 14)
	k.rod(pivot - Vector3.RIGHT * 0.18, pivot + Vector3.RIGHT * 0.18, 0.021, DARK)
	k.can(pivot - Vector3.UP * 0.036, 0.059, 0.065, MoonProps.STEEL, 0.018, 8)
	MoonProps.tracks(k, Vector3(-0.37, 0.052, 0.35), 3, WalkAreaScene.HATCH_COLOR)
	_made.hatch = k.finish()
	return _made.hatch


static func pool() -> ArrayMesh:
	if _made.has("pool"):
		return _made.pool
	var blue: Color = WalkAreaScene.POOL_COLOR
	var foam := Color("dcffff")
	var k := MoonProps.Contour.new(foam)
	k.point(Vector3.UP * 0.028, blue.darkened(0.56))
	k.row(1, true)
	for j: int in 8:
		for i: int in 36:
			var a: float = TAU * i / 36
			var wave: float = sin(5 * a) + 0.52 * cos(11 * a)
			var radius: float = [0.34, 0.55, 0.585, 0.61, 0.65, 0.71, 0.755, 0.76][j]
			var rim: float = 0.096 + 0.012 * wave
			var y: float = [0.028, 0.028, 0.03, 0.059, rim, rim - 0.009, 0.043, -0.013][j]
			var stone: Color = MoonProps.STEEL.lightened(0.19 + 0.09 * wave)
			var tint: Color = [blue.darkened(0.22), blue, blue.lightened(0.26), DARK, stone.lightened(0.27), stone, DARK, DARK][j]
			k.point(MoonProps._ring_at(radius + 0.021 * wave, a, y), tint)
		k.row(36)
	for r: float in [0.18, 0.35]:
		k.lathe(Vector3(0.08, 0.031, -0.07), PackedVector2Array([Vector2(r + 0.012, 0), Vector2(r - 0.006, 0)]), foam, [], 24, 0, 0)
	for turn: float in [0, 90]:
		k.box(Vector3(-0.34, 0.035, 0.17), Vector3(0.145, 0.01, 0.033), foam, 0.004, turn)
	_made.pool = k.finish()
	return _made.pool


static func ore(kind: String) -> ArrayMesh:
	if _made.has(kind):
		return _made[kind]
	var base: Color = PAINT[kind]
	var k := MoonProps.Contour.new(base)
	if kind == "ore":
		k.point(Vector3.UP * 0.42, base)
		k.row(1, true)
		for band: Vector2 in [Vector2(0.2, 0.38), Vector2(0.34, 0.28), Vector2(0.4, 0.12), Vector2(0.36, -0.023)]:
			for i: int in 13:
				var a: float = TAU * i / 13
				var wobble: float = 0.035 * sin(3 * a) - 0.012 * cos(5 * a)
				k.point(MoonProps._ring_at(band.x + wobble, a, band.y * (1 + wobble * 4)), base.darkened(0.27 + wobble))
			k.row(13)
		for i: int in 4:
			var at: Vector3 = MoonProps._ring_at(0.185, i * 1.63, 0.32 + 0.04 * i)
			k.can(at - Vector3.UP * 0.18, 0.15, 0.3, base, 0.067, 7, 0, base.lightened(0.4), 0, Vector3(17, 25 * i, -12))
	elif kind == "crystal":
		for i: int in 6:
			var a: float = i * TAU / 5
			var r: float = 0.13 if i == 5 else 0.093
			var h: float = 0.75 if i == 5 else 0.32 + i * 0.069
			var at: Vector3 = Vector3.ZERO if i == 5 else MoonProps._ring_at(0.175, a, 0)
			var lean: Vector3 = MoonProps._ring_at(0.045 if i == 5 else 0.155, a, h)
			var core: Color = base.lightened(0.6)
			k.point(at + lean, core)
			k.row(1, true)
			for band: Vector2 in [Vector2(0.45, 0.98), Vector2(0.89, 0.84), Vector2(1, 0.76), Vector2(1, 0.08), Vector2(0.85, -0.04)]:
				for side: int in 6:
					var tint: Color = core if band.y > 0.9 or side == 2 else base.darkened(0.26 * (1 - band.y))
					k.point(at + lean * band.y + MoonProps._ring_at(band.x * r, side * PI / 3, 0), tint)
				k.row(6)
	else:
		for i: int in 4:
			var size := Vector3(0.68 - 0.07 * i, 0.2, 0.49 - 0.05 * i)
			var at := Vector3(0.037 * sin(i * 2), 0.08 + 0.143 * i, 0)
			var tilt := Vector3(2 * i, 36 * i - 18, -3 * i)
			k.box(at, size, base.lightened(0.08 * i), 0.077, 0, 0, tilt)
			k.box(at + Vector3.UP * 0.073, size * Vector3(0.85, 0.42, 0.79), base.lightened(0.72), 0.036, 0, 0, tilt)
	_made[kind] = k.finish()
	return _made[kind]
