extends RefCounted
## Slice 1255: cable poles, signs, vending machines and benches along the roads. They are only for
## looks, so they keep out of everybody's way and give way to whatever a player does.

const Ground := preload("res://tests/test_groundfall_ui.gd")
const SEEDS: Array[int] = [357, 7]
const SQUARE := Vector2(6, 32)
## From a road's middle to the nearest edge of a piece, and from a person's round or a footpath.
const ROAD_M: float = 3.0
const WALK_M: float = 1.0


func _built(world_seed: int) -> StreetKit:
	var kit := StreetKit.new()
	kit.build(world_seed)
	return kit


## How far the nearest edge of `box` is from a line.
func _off(box: Rect2, line: Array) -> float:
	var near: float = INF
	for i: int in line.size() - 1:
		var steps: int = ceili((line[i] as Vector2).distance_to(line[i + 1]) * 4.0)
		for k: int in steps + 1:
			var at: Vector2 = (line[i] as Vector2).lerp(line[i + 1], float(k) / maxi(steps, 1))
			near = minf(near, at.distance_to(at.clamp(box.position, box.end)))
	return near


func test_rows_leave_roads_paths_and_rounds_clear() -> String:
	var walks: Array = DrawnPaths.FootPaths.lines().values()
	for who: Dictionary in DataManager.get_value(&"npc_rounds", "characters", []):
		var line: Array[Vector2] = []
		for point: Array in who["route"]:
			if point[0] == "farm":
				line.append(Vector2(point[1], point[2]))
		if not line.is_empty():
			line.append(line[0])
			walks.append(line)
	if walks.size() < 4:
		return "Only %d footpaths and rounds were found." % walks.size()
	for row: Dictionary in StreetKit.rows():
		var foot: Rect2 = StreetKit.footprint(row)
		for line: Array in BiomeData.road_lines():
			if _off(foot, line) < ROAD_M:
				return "%s at %s is %.2f m from a road's middle." % [row["kind"], row["at"], _off(foot, line)]
		for line: Array in walks:
			if _off(foot, line) < WALK_M:
				return "%s at %s is %.2f m from where people walk." % [row["kind"], row["at"], _off(foot, line)]
		for cell: Vector2i in StreetKit.cells(foot):
			if BiomeData.is_road_cell(cell) or BiomeMarkers.is_blocked_cell(cell) or Structures.Lots.cells().has(cell):
				return "%s at %s stands on a road, a marker or a lot." % [row["kind"], row["at"]]
	return ""


func test_rows_keep_off_doors_signs_lamps_and_finds() -> String:
	var rows: Array[Dictionary] = StreetKit.rows()
	for row: Dictionary in rows:
		var foot: Rect2 = StreetKit.footprint(row)
		for box: Rect2 in DrawnPosts._solid_boxes():
			if box.intersects(foot):
				return "%s at %s stands in something solid at %s." % [row["kind"], row["at"], box]
		for door: Dictionary in DrawnPaths.aprons():
			if DrawnPosts._in_front(row["at"], door["at"], door["out"], door["half"] + 0.5, DrawnPosts.DOOR_FRONT_M):
				return "%s at %s stands in front of a door." % [row["kind"], row["at"]]
		for other: Dictionary in rows:
			if other != row and StreetKit.footprint(other).intersects(foot):
				return "%s at %s stands in another piece." % [row["kind"], row["at"]]
	var was: int = GameState.world_seed
	var problem := ""
	for world_seed: int in SEEDS:
		GameState.world_seed = world_seed
		SurfaceScatter.reset()
		EnvScatter.reset()
		var ground := FarmBorders.open_ground(world_seed)
		for row: Dictionary in StreetKit.standing(world_seed):
			for cell: Vector2i in StreetKit.cells(StreetKit.footprint(row)):
				if ground.is_free(row["at"], 0.25, {cell: true} as Dictionary[Vector2i, bool]):
					problem = "With seed %d a find could lie under the %s at %s." % [world_seed, row["kind"], row["at"]]
	GameState.world_seed = was
	SurfaceScatter.reset()
	EnvScatter.reset()
	return problem


