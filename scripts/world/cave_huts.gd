class_name CaveHuts
extends RefCounted
## The small buildings of the cave zones: the mine's winch house and what the snow has left of the
## polar drill hut. Visual only.

const SNOW_FOOT := Color(0.66, 0.73, 0.82)
const PLANKS: Array[Color] = [Color(0.56, 0.38, 0.25), Color(0.49, 0.33, 0.22), Color(0.61, 0.43, 0.29)]
const POST := Color(0.38, 0.25, 0.18)
const STONE := Color(0.52, 0.45, 0.42)
const ROOF: Array[Color] = [Color(0.70, 0.34, 0.20), Color(0.60, 0.28, 0.17), Color(0.75, 0.42, 0.25)]
const IRON := Color(0.30, 0.29, 0.33)
const BRASS := Color(0.80, 0.60, 0.28)
const CABLE := Color(0.62, 0.60, 0.58)
const MINE_DUST := Color(0.47, 0.31, 0.25)
const SNOW := Color(0.93, 0.96, 1.0)
const WARM_GLOW := Color(1.0, 0.78, 0.42)

static var _made: Dictionary[String, ArrayMesh] = {}


## A plank hut under a corrugated roof, 2.8 by 2.6 meters, its iron shutter at +z. The winch drum
## stands at -x under the end of the roof, where the camera sees it.
static func winch_house() -> ArrayMesh:
	if _made.has("winch"):
		return _made["winch"]
	const LOW_X: float = -0.42
	const HIGH_X: float = 1.2
	const HALF_Z: float = 1.0
	const EAVE_M: float = 1.86
	const RIDGE_M: float = 2.5
	var k := MoonKit.new(MINE_DUST)
	var middle: float = (LOW_X + HIGH_X) * 0.5
	# A dry stone footing, a dark core behind the planks, and the planks.
	for i: int in 5:
		for side: float in [-1.0, 1.0]:
			k.box(Vector3(lerpf(LOW_X + 0.1, HIGH_X - 0.1, i / 4.0), 0.1, side * HALF_Z), Vector3(0.44, 0.24 + 0.04 * (i % 2), 0.3), STONE.darkened(0.08 * (i % 3)), 0.08)
			k.box(Vector3(LOW_X if side < 0.0 else HIGH_X, 0.1, lerpf(-0.86, 0.86, i / 4.0)), Vector3(0.3, 0.28 - 0.04 * (i % 2), 0.45), STONE.darkened(0.08 * ((i + 1) % 3)), 0.08)
	k.box(Vector3(middle, 0.98, 0.0), Vector3(HIGH_X - LOW_X - 0.08, 1.8, HALF_Z * 2.0 - 0.08), POST, 0.03)
	for i: int in 6:
		var x: float = lerpf(LOW_X + 0.13, HIGH_X - 0.13, i / 5.0)
		for side: float in [-1.0, 1.0]:
			k.box(Vector3(x, 1.02, side * HALF_Z), Vector3(0.26, 1.72, 0.1 + 0.02 * (i % 2)), PLANKS[(i * 2 + int(side > 0.0)) % 3], 0.03)
	for i: int in 7:
		var z: float = lerpf(-HALF_Z + 0.13, HALF_Z - 0.13, i / 6.0)
		var top: float = lerpf(RIDGE_M, EAVE_M, absf(z) / 1.25) - 0.06
		for x: float in [LOW_X, HIGH_X]:
			k.box(Vector3(x, (top + 0.16) * 0.5, z), Vector3(0.1 + 0.02 * (i % 2), top - 0.16, 0.28), PLANKS[(i + int(x > 0.0)) % 3], 0.03)
	for x: float in [LOW_X, HIGH_X]:
		for z: float in [-HALF_Z, HALF_Z]:
			k.rod(Vector3(x, 0.05, z), Vector3(x, EAVE_M + 0.06, z), 0.1, POST)
	# The roof: sheets that ripple, a cap along the ridge.
	for i: int in 13:
		var x: float = lerpf(-1.27, 1.27, i / 12.0)
		for side: float in [-1.0, 1.0]:
			k.rod(Vector3(x, RIDGE_M + 0.02, 0.0), Vector3(x, EAVE_M - 0.05, side * (1.24 + 0.05 * ((i * 5) % 3 - 1))), 0.125, ROOF[(i / 2 + int(side > 0.0)) % 3])
	k.rod(Vector3(-1.37, RIDGE_M + 0.09, 0.0), Vector3(1.37, RIDGE_M + 0.09, 0.0), 0.13, ROOF[1].darkened(0.15))
	# The shutter with its three bars, and a round window lit from within, on the camera's side.
	k.box(Vector3(middle, 0.92, HALF_Z + 0.08), Vector3(1.12, 1.5, 0.12), IRON, 0.05)
	for y: float in [0.45, 0.9, 1.35]:
		k.box(Vector3(middle, y, HALF_Z + 0.15), Vector3(1.2, 0.1, 0.07), ROOF[1], 0.03)
	k.can(Vector3(middle, 1.18, -HALF_Z - 0.03), 0.36, 0.1, BRASS, 0.03, 14, 0.0, Color(0, 0, 0, 0), 0.0, Vector3(-90, 0, 0))
	k.can(Vector3(middle, 1.18, -HALF_Z - 0.1), 0.26, 0.06, WARM_GLOW, 0.02, 14, 0.7, Color(0, 0, 0, 0), 0.0, Vector3(-90, 0, 0))
	k.box(Vector3(middle, 1.18, -HALF_Z - 0.16), Vector3(0.05, 0.54, 0.04), BRASS, 0.015)
	k.box(Vector3(middle, 1.18, -HALF_Z - 0.16), Vector3(0.54, 0.05, 0.04), BRASS, 0.015)
	# The winch: a drum wound with cable between two flanges, on a frame, with a crank.
	const DRUM := Vector3(-0.92, 0.82, 0.0)
	for z: float in [-0.62, 0.62]:
		for foot: float in [-0.34, 0.34]:
			k.rod(DRUM + Vector3(foot, -DRUM.y + 0.03, z), DRUM + Vector3(0, 0, z), 0.07, POST)
		k.can(DRUM + Vector3(0, 0, z * 0.8 - 0.05), 0.42, 0.1, IRON, 0.03, 12, 0.0, Color(0, 0, 0, 0), 0.0, Vector3(90, 0, 0))
	for i: int in 7:
		k.can(DRUM + Vector3(0, 0, -0.42 + 0.12 * i), 0.3 + 0.015 * (i % 2), 0.12, CABLE.darkened(0.1 * (i % 2)), 0.04, 10, 0.0, Color(0, 0, 0, 0), 0.0, Vector3(90, 0, 0))
	k.rod(DRUM + Vector3(0, 0, -0.95), DRUM + Vector3(0, 0, 0.75), 0.055, BRASS)
	k.rod(DRUM + Vector3(0, 0, -0.9), DRUM + Vector3(-0.2, 0.26, -0.9), 0.045, BRASS)
	k.rod(DRUM + Vector3(-0.2, 0.26, -0.88), DRUM + Vector3(-0.2, 0.26, -1.12), 0.05, ROOF[0])
	# Two posts hold up the end of the roof over it.
	for z: float in [-1.08, 1.08]:
		k.rod(Vector3(-1.24, 0.0, z), Vector3(-1.24, EAVE_M + 0.02, z), 0.08, POST)
	k.rod(Vector3(-1.24, EAVE_M - 0.06, -1.16), Vector3(-1.24, EAVE_M - 0.06, 1.16), 0.07, POST)
	_made["winch"] = k.finish()
	return _made["winch"]


