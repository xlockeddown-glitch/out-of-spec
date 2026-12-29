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
const SAGE := Color8(145, 165, 109)
const ICE := Color("#a6c8e4")
const FROST := Color("#e4f2fa")
const SNOW := Color("#fff9ef")
## Every hub outline shares this landing: the shelves sit on its west wall, in view on arrival.
## The drawn rock bulges up to 0.7 m past its cell, so a shelf stands out this far from the face,
## with its back sunk in the stone and its underside above a walking operator's hat.
const SHELF_CELL := Vector2i(8, 17)
const SHELF_OUT_M: float = 0.8
const SHELF_UP_M: float = 2.0
const SHELF_SCALE: float = 1.35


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
		_stone(k, foot, Vector3(width, tall, width), VallesLook.BANDS[i], 0.16 if i % 2 == 1 else -0.08)
	for i: int in 3:
		k.ball(Vector3(0.075, 0.094, 0.055), LINEN, Vector3((i - 1) * 0.093,
				0.26 + 0.024 * i, 0.295 - absf(i - 1) * 0.018), Vector3(0, 0, -16), 8)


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
	_stone(k, Vector3.ZERO, Vector3(0.65, 0.43, 0.66), IRON, 0.14)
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
	_stone(k, Vector3.UP * 1.78, Vector3(0.64, 0.26, 0.49), COPPER, -0.15)
	_stone(k, Vector3.UP * 1.98, Vector3(0.62, 0.42, 0.48), SLATE, 0.19)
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


## On the west wall of the landing, facing the aisle.
static func _add_shelf(parent: Node3D, called: String, key: String, draw: Callable) -> void:
	var at: Vector3 = TunnelRock.at_in(TunnelRock.MAP, SHELF_CELL)
	at += Vector3(SHELF_OUT_M - TunnelRock.CELL_M * 0.5, SHELF_UP_M, TunnelRock.CELL_M * 0.5)
	RoundKit.node(parent, called, key, draw, at, Vector3(0, 90, 0)).scale = Vector3.ONE * SHELF_SCALE


## Run the shelf back into the wall and seat the samples on its top.
static func _shelf(k: RoundKit, x: float, width: float, tint: Color) -> void:
	k.box(Vector3(width, 0.1, 1.16), tint, Vector3(x, 0.05, -0.485), Vector3.ZERO, 0.05)
	k.frame.origin.y = 0.1


static func add_canyon_foot(parent: Node3D) -> void:
	_add_shelf(parent, "SampleLedge", "far_ledge", _ledge)


static func _ledge(k: RoundKit) -> void:
	_shelf(k, 0.1, 2.3, VallesLook.SHALE_RUST)
	# The three beds of a broken shelf, and a little matching cairn.
	for i: int in 3:
		var tint: Color = VallesLook.BANDS[i]
		_stone(k, Vector3(-0.345 + i * 0.031, i * 0.118, 0),
				Vector3(1.23 - i * 0.186, 0.152, 0.138), tint, 0.16)
		_stone(k, Vector3(0.527 - i * 0.012, i * 0.089, 0.004),
				Vector3(0.42 - i * 0.102, 0.111, 0.137), tint.lightened(0.12), -0.23)
	for i: int in 5:
		var w: float = 0.127 - i * 0.011
		_stone(k, Vector3(0.757 + 0.097 * i, 0, 0.004), Vector3(w, w * 0.72, w),
				VallesLook.TALUS_TONES[i % 4], 0.21)
	# Vance's dust brush rests across the top bed, bristles over the edge.
	k.rod(Vector3(-0.66, 0.406, 0), Vector3(-0.237, 0.406, 0), 0.032, SAGE)
	k.rod(Vector3(-0.287, 0.406, 0), Vector3(-0.19, 0.406, 0), 0.046, COPPER)
	for i: int in range(-1, 2):
		k.rod(Vector3(-0.208, 0.41 + i * 0.018, 0), Vector3(-0.044, 0.419 + i * 0.035, 0),
				0.026, LINEN if i == 0 else WORN)


static func add_lava_foot(parent: Node3D) -> void:
	_add_shelf(parent, "LavaRoots", "far_roots", _roots)


