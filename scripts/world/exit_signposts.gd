class_name ExitSignposts
extends Node3D
## Signposts at each farm exit and each road fork (slice 207): the world says where a
## road goes, with no HUD compass and no camera change. Every sign shows the
## destination's name, an arrow along the road and the distance to the road's end in
## metres (SP 811 units). A sign lights once its destination is open, by the same rule
## as the road lamps (RoadLamps.is_open: the biome's gate, or the zone's band start for a
## branch road), and is dark before. A hint only: nothing is blocked.
## Placement comes from the road data alone (the path network, slice 335), never from the world seed
## or the clock, so every seed and every guest gets the same signs. Nothing is saved or
## sent. Meshes and numbers are stand-ins [PLACEHOLDER]: a post, a board and a flat arrow
## built from boxes (no art exists for signs).
## An exit is a road that starts at the farm's level circle (a spoke road, or a branch
## that leaves the farm); a fork is a branch that leaves another road further out.

const CuteProps := preload("res://scripts/world/cute_props.gd")

## How far the sign's post stands beside the road line: its footprint stays out of the
## 6 m lane strip even with the rover's half width (docs/design/layout_density.md section 2).
const SIDE_M: float = 5.0
## Metres along the road from its start to try the sign at, nearest first.
const ALONG_M: Array[float] = [4.0, 6.0, 8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.0, 24.0, 26.0, 28.0]
## The post's footprint half width, for the layout sweep.
const FOOTPRINT_HALF_M: float = 0.3
## A sign keeps this far from another sign or a lamp.
const APART_M: float = 2.0
const POST_HEIGHT_M: float = 1.6
const BOARD_SIZE := Vector3(1.1, 0.55, 0.06)
## Slice 349: how high above the post's foot the floating copy of the board's text sits
## (m). The board's own glyphs are about 0.12 m, too small to read from the cab.
const BILLBOARD_HEIGHT_M: float = 2.4
const BILLBOARD_NAME: String = "Billboard"
## The floating text's colour when the sign is lit, and when it is dark.
const BILLBOARD_LIT: Color = LavaHubProps.CYAN
const BILLBOARD_UNLIT := Color(0.55, 0.55, 0.6)

static var _signs: Array[Dictionary] = []
static var _ready_signs: bool = false

var _boards: Dictionary[StringName, MeshInstance3D] = {}
var _labels: Dictionary[StringName, Label3D] = {}
var _billboards: Dictionary[StringName, Label3D] = {}
var _lit: Dictionary[StringName, bool] = {}
var _posts: Array[Node3D] = []
var _unlit_material: StandardMaterial3D
var _lit_material: StandardMaterial3D


## Every sign as {id, kind ("exit" or "fork"), name, at, direction, distance_m, road}:
## `id` is the destination (a spoke biome or a branch road's zone), `at` the post's
## (x, z), `direction` the unit vector along the road toward the destination and
## `distance_m` the road's length left from the sign to its end. Worked out once.
static func signs() -> Array[Dictionary]:
	if not _ready_signs:
		_signs.clear()
		var taken: Array[Vector2] = []
		for id: StringName in RoadLamps.lamp_ids():
			if BiomeData.branches().has(id):
				_try(id, PathNetwork.lit_road(id), ZoneData.zone(id).get("name", ""), taken)
			elif not BiomeData.road(id).is_empty():
				# Slice 335: where its route leaves the earlier biomes' roads (the farm's door for the first).
				_try(id, PathNetwork.lit_road(id), BiomeData.display_name(id), taken)
		_ready_signs = true
	return _signs


## Forget the worked-out signs (for tests that reload the table).
static func reset() -> void:
	_signs.clear()
	_ready_signs = false


## The signs that road data calls for: one per spoke road and one per branch road.
static func expected_count() -> int:
	var count: int = BiomeData.branches().size()
	for id: StringName in BiomeMarkers.spoke_ids():
		if not BiomeData.road(id).is_empty():
			count += 1
	return count


## Whether the road starts at one of the farm's doors (an exit) rather than on another road.
static func leaves_farm(line: Array) -> bool:
	return PathNetwork.footprint(PathNetwork.FARM).grow(BiomeData.ROAD_START_SLACK_M).has_point(line[0])


