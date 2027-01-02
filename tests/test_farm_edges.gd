extends RefCounted
## The farm's stones and earth at things' feet and the bank past its edge (slice 470): in nobody's
## way, only where they belong, the same each time, and cheap.

const FillSites: GDScript = preload("res://tests/helpers/fill_sites.gd")
const SEEDS: Array[int] = [357, 7]
## [seed, boulders, hash of each one's rock and cell, all their tops added up in meters]. Record them again only when the bank is meant to change.
const BANKS: Array = [[357, 1129, 2649644612, 4025.62], [7, 1170, 2184284590, 4290.54]]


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
					BurrowEndDoor.landmark_footprints()]:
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
	var each: Dictionary[MultiMesh, int] = {}
	for drawing: MultiMeshInstance3D in drawings:
		each[drawing.multimesh] = _triangles(drawing.multimesh.mesh)
	var turn := Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0))
	for at: Vector2 in [Vector2(118, 118), Vector2(-118, -118), Vector2(118, 0), Vector2(0, -118), Vector2(20, -80), BiomeData.centre(&"basalt_ridge")]:
		var seen: Vector3 = Vector3(at.x, 0.0, at.y) * turn
		edges._seen = [Vector2(seen.x, seen.y).snappedf(FarmEdges.VIEW_STEP_M), Vector2(72.0, 42.0), turn]
		edges._pack()
		var count: int = 0
		for multi: MultiMesh in each:
			count += multi.visible_instance_count * each[multi]
		if edges._feet_drawn.visible_instance_count == edges.feet.size() + edges.skirts.size() or count > 30000:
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


