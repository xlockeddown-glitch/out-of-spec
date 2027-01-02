extends RefCounted
## Where the Quills' ship lands (slice 408): exactly 40 m due east of the colony datum, flat,
## open, off everything else on every farm, and kept clear of digging and building, also on
## farms from before it.

const GameStateScript := preload("res://scripts/autoload/GameState.gd")
const Patch: GDScript = preload("res://tests/test_claim_patch.gd")
const SEEDS: int = 50
const QUEST_GAP_M: float = 15.0
const FLAT_M: float = 0.35  # [PLACEHOLDER] most the ground may rise across the whole site.


func _cells(grow: float = 0.0) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var foot: Rect2 = QuillShip.footprint().grow(grow)
	for x: int in range(floori(foot.position.x / Terrain.CELL_M), ceili(foot.end.x / Terrain.CELL_M)):
		for z: int in range(floori(foot.position.y / Terrain.CELL_M), ceili(foot.end.y / Terrain.CELL_M)):
			out.append(Vector2i(x, z))
	return out


func test_the_ship_lands_40_m_due_east_of_the_datum() -> String:
	var off: Vector2 = SecondCase.LANDING - SecondCase.DATUM
	if off != Vector2(40.0, 0.0) or SurveyCase.SHIFT != off:
		return "The ship should stand exactly 40 m east of the datum and not a step north or south: %s" % off
	if QuillShip.footprint().get_center() != SecondCase.LANDING:
		return "The kept ground should be centred on the landing spot."
	# A clock that is out moves a fix east or west only, at 240 m for each second.
	if not is_equal_approx(SecondCase.east_m(1.0), SecondCase.GROUND_M_PER_S) or absf(SecondCase.error_for_m(40.0) - 0.17) > 0.005:
		return "40 m should take a clock about 0.17 s out."
	return ""


func test_the_site_is_clear_of_landmarks_roads_pads_and_water() -> String:
	var foot: Rect2 = QuillShip.footprint()
	var edge: float = float(Terrain.HALF_M)
	if not Rect2(-edge, -edge, edge * 2.0, edge * 2.0).encloses(foot.grow(5.0)):
		return "The site is too near the edge of the map: %s" % foot
	var others: Dictionary[String, Rect2] = Patch.new()._others()
	for more: Dictionary in [ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(), GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(), QuietHouseDoor.landmark_footprints(),
			BurrowEndDoor.landmark_footprints(), UmbraCamp.landmark_footprints()]:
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
	var near: Rect2 = QuillShip.footprint().grow(2.0)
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
	var foot: Rect2 = QuillShip.footprint()
	var places: Dictionary[String, Vector2] = { "claim": ClaimCase.CENTER, "ruin": ColonyRuin.ENTRANCE_AT, "shed": MaybeShed.ENTRANCE_AT,
		"pump": RiverPump.PUMP_AT, "meter": RiverPump.METER_AT, "relay": Terrain.RELAY, "terminal": Shuttle.TERMINAL_AT,
		"laundry pod": GroundfallCase.CENTER, "landing slab": LandingDressing.SLAB_AT, "door": DoorGrease.spot(), "b shift": SticksCase.HATCH_AT }
	# The bridge's centre and table, and every place the coffee truck parks.
	places["bridge"] = BridgeCase.CENTER
	places["bridge table"] = BridgeCase.TABLE_AT
	for stop: Dictionary in CoffeeTruck.stops():
		places["coffee truck stop " + str(stop["id"])] = stop["at"]
	# Every gate, pad and stop on the station's own map as well.
	for district: Dictionary in StationLayout.districts():
		for site: String in district.get("sites", []):
			places[site] = StationLayout.site_at(site)
	if not places.has("polar_pad"):
		return "The station's map no longer lists the polar gate."
	places.erase("quill_ship")
	places["quiet house"] = QuietCase.CENTER
	places["burrow end"] = BurrowCase.CENTER
	places["umbra camp"] = UmbraCamp.CENTER
	for label: String in places:
		var at: Vector2 = places[label]
		var gap: float = at.distance_to(at.clamp(foot.position, foot.end))
		if gap < QUEST_GAP_M:
			return "The %s is only %.1f m from the ship." % [label, gap]
	return ""