## The length of a waypoint line in metres.
static func line_length(line: Array) -> float:
	var total: float = 0.0
	for i: int in range(line.size() - 1):
		total += (line[i] as Vector2).distance_to(line[i + 1])
	return total


## The sign's lines: the destination's name and the distance, as SP 811 text.
static func text_for(sign_name: String, distance_m: float) -> String:
	return "%s\n%s m" % [sign_name, SP811.integer(roundi(distance_m))]


## Where to try a destination's sign, as (metres along the road, metres to the side): its own
## first try if it has one (slice 390), then every distance along, both sides.
static func _tries(id: StringName) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if RiverPumpSite.SIGN_FIRST_TRY.has(id):
		out.append(RiverPumpSite.SIGN_FIRST_TRY[id])
	for along: float in ALONG_M:
		for trial: float in [-1.0, 1.0]:
			out.append(Vector2(along, SIDE_M * trial))
	return out


static func _try(id: StringName, line: Array, sign_name: String, taken: Array[Vector2]) -> void:
	for attempt: Vector2 in _tries(id):
		var along: float = attempt.x
		var walked: float = 0.0
		for i: int in range(line.size() - 1):
			var run: Vector2 = line[i + 1] - line[i]
			var length: float = run.length()
			if length <= 0.0 or along > walked + length:
				walked += length
				continue
			var direction: Vector2 = run / length
			var on_line: Vector2 = line[i] + direction * (along - walked)
			var across: Vector2 = Vector2(-direction.y, direction.x)
			var spot: Vector2 = on_line + across * attempt.y
			if _clear(spot, taken):
				taken.append(spot)
				_signs.append({
					"id": id,
					"kind": "exit" if leaves_farm(line) else "fork",
					"name": sign_name,
					"at": spot,
					"direction": direction,
					"distance_m": line_length(line) - along,
					"road": line,
				})
				return
			break


static func _clear(at: Vector2, taken: Array[Vector2]) -> bool:
	if not RoadLamps._clear(at) or RiverPumpSite.sign_blocked(at):
		return false
	for road: Array in BiomeData.road_lines():
		if BiomeData._gap_to(at, [road]) < SIDE_M - 0.01:
			return false
	for other: Vector2 in taken:
		if at.distance_to(other) < APART_M:
			return false
	for id: StringName in RoadLamps.lamp_ids():
		for lamp: Vector2 in RoadLamps.spots(id):
			if at.distance_to(lamp) < APART_M:
				return false
	return true


func _ready() -> void:
	name = "ExitSignposts"
	build(GameState.dug)
	GameState.lab_xp_changed.connect(refresh)
	GameState.audit_completed.connect(_on_audit_completed)
	GameState.farm_loaded.connect(refresh)
	GameState.terrain_changed.connect(_on_terrain_changed)


func _on_audit_completed(_report: Dictionary) -> void:
	refresh()


func _on_terrain_changed() -> void:
	settle(GameState.dug)


