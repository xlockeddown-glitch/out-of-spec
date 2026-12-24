extends RefCounted
## Slice 480. Check the real ground, blockers and farm saves in both looks.

const OldLand: GDScript = preload("res://tests/helpers/old_land.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const SEEDS: Array[int] = [1, 42, 173, 480, 98765]


func test_depth_matches_bowl_formula() -> String:
	for local: Vector2 in [Vector2.ZERO, Vector2(2, 1), Vector2(-4, 2), Vector2(0, 3), Vector2(5, 0), Vector2(-6, -2), Vector2(7, 3), Vector2(9, 0), Vector2(0, -6), Vector2(10, 0)]:
		var at: Vector2 = Vector2(92, -92) + local
		var expected: float = 2.4 * (1.0 - pow(local.x / 11.0, 2) - pow(local.y / 8.0, 2))
		var bed: float = Terrain.natural(Vector2i(at))
		if absf(Terrain.water_depth_m(at) - expected) > 0.00001 or absf(PuckerLake.WATER_LEVEL_M - bed - expected) > 0.5 / Terrain.HEIGHT_PARTS:
			return "Wrong depth at %s, bed %.4f, expected depth %.4f." % [at, bed, expected]
	return ""


func test_land_outside_pucker_reach_is_unchanged() -> String:
	var before := PackedFloat32Array()
	var problem: String = OldLand.before_pucker(func() -> String:
		Terrain.natural(Vector2i.ZERO)
		before.append_array(Terrain._natural)
		return "")
	if problem != "":
		return problem
	for z: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1):
		for x: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1):
			var at := Vector2(x, z)
			var slot: int = (z + Terrain.HALF_M) * (Terrain.SIZE_M + 1) + x + Terrain.HALF_M
			if Terrain.natural(Vector2i(at)) != before[slot] and minf(PuckerLake.shore_m(at), PuckerLake.groove_gap_m(at)) >= 6.0 and PuckerLake._outside_m(at, PuckerLake.PAD_WEST) >= PuckerLake.PAD_EASE_M:
				return "Ground changed beyond the ring at %s." % at
	return ""


## The pads ease into the land around them: no step at an edge a visitor walks over.
func test_the_pads_have_no_step_at_their_edges() -> String:
	for pad: Rect2 in [PuckerLake.PAD_SOUTH, PuckerLake.PAD_WEST]:
		var ring: Rect2 = pad.grow(1.0)
		for z: int in range(int(ring.position.y), int(ring.end.y) + 1):
			for x: int in range(int(ring.position.x), int(ring.end.x) + 1):
				if PuckerLake.groove_gap_m(Vector2(x, z)) < 2.0 or PuckerLake.shore_m(Vector2(x, z)) < 0.0:
					continue
				for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
					var rise: float = absf(Terrain.natural(Vector2i(x, z) + step) - Terrain.natural(Vector2i(x, z)))
					if rise > 0.3:
						return "The ground steps %.2f m beside a pad at (%d, %d)." % [rise, x, z]
	return ""


