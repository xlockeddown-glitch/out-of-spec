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


## The pieces that get drawn: the cute look leaves out those on a drawn path.
func _kept(world_seed: int) -> Array[Dictionary]:
	return RoadEdges.pieces(world_seed).filter(func(entry: Dictionary) -> bool:
		return not CuteLook.enabled() or not RoadEdges.corners(entry["kind"], entry["at"], entry["yaw"]).any(DrawnPaths.on_drawn_path.bind(0.3)))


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
		var list: Array[Dictionary] = _kept(world_seed)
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
			# The turned piece's own sides, walked finely: the whole 3 m lane half, no slack.
			var round_it: Array[Vector2] = RoadEdges.corners(list[i]["kind"], list[i]["at"], list[i]["yaw"])
			for side: int in 4:
				for step: int in 21:
					var edge: Vector2 = round_it[side].lerp(round_it[(side + 1) % 4], step / 20.0)
					if BiomeData.road_gap(edge) < RoadEdges.LANE_HALF_M - 0.0001:
						result = "Seed %d piece %d reaches into the lane at %s." % [world_seed, i, edge]
			# The box round the mesh, walked in small steps, so no edge or middle is missed.
			for x: int in 5:
				for z: int in 5:
					var point: Vector2 = foot.position + size * Vector2(x, z) * 0.25
					var gap: float = BiomeData.road_gap(point)
					if gap <= BUFFER_M:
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
			others["pad %s" % id] = LandmarkDressing.footprint(BiomeData.marker(id),
					Vector2.ONE * (BiomeData.PAD_HALF_M + BiomeData.PAD_CLEAR_M))
			for zone: StringName in BiomeData.zones(id):
				var entrance: Variant = BiomeData.entrance_at(id, zone)
				if entrance is Vector2:
					others["entrance %s %s" % [id, zone]] = LandmarkDressing.footprint(entrance, Vector2.ONE * 2.0)
		var landmarks: Array[Dictionary] = [LabQuarterDressing.landmark_footprints(), FrostDressing.landmark_footprints(),
				LandingDressing.landmark_footprints(), BasaltDressing.landmark_footprints(),
				BasaltDressing.landmark_footprints(SurfaceScatter.SMALL_BASALT_LANE), FarmYard.landmark_footprints(),
				RelayArchLandmarks.landmark_footprints(), ColonyRuin.landmark_footprints(), MaybeShed.landmark_footprints(),
				ClaimPatch.landmark_footprints(), GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(),
			QuietHouseDoor.landmark_footprints(), QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints()]
		for i: int in landmarks.size():
			for label: String in landmarks[i]:
				others["landmark %d %s" % [i, label]] = landmarks[i][label]
		var frost: Dictionary[String, Rect2] = FrostDressing.feature_footprints(world_seed)
		for label: String in frost:
			others["frost " + label] = frost[label]
		for vent: Vector2 in BasaltDressing.spots():
			others["vent %s" % vent] = LandmarkDressing.footprint(vent, Vector2.ONE * BasaltDressing.FOOT_RADIUS_M)
		for plant: HillDressing.Placed in HillDressing.plants():
			others["plant %s" % plant.at] = LandmarkDressing.footprint(Vector2(plant.at.x, plant.at.z),
					Vector2.ONE * plant.half_m())
		for prop: Dictionary in SurfaceScatter.props(world_seed):
			others["scatter %s" % prop["at"]] = LandmarkDressing.footprint(Vector2(prop["at"]), Vector2.ONE * 0.2)
		for way: Vector3 in BigScatter.surface_ways_in():
			others["way in %s" % way] = LandmarkDressing.footprint(Vector2(way.x, way.z), Vector2.ONE * 2.0)
		for spot: Vector4 in BiomeData.spots():
			others["built %s" % spot] = LandmarkDressing.footprint(Vector2(spot.x, spot.y), Vector2(spot.z, spot.w))
		for prop: Dictionary in BigScatter.props(world_seed):
			var size: Vector3 = prop["size"]
			others["boulder %s" % prop["at"]] = LandmarkDressing.footprint(prop["at"], Vector2(size.x, size.z) * 0.5)
		var list: Array[Dictionary] = RoadEdges.pieces(world_seed)
		for i: int in list.size():
			for j: int in range(i + 1, list.size()):
				if (list[i]["foot"] as Rect2).intersects(list[j]["foot"]):
					return "Seed %d: the pieces at %s and %s overlap." % [world_seed, list[i]["at"], list[j]["at"]]
		for entry: Dictionary in list:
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


