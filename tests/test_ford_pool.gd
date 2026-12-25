extends RefCounted
## The live ford's drawn pool against its ground and its blockers, and the exact place of the
## soft posts, clutter and spring. The soft shapes themselves are in test_cute_near_look.gd.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const SEED: int = 424242
## The height the pool is drawn at, written out so a moved sheet can't move it too.
const SHEET_M: float = 1.73
## The rover's crossing: z of its line, and x from dry ground to dry ground.
const CROSSING_Z: float = 9.8
const CROSSING_X := Vector2(54.0, 72.0)
## The drawn bank laps in over the pool's thin edge: how far out of the drawn water wet ground
## may lie under it, and how deep it may be there.
const LAP_M: float = 0.8
const LAP_DEPTH_M: float = 0.35
## The sand's small bars also lie over the water's own edge: how far in, and over how deep a bed.
const BAR_M: float = 0.56
const BAR_DEPTH_M: float = 0.39
## The pool's points in each ring.
const ROUND: int = 96
## Half a rover's width, written out so a narrower rover can't narrow the crossing.
const ROVER_HALF_M: float = 0.8
## The heights a banded post is asked for: the canyon's own, and its model's.
const POST_HEIGHTS: Array[float] = [1.6, 3.0]
## A cell under the east bank's sand that the player may dig.
const DUG_CELL := Vector2i(35, 4)
const WITH_MODEL: Array[StringName] = [&"scrub", &"dig_spoil", &"low_fence", &"survey_stake", &"instrument_case", &"cable_run", &"scrap"]
## Two worlds that place all nine kinds between them.
const SCATTER_SEEDS: Array[int] = [SEED, 1]
const CHUNK_M: int = 32
## Every kind's height in sixteenths of a meter, and how wide its piece is along x and z.
const HEIGHTS: Dictionary[StringName, int] = {
	&"cable_run": 2, &"survey_stake": 12, &"instrument_case": 5, &"low_fence": 6, &"scrub": 7,
	&"dig_spoil": 4, &"glass_shard": 8, &"ice_chip": 4, &"scrap": 3,
}
const WIDTHS: Dictionary[StringName, Vector2] = {
	&"cable_run": Vector2(1.249, 0.202), &"survey_stake": Vector2(0.19, 0.19), &"instrument_case": Vector2(0.56, 0.38),
	&"low_fence": Vector2(1.124, 0.16), &"scrub": Vector2(0.624, 0.613), &"dig_spoil": Vector2(0.94, 0.688),
	&"glass_shard": Vector2(0.244, 0.244), &"ice_chip": Vector2(0.5, 0.3125), &"scrap": Vector2(0.69, 0.496),
}
## The kinds without a model are tinted; the others keep their models' own colors.
const TINTS: Dictionary[StringName, Color] = {&"glass_shard": Color(0.27, 0.30, 0.34), &"ice_chip": Color(0.62, 0.84, 0.93)}
const SPRING_AT := Vector3(-30.0, 0.297031, -46.0)

var _none: Dictionary[Vector2i, int] = {}


func _ford() -> Ford:
	var ford := Ford.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ford)
	return ford


func _points(drawing: MeshInstance3D) -> PackedVector3Array:
	return drawing.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


## The drawn water's outline: its outermost ring.
func _edge(ford: Ford) -> PackedVector2Array:
	var points: PackedVector3Array = _points(ford.get_node("Water") as MeshInstance3D)
	var edge := PackedVector2Array()
	for index: int in range(points.size() - ROUND, points.size()):
		edge.append(Vector2(points[index].x, points[index].z))
	return edge


func _from_edge_m(edge: PackedVector2Array, at: Vector2) -> float:
	var gap: float = INF
	for index: int in edge.size():
		gap = minf(gap, at.distance_to(Geometry2D.get_closest_point_to_segment(at, edge[index], edge[(index + 1) % edge.size()])))
	return gap


