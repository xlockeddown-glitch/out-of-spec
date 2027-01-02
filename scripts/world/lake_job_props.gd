class_name LakeJobProps
extends Node3D
## The jobs use the existing reserved beach and camp. These pieces add no solids or layout draws.

const FLOAT_COLORS: Array[Color] = [Color(0.23, 0.57, 0.77), Color(0.91, 0.65, 0.26), Color(0.35, 0.48, 0.29)]
const FLOAT_M: Array[Vector3] = [Vector3(0.44, 0.28, 0.35), Vector3(0.38, 0.23, 0.30), Vector3(0.50, 0.28, 0.38)]
## The same float on the lake is drawn larger, like the other buoys there.
const LAKE_SCALE := 1.7
const ROPE := Color(0.74, 0.58, 0.37)
const TUB := Color(0.27, 0.58, 0.56)
const WATER := Color(0.36, 0.70, 0.78)
const QUILT: Array[Color] = [Color("#7f74b8"), Color("#5b97bb"), Color("#bd7aa2"), Color("#67a48e"), Color("#9a83ca"), Color("#cf8a69")]
const PATCHES: Array[Color] = [Color("#f0b76a"), Color("#e99a90"), Color("#8fc8b4"), Color("#f5dfb7")]
## The hoop round the tent door: half its width and its height.
const HOOP := Vector2(0.895, 1.206)
const TUB_MID := Vector3(0.24, 0.0, -0.16)
const TUB_FULL_M := 0.385
const SINK_M := 0.55
const SHEET_HALF := Vector2(0.60, 0.40)
const CRESCENT_R := 0.17  # Its area is the 450 square centimeters Imogen works out.

var _tray: Node3D
var _floats: Array[Node3D] = []
var _tub_water: Node3D
var _buoy: Node3D
var _flame: MeshInstance3D
var _lens: MeshInstance3D
var _light: OmniLight3D
var _trial: Node3D
var _sink: Tween

var _camp: UmbraCamp


static func shore(parent: Node3D) -> void:
	var props := LakeJobProps.new()
	props.name = "PuckerOverflowJob"
	props._build_shore()
	parent.add_child(props)


static func camp(parent: UmbraCamp) -> void:
	var props := LakeJobProps.new()
	props.name = "UmbraClothJobs"
	props._camp = parent
	parent.add_child(props)


func _ready() -> void:
	GameState.side_changed.connect(_refresh)
	GameState.quests_changed.connect(_refresh)
	GameState.farm_loaded.connect(_refresh)
	_refresh()


func _build_shore() -> void:
	_tray = Node3D.new()
	_tray.name = "BrackOverflowTub"
	_tray.position = ClaimPatch.ground(LakeOverflowQuest.TUB_AT)
	add_child(_tray)
	RoundKit.node(_tray, "TubAndJug", "lake1297_overflow_kit", _tub)
	_tub_water = RoundKit.node(_tray, "TubWater", "lake1297_tub_water", func(k: RoundKit) -> void:
		k.can(0.283, 0.283, 0.014, WATER)
		for wide: float in [0.13, 0.215]:
			k.ring(wide, 0.006, WATER.lightened(0.32), Vector3(0.02, 0.008, 0.01), Vector3.ZERO, 20, RoundKit.MATTE, 0.5), TUB_MID)
	for index: int in FLOAT_M.size():
		_floats.append(RoundKit.node(_tray, "Float" + str(index + 1), "lake1297_float_" + str(index), _float.bind(index, 1.0), _float_rest(index)))

	_buoy = Node3D.new()
	_buoy.name = "BrackLakeLampBuoy"
	_buoy.position = Vector3(LakeOverflowQuest.BUOY_AT.x, PuckerLake.WATER_LEVEL_M + 0.05, LakeOverflowQuest.BUOY_AT.y)
	add_child(_buoy)
	RoundKit.node(_buoy, "FloatAndLamp", "lake1297_lamp_buoy", func(k: RoundKit) -> void:
		_float(k, 0, LAKE_SCALE)
		_lantern(k, FLOAT_M[0].y * LAKE_SCALE * 0.5 - 0.03)
		_mooring(k))
	_flame = TunnelLook.part(TunnelLook.sphere(0.085), Vector3.UP * (FLOAT_M[0].y * LAKE_SCALE * 0.5 + 0.15), TunnelLook.glow_mat(UmbraCamp.LAMP, 2.0))
	_buoy.add_child(_flame)
	_lens = TunnelLook.part(TunnelLook.sphere(0.085), _flame.position, TunnelLook.flat_mat(UmbraCamp.WHITE.darkened(0.06)))
	_buoy.add_child(_lens)
	_light = OmniLight3D.new()
	_light.position = _flame.position + Vector3.UP * 0.25
	_light.light_color = PuckerProps.LAMP
	_light.light_energy = 1.3
	_light.omni_range = 3.5
	_buoy.add_child(_light)
	_trial = Node3D.new()
	_trial.name = "BrackRopeTrial"
	_trial.hide()
	_trial.position = _buoy.position
	add_child(_trial)
	for index: int in FLOAT_M.size():
		RoundKit.node(_trial, "Trial" + str(index + 1), "lake1297_trial_" + str(index), _trial_float.bind(index)).hide()


