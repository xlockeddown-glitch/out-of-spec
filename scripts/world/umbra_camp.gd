class_name UmbraCamp
extends Node3D
## The Umbra Society's camp behind the radio mast (slice 561). A round patch is kept free on every farm
## from the first day. The camp stays hidden, with four pegs and a board in its place, until set_open(true)
## (slice 564). Nothing here is saved. Looks are [PLACEHOLDER]; real models come in slice 573.

const CENTER := Vector2(-94, -70)
const CLEAR_M: float = 9.0
# Where each part stands, from CENTER.
const DESK_AT := Vector2.ZERO
const BOARD_AT := Vector2(0, -0.55)
const LINE_AT := Vector2(0, -4)
const POST_X: float = 4.0
const TENT_AT: Array[Vector2] = [Vector2(-6, 1), Vector2(-5, 5), Vector2(0, 6)]
const TENT_FRONT: Array[Vector2] = [Vector2.RIGHT, Vector2.RIGHT, Vector2.UP]  # x east, y south
const RACK_AT := Vector2(3, 1)
const SUN_CARD_AT := Vector2(3, 4)
const ROVER_AT := Vector2(6, -2)
const RIDE_AT := Vector2(4.4, -2)  # Where a rider stands: beside the rover, toward the desk.
const ROVER_BODY := Vector3(1.75, 1.45, 2.4)
const PEG_M: float = 6.2  # Each way, so the pegs stand just inside the circle.

# The words move to data/umbra.json in slice 564.
const DIG_REFUSAL: String = "The Society has asked for this ground. It's flat, and it faces the right way up."  # [PLACEHOLDER]
const SETTLE_PHONE: String = "COLONY WORKS: The ground behind your radio mast is spoken for. Holes there were filled in, and what you had built there is back in your stock."  # [PLACEHOLDER]
const MAP_LABEL: String = "UMBRA SOCIETY"  # [PLACEHOLDER]
const KEEP_CLEAR: String = "KEEP CLEAR"  # [PLACEHOLDER]

const TENT_LONG_M: float = 2.2
const TENT_WIDE_M: float = 2.0
const TENT_TALL_M: float = 1.3
const SUNK_M: float = 0.06
const FLOOR_UP_M: float = 0.04
const POST_TALL_M: float = 1.7
## Physics frames before the first look for a rover, as BurrowEndDoor waits.
const SETTLE_FRAMES: int = 5

const WOOD := Color("#8a6444")
const METAL := Color("#9aa0a6")
const DARK := Color("#34363c")
const PAPER := Color("#efe9da")
const WHITE := Color("#f7f7f2")
const CANVAS := Color("#c2a878")
const GROUNDSHEET := Color("#5b6b52")
const ROVER_PAINT := Color("#d9d2bf")
const GLASS := Color("#4f7c8a")
const TAPE := Color("#f2c230")
const TAPE_DARK := Color("#d9531e")
const LAMP := Color("#ffc873")
const PONCHOS: Array[Color] = [
	Color("#c0392b"), Color("#e67e22"), Color("#f1c40f"), Color("#7dbb42"), Color("#1e8449"), Color("#17a2a2"),
	Color("#2e86c1"), Color("#283a8f"), Color("#8e44ad"), Color("#d6568f"), Color("#7b5138"),
]

static var _cells: Dictionary[Vector2i, bool] = {}
static var _paint: StandardMaterial3D

var _open: bool = false
var _settling: int = SETTLE_FRAMES
var _camp_parts: Array[Node3D] = []
var _pegs: Node3D
var _solids: Array[StaticBody3D] = []
## Solids waiting for a rover or player to leave before they turn on.
var _waiting: Array[StaticBody3D] = []


# --- The ground ----------------------------------------------------------------------

## The square around the kept circle, for the lists that take rectangles.
static func footprint() -> Rect2:
	return Rect2(CENTER, Vector2.ZERO).grow(CLEAR_M)


static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"UmbraCamp": footprint()}


static func covers(at: Vector2, grow: float = 0.0) -> bool:
	return at.distance_to(CENTER) < CLEAR_M + grow


## True for a cell the circle touches.
static func on_footprint(cell: Vector2i) -> bool:
	return cells().has(cell)


