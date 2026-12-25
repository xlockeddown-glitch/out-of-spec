class_name DeepFittings
## The fittings of the deep decks and of Burrow End's beds (slice 639). Each piece is one mesh with its colors on the
## vertices, built once and shared. Nothing here has a body, a light or a rule: the rooms place the pieces and keep
## their own click boxes, solids and labels. Every piece stands on y = 0 unless it says otherwise.

const SHELL := Color(0.62, 0.67, 0.74)
const SHELL_DARK := Color(0.38, 0.43, 0.51)
const INK := Color(0.11, 0.13, 0.18)
const STEEL := Color(0.66, 0.70, 0.75)
const ORANGE: Color = MoonLook.PHOBOS_DECK_EDGE
const CREAM := Color(0.93, 0.90, 0.80)
const RED: Color = TunnelLook.BROKEN_RED
const FROST: Color = TunnelLook.FROST
const DUST := Color(0.31, 0.32, 0.35)

## The bulkhead's doorway: the wall's height and the cell's width.
const DOOR := Vector3(0.45, PhobosDepth.WALL_HEIGHT_M, PhobosDepth.CELL_M)
const HEADER_M: float = 0.34
const POST_M: float = 0.13
const CRATE := Vector3(1.2, 0.95, 1.0)
const CANISTER_M: float = 0.9

static var _built: Dictionary[String, ArrayMesh] = {}


## The kit's own parts, worked out ring by ring and corner by corner instead of triangle by triangle: a deck builds all
## its pieces while the player waits at the hatch. The shapes and the paint are those of MoonKit.
class Kit extends MoonProps.Contour:
	## The corners of CuteLook's rounded box: their sides, which of them the bevel moves in, their normals and triangles.
	static var _sides: PackedVector3Array = []
	static var _moved: PackedVector3Array = []
	static var _facing: PackedVector3Array = []
	static var _faces: PackedInt32Array = []

	func box(at: Vector3, size: Vector3, colour: Color, round_m: float = 0.06, yaw_deg: float = 0.0,
			glow: float = 0.0, rot_deg: Vector3 = Vector3.ZERO, wear: float = 1.0) -> void:
		if _sides.is_empty():
			_learn_box()
		var bucket: _Bucket = _bucket(colour, glow)
		var turn := Basis.IDENTITY
		if yaw_deg != 0.0 or rot_deg != Vector3.ZERO:
			turn = Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(yaw_deg + rot_deg.y), deg_to_rad(rot_deg.z)))
		var half: Vector3 = size * 0.5
		var smallest: float = minf(size.x, minf(size.y, size.z))
		var bevel: float = clampf(round_m, 0.02 * smallest, 0.45 * smallest)
		var normals: PackedVector3Array = Transform3D(turn, Vector3.ZERO) * _facing
		var start: int = bucket.vertices.size()
		for i: int in _sides.size():
			var point: Vector3 = at + turn * (_sides[i] * half - _moved[i] * bevel)
			bucket.vertices.append(point)
			bucket.colours.append(_shade(colour, point.y, normals[i].y, wear) if glow <= 0.0 else colour)
		bucket.normals.append_array(normals)
		for index: int in _faces:
			bucket.indices.append(start + index)

	func _learn_box() -> void:
		var arrays: Array = CuteLook.box_mesh(Vector3.ONE * 2.0, 0.25).surface_get_arrays(0)
		_facing = arrays[Mesh.ARRAY_NORMAL]
		_faces = arrays[Mesh.ARRAY_INDEX]
		for corner: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			_sides.append(corner.sign())
			_moved.append((corner.sign() - corner) * 2.0)

	func lathe(at: Vector3, profile: PackedVector2Array, colour: Color, colours: Array = [],
			segments: int = SEGMENTS, glow: float = 0.0, wear: float = 1.0, rot_deg: Vector3 = Vector3.ZERO) -> void:
		if segments < 3 or rot_deg != Vector3.ZERO:
			push_error("This kit's lathe needs 3 segments or more and stands upright. Turn the part with join().")
			return
		var bucket: _Bucket = _bucket(colour, glow)
		var round_way := PackedVector3Array()
		for k: int in segments + 1:
			round_way.append(Vector3(cos(TAU * k / segments), 0.0, sin(TAU * k / segments)))
		for band: int in profile.size() - 1:
			var a: Vector2 = profile[band]
			var b: Vector2 = profile[band + 1]
			if a.x <= 0.0 and b.x <= 0.0:
				continue
			var slope: Vector2 = Vector2(b.y - a.y, a.x - b.x).normalized()
			var tint: Color = colour if colours.is_empty() else colours[mini(band, colours.size() - 1)]
			var low: Color = _shade(tint, at.y + a.y, slope.y, wear) if glow <= 0.0 else tint
			var high: Color = _shade(tint, at.y + b.y, slope.y, wear) if glow <= 0.0 else tint
			var start: int = bucket.vertices.size()
			for way: Vector3 in round_way:
				bucket.vertices.append(at + Vector3(way.x * a.x, a.y, way.z * a.x))
				bucket.vertices.append(at + Vector3(way.x * b.x, b.y, way.z * b.x))
				var normal := Vector3(way.x * slope.x, slope.y, way.z * slope.x)
				bucket.normals.append(normal)
				bucket.normals.append(normal)
				bucket.colours.append(low)
				bucket.colours.append(high)
			for k: int in segments:
				var i: int = start + k * 2
				if a.x > 0.0:
					bucket.indices.append_array([i, i + 2, i + 3])
				if b.x > 0.0:
					bucket.indices.append_array([i, i + 3, i + 1])

	func rod(from: Vector3, to: Vector3, radius: float, colour: Color, segments: int = 8) -> void:
		var pole := Kit.new(dust)
		var length: float = from.distance_to(to)
		pole.can(Vector3.ZERO, radius, length, colour, radius * 0.5, segments, 0.0, Color(0, 0, 0, 0), 0.0)
		var up: Vector3 = (to - from) / maxf(length, 0.0001)
		var axis: Vector3 = Vector3.UP.cross(up)
		if axis.length() < 0.0001:
			axis = Vector3.RIGHT  # Straight up or straight down.
		join(pole, Transform3D(Basis(axis.normalized(), Vector3.UP.angle_to(up)), from))

	## Adds another kit's parts, turned and moved. Their paint stays as it was put on.
	func join(other: Kit, at: Transform3D) -> void:
		_pour(other._matte, _matte, at)
		for key: String in other._glows:
			var lit: Dictionary = other._glows[key]
			_pour(lit["bucket"], _bucket(lit["colour"], lit["energy"]), at)

	func _pour(from: _Bucket, to: _Bucket, at: Transform3D) -> void:
		var start: int = to.vertices.size()
		to.vertices.append_array(at * from.vertices)
		# The inverse transpose keeps a normal upright on its face when the scale is uneven.
		var upright := Transform3D(at.basis.inverse().transposed(), Vector3.ZERO)
		for normal: Vector3 in upright * from.normals:
			to.normals.append(normal.normalized())
		to.colours.append_array(from.colours)
		for index: int in from.indices:
			to.indices.append(start + index)

	## The list of parts is for MoonProps' own survey.
	func _mark(_of: _Bucket, _from_vertex: int) -> void:
		pass


