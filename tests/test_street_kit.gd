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
