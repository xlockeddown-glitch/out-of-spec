extends RefCounted
## The farm's stones and earth at things' feet and the bank past its edge (slice 470): in nobody's
## way, only where they belong, the same each time, and cheap.

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const FillSites: GDScript = preload("res://tests/helpers/fill_sites.gd")
const SEEDS: Array[int] = [357, 7]


static func _filler(world_seed: int) -> Array[Dictionary]:
	var outer := OuterFill.new()
	outer.layout(world_seed)
	var pieces: Array[Dictionary] = outer.pieces
	outer.free()
	return pieces


static func _edges() -> FarmEdges:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var edges := FarmEdges.new()
	root.add_child(edges)
	return edges


func test_boulders_stay_past_the_edge() -> String:
	for world_seed: int in SEEDS:
		var list: Array[Dictionary] = FarmEdges.layout_boulders(world_seed)
		if list.size() < 300 or list.size() > 1200:
			return "%d boulders for seed %d" % [list.size(), world_seed]
		var sides: Dictionary[int, int] = {}
		for rock: Dictionary in list:
			var at: Vector2 = rock["at"]
			var size: Vector3 = rock["size"]
			var out_m: float = maxf(absf(at.x), absf(at.y)) - Terrain.HALF_M
			if out_m < maxf(size.x, size.z) * FarmEdges.boulder_reach():
				return "A boulder reaches into the land at %s" % at
			# The camera looks down at 35 degrees, so a taller one would hide the land behind it.
			if size.y > 0.7 * out_m:
				return "A boulder %.1f m tall stands %.1f m out" % [size.y, out_m]
			var side: int = (0 if at.x > 0.0 else 1) if absf(at.x) > absf(at.y) else (2 if at.y > 0.0 else 3)
			sides[side] = int(sides.get(side, 0)) + 1
		for side: int in 4:
			if int(sides.get(side, 0)) < 40:
				return "Side %d of the land is left open" % side
	# The mesh stays within the reach the layout keeps free.
	for vertex: Vector3 in FarmEdges.boulder_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if Vector2(vertex.x, vertex.z).length() > FarmEdges.boulder_reach():
			return "The boulder's mesh is wider than it says: %s" % vertex
	return ""


func test_pebbles_lie_on_open_ground() -> String:
	for world_seed: int in SEEDS:
		var list: Array[Dictionary] = FarmEdges.layout_feet(world_seed, _filler(world_seed))
		if list.size() < 500 or list.size() > 3000:
			return "%d drifts for seed %d" % [list.size(), world_seed]
		var ore: Dictionary = {}
		for cell: Vector2i in OrePocket.cells(world_seed):
			ore[cell] = true
		for foot: Dictionary in list:
			var at: Vector2 = foot["at"]
			var site: String = FillSites.problem(at, 0.3)
			if site != "":
				return "Pebbles at %s lie on %s" % [at, site]
			var reach: float = 0.6 * float(foot["scale"])
			for i: int in 9:
				var point: Vector2 = at if i == 8 else at + Vector2.from_angle(i * TAU / 8.0) * reach
				var cell: Vector2i = Terrain.cell_at(point)
				if Terrain.is_deep(point, true) or WestRiver.is_near(cell):
					return "Pebbles in the water at %s" % at
				if PuckerLake.reserved(point):
					return "Pebbles on Pucker Lake's shore or pads at %s" % at
				if BiomeData.is_road_cell(cell) or BiomeData.is_plaza_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
					return "Pebbles on a way or a pad at %s" % at
				if ore.has(cell):
					return "Pebbles on an ore pocket at %s" % at
				if maxf(absf(point.x), absf(point.y)) <= BiomeData.PLOT_HALF_M:
					return "Pebbles on the crop plot at %s" % at
				if not foot["cells"].has(cell):
					return "A drift at %s does not know its own cell %s" % [at, cell]
			for sign: Dictionary in ExitSignposts.signs():
				if at.distance_to(sign["at"]) < 1.0 or at.distance_to(DrawnPosts.exit_sign(sign)) < 1.0:
					return "Pebbles at a sign's foot at %s" % at
			for places: Dictionary in [ClaimPatch.landmark_footprints(), SurveyPins.landmark_footprints(), BShiftHatch.landmark_footprints(),
					QuietHouseDoor.landmark_footprints(), GroundfallCamp.landmark_footprints(), MaybeShed.landmark_footprints(),
					BurrowEndDoor.landmark_footprints(), UmbraCamp.landmark_footprints()]:
				for label: String in places:
					if (places[label] as Rect2).has_point(at):
						return "Pebbles on %s at %s" % [label, at]
			if not FrostDressing.pool_near(at, 0.0, world_seed).is_empty():
				return "Pebbles on a fishing pool at %s" % at
	return ""


func test_same_seed_same_layout() -> String:
	var filler: Array[Dictionary] = _filler(357)
	if FarmEdges.layout_feet(357, filler) != FarmEdges.layout_feet(357, filler) or FarmEdges.layout_boulders(357) != FarmEdges.layout_boulders(357):
		return "The same seed gave two layouts"
	if FarmEdges.layout_boulders(357) == FarmEdges.layout_boulders(7):
		return "Two seeds gave the same boulders"
	if FarmEdges.layout_feet(357, filler) == FarmEdges.layout_feet(7, _filler(7)):
		return "Two seeds gave the same drifts"
	return ""


