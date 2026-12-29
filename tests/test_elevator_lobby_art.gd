extends RefCounted
## Slice 846: the lobby's hand-made art keeps to the wall, and the bell stays in sight. Measured on the mesh the open
## lobby draws, not on the numbers it is drawn from.

const Look: GDScript = preload("res://tests/test_crawl_water_look.gd")
## What stands on the floor may come this far out from its wall, m; a foot steps over what is lower than STEP_M.
const BAND_M: float = 0.4
const STEP_M: float = 0.06
## What stands along the right wall: from where to where along it, m, and how high something of it is at least.
const ALONG: Dictionary[String, Vector3] = {
	"fern": Vector3(-2.5, -0.8, 0.8),
	"umbrella stand": Vector3(0.9, 1.8, 0.8),
	"boot scraper": Vector3(2.3, 3.2, 0.3),
}
## How far apart the points of the bell are that must be in sight, m.
const SEEN_M: float = 0.02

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
		var highest: Dictionary[String, float] = {}
		for at: Vector3 in _faces(art):
			if at.x > room.x + 0.001:
				return "it goes %.3f m into the right wall at %s" % [at.x - room.x, at]
			for thing: String in ALONG:
				if at.x > room.x - BAND_M - 0.001 and at.z > ALONG[thing].x and at.z < ALONG[thing].y:
					highest[thing] = maxf(highest.get(thing, 0.0), at.y)
			if at.y > STEP_M and minf(room.x - absf(at.x), room.y - absf(at.z)) > BAND_M:
				return "it stands %.3f m out in the room at %s" % [minf(room.x - absf(at.x), room.y - absf(at.z)), at]
		for thing: String in ALONG:
			if highest.get(thing, 0.0) < ALONG[thing].z:
				return "the %s is missing: what is there is %.2f m high" % [thing, highest.get(thing, 0.0)]
		return "")


func test_the_lobby_art_does_not_cover_the_bell() -> String:
	return _look._in([ElevatorRooms.LOBBY_ID] as Array[String], func(scene: WalkAreaScene, _area: WalkArea) -> String:
		var room := scene.find_child("ElevatorRoom", true, false) as ElevatorRoom
		var bell: PackedVector3Array = _faces(room.bell)
		if bell.is_empty():
			return "the bell has no shape"
		# Points all over its faces, not only their corners. One of those that lie together is enough, just where it is.
		var seen: Dictionary[Vector3, Vector3] = {}
		for i: int in range(0, bell.size(), 3):
			var one: Vector3 = bell[i + 1] - bell[i]
			var two: Vector3 = bell[i + 2] - bell[i]
			var steps: int = maxi(ceili(maxf(maxf(one.length(), two.length()), (two - one).length()) / SEEN_M), 1)
			for a: int in steps + 1:
				for b: int in steps + 1 - a:
					var at: Vector3 = bell[i] + (one * a + two * b) / steps
					seen.get_or_add(at.snappedf(SEEN_M * 0.5), at)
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
			for at: Vector3 in seen.values():
				for way: Vector3 in ways:
					if Geometry3D.segment_intersects_triangle(at, at + way, art[i], art[i + 1], art[i + 2]) != null:
						return "it covers the bell's point %s at %s, looking from %s" % [at, art[i], way]
		return "")


func test_the_gate_folds_between_the_posts() -> String:
	return _look._in([ElevatorRooms.LOBBY_ID] as Array[String], func(scene: WalkAreaScene, _area: WalkArea) -> String:
		var car := (scene.find_child("ElevatorRoom", true, false) as ElevatorRoom).car
		# Everything the gate sweeps through, from shut to open.
		var was: float = car.opened
		var swept := AABB()
		var first: bool = true
		for step: int in 11:
			car.gate(step / 10.0)
			for part: MeshInstance3D in car._leaves + car._posts:
				for at: Vector3 in _faces(part):
					swept = AABB(at, Vector3.ZERO) if first else swept.expand(at)
					first = false
		car.gate(was)
		var wide: float = maxf(-swept.position.x, swept.end.x)
		if not wide > 0.5 or swept.size.y < 1.5:
			return "the gate has no shape: %s" % swept
		# The free half width at the gate's height. A face that crosses the middle leaves none.
		var free: float = INF
		var art: PackedVector3Array = _faces(_look._mesh(scene, "LobbyArt"))
		# Probe each inner upright above the low rails and clear of its narrow trim.
		var surround := TriangleMesh.new()
		surround.create_from_faces(art)
		for side: float in [-1.0, 1.0]:
			var at := Vector3(side * 1.62, 1.3, -3.5)
			if not surround.intersect_segment(at, at + Vector3.FORWARD * 0.6):
				return "Missing inner gate post at x = %.2f m." % at.x
		for i: int in range(0, art.size(), 3):
			var face: AABB = AABB(art[i], Vector3.ZERO).expand(art[i + 1]).expand(art[i + 2])
			if face.position.z >= -3.0 or face.end.y <= swept.position.y + 0.001 or face.position.y >= swept.end.y - 0.001:
				continue
			free = minf(free, 0.0 if face.position.x <= 0.0 and face.end.x >= 0.0 else minf(absf(face.position.x), absf(face.end.x)))
		if not is_finite(free):
			return "the posts beside the gate are missing"
		return "" if wide <= free else "the gate reaches %.3f m from the middle, and the posts begin at %.3f m (gate %s)" % [wide, free, swept])
