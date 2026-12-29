extends RefCounted
## Field equipment and specimens shared by the seven caves. Cache each specimen
## with its broken rock bed. The colonist's case has a separate brass latch.

const SHALE := Color("#504258")
const SLATE := Color("#78647c")
## Lighter and warmer than the violet rock it fell from.
const BASALT := Color("#b08a7c")
const LILAC := Color("#ad8faf")
const IRON := Color("#413646")
const LEATHER := Color("#804936")
const CLAY := Color("#c56a45")
const PEACH := Color("#efab76")
const BRASS := Color("#deb36e")
const CREAM := Color("#ffedca")
const SAGE := Color("#92ae80")
const ICE := Color("#aed5ec")
const SNOW := Color("#effaff")
const BLUE := Color("#708aba")

# In BAND_NAMES and VEIN_NAMES order. The cache key includes the actual layer.
const BANDS: Array[Color] = [CLAY, CREAM, LEATHER, SLATE, BRASS, SNOW]
const VEINS: Array[Color] = [Color("#a85c4a"), BRASS, SLATE, SNOW, PEACH, SAGE]


## Drawn small, shown big enough to tell apart from the rover's camera.
const FIND_SCALE: float = 1.3
## Tall finds grow less, so they stay below their labels.
const FIND_TOP: float = 0.98


static func find_art(parent: Node3D, kind: String, layer: int, node_kind: String = "") -> void:
	if kind == "robot_parts" and RobotArt.available(RobotArt.PARTS):
		RobotArt.add_parts(parent)
		return
	var key: String = "deep_find/%s/%d/%s" % [kind, layer, node_kind]
	var find: MeshInstance3D = RoundKit.node(parent, "Specimen", key, _find.bind(kind, layer, node_kind))
	if kind == "seam":
		return  # Fitted to its wall.
	var size: float = minf(FIND_SCALE, FIND_TOP / find.mesh.get_aabb().end.y)
	find.scale *= size
	if kind == MineDepth.CASE:
		RoundKit.node(parent, "CaseLatch", "deep_case_latch", _latch, Vector3(0, 0.336, 0.226) * size).scale *= size


static func _find(k: RoundKit, kind: String, layer: int, node_kind: String) -> void:
	match kind:
		"ore":
			_ore(k)
		"seam":
			_seam(k, node_kind)
		"mineral":
			_geode(k, VEINS[layer] if layer >= 0 and layer < VEINS.size() else LILAC)
		"core", "deep_core", "sediment":
			_core(k, kind, BANDS[layer] if layer >= 0 and layer < BANDS.size() else CLAY)
		"scrap", "probe", "case", "gear", MineDepth.CASE, "lost_gear", "robot_parts":
			_salvage(k, kind)
		_:
			_sample(k, kind)


## A broken chunk with a flat sole, an off-center crown and a chipped shoulder.
## Size is the full span. Keep the bottom open where it meets the ground.
static func _stone(k: RoundKit, at: Vector3, size: Vector3, tint: Color, yaw: float = 0.0) -> void:
	const OUTLINE: Array[Vector2] = [
		Vector2(0.94, 0.28), Vector2(0.48, 0.87), Vector2(-0.27, 0.98),
		Vector2(-0.86, 0.56), Vector2(-1, -0.08), Vector2(-0.68, -0.79),
		Vector2(0.12, -0.92), Vector2(0.67, -0.74), Vector2(0.99, -0.26),
	]
	var rows: Array[PackedVector3Array] = []
	var tones: Array[Color] = [tint.darkened(0.25), tint, tint.lightened(0.12), tint.lightened(0.22)]
	if at.y > 0.0:
		# Close the underside of any overhang on a higher course.
		var sole := PackedVector3Array()
		sole.resize(OUTLINE.size())
		sole.fill(Vector3.DOWN * size.y * 0.06)
		rows.append(sole)
		tones.push_front(tint.darkened(0.36))
	for step: Vector2 in [Vector2(0.82, 0), Vector2(1, 0.24), Vector2(0.91, 0.71), Vector2(0.66, 0.92), Vector2(0, 1)]:
		var row := PackedVector3Array()
		for p: Vector2 in OUTLINE:
			var x: float = p.x * step.x
			var z: float = p.y * step.x
			var y: float = step.y * (1.0 + 0.09 * z - 0.06 * x)
			row.append(Vector3(x * 0.5 - step.y * 0.045, y, z * 0.5) * size)
		rows.append(row)
	var saved: Transform3D = k.frame
	k.frame = saved * RoundKit.pose(at, Vector3(0, yaw, 0))
	k.skin(rows, tones)
	k.frame = saved


