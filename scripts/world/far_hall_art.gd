class_name FarHallArt
extends RefCounted
## Survey gear and stonework. Each piece starts at its sole, with +Z towards the aisle.

const INK := Color("#392936")
const IRON := Color("#504557")
const SLATE := Color("#79677b")
const HIDE := Color("#754336")
const COPPER := Color("#bb6946")
const WORN := Color("#e39b68")
const LINEN := Color("#f5dfb7")
const SAGE := Color("#91a56d")
const ICE := Color("#a6c8e4")
const FROST := Color("#e4f2fa")
const SNOW := Color("#fff9ef")
const UP_FACE := Vector3(90, 0, 0)


## Soft shelves with a slight dip across the bedding plane. The two end rows close
## the solid. Only the shoulders tilt, so even a loose chip has a flat sole.
static func _stone(k: RoundKit, foot: Vector3, size: Vector3, tint: Color, lean: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2.ZERO, Vector2(0.72, 0), Vector2(0.94, 0.13),
			Vector2(1, 0.36), Vector2(0.96, 0.76), Vector2(0.84, 0.93),
			Vector2(0.63, 1), Vector2(0, 1)] as Array[Vector2]:
		var row := PackedVector3Array()
		for j: int in 12:
			var a: float = TAU * j / 12.0
			var dip: float = sin(step.y * PI) * lean
			var r: float = 0.5 * step.x * (1.0 + 0.046 * sin(4.0 * a))
			var p := Vector3(r * cos(a) + 0.24 * dip, step.y + dip * r * cos(a), r * sin(a))
			row.append(foot + p * size)
		rows.append(row)
	k.skin(rows, [tint.darkened(0.34), tint.darkened(0.22), tint.darkened(0.12), tint,
			tint.lightened(0.05), tint.lightened(0.12), tint.lightened(0.16)])


## The gate uses CuteNearLook's shared three-metre master, scaled by the caller.
## Six weathered beds in wall order, with three pale chips pressed into the clay.
static func banded_post() -> ArrayMesh:
	return RoundKit.made("far_banded_post", _post)


static func _post(k: RoundKit) -> void:
	const WIDTHS: Array[float] = [0.62, 0.55, 0.59, 0.52, 0.58, 0.56]
	for i: int in WIDTHS.size():
		var width: float = WIDTHS[i]
		var foot := Vector3(0.013 * sin(i * 2.0), i * 0.49, 0)
		var tall: float = 0.55 if i == 5 else 0.53
		_stone(k, foot, Vector3(width, tall, width), VallesLook.BANDS[i], 0.18 if i % 2 == 1 else -0.14)
	for i: int in 3:
		k.ball(Vector3(0.075, 0.094, 0.055), LINEN, Vector3((i - 1) * 0.093,
				0.26 + 0.024 * i, 0.279 - absf(i - 1) * 0.026), Vector3(0, 0, -16), 8)


## A low, flared sample shoe. The six cuts line up across all three cores.
static func add_core(core: Node3D) -> void:
	RoundKit.node(core, "FieldCore", "far_field_core", _core)


static func _core(k: RoundKit) -> void:
	k.lathe([Vector2.ZERO, Vector2(0.10, 0), Vector2(0.12, 0.026),
			Vector2(0.116, 0.061), Vector2(0.102, 0.083), Vector2(0.108, 0.124),
			Vector2(0.096, 0.14), Vector2(0, 0.14)], [INK, IRON, HIDE, COPPER, WORN, LINEN, HIDE])
	var cut: Array[Vector2] = [Vector2(0, 0.11), Vector2(0.087, 0.11)]
	var tones: Array[Color] = [HIDE]
	for i: int in VallesLook.BANDS.size():
		var y: float = 0.11 + i * 0.104
		var tint: Color = VallesLook.BANDS[i]
		cut.append(Vector2(0.096, y + 0.014))
		cut.append(Vector2(0.096, y + 0.09))
		cut.append(Vector2(0.087, y + 0.104))
		tones.append(tint.darkened(0.18))
		tones.append(tint)
		tones.append(tint.lightened(0.12))
	cut.append(Vector2(0, 0.734))
	tones.append(LINEN)
	k.lathe(cut, tones)
	k.can(0.108, 0.103, 0.073, HIDE, Vector3.UP * 0.71)
	k.can(0.105, 0.093, 0.047, SAGE, Vector3.UP * 0.762)
	_handle(k, Vector3.UP * 0.79, 0.059, 0.083, 0.014, LINEN)


## A bent bail with its ends buried in the sockets.
static func _handle(k: RoundKit, foot: Vector3, half: float, rise: float, thick: float, tint: Color) -> void:
	var path: Array[Vector3] = []
	for i: int in 9:
		var a: float = PI * i / 8.0
		path.append(foot + Vector3(-half * cos(a), rise * sin(a), 0))
	k.tube(path, thick, tint, 8)


static func add_pillar(post: Node3D, height: float) -> void:
	RoundKit.node(post, "ProppedBasalt", "far_basalt", _pillar).scale.y = height / 2.4


