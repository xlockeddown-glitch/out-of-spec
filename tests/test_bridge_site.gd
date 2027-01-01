extends RefCounted
## The bridge's ground (slice 421): flat, open, off everything else on every farm, kept clear of
## digging and building, also on farms from before it, and every solid inside it.

const GameStateScript := preload("res://scripts/autoload/GameState.gd")
const Patch: GDScript = preload("res://tests/test_claim_patch.gd")
const SEEDS: int = 50
const QUEST_GAP_M: float = 15.0
const FLAT_M: float = 0.35  # [PLACEHOLDER] most the ground may rise under the deck.


func _cells(grow: float = 0.0) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var foot: Rect2 = SticksBridge.footprint().grow(grow)
	for x: int in range(floori(foot.position.x / Terrain.CELL_M), ceili(foot.end.x / Terrain.CELL_M)):
		for z: int in range(floori(foot.position.y / Terrain.CELL_M), ceili(foot.end.y / Terrain.CELL_M)):
			out.append(Vector2i(x, z))
	return out


func test_the_site_is_clear_of_landmarks_roads_pads_and_water() -> String:
	var foot: Rect2 = SticksBridge.footprint()
	var edge: float = float(Terrain.HALF_M)
	if not Rect2(-edge, -edge, edge * 2.0, edge * 2.0).encloses(foot.grow(5.0)):
		return "The site is too near the edge of the map: %s" % foot
	var others: Dictionary[String, Rect2] = Patch.new()._others()
	for more: Dictionary in [{ "BShiftHatch": BShiftHatch.footprint() }, ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(), GroundfallCamp.landmark_footprints()]:
		for label: String in more:
			others[label] = more[label]
	for label: String in others:
		if foot.intersects(others[label]):
			return "The site %s overlaps the landmark %s." % [foot, label]
	for cell: Vector2i in _cells():
		var at: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
		if BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + 1.0:
			return "A road runs through the site at %s." % at
		if BiomeMarkers.is_pad_cell(cell) or BiomeMarkers.is_blocked_cell(cell) or BiomeData.is_plaza_cell(cell):
			return "A pad or plaza is on the site at %s." % at
		if Terrain.is_near_water(cell) or Terrain.in_old_land(cell):
			return "The site touches water or the old land at %s." % at
	return ""


func test_no_path_or_doorstep_is_drawn_near_the_site() -> String:
	var near: Rect2 = SticksBridge.footprint().grow(2.0)
	for x: int in range(floori(near.position.x), ceili(near.end.x) + 1):
		for z: int in range(floori(near.position.y), ceili(near.end.y) + 1):
			if DrawnPaths.on_drawn_path(Vector2(x, z)):
				return "A path is drawn at (%d, %d)." % [x, z]
	return ""


func test_the_ground_under_the_deck_is_flat() -> String:
	var low_high: Vector2 = SticksBridge._low_high()
	if low_high.y - low_high.x > FLAT_M:
		return "The ground rises %.2f m under the deck." % (low_high.y - low_high.x)
	# The ramps are no steeper than a walker can climb.
	var rect: Rect2 = SticksBridge.deck_rect()
	for z: float in [rect.position.y, rect.end.y]:
		var tilt: float = rad_to_deg(atan2(SticksBridge.deck_top() - SticksBridge.surface_y(Vector2(SticksBridge.DECK_X, z)), SticksBridge.RAMP_M))
		if tilt > 20.0 or tilt < 1.0:
			return "The ramp at z %.0f is %.0f degrees." % [z, tilt]
	return ""


func test_the_site_is_15_m_from_every_other_quest_place() -> String:
	var foot: Rect2 = SticksBridge.footprint()
	var places: Dictionary[String, Vector2] = { "claim": ClaimCase.CENTER, "ruin": ColonyRuin.ENTRANCE_AT, "shed": MaybeShed.ENTRANCE_AT,
		"pump": RiverPump.PUMP_AT, "meter": RiverPump.METER_AT, "relay": Terrain.RELAY, "terminal": Shuttle.TERMINAL_AT,
		"laundry pod": GroundfallCase.CENTER, "landing slab": LandingDressing.SLAB_AT, "door": DoorGrease.spot() }
	# Every gate, pad and stop on the station's own map as well.
	for district: Dictionary in StationLayout.districts():
		for site: String in district.get("sites", []):
			places[site] = StationLayout.site_at(site)
	if not places.has("polar_pad"):
		return "The station's map no longer lists the polar gate."
	for label: String in places:
		var at: Vector2 = places[label]
		var gap: float = at.distance_to(at.clamp(foot.position, foot.end))
		if gap < QUEST_GAP_M:
			return "The %s is only %.1f m from the bridge." % [label, gap]
	return ""


