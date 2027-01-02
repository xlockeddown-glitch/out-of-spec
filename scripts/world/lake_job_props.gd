class_name LakeJobProps
extends Node3D
## The jobs use the existing reserved beach and camp. These pieces add no solids or layout draws.

const FLOAT_COLORS: Array[Color] = [Color(0.23, 0.57, 0.77), Color(0.91, 0.65, 0.26), Color(0.35, 0.48, 0.29)]
const FLOAT_M: Array[Vector3] = [Vector3(0.27, 0.17, 0.22), Vector3(0.25, 0.14, 0.19), Vector3(0.32, 0.17, 0.24)]
const ROPE := Color(0.74, 0.58, 0.37)
const TUB := Color(0.20, 0.49, 0.48)
const CLOTH := Color(0.37, 0.33, 0.53)

var _tray: Node3D
var _floats: Array[Node3D] = []
var _tub_water: Node3D
var _buoy: Node3D
var _flame: MeshInstance3D
var _lens: MeshInstance3D
var _trial: Node3D
var _sink: Tween

var _camp: UmbraCamp
var _blanket: MeshInstance3D
var _rolled: MeshInstance3D
var _sheet: MeshInstance3D
var _imogen: NpcFigure


static func shore(parent: Node3D) -> void:
	var props := LakeJobProps.new()
	props.name = "PuckerOverflowJob"
	props._build_shore()
	parent.add_child(props)


static func camp(parent: UmbraCamp) -> void:
	var props := LakeJobProps.new()
	props.name = "UmbraClothJobs"
	props._camp = parent
	props._build_camp()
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
	var water_at := Vector3(0.12, 0.255, -0.08)
	_tub_water = RoundKit.node(_tray, "TubWater", "lake1297_tub_water", func(k: RoundKit) -> void:
		k.can(0.182, 0.182, 0.014, Color(0.34, 0.68, 0.75)), water_at)
	for index: int in FLOAT_M.size():
		var at := Vector3(-0.39 + 0.33 * index, FLOAT_M[index].y * 0.5, 0.27)
		_floats.append(RoundKit.node(_tray, "Float" + str(index + 1), "lake1297_float_" + str(index), _float.bind(index), at))

	_buoy = Node3D.new()
	_buoy.name = "BrackLakeLampBuoy"
	_buoy.position = Vector3(LakeOverflowQuest.BUOY_AT.x, PuckerLake.WATER_LEVEL_M, LakeOverflowQuest.BUOY_AT.y)
	add_child(_buoy)
	RoundKit.node(_buoy, "FloatAndLamp", "lake1297_lamp_buoy", func(k: RoundKit) -> void:
		_float(k, 0)
		k.can(0.080, 0.067, 0.036, PuckerProps.IRON, Vector3.UP * 0.118)
		k.can(0.073, 0.067, 0.031, PuckerProps.IRON, Vector3.UP * 0.29)
		for x: float in [-0.045, 0.045]:
			for z: float in [-0.039, 0.039]:
				k.rod(Vector3(x, 0.125, z), Vector3(x, 0.29, z), 0.010, PuckerProps.IRON))
	_flame = TunnelLook.part(TunnelLook.sphere(0.052), Vector3.UP * 0.20, TunnelLook.glow_mat(UmbraCamp.LAMP, 2.0))
	_buoy.add_child(_flame)
	_lens = TunnelLook.part(TunnelLook.sphere(0.054), _flame.position, TunnelLook.flat_mat(UmbraCamp.WHITE.darkened(0.28)))
	_buoy.add_child(_lens)
	_trial = Node3D.new()
	_trial.name = "BrackRopeTrial"
	_trial.hide()
	_trial.position = _buoy.position
	add_child(_trial)
	for index: int in FLOAT_M.size():
		RoundKit.node(_trial, "Trial" + str(index + 1), "lake1297_trial_" + str(index), _trial_float.bind(index)).hide()


