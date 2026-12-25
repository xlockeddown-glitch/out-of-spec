extends RefCounted
## The wash under the arch: where it is, what it changes, and what it stops.

const OldLand: GDScript = preload("res://tests/helpers/old_land.gd")
const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
## Fixed terrain seed so scatter placement never makes these tests flaky.
const SEED: int = 424242
## The ground outside the wash as it was before the wash was cut: every whole meter's
## height in 1/256 m, hashed as 17 * 31 + height each, in order, over the old 160 m
## land (the ring added later has no wash).
const LAND_HASH: int = 93351249
## The height the pool is drawn at: 3 cm over the water's own level.
const SHEET_M: float = 1.73
## The pool's points in each ring.
const TURNS: int = 96
## The pool's outline is found in steps, so it may end this little past the wash's edge.
const WASH_ROUNDING: float = 0.001
## The least share of the wet ground that the pool is drawn over.
const MIN_COVERED: float = 0.8

var _none: Dictionary[Vector2i, int] = {}


func _ford() -> Ford:
	var ford := Ford.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ford)
	return ford


## How many of the ford's blocks on `layers` a segment meets.
func _stops(ford: Ford, from: Vector3, to: Vector3, layers: int) -> int:
	var found: int = 0
	for body: Node in ford.get_children():
		if not body is StaticBody3D or (body as StaticBody3D).collision_layer & layers == 0:
			continue
		var box := (body.get_child(0) as CollisionShape3D).shape as BoxShape3D
		var middle: Vector3 = (body as StaticBody3D).position
		if AABB(middle - box.size * 0.5, box.size).intersects_segment(from, to) != null:
			found += 1
	return found


func _ellipse_points() -> Array[Vector2]:
	var found: Array[Vector2] = []
	for i: int in 48:
		var turn: float = i * TAU / 48.0
		for out: float in [Terrain.WASH_REACH, 1.0, 0.5]:
			found.append(Terrain.WASH_AT + Vector2(cos(turn), sin(turn)) * Terrain.WASH_RADII * out)
	return found


func test_the_land_is_the_same_outside_the_wash() -> String:
	return OldLand.check(_old_land_the_land_is_the_same_outside_the_wash)


func _old_land_the_land_is_the_same_outside_the_wash() -> String:
	var hashed: int = 17
	var changed: int = 0
	for z: int in range(-Terrain.OLD_HALF_M, Terrain.OLD_HALF_M + 1):
		for x: int in range(-Terrain.OLD_HALF_M, Terrain.OLD_HALF_M + 1):
			if Terrain.wash_out(Vector2(x, z)) >= Terrain.WASH_REACH:
				hashed = (hashed * 31 + roundi(Terrain.natural(Vector2i(x, z)) * 256.0)) & 0xffffffff
			elif absf(Terrain.natural(Vector2i(x, z)) - Terrain._land(x, z)) > 1.0 / Terrain.HEIGHT_PARTS:
				changed += 1
	if hashed != LAND_HASH:
		return "The ground outside the wash changed: its hash is %d." % hashed
	return "" if changed > 20 else "The wash must cut the ground, not %d points." % changed


func test_the_wash_is_away_from_everything_in_use() -> String:
	var tunnel := Vector2(GameState.TUNNEL_PAD.x, GameState.TUNNEL_PAD.z)
	for at: Vector2 in _ellipse_points():
		if Terrain.is_level(at) or Terrain.is_level(at + Vector2(3.0, 3.0)) or Terrain.is_level(at - Vector2(3.0, 3.0)):
			return "The wash at %s is on or by level ground." % at
		if at.length() < Terrain.FARM_LEVEL_M + 20.0 or at.distance_to(tunnel) < 30.0 or at.distance_to(Terrain.RELAY) < 100.0:
			return "The wash at %s is too near the farm, the tunnels or the relay." % at
	# Nothing of the scene, the spawn and the pads included, stands in or by it.
	var farm: Node = FarmScene.instantiate()
	var world: Node = farm.get_node("WorldView/WorldViewport/World")
	var problem: String = ""
	for node: Node in world.find_children("*", "Node3D", true, false):
		if node is Camera3D or node is Light3D or node.name in ["Ford", "HillDressing", "Ground", "Rocks"]:
			continue
		var at := Vector2((node as Node3D).position.x, (node as Node3D).position.z)
		if Terrain.wash_out(at) < Terrain.WASH_REACH + 0.5:
			problem = "%s stands at %s, in or by the wash." % [node.name, at]
	farm.free()
	return problem


