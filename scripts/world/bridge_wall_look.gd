class_name BridgeWallLook
extends RefCounted
## Fitted sandstone on a dark core. The openings go through the core too, so water
## shows through from either bank. All heights here are above the wall's foot.

const HALF: float = WestRiver.BRIDGE_WALL_LONG_M * 0.5
const DEPTH: float = WestRiver.BRIDGE_WALL_THICK_M * 0.5
const SPAN: float = WestRiver.BRIDGE_WALL_LONG_M / WestRiver.BRIDGE_WALL_PARTS
const SPRING: float = 1.63
const ARCH: float = 0.32
const COURSE: float = 2.14
const JOINT := Color("#684148")
const STONE: Array[Color] = [Color("#af7260"), Color("#ce8867"), Color("#bd7961"), Color("#d99c77")]
const CAP := Color("#f4c68c")
const DUST := Color("#d48c61")

var _st: SurfaceTool = UmbraCamp._begin()


static func mesh(river_side: float) -> ArrayMesh:
	var wall := BridgeWallLook.new()
	wall._courses(river_side)
	wall._st.generate_normals()
	wall._st.set_material(VoxelRock.material())
	return wall._st.commit()


func _courses(side: float) -> void:
	var left: float = -HALF
	for bay: int in 4:
		var right: float = (bay - 1) * 3.0 - ARCH if bay < 3 else HALF
		_core(left, right, 0.0, COURSE)
		for row: int in 3:
			_row(left, right, row * COURSE / 3, (row + 1) * COURSE / 3, row + bay, 2 + (row + bay) % 2)
		_drift(left, right, side)
		if bay < 3:
			_drain(right + ARCH)
		left = right + ARCH * 2.0
	for part: int in WestRiver.BRIDGE_WALL_PARTS:
		var x: float = part * SPAN - HALF
		var climb: Vector2 = WestRiver.BRIDGE_WALL_ROAD_Y
		var top: float = lerpf(climb.x, climb.y, (part + 0.5) / WestRiver.BRIDGE_WALL_PARTS)
		top += WestRiver.BRIDGE_WALL_OVER_M - WestRiver.BRIDGE_WALL_FOOT_Y
		_core(x, x + SPAN, COURSE, top - 0.12)
		var rows: int = 1 if part < 2 else 2
		var rise: float = (top - 0.24 - COURSE) / rows
		for row: int in rows:
			_row(x, x + SPAN, COURSE + row * rise, COURSE + (row + 1) * rise, part + row, 3 - row)
		_row(x, x + SPAN, top - 0.24, top, part, 2, true)


## Drifts bank up against the river face just above the waterline.
func _drift(left: float, right: float, side: float) -> void:
	var last := PackedVector3Array()
	for i: int in 13:
		var t: float = i / 12.0
		var x: float = lerpf(left, right, t if side > 0 else 1.0 - t)
		var amount: float = sin(PI * t) * (0.76 + 0.23 * sin(x * 7.0))
		var p := Vector3(x, 1.4, side * (DEPTH - 0.052))
		var row := PackedVector3Array([p, p + Vector3(0, 0.088, side * (0.012 + amount * 0.084)),
				p + Vector3(0, 0.15 + 0.08 * amount, side * (0.01 + amount * 0.06)),
				p + Vector3.UP * (0.17 + 0.21 * amount)])
		if i > 0:
			for j: int in 3:
				_quad(last[j], last[j + 1], row[j + 1], row[j], DUST.darkened(0.10 * (2 - j)))
		last = row


func _core(left: float, right: float, low: float, high: float) -> void:
	# Stop short of the bevel so the joints stay recessed.
	var at := Vector3((left + right) * 0.5, (low + high) * 0.5, 0)
	UmbraCamp._panel(_st, at, Vector2(right - left, high - low), 0.34, JOINT)


