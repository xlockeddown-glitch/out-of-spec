extends RefCounted

const Cup := preload("res://tests/test_airing_cupboard.gd")
const Art := preload("res://scripts/world/maybe_yard_props.gd")
# The old drawn bounds also set the solids and extra click boxes.
const BOUNDS := {
	"CardPost": AABB(Vector3(-15.31657, 0, -14.11087), Vector3(0.636046, 1.35, 0.29654)),
	"Cairn1": AABB(Vector3(-15.47548, -0.021938, 15.60989), Vector3(0.943826, 1.393875, 0.758424)),
	"Cairn2": AABB(Vector3(16.44993, -0.01755, 15.61476), Vector3(0.897774, 1.3851, 0.795034)),
	"HutDoor": AABB(Vector3(14.33555, -2.4, -16.06738), Vector3(3.300873, 4.805, 1.527451)),
	"BankExit": AABB(Vector3(-15.75085, -2.4, -17.90878), Vector3(3.446813, 4.805, 1.301678)),
	"Snowman": AABB(Vector3(-0.954292, -0.15, -13.79931), Vector3(1.905527, 2.14, 1.140926)),
	"Dish": AABB(Vector3(1.211709, 0.65, -3.136486), Vector3(2.267956, 1.79, 0.848572)),
	"RoundTable": AABB(Vector3(-0.859087, -0.035, -0.222119), Vector3(1.685719, 1.01, 1.402704)),
	"RelayDoor": AABB(Vector3(4.6861, -0.085, -0.919421), Vector3(0.465513, 2.33, 1.832223)),
	"Bunk": AABB(Vector3(-5.01335, -0.01, -3.372113), Vector3(1.519336, 0.91, 2.657185)),
}


func test_cellar() -> String:
	return _visit(NumberNought.ID, "NumberNought/Scenery", _cellar)


func test_posts_and_banks() -> String:
	return _visit(WhiteWalk.ID, "WhiteWalk", _walk)


func test_hut() -> String:
	return _visit(RelayHut.ID, "RelayHut", _hut)


func _visit(id: String, path: String, check: Callable) -> String:
	var old: String = WalkAreaScene.area_id
	var arrival: Vector2i = WalkAreaScene.arrive_cell
	var tools := Cup.new()
	var scene: WalkAreaScene = tools._visit(id)
	var room: Node3D = scene._root.get_node(path)
	var cellar: bool = id == NumberNought.ID
	var root: Node = scene._root if cellar else scene
	var why: String = tools._cost(root, 60000, 4 if cellar else 3)
	var draws: int = 0
	var rabbits := 0
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		draws += part.mesh.get_surface_count()
	for batch: MultiMeshInstance3D in root.find_children("*", "MultiMeshInstance3D", true, false):
		draws += batch.multimesh.mesh.get_surface_count()
		if id == WhiteWalk.ID and batch in scene.cave_meeting.drawings:
			rabbits += batch.multimesh.mesh.get_surface_count()
	# The day's reading post is one surface, and only the hut has one here.
	var dials: int = root.find_children("*", "DailyDialProp", true, false).size()
	if dials != (1 if id == RelayHut.ID else 0):
		why += "%d reading posts in %s. " % [dials, id]
	if rabbits not in [0, 2] or draws > (3 if cellar else 99 + rabbits + dials):
		why += "Too many surfaces in %s." % id
	why += check.call(room, scene.camera.global_basis.z)
	var drawn: Array = _drawn(room)
	scene.free()
	# Draw it all again: a kept mesh would always match itself.
	var props: Dictionary = AiringCupboardProps._made.duplicate()
	var kit: Dictionary = RoundKit._made.duplicate()
	var scenery: PackedScene = NumberNoughtRoom._scenery
	AiringCupboardProps._made.clear()
	RoundKit._made.clear()
	NumberNoughtRoom._scenery = null
	scene = tools._visit(id)
	if _drawn(scene._root.get_node(path)) != drawn:
		why += "The mesh changed on the second visit."
	scene.free()
	AiringCupboardProps._made.assign(props)
	RoundKit._made.assign(kit)
	NumberNoughtRoom._scenery = scenery
	WalkAreaScene.area_id = old
	WalkAreaScene.arrive_cell = arrival
	CoopWalkers.forget()
	return why