static func _float_rest(index: int) -> Vector3:
	return Vector3(-0.52 + 0.52 * index, FLOAT_M[index].y * 0.5, 0.42 if index != 1 else 0.50)


## A float with two rope bands and an eye for the chain. The green one is swollen and has weed on it.
static func _float(k: RoundKit, index: int, big: float) -> void:
	var half: Vector3 = FLOAT_M[index] * big * 0.5
	var tint: Color = FLOAT_COLORS[index]
	k.ball(half * 2.0, tint, Vector3.ZERO, Vector3.ZERO, 18)
	for side: float in [-0.45, 0.45]:
		var across: float = sqrt(1.0 - side * side)
		var band: Array[Vector3] = []
		for i: int in 17:
			var way := Vector2.from_angle(TAU * i / 16.0)
			band.append(Vector3(half.x * side, way.x * half.y * across, way.y * half.z * across) * Vector3(1, 1.01, 1.01))
		k.tube(band, 0.014 * big, ROPE.lightened(0.18), 6)
	for end: float in [-1.0, 1.0]:
		k.ball(Vector3(0.09, 0.11, 0.11) * big, tint.darkened(0.16), Vector3(end * half.x * 0.98, 0, 0))
	k.ring(0.042 * big, 0.012 * big, PuckerProps.STEEL, Vector3(half.x + 0.065 * big, 0, 0), Vector3(90, 0, 0), 12)
	if index == 2:
		for lump: Vector3 in [Vector3(-0.55, 0.62, 0.45), Vector3(0.18, 0.80, 0.42), Vector3(0.62, 0.45, 0.50), Vector3(-0.1, 0.35, 0.88), Vector3(0.1, 0.5, -0.8)]:
			k.ball(Vector3(0.15, 0.10, 0.13) * big, tint.lightened(0.10), lump * half)
		for weed: Vector3 in [Vector3(-0.68, 0.55, 0.60), Vector3(0.0, 0.62, 0.86), Vector3(0.30, 0.50, 0.90)]:
			var top: Vector3 = weed * half
			k.tube([top, top + Vector3(0.02, -0.05, 0.05) * big, top + Vector3(-0.01, -0.13, 0.055) * big, top + Vector3(0.02, -0.17, 0.05) * big],
				0.013 * big, Color(0.47, 0.66, 0.34), 6, 0.3)


## A brass lantern about 40 centimeters tall. Its flame is a part of its own, so it can go on at dusk.
static func _lantern(k: RoundKit, low: float) -> void:
	var at := Vector3.UP * low
	k.lathe([Vector2(0, 0), Vector2(0.15, 0), Vector2(0.155, 0.03), Vector2(0.115, 0.055), Vector2(0, 0.055)], [UmbraLedgeArt.BRASS], at)
	for i: int in 4:
		var way := Vector2.from_angle(TAU * i / 4.0 + PI * 0.25) * 0.108
		k.rod(at + Vector3(way.x, 0.05, way.y), at + Vector3(way.x, 0.29, way.y), 0.011, UmbraLedgeArt.BRASS.darkened(0.22))
	k.lathe([Vector2(0, 0.275), Vector2(0.15, 0.275), Vector2(0.155, 0.295), Vector2(0.10, 0.345), Vector2(0.045, 0.375), Vector2(0.04, 0.40), Vector2(0, 0.41)],
		[UmbraLedgeArt.BRASS], at)
	k.ring(0.055, 0.011, UmbraLedgeArt.BRASS.darkened(0.22), at + Vector3.UP * 0.45, Vector3(90, 0, 0), 14)