func test_no_farm_has_ore_or_rocks_under_the_hatch() -> String:
	var bad: Array[String] = []
	for world_seed: int in range(1, SEEDS + 1):
		for cell: Vector2i in OrePocket.cells(world_seed):
			if BShiftHatch.on_footprint(cell):
				bad.append("seed %d ore at %s" % [world_seed, cell])
		var rocks: Dictionary[Vector2i, HillDressing.Rock] = HillDressing.rocks(world_seed)
		for rock: Vector2i in rocks:
			var half: Vector2 = HillDressing.rock_half_m(rock, world_seed)
			if BShiftHatch.covers(Vector2(rock), maxf(half.x, half.y)):
				bad.append("seed %d rock at %s" % [world_seed, rock])
	OrePocket.reset()
	return "" if bad.is_empty() else "%d things are by the hatch: %s" % [bad.size(), ", ".join(bad.slice(0, 6))]


func test_scatter_plants_and_road_edges_keep_off_the_site() -> String:
	var foot: Rect2 = SticksBridge.footprint()
	for world_seed: int in range(1, 6):
		for plant: HillDressing.Placed in HillDressing.plants(world_seed):
			if BShiftHatch.covers(Vector2(plant.at.x, plant.at.z), plant.half_m()):
				return "Seed %d grows a plant on the site at %s." % [world_seed, plant.at]
		for prop: Dictionary in SurfaceScatter.props(world_seed):
			if BShiftHatch.covers(prop["at"]):
				return "Seed %d scatters %s on the site at %s." % [world_seed, prop["kind"], prop["at"]]
		for prop: Dictionary in BigScatter.props(world_seed):
			var size: Vector3 = prop["size"]
			if foot.intersects(LandmarkDressing.footprint(prop["at"], Vector2(size.x, size.z))):
				return "Seed %d puts a big %s on the site at %s." % [world_seed, prop["kind"], prop["at"]]
		for piece: Dictionary in RoadEdges.pieces(world_seed):
			if foot.intersects(piece["foot"]):
				return "Seed %d puts a road edge piece on the site at %s." % [world_seed, piece["at"]]
	return ""


func test_dig_and_build_are_refused() -> String:
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	var problem: String = ""
	for spot: Vector2 in [BridgeCase.CENTER, SticksBridge.HUT_AT, Vector2(SticksBridge.DECK_X, SticksBridge.SPAN_SOUTH - 3.0), Vector2(79, -34)]:
		var cell: Vector2i = Terrain.cell_at(spot)
		var at := Vector3i(cell.x, 0, cell.y)
		for answer: String in [farm.dig_problem(cell), Terrain.dig_problem(cell, {}, farm.world_seed, {}), farm.place_stone(at, StonePieces.PAD),
				farm.preview_structure(at, "fence", 0), farm.place_structure(at, "fence", 0)]:
			if problem == "" and answer != BShiftHatch.DIG_REFUSAL:
				problem = "The hatch's ground at %s answered '%s'." % [spot, answer]
	if problem == "" and BShiftHatch.on_footprint(Terrain.cell_at(BridgeCase.CENTER + Vector2(10, 0))):
		problem = "The ground round the site should stay open."
	farm.free()
	return problem


## A farm from before the hatch may have built on its ground: it gets everything back, once.
func test_an_old_farm_that_built_there_gets_it_all_back() -> String:
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(421)
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	RiverSave.settle(farm)  # what any new farm moves goes first, so only what is built here counts
	var hole: Vector2i = Terrain.cell_at(BridgeCase.CENTER)
	var fence: Vector2i = Terrain.cell_at(SticksBridge.HUT_AT)
	var wall: Vector2i = Terrain.cell_at(Vector2(SticksBridge.DECK_X, SticksBridge.SPAN_SOUTH))
	var outside: Vector2i = Terrain.cell_at(BridgeCase.CENTER + Vector2(12, 0))
	farm.dug[hole] = 2
	farm.dug[outside] = 1
	farm.structures[fence] = { "kind": "fence", "rot": 0, "wear": 0 }
	farm.stone_pieces[wall] = StonePieces.WALL
	farm.stone = 5
	var parked := Transform3D(Basis.IDENTITY, Vector3(BridgeCase.CENTER.x, 0, BridgeCase.CENTER.y))
	farm.rover_transforms[farm.ROVER] = parked
	var phoned: int = farm.phone_count
	var settled: int = RiverSave.settle(farm)
	var stone: int = 5 + int(Structures.cost_of("fence").get("stone", 0)) + StonePieces.cost(StonePieces.WALL)
	var problem: String = ""
	if settled != 3 or farm.dug.has(hole) or farm.structures.has(fence) or farm.stone_pieces.has(wall):
		problem = "The hole, fence and wall should go: %d settled." % settled
	elif farm.stone != stone:
		problem = "There should be %d stone back, got %d." % [stone, farm.stone]
	elif not farm.dug.has(outside):
		problem = "A hole off the site is none of our business."
	elif farm.rover_transforms[farm.ROVER] != parked:
		problem = "A rover may stay parked there; the solids wait for it."
	elif farm.phone_count != phoned + 1 or not RiverSave.B_SHIFT_PHONE_TEXT in farm.phone_log:
		problem = "One message should say so."
	elif RiverSave.settle(farm) != 0 or farm.phone_count != phoned + 1:
		problem = "A second load should change nothing."
	farm.free()
	FarmCommands.guest = guest
	return problem


