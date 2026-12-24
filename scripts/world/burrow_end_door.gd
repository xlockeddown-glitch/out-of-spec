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
const BRICK := Color("#9a5f49")
const FRAME := Color("#e8e2d0")
const WOOD := Color("#6f4a35")
const SAND := Color("#c9a071")
const LAMP_OUT := Color("#4a3a3a")
const LAMP_LIT := Color("#ff5a3c")
const PANE := Color(0.72, 0.88, 0.86, 0.32)

static var _cells: Dictionary[Vector2i, bool] = {}
## The bars of the modeled house stand 0.99 m apart, with one more rail halfway up the roof (2.4 m from
## the ridge) and the walls (1.46 m up).
const GLASS_CODE: String = """
shader_type spatial;
uniform vec4 pane : source_color;
varying vec3 spot;
varying vec3 face;
void vertex() {
	spot = VERTEX;
	face = NORMAL;
}
void fragment() {
	bool gable = abs(face.z) > 0.7;
	bool wall = abs(face.x) > 0.7;
	float along = gable ? spot.x : spot.z;
	float up = wall || gable ? spot.y : -abs(spot.x);
	float rail = wall || gable ? 1.46 : -2.4;
	float cell = floor(along / 0.99);
	float side = along - cell * 0.99;
	// The bars stand proud of the glass: a deep shade under one side, a thin one along the others.
	float shade = 1.0 - smoothstep(0.03, 0.24, side);
	shade = max(shade, 0.6 * (1.0 - smoothstep(0.03, 0.12, 0.99 - side)));
	float below = rail - up;
	shade = max(shade, below > 0.0 ? 1.0 - smoothstep(0.03, 0.26, below) : 0.6 * (1.0 - smoothstep(0.03, 0.12, -below)));
	// The gleam: one broad band and a thin one beside it, not in the same place on every pane.
	float row = up > rail ? 1.0 : 0.0;
	float pick = fract(sin(cell * 12.9 + row * 7.3 + sign(spot.x) * 3.1) * 437.5);
	float slant = side - 0.55 * (up - rail) + 0.9 * pick;
	float near = abs(fract(slant / 1.9) - 0.5) * 1.9;
	float thin = abs(fract(slant / 1.9 + 0.13) - 0.5) * 1.9;
	float gleam = max(1.0 - smoothstep(0.05, 0.13, near), 0.6 * (1.0 - smoothstep(0.015, 0.05, thin)));
	gleam *= (1.0 - shade) * (0.6 + 0.4 * pick);
	ALBEDO = mix(mix(pane.rgb, pane.rgb * vec3(0.22, 0.34, 0.38), shade), vec3(1.0, 0.98, 0.92), gleam);
	ALPHA = clamp(mix(pane.a * 0.55, pane.a + 0.26, shade) + 0.42 * gleam, 0.0, 0.85);
	ROUGHNESS = 0.15;
}
"""

static var _pane_paint: StandardMaterial3D
static var _house_glass: ShaderMaterial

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

## The whole site but its footpath, which is drawn into the ground with the other paths (DrawnPaths.strokes).
## Its solid is there for LayoutSweep to read, and turns on in the tree.
static func build() -> BurrowEndDoor:
	var root := BurrowEndDoor.new()
	root.name = "BurrowEndDoor"
	var house := Node3D.new()
	house.name = "House"
	house.position = ClaimPatch.ground(BurrowCase.CENTER)
	house.rotation.y = ClaimPatch.yaw_for(FACE_VIEW_DEG)
	root.add_child(house)
	_glass_house(house)
	_put(house, "door", "Door", Vector3(0, 0, FRONT_Z))
	root._lamp = _hang_lamp(house)
	_sign(house)
	root._solid(house, HOUSE_SIZE)
	var name_tag: Label3D = TunnelLook.label(BurrowCase.line("map_label"), house.position + Vector3.UP * 4.2, LavaHubProps.CYAN)
	name_tag.outline_render_priority = 1  # Both after the glass roof, or the panes cover half the letters.
	name_tag.render_priority = 2
	root.add_child(name_tag)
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


## The house's glass seen from outside: each pane is shaded where it sits in its bars, clearer in the
## middle so the beds show, with a soft gleam across it.
static func house_glass() -> ShaderMaterial:
	if _house_glass == null:
		var shader := Shader.new()
		shader.code = GLASS_CODE
		_house_glass = ShaderMaterial.new()
		_house_glass.shader = shader
		_house_glass.set_shader_parameter("pane", PANE)
	return _house_glass

static func _put(house: Node3D, prop_id: String, node_name: String, at: Vector3) -> BurrowEndProps:
	var prop: BurrowEndProps = BurrowEndProps.make(prop_id)
	prop.name = node_name
	prop.position = at
	house.add_child(prop)
	return prop


## The front is towards -Z. A low brick wall, glass above it, and a roof of slanted panes.
static func _glass_house(house: Node3D) -> void:
	# The soil floor, and a foot in the slope. Its rim stays inside the brick walls. The ground climbs 16 cm by the
	# door, so the floor lies over that.
	var soil: Node3D = _named(house, "Floor", Vector3(0, FLOOR_UP_M, 0))
	_block(soil, Vector3(HOUSE_SIZE.x - 0.1, 0.8, HOUSE_SIZE.z - 0.1), Vector3(0, -0.4, 0), WOOD)
	var shell: BurrowEndProps = _put(house, "house", "Shell", Vector3.ZERO)
	if not CuteLook.enabled():
		return
	# Only this house's own panes. The room inside keeps the plain glass they share.
	for one: Node in shell.find_children("*", "MeshInstance3D", true, false):
		var piece := one as MeshInstance3D
		for surface: int in piece.mesh.get_surface_count():
			if piece.mesh.surface_get_material(surface) == pane_paint():
				piece.set_surface_override_material(surface, house_glass())


## On the ridge over the door: the game's camera sees the house from behind, so a lamp beside the door is hidden.
static func _hang_lamp(house: Node3D) -> MeshInstance3D:
	return _put(house, "lamp", "Lamp", Vector3(0, 3.85, FRONT_Z + 0.1)).parts["bulb"]


static func _sign(house: Node3D) -> void:
	_board(house, "Sign", Vector3(0, 2.62, FRONT_Z - 0.06), 0.0)
	# The game's camera sees only the back of the door's board, so the south wall has another.
	_board(house, "SignSouth", Vector3(-HOUSE_SIZE.x * 0.5 - 0.05, 1.45, 0), PI / 2.0)


## Unturned, a board reads from the front (-Z).
static func _board(house: Node3D, node_name: String, at: Vector3, turn: float) -> void:
	var board: BurrowEndProps = _put(house, "sign", node_name, at)
	board.rotation.y = turn
	for row: Array in [["sign_door", 64, 0.12], ["sign_door_small", 44, -0.18]]:
		var letters: Label3D = ClaimPatch.label(PlayerText.glue(BurrowCase.line(row[0])), row[1], 0.005)
		letters.position = Vector3(0, row[2], -0.07)
		letters.rotation.y = PI
		letters.outline_render_priority = 1  # Both after the glass, as the name tag's.
		letters.render_priority = 2
		board.add_child(letters)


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
