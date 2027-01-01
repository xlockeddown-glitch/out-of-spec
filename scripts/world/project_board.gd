class_name ProjectBoard
extends Node3D
## The project board on the path south of Station Square: the plan of the open station project (StationProjects) pinned up, three
## pegs that fill as its stages are finished, and a crate for what has been brought. Everybody sees the same.

const SIZE := Vector3(2.3, 2.0, 0.55)
const DIG_REFUSAL: String = "The project board stands here. Keep this spot clear so everyone can reach it."
const LOOK_EVERY_S: float = 0.2
const WOOD := FootbridgeLook.LOG
const DARK := FootbridgeLook.LOG_DARK
const CREAM := Color("fff1d3")
const TILE := Color("e0674f")
const PLAN := Color("4f9fb5")
const CHALK := Color("f4fbf5")
const PEG_OFF := Color("cdb592")
const PEG_ON := Color("7ccf8a")

## This PC's walker and rovers, as Vector3(x, z, radius): nothing turns solid around them.
var local_spots: Callable = Callable()
var _shown: Array = []
var _look: Node3D
var _body: StaticBody3D
var _look_in_s: float = 0.0


static func turn() -> float:
	return deg_to_rad(float(DataManager.get_value(StationProjects.TABLE, "board", {})["turn"]))


## The ground it takes up, with its crate and bucket.
static func footprint() -> Rect2:
	var half := Vector2(SIZE.x * 0.5, SIZE.z * 0.5)
	var wide := Vector2(absf(cos(turn())) * half.x + absf(sin(turn())) * half.y, absf(sin(turn())) * half.x + absf(cos(turn())) * half.y)
	return Rect2(StationProjects.board_at() - wide, wide * 2.0)