static func _made(key: String, draw: Callable) -> ArrayMesh:
	if not _built.has(key):
		var kit := Kit.new(DUST)
		draw.call(kit)
		_built[key] = kit.finish()
	return _built[key]


## A cache key with the exact values. Text would round them.
static func _key(piece: String, values: Array) -> String:
	return piece + " " + var_to_bytes(values).hex_encode()


static func _pose(at: Vector3, turn_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn_deg * (PI / 180.0)), at)


# --- Phobos ----------------------------------------------------------------------------------

## The wipe stop of Deimos in the station's paint: its red trim turns orange and its cream enamel gray.
static func wipe_stop() -> ArrayMesh:
	if _built.has("wipe_stop"):
		return _built["wipe_stop"]
	var mesh := ArrayMesh.new()
	var from: ArrayMesh = MoonProps.wipe_stop()
	var red: Color = MoonLook.DEIMOS_HAB_SKIRT
	for surface: int in from.get_surface_count():
		var arrays: Array = from.surface_get_arrays(surface)
		if arrays[Mesh.ARRAY_COLOR] != null:
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for i: int in colors.size():
				var tint: Color = colors[i]
				# How much of the red is in it. The rest is enamel, steel or shade, and turns a little bluer.
				var share: float = clampf((tint.r - tint.b) / maxf(red.r - red.b, 0.01), 0.0, 1.0)
				var gray: float = tint.get_luminance()
				colors[i] = Color(gray * 0.86, gray * 0.95, gray * 1.08).lerp(ORANGE * clampf(gray / red.get_luminance(), 0.6, 1.1), smoothstep(0.35, 0.75, share))
			arrays[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(surface, from.surface_get_material(surface))
	_built["wipe_stop"] = mesh
	return mesh


## What stays when the bulkhead is open: a rounded header and two slim posts against the walls.
static func door_frame() -> ArrayMesh:
	return _made("door_frame", func(k: Kit) -> void:
		var half: float = DOOR.z * 0.5
		k.box(Vector3(0, DOOR.y - HEADER_M * 0.5 + 0.02, 0), Vector3(0.74, HEADER_M, DOOR.z - 0.02), SHELL_DARK, 0.11)
		for side: float in [-1, 1]:
			k.box(Vector3(0, (DOOR.y - HEADER_M) * 0.5 + 0.06, side * (half - POST_M * 0.5 - 0.005)), Vector3(0.7, DOOR.y - HEADER_M + 0.1, POST_M), SHELL_DARK, 0.05)
			k.box(Vector3(side * 0.36, DOOR.y - HEADER_M * 0.5 + 0.02, 0), Vector3(0.05, 0.1, 1.9), ORANGE, 0.02)
			for z: float in [-1.15, 1.15]:
				k.ball(Vector3(side * 0.37, DOOR.y - HEADER_M * 0.5 + 0.02, z), 0.045, STEEL, 8))


## Two cold-store leaves with a seam between them, the same on both sides. The wheel locks both.
static func cold_door() -> ArrayMesh:
	return _made("cold_door", func(k: Kit) -> void:
		var high: float = DOOR.y - HEADER_M - 0.03
		var wide: float = DOOR.z * 0.5 - POST_M - 0.02
		# The soft seal is one dark slab: it shows round both leaves and in the seam.
		k.box(Vector3(0, high * 0.5, 0), Vector3(0.24, high, wide * 2.0), INK, 0.05)
		for leaf: float in [-1, 1]:
			var z: float = leaf * wide * 0.5
			k.box(Vector3(0, high * 0.5 + 0.01, z + leaf * 0.005), Vector3(0.36, high - 0.13, wide - 0.1), SHELL, 0.09)
		for face: float in [-1, 1]:
			for leaf: float in [-1, 1]:
				var z: float = leaf * wide * 0.52
				# A frosted window in a thick frame, a ribbed lower panel and a kick plate.
				k.box(Vector3(face * 0.175, 2.5, z), Vector3(0.09, 0.62, 0.74), SHELL_DARK, 0.08)
				k.box(Vector3(face * 0.205, 2.5, z), Vector3(0.05, 0.42, 0.54), FROST, 0.07, 0, 0.28)
				k.box(Vector3(face * 0.225, 2.36, z - 0.1), Vector3(0.03, 0.09, 0.26), Color.WHITE, 0.03)
				k.box(Vector3(face * 0.225, 2.42, z + 0.13), Vector3(0.03, 0.06, 0.16), Color.WHITE, 0.02)
				for rib: int in 3:
					k.box(Vector3(face * 0.18, 0.72 + 0.17 * rib, z + leaf * 0.06), Vector3(0.06, 0.07, 0.72), SHELL_DARK, 0.025)
				k.box(Vector3(face * 0.18, 0.28, z), Vector3(0.05, 0.3, wide - 0.22), ORANGE, 0.03)
				for hinge: float in [0.95, 2.75]:
					k.rod(Vector3(face * 0.2, hinge - 0.13, leaf * (wide - 0.09)), Vector3(face * 0.2, hinge + 0.13, leaf * (wide - 0.09)), 0.055, STEEL)
			# The wheel sits over the seam on a round plate.
			var lock := Kit.new(DUST)
			lock.can(Vector3.ZERO, 0.24, 0.07, SHELL_DARK, 0.03, 18, 0, Color(0, 0, 0, 0), 0.0)
			lock.can(Vector3.UP * 0.05, 0.075, 0.14, STEEL, 0.02, 10, 0, Color(0, 0, 0, 0), 0.0)
			lock.lathe(Vector3.UP * 0.15, _hoop(0.29, 0.042), ORANGE, [], 20, 0, 0)
			for spoke: int in 4:
				var way := Vector3(cos(TAU * spoke / 4.0 + 0.5), 0, sin(TAU * spoke / 4.0 + 0.5))
				lock.rod(Vector3.UP * 0.15, Vector3.UP * 0.15 + way * 0.28, 0.03, ORANGE, 6)
			k.join(lock, _pose(Vector3(face * 0.16, 1.55, 0), Vector3(0, 0, -90.0 * face))))


## A loading plate, low enough to step over: a lip all round and rollers for the crate to run on. The rollers' tops are 0.16 up.
static func dock() -> ArrayMesh:
	return _made("dock", func(k: Kit) -> void:
		k.box(Vector3(0, 0.05, 0), Vector3(1.8, 0.1, 1.6), SHELL_DARK, 0.045)
		k.box(Vector3(0, 0.08, 0), Vector3(1.46, 0.06, 1.3), INK, 0.02)
		for side: float in [-1, 1]:
			k.box(Vector3(side * 0.82, 0.12, 0), Vector3(0.15, 0.2, 1.6), SHELL, 0.05)
			k.box(Vector3(side * 0.82, 0.215, 0), Vector3(0.09, 0.025, 1.3), ORANGE, 0.012)
			for z: float in [-0.7, 0.7]:
				k.can(Vector3(side * 0.82, 0.2, z), 0.06, 0.05, STEEL, 0.02, 8)
		k.box(Vector3(0, 0.1, -0.74), Vector3(1.56, 0.16, 0.12), SHELL, 0.05)
		for i: int in 6:
			var z: float = -0.55 + 0.22 * i
			k.rod(Vector3(-0.74, 0.09, z), Vector3(0.74, 0.09, z), 0.07, STEEL, 10)
		for i: int in 5:
			k.box(Vector3(-0.56 + 0.28 * i, 0.1, 0.74), Vector3(0.15, 0.03, 0.1), ORANGE, 0.012, 24))


## The colony's cold crate. Its middle is at y = 0, as the crate's node stands.
static func store_crate() -> ArrayMesh:
	return _made("store_crate", func(k: Kit) -> void:
		var c := Kit.new(DUST)
		var body := Color(0.80, 0.84, 0.86)
		c.box(Vector3(0, 0.39, 0), Vector3(1.1, 0.64, 0.9), body, 0.08)
		c.box(Vector3(0, 0.06, 0), Vector3(1.14, 0.12, 0.94), SHELL_DARK, 0.04)
		c.box(Vector3(0, 0.71, 0), Vector3(1.13, 0.05, 0.93), INK, 0.02)
		c.box(Vector3(0, 0.81, 0), Vector3(1.18, 0.17, 0.98), body, 0.075)
		c.box(Vector3(0, 0.905, 0), Vector3(0.74, 0.04, 0.54), SHELL, 0.018)
		for x: float in [-1, 1]:
			for z: float in [-1, 1]:
				c.box(Vector3(x * 0.52, 0.38, z * 0.42), Vector3(0.16, 0.6, 0.16), ORANGE, 0.05)
			# Handles on the ends, latches on the long sides.
			c.rod(Vector3(x * 0.59, 0.52, -0.17), Vector3(x * 0.59, 0.52, 0.17), 0.03, INK)
			for z: float in [-0.17, 0.17]:
				c.rod(Vector3(x * 0.53, 0.52, z), Vector3(x * 0.59, 0.52, z), 0.03, INK, 6)
			for z: float in [-1, 1]:
				c.box(Vector3(x * 0.3, 0.7, z * 0.475), Vector3(0.13, 0.2, 0.05), STEEL, 0.02)
			c.join(_flake(0.15), _pose(Vector3(0, 0.36, x * 0.445), Vector3(90.0 * x, 0, 0)))
			c.join(_flake(0.11), _pose(Vector3(x * 0.545, 0.27, 0), Vector3(0, 0, -90.0 * x)))
		k.join(c, _pose(Vector3.DOWN * CRATE.y * 0.5)))


## A snowflake on a round badge, lying flat with its back at y = 0.
static func _flake(radius: float) -> Kit:
	var k := Kit.new(DUST)
	k.can(Vector3.ZERO, radius * 1.35, 0.02, SHELL_DARK, 0.008, 16, 0, Color(0, 0, 0, 0), 0)
	for i: int in 3:
		k.box(Vector3.UP * 0.024, Vector3(radius * 2.1, 0.014, radius * 0.22), Color.WHITE, 0.005, 60.0 * i, 0, Vector3.ZERO, 0)
	return k


## The desk every bed instrument stands on, its front at +Z.
static func _desk(k: Kit) -> void:
	k.box(Vector3(0, 0.06, 0), Vector3(1.2, 0.12, 0.96), INK, 0.05)
	k.box(Vector3(0, 0.36, -0.03), Vector3(1.08, 0.56, 0.8), SHELL, 0.11)
	k.box(Vector3(0, 0.66, 0), Vector3(1.24, 0.13, 0.98), SHELL_DARK, 0.06)
	k.box(Vector3(0, 0.725, -0.04), Vector3(1.04, 0.05, 0.74), INK, 0.022)
	for side: float in [-1, 1]:
		k.box(Vector3(side * 0.54, 0.34, 0.02), Vector3(0.06, 0.34, 0.5), ORANGE, 0.028)
		for i: int in 3:
			k.box(Vector3(side * 0.3, 0.24 + 0.09 * i, 0.37), Vector3(0.26, 0.035, 0.03), INK, 0.012)


## The housing the bed light sits in: a hood on the desk's front edge.
static func _light_seat(k: Kit) -> void:
	k.box(Vector3(0, 0.84, 0.41), Vector3(0.84, 0.3, 0.16), SHELL, 0.07)
	k.box(Vector3(0, 0.86, 0.475), Vector3(0.74, 0.21, 0.06), INK, 0.028)


## The console of one bed instrument, with the instrument in its cradle.
static func bed(instrument: String) -> ArrayMesh:
	return _made("bed_" + instrument, _bed.bind(instrument))


static func _bed(k: Kit, instrument: String) -> void:
	_desk(k)
	_light_seat(k)
	match instrument:
		"gauge":
			_gauge(k)
		"thermometer":
			_thermometer(k)
		"scale":
			_scale(k)


## A big dial leaning back in a fork.
static func _gauge(k: Kit) -> void:
	for side: float in [-1, 1]:
		k.box(Vector3(side * 0.37, 0.88, -0.1), Vector3(0.09, 0.34, 0.2), STEEL, 0.04)
		k.ball(Vector3(side * 0.41, 0.98, -0.1), 0.06, ORANGE, 8)
	var dial := Kit.new(DUST)
	dial.can(Vector3.DOWN * 0.09, 0.31, 0.14, SHELL_DARK, 0.05, 20, 0, Color(0, 0, 0, 0), 0)
	dial.lathe(Vector3.UP * 0.05, _hoop(0.29, 0.042), ORANGE, [], 20, 0, 0)
	dial.can(Vector3.UP * 0.03, 0.27, 0.03, CREAM, 0.005, 20, 0, Color(0, 0, 0, 0), 0)
	for i: int in 7:
		var angle: float = deg_to_rad(-210.0 + 40.0 * i)
		var tint: Color = RED if i > 4 else INK
		dial.box(Vector3(cos(angle) * 0.2, 0.063, sin(angle) * 0.2), Vector3(0.075, 0.014, 0.028), tint, 0.005, -rad_to_deg(angle), 0, Vector3.ZERO, 0)
	dial.box(Vector3(0.05, 0.075, -0.06), Vector3(0.2, 0.014, 0.034), RED, 0.005, 50, 0, Vector3.ZERO, 0)
	dial.can(Vector3.UP * 0.06, 0.045, 0.035, INK, 0.012, 10, 0, Color(0, 0, 0, 0), 0)
	k.join(dial, _pose(Vector3(0, 0.98, -0.1), Vector3(48, 0, 0)))


## A thick glass thermometer leaning on a marked board, its bulb in a cup.
static func _thermometer(k: Kit) -> void:
	var board := Kit.new(DUST)
	board.box(Vector3(0, 0.28, -0.05), Vector3(0.5, 0.62, 0.07), CREAM, 0.033, 0, 0, Vector3.ZERO, 0)
	board.box(Vector3(0, 0.28, -0.075), Vector3(0.58, 0.7, 0.06), SHELL_DARK, 0.028, 0, 0, Vector3.ZERO, 0)
	for i: int in 5:
		for side: float in [-1, 1]:
			board.box(Vector3(side * 0.155, 0.16 + 0.095 * i, -0.012), Vector3(0.1 if i % 2 == 0 else 0.06, 0.022, 0.016), INK, 0.007, 0, 0, Vector3.ZERO, 0)
	board.rod(Vector3(0, 0.08, 0.02), Vector3(0, 0.56, 0.02), 0.062, FROST, 12)
	board.rod(Vector3(0, 0.05, 0.055), Vector3(0, 0.38, 0.055), 0.042, RED, 10)
	board.ball(Vector3(0, 0.05, 0.04), 0.115, RED, 14)
	for y: float in [0.2, 0.5]:
		board.box(Vector3(0, y, 0.01), Vector3(0.18, 0.045, 0.16), STEEL, 0.02, 0, 0, Vector3.ZERO, 0)
	k.join(board, _pose(Vector3(0, 0.74, -0.06), Vector3(-34, 0, 0)))
	k.box(Vector3(0, 0.79, 0.16), Vector3(0.42, 0.11, 0.18), STEEL, 0.045)
	for side: float in [-1, 1]:
		k.rod(Vector3(side * 0.24, 0.74, -0.32), Vector3(side * 0.24, 1.08, -0.3), 0.035, STEEL)


## A balance: two pans on a beam.
static func _scale(k: Kit) -> void:
	k.can(Vector3(0, 0.74, -0.1), 0.17, 0.06, STEEL, 0.02, 14)
	k.lathe(Vector3(0, 0.78, -0.1), PackedVector2Array([Vector2(0.09, 0), Vector2(0.045, 0.08), Vector2(0.04, 0.32), Vector2(0, 0.33)]), ORANGE, [], 12)
	k.rod(Vector3(-0.42, 1.12, -0.1), Vector3(0.42, 1.12, -0.1), 0.036, ORANGE)
	k.ball(Vector3(0, 1.13, -0.1), 0.07, CREAM, 12)
	for side: float in [-1, 1]:
		var hook := Vector3(side * 0.4, 1.12, -0.1)
		k.ball(hook, 0.05, STEEL, 8)
		for i: int in 3:
			var way: float = TAU * i / 3.0 + 0.5
			k.rod(hook, Vector3(side * 0.37 + cos(way) * 0.17, 0.89, -0.1 + sin(way) * 0.17), 0.012, STEEL, 5)
		k.lathe(Vector3(side * 0.37, 0.82, -0.1), PackedVector2Array([Vector2(0, 0), Vector2(0.13, 0.01), Vector2(0.21, 0.08), Vector2(0.19, 0.085),
			Vector2(0.12, 0.035), Vector2(0, 0.03)]), CREAM, [STEEL, CREAM, ORANGE, CREAM, CREAM], 16)
	k.can(Vector3(0.37, 0.85, -0.1), 0.07, 0.1, INK, 0.02, 10)
	k.ball(Vector3(-0.37, 0.92, -0.1), 0.075, RED, 10)


## The lit bar of a calibrated bed. Its middle is at y = 0.
static func bed_light() -> ArrayMesh:
	return _made("light_bar", func(k: Kit) -> void:
		k.box(Vector3.ZERO, Vector3(0.66, 0.15, 0.06), MoonLook.SCREEN_GLOW, 0.028, 0, 0.9))


## The release: round and orange with one big lever, where the beds are square and gray. Its lever is on the side of the room, +X.
static func release() -> ArrayMesh:
	return _made("release", func(k: Kit) -> void:
		k.can(Vector3.ZERO, 0.56, 0.12, INK, 0.04, 20)
		k.lathe(Vector3.UP * 0.1, PackedVector2Array([Vector2(0.48, 0), Vector2(0.44, 0.07), Vector2(0.36, 0.18), Vector2(0.34, 0.42), Vector2(0.44, 0.54),
			Vector2(0.47, 0.6), Vector2(0.44, 0.67), Vector2(0, 0.67)]), ORANGE, [ORANGE, ORANGE, SHELL, ORANGE, ORANGE, ORANGE, SHELL_DARK], 22)
		# Warning marks lie flat round the foot.
		for i: int in 8:
			var way: float = TAU * i / 8.0
			k.box(Vector3(cos(way) * 0.515, 0.118, sin(way) * 0.515), Vector3(0.07, 0.016, 0.16), CREAM, 0.006, -rad_to_deg(way), 0, Vector3.ZERO, 0)
		# A slotted gate, and the lever thrown toward the room.
		k.box(Vector3(0.02, 0.82, 0), Vector3(0.66, 0.13, 0.4), CREAM, 0.06)
		k.box(Vector3(0.02, 0.885, 0), Vector3(0.5, 0.03, 0.13), INK, 0.012)
		k.rod(Vector3(-0.1, 0.84, 0), Vector3(0.2, 1.16, 0), 0.055, STEEL, 10)
		k.rod(Vector3(0.2, 1.16, -0.2), Vector3(0.2, 1.16, 0.2), 0.085, RED, 12)
		for side: float in [-1, 1]:
			k.ball(Vector3(0.2, 1.16, side * 0.2), 0.092, RED, 12)
			k.ball(Vector3(-0.26, 0.8, side * 0.29), 0.055, STEEL, 8))


# --- Deimos ----------------------------------------------------------------------------------

## A gas canister strapped to the wall's top. Its middle is at y = 0, as the old drum's was.
static func canister() -> ArrayMesh:
	return _made("canister", func(k: Kit) -> void:
		var low: float = -CANISTER_M * 0.5
		var enamel: Color = MoonLook.DEIMOS_HAB_BODY
		var trim: Color = MoonLook.DEIMOS_HAB_SKIRT
		k.lathe(Vector3.UP * low, PackedVector2Array([Vector2(0.27, 0.0), Vector2(0.3, 0.03), Vector2(0.3, 0.1), Vector2(0.25, 0.12)]), INK, [], 18, 0, 0)
		k.lathe(Vector3.UP * low, PackedVector2Array([Vector2(0.25, 0.08), Vector2(0.31, 0.15), Vector2(0.32, 0.22), Vector2(0.32, 0.34), Vector2(0.32, 0.46),
			Vector2(0.32, 0.56), Vector2(0.295, 0.65), Vector2(0.22, 0.72), Vector2(0.11, 0.755), Vector2(0, 0.76)]), enamel,
			[enamel, enamel, enamel, trim, enamel, enamel, enamel, enamel, enamel], 18, 0, 0)
		for y: float in [0.24, 0.55]:
			k.lathe(Vector3.UP * (low + y), PackedVector2Array([Vector2(0.318, -0.028), Vector2(0.34, -0.02), Vector2(0.34, 0.02), Vector2(0.318, 0.028)]), STEEL, [], 18, 0, 0)
		# The valve in its guard.
		k.can(Vector3.UP * (low + 0.74), 0.06, 0.09, STEEL, 0.015, 10, 0, Color(0, 0, 0, 0), 0)
		k.lathe(Vector3.UP * (low + 0.85), _hoop(0.085, 0.025), RED, [], 12, 0, 0)
		k.rod(Vector3(-0.08, low + 0.85, 0), Vector3(0.08, low + 0.85, 0), 0.02, RED, 6)
		# Lugs and straps down to the wall on four sides.
		for i: int in 4:
			var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4.0)
			k.rod(way * 0.33 + Vector3.UP * (low + 0.55), way * 0.5 + Vector3.UP * (low + 0.03), 0.022, STEEL, 6)
			k.box(way * 0.5 + Vector3.UP * (low + 0.025), Vector3(0.17, 0.05, 0.15), INK, 0.02, 90.0 * i, 0, Vector3.ZERO, 0)
			k.ball(way * 0.34 + Vector3.UP * (low + 0.55), 0.036, STEEL, 6))