func _drawn(room: Node3D) -> Array:
	var out: Array = []
	for part: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		out.append(part.transform)
		for i: int in part.mesh.get_surface_count():
			out.append(part.mesh.surface_get_arrays(i))
	return out


func _forms(room: Node3D, names: Array[String]) -> String:
	for name: String in names:
		var node := room.get_node_or_null(name) as MeshInstance3D
		if not node:
			return "Missing %s." % name
		if BOUNDS.has(name):
			var old: AABB = BOUNDS[name]
			var now: AABB = node.mesh.get_aabb()
			if old.position.distance_to(now.position) > 0.00002 or old.size.distance_to(now.size) > 0.00002:
				return "%s changed its bounds." % name
		var why: String = _closed(node.mesh)
		if why:
			return name + " " + why
	return ""


func _cellar(room: Node3D, _eye: Vector3) -> String:
	var mark: Vector3 = room.get_node("Mark").position
	var tip: Vector3 = room.get_node("Tip").position
	if not is_equal_approx(mark.distance_to(tip), 8.10):
		return "The brass mark and drill tip moved."
	var tape_found: bool = false
	for child: Node in room.get_parent().get_children():
		if child is MeshInstance3D:
			var bounds: AABB = child.transform * child.mesh.get_aabb()
			if bounds.get_center().is_equal_approx(mark.lerp(tip, 0.5) + Vector3.UP * 0.06) and is_equal_approx(bounds.size.x, 8.10):
				tape_found = true
	if not tape_found:
		return "The tape must reach from the mark to the tip."
	var shelf: Vector3 = room.get_node("Shelf").position
	var arrays: Array = room.get_node("Solid").mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var rings: Dictionary = {}
	var slots: Dictionary = {}
	var rinds: Dictionary = {}
	for i: int in points.size():
		var p: Vector3 = points[i]
		var q: Vector3 = p - shelf
		if absf(q.z) < 0.39 and q.x > -3.86 and q.x < 1.68 and absf(q.y - roundf(q.y - 0.69) - 0.69) < 0.34 and q.y < 2.04:
			var col: int = roundi((q.x + 3.5) / 0.8)
			if absf(q.x + 3.5 - col * 0.8) < 0.29 and absf(q.x) > 0.11:
				var slot := Vector2i(col, roundi(q.y - 0.69))
				slots[slot] = true
				# The curved outer surface excludes the cut faces, labels and ties.
				var radius: float = Vector2(q.y - slot.y - 0.69, q.z).length()
				if radius > 0.345 and radius < 0.365 and absf(q.x + 3.5 - col * 0.8) > 0.19:
					var counts: Dictionary = rinds.get_or_add(slot, {})
					var color: String = paint[i].to_html()
					counts[color] = counts.get(color, 0) + 1
		if absf(p.x - 6) < 0.075 and absf(p.z - 6) < 0.075 and p.y > 0.29 and p.y < 2.59:
			if Vector2(p.x - 6, p.z - 6).length() < 0.001 and paint[i].to_html() in [Art.INK.to_html(), Art.STEEL.to_html()]:
				rings[roundi(p.y * 1000)] = paint[i]
		if p.y > 0.03 and not _old_cellar(p):
			return "New obstruction on the cellar floor at %s." % p
	if rings.size() != 28:
		return "Expected two ends on each of fourteen stripes."
	for stripe: int in 14:
		var bottom: int = 305 + stripe * 160
		var tint: Color = Art.STEEL if stripe & 1 else Art.INK
		for end: int in [bottom, bottom + 190]:
			if not rings.has(end) or rings[end].to_html() != tint.to_html():
				return "The measuring rod lost its alternating bands."
	var kinds: Dictionary = {}
	for counts: Dictionary in rinds.values():
		kinds[counts.find_key(counts.values().max())] = true
	if slots.size() >= 14 or slots.size() < 3 or kinds.size() < 3:
		return "The rack needs different cheeses and an empty place."
	return _forms(room, ["Solid"])