## Check the original obstacles so the bowl cannot hide a collision with one.
func test_pucker_is_clear_of_fixed_places() -> String:
	var context: Dictionary = {}
	var problem: String = OldLand.before_pucker(func() -> String:
		context.merge(LayoutSweep.lane_context())
		return "")
	if problem != "":
		return problem
	for cell: Vector2i in context.fixed:
		if _close(LayoutSweep._centre(cell), Terrain.CELL_M * 0.71):
			return "Too close to %s at %s." % [context.fixed[cell], cell]
	for key: String in context.targets:
		if _close(context.targets[key]):
			return "Too close to %s." % key
	for box: Vector4 in BiomeData.spots():
		if _close(Vector2(box.x, box.y), Vector2(box.z, box.w).length()):
			return "Too close to a scene footprint %s." % box
	# Every authored landmark, including the survey's post and pin footprints,
	# the landing slab lights, and the buildings that appear after a quest.
	for feet: Dictionary in [FrostDressing.landmark_footprints(), LandingDressing.landmark_footprints(),
			BasaltDressing.landmark_footprints(), FarmYard.landmark_footprints(), LabQuarterDressing.landmark_footprints(),
			RelayArchLandmarks.landmark_footprints(), ColonyRuin.landmark_footprints(), MaybeShed.landmark_footprints(),
			ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(), SurveyPins.landmark_footprints(),
			GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(), QuietHouseDoor.landmark_footprints(),
			QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints(), UmbraCamp.landmark_footprints()]:
		for key: String in feet:
			var foot: Rect2 = feet[key]
			var a: Vector2 = foot.position
			var b: Vector2 = foot.end
			if _close(foot.get_center()) or _line_close([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y), a], 0.0):
				return "Too close to landmark %s." % key
	for box: Vector4 in LandingDressing.parts().values():
		if _close(Vector2(box.x, box.y), Vector2(box.z, box.w).length()):
			return "Too close to a landing slab."
	for lamp: Vector2 in LandingDressing.light_spots():
		if _close(lamp, LandingDressing.LIGHT_SIZE_M * 0.5):
			return "Too close to a landing light."
	for id: StringName in BiomeData.ids():
		if _close(BiomeData.centre(id)) or _close(BiomeData.marker(id), BiomeData.PAD_HALF_M * sqrt(2.0)):
			return "Too close to %s or its pad." % id
		for lane: Dictionary in DensityData.lanes(BiomeData.density(id)):
			if _line_close(lane.points, lane.half_m):
				return "Too close to %s lane %s." % [id, lane.id]
	for row: Dictionary in StationLayout.plazas():
		if _close(StationLayout.point(row.at), StationLayout.plaza_radius(row)):
			return "Too close to plaza %s." % row.id
	for row: Dictionary in StationLayout.junctions():
		if _close(StationLayout.point(row.at)):
			return "Too close to junction %s." % row.id
	for line: Array in BiomeData.road_lines():
		if _line_close(line, BiomeData.ROAD_HALF_M + BiomeData.ROAD_EDGE_M):
			return "Too close to road %s." % [line]
	for id: String in RoverAutopilot.stop_ids():
		var stop: Vector3 = RoverAutopilot.stop_position(id)
		if _close(Vector2(stop.x, stop.z)):
			return "Too close to rover stop %s." % id
	for stop: Dictionary in CoffeeTruck.stops():
		if _close(stop.at) or _close(stop.post):
			return "Too close to coffee stop %s." % stop.id
	if _line_close(Array(CoffeeTruck.loop_points()), CoffeeTruck.width_m() * 0.5):
		return "Too close to the coffee truck's route."
	return ""


func test_pucker_clears_story_map_and_routes() -> String:
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quest_places.json"))
	for id: String in StationLayout.site_ids() + places.places.keys():
		if id != "pucker_shore" and _close(StationLayout.site_at(id)):
			return "Too close to site %s." % id
	for id: String in StoryTracks.IDS:
		if id != "well" and _close(StoryTracks.door(id, GameState)):
			return "Too close to the %s track." % id
	for i: int in SurveyCase.CROSSES.size():
		var cross: Vector2 = SurveyCase.CROSSES[i]
		var reach: float = SurveyCase.PIN_SCATTER_M + (SurveyCase.ROZ_MAX_M if i + 1 == SurveyCase.ROZ_PIN else 0.0)
		if _close(cross) or _close(cross + SurveyCase.SHIFT, reach + 0.02):
			return "Too close to cross or true pin %d." % (i + 1)
	for id: String in NpcRounds.ids():
		var points: Array[Dictionary] = NpcRounds.route_points(id)
		for i: int in points.size():
			var a: Dictionary = points[i]
			var b: Dictionary = points[(i + 1) % points.size()]
			if a.zone == NpcRounds.FARM and (_close(a.at) or (b.zone == a.zone and _line_close([a.at, b.at], Walker.RADIUS_M))):
				return "Too close to %s's route." % id
	return "" if absf(PuckerLake.shore_m(StationLayout.site_at("pucker_shore"))) < 0.01 else "Missing shore marker."


func _close(at: Vector2, reach: float = 0.0) -> bool:
	return at.is_finite() and PuckerLake.reserved(at, 3.0 + reach)


func _line_close(points: Array, reach: float) -> bool:
	for i: int in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var steps: int = maxi(1, ceili(a.distance_to(b) * 4.0))
		for j: int in steps + 1:
			if _close(a.lerp(b, float(j) / steps), reach + 0.125):
				return true
	return false