func test_no_farm_has_ore_or_rocks_under_the_ship() -> String:
	# cells() and rocks() keep the last draw, including pockets a lot moved.
	OrePocket.reset()
	HillDressing.reset()
	var bad: Array[String] = []
	for world_seed: int in range(1, SEEDS + 1):
		for cell: Vector2i in OrePocket.cells(world_seed):
			if QuillShip.on_footprint(cell):
				bad.append("seed %d ore at %s" % [world_seed, cell])
		var rocks: Dictionary[Vector2i, HillDressing.Rock] = HillDressing.rocks(world_seed)
		for rock: Vector2i in rocks:
			var half: Vector2 = HillDressing.rock_half_m(rock, world_seed)
			if QuillShip.covers(Vector2(rock), maxf(half.x, half.y)):
				bad.append("seed %d rock at %s" % [world_seed, rock])
	OrePocket.reset()
	return "" if bad.is_empty() else "%d things are by the ship: %s" % [bad.size(), ", ".join(bad.slice(0, 6))]


## The ship only shows once the quest opens, so the message about the cleared ground must not
## send anyone to look for one. Not even an ore pocket may be dug there (the rover's drill
## passes pad_ok), or the hole would be filled and the message sent again at every load.
func test_the_cleared_ground_message_names_no_ship_and_nothing_digs_there() -> String:
	var text: String = SecondCase.line("settle_phone").to_lower()
	for word: String in ["ship", "landed", "quill", "captain", "visitor"]:
		if word in text:
			return "The message gives the ship away: '%s'." % word
	if not "north-east" in text or SecondCase.LANDING.x <= 0.0 or SecondCase.LANDING.y >= 0.0:
		return "The ground is north-east of the farm and the message should say so."
	var none: Dictionary[Vector2i, int] = {}
	var cell: Vector2i = Terrain.cell_at(SecondCase.LANDING)
	for pad_ok: bool in [false, true]:
		if Terrain.dig_problem(cell, none, GameState.world_seed, {}, pad_ok) != QuillShip.dig_refusal():
			return "Digging on the landing ground should be refused (pad_ok %s)." % pad_ok
	return ""


## The Frost Flats' own rocks, vents, pools and ridges are placed per farm: none may land here.
func test_no_farm_has_frost_features_under_the_ship() -> String:
	FrostDressing.reset()
	var foot: Rect2 = QuillShip.footprint()
	var bad: Array[String] = []
	for world_seed: int in range(0, SEEDS + 1):
		var feet: Dictionary[String, Rect2] = FrostDressing.feature_footprints(world_seed)
		for label: String in feet:
			if feet[label].intersects(foot):
				bad.append("seed %d %s" % [world_seed, label])
	FrostDressing.reset()
	return "" if bad.is_empty() else "%d frost features are by the ship: %s" % [bad.size(), ", ".join(bad.slice(0, 6))]


func test_scatter_plants_and_road_edges_keep_off_the_site() -> String:
	HillDressing.reset()
	SurfaceScatter.reset()
	BigScatter.reset()
	RoadEdges.reset()
	var foot: Rect2 = QuillShip.footprint()
	for world_seed: int in range(1, 6):
		for plant: HillDressing.Placed in HillDressing.plants(world_seed):
			if QuillShip.covers(Vector2(plant.at.x, plant.at.z), plant.half_m()):
				return "Seed %d grows a plant on the site at %s." % [world_seed, plant.at]
		for prop: Dictionary in SurfaceScatter.props(world_seed):
			if QuillShip.covers(prop["at"]):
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
	for spot: Vector2 in [SecondCase.LANDING, SecondCase.spot("ondine"), SecondCase.spot("pim"), SecondCase.LANDING + Vector2(-5.5, -4.5)]:
		var cell: Vector2i = Terrain.cell_at(spot)
		var at := Vector3i(cell.x, 0, cell.y)
		for answer: String in [farm.dig_problem(cell), Terrain.dig_problem(cell, {}, farm.world_seed, {}), farm.place_stone(at, StonePieces.PAD),
				farm.preview_structure(at, "fence", 0), farm.place_structure(at, "fence", 0)]:
			if problem == "" and answer != QuillShip.dig_refusal():
				problem = "The landing ground at %s answered '%s'." % [spot, answer]
	if problem == "" and QuillShip.on_footprint(Terrain.cell_at(SecondCase.LANDING + Vector2(10, 0))):
		problem = "The ground round the site should stay open."
	farm.free()
	return problem


## A farm from before the ship may have built on its ground: it gets everything back, once.
func test_an_old_farm_that_built_there_gets_it_all_back() -> String:
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(408)
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	RiverSave.settle(farm)  # what any new farm moves goes first, so only what is built here counts
	var hole: Vector2i = Terrain.cell_at(SecondCase.spot("ondine"))
	var fence: Vector2i = Terrain.cell_at(SecondCase.LANDING)
	var wall: Vector2i = Terrain.cell_at(SecondCase.spot("pim"))
	var outside: Vector2i = Terrain.cell_at(SecondCase.LANDING + Vector2(12, 0))
	farm.dug[hole] = 2
	farm.dug[outside] = 1
	farm.structures[fence] = { "kind": "fence", "rot": 0, "wear": 0 }
	farm.stone_pieces[wall] = StonePieces.WALL
	farm.stone = 5
	var parked := Transform3D(Basis.IDENTITY, Vector3(SecondCase.LANDING.x, 0, SecondCase.LANDING.y))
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
	elif farm.phone_count != phoned + 1 or not SecondCase.line("settle_phone") in farm.phone_log:
		problem = "One message should say so."
	elif RiverSave.settle(farm) != 0 or farm.phone_count != phoned + 1:
		problem = "A second load should change nothing."
	farm.free()
	FarmCommands.guest = guest
	return problem


