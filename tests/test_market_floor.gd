extends RefCounted
## The market gets the ground left over after the farm is dealt.

const PlazaTests := preload("res://tests/test_station_layout.gd")
const FrontTests := preload("res://tests/test_town_fronts.gd")
const FarmSpots := preload("res://scripts/world/farm_spots.gd")
const Net := preload("res://tests/test_claim_coop.gd")


func _deals(world: int, day: int) -> Array:
	return [MapFillNear.dealt_layout(world), Forage.layout(world, day), Forage.layout(world, day, true),
			FarmSpots.fixed(world, day), FarmSpots.before(&"tortoise", world, day), TortoiseSpots.spots(world, day)]


func test_twenty_seeds_keep_their_finds_stands_and_stalls() -> String:
	var was: int = GameState.world_seed
	var problem := ""
	var paving := MarketFloor.new()
	var lanterns := 0
	var fronts := FrontTests.new()
	for world: int in PlazaTests.MARKET_SEEDS:
		fronts._reseed(world)
		var day := 1 + world % 7
		var before := _deals(world, day).duplicate(true)
		var stalls := StationPlazas.market_layout(world, day)
		if StationPlazas._scenery_layout(world, day, false, paving) != stalls or _deals(world, day) != before:
			problem = "The market changed the deal for seed %d." % world
			break
		var places: Array[Vector2] = []
		for i: int in range(3, before.size()):
			places.append_array(before[i])
		places.append_array(GameState.Gnats.spots(GameState, day))
		problem = _clearance(paving, places)
		if problem != "":
			problem = "Seed %d: %s" % [world, problem]
			break
		if paving.spans.any(func(span: Dictionary) -> bool: return not span.flags):
			lanterns += 1
	fronts._reseed(was)
	paving.free()
	if problem == "" and lanterns < PlazaTests.MARKET_SEEDS.size() / 2.0:
		return "Only %d seeds had a string of lanterns." % lanterns
	return problem


func _clearance(paving: MarketFloor, places: Array[Vector2]) -> String:
	var middle := StationLayout.node_at("market_hub")
	var square := 0
	var west := 0
	var east_m2 := 0.0
	for tile: Dictionary in paving.tiles + paving.poles:
		if tile.is_empty():
			continue
		var foot: Rect2 = tile.foot
		var at: Vector2 = tile.at
		var reach := foot.size.length() * 0.5
		if DrawnPaths.on_drawn_path(at, reach) or DrawnPaths.FootPaths.trail_inset(at) >= -reach \
				or BiomeData.road_gap(at) < RoadEdges.LANE_HALF_M + reach:
			return "A piece at %s reaches a lane." % at
		if places.any(func(p: Vector2) -> bool: return p.is_finite() and p.distance_to(p.clamp(foot.position, foot.end)) < 1.0):
			return "A piece at %s covers a find or a stand." % at
		if tile.has("roll"):
			square += int(at.distance_to(middle) < 9.0)
			west += int(at.x < -23.0)
			if at.x > -4.0:
				east_m2 += foot.get_area()
			if CoffeeTruck.on_lane(tile.cell):
				return "The paving reaches the coffee truck lane at %s." % at
	if square < 10 or west < 10 or east_m2 < 6.0:
		return "Only %d stones at the square, %d west and %.2f square meters east." % [square, west, east_m2]
	return ""


func test_the_two_ends_have_no_lone_stones_or_pairs() -> String:
	var paving := MarketFloor.new()
	StationPlazas._scenery_layout(GameState.world_seed, GameClock.get_day_index(), false, paving)
	var tiles := paving.tiles
	paving.free()
	# Compare actual edges. A corner alone does not make a joint.
	var adjacent: Array[Array] = []
	for i: int in tiles.size():
		adjacent.append([])
		var foot: Rect2 = tiles[i].foot
		for j: int in i:
			var other: Rect2 = tiles[j].foot
			var overlap := foot.end.min(other.end) - foot.position.max(other.position)
			if overlap.x * overlap.y == 0.0 and overlap.x + overlap.y > 0.0:
				adjacent[i].append(j)
				adjacent[j].append(i)
	for i: int in tiles.size():
		if adjacent[i].is_empty() or (adjacent[i].size() == 1 and adjacent[adjacent[i][0]].size() == 1):
			return "Loose paving at %s." % tiles[i].at
	return ""


