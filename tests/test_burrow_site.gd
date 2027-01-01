extends RefCounted
## Burrow End (slice 510): the glass house east of the farm, its footpath, its kept ground,
## the solid waiting for rovers and players, the door, and the room inside.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const Patch: GDScript = preload("res://tests/test_claim_patch.gd")
const Paths: GDScript = preload("res://tests/test_drawn_paths.gd")
const SEEDS: int = 50
## The Quiet House asks for 15 m round its ground. The coffee truck's mail stop (96, 41) is too near for
## that here, so this one measures from the house's walls and asks for 8 m.
const QUEST_GAP_M: float = 8.0
## The other sites may rise 0.35 m, and the longest of them, the Quills' ship, is 12 m. This ground is
## 20 m across and may be just as steep. [PLACEHOLDER]
const FLAT_M: float = 0.35 / 12.0 * 20.0
const ON_PATH := Vector2(80.0, 65.0)


func _cells(grow: float = 0.0) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var foot: Rect2 = BurrowEndDoor.footprint().grow(grow)
	for x: int in range(floori(foot.position.x / Terrain.CELL_M), ceili(foot.end.x / Terrain.CELL_M)):
		for z: int in range(floori(foot.position.y / Terrain.CELL_M), ceili(foot.end.y / Terrain.CELL_M)):
			out.append(Vector2i(x, z))
	return out


func test_the_site_is_clear_of_landmarks_roads_pads_and_water() -> String:
	var foot: Rect2 = BurrowEndDoor.footprint()
	var edge: float = float(Terrain.HALF_M)
	if not Rect2(-edge, -edge, edge * 2.0, edge * 2.0).encloses(foot.grow(5.0)):
		return "The site is too near the edge of the map: %s" % foot
	var others: Dictionary[String, Rect2] = Patch.new()._others()
	for more: Dictionary in [ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(),
			GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(), QuietHouseDoor.landmark_footprints(),
			QuillShip.landmark_footprints()]:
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