func test_banks_and_grooves_can_be_driven_and_walked() -> String:
	# Both diagonals of every square, including the buried bed and the joins.
	var box := Rect2i(PuckerLake.BOUNDS)
	for z: int in range(box.position.y, box.end.y):
		for x: int in range(box.position.x, box.end.x):
			var a: float = Terrain.natural(Vector2i(x, z))
			var b: float = Terrain.natural(Vector2i(x + 1, z))
			var c: float = Terrain.natural(Vector2i(x, z + 1))
			var d: float = Terrain.natural(Vector2i(x + 1, z + 1))
			if Vector2(maxf(absf(b - a), absf(d - c)), maxf(absf(c - a), absf(d - b))).length() > tan(deg_to_rad(40)):
				return "Too steep at (%d, %d)." % [x, z]
	for i: int in 360:
		var way: Vector2 = Vector2.from_angle(deg_to_rad(i))
		var shore: Vector2 = PuckerLake.CENTER + PuckerLake.RADII * way
		var normal: Vector2 = (way / PuckerLake.RADII).normalized()
		for step: int in 25:
			var at: Vector2 = shore + normal * step * 0.25
			if not Walker._is_free(at) or not RoverController._stands_clear(at + normal * Terrain.ROVER_REACH_M, normal):
				return "Blocked on the way out at %s." % at
	for points: Array in PuckerLake.GROOVES:
		var line := PackedVector2Array(points)
		var length: float = NpcDetours.length_of(line)
		if length < 8.0 or length > 12.0 or absf(PuckerLake.shore_m(line[0])) > 0.01:
			return "Wrong length or mouth at %s." % line[0]
		# At a whole-meter bend the bed is a full groove below its shoulders.
		var bend: Vector2 = line[1]
		var across: Vector2 = (line[2] - line[0]).normalized().orthogonal() * 1.2
		var bank: float = (Terrain.height(bend + across, {}, true) + Terrain.height(bend - across, {}, true)) * 0.5
		var depth: float = bank - Terrain.height(bend, {}, true)
		if depth < 0.15 or depth > 0.25:
			return "Groove depth %.3f at %s." % [depth, bend]
		# The one-meter grid leaves dips of up to 2 cm along the bed. They may not add up.
		var highest: float = PuckerLake.WATER_LEVEL_M
		for i: int in range(1, floori(length * 4.0) + 1):
			var at: Vector2 = NpcDetours.along(line, i * 0.25).at
			var h: float = Terrain.height(at, {}, true)
			if h < highest - 0.03 or Terrain.is_deep(at) or not PuckerLake.reserved(at):
				return "The groove rises toward the water at %s: %.3f after %.3f." % [at, h, highest]
			highest = maxf(highest, h)
		if highest < PuckerLake.WATER_LEVEL_M + 0.3:
			return "The groove from %s climbs only to %.3f." % [line[0], highest]
	for pad: Rect2 in [PuckerLake.PAD_SOUTH, PuckerLake.PAD_WEST]:
		for x: int in int(pad.size.x) + 1:
			for z: int in int(pad.size.y) + 1:
				var at: Vector2 = pad.position + Vector2(x, z)
				if Terrain.height(at, {}, true) != Terrain.height(pad.get_center(), {}, true):
					return "Uneven pad at %s." % at
	return ""


func test_the_physics_bodies_match_the_deep_water() -> String:
	var bowl := PuckerLake.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(bowl)
	var strips: Array[Rect2] = []
	for child: Node in bowl.get_children():
		if child is StaticBody3D and child.collision_layer == Ford.LAYER_WORLD:
			var box := (child.get_child(0) as CollisionShape3D).shape as BoxShape3D
			var size := Vector2(box.size.x, box.size.z)
			if absf(child.position.y - PuckerLake.WATER_LEVEL_M) < box.size.y * 0.5:
				strips.append(Rect2(Vector2(child.position.x, child.position.z) - size * 0.5, size))
	bowl.free()
	if strips.is_empty() or strips.size() != PuckerLake.blocks().size():
		return "Missing pucker blockers."
	for i: int in strips.size():
		if not strips[i].is_equal_approx(PuckerLake.blocks()[i]):
			return "The collider differs from the deep strip %d." % i
	return ""