func _view(farm: Node) -> MarketFloor:
	var paving := MarketFloor.new()
	StationPlazas._scenery_layout(farm.world_seed, GameClock.get_day_index(), false, paving)
	paving.refresh(farm, StationPlazas._market_work(farm), [], [])
	return paving


func test_rounded_tiles_follow_the_drawn_ground_in_two_batches_without_bodies() -> String:
	var paving := _view(GameState)
	var problem := _mesh_problem(paving)
	paving.free()
	return problem


func _mesh_problem(paving: MarketFloor) -> String:
	if paving.mesh == null or paving.mesh.get_surface_count() != 1 or paving.get_child_count() != 1:
		return "The paving must be one surface with just the lights above."
	if paving.overhead.mesh == null or paving.overhead.mesh.get_surface_count() != 1:
		return "Missing the cables or drawing them in separate batches."
	for kind: String in ["CollisionObject3D", "CollisionShape3D", "Light3D", "Label3D"]:
		if not paving.find_children("*", kind, true, false).is_empty():
			return "Unexpected %s in the square." % kind
	var paint := paving.overhead.material_override as ShaderMaterial
	if paint.shader != StreetKit.material().shader or paint != paving.material_override:
		return "The cables lost the street kit's character cutout."
	var arrays: Array = paving.mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var heights: Dictionary[Vector2i, float] = {}
	var high := -INF
	var low := INF
	var lenses := 0
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	# Only the moss and sand at the open ends may stand higher than the stones.
	var ends: Array = paving.tiles.filter(func(tile: Dictionary) -> bool: return tile.open > 0 and tile.edge > 0.0)
	var mounds := 0
	for k: int in vertices.size():
		var v := vertices[k]
		var at := Vector2(v.x, v.z)
		var lift := v.y - RoadSurface.ground_m(at, GameState.dug, heights)
		if lift > 0.025 and lift < 0.16:
			mounds += 1
			if not ends.any(func(tile: Dictionary) -> bool: return tile.foot.grow(0.001).has_point(at)):
				return "A mound in the middle of the paving at %s." % at
			continue
		low = minf(low, lift)
		high = maxf(high, lift)
		lenses += int(colors[k].a > 0.5)
	if low >= 0.0 or low < -0.011 or high < 0.012 or high > 0.025 or lenses == 0 or mounds == 0:
		return "Paving rises from %.4f to %.4f m, with %d glowing vertices." % [low, high, lenses]
	var glass: Array = paving.overhead.mesh.surface_get_arrays(0)
	for v: Vector3 in glass[Mesh.ARRAY_VERTEX]:
		var at := Vector2(v.x, v.z)
		if paving.poles.any(func(p: Dictionary) -> bool: return not p.is_empty() and at.distance_to(p.at) < 0.85):
			continue
		if v.y - RoadSurface.ground_m(at, GameState.dug, heights) < 2.1:
			return "The line hangs too low at %s." % v
	return ""


func _covers(paving: MarketFloor, cell: Vector2i) -> bool:
	if paving.mesh != null:
		# Hidden stones stay in the list of vertices. Only the triangles are drawn.
		var arrays: Array = paving.mesh.surface_get_arrays(0)
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			var v: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
			if Terrain.cell_at(Vector2(v.x, v.z)) == cell:
				return true
	for k: int in paving.spans.size():
		if paving.hung[k] and paving.spans[k].cells.has(cell):
			return true
	return false