## Short hexagonal cuts, with a second bevel catching light just under the tip.
static func _point(k: RoundKit, at: Vector3, turn: Vector3, radius: float, height: float, tint: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, 0), Vector2(0.8, 0.01), Vector2(1, 0.66), Vector2(0.84, 0.76), Vector2(0, 1)]:
		var row := PackedVector3Array()
		for i: int in 6:
			var angle: float = TAU * i / 6.0
			row.append(Vector3(cos(angle) * radius * step.x, height * step.y, sin(angle) * radius * step.x))
		rows.append(RoundKit.pose(at, turn) * row)
	k.skin(rows, [tint.darkened(0.3), tint, tint.lightened(0.3), tint.lightened(0.58)], true, RoundKit.GLASS, false, false, false, true)


static func _ore(k: RoundKit) -> void:
	_stone(k, Vector3.ZERO, Vector3(0.89, 0.22, 0.74), SHALE)
	_stone(k, Vector3(-0.19, 0.1, 0.06), Vector3(0.47, 0.22, 0.46), SLATE, 21)
	_point(k, Vector3(-0.06, 0.15, -0.06), Vector3(-7, 18, 4), 0.176, 0.73, LILAC)
	_point(k, Vector3(0.09, 0.14, 0.03), Vector3(12, -13, -26), 0.138, 0.55, ICE)
	_point(k, Vector3(-0.16, 0.18, 0.08), Vector3(16, 24, 29), 0.105, 0.39, PEACH)
	# A run of little inclusions in the same order as the big points.
	for i: int in 3:
		_point(k, Vector3(0.14 - 0.1 * i, 0.115, 0.22), Vector3(22, 15 * i, 0), 0.06, 0.14 + 0.035 * i, CREAM)


static func _seam(k: RoundKit, node_kind: String) -> void:
	_stone(k, Vector3.ZERO, Vector3(0.88, 0.16, 0.72), SHALE)
	_stone(k, Vector3(-0.04, 0.07, -0.14), Vector3(0.76, 0.32, 0.37), SLATE, -9)
	_stone(k, Vector3(0.03, 0.06, 0.16), Vector3(0.77, 0.21, 0.35), SLATE, -8)
	# Follow the break with the same colour as the chips and split halves.
	var tint: Color = CrawlMarks.PAINT.get(node_kind, CrawlMarks.PAINT.ore)
	k.tube([Vector3(-0.36, 0.12, -0.04), Vector3(-0.22, 0.28, -0.03), Vector3(-0.06, 0.29, 0.05),
		Vector3(0.12, 0.3, 0.0), Vector3(0.3, 0.21, 0.065), Vector3(0.37, 0.11, 0.07)], 0.056, tint, 7)
	k.tube([Vector3(-0.06, 0.29, 0.05), Vector3(-0.14, 0.28, 0.16), Vector3(-0.19, 0.2, 0.27)], 0.032, tint.lightened(0.4), 6, 0.42)
	if node_kind == "crystal":
		_point(k, Vector3(-0.06, 0.25, 0.05), Vector3(-8, 18, 14), 0.094, 0.48, tint)
		_point(k, Vector3(0.12, 0.25, 0), Vector3(12, -13, -22), 0.073, 0.35, tint)
	else:
		_stone(k, Vector3(-0.06, 0.24, 0.05), Vector3(0.23, 0.17, 0.19), tint, 17)
		_stone(k, Vector3(0.14, 0.24, 0), Vector3(0.18, 0.14, 0.17), tint, -21)


