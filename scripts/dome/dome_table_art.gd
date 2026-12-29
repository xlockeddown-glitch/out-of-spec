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

static var _polish: StandardMaterial3D
static var _glass: StandardMaterial3D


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
			Vector2(0.9, 0.504), Vector2(0.82, 0.504), Vector2(0, 0.504)]:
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
			stitch.append(Vector3(0.222 * r * cos(a + j * 0.074), 0.502, 0.174 * r * sin(a + j * 0.074)))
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
	_dial(k)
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


static func _dial(k: RoundKit) -> void:
	var dial := Vector3(0.065, 0.091, 0.092)
	k.lathe([Vector2(0, -0.013), Vector2(0.045, -0.013), Vector2(0.048, 0.006),
		Vector2(0.043, 0.014), Vector2(0.038, 0.011), Vector2(0, 0.011)], [INK, WOOD, HONEY, INK, CREAM], dial, FACE)
	for i: int in 9:
		var a := (i - 4) * 0.49
		var ray := Vector3(sin(a), cos(a), 0)
		k.rod(dial + ray * (0.023 if i % 2 == 0 else 0.028) + Vector3.BACK * 0.013,
			dial + ray * 0.035 + Vector3.BACK * 0.013, 0.0035, INK, 4)
	k.rod(dial + Vector3(-0.005, -0.009, 0.015), dial + Vector3(0.015, 0.026, 0.015), 0.0045, CLAY)


static func _controls(k: RoundKit) -> void:
	k.can(0.02, 0.017, 0.037, INK, Vector3(0.132, 0.067, 0.08), FACE, 10)
	k.rod(Vector3(0.132, 0.067, 0.119), Vector3(0.128, 0.08, 0.119), 0.004, CREAM, 5)
	var lamp := Vector3(0.1, 0.16, 0.1)
	k.can(0.025, 0.022, 0.013, BARK, lamp - Vector3.BACK * 0.02, FACE, 9)
	k.ball(Vector3.ONE * 0.035, ChetRadio.LAMP, lamp, Vector3.ZERO, 8, RoundKit.GLOW)
	for side: int in [-1, 1]:
		var x := 0.01 * side
		k.tube([lamp + Vector3(x, -0.018, -0.012), lamp + Vector3(x, -0.018, 0.013),
			lamp + Vector3(x, 0, 0.021), lamp + Vector3(x, 0.018, 0.013), lamp + Vector3(x, 0.018, -0.012)], 0.003, HONEY, 5)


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


# The rests belong to the table, even on a farm still looking for all three.
static func standards(parent: Node3D, shapes: Dictionary[String, MeshInstance3D]) -> void:
	RoundKit.node(parent, "Table", "standards_table", _stand)
	RoundKit.node(parent, "MassRest", "standards_plate", _plate, Vector3(-0.22, 0.5, 0))
	RoundKit.node(parent, "BlockRest", "standards_case", _felt_case, Vector3(0.02, 0.5, 0))
	RoundKit.node(parent, "ThermometerRest", "standards_roll", _roll, Vector3(0.25, 0.5, 0))
	shapes["mass"] = RoundKit.node(parent, "Mass", "standards_mass", _mass, Vector3(-0.22, 0.521, 0))
	shapes["block"] = RoundKit.node(parent, "Block", "standards_block", _block, Vector3(0.02, 0.523, 0))
	shapes["thermometer"] = RoundKit.node(parent, "Thermometer", "standards_thermometer", _thermometer, Vector3(0.25, 0.54, 0))
	if _polish == null:
		_polish = RoundKit._material(RoundKit.MATTE).duplicate() as StandardMaterial3D
		_polish.metallic = 0.45
		_polish.roughness = 0.26
	shapes["mass"].material_override = _polish
	shapes["block"].material_override = _polish
	_glaze(shapes["thermometer"])


# Only the shell is transparent. Keep the kit's shared finish intact.
static func _glaze(part: MeshInstance3D) -> void:
	if _glass == null:
		_glass = RoundKit._material(RoundKit.GLASS).duplicate() as StandardMaterial3D
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.render_priority = 1
	part.set_surface_override_material(1, _glass)


