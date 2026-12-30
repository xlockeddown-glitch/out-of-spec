class_name DomeWallArt
extends RefCounted
## Wall pieces face +Z. All the moving parts have their own cached mesh.

const FACE := Vector3(90, 0, 0)  # Local Y is depth, Z is height.
const DIAL := Vector3(0, 0.037, 0)
const CREAM := Color("#ffe5b7")
const PAPER := Color("#fff2d9")
const HONEY := Color("#dfa572")
const CEDAR := Color("#ad6043")
const BARK := Color("#643946")
const PLUM := Color("#804962")
const SAGE := Color("#8eaa7c")
const INK := Color("#414055")
const BRASS := Color("#db9951")


## A continuous rolled lip around a recessed field. Depths are back, crest and field.
static func _frame(k: RoundKit, size: Vector2, lip: float, depths: Vector3, rim: Color, field: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, depths.x), Vector2(0, depths.z), Vector2(0.24, depths.y),
			Vector2(0.76, depths.y), Vector2(1, depths.z)]:
		var row := PackedVector3Array()
		var radius := lip * (1.2 - step.x)
		for j: int in 12:
			var a := (floorf(j / 3.0) + (j % 3) * 0.5) * PI / 2.0
			var corner := Vector2(1 if j < 3 or j >= 9 else -1, 1 if j < 6 else -1)
			var p := corner * (size * 0.5 - Vector2.ONE * lip * 1.2) + Vector2.from_angle(a) * radius
			row.append(Vector3(p.x, p.y, step.y))
		rows.append(row)
	for back: bool in [true, false]:
		var hub := PackedVector3Array()
		hub.resize(12)
		hub.fill(Vector3.BACK * (depths.x if back else depths.z))
		rows.insert(0 if back else rows.size(), hub)
	k.skin(rows, [BARK, rim.darkened(0.32), rim.lightened(0.19), rim, rim.darkened(0.23), field])