func test_a_parked_rover_stands_on_the_paving_and_a_kept_find_clears_it() -> String:
	var paving := _view(GameState)
	var work := StationPlazas._market_work(GameState)
	var k := paving.shown.find(true)
	var line := paving.hung.find(true)
	if k < 0 or line < 0:
		paving.free()
		return "No paving or lanterns to cover."
	var at: Vector2 = paving.tiles[k].at
	var pole: Vector2 = paving.spans[line].a.at
	var problem := ""
	var places: Array[Vector2] = [at, pole]
	paving.refresh(GameState, work, places, [])
	if _covers(paving, Terrain.cell_at(at)) or _covers(paving, Terrain.cell_at(pole)):
		problem = "A kept find is still covered."
	var parked: Array[Vector3] = [Vector3(at.x, at.y, Terrain.ROVER_HALF_WIDTH_M), Vector3(pole.x, pole.y, Terrain.ROVER_HALF_WIDTH_M)]
	paving.refresh(GameState, work, [], parked)
	if not _covers(paving, Terrain.cell_at(at)):
		problem = "The stones vanished from under the rover."
	elif paving.hung[line]:
		problem = "A pole stands in the rover."
	paving.refresh(GameState, work, [], [])
	if not paving.shown[k] or not paving.hung[line]:
		problem = "The paving or a string did not return."
	paving.free()
	return problem


func test_a_restored_farm_gets_no_paving_on_work_and_clearing_brings_it_back() -> String:
	return await FrontTests.Ground.new()._on_the_farm(_restored)


func test_a_half_cobble_next_to_a_saved_pad_returns_to_the_slope() -> String:
	# The pad ends at x = -2. The eastern half of the next meter still
	# shares that corner, even though its left edge rounds toward -1.
	var paving := MarketFloor.new()
	var corner := Vector2i(-2, 82)
	var at := Vector2(-1.25, 82.25)
	var foot := Rect2(at - MarketFloor.QUARTER, MarketFloor.HALF)
	paving.tiles.append({"at": at, "foot": foot, "cell": Terrain.cell_at(at), "roll": 1, "drain": false,
			"warm": 0.0, "path": 1.0, "edge": 0.5, "east": true, "open": 0})
	var saved := Terrain.level_points
	var levels: Dictionary[Vector2i, float] = {corner: Terrain.natural(corner) + 1.0}
	Terrain.level_points = levels
	var farm := FirstDome.bare(GameState.world_seed)
	paving.refresh(farm, [], [], [])
	var hidden := paving.mesh == null
	levels.clear()
	paving.refresh(farm, [], [], [])
	var problem := ""
	if not hidden or paving.mesh == null:
		problem = "The cobble did not make way for the pad and return."
	else:
		var heights: Dictionary[Vector2i, float] = {}
		for v: Vector3 in paving.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if v.y - RoadSurface.ground_m(Vector2(v.x, v.z), farm.dug, heights) > 0.025:
				problem = "The cobble is still at the height of the removed pad."
				break
	Terrain.level_points = saved
	farm.free()
	paving.free()
	return problem


func _restored(world: RefCounted, farm: Node) -> String:
	var plazas := farm.find_child("StationPlazas", true, false) as StationPlazas
	var paving := plazas._floor
	var cells: Array[Vector2i] = []
	for k: int in paving.tiles.size():
		var cell: Vector2i = paving.tiles[k].cell
		if paving.shown[k] and not cells.has(cell) and not StationPlazas.is_plaza_cell(cell):
			cells.append(cell)
			if cells.size() == 5:
				break
	if cells.size() < 5:
		return "Too little paving for five old edits."
	# Cover the far end of a rotated path, away from its origin.
	var origin := cells[0] - Vector2i.DOWN
	var planted := Vector3i(cells[1].x, 0, cells[1].y)
	var tilled := Vector3i(cells[2].x, 0, cells[2].y)
	GameState.structures[origin] = {"kind": "wide_path", "rot": 1, "wear": 0, "day_built": 0, "repaired_day": -1, "upgraded": false}
	GameState.plantings[planted] = FrontTests.WEED.duplicate()
	GameState.tilled_cells[tilled] = true
	GameState.dug[cells[3]] = 1
	GameState.stone_pieces[cells[4]] = StonePieces.CHANNEL
	var snapshot := SaveGame.snapshot()
	var problem := SaveGame.restore(snapshot.duplicate(true))
	if problem != "":
		return problem
	await world._frames(4)
	for key: String in ["structures", "plantings", "tilled_cells", "dug", "stone_pieces"]:
		if GameState.get(key) != snapshot.farm[key]:
			return "Loading the paving changed %s." % key
	for cell: Vector2i in cells:
		if _covers(paving, cell):
			return "Scenery covers the saved work in %s." % cell
	GameState.structures.erase(origin)
	GameState.plantings.erase(planted)
	GameState.tilled_cells.erase(tilled)
	GameState.dug.erase(cells[3])
	GameState.stone_pieces.erase(cells[4])
	GameState.structures_changed.emit()
	await world._frames()
	for cell: Vector2i in cells:
		if not _covers(paving, cell):
			return "Nothing came back in %s." % cell
	return ""