func test_deep_water_stops_both_and_frees_anyone_inside() -> String:
	for x: int in range(-22, 23):
		for z: int in range(-16, 17):
			var at: Vector2 = PuckerLake.CENTER + Vector2(x, z) * 0.5
			var deep: bool = PuckerLake.depth_m(at) > 0.5
			if Terrain.is_deep(at) != deep or (deep and PuckerLake.gap_m(at) > 0.001):
				return "Wrong deep boundary at %s." % at
			if not deep or x % 4 != 0 or z % 4 != 0:
				continue
			var clear: Vector2 = Walker.clear_of_deep_water(at)
			var rover: Vector2 = RoverController.clear_of_pit_water(at, Vector2.UP, Terrain.HALF_M - 2.0)
			if not Walker._is_free(clear) or not RoverController._stands_clear(rover, Vector2.UP) or Terrain.is_deep(Terrain.clear_of_deep(at)):
				return "Stranded at %s." % at
	return ""


func test_pucker_refuses_building_and_digging() -> String:
	var sites: Array[Vector2] = [PuckerLake.CENTER, PuckerLake.CENTER + Vector2(0, 9), PuckerLake.PAD_WEST.get_center(), PuckerLake.PAD_SOUTH.get_center()]
	for line: Array in PuckerLake.GROOVES:
		sites.append_array(line)
	for at: Vector2 in sites:
		var cell := Terrain.cell_at(at)
		if Terrain.dig_problem(cell, {}, 1, {}) != PuckerLake.DIG_REFUSAL or Structures.bare_ground_problem(cell, 1) != PuckerLake.DIG_REFUSAL:
			return "No digging or building refusal at %s." % at
		for kind: int in [StonePieces.WALL, StonePieces.CHANNEL, StonePieces.PAD]:
			if StonePieces.problem(cell, kind, {}, [], {}, 1) != PuckerLake.DIG_REFUSAL:
				return "Stone piece %d can go at %s." % [kind, at]
	return ""


func _farm() -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(480)
	gs.local_player_id = "player_1"
	return gs


func test_old_save_is_settled_once() -> String:
	var old: Node = _farm()
	var gs: Node = _farm()
	var again: Node = _farm()
	var held: Dictionary = CoopWalkers.out
	var clock: float = GameClock.elapsed_days
	CoopWalkers.out = {"player_1": [92.0, 1.0, -92.0, 0.0, 0.0], "friend": [92.0, 1.0, -92.0, 0.0, 0.0]}
	var problem: String = _settlement(old, gs, again)
	CoopWalkers.out = held
	GameClock.elapsed_days = clock
	old.free()
	gs.free()
	again.free()
	return problem


## A farm with the North Drain's iron door shut or open.
func _farm_with_door(open: bool) -> Node:
	var gs: Node = _farm()
	gs.pucker_state = PuckerCase.clean()
	if open:
		gs.pucker_state["mark"] = "door"
	return gs


## Meters from a rover's body, 1.6 m by 2.4 m, to what is solid of the headwall.
func _body_gap_m(rover: Transform3D, open: bool) -> float:
	var gap: float = INF
	for x: int in 9:
		for z: int in 13:
			var part: Vector3 = rover * Vector3(-0.8 + 0.2 * x, 0.0, -1.2 + 0.2 * z)
			gap = minf(gap, PuckerLook.headwall_gap_m(Vector2(part.x, part.z), open))
	return gap


## Slice 550. The North Drain's headwall grew: a save made standing or parked where it is now
## goes to free ground beside it, once. Its west end is outside the lake's bare ring.
func test_a_save_inside_the_headwall_comes_out() -> String:
	var held: Dictionary = CoopWalkers.out
	var problem: String = ""
	var shut: Array[Vector2] = [Vector2(67.05, -95.3), Vector2(67.2, -95.3), Vector2(68.1, -94.9), Vector2(69.5, -95.2), PuckerLake.PAD_WEST.get_center(), Vector2(71.8, -94.3), Vector2(72.4, -95.2)]
	for open: bool in [false, true]:
		var gs: Node = _farm_with_door(open)
		var spots: Array[Vector2] = shut.duplicate()
		if open:
			spots.append(Vector2(67.6, -94.2))  # Where the open leaf is.
		for at: Vector2 in spots:
			if problem == "":
				problem = _comes_out(gs, at, open)
		if problem == "":
			# Its middle is west of the wall, its nose is in it.
			problem = _rover_comes_out(gs, Vector2(66.65, -95.0), -TAU / 4.0, open)
		gs.free()
	CoopWalkers.out = held
	return problem