## The cells the circle touches, worked out once. What a seed lays on them is laid as ever and then not
## drawn (the layers' _refresh), so no piece elsewhere moves: the camp is in none of the layouts' own lists.
static func cells() -> Dictionary[Vector2i, bool]:
	if _cells.is_empty():
		var size := Vector2.ONE * Terrain.CELL_M
		var low := Vector2i(((CENTER - Vector2.ONE * CLEAR_M) / Terrain.CELL_M).floor())
		var high := Vector2i(((CENTER + Vector2.ONE * CLEAR_M) / Terrain.CELL_M).floor())
		for x: int in range(low.x, high.x + 1):
			for z: int in range(low.y, high.y + 1):
				var corner: Vector2 = Vector2(x, z) * Terrain.CELL_M
				if CENTER.distance_to(CENTER.clamp(corner, corner + size)) < CLEAR_M:
					_cells[Vector2i(x, z)] = true
	return _cells


# --- The camp ------------------------------------------------------------------------

## The whole site, hidden.
static func build() -> UmbraCamp:
	var root := UmbraCamp.new()
	root.name = "UmbraCamp"
	root._desk()
	root._board()
	root._poncho_line()
	for i: int in TENT_AT.size():
		root._tent(i)
	root._meter_rack()
	root._sun_card()
	root._society_rover()
	var name_tag: Label3D = TunnelLook.label(MAP_LABEL, ClaimPatch.ground(CENTER) + Vector3.UP * 4.4, LavaHubProps.CYAN)  # Clear of faces at the desk.
	name_tag.name = "NameTag"
	root.add_child(name_tag)
	root._camp_parts.append(name_tag)
	for part: Node3D in root._camp_parts:
		part.visible = false
	root._build_pegs()
	return root


func is_open() -> bool:
	return _open


## Shows the camp and its solids and takes the pegs away, or the other way round.
func set_open(open: bool) -> void:
	if open == _open:
		return
	_open = open
	for part: Node3D in _camp_parts:
		part.visible = open
	_pegs.visible = not open
	for body: StaticBody3D in _solids:
		body.collision_layer = 0  # _physics_process() turns it on.
		(body.get_child(0) as CollisionShape3D).disabled = not open
	_waiting.clear()
	if open:
		_waiting.append_array(_solids)
	_settling = SETTLE_FRAMES
	set_physics_process(open)


func _ready() -> void:
	set_physics_process(_open)


## A solid turns on once no rover or player is inside it, so the camp can't trap anyone.
func _physics_process(_delta: float) -> void:
	if _settling > 0:
		_settling -= 1
		return
	for body: StaticBody3D in _waiting.duplicate():
		if _is_clear(body):
			body.collision_layer = 1
			_waiting.erase(body)
	set_physics_process(not _waiting.is_empty())


func _is_clear(body: StaticBody3D) -> bool:
	var shape: CollisionShape3D = body.get_child(0)
	# Walkers have layer zero, and remote walkers may have no body at all.
	var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
	for pose: Array in CoopWalkers.out.values():
		var foot: Vector3 = shape.to_local(CoopWalkers.spot(pose))
		var flat := Vector2(foot.x, foot.z)
		var corner := Vector2(half.x, half.z)
		if flat.distance_to(flat.clamp(-corner, corner)) <= Walker.FREE_M:
			return false
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape.shape
	ask.transform = shape.global_transform
	ask.exclude = [body.get_rid()]
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(ask):
		if not hit["collider"] is StaticBody3D:
			return false
	return true


# --- The parts, one builder each -------------------------------------------------------

## A part standing on the ground at its own spot. Parts are never turned, so local x and z are the map's.
func _part(node_name: String, offset: Vector2) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = ClaimPatch.ground(CENTER + offset)
	add_child(node)
	_camp_parts.append(node)
	return node


## The ground's height at (x, z) of a part, measured from the part.
static func _drop(part: Node3D, x: float, z: float) -> float:
	return ClaimPatch.ground(Vector2(part.position.x + x, part.position.z + z)).y - part.position.y


## _drop() for a shape that also stands where the ground isn't the farm's.
static func _drop_of(part: Node3D) -> Callable:
	return func(x: float, z: float) -> float: return _drop(part, x, z)