# Only refit the original footprints, including the overhead ribs.
func _old_cellar(p: Vector3) -> bool:
	var at := Vector2(p.x, p.z)
	for r: Rect2 in [Rect2(7, 3, 4, 4), Rect2(5.31, 5.31, 1.38, 1.38), Rect2(5.54, 5.85, 1.55, 0.3),
			Rect2(9.03, -3.67, 1.91, 1.34), Rect2(10.91, -3.62, 1, 1.24),
			Rect2(-14.91, 5.41, 0.22, 1.18), Rect2(-14.9, -0.73, 0.2, 1.46), Rect2(-4.73, 1.1, 1.46, 0.2),
			Rect2(-7.99, -8.49, 2.04, 1.02), Rect2(3.89, -9, 6.22, 0.93),
			Rect2(-6.35, -6.35, 0.7, 0.7), Rect2(1.69, -7.28, 0.82, 1.5)]:
		if r.grow(0.001).has_point(at):
			return true
	return p.y > 2.4 and p.z < -8.37 and p.z >= -10 and absf(p.x) < 12


func _screen(room: Node3D, names: Array[String]) -> TriangleMesh:
	var faces := PackedVector3Array()
	for name: String in names:
		var part: MeshInstance3D = room.get_node(name)
		faces.append_array(part.transform * part.mesh.get_faces())
	var screen := TriangleMesh.new()
	screen.create_from_faces(faces)
	return screen


func _visible(screen: TriangleMesh, room: Node3D, names: Array[String], eye: Vector3, before: TriangleMesh = null) -> String:
	for name: String in names:
		var part: MeshInstance3D = room.get_node(name)
		for p: Vector3 in part.transform * part.mesh.get_faces():
			if p.y > 0.35 and screen.intersect_segment(p, p + eye * 30):
				if before == null or before.intersect_segment(p, p + eye * 30).is_empty():
					return "Something covers %s at %s." % [name, p]
	return ""