## Pull the bottom corner up and in, leaving a gentle wave under the writing.
static func _sheet(k: RoundKit, size: Vector2, tint: Color, lift: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for v: float in [0.0, 0.12, 0.32, 0.62, 1.0]:
		var row := PackedVector3Array()
		for u: float in [0.0, 0.4, 0.78, 0.92, 1.0]:
			var curl := lift * pow(maxf(1.0 - (1.0 - u) * 8.0 - v * 5.0, 0.0), 2)
			row.append(Vector3((u - 0.5) * size.x - curl * 0.35, (v - 0.5) * size.y + curl * 0.65,
				curl + 0.0015 * sin(u * TAU + v)))
		rows.append(row)
	# Fold the edge under the sheet.
	var edge := PackedVector3Array()
	for i: int in 4:
		edge.append(rows[0][i])
	for i: int in 4:
		edge.append(rows[i][4])
	for i: int in 4:
		edge.append(rows[4][4 - i])
	for i: int in 4:
		edge.append(rows[4 - i][0])
	k.skin([RoundKit.pose(Vector3.FORWARD * 0.007) * edge, edge], [tint.darkened(0.18)])
	k.skin_from(rows, [tint.darkened(0.06), tint, tint, tint.lightened(0.04)], Vector3.FORWARD)


static func _pin(k: RoundKit, y: float, tint: Color) -> void:
	k.rod(Vector3(0, y, -0.024), Vector3(0, y, 0.014), 0.007, BARK)
	k.ball(Vector3(0.044, 0.032, 0.044), tint, Vector3(0, y, 0.015), FACE, 10, RoundKit.GLASS)


static func cork(k: RoundKit) -> void:
	_frame(k, Vector2(0.82, 0.92), 0.055, Vector3(-0.015, 0.048, 0.01), CEDAR, BARK)
	var rows: Array[PackedVector3Array] = []
	for i: int in 9:
		var row := PackedVector3Array()
		for j: int in 9:
			var p := Vector2(j - 4, i - 4) / 4.0
			row.append(Vector3(p.x * 0.365, p.y * 0.415, 0.016 + 0.006 * p.length_squared()))
		rows.append(row)
	k.skin_from(rows, [HONEY.darkened(0.12), HONEY, HONEY, HONEY, HONEY, HONEY, HONEY, HONEY.lightened(0.09)], Vector3.FORWARD)
	for i: int in 90:
		var x := (i % 9 - 4) * 0.077 + 0.026 * sin(i * 2.43)
		var y := (floorf(i / 9.0) - 4.5) * 0.08 + 0.026 * sin(i * 5.97 + 1.4)
		var z := 0.016 + 0.006 * Vector2(x / 0.365, y / 0.415).length_squared()
		k.can(0.004 + 0.001 * (i % 6), 0.005, 0.009, CEDAR if i % 3 else CREAM, Vector3(x, y, z - 0.004), FACE, 5, 0)
	for x: float in [-0.376, 0.376]:
		for y: float in [-0.426, 0.426]:
			k.can(0.019, 0.016, 0.016, BARK, Vector3(x, y, 0.039), FACE, 9)
	for i: int in 3:
		var size: Vector2 = [Vector2(0.16, 0.2), Vector2(0.22, 0.15), Vector2(0.15, 0.15)][i]
		var at: Vector3 = [Vector3(-0.25, 0.27, 0.035), Vector3(-0.2, -0.31, 0.035), Vector3(0.24, -0.31, 0.035)][i]
		k.frame = RoundKit.pose(at, Vector3(0, 0, [5, -4, 7][i]))
		var paper: Color = [CREAM, SAGE.lightened(0.42), Color("#f3ac94")][i]
		_sheet(k, size, paper, 0.026)
		_pin(k, size.y * 0.5 - 0.025, PLUM if i != 1 else CEDAR)
		if i == 0:
			k.tube([Vector3(-0.054, -0.046, 0.007), Vector3(-0.009, 0.018, 0.007),
				Vector3(0.012, -0.019, 0.007), Vector3(0.032, 0.006, 0.007), Vector3(0.057, -0.046, 0.007)], 0.006, CEDAR)
			k.can(0.017, 0.017, 0.006, BRASS, Vector3(-0.042, 0.033, 0.002), FACE, 10, 0)
		else:
			for j: int in 2:
				k.square_box(Vector3(size.x * (0.72 - 0.17 * j), 0.012, 0.005), INK, Vector3(-0.009, 0.004 - j * 0.036, 0.007))


static func form(k: RoundKit) -> void:
	_sheet(k, Vector2(0.42, 0.56), PAPER, 0.029)
	_pin(k, 0.255, CEDAR)
	for i: int in 7:
		k.square_box(Vector3(0.3024 if i % 2 == 0 else 0.231, 0.018 if i == 0 else 0.012, 0.006),
			PLUM if i == 0 else INK, Vector3(-0.018, 0.205 - 0.052 * i, 0.007))
	for side: int in [-1, 1]:
		k.square_box(Vector3(0.124, 0.006, 0.005), CEDAR, Vector3(0.11, -0.19 + side * 0.059, 0.007))
		k.square_box(Vector3(0.006, 0.112, 0.005), CEDAR, Vector3(0.11 + side * 0.059, -0.19, 0.007))


static func stamp(k: RoundKit) -> void:
	const DYE := Color("#3b695c")
	k.ring(0.045, 0.006, DYE, Vector3.ZERO, FACE, 22)
	k.ring(0.035, 0.003, DYE, Vector3.ZERO, FACE, 20)
	k.tube([Vector3(-0.02, 0, 0), Vector3(-0.006, -0.014, 0), Vector3(0.02, 0.015, 0)], 0.006, DYE)


static func _screw(k: RoundKit, at: Vector3, r: float) -> void:
	k.lathe([Vector2(0, -0.01), Vector2(r, -0.01), Vector2(r, 0), Vector2(r * 0.76, 0.004), Vector2(0, 0.005)],
		[BARK, INK, BRASS, HONEY], at, FACE, 10, RoundKit.GLASS)
	k.rod(at + Vector3(-r * 0.53, -r * 0.26, 0.006), at + Vector3(r * 0.53, r * 0.26, 0.006), 0.003, INK, 5)


static func recess(k: RoundKit) -> void:
	_frame(k, Vector2(0.7, 0.58), 0.047, Vector3(-0.015, 0.043, 0.014), PLUM, INK)


static func cover(k: RoundKit) -> void:
	_frame(k, Vector2(0.62, 0.5), 0.029, Vector3(0.028, 0.061, 0.054), SAGE, SAGE.lightened(0.31))
	for x: float in [-0.25, 0.25]:
		for y: float in [-0.19, 0.19]:
			var loose := x > 0 and y > 0
			if loose:
				k.rod(Vector3(x, y, 0.048), Vector3(x, y, 0.081), 0.013, INK)
				k.ring(0.013, 0.004, HONEY, Vector3(x, y, 0.066), FACE, 8)
			_screw(k, Vector3(x, y, 0.083 if loose else 0.063), 0.029)
	for i: int in 3:
		k.box(Vector3(0.23, 0.012, 0.028), INK, Vector3(0, -0.078 + i * 0.06, 0.055), FACE, 0.013, 0.005)


static func meter(k: RoundKit) -> void:
	for s: int in [-1, 1]:
		# Each wire ends inside a screw block on the back plate.
		k.box(Vector3(0.058, 0.066, 0.036), BARK, Vector3(0.24 * s, -0.199, 0.027), Vector3.ZERO, 0.01, 0.008)
		_screw(k, Vector3(0.24 * s, -0.205, 0.046), 0.018)
		k.tube(RoundKit.curve([Vector3(0.24 * s, -0.176, 0.03), Vector3(0.228 * s, -0.115, 0.06),
			Vector3(0.206 * s, -0.014 * s, 0.082), Vector3(0.14 * s, 0.016, 0.078)], 3),
			0.014, HONEY if s > 0 else CEDAR, 7)
	_screw(k, Vector3(0.246, 0.174, 0.023), 0.02)
	k.lathe([Vector2(0.155, 0.01), Vector2(0.173, 0.05), Vector2(0.172, 0.089), Vector2(0.18, 0.104),
		Vector2(0.174, 0.125), Vector2(0.158, 0.139), Vector2(0.139, 0.136), Vector2(0.127, 0.127),
		Vector2(0.125, 0.102)], [BARK, CEDAR, PLUM, BRASS, HONEY, CREAM, BRASS, BARK], DIAL, FACE, 24)
	k.lathe([Vector2(0.132, 0.107), Vector2(0.118, 0.114), Vector2(0, 0.119)],
		[ScopeTheme.GLASS_LINE, INK], DIAL, FACE, 24, RoundKit.GLASS)
	for i: int in 13:
		var mark := Vector3.UP.rotated(Vector3.BACK, (i - 6) * 0.36)
		var center := DIAL + Vector3.BACK * 0.117
		k.rod(center + mark * (0.082 if i % 3 == 0 else 0.096), center + mark * 0.113,
			0.005, ScopeTheme.TEAL if i in [5, 6, 7] else CREAM, 5)
	# The glass falls away from the hub and the needle narrows toward its tip.
	var pivot := DIAL + Vector3.BACK * 0.124
	k.tube([pivot - Vector3(0.02, 0.016, 0), DIAL + Vector3(0.085, 0.068, 0.116)], 0.011, ScopeTheme.AMBER, 6, 0.24)
	k.can(0.021, 0.018, 0.018, BRASS, pivot - Vector3.BACK * 0.007, FACE, 12)


## The old calibration sticker, flat on the back plate under the dial.
static func sticker(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3(0, -0.196, 0.016), Vector3(0, 0, -4))
	k.box(Vector3(0.15, 0.006, 0.062), CREAM, Vector3.ZERO, FACE, 0.01, 0.002)
	k.box(Vector3(0.138, 0.004, 0.016), HONEY, Vector3(0, 0.018, 0.003), FACE, 0.004, 0.001)
	for y: float in [-0.001, -0.016]:
		k.rod(Vector3(-0.055, y, 0.003), Vector3(0.05 if y > -0.01 else 0.015, y, 0.003), 0.003, INK, 5)


static func tag(k: RoundKit) -> void:
	var eye := Vector3(0.193, -0.002, 0.151)
	k.tube([Vector3(0.246, 0.174, 0.024), Vector3(0.224, 0.12, 0.101),
		Vector3(0.219, 0.057, 0.139), eye], 0.005, CREAM)
	k.frame = RoundKit.pose(eye, Vector3(0, 0, -15))
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.052, -0.196), Vector2(0.061, -0.185), Vector2(0.061, -0.044),
			Vector2(0.03, 0.021)]:
		rows.append(PackedVector3Array([Vector3(-step.x, step.y, 0), Vector3(step.x, step.y, 0)]))
	k.skin(rows, [PLUM, ScopeTheme.RED, ScopeTheme.RED.darkened(0.1)], false, RoundKit.MATTE, false, true)
	k.ring(0.012, 0.005, BRASS, Vector3.BACK * 0.003, FACE, 10)
	k.rod(Vector3(0, -0.137, 0.005), Vector3(0, -0.055, 0.005), 0.009, PAPER)
	k.ball(Vector3(0.023, 0.013, 0.023), PAPER, Vector3(0, -0.165, 0.005), FACE, 7)


