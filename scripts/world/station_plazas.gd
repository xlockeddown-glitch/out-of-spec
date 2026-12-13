class_name StationPlazas
extends Node3D
## The station's plazas in the world (slice 334): for each plaza in data/station_layout.json, four
## lamp posts around it and a sign with the plaza's name. The ground under a plaza is painted by
## TerrainGround and kept free of digging and building by BiomeData.is_plaza_cell (dig, stone, structures and scatter all check it).
## Display only: nothing is saved or sent, and the placement comes from the data alone, so every
## seed and every guest gets the same plazas. Meshes and numbers are stand-ins [PLACEHOLDER].

const LAMPS_PER_PLAZA: int = 4
## Lamps stand at this fraction of the plaza's radius from its middle.
const LAMP_RING: float = 0.72
const POST_HEIGHT_M: float = 1.1
const HEAD_SIZE_M: float = 0.28
const SIGN_POST_M: float = 1.8
const BOARD_SIZE := Vector3(2.2, 0.6, 0.06)
## The sign stands this far inside the plaza's radius, at its north edge.
const SIGN_INSET_M: float = 1.0


## The lamp spots (x, z) of one plaza: LAMPS_PER_PLAZA around it, the first at the north-east.
static func lamp_spots(plaza: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var middle: Vector2 = StationLayout.point(plaza.get("at"))
	var ring: float = StationLayout.plaza_radius(plaza) * LAMP_RING
	for i: int in LAMPS_PER_PLAZA:
		var angle: float = deg_to_rad(45.0 + 360.0 * i / LAMPS_PER_PLAZA)
		out.append(middle + Vector2(cos(angle), -sin(angle)) * ring)
	return out


## Where a plaza's sign post stands (x, z): at its north edge, SIGN_INSET_M inside the radius, so the
## plaza's middle stays free for the junction. Its board faces the middle (see sign_yaw).
static func sign_at(plaza: Dictionary) -> Vector2:
	return StationLayout.point(plaza.get("at")) + Vector2(0.0, -(StationLayout.plaza_radius(plaza) - SIGN_INSET_M))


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


func _ready() -> void:
	name = "StationPlazas"
	build(GameState.dug)
	GameState.terrain_changed.connect(_on_terrain_changed)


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
	var lamp_material := StandardMaterial3D.new()
	lamp_material.albedo_color = Color(1.0, 0.82, 0.5)
	lamp_material.emission_enabled = true
	lamp_material.emission = Color(1.0, 0.7, 0.3)
	lamp_material.emission_energy_multiplier = 1.5
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.32, 0.26, 0.2)
	for plaza: Dictionary in StationLayout.plazas():
		var id: String = String(plaza.get("id", ""))
		var index: int = 0
		for at: Vector2 in lamp_spots(plaza):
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
			head.position = Vector3(0.0, POST_HEIGHT_M + HEAD_SIZE_M * 0.5, 0.0)
			post.add_child(head)
			add_child(post)
			index += 1
		var sign_spot: Vector2 = sign_at(plaza)
		var board_post := Node3D.new()
		board_post.name = "Sign_%s" % id
		board_post.position = Vector3(sign_spot.x, Terrain.height(sign_spot, dug), sign_spot.y)
		board_post.rotation.y = sign_yaw(plaza)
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
		add_child(board_post)