static func _pillar(k: RoundKit) -> void:
	# A cinched waist and three splintered flutes under a broad cap.
	_stone(k, Vector3.ZERO, Vector3(0.67, 0.43, 0.67), IRON, 0.14)
	_stone(k, Vector3.UP * 0.36, Vector3(0.49, 1.61, 0.48), IRON, -0.07)
	for i: int in 3:
		var x: float = (i - 1) * 0.153
		var z: float = 0.19 - absf(i - 1) * 0.064
		var foot := Vector3(x, 0.28, z)
		_stone(k, foot, Vector3(0.215, 1.64, 0.205), SLATE if i == 1 else IRON.lightened(0.13), 0.08)
		# Three different veins picked out in the broken face.
		var ores: Array[Color] = [WORN, LINEN, SAGE]
		k.tube([foot + Vector3(-0.034, 0.26, 0.077), foot + Vector3(0.016, 0.43, 0.097),
				foot + Vector3(-0.012, 0.51, 0.101), foot + Vector3(0.038, 0.65, 0.081)], 0.027, ores[i], 6, 0.52)
	_stone(k, Vector3.UP * 1.78, Vector3(0.68, 0.26, 0.67), COPPER, -0.15)
	_stone(k, Vector3.UP * 1.98, Vector3(0.64, 0.42, 0.62), SLATE, 0.19)
	# Bram's two splayed braces, held by the same collar.
	k.can(0.325, 0.319, 0.105, HIDE, Vector3.UP * 0.356)
	for side: float in [-1.0, 1.0]:
		k.rod(Vector3(0.13 * side, 0.385, 0.24), Vector3(0.239 * side, 0.78, 0.099), 0.047, COPPER)
		k.ball(Vector3(0.073, 0.073, 0.06), LINEN, Vector3(0.136 * side, 0.413, 0.282), Vector3.ZERO, 8)


static func add_marker(beacon: Node3D) -> void:
	RoundKit.node(beacon, "SkylightLantern", "far_lantern", _lantern)


## A pocket skylight. The guard bars double as props for the hood.
static func _lantern(k: RoundKit) -> void:
	k.lathe([Vector2.ZERO, Vector2(0.279, 0), Vector2(0.341, 0.024),
			Vector2(0.33, 0.052), Vector2(0.25, 0.087), Vector2(0.21, 0.165),
			Vector2(0.154, 0.196), Vector2(0, 0.196)], [INK, HIDE, LINEN, COPPER, HIDE, WORN, INK])
	k.lathe([Vector2(0, 0.162), Vector2(0.17, 0.162), Vector2(0.196, 0.249),
			Vector2(0.097, 0.36), Vector2(0.102, 0.43), Vector2(0.198, 0.49),
			Vector2(0.21, 0.534), Vector2(0, 0.534)], [INK, IRON, SLATE, HIDE, COPPER, LINEN, IRON])
	k.ball(Vector3(0.375, 0.373, 0.375), OlympusLook.EMBER_ORANGE, Vector3.UP * 0.629,
			Vector3.ZERO, 16, RoundKit.GLOW)
	for i: int in 4:
		var direction := Vector3.RIGHT.rotated(Vector3.UP, i * PI * 0.5 + 0.25)
		k.tube([direction * 0.17 + Vector3.UP * 0.51, direction * 0.201 + Vector3.UP * 0.615,
				direction * 0.173 + Vector3.UP * 0.751], 0.019, IRON, 8)
		k.rod(direction * 0.243 + Vector3.UP * 0.072, direction * 0.095 + Vector3.UP * 0.375, 0.031, WORN)
	k.lathe([Vector2(0, 0.72), Vector2(0.217, 0.72), Vector2(0.232, 0.747),
			Vector2(0.21, 0.78), Vector2(0.076, 0.85), Vector2(0, 0.85)], [IRON, HIDE, WORN, COPPER, LINEN])
	_handle(k, Vector3.UP * 0.827, 0.074, 0.116, 0.018, IRON)


static func add_rack(rack: Node3D) -> void:
	RoundKit.node(rack, "ColdBox", "far_rack", _rack)


## Bubbles and bands of dust trapped in the ice. The year collars step up
## across the row, so the pattern reads even without their warm colour.
static func _ice_core(k: RoundKit, x: float, year: float) -> void:
	var at := Vector3.RIGHT * x
	k.can(0.144, 0.122, 0.127, COPPER, at + Vector3.UP * 0.144, Vector3.ZERO, 12)
	k.lathe([Vector2(0, 0.22), Vector2(0.094, 0.22), Vector2(0.102, 0.27),
			Vector2(0.102, 0.316), Vector2(0.101, 0.33), Vector2(0.102, 0.566),
			Vector2(0.101, 0.584), Vector2(0.102, 0.71), Vector2(0.087, 0.768),
			Vector2(0, 0.768)], [IRON, ICE, FROST, SLATE, ICE, FROST, ICE, SNOW, FROST],
			at, Vector3.ZERO, 14, RoundKit.GLASS)
	k.can(0.114, 0.114, 0.054, PolarLook.CORE_AMBER, at + Vector3.UP * (year - 0.027),
			Vector3.ZERO, 12, 0.009, RoundKit.GLOW)
	k.ball(Vector3(0.043, 0.05, 0.032), SNOW, at + Vector3(0.025, 0.703, 0.094), Vector3.ZERO, 8)
	k.can(0.12, 0.109, 0.081, SAGE, at + Vector3.UP * 0.722, Vector3.ZERO, 12)
	k.can(0.104, 0.083, 0.045, LINEN, at + Vector3.UP * 0.783, Vector3.ZERO, 12)