# --- Burrow End's beds ------------------------------------------------------------------------

const BED_M: float = BurrowEndRoom.BAY_M - 0.2
const TOP_M: float = BurrowEndRoom.SOIL_TOP_M
## Nothing of a bed may stand higher. The glass is at 0.55.
const BED_HIGHEST_M: float = 0.5
const BED_STEPS: int = 30
const EARTH := Color("#8a5c3f")
const EARTH_LIGHT := Color("#b98358")
const EARTH_DAMP := Color("#3d271e")
const PEBBLE := Color("#a8988a")
## Hills and hollows of the soil: where, how wide, how high. They keep to what the young never walk on.
const HILLS: Array[Vector4] = [
	Vector4(0.36, -0.12, 0.52, 0.17), Vector4(0.12, 0.42, 0.36, 0.08), Vector4(-1.62, -0.95, 0.5, 0.15), Vector4(-1.7, 0.5, 0.42, 0.11),
	Vector4(1.72, 0.7, 0.4, 0.12), Vector4(1.74, -0.7, 0.36, 0.1), Vector4(-0.55, 1.72, 0.36, 0.09), Vector4(0.72, 1.75, 0.34, 0.1),
	Vector4(-1.75, 1.7, 0.4, 0.1), Vector4(0.45, -0.75, 0.3, -0.07), Vector4(0.6, 0.62, 0.25, -0.06),
]