func test_the_kit_thins_out_away_from_the_square() -> String:
	var rings: Array[int] = [0, 0, 0]
	for row: Dictionary in StreetKit.rows():
		var far: float = (row["at"] as Vector2).distance_to(SQUARE)
		rings[0 if far < 20.0 else 1 if far < 45.0 else 2] += 1
	var thick: Array[float] = [rings[0] / 400.0, rings[1] / 1625.0, rings[2] / 12375.0]
	if thick[0] < thick[1] * 1.5 or thick[1] < thick[2] * 1.5:
		return "Pieces in the three rings: %s." % [rings]
	return ""


func test_the_same_seed_gives_the_same_street_and_no_bodies() -> String:
	var a: StreetKit = _built(7)
	var b: StreetKit = _built(7)
	var problem := ""
	if str(a.placed) != str(b.placed) or str(a.spans) != str(b.spans):
		problem = "Two builds with one seed differ."
	elif a.placed.size() < StreetKit.rows().size() * 0.7:
		problem = "Only %d of %d rows are left with seed 7." % [a.placed.size(), StreetKit.rows().size()]
	elif not a.find_children("*", "CollisionObject3D", true, false).is_empty():
		problem = "The kit has a body."
	elif a.get_child_count() > 14:
		problem = "The kit takes %d draws." % a.get_child_count()
	for child: Node in a.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh.get_surface_count() != 1:
			problem = "A part of the map has more than one surface."
	a.free()
	b.free()
	return problem


func test_cables_hang_above_everybody() -> String:
	var kit: StreetKit = _built(7)
	var none: Dictionary[Vector2i, int] = {}
	var heights: Dictionary[Vector2i, float] = {}
	var problem := "" if kit.spans.size() > 15 else "Only %d spans." % kit.spans.size()
	for span: Dictionary in kit.spans:
		for line: Dictionary in kit.cables(span):
			for k: int in 21:
				var at: Vector3 = StreetKit.cable_point(line["from"], line["to"], line["sag"], k / 20.0)
				var over: float = at.y - RoadSurface.ground_m(Vector2(at.x, at.z), none, heights)
				if over < 2.5:
					problem = "A cable hangs %.2f m over the ground at %s." % [over, at]
	kit.free()
	return problem


func test_digging_and_building_take_a_piece_away() -> String:
	var dug: Dictionary = GameState.dug.duplicate()
	var built: Dictionary = GameState.structures.duplicate()
	GameState.dug.clear()
	GameState.structures.clear()
	var kit: StreetKit = _built(7)
	var span: Dictionary = kit.spans[0]
	var pole: int = span["from"]
	var cell: Vector2i = Terrain.cell_at(kit.placed[pole]["at"])
	var seen: Array[bool] = [kit.shown[pole], kit.shown_spans[0]]
	GameState.dug[cell] = 1
	kit._refresh()
	seen.append_array([not kit.shown[pole], not kit.shown_spans[0]])
	GameState.dug.clear()
	kit._refresh()
	seen.append_array([kit.shown[pole], kit.shown_spans[0]])
	# A building under the cables, away from both poles.
	var middle: Vector2 = ((kit.placed[pole]["at"] as Vector2) + kit.placed[span["to"]]["at"]) * 0.5
	GameState.structures[Terrain.cell_at(middle)] = {"kind": "fence", "rot": 0}
	kit._refresh()
	seen.append_array([kit.shown[pole], not kit.shown_spans[0]])
	kit.free()
	GameState.dug.assign(dug)
	GameState.structures.assign(built)
	return "" if seen.all(func(ok: bool) -> bool: return ok) else "Shown, dug, filled, built over: %s." % [seen]


func test_nothing_in_the_farm_stands_in_a_piece() -> String:
	return await Ground.new()._on_the_farm(_in_the_farm)


func _in_the_farm(_world: RefCounted, farm: Node) -> String:
	var root: Node = farm.find_child("World", true, false)
	var kit := root.find_child("StreetKit", true, false) as StreetKit
	if kit == null:
		return "The farm has no street kit."
	for node: Node in root.find_children("*", "CollisionShape3D", true, false):
		var shape := node as CollisionShape3D
		if shape.shape == null or shape.shape is ConcavePolygonShape3D or shape.shape is HeightMapShape3D:
			continue
		var box: AABB = shape.global_transform * shape.shape.get_debug_mesh().get_aabb()
		if box.size.x > 40.0:
			continue
		for k: int in kit.placed.size():
			if kit.shown[k] and StreetKit.footprint(kit.placed[k]).intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)):
				return "%s at %s stands in %s." % [kit.placed[k]["kind"], kit.placed[k]["at"], root.get_path_to(shape)]
	return ""