## Puts the posts in on the ground as `dug` leaves it, lit or dark as the game says.
func build(dug: Dictionary[Vector2i, int]) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_posts.clear()
	_boards.clear()
	_labels.clear()
	_billboards.clear()
	_lit.clear()
	if _unlit_material == null:
		_unlit_material = StandardMaterial3D.new()
		_unlit_material.albedo_color = Color(0.2, 0.2, 0.22)
		_lit_material = StandardMaterial3D.new()
		_lit_material.albedo_color = Color(0.95, 0.85, 0.6)
		_lit_material.emission_enabled = true
		_lit_material.emission = Color(1.0, 0.7, 0.3)
		_lit_material.emission_energy_multiplier = 1.5
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.32, 0.26, 0.2)
	for entry: Dictionary in signs():
		var id: StringName = entry["id"]
		var at: Vector2 = DrawnPosts.exit_sign(entry) if CuteLook.enabled() else entry["at"]
		var direction: Vector2 = entry["direction"]
		var post := Node3D.new()
		post.name = "Sign_%s" % id
		post.position = Vector3(at.x, Terrain.height(at, dug), at.y)
		# The board faces back toward the farm, so a rover driving out reads it; the arrow
		# lies on top and points along the road (local -z).
		post.rotation.y = atan2(-direction.x, -direction.y)
		var pole := MeshInstance3D.new()
		var pole_mesh := BoxMesh.new()
		pole_mesh.size = Vector3(0.12, POST_HEIGHT_M, 0.12)
		pole_mesh.material = wood
		pole.mesh = pole_mesh
		pole.position = Vector3(0.0, POST_HEIGHT_M * 0.5, 0.0)
		post.add_child(pole)
		var board := MeshInstance3D.new()
		board.name = "Board"
		var board_mesh := BoxMesh.new()
		board_mesh.size = BOARD_SIZE
		board.mesh = board_mesh
		board.position = Vector3(0.0, POST_HEIGHT_M - BOARD_SIZE.y * 0.5 - 0.05, 0.0)
		post.add_child(board)
		var label := Label3D.new()
		label.name = "Text"
		label.text = text_for(str(entry["name"]), entry["distance_m"])
		label.font_size = 28
		label.pixel_size = 0.0045
		label.width = 240.0
		label.outline_size = 0
		label.position = Vector3(0.0, 0.0, BOARD_SIZE.z * 0.5 + 0.005)
		board.add_child(label)
		var arrow := Node3D.new()
		arrow.name = "Arrow"
		arrow.position = Vector3(0.0, POST_HEIGHT_M - 0.02, 0.0)
		var shaft := MeshInstance3D.new()
		var shaft_mesh := BoxMesh.new()
		shaft_mesh.size = Vector3(0.12, 0.04, 0.5)
		shaft_mesh.material = wood
		shaft.mesh = shaft_mesh
		shaft.position = Vector3(0.0, 0.03, -0.1)
		arrow.add_child(shaft)
		for side: float in [-1.0, 1.0]:
			var wing := MeshInstance3D.new()
			var wing_mesh := BoxMesh.new()
			wing_mesh.size = Vector3(0.1, 0.04, 0.3)
			wing_mesh.material = wood
			wing.mesh = wing_mesh
			wing.position = Vector3(0.1 * side, 0.03, -0.3)
			wing.rotation.y = 0.7 * side
			arrow.add_child(wing)
		post.add_child(arrow)
		if CuteLook.enabled():
			CuteProps.sign(pole, board, POST_HEIGHT_M, BOARD_SIZE)
			CuteProps.arrow_trim(arrow)
		# The same text again, floating and facing the camera, big enough to read from the cab.
		var billboard: Label3D = TunnelLook.label(label.text, Vector3(0.0, BILLBOARD_HEIGHT_M, 0.0), BILLBOARD_UNLIT)
		billboard.name = BILLBOARD_NAME
		post.add_child(billboard)
		_billboards[id] = billboard
		add_child(post)
		_posts.append(post)
		_boards[id] = board
		_labels[id] = label
	refresh()


## Lights the sign of every open destination (the road lamps' rule) and darkens the rest.
func refresh() -> void:
	var level: int = GameState.lab_level()
	var audits: int = GameState.audit_log.size()
	for id: StringName in _boards:
		var open: bool = RoadLamps.is_open(id, level, audits)
		_lit[id] = open
		if CuteLook.enabled():
			_boards[id].material_override = TunnelLook.glow_mat(CuteProps.CREAM, 1.15) if open else TunnelLook.flat_mat(CuteProps.INK)
			_labels[id].modulate = CuteProps.INK if open else CuteProps.CREAM
		else:
			_boards[id].material_override = _lit_material if open else _unlit_material
			_labels[id].modulate = Color(0.1, 0.07, 0.03) if open else Color(0.55, 0.55, 0.6)
		_billboards[id].modulate = BILLBOARD_LIT if open else BILLBOARD_UNLIT


## Whether a destination's sign is lit right now.
func is_lit(id: StringName) -> bool:
	return _lit.get(id, false)


## The text on a destination's board.
func text_of(id: StringName) -> String:
	return _labels[id].text if _labels.has(id) else ""


## The floating, camera-facing copy of a destination's board text (slice 349), or "".
func billboard_text_of(id: StringName) -> String:
	return _billboards[id].text if _billboards.has(id) else ""


## How many signs stand.
func sign_count() -> int:
	return _posts.size()


## Re-seats every post on the ground as `dug` leaves it.
func settle(dug: Dictionary[Vector2i, int]) -> void:
	for post: Node3D in _posts:
		post.position.y = Terrain.height(Vector2(post.position.x, post.position.z), dug)