## A short rope from the eye of the float down into the water.
static func _mooring(k: RoundKit) -> void:
	var eye := Vector3(FLOAT_M[0].x * LAKE_SCALE * 0.5 + 0.13, 0, 0)
	k.tube(RoundKit.curve([eye, eye + Vector3(0.10, -0.02, 0.05), eye + Vector3(0.22, -0.08, 0.10), eye + Vector3(0.32, -0.24, 0.12)]), 0.019, ROPE, 6)


static func _trial_float(k: RoundKit, index: int) -> void:
	_float(k, index, LAKE_SCALE)
	_lantern(k, FLOAT_M[index].y * LAKE_SCALE * 0.5 - 0.03)
	k.ball(Vector3.ONE * 0.16, UmbraCamp.WHITE.darkened(0.06), Vector3.UP * (FLOAT_M[index].y * LAKE_SCALE * 0.5 + 0.15))
	_mooring(k)


static func _tub(k: RoundKit) -> void:
	var at := TUB_MID
	k.lathe([Vector2(0, 0), Vector2(0.235, 0), Vector2(0.26, 0.025), Vector2(0.29, 0.18), Vector2(0.318, 0.41),
		Vector2(0.285, 0.41), Vector2(0.235, 0.05), Vector2(0, 0.05)], [TUB], at, Vector3.ZERO, 24)
	k.ring(0.302, 0.024, TUB.lightened(0.18), at + Vector3.UP * 0.41, Vector3.ZERO, 24)
	k.ring(0.277, 0.014, UmbraLedgeArt.BRASS, at + Vector3.UP * 0.11, Vector3.ZERO, 24)
	k.ring(0.302, 0.014, UmbraLedgeArt.BRASS, at + Vector3.UP * 0.29, Vector3.ZERO, 24)
	for side: float in [-1.0, 1.0]:
		k.tube(RoundKit.curve([at + Vector3(-0.08, 0.32, side * 0.30), at + Vector3(-0.06, 0.30, side * 0.37), at + Vector3(0.06, 0.30, side * 0.37), at + Vector3(0.08, 0.32, side * 0.30)]),
			0.017, ROPE, 6)
	# The spout sits in the rim and ends over the jug.
	k.tube(RoundKit.curve([at + Vector3(-0.27, 0.385, 0.06), at + Vector3(-0.36, 0.395, 0.07), at + Vector3(-0.43, 0.36, 0.08)]), 0.034, UmbraLedgeArt.BRASS, 10)
	var jug := Vector3(-0.27, 0, -0.06)
	k.lathe([Vector2(0, 0), Vector2(0.10, 0), Vector2(0.118, 0.02), Vector2(0.125, 0.15), Vector2(0.10, 0.25), Vector2(0.115, 0.30),
		Vector2(0.10, 0.30), Vector2(0.088, 0.25), Vector2(0.10, 0.04), Vector2(0, 0.04)], [UmbraCamp.WHITE], jug, Vector3.ZERO, 18)
	k.tube(RoundKit.curve([jug + Vector3(-0.10, 0.25, 0), jug + Vector3(-0.20, 0.24, 0), jug + Vector3(-0.20, 0.11, 0), jug + Vector3(-0.115, 0.08, 0)]),
		0.019, UmbraCamp.WHITE.darkened(0.08), 8)
	for mark: int in 4:
		var out: float = 0.121
		k.rod(jug + Vector3(0.02, 0.05 + mark * 0.035, out), jug + Vector3(0.045 if mark % 2 else 0.06, 0.05 + mark * 0.035, out - 0.014), 0.006, FLOAT_COLORS[0].darkened(0.3), 6)