static func _float(k: RoundKit, index: int) -> void:
	var shape: Vector3 = FLOAT_M[index]
	var tint: Color = FLOAT_COLORS[index]
	k.ball(shape, tint, Vector3.ZERO, Vector3(0, index * 0.6, -0.16))
	k.ball(shape * Vector3(0.72, 0.64, 0.75), tint.lightened(0.08), Vector3(-0.04, 0.027, 0.018))
	k.ring(0.029, 0.008, ROPE, Vector3(shape.x * 0.49, 0.01, 0.0), Vector3(0.45, 0.0, 0.86), 10)


static func _trial_float(k: RoundKit, index: int) -> void:
	_float(k, index)
	k.can(0.052, 0.060, 0.11, PuckerProps.IRON, Vector3(0, -0.15, 0))
	k.tube([Vector3(0.1, 0.02, 0), Vector3(0.24, 0.08, 0.24), Vector3(0.18, 0.10, 0.46)],
		0.012, ROPE, 6)


static func _tub(k: RoundKit) -> void:
	var at := Vector3(0.12, 0.014, -0.08)
	k.lathe([Vector2(0, 0), Vector2(0.15, 0), Vector2(0.17, 0.03), Vector2(0.21, 0.27),
		Vector2(0.19, 0.27), Vector2(0.15, 0.035), Vector2(0, 0.035)], [TUB], at)
	k.ring(0.197, 0.016, TUB.lightened(0.15), at + Vector3.UP * 0.27)
	k.rod(at + Vector3(-0.18, 0.259, 0.08), at + Vector3(-0.29, 0.217, 0.08), 0.021, PuckerProps.IRON)
	var jug := Vector3(-0.21, 0.015, 0)
	k.lathe([Vector2(0, 0), Vector2(0.067, 0), Vector2(0.081, 0.172), Vector2(0.071, 0.172),
		Vector2(0.056, 0.02), Vector2(0, 0.02)], [UmbraCamp.WHITE], jug)
	k.ring(0.062, 0.012, UmbraCamp.WHITE, jug + Vector3(-0.07, 0.09, 0), Vector3(PI * 0.5, 0, 0), 10)


func _build_camp() -> void:
	var tent: Node3D = _camp.get_node("Tent1")
	var at := Vector3(tent.position.x + 1.045, tent.position.y, tent.position.z)
	_blanket = RoundKit.node(self, "LovedayBlanketPegged", "lake1297_umbra_blanket", _door_cloth, at, Vector3(0, PI / 2, 0))
	_rolled = RoundKit.node(self, "LovedayBlanketRolled", "lake1297_umbra_roll", func(k: RoundKit) -> void:
		k.rod(Vector3(-0.34, 0, 0), Vector3(0.34, 0, 0), 0.088, CLOTH)
		for x: float in [-0.23, 0.23]:
			k.ring(0.083, 0.013, ROPE, Vector3(x, 0, 0), Vector3(0, 0, PI / 2), 10), at + Vector3.UP * 1.08, Vector3(0, PI / 2, 0))
	var sheet_at: Vector3 = (_camp.get_node("Tent3") as Node3D).position + Vector3(0, 0.92, 1.13)
	_sheet = RoundKit.node(self, "ValeEclipseSheet", "lake1297_umbra_sheet", _painted_sheet, sheet_at)
	_imogen = NpcFigure.make("imogen")
	_imogen.position = ClaimPatch.ground(UmbraCrescentQuest.spot())
	_imogen.rotation.y = PI
	(_imogen.get_node("MoodIcon") as Node3D).hide()
	add_child(_imogen)


static func _door_cloth(k: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-0.31, 1.09, 0), Vector3(0, 1.11, 0.02), Vector3(0.31, 1.09, 0)]),
		PackedVector3Array([Vector3(-0.60, 0.7, 0.01), Vector3(0, 0.72, 0.08), Vector3(0.60, 0.7, 0.01)]),
		PackedVector3Array([Vector3(-0.84, 0.12, 0.01), Vector3(0, 0.05, 0.1), Vector3(0.84, 0.12, 0.01)]),
	]
	k.skin(rows, [CLOTH, CLOTH.lightened(0.14)], false, RoundKit.MATTE, false, true)
	for x: float in [-0.72, 0.72]:
		k.rod(Vector3(x, 0.10, 0.051), Vector3(x, 0.27, 0.051), 0.029, ROPE, 7)