## The drill hut's roof standing out of the snow by its hatch, which is the origin: the hatch plate at
## (-0.3, -0.3), and behind it the last of the roof with a lit gable window and a stovepipe.
static func drill_hut() -> ArrayMesh:
	if _made.has("hut"):
		return _made["hut"]
	var k := MoonKit.new(SNOW)
	const PLATE := Vector3(-0.3, 0.0, -0.3)
	k.box(PLATE + Vector3(0, 0.05, 0), Vector3(1.6, 0.12, 1.6), Color(0.52, 0.56, 0.62), 0.05)
	k.box(PLATE + Vector3(0, 0.11, 0), Vector3(1.2, 0.1, 1.2), Color(0.26, 0.29, 0.35), 0.04)
	for x: float in [-0.36, 0.36]:
		k.box(PLATE + Vector3(x, 0.15, -0.56), Vector3(0.2, 0.1, 0.24), BRASS, 0.04)
	k.rod(PLATE + Vector3(-0.2, 0.2, 0.42), PLATE + Vector3(0.2, 0.2, 0.42), 0.035, BRASS)
	for x: float in [-0.2, 0.2]:
		k.rod(PLATE + Vector3(x, 0.1, 0.42), PLATE + Vector3(x, 0.21, 0.42), 0.035, BRASS)
	# The hut: its ridge runs along x and its gable end looks at the camera. It stands beside the
	# plate, so the lid and both its hinges are clear.
	const HUT := Vector3(0.96, 0.0, -1.02)
	const RIDGE_M: float = 0.92
	const HALF_X: float = 0.5
	for i: int in 5:
		var z: float = lerpf(-0.44, 0.44, i / 4.0)
		var top: float = RIDGE_M - 0.1 - 0.95 * absf(z)
		for x: float in [-1.0, 1.0]:
			k.box(HUT + Vector3(x * (HALF_X - 0.1), top * 0.5, z), Vector3(0.1, top, 0.21), PLANKS[(i + int(x > 0.0)) % 3], 0.03, 0.0)
	for i: int in 5:
		var x: float = lerpf(-HALF_X, HALF_X, i / 4.0)
		for side: float in [-1.0, 1.0]:
			k.rod(HUT + Vector3(x, RIDGE_M, 0.0), HUT + Vector3(x, 0.12, side * 0.78), 0.125, PLANKS[(i * 2 + int(side > 0.0)) % 3])
	k.can(HUT + Vector3(HALF_X - 0.06, 0.44, 0.0), 0.2, 0.08, BRASS, 0.03, 12, 0.0, Color(0, 0, 0, 0), 0.0, Vector3(0, 0, -90))
	k.can(HUT + Vector3(HALF_X - 0.01, 0.44, 0.0), 0.14, 0.06, WARM_GLOW, 0.02, 12, 0.7, Color(0, 0, 0, 0), 0.0, Vector3(0, 0, -90))
	# Snow in soft lumps along the ridge and down the far slope.
	for lump: Vector4 in [Vector4(-0.32, 0.93, -0.02, 0.28), Vector4(0.02, 0.97, 0.0, 0.32), Vector4(0.38, 0.94, -0.02, 0.24),
			Vector4(-0.24, 0.62, -0.36, 0.32), Vector4(0.16, 0.62, -0.38, 0.32), Vector4(-0.26, 0.56, 0.36, 0.24), Vector4(0.0, 0.42, 0.54, 0.21)]:
		k.lathe(HUT + Vector3(lump.x, lump.y, lump.z), _lump(lump.w, lump.w * 0.42), SNOW, [], 9)
	# And in banks round its foot, so it stands in the snow and not on it. None reaches the lid.
	for bank: Vector3 in [Vector3(-0.28, 0.76, 0.34), Vector3(0.2, 0.78, 0.4), Vector3(0.66, 0.56, 0.42), Vector3(0.76, -0.3, 0.4),
			Vector3(0.44, -0.84, 0.58), Vector3(-0.2, -0.86, 0.56), Vector3(-0.66, -0.56, 0.48)]:
		k.lathe(HUT + Vector3(bank.x, 0.0, bank.y), _lump(bank.z, bank.z * 0.55), SNOW, [], 11)
	const PIPE := Vector3(1.0, 0.0, -1.3)
	k.rod(PIPE + Vector3(0, 0.3, 0), PIPE + Vector3(0, 1.2, 0), 0.085, IRON, 12)
	k.can(PIPE + Vector3(0, 0.92, 0), 0.11, 0.08, BRASS, 0.02, 12)
	k.frustum(PIPE + Vector3(0, 1.24, 0), 0.2, 0.05, 0.14, IRON, 12)
	for x: float in [-0.07, 0.07]:
		k.rod(PIPE + Vector3(x, 1.1, 0), PIPE + Vector3(x, 1.26, 0), 0.018, IRON, 6)
	_made["hut"] = k.finish()
	return _made["hut"]