static func _rack(k: RoundKit) -> void:
	k.box(Vector3(1.99, 0.129, 0.49), IRON, Vector3.UP * 0.115, Vector3.ZERO, 0.13)
	k.box(Vector3(1.94, 0.061, 0.465), WORN, Vector3.UP * 0.174, Vector3.ZERO, 0.122)
	k.box(Vector3(1.96, 0.11, 0.18), HIDE, Vector3(0, 0.745, -0.136), Vector3.ZERO, 0.076)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.33, 0.092, 0.425), HIDE, Vector3(0.768 * side, 0.046, 0), Vector3.ZERO, 0.084)
		k.rod(Vector3(0.916 * side, 0.127, 0.087), Vector3(0.881 * side, 0.759, -0.135), 0.059, COPPER)
		k.ball(Vector3(0.127, 0.119, 0.072), LINEN, Vector3(0.881 * side, 0.745, -0.043), Vector3.ZERO, 8)
	for i: int in 5:
		_ice_core(k, (i - 2) * 0.4, 0.4 + 0.12 * (i % 3))
	_handle(k, Vector3(0, 0.769, -0.14), 0.29, 0.158, 0.036, SAGE)


## Same 1.8 m square as the old cover. A recessed throat, two barrel hinges
## and a pull at the near edge leave the middle easy to see from overhead.
static func add_hatch(parent: Node3D, at: Vector3, vent: bool) -> void:
	if vent:
		RoundKit.node(parent, "VentGrille", "far_vent", _hatch.bind(true), at)
	else:
		RoundKit.node(parent, "CanyonGrille", "far_crawl", _hatch.bind(false), at)


static func _hatch(k: RoundKit, vent: bool) -> void:
	var rim: Color = SLATE if vent else COPPER
	k.box(Vector3(1.79, 0.074, 1.79), HIDE, Vector3.UP * 0.037, Vector3.ZERO, 0.39, 0.029)
	k.box(Vector3(1.746, 0.077, 1.746), rim, Vector3.UP * 0.069, Vector3.ZERO, 0.37, 0.03)
	k.can(0.754, 0.738, 0.064, INK, Vector3.UP * 0.058, Vector3.ZERO, 32)
	k.ring(0.716, 0.046, WORN if vent else LINEN, Vector3.UP * 0.112, Vector3.ZERO, 32, RoundKit.MATTE, 0.74)
	for side: float in [-1.0, 1.0]:
		var hinge := Vector3(side * 0.406, 0.112, -0.73)
		k.rod(hinge - Vector3.RIGHT * 0.186, hinge + Vector3.RIGHT * 0.186, 0.052, IRON)
		k.rod(hinge - Vector3.RIGHT * 0.118, hinge + Vector3.RIGHT * 0.118, 0.069, WORN, 12)
		for z: float in [-0.586, 0.586]:
			k.can(0.057, 0.05, 0.043, LINEN, Vector3(side * 0.713, 0.092, z), Vector3.ZERO, 6)
	if vent:
		_vent(k)
	else:
		# The three landings of the crawl, with worn centres on the rungs.
		for x: float in [-0.313, 0.313]:
			k.rod(Vector3(x, 0.121, -0.643), Vector3(x, 0.121, 0.643), 0.046, HIDE)
		for z: float in [-0.31, 0.0, 0.31]:
			k.rod(Vector3(-0.345, 0.143, z), Vector3(0.345, 0.143, z), 0.045, COPPER)
			k.rod(Vector3(-0.189, 0.143, z), Vector3(0.189, 0.143, z), 0.054, WORN)
	_handle(k, Vector3(0, 0.088, 0.811), 0.239, 0.104, 0.032, IRON)


static func _vent(k: RoundKit) -> void:
	for i: int in range(-2, 3):
		var z: float = 0.235 * i
		var width: float = 2.0 * sqrt(0.708 * 0.708 - z * z)
		k.box(Vector3(width, 0.069, 0.131), IRON, Vector3(0, 0.131, z), Vector3(12, 0, 0), 0.049)
	# A three-spoke wheel for the steam valves down below.
	k.can(0.12, 0.093, 0.13, HIDE, Vector3.UP * 0.095, Vector3.ZERO, 12)
	k.ring(0.292, 0.041, COPPER, Vector3.UP * 0.22)
	for i: int in 3:
		var end := Vector3.BACK.rotated(Vector3.UP, i * TAU / 3.0) * 0.29
		k.rod(Vector3.UP * 0.205, end + Vector3.UP * 0.219, 0.026, WORN)
	k.can(0.076, 0.068, 0.056, LINEN, Vector3.UP * 0.207, Vector3.ZERO, 6)