## Slice 251: the slide adds switchbacks; a piece is lost only where a slid one took its room, and each added piece is clear.
func test_bend_slide_only_adds() -> String:
	var lines: Array[Array] = BiomeData.road_lines()
	for world_seed: int in SEEDS:
		var before: Array[Dictionary] = RoadEdges.pieces(world_seed, false)
		var after: Array[Dictionary] = RoadEdges.pieces(world_seed)
		var added: Array[Dictionary] = []
		for entry: Dictionary in after:
			if not before.any(func(old: Dictionary) -> bool: return _same_piece(old, entry)):
				added.append(entry)
		for old: Dictionary in before:
			if after.any(func(entry: Dictionary) -> bool: return _same_piece(old, entry)):
				continue
			# A piece may only be lost where the slid switchback took its room: an endcap of the same bend
			# stands about 3.5 m along the road and 3.7 to 4.7 m aside, so within 6 m of the slid piece.
			if not added.any(func(entry: Dictionary) -> bool: return entry["kind"] == RoadEdges.Kind.SWITCHBACK and (entry["at"] as Vector2).distance_to(old["at"]) <= 6.0):
				return "Seed %d: the piece at %s was lost when the slide was added." % [world_seed, old["at"]]
		for i: int in added.size():
			var slid: Dictionary = added[i]
			var at: Vector2 = slid["at"]
			if slid["kind"] != RoadEdges.Kind.SWITCHBACK or slid["why"] != "bend":
				return "Seed %d: the slide added a piece that is not a bend switchback." % world_seed
			var gap: float = RoadEdges.lane_gap(slid["kind"], at, slid["yaw"])
			if gap < RoadEdges.LANE_HALF_M:
				return "Seed %d: the slid piece at %s is %.2f m from a road." % [world_seed, at, gap]
			for j: int in after.size():
				if not _same_piece(after[j], slid) and (after[j]["at"] as Vector2).distance_to(at) < RoadEdges.PIECE_APART_M:
					return "Seed %d: the slid piece at %s is too near the piece at %s." % [world_seed, at, after[j]["at"]]
			var line: Array = lines[slid["road"]]
			var near_bend: bool = false
			for bend: Vector2 in RoadEdges.bends(line):
				if (slid["on"] as Vector2).distance_to(bend) <= RoadEdges.BEND_SLIDE_M[-1] + 0.001:
					near_bend = true
			if not near_bend or _off_line(slid["on"], line) > 0.001:
				return "Seed %d: the slid piece at %s was not laid from the road within %.1f m of a bend." % [world_seed, at, RoadEdges.BEND_SLIDE_M[-1]]
	return ""


