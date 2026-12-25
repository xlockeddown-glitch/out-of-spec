extends RefCounted
## The natural land: hills a rover can climb, that leave the farm and its uplink be.

const OldLand: GDScript = preload("res://tests/helpers/old_land.gd")
const STEEPEST_DEG: float = 15.0
const ANTENNA_M: float = 2.0
## The old 160 m land (|x|, |z| <= 80), frozen before the land grew to 240 m. Never change it.
const HASH: int = 1162163701
## The whole 240 m land.
const LAND_HASH: int = 758204189

var _none: Dictionary[Vector2i, int] = {}


func _at(x: int, z: int) -> float:
	return Terrain.natural(Vector2i(x, z))


func test_every_triangle_of_the_land_is_gentle() -> String:
	# Keep the 15 degree limit on every original hill. The bowl and all its
	# joins are checked separately in test_pucker_land.
	return OldLand.before_pucker(_every_triangle_of_the_land_is_gentle)


func _every_triangle_of_the_land_is_gentle() -> String:
	var steepest: float = tan(deg_to_rad(STEEPEST_DEG))
	for x: int in range(-Terrain.HALF_M, Terrain.HALF_M):
		for z: int in range(-Terrain.HALF_M, Terrain.HALF_M):
			# The banks of the wash and the river are steeper; test_ford and test_west_river keep them drivable.
			if Terrain.wash_out(Vector2(x + 0.5, z + 0.5)) < Terrain.WASH_REACH + 0.3 or WestRiver.shore_m(Vector2(x + 0.5, z + 0.5)) < WestRiver.REACH_M + 1.0:
				continue
			# Either way a square is cut in two, a triangle has one side along x and one along z.
			for x_side: float in [_at(x + 1, z) - _at(x, z), _at(x + 1, z + 1) - _at(x, z + 1)]:
				for z_side: float in [_at(x, z + 1) - _at(x, z), _at(x + 1, z + 1) - _at(x + 1, z)]:
					if Vector2(x_side, z_side).length() > steepest:
						return "The land at (%d, %d) is too steep." % [x, z]
	return ""


func test_there_are_hills_and_valleys_within_bounds() -> String:
	var highest: float = 0.0
	var lowest: float = 0.0
	for x: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1):
		for z: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1):
			highest = maxf(highest, _at(x, z))
			lowest = minf(lowest, _at(x, z))
	if highest < 5.0 or highest > 6.0:
		return "The highest hill is %.2f m, not about 6 m." % highest
	if lowest > -0.5 or lowest < -1.5:
		return "The lowest valley is %.2f m, not a shallow one." % lowest
	return ""


func test_the_same_land_on_every_pc() -> String:
	return OldLand.check(_old_land_the_same_land_on_every_pc)


func _old_land_the_same_land_on_every_pc() -> String:
	# Hashing every height catches any change; saves and co-op count on none.
	# HASH is the old 160 m land's, frozen before the land grew: the middle is unchanged.
	var hashed: int = 17
	for z: int in range(-Terrain.OLD_HALF_M, Terrain.OLD_HALF_M + 1):
		for x: int in range(-Terrain.OLD_HALF_M, Terrain.OLD_HALF_M + 1):
			var parts: float = _at(x, z) * Terrain.HEIGHT_PARTS
			if absf(Terrain._work_out(x, z) - _at(x, z)) > 0.0:
				return "What was kept for (%d, %d) is not what it works out to." % [x, z]
			hashed = (hashed * 31 + int(parts)) & 0xffffffff
	return "" if hashed == HASH else "The old middle changed: its hash is %d." % hashed


func test_the_same_240_m_land_on_every_pc() -> String:
	return OldLand.check(_old_land_the_same_240_m_land_on_every_pc)


func _old_land_the_same_240_m_land_on_every_pc() -> String:
	# The whole land, ring included, as heights in whole parts of a meter.
	var hashed: int = 17
	for z: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1):
		for x: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1):
			var parts: float = _at(x, z) * Terrain.HEIGHT_PARTS
			if parts != roundf(parts):
				return "The height at (%d, %d) is not a whole number of parts." % [x, z]
			hashed = (hashed * 31 + int(parts)) & 0xffffffff
	return "" if hashed == LAND_HASH else "The land changed: its hash is %d." % hashed