func _comes_out(gs: Node, at: Vector2, open: bool) -> String:
	if PuckerLook.headwall_gap_m(at, open) >= Walker.INSIDE_M:
		return "%s is not in the headwall." % at
	CoopWalkers.out = {"friend": [at.x, PuckerLook.on_ground(at).y, at.y, 0.0, 0.0]}
	RiverSave.settle(gs)
	var out: Vector3 = CoopWalkers.spot(CoopWalkers.out.friend)
	var flat := Vector2(out.x, out.z)
	var again: int = RiverSave.settle(gs)
	CoopWalkers.out = {}
	if PuckerLook.headwall_gap_m(flat, open) < Walker.RADIUS_M or flat.distance_to(at) > 1.6 or not Walker._is_free(flat) or absf(out.y - PuckerLook.on_ground(flat).y) > 0.01:
		return "door %s: somebody at %s was put at %s." % [open, at, out]
	if again != 0:
		return "somebody at %s moved twice." % at
	for turn: int in 4:
		var why: String = _rover_comes_out(gs, at, TAU * turn / 8.0, open)
		if why != "":
			return why
	return ""


func _rover_comes_out(gs: Node, at: Vector2, turn: float, open: bool) -> String:
	var parked := Transform3D(Basis(Vector3.UP, turn), PuckerLook.on_ground(at))
	parked.origin.y = Terrain.highest_under(parked, gs.dug) + 0.05
	if _body_gap_m(parked, open) > 0.0:
		return "a rover at %s is not in the headwall." % at
	gs.rover_transforms[gs.ROVER] = parked
	RiverSave.settle(gs)
	var rover: Transform3D = gs.rover_transforms[gs.ROVER]
	var flat := Vector2(rover.origin.x, rover.origin.z)
	if _body_gap_m(rover, open) < 0.05 or flat.distance_to(at) > 4.0 or not rover.basis.is_equal_approx(parked.basis):
		return "door %s: a rover at %s turned %.1f was put at %s." % [open, at, turn, rover.origin]
	for x: int in 9:
		for z: int in 13:
			var part: Vector3 = rover * Vector3(-0.8 + 0.2 * x, 0.0, -1.2 + 0.2 * z)
			if PuckerLook.plan_gap_m(PuckerLook.pan_plan(), Vector2(part.x, part.z)) < 0.05:
				return "a rover at %s was put in the pan, at %s." % [at, rover.origin]
	if absf(rover.origin.y - Terrain.highest_under(rover, gs.dug) - 0.05) > 0.01 or PuckerLake.gap_m(flat) < Terrain.ROVER_REACH_M:
		return "a rover at %s was put off the ground, at %s." % [at, rover.origin]
	if RiverSave.settle(gs) != 0:
		return "a rover from %s moved twice." % at
	return ""


## Slice 550. Close to the headwall without being in it, everybody stays exactly where they are.
func test_legal_poses_by_the_headwall_stay() -> String:
	var held: Dictionary = CoopWalkers.out
	var problem: String = ""
	# Door open, at, and a rover's turn or null on foot. The back of the wall is at z = -95.879.
	for row: Array in [
		[false, Vector2(70.0, -97.09), PI], [true, Vector2(70.0, -97.09), PI], [false, Vector2(68.5, -96.69), TAU / 4.0],
		[true, Vector2(68.14, -94.65), null], [false, Vector2(67.6, -94.2), null], [false, Vector2(67.0, -93.6), TAU / 4.0],
	]:
		var gs: Node = _farm_with_door(row[0])
		var ground: Vector3 = PuckerLook.on_ground(row[1])
		var pose := Transform3D(Basis(Vector3.UP, row[2] if row[2] != null else 0.0), ground)
		CoopWalkers.out = {}
		if row[2] == null:
			CoopWalkers.out = {"friend": [ground.x, ground.y, ground.z, 0.0, 0.0]}
		else:
			pose.origin.y = Terrain.highest_under(pose, gs.dug) + 0.05
			gs.rover_transforms[gs.ROVER] = pose
		var moved: int = RiverSave.settle(gs)
		if moved != 0 or (row[2] == null and CoopWalkers.spot(CoopWalkers.out.friend) != ground) or (row[2] != null and gs.rover_transforms[gs.ROVER] != pose):
			problem = "%s was moved." % [row]
		gs.free()
		if problem != "":
			break
	CoopWalkers.out = held
	return problem