## The boxes that stop a rover, where they stand: only what is switched on, on the world's layer.
func _blockers(ford: Ford) -> Array[AABB]:
	var out: Array[AABB] = []
	for node: Node in ford.find_children("*", "CollisionShape3D", true, false):
		var shape := node as CollisionShape3D
		var body := shape.get_parent() as StaticBody3D
		if shape.disabled or body == null or body.collision_layer != 1:
			continue
		var size: Vector3 = (shape.shape as BoxShape3D).size
		out.append(shape.global_transform * AABB(size * -0.5, size))
	return out


## The sand over `at`: its height over the pool's sheet and how solid it is drawn; (-INF, 0) for none.
func _sand_over(bank: TriangleMesh, arrays: Array, at: Vector2) -> Vector2:
	var hit: Dictionary = bank.intersect_ray(Vector3(at.x, 20.0, at.y), Vector3.DOWN)
	if hit.is_empty():
		return Vector2(-INF, 0.0)
	var spot: Vector3 = hit["position"]
	var corners: Array[Vector3] = []
	var alphas: Array[float] = []
	for corner: int in 3:
		var index: int = arrays[Mesh.ARRAY_INDEX][int(hit["face_index"]) * 3 + corner]
		corners.append(arrays[Mesh.ARRAY_VERTEX][index])
		alphas.append(arrays[Mesh.ARRAY_COLOR][index].a)
	var parts: Vector3 = Geometry3D.get_triangle_barycentric_coords(spot, corners[0], corners[1], corners[2])
	# The face the ray named must be the one these corners make.
	if (corners[0] * parts.x + corners[1] * parts.y + corners[2] * parts.z).distance_to(spot) > 0.001:
		return Vector2(-INF, 0.0)
	var alpha: float = alphas[0] * parts.x + alphas[1] * parts.y + alphas[2] * parts.z
	return Vector2(spot.y - SHEET_M, alpha) if alpha > 0.0 else Vector2(-INF, 0.0)


func _show_problem(ford: Ford) -> String:
	for called: String in ["Water", "Bank"]:
		var drawing := ford.get_node(called) as MeshInstance3D
		if not drawing.is_visible_in_tree() or drawing.global_transform != Transform3D.IDENTITY:
			return "The pool's %s is hidden or moved" % called
	return ""


func test_the_drawn_water_and_its_bank_cover_the_wet_ground() -> String:
	var ford: Ford = _ford()
	var hidden: String = _show_problem(ford)
	var edge: PackedVector2Array = _edge(ford)
	var sand: Mesh = (ford.get_node("Bank") as MeshInstance3D).mesh
	var arrays: Array = sand.surface_get_arrays(0)
	var bank := TriangleMesh.new()
	bank.create_from_faces(sand.get_faces())
	var level: bool = true
	var inside: bool = true
	for point: Vector3 in _points(ford.get_node("Water") as MeshInstance3D):
		level = level and absf(point.y - SHEET_M) < 0.0005
		inside = inside and Terrain.wash_out(Vector2(point.x, point.z)) <= 1.0
	ford.free()
	if hidden != "":
		return hidden
	if not inside:
		return "Water is drawn outside the wash"
	if not level:
		return "The pool is not drawn at %.2f m" % SHEET_M
	var wet: int = 0
	var open: int = 0
	var outlined: int = 0
	for x: int in range(-80, 81):
		for z: int in range(-60, 61):
			var at: Vector2 = Terrain.WASH_AT + Vector2(x, z) * 0.1
			var drawn: bool = Geometry2D.is_point_in_polygon(at, edge)
			var depth: float = Terrain.water_depth_m(at)
			if depth <= 0.0 and not drawn:
				continue
			wet += int(depth > 0.0)
			outlined += int(depth > 0.0 and drawn)
			var over: Vector2 = _sand_over(bank, arrays, at)
			if depth > 0.0 and drawn:
				if over.x < 0.0:
					open += 1
				elif depth > BAR_DEPTH_M or _from_edge_m(edge, at) > BAR_M:
					return "Sand lies over the water at %s, %.2f m deep and %.2f m in from its edge" % [at, depth, _from_edge_m(edge, at)]
				continue
			# Wet ground past the drawn water, or dry ground inside its outline: the bank must hide it.
			if over.y < 0.99:
				return "There is no solid bank at %s, where the ground is %s" % [at, "wet" if depth > 0.0 else "dry"]
			if depth <= 0.0 and over.x < 0.05:
				return "Water is drawn on dry land at %s" % at
			if depth > 0.0 and (over.x < -0.01 or depth > LAP_DEPTH_M or _from_edge_m(edge, at) > LAP_M):
				return "The wet ground at %s, %.2f m deep and %.2f m from the drawn water, is not covered" % [at, depth, _from_edge_m(edge, at)]
	# Water that shows: not under the sand's bars, which take 539 of the 3306 places inside the outline.
	return "" if wet > 3000 and outlined > wet * 0.8 and open > 2700 else "Only %d of %d wet places show water" % [open, wet]