func test_every_solid_is_inside_the_site_and_off_the_people() -> String:
	var site: SticksBridge = SticksBridge.build()
	(Engine.get_main_loop() as SceneTree).root.add_child(site)
	var problem: String = ""
	var foot: Rect2 = SticksBridge.footprint()
	var bodies: Array[Node] = site.find_children("*", "StaticBody3D", true, false)
	if bodies.size() != 14:
		problem = "Hut, table, beam, deck, 8 posts, bar house and bench are solid, got %d." % bodies.size()
	for body: Node in bodies:
		for shape: Node in body.get_children():
			var node := shape as CollisionShape3D
			var box: AABB = node.global_transform * AABB(-(node.shape as BoxShape3D).size * 0.5, (node.shape as BoxShape3D).size)
			var flat := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			if not foot.encloses(flat):
				problem = "%s sticks out of the kept ground: %s" % [body.get_parent().name, flat]
			if body == site._deck_body:
				continue
			var spots: Dictionary = SticksBridge.TABLE_STANDS.merged({ "table": SticksBridge.TABLE_STAND_AT })
			if body.get_parent().get_parent() == site._bar:
				spots = SticksBridge.DECK_STANDS.merged({ "middle": Vector2(SticksBridge.DECK_X + 0.3, -49.0) })
			for who: String in spots:
				if flat.grow(0.3).has_point(spots[who]):
					problem = "%s stands in %s." % [who, body.get_parent().name]
	site.free()
	return problem


## A tea trolley's width beside the bar and the bench, and a walker's between the posts.
func test_nothing_narrows_the_bridge_too_far() -> String:
	var east: float = SticksBridge.DECK_X + SticksBridge.DECK_HALF_X
	var bar: float = SticksBridge.BAR_AT.x + SticksBridge.BAR_SIZE.x * 0.5
	var bench: float = SticksBridge.BENCH_AT.x + SticksBridge.BENCH_SIZE.x * 0.5
	if east - maxf(bar, bench) < 1.5:
		return "Only %.2f m is left past the bar." % (east - maxf(bar, bench))
	for i: int in range(1, SticksBridge.POST_XS.size()):
		var gap: float = SticksBridge.POST_XS[i] - SticksBridge.POST_XS[i - 1] - SticksBridge.POST_SIZE.x
		if gap < 0.8 or gap > 1.2:
			return "The posts are %.2f m apart." % gap
	return ""


func test_the_layout_sweep_knows_the_solids() -> String:
	var fixed: Dictionary[Vector2i, String] = LayoutSweep.lane_context()["fixed"]
	for spot: Vector2 in [SticksBridge.HUT_AT, BridgeCase.TABLE_AT, BridgeCase.CENTER]:
		if not str(fixed.get(Terrain.cell_at(spot), "")).begins_with("Solid/"):
			return "The sweep sees '%s' at %s, not a solid." % [fixed.get(Terrain.cell_at(spot), ""), spot]
	return ""


## On foot from the rover's parking spot at home, over ground nobody has changed: to the hatch,
## the table and the far end of the bridge, with every solid of this site in the way. The north
## end is walked to from the table in test_bridge_ui.gd: the sweep's cells are a rover wide.
func test_everything_can_be_walked_to() -> String:
	var fixed: Dictionary[Vector2i, String] = LayoutSweep.lane_context()["fixed"]
	var from: Vector2i = Terrain.cell_at(Vector2(30, 0))
	var rect: Rect2 = SticksBridge.deck_rect()
	var goals: Dictionary[String, Vector2i] = { "hatch": Terrain.cell_at(SticksCase.DOOR_AT), "table": Terrain.cell_at(SticksBridge.TABLE_STAND_AT),
		"south end": Terrain.cell_at(Vector2(SticksBridge.DECK_X, rect.position.y - 3.5)) }
	var queue: Array[Vector2i] = [from]
	var seen: Dictionary[Vector2i, bool] = { from: true }
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for by: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + by
			if seen.has(next) or fixed.has(next) or Terrain.is_near_water(next) or not Rect2i(-20, -80, 160, 130).has_point(Vector2i(Vector2(next) * Terrain.CELL_M)):
				continue
			var step: float = Terrain.height(Vector2(next) * Terrain.CELL_M, {}, true) - Terrain.height(Vector2(cell) * Terrain.CELL_M, {}, true)
			if absf(step) <= Terrain.CELL_M:
				seen[next] = true
				queue.append(next)
	for goal: String in goals:
		var near: bool = goal == "table" and LayoutSweep._has_approach(seen, SticksBridge.TABLE_STAND_AT)
		if not seen.has(goals[goal]) and not near:
			return "No way on foot from the farm to the %s at %s (%s there)." % [goal, goals[goal], fixed.get(goals[goal], "nothing")]
	return "" if BridgeCase.TABLE_AT.distance_to(SticksBridge.TABLE_STAND_AT) <= BridgeCase.num("REACH_M") else "The way to the table ends out of reach."