## How high the soil of a bed stands, from its middle. Flat where the young sit and walk and where the doors are.
static func soil_height(x: float, z: float) -> float:
	var at := Vector2(x, z)
	var rise: float = 0.022 * sin(x * 7.3 + z * 3.1) + 0.016 * sin(z * 8.9 - x * 2.3)
	for hill: Vector4 in HILLS:
		var near: float = 1.0 - at.distance_squared_to(Vector2(hill.x, hill.y)) / (hill.z * hill.z)
		if near > 0.0:
			rise += hill.w * near * near * (3.0 - 2.0 * near)
	return TOP_M + minf(rise, 0.18) * _free(at) - 0.001


## 0 on the young's ground, 1 clear of it.
static func _free(at: Vector2) -> float:
	var clear: float = at.distance_to(BurrowHomes.START) - 0.78
	var last: Vector2 = BurrowHomes.START
	for next: Vector2 in BurrowHomes.PATH:
		clear = minf(clear, at.distance_to(Geometry2D.get_closest_point_to_segment(at, last, next)) - 0.24)
		last = next
	for mouth: Vector2 in BurrowHomes.MOUTHS:
		clear = minf(clear, at.distance_to(mouth) - 0.3)
	# The post of the label stands in level soil too.
	clear = minf(clear, at.distance_to(Vector2(-0.95, -1.85)) - 0.12)
	return smoothstep(0.15, 0.4, clear)