func _row(left: float, right: float, low: float, high: float, key: int, count: int, cap: bool = false) -> void:
	var x: float = left
	for i: int in count:
		var next: float = lerpf(left, right, float(i + 1) / count)
		if i < count - 1:
			next += 0.145 * sin(key * 2.4 + i * 1.8)
		var tint: Color = CAP if cap else STONE[(key * 3 + i) % STONE.size()]
		_stone(x, next, low, high, tint, cap)
		x = next


## A chamfer around each face. Eight points leave broad flats between the soft corners.
func _stone(left: float, right: float, low: float, high: float, tint: Color, cap: bool) -> void:
	var wide: float = (right - left) * 0.5 - 0.009
	var tall: float = (high - low) * 0.5 - 0.009
	var depth: float = DEPTH if cap else DEPTH - 0.016 - 0.009 * sin(left * 5.0)
	var bevel: float = minf(0.079, tall * 0.53)
	var center := Vector3(left + wide + 0.009, low + tall + 0.009, 0)
	var last := PackedVector3Array()
	for layer: int in 4:
		var face: bool = layer == 0 or layer == 3
		var sign_z: float = 1.0 if layer < 2 else -1.0
		var z: float = sign_z * (depth if face else depth - bevel)
		var ring := PackedVector3Array()
		for i: int in 8:
			var corner := Vector2(1 if i in [0, 1, 6, 7] else -1, 1 if i < 4 else -1)
			var cut: float = bevel * (1.1 + 0.23 * sin(i * 5.0 + left * 4.0))
			var p: Vector2 = Vector2(wide, tall) - (Vector2.DOWN if i in [0, 3, 4, 7] else Vector2.RIGHT) * cut
			if face:
				p -= Vector2.ONE * bevel * 0.63
			p *= corner
			var tilt: float = 0.025 if cap else 0.022 * sin(left * 7.0 + high)
			ring.append(center + Vector3(p.x, p.y + tilt * p.x, z))
		for i: int in 8:
			var j: int = (i + 1) % 8
			if face:
				UmbraCamp._tri(_st, center + Vector3.BACK * z, ring[j if layer == 0 else i], ring[i if layer == 0 else j], tint)
			if layer > 0:
				var shade: Color = tint.darkened(0.22) if i in [4, 5, 6] else tint.lightened(0.05)
				_quad(last[i], last[j], ring[j], ring[i], shade)
		last = ring


## From right to left across the arch. The soffit joins the two faces of the wall.
func _drain(x: float) -> void:
	# A lid, or the camera sees over the arch into the hollow under the next course.
	var deep: float = DEPTH - 0.015
	_quad(Vector3(x - ARCH, COURSE, -deep), Vector3(x + ARCH, COURSE, -deep),
			Vector3(x + ARCH, COURSE, deep), Vector3(x - ARCH, COURSE, deep), JOINT)
	for i: int in 8:
		var a: Vector2 = Vector2.from_angle(PI * i / 8.0)
		var b: Vector2 = Vector2.from_angle(PI * (i + 1) / 8.0)
		var p := Vector3(x + ARCH * a.x, SPRING + ARCH * a.y, 0)
		var q := Vector3(x + ARCH * b.x, SPRING + ARCH * b.y, 0)
		var near := Vector3.BACK * (DEPTH - 0.015)
		_quad(p - near, q - near, q + near, p + near, JOINT)
		for side: float in [-1.0, 1.0]:
			var u: Vector3 = (p if side > 0 else q) + near * side
			var v: Vector3 = (q if side > 0 else p) + near * side
			var up := Vector3(u.x, COURSE, u.z)
			var vp := Vector3(v.x, COURSE, v.z)
			var trim: Color = CAP.darkened(0.08 if i % 2 else 0.18)
			_quad(u, v, v.lerp(vp, 0.66), u.lerp(up, 0.66), trim)
			_quad(u.lerp(up, 0.66), v.lerp(vp, 0.66), vp, up, STONE[1])


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	UmbraCamp._tri(_st, a, b, c, tint)
	UmbraCamp._tri(_st, a, c, d, tint)
