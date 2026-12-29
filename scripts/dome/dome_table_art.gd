class_name DomeTableArt
extends RefCounted
## The little tables in the dome. Separate meshes for things a farm can be missing.

const CREAM := Color("#f8e4bb")
const HONEY := Color("#e7b371")
const CLAY := Color("#c9714f")
const WOOD := Color("#a55e43")
const BARK := Color("#693e39")
const PLUM := Color("#75445a")
const INK := Color("#392e40")
const SAGE := Color("#91ac80")
const FACE := Vector3(90, 0, 0)


static func radio(parent: Node3D) -> void:
	RoundKit.node(parent, "Tripod", "chet_tripod", _tripod)
	RoundKit.node(parent, "Radio", "chet_radio", _radio, Vector3.UP * 0.5)


static func _tripod(k: RoundKit) -> void:
	for foot: Vector3 in [Vector3(-0.175, 0, 0.11), Vector3(0.175, 0, 0.11), Vector3(0, 0, -0.166)]:
		k.lathe([Vector2(0, 0), Vector2(0.022, 0), Vector2(0.027, 0.009), Vector2(0.025, 0.045),
			Vector2(0.022, 0.055), Vector2(0, 0.055)], [BARK, BARK, WOOD, HONEY, BARK], foot, Vector3.ZERO, 8)
		k.tube([foot + Vector3.UP * 0.039, foot * 0.65 + Vector3.UP * 0.463], 0.02, WOOD, 8, 1.85)
	var rows: Array[PackedVector3Array] = []
	for section: Vector2 in [Vector2(0, 0.438), Vector2(0.93, 0.438), Vector2(1, 0.459),
			Vector2(1, 0.478), Vector2(0.94, 0.49), Vector2(0, 0.49)]:
		var row := PackedVector3Array()
		for i: int in 24:
			var a := TAU * i / 24.0
			row.append(Vector3(0.25 * cos(a) * section.x, section.y, 0.2 * sin(a) * section.x))
		rows.append(row)
	k.skin(rows, [ChetRadio.WOOD, BARK, WOOD, HONEY, WOOD.lightened(0.13)])
	# A loop of yarn over each scallop.
	rows.clear()
	for band: Vector2 in [Vector2(0, 0.486), Vector2(0.99, 0.486), Vector2(1, 0.497),
			Vector2(0.9, 0.502), Vector2(0.82, 0.502), Vector2(0, 0.502)]:
		var row := PackedVector3Array()
		for i: int in 48:
			var a := TAU * i / 48.0
			var r := band.x * (1.0 - 0.05 * cos(16 * a))
			row.append(Vector3(0.222 * cos(a) * r, band.y, 0.174 * sin(a) * r))
		rows.append(row)
	k.skin(rows, [BARK, CLAY, CREAM, CLAY, HONEY])
	for i: int in 16:
		var a := TAU * (i + 0.5) / 16.0
		var stitch: Array[Vector3] = []
		for j: int in range(-2, 3):
			var r := 1.06 - 0.06 * j * j
			stitch.append(Vector3(0.222 * r * cos(a + j * 0.074), 0.5, 0.174 * r * sin(a + j * 0.074)))
		k.tube(stitch, 0.006, CREAM, 4)


static func _radio(k: RoundKit) -> void:
	# Arch the shoulders and roll the lip back into the face.
	var outline: Array[Vector2] = [Vector2(-0.15, 0), Vector2(0.15, 0), Vector2(0.174, 0.013),
		Vector2(0.18, 0.038), Vector2(0.176, 0.148), Vector2(0.16, 0.184), Vector2(0.117, 0.212),
		Vector2(0.04, 0.225), Vector2(-0.077, 0.222), Vector2(-0.137, 0.206), Vector2(-0.17, 0.174),
		Vector2(-0.18, 0.128), Vector2(-0.178, 0.028), Vector2(-0.17, 0.009)]
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0, -0.09), Vector2(0.88, -0.09), Vector2(1, -0.066),
			Vector2(1, 0.066), Vector2(0.96, 0.09), Vector2(0.91, 0.098), Vector2(0.84, 0.096),
			Vector2(0.82, 0.083), Vector2(0, 0.083)]:
		var row := PackedVector3Array()
		for p: Vector2 in outline:
			row.append(Vector3(p.x * cut.x, (p.y - 0.11) * cut.x + 0.11, cut.y))
		rows.append(row)
	k.skin(rows, [ChetRadio.CASE, ChetRadio.CASE, SAGE, SAGE.lightened(0.14), HONEY, CREAM, WOOD, ChetRadio.CASE])
	k.tube([Vector3(-0.092, 0.211, 0), Vector3(-0.084, 0.255, 0), Vector3(-0.064, 0.271, 0),
		Vector3(0.06, 0.273, 0), Vector3(0.083, 0.258, 0), Vector3(0.092, 0.208, 0)], 0.014, BARK, 8)
	k.rod(Vector3(-0.06, 0.271, 0), Vector3(0.058, 0.273, 0), 0.018, CLAY)
	k.can(0.023, 0.016, 0.046, INK, Vector3(0.14, 0.176, -0.05), Vector3.ZERO, 8)
	var tip := Vector3(0.212, 0.535, -0.043)
	k.tube([Vector3(0.14, 0.21, -0.05), Vector3(0.15, 0.372, -0.05), tip], 0.007, ChetRadio.STEEL, 7, 0.68)
	k.ball(Vector3.ONE * 0.034, CLAY, tip, Vector3.ZERO, 8)
	_grille(k)
	_controls(k)
	_handset(k)


