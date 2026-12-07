extends RefCounted
## Slice 212: road edge dressing. Posts and curbs from the terrace pieces at the roads' bends
## and slopes, outside the lanes by their real drawn meshes, off everything else, the same
## on every PC for a seed.

const SEEDS: Array[int] = [0, 7, 99, 424242]
## The road's half strip and the dash buffer.
const BUFFER_M: float = BiomeData.ROAD_HALF_M + 0.7

var _nodes: Array[Node] = []


func _built(world_seed: int) -> RoadEdges:
	var edges := RoadEdges.new()
	var none: Dictionary[Vector2i, int] = {}
	edges.build(world_seed, none)
	_nodes.append(edges)
	return edges


func _cleanup() -> void:
	for node: Node in _nodes:
		node.free()
	_nodes.clear()


## Every drawn mesh's corners of `node`, on the ground plane, from the transforms down to it.
func _drawn(node: Node3D, pose: Transform3D, out: Array[Vector2]) -> void:
	var here: Transform3D = pose * node.transform
	if node is MeshInstance3D:
		var box: AABB = (node as MeshInstance3D).mesh.get_aabb()
		for i: int in 8:
			var corner: Vector3 = here * box.get_endpoint(i)
			out.append(Vector2(corner.x, corner.z))
	for child: Node in node.get_children():
		if child is Node3D:
			_drawn(child, here, out)


func _bounds(points: Array[Vector2]) -> Rect2:
	var out := Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		out = out.expand(point)
	return out


func test_the_drawn_meshes_leave_the_lanes_clear() -> String:
	var result := ""
	for world_seed: int in SEEDS:
		var edges: RoadEdges = _built(world_seed)
		var list: Array[Dictionary] = RoadEdges.pieces(world_seed)
		if edges.get_child_count() != list.size() or list.size() < 20:
			result = "Seed %d drew %d pieces of %d." % [world_seed, edges.get_child_count(), list.size()]
			break
		for i: int in list.size():
			var points: Array[Vector2] = []
			_drawn(edges.get_child(i) as Node3D, Transform3D.IDENTITY, points)
			if points.is_empty():
				result = "Piece %d has no mesh." % i
				break
			var foot: Rect2 = _bounds(points)
			var size: Vector2 = foot.size
			if size.x < 0.3 or size.y < 0.3 or size.x > 1.3 or size.y > 1.3:
				result = "Piece %d is %s across." % [i, size]
			if not (list[i]["foot"] as Rect2).grow(0.02).encloses(foot):
				result = "Piece %d is drawn at %s, outside its footprint %s." % [i, foot, list[i]["foot"]]
			# The box round the mesh, walked in small steps, so no edge or middle is missed.
			for x: int in 5:
				for z: int in 5:
					var point: Vector2 = foot.position + size * Vector2(x, z) * 0.25
					var gap: float = BiomeData.road_gap(point)
					if gap <= BUFFER_M or gap < RoadEdges.LANE_HALF_M - 0.02:
						result = "Seed %d piece %d is %.2f m from a road line." % [world_seed, i, gap]
					if BiomeData.is_road_cell(Terrain.cell_at(point)):
						result = "Seed %d piece %d is on a road cell." % [world_seed, i]
			if not result.is_empty():
				break
		if not result.is_empty():
			break
	_cleanup()
	return result


func test_pieces_keep_off_pads_lamps_signs_doors_and_props() -> String:
	for world_seed: int in SEEDS:
		var others: Dictionary[String, Rect2] = {}
		for id: StringName in RoadLamps.lamp_ids():
			for lamp: Vector2 in RoadLamps.spots(id):
				others["lamp %s" % lamp] = LandmarkDressing.footprint(lamp, Vector2.ONE * RoadLamps.HEAD_SIZE_M * 0.5)
		for entry: Dictionary in ExitSignposts.signs():
			others["sign %s" % entry["id"]] = LandmarkDressing.footprint(entry["at"], Vector2.ONE * ExitSignposts.FOOTPRINT_HALF_M)
		for id: StringName in BiomeData.ids():
			others["pad %s" % id] = LandmarkDressing.footprint(BiomeData.marker(id), Vector2.ONE * BiomeData.PAD_HALF_M)
		for way: Vector3 in BigScatter.surface_ways_in():
			others["way in %s" % way] = LandmarkDressing.footprint(Vector2(way.x, way.z), Vector2.ONE * 2.0)
		for spot: Vector4 in BiomeData.spots():
			others["built %s" % spot] = LandmarkDressing.footprint(Vector2(spot.x, spot.y), Vector2(spot.z, spot.w))
		for prop: Dictionary in BigScatter.props(world_seed):
			var size: Vector3 = prop["size"]
			others["boulder %s" % prop["at"]] = LandmarkDressing.footprint(prop["at"], Vector2(size.x, size.z) * 0.5)
		for entry: Dictionary in RoadEdges.pieces(world_seed):
			for label: String in others:
				if (entry["foot"] as Rect2).intersects(others[label]):
					return "Seed %d: the piece at %s is on %s." % [world_seed, entry["at"], label]
	return ""


