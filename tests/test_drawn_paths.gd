extends RefCounted
## The drawn paths: each end square on its target, all of it on ground nobody can dig
## (but for a listed few doorsteps), and no post, rock or boulder standing on it.

const SEEDS: Array[int] = [0, 7, 1234, 99991]
## Worlds for the hill rock check.
const ROCK_SEEDS: Array[int] = [0, 1234, 424253, 7, 99, 2024, 31337, 555555, 8675309, 1000003]

## Ground under the drawing that the dig rule does not protect: Terrain cell -> most square metres.
## Each is a doorstep at a door or gate with no protected strip in front of it.
const DIGGABLE_M2: Dictionary[Vector2i, float] = {
	# The Frost Flats pad.
	Vector2i(0, -37): 0.63,
	# The ice cave ramp.
	Vector2i(-7, -37): 3.38,
	Vector2i(-7, -36): 2.07,
	Vector2i(-6, -36): 2.19,
	# The mine doors.
	Vector2i(5, -17): 3.44,
	Vector2i(6, -17): 4.0,
	# The Valles Marineris gate.
	Vector2i(38, 7): 3.0,
	Vector2i(39, 7): 1.13,
	Vector2i(38, 8): 3.0,
	Vector2i(39, 8): 1.13,
	# The polar gate.
	Vector2i(-40, 13): 1.13,
	Vector2i(-39, 13): 3.0,
	Vector2i(-40, 14): 1.13,
	Vector2i(-39, 14): 3.0,
	# The shuttle terminal.
	Vector2i(3, 49): 3.69,
	Vector2i(4, 49): 1.82,
	# The landing slab.
	Vector2i(-1, 50): 3.19,
	Vector2i(0, 50): 3.19,
}
## Less than this in one cell is a rim's sliver.
const SLIVER_M2: float = 0.25


func test_the_lab_quarter_branch_leaves_the_road_level_with_its_pad() -> String:
	for i: int in PathNetwork.paths().size():
		var path: Dictionary = PathNetwork.paths()[i]
		if path.to != "lab_quarter":
			continue
		var line: Array[Vector2] = DrawnPaths.line(i)
		if line[0].distance_to(PathNetwork.node_at(path.from)) < 1.0:
			return "The branch starts at the shared junction and loops back"
		if absf(line[0].y - line[1].y) > 0.01:
			return "The branch leaves the road at a slant: %s to %s" % [line[0], line[1]]
		return ""
	return "No path ends at lab_quarter"


func test_every_end_is_square_and_centred() -> String:
	var seen: int = 0
	for i: int in PathNetwork.paths().size():
		var path: Dictionary = PathNetwork.paths()[i]
		var line: Array[Vector2] = DrawnPaths.line(i)
		for ends: Array in [[path.from, path.to, line[0], line[1]], [path.to, path.from, line[-1], line[-2]]]:
			var target: Dictionary = DrawnPaths.target(ends[0], ends[1])
			if target.is_empty():
				continue
			seen += 1
			var way: Vector2 = ((ends[3] as Vector2) - ends[2]).normalized()
			if not way.is_equal_approx(target.out):
				return "The path meets %s at a slant: %s, not %s" % [ends[0], way, target.out]
			if absf(((ends[2] as Vector2) - target.at).dot((target.out as Vector2).orthogonal())) > 0.001:
				return "The path meets %s off its middle" % ends[0]
			# Paved right across the doorstep, from under the target to its front edge.
			for across: float in [-0.85, 0.0, 0.85]:
				for along: float in [0.15, 0.85]:
					var at: Vector2 = target.at + target.out * target.depth * along + (target.out as Vector2).orthogonal() * target.half * across
					if not DrawnPaths.on_drawn_path(at):
						return "The doorstep at %s has a hole at %s" % [ends[0], at]
	return "" if seen >= 20 else "Only %d path ends have a target" % seen