static func on_footprint(cell: Vector2i) -> bool:
	return footprint().grow(1.0).has_point((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M)


func _init() -> void:
	name = "ProjectBoard"


func _ready() -> void:
	var at: Vector2 = StationProjects.board_at()
	position = Vector3(at.x, 0.0, at.y)
	rotation.y = turn()
	_body = StaticBody3D.new()
	_body.name = "Body"
	_body.collision_layer = 0  # _guard() makes it solid once nobody stands there
	_body.collision_mask = 0
	var box := BoxShape3D.new()
	box.size = SIZE
	var hull := CollisionShape3D.new()
	hull.shape = box
	hull.position.y = SIZE.y * 0.5
	_body.add_child(hull)
	add_child(_body)
	GameState.gem_pouch_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	GameState.terrain_changed.connect(_settle)
	_settle()
	refresh()


func _settle() -> void:
	position.y = Terrain.height(StationProjects.board_at(), GameState.dug)


func refresh() -> void:
	var id: String = StationProjects.open_id(GameState)
	var all_done: bool = StationProjects.ids().all(func(each: String) -> bool: return StationProjects.is_done(GameState, each))
	var brought: int = 0
	for item: String in StationProjects.kept(GameState).brought:
		brought += 1
	var now: Array = [id, 3 if all_done else StationProjects.built(GameState, id) if id != "" else 0, brought]
	if now == _shown:
		return
	_shown = now
	if _look != null:
		_look.queue_free()
	_look = build(now[0], now[1], now[2])
	add_child(_look)


func _process(delta: float) -> void:
	_look_in_s -= delta
	if _look_in_s > 0.0 or _body.collision_layer != 0:
		return
	_look_in_s = LOOK_EVERY_S
	var ground: Rect2 = footprint()
	var spots: Array = local_spots.call() if local_spots.is_valid() else []
	if not spots.any(func(spot: Vector3) -> bool: return ground.grow(spot.z).has_point(Vector2(spot.x, spot.y))):
		_body.collision_layer = Ford.LAYER_WORLD


static func build(id: String, pegs: int, brought: int) -> Node3D:
	var out := Node3D.new()
	out.name = "Look"
	RoundKit.node(out, "Frame", "project_board_frame", _frame)
	RoundKit.node(out, "Plan", "project_board_plan_%s" % id, _plan.bind(id))
	RoundKit.node(out, "Pegs", "project_board_pegs_%d" % pegs, _pegs.bind(pegs))
	if brought > 0:
		RoundKit.node(out, "Brought", "project_board_brought_%d" % mini(brought, 2), _brought.bind(mini(brought, 2)))
	return out


static func _frame(k: RoundKit) -> void:
	for x: float in [-0.98, 0.98]:
		k.can(0.11, 0.09, 2.0, WOOD, Vector3(x, -0.1, 0), Vector3.ZERO, 14, 0.03)
		for s: int in 6:
			var way: float = TAU * s / 6.0
			k.ball(Vector3(0.22, 0.17, 0.2), FootbridgeLook.STONE[(s + int(x > 0)) % 5], Vector3(x + cos(way) * 0.16, 0.05, sin(way) * 0.16), Vector3(0, 90.0 - rad_to_deg(way), 0), 9)
		for i: int in 3:
			k.ring(0.105, 0.025, FootbridgeLook.ROPE, Vector3(x, 0.56 + i * 0.045, 0), Vector3.ZERO, 12)
	# The board itself: four rounded planks in a thicker frame.
	for i: int in 4:
		k.box(Vector3(1.86, 0.285, 0.07), FootbridgeLook.BOARD[i], Vector3(0, 0.86 + i * 0.29, 0.0), Vector3.ZERO, 0.07, 0.03)
	for y: float in [0.69, 1.9]:
		k.tube([Vector3(-1.0, y, 0.02), Vector3(1.0, y, 0.02)], 0.065, WOOD, 10)
	# A small tiled roof, with the tiles overlapping toward the front.
	for side: float in [-1.0, 1.0]:
		for i: int in 9:
			k.ball(Vector3(0.3, 0.1, 0.5), TILE if i % 2 == 0 else TILE.lightened(0.14), Vector3(-1.12 + i * 0.28, 2.05, side * 0.17), Vector3(side * 32.0, 0, 0), 10)
	k.tube([Vector3(-1.26, 2.17, 0), Vector3(1.26, 2.17, 0)], 0.06, TILE.darkened(0.2), 10)
	for x: float in [-1.28, 1.28]:
		k.ball(Vector3.ONE * 0.16, CREAM, Vector3(x, 2.17, 0))
	# A hammer on a nail, a paint bucket with its brush, and the crate.
	k.rod(Vector3(0.79, 0.84, 0.08), Vector3(0.79, 1.24, 0.08), 0.026, DARK)
	k.box(Vector3(0.25, 0.1, 0.1), FootbridgeLook.IRON.lightened(0.15), Vector3(0.79, 1.27, 0.08), Vector3.ZERO, 0.035)
	k.can(0.13, 0.155, 0.27, FootbridgeLook.IRON.lightened(0.3), Vector3(0.68, 0.0, 0.26), Vector3.ZERO, 16, 0.02)
	k.can(0.135, 0.135, 0.02, PEG_ON, Vector3(0.68, 0.255, 0.26), Vector3.ZERO, 16, 0.005)
	k.rod(Vector3(0.66, 0.25, 0.26), Vector3(0.79, 0.5, 0.2), 0.024, WOOD)
	k.ball(Vector3(0.09, 0.13, 0.08), PEG_ON, Vector3(0.67, 0.28, 0.26))
	for i: int in 2:
		k.box(Vector3(0.78, 0.15, 0.05), FootbridgeLook.BOARD[i + 1], Vector3(-0.42, 0.11 + i * 0.17, 0.44), Vector3.ZERO, 0.04)
		for x: float in [-0.79, -0.05]:
			k.box(Vector3(0.05, 0.15, 0.4), FootbridgeLook.BOARD[3 - i], Vector3(x, 0.11 + i * 0.17, 0.25), Vector3.ZERO, 0.04)
	k.box(Vector3(0.72, 0.05, 0.38), DARK, Vector3(-0.42, 0.06, 0.25), Vector3.ZERO, 0.02)


## The pinned sheet: blue, with the place drawn on it in chalk. Without an open project, two small sheets.
static func _plan(k: RoundKit, id: String) -> void:
	if id == "":
		_sheet(k, Vector3(-0.48, 1.32, 0.06), Vector2(0.74, 0.66), 4.0, CREAM)
		_bridge(k, Vector3(-0.48, 1.3, 0.085), 0.3, PLAN)
		_sheet(k, Vector3(0.28, 1.35, 0.06), Vector2(0.68, 0.66), -5.0, CREAM)
		_lamps(k, Vector3(0.28, 1.33, 0.085), 0.28, PLAN)
		return
	_sheet(k, Vector3(-0.16, 1.32, 0.06), Vector2(1.28, 0.78), 1.5, PLAN)
	match id:
		StationProjects.LAMP_LINE:
			_lamps(k, Vector3(-0.16, 1.32, 0.085), 0.52, CHALK)
		StationProjects.KETTLE_ROOM:
			_kettle(k, Vector3(-0.16, 1.3, 0.085), 0.52, CHALK)
		StationProjects.PICNIC_SPOT:
			_picnic(k, Vector3(-0.16, 1.3, 0.085), 0.55, CHALK)
		_:
			_bridge(k, Vector3(-0.16, 1.3, 0.085), 0.55, CHALK)


static func _sheet(k: RoundKit, at: Vector3, size: Vector2, tilt: float, tint: Color) -> void:
	k.box(Vector3(size.x, size.y, 0.02), tint, at, Vector3(0, 0, tilt), 0.05, 0.008)
	for x: float in [-0.44, 0.44]:
		var pin: Vector2 = Vector2(x * size.x, size.y * 0.42).rotated(deg_to_rad(tilt))
		k.ball(Vector3.ONE * 0.07, TILE, at + Vector3(pin.x, pin.y, 0.03), Vector3.ZERO, 10)


static func _bridge(k: RoundKit, at: Vector3, half: float, ink: Color) -> void:
	for up: float in [0.0, 0.3]:
		var line: Array[Vector3] = []
		for i: int in 13:
			var t: float = i / 6.0 - 1.0
			line.append(at + Vector3(t * half, (up + (1.0 - t * t) * 0.24) * half, 0))
		k.tube(line, 0.018, ink, 6)
	for i: int in 5:
		var t: float = i / 2.0 - 1.0
		var y: float = (1.0 - t * t) * 0.24
		k.rod(at + Vector3(t, y, 0) * half, at + Vector3(t, y + 0.34, 0) * half, 0.014, ink, 6)
	for x: float in [-0.45, 0.45]:
		k.rod(at + Vector3(x, 0.15, 0) * half, at + Vector3(x, -0.34, 0) * half, 0.026, ink, 6)
	var wave: Array[Vector3] = []
	for i: int in 17:
		wave.append(at + Vector3(i / 8.0 - 1.0, -0.42 + sin(i * 1.6) * 0.045, 0) * half)
	k.tube(wave, 0.014, ink, 6)


static func _lamps(k: RoundKit, at: Vector3, half: float, ink: Color) -> void:
	for i: int in 3:
		var x: float = (i - 1) * 0.72
		k.tube(RoundKit.curve([at + Vector3(x, -0.5, 0) * half, at + Vector3(x, 0.3, 0) * half, at + Vector3(x + 0.08, 0.5, 0) * half, at + Vector3(x + 0.24, 0.44, 0) * half]), 0.018, ink, 6)
		k.ball(Vector3(0.24, 0.3, 0.06) * half, FootbridgeLook.SQUASH, at + Vector3(x + 0.25, 0.26, 0) * half, Vector3.ZERO, 10)
		if i < 2:
			k.tube(RoundKit.curve([at + Vector3(x, 0.24, 0) * half, at + Vector3(x + 0.36, 0.02, 0) * half, at + Vector3(x + 0.72, 0.24, 0) * half]), 0.011, ink, 6)
	k.rod(at + Vector3(-0.95, -0.5, 0) * half, at + Vector3(0.95, -0.5, 0) * half, 0.014, ink, 6)


static func _line(k: RoundKit, at: Vector3, half: float, points: Array[Vector2], thick: float, ink: Color) -> void:
	var line: Array[Vector3] = []
	for point: Vector2 in points:
		line.append(at + Vector3(point.x, point.y, 0) * half)
	k.tube(line, thick, ink, 6)


## A round stove with its pipe and kettle, and a low wall with a bench.
static func _kettle(k: RoundKit, at: Vector3, half: float, ink: Color) -> void:
	k.ring(0.3 * half, 0.018, ink, at + Vector3(-0.35, -0.2, 0) * half, Vector3(90, 0, 0), 20)
	k.ball(Vector3(0.28, 0.28, 0.06) * half, FootbridgeLook.SQUASH, at + Vector3(-0.35, -0.2, 0) * half, Vector3.ZERO, 12)
	k.ball(Vector3(0.3, 0.22, 0.08) * half, ink, at + Vector3(-0.25, 0.21, 0) * half, Vector3.ZERO, 12)
	_line(k, at, half, [Vector2(-0.55, 0.05), Vector2(-0.55, 0.66)], 0.022, ink)
	_line(k, at, half, [Vector2(-0.95, 0.1), Vector2(-0.75, 0.3), Vector2(-0.3, 0.46), Vector2(0.3, 0.44), Vector2(0.75, 0.28), Vector2(0.95, 0.05)], 0.018, ink)
	for end: float in [-0.95, 0.95]:
		_line(k, at, half, [Vector2(end, 0.08), Vector2(end, -0.5)], 0.018, ink)
	_line(k, at, half, [Vector2(0.15, -0.2), Vector2(0.85, -0.2)], 0.024, ink)
	for x: float in [0.25, 0.75]:
		_line(k, at, half, [Vector2(x, -0.2), Vector2(x, -0.5)], 0.016, ink)
	_line(k, at, half, [Vector2(-0.95, -0.5), Vector2(0.95, -0.5)], 0.014, ink)


## A table under a striped awning, with its ropes and pegs.
static func _picnic(k: RoundKit, at: Vector3, half: float, ink: Color) -> void:
	_line(k, at, half, [Vector2(-0.62, 0.22), Vector2(-0.5, 0.58), Vector2(0.5, 0.58), Vector2(0.62, 0.22), Vector2(-0.62, 0.22)], 0.018, ink)
	for x: float in [-0.28, 0.0, 0.28]:
		_line(k, at, half, [Vector2(x * 0.8, 0.56), Vector2(x, 0.23)], 0.026, FootbridgeLook.SQUASH)
	for side: float in [-1.0, 1.0]:
		_line(k, at, half, [Vector2(side * 0.58, 0.22), Vector2(side * 0.58, -0.5)], 0.018, ink)
		_line(k, at, half, [Vector2(side * 0.62, 0.24), Vector2(side * 0.94, -0.44)], 0.011, ink)
		k.ball(Vector3.ONE * 0.09 * half, ink, at + Vector3(side * 0.94, -0.46, 0) * half, Vector3.ZERO, 8)
	_line(k, at, half, [Vector2(-0.34, -0.12), Vector2(0.34, -0.12)], 0.026, ink)
	_line(k, at, half, [Vector2(0, -0.12), Vector2(0, -0.48)], 0.024, ink)
	_line(k, at, half, [Vector2(-0.98, -0.5), Vector2(0.98, -0.5)], 0.014, ink)


## Three pegs down the right side of the plan, green for each finished stage.
static func _pegs(k: RoundKit, filled: int) -> void:
	for i: int in 3:
		var at := Vector3(0.79, 1.44 + i * 0.145, 0.05)
		k.ring(0.052, 0.016, DARK, at, Vector3(90, 0, 0), 12)
		k.ball(Vector3(0.1, 0.1, 0.075), PEG_ON if i < filled else PEG_OFF, at + Vector3(0, 0, 0.02), Vector3.ZERO, 12)


static func _brought(k: RoundKit, kinds: int) -> void:
	for i: int in 4:
		k.ball(Vector3(0.24, 0.2, 0.22), FootbridgeLook.STONE[i], Vector3(-0.68 + (i % 2) * 0.2, 0.33 + (i / 2) * 0.06, 0.2 + (i / 2) * 0.13), Vector3(0, i * 50, 0), 10)
	if kinds > 1:
		for i: int in 3:
			k.ball(Vector3(0.2, 0.18, 0.2), FootbridgeLook.SQUASH if i % 2 == 0 else CREAM, Vector3(-0.27 + (i % 2) * 0.13, 0.36, 0.18 + i * 0.07), Vector3.ZERO, 10)
			k.leaf(0.13, 0.07, FootbridgeLook.LEAF, Vector3(-0.27 + (i % 2) * 0.13, 0.44, 0.18 + i * 0.07), Vector3(0, i * 70, 40))