static func board(k: RoundKit) -> void:
	_frame(k, Vector2(1.8, 1.15), 0.064, Vector3(-0.02, 0.032, 0.02), CEDAR, HONEY)
	k.box(Vector3(1.81, 0.033, 0.052), BARK, Vector3(0, 0.559, 0.01), Vector3.ZERO, 0.029, 0.009)
	k.box(Vector3(1.79, 0.023, 0.054), CEDAR, Vector3(0, 0.577, 0.011), Vector3.ZERO, 0.03, 0.008)


static func post(k: RoundKit) -> void:
	k.lathe([Vector2(0, -1), Vector2(0.039, -1), Vector2(0.039, -0.982), Vector2(0.026, -0.97),
		Vector2(0.034, -0.94), Vector2(0.019, -0.9), Vector2(0.028, -0.2), Vector2(0.035, -0.17),
		Vector2(0.022, -0.14), Vector2(0.024, -0.02), Vector2(0.029, 0), Vector2(0, 0.004)],
		[BARK, BARK, BRASS, CEDAR, HONEY, CEDAR, BARK, BRASS, CEDAR, HONEY, BARK], Vector3.ZERO, Vector3.ZERO, 10)


static func clips(k: RoundKit) -> void:
	for x: float in [-0.29, 0.29]:
		k.rod(Vector3(x, 0.57, 0.025), Vector3(x, 0.642, 0.025), 0.017, BRASS)