func test_the_arch_stands_dry_and_the_wash_is_beside_it() -> String:
	var arch := Vector2i(63, 3)
	var half: Vector2 = HillDressing.rock_half_m(arch)
	for x: int in range(-4, 5):
		for z: int in range(-4, 5):
			var at: Vector2 = Vector2(arch) + half * Vector2(x, z) / 4.0
			if Terrain.water_depth_m(at) > 0.0:
				return "The arch's foot at %s is wet." % at
			if absf(Terrain.natural(Vector2i(at.round())) - Terrain._land(roundi(at.x), roundi(at.y))) > 1.0 / Terrain.HEIGHT_PARTS:
				return "The ground under the arch at %s moved." % at
	for rock: Vector2i in HillDressing.ROCKS:
		var rock_half: Vector2 = HillDressing.rock_half_m(rock)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			if Terrain.water_depth_m(Vector2(rock) + corner * rock_half) > 0.0:
				return "The rock at %s stands in water." % rock
	var water_z: float = Terrain.WASH_AT.y - Terrain.WASH_RADII.y
	return "" if water_z - (arch.y + half.y) < 2.5 else "The wash is not by the arch."


func test_the_water_is_deep_in_the_middle_and_held_by_the_ground() -> String:
	var middle: float = Terrain.water_depth_m(Terrain.WASH_DEEP_AT)
	if not Terrain.is_deep(Terrain.WASH_DEEP_AT) or middle < 0.8 or middle > 1.2:
		return "The middle must be deep, not %s m." % middle
	var shallow: int = 0
	var deep: int = 0
	for x: int in range(-14, 15):
		for z: int in range(-10, 11):
			var at: Vector2 = Terrain.WASH_AT + Vector2(x, z) * 0.5
			var depth: float = Terrain.water_depth_m(at)
			if depth > 0.0 and Terrain.wash_out(at) >= 1.0:
				return "Water at %s is outside its ellipse." % at
			if depth > 0.0 and Terrain.height(at, _none) >= Terrain.WASH_LEVEL_M:
				return "Water is above the ground at %s." % at
			if Terrain.is_deep(at):
				deep += 1
			elif depth > 0.0:
				shallow += 1
	# No spill: the ground just outside the ellipse is above the water, but for the
	# north side, where the arch's hill stands.
	for at: Vector2 in _ellipse_points():
		var out: float = Terrain.wash_out(at)
		if out >= 1.0 and out < 1.1 and at.y > Terrain.WASH_AT.y - 1.0 and Terrain.height(at, _none) < Terrain.WASH_LEVEL_M:
			return "The rim at %s is under the water's level." % at
	return "" if shallow > 60 and deep > 15 else "There is %d shallow and %d deep." % [shallow, deep]


func _flat_area(outline: PackedVector2Array) -> float:
	var twice: float = 0.0
	for index: int in outline.size():
		twice += outline[index].cross(outline[(index + 1) % outline.size()])
	return absf(twice) * 0.5