func _settlement(old: Node, gs: Node, again: Node) -> String:
	var wall := Vector2i(43, -45)
	var kept := Vector2i(50, 50)
	var hole := Vector2i(46, -46)
	old.structures[Vector2i(44, -48)] = {"kind": "shed", "rot": 0, "day_built": 1, "wear": 0, "upgraded": false, "repaired_day": -1}
	old.stone_pieces[wall] = StonePieces.WALL
	old.stone_pieces[kept] = StonePieces.WALL
	old.stone_pieces[Terrain.cell_at(PuckerLake.PAD_WEST.get_center())] = StonePieces.CHANNEL
	old.dug[hole] = 1
	old.found_pockets[OrePocket.cells(old.world_seed)[0]] = true
	old.new_pockets.append(Vector2i(49, -46))
	old.rover_transforms[old.ROVER] = Transform3D(Basis.IDENTITY, Vector3(91, 1, -92))
	var why: String = gs.farm_from_dict(old.farm_to_dict())
	if why != "":
		return "Old save refused: %s" % why
	var cost: Dictionary = Structures.cost_of("shed")
	var stone: int = cost.stone + StonePieces.cost(StonePieces.WALL) + StonePieces.cost(StonePieces.CHANNEL)
	if not gs.structures.is_empty() or gs.stone_pieces != {kept: StonePieces.WALL} or gs.stone != old.stone + stone or gs.credits != old.credits + cost.credits:
		return "Wrong refund or changes to the wall away from the bowl."
	if gs.dug != old.dug or Terrain.dug_steps(hole, gs.dug) != 0:
		return "The old digging should be kept and ignored."
	if gs.new_pockets.size() != 1 or PuckerLake.is_near(gs.new_pockets[0]) or gs.found_pockets != old.found_pockets:
		return "The live pocket did not grow elsewhere."
	var rover: Vector3 = gs.rover_transforms[gs.ROVER].origin
	if PuckerLake.reserved(Vector2(rover.x, rover.z), Terrain.ROVER_REACH_M):
		return "The parked rover was left in the bowl."
	for pose: Array in CoopWalkers.out.values():
		if PuckerLake.reserved(Vector2(pose[0], pose[2]), Walker.RADIUS_M):
			return "A player was left in the bowl."
	if CoopWalkers.spot(CoopWalkers.out.player_1).distance_to(CoopWalkers.spot(CoopWalkers.out.friend)) < 2.0 * Walker.RADIUS_M:
		return "Both walkers landed in the same spot."
	var saved: Dictionary = gs.farm_to_dict()
	var poses: Dictionary = CoopWalkers.out.duplicate(true)
	why = again.farm_from_dict(saved.duplicate(true))
	if why != "" or RiverSave.settle(again) != 0 or CoopWalkers.out != poses:
		return "The second load did not stay settled: %s" % why
	var reloaded: Dictionary = again.farm_to_dict()
	for key: String in saved:
		if saved[key] != reloaded[key]:
			return "A second load changed %s." % key
	return ""


## A rover or walker standing properly by the lake stays through every load. One left in the
## air there is set down where it is, once.
func test_parked_by_the_lake_stays_parked() -> String:
	var held: Dictionary = CoopWalkers.out
	var problem: String = ""
	var way := Vector2(1, 1).normalized()
	var shore: Vector2 = PuckerLake.CENTER + PuckerLake.RADII * way + (way / PuckerLake.RADII).normalized() * 0.5
	var spots: Dictionary[String, Vector2] = {
		"south pad": PuckerLake.PAD_SOUTH.get_center(), "west pad": Vector2(69.2, -92.6),  # Before the headwall, which fills the pad since slice 550.
		"behind the headwall": Vector2(70.0, -97.1),  # Its end 2 cm from the wall.
		"shore": shore, "groove": PuckerLake.GROOVES[2][2],
	}
	for place: String in spots:
		for lift: float in [0.0, 2.0]:
			if problem == "":
				problem = _parked(spots[place], lift)
				if problem != "":
					problem = "%s, %.0f m up: %s" % [place, lift, problem]
	CoopWalkers.out = held
	return problem