static func plaque(k: RoundKit, size: Vector3, halfway: bool) -> void:
	_frame(k, Vector2(size.x, size.y), 0.029, Vector3(-size.z * 0.5 - 0.004, 0.018, 0.009),
		BRASS if halfway else PLUM, CREAM if halfway else ScopeTheme.ENAMEL_TOP)
	for side: int in [-1, 1]:
		_screw(k, Vector3(side * (size.x * 0.5 - 0.057), 0, 0.01), 0.018)


static func certificate(k: RoundKit, gold: bool, audit: bool) -> void:
	var rim := ScopeTheme.GOLD if gold else ScopeTheme.TERRA_DARK
	_frame(k, Vector2(0.32, 0.24), 0.024 if gold else 0.015, Vector3(-0.018, 0.026 if gold else 0.021, 0.014), rim, CREAM)
	if gold:
		for x: int in [-1, 1]:
			for y: int in [-1, 1]:
				k.tube([Vector3(x * 0.113, y * 0.107, 0.028), Vector3(x * 0.142, y * 0.103, 0.028),
					Vector3(x * 0.147, y * 0.073, 0.028)], 0.009, CREAM, 5)
	k.frame = RoundKit.pose(Vector3.BACK * 0.019)
	_sheet(k, Vector2(0.26, 0.18), PAPER, 0.006)
	k.frame = Transform3D.IDENTITY
	for i: int in 4:
		k.square_box(Vector3(0.14 if i < 2 else 0.096, 0.008, 0.004), PLUM if i == 0 else HONEY,
			Vector3(-0.021, 0.052 - 0.027 * i, 0.025))
	k.tube([Vector3(-0.115, 0.038, 0.024), Vector3(-0.108, 0.067, 0.024),
		Vector3(-0.078, 0.074, 0.024)], 0.005, rim, 5)
	k.frame = RoundKit.pose(Vector3(0.0728, -0.0432, 0))
	_seal(k, audit)


## A round die for an audit and a scalloped rosette for a quest.
static func _seal(k: RoundKit, audit: bool) -> void:
	var dye := PLUM if audit else CEDAR
	for s: int in [-1, 1]:
		k.skin([PackedVector3Array([Vector3(s * 0.002, -0.042, 0.024), Vector3(s * 0.015, -0.033, 0.024), Vector3(s * 0.029, -0.04, 0.024)]),
			PackedVector3Array([Vector3(0, 0, 0.023), Vector3(s * 0.01, 0, 0.023), Vector3(s * 0.02, 0, 0.023)])],
			[dye.lightened(0.22)], false, RoundKit.MATTE, false, true)
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.024, 0.016), Vector2(0.027, 0.026), Vector2(0.023, 0.034),
			Vector2(0.017, 0.034), Vector2(0.014, 0.03), Vector2(0, 0.03)]:
		var row := PackedVector3Array()
		for i: int in 16:
			var r := step.x * (1.0 if audit else (1.22 if i % 2 else 0.82))
			row.append(Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 16) * r + Vector3.BACK * step.y)
		rows.append(row)
	k.skin(rows, [dye.darkened(0.24), dye, dye.lightened(0.28), dye.darkened(0.32), dye], true, RoundKit.GLASS)