func test_every_deep_place_has_a_blocker_over_the_drawn_water() -> String:
	var ford: Ford = _ford()
	var edge: PackedVector2Array = _edge(ford)
	var blockers: Array[AABB] = _blockers(ford)
	ford.free()
	var area: float = 0.0
	for box: AABB in blockers:
		area += box.size.x * box.size.z
	if absf(area - 8.5) > 0.01:
		return "The blockers cover %.2f m2, not 8.50" % area
	var deeps := PackedVector2Array()
	var shallow := PackedVector2Array()
	var deep: int = 0
	for x: int in range(-80, 81):
		for z: int in range(-60, 61):
			var at: Vector2 = Terrain.WASH_AT + Vector2(x, z) * 0.1
			if not Terrain.is_deep(at):
				shallow.append(at)
				continue
			deep += 1
			deeps.append(at)
			if not Geometry2D.is_point_in_polygon(at, edge):
				return "The deep at %s has no water drawn over it" % at
			var held: bool = false
			for box: AABB in blockers:
				# From the bed to well over the water.
				held = held or (box.grow(0.001).has_point(Vector3(at.x, Terrain.height(at, _none) + 0.3, at.y))
						and box.grow(0.001).has_point(Vector3(at.x, SHEET_M + 2.0, at.y)))
			if not held:
				return "Nothing stops a rover in the deep at %s" % at
	for block: Rect2 in Ford.blocks():
		var held: bool = false
		for box: AABB in blockers:
			held = held or Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(0.001).encloses(block)
		if not held:
			return "The deep block at %s has no blocker" % block
	# A block is half a meter wide, so it stands at most 0.56 m out from the deep it covers.
	for at: Vector2 in shallow:
		for box: AABB in blockers:
			if not Rect2(box.position.x, box.position.z, box.size.x, box.size.z).has_point(at):
				continue
			var gap: float = INF
			for other: Vector2 in deeps:
				gap = minf(gap, at.distance_to(other))
			if gap > 0.65:
				return "A blocker stands at %s, %.2f m from the deep" % [at, gap]
	return "" if deep > 500 else "Only %d deep places were looked at" % deep


func test_the_shallow_crossing_is_free_for_a_rovers_whole_width() -> String:
	var ford: Ford = _ford()
	var hidden: String = _show_problem(ford)
	var edge: PackedVector2Array = _edge(ford)
	var sand: Mesh = (ford.get_node("Bank") as MeshInstance3D).mesh
	var arrays: Array = sand.surface_get_arrays(0)
	var bank := TriangleMesh.new()
	bank.create_from_faces(sand.get_faces())
	var blockers: Array[AABB] = _blockers(ford)
	ford.free()
	if hidden != "":
		return hidden
	var half: float = ROVER_HALF_M + 0.1
	var lane := AABB(Vector3(CROSSING_X.x, -20.0, CROSSING_Z - half), Vector3(CROSSING_X.y - CROSSING_X.x, 60.0, half * 2.0))
	for box: AABB in blockers:
		if box.intersects(lane):
			return "A blocker stands in the crossing at %s" % box
	var shown: int = 0
	for step: int in int((CROSSING_X.y - CROSSING_X.x) * 4.0) + 1:
		for side: float in [-half, -0.75, -0.5, -0.25, 0.0, 0.25, 0.5, 0.75, half]:
			var at := Vector2(CROSSING_X.x + step * 0.25, CROSSING_Z + side)
			if Terrain.is_deep(at):
				return "The crossing is deep at %s" % at
			var drawn: bool = Geometry2D.is_point_in_polygon(at, edge)
			if at.x in [CROSSING_X.x, CROSSING_X.y] and (drawn or Terrain.water_depth_m(at) > 0.0):
				return "The crossing doesn't end on dry ground at %s" % at
			shown += int(side == 0.0 and drawn and _sand_over(bank, arrays, at).x < 0.0)
	if blockers.is_empty():
		return "The ford stops nothing, so nothing was checked"
	return "" if shown > 15 else "The crossing shows water for only %d steps" % shown