## The soil of one bed: a soft uneven top with pebbles and clumps, damp along the west and north.
static func soil() -> ArrayMesh:
	return _made("soil", func(k: Kit) -> void:
		var half: float = BED_M * 0.5
		for i: int in BED_STEPS + 1:
			for j: int in BED_STEPS + 1:
				var x: float = lerpf(-half, half, float(j) / BED_STEPS)
				var z: float = lerpf(half, -half, float(i) / BED_STEPS)
				var y: float = soil_height(x, z)
				k.point(Vector3(x, y, z), _earth(x, y, z))
			k.row(BED_STEPS + 1, i == 0, false)
		k.end_part()
		var dice := RandomNumberGenerator.new()  # Its own dice: the farm's stay as they are.
		dice.seed = 639
		var placed: int = 0
		while placed < 34:
			var x: float = dice.randf_range(-half + 0.12, half - 0.12)
			var z: float = dice.randf_range(-half + 0.12, half - 0.12)
			var size: float = dice.randf_range(0.03, 0.075)
			var clod: bool = dice.randf() < 0.6
			if _free(Vector2(x, z)) < 0.5:
				continue
			var tint: Color = _earth(x, TOP_M + 0.12, z) if clod else PEBBLE.darkened(dice.randf_range(0.0, 0.35))
			k.join(_lump(size, tint), Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(1.0, 0.62, dice.randf_range(0.7, 1.0))), Vector3(x, minf(soil_height(x, z) + size * 0.2, BED_HIGHEST_M - size * 0.62), z)))
			placed += 1)