static func _stand(k: RoundKit) -> void:
	for x: float in [-0.316, 0.316]:
		for z: float in [-0.17, 0.17]:
			k.lathe([Vector2.ZERO, Vector2(0.038, 0), Vector2(0.046, 0.014), Vector2(0.042, 0.04),
				Vector2(0.025, 0.065), Vector2(0.034, 0.215), Vector2(0.051, 0.268), Vector2(0.047, 0.299),
				Vector2(0.032, 0.32), Vector2(0.047, 0.35), Vector2(0.044, 0.434), Vector2(0, 0.434)],
				[BARK, BARK, WOOD, OldStandardsStand.WOOD, WOOD, WOOD, CLAY, HONEY, WOOD, BARK, BARK],
				Vector3(x, 0, z), Vector3.ZERO, 8)
	k.box(Vector3(0.717, 0.086, 0.418), BARK, Vector3(0, 0.401, 0), Vector3.ZERO, 0.054)
	k.box(Vector3(0.8, 0.058, 0.5), WOOD, Vector3(0, 0.458, 0), Vector3.ZERO, 0.06)
	k.box(Vector3(0.711, 0.016, 0.423), OldStandardsStand.CLOTH, Vector3(-0.006, 0.491, 0), Vector3.ZERO, 0.038)
	k.box(Vector3(0.698, 0.012, 0.402), PLUM, Vector3(0, 0.499, 0.016), Vector3.ZERO, 0.033)
	var rows: Array[PackedVector3Array] = []
	var hem: Array[Vector3] = []
	for fold: Vector3 in [Vector3(0, 0.501, 0.187), Vector3(0, 0.508, 0.227), Vector3(0, 0.492, 0.252),
			Vector3(0.2, 0.458, 0.256), Vector3(0.7, 0.414, 0.258), Vector3(0.85, 0.402, 0.258), Vector3(1, 0.39, 0.258)]:
		var row := PackedVector3Array()
		for j: int in 17:
			var u := (j - 8) / 8.0
			var p := Vector3(0.338 * u, fold.y + fold.x * (0.047 * u * u + 0.008 * sin(14 * u)),
				fold.z + fold.x * 0.006 * cos(14 * u))
			row.append(p)
			if fold.x == 1.0:
				hem.append(p)
		rows.append(row)
	k.skin(rows, [PLUM, PLUM.lightened(0.12), PLUM, PLUM, HONEY, PLUM], false, RoundKit.MATTE, false, true)
	k.tube(hem, 0.005, OldStandardsStand.CLOTH, 5)


static func _plate(k: RoundKit) -> void:
	k.lathe([Vector2.ZERO, Vector2(0.09, 0), Vector2(0.114, 0.012), Vector2(0.112, 0.028),
		Vector2(0.1, 0.034), Vector2(0.09, 0.029), Vector2(0.081, 0.036), Vector2(0.076, 0.027),
		Vector2(0.07, 0.025), Vector2(0, 0.025)], [INK, INK, PLUM, PLUM.lightened(0.14), PLUM,
		OldStandardsStand.BRASS, HONEY, WOOD, HONEY], Vector3.ZERO, Vector3.ZERO, 16)


static func _mass(k: RoundKit) -> void:
	var gold := OldStandardsStand.BRASS
	var shine := Color8(255, 221, 141)
	k.lathe([Vector2.ZERO, Vector2(0.066, 0), Vector2(0.073, 0.008), Vector2(0.073, 0.022),
		Vector2(0.065, 0.03), Vector2(0.058, 0.046), Vector2(0.069, 0.079), Vector2(0.07, 0.095),
		Vector2(0.064, 0.102), Vector2(0.028, 0.109), Vector2(0.022, 0.12), Vector2(0.037, 0.128),
		Vector2(0.039, 0.143), Vector2(0.031, 0.152), Vector2(0, 0.155)],
		[BARK, gold, HONEY, shine, gold.darkened(0.22), gold, HONEY, shine, gold, WOOD, gold, gold, shine, HONEY])