func test_every_road_to_a_place_has_a_target() -> String:
	var junctions: Array[String] = []
	var uses: Dictionary[String, int] = {}
	for path: Dictionary in PathNetwork.paths():
		uses[path.from] = uses.get(path.from, 0) + 1
		uses[path.to] = uses.get(path.to, 0) + 1
	for path: Dictionary in PathNetwork.paths():
		for ends: Array in [[path.from, path.to], [path.to, path.from]]:
			if uses[ends[0]] == 1 and DrawnPaths.target(ends[0], ends[1]).is_empty():
				junctions.append(ends[0])
	return "" if junctions.is_empty() else "Dead ends with no doorstep: %s" % [junctions]


func test_drawing_lies_on_undiggable_ground() -> String:
	var bare: Dictionary[Vector2i, float] = {}
	var field: Image = DrawnPaths.field_image()
	var cuts: Image = DrawnPaths.cut_image()
	var texel: float = 1.0 / RoadSurface.SCALE
	var drawn: Dictionary[Vector2i, float] = {}
	var none: Dictionary[Vector2i, int] = {}
	for z: int in RoadSurface.SIDE:
		for x: int in RoadSurface.SIDE:
			if field.get_pixel(x, z).r < 0.5 or cuts.get_pixel(x, z).r > 0.5:
				continue
			var cell: Vector2i = Terrain.cell_at((Vector2(x, z) + Vector2.ONE * 0.5) * texel - RoadSurface.ORIGIN)
			drawn[cell] = drawn.get(cell, 0.0) + texel * texel
	# The real rule, in every world: clutter and rocks move with the seed.
	var was: int = GameState.world_seed
	for world_seed: int in SEEDS:
		_enter_world(world_seed)
		for cell: Vector2i in drawn:
			if Terrain.dig_problem(cell, none, world_seed, none) == "":
				bare[cell] = drawn[cell]
	_enter_world(was)
	for cell: Vector2i in bare:
		if bare[cell] > DIGGABLE_M2.get(cell, SLIVER_M2):
			return "%.2f m2 of path at cell %s can be dug (all: %s)" % [bare[cell], cell, bare]
	for cell: Vector2i in DIGGABLE_M2:
		if not bare.has(cell):
			return "Cell %s is protected now: take it off the list" % cell
	return ""


func test_the_field_agrees_with_the_check() -> String:
	if DrawnPaths.on_drawn_path(Vector2(60, 60)) or DrawnPaths.on_drawn_path(Vector2(60, 60), 1.0):
		return "Open ground counted as path"
	for plaza: Dictionary in StationLayout.plazas():
		var middle: Vector2 = StationLayout.point(plaza.at)
		# Between the roads that run in, the edge is the plaza's own circle.
		var lowest: float = INF
		for step: int in 48:
			lowest = minf(lowest, DrawnPaths.inset_at(middle + Vector2.from_angle(TAU * step / 48.0) * (DrawnPaths.plaza_m(plaza) + 0.3)))
		if absf(lowest + 0.3) > 0.1:
			return "The edge of %s is not where it is drawn" % plaza.id
		if not DrawnPaths.on_drawn_path(middle):
			return "%s is not on the path" % plaza.id
	return ""


func _all_lamps() -> Dictionary[Vector2, String]:
	var out: Dictionary[Vector2, String] = {}
	for id: StringName in RoadLamps.lamp_ids():
		for at: Vector2 in DrawnPosts.lamps(id):
			out[at] = "a lamp of %s" % id
	for plaza: Dictionary in StationLayout.plazas():
		for at: Vector2 in DrawnPosts.plaza_lamps(plaza):
			out[at] = "a lamp of %s" % plaza.id
	return out


