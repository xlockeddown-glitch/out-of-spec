extends RefCounted
## The laundry pod's ground (slice 416): flat, open, off everything else on every farm,
## and kept clear of digging and building, also on farms from before it. The yard of slice
## 418 joins it on the north, so every check here is about both.

const GameStateScript := preload("res://scripts/autoload/GameState.gd")
const Patch: GDScript = preload("res://tests/test_claim_patch.gd")
const SEEDS: int = 50
const QUEST_GAP_M: float = 15.0
const FLAT_M: float = 0.35  # [PLACEHOLDER] most the ground may rise across the whole site.


func _cells(grow: float = 0.0) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for site: Rect2 in GroundfallCamp.landmark_footprints().values():
		var foot: Rect2 = site.grow(grow)
		for x: int in range(floori(foot.position.x / Terrain.CELL_M), ceili(foot.end.x / Terrain.CELL_M)):
			for z: int in range(floori(foot.position.y / Terrain.CELL_M), ceili(foot.end.y / Terrain.CELL_M)):
				out.append(Vector2i(x, z))
	return out


## Both sites, as one: they share an edge and a width.
func _ground() -> Rect2:
	return GroundfallCamp.footprint().merge(GroundfallCamp.YARD)


func test_the_yard_joins_the_camp() -> String:
	var foot: Rect2 = GroundfallCamp.footprint()
	return "" if is_equal_approx(_ground().get_area(), foot.get_area() + GroundfallCamp.YARD.get_area()) else "The yard should share the camp's north edge."


func test_the_site_is_clear_of_landmarks_roads_pads_and_water() -> String:
	var foot: Rect2 = _ground()
	var edge: float = float(Terrain.HALF_M)
	if not Rect2(-edge, -edge, edge * 2.0, edge * 2.0).encloses(foot.grow(5.0)):
		return "The site is too near the edge of the map: %s" % foot
	var others: Dictionary[String, Rect2] = Patch.new()._others()
	for more: Dictionary in [ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints()]:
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
	var near: Rect2 = _ground().grow(2.0)
	for x: int in range(floori(near.position.x), ceili(near.end.x) + 1):
		for z: int in range(floori(near.position.y), ceili(near.end.y) + 1):
			if DrawnPaths.on_drawn_path(Vector2(x, z)):
				return "A path is drawn at (%d, %d)." % [x, z]
	return ""