## Each part is made the first time it shows: most visits to the camp need none of them.
func _camp_part(part_name: String) -> Node3D:
	var made := get_node_or_null(part_name) as Node3D
	if made != null:
		return made
	if part_name == "ValeImogen":
		var imogen: NpcFigure = NpcFigure.make("imogen")
		imogen.name = part_name
		imogen.position = ClaimPatch.ground(UmbraCrescentQuest.spot())
		imogen.rotation.y = PI
		(imogen.get_node("MoodIcon") as Node3D).hide()
		add_child(imogen)
		return imogen
	if part_name == "ValeEclipseSheet":
		# Behind the tent and clear of its canvas, with the paint toward the camp path.
		var sheet_at: Vector3 = (_camp.get_node("Tent3") as Node3D).position + Vector3(0, 0, 1.55)
		return RoundKit.node(self, part_name, "lake1297_umbra_sheet", _painted_sheet, sheet_at)
	var draw: Callable = {"LovedayBlanketPegged": _door_cloth, "LovedayDoorPegs": _door_pegs, "LovedayBlanketRolled": _door_roll}[part_name]
	var at: Vector3 = (_camp.get_node("Tent1") as Node3D).position + Vector3(1.045, 0, 0)
	return RoundKit.node(self, part_name, "lake1297_" + part_name, draw, at, Vector3(0, 90, 0))


func _show_camp_part(part_name: String, on: bool) -> void:
	if on:
		_camp_part(part_name).show()
	elif has_node(part_name):
		_camp_part(part_name).hide()


static func _hoop_half(y: float) -> float:
	return HOOP.x * sqrt(maxf(1.0 - pow(y / HOOP.y, 2.0), 0.0))


static func _fold(x: float, y: float) -> float:
	return 0.125 + 0.026 * cos(x * 15.0) * clampf(1.25 - y, 0.2, 1.0)


## A patchwork quilt along the curve of the door hoop. Two more show their edges under it.
static func _door_cloth(k: RoundKit) -> void:
	const WIDE := 24
	for layer: int in 3:
		var hem: float = 0.045 + 0.05 * layer
		var high: float = 1.17 if layer == 2 else 0.30
		var tall: int = 16 if layer == 2 else 3
		var rows: Array[PackedVector3Array] = []
		for i: int in tall + 1:
			var down: float = float(i) / tall
			var row := PackedVector3Array()
			for j: int in WIDE + 1:
				var x: float = lerpf(-1.0, 1.0, float(j) / WIDE)
				var y: float = lerpf(high, hem + 0.022 * absf(sin(j * PI / 3.0)), down)
				var half: float = _hoop_half(y) - 0.008 * (2 - layer)
				row.append(Vector3(x * half, y, _fold(x * half, y) - 0.026 * (2 - layer)))
			rows.append(row)
		k.cloth(rows, func(row: int, col: int) -> Color:
			if layer < 2:
				return PATCHES[layer]
			var at := Vector2i(floori(col / 4.0), floori(row / 4.0))
			return QUILT[(at.x * 2 + at.y * 3) % QUILT.size()])
	for moon: Array in [[Vector2(-0.02, 0.55), 0.17], [Vector2(-0.46, 0.34), 0.075], [Vector2(0.45, 0.66), 0.075]]:
		_crescent(k, moon[0], moon[1], PATCHES[0] if moon[1] > 0.1 else PATCHES[3], func(x: float, y: float) -> float: return _fold(x, y) + 0.008)
	for star: Vector2 in [Vector2(0.28, 0.36), Vector2(0.20, 0.90), Vector2(-0.30, 0.82), Vector2(-0.16, 0.24), Vector2(0.62, 0.26)]:
		k.ball(Vector3(0.05, 0.05, 0.02), PATCHES[3], Vector3(star.x, star.y, _fold(star.x, star.y) + 0.004), Vector3.ZERO, 8)


## The moon less the same circle moved 0.8 of its radius, laid on any cloth.
static func _crescent(k: RoundKit, mid: Vector2, radius: float, tint: Color, depth: Callable) -> void:
	var rows: Array[PackedVector3Array] = []
	for band: int in 17:
		var y: float = radius * cos(PI * band / 16.0) * 0.998
		var half: float = sqrt(maxf(radius * radius - y * y, 0.0))
		var inner: float = minf(radius * 0.8 - half, half)
		var row := PackedVector3Array()
		for i: int in 4:
			var x: float = mid.x + lerpf(-half, inner, i / 3.0)
			row.append(Vector3(x, mid.y + y, depth.call(x, mid.y + y)))
		rows.append(row)
	k.cloth(rows, func(_row: int, _col: int) -> Color: return tint)