static func _painted_sheet(k: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = []
	# Stitched cloth with a crescent painted between two intersecting arcs.
	for band: int in 25:
		var y: float = 0.33 - band * 0.027
		var extent: float = sqrt(maxf(0.0, 0.26 * 0.26 - y * y))
		var inside: float = 0.18 - extent
		var row := PackedVector3Array()
		for x: float in [-0.53, -extent, minf(inside, extent), 0.53]:
			row.append(Vector3(x, y, 0.027 * cos(x * 8 + y * 2)))
		rows.append(row)
	k.skin(rows, [UmbraCamp.PAPER], false, RoundKit.MATTE, false, true)
	var paint: Array[PackedVector3Array] = []
	for row: PackedVector3Array in rows:
		if absf(row[0].y) < 0.26:
			paint.append(PackedVector3Array([row[1] + Vector3.BACK * 0.008, row[2] + Vector3.BACK * 0.008]))
	k.skin(paint, [FLOAT_COLORS[0].darkened(0.30)], false, RoundKit.MATTE, false, true)
	k.rod(Vector3(-0.62, 0.34, 0), Vector3(0.62, 0.34, 0), 0.016, ROPE)
	for x: float in [-0.58, 0.58]:
		k.rod(Vector3(x, -0.92, 0), Vector3(x, 0.36, 0), 0.035, UmbraCamp.WOOD)
	for x: float in [-0.43, 0.43]:
		k.rod(Vector3(x, 0.23, 0.055), Vector3(x, 0.38, 0.055), 0.027, ROPE)


func _refresh() -> void:
	if _camp != null:
		set_process(false)
		var door: Dictionary = GameState.side_state[UmbraBlanketQuest.ID]
		_blanket.visible = door.stage == "done" and not door.found & UmbraBlanketQuest.OPEN
		_rolled.visible = door.stage == "done" and bool(door.found & UmbraBlanketQuest.OPEN)
		_sheet.visible = SideCase.stage_of(GameState, UmbraCrescentQuest.ID) == "done"
		_imogen.visible = LakeJobs.offered(GameState, UmbraCrescentQuest.ID)
		visible = _camp.is_open()
		return
	var row: Dictionary = GameState.side_state[LakeOverflowQuest.ID]
	var working: bool = LakeJobs.offered(GameState, LakeOverflowQuest.ID)
	_tray.visible = working
	_tub_water.position.y = 0.255 if row.found & LakeOverflowQuest.BRIM else 0.20
	var selected: int = LakeOverflowQuest.selected(row.found)
	for index: int in _floats.size():
		_floats[index].visible = index != selected
	_buoy.visible = row.stage == "lit"
	var sinking: bool = row.stage == "cast" and bool(row.found & LakeOverflowQuest.HINT)
	for index: int in _trial.get_child_count():
		(_trial.get_child(index) as Node3D).visible = sinking and index == int(row.value) - LakeOverflowQuest.THROW
	if sinking and not _trial.visible:
		_trial.position.y = PuckerLake.WATER_LEVEL_M
		if not GameSettings.reduced_effects():
			_sink = create_tween()
			_sink.tween_property(_trial, "position:y", PuckerLake.WATER_LEVEL_M - 0.25, 1.5)
		else:
			_trial.position.y -= 0.25
	elif not sinking and _sink != null:
		_sink.kill()
	_trial.visible = sinking
	set_process(_buoy.visible)
	if _buoy.visible:
		_process(0)


func _process(_delta: float) -> void:
	_flame.visible = Fishing.is_dark()
	_lens.visible = not _flame.visible
