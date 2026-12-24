extends RefCounted

const SIZES := {"Grip": Vector3(0.85, 0.35, 0.85), "Sample": Vector3(0.65, 0.5, 0.65),
	"Hatch": Vector3(1.2, 0.9, 1.4), "Drop": Vector3(0.7, 0.5, 0.7), "Station": Vector3.ONE, "Floater": Vector3.ONE * 0.6}
var _checked: Dictionary = {}


func _geometry(mesh: Mesh, limit: int, rock: bool = false) -> String:
	if not mesh is ArrayMesh or mesh.get_surface_count() == 0:
		return "Missing joined mesh."
	var count: int = MoonKit.triangles(mesh)
	if count < 1 or count > limit:
		return "%d triangles, budget %d." % [count, limit]
	if _checked.has(mesh):
		return ""
	var leaning: int = 0
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i: int in range(0, idx.size(), 3):
			var a: int = idx[i]
			var b: int = idx[i + 1]
			var c: int = idx[i + 2]
			var face: Vector3 = (v[c] - v[a]).cross(v[b] - v[a]).normalized()
			if face.dot(n[a] + n[b] + n[c]) <= 0:
				return "Reversed or empty face at %s, %s, %s." % [v[a], v[b], v[c]]
			if face.abs()[face.abs().max_axis_index()] < cos(deg_to_rad(5)):
				leaning += 1
	if rock and leaning * 2 < count:
		return "Most asteroid faces are axis aligned."
	var turned: String = _inside_out_cloth(mesh) if mesh == MoonProps.canvas() else _inside_out(mesh)
	if turned != "":
		return turned
	_checked[mesh] = true
	return ""