## Bram's vein sample, broken open like a geode. The lip curls back into the cut.
static func _geode(k: RoundKit, vein: Color) -> void:
	_stone(k, Vector3.ZERO, Vector3(0.81, 0.2, 0.69), SHALE)
	k.frame = RoundKit.pose(Vector3(-0.04, 0.24, -0.04), Vector3(46, -12, 0))
	k.lathe([Vector2(0, -0.18), Vector2(0.19, -0.12), Vector2(0.288, -0.015), Vector2(0.3, 0.07),
		Vector2(0.273, 0.1), Vector2(0.236, 0.104), Vector2(0.194, 0.093), Vector2(0.17, 0.05), Vector2(0, 0.04)],
		[SHALE, SLATE, SLATE, PEACH, CREAM, vein, vein.darkened(0.24), SHALE], Vector3.ZERO, Vector3.ZERO, 13)
	for i: int in 7:
		var angle: float = TAU * i / 7.0
		_point(k, Vector3(cos(angle) * 0.114, 0.035, sin(angle) * 0.114), Vector3(0, i * 27, 0), 0.057, 0.09 + (i % 3) * 0.035, vein)
	k.frame = Transform3D.IDENTITY
	_stone(k, Vector3(0.245, 0.055, 0.125), Vector3(0.25, 0.16, 0.25), vein, 34)


## Vance's wordless labels have a folded cream edge and a little punched dot.
static func _label(k: RoundKit, at: Vector3, tint: Color) -> void:
	k.box(Vector3(0.2, 0.128, 0.033), CREAM, at, Vector3(0, 0, -7), 0.014, 0.009)
	k.ball(Vector3(0.071, 0.071, 0.024), tint, at + Vector3(0.025, 0, 0.017), Vector3.ZERO, 8)
	k.ball(Vector3(0.025, 0.025, 0.02), LEATHER, at + Vector3(-0.066, 0.027, 0.018), Vector3.ZERO, 6)


static func _core(k: RoundKit, kind: String, band: Color) -> void:
	var earth: bool = kind == "sediment"
	var deep: bool = kind == "deep_core"
	_stone(k, Vector3.ZERO, Vector3(0.72, 0.147, 0.63), LEATHER if earth else BLUE)
	k.frame = RoundKit.pose(Vector3(0.04, 0.084, 0), Vector3(-6, 0, -9 if earth else 8))
	var tint: Color = band if earth else BLUE
	k.lathe([Vector2(0, 0), Vector2(0.175, 0.01), Vector2(0.193, 0.04), Vector2(0.193, 0.132),
		Vector2(0.148, 0.16), Vector2(0.149, 0.235), Vector2(0.152, 0.277), Vector2(0.15, 0.39),
		Vector2(0.145, 0.425), Vector2(0.15, 0.494), Vector2(0.13, 0.521), Vector2(0, 0.525)],
		[IRON, BRASS, LEATHER, BRASS, PEACH if earth else ICE, tint, CREAM if earth else SNOW,
		LEATHER if earth else BLUE, tint if earth else ICE, CREAM, tint if earth else SNOW], Vector3.ZERO, Vector3.ZERO, 14)
	if earth:
		# The loose flake from the last slice is still perched on its end.
		_stone(k, Vector3(-0.015, 0.514, 0), Vector3(0.22, 0.047, 0.2), band)
	else:
		for i: int in (3 if deep else 1):
			_point(k, Vector3((i - 1 if deep else 0) * 0.074, 0.5, 0), Vector3(5, 10, 13 - 13 * i), 0.054, 0.14 if deep else 0.079, ICE)
		if deep:
			k.ring(0.154, 0.02, BRASS, Vector3(0, 0.365, 0), Vector3.ZERO, 12)
	_label(k, Vector3(0, 0.148, 0.175), CLAY if earth else BLUE)
	k.frame = Transform3D.IDENTITY