## A flat round lump `radius` wide and `high` above its middle, a little of it below.
static func _lump(radius: float, high: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(0.0, -high * 0.6), Vector2(radius * 0.8, -high * 0.5)])
	for i: int in 5:
		var turn: float = PI * 0.5 * i / 4.0
		out.append(Vector2(radius * cos(turn), high * sin(turn)))
	return out


## Blown snow: long on the side the wind came from and steep on the other, thinning out to nothing.
static func drift(radius: float) -> ArrayMesh:
	const ROUND: int = 26
	const RINGS: int = 6
	var key: String = "drift%.2f" % radius
	if _made.has(key):
		return _made[key]
	var points: Array[Vector3] = []
	for ring: int in RINGS + 1:
		for i: int in ROUND:
			points.append(_drift_point(TAU * i / ROUND, float(ring) / RINGS, radius))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point: Vector3 in points:
		# Blue in the hollows and at the foot, so the snow has form and melts into the floor.
		tool.set_color(SNOW_FOOT.lerp(SNOW, clampf(point.y / (0.36 * radius), 0.0, 1.0)))
		tool.add_vertex(point)
	for ring: int in RINGS:
		for i: int in ROUND:
			var a: int = ring * ROUND + i
			var b: int = ring * ROUND + (i + 1) % ROUND
			for index: int in ([a, a + ROUND, b + ROUND] if ring == 0 else [a, a + ROUND, b, b, a + ROUND, b + ROUND]):
				tool.add_index(index)
	tool.generate_normals()
	_made[key] = tool.commit()
	return _made[key]


static func _drift_point(turn: float, out: float, radius: float) -> Vector3:
	var reach: float = radius * (0.86 + 0.13 * sin(turn * 3.0 + 0.6) + 0.07 * sin(turn * 5.0 + 2.0))
	var flat := Vector3(cos(turn) * reach * 1.15, 0, sin(turn) * reach * 0.8) * out
	var fall: float = 0.5 + 0.5 * cos(PI * out)
	var ripple: float = 1.0 + 0.16 * sin(flat.x * 4.2 / radius + flat.z * 2.0 / radius)
	# The crest leans away from the wind.
	flat.x += 0.22 * radius * fall
	return flat + Vector3.UP * (0.46 * radius * fall * ripple - 0.02 * out)
