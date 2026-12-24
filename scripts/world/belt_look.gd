class_name BeltLook
extends RefCounted
## Each hold shares one of four worn stones. Targets are fitted in mesh space too.

const DARK := Color("344052")
const IVORY := Color("f7e8bb")
const LINE := Color("ffad42")
const SIDES := 36
static var _made: Dictionary[String, ArrayMesh] = {}


static func asteroid(seed_value: int, size: Vector3, palette: Array[Color]) -> ArrayMesh:
	var which: int = posmod(seed_value, 4)
	var key: String = "rock%d:%s:%s" % [which, size, palette]
	if _made.has(key):
		return _made[key]
	var k := MoonProps.Contour.new(palette[0])
	# Impact centers measured around the shoulder and down its profile.
	var pits: Array[Vector3] = [Vector3(4 + which, 5, 2.4), Vector3(17 - which, 8, 2.8),
		Vector3(26 + which, 6, 2.3), Vector3(11, 4, 1.2), Vector3(1, 10, 1.4), Vector3(22, 10, 1.3)]
	k.point(Vector3.UP * 0.7, palette[2])
	k.row(1, true)
	for j: int in range(-3, 16):
		var t: float = float(j - 2) / 14.0
		for i: int in SIDES:
			var a: float = TAU * i / SIDES
			var wave: float = sin(3 * a + which * 2 + t) + 0.55 * cos(5 * a - which + 4 * t)
			var radius: float = 0.14 + 0.143 * (j + 3)
			var y: float = 0.687 + 0.005 * wave
			var tint: Color = palette[0].lerp(palette[2], 0.65 + 0.15 * wave)
			if j <= 2:
				# Keep impact relief shallow on the walking surface. Dark floors
				# and a sunlit lip carry the shape even at the claim camera's distance.
				var uv := Vector2(cos(a), sin(a)) * radius
				uv = uv.rotated(which * 1.7)
				for pit: Vector3 in [Vector3(0.54, 0.16, 0.25), Vector3(-0.3, -0.5, 0.21), Vector3(-0.52, 0.26, 0.15)]:
					var d: float = uv.distance_to(Vector2(pit.x, pit.y)) / pit.z
					var bowl: float = 1.0 - smoothstep(0.52, 0.99, d)
					var lip: float = 1.0 - smoothstep(0.0, 0.48, absf(d - 1.0))
					y += 0.009 * lip - 0.028 * bowl
					tint = tint.darkened(0.32 * bowl).lightened(0.21 * lip)
				if absf(uv.x - 0.13 - uv.y * 0.36 + 0.045 * sin(9 * uv.y)) < 0.06:
					tint = palette[2].lightened(0.31)
			else:
				var angle: float = t * PI * 0.85
				radius = 0.88 + 0.17 * sin(angle * 2) - 0.54 * t * t + 0.055 * wave
				y = 0.68 * cos(t * PI) + sin(t * PI) * (0.074 * wave - 0.05)
				tint = palette[0].lerp(palette[1], smoothstep(0.18, 0.8, t)).lightened(0.05 * wave)
				for pit: Vector3 in pits:
					var r: float = Vector2(wrapf(i - pit.x, -18, 18), (j - pit.y) * 0.78).length() / pit.z
					var bowl: float = 1.0 - smoothstep(0.0, 1.0, r)
					var lip: float = 1.0 - smoothstep(0.0, 0.48, absf(r - 1.0))
					var relief: float = 0.034 * lip - 0.095 * bowl
					radius += relief
					y += relief * cos(t * PI) * 0.45
					tint = tint.darkened(0.36 * bowl).lightened(0.16 * lip)
			k.point(Vector3(1.9 * cos(a) * radius, y, 1.55 * sin(a) * radius), tint)
		k.row(SIDES)
	k.point(Vector3.DOWN * 0.7, palette[1])
	k.row(1)
	k.fit(size)
	_made[key] = k.finish()
	return _made[key]