func test_the_site_is_flat_open_ground() -> String:
	var low: float = INF
	var high: float = -INF
	for cell: Vector2i in _cells():
		var here: float = Terrain.height((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M, {}, true)
		low = minf(low, here)
		high = maxf(high, here)
	return "" if high - low <= FLAT_M else "The ground rises %.2f m across the site." % (high - low)


func test_the_site_is_15_m_from_every_other_quest_place() -> String:
	var foot: Rect2 = _ground()
	# The crack belongs to the camp and needs room beside the yard.
	if foot.grow(3.0).intersects(CupboardCrack.footprint()):
		return "The camp rock is too close to the yard."
	var places: Dictionary[String, Vector2] = { "claim": ClaimCase.CENTER, "ruin": ColonyRuin.ENTRANCE_AT, "shed": MaybeShed.ENTRANCE_AT,
		"pump": RiverPump.PUMP_AT, "meter": RiverPump.METER_AT, "relay": Terrain.RELAY, "terminal": Shuttle.TERMINAL_AT,
		"landing slab": LandingDressing.SLAB_AT, "door": DoorGrease.spot() }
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
			return "The %s is only %.1f m from the pod." % [label, gap]
	return ""


func test_no_farm_has_ore_or_rocks_under_the_pod() -> String:
	var bad: Array[String] = []
	for world_seed: int in range(1, SEEDS + 1):
		for cell: Vector2i in OrePocket.cells(world_seed):
			if GroundfallCamp.on_footprint(cell):
				bad.append("seed %d ore at %s" % [world_seed, cell])
		var rocks: Dictionary[Vector2i, HillDressing.Rock] = HillDressing.rocks(world_seed)
		for rock: Vector2i in rocks:
			var half: Vector2 = HillDressing.rock_half_m(rock, world_seed)
			if GroundfallCamp.covers(Vector2(rock), maxf(half.x, half.y)):
				bad.append("seed %d rock at %s" % [world_seed, rock])
	OrePocket.reset()
	return "" if bad.is_empty() else "%d things are under the pod: %s" % [bad.size(), ", ".join(bad.slice(0, 6))]


func test_scatter_plants_and_road_edges_keep_off_the_site() -> String:
	var foot: Rect2 = _ground()
	for world_seed: int in range(1, 6):
		for plant: HillDressing.Placed in HillDressing.plants(world_seed):
			if GroundfallCamp.covers(Vector2(plant.at.x, plant.at.z), plant.half_m()):
				return "Seed %d grows a plant on the site at %s." % [world_seed, plant.at]
		for prop: Dictionary in SurfaceScatter.props(world_seed):
			if GroundfallCamp.covers(prop["at"]):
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
	for spot: Vector2 in [GroundfallCase.CENTER, GroundfallCamp.POD_AT, GroundfallCamp.PLANTER_AT, GroundfallCase.CENTER + Vector2(-5.5, 5.5),
			VoteCase.TABLE_AT, GroundfallCamp.HUTS_AT[0], GroundfallCamp.HUTS_AT[2]]:
		var cell: Vector2i = Terrain.cell_at(spot)
		var at := Vector3i(cell.x, 0, cell.y)
		for answer: String in [farm.dig_problem(cell), Terrain.dig_problem(cell, {}, farm.world_seed, {}), farm.place_stone(at, StonePieces.PAD),
				farm.preview_structure(at, "fence", 0), farm.place_structure(at, "fence", 0)]:
			if problem == "" and answer != GroundfallCamp.DIG_REFUSAL:
				problem = "The pod's ground at %s answered '%s'." % [spot, answer]
	if problem == "" and GroundfallCamp.on_footprint(Terrain.cell_at(GroundfallCase.CENTER + Vector2(10, 0))):
		problem = "The ground round the site should stay open."
	farm.free()
	return problem


## A farm from before the pod may have built on its ground: it gets everything back, once.
func test_an_old_farm_that_built_there_gets_it_all_back() -> String:
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(416)
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	RiverSave.settle(farm)  # what any new farm moves goes first, so only what is built here counts
	var hole: Vector2i = Terrain.cell_at(GroundfallCamp.PLANTER_AT)
	var fence: Vector2i = Terrain.cell_at(GroundfallCamp.POD_AT)
	var wall: Vector2i = Terrain.cell_at(GroundfallCamp.SHELTER_AT)
	var outside: Vector2i = Terrain.cell_at(GroundfallCase.CENTER + Vector2(12, 0))
	farm.dug[hole] = 2
	farm.dug[outside] = 1
	farm.structures[fence] = { "kind": "fence", "rot": 0, "wear": 0 }
	farm.stone_pieces[wall] = StonePieces.WALL
	farm.stone = 5
	var parked := Transform3D(Basis.IDENTITY, Vector3(GroundfallCase.CENTER.x, 0, GroundfallCase.CENTER.y))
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
	elif farm.phone_count != phoned + 1 or not RiverSave.CAMP_PHONE_TEXT in farm.phone_log:
		problem = "One message should say so."
	elif RiverSave.settle(farm) != 0 or farm.phone_count != phoned + 1:
		problem = "A second load should change nothing."
	farm.free()
	FarmCommands.guest = guest
	return problem


func test_the_camp_stands_on_its_own_ground() -> String:
	var camp: GroundfallCamp = GroundfallCamp.build()
	var problem: String = ""
	var foot: Rect2 = _ground()
	var bodies: Array[Node] = camp.find_children("*", "StaticBody3D", true, false)
	for body: Node in bodies:
		var size: Vector3 = ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
		var piece := body.get_parent() as Node3D
		var reach: float = Vector2(size.x, size.z).length() * 0.5
		if not foot.grow(-reach).has_point(Vector2(piece.position.x, piece.position.z)):
			problem = "%s sticks out of the kept ground." % piece.name
	if bodies.size() != 12:
		problem = "The pod, the shelter, the planter, three tables, five huts and the barometer are solid, got %d bodies." % bodies.size()
	for id: String in GroundfallCase.PEOPLE:
		if not camp._people.has(id) or not foot.has_point(GroundfallCamp.STAND_AT[id]) or GroundfallCamp.person_near(GroundfallCamp.STAND_AT[id]) != id:
			problem = "%s should have a spot at the camp." % id
		if GroundfallCamp.STAND_AT[id].distance_to(GroundfallCase.HATCH_AT) > GroundfallCase.num("REACH_M"):
			problem = "%s stands out of reach of the hatch." % id
	if camp.find_child("Gerald", true, false) == null:
		problem = "Gerald is missing."
	camp.free()
	return problem


func test_the_layout_sweep_knows_the_camps_solids() -> String:
	var fixed: Dictionary[Vector2i, String] = LayoutSweep.lane_context()["fixed"]
	for spot: Vector2 in [GroundfallCamp.POD_AT, GroundfallCamp.SHELTER_AT, GroundfallCamp.PLANTER_AT, VoteCase.TABLE_AT, GroundfallCamp.HUTS_AT[4]]:
		if not str(fixed.get(Terrain.cell_at(spot), "")).begins_with("Solid/"):
			return "The sweep sees '%s' at %s, not a solid." % [fixed.get(Terrain.cell_at(spot), ""), spot]
	return ""
