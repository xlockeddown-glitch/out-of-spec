class_name BurrowEndDoor
extends Node3D
## Burrow End from outside (slice 510): a long, low glass house for cucumbers, its door in the west
## end, a lamp over it and a footpath from the road. It stands on every farm, and its ground is kept
## free on every farm. Only the lamp tells whether Taddy Marrow is ready for visitors. Everything
## comes from GameState, so guests, late joiners and loads see the same. Looks are [PLACEHOLDER].

const DIG_REFUSAL: String = "This ground is kept clear for Burrow End. Whatever lives there feels every spade."
const FACE_VIEW_DEG: float = 270.0  # The door looks west, to the road.
const HOUSE_SIZE := Vector3(BurrowCase.HOUSE_HALF.y * 2.0, 3.2, BurrowCase.HOUSE_HALF.x * 2.0)
const FRONT_Z: float = -BurrowCase.HOUSE_HALF.x
## How far the soil floor lies over the ground at the middle of the house.
const FLOOR_UP_M: float = 0.22
## The kept strip along the footpath, m each way: a little wider than what is drawn.
const PATH_KEPT_M: float = 1.5
const PATH_LIFT_M: float = 0.05
const PATH_STEP_M: float = 0.5
const BRICK := Color("#9a5f49")
const FRAME := Color("#e8e2d0")
const WOOD := Color("#6f4a35")
const SAND := Color("#c9a071")
const LAMP_OUT := Color("#4a3a3a")
const LAMP_LIT := Color("#ff5a3c")
const PANE := Color(0.72, 0.88, 0.86, 0.32)

static var _cells: Dictionary[Vector2i, bool] = {}
static var _pane_paint: StandardMaterial3D

var _lamp: MeshInstance3D
## Physics frames before the first look for a rover: a farm that has just opened can't feel one yet.
const SETTLE_FRAMES: int = 5
var _settling: int = SETTLE_FRAMES
## Solids waiting for a rover or player to leave before they turn on.
var _waiting: Array[StaticBody3D] = []
var _solids: Array[StaticBody3D] = []


# --- The ground ----------------------------------------------------------------------

## The house itself, on the map.
static func house_rect() -> Rect2:
	return Rect2(BurrowCase.CENTER - BurrowCase.HOUSE_HALF, BurrowCase.HOUSE_HALF * 2.0)


## All kept ground lies in here.
static func footprint() -> Rect2:
	return Rect2(BurrowCase.CENTER, Vector2.ZERO).grow(BurrowCase.CLEAR_M)


## For the things that lie on the road's edge, the path starts beside the road and not on it.
static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"BurrowEndDoor": footprint(), "BurrowEndPath": Rect2(77.5, 59.5, 4, 7.5)}


## From the road above its bend to the door. It keeps to x 80, so that no ore of the old land, which
## ends at x 78, lies under its kept strip.
static func path_line() -> Array[Vector2]:
	var door: Vector2 = BurrowCase.CENTER - Vector2(BurrowCase.HOUSE_HALF.x, 0)
	return [Vector2(76, 59), Vector2(80, 63), door + Vector2(-2, -2.5), door - Vector2(1.4, 0)]


## The trodden patch before the door, as DrawnPaths.aprons() has them.
static func doorstep() -> Dictionary:
	return {"at": BurrowCase.CENTER - Vector2(BurrowCase.HOUSE_HALF.x, 0), "out": Vector2.LEFT, "half": 1.6,
		"depth": 1.6, "tuck": 0.3, "lead": 2.4, "cut": house_rect(), "id": BurrowEnd.ID}


static func _path_gap(at: Vector2) -> float:
	var line: Array[Vector2] = path_line()
	var gap: float = INF
	for i: int in line.size() - 1:
		gap = minf(gap, at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])))
	return gap


static func covers(at: Vector2, grow: float = 0.0) -> bool:
	return at.distance_to(BurrowCase.CENTER) < BurrowCase.CLEAR_M + grow or _path_gap(at) < PATH_KEPT_M + grow


## True for a cell that kept ground touches anywhere. Asked for every cell of the map, so worked out once.
static func on_footprint(cell: Vector2i) -> bool:
	if _cells.is_empty():
		_find_cells()
	return _cells.has(cell)