func test_the_site_is_flat_open_ground() -> String:
	var low: float = INF
	var high: float = -INF
	for cell: Vector2i in _cells():
		if not BurrowEndDoor.on_footprint(cell):  # The kept ground is round. Its corners stay open.
			continue
		var here: float = Terrain.height((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M, {}, true)
		low = minf(low, here)
		high = maxf(high, here)
	return "" if high - low <= FLAT_M else "The ground rises %.2f m across the site." % (high - low)


## The ground climbs towards the door. A floor at its height flickers, and a lower one has sand on it.
func test_the_floor_lies_over_the_ground_everywhere_in_the_house() -> String:
	var site: BurrowEndDoor = BurrowEndDoor.build()
	var soil: Node3D = site.find_child("Floor", true, false) as Node3D
	var top: float = -INF
	if soil != null:
		var block: MeshInstance3D = soil.get_child(0) as MeshInstance3D
		top = (soil.get_parent() as Node3D).position.y + soil.position.y + block.position.y + block.get_aabb().end.y
	site.free()
	if top == -INF:
		return "The house has no floor."
	var walls: Rect2 = BurrowEndDoor.house_rect()
	for x: int in range(floori(walls.position.x), ceili(walls.end.x) + 1):
		for z: int in range(floori(walls.position.y), ceili(walls.end.y) + 1):
			var at := Vector2(x, z)
			var over: float = top - Terrain.height(at, {}, true) - maxf(GroundRelief.drawn_rise(at, Terrain.HALF_M), 0.0)
			if over < 0.03:
				return "At %s the floor is only %.3f m over the ground." % [at, over]
	return ""


func test_the_house_is_8_m_from_every_other_quest_place() -> String:
	var walls: Rect2 = BurrowEndDoor.house_rect()
	var places: Dictionary[String, Vector2] = {
		"claim": ClaimCase.CENTER, "ruin": ColonyRuin.ENTRANCE_AT, "shed": MaybeShed.ENTRANCE_AT,
		"pump": RiverPump.PUMP_AT, "meter": RiverPump.METER_AT, "relay": Terrain.RELAY, "terminal": Shuttle.TERMINAL_AT,
		"laundry pod": GroundfallCase.CENTER, "landing slab": LandingDressing.SLAB_AT, "door": DoorGrease.spot(),
		"b shift": SticksCase.HATCH_AT, "quiet house": QuietCase.CENTER, "bridge": BridgeCase.CENTER,
		"bridge table": BridgeCase.TABLE_AT,
	}
	for stop: Dictionary in CoffeeTruck.stops():
		places["coffee truck stop " + str(stop["id"])] = stop["at"]
	for district: Dictionary in StationLayout.districts():
		for site: String in district.get("sites", []):
			places[site] = StationLayout.site_at(site)
	for label: String in places:
		var at: Vector2 = places[label]
		var gap: float = at.distance_to(at.clamp(walls.position, walls.end))
		if gap < QUEST_GAP_M:
			return "The %s is only %.1f m from the house walls." % [label, gap]
	return ""


func test_no_farm_has_ore_or_rocks_under_the_site() -> String:
	var bad: Array[String] = []
	for world_seed: int in range(1, SEEDS + 1):
		for cell: Vector2i in OrePocket.cells(world_seed):
			if BurrowEndDoor.on_footprint(cell):
				bad.append("seed %d ore at %s" % [world_seed, cell])
		var rocks: Dictionary[Vector2i, HillDressing.Rock] = HillDressing.rocks(world_seed)
		for rock: Vector2i in rocks:
			var half: Vector2 = HillDressing.rock_half_m(rock, world_seed)
			if BurrowEndDoor.covers(Vector2(rock), maxf(half.x, half.y)):
				bad.append("seed %d rock at %s" % [world_seed, rock])
	OrePocket.reset()
	return "" if bad.is_empty() else "%d things are on the site or path: %s" % [bad.size(), ", ".join(bad.slice(0, 6))]


func test_scatter_and_plants_keep_off_the_site_and_path() -> String:
	var foot: Rect2 = BurrowEndDoor.footprint()
	for world_seed: int in range(1, 6):
		for plant: HillDressing.Placed in HillDressing.plants(world_seed):
			if BurrowEndDoor.covers(Vector2(plant.at.x, plant.at.z), plant.half_m()):
				return "Seed %d grows a plant on the site at %s." % [world_seed, plant.at]
		for prop: Dictionary in SurfaceScatter.props(world_seed):
			if BurrowEndDoor.covers(prop["at"]):
				return "Seed %d scatters %s on the site at %s." % [world_seed, prop["kind"], prop["at"]]
		for prop: Dictionary in BigScatter.props(world_seed):
			var size: Vector3 = prop["size"]
			var stands: Rect2 = LandmarkDressing.footprint(prop["at"], Vector2(size.x, size.z))
			if foot.intersects(stands) or _on_the_path(stands):
				return "Seed %d puts a big %s on the site at %s." % [world_seed, prop["kind"], prop["at"]]
		for piece: Dictionary in RoadEdges.pieces(world_seed):
			if foot.intersects(piece["foot"]) or _on_the_path(piece["foot"]):
				return "Seed %d puts a road edge piece on the site at %s." % [world_seed, piece["at"]]
	return ""


## True when `stands` reaches into the footpath's kept strip beside the road.
func _on_the_path(stands: Rect2) -> bool:
	for at: Vector2 in _path_spots():
		if BiomeData.road_gap(at) > BiomeData.ROAD_HALF_M + 1.0 and at.distance_to(at.clamp(stands.position, stands.end)) < BurrowEndDoor.PATH_KEPT_M:
			return true
	return false


## Spots along the footpath, half a meter apart at most.
func _path_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var line: Array[Vector2] = BurrowEndDoor.path_line()
	for i: int in line.size() - 1:
		for k: int in 21:
			out.append(line[i].lerp(line[i + 1], k / 20.0))
	return out


func test_lamps_and_signs_keep_off_the_path() -> String:
	var posts: Dictionary[Vector2, String] = Paths.new()._all_posts()
	if posts.is_empty():
		return "There should be posts to check."
	for at: Vector2 in posts:
		if BurrowEndDoor.covers(at, 0.2):
			return "%s stands on Burrow End's ground at %s." % [posts[at], at]
	return ""


func test_the_footpath_is_drawn_from_the_road_to_the_door() -> String:
	var line: Array[Vector2] = BurrowEndDoor.path_line()
	if BiomeData.road_gap(line[0]) > BiomeData.ROAD_HALF_M:
		return "The footpath should start on the road, not at %s." % line[0]
	# The line stops a step short of the wall, but what is drawn reaches it, and widens into a doorstep.
	var door: Vector2 = BurrowCase.CENTER - Vector2(BurrowCase.HOUSE_HALF.x, 0)
	var spots: Array[Vector2] = _path_spots()
	for k: int in 11:
		spots.append(line[-1].lerp(door, k / 10.0))
	spots.append_array([door + Vector2(-0.8, -1.3), door + Vector2(-0.8, 1.3)])
	for at: Vector2 in spots:
		if not DrawnPaths.on_drawn_path(at):
			return "The footpath should be drawn at %s." % at
	if not DrawnPaths.on_drawn_path(ON_PATH) or not DrawnPaths.on_drawn_path(BurrowCase.HATCH_AT):
		return "The footpath should be drawn at %s and before the door." % ON_PATH
	return ""


func test_dig_and_build_are_refused() -> String:
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	var problem: String = ""
	for spot: Vector2 in [BurrowCase.CENTER, BurrowCase.HATCH_AT, BurrowCase.DOOR_AT, ON_PATH, BurrowCase.CENTER + Vector2(6.0, 3.5)]:
		var cell: Vector2i = Terrain.cell_at(spot)
		var at := Vector3i(cell.x, 0, cell.y)
		for answer: String in [farm.dig_problem(cell), Terrain.dig_problem(cell, {}, farm.world_seed, {}), farm.place_stone(at, StonePieces.PAD),
				farm.preview_structure(at, "fence", 0), farm.place_structure(at, "fence", 0)]:
			if problem == "" and answer != BurrowEndDoor.DIG_REFUSAL:
				problem = "Burrow End's ground at %s answered '%s'." % [spot, answer]
	if problem == "" and BurrowEndDoor.on_footprint(Terrain.cell_at(BurrowCase.CENTER + Vector2(14, 0))):
		problem = "The ground round the site should stay open."
	farm.free()
	return problem


## An old farm with a building, stone and a hole on the site or path gets it all back once.
func test_an_old_farm_that_built_there_gets_it_all_back() -> String:
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(510)
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	RiverSave.settle(farm)  # what any new farm moves goes first, so only what is built here counts
	var hole: Vector2i = Terrain.cell_at(BurrowCase.DOOR_AT)
	var fence: Vector2i = Terrain.cell_at(BurrowCase.CENTER)
	var wall: Vector2i = Terrain.cell_at(ON_PATH)
	var outside: Vector2i = Terrain.cell_at(BurrowCase.CENTER + Vector2(15, 0))
	farm.dug[hole] = 2
	farm.dug[outside] = 1
	farm.structures[fence] = { "kind": "fence", "rot": 0, "wear": 0 }
	farm.stone_pieces[wall] = StonePieces.WALL
	farm.stone = 5
	var parked := Transform3D(Basis.IDENTITY, Vector3(BurrowCase.CENTER.x, 0, BurrowCase.CENTER.y))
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
		problem = "A rover may stay parked there; the solid waits for it."
	elif farm.phone_count != phoned + 1 or not BurrowCase.line("settle_phone") in farm.phone_log:
		problem = "One phone message should say so."
	elif RiverSave.settle(farm) != 0 or farm.phone_count != phoned + 1:
		problem = "A second load should change nothing."
	farm.free()
	FarmCommands.guest = guest
	return problem


func test_the_house_stands_on_its_own_ground_with_named_parts() -> String:
	var site: BurrowEndDoor = BurrowEndDoor.build()
	var problem: String = ""
	var foot: Rect2 = BurrowEndDoor.footprint()
	for part_name: String in ["House", "Door", "Lamp", "Sign"]:
		if site.find_child(part_name, true, false) == null:
			problem = "Missing outside node '%s'." % part_name
	var bodies: Array[Node] = site.find_children("*", "StaticBody3D", true, false)
	if problem == "" and bodies.size() != 1:
		problem = "The house has one solid, got %d." % bodies.size()
	for body: Node in bodies:
		var size: Vector3 = ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
		var piece := body.get_parent() as Node3D
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
			var at: Vector3 = piece.transform * Vector3(corner.x * size.x * 0.5, 0, corner.y * size.z * 0.5)
			if not foot.has_point(Vector2(at.x, at.z)):
				problem = "%s sticks out of the kept ground at %s." % [piece.name, at]
		for spot: Vector2 in [BurrowCase.DOOR_AT, BurrowCase.HATCH_AT]:
			var from: Vector3 = piece.transform.affine_inverse() * Vector3(spot.x, piece.position.y, spot.y)
			if from.z > -size.z * 0.5 - 0.4 or absf(from.x) > 1.0:
				problem = "%s is not in front of the door: %s" % [spot, from]
	if problem == "" and (not BurrowEndDoor.covers(BurrowCase.DOOR_AT) or BurrowCase.DOOR_AT.distance_to(BurrowCase.HATCH_AT) > BurrowCase.REACH_M):
		problem = "A player should come out next to the door."
	site.free()
	return problem


func test_a_board_on_the_south_wall_reads_from_the_cameras_side() -> String:
	var site: BurrowEndDoor = BurrowEndDoor.build()
	var problem: String = _south_board_problem(site)
	site.free()
	return problem


func _south_board_problem(site: BurrowEndDoor) -> String:
	var camera := IsoCamera.new()
	var to_camera: Vector3 = Basis.from_euler(Vector3(deg_to_rad(camera.pitch_deg), deg_to_rad(camera.yaw_deg), 0.0)).z
	camera.free()
	var house := site.get_node("House") as Node3D
	var board := house.get_node_or_null("SignSouth") as Node3D
	if board == null:
		return "There is no board on the south wall."
	var foot: Rect2 = BurrowEndDoor.footprint()
	var lines: Array[String] = []
	for part: Node in board.get_children():
		var placed: Transform3D = house.transform * board.transform * (part as Node3D).transform
		if part is Label3D:
			lines.append((part as Label3D).text)
			var front: Vector3 = placed.basis.z.normalized()
			if front.dot(Vector3.BACK) <= 0.0 or front.dot(to_camera) <= 0.0:
				return "The letters face %s." % front
		var box: AABB = (part as MeshInstance3D).mesh.get_aabb() if part is MeshInstance3D else AABB()
		for corner: int in 8:
			var at: Vector3 = placed * box.get_endpoint(corner)
			if not foot.has_point(Vector2(at.x, at.z)):
				return "The board sticks out of the kept ground at %s." % at
	var wanted: Array[String] = [PlayerText.glue(BurrowCase.line("sign_door")), PlayerText.glue(BurrowCase.line("sign_door_small"))]
	if lines != wanted:
		return "The board reads %s." % [lines]
	var solids: int = site.find_children("*", "StaticBody3D", true, false).size()
	return "" if solids == 1 else "The site has %d solids." % solids


func _step_physics(frames: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in frames:
		await tree.physics_frame


func _blocker_body(is_rover: bool) -> PhysicsBody3D:
	var body: PhysicsBody3D = RigidBody3D.new() if is_rover else CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.0, 2.0)
	shape.shape = box
	body.add_child(shape)
	body.position = ClaimPatch.ground(BurrowCase.CENTER) + Vector3.UP
	return body


func test_the_solid_waits_for_a_parked_rover_and_a_player() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var site: BurrowEndDoor = BurrowEndDoor.build()
	tree.root.add_child(site)
	var solid: StaticBody3D = site.find_children("*", "StaticBody3D", true, false)[0] as StaticBody3D
	var problem: String = ""
	for is_rover: bool in [true, false]:
		var who: String = "rover" if is_rover else "player"
		var body: PhysicsBody3D = _blocker_body(is_rover)
		tree.root.add_child(body)
		solid.collision_layer = 0
		site._settling = BurrowEndDoor.SETTLE_FRAMES
		site.refresh()
		await _step_physics(BurrowEndDoor.SETTLE_FRAMES + 3)
		if solid.collision_layer != 0:
			problem = "The solid turned on over a parked %s." % who
		body.free()
		await _step_physics(3)
		if problem == "" and solid.collision_layer != 1:
			problem = "The solid stayed off after the %s left." % who
		if problem != "":
			break
	site.free()
	return problem


func test_the_layout_sweep_knows_the_solid_and_the_door_is_reachable() -> String:
	var fixed: Dictionary[Vector2i, String] = LayoutSweep.lane_context()["fixed"]
	if not str(fixed.get(Terrain.cell_at(BurrowCase.CENTER), "")).begins_with("Solid/"):
		return "The sweep sees '%s' at %s, not a solid." % [fixed.get(Terrain.cell_at(BurrowCase.CENTER), ""), BurrowCase.CENTER]
	var from: Vector2i = Terrain.cell_at(BurrowEndDoor.path_line()[0])
	var goal: Vector2i = Terrain.cell_at(BurrowCase.DOOR_AT)
	var queue: Array[Vector2i] = [from]
	var seen: Dictionary[Vector2i, bool] = { from: true }
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell == goal:
			return ""
		for by: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + by
			if seen.has(next) or fixed.has(next) or Terrain.is_near_water(next) or not Rect2i(65, 45, 40, 40).has_point(Vector2i(Vector2(next) * Terrain.CELL_M)):
				continue
			var step: float = Terrain.height(Vector2(next) * Terrain.CELL_M, {}, true) - Terrain.height(Vector2(cell) * Terrain.CELL_M, {}, true)
			if absf(step) <= Terrain.CELL_M:
				seen[next] = true
				queue.append(next)
	return "No way along the path from the road to the door."


func test_the_room_passes_and_every_station_and_exit_work() -> String:
	var area: WalkArea = BurrowEnd.build()
	var problem: String = area.problem()
	if problem != "":
		return "BurrowEnd failed problem(): %s" % problem
	if area.pets_allowed:
		return "Pets must stay outside Burrow End."
	var seen: Dictionary[Vector2i, bool] = { area.spawn_cell: true }
	var queue: Array[Vector2i] = [area.spawn_cell]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for by: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + by
			if not seen.has(next) and area.char_at(next) == WalkArea.FLOOR:
				seen[next] = true
				queue.append(next)
	for entry: Array in area.targets():
		if not seen.has(entry[2]):
			return "Station '%s' at %s is unreachable." % [entry[1], entry[2]]
	if not seen.has(area.hatch_cell):
		return "The way out at %s is unreachable." % area.hatch_cell
	if not BurrowEnd.on_floor(area, area.cell_to_world(area.spawn_cell)) or BurrowEnd.on_floor(area, area.cell_to_world(Vector2i.ZERO)):
		return "on_floor() should hold only on floor cells."
	ZoneDepth.arrive_pending = true
	ZoneDepth.arrive_from = BurrowEnd.ID
	if not BurrowEnd.take_arrival() or BurrowEnd.take_arrival():
		return "take_arrival() should return true once."
	return ""


func test_the_room_scene_builds_its_named_parts() -> String:
	var held_area: String = WalkAreaScene.area_id
	var held_cell: Vector2i = WalkAreaScene.arrive_cell
	WalkAreaScene.area_id = BurrowEnd.ID
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	var scene: Node = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var problem: String = ""
	for node_name: String in ["Porch", "RedLamp", "Bench", "Cards", "Stove", "Chair1", "Chair2"]:
		if scene.find_child(node_name, true, false) == null:
			problem = "Missing inside node '%s'." % node_name
	for i: int in range(1, 7):
		var bay: Node = scene.find_child("Bay%d" % i, true, false)
		if bay == null or bay.find_child("Soil", true, false) == null or bay.find_child("Glass", true, false) == null:
			problem = "Bay%d needs Soil and Glass." % i
	scene.free()
	WalkAreaScene.area_id = held_area
	WalkAreaScene.arrive_cell = held_cell
	return problem


func test_the_door_is_shut_until_the_lamp_is_lit() -> String:
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	var walkers: WalkersScript = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	walkers.out[GameState.HOST_PLAYER_ID] = [BurrowCase.HATCH_AT.x, 0.0, BurrowCase.HATCH_AT.y, 0.0, 0.0]
	var problem: String = ""
	for stage: String in ["none", "letter"]:
		farm.burrow_end_state = { "stage": stage, "day": 0 if stage == "none" else 25, "hatched": ["curlyhair"], "sold": 0 }
		var ans: Dictionary = farm.burrow_step("enter")
		if ans.get("ok", false) or ans.get("line", "") != BurrowCase.line("not_yet"):
			problem = "At '%s' the door should stay shut: %s" % [stage, ans]
	farm.burrow_end_state = { "stage": "open", "day": 26, "hatched": ["curlyhair"], "sold": 0 }
	var first: Dictionary = farm.burrow_step("enter")
	var second: Dictionary = farm.burrow_step("enter")
	if not first.get("ok", false) or not second.get("ok", false) or farm.burrow_end_stage != "met":
		problem = "At 'open' enter twice should work and move to 'met': %s, %s, stage=%s" % [first, second, farm.burrow_end_stage]
	# Who may not go in, and why.
	walkers.out["player_9"] = walkers.out[GameState.HOST_PLAYER_ID]
	walkers.out[farm.MANAGER_ID] = walkers.out[GameState.HOST_PLAYER_ID]
	for case: Array in [["enter", farm.MANAGER_ID, "players_only"], ["enter", "player_9", "players_only"], ["knock", GameState.HOST_PLAYER_ID, "bad_job"]]:
		var no: Dictionary = farm.burrow_step(case[0], case[1])
		if no != { "ok": false, "line": BurrowCase.line(case[2]) }:
			problem = "%s by %s answered %s." % [case[0], case[1], no]
	walkers.out[GameState.HOST_PLAYER_ID] = [0.0, 0.0, 0.0, 0.0, 0.0]
	if farm.burrow_step("enter").line != BurrowCase.line("too_far"):
		problem = "The door is out of reach from the plot."
	walkers.out.erase(GameState.HOST_PLAYER_ID)
	if farm.burrow_step("enter").line != BurrowCase.line("on_foot"):
		problem = "Nobody drives into the house."
	walkers.free()
	farm.free()
	FarmCommands.guest = held_guest
	return problem


## The Frost Flats' pools and boulders move off the Quiet House. None can ever lie as far south as here.
func test_the_frost_never_reaches_burrow_end() -> String:
	var reach: float = BiomeData.reach(&"frost_flats") * sqrt(2.0) + FrostDressing.RADII[2].y * 2.0
	var gap: float = BiomeData.centre(&"frost_flats").distance_to(BurrowCase.CENTER) - BurrowCase.CLEAR_M
	return "" if gap > reach else "The frost reaches %.0f m and Burrow End is %.0f m away." % [reach, gap]