static func _grille(k: RoundKit) -> void:
	var hub := Vector3(-0.071, 0.108, 0.084)
	k.ring(0.073, 0.009, HONEY, hub, FACE, 16)
	k.ball(Vector3(0.148, 0.148, 0.05), ChetRadio.GRILLE, hub)
	for i: int in range(-3, 4):
		var y := 0.017 * i
		var r := sqrt(0.071 * 0.071 - y * y)
		var weave: Array[Vector3] = []
		var warp: Array[Vector3] = []
		for j: int in 7:
			var a := PI * j / 6.0
			weave.append(hub + Vector3(r * cos(a), y, 0.003 + r * 0.36 * sin(a)))
			warp.append(hub + Vector3(y, r * cos(a), 0.002 + r * 0.34 * sin(a)))
		k.tube(warp, 0.0035, WOOD, 4)
		k.tube(weave, 0.004, HONEY if i % 2 else CREAM, 4)


static func _controls(k: RoundKit) -> void:
	var dial := Vector3(0.052, 0.091, 0.092)
	k.lathe([Vector2(0, -0.013), Vector2(0.052, -0.013), Vector2(0.055, 0.006),
		Vector2(0.049, 0.014), Vector2(0.043, 0.011), Vector2(0, 0.011)], [INK, WOOD, HONEY, INK, CREAM], dial, FACE)
	for i: int in 9:
		var a := (i - 4) * 0.49
		var ray := Vector3(sin(a), cos(a), 0)
		k.rod(dial + ray * (0.026 if i % 2 == 0 else 0.032) + Vector3.BACK * 0.014,
			dial + ray * 0.04 + Vector3.BACK * 0.014, 0.0035, INK, 4)
	k.rod(dial + Vector3(-0.005, -0.009, 0.015), dial + Vector3(0.017, 0.03, 0.015), 0.0045, CLAY)
	k.can(0.026, 0.022, 0.037, INK, Vector3(0.132, 0.067, 0.08), FACE, 10)
	k.rod(Vector3(0.132, 0.067, 0.119), Vector3(0.127, 0.084, 0.119), 0.005, CREAM, 5)
	var lamp := Vector3(0.1, 0.16, 0.1)
	k.can(0.025, 0.022, 0.013, BARK, lamp - Vector3.BACK * 0.02, FACE, 9)
	k.ball(Vector3.ONE * 0.035, ChetRadio.LAMP, lamp, Vector3.ZERO, 8, RoundKit.GLOW)
	for side: int in [-1, 1]:
		var x := 0.01 * side
		k.tube([lamp + Vector3(x, -0.021, -0.01), lamp + Vector3(x, -0.018, 0.013),
			lamp + Vector3(x, 0, 0.021), lamp + Vector3(x, 0.018, 0.013), lamp + Vector3(x, 0.021, -0.01)], 0.003, HONEY, 5)


static func _handset(k: RoundKit) -> void:
	k.rod(Vector3(-0.165, 0.151, 0.012), Vector3(-0.21, 0.151, 0.012), 0.017, HONEY)
	k.lathe([Vector2(0, 0), Vector2(0.026, 0), Vector2(0.034, 0.012), Vector2(0.032, 0.034),
		Vector2(0.015, 0.052), Vector2(0.016, 0.124), Vector2(0.035, 0.141), Vector2(0.035, 0.164),
		Vector2(0.027, 0.175), Vector2(0, 0.178)], [INK, CLAY, INK, BARK, INK, BARK, INK, CLAY, INK],
		Vector3(-0.211, 0.03, 0.02), Vector3(-5, 0, 0), 10)
	var cord: Array[Vector3] = [Vector3(-0.21, 0.047, 0.04)]
	for i: int in 31:
		var a := i * TAU / 6.0
		cord.append(Vector3(-0.206 + 0.011 * cos(a), 0.03 + 0.011 * sin(a), 0.047 + i * 0.0025))
	cord.append(Vector3(-0.15, 0.039, 0.085))
	k.tube(cord, 0.0045, INK, 4)