static func _felt_case(k: RoundKit) -> void:
	k.box(Vector3(0.218, 0.027, 0.134), BARK, Vector3(0, 0.009, 0), Vector3.ZERO, 0.023)
	k.box(Vector3(0.197, 0.012, 0.112), PLUM, Vector3(0, 0.021, 0), Vector3.ZERO, 0.019)
	for side: int in [-1, 1]:
		var z := 0.043 * side
		k.tube([Vector3(-0.092, 0.027, -0.003 * side), Vector3(-0.09, 0.027, z * 0.75), Vector3(-0.075, 0.027, z),
			Vector3(0.075, 0.027, z), Vector3(0.09, 0.027, z * 0.75), Vector3(0.092, 0.027, -0.003 * side)],
			0.011, PLUM.lightened(0.15), 6)
	k.rod(Vector3(-0.093, 0.026, -0.062), Vector3(0.093, 0.026, -0.062), 0.008, HONEY)
	k.frame = RoundKit.pose(Vector3(0, 0.026, -0.062), Vector3(62, 0, 0))
	k.box(Vector3(0.218, 0.019, 0.134), WOOD, Vector3(0, 0, -0.064), Vector3.ZERO, 0.023)
	k.box(Vector3(0.193, 0.014, 0.106), PLUM, Vector3(0, 0.009, -0.064), Vector3.ZERO, 0.018)
	k.tube([Vector3(-0.018, 0, -0.126), Vector3(-0.015, 0, -0.15),
		Vector3(0.015, 0, -0.15), Vector3(0.018, 0, -0.126)], 0.006, HONEY, 6)


static func _block(k: RoundKit) -> void:
	k.box(Vector3(0.16, 0.08, 0.06), OldStandardsStand.STEEL.lightened(0.55), Vector3.UP * 0.04, Vector3.ZERO, 0.009, 0.008)
	# Its size, 100, cut into the front face; the marks lie flush in the steel.
	for bar: Array in [[-0.034, -0.014, -0.034, 0.014], [-0.034, 0.014, -0.041, 0.008]]:
		k.rod(Vector3(bar[0], 0.04 + bar[1], 0.0285), Vector3(bar[2], 0.04 + bar[3], 0.0285), 0.0024, INK, 5)
	for x: float in [-0.008, 0.026]:
		var loop: Array[Vector3] = []
		for i: int in 11:
			loop.append(Vector3(x + 0.0105 * sin(TAU * i / 10.0), 0.04 + 0.015 * cos(TAU * i / 10.0), 0.0285))
		k.tube(loop, 0.0024, INK, 5)


static func _roll(k: RoundKit) -> void:
	k.box(Vector3(0.106, 0.026, 0.372), OldStandardsStand.CLOTH, Vector3.UP * 0.012, Vector3.ZERO, 0.041)
	for x: float in [-0.028, 0.028]:
		k.rod(Vector3(x, 0.023, -0.159), Vector3(x, 0.023, 0.159), 0.018, PLUM)


static func _thermometer(k: RoundKit) -> void:
	var red := Color("#db493a")
	k.rod(Vector3(0, 0, -0.16), Vector3(0, 0, 0.14), 0.008, CREAM)
	k.rod(Vector3(0, 0.007, -0.04), Vector3(0, 0.007, 0.15), 0.004, red, 6)
	k.ball(Vector3(0.026, 0.026, 0.041), red, Vector3(0, 0, 0.146), Vector3.ZERO, 8)
	for i: int in 8:
		var z := -0.124 + 0.031 * i
		k.rod(Vector3(-0.009, 0.009, z), Vector3(-0.002, 0.009, z), 0.0025, INK, 4)
	k.lathe([Vector2(0, -0.17), Vector2(0.014, -0.164), Vector2(0.014, 0.115),
		Vector2(0.018, 0.14), Vector2(0.016, 0.161), Vector2(0, 0.172)],
		[Color(OldStandardsStand.GLASS, 0.32)], Vector3.ZERO, FACE, 10, RoundKit.GLASS)


static func transfer(tray: Node3D, form: Node3D, luggage: Node3D) -> void:
	RoundKit.node(tray, "Stand", "transfer_stand", _tray)
	RoundKit.node(form, "Clipboard", "transfer_clipboard", _form)
	RoundKit.node(luggage, "Case", "transfer_luggage", _case)


# Follow the edge of the tray or suitcase, changing the outline at each height.
static func _rim(k: RoundKit, half: Vector2, corner: float, cuts: Array[Vector2], tints: Array[Color]) -> void:
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in cuts:
		var row := PackedVector3Array()
		for side: int in 4:
			var x := half.x - corner if side in [0, 3] else corner - half.x
			var z := half.y - corner if side < 2 else corner - half.y
			for i: int in 4:
				var a := (side + i / 3.0) * PI * 0.5
				row.append(Vector3((x + corner * cos(a)) * cut.x, cut.y, (z + corner * sin(a)) * cut.x))
		rows.append(row)
	k.skin(rows, tints)


