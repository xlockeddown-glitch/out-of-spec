class_name StationPlazas
extends Node3D
## The station's plazas in the world (slice 334): for each plaza in data/station_layout.json, four
## lamp posts around it and a sign with the plaza's name. The ground under a plaza is painted by
## TerrainGround and kept free of digging and building by BiomeData.is_plaza_cell (dig, stone, structures and scatter all check it).
## All plazas glow at night and in storms, whatever the lab level.
## Display only: nothing is saved or sent, and the placement comes from the data alone, so every
## seed and every guest gets the same plazas. Meshes and numbers are stand-ins [PLACEHOLDER].

const CuteProps := preload("res://scripts/world/cute_props.gd")

const LAMPS_PER_PLAZA: int = 4
## Lamps stand at this fraction of the plaza's radius from its middle.
const LAMP_RING: float = 0.72
const POST_HEIGHT_M: float = 1.1
const HEAD_SIZE_M: float = 0.28
const SIGN_POST_M: float = 1.8
const BOARD_SIZE := Vector3(2.2, 0.6, 0.06)
## The sign stands this far inside the plaza's radius, at its north edge.
const SIGN_INSET_M: float = 1.0


var _heads: Array[MeshInstance3D] = []
var _glowing: bool = false
var _poll_s: float = 0.0