func _parked(at: Vector2, lift: float) -> String:
	var ground := Vector3(at.x, Terrain.height(at, {}), at.y)
	var farms: Array[Node] = [_farm(), _farm(), _farm()]
	farms[0].rover_transforms[farms[0].ROVER] = Transform3D(Basis.IDENTITY, ground + Vector3.UP * (0.05 + lift))
	# One left alone keeps its exact pose. One set down rests on the highest ground under its
	# body, as the live rover does: at the height of its middle it would be in the bank.
	var rest: Vector3 = ground + Vector3.UP * 0.05
	if lift > 0.0:
		for x: float in [-0.8, -0.4, 0.0, 0.4, 0.8]:
			for z: float in [-1.2, -0.6, 0.0, 0.6, 1.2]:
				rest.y = maxf(rest.y, Terrain.height(at + Vector2(x, z), {}) + 0.05)
	CoopWalkers.out = {"friend": [at.x, ground.y + lift, at.y, 0.0, 0.0]}
	var problem: String = ""
	for i: int in [1, 2]:
		var why: String = farms[i].farm_from_dict(farms[i - 1].farm_to_dict())
		var rover: Vector3 = farms[i].rover_transforms[farms[i].ROVER].origin
		var walker: Vector3 = CoopWalkers.spot(CoopWalkers.out.friend)
		if why != "":
			problem = "load %d refused: %s" % [i, why]
		elif rover.distance_to(rest) > 0.001:
			problem = "load %d left the rover at %s, not %s" % [i, rover, rest]
		elif walker.distance_to(ground) > 0.001:
			problem = "load %d moved the walker to %s from %s" % [i, walker, ground]
		if problem != "":
			break
	if problem == "" and RiverSave.settle(farms[2]) != 0:
		problem = "it was settled again"
	for farm: Node in farms:
		farm.free()
	return problem


func test_scatter_keeps_the_pucker_bare() -> String:
	for world_seed: int in SEEDS:
		var props: Array[Dictionary] = SurfaceScatter.props(world_seed) + BigScatter.props(world_seed) + MapFillNear.layout(world_seed) + EnvScatter.permanent_props(world_seed)
		for day: int in [1, 8, 15, 22]:
			props.append_array(EnvScatter.seasonal_props(world_seed, day))
			props.append_array(EnvScatter.season_decals(world_seed, day))
		for prop: Dictionary in props:
			if PuckerLake.barren(prop.at) or PuckerLake.reserved(prop.at, prop.get("radius", 0.0)):
				return "Seed %d scattered %s at %s." % [world_seed, prop.kind, prop.at]
		for plant: HillDressing.Placed in HillDressing.plants(world_seed) + BasaltDressing.plants(world_seed) + LandingDressing.plants(world_seed):
			var at := Vector2(plant.at.x, plant.at.z)
			if PuckerLake.barren(at) or PuckerLake.reserved(at, plant.half_m()):
				return "Seed %d grew a plant at %s." % [world_seed, at]
		for rock: Vector2i in HillDressing.rocks(world_seed):
			if PuckerLake.reserved(Vector2(rock), HillDressing.rock_half_m(rock, world_seed).length()):
				return "Seed %d has a rock at %s." % [world_seed, rock]
	return ""


func test_both_water_looks() -> String:
	for soft: bool in [false, true]:
		var root := Node3D.new()
		PuckerLake.Look.add_to(root, soft)
		var water: MeshInstance3D = root.get_node("PuckerWater" if soft else "PuckerSquares")
		var mesh: Mesh = water.mesh
		var material := mesh.surface_get_material(0) as StandardMaterial3D
		var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var faces: PackedVector3Array = mesh.get_faces()
		root.free()
		if faces.is_empty() or colors.is_empty() or material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
			return "Missing transparent sheet."
		for tint: Color in colors:
			if tint.r < 1.4 * tint.g or tint.g <= tint.b or tint.a >= 0.8 or tint.a < 0.3:
				return "Wrong water tint %s." % tint
		var area: float = 0.0
		for i: int in range(0, faces.size(), 3):
			area += (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length() * 0.5
		for point: Vector3 in faces:
			if not is_equal_approx(point.y, PuckerLake.WATER_LEVEL_M) or PuckerLake.shore_m(Vector2(point.x, point.z)) > 0.001:
				return "Water off the shore or level at %s." % point
		if absf(area - PI * 11.0 * 8.0) > 3.0:
			return "Water area %.2f." % area
	return ""