## Wooden pegs over the hoop and the quilt, down to the ground on the side where the light came in.
static func _door_pegs(k: RoundKit) -> void:
	for angle: float in [9.0, 24.0, 40.0, 58.0, 90.0, 122.0, 140.0, 156.0, 171.0]:
		var way := Vector2.from_angle(deg_to_rad(angle))
		var at := Vector3(way.x * HOOP.x, way.y * HOOP.y, 0.135)
		var out := Vector3(way.x, way.y, 0)
		for side: float in [-1.0, 1.0]:
			var off := Vector3(-way.y, way.x, 0) * side * 0.018
			k.rod(at + off - out * 0.085, at + off * 1.5 + out * 0.06, 0.017, ROPE.lightened(0.22), 6)
			k.ball(Vector3.ONE * 0.042, ROPE.lightened(0.22), at + off * 1.5 + out * 0.06, Vector3.ZERO, 6)
		k.ring(0.034, 0.009, PuckerProps.STEEL, at - out * 0.01, Vector3(0, 0, angle), 8)


## All the blankets rolled up over the open door and tied in two places.
static func _door_roll(k: RoundKit) -> void:
	const ROUND := 14
	var middle := func(x: float) -> Vector3: return Vector3(x, 1.02 - 0.05 * cos(x * 2.6), 0.17)
	var rows: Array[PackedVector3Array] = []
	for i: int in 17:
		var x: float = lerpf(-0.56, 0.56, i / 16.0)
		var tie: float = minf(absf(absf(x) - 0.30), 0.10) * 10.0
		var radius: float = lerpf(0.098, 0.125, tie)
		var row := PackedVector3Array()
		for j: int in ROUND + 1:
			var way := Vector2.from_angle(TAU * j / ROUND)
			row.append((middle.call(x) as Vector3) + Vector3(0, way.x, way.y) * radius)
		rows.append(row)
	k.cloth(rows, func(row: int, col: int) -> Color: return QUILT[(floori(row / 4.0) * 2 + floori(col / 4.0) * 3) % QUILT.size()])
	for side: float in [-1.0, 1.0]:
		var end: Vector3 = middle.call(0.56 * side)
		k.ball(Vector3(0.05, 0.235, 0.235), PATCHES[3], end)
		var swirl: Array[Vector3] = []
		for i: int in 21:
			var way := Vector2.from_angle(i * 0.62) * lerpf(0.115, 0.012, i / 20.0)
			swirl.append(end + Vector3(side * 0.027, way.x, way.y))
		k.tube(swirl, 0.011, QUILT[2], 5)
		var tie: Vector3 = middle.call(0.30 * side)
		k.ring(0.103, 0.017, PATCHES[0], tie, Vector3(0, 0, 90), 16)
		k.tube(RoundKit.curve([tie + Vector3(0, 0.10, 0.02), tie + Vector3(0, 0.15, -0.06), tie + Vector3(0, 0.13, -0.18)]), 0.015, PATCHES[0], 6)
		for tail: float in [-1.0, 1.0]:
			k.tube([tie + Vector3(0, -0.06, 0.10), tie + Vector3(tail * 0.035, -0.13, 0.11), tie + Vector3(tail * 0.05, -0.20, 0.10)], 0.012, PATCHES[0], 6)


static func _sheet_fold(x: float, y: float) -> float:
	return 0.03 * cos(x * 11.0 + y * 1.5) * clampf(1.55 - y, 0.35, 1.0)