static func plank(k: RoundKit) -> void:
	k.box(Vector3(1.6, 0.05, 0.3), CEDAR, Vector3.ZERO, Vector3.ZERO, 0.05, 0.014)
	k.tube([Vector3(-0.75, 0.01, 0.144), Vector3(-0.51, 0.012, 0.146), Vector3(-0.28, 0.008, 0.142),
		Vector3(-0.18, 0.009, 0.146), Vector3(0.3, 0.012, 0.147), Vector3(0.69, 0.01, 0.144)], 0.01, HONEY, 6, 0.74)
	for s: int in [-1, 1]:
		k.frame = RoundKit.pose(Vector3(s * 0.69, 0, 0))
		k.tube([Vector3(0, 0.016, -0.143), Vector3(0, -0.02, -0.143), Vector3(0, -0.029, -0.113),
			Vector3(0, -0.029, 0.12), Vector3(0, -0.026, 0.15), Vector3(s * 0.016, -0.006, 0.154),
			Vector3(s * 0.045, 0.009, 0.154), Vector3(s * 0.066, 0.001, 0.154),
			Vector3(s * 0.06, -0.015, 0.154), Vector3(s * 0.044, -0.014, 0.154)], 0.009, BARK, 7, 0.72)
		k.ball(Vector3.ONE * 0.022, BRASS, Vector3(s * 0.044, -0.014, 0.154), FACE, 7)


static func keepsake(parent: Node3D, id: String) -> void:
	var draws: Dictionary[String, Callable] = {
		"first_brochure": _brochure,
		"felt_lined_case": _case.bind(true), "colonists_case": _case.bind(false), "aggies_stick": _stick,
		"wendells_card": _card.bind(false), "hush_first_card": _card.bind(true), "chets_notebook": _page,
		"quades_monitor": _monitor, "ring_door_number": _one, "alarm_bell": _bell, "parcel": _parcel,
	}
	if id in KeepsakeShelf.CYLINDER_IDS:
		draws[id] = _dial.bind(id == "pocket_watch")
	var kind := id if draws.has(id) else "parcel"
	RoundKit.node(parent, "Keepsake", "wall_shelf_" + kind, draws[kind])


static func _dial(k: RoundKit, watch: bool) -> void:
	var r := 0.061 if watch else 0.07
	var metal := BRASS if watch else PLUM
	k.frame = RoundKit.pose(Vector3(0, r - 0.072, 0), Vector3(-5, 0, 0))
	k.lathe([Vector2(0, -0.014), Vector2(r - 0.008, -0.014), Vector2(r, -0.006), Vector2(r, 0.009),
		Vector2(r - 0.008, 0.016), Vector2(r - 0.013, 0.009), Vector2(0, 0.009)],
		[BARK, metal, metal, metal.lightened(0.3), BARK, PAPER if watch else SAGE], Vector3.ZERO, FACE, 18)
	for i: int in (12 if watch else 7):
		var v := Vector3.UP.rotated(Vector3.BACK, i * PI / 6.0 if watch else (i - 3) * 0.72)
		k.rod(v * (r - 0.025) + Vector3.BACK * 0.014, v * (r - 0.017) + Vector3.BACK * 0.014, 0.003, INK, 5)
	if watch:
		k.tube([Vector3(-0.021, 0.013, 0.018), Vector3(0, 0, 0.018), Vector3(0.005, 0.035, 0.018)], 0.004, PLUM)
		k.can(0.009, 0.012, 0.012, BRASS, Vector3.UP * 0.054, Vector3.ZERO, 8, 0)
		k.ring(0.012, 0.004, BRASS, Vector3.UP * 0.071, FACE, 10)
	else:
		k.can(0.027, 0.018, 0.017, INK, Vector3.BACK * 0.006, FACE, 12)
		k.rod(Vector3(0, 0, 0.025), Vector3(-0.021, 0.016, 0.023), 0.004, CREAM)