func _walk(room: Node3D, eye: Vector3) -> String:
	var why: String = _forms(room, ["CardPost", "Cairn1", "Cairn2", "HutDoor", "BankExit", "Snowman", "ReturnRope"])
	if why:
		return why
	var rope: Array = room.get_node("ReturnRope").mesh.surface_get_arrays(0)
	var points: PackedVector3Array = rope[Mesh.ARRAY_VERTEX]
	var paint: PackedColorArray = rope[Mesh.ARRAY_COLOR]
	var area := WhiteWalk.build()
	var screen := _screen(room, ["ReturnRope"])
	var posts: Array[Vector3] = []
	var feet: Array[Vector3] = []
	var caps: Array[Vector3] = []
	var knots: Array[Vector3] = []
	var stone: int = 0
	var ice: int = 0
	var bank: int = 0
	for i: int in points.size():
		var p: Vector3 = points[i]
		var tint: String = paint[i].to_html()
		if tint == AiringCupboardProps.SOCK.to_html() and p.y > 0.94:
			knots.append(p)
		if tint == WhiteWalkRoom.SNOW.to_html():
			if p.y > 1.06:
				caps.append(p)
			elif p.y > 0.015:
				feet.append(p)
		# Count exposed corners beyond the posts on each leg.
		if p.x < -17 and p.y > 0.5 and tint == AiringCupboardProps.ROCK.to_html():
			stone += 1
		if p.z > 17 and p.y > 0.3 and tint == WhiteWalkRoom.ICE.to_html():
			ice += 1
		if p.x > 17 and p.y > 0.9 and tint == WhiteWalkRoom.SNOW.to_html():
			bank += 1
	if mini(stone, mini(ice, bank)) < 12:
		return "Missing exposed stone, broken ice or deep snow on its leg."
	for leg: int in 3:
		var a: Vector3 = area.cell_to_world(WhiteWalk.ROUTE[leg])
		var b: Vector3 = area.cell_to_world(WhiteWalk.ROUTE[leg + 1])
		for i: int in 121:
			var p: Vector3 = a.lerp(b, i / 120.0)
			for h: float in [0.62, 1.45]:
				var at := p + Vector3.UP * h
				if screen.intersect_segment(at, at + eye * 30):
					return "The rope or banks hide the walker at %s." % p
		var start: Vector3 = a + [Vector3(-0.84, 0, 4), Vector3(-0.84, 0, 0.74), Vector3(0.84, 0, 0.74)][leg]
		var end: Vector3 = b + [Vector3(-0.84, 0, 0.74), Vector3(0.84, 0, 0.74), Vector3(0.84, 0, 0)][leg]
		for j: int in range(0 if leg == 0 else 1, 7):
			var post: Vector3 = start.lerp(end, j / 6.0)
			posts.append(post)
			if not _near(caps, post, 0.1) or not _near(feet, post, 0.87):
				return "No snow cap or drift at %s." % post
			if not _near(knots, post, 0.15):
				return "The rope needs a knot at %s." % post
	for p: Vector3 in points:
		var floor_at := Vector3(p.x, 0, p.z)
		var distance: float = INF
		for leg: int in 3:
			var start: Vector3 = area.cell_to_world(WhiteWalk.ROUTE[leg])
			var end: Vector3 = area.cell_to_world(WhiteWalk.ROUTE[leg + 1])
			distance = minf(distance, floor_at.distance_to(Geometry3D.get_closest_point_to_segment(floor_at, start, end)))
		if distance >= 1 and (p.y <= 0.03 or area.is_solid(area.world_to_cell(p))):
			continue
		# Only the existing line and the fittings on its original stakes are inside a meter.
		if _near(posts, p, 0.19) and p.y < 1.13:
			continue
		if p.y >= 0.62 and p.y <= 0.92 and distance > 0.67:
			continue
		return "New obstruction along the rope at %s." % p
	# The old rope already crosses the very bottom of the door. Test every newly covered corner.
	var old: SurfaceTool = UmbraCamp._begin()
	var end_post := Vector3(16.84, 0.86, -14)
	UmbraCamp._tube(old, end_post + Vector3.DOWN, end_post + Vector3.UP * 0.15, Vector2.ONE * 0.06, Color.WHITE)
	UmbraCamp._tube(old, end_post, end_post + Vector3.FORWARD * 0.85, Vector2.ONE * 0.045, Color.WHITE, 6)
	UmbraCamp._tube(old, end_post + Vector3(0, -0.16 * sin(PI / 5), 30.74 / 30), end_post, Vector2.ONE * 0.045, Color.WHITE, 6)
	var before := TriangleMesh.new()
	before.create_from_faces(old.commit().get_faces())
	return _visible(screen, room, ["Lantern0", "Lantern1", "Lantern2", "Lantern3", "BankExit", "HutDoor"], eye, before)


func _near(points: Array[Vector3], at: Vector3, radius: float) -> bool:
	for p: Vector3 in points:
		if Vector2(p.x - at.x, p.z - at.z).length() < radius:
			return true
	return false


func _luminance(mesh: Mesh, hit: Dictionary) -> float:
	var arrays: Array = mesh.surface_get_arrays(0)
	var corner: int = 3 * hit.face_index
	if arrays[Mesh.ARRAY_INDEX] != null and not arrays[Mesh.ARRAY_INDEX].is_empty():
		corner = arrays[Mesh.ARRAY_INDEX][corner]
	return arrays[Mesh.ARRAY_COLOR][corner].srgb_to_linear().get_luminance()