## Slice 1260: the lanes round the square.
func test_every_kind_has_a_model_and_shares_one_material() -> String:
	var used: Dictionary[StringName, bool] = {}
	for row: Dictionary in StreetKit.rows():
		used[row["kind"]] = true
		if StreetKit.look(row).verts.is_empty():
			return "The %s at %s draws nothing." % [row["kind"], row["at"]]
		# The model stays over its own footprint, apart from what hangs higher than a head.
		var foot: Rect2 = StreetKit.footprint(row).grow(0.1)
		var pose := Transform3D(Basis(Vector3.UP, row["turn"]), Vector3(row["at"].x, 0, row["at"].y))
		for vert: Vector3 in StreetKit.look(row).verts:
			var at: Vector3 = pose * vert
			if at.y < 0.7 and not foot.has_point(Vector2(at.x, at.z)):
				return "The %s at %s reaches outside its footprint, to %s." % [row["kind"], row["at"], at]
	for kind: StringName in StreetKit.KINDS:
		if not used.has(kind):
			return "No %s stands anywhere." % kind
	var kit: StreetKit = _built(7)
	var odd: bool = kit.get_children().any(func(child: Node) -> bool:
		return (child as MeshInstance3D).mesh.surface_get_material(0) != StreetKit.material())
	kit.free()
	if odd:
		return "A part of the map has its own material."
	return "" if StreetKit.material().shader.code.contains("oos_fade_cut(") else "The kit no longer fades in front of the player."


func test_lanterns_hang_above_everybody() -> String:
	var kit: StreetKit = _built(7)
	var none: Dictionary[Vector2i, int] = {}
	var heights: Dictionary[Vector2i, float] = {}
	var problem := ""
	var count: int = 0
	for span: Dictionary in kit.spans:
		if not span["lanterns"]:
			continue
		count += 1
		var top: Dictionary = kit.cables(span)[1]
		for vert: Vector3 in StreetKit.lanterns(top["from"], top["to"], top["sag"]).verts:
			var over: float = vert.y - RoadSurface.ground_m(Vector2(vert.x, vert.z), none, heights)
			if over < 2.1:
				problem = "A lantern hangs %.2f m over the ground at %s." % [over, vert]
	kit.free()
	return problem if count > 2 else "Only %d spans carry lanterns." % count


func test_signpost_boards_point_at_their_places() -> String:
	# The arrow's tip is on its right: it gets narrow there.
	var low := [INF, INF]
	var high := [-INF, -INF]
	var verts: PackedVector3Array = StreetKit.model(StreetKit.ARROW).verts
	var ends := Vector2(INF, -INF)
	for vert: Vector3 in verts:
		ends = Vector2(minf(ends.x, vert.x), maxf(ends.y, vert.x))
	for vert: Vector3 in verts:
		for k: int in 2:
			if absf(vert.x - ends[k]) < 0.04:
				low[k] = minf(low[k], vert.y)
				high[k] = maxf(high[k], vert.y)
	if high[1] - low[1] >= high[0] - low[0]:
		return "The arrow model points to its left."
	var tries: Array = []
	for row: Dictionary in StreetKit.rows():
		for board: Dictionary in row.get("boards", []):
			tries.append([row["at"], row["turn"], Vector2(board["to"][0], board["to"][1])])
	if tries.size() < 6:
		return "Only %d boards." % tries.size()
	for k: int in 16:
		tries.append([Vector2(3, 5), 0.7, Vector2(3, 5) + Vector2.from_angle(TAU * (k + 0.3) / 16.0) * 30.0])
	for one: Array in tries:
		var way: Dictionary = StreetKit.board_way(one[0], one[1], one[2])
		var tip: Vector3 = Basis(Vector3.UP, one[1] + way["turn"]) * Vector3(way["side"], 0, 0)
		# It may turn 25 degrees at most, so a place straight behind is at worst 65 degrees off.
		if Vector2(tip.x, tip.z).dot((one[2] - one[0]).normalized()) < cos(deg_to_rad(65.5)):
			return "A board at %s points %s, but its place is at %s." % [one[0], tip, one[2]]
	return ""