## A cream tent sheet pegged to a line between two posts, with Imogen's crescent painted on it.
static func _painted_sheet(k: RoundKit) -> void:
	var mid := Vector2(0, 0.78)
	var rows: Array[PackedVector3Array] = []
	for i: int in 13:
		var row := PackedVector3Array()
		for j: int in 25:
			var x: float = lerpf(-SHEET_HALF.x, SHEET_HALF.x, j / 24.0)
			var line: float = 0.035 * (1.0 - pow(x / SHEET_HALF.x, 2.0))
			var y: float = mid.y + lerpf(SHEET_HALF.y - line, -SHEET_HALF.y + 0.018 * absf(sin(j * PI / 4.0)), i / 12.0)
			row.append(Vector3(x, y, _sheet_fold(x, y)))
		rows.append(row)
	k.cloth(rows, func(row: int, col: int) -> Color:
		return UmbraLedgeArt.ROSE if row == 11 or col in [0, 23] else UmbraLedgeArt.PAPER)
	_crescent(k, mid + Vector2(-0.03, 0.0), CRESCENT_R, Color("#2f6ea8"), func(x: float, y: float) -> float: return _sheet_fold(x, y) + 0.008)
	_crescent(k, mid + Vector2(-0.03, 0.0), CRESCENT_R, Color("#2f6ea8"), func(x: float, y: float) -> float: return _sheet_fold(x, y) - 0.008)
	var rope: Array[Vector3] = []
	for i: int in 13:
		var x: float = lerpf(-0.72, 0.72, i / 12.0)
		rope.append(Vector3(x, mid.y + SHEET_HALF.y + 0.008 - 0.035 * (1.0 - pow(x / 0.72, 2.0)), 0))
	k.tube(rope, 0.014, ROPE, 6)
	for side: float in [-1.0, 1.0]:
		k.rod(Vector3(side * 0.74, 0, 0), Vector3(side * 0.72, 1.26, 0), 0.042, UmbraLedgeArt.CHESTNUT, 10)
		k.ball(Vector3.ONE * 0.115, UmbraLedgeArt.BRASS, Vector3(side * 0.72, 1.28, 0))
		k.ball(Vector3(0.30, 0.13, 0.28), UmbraLedgeArt.CLAY, Vector3(side * 0.74, 0.03, 0))
		for turn: int in 2:
			k.ring(0.046, 0.011, ROPE.lightened(0.15), Vector3(side * 0.72, 1.16 + turn * 0.024, 0), Vector3.ZERO, 12)
	for x: float in [-0.48, 0.0, 0.48]:
		var top: float = mid.y + SHEET_HALF.y + 0.008 - 0.035 * (1.0 - pow(x / 0.72, 2.0))
		for lean: float in [-0.013, 0.013]:
			k.rod(Vector3(x + lean, top - 0.085, 0.035), Vector3(x + lean * 1.6, top + 0.04, 0.02), 0.014, ROPE.lightened(0.22), 8)


func _refresh() -> void:
	if _camp != null:
		set_process(false)
		var door: Dictionary = GameState.side_state[UmbraBlanketQuest.ID]
		var hung: bool = bool(door.found & UmbraBlanketQuest.COUNT)
		var open: bool = bool(door.found & UmbraBlanketQuest.OPEN)
		_show_camp_part("LovedayBlanketPegged", hung and not open)
		_show_camp_part("LovedayDoorPegs", hung and not open and door.stage == "done")
		_show_camp_part("LovedayBlanketRolled", open and door.stage == "done")
		_show_camp_part("ValeEclipseSheet", SideCase.stage_of(GameState, UmbraCrescentQuest.ID) == "done")
		_show_camp_part("ValeImogen", LakeJobs.offered(GameState, UmbraCrescentQuest.ID))
		visible = _camp.is_open()
		return
	var row: Dictionary = GameState.side_state[LakeOverflowQuest.ID]
	var working: bool = LakeJobs.offered(GameState, LakeOverflowQuest.ID)
	_tray.visible = working
	_tub_water.position.y = TUB_FULL_M if row.found & LakeOverflowQuest.BRIM else TUB_FULL_M - 0.05
	var selected: int = LakeOverflowQuest.selected(row.found)
	for index: int in _floats.size():
		var deep: float = 0.10 if row.found & LakeOverflowQuest.HELD else -0.02
		_floats[index].position = _float_rest(index) if index != selected else TUB_MID + Vector3.UP * (_tub_water.position.y - deep)
	_buoy.visible = row.stage == "lit"
	var sinking: bool = row.stage == "cast" and bool(row.found & LakeOverflowQuest.HINT)
	for index: int in _trial.get_child_count():
		(_trial.get_child(index) as Node3D).visible = sinking and index == int(row.value) - LakeOverflowQuest.THROW
	if sinking and not _trial.visible:
		_trial.position.y = PuckerLake.WATER_LEVEL_M
		if not GameSettings.reduced_effects():
			_sink = create_tween()
			_sink.tween_property(_trial, "position:y", PuckerLake.WATER_LEVEL_M - SINK_M, 1.5)
		else:
			_trial.position.y -= SINK_M
	elif not sinking and _sink != null:
		_sink.kill()
	_trial.visible = sinking
	set_process(_buoy.visible)
	if _buoy.visible:
		_process(0)


func _process(_delta: float) -> void:
	_flame.visible = Fishing.is_dark()
	_lens.visible = not _flame.visible
	_light.visible = _flame.visible