## Every place the recipe tries, worked out here by itself: `at`, the `cells` under it and whether it is `inside`.
static func _tried(world_seed: int, filler: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var roll: Callable = FarmEdges._roll
	var index: int = 0
	for anchor: Dictionary in FarmEdges.anchors(world_seed, filler):
		index += 1
		var half: Vector2 = anchor["half"]
		var count: int = maxi(4, roundi(TAU * sqrt(half.length_squared() * 0.5) / 1.25))
		for i: int in count:
			if roll.call(world_seed, index, i, 2) * 100.0 < 34.0:
				continue
			var way := Vector2.from_angle(roll.call(world_seed, index, 0, 1) * TAU + TAU * (i + 0.5 * roll.call(world_seed, index, i, 3)) / count)
			var reach: float = pow(pow(absf(way.x) / half.x, 3.0) + pow(absf(way.y) / half.y, 3.0), -1.0 / 3.0)
			var size: float = lerpf(0.7, 1.25, roll.call(world_seed, index, i, 4)) * clampf(half.length() / 2.2, 0.65, 1.15)
			out.append(_place(anchor["at"] + way * (reach + 0.1 * size), size, 119.0))
	for i: int in 300:
		var along: float = (i + roll.call(world_seed, i, 0, 31)) * 3.2
		var deep: float = 1.5 + 13.0 * pow(roll.call(world_seed, i, 0, 32), 1.6)
		var on_side := Vector2(clampf(fposmod(along, 240.0) - 120.0, -118.5, 118.5), deep - 120.0)
		out.append(_place(on_side.rotated(floori(along / 240.0) * PI * 0.5), lerpf(0.7, 1.5, roll.call(world_seed, i, 0, 33)), INF))
	for stony: Array in [[&"basalt_ridge", 130], [&"frost_flats", 70]]:
		for i: int in stony[1]:
			var at: Vector2 = BiomeData.centre(stony[0]) + Vector2.from_angle(TAU * roll.call(world_seed, i, stony[1], 41)) * 48.0 * sqrt(roll.call(world_seed, i, stony[1], 42))
			var place: Dictionary = _place(at, lerpf(0.8, 1.7, roll.call(world_seed, i, stony[1], 43)), INF)
			# These stay short of their limit, the ones round a foot may lie on theirs.
			place["inside"] = maxf(absf(at.x), absf(at.y)) < 118.5 and BiomeData.biome_at(at) == stony[0]
			out.append(place)
	return out


static func _place(at: Vector2, size: float, limit: float) -> Dictionary:
	var cells: Dictionary[Vector2i, bool] = {}
	SurfaceScatter._mark_circle(cells, at, 0.75 * size)
	return {"at": at, "cells": cells.keys(), "inside": maxf(absf(at.x), absf(at.y)) <= limit}


## The places where a drift belongs: all of those tried, less the ones on ground that is kept clear.
static func _eligible(world_seed: int, filler: Array[Dictionary]) -> Array[Vector2]:
	var kept: Dictionary[Vector2i, bool] = FarmEdges.keep_clear(world_seed)
	var out: Array[Vector2] = []
	for place: Dictionary in _tried(world_seed, filler):
		var at: Vector2 = place["at"]
		var open: bool = place["inside"] and not Terrain.is_deep(at, true) and not PuckerLake.reserved(at, 1.0) and not OuterFill.on_drawn_path(at, 0.7)
		for cell: Vector2i in place["cells"]:
			open = open and not (kept.has(cell) or BiomeData.is_road_cell(cell) or BiomeData.is_plaza_cell(cell) or BiomeMarkers.is_blocked_cell(cell)
				or WestRiver.is_near(cell) or PuckerLake.clear_cell(cell))
		if open:
			out.append(at)
	return out


## What is wrong with the edges drawn for `world_seed`: each place where one belongs has exactly one.
static func _set_problem(edges: FarmEdges, world_seed: int, places: Array[Vector2]) -> String:
	if edges.get_children().map(func(child: Node) -> String: return child.name) != ["Feet", "Bank", "Slabs", "Plates"]:
		return "Seed %d has the drawings %s" % [world_seed, edges.get_children()]
	if edges.feet.size() != places.size():
		return "Seed %d has %d drifts on %d places" % [world_seed, edges.feet.size(), places.size()]
	# No camera's view: all that is not hidden is drawn.
	edges._seen = []
	edges._pack()
	var story: Dictionary = {}
	for cells: Dictionary in [UmbraCamp.cells(), CupboardCrack.cells(), SnowBank.cells(), SnowPlay.cells(), GameState.Castles.clearing(), GameState.Shoes.clearing(), Structures.Lots.cells()]:
		story.merge(cells)
	var slot: int = 0
	for i: int in places.size():
		if edges.feet[i]["at"].distance_to(places[i]) > 0.001:
			return "Seed %d has no drift at %s" % [world_seed, places[i]]
		if edges.feet[i]["cells"].any(func(cell: Vector2i) -> bool: return story.has(cell)):
			continue
		var pose: Transform3D = edges.feet[i]["pose"]
		if pose.origin.distance_to(Vector3(places[i].x, Terrain.height(places[i], {}, true), places[i].y)) > 0.01:
			return "Seed %d has the drift of %s at %s" % [world_seed, places[i], pose.origin]
		# Without a display the engine keeps no drawn places to read.
		if DisplayServer.get_name() != "headless" and not edges._feet_drawn.get_instance_transform(slot).is_equal_approx(pose):
			return "Seed %d draws the drift of %s elsewhere" % [world_seed, places[i]]
		slot += 1
	for skirt: Dictionary in edges.skirts:
		if DisplayServer.get_name() != "headless" and not edges._feet_drawn.get_instance_transform(slot).is_equal_approx(skirt["pose"]):
			return "Seed %d draws the skirt of %s elsewhere" % [world_seed, skirt["at"]]
		slot += 1
	if edges._feet_drawn.visible_instance_count != slot:
		return "Seed %d draws %d drifts, expected %d" % [world_seed, edges._feet_drawn.visible_instance_count, slot]
	# Each part of the bank is packed in layout order, and nothing in it is ever hidden.
	var drawings: Array[MultiMesh] = [edges._bank_drawn, edges._slabs_drawn, edges._plates_drawn]
	var slots: Array[int] = [0, 0, 0]
	for i: int in edges.boulders.size():
		var rock: Dictionary = edges.boulders[i]
		var pose: Transform3D = rock["pose"]
		if Vector2(pose.origin.x, pose.origin.z).distance_to(rock["at"]) > 0.001 or not pose.basis.get_scale().is_equal_approx(rock["size"]):
			return "Seed %d has the boulder of %s at %s" % [world_seed, rock["at"], pose]
		var shape: int = rock["shape"]
		if DisplayServer.get_name() != "headless" and not drawings[shape].get_instance_transform(slots[shape]).is_equal_approx(pose):
			return "Seed %d draws the boulder of %s elsewhere" % [world_seed, rock["at"]]
		slots[shape] += 1
	for rib: Dictionary in edges.ribs:
		if DisplayServer.get_name() != "headless" and not drawings[2].get_instance_transform(slots[2]).is_equal_approx(rib["pose"]):
			return "Seed %d draws the rib of %s elsewhere" % [world_seed, rib["at"]]
		slots[2] += 1
	for shape: int in drawings.size():
		if drawings[shape].visible_instance_count != slots[shape]:
			return "Seed %d draws %d rocks of shape %d, expected %d" % [world_seed, drawings[shape].visible_instance_count, shape, slots[shape]]
	var bank: Array = edges.boulders.map(func(rock: Dictionary) -> Array: return [str(rock["kind"]), Vector2i((rock["at"] as Vector2).floor())])
	var tops: float = 0.0
	for rock: Dictionary in edges.boulders:
		tops += rock["pose"].origin.y + rock["size"].y
	for pin: Array in BANKS:
		if pin[0] == world_seed and (bank.size() != pin[1] or str(bank).hash() != pin[2] or absf(tops - pin[3]) > 0.5):
			return "The bank of seed %d changed: %d boulders, hash %d, tops %.2f" % [world_seed, bank.size(), str(bank).hash(), tops]
	return ""


static func _listeners() -> Array[int]:
	var out: Array[int] = []
	for change: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed, GameState.second_changed, GameState.world_seed_changed]:
		out.append(change.get_connections().size())
	return out