static func _find_cells() -> void:
	var size := Vector2.ONE * Terrain.CELL_M
	var spots: Array[Vector3] = [Vector3(BurrowCase.CENTER.x, BurrowCase.CENTER.y, BurrowCase.CLEAR_M)]  # x, z, radius
	var line: Array[Vector2] = path_line()
	for i: int in line.size() - 1:
		var steps: int = ceili(line[i].distance_to(line[i + 1]) / 0.25)
		for k: int in steps + 1:
			var on: Vector2 = line[i].lerp(line[i + 1], float(k) / steps)
			spots.append(Vector3(on.x, on.y, PATH_KEPT_M))
	for spot: Vector3 in spots:
		var middle := Vector2(spot.x, spot.y)
		var low := Vector2i(((middle - Vector2.ONE * spot.z) / Terrain.CELL_M).floor())
		var high := Vector2i(((middle + Vector2.ONE * spot.z) / Terrain.CELL_M).floor())
		for x: int in range(low.x, high.x + 1):
			for z: int in range(low.y, high.y + 1):
				var corner: Vector2 = Vector2(x, z) * Terrain.CELL_M
				if middle.distance_to(middle.clamp(corner, corner + size)) < spot.z:
					_cells[Vector2i(x, z)] = true


# --- The house -----------------------------------------------------------------------

## The whole site. Its solid is there for LayoutSweep to read, and turns on in the tree.
static func build() -> BurrowEndDoor:
	var root := BurrowEndDoor.new()
	root.name = "BurrowEndDoor"
	var house := Node3D.new()
	house.name = "House"
	house.position = ClaimPatch.ground(BurrowCase.CENTER)
	house.rotation.y = ClaimPatch.yaw_for(FACE_VIEW_DEG)
	root.add_child(house)
	_glass_house(house)
	_door(house)
	root._lamp = _hang_lamp(house)
	_sign(house)
	root._solid(house, HOUSE_SIZE)
	var name_tag: Label3D = TunnelLook.label(BurrowCase.line("map_label"), house.position + Vector3.UP * 4.2, LavaHubProps.CYAN)
	name_tag.outline_render_priority = 1  # Both after the glass roof, or the panes cover half the letters.
	name_tag.render_priority = 2
	root.add_child(name_tag)
	if not CuteLook.enabled():
		_path(root)  # The cute look draws it into the ground with the other paths (DrawnPaths.strokes).
	return root


func _solid(piece: Node3D, size: Vector3) -> void:
	var body: StaticBody3D = ClaimPatch.solid(piece, size)
	body.collision_layer = 0  # refresh() asks for it and _physics_process() turns it on.
	_solids.append(body)