## The winding against places, never against normals: a Contour takes its normals from the winding, so
## they agree with it even inside out. A closed piece must hold its own middle, and an open one (a stone's
## skirt, a dune, a painted stripe) must cover the middle of the mesh's foot.
func _inside_out(mesh: Mesh) -> String:
	var box: AABB = mesh.get_aabb()
	var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var faces: PackedVector3Array = mesh.get_faces()
	var ids: Dictionary = {}
	var spots: Array[Vector3] = []
	var piece: Array[int] = []
	var corner := PackedInt32Array()
	for p: Vector3 in faces:
		var key: Vector3i = Vector3i((p * 20000.0).round())
		if not ids.has(key):
			ids[key] = spots.size()
			piece.append(spots.size())
			spots.append(p)
		corner.append(ids[key])
	for i: int in range(0, corner.size(), 3):
		for next: int in [corner[i + 1], corner[i + 2]]:
			piece[_piece_of(piece, next)] = _piece_of(piece, corner[i])
	var volume: Dictionary = {}  # of each piece, seen from the foot
	for i: int in range(0, corner.size(), 3):
		var id: int = _piece_of(piece, corner[i])
		var way: Vector3 = (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		volume[id] = float(volume.get(id, 0.0)) + way.dot((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0 - foot)
	for id: int in volume:
		if float(volume[id]) <= 0.0:
			return "Inside out piece at %s (volume %.6f)." % [spots[id], volume[id]]
	return ""


## The windbreak's cloth is two sheets back to back, one for each side: whichever side you look from,
## one of them must face you, or you see through the cloth.
func _inside_out_cloth(mesh: Mesh) -> String:
	var faces: PackedVector3Array = mesh.get_faces()
	for side: float in [-1.0, 1.0]:
		for at: Vector2 in [Vector2(-0.8, 0.3), Vector2(-0.4, 0.55), Vector2(0.06, 0.45), Vector2(0.45, 0.2), Vector2(0.7, 0.6)]:
			var seen: bool = false
			for i: int in range(0, faces.size(), 3):
				if (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).z * side > 0.0:
					seen = seen or Geometry3D.ray_intersects_triangle(Vector3(at.x, at.y, side), Vector3(0, 0, -side), faces[i], faces[i + 1], faces[i + 2]) != null
			if not seen:
				return "You see through the cloth at %s from side %d." % [at, side]
	return ""


func _piece_of(piece: Array[int], id: int) -> int:
	while piece[id] != id:
		piece[id] = piece[piece[id]]
		id = piece[id]
	return id


func _top(faces: PackedVector3Array, at: Vector3) -> float:
	var high: float = -INF
	for i: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(at.x, 2, at.z), Vector3.DOWN, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			high = maxf(high, (hit as Vector3).y)
	return high


func test_claim_rocks_fit_and_support_the_beacons() -> String:
	var seen: Dictionary = {}
	for i: int in 40:
		var node := BeltClaim.rock_for(Vector3(i % 5 - 2, 0, 0), i) as MeshInstance3D
		var mesh: Mesh = node.mesh
		var box: AABB = node.mesh.get_aabb()
		var turn: Basis = node.basis.inverse()
		var size: Vector3 = node.scale * box.size
		node.free()
		if size.distance_to(BeltClaim.ROCK_SIZE) > 0.001 or box.get_center().length() > 0.001 or box.size.distance_to(BeltClaim.ROCK_SIZE) > 0.001:
			return "Asteroid off size or center at seed %d (%s)." % [i, size]
		var problem: String = _geometry(mesh, 1400, true)
		if problem != "":
			return problem
		seen[mesh] = true
		var faces: PackedVector3Array = mesh.get_faces()
		for point: Vector3 in [BeltClaim.BEACON_OFFSET, BeltClaim.WAY_UP_OFFSET, Vector3.RIGHT * 1.3, Vector3.LEFT * 1.3]:
			if absf(_top(faces, turn * point) - box.end.y) > 0.06:
				return "Low crown under %s at seed %d." % [point, i]
	return "" if seen.size() >= 4 and seen.size() < 40 else "Expected at least four shared rocks."


func test_claim_targets_fill_their_boxes() -> String:
	var seen: Dictionary = {}
	for part: String in SIZES:
		var size: Vector3 = SIZES[part]
		var color: Color = BeltClaim.GRIP_COLOUR if part == "Grip" else BeltClaim.SAMPLE_COLOUR if part in ["Sample", "Floater"] else BeltClaim.HATCH_COLOUR
		var node := BeltClaim.target_model(part, size, color) as MeshInstance3D
		var box: AABB = node.transform * node.get_aabb()
		var err: String = _geometry(node.mesh, 900)
		seen[node.mesh] = true
		node.free()
		if err != "" or box.position.distance_to(-size / 2) > 0.1 or box.end.distance_to(size / 2) > 0.1:
			return "%s %s %s" % [part, box, err]
	return "" if seen.size() == 6 else "Two different targets use the same mesh."


func _art(node: Node) -> String:
	if node is CollisionObject3D:
		return "Collision under the drawing at %s." % node.name
	if node is MeshInstance3D and node.visible and node.mesh != null:
		if node.mesh is BoxMesh or node.mesh is CylinderMesh or node.mesh is PrismMesh:
			return "Bare primitive at %s." % node.name
	for child: Node in node.get_children():
		var err: String = _art(child)
		if err != "":
			return err
	return ""


func _open(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	return node


func test_scatter_repeats_and_meets_the_ground() -> String:
	for path: String in [SceneSwitcher.PHOBOS_SCENE, SceneSwitcher.DEIMOS_SCENE]:
		var a: Node = _open(path)
		var b: Node = _open(path)
		var err: String = _scatter(a, b)
		a.free()
		b.free()
		if err != "":
			return "%s %s" % [path, err]
	return ""


func _scatter(a: Node3D, b: Node3D) -> String:
	var ground := MoonProps.Relief.new(a)
	var group: Node = a.get_node("RegolithScatter")
	var other: Node = b.get_node("RegolithScatter")
	var err: String = _art(group)
	if err == "" and a.has_node("CampDressing"):
		err = _art(a.get_node("CampDressing"))
	if err != "":
		return err
	var kinds: Dictionary = {}
	var drifts: int = 0
	if group.get_child_count() != other.get_child_count():
		return "Scatter count changed."
	for item: Node in group.get_children():
		var drift: bool = item.name.begins_with("Drift")
		var peer: Node = other.get_child(item.get_index())
		if drift and (item is MeshInstance3D or item.get_child_count() != 1 or not item.get_child(0) is MeshInstance3D):
			return "Trail cannot lift %s." % item.name
		var m: MeshInstance3D = item.get_child(0) if drift else item
		var copy: MeshInstance3D = peer.get_child(0) if drift else peer
		if not m.global_transform.is_equal_approx(copy.global_transform) or m.mesh != copy.mesh:
			return "Scatter moved or rebuilt at %s." % m.position
		err = _geometry(m.mesh, 200 if drift else 260)
		if err != "":
			return "%s %s" % [item.name, err]
		if drift:
			drifts += 1
		else:
			kinds[m.mesh] = true
		var lowest: float = INF
		for p: Vector3 in m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var at: Vector3 = m.global_transform * p
			var gap: float = at.y - ground.height(at)
			lowest = minf(lowest, gap)
			if p.y < 0.001 and (absf(gap) > 0.02 if drift else gap > 0.001):
				return "Loose rim at %s, gap %.4f meters." % [at, gap]
		if lowest > 0.001:
			return "Floating scatter at %s." % m.position
	return "" if kinds.size() >= 5 and kinds.size() <= 7 and drifts > 0 else "Missing scatter variation."


## Before the stones had a shape of their own they were blocks at least 0.16 m high standing on the deck,
## so the trail walked round every one. How deep a stone is sunk depends on the farm's own craters.
func test_the_trail_walks_round_every_stone() -> String:
	var held: int = GameState.world_seed
	var err: String = ""
	for world_seed: int in [0, 99]:
		GameState.world_seed = world_seed
		for path: String in [SceneSwitcher.PHOBOS_SCENE, SceneSwitcher.DEIMOS_SCENE]:
			var hub := _open(path) as Node3D
			var found: Dictionary = ZoneTrailsOpen.survey(hub, Shuttle.PHOBOS if path == SceneSwitcher.PHOBOS_SCENE else Shuttle.DEIMOS)
			var stones: int = 0
			for item: Node in hub.get_node("RegolithScatter").get_children():
				var drift: bool = item.name.begins_with("Drift")
				var m: MeshInstance3D = item.get_child(0) if drift else item
				var box: AABB = m.transform * m.mesh.get_aabb()
				var rect := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
				stones += 0 if drift else 1
				if (found["blocks"] as Array).has(rect) == drift:
					err = "%s seed %d: the trail reads %s wrong, its top is at %.3f." % [path, world_seed, item.name, box.end.y]
			if stones < 10:
				err = "%s: only %d stones." % [path, stones]
			hub.free()
	GameState.world_seed = held
	return err


## The ground the trail reads round the Deimos camp is the trampled patch itself: not its pebbles, and
## not the bare corners of the square round it.
func test_the_trail_lies_on_the_camp_patch() -> String:
	var hub := _open(SceneSwitcher.DEIMOS_SCENE) as Node3D
	var camp: Vector3 = Camp.position(Shuttle.DEIMOS)
	var flats: Array = ZoneTrailsOpen.survey(hub, Shuttle.DEIMOS)["flats"]
	var err: String = ""
	var on_patch: int = 0
	for x: int in range(-18, 19):
		for z: int in range(-18, 19):
			var off := Vector2(x, z) * 0.25
			var ground: float = ZoneTrailsOpen.height_at(flats, Vector2(camp.x, camp.z) + off)
			on_patch += 1 if ground > 0.0 else 0
			if ground > 0.02 or ground > 0.0 and off.length() > 3.6 or ground <= 0.0 and off.length() < 2.7:
				err = "The trail's ground is %.3f high at %s from the camp." % [ground, off]
	var near: int = 0
	for dash: Transform3D in hub.get_node("ZoneTrail").get_meta(ZoneTrail.PLACED_META):
		var off: Vector3 = dash.origin - camp
		if maxf(absf(off.x), absf(off.z)) < 4.5:
			near += 1
			if off.y > ZoneTrail.HEIGHT_M + 0.02:
				err = "A dash floats at %s from the camp." % off
	hub.free()
	if err == "" and (on_patch < 200 or near == 0):
		err = "Nothing to check: %d points on the patch, %d dashes." % [on_patch, near]
	return err


func test_pool_water_is_recessed_all_around() -> String:
	var pool: Mesh = CrawlMarks.pool()
	var err: String = _geometry(pool, 900)
	if err != "":
		return err
	var faces: PackedVector3Array = pool.get_faces()
	for i: int in 48:
		var way := Vector3(cos(TAU * i / 48), 0, sin(TAU * i / 48))
		var rim: float = _top(faces, way * 0.67)
		for r: float in [0.04, 0.18, 0.35, 0.45, 0.53]:
			var water: float = _top(faces, way * r)
			if water <= 0.01 or rim < 0.06 or rim > 0.12 or water >= rim:
				return "Water %.3f, rim %.3f at %d." % [water, rim, i]
	return _bounds(pool, 1.6, 0.12)


func _bounds(mesh: Mesh, across: float, high: float) -> String:
	var box: AABB = mesh.get_aabb()
	if maxf(box.size.x, box.size.z) > across + 0.001 or box.size.y > high + 0.001 or box.position.y > 0.001 or box.position.y < -0.041:
		return "Out of bounds %s." % box
	return ""


func test_crawl_hatch_and_deposits() -> String:
	for kind: String in ["hatch", "ore", "crystal", "ice"]:
		var hatch: bool = kind == "hatch"
		var mesh: Mesh = CrawlMarks.hatch() if hatch else CrawlMarks.ore(kind)
		var err: String = _geometry(mesh, 1200 if hatch else 700)
		if err == "":
			err = _bounds(mesh, 1.6 if hatch else 0.9, 0.12 if hatch else 0.8)
		if err != "":
			return "%s %s" % [kind, err]
	return ""


## Match by place, including the shape's own transform. Unnamed click nodes are common.
func _boxes(root: Node3D, expected: Array) -> String:
	for node: Node in root.find_children("*", "Area3D", true, false):
		if not node is Clickable:
			continue
		var shapes: Array[Node] = node.find_children("*", "CollisionShape3D", true, false)
		if shapes.size() != 1 or not (shapes[0] as CollisionShape3D).shape is BoxShape3D:
			return "Changed click shape on %s." % node.name
		var shape := shapes[0] as CollisionShape3D
		var xf: Transform3D = root.global_transform.affine_inverse() * shape.global_transform
		var found: bool = false
		for pair: Array in expected:
			if xf.is_equal_approx(Transform3D(Basis.IDENTITY, pair[0])) and (shape.shape as BoxShape3D).size.is_equal_approx(pair[1]):
				expected.erase(pair)
				found = true
				break
		if not found:
			return "Unexpected click %s at %s." % [node.name, xf.origin]
	return "" if expected.is_empty() else "Missing clicks %s." % [expected]


## Both feet of a stand sit in the crown of the rock it leans over.
func _stands(claim: Node) -> String:
	var rocks: Array[Node] = claim.get_children().filter(func(n: Node) -> bool:
		return n is MeshInstance3D and n.mesh.get_aabb().size.distance_to(BeltClaim.ROCK_SIZE) < 0.001)
	var seen: int = 0
	for item: Node in claim.get_children():
		var stand := item.get_node_or_null("Stand") as MeshInstance3D
		if stand == null:
			continue
		seen += 1
		var err: String = _geometry(stand.mesh, 500)
		if err != "":
			return "Stand: " + err
		for side: float in [-1.0, 1.0]:
			var foot := Vector3.INF
			for p: Vector3 in stand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if p.z * side > 0 and p.y < foot.y:
					foot = p
			var at: Vector3 = stand.global_transform * foot
			var top: float = -INF
			for rock: MeshInstance3D in rocks:
				top = maxf(top, rock.global_position.y + _top(rock.mesh.get_faces(), rock.global_transform.affine_inverse() * at))
			if at.y > top or at.y < top - 0.15:
				return "A stand's foot at %s misses the rock's top at %.3f." % [at, top]
	return "" if seen >= 4 else "Only %d stands." % seen


func test_claim_clicks() -> String:
	var held: int = BeltClaim.local_depth
	BeltClaim.local_depth = BeltHazards.STATION_DEPTH
	var scene := _open(BeltClaim.SCENE_PATH) as BeltClaim
	var holds: Array[Vector3] = scene.drift.holds
	var boxes: Array = [[holds[0] + Vector3(-1.8, 0.45, 0), SIZES.Drop], [holds[-1] + Vector3(-1.8, 0.45, 0), SIZES.Station]]
	for at: Vector3 in holds:
		boxes.append([at, SIZES.Grip])
	for at: Vector3 in [holds[0], holds[-1]]:
		boxes.append([at + Vector3(1.8, 0.45, 0), SIZES.Hatch])
	for find: Dictionary in BeltDepth.layout(GameState.world_seed, BeltClaim.local_depth, scene._day).finds:
		boxes.append([holds[find.hold] + Vector3(1.3, 0.25, 0), SIZES.Sample])
	for entry: Dictionary in GameState.floaters_now():
		if int(entry.depth) == BeltClaim.local_depth:
			boxes.append([BeltHazards.position_of(entry), SIZES.Floater])
	var err: String = _boxes(scene._claim, boxes)
	for item: Node in scene._claim.get_children():
		if item is Clickable:
			for child: Node in item.get_children():
				if err == "":
					err = _art(child)
		elif item is MeshInstance3D and err == "":
			err = _art(item)
	if err == "":
		err = _stands(scene._claim)
	scene.free()
	BeltClaim.local_depth = held
	return err


## The upper ends of a stand's legs and braces end inside the target they carry.
func test_stands_do_not_poke_out_of_their_targets() -> String:
	for part: String in BeltClaim.STANDS:
		var how: Vector3 = BeltClaim.STANDS[part]
		var stand: ArrayMesh = BeltLook.stand(how.x, how.y, how.z, BeltClaim.HATCH_COLOUR)
		var faces: PackedVector3Array = BeltLook.target(part, SIZES[part], BeltClaim.HATCH_COLOUR).get_faces()
		var high: float = stand.get_aabb().end.y
		var ends: int = 0
		for p: Vector3 in stand.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if p.y < high - 0.08 or p.y < SIZES[part].y * -0.5:
				continue
			ends += 1
			var middle := Vector3(0, p.y, 0)
			var way: Vector3 = (p - middle).normalized()
			var edge: float = 0.0
			for i: int in range(0, faces.size(), 3):
				var hit: Variant = Geometry3D.ray_intersects_triangle(middle + way * 3.0, -way, faces[i], faces[i + 1], faces[i + 2])
				if hit != null:
					edge = maxf(edge, middle.distance_to(hit))
			if middle.distance_to(p) > edge:
				return "%s: the stand sticks out %.3f m at %s." % [part, middle.distance_to(p) - edge, p]
		if ends < 12:
			return "%s: only %d points at the stand's top." % [part, ends]
	return ""


func test_deck_clicks_and_drawings() -> String:
	var p := _open(PhobosDeep.SCENE_PATH) as PhobosDeep
	var d := _open(DeimosDeep.SCENE_PATH) as DeimosDeep
	var hatch := Vector3(2.2, 2.6, 2.2)
	var phobos: Array = [[PhobosDepth.cell_to_world(PhobosDepth.HATCH_CELL) + Vector3.UP * 1.2, hatch],
		[PhobosDepth.cell_to_world(PhobosDepth.WIPE_CELL) + Vector3.UP * 0.8, Vector3(1.6, 1.6, 1.2)],
		[PhobosDepth.cell_to_world(PhobosDepth.LIFT_DOWN_CELL) + Vector3.UP * 0.8, Vector3(2.2, 1.6, 2.2)]]
	var door := Vector3(0.45, PhobosDepth.WALL_HEIGHT_M, PhobosDepth.CELL_M)
	phobos.append([PhobosDepth.cell_to_world(LarderWing.BULKHEAD) + Vector3.UP * door.y / 2, door])
	for cell: Vector2i in [LarderWing.DOCK, LarderWing.RELEASE] + LarderWing.BEDS.values():
		phobos.append([PhobosDepth.cell_to_world(cell) + Vector3.UP * 0.6, Vector3(1.8, 1.2, 1.6)])
	for find: Dictionary in p.layout_data.finds:
		phobos.append([PhobosDepth.cell_to_world(find.cell) + Vector3.UP * 0.55, Vector3(1.2, 1.1, 1.2)])
	var deimos: Array = [[DeimosDepth.cell_to_world(DeimosDepth.HATCH_CELL) + Vector3.UP * 1.2, hatch],
		[DeimosDepth.cell_to_world(DeimosDepth.WIPE_CELL) + Vector3.UP * 0.8, Vector3(1.6, 1.6, 1.4)]]
	for crate: Dictionary in d.layout_data.crates:
		deimos.append([DeimosDepth.cell_to_world(crate.cell) + Vector3.UP * 0.55, Vector3(1.4, 1.1, 1.3)])
	var err: String = _boxes(p._deck_root, phobos)
	if err == "":
		err = _boxes(d._deck_root, deimos)
	for prop: Node in p.find_nodes + [d._deck_root.get_node("HatchUpProp"), d._deck_root.get_node("WipeStopProp")]:
		if err == "":
			err = _art(prop)
	p.free()
	d.free()
	return err


func test_crawl_clicks_and_drawings() -> String:
	var held: String = WalkAreaScene.area_id
	WalkAreaScene.area_id = MineCrawl.ID
	var scene := _open(WalkAreaScene.SCENE_PATH) as WalkAreaScene
	var area: WalkArea = scene.area
	var size := Vector3(1.6, 2, 1.6)
	var boxes: Array = [[area.cell_to_world(area.hatch_cell) + Vector3.UP, size]]
	for piece: Dictionary in area.nodes + area.levers + area.caches + area.fishing_spots:
		boxes.append([area.cell_to_world(piece.cell) + Vector3.UP, size])
	var err: String = _boxes(scene._root, boxes)
	for title: String in ["WayOut", "Pool*"]:
		var marks: Array[Node] = scene._root.find_children(title, "MeshInstance3D", true, false)
		if marks.is_empty() and err == "":
			err = "Missing %s." % title
		for m: MeshInstance3D in marks:
			if err == "":
				err = _art(m)
	var turns: Array[int] = []
	for piece: Dictionary in area.nodes:
		if err != "":
			break
		var click: Clickable = scene.deposit_clicks[piece.id]
		var mark := click.get_node_or_null("Deposit") as MeshInstance3D
		if mark == null or mark.mesh != CrawlMarks.ore(piece.kind):
			err = "Missing shared deposit at %s." % piece.cell
			break
		err = _art(mark)
		var foot: float = (mark.global_transform * mark.get_aabb()).position.y
		if foot > 0.001 or foot < -0.041:
			err = "Deposit off the ground at %s." % piece.cell
		var degrees: int = roundi(mark.rotation_degrees.y)
		if not turns.has(degrees):
			turns.append(degrees)
	if err == "" and (turns.size() < 2 or turns.size() > 3):
		err = "Expected two or three deposit turns."
	scene.free()
	WalkAreaScene.area_id = held
	return err


func test_prop_winding_and_sharing() -> String:
	var meshes: Array[Mesh] = [MoonProps.camp_patch(), MoonProps.canvas(), MoonProps.stake(), MoonProps.cache_mat(),
		MoonProps.find_case(true), MoonProps.find_case(false), MoonProps.ladder_hatch(), MoonProps.wipe_stop()]
	for i: int in 6:
		meshes.append(MoonProps.stone(i, MoonLook.DEIMOS_BOULDER, MoonLook.DEIMOS_RIM))
	for m: Mesh in meshes:
		var err: String = _geometry(m, 15000)
		if err != "":
			return "Prop %s %s" % [m.get_aabb(), err]
	return "" if MoonProps.camp_patch() == meshes[0] else "Rebuilt the camp patch."