static func _earth(x: float, y: float, z: float) -> Color:
	var damp: float = smoothstep(0.1, 1.5, -(x + z) * 0.5 + 0.16 * sin(x * 4.0) + 0.12 * sin(z * 5.0))
	var speck: float = 0.035 * sin(x * 31.0 + z * 17.0) + 0.03 * sin(z * 43.0 - x * 23.0)
	var tint: Color = EARTH.lerp(EARTH_LIGHT, clampf((y - TOP_M) * 7.0 + 0.1, 0.0, 1.0)).lerp(EARTH_DAMP, damp * 0.8)
	return tint.lightened(speck) if speck > 0.0 else tint.darkened(-speck * 2.0)


static func _lump(radius: float, tint: Color) -> Kit:
	var k := Kit.new(tint)
	k.ball(Vector3.ZERO, radius, tint, 7)
	return k


## A burrow just dug: a rounded mouth whose roof leans over the hole, and the earth thrown out before it.
## Its middle is the burrow's, on the soil. The mouth looks at the camera, which never turns.
static func dug() -> ArrayMesh:
	return _made("dug", func(k: Kit) -> void:
		var round_steps: int = 26
		# Rings from the foot over the crest into the hole: how wide, and how high at the back and at the front.
		var rings: Array[Vector3] = [Vector3(0.66, -0.02, -0.02), Vector3(0.58, 0.035, 0.015), Vector3(0.48, 0.115, 0.03), Vector3(0.38, 0.165, 0.04),
			Vector3(0.29, 0.178, 0.038), Vector3(0.21, 0.162, 0.025), Vector3(0.2, 0.12, 0.014), Vector3(0.22, 0.05, 0.008), Vector3(0.2, 0.006, 0.006)]
		for ring: int in rings.size():
			for i: int in round_steps:
				var angle: float = TAU * i / round_steps
				var back: float = smoothstep(-0.75, 0.45, cos(angle))
				var lumpy: float = 1.0 + (0.05 * sin(angle * 3.0 + 1.0) + 0.035 * sin(angle * 7.0)) * (1.0 if ring < 5 else 0.3)
				# The roof leans over the hole at the back only.
				var wide: float = rings[ring].x * lumpy
				if ring in [4, 5, 6]:
					wide = lerpf(0.25, wide, back)
				var high: float = lerpf(rings[ring].z, rings[ring].y, back) * (lumpy if ring < 5 else 1.0)
				var tint: Color = EARTH_LIGHT.lerp(EARTH, clampf((ring - 2) / 3.0, 0.0, 1.0)) if ring < 6 else EARTH_DAMP.lerp(Color(0.05, 0.03, 0.03), (ring - 5) / 3.0)
				k.point(Vector3(cos(angle + PI * 0.75) * wide, high, -sin(angle + PI * 0.75) * wide), tint)
			k.row(round_steps, ring == 0)
		k.point(Vector3(0, 0.006, 0), Color(0.03, 0.02, 0.02))
		k.row(1)
		k.end_part()
		# The thrown-out earth lies in a fan toward the camera.
		for heap: Vector4 in [Vector4(0.56, 0.52, 0.3, 0.13), Vector4(0.22, 0.72, 0.23, 0.09), Vector4(0.76, 0.18, 0.22, 0.095), Vector4(0.86, 0.66, 0.17, 0.06)]:
			var pile := Kit.new(EARTH)
			pile.lathe(Vector3.ZERO, PackedVector2Array([Vector2(1, -0.1), Vector2(0.86, 0.35), Vector2(0.55, 0.8), Vector2(0.2, 1), Vector2(0, 1.02)]), EARTH_LIGHT, [EARTH, EARTH, EARTH_LIGHT, EARTH_LIGHT], 12, 0, 0)
			k.join(pile, Transform3D(Basis.from_scale(Vector3(heap.z, heap.w, heap.z)), Vector3(heap.x, 0, heap.y)))
		for clod: Vector4 in [Vector4(0.36, 0.07, 0.36, 0.05), Vector4(0.62, 0.09, 0.44, 0.06), Vector4(0.44, 0.09, 0.62, 0.045), Vector4(0.14, 0.065, 0.74, 0.04),
				Vector4(0.8, 0.07, 0.24, 0.045), Vector4(0.98, 0.02, 0.5, 0.04), Vector4(0.62, 0.02, 0.88, 0.035), Vector4(-0.36, 0.14, -0.1, 0.045), Vector4(0.02, 0.15, -0.36, 0.04)]:
			k.join(_lump(clod.w, EARTH if clod.w > 0.042 else PEBBLE), Transform3D(Basis.IDENTITY, Vector3(clod.x, clod.y, clod.z))))