## No collision, so the layout sweep's routes and lanes are as before.
func test_pieces_have_no_collision() -> String:
	var edges: RoadEdges = _built(7)
	var found: int = edges.find_children("*", "CollisionObject3D", true, false).size()
	var shapes: int = edges.find_children("*", "CollisionShape3D", true, false).size()
	_cleanup()
	return "" if found + shapes == 0 else "The edges have %d bodies and %d shapes." % [found, shapes]


func test_pieces_stand_at_bends_and_slopes_only() -> String:
	var lines: Array[Array] = BiomeData.road_lines()
	var corner_count: int = 0
	for line: Array in lines:
		corner_count += RoadEdges.bends(line).size()
	if corner_count < 4:
		return "Only %d bends were found in the roads." % corner_count
	for world_seed: int in SEEDS:
		var list: Array[Dictionary] = RoadEdges.pieces(world_seed)
		var at_bends: int = 0
		for line: Array in lines:
			for bend: Vector2 in RoadEdges.bends(line):
				if list.any(func(e: Dictionary) -> bool: return e["why"] == "bend" and (e["at"] as Vector2).distance_to(bend) <= 6.0):
					at_bends += 1
		if at_bends < corner_count - 1:
			return "Seed %d: only %d of %d bends are dressed." % [world_seed, at_bends, corner_count]
		var on_slopes: int = 0
		for entry: Dictionary in list:
			var at: Vector2 = entry["at"]
			var line: Array = lines[entry["road"]]
			if entry["why"] == "bend":
				if not RoadEdges.bends(line).any(func(bend: Vector2) -> bool: return at.distance_to(bend) <= 7.0):
					return "The bend piece at %s is at no bend." % at
				continue
			on_slopes += 1
			var best: float = INF
			var steep: float = 0.0
			for i: int in range(line.size() - 1):
				var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])
				if at.distance_to(near) < best:
					best = at.distance_to(near)
					steep = absf(RoadEdges.grade(near, ((line[i + 1] as Vector2) - (line[i] as Vector2)).normalized()))
			if steep < RoadEdges.SLOPE - 0.005:
				return "The slope piece at %s is beside ground of grade %.3f." % [at, steep]
		if on_slopes < 10:
			return "Seed %d: only %d pieces on slopes." % [world_seed, on_slopes]
		for kind: RoadEdges.Kind in RoadEdges.MODELS:
			if not list.any(func(e: Dictionary) -> bool: return e["kind"] == kind):
				return "Seed %d never uses %s." % [world_seed, RoadEdges.MODELS[kind]]
	return ""


func test_the_same_seed_gives_the_same_pieces() -> String:
	var different: int = 0
	var first: String = str(RoadEdges.pieces(SEEDS[0]))
	for world_seed: int in SEEDS:
		var before: String = str(RoadEdges.pieces(world_seed))
		var other: String = str(RoadEdges.pieces(world_seed + 1))
		if str(RoadEdges.pieces(world_seed)) != before:
			return "Seed %d changed after another seed was laid." % world_seed
		if before != first or other != first:
			different += 1
	return "" if different > 0 else "No seed changes the layout."


func test_digging_hides_a_piece_and_filling_brings_it_back() -> String:
	var edges: RoadEdges = _built(7)
	var entry: Dictionary = RoadEdges.pieces(7)[0]
	var dug: Dictionary[Vector2i, int] = {Terrain.cell_at(entry["at"]): 1}
	edges.settle(dug)
	var hidden: bool = not (edges.get_child(0) as Node3D).visible
	var none: Dictionary[Vector2i, int] = {}
	edges.settle(none)
	var back: bool = (edges.get_child(0) as Node3D).visible
	_cleanup()
	return "" if hidden and back else "Hidden %s, back %s." % [hidden, back]