func test_lamps_stand_beside_the_path() -> String:
	var lamps: Dictionary[Vector2, String] = _all_lamps()
	var sides: Dictionary[float, int] = {}
	for at: Vector2 in lamps:
		var inset: float = DrawnPaths.inset_at(at)
		if inset > -0.3:
			return "%s at %s stands %.2f m into the path's margin" % [lamps[at], at, inset]
		if inset < -3.0:
			return "%s at %s is too far off to light the path" % [lamps[at], at]
		sides[snappedf(inset, 0.05)] = 1
		for other: Vector2 in lamps:
			if other != at and other.distance_to(at) < 4.99:
				return "%s and %s are %.2f m apart" % [lamps[at], lamps[other], other.distance_to(at)]
		for apron: Dictionary in DrawnPaths.aprons():
			var from: Vector2 = at - apron.at
			if from.dot(apron.out) > 0.0 and from.dot(apron.out) < 3.5 and absf(from.dot((apron.out as Vector2).orthogonal())) < apron.half:
				return "%s stands in front of %s" % [lamps[at], apron.id]
	if sides.size() < 5:
		return "The lamps all stand the same way off the path"
	for plaza: Dictionary in StationLayout.plazas():
		if DrawnPosts.plaza_lamps(plaza).size() < 3:
			return "%s is badly lit" % plaza.id
	for id: StringName in RoadLamps.lamp_ids():
		if DrawnPosts.lamps(id).size() < RoadLamps.spots(id).size() - 1:
			return "The road to %s lost too many lamps" % id
	return ""


func test_signs_stand_off_the_path() -> String:
	var lamps: Dictionary[Vector2, String] = _all_lamps()
	var signs: Dictionary[Vector2, String] = {}
	for entry: Dictionary in ExitSignposts.signs():
		signs[DrawnPosts.exit_sign(entry)] = "exit sign %s" % entry["id"]
	for plaza: Dictionary in StationLayout.plazas():
		var at: Vector2 = DrawnPosts.plaza_sign(plaza)
		signs[at] = "the sign of %s" % plaza.id
		var yaw: float = DrawnPosts.plaza_sign_yaw(plaza)
		if Vector2(sin(yaw), cos(yaw)).dot((StationLayout.point(plaza.at) - at).normalized()) < 0.999:
			return "The sign of %s looks away from it" % plaza.id
	for id: StringName in BiomeMarkers.spoke_ids():
		signs[BiomeData.marker(id) + Vector2(BiomeMarkers.SIGN_OFFSET_M, 0.0)] = "the marker of %s" % id
	for at: Vector2 in signs:
		if DrawnPaths.on_drawn_path(at, 0.1):
			return "%s stands on the path at %s" % [signs[at], at]
		for lamp: Vector2 in lamps:
			if lamp.distance_to(at) < 1.0:
				return "%s is %.2f m from %s" % [lamps[lamp], lamp.distance_to(at), signs[at]]
	return ""


## The sites that came after the drawn posts are on their no-go list too.
func test_posts_keep_off_the_shed_the_claim_and_the_river_pump() -> String:
	var posts: Dictionary[Vector2, String] = _all_posts()
	for feet: Dictionary in [MaybeShed.landmark_footprints(), ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(), GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(),
			QuietHouseDoor.landmark_footprints(), QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints()]:
		for site: String in feet:
			var foot: Rect2 = feet[site]
			for at: Vector2 in posts:
				if foot.has_point(at):
					return "%s stands on %s" % [posts[at], site]
			if not DrawnPosts._solid.any(func(box: Rect2) -> bool: return box.encloses(foot)):
				return "a post may stand on %s" % site
	return ""


## Makes a seed the active world. Hill rocks read it, and the scatter's clear ground keeps them.
func _enter_world(world_seed: int) -> void:
	GameState.world_seed = world_seed
	SurfaceScatter.reset()


func _forget() -> void:
	PathNetwork.reset()
	RoadLamps.reset()
	ExitSignposts.reset()


## The same posts for any seed, and whichever is asked for first.
func test_posts_do_not_depend_on_seed_or_order() -> String:
	var was: int = GameState.world_seed
	_forget()
	var first: Array = _all_lamps().keys()
	var path: PackedByteArray = DrawnPaths.field_image().get_data()
	GameState.world_seed = 1234
	_forget()
	seed(99)
	DrawnPosts.plaza_sign(StationLayout.plazas()[-1])
	DrawnPosts.lamps(RoadLamps.lamp_ids()[-1])
	var again: Array = _all_lamps().keys()
	var path_again: PackedByteArray = DrawnPaths.field_image().get_data()
	GameState.world_seed = was
	_forget()
	# seed(99) above fixed the global generator: free it for the tests that follow.
	randomize()
	if first != again:
		return "The lamps moved with the seed or the order"
	return "" if path == path_again else "The path moved with the seed or the order"