## The label's board, 3.0 by 1.06: a dark face in a round-cornered frame. Its middle is at zero and its face looks at +Z.
static func board(size: Vector2, face: Color, rim: Color) -> ArrayMesh:
	return _made(_key("board", [size, face, rim]), func(k: Kit) -> void:
		var corner: float = 0.17
		var thick: float = 0.045
		var line: PackedVector2Array = _round_rect(size - Vector2.ONE * thick, corner)
		# Back, edge and face are one closed plate.
		for layer: Vector2 in [Vector2(0, -0.03), Vector2(1, -0.03), Vector2(1, 0.03), Vector2(0, 0.03)]:
			for point: Vector2 in line:
				k.point(Vector3(point.x * layer.x, point.y * layer.x, layer.y), face)
			k.row(line.size(), layer.x == 0.0 and layer.y < 0.0)
		k.end_part()
		# The frame is a round rod led along the edge. It is flatter behind, so the board stays inside its bed.
		for i: int in line.size() + 1:
			var here: Vector2 = line[i % line.size()]
			var ahead: Vector2 = (line[(i + 1) % line.size()] - line[posmod(i - 1, line.size())]).normalized()
			var out := Vector3(ahead.y, -ahead.x, 0)
			for step: int in 8:
				var angle: float = -TAU * step / 8.0
				k.point(Vector3(here.x, here.y, 0) + out * cos(angle) * thick * 0.5 + Vector3.BACK * sin(angle) * (0.055 if angle < -PI else 0.034), rim)
			k.row(8, i == 0)
		k.end_part()
		for x: float in [-1, 1]:
			for y: float in [-1, 1]:
				k.ball(Vector3(x * (size.x * 0.5 - 0.075), y * (size.y * 0.5 - 0.075), 0.02), 0.045, BurrowEndRoom.CREAM, 8))