func _same_piece(a: Dictionary, b: Dictionary) -> bool:
	return a["kind"] == b["kind"] and a["at"] == b["at"] and a["road"] == b["road"] and a["yaw"] == b["yaw"]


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
		for road: int in lines.size():
			for bend: Vector2 in RoadEdges.bends(lines[road]):
				if list.any(func(e: Dictionary) -> bool: return e["why"] == "bend" and (e["at"] as Vector2).distance_to(bend) <= 6.0):
					at_bends += 1
				# Slice 251: the switchback itself, of this road, stands within 6 m.
				if not list.any(func(e: Dictionary) -> bool: return e["road"] == road and e["why"] == "bend" and e["kind"] == RoadEdges.Kind.SWITCHBACK and (e["at"] as Vector2).distance_to(bend) <= 6.0):
					return "Seed %d: the bend at %s has no switchback within 6 m." % [world_seed, bend]
		if at_bends < corner_count:
			return "Seed %d: only %d of %d bends are dressed." % [world_seed, at_bends, corner_count]
		var on_slopes: int = 0
		for entry: Dictionary in list:
			var at: Vector2 = entry["at"]
			var line: Array = lines[entry["road"]]
			# Measured here from the raw polyline, not through RoadEdges or road_gap.
			var astray: float = _off_line(entry["on"], line)
			if astray > 0.001:
				return "The piece at %s was laid from %s, %.3f m off its road line." % [at, entry["on"], astray]
			if entry["why"] == "bend":
				if not RoadEdges.bends(line).any(func(bend: Vector2) -> bool: return at.distance_to(bend) <= 7.0):
					return "The bend piece at %s is at no bend." % at
				continue
			on_slopes += 1
			var off: float = at.distance_to(entry["on"])
			if off > RoadEdges.SIDE_M[-1] + 0.001:
				return "The slope piece at %s is %.2f m from where it was laid." % [at, off]
			# Judged where it was laid from, not by whichever leg is nearest at a bend.
			var steep: float = absf(RoadEdges.grade(entry["on"], entry["along"]))
			if steep < RoadEdges.SLOPE - 0.005:
				return "The slope piece at %s is beside ground of grade %.3f." % [at, steep]
		if on_slopes < 10:
			return "Seed %d: only %d pieces on slopes." % [world_seed, on_slopes]
		for kind: RoadEdges.Kind in RoadEdges.MODELS:
			if not list.any(func(e: Dictionary) -> bool: return e["kind"] == kind):
				return "Seed %d never uses %s." % [world_seed, RoadEdges.MODELS[kind]]
	return ""


func _off_line(point: Vector2, line: Array) -> float:
	var best: float = INF
	for i: int in range(line.size() - 1):
		best = minf(best, point.distance_to(Geometry2D.get_closest_point_to_segment(point, line[i], line[i + 1])))
	return best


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


func test_stone_hides_a_piece_alone_and_with_digging() -> String:
	var edges: RoadEdges = _built(7)
	var piece := edges.get_child(0) as Node3D
	var cells: Dictionary[Vector2i, int] = {Terrain.cell_at(RoadEdges.pieces(7)[0]["at"]): 1}
	var none: Dictionary[Vector2i, int] = {}
	var seen: Array[bool] = []
	edges.cover(cells)
	seen.append(piece.visible)
	edges.cover(none)
	seen.append(piece.visible)
	edges.settle(cells)
	edges.cover(cells)
	edges.settle(none)
	seen.append(piece.visible)
	edges.settle(cells)
	edges.cover(none)
	seen.append(piece.visible)
	edges.settle(none)
	seen.append(piece.visible)
	_cleanup()
	var wanted: Array[bool] = [false, true, false, false, true]
	return "" if seen == wanted else "Visibility went %s." % [seen]


func test_a_new_seed_rebuilds_without_leftovers() -> String:
	var kept: int = GameState.world_seed
	var edges: RoadEdges = _built(7)
	var old: Array[Node] = edges.get_children()
	GameState.world_seed = 99
	edges._rebuild_on_seed()
	var list: Array[Dictionary] = _kept(99)
	var result := ""
	if old.any(func(node: Variant) -> bool: return is_instance_valid(node)):
		result = "Old pieces were not freed."
	elif edges.get_child_count() != list.size():
		result = "%d pieces drawn for %d." % [edges.get_child_count(), list.size()]
	else:
		var cells: Dictionary[Vector2i, int] = {Terrain.cell_at(list[0]["at"]): 1}
		var none: Dictionary[Vector2i, int] = {}
		var piece := edges.get_child(0) as Node3D
		edges.cover(cells)
		var covered: bool = not piece.visible
		edges.cover(none)
		edges.settle(cells)
		if not covered or piece.visible:
			result = "A rebuilt piece does not hide."
	GameState.world_seed = kept
	_cleanup()
	return result