## The farm gets one full set of edges. Another farm lays its own in place of it, a second visit gives the same
## again, and nothing outlives its world.
func test_every_place_has_its_edge_once() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var saved: int = GameState.world_seed
	# What earlier tests put away has to be gone before anything is counted.
	await tree.process_frame
	await tree.process_frame
	var listeners: Array[int] = _listeners()
	var at_root: int = tree.root.get_child_count()
	var orphans: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var places: Dictionary[int, Array] = {}
	var problem: String = ""
	for visit: int in 2:
		GameState.world_seed = SEEDS[0]
		var world := Node3D.new()
		tree.root.add_child(world)
		OuterFill.install(world)
		FarmEdges.install(world, null)
		var edges := world.get_node_or_null(^"FarmEdges") as FarmEdges
		if edges == null or world.get_child_count() != 2:
			problem = "Installing gave %s" % [world.get_children()]
		for world_seed: int in [SEEDS[0], SEEDS[1], SEEDS[0]]:
			if problem != "":
				break
			GameState.world_seed = world_seed
			GameState.world_seed_changed.emit()
			await tree.process_frame
			await tree.process_frame
			if not places.has(world_seed):
				places[world_seed] = _eligible(world_seed, _filler(world_seed))
			problem = _set_problem(edges, world_seed, places[world_seed])
		world.free()
		if problem == "" and (_listeners() != listeners or tree.root.get_child_count() != at_root or Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) > orphans):
			problem = "The edges left something behind on visit %d" % visit
	GameState.world_seed = saved
	SurfaceScatter.reset()
	EnvScatter.reset()
	return problem


## Exercise the real walker clamp on all sides and corners with the bank installed.
## Pin the previous limit independently of Terrain.HALF_M and Walker.RADIUS_M.
func test_walker_still_stops_at_the_same_rim() -> String:
	var edges := _edges()
	var walker := Walker.new()
	walker.set_physics_process(false)
	edges.add_child(walker)
	var problem := ""
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			var side := Vector3(x, 0, z)
			if side == Vector3.ZERO:
				continue
			walker.position = side * 119.69
			walker.velocity = Vector3.ZERO
			walker.walk(Vector3.ZERO, 0.0)
			if Vector2(walker.position.x, walker.position.z).distance_to(Vector2(x, z) * 119.69) > 0.0001:
				problem = "The walker cannot reach the inside of the rim toward %s." % side
			walker.position = side * 120.1
			walker.walk(Vector3.ZERO, 0.0)
			if Vector2(walker.position.x, walker.position.z).distance_to(Vector2(x, z) * 119.7) > 0.0001:
				problem = "The walker stopped at %s toward %s." % [walker.position, side]
	edges.free()
	return problem