func _solid(part: Node3D, size: Vector3, at: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body: StaticBody3D = ClaimPatch.solid(part, size, at)
	body.collision_layer = 0
	(body.get_child(0) as CollisionShape3D).disabled = true
	_solids.append(body)
	return body


func _desk() -> void:
	var desk: Node3D = _part("Desk", DESK_AT)
	var st: SurfaceTool = _begin()
	for z: float in [-0.23, 0.0, 0.23]:
		_tube(st, Vector3(-0.78, 0.78, z), Vector3(0.78, 0.78, z), Vector2(0.11, 0.035), WOOD)
	for x: float in [-0.65, 0.65]:
		for z: float in [-0.25, 0.25]:
			_tube(st, Vector3(x, _drop(desk, x, z) - SUNK_M, z), Vector3(x, 0.77, z), Vector2(0.04, 0.04), DARK)
	for spot: Vector2 in [Vector2(-0.4, 0.05), Vector2(0.25, -0.08)]:
		_panel(st, Vector3(spot.x, 0.84, spot.y), Vector2(0.3, 0.22), 0.008, PAPER, Basis(Vector3.RIGHT, -PI * 0.5))
	_tube(st, Vector3(0.55, 0.81, 0.08), Vector3(0.55, 0.94, 0.08), Vector2(0.05, 0.05), TAPE_DARK)
	_finish(desk, st, "Shape")
	_solid(desk, Vector3(1.6, 1.75, 1.0), Vector3(0, 0, -0.125))  # The notice board behind it too.


func _board() -> void:
	var board: Node3D = _part("Board", BOARD_AT)
	var st: SurfaceTool = _begin()
	for x: float in [-0.62, 0.62]:
		_tube(st, Vector3(x, _drop(board, x, 0) - SUNK_M, 0), Vector3(x, 1.75, 0), Vector2(0.04, 0.04), DARK)
	_panel(st, Vector3(0, 1.35, 0), Vector2(1.4, 0.75), 0.05, WOOD)
	for note: Vector2 in [Vector2(-0.42, 1.42), Vector2(0.02, 1.3), Vector2(0.43, 1.45)]:
		_panel(st, Vector3(note.x, note.y, 0.036), Vector2(0.3, 0.38), 0.008, PAPER)
	_finish(board, st, "Shape")


func _poncho_line() -> void:
	var line: Node3D = _part("PonchoLine", LINE_AT)
	var st: SurfaceTool = _begin()
	var tops: Array[Vector3] = []
	for x: float in [-POST_X, POST_X]:
		var foot: float = _drop(line, x, 0)
		var top := Vector3(x, foot + POST_TALL_M, 0)
		_tube(st, Vector3(x, foot - SUNK_M * 2.0, 0), top, Vector2(0.07, 0.07), WOOD)
		_solid(line, Vector3(0.2, POST_TALL_M, 0.2), Vector3(x, foot, 0))
		tops.append(top - Vector3.UP * 0.08)
	_tube(st, tops[0], tops[1], Vector2(0.012, 0.012), DARK, 6)
	_finish(line, st, "Shape")
	for i: int in PONCHOS.size():
		var along: float = float(i + 1) / (PONCHOS.size() + 1)
		_poncho(line, i, tops[0].lerp(tops[1], along))


## A bent sheet hung over the line, a little narrower at the fold.
func _poncho(line: Node3D, index: int, at: Vector3) -> void:
	var st: SurfaceTool = _begin()
	var profile: Array[Vector2] = [Vector2(-0.14, -0.75), Vector2(-0.11, -0.45), Vector2(-0.085, -0.18),
		Vector2(-0.045, -0.02), Vector2(0, 0.03), Vector2(0.045, -0.02), Vector2(0.085, -0.18),
		Vector2(0.11, -0.45), Vector2(0.14, -0.75)]  # z, y from the line
	var rows: Array[Array] = []
	for point: Vector2 in profile:
		var half: float = 0.26 if point.y < -0.3 else 0.2
		var row: Array[Vector3] = []
		for k: int in 5:
			var fold: float = 1.0 if k % 2 == 0 else 0.75
			row.append(Vector3((k - 2) * half * 0.5, point.y, point.x * fold))
		rows.append(row)
	_sheet(st, rows, PONCHOS[index])
	var poncho: MeshInstance3D = _finish(line, st, "Poncho%d" % (index + 1))
	poncho.position = at


## An arched tent, closed at the back and open at its front, with a groundsheet.
func _tent(index: int) -> void:
	var tent: Node3D = _part("Tent%d" % (index + 1), TENT_AT[index])
	var front := Vector3(TENT_FRONT[index].x, 0, TENT_FRONT[index].y)
	var side: Vector3 = front.cross(Vector3.UP)
	var st: SurfaceTool = _begin()
	var rows: Array[Array] = []
	for k: int in 7:
		var row: Array[Vector3] = []
		for j: int in 11:
			var angle: float = PI * j / 10.0
			var at: Vector3 = front * (k / 6.0 - 0.5) * TENT_LONG_M + side * cos(angle) * TENT_WIDE_M * 0.5
			at.y = _drop(tent, at.x, at.z) - SUNK_M + sin(angle) * TENT_TALL_M
			row.append(at)
		rows.append(row)
	rows.reverse()  # So the sheet faces outward.
	_sheet(st, rows, CANVAS)
	rows.reverse()
	var back: Vector3 = -front * TENT_LONG_M * 0.5
	back.y = _drop(tent, back.x, back.z) - SUNK_M
	for j: int in 10:
		st.set_smooth_group(-1)
		_tri(st, back, rows[0][j + 1], rows[0][j], CANVAS.darkened(0.2))
		st.set_smooth_group(0)
		_tube(st, rows[6][j], rows[6][j + 1], Vector2(0.045, 0.045), WOOD, 6)
	_finish(tent, st, "Shape")
	var floor_size := Vector2(TENT_LONG_M - 0.3, TENT_WIDE_M - 0.3)
	if front.x == 0.0:
		floor_size = Vector2(floor_size.y, floor_size.x)
	var low: float = INF
	var high: float = -INF
	for x: int in 5:
		for z: int in 5:
			var ground: float = _drop(tent, (x / 4.0 - 0.5) * floor_size.x, (z / 4.0 - 0.5) * floor_size.y)
			low = minf(low, ground)
			high = maxf(high, ground)
	var top: float = high + FLOOR_UP_M
	var thick: float = top - low + SUNK_M
	var sheet: SurfaceTool = _begin()
	_panel(sheet, Vector3(0, top - thick * 0.5, 0), floor_size, thick, GROUNDSHEET, Basis(Vector3.RIGHT, -PI * 0.5))
	_finish(tent, sheet, "Floor")
	_solid(tent, Vector3(TENT_LONG_M if front.x != 0.0 else TENT_WIDE_M, TENT_TALL_M,
		TENT_WIDE_M if front.x != 0.0 else TENT_LONG_M))
	if index == 1:
		_desmond_lamp(tent, -front * 0.6 + Vector3.UP * top)


## Always lit: glowing paint only, no light.
func _desmond_lamp(tent: Node3D, foot: Vector3) -> void:
	var lamp := MeshInstance3D.new()
	lamp.name = "DesmondLamp"
	var shape := CapsuleMesh.new()
	shape.radius = 0.08
	shape.height = 0.24
	shape.radial_segments = 10
	shape.rings = 4
	lamp.mesh = shape
	lamp.material_override = TunnelLook.glow_mat(LAMP, 1.8)
	lamp.position = foot + Vector3.UP * 0.12
	tent.add_child(lamp)


func _meter_rack() -> void:
	var rack: Node3D = _part("MeterRack", RACK_AT)
	var st: SurfaceTool = _begin()
	for x: float in [-0.45, 0.45]:
		_tube(st, Vector3(x, _drop(rack, x, 0) - SUNK_M, 0), Vector3(x, 1.3, 0), Vector2(0.04, 0.04), METAL)
	for y: float in [0.55, 1.15]:
		_tube(st, Vector3(-0.5, y, 0), Vector3(0.5, y, 0), Vector2(0.16, 0.025), WOOD)
	for x: float in [-0.3, 0.0, 0.3]:
		meter_shape(st, Vector3(x, 1.29, 0))
	_tube(st, Vector3(-0.28, 0.68, 0), Vector3(0.28, 0.68, 0), Vector2(0.13, 0.12), METAL)
	_finish(rack, st, "Shape")
	_solid(rack, Vector3(1.0, 1.45, 0.4))


## One light meter: a round dial that faces south. The standing stones have the same one.
static func meter_shape(st: SurfaceTool, at: Vector3) -> void:
	_tube(st, at + Vector3(0, 0, -0.06), at + Vector3(0, 0, 0.06), Vector2(0.13, 0.13), DARK, 12)
	_tube(st, at + Vector3(0, 0, 0.06), at + Vector3(0, 0, 0.07), Vector2(0.1, 0.1), WHITE, 12)
	_tube(st, at + Vector3(0, 0, 0.075), at + Vector3(0.05, 0.06, 0.075), Vector2(0.006, 0.006), TAPE_DARK, 4)


func _sun_card() -> void:
	var card: Node3D = _part("SunCard", SUN_CARD_AT)
	var st: SurfaceTool = _begin()
	card_shape(st, _drop_of(card))
	_finish(card, st, "Shape")


## A white board on a stand, facing south. `drop` gives the ground's height at (x, z) of the part.
static func card_shape(st: SurfaceTool, drop: Callable) -> void:
	for foot: Vector2 in [Vector2(-0.33, 0.03), Vector2(0.33, 0.03), Vector2(0, -0.45)]:
		_tube(st, Vector3(foot.x, float(drop.call(foot.x, foot.y)) - SUNK_M, foot.y),
			Vector3(foot.x * 0.8, 1.2, 0.03), Vector2(0.025, 0.025), WOOD, 6)
	_panel(st, Vector3(0, 0.95, 0.06), Vector2(0.7, 0.55), 0.03, WHITE)


## A prop: it never moves, but it takes a rider to the standing stones (UmbraStone).
func _society_rover() -> void:
	var rover: Node3D = _part("SocietyRover", ROVER_AT)
	var st: SurfaceTool = _begin()
	rover_shape(st, _drop_of(rover))
	_finish(rover, st, "Shape")
	_solid(rover, ROVER_BODY)


## The rover, pointing north. `drop` as for the card.
static func rover_shape(st: SurfaceTool, drop: Callable) -> void:
	var along := Basis(Vector3.UP, PI * 0.5)  # A side shape, pushed across the rover.
	_panel(st, Vector3(0, 0.62, 0), Vector2(2.3, 0.52), 1.2, ROVER_PAINT, along)
	_panel(st, Vector3(0, 1.08, -0.45), Vector2(1.05, 0.62), 1.05, ROVER_PAINT, along)
	_panel(st, Vector3(0, 1.14, -0.45), Vector2(0.7, 0.3), 1.08, GLASS, along)
	for x: float in [-0.72, 0.72]:
		for z: float in [-0.8, 0.8]:
			var y: float = float(drop.call(x, z)) + 0.27
			_tube(st, Vector3(x - 0.13, y, z), Vector3(x + 0.13, y, z), Vector2(0.3, 0.3), DARK, 12)
	_tube(st, Vector3(0.3, 0.85, 0.75), Vector3(0.3, 1.45, 0.75), Vector2(0.025, 0.025), METAL, 6)
	_tube(st, Vector3(0.3, 1.45, 0.73), Vector3(0.3, 1.45, 0.78), Vector2(0.16, 0.16), WHITE, 12)


## Four low pegs with tape, and the board that says why nobody digs here. Shown while the camp is hidden.
func _build_pegs() -> void:
	_pegs = Node3D.new()
	_pegs.name = "Pegs"
	_pegs.position = ClaimPatch.ground(CENTER)
	add_child(_pegs)
	var st: SurfaceTool = _begin()
	var corners: Array[Vector2] = [Vector2(-PEG_M, -PEG_M), Vector2(PEG_M, -PEG_M), Vector2(PEG_M, PEG_M), Vector2(-PEG_M, PEG_M)]
	for i: int in corners.size():
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % corners.size()]
		var foot: float = _drop(_pegs, from.x, from.y)
		_tube(st, Vector3(from.x, foot - SUNK_M * 2.0, from.y), Vector3(from.x, foot + 0.55, from.y), Vector2(0.045, 0.045), WOOD, 6)
		for k: int in 8:
			var a: Vector2 = from.lerp(to, k / 8.0)
			var b: Vector2 = from.lerp(to, (k + 1) / 8.0)
			var low_a := Vector3(a.x, _drop(_pegs, a.x, a.y) + 0.42, a.y)
			var low_b := Vector3(b.x, _drop(_pegs, b.x, b.y) + 0.42, b.y)
			var strip: Array[Array] = [[low_a, low_b], [low_a + Vector3.UP * 0.07, low_b + Vector3.UP * 0.07]]
			_sheet(st, strip, TAPE if k % 2 == 0 else TAPE_DARK)
	var sign_z: float = PEG_M + 0.1
	var sign_y: float = _drop(_pegs, 0, sign_z)
	_tube(st, Vector3(0, sign_y - SUNK_M * 2.0, sign_z), Vector3(0, sign_y + 0.8, sign_z), Vector2(0.04, 0.04), WOOD, 6)
	_panel(st, Vector3(0, sign_y + 0.9, sign_z), Vector2(1.0, 0.32), 0.05, WOOD)
	_finish(_pegs, st, "Shape")
	for turn: float in [0.0, PI]:
		var letters: Label3D = ClaimPatch.label(KEEP_CLEAR, 48, 0.003)
		letters.position = Vector3(0, sign_y + 0.9, sign_z + cos(turn) * 0.035)
		letters.rotation.y = turn
		_pegs.add_child(letters)