func test_the_road_to_the_relay_is_level() -> String:
	var dish: Vector3 = _dish()
	for i: int in 71:
		for aside: int in range(-3, 4):
			var at := Vector2i(-i + aside, -i - aside)
			if not Terrain.is_level(Vector2(at)) or Terrain.natural(at) != 0.0:
				return "The road is not level at %s." % at
			if _hidden(Vector3(at.x, ANTENNA_M, at.y), dish):
				return "The land hides the relay from the road at %s." % at
	return "" if not Terrain.is_level(Vector2(-60, -40)) else "The road must not be all the land."


func test_the_farm_sees_the_relay() -> String:
	var dish: Vector3 = _dish()
	for x: int in range(-33, 34):
		for z: int in range(-33, 34):
			if Vector2(x, z).length() <= Terrain.FARM_LEVEL_M and _hidden(Vector3(x, ANTENNA_M, z), dish):
				return "The land hides the relay from (%d, %d)." % [x, z]
	# Behind the far hill it must not be seen.
	for x: int in range(34, 80):
		var ground_m: float = Terrain.height(Vector2(x, x), _none)
		if _hidden(Vector3(x, ground_m + ANTENNA_M, x), dish):
			return ""
	return "No hill hides the relay."


func _dish() -> Vector3:
	var scene: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var relay: SatelliteRelay = scene.find_child("SatelliteRelay")
	var dish: Vector3 = relay.position + relay.uplink_point.position
	scene.free()
	return dish


func _hidden(from: Vector3, to: Vector3) -> bool:
	var step: Vector3 = (to - from) / ceilf(from.distance_to(to))
	for i: int in int(ceilf(from.distance_to(to))):
		var at: Vector3 = from + step * i
		if Terrain.height(Vector2(at.x, at.z), _none) > at.y:
			return true
	return false


func test_nothing_in_the_scene_floats_or_is_buried() -> String:
	var scene: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var problem: String = _not_on_level(scene.find_child("World"), Transform3D.IDENTITY)
	scene.free()
	return problem


func _not_on_level(of: Node, under: Transform3D) -> String:
	# The ore fissures stand on the Badlands hills and set their own height (OreFissure).
	if of is OreFissure:
		return ""
	if of.name == &"Fissures":
		var parent: Transform3D = under * (of as Node3D).transform
		if not parent.is_equal_approx(Transform3D.IDENTITY):
			return "The Fissures parent is not at the origin, so a fissure's local y is not its world y."
	var here: Transform3D = under * (of as Node3D).transform if of is Node3D else under
	# The plateau rim's rocks are the widest near the edge, 1 m each way.
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		if not Terrain.is_level(Vector2(here.origin.x, here.origin.z) + corner):
			return "%s stands on a hill." % of.name
	for child: Node in of.get_children():
		var problem: String = _not_on_level(child, here)
		if problem != "":
			return problem
	return ""


## The farm's ground, written down (sRGB).
const FARM_GREEN := Color("#75B660")


## Level ground has no height tint; only a biome's own colour (step 5) may tint it, and
## the farm's is its green, and the blend reaches only a few metres into it, so level
## ground on the whole plot is exactly the farm green. It is drawn and walked on at height 0.
func test_level_ground_keeps_its_color() -> String:
	var ground := TerrainGround.new()
	ground._ready()
	var problem: String = ""
	var green: Color = FARM_GREEN.srgb_to_linear()
	var plot: int = int(BiomeData.PLOT_HALF_M)
	var level: Dictionary[Vector2i, bool] = {}
	for x: int in range(-plot, plot + 1):
		for z: int in range(-plot, plot + 1):
			if not Terrain.is_level(Vector2(x, z)):
				continue
			level[Vector2i(x, z)] = false
			var i: int = ground._index(x, z)
			if not ground._tints[i].is_equal_approx(green):
				problem = "Level ground is tinted at (%d, %d)." % [x, z]
			if ground._heights[i] != 0.0 or ground._shape.map_data[i] != 0.0:
				problem = "Level ground at (%d, %d) stands at %.3f m and is walked on at %.3f m." % [x, z, ground._heights[i], ground._shape.map_data[i]]
	for chunk: Vector2i in ground._chunks:
		var drawn: MeshInstance3D = ground._chunks[chunk]
		for point: Vector3 in drawn.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var at := Vector2i(roundi(point.x), roundi(point.z))
			if level.has(at):
				level[at] = true
				if absf(point.y + drawn.position.y + ground.position.y) > 0.001:
					problem = "Level ground at %s is drawn at %.3f m." % [at, point.y + drawn.position.y]
	if level.size() != (2 * plot + 1) ** 2 or level.values().has(false):
		problem = "Some of the plot is not level, or not drawn."
	if ground._tints[ground._index(48, 47)].is_equal_approx(green):
		problem = "A hill must not look like level ground."
	ground.free()
	return problem