func test_a_parked_rover_hides_a_piece_and_a_passing_one_does_not() -> String:
	var kit: StreetKit = _built(7)
	var k: int = kit.placed.find_custom(func(row: Dictionary) -> bool: return row["kind"] == &"vendor")
	var at: Vector2 = kit.placed[k]["at"]
	var spot := Vector3(at.x, at.y, 0.8)
	var seen: Array[bool] = [kit.shown[k]]
	kit.look_for_rovers([spot] as Array[Vector3])
	seen.append(kit.shown[k])
	kit.look_for_rovers([spot + Vector3(0.4, 0, 0)] as Array[Vector3])
	seen.append(kit.shown[k])
	kit.look_for_rovers([spot + Vector3(0.4, 0, 0)] as Array[Vector3])
	seen.append(not kit.shown[k])
	kit.look_for_rovers([] as Array[Vector3])
	seen.append(kit.shown[k])
	kit.free()
	return "" if seen.all(func(ok: bool) -> bool: return ok) else "Before, first look, rolling, parked, gone: %s." % [seen]


## Every piece near the square gives way to a building on its ground, and comes back after it.
func test_a_building_on_any_lane_piece_wins() -> String:
	var built: Dictionary = GameState.structures.duplicate()
	GameState.structures.clear()
	var kit: StreetKit = _built(7)
	var problem := ""
	var count: int = 0
	for k: int in kit.placed.size():
		if (kit.placed[k]["at"] as Vector2).distance_to(SQUARE) > 24.0 or not kit.shown[k]:
			continue
		count += 1
		for cell: Vector2i in StreetKit.cells(StreetKit.footprint(kit.placed[k])):
			GameState.structures[cell] = {"kind": "fence", "rot": 0}
			kit._refresh()
			if kit.shown[k]:
				problem = "The %s at %s stays under a fence." % [kit.placed[k]["kind"], kit.placed[k]["at"]]
			GameState.structures.clear()
			kit._refresh()
			if not kit.shown[k]:
				problem = "The %s at %s does not come back." % [kit.placed[k]["kind"], kit.placed[k]["at"]]
	kit.free()
	GameState.structures.assign(built)
	return problem if count > 15 else "Only %d pieces stand near the square." % count


## The plants that are drawn leave the lanes clear. What finds and stands read is the roll, as it was dealt.
func test_plants_make_room_for_the_lanes() -> String:
	var rows: Array[Dictionary] = StreetKit.rows().filter(func(row: Dictionary) -> bool:
		return (row["at"] as Vector2).distance_to(SQUARE) < 20.0)
	var given: int = 0
	for world_seed: int in SEEDS:
		var on: Array[int] = [0, 0]
		var layouts: Array = [MapFillNear.layout(world_seed), MapFillNear.dealt_layout(world_seed)]
		for which: int in 2:
			for piece: Dictionary in layouts[which]:
				if piece["patch"] or piece["place"] != &"":
					continue
				var foot: Rect2 = LandmarkDressing.footprint(piece["at"], Vector2.ONE * piece["radius"])
				if rows.any(func(row: Dictionary) -> bool: return StreetKit.footprint(row).intersects(foot)):
					on[which] += 1
		if on[0] > 0:
			return "With seed %d, %d plants are drawn in the lanes." % [world_seed, on[0]]
		given += on[1]
	return "" if given > 0 else "No dealt plant ever stood in a lane, so this proves nothing."


func test_the_farm_tells_the_kit_where_a_rover_is_parked() -> String:
	return await Ground.new()._on_the_farm(_parked_on_the_farm)


func _parked_on_the_farm(world: RefCounted, farm: Node) -> String:
	var kit := farm.find_child("StreetKit", true, false) as StreetKit
	var k: int = kit.placed.find_custom(func(row: Dictionary) -> bool: return row["kind"] == &"shrine")
	if k < 0:
		k = kit.placed.find_custom(func(row: Dictionary) -> bool: return row["kind"] == &"vendor")
	if not kit.shown[k]:
		return "The piece is not on show to begin with."
	await world._park(farm, kit.placed[k]["at"])
	for frame: int in 300:
		await world._tree().process_frame
		if not kit.shown[k]:
			return ""
	return "A rover parked on the %s, and it still shows." % kit.placed[k]["kind"]