func test_pebbles_go_when_their_ground_is_used() -> String:
	var edges: FarmEdges = _edges()
	var dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	var stone: Dictionary[Vector2i, int] = GameState.stone_pieces.duplicate()
	var cell := Vector2i.MAX
	for foot: Dictionary in edges.feet:
		if edges.shown_on(foot["cells"][0]) > 0:
			cell = foot["cells"][0]
			break
	var problem: String = ""
	if cell == Vector2i.MAX:
		problem = "No drift is shown at all"
	var drawn: int = edges._feet_drawn.visible_instance_count
	var here: int = edges.shown_on(cell)
	for edit: String in ["dug", "stone"]:
		if problem != "":
			break
		var list: Dictionary[Vector2i, int] = GameState.dug if edit == "dug" else GameState.stone_pieces
		list[cell] = 1
		edges._refresh()
		if edges.shown_on(cell) != 0 or edges._feet_drawn.visible_instance_count != drawn - here:
			problem = "Pebbles still lie on a %s cell" % edit
		list.erase(cell)
		edges._refresh()
		if problem == "" and (edges.shown_on(cell) != here or edges._feet_drawn.visible_instance_count != drawn):
			problem = "Pebbles did not come back after the %s cell was put right" % edit
	GameState.dug = dug
	GameState.stone_pieces = stone
	edges.free()
	return problem


## Digging, laying stone and building each tell the edges by themselves.
func test_edges_hear_about_changes() -> String:
	var edges: FarmEdges = _edges()
	var tree := Engine.get_main_loop() as SceneTree
	var dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	var cell := Vector2i.MAX
	for foot: Dictionary in edges.feet:
		if edges.shown_on(foot["cells"][0]) > 0:
			cell = foot["cells"][0]
			break
	var problem: String = "No drift is shown at all" if cell == Vector2i.MAX else ""
	for change: StringName in [&"terrain_changed", &"stone_changed", &"structures_changed"]:
		if problem != "":
			break
		GameState.dug[cell] = 1
		GameState.emit_signal(change)
		await tree.process_frame
		await tree.process_frame
		if edges.shown_on(cell) != 0:
			problem = "Pebbles still lie on a dug cell after %s" % change
		GameState.dug.erase(cell)
		edges._refresh()
	GameState.dug = dug
	edges.free()
	return problem


func test_drawn_only_and_cheap() -> String:
	var edges: FarmEdges = _edges()
	var problem: String = ""
	if not edges.find_children("*", "CollisionObject3D", true, false).is_empty() or not edges.find_children("*", "CollisionShape3D", true, false).is_empty():
		problem = "Something here can be bumped into"
	var drawings: Array[Node] = edges.find_children("*", "GeometryInstance3D", true, false)
	if drawings.size() > 4:
		problem = "%d draws" % drawings.size()
	for drawing: GeometryInstance3D in drawings:
		if drawing.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			problem = "%s casts a shadow" % drawing.name
	# The farthest zoom, over the corners, the edges and two crowded places.
	var each := Vector2i(_triangles(FarmEdges.foot_mesh()), _triangles(FarmEdges.boulder_mesh()))
	var turn := Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0))
	for at: Vector2 in [Vector2(118, 118), Vector2(-118, -118), Vector2(118, 0), Vector2(0, -118), Vector2(20, -80), BiomeData.centre(&"basalt_ridge")]:
		var seen: Vector3 = Vector3(at.x, 0.0, at.y) * turn
		edges._seen = [Vector2(seen.x, seen.y).snappedf(FarmEdges.VIEW_STEP_M), Vector2(72.0, 42.0), turn]
		edges._pack()
		var count: int = edges._feet_drawn.visible_instance_count * each.x + edges._bank_drawn.visible_instance_count * each.y
		if edges._feet_drawn.visible_instance_count == edges.feet.size() or count > 30000:
			problem = "%d triangles in view at %s" % [count, at]
	edges.free()
	return problem


static func _triangles(mesh: ArrayMesh) -> int:
	return (mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3


func test_building_again_keeps_no_more() -> String:
	var edges: FarmEdges = _edges()
	var foot: Mesh = FarmEdges.foot_mesh()
	var before := Vector2i(edges.get_child_count(), edges._by_cell.size())
	edges.build(7)
	edges.build(GameState.world_seed)
	var after := Vector2i(edges.get_child_count(), edges._by_cell.size())
	edges.free()
	if after != before:
		return "Building again left %s where there was %s" % [after, before]
	return "" if FarmEdges.foot_mesh() == foot else "The mesh was made twice"


func test_plain_look_has_none() -> String:
	return LookHelper.with_look(false, func() -> String:
		var world := Node3D.new()
		FarmEdges.install(world, null)
		var count: int = world.get_child_count()
		world.free()
		if count != 0:
			return "The plain look has farm edges"
		# Its bank past the edge is the old low one.
		for i: int in 400:
			var at := Vector2(Terrain.HALF_M + GroundRelief.BANK_AT_M, float(i) * 0.6 - 120.0)
			if GroundRelief.rise(at, GroundRelief.BANK_AT_M) > GroundRelief.BANK_M + GroundRelief.DUNE_M:
				return "The plain look's bank has grown"
		return "")