static func _tray(k: RoundKit) -> void:
	for x: float in [-0.219, 0.219]:
		for z: float in [-0.15, 0.15]:
			k.lathe([Vector2.ZERO, Vector2(0.019, 0), Vector2(0.024, 0.009), Vector2(0.024, 0.065),
				Vector2(0.021, 0.076), Vector2(0.032, 0.626), Vector2(0.038, 0.647), Vector2(0.037, 0.695),
				Vector2(0, 0.695)], [BARK, BARK, TransferSpot.WOOD, HONEY, WOOD, CLAY, BARK, BARK],
				Vector3(x, 0, z), Vector3.ZERO, 8)
	k.box(Vector3(0.476, 0.035, 0.342), WOOD, Vector3(0, 0.177, 0), Vector3.ZERO, 0.043)
	_rim(k, Vector2(0.28, 0.21), 0.057, [Vector2(0, 0.68), Vector2(0.9, 0.68), Vector2(0.97, 0.693),
		Vector2(1, 0.727), Vector2(0.987, 0.736), Vector2(0.95, 0.737), Vector2(0.927, 0.725),
		Vector2(0.9, 0.72), Vector2(0, 0.72)], [BARK, WOOD, CLAY, HONEY, CREAM, HONEY, BARK, WOOD])
	for side: int in [-1, 1]:
		var p := Vector3(side * 0.077, 0.25, side * 0.017)
		k.can(0.056, 0.056, 0.3, CREAM, p - Vector3.BACK * 0.15, FACE, 12, 0.004)
		k.ring(0.055, 0.006, SAGE if side > 0 else PLUM, p, FACE, 10, RoundKit.MATTE, 2.3)
		var end: Array[Vector3] = []
		for i: int in 19:
			var a := i * 0.68
			end.append(p + Vector3(cos(a), sin(a), 0) * (0.009 + i * 0.0023) + Vector3.BACK * 0.153)
		k.tube(end, 0.004, WOOD, 4)


static func _form(k: RoundKit) -> void:
	k.box(Vector3(0.3, 0.017, 0.36), BARK, Vector3(0, 0.005, 0), Vector3.ZERO, 0.024)
	k.box(Vector3(0.254, 0.009, 0.279), HONEY, Vector3(0, 0.0125, -0.015), Vector3.ZERO, 0.013)
	var sheet: Array[PackedVector3Array] = []
	for edge: Vector3 in [Vector3(0.02, -0.155, 0), Vector3(0.02, 0.095, 0), Vector3(0.021, 0.137, 0.004),
			Vector3(0.024, 0.156, 0.006), Vector3(0.029, 0.16, 0.007), Vector3(0.03, 0.149, 0.006)]:
		var row := PackedVector3Array()
		for i: int in 7:
			row.append(Vector3((i - 3) * 0.043, edge.x + edge.z * i / 6, edge.y))
		sheet.append(row)
	k.skin(sheet, [CREAM, CREAM, CREAM, HONEY, HONEY], false, RoundKit.MATTE, false, true)
	for i: int in 4:
		var z := -0.072 + i * 0.051
		k.rod(Vector3(-0.097, 0.023, z), Vector3(0.043 if i == 3 else 0.098, 0.023, z), 0.005, PLUM, 5)
	k.tube([Vector3(-0.049, 0.012, -0.164), Vector3(-0.049, 0.027, -0.126),
		Vector3(0.049, 0.027, -0.126), Vector3(0.049, 0.012, -0.164)], 0.009, HONEY, 7)
	k.rod(Vector3(-0.064, 0.023, -0.16), Vector3(0.064, 0.023, -0.16), 0.012, SAGE)


