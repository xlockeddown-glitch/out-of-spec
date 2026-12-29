extends RefCounted
## Slice 846: the lobby's hand-made art keeps to the wall, and the bell stays in sight. Measured on the mesh the open
## lobby draws, not on the numbers it is drawn from.

const Look: GDScript = preload("res://tests/test_crawl_water_look.gd")
## What stands on the floor may come this far out from its wall, m; a foot steps over what is lower than STEP_M.
const BAND_M: float = 0.4
const STEP_M: float = 0.06

var _look: RefCounted = Look.new()


## The corners of the triangles of every mesh at and under `from`, three to a triangle, in the scene's own space.
func _faces(from: Node) -> PackedVector3Array:
	var out := PackedVector3Array()
	var parts: Array[Node] = from.find_children("*", "MeshInstance3D", true, false)
	parts.append(from)
	for part: Node in parts:
		var shown := part as MeshInstance3D
		if shown != null and shown.mesh != null:
			out.append_array(shown.global_transform * shown.mesh.get_faces())
	return out


func test_the_lobby_art_leaves_the_floor_free() -> String:
	return _look._in([ElevatorRooms.LOBBY_ID] as Array[String], func(scene: WalkAreaScene, area: WalkArea) -> String:
		var room := Vector2(area.width() - 2, area.height() - 2)  # Half of the floor is as many meters as it has cells.
		var art: MeshInstance3D = _look._mesh(scene, "LobbyArt")
		if art == null or not art.is_visible_in_tree():
			return "there is no LobbyArt"
		# How many points stand along the right wall, by the meter: three things, and so three places.
		var along: Dictionary[int, int] = {}
		for at: Vector3 in _faces(art):
			if at.x > room.x + 0.001:
				return "it goes %.3f m into the right wall at %s" % [at.x - room.x, at]
			if at.x > room.x - 1.0 and at.z > -room.y + 1.0:
				along[floori(at.z)] = along.get(floori(at.z), 0) + 1
			if at.y > STEP_M and minf(room.x - absf(at.x), room.y - absf(at.z)) > BAND_M:
				return "it stands %.3f m out in the room at %s" % [minf(room.x - absf(at.x), room.y - absf(at.z)), at]
		if along.size() < 3:
			return "only %s stands along the right wall" % along
		return "")


func test_the_lobby_art_does_not_cover_the_bell() -> String:
	return _look._in([ElevatorRooms.LOBBY_ID] as Array[String], func(scene: WalkAreaScene, _area: WalkArea) -> String:
		var room := scene.find_child("ElevatorRoom", true, false) as ElevatorRoom
		var bell: PackedVector3Array = _faces(room.bell)
		if bell.is_empty():
			return "the bell has no shape"
		var seen: Dictionary[Vector3, bool] = {}
		for at: Vector3 in bell:
			seen[at.snappedf(0.02)] = true
		# Straight from the front, and from where the room's camera looks.
		var ways: Array[Vector3] = [Vector3.BACK, scene.camera.global_basis.z]
		var near := AABB(bell[0], Vector3.ZERO)
		for at: Vector3 in bell:
			near = near.expand(at).expand(at + ways[0]).expand(at + ways[1])
		var art: PackedVector3Array = _faces(_look._mesh(scene, "LobbyArt"))
		if art.is_empty():
			return "LobbyArt has no shape"
		for i: int in range(0, art.size(), 3):
			if not near.intersects(AABB(art[i], Vector3.ZERO).expand(art[i + 1]).expand(art[i + 2]).grow(0.001)):
				continue
			for at: Vector3 in seen:
				for way: Vector3 in ways:
					if Geometry3D.segment_intersects_triangle(at, at + way, art[i], art[i + 1], art[i + 2]) != null:
						return "it covers the bell's point %s at %s, looking from %s" % [at, art[i], way]
		return "")