# --- Rounded shapes, colored by vertex so that each part is one draw -------------------

static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _finish(parent: Node3D, st: SurfaceTool, node_name: String) -> MeshInstance3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.roughness = 0.85
	st.generate_normals()
	var out := MeshInstance3D.new()
	out.name = node_name
	out.mesh = st.commit()
	out.material_override = _paint
	parent.add_child(out)
	return out


## Corners go clockwise as seen from the front.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	st.set_color(tint)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


## A capped round bar. `radius` is across and up, so it can be flat like a plank.
static func _tube(st: SurfaceTool, from: Vector3, to: Vector3, radius: Vector2, tint: Color, sides: int = 8) -> void:
	var along: Vector3 = (to - from).normalized()
	var across: Vector3 = Vector3.RIGHT if absf(along.dot(Vector3.UP)) > 0.99 else along.cross(Vector3.UP).normalized()
	var up: Vector3 = across.cross(along).normalized()
	var ring: Array[Vector3] = []
	for i: int in sides:
		var angle: float = TAU * (i + 0.5) / sides
		ring.append(across * cos(angle) * radius.x + up * sin(angle) * radius.y)
	for i: int in sides:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % sides]
		_tri(st, from + p, from + q, to + q, tint)
		_tri(st, from + p, to + q, to + p, tint)
	st.set_smooth_group(-1)  # The ends are flat, or a long bar shades as if bent.
	for i: int in sides:
		_tri(st, from, from + ring[(i + 1) % sides], from + ring[i], tint)
		_tri(st, to, to + ring[i], to + ring[(i + 1) % sides], tint)
	st.set_smooth_group(0)


