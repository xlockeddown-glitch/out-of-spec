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
	var key: String = "rock%d" % which
	if _made.has(key):
		return _made[key]
	var k := MoonProps.Contour.new(palette[0])
	# Impact centers measured around the shoulder and down its profile.
	var pits: Array[Vector3] = [Vector3(4 + which, 5, 2.4), Vector3(17 - which, 8, 2.8),
		Vector3(26 + which, 6, 2.3), Vector3(11, 4, 1.2), Vector3(1, 10, 1.4), Vector3(22, 10, 1.3)]
	k.point(Vector3.UP * 0.7, palette[2])
	k.row(1, true)
	for j: int in 16:
		var t: float = float(j - 2) / 14.0
		for i: int in SIDES:
			var a: float = TAU * i / SIDES
			var wave: float = sin(3 * a + which * 2 + t) + 0.55 * cos(5 * a - which + 4 * t)
			var radius: float = 0.42 + 0.22 * j
			var y: float = 0.683 + 0.008 * wave
			var tint: Color = palette[0].lerp(palette[2], 0.65 + 0.15 * wave)
			if j > 2:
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
			if absf(j - 8.0 - 2.8 * cos(a + which) - 0.6 * sin(4 * a)) < 0.54:
				tint = palette[2].lightened(0.18)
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
				k.ball(Vector3(s * 0.27, 0.24, 0), 0.07, paint, 6)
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
			k.box(Vector3.ZERO, Vector3(1.2, 0.65, 1.4), DARK, 0.27)
			k.box(Vector3(0, 0.2, 0), Vector3(1.06, 0.42, 1.28), paint, 0.18)
			for z: float in [-0.32, 0.32]:
				k.box(Vector3(-0.47, 0.36, z), Vector3(0.23, 0.17, 0.25), IVORY)
			k.can(Vector3(0, 0.4, -0.28), 0.2, 0.07, DARK, 0.03, 12)
			k.can(Vector3(0, 0.46, -0.28), 0.155, 0.035, Color("91ffff"), 0.015, 12)
			MoonProps.wheel(k, Vector3(0.04, 0.5, 0.23), LINE)
		"Drop":
			k.lathe(Vector3.ZERO, [Vector2(0.21, 0), Vector2(0.29, 0.39), Vector2(0.34, 0.42), Vector2(0.34, 0.47),
				Vector2(0.29, 0.5), Vector2(0.25, 0.46), Vector2(0.19, 0.15), Vector2(0, 0.15)], paint, [paint, IVORY, IVORY, IVORY, IVORY, DARK], 12)
			k.box(Vector3(0, 0.34, -0.27), Vector3(0.41, 0.08, 0.36), paint, 0.035, 0, 0, Vector3(40, 0, 0))
			k.box(Vector3(0, 0.23, 0.26), Vector3(0.065, 0.24, 0.05), LINE, 0.02, 0, 0, Vector3(12, 0, 0))
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0, 0.1, 0.24), Vector3(0.11 * s, 0.21, 0.26), 0.035, LINE)
		"Station":
			k.can(Vector3.ZERO, 0.39, 0.44, paint, 0.08, 10)
			k.can(Vector3.UP * 0.41, 0.21, 0.36, DARK, 0.04, 10)
			for i: int in 5:
				k.can(Vector3.UP * (0.42 + 0.061 * i), 0.35 if i in [0, 4] else 0.27, 0.076, paint if i in [0, 4] else LINE, 0.023, 10)
			k.rod(Vector3(-0.3, 0.3, 0), Vector3(-0.42, 0.86, 0), 0.03, IVORY)
			k.rod(Vector3(-0.42, 0.86, 0), Vector3(-0.28, 1, 0), 0.03, LINE)
			k.box(Vector3(0.4, 0.22, 0.4), Vector3(0.39, 0.3, 0.07), paint, 0.03, -45)
			k.rod(Vector3(0.04, 0.14, 0.53), Vector3(0, 0.33, 0.33), 0.025, DARK)
			k.rod(Vector3(0.04, 0.14, 0.53), Vector3(0.13, 0.17, 0.59), 0.025, LINE)
		_:
			var across := Vector3(0, 0, -90)
			k.can(Vector3(-0.33, 0, 0), 0.24, 0.68, paint, 0.105, 12, 0, paint.darkened(0.2), 0, across)
			for x: float in [-0.2, 0.14]:
				k.can(Vector3(x, 0, 0), 0.253, 0.07, DARK, 0.015, 12, 0, DARK, 0, across)
				k.box(Vector3(x + 0.03, 0, 0.25), Vector3(0.1, 0.11, 0.04), IVORY)
				k.rod(Vector3(x, 0.2, 0), Vector3(x * 0.7, 0.36, 0), 0.03, DARK)
			k.rod(Vector3(-0.15, 0.36, 0), Vector3(0.11, 0.36, 0), 0.038, DARK)
	k.fit(size)
	_made[key] = k.finish()
	return _made[key]