static func _sample(k: RoundKit, kind: String) -> void:
	var liquid: bool = kind in ["water", "brine"]
	var bulb: bool = kind in ["bubble", "vent_sample"]
	var dust: bool = kind == "dust"
	var tint: Color = SAGE if kind == "brine" else (BLUE if liquid or bulb else CLAY)
	_stone(k, Vector3.ZERO, Vector3(0.73, 0.135, 0.68), SHALE)
	_stone(k, Vector3(-0.211, 0.042, 0.137), Vector3(0.25, 0.145, 0.24), ICE if liquid or bulb else PEACH)
	k.frame = RoundKit.pose(Vector3(0.036, 0.093, -0.023), Vector3(0, -12, 0))
	var shoulder: float = 0.222 if dust else 0.32
	var neck: float = 0.098 if liquid or bulb else 0.193
	var top: float = shoulder + (0.158 if liquid else 0.078)
	var belly: float = 0.25 if dust or bulb else 0.207
	k.lathe([Vector2(0, 0), Vector2(0.15, 0.006), Vector2(0.192, 0.036), Vector2(0.2, 0.078),
		Vector2(belly, shoulder * 0.68), Vector2(0.203, shoulder), Vector2(neck, shoulder + 0.042),
		Vector2(neck, top), Vector2(0, top + 0.004)], [IRON, LEATHER, BRASS, tint, ICE if bulb else CREAM, tint, tint, LEATHER])
	k.can(neck + 0.016, neck + 0.01, 0.084, BRASS, Vector3(0, top - 0.01, 0), Vector3.ZERO, 12)
	_label(k, Vector3(0, shoulder * 0.66, belly - 0.01), tint)
	if kind == "brine":
		# A bail on the side of the salt bottle.
		k.tube([Vector3(0.076, 0.439, 0), Vector3(0.215, 0.414, 0), Vector3(0.268, 0.32, 0), Vector3(0.174, 0.213, 0)], 0.028, LEATHER)
		# Salt has crept out round the stopper.
		_point(k, Vector3(-0.01, top + 0.055, 0), Vector3(0, 0, 12), 0.07, 0.17, CREAM)
		_point(k, Vector3(0.07, top + 0.045, 0), Vector3(0, 0, -34), 0.05, 0.12, CREAM)
	elif kind == ZoneHazards.SAMPLE:
		# A little valve wheel on the gas bottle.
		k.rod(Vector3(0, top, 0), Vector3(0, top + 0.13, 0), 0.032, IRON)
		k.ring(0.128, 0.026, CLAY, Vector3(0, top + 0.12, 0))
		k.rod(Vector3(-0.128, top + 0.12, 0), Vector3(0.128, top + 0.12, 0), 0.021, CLAY)
	elif bulb:
		k.ball(Vector3(0.119, 0.102, 0.119), SNOW, Vector3(0, top + 0.09, 0), Vector3.ZERO, 10, RoundKit.GLASS)
	elif not liquid and not dust:
		k.tube([Vector3(-0.105, top + 0.06, 0), Vector3(-0.085, top + 0.136, 0),
			Vector3(0.084, top + 0.136, 0), Vector3(0.106, top + 0.06, 0)], 0.024, LEATHER)
	else:
		k.ball(Vector3(neck * 1.45, 0.048, neck * 1.45), tint, Vector3(0, top + 0.072, 0), Vector3.ZERO, 10)
	k.frame = Transform3D.IDENTITY


static func _latch(k: RoundKit) -> void:
	k.box(Vector3(0.138, 0.13, 0.045), BRASS, Vector3.ZERO, Vector3.ZERO, 0.02)
	k.ball(Vector3(0.055, 0.055, 0.032), CREAM, Vector3(0, -0.014, 0.024), Vector3.ZERO, 8)