func test_the_ship_and_crew_stand_on_the_kept_ground() -> String:
	var site: QuillShip = QuillShip.build()
	var problem: String = ""
	var foot: Rect2 = QuillShip.footprint()
	var bodies: Array[Node] = site.find_children("*", "StaticBody3D", true, false)
	if bodies.size() != 2 + SecondCase.CREW.size():
		problem = "The ship, the breakfast table and the three are solid, got %d bodies." % bodies.size()
	for body: Node in bodies:
		var size: Vector3 = ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
		var piece := body.get_parent() as Node3D
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
			var at: Vector3 = piece.transform * Vector3(corner.x * size.x * 0.5, 0, corner.y * size.z * 0.5)
			if not foot.has_point(Vector2(at.x, at.z)):
				problem = "%s sticks out of the kept ground at %s." % [piece.name, at]
	for who: String in SecondCase.CREW:
		var at: Vector2 = SecondCase.spot(who)
		if at.distance_to(SecondCase.LANDING) < 3.2 or site.find_child(who.capitalize(), true, false) == null:
			problem = "%s should stand clear of the hull." % who
		for other: String in SecondCase.CREW:
			if other != who and at.distance_to(SecondCase.spot(other)) < 2.0:
				problem = "%s and %s stand on each other's toes." % [who, other]
	if site.find_child("BentLeg", true, false) == null and site.find_child("Model", true, false) == null:
		problem = "The ship should have its bent leg."
	if site.ondine == null or site.ondine.npc_id != SecondCase.NPC:
		problem = "The captain should be a full character."
	site.free()
	return problem


func test_each_of_the_crew_has_one_name_over_their_head() -> String:
	var ship: QuillShip = QuillShip.build()
	var wrong: String = ""
	for who: String in SecondCase.CREW:
		var figure: Node = ship._site.get_node(who.capitalize())
		var tags: Array[Node] = figure.find_children("NameTag", "", true, false)
		if tags.size() != 1:
			wrong = "%s has %d names" % [who, tags.size()]
			break
		var tag := tags[0] as NameTag
		# The captain is a full character: NpcFigure places her name.
		if tag == null or not who.capitalize() in tag.text or not tag.yields or (who != SecondCase.NPC and tag.position.y < QuillShip.CREW_SIZES[who].y):
			wrong = "%s's name is wrong or not over their head" % who
			break
	ship.free()
	return wrong


func test_the_layout_sweep_knows_the_solid() -> String:
	var fixed: Dictionary[Vector2i, String] = LayoutSweep.lane_context()["fixed"]
	for spot: Vector2 in [SecondCase.LANDING]:
		if not str(fixed.get(Terrain.cell_at(spot), "")).begins_with("Solid/"):
			return "The sweep sees '%s' at %s, not a solid." % [fixed.get(Terrain.cell_at(spot), ""), spot]
	return ""


## On foot from the rover's parking spot at home to Ballast, over ground nobody has changed.
func test_the_ship_can_be_walked_to() -> String:
	var fixed: Dictionary[Vector2i, String] = LayoutSweep.lane_context()["fixed"]
	var from: Vector2i = Terrain.cell_at(Vector2(30, 0))
	var goal: Vector2i = Terrain.cell_at(SecondCase.spot(SecondCase.CLOCK_KEEPER) + Vector2(0.0, 1.5))
	var queue: Array[Vector2i] = [from]
	var seen: Dictionary[Vector2i, bool] = { from: true }
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell == goal:
			return ""
		for by: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + by
			if seen.has(next) or fixed.has(next) or Terrain.is_near_water(next) or not Rect2i(-70, -120, 160, 160).has_point(Vector2i(Vector2(next) * Terrain.CELL_M)):
				continue
			var step: float = Terrain.height(Vector2(next) * Terrain.CELL_M, {}, true) - Terrain.height(Vector2(cell) * Terrain.CELL_M, {}, true)
			if absf(step) <= Terrain.CELL_M:
				seen[next] = true
				queue.append(next)
	return "No way on foot from the farm to the ship."