func _alphas(ford: Ford) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for color: Color in (ford.get_node("Bank") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		out.append(color.a)
	return out


## What is wrong with the live bank round `hole` (no area: nothing is dug), or "". `made` is how
## solid each point's sand was before the dig.
func _unsettled(ford: Ford, hole: Rect2, made: PackedFloat32Array) -> String:
	var points: PackedVector3Array = _points(ford.get_node("Bank") as MeshInstance3D)
	var shown: PackedFloat32Array = _alphas(ford)
	if shown.size() != made.size():
		return "the bank has %d points, not %d" % [shown.size(), made.size()]
	var over: int = 0
	for index: int in points.size():
		var at := Vector2(points[index].x, points[index].z)
		if hole.has_point(at) and made[index] > 0.0:
			over += 1
			if shown[index] > 0.0:
				return "sand hangs over the hole at %s" % at
		# Sand clears up to 1.75 m from a moved corner of the ground, and no farther.
		elif not (hole.has_area() and hole.grow(1.8).has_point(at)) and absf(shown[index] - made[index]) > 0.005:
			return "the sand at %s, away from the hole, changed" % at
	return "" if over > 0 or not hole.has_area() else "no sand lay over the hole, so nothing was checked"


func test_the_bank_settles_after_a_real_dig() -> String:
	# A dig also pays, wears the rover and lets water seep, and a failed fill would leave the hole.
	var held: Dictionary = SaveGame.snapshot()
	var before: Dictionary = GameState.farm_to_dict()
	var ford: Ford = _ford()
	var problem: String = _dig_problem(ford)
	ford.free()
	var refused: String = SaveGame.restore(held)
	GameState.terrain_changed.emit()
	if problem == "" and (refused != "" or GameState.farm_to_dict() != before):
		return "The farm is not as it was before the dig. %s" % refused
	return problem


func _dig_problem(ford: Ford) -> String:
	var cell: Vector2i = DUG_CELL
	var hole := Rect2(Vector2(cell * Terrain.CELL_M), Vector2.ONE * Terrain.CELL_M)
	var made: PackedFloat32Array = _alphas(ford)
	var solid: int = 0
	var kept: PackedVector2Array = (ford.get_node("Bank") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	for index: int in made.size():
		solid += int(made[index] > 0.99)
		if absf(kept[index].x - made[index]) > 0.005:
			return "Before the dig the sand at point %d is not as it was made" % index
	if solid < 1500:
		return "Before the dig only %d points have sand" % solid
	var refused: String = GameState.dig(Vector3i(cell.x, 0, cell.y))
	if refused != "":
		return "The ground beside the pool can't be dug: %s" % refused
	var problem: String = _unsettled(ford, hole, made)
	if problem != "":
		return "After the dig %s" % problem
	var late: Ford = _ford()
	problem = _unsettled(late, hole, made)
	late.free()
	if problem != "":
		return "In a ford built after the dig %s" % problem
	refused = GameState.fill(Vector3i(cell.x, 0, cell.y))
	if refused != "":
		return "The hole can't be filled: %s" % refused
	problem = _unsettled(ford, Rect2(), made)
	return "" if problem == "" else "After the hole is filled %s" % problem


func test_a_post_is_the_soft_model_at_the_height_asked_for() -> String:
	var parent := Node3D.new()
	var model: Mesh = CuteNearLook.mesh_of(&"cute_banded_post")
	var problem: String = "The post's model is missing" if model == null else ""
	for height: float in POST_HEIGHTS:
		var post: Node3D = VallesLook.add_banded_post(parent, Vector3(2.0, 0.5, -3.0), height)
		var drawn: Array[Node] = post.find_children("*", "GeometryInstance3D", true, false)
		if problem != "":
			break
		if drawn.size() != 1 or (drawn[0] as MeshInstance3D).mesh != model:
			problem = "The %.1f m post is not the soft model alone" % height
			break
		var box: AABB = (drawn[0] as Node3D).transform * model.get_aabb()
		if post.position != Vector3(2.0, 0.5, -3.0):
			problem = "The %.1f m post stands at %s" % [height, post.position]
		elif not post.visible or not (drawn[0] as Node3D).visible:
			problem = "The %.1f m post is hidden" % height
		elif post is CollisionObject3D or not post.find_children("*", "CollisionObject3D", true, false).is_empty():
			problem = "The %.1f m post is solid" % height
		elif absf(box.position.y) > 0.005 or absf(box.end.y - height) > 0.005:
			problem = "The %.1f m post reaches from %.3f to %.3f m" % [height, box.position.y, box.end.y]
		elif absf(box.get_center().x) > 0.01 or absf(box.get_center().z) > 0.01 or absf(box.size.x - 0.621) > 0.03 or absf(box.size.z - 0.622) > 0.03:
			problem = "The %.1f m post is %s, its middle at %s" % [height, box.size, box.get_center()]
	parent.free()
	return problem


func test_live_clutter_stands_on_the_ground_as_the_right_piece() -> String:
	var shown: Dictionary[StringName, int] = {}
	for world_seed: int in SCATTER_SEEDS:
		var scatter := SurfaceScatter.new()
		scatter.build(world_seed)
		var problem: String = _clutter_problem(scatter, shown)
		scatter.free()
		if problem != "":
			return "Seed %d: %s" % [world_seed, problem]
	for kind: StringName in HEIGHTS:
		if shown.get(kind, 0) == 0:
			return "No %s is drawn, so it was not checked" % kind
	return ""


## What is wrong with the drawn pieces, or "". Adds how many of each kind are drawn to `shown`.
func _clutter_problem(scatter: SurfaceScatter, shown: Dictionary[StringName, int]) -> String:
	var kinds: Array[StringName] = SurfaceScatter.SMALL.keys()
	# Headless, the engine keeps no MultiMesh places or colors. There the places they are filled from are checked.
	var readable: bool = DisplayServer.get_name() != "headless"
	for group: Vector3i in scatter._groups:
		var kind: StringName = kinds[group.y]
		if not HEIGHTS.has(kind):
			return "%s has no height to check" % kind
		var chunk := scatter.get_node_or_null("%s_%d_%d" % [kind, group.x, group.z]) as MultiMeshInstance3D
		if chunk == null or not chunk.visible or chunk.transform != Transform3D(Basis.IDENTITY, Vector3(group.x * CHUNK_M, 0, group.z * CHUNK_M)):
			return "The chunk %s of %s is missing, hidden or moved" % [group, kind]
		var multi: MultiMesh = chunk.multimesh
		var height: float = HEIGHTS[kind] / 16.0
		var soft: Mesh = CuteNearLook.scatter_mesh(kind, height)
		if (soft != null) != (kind in WITH_MODEL) or (multi.mesh == soft) != (kind in WITH_MODEL):
			return "%s is drawn with the wrong piece" % kind
		var box: AABB = multi.mesh.get_aabb()
		if absf(box.size.y - height) > 0.02:
			return "%s is %.3f m tall, not %.3f" % [kind, box.size.y, height]
		if absf(box.size.x - WIDTHS[kind].x) > 0.01 or absf(box.size.z - WIDTHS[kind].y) > 0.01:
			return "%s is %s" % [kind, box.size]
		var slot: int = 0
		for index: int in scatter._groups[group]:
			var place: Transform3D = scatter._transforms[index]
			if not scatter._hidden.has(index):
				if readable:
					place = chunk.transform * multi.get_instance_transform(slot)
					if not place.is_equal_approx(scatter._transforms[index]):
						return "%s is drawn at %s, not %s" % [kind, place, scatter._transforms[index]]
					var tint: Color = multi.get_instance_color(slot)
					var wanted: Color = TINTS.get(kind, Color.WHITE)
					if absf(tint.r - wanted.r) + absf(tint.g - wanted.g) + absf(tint.b - wanted.b) > 0.02 or tint.a < 0.99:
						return "%s is tinted %s" % [kind, tint]
				slot += 1
			var foot: float = (place * box).position.y - Terrain.height(Vector2(place.origin.x, place.origin.z), {}, true)
			if absf(foot) > 0.005:
				return "%s at %s has its foot %.3f m off the ground" % [kind, place.origin, foot]
		if multi.visible_instance_count != slot or not multi.use_colors:
			return "%s draws %d of %d pieces in the chunk %s" % [kind, multi.visible_instance_count, slot, group]
		shown[kind] = shown.get(kind, 0) + slot
	return ""


## The farm itself, as the game opens it, so the order it builds, lifts and dresses in counts.
func test_the_farms_sinkhole_shows_only_its_spring() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var before: Dictionary = GameState.farm_to_dict()
	var farm: Node = FarmScene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var problem: String = _sinkhole_problem(farm.get_node("WorldView/WorldViewport/World"))
	farm.free()
	var refused: String = SaveGame.restore(held)
	SurfaceScatter.reset()
	EnvScatter.reset()
	MapFillNear.reset()
	if problem == "" and (refused != "" or GameState.farm_to_dict() != before):
		return "The farm is not as it was before it opened. %s" % refused
	return problem


func _sinkhole_problem(world: Node3D) -> String:
	var spring := world.get_node_or_null("SoftSinkhole") as MeshInstance3D
	if spring == null or not spring.is_visible_in_tree():
		return "The spring is missing"
	for called: String in ["SinkholeRim", "SinkholeHollow"]:
		var disc := world.get_node_or_null(called) as CSGCylinder3D
		if disc == null:
			return "The farm has no %s, so nothing was checked" % called
		if disc.visible:
			return "%s still shows under the spring" % called
	if not spring.global_transform.is_equal_approx(Transform3D(Basis.IDENTITY, SPRING_AT)):
		return "The spring is at %s" % spring.global_transform
	var bank: AABB = spring.mesh.get_aabb()
	var pool := spring.get_node("Water") as MeshInstance3D
	var stones := spring.get_node("SpringStones") as MeshInstance3D
	if not pool.is_visible_in_tree() or pool.transform != Transform3D.IDENTITY or not stones.is_visible_in_tree():
		return "The spring's water or stones are hidden or moved"
	var water: AABB = pool.mesh.get_aabb()
	# As wide as the rim it replaces, with water in its middle.
	for axis: int in [0, 2]:
		if bank.position[axis] < -2.62 or bank.end[axis] > 2.62 or bank.size[axis] < 4.4:
			return "The spring's bank covers %s" % bank
	if absf(water.position.y - 0.06) > 0.001 or water.size.y > 0.001 or water.size.x < 1.8 or water.size.x > 3.8:
		return "The spring's water covers %s" % water
	if water.size.z < 1.8 or water.size.z > 3.8 or Vector2(water.get_center().x, water.get_center().z).length() > 0.3:
		return "The spring's water is off its middle: %s" % water
	# The stones stand round the water, from just under the ground to under a meter up.
	var ring: AABB = stones.global_transform * stones.mesh.get_aabb()
	ring.position -= SPRING_AT
	if not AABB(Vector3(-2.1, -0.5, -2.1), Vector3(4.2, 1.2, 4.2)).encloses(ring) or ring.size.x < 3.0 or ring.size.z < 3.0:
		return "The spring's stones cover %s round it" % ring
	return ""