static func _case(k: RoundKit) -> void:
	var lining := TransferSpot.CASE
	_rim(k, Vector2(0.214, 0.107), 0.054, [Vector2(0, -0.003), Vector2(0.88, -0.003), Vector2(0.97, 0.01),
		Vector2(0.99, 0.023), Vector2(0.99, 0.062), Vector2(1, 0.068), Vector2(1, 0.075),
		Vector2(0.97, 0.079), Vector2(0.993, 0.087), Vector2(0.97, 0.106), Vector2(0.89, 0.117),
		Vector2(0.71, 0.122), Vector2(0, 0.122)], [INK, lining, PLUM, PLUM, BARK, HONEY, INK, lining,
		SAGE.darkened(0.23), SAGE, SAGE.lightened(0.13), SAGE.lightened(0.13)])
	for x: float in [-0.125, 0.125]:
		var strap: Array[PackedVector3Array] = []
		for p: Vector2 in [Vector2(-0.097, 0.01), Vector2(-0.111, 0.026), Vector2(-0.111, 0.096),
				Vector2(-0.099, 0.121), Vector2(-0.075, 0.126), Vector2(0.075, 0.126),
				Vector2(0.099, 0.121), Vector2(0.111, 0.096), Vector2(0.111, 0.026), Vector2(0.097, 0.01)]:
			strap.append(PackedVector3Array([Vector3(x - 0.023, p.y, p.x), Vector3(x - 0.018, p.y, p.x),
				Vector3(x + 0.018, p.y, p.x), Vector3(x + 0.023, p.y, p.x)]))
		k.skin(strap, [BARK, CLAY, BARK], false, RoundKit.MATTE, false, true, true)
		k.box(Vector3(0.055, 0.02, 0.056), HONEY, Vector3(x, 0.072, 0.115), FACE, 0.009)
		k.box(Vector3(0.027, 0.009, 0.034), WOOD, Vector3(x, 0.069, 0.125), FACE, 0.005)
	k.tube([Vector3(-0.073, 0.047, 0.101), Vector3(-0.061, 0.047, 0.129), Vector3(-0.047, 0.048, 0.134),
		Vector3(0.047, 0.048, 0.134), Vector3(0.061, 0.047, 0.129), Vector3(0.073, 0.047, 0.101)], 0.011, BARK, 8)


static func mug(parent: Node3D) -> void:
	RoundKit.node(parent, "Clay", "transfer_mug", _mug)


static func _mug(k: RoundKit) -> void:
	# The pivot stays on the old arc. The foot meets the mat at 0.9 m.
	var rows: Array[PackedVector3Array] = []
	for section: Vector2 in [Vector2(0, -0.045), Vector2(0.032, -0.045), Vector2(0.037, -0.039),
			Vector2(0.037, -0.033), Vector2(0.051, -0.021), Vector2(0.055, 0.007), Vector2(0.05, 0.038),
			Vector2(0.052, 0.048), Vector2(0.049, 0.054), Vector2(0.044, 0.053), Vector2(0.042, 0.047),
			Vector2(0.043, 0.038), Vector2(0.04, 0.036), Vector2(0, 0.036)]:
		var row := PackedVector3Array()
		for i: int in 18:
			var a := TAU * i / 18.0
			var r := section.x * (1 + 0.037 * cos(3 * a))
			row.append(Vector3(cos(a) * r - 0.052 * section.y, section.y, sin(a) * r))
		rows.append(row)
	k.skin(rows.slice(0, 7), [BARK, WOOD, BARK, WOOD, CLAY, CLAY.lightened(0.1)])
	# Gloss on the dipped lip and the surface of the tea.
	k.skin(rows.slice(6, 10), [SAGE, CREAM, CREAM], true, RoundKit.GLASS)
	k.skin(rows.slice(9), [SAGE, WOOD, HONEY, BARK], true, RoundKit.GLASS, true)
	k.tube([Vector3(0.046, -0.019, 0), Vector3(0.064, -0.023, 0), Vector3(0.078, -0.013, 0),
		Vector3(0.083, 0.006, 0), Vector3(0.078, 0.023, 0), Vector3(0.064, 0.032, 0), Vector3(0.045, 0.029, 0)], 0.009, CLAY, 8)


static func cell(parent: Node3D) -> void:
	var bottom := -TriplePointCell.CELL_SIZE.y * 0.5
	var plank := TriplePointCell.PLANK_SIZE.y
	RoundKit.node(parent, "Plank", "triple_plank", _plank, Vector3.UP * (bottom - plank * 0.5))
	_glaze(RoundKit.node(parent, "Cell", "triple_cell", _bulb))
	RoundKit.node(parent, "Plaque", "triple_enamel", _enamel, Vector3(0, bottom - plank - TriplePointCell.PLAQUE_SIZE.y * 0.5, 0.12))


