extends Node3D
## Ground is reserved even on day zero. Never settle an old save by clearing it.

const ROWS := {
	"west_lot": {"center": Vector2(-44, -10), "mail": Vector2(2, 3.6)},
	"south_lot": {"center": Vector2(-10, 36), "mail": Vector2(3.6, 1)},
}
const KEEP := "Leave room for a neighbor's house."
const WOOD := Color("#a86038")
const HONEY := Color("#ffbf54")
const CREAM := Color("#fff0ca")
const TEAL := Color("#248b94")
const RED := Color("#df5043")
static var _cells: Dictionary[Vector2i, bool] = {}

static func ground(id: String) -> Rect2:
	return Rect2(ROWS[id].center, Vector2.ZERO).grow(4)

static func mailbox(id: String) -> Vector2:
	return ROWS[id].center + ROWS[id].mail

static func footprints() -> Dictionary[String, Rect2]:
	var boxes: Dictionary[String, Rect2] = {}
	for id: String in ROWS:
		boxes[id] = ground(id)
	return boxes

static func cells() -> Dictionary[Vector2i, bool]:
	if _cells.is_empty():
		for box: Rect2 in footprints().values():
			for x: int in range(int(box.position.x), int(box.end.x), Terrain.CELL_M):
				for z: int in range(int(box.position.y), int(box.end.y), Terrain.CELL_M):
					_cells[Terrain.cell_at(Vector2(x, z))] = true
	return _cells

static func covers(at: Vector2, extra: float) -> bool:
	for id: String in ROWS:
		if ground(id).grow(extra).has_point(at):
			return true
	return false

static func obstruction(farm: Node, id: String) -> String:
	var box := ground(id)
	for cell: Vector2i in cells():
		if not box.has_point(Vector2(cell) * Terrain.CELL_M): continue
		if farm.stone_pieces.has(cell) or Structures.covers_cell(cell, farm.structures):
			return "Something is built here. Pick it up and the house can go in."
		if farm.dug.get(cell, 0) > 0:
			return "Fill the holes inside the string so the house can go in."
	return parked(farm, id)

static func parked(farm: Node, id: String) -> String:
	var box := ground(id)
	for key: String in farm.rover_transforms:
		var pose: Vector3 = farm._rover_pose_now(key)
		if key != farm.TUNNEL_ROVER and not farm.rover_is_away(key) and box.grow(1.5).has_point(Vector2(pose.x, pose.z)):
			return "Drive the rover clear of the string."
	return ""

func _ready() -> void:
	name = "EmptyLots"
	for id: String in ROWS:
		var site := Node3D.new()
		site.name = id
		add_child(site)
		var kit := RoundKit.new()
		var corners: Array[Vector3] = []
		for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var foot := ClaimPatch.ground(ROWS[id].center + side * 3.8)
			kit.square_box(Vector3(0.2, 0.8, 0.2), WOOD, foot + Vector3.UP * 0.4)
			kit.square_box(Vector3(0.2, 0.1, 0.2), HONEY, foot + Vector3.UP * 0.85)
			corners.append(foot + Vector3.UP * 0.6)
		for i: int in corners.size():
			kit.rod(corners[i - 1], corners[i], 0.026, CREAM)
		var at := ClaimPatch.ground(mailbox(id))
		kit.square_box(Vector3(0.2, 1, 0.2), WOOD, at + Vector3.UP * 0.5)
		kit.square_box(Vector3(0.8, 0.5, 0.6), WOOD, at + Vector3.UP * 1.15)
		kit.square_box(Vector3(0.9, 0.1, 0.7), TEAL, at + Vector3.UP * 1.45)
		for s: int in [-1, 1]:
			var letter := at + Vector3(0.12 * s, 1.5 + s * 0.08, 0.22 + s * 0.1)
			kit.box(Vector3(0.5, 0.4, 0.08), CREAM, letter, Vector3(0, 0, s * -15))
			kit.square_box(Vector3.ONE * 0.1, RED, letter + Vector3.BACK * 0.05)
		var art := MeshInstance3D.new()
		art.mesh = kit.mesh()
		site.add_child(art)