## A slab with rounded corners, facing +Z before `turn`.
static func _panel(st: SurfaceTool, center: Vector3, size: Vector2, thick: float, tint: Color, turn: Basis = Basis.IDENTITY) -> void:
	var radius: float = minf(size.x, size.y) * 0.25
	var half: Vector2 = size * 0.5 - Vector2.ONE * radius
	var outline: Array[Vector2] = []
	var quarters: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for q: int in 4:
		for k: int in 4:
			outline.append(quarters[q] * half + Vector2.from_angle((q + k / 3.0) * PI * 0.5) * radius)
	var near: Vector3 = turn.z * thick * 0.5
	st.set_smooth_group(-1)
	for i: int in outline.size():
		var p: Vector3 = center + turn * Vector3(outline[i].x, outline[i].y, 0)
		var next: Vector2 = outline[(i + 1) % outline.size()]
		var q_at: Vector3 = center + turn * Vector3(next.x, next.y, 0)
		_tri(st, center + near, q_at + near, p + near, tint)
		_tri(st, center - near, p - near, q_at - near, tint)
		_tri(st, p + near, q_at + near, q_at - near, tint)
		_tri(st, p + near, q_at - near, p - near, tint)
	st.set_smooth_group(0)


## A bent sheet through rows of points, seen from both sides.
static func _sheet(st: SurfaceTool, rows: Array[Array], tint: Color) -> void:
	for i: int in rows.size() - 1:
		for j: int in rows[i].size() - 1:
			_tri(st, rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], tint)
			_tri(st, rows[i][j], rows[i + 1][j + 1], rows[i + 1][j], tint)