static func _salvage(k: RoundKit, kind: String) -> void:
	_stone(k, Vector3.ZERO, Vector3(0.74, 0.151, 0.64), SLATE)
	match kind:
		MineDepth.CASE:
			# The rolled lid projects past both ends and the flat sides of the trunk.
			k.box(Vector3(0.66, 0.24, 0.42), LEATHER, Vector3(0, 0.217, 0), Vector3.ZERO, 0.06)
			k.can(0.222, 0.222, 0.69, CLAY, Vector3(0.345, 0.314, 0), Vector3(0, 0, 90), 16)
			for x: float in [-0.212, 0.212]:
				k.can(0.232, 0.232, 0.05, IRON, Vector3(x + 0.025, 0.314, 0), Vector3(0, 0, 90), 16)
		"lost_gear":
			# A trail pack with its bedroll still strapped on.
			k.frame = RoundKit.pose(Vector3(0, 0.329, 0), Vector3(-8, 12, 8))
			k.box(Vector3(0.398, 0.472, 0.294), SAGE, Vector3.ZERO, Vector3.ZERO, 0.112, 0.082)
			k.box(Vector3(0.313, 0.217, 0.13), LEATHER, Vector3(0, -0.06, 0.142), Vector3.ZERO, 0.06)
			k.can(0.103, 0.103, 0.556, PEACH, Vector3(0.278, 0.25, 0), Vector3(0, 0, 90))
			for x: float in [-0.114, 0.114]:
				k.can(0.112, 0.112, 0.045, LEATHER, Vector3(x + 0.0225, 0.25, 0), Vector3(0, 0, 90))
				k.rod(Vector3(x, 0.25, 0.093), Vector3(x, 0, 0.155), 0.021, LEATHER)
			k.frame = Transform3D.IDENTITY
		"robot_parts":
			# When the heap model is missing, leave a broken arm and one eye.
			k.ball(Vector3(0.45, 0.37, 0.39), CREAM, Vector3(-0.07, 0.26, 0))
			k.can(0.095, 0.086, 0.086, BLUE, Vector3(-0.07, 0.28, 0.18), Vector3(90, 0, 0))
			k.rod(Vector3(0.14, 0.115, 0.12), Vector3(0.272, 0.419, -0.08), 0.06, IRON)
			k.ball(Vector3.ONE * 0.172, BRASS, Vector3(0.272, 0.419, -0.08))
		"probe":
			k.rod(Vector3(-0.1, 0.09, 0), Vector3(0.118, 0.55, 0), 0.068, BRASS)
			k.ball(Vector3(0.28, 0.227, 0.26), CREAM, Vector3(0.1, 0.493, 0), Vector3.ZERO, 12)
			k.ball(Vector3(0.166, 0.166, 0.1), BLUE, Vector3(0.1, 0.5, 0.103), Vector3.ZERO, 10, RoundKit.GLASS)
			_point(k, Vector3(-0.136, 0.073, 0.02), Vector3(13, 0, 21), 0.095, 0.29, ICE)
		"case":
			k.box(Vector3(0.56, 0.255, 0.39), SAGE, Vector3(0, 0.218, 0), Vector3.ZERO, 0.093)
			k.box(Vector3(0.574, 0.115, 0.405), CREAM, Vector3(0, 0.357, 0), Vector3.ZERO, 0.099)
			k.tube([Vector3(-0.112, 0.39, 0), Vector3(-0.084, 0.503, 0), Vector3(0.084, 0.503, 0), Vector3(0.112, 0.39, 0)], 0.029, LEATHER)
			for x: float in [-0.163, 0.163]:
				k.box(Vector3(0.07, 0.114, 0.04), BRASS, Vector3(x, 0.313, 0.2))
		"gear":
			# A drowned gauge, its needle still stuck at the stop.
			k.frame = RoundKit.pose(Vector3(0, 0.264, 0), Vector3(48, -16, 14))
			k.can(0.195, 0.233, 0.153, LEATHER, Vector3(0, -0.117, 0))
			k.ring(0.206, 0.035, BRASS, Vector3(0, 0.044, 0))
			k.can(0.185, 0.18, 0.034, CREAM, Vector3(0, 0.023, 0))
			k.rod(Vector3(0, 0.068, 0), Vector3(-0.117, 0.068, 0.038), 0.015, IRON)
			k.ball(Vector3.ONE * 0.059, CLAY, Vector3(0, 0.065, 0), Vector3.ZERO, 8)
			k.frame = Transform3D.IDENTITY
		"scrap":
			# The cut ends of a bent return pipe and its paired collars.
			k.tube([Vector3(-0.222, 0.206, 0.127), Vector3(-0.163, 0.193, -0.092), Vector3(0.073, 0.203, -0.14),
				Vector3(0.192, 0.29, -0.06), Vector3(0.194, 0.354, 0.122)], 0.086, CLAY, 9)
			for end: Vector3 in [Vector3(-0.222, 0.206, 0.127), Vector3(0.194, 0.354, 0.122)]:
				k.ring(0.085, 0.029, BRASS, end, Vector3(90, 0, 0), 10)
				k.ball(Vector3(0.142, 0.142, 0.031), IRON, end + Vector3.BACK * 0.012, Vector3.ZERO, 8)