func test_host_guest_and_late_joiner_leave_the_same_hole() -> String:
	var net := Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var host := _view(farm)
		var problem := _joined(net, farm, guest, host)
		host.free()
		return problem)


func _joined(net: Net, farm: Node, guest: Node, host: MarketFloor) -> String:
	var east: Array[Vector2i] = []
	for i: int in host.tiles.size():
		if host.shown[i] and host.tiles[i].at.x > -4.0 and not east.has(host.tiles[i].cell):
			east.append(host.tiles[i].cell)
	if east.size() < 3:
		return "Too little paving by the shuttle for a hole, a path and a crop."
	var cell := east[0]
	farm.dug[cell] = 1
	farm.structures[east[1]] = {"kind": "path", "rot": 0, "wear": 0, "day_built": 0, "repaired_day": -1, "upgraded": false}
	var plot := Vector3i(east[2].x, 0, east[2].y)
	farm.tilled_cells[plot] = true
	farm.plantings[plot] = FrontTests.WEED.duplicate()
	farm.terrain_changed.emit()
	net._host_sync.send_farm()
	if not net._both(func() -> bool: return guest.commands.state.dug.has(cell)):
		return "The first guest never got the hole."
	var late: Node = net._join()
	if late == null:
		return "The late guest did not join."
	host.refresh(farm, StationPlazas._market_work(farm), [], [])
	for peer: Node in [guest, late]:
		var copy := _view(peer.commands.state)
		var same := host.tiles == copy.tiles and host.shown == copy.shown and host.spans == copy.spans and host.hung == copy.hung
		var covered := false
		for changed: Vector2i in east.slice(0, 3):
			if _covers(copy, changed) or _covers(host, changed):
				covered = true
		copy.free()
		if not same or covered:
			return "The peers disagree or still cover work on the east side."
	return ""


func test_lights_and_guest_morning_follow_the_clock() -> String:
	var old := [GameClock.elapsed_days, GameClock._host_days, GameClock._host_limit, GameClock.paused, FarmCommands.guest]
	var day := 1
	while Weather.storm_on(GameState.world_seed, day) or Weather.storm_on(GameState.world_seed, day + 1):
		day += 1
	FarmCommands.guest = true
	GameClock.follow(GameClock.elapsed_at_hour(day, 12.0), GameClock.seconds_per_day, true)
	var plazas := StationPlazas.new()
	plazas._build_market()
	var paint := plazas._floor.material_override as ShaderMaterial
	var problem := ""
	for sample: Array in [[day, 12.0, false], [day, 23.0, true], [day + 1, 12.0, false]]:
		GameClock.follow(GameClock.elapsed_at_hour(sample[0], sample[1]), GameClock.seconds_per_day, true)
		plazas._process(RoadLamps.POLL_S)
		var glow: float = paint.get_shader_parameter("glow")
		if (glow > 0.0) != sample[2] or plazas._market_day != sample[0]:
			problem = "The guest has the wrong day or light at %s." % GameClock.format_now()
	plazas.free()
	GameClock.elapsed_days = old[0]
	GameClock._host_days = old[1]
	GameClock._host_limit = old[2]
	GameClock.paused = old[3]
	FarmCommands.guest = old[4]
	return problem