static func _roots(k: RoundKit) -> void:
	_shelf(k, 0, 2.78, WORN)
	# Ropes of cooling lava with a fork of pale light between the folds.
	_stone(k, Vector3.ZERO, Vector3(2.69, 0.224, 0.142), INK, 0.0)
	for i: int in 3:
		var y: float = 0.16 + i * 0.094
		var span: float = 1.12 - 0.195 * i
		var path: Array[Vector3] = RoundKit.curve([Vector3(-span, y - 0.085, 0),
				Vector3(-0.4, y + 0.025, 0), Vector3(0.045, y, 0),
				Vector3(0.39, y + 0.086, 0), Vector3(span, y - 0.066, 0)], 3)
		k.tube(path, 0.068, IRON.lerp(SLATE, 0.45 + i * 0.3).lightened(0.1 * i), 8, 0.89)
	var vein: Array[Vector3] = [Vector3(-0.68, 0.119, 0.028), Vector3(-0.394, 0.206, 0.058),
			Vector3(-0.217, 0.204, 0.059), Vector3(0.014, 0.324, 0.058),
			Vector3(0.226, 0.363, 0.057), Vector3(0.387, 0.418, 0.049)]
	k.tube(vein, 0.03, LINEN, 6, 0.58, RoundKit.GLOW)
	k.tube([vein[2], Vector3(0.018, 0.154, 0.057), Vector3(0.143, 0.102, 0.045)],
			0.022, WORN, 6, 0.59, RoundKit.GLOW)
	# A little scatter of stars caught in the crust below Bram's skylight.
	for p: Vector3 in [Vector3(0.388, 0.399, 0.041), Vector3(0.566, 0.294, 0.036),
			Vector3(0.735, 0.172, 0.04)] as Array[Vector3]:
		k.ball(Vector3(0.107, 0.038, 0.055), LINEN, p, Vector3.ZERO, 8)
		k.ball(Vector3(0.039, 0.103, 0.051), SNOW, p + Vector3.BACK * 0.008, Vector3.ZERO, 8)


static func add_snow_foot(parent: Node3D) -> void:
	_add_shelf(parent, "SnowCases", "far_cases", _cases)


static func _cases(k: RoundKit) -> void:
	_shelf(k, -0.21, 1.88, HIDE)
	for i: int in 2:
		var x: float = -0.736 + i * 0.661
		var h: float = 0.374 + i * 0.133
		k.box(Vector3(0.63, h, 0.134), HIDE, Vector3(x, h * 0.5, 0), Vector3.ZERO, 0.049)
		k.box(Vector3(0.605, h - 0.074, 0.14), COPPER, Vector3(x, h * 0.5, 0), Vector3.ZERO, 0.048)
		for side: float in [-1.0, 1.0]:
			k.box(Vector3(0.047, h, 0.153), IRON, Vector3(x + side * 0.214, h * 0.5 + 0.009, 0), Vector3.ZERO, 0.016)
		k.box(Vector3(0.637, 0.068, 0.155), WORN, Vector3(x, h, 0), Vector3.ZERO, 0.052)
		_stone(k, Vector3(x, h + 0.008, 0), Vector3(0.716, 0.121, 0.159), SNOW, 0.17)
		k.ball(Vector3(0.182, 0.136, 0.082), FROST, Vector3(x + 0.134, h + 0.036, 0.042), Vector3.ZERO, 10)
	# A pair of mittens clipped under the taller lid, thumbs turned in.
	for side: float in [-1.0, 1.0]:
		var wrist := Vector3(-0.075 + side * 0.085, 0.436, 0.064)
		k.ball(Vector3(0.111, 0.184, 0.045), SAGE, wrist + Vector3.DOWN * 0.086, Vector3.ZERO, 10)
		k.ball(Vector3(0.057, 0.072, 0.042), SAGE, wrist + Vector3(-side * 0.052, -0.074, 0.003), Vector3.ZERO, 8)
		k.box(Vector3(0.12, 0.049, 0.04), LINEN, wrist, Vector3.ZERO, 0.018)
		k.rod(wrist + Vector3.UP * 0.013, wrist + Vector3.UP * 0.064, 0.018, HIDE)
	# Two spare cores sealed for the journey back.
	for i: int in 2:
		var x: float = 0.414 + i * 0.184
		var h: float = 0.418 - i * 0.092
		k.can(0.079, 0.074, 0.093, IRON, Vector3.RIGHT * x, Vector3.ZERO, 10)
		k.can(0.065, 0.065, h, ICE, Vector3(x, 0.059, 0), Vector3.ZERO, 12, 0.014, RoundKit.GLASS)
		k.can(0.071, 0.071, 0.038, FROST, Vector3(x, 0.189 + i * 0.074, 0), Vector3.ZERO, 10)
		k.can(0.077, 0.066, 0.075, SAGE, Vector3(x, h + 0.034, 0), Vector3.ZERO, 10)