## The lamp spots (x, z) of one plaza: LAMPS_PER_PLAZA around it, the first at the north-east.
static func lamp_spots(plaza: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var middle: Vector2 = StationLayout.point(plaza.get("at"))
	var ring: float = StationLayout.plaza_radius(plaza) * LAMP_RING
	for i: int in LAMPS_PER_PLAZA:
		out.append(_off_the_roads(middle, ring, 45.0 + 360.0 * i / LAMPS_PER_PLAZA))
	return out


## Where a plaza's sign post stands (x, z): at its north edge, SIGN_INSET_M inside the radius, so the
## plaza's middle stays free for the junction. Its board faces the middle (see sign_yaw). A road that
## comes in from the north moves the post along the rim to the next clear spot.
static func sign_at(plaza: Dictionary) -> Vector2:
	return _off_the_roads(StationLayout.point(plaza.get("at")), StationLayout.plaza_radius(plaza) - SIGN_INSET_M, 90.0)


## The spot `ring_m` from `middle` at `degrees` (0 = east, 90 = north), turned along the ring in steps
## until it stands off every road: a path comes into a plaza to its middle (slice 335), so a fixed spot
## can lie under it.
static func _off_the_roads(middle: Vector2, ring_m: float, degrees: float) -> Vector2:
	var angle_default: float = deg_to_rad(degrees)
	var fallback: Vector2 = middle + Vector2(cos(angle_default), -sin(angle_default)) * ring_m
	for step: int in 18:
		@warning_ignore("integer_division")
		var turn: float = float((step + 1) / 2) * 10.0 * (1.0 if step % 2 == 0 else -1.0)
		var angle: float = deg_to_rad(degrees + turn)
		var spot: Vector2 = middle + Vector2(cos(angle), -sin(angle)) * ring_m
		if not BiomeData.is_road_cell(Terrain.cell_at(spot)) and not BiomeData.on_road(spot):
			return spot
	return fallback


## The turn (about y) that points a sign's front (+z) at its plaza's middle.
static func sign_yaw(plaza: Dictionary) -> float:
	var toward: Vector2 = StationLayout.point(plaza.get("at")) - sign_at(plaza)
	return atan2(toward.x, toward.y)


## Whether the cell's middle is on a plaza's ground (its radius, and half a cell for the cell's own reach).
static func is_plaza_cell(cell: Vector2i) -> bool:
	var middle: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * Terrain.CELL_M
	for plaza: Dictionary in StationLayout.plazas():
		if middle.distance_to(StationLayout.point(plaza.get("at"))) < StationLayout.plaza_radius(plaza) + Terrain.CELL_M * 0.5:
			return true
	return false


## Whether a thing at `at` is within `margin_m` of a plaza (its radius plus the margin), or on a
## plaza cell. Scatter, dressing and lamps keep off the plazas with this (slice 335).
static func near(at: Vector2, margin_m: float = 1.0) -> bool:
	if is_plaza_cell(Vector2i(floori(at.x / Terrain.CELL_M), floori(at.y / Terrain.CELL_M))):
		return true
	for plaza: Dictionary in StationLayout.plazas():
		if at.distance_to(StationLayout.point(plaza.get("at"))) < StationLayout.plaza_radius(plaza) + margin_m:
			return true
	return false


func _ready() -> void:
	name = "StationPlazas"
	build(GameState.dug)
	GameState.terrain_changed.connect(_on_terrain_changed)


func _process(delta: float) -> void:
	_poll_s -= delta
	if _poll_s > 0.0:
		return
	_poll_s = RoadLamps.POLL_S
	var now: bool = RoadLamps.glow_now()
	if now != _glowing:
		_glowing = now
		for head: MeshInstance3D in _heads:
			head.material_override = RoadLamps.head_material(now)


## Digging only changes the ground's height: the posts and signs are set back on it, not rebuilt.
func _on_terrain_changed() -> void:
	for child: Node in get_children():
		var spot: Vector2 = child.get_meta("spot", Vector2.INF)
		if spot != Vector2.INF:
			(child as Node3D).position.y = Terrain.height(spot, GameState.dug)


## Puts the posts and signs in on the ground as `dug` leaves it.
func build(dug: Dictionary[Vector2i, int]) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var pole_material := StandardMaterial3D.new()
	pole_material.albedo_color = Color(0.3, 0.3, 0.33)
	_heads.clear()
	_glowing = RoadLamps.glow_now()
	var lamp_material := RoadLamps.head_material(_glowing)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.32, 0.26, 0.2)
	for plaza: Dictionary in StationLayout.plazas():
		var id: String = String(plaza.get("id", ""))
		var index: int = 0
		for at: Vector2 in (DrawnPosts.plaza_lamps(plaza) if CuteLook.enabled() else lamp_spots(plaza)):
			var post := Node3D.new()
			post.name = "Lamp_%s_%d" % [id, index]
			post.position = Vector3(at.x, Terrain.height(at, dug), at.y)
			post.set_meta("spot", at)
			var pole := MeshInstance3D.new()
			var pole_mesh := CylinderMesh.new()
			pole_mesh.top_radius = 0.04
			pole_mesh.bottom_radius = 0.05
			pole_mesh.height = POST_HEIGHT_M
			pole_mesh.material = pole_material
			pole.mesh = pole_mesh
			pole.position = Vector3(0.0, POST_HEIGHT_M * 0.5, 0.0)
			post.add_child(pole)
			var head := MeshInstance3D.new()
			head.name = "Head"
			var head_mesh := BoxMesh.new()
			head_mesh.size = Vector3(HEAD_SIZE_M, HEAD_SIZE_M, HEAD_SIZE_M)
			head.mesh = head_mesh
			head.material_override = lamp_material
			_heads.append(head)
			head.position = Vector3(0.0, POST_HEIGHT_M + HEAD_SIZE_M * 0.5, 0.0)
			post.add_child(head)
			if CuteLook.enabled():
				CuteProps.lantern(pole, head, POST_HEIGHT_M, HEAD_SIZE_M)
			add_child(post)
			index += 1
		var sign_spot: Vector2 = DrawnPosts.plaza_sign(plaza) if CuteLook.enabled() else sign_at(plaza)
		var board_post := Node3D.new()
		board_post.name = "Sign_%s" % id
		board_post.position = Vector3(sign_spot.x, Terrain.height(sign_spot, dug), sign_spot.y)
		board_post.rotation.y = DrawnPosts.plaza_sign_yaw(plaza) if CuteLook.enabled() else sign_yaw(plaza)
		board_post.set_meta("spot", sign_spot)
		var sign_pole := MeshInstance3D.new()
		var sign_pole_mesh := BoxMesh.new()
		sign_pole_mesh.size = Vector3(0.12, SIGN_POST_M, 0.12)
		sign_pole_mesh.material = wood
		sign_pole.mesh = sign_pole_mesh
		sign_pole.position = Vector3(0.0, SIGN_POST_M * 0.5, 0.0)
		board_post.add_child(sign_pole)
		var board := MeshInstance3D.new()
		board.name = "Board"
		var board_mesh := BoxMesh.new()
		board_mesh.size = BOARD_SIZE
		board.mesh = board_mesh
		board.position = Vector3(0.0, SIGN_POST_M - BOARD_SIZE.y * 0.5 - 0.05, 0.0)
		board_post.add_child(board)
		var label := Label3D.new()
		label.name = "Text"
		label.text = String(plaza.get("name", id))
		label.font_size = 28
		label.pixel_size = 0.0045
		label.width = 440.0
		label.outline_size = 0
		label.position = Vector3(0.0, 0.0, BOARD_SIZE.z * 0.5 + 0.005)
		board.add_child(label)
		if CuteLook.enabled():
			CuteProps.sign(sign_pole, board, SIGN_POST_M, BOARD_SIZE)
			board.material_override = TunnelLook.flat_mat(CuteProps.INK)
			label.modulate = CuteProps.CREAM
		add_child(board_post)