static func target(part: String, size: Vector3, paint: Color) -> ArrayMesh:
	var key: String = "%s:%s:%s" % [part, size, paint]
	if _made.has(key):
		return _made[key]
	var k := MoonProps.Contour.new(paint)
	match part:
		"Grip":
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * 0.32, 0, 0), Vector3(0.21, 0.09, 0.62), DARK)
				k.box(Vector3(s * 0.32, 0.045, 0), Vector3(0.16, 0.08, 0.5), paint)
				k.rod(Vector3(s * 0.32, 0, 0), Vector3(s * 0.27, 0.24, 0), 0.07, paint)
				k.can(Vector3(s * 0.27, 0.17, 0), 0.074, 0.14, paint, 0.033, 8)
			k.rod(Vector3(-0.29, 0.24, 0), Vector3(0.29, 0.24, 0), 0.07, paint)
			for i: int in range(-2, 3):
				var at := Vector3(0.071 * i, 0.24, 0)
				k.rod(at - Vector3.RIGHT * 0.043, at + Vector3.RIGHT * 0.043, 0.087, IVORY if abs(i) == 2 else paint.darkened(0.18))
		"Sample":
			k.can(Vector3.ZERO, 0.32, 0.09, DARK, 0.035, 12, 0, IVORY)
			for i: int in 4:
				var a: float = TAU * i / 3
				var p := Vector3(0, 0.07, 0) if i == 3 else Vector3(cos(a), 0.35, sin(a)) * 0.16
				k.can(p, 0.15, 0.2 + 0.07 * i, paint, 0.065, 6, 0, paint.lightened(0.3), 0, Vector3(14 * sin(a), 25 * i, -12 * cos(a)))
		"Hatch":
			k.point(Vector3.UP * 0.41, paint.lightened(0.09))
			k.row(1, true)
			for ring: Vector3 in [Vector3(0.34, 0.41, 0), Vector3(0.4, 0.33, 1), Vector3(0.44, 0.33, 1),
					Vector3(0.48, 0.42, 2), Vector3(0.54, 0.41, 2), Vector3(0.58, 0.33, 0), Vector3(0.48, 0.1, 1),
					Vector3(0.48, -0.01, 1), Vector3(0.56, -0.07, 2), Vector3(0.6, -0.22, 0), Vector3(0.46, -0.3, 1)]:
				for i: int in 16:
					var a: float = TAU * i / 16
					var r: float = ring.x / pow(pow(absf(cos(a)), 2.7) + pow(absf(sin(a)), 2.7), 1 / 2.7)
					k.point(Vector3(r * cos(a), ring.y, r * sin(a)), [paint, DARK, paint.lightened(0.33)][int(ring.z)])
				k.row(16)
			k.point(Vector3.DOWN * 0.3, DARK)
			k.row(1)
			for z: float in [-0.32, 0.32]:
				k.box(Vector3(-0.445, 0.407, z), Vector3(0.23, 0.17, 0.25), IVORY)
			k.can(Vector3(0, 0.385, -0.24), 0.2, 0.07, DARK, 0.03, 12)
			k.can(Vector3(0, 0.45, -0.24), 0.155, 0.035, Color("91ffff"), 0.015, 12)
			MoonProps.wheel(k, Vector3(0.04, 0.51, 0.21), LINE)
		"Drop":
			k.lathe(Vector3.ZERO, [Vector2(0.21, 0), Vector2(0.29, 0.39), Vector2(0.34, 0.42), Vector2(0.34, 0.47),
				Vector2(0.29, 0.5), Vector2(0.25, 0.46), Vector2(0.19, 0.15), Vector2(0, 0.15)], paint, [paint, IVORY, IVORY, IVORY, IVORY, DARK], 12)
			k.box(Vector3(0, 0.34, -0.27), Vector3(0.41, 0.08, 0.36), paint, 0.035, 0, 0, Vector3(40, 0, 0))
			for s: float in [-1, 1]:
				k.box(Vector3(0.18 * s, 0.36, -0.27), Vector3(0.045, 0.15, 0.36), IVORY, 0.02, 0, 0, Vector3(40, 0, 0))
			for band: Vector2 in [Vector2(0.036, 0.355), Vector2(0.036, 0.205), Vector2(0.118, 0.204), Vector2(0.002, 0.067)]:
				for s: float in [1, -1]:
					k.point(Vector3(s * band.x, band.y, 0.216 + 0.21 * band.y).rotated(Vector3.UP, PI / 4), LINE)
				k.row(2, band.y > 0.3, false)
		"Station":
			k.can(Vector3.ZERO, 0.39, 0.44, paint, 0.08, 10)
			k.can(Vector3.UP * 0.41, 0.21, 0.36, DARK, 0.04, 10)
			for i: int in 5:
				k.can(Vector3.UP * (0.42 + 0.061 * i), 0.35 if i in [0, 4] else 0.27, 0.076, paint if i in [0, 4] else LINE, 0.023, 10)
			k.rod(Vector3(-0.3, 0.3, 0), Vector3(-0.42, 0.86, 0), 0.03, IVORY)
			k.rod(Vector3(-0.42, 0.86, 0), Vector3(-0.28, 1, 0), 0.03, LINE)
			k.box(Vector3(0.08, 0.225, 0.36), Vector3(0.28, 0.25, 0.08), DARK, 0.03, 12)
			k.box(Vector3(0.36, 0.19, 0.327), Vector3(0.36, 0.31, 0.07), paint.lightened(0.22), 0.03, -9)
			k.box(Vector3(0.37, 0.19, 0.367), Vector3(0.25, 0.18, 0.026), DARK, 0.01, -9)
			k.rod(Vector3(0.04, 0.14, 0.53), Vector3(0, 0.33, 0.33), 0.025, DARK)
			k.rod(Vector3(0.04, 0.14, 0.53), Vector3(0.13, 0.17, 0.59), 0.025, LINE)
		_:
			var across := Vector3(0, 0, -90)
			k.lathe(Vector3.ZERO, [Vector2(0, -0.34), Vector2(0.14, -0.34), Vector2(0.24, -0.22), Vector2(0.24, 0.22), Vector2(0.14, 0.34), Vector2(0, 0.34)],
				paint, [paint.darkened(0.2), paint, paint, paint, paint.darkened(0.2)], 12, 0, 0, across)
			for x: float in [-0.2, 0.14]:
				k.can(Vector3(x, 0, 0), 0.253, 0.07, DARK, 0.015, 12, 0, DARK, 0, across)
				k.box(Vector3(x + 0.03, 0, 0.25), Vector3(0.1, 0.11, 0.04), IVORY)
				k.rod(Vector3(x, 0.2, 0), Vector3(x * 0.7, 0.36, 0), 0.03, DARK)
			k.rod(Vector3(-0.15, 0.36, 0), Vector3(0.11, 0.36, 0), 0.038, DARK)
	# The rail's feet reach down for the rock; every other target rests on a stand of its own.
	k.fit(size + Vector3.UP * 0.09, Vector3.DOWN * 0.045) if part == "Grip" else k.fit(size)
	_made[key] = k.finish()
	return _made[key]