## Where the game itself puts lamps, signs and roads; the drawing starts from these.
func _gameplay_spots() -> Array:
	var row: Array = [PathNetwork.lines().duplicate(true)]
	for id: StringName in RoadLamps.lamp_ids():
		row.append(RoadLamps.spots(id).duplicate())
	for plaza: Dictionary in StationLayout.plazas():
		row.append([StationPlazas.lamp_spots(plaza), StationPlazas.sign_at(plaza), StationPlazas.sign_yaw(plaza)])
	row.append(ExitSignposts.signs().duplicate(true))
	return row


## Working out the drawing leaves the gameplay spots alone, whichever is asked for first.
func test_gameplay_spots_stay() -> String:
	_forget()
	var before: Array = _gameplay_spots()
	_all_lamps()
	var after: Array = _gameplay_spots()
	_forget()
	_all_lamps()
	var drawn_first: Array = _gameplay_spots()
	_forget()
	if (before[1] as Array).is_empty():
		return "Precondition: the first road has lamps"
	return "" if before == after and before == drawn_first else "Drawing the posts moved a gameplay spot"


## The dressing's own layout does not know the drawn paths, so the builder has to leave out what
## would stand on one. No farm we test has such a piece today: these are put there by hand.
func test_dressing_is_left_out_where_it_would_stand_on_a_path() -> String:
	var line: Array[Vector2] = DrawnPaths.line(0)
	var on_path: Vector2 = line[0].lerp(line[1], 0.5)
	var clear: Array[Vector2] = [Vector2(-24.0, 22.0), Vector2(30.0, 30.0)]
	var prop: Dictionary = EnvScatter.permanent_props(7)[0].duplicate()
	var props: Array[Dictionary] = []
	for at: Vector2 in [clear[0], on_path, clear[1]]:
		var one: Dictionary = prop.duplicate()
		one["at"] = at
		props.append(one)
	var decals: Array[Dictionary] = []
	var decal: Dictionary = EnvScatter.season_decals(7, 22)[0]
	for at: Vector2 in [on_path, clear[0], clear[1]]:
		var one: Dictionary = decal.duplicate()
		one["at"] = at
		decals.append(one)
	var dressing := EnvDressing.new()
	dressing.build(7, 1)
	var problem: String = ""
	var there := Node3D.new()
	dressing.add_child(there)
	var drawn: Array[Dictionary] = []
	dressing._populate(there, props, drawn)
	var stand: Array[Vector2] = []
	for node: Node3D in there.get_children():
		stand.append(Vector2(node.position.x, node.position.z))
	if stand != clear:
		problem = "Dressing stands at %s, want %s" % [stand, clear]
	dressing._build_decals(decals)
	var lie: Array[Vector2] = []
	for group: Dictionary in dressing._decal_groups:
		for spot: Dictionary in group["spots"]:
			lie.append(spot["at"])
		if (group["multi"] as MultiMesh).instance_count != (group["spots"] as Array).size():
			problem = "A patch is drawn that is not listed"
	lie.sort()
	if lie != clear:
		problem = "Patches lie at %s, want %s" % [lie, clear]
	# The same farm built again has the same pieces, not twice as many.
	var stood: int = dressing.get_node(^"Permanent").get_child_count()
	dressing.build(7, 1)
	if stood < 30 or dressing.get_node(^"Permanent").get_child_count() != stood:
		problem = "%d pieces, and %d after a second build" % [stood, dressing.get_node(^"Permanent").get_child_count()]
	dressing.free()
	return problem


## The deepest any part of a box reaches into the drawn path.
func _deepest(at: Vector2, half: Vector2) -> float:
	var worst: float = -INF
	for z: int in range(-3, 4):
		for x: int in range(-3, 4):
			worst = maxf(worst, DrawnPaths.inset_at(at + half * Vector2(x, z) / 3.0))
	return worst