static func _case(k: RoundKit, felt: bool) -> void:
	k.box(Vector3(0.19, 0.05, 0.117), BARK, Vector3(0, -0.046, 0), Vector3.ZERO, 0.016, 0.009)
	if felt:
		k.frame = RoundKit.pose(Vector3(0, 0.016, -0.048), Vector3(-12, 0, 0))
		_frame(k, Vector2(0.187, 0.1), 0.015, Vector3(-0.01, 0.014, 0.006), CEDAR, SAGE)
		k.frame = RoundKit.pose(Vector3(0, -0.021, 0.009), Vector3(-90, 0, 0))
		_frame(k, Vector2(0.183, 0.096), 0.01, Vector3(-0.009, 0.013, 0.006), HONEY, SAGE)
		for i: int in 4:
			k.box(Vector3(0.026, 0.006, 0.062 - i * 0.009), INK, Vector3(-0.057 + 0.038 * i, 0, 0.008), FACE, 0.006)
	else:
		k.box(Vector3(0.193, 0.075, 0.12), CEDAR, Vector3(0, 0.013, 0), Vector3.ZERO, 0.022, 0.018)
		for x: float in [-0.063, 0.063]:
			k.tube([Vector3(x, -0.045, 0.058), Vector3(x, 0.029, 0.06), Vector3(x, 0.051, 0.04),
				Vector3(x, 0.051, -0.039), Vector3(x, 0.03, -0.058)], 0.007, BARK)
		k.box(Vector3(0.037, 0.013, 0.046), BRASS, Vector3(0, -0.018, 0.063), FACE)
		k.can(0.006, 0.006, 0.008, INK, Vector3(0, -0.022, 0.066), FACE, 8, 0)
		for i: int in 3:
			k.square_box(Vector3(0.006, 0.006, 0.018), BARK, Vector3(-0.029 + i * 0.01, 0.053, 0))


static func _stick(k: RoundKit) -> void:
	const ALLOY := Color("#c3c8d3")
	for s: int in [-1, 1]:
		k.rod(Vector3(0.058 * s, -0.071, 0), Vector3(0.058 * s, 0.021 * s, 0), 0.013, CEDAR)
	k.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, 0, 19))
	k.can(0.017, 0.017, 0.201, ALLOY, Vector3.LEFT * 0.1, Vector3(0, 0, -90), 12, 0.005, RoundKit.GLASS)
	for x: float in [-0.074, 0.074]:
		k.rod(Vector3(x, -0.012, 0.01), Vector3(x + 0.007, 0.013, 0.012), 0.004, PLUM)
	k.tube([Vector3(-0.02, 0.007, 0.017), Vector3(-0.009, 0.005, 0.019), Vector3(0, -0.005, 0.02),
		Vector3(0.009, 0.006, 0.019), Vector3(0.02, 0.01, 0.017)], 0.003, INK)


static func _one(k: RoundKit) -> void:
	k.box(Vector3(0.104, 0.026, 0.055), BRASS, Vector3(0, -0.058, 0))
	k.tube([Vector3(0.01, -0.06, 0), Vector3(0.01, 0.044, 0), Vector3(0.004, 0.056, 0),
		Vector3(-0.044, 0.029, 0)], 0.019, BRASS, 10)
	for y: float in [-0.03, 0.04]:
		k.can(0.006, 0.005, 0.01, BARK, Vector3(0.01, y, 0.013), FACE, 8, 0)


static func _bell(k: RoundKit) -> void:
	k.lathe([Vector2(0.058, -0.049), Vector2(0.068, -0.07), Vector2(0.072, -0.056),
		Vector2(0.056, -0.043), Vector2(0.044, -0.014), Vector2(0.038, 0.025),
		Vector2(0.025, 0.04), Vector2(0, 0.044)], [BARK, BRASS, CREAM, HONEY, BRASS, HONEY, BRASS],
		Vector3.ZERO, Vector3.ZERO, 16, RoundKit.GLASS)
	k.ring(0.016, 0.007, BARK, Vector3.UP * 0.053, FACE, 10)
	k.ring(0.047, 0.005, CEDAR, Vector3.DOWN * 0.023, Vector3.ZERO, 14)