## What a target rests on, from its underside to the crown of the rock `drop` meters below its middle.
## The ones past the rock's edge lean in over it: `lean` is how far, along x. `hold` is how
## far out from the middle the braces take hold.
static func stand(drop: float, lean: float, hold: float, paint: Color) -> ArrayMesh:
	var key: String = "stand%s:%s:%s:%s" % [drop, lean, hold, paint]
	if _made.has(key):
		return _made[key]
	var k := MoonProps.Contour.new(paint)
	var under: float = 0.2 - drop * 0.8
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(lean, 0.03 - drop, 0.36 * s)
		k.rod(Vector3(0, under + 0.16, minf(0.2, hold + 0.01) * s), foot, 0.055, IVORY, 6)
		k.can(foot - Vector3.UP * 0.08, 0.15, 0.1, DARK, 0.035, 10)
		k.rod(Vector3(-hold * signf(lean), under + 0.16, 0.1 * s), Vector3(lean * 0.55, under * 0.45 - drop * 0.55 + 0.05, 0.28 * s), 0.04, paint, 6)
	k.rod(Vector3(lean * 0.7, under * 0.3 - drop * 0.7 + 0.06, -0.29), Vector3(lean * 0.7, under * 0.3 - drop * 0.7 + 0.06, 0.29), 0.04, paint, 6)
	_made[key] = k.finish()
	return _made[key]