static func hatch(parent: Node3D, span: float, height: float, arch_too: bool = true) -> void:
	RoundKit.node(parent, "HatchCover", "deep_hatch", _cover)
	if not arch_too:
		return
	var arch: Node3D = TunnelLook.add_support_arch(parent, Vector3(0, 0, -1.25), span, height)
	RoundKit.node(arch, "FieldKit", "deep_field_kit", _field_kit, Vector3(0, height + 0.11, 0.175))


## The boot tread slopes into a dark gasket. Both pulls fold flat into the cover.
static func _cover(k: RoundKit) -> void:
	k.lathe([Vector2(1.223, 0), Vector2(1.24, 0.024), Vector2(1.204, 0.063), Vector2(1.165, 0.079),
		Vector2(1.017, 0.088), Vector2(0.99, 0.064), Vector2(0.9, 0.065), Vector2(0.862, 0.093),
		Vector2(0.817, 0.107), Vector2(0, 0.109)], [IRON, LEATHER, PEACH, CLAY, LEATHER, IRON, SHALE, SLATE, SLATE],
		Vector3.ZERO, Vector3.ZERO, 36)
	k.ring(0.94, 0.028, CREAM, Vector3(0, 0.08, 0), Vector3.ZERO, 32, RoundKit.MATTE, 0.8)
	for i: int in 12:
		k.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, 30 * i, 0))
		k.can(0.056, 0.048, 0.04, BRASS, Vector3(0, 0.072, 1.097), Vector3.ZERO, 7)
		k.rod(Vector3(-0.024, 0.112, 1.085), Vector3(0.024, 0.112, 1.109), 0.007, LEATHER, 5)
	k.frame = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]:
		var x: float = side * 0.62
		k.box(Vector3(0.223, 0.034, 0.483), IRON, Vector3(x, 0.108, 0), Vector3.ZERO, 0.106, 0.014)
		k.tube([Vector3(x, 0.114, -0.182), Vector3(x - side * 0.044, 0.132, -0.123),
			Vector3(x - side * 0.044, 0.132, 0.123), Vector3(x, 0.114, 0.182)], 0.032, BRASS, 8)
		for z: float in [-0.225, 0.07]:
			k.rod(Vector3(0.34 * side, 0.115, z), Vector3(0.01 * side, 0.115, z + 0.195), 0.045, CREAM)
		for z: float in [-0.56, 0.56]:
			k.rod(Vector3(0.035 * side, 0.107, z), Vector3(0.43 * side, 0.107, z), 0.022, SHALE)


## All three hang on the front of the same log. The origin sits just inside
## its bark. Nothing dangles more than 0.57 m below the center of the beam.
static func _field_kit(k: RoundKit) -> void:
	# Coiled rescue line with a leather keeper and one loose end.
	for i: int in 3:
		k.ring(0.172 + 0.014 * i, 0.03, CREAM if i == 1 else BRASS,
			Vector3(-0.746, -0.247, 0.058 + 0.048 * i), Vector3(90, 0, 0), 16)
	k.tube([Vector3(-0.9, -0.37, 0.13), Vector3(-0.918, -0.478, 0.115), Vector3(-0.87, -0.529, 0.098)], 0.028, BRASS)
	k.box(Vector3(0.115, 0.206, 0.255), LEATHER, Vector3(-0.746, -0.023, 0.084), Vector3.ZERO, 0.047)
	k.ball(Vector3(0.063, 0.063, 0.029), BRASS, Vector3(-0.746, -0.02, 0.213), Vector3.ZERO, 8)

	# Orin's stamped brass direction marker. A raised V echoes the lid.
	k.can(0.268, 0.249, 0.123, LEATHER, Vector3(0, -0.055, -0.062), Vector3(90, 0, 0), 18)
	k.ring(0.211, 0.038, BRASS, Vector3(0, -0.055, 0.055), Vector3(90, 0, 0), 18)
	k.tube([Vector3(-0.122, -0.01, 0.07), Vector3(0, -0.137, 0.07), Vector3(0.122, -0.01, 0.07)], 0.034, CREAM, 8)

	# A sewn specimen pouch, buttoned shut and buckled to the rail.
	k.frame = RoundKit.pose(Vector3(0.748, -0.319, 0.068), Vector3(0, -6, 6))
	for side: float in [-1.0, 1.0]:
		k.rod(Vector3(side * 0.143, 0.09, 0), Vector3(side * 0.111, 0.348, -0.103), 0.043, LEATHER)
	k.box(Vector3(0.484, 0.348, 0.21), SAGE, Vector3.ZERO, Vector3.ZERO, 0.1, 0.072)
	k.box(Vector3(0.461, 0.195, 0.126), CREAM, Vector3(0, 0.079, 0.079), Vector3.ZERO, 0.061)
	for i: int in 6:
		var x: float = -0.166 + 0.062 * i
		k.rod(Vector3(x, 0.03, 0.146), Vector3(x + 0.032, 0.03, 0.146), 0.009, LEATHER, 5)
	k.ball(Vector3(0.097, 0.097, 0.054), CLAY, Vector3(0, 0.012, 0.148), Vector3.ZERO, 10)
	k.frame = Transform3D.IDENTITY