static func _monitor(k: RoundKit) -> void:
	for x: float in [-0.06, 0.06]:
		k.rod(Vector3(x, -0.071, 0), Vector3(x, -0.036, 0), 0.02, PLUM)
	_frame(k, Vector2(0.18, 0.113), 0.019, Vector3(-0.045, 0.048, 0.034), SAGE, INK)
	k.tube([Vector3(-0.061, 0, 0.04), Vector3(-0.03, 0, 0.04), Vector3(-0.017, 0.027, 0.04),
		Vector3(0.004, -0.022, 0.04), Vector3(0.02, 0, 0.04), Vector3(0.057, 0, 0.04)], 0.005, ScopeTheme.TEAL)
	k.tube([Vector3(-0.034, 0.05, 0), Vector3(-0.029, 0.066, 0),
		Vector3(0.029, 0.066, 0), Vector3(0.034, 0.05, 0)], 0.008, BARK)


static func _brochure(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3(0, -0.0005, 0), Vector3(-12, 0, 0))
	_frame(k, Vector2(0.171, 0.136), 0.013, Vector3(-0.019, 0.021, 0.012), PLUM, PAPER)
	k.can(0.016, 0.016, 0.008, BRASS, Vector3(0.032, 0.027, 0.01), FACE, 10, 0)
	for i: int in 3:
		var at := Vector3(-0.042 + 0.041 * i, -0.027, 0.014)
		k.square_box(Vector3(0.033, 0.025, 0.006), CEDAR, at)
		k.ball(Vector3(0.035, 0.01, 0.039), SAGE if i != 1 else PLUM, at + Vector3.UP * 0.014, FACE, 7)


static func _card(k: RoundKit, hush: bool) -> void:
	k.box(Vector3(0.118, 0.023, 0.059), CEDAR, Vector3(0, -0.059, 0))
	k.frame = RoundKit.pose(Vector3(0, -0.006, 0), Vector3(-14, 0, 6 if hush else 0))
	if hush:
		_sheet(k, Vector2(0.152, 0.105), CREAM, 0.011)
		for i: int in 3:
			k.square_box(Vector3(0.066 + i * 0.016, 0.007, 0.005), PLUM, Vector3(0, 0.03 - 0.017 * i, 0.006))
		k.tube([Vector3(-0.022, -0.022, 0.007), Vector3(-0.01, -0.032, 0.007), Vector3(0.02, -0.016, 0.007)], 0.005, SAGE)
	else:
		k.box(Vector3(0.103, 0.013, 0.131), INK, Vector3.ZERO, FACE, 0.018)
		k.box(Vector3(0.09, 0.009, 0.118), PAPER, Vector3.BACK * 0.008, FACE, 0.014, 0.003, RoundKit.GLASS)
		for i: int in 3:
			var spoke := Vector3.UP.rotated(Vector3.BACK, PI * i / 3.0) * 0.031
			var center := Vector3(0, 0.012, 0.016)
			k.rod(center - spoke, center + spoke, 0.005, SAGE)
		k.square_box(Vector3(0.057, 0.008, 0.006), INK, Vector3(0, -0.033, 0.017))


static func _page(k: RoundKit) -> void:
	k.box(Vector3(0.091, 0.02, 0.064), BARK, Vector3(0, -0.061, 0))
	k.frame = RoundKit.pose(Vector3.ZERO, Vector3(-15, 0, -4))
	_sheet(k, Vector2(0.118, 0.13), PAPER, 0.019)
	for i: int in 4:
		k.ring(0.01, 0.003, BRASS, Vector3(i * 0.026 - 0.039, 0.058, 0), Vector3(0, 0, 90), 7)
		k.square_box(Vector3(0.069, 0.006, 0.006), INK, Vector3(0.008, 0.032 - i * 0.02, 0.007))
	k.square_box(Vector3(0.005, 0.091, 0.005), CEDAR, Vector3(-0.036, -0.006, 0.006))


static func _parcel(k: RoundKit) -> void:
	k.box(Vector3(0.15, 0.096, 0.113), SAGE, Vector3(0, -0.023, 0))
	k.box(Vector3(0.156, 0.026, 0.119), CREAM, Vector3(0, 0.022, 0))
	k.box(Vector3(0.021, 0.111, 0.129), PLUM, Vector3(0, -0.015, 0))
	for s: int in [-1, 1]:
		k.tube([Vector3.UP * 0.034, Vector3(s * 0.033, 0.063, 0),
			Vector3(s * 0.045, 0.049, 0), Vector3(0, 0.037, 0)], 0.007, PLUM)