func test_a_rover_saved_inside_a_hill_comes_back_on_it() -> String:
	var tree: SceneTree = Engine.get_main_loop()
	# Leaving the tree parks it.
	var parked: Dictionary = GameState.rover_transforms.duplicate()
	var ground := TerrainGround.new()
	tree.root.add_child(ground)
	var rover := RoverController.new()
	rover.ground = ground
	tree.root.add_child(rover)
	var problem: String = ""
	rover.global_position = Vector3(48, 0.05, 47)
	rover._put_back_on_land()
	if rover.global_position.y < 6.0:
		problem = "It must come back on top of the hill."
	rover.global_position = Vector3(300, -900, 0)
	rover._put_back_on_land()
	if rover.global_position.x > Terrain.HALF_M or rover.global_position.y < Terrain.height(Vector2(Terrain.HALF_M - 1.0, 0), _none):
		problem = "It must come back onto the land."
	rover.global_position = Vector3(3, 0.0, 2)
	rover._put_back_on_land()
	if rover.global_position != Vector3(3, 0, 2):
		problem = "On the farm it must stay where it was."
	rover.global_position = Vector3(48, 6.3, 47)
	rover._put_back_on_land()
	if not is_equal_approx(rover.global_position.y, 6.3):
		problem = "On the hill it must stay where it was."
	rover.free()
	ground.free()
	GameState.rover_transforms.assign(parked)
	return problem


func test_a_rover_parked_in_a_pit_stays_there_on_load() -> String:
	var tree: SceneTree = Engine.get_main_loop()
	var parked: Dictionary = GameState.rover_transforms.duplicate()
	var dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	for x: int in range(23, 26):
		for z: int in range(22, 25):
			GameState.dug[Vector2i(x, z)] = 2
	var at := Vector3(49, Terrain.height(Vector2(49, 47), GameState.dug), 47)
	var ground := TerrainGround.new()
	tree.root.add_child(ground)
	var rover := RoverController.new()
	rover.ground = ground
	tree.root.add_child(rover)
	rover.global_position = at
	rover._put_back_on_land()
	var problem: String = "" if is_equal_approx(rover.global_position.y, at.y) else "It was put on top of the pit."
	GameState.rover_transforms[rover.rover_id] = Transform3D(Basis.IDENTITY, at + Vector3.DOWN * 0.05)
	rover._set_following(false)
	if problem == "" and (rover.global_position.x != at.x or rover.global_position.y < at.y):
		problem = "Taken over, it must be above the ground."
	rover.free()
	ground.free()
	GameState.dug.assign(dug)
	GameState.rover_transforms.assign(parked)
	return problem


func test_a_rover_cannot_drive_off_the_land() -> String:
	var tree: SceneTree = Engine.get_main_loop()
	var ground := TerrainGround.new()
	var parked: Dictionary = GameState.rover_transforms.duplicate()
	var rover := RoverController.new()
	rover.ground = ground
	tree.root.add_child(rover)
	var edge_m: float = Terrain.HALF_M - rover.wheelbase_m
	var problem: String = ""
	# A guest's driving wears nothing here.
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		rover.global_position = way * (edge_m + 0.5)
		rover._drive(0.0)
		if not rover.global_position.is_equal_approx(way * edge_m):
			problem = "Toward %s it got to %s." % [way, rover.global_position]
	var inside := Vector3(edge_m - 0.5, 0.0, 0.0)
	rover.global_position = inside
	rover._drive(0.0)
	if problem == "" and not rover.global_position.is_equal_approx(inside):
		problem = "On the land it must be left alone."
	rover.ground = null
	rover.global_position = Vector3(edge_m + 0.5, 0.0, 0.0)
	rover._drive(0.0)
	if problem == "" and not is_equal_approx(rover.global_position.x, edge_m + 0.5):
		problem = "The tunnels have no land to keep it on."
	tree.root.remove_child(rover)
	rover.free()
	ground.free()
	FarmCommands.guest = guest
	GameState.rover_transforms.assign(parked)
	return problem