func test_water_is_drawn_where_the_ground_is_wet() -> String:
	var ford: Ford = _ford()
	var water := ford.get_node("Water") as MeshInstance3D
	var shown: bool = water.is_visible_in_tree() and water.global_transform == Transform3D.IDENTITY
	var points: PackedVector3Array = water.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var faces: PackedVector3Array = water.mesh.get_faces()
	ford.free()
	var problem: String = "" if shown else "The drawn water is hidden or moved."
	var edge := PackedVector2Array()
	for index: int in points.size():
		var at := Vector2(points[index].x, points[index].z)
		if index >= points.size() - TURNS:
			edge.append(at)
		if Terrain.wash_out(at) > 1.0:
			problem = "The drawn water at %s is outside the wash." % at
		if absf(points[index].y - SHEET_M) > 0.0005:
			problem = "The drawn water at %s stands at %.4f m." % [at, points[index].y]
	# The faces fill the whole outline: their areas from above add up to its own.
	var filled: float = 0.0
	for face: int in range(0, faces.size(), 3):
		filled += _flat_area(PackedVector2Array([Vector2(faces[face].x, faces[face].z), Vector2(faces[face + 1].x, faces[face + 1].z), Vector2(faces[face + 2].x, faces[face + 2].z)]))
	# Ten rings of 96 quads.
	if faces.size() != 1920 * 3 or absf(filled - _flat_area(edge)) > 0.05:
		problem = "The water's %d faces fill %.2f of its %.2f m2." % [faces.size() / 3.0, filled, _flat_area(edge)]
	# Wet half meters under the sheet. How it meets its bank is in test_ford_pool.gd.
	var wet: int = 0
	for x: int in range(-14, 15):
		for z: int in range(-10, 11):
			var at: Vector2 = Terrain.WASH_AT + Vector2(x, z) * 0.5
			wet += int(Terrain.water_depth_m(at) > 0.0 and Geometry2D.is_point_in_polygon(at, edge))
	if wet < 100:
		problem = "Only %d wet places show water." % wet
	return problem


## The pool's sheet, seen from above: inside the wash, at the water's level, and over nearly all of the wet ground.
func test_the_pool_covers_nearly_all_of_the_wet_ground() -> String:
	var ford: Ford = _ford()
	var water := ford.get_node("Water") as MeshInstance3D
	var to_farm: Transform3D = water.global_transform
	var corners := PackedVector2Array()
	var problem: String = ""
	for raw: Vector3 in water.mesh.get_faces():
		var point: Vector3 = to_farm * raw
		var at := Vector2(point.x, point.z)
		corners.append(at)
		if Terrain.wash_out(at) > 1.0 + WASH_ROUNDING:
			problem = "The water at %s is outside the wash (%.4f)." % [at, Terrain.wash_out(at)]
		if absf(point.y - Terrain.WASH_LEVEL_M - CuteNearLook.WATER_LIFT_M) > 0.001:
			problem = "The water at %s is %.3f m high." % [at, point.y]
	ford.free()
	if problem != "":
		return problem
	if not _is_covered(corners, Terrain.WASH_DEEP_AT):
		return "No water is drawn over the deep middle."
	var wet: int = 0
	var covered: int = 0
	for x: int in range(-28, 29):
		for z: int in range(-20, 21):
			var at: Vector2 = Terrain.WASH_AT + Vector2(x, z) * 0.25
			if Terrain.water_depth_m(at) <= 0.0:
				continue
			wet += 1
			var is_drawn: bool = _is_covered(corners, at)
			covered += int(is_drawn)
			if Terrain.is_deep(at) and not is_drawn:
				return "No water is drawn over the deep ground at %s." % at
	# The shore is smoothed, so a little of the shallow rim stays under the bank's sand.
	return "" if wet > 400 and covered > wet * MIN_COVERED else "Water is drawn over %d of %d wet places." % [covered, wet]


## True when a triangle of `corners` (three points each) lies over `at`.
func _is_covered(corners: PackedVector2Array, at: Vector2) -> bool:
	for i: int in range(0, corners.size(), 3):
		if Geometry2D.point_is_inside_triangle(at, corners[i], corners[i + 1], corners[i + 2]):
			return true
	return false


func test_deep_water_stops_a_rover_and_shallow_water_does_not() -> String:
	var ford: Ford = _ford()
	var problem: String = ""
	var wheel_m: float = 0.3
	# Straight across the deep middle, and at the height of a wheel.
	var from := Vector3(Terrain.WASH_DEEP_AT.x - 6.0, Terrain.WASH_LEVEL_M - 0.5, Terrain.WASH_DEEP_AT.y)
	if _stops(ford, from, from + Vector3(12.0, 0.0, 0.0), Ford.LAYER_WORLD) == 0:
		problem = "Deep water must stop the rover"
	# The signal's line is not stopped: the blocks are only on the world's layer.
	for body: Node in ford.get_children():
		if body is StaticBody3D and (body as StaticBody3D).collision_layer != Ford.LAYER_WORLD:
			problem = "A block is on layer %d" % (body as StaticBody3D).collision_layer
	# Every place of the deep is blocked at a wheel's height; no place of the shallows is.
	for x: int in range(-16, 17):
		for z: int in range(-12, 13):
			var at: Vector2 = Terrain.WASH_AT + Vector2(x, z) * 0.25
			var ground_m: float = Terrain.height(at, _none)
			var top := Vector3(at.x, ground_m + wheel_m + 0.01, at.y)
			var blocked: int = _stops(ford, top - Vector3.UP * 0.01, top, Ford.LAYER_WORLD)
			if Terrain.is_deep(at) and blocked == 0:
				problem = "Deep water at %s doesn't stop the rover." % at
			elif Terrain.water_depth_m(at) < Terrain.WASH_BLOCK_M - 0.35 and blocked > 0:
				problem = "Shallow water at %s stops the rover." % at
	ford.free()
	return problem