func _hut(room: Node3D, eye: Vector3) -> String:
	var names: Array[String] = ["RoundTable", "GiftShelf", "RelayDoor", "Bunk", "HutDetails"]
	var why: String = _forms(room, names + (["Dish", "Stove", "Notebook", "Fan", "Lever", "Heater"] as Array[String]))
	if why:
		return why
	for name: String in ["GiftShelf", "HutDetails"]:
		for p: Vector3 in room.get_node(name).mesh.get_faces():
			if p.y <= 0.03 or p.z >= 2.86 or (p.x >= 4.68 and absf(p.z) <= 0.97) or (p.x <= -4.56 and p.z < 1.24 and p.z > -0.61):
				continue
			if p.x >= -0.86 and p.x <= 0.83 and p.z > -0.23 and p.z < 1.19:
				continue
			return "New obstruction in the hut at %s." % p
	# Looking through the handle, see daylight in the middle and the loop on the far side.
	var details: TriangleMesh = _screen(room, ["HutDetails"])
	var hole := Vector3(0.02, 1.119, 0.28)
	var rim_at := hole + Vector3(0.074, 0, -0.074)
	if details.intersect_segment(hole + eye, hole - eye * 0.15) or not details.intersect_segment(rim_at + eye, rim_at - eye * 0.15):
		return "The mug handle has no clear loop from the play camera."
	# Both visible sides need a dark band at least 36 mm wide against the plank beneath.
	var table := _screen(room, ["RoundTable"])
	for side: float in [-1.0, 1.0]:
		for radius: float in [0.095, 0.116, 0.135, 0.152, 0.17]:
			var at := Vector3(0.02 + side * radius, 0.967, 0.90)
			var stain := details.intersect_segment(at + eye, at)
			if radius < 0.1 or radius > 0.16:
				if not stain.is_empty():
					return "The cup ring covers too much of the plank at %s." % at
				continue
			var plank := table.intersect_ray(at + Vector3.UP * 0.02, Vector3.DOWN)
			if stain.is_empty() or plank.is_empty() or stain.position.y <= plank.position.y:
				return "The cup ring is too narrow or hidden at %s." % at
			var light := _luminance(room.get_node("RoundTable").mesh, plank)
			var dark := _luminance(room.get_node("HutDetails").mesh, stain)
			if (light + 0.05) / (dark + 0.05) < 3.0:
				return "The cup ring blends into the plank at %s." % at
	# The steel rim behind the wall dial must show all the way round: no wall, post, patch or snow over it.
	var shell: TriangleMesh = _screen(room, ["CrawlGroundBoards"])
	for i: int in 48:
		var way: float = TAU * i / 48
		var rim: Vector3 = DailyDials.SPOTS["hut_cold"] + Vector3(-0.238, sin(way) * 0.59, cos(way) * 0.59)
		if shell.intersect_segment(rim, rim + eye * 30):
			return "The hut wall hides the porthole rim at %s." % rim
	return _visible(_screen(room, names), room, ["Dish", "Fan", "Lever"], eye)


# Weld the painted seams. Each directed edge needs exactly one reverse,
# and every connected shell needs positive volume in Godot's winding.
func _closed(mesh: Mesh) -> String:
	var vertices: Dictionary[Vector3, int] = {}
	var edges: Dictionary[Vector2i, int] = {}
	var faces := mesh.get_faces()
	var adj: Array[PackedInt32Array] = []
	for i: int in range(0, faces.size(), 3):
		var face: int = adj.size()
		adj.append(PackedInt32Array())
		var ids := Vector3i()
		for j: int in 3:
			var p: Vector3 = faces[i + j]
			if not p.is_finite():
				return "Non-finite corner."
			ids[j] = vertices.get_or_add(p, vertices.size())
		for j: int in 3:
			var edge := Vector2i(ids[j], ids[(j + 1) % 3])
			var back := Vector2i(edge.y, edge.x)
			if edge.x == edge.y or edges.has(edge):
				return "Repeated edge at %s." % faces[i + j]
			edges[edge] = face
			if edges.has(back):
				var other: int = edges[back]
				adj[other].append(face)
				adj[face].append(other)
	var seen := PackedByteArray()
	seen.resize(adj.size())
	for start: int in adj.size():
		if seen[start]:
			continue
		var todo: Array[int] = [start]
		var origin: Vector3 = faces[start * 3]
		var volume: float = 0
		while todo:
			var f: int = todo.pop_back()
			if seen[f]:
				continue
			seen[f] = 1
			var k: int = f * 3
			if adj[f].size() != 3:
				return "Open seam at %s." % faces[k]
			for next: int in adj[f]:
				todo.append(next)
			volume += (faces[k] - origin).dot((faces[k + 2] - origin).cross(faces[k + 1] - origin))
		if volume <= 0:
			return "Inward shell at %s." % origin
	return ""
