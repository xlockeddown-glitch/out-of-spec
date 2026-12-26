class_name StarBoard
extends MeshInstance3D
## The slate faces the farm camera. Its three feet sit in the same soil as the bench.

const WOOD := Color("#bf7040")
const HONEY := Color("#f0b76e")
const SLATE := Color("#203552")
const CHALK := [Color("#fff5cf"), Color("#aadfdf"), Color("#ffc49b")]


func _ready() -> void:
	name = "StarBoard"
	GameState.world_seed_changed.connect(_place, CONNECT_DEFERRED)
	GameState.star_pictures_changed.connect(_redraw)
	_place()
	_redraw()


static func site(world_seed: int) -> Vector2:
	var bench: Vector2 = MapFillNear.telescope(world_seed)
	if not bench.is_finite():
		return Vector2.INF
	# A replacement camp comes after the scatter grid, so check its stool too.
	var camp: Array[Dictionary] = MapFillNear.layout(world_seed).filter(func(p: Dictionary) -> bool:
		return String(p.place).begins_with("stars_"))
	# Try either side in camera space before looking behind the seat.
	for i: int in 320:
		var offset: Vector2 = Vector2.from_angle(-PI / 4 + (i % 2) * PI + floori(i / 2.0) * 2.4)
		var at: Vector2 = bench + offset * (2.35 + i * 0.012)
		var disk: Dictionary = MapFillNear._piece(&"patch", at, 0, 1.12, &"chalk")
		if camp.any(func(p: Dictionary) -> bool: return at.distance_to(p.at) < disk.radius + p.radius):
			continue
		if MapFillNear._fits(disk) and MapFillNear._visible_site(disk) and MapFillNear._gradient(at).length() < 0.14:
			return at
	return Vector2.INF


func _place() -> void:
	var at: Vector2 = site(GameState.world_seed)
	visible = at.is_finite()
	if visible:
		position = ClaimPatch.ground(at)
		basis = ClaimPatch.lean(at, 0.65) * Basis.from_euler(Vector3(-0.16, PI / 4, -0.035))


func _redraw() -> void:
	mesh = drawing(GameState.star_board)


static func drawing(found: Array[String]) -> ArrayMesh:
	var kit := RoundKit.new()
	for side: int in [-1, 1]:
		kit.rod(Vector3(0.64 * side, -0.1, 0), Vector3(0.31 * side, 1.86, 0), 0.07, WOOD, 6)
	kit.rod(Vector3(0, -0.2, -0.66), Vector3(0, 1.55, 0), 0.07, WOOD, 6)
	kit.box(Vector3(1.82, 1.32, 0.12), HONEY, Vector3(0, 1.11, 0.08))
	kit.square_box(Vector3(1.69, 1.18, 0.03), SLATE, Vector3(0, 1.11, 0.15))
	kit.square_box(Vector3(1.86, 0.08, 0.23), WOOD, Vector3(0, 0.46, 0.18))
	kit.rod(Vector3(-0.72, 0.53, 0.23), Vector3(-0.48, 0.53, 0.24), 0.028, CHALK[0])
	for row: Dictionary in StarPictures.pictures():
		if row.id not in found:
			continue
		var slot: int = int(row.slot)
		var centre := Vector3((slot % 4 - 1.5) * 0.41, 1.49 - floori(slot / 4.0) * 0.38, 0.17)
		var outline: Array = row.stars + [row.stars.front()]
		for stroke: Array in [outline] + row.ink:
			var path: Array[Vector3] = []
			for p: Array in stroke:
				path.append(centre + Vector3(p[0], -p[1], 0) * 0.021)
			kit.tube(path, 0.014, CHALK[slot % 3], 4)
	return kit.mesh()