static func _named(parent: Node3D, node_name: String, at: Vector3 = Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = at
	parent.add_child(node)
	return node


static func _block(parent: Node3D, size: Vector3, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(TunnelLook.box(size), at, TunnelLook.flat_mat(tint), turn_deg)
	parent.add_child(part)
	return part


## Clear, faintly green glass. The room inside uses it too.
static func pane_paint() -> StandardMaterial3D:
	if _pane_paint == null:
		_pane_paint = StandardMaterial3D.new()
		_pane_paint.albedo_color = PANE
		_pane_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_pane_paint.roughness = 0.15
	return _pane_paint


static func _pane(parent: Node3D, size: Vector3, at: Vector3, turn_deg: Vector3 = Vector3.ZERO) -> void:
	parent.add_child(TunnelLook.part(TunnelLook.box(size), at, pane_paint(), turn_deg))


## The front is towards -Z. A low brick wall, glass above it, and a roof of slanted panes.
static func _glass_house(house: Node3D) -> void:
	var half: Vector2 = Vector2(HOUSE_SIZE.x, HOUSE_SIZE.z) * 0.5
	# The soil floor, and a foot in the slope. Its rim stays inside the brick walls. The ground climbs 16 cm by the
	# door, so the floor lies over that.
	var soil: Node3D = _named(house, "Floor", Vector3(0, FLOOR_UP_M, 0))
	_block(soil, Vector3(HOUSE_SIZE.x - 0.1, 0.8, HOUSE_SIZE.z - 0.1), Vector3(0, -0.4, 0), WOOD)
	for side: float in [-1.0, 1.0]:
		_block(house, Vector3(0.24, 0.8, HOUSE_SIZE.z), Vector3(side * (half.x - 0.12), 0.4, 0), BRICK)
		_block(house, Vector3(HOUSE_SIZE.x, 0.8, 0.24), Vector3(0, 0.4, side * (half.y - 0.12)), BRICK)
		_pane(house, Vector3(0.06, 1.2, HOUSE_SIZE.z), Vector3(side * (half.x - 0.12), 1.4, 0))
		_pane(house, Vector3(HOUSE_SIZE.x, 1.2, 0.06), Vector3(0, 1.4, side * (half.y - 0.12)))
		_block(house, Vector3(0.16, 0.12, HOUSE_SIZE.z), Vector3(side * (half.x - 0.12), 2.02, 0), FRAME)
		_block(house, Vector3(HOUSE_SIZE.x, 0.12, 0.16), Vector3(0, 2.02, side * (half.y - 0.12)), FRAME)
		# The roof rises 1.1 m from the wall to the ridge.
		var slant: float = rad_to_deg(atan2(1.1, half.x))
		var length: float = Vector2(half.x, 1.1).length()
		_pane(house, Vector3(length, 0.06, HOUSE_SIZE.z), Vector3(side * half.x * 0.5, 2.6, 0), Vector3(0, 0, -side * slant))
		for i: int in 5:
			var z: float = lerpf(-half.y + 0.12, half.y - 0.12, i / 4.0)
			_block(house, Vector3(length, 0.12, 0.12), Vector3(side * half.x * 0.5, 2.62, z), FRAME, Vector3(0, 0, -side * slant))
			_block(house, Vector3(0.12, 1.3, 0.12), Vector3(side * (half.x - 0.12), 1.4, z), FRAME)
	_block(house, Vector3(0.2, 0.16, HOUSE_SIZE.z + 0.1), Vector3(0, 3.16, 0), FRAME)


static func _door(house: Node3D) -> void:
	var door: Node3D = _named(house, "Door", Vector3(0, 0, FRONT_Z))
	_block(door, Vector3(1.5, 2.2, 0.14), Vector3(0, 1.1, -0.04), FRAME)
	_block(door, Vector3(1.2, 2.0, 0.14), Vector3(0, 1.0, -0.08), WOOD)
	_block(door, Vector3(0.1, 0.1, 0.12), Vector3(0.44, 1.0, -0.2), SAND)


## On the ridge over the door: the game's camera sees the house from behind, so a lamp beside the door is hidden.
static func _hang_lamp(house: Node3D) -> MeshInstance3D:
	var lamp: Node3D = _named(house, "Lamp", Vector3(0, 3.85, FRONT_Z + 0.1))
	_block(lamp, Vector3(0.1, 0.6, 0.1), Vector3(0, -0.45, 0), WOOD)
	var bulb: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(0.32), Vector3.ZERO, TunnelLook.flat_mat(LAMP_OUT))
	bulb.name = "Bulb"
	lamp.add_child(bulb)
	return bulb


static func _sign(house: Node3D) -> void:
	_board(house, "Sign", Vector3(0, 2.62, FRONT_Z - 0.06), 0.0)
	# The game's camera sees only the back of the door's board, so the south wall has another.
	_board(house, "SignSouth", Vector3(-HOUSE_SIZE.x * 0.5 - 0.05, 1.45, 0), PI / 2.0)


## Unturned, a board reads from the front (-Z).
static func _board(house: Node3D, node_name: String, at: Vector3, turn: float) -> void:
	var board: Node3D = _named(house, node_name, at)
	board.rotation.y = turn
	_block(board, Vector3(3.6, 0.7, 0.1), Vector3.ZERO, WOOD)
	for row: Array in [["sign_door", 64, 0.12], ["sign_door_small", 44, -0.18]]:
		var letters: Label3D = ClaimPatch.label(PlayerText.glue(BurrowCase.line(row[0])), row[1], 0.005)
		letters.position = Vector3(0, row[2], -0.07)
		letters.rotation.y = PI
		letters.outline_render_priority = 1  # Both after the glass, as the name tag's.
		letters.render_priority = 2
		board.add_child(letters)


## The footpath for the classic look, a ribbon of sand on the ground from the road's edge to the door.
static func _path(root: Node3D) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[Array] = []
	for row: Array in RoadSurface._rounded_samples(path_line()):
		if BiomeData.road_gap(row[0]) >= BiomeData.ROAD_HALF_M:
			rows.append(row)
	for i: int in rows.size() - 1:
		var corners: Array[Vector3] = []
		for row: Array in [rows[i], rows[i + 1]]:
			for side: float in [-1.0, 1.0]:
				corners.append(ClaimPatch.ground(row[0] + row[1] * side * DrawnPaths.SPUR_HALF_M) + Vector3.UP * PATH_LIFT_M)
		for corner: int in [0, 1, 2, 1, 3, 2]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(corners[corner])
	var path := MeshInstance3D.new()
	path.name = "Path"
	path.mesh = surface.commit()
	var paint: StandardMaterial3D = TunnelLook.flat_mat_unique(SAND)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	path.material_override = paint
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(path)


# --- The farm's state ------------------------------------------------------------------

func _ready() -> void:
	GameState.burrow_end_changed.connect(refresh)
	refresh()


func refresh() -> void:
	_lamp.material_override = TunnelLook.glow_mat(LAMP_LIT, 1.6) if BurrowCase.is_open(GameState) else TunnelLook.flat_mat(LAMP_OUT)
	_waiting.clear()
	for body: StaticBody3D in _solids:
		if body.collision_layer == 0:
			_waiting.append(body)
	set_physics_process(_settling > 0 or not _waiting.is_empty())


## A solid turns on once no rover or player is inside it, so the house can't trap anyone.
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
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape.shape
	ask.transform = shape.global_transform
	ask.exclude = [body.get_rid()]
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(ask):
		if not hit["collider"] is StaticBody3D:
			return false
	return true