func test_solid_things_keep_off_the_drawn_path() -> String:
	var was: int = GameState.world_seed
	var problem: String = ""
	for world_seed: int in SEEDS:
		_enter_world(world_seed)
		problem = _solid_on_path(world_seed)
		if problem != "":
			break
	_enter_world(was)
	return problem


func _solid_on_path(world_seed: int) -> String:
	var lamps: Array = _all_lamps().keys()
	var boxes: Array[Array] = []
	for rock: Vector2i in HillDressing.rocks(world_seed):
		boxes.append(["hill rock", Vector2(rock), HillDressing.rock_half_m(rock, world_seed)])
	for id: StringName in FarmBoulders.layout(world_seed):
		boxes.append([id, FarmBoulders.position_of(id, world_seed), FarmBoulders.half_size(id)])
	for prop: Dictionary in BigScatter.props(world_seed):
		boxes.append([prop.kind, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5])
	for box: Array in boxes:
		if _deepest(box[1], box[2]) > 0.0:
			return "seed %d: %s at %s stands %.2f m into the path" % [world_seed, box[0], box[1], _deepest(box[1], box[2])]
		for at: Vector2 in lamps:
			if LandmarkDressing.footprint(box[1], box[2]).has_point(at):
				return "seed %d: a lamp at %s stands in %s" % [world_seed, at, box[0]]
	return ""


## Every drawn lamp, plaza sign and exit sign: spot -> what it is.
func _all_posts() -> Dictionary[Vector2, String]:
	var posts: Dictionary[Vector2, String] = _all_lamps()
	for plaza: Dictionary in StationLayout.plazas():
		posts[DrawnPosts.plaza_sign(plaza)] = "sign of plaza %s" % plaza.get("id", "")
	for entry: Dictionary in ExitSignposts.signs():
		posts[DrawnPosts.exit_sign(entry)] = "exit sign %s" % entry.get("id", entry.get("name", ""))
	return posts


## No hill rock's square (its longer side, centred on its spot) holds a drawn lamp or sign.
func test_no_post_stands_in_a_hill_rock() -> String:
	var was: int = GameState.world_seed
	var problem: String = ""
	for world_seed: int in ROCK_SEEDS:
		_enter_world(world_seed)
		_forget()
		var posts: Dictionary[Vector2, String] = _all_posts()
		var rocks: Dictionary[Vector2i, HillDressing.Rock] = HillDressing.rocks(world_seed)
		for rock: Vector2i in rocks:
			var size: Vector3 = HillDressing.ROCK_SIZE_M[rocks[rock]]
			var half: float = maxf(size.x, size.z) / 2.0
			var square := Rect2(Vector2(rock) - Vector2.ONE * half, Vector2.ONE * half * 2.0)
			for at: Vector2 in posts:
				if square.has_point(at):
					problem = "seed %d: %s at %s stands in the hill rock at %s" % [world_seed, posts[at], at, rock]
					break
			if problem != "":
				break
		if problem != "":
			break
	_enter_world(was)
	_forget()
	return problem


## The drawings are worked out again only when the path network is: the same array until a reset.
func test_the_path_cache_follows_the_network() -> String:
	_forget()
	var first: Array[Array] = PathNetwork.lines()
	if not is_same(first, PathNetwork.lines()):
		return "The lines were worked out again with no reset"
	if not first.is_read_only():
		return "The lines can be changed from outside"
	var image: PackedByteArray = DrawnPaths.field_image().get_data()
	PathNetwork.reset()
	var second: Array[Array] = PathNetwork.lines()
	if is_same(first, second):
		return "A reset gave back the old lines, so the drawings would not be worked out again"
	if not is_same(second, PathNetwork.lines()):
		return "The lines were worked out again after the reset with no second reset"
	if image != DrawnPaths.field_image().get_data():
		return "The same network drew a different path"
	return ""