## Three reusable grates. Only the emission material belongs to this vent.
static func vent(parent: Node3D, data: Dictionary, glow: StandardMaterial3D) -> Dictionary:
	RoundKit.node(parent, "VentLip", "deep_vent_lip", _lip)
	var slots: Array[ArrayMesh] = []
	for count: int in range(1, 4):
		slots.append(RoundKit.made("deep_slots/%d" % count, _slots.bind(count)))
	var grate := MeshInstance3D.new()
	grate.name = "Grate"
	grate.mesh = slots[0]
	grate.material_override = glow
	parent.add_child(grate)
	return { "vent": data, "glow": glow, "grate": grate, "slots": slots }


static func show_slots(entry: Dictionary, heat: float) -> void:
	var grate: MeshInstance3D = entry["grate"]
	var slots: Array[ArrayMesh] = entry["slots"]
	var shape: ArrayMesh = slots[2 if heat >= 1.0 else (1 if heat > 0.08 else 0)]
	if grate.mesh != shape:
		grate.mesh = shape


static func _lip(k: RoundKit) -> void:
	k.lathe([Vector2(1.17, 0), Vector2(1.18, 0.033), Vector2(1.1, 0.066), Vector2(0.842, 0.072),
		Vector2(0.805, 0.111), Vector2(0.743, 0.115), Vector2(0.712, 0.081), Vector2(0, 0.079)],
		[SHALE, SLATE, SHALE, IRON, SLATE, SHALE, IRON], Vector3.ZERO, Vector3.ZERO, 28)
	for i: int in 11:
		k.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, 30 * (i + 1), 0))
		_stone(k, Vector3(0, 0.044, 0.995), Vector3(0.49, 0.087 + 0.013 * (i % 3), 0.359),
			SLATE if i % 3 == 0 else LEATHER, (i % 4) * 6 - 10)
	k.frame = Transform3D.IDENTITY
	# Orin punches three holes in the tag, one for each gas sample.
	k.box(Vector3(0.464, 0.073, 0.264), BRASS, Vector3(0, 0.089, 0.988), Vector3.ZERO, 0.103, 0.026)
	for x: float in [-0.113, 0.0, 0.113]:
		k.can(0.042, 0.039, 0.021, LEATHER, Vector3(x, 0.114, 0.988), Vector3.ZERO, 8)
	for side: float in [-1.0, 1.0]:
		k.rod(Vector3(side * 0.175, 0.105, 0.845), Vector3(side * 0.175, 0.108, 1.12), 0.036, IRON)


## One cool slit, two as the pressure builds, three at full heat. The slot
## edges disappear into the iron face, leaving the steam shapes readable above.
static func _slots(k: RoundKit, count: int) -> void:
	for i: int in count:
		var x: float = (i - (count - 1) * 0.5) * 0.378
		var length: float = 0.494 - absf(x) * 0.28
		k.tube([Vector3(x - 0.026, 0.071, length), Vector3(x + 0.051, 0.084, length * 0.57),
			Vector3(x + 0.048, 0.087, length * 0.28), Vector3(x - 0.048, 0.087, -length * 0.28),
			Vector3(x - 0.051, 0.084, -length * 0.57), Vector3(x + 0.026, 0.071, -length)], 0.069, CREAM, 8)