static func _plank(k: RoundKit) -> void:
	var size := TriplePointCell.PLANK_SIZE
	_rim(k, Vector2(size.x, size.z) * 0.5, 0.046, [Vector2(0, -0.025), Vector2(0.94, -0.025),
		Vector2(0.99, -0.016), Vector2(1, 0.006), Vector2(0.99, 0.018), Vector2(0.94, 0.025),
		Vector2(0, 0.025)], [BARK, BARK, WOOD, HONEY, CLAY, WOOD.lightened(0.13)])


static func _enamel(k: RoundKit) -> void:
	var size := TriplePointCell.PLAQUE_SIZE
	k.box(Vector3(size.x, size.z, size.y), HONEY, Vector3(0, 0, -0.003), FACE, 0.018)
	k.box(Vector3(size.x - 0.013, 0.007, size.y - 0.012), INK, Vector3(0, 0, 0.0085), FACE, 0.014)
	var top := size.y * 0.5
	for x: float in [0.021 - size.x * 0.5, size.x * 0.5 - 0.021]:
		k.rod(Vector3(x, top - 0.027, -0.009), Vector3(x, top + 0.011, -0.009), 0.008, BARK)
		k.ball(Vector3(0.014, 0.014, 0.01), CREAM, Vector3(x, top - 0.016, 0.008), Vector3.ZERO, 8)


static func _bulb(k: RoundKit) -> void:
	# The padded cup comes up around the heel of the bulb.
	k.lathe([Vector2(0, -0.103), Vector2(0.052, -0.103), Vector2(0.059, -0.096),
		Vector2(0.066, -0.078), Vector2(0.065, -0.065), Vector2(0.058, -0.059),
		Vector2(0.052, -0.064), Vector2(0.038, -0.081), Vector2(0, -0.091)],
		[BARK, WOOD, HONEY, PLUM, PLUM.lightened(0.2), PLUM, INK, INK])
	k.ring(0.058, 0.006, CREAM, Vector3.DOWN * 0.06, Vector3.ZERO, 16)
	# A blind well, open through the cork. The ice rises unevenly up its sides.
	var frost := Color("#a0d9df")
	var snow := Color("#effcfd")
	k.lathe([Vector2(0, -0.073), Vector2(0.014, -0.067), Vector2(0.014, 0.1),
		Vector2(0.012, 0.106), Vector2(0.008, 0.106)], [frost, frost, snow, CREAM])
	k.lathe([Vector2(0, -0.064), Vector2(0.008, -0.063), Vector2(0.008, 0.106)],
		[INK], Vector3.ZERO, Vector3.ZERO, 16, RoundKit.MATTE, true)
	var ice: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0.013, -0.065), Vector2(0.028, -0.057), Vector2(0.036, -0.027),
			Vector2(0.033, 0.018), Vector2(0.026, 0.035), Vector2(0.013, 0.031)]:
		var row := PackedVector3Array()
		for i: int in 16:
			var a := TAU * i / 16.0
			var r := cut.x * (1 + 0.07 * cos(5 * a))
			var y := cut.y + (0.009 * sin(5 * a) - 0.015 * sin(a) if cut.y > 0 else 0.0)
			row.append(Vector3(r * cos(a), y, r * sin(a)))
		ice.append(row)
	k.skin(ice, [frost.darkened(0.24), frost, frost.lightened(0.24), snow, frost], true, RoundKit.MATTE, false, false, false, true)
	k.lathe([Vector2(0.014, 0.052), Vector2(0.033, 0.055), Vector2(0.036, 0.065),
		Vector2(0.033, 0.074), Vector2(0.023, 0.077), Vector2(0.026, 0.096), Vector2(0.022, 0.101),
		Vector2(0.013, 0.101)], [BARK, SAGE, CREAM, BARK, WOOD, HONEY, CLAY])
	var glass := TriplePointCell.GLASS_COLOUR
	k.lathe([Vector2(0, -0.087), Vector2(0.033, -0.081), Vector2(0.049, -0.064),
		Vector2(0.056, -0.036), Vector2(0.053, 0.019), Vector2(0.046, 0.04),
		Vector2(0.03, 0.054), Vector2(0.028, 0.064)],
		[glass, glass, Color(glass, 0.4), Color(glass, 0.24), Color(glass, 0.32), glass, glass],
		Vector3.ZERO, Vector3.ZERO, 24, RoundKit.GLASS)