func test_no_rover_can_drive_onto_the_blocks() -> String:
	# A rover rests on the highest ground under its box, and its box reaches 1.45 m.
	var top_m: float = Terrain.WASH_LEVEL_M + Ford.BLOCK_ABOVE_M
	for x: int in range(54 * 4, 72 * 4):
		for z: int in range(2 * 4, 16 * 4):
			var at: Vector2 = Vector2(x, z) * 0.25
			if Ford.gap_m(at) < Terrain.ROVER_REACH_M * 2.0 and Terrain.height(at, _none) > top_m - 1.0:
				return "The ground at %s is over the blocks." % at
	return ""


func test_the_ford_and_the_drawn_blocks_agree() -> String:
	var ford: Ford = _ford()
	var area_m2: float = 0.0
	for body: Node in ford.get_children():
		if body is StaticBody3D:
			var box := (body.get_child(0) as CollisionShape3D).shape as BoxShape3D
			area_m2 += box.size.x * box.size.z
	ford.free()
	var listed: float = Ford.blocks().size() * Ford.BLOCK_M * Ford.BLOCK_M
	return "" if absf(area_m2 - listed) < 0.01 else "%s m2 of blocks, %s listed." % [area_m2, listed]


func test_a_line_across_the_ford_is_all_shallow_and_gentle() -> String:
	# From dry ground on the west to dry ground on the east, by the shallows, with
	# room for the rover's width all the way.
	var z: float = 9.8
	var last: float = Terrain.height(Vector2(54.0, z), _none)
	var wet: int = 0
	var x: float = 54.0
	while x <= 72.0:
		var at := Vector2(x, z)
		var ground_m: float = Terrain.height(at, _none)
		if Terrain.is_deep(at):
			return "Deep water on the ford at %s." % at
		if Ford.gap_m(at) < Terrain.ROVER_HALF_WIDTH_M + 0.1:
			return "The deep stops a rover at %s." % at
		if absf(ground_m - last) > 0.25 * tan(deg_to_rad(30.0)):
			return "The ford is too steep at %s." % at
		if Terrain.water_depth_m(at) > 0.0:
			wet += 1
		last = ground_m
		x += 0.25
	return "" if wet > 20 else "The ford has water for only %d steps." % wet


func test_the_wash_banks_are_climbable() -> String:
	var steepest: float = tan(deg_to_rad(40.0))
	for x: int in range(48, 80):
		for z: int in range(0, 20):
			var a: float = Terrain.natural(Vector2i(x, z))
			var rise := Vector2(Terrain.natural(Vector2i(x + 1, z)) - a, Terrain.natural(Vector2i(x, z + 1)) - a)
			var back := Vector2(Terrain.natural(Vector2i(x + 1, z + 1)) - Terrain.natural(Vector2i(x, z + 1)), Terrain.natural(Vector2i(x + 1, z + 1)) - Terrain.natural(Vector2i(x + 1, z)))
			if maxf(rise.length(), back.length()) > steepest:
				return "The ground at (%d, %d) is steeper than 40 degrees." % [x, z]
	return ""