## Keep the original pile and sign transform. The old center can be only
## 0.15 m from rock, even beyond it along a two-cell fall. Face the nearest
## blocked cell and set the stones back onto the open side of that boundary.
static func rockfall(parent: Node3D, at: Vector3, beside: Vector3, grid: PackedStringArray, blocked: Array) -> Node3D:
	var pile := Node3D.new()
	pile.name = "Rockfall"
	pile.position = at
	pile.scale = Vector3.ONE * 2.0
	parent.add_child(pile)
	var toward := Vector3.ZERO
	for cell: Vector2i in blocked:
		var delta: Vector3 = TunnelRock.at_in(grid, cell) - beside
		if delta.length_squared() == TunnelRock.CELL_M * TunnelRock.CELL_M:
			toward = delta.normalized()
			break
	var center: Vector3 = beside + toward * 0.64
	var yaw: float = Vector3.FORWARD.signed_angle_to(toward, Vector3.UP)
	RoundKit.node(pile, "Breakdown", "deep_breakdown", _breakdown, (center - at) * 0.5, Vector3(0, rad_to_deg(yaw), 0))
	return pile


## Drawn at half size, like the original pile. A spare drill shank with two
## leather wraps is wedged in the broken face.
static func _breakdown(k: RoundKit) -> void:
	_stone(k, Vector3.ZERO, Vector3(1.043, 0.111, 0.563), BASALT)
	_stone(k, Vector3(-0.187, 0.033, -0.036), Vector3(0.57, 0.253, 0.449), BASALT.lightened(0.2), 4)
	_stone(k, Vector3(0.196, 0.032, 0.008), Vector3(0.484, 0.312, 0.416), BASALT, -8)
	_stone(k, Vector3(0.051, 0.208, -0.036), Vector3(0.482, 0.24, 0.384), BASALT.lightened(0.2), -6)
	_stone(k, Vector3(-0.31, 0.046, 0.161), Vector3(0.254, 0.132, 0.195), PEACH, 23)
	_stone(k, Vector3(0.321, 0.027, 0.162), Vector3(0.277, 0.196, 0.173), BASALT.lightened(0.2), -20)
	for i: int in 6:
		var width: float = 0.105 + 0.036 * (i % 3)
		_stone(k, Vector3(-0.426 + 0.159 * i, 0, 0.247 + 0.037 * (i % 2)),
			Vector3(width, width * 0.58, width * 0.76), BASALT.lightened(0.2) if i % 2 == 1 else BASALT, i * 13)
	k.frame = RoundKit.pose(Vector3(-0.036, 0.094, 0.151), Vector3(14, 0, 39))
	k.can(0.041, 0.048, 0.413, CLAY, Vector3.ZERO, Vector3.ZERO, 9)
	for y: float in [0.279, 0.336]:
		k.can(0.054, 0.054, 0.037, LEATHER, Vector3(0, y, 0), Vector3.ZERO, 9)
	k.can(0.057, 0.063, 0.046, BRASS, Vector3(0, 0.387, 0), Vector3.ZERO, 10)
	k.frame = Transform3D.IDENTITY


static func chips(parent: Node3D) -> void:
	const OFFSETS: Array[Vector3] = [Vector3(-0.45, 0.07, -0.35), Vector3(0.42, 0.06, 0.30), Vector3(-0.18, 0.05, 0.48)]
	for i: int in OFFSETS.size():
		var at: Vector3 = OFFSETS[i]
		RoundKit.node(parent, "Chip%d" % i, "deep_chip/%d" % i, _chip.bind(at.y, i), at, Vector3(0, 90.0 * at.x + 22.0, 0))


static func _chip(k: RoundKit, rise: float, index: int) -> void:
	_stone(k, Vector3.DOWN * rise, Vector3(0.31, rise * 2.0, 0.251), SLATE if index == 1 else SHALE)
	# Pale drill scar across the fresh break.
	k.rod(Vector3(-0.086, rise * 0.8, 0.048), Vector3(0.066, rise * 0.939, -0.043), 0.012, PEACH, 6)