## Seed A, then B, then A again gives A's drawing and lamps back.
func test_going_back_to_a_seed_gives_the_same_drawing() -> String:
	var was: int = GameState.world_seed
	var drawn: Array = []
	for world_seed: int in [7, 1234, 7]:
		_enter_world(world_seed)
		_forget()
		drawn.append([DrawnPaths.field_image().get_data(), _all_lamps().keys()])
	_enter_world(was)
	_forget()
	if drawn[0][0] != drawn[2][0]:
		return "Seed 7 drew a different path the second time"
	return "" if drawn[0][1] == drawn[2][1] else "Seed 7 got other lamps the second time"


func test_bay_drive_in_and_out() -> String:
	var held: Dictionary = SaveGame.snapshot()
	GameState.new_farm()
	GameState.world_seed = 1234
	var scene: Node = (load(LandMeasure.SCENE_PATH) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var problem: String = _bay(scene.get_node("WorldView/WorldViewport/World"))
	scene.free()
	var restored: String = SaveGame.restore(held)
	return problem if problem != "" else restored


func _bay(world: Node3D) -> String:
	var bay: BramBay = world.get_node("BramBay")
	var slot: ModelSlot = bay.get_node("Visual")
	var floor_mesh := slot._model.find_child("floor", true, false) as MeshInstance3D
	var deck: AABB = floor_mesh.global_transform * floor_mesh.mesh.get_aabb()
	var pad: ModelSlot = world.get_node("RoverPadModel")
	var door: Dictionary = DrawnPaths.target("bram_bay", "works_gate")
	var facing := Vector2(slot.global_basis.z.x, slot.global_basis.z.z)
	if not facing.is_equal_approx(door.out) or not (door.at as Vector2).is_equal_approx(Vector2(deck.end.x, deck.get_center().z)):
		return "The pavement misses the open face of the shed"
	if door.half * 2 != bay.get_node("Shape").shape.size.x:
		return "The threshold is narrower than the pad"
	var ground: float = RoadSurface.ground_m(door.at, {}, {})
	var top: float = pad._model.global_position.y + 0.17
	if deck.end.y - ground < 0.03 or top - deck.end.y < 0.03:
		return "Ground, floor and pad too close: %s" % [[ground, deck.end.y, top]]
	var rover: RoverController = world.get_node("Rover")
	var line: Array[Vector2] = []
	for i: int in PathNetwork.paths().size():
		if PathNetwork.paths()[i].to == "bram_bay":
			line = DrawnPaths.line(i).duplicate()
	var middle: Vector3 = RoverAutopilot.stop_position("bram_bay")
	if bay.position != middle - Vector3.UP * middle.y or line.front() != PathNetwork.node_at("works_gate"):
		return "The gate or parking spot moved"
	line.append(Vector2(middle.x, middle.z))
	for direction: int in 2:
		var rows: Array[Array] = RoadSurface.samples(line)
		for i: int in rows.size() - 1:
			var a: Vector2 = rows[i][0]
			var b: Vector2 = rows[i + 1][0]
			if a.x < door.at.x + 3.7 and not is_equal_approx(a.y, middle.z):
				return "The turn runs into the last straight at %s" % a
			var motion := Vector3(b.x - a.x, 0, b.y - a.y)
			var pose := Transform3D(Basis.looking_at(motion.normalized()), Vector3(a.x, 0.05, a.y))
			if rover.test_move(pose, motion):
				return "The tractor clips something at %s" % a
		line.reverse()
	for stop: String in RoverAutopilot.stop_ids():
		if stop == "bram_bay":
			continue
		var other: Vector3 = RoverAutopilot.stop_position(stop)
		for goal: Vector3 in [middle, other]:
			var here: Vector3 = other if goal == middle else middle
			var pose := Transform3D(Basis.IDENTITY, here)
			var arrived: bool = false
			for tick: int in 6000:
				var aim: Vector3 = RoverAutopilot.waypoint(pose.origin, goal)
				var step: Dictionary = RoverAutopilot.step_toward(pose, aim, 0.1)
				var next: Transform3D = step.transform
				var motion: Vector3 = next.origin - pose.origin
				# Only sweep the approach. A distant stop may lie beyond other terrain.
				if not motion.is_zero_approx() and (pose.origin.distance_to(middle) < 9.0 or next.origin.distance_to(middle) < 9.0) \
						and rover.test_move(Transform3D(next.basis, pose.origin), motion):
					return "Autopilot blocked from %s to %s" % [pose.origin, next.origin]
				pose = next
				if step.arrived and aim.x == goal.x and aim.z == goal.z:
					arrived = true
					break
			if not arrived:
				return "Autopilot never reached %s" % goal
	CoopWalkers.out.erase(GameState.local_player_id)
	rover.global_position = middle
	GameState.park_rover(GameState.ROVER, Transform3D(Basis.IDENTITY, middle))
	bay._on_body_entered(rover)
	if not bay.rover_inside or not GameState.fuel_at_bram_bay(GameState.local_player_id):
		return "No trade or fuel at the middle"
	for node: CollisionShape3D in slot.get_node("Frame").get_children():
		var p: Vector3 = node.global_position
		if not RiverSave._in_frame(Vector2(p.x, p.z), Basis.IDENTITY):
			return "No recovery at %s" % node.name
	for x: int in range(12, 22):
		for z: int in range(-6, 2):
			var old := Transform3D(Basis(Vector3.UP, x * 0.4), Vector3(x, 0.05, z))
			GameState.park_rover(GameState.ROVER, old)
			RiverSave._move_bay_rovers(GameState)
			var now: Transform3D = GameState.parked_rover_transform(GameState.ROVER)
			if RiverSave._in_frame(Vector2(now.origin.x, now.origin.z), now.basis) or (rover.test_move(now, Vector3.UP * 0.01) and old != now):
				return "Parked tractor still stuck at %s" % now.origin
	# A tractor on the air dryer's spot moves off it, down to the ground it lands on.
	var dryer := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(14.6, 0.05, -5.3))
	GameState.park_rover(GameState.ROVER, dryer)
	if RiverSave._move_bay_rovers(GameState) != 1:
		return "A tractor on the air dryer was left there"
	var off: Transform3D = GameState.parked_rover_transform(GameState.ROVER)
	if RiverSave._in_frame(Vector2(off.origin.x, off.origin.z), off.basis):
		return "Still on the air dryer or the frame at %s" % off.origin
	var ground_m: float = Terrain.highest_under(Transform3D(off.basis, off.origin), GameState.dug)
	if not is_equal_approx(off.origin.y, ground_m + 0.05):
		return "Moved tractor floats or sinks: %s over ground %s" % [off.origin.y, ground_m]
	# Loading again changes nothing, and a tractor parked right stays exactly where it is.
	if RiverSave._move_bay_rovers(GameState) != 0 or GameState.parked_rover_transform(GameState.ROVER) != off:
		return "A second load moved the tractor again"
	var right := Transform3D(Basis(Vector3.UP, 1.1), Vector3(16.0, 0.123, -2.0))
	GameState.park_rover(GameState.ROVER, right)
	if RiverSave._move_bay_rovers(GameState) != 0 or GameState.parked_rover_transform(GameState.ROVER) != right:
		return "A tractor parked right in the bay was moved"
	return ""


func test_old_fences_on_the_bay_turn_load() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var data: Dictionary = GameState.farm_to_dict()
	var fences: Dictionary = {}
	for cell: Vector2i in [Vector2i(11, -1), Vector2i(12, -2)]:
		if not BiomeData.is_road_cell(cell) or Terrain.can_dig(cell):
			return "Wrong bay fixture at %s" % cell
		fences[cell] = {"kind": "fence", "rot": 0}
	data["structures"] = fences.duplicate(true)
	var problem: String = GameState.farm_from_dict(data)
	for cell: Vector2i in fences:
		if GameState.structures.get(cell, {}).get("kind") != "fence":
			problem = "Lost a fence at %s" % cell
	var restored: String = SaveGame.restore(held)
	return problem if problem != "" else restored