## The corners go counterclockwise, seen from +Z.
static func _round_rect(size: Vector2, corner: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for quarter: int in 4:
		var middle := Vector2(1 if quarter in [0, 3] else -1, 1 if quarter < 2 else -1) * (size * 0.5 - Vector2.ONE * corner)
		for i: int in 5:
			line.append(middle + Vector2.from_angle(PI * 0.5 * (quarter + i / 4.0)) * corner)
	return line


## The board's round post, 0.6 high, with a cap. The earth at its foot lies toward +Z, off the pane behind it.
static func post(tint: Color) -> ArrayMesh:
	return _made(_key("post", [tint]), func(k: Kit) -> void:
		k.can(Vector3.DOWN * 0.05, 0.05, 0.63, tint, 0.015, 10, 0, Color(0, 0, 0, 0), 0)
		k.ball(Vector3.UP * 0.6, 0.06, tint, 10)
		k.join(_lump(0.13, EARTH), Transform3D(Basis.from_scale(Vector3(1, 0.4, 1)), Vector3.BACK * 0.07)))


## A round hoop for lathe(): `radius` to the middle of its rod. It runs counterclockwise, so its faces look out.
static func _hoop(radius: float, thick: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i: int in 9:
		var angle: float = TAU * i / 8.0
		line.append(Vector2(radius + cos(angle) * thick, sin(angle) * thick))
	return line