func test_a_rover_in_deep_water_is_put_out_of_it() -> String:
	for x: int in range(-24, 25):
		for z: int in range(-16, 17):
			var at: Vector2 = Terrain.WASH_AT + Vector2(x, z) * 0.25
			var out: Vector2 = Terrain.clear_of_deep(at)
			if out == at:
				if Terrain.is_deep(at):
					return "A rover at %s stays in the deep." % at
				continue
			if out.distance_to(at) > 6.0:
				return "A rover at %s goes to %s." % [at, out]
			# Its whole box is clear, whichever way it is turned.
			for turn: int in 12:
				for corner: Vector2 in [Vector2(0.8, 1.2), Vector2(-0.8, 1.2), Vector2(0.8, 0.0), Vector2(0.0, 1.2)]:
					if Ford.gap_m(out + corner.rotated(turn * TAU / 12.0)) <= 0.0:
						return "A rover at %s is put in the deep at %s." % [at, out]
	var dry := Vector2(40.0, 40.0)
	return "" if Terrain.clear_of_deep(dry) == dry else "A rover on dry ground must stay."


func test_the_water_can_not_be_dug_in_or_beside() -> String:
	var why: String = Terrain.dig_problem(Terrain.cell_at(Terrain.WASH_AT), _none, SEED, {})
	if why != "Too near the water to dig." or Terrain.dig_problem(Terrain.cell_at(Terrain.WASH_DEEP_AT), _none, SEED, {}) != why:
		return "Digging the water says \"%s\"." % why
	for at: Vector2 in _ellipse_points():
		if Terrain.wash_out(at) < 1.0 and Terrain.dig_problem(Terrain.cell_at(at), _none, SEED, {}) == "":
			return "Digging at %s must be refused." % at
		if Terrain.wash_out(at) < 0.9 and Terrain.dig_problem(Terrain.cell_at(at), _none, SEED, {}) != why:
			return "Digging the water at %s must say why." % at
	var beside: Vector2i = Terrain.cell_at(Terrain.WASH_AT + Vector2(Terrain.WASH_RADII.x + 0.5, 0.0))
	if Terrain.dig_problem(beside, _none, SEED, {}) != why:
		return "The cell beside the water must be refused."
	var far: Vector2i = Terrain.cell_at(Terrain.WASH_AT - Vector2(0.0, Terrain.WASH_RADII.y + 5.0))
	if Terrain.dig_problem(far, _none, SEED, {}) != "":
		return "Digging far from the water says \"%s\"." % Terrain.dig_problem(far, _none, SEED, {})
	return ""


func test_an_older_save_with_digging_in_the_wash_loads_and_leaves_the_bed() -> String:
	var dug: Dictionary[Vector2i, int] = {}
	for x: int in range(52, 76, 2):
		for z: int in range(0, 20, 2):
			var cell: Vector2i = Terrain.cell_at(Vector2(x, z))
			if Terrain.is_near_water(cell):
				dug[cell] = 1
	if dug.size() < 8:
		return "The save must have digging by the water, not %d cells." % dug.size()
	if Terrain.dug_problem(dug) != "":
		return "The save must still load: %s" % Terrain.dug_problem(dug)
	for x: int in range(48, 80):
		for z: int in range(0, 24):
			if Terrain.point_height(Vector2i(x, z), dug) != Terrain.natural(Vector2i(x, z)):
				return "The bed at (%d, %d) changed with the digging." % [x, z]
	# And it is driven: nowhere steeper than a rover climbs.
	for x: int in range(48, 80):
		for z: int in range(0, 24):
			var a: float = Terrain.point_height(Vector2i(x, z), dug)
			var rise := Vector2(Terrain.point_height(Vector2i(x + 1, z), dug) - a, Terrain.point_height(Vector2i(x, z + 1), dug) - a)
			if rise.length() >= 1.0:
				return "(%d, %d) rises %s." % [x, z, rise.length()]
	return ""


func test_nothing_grows_in_or_by_the_water() -> String:
	for placed: HillDressing.Placed in HillDressing.plants():
		if Terrain.wash_out(Vector2(placed.at.x, placed.at.z)) < Terrain.WASH_REACH:
			return "The plant at %s is by the water." % placed.at
	return ""


func test_a_rover_wades_modestly_slower() -> String:
	if Terrain.WATER_SPEED >= 1.0 or Terrain.WATER_SPEED < 0.3:
		return "Wading must be modestly slower, not %s." % Terrain.WATER_SPEED
	var shallow := Vector2(60.0, 9.0)
	if Terrain.water_depth_m(shallow) <= 0.0 or Terrain.is_deep(shallow):
		return "The place to wade is not shallow water."
	return ""
