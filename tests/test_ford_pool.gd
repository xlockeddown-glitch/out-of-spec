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
## The heights a banded post is asked for: the canyon's own, and its model's.
const POST_HEIGHTS: Array[float] = [1.6, 3.0]
## A cell under the east bank's sand that the player may dig.
const DUG_CELL := Vector2i(35, 4)
const WITH_MODEL: Array[StringName] = [&"scrub", &"dig_spoil", &"low_fence", &"survey_stake", &"instrument_case", &"cable_run", &"scrap"]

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
	for index: int in range(points.size() - CuteNearLook.TURNS, points.size()):
		edge.append(Vector2(points[index].x, points[index].z))
	return edge


func _from_edge_m(edge: PackedVector2Array, at: Vector2) -> float:
	var gap: float = INF
	for index: int in edge.size():
		gap = minf(gap, at.distance_to(Geometry2D.get_closest_point_to_segment(at, edge[index], edge[(index + 1) % edge.size()])))
	return gap


## The boxes that stop a rover, where they stand.
func _blockers(ford: Ford) -> Array[AABB]:
	var out: Array[AABB] = []
	for shape: Node in ford.find_children("*", "CollisionShape3D", true, false):
		var size: Vector3 = ((shape as CollisionShape3D).shape as BoxShape3D).size
		out.append(AABB((shape as Node3D).global_position - size * 0.5, size))
	return out


func test_the_drawn_water_and_its_bank_cover_the_wet_ground() -> String:
	var ford: Ford = _ford()
	var edge: PackedVector2Array = _edge(ford)
	var bank := TriangleMesh.new()
	bank.create_from_faces((ford.get_node("Bank") as MeshInstance3D).mesh.get_faces())
	var level: bool = true
	for point: Vector3 in _points(ford.get_node("Water") as MeshInstance3D):
		level = level and absf(point.y - SHEET_M) < 0.0005
	ford.free()
	if not level:
		return "The pool is not drawn at %.2f m" % SHEET_M
	var wet: int = 0
	var open: int = 0
	for x: int in range(-80, 81):
		for z: int in range(-60, 61):
			var at: Vector2 = Terrain.WASH_AT + Vector2(x, z) * 0.1
			var drawn: bool = Geometry2D.is_point_in_polygon(at, edge)
			var depth: float = Terrain.water_depth_m(at)
			if depth <= 0.0 and not drawn:
				continue
			wet += int(depth > 0.0)
			open += int(depth > 0.0 and drawn)
			if depth > 0.0 and drawn:
				continue
			# Wet ground past the drawn water, or dry ground inside its outline: the bank must hide it.
			var hit: Dictionary = bank.intersect_ray(Vector3(at.x, 20.0, at.y), Vector3.DOWN)
			if hit.is_empty():
				return "There is no bank at %s, where the ground is %s" % [at, "wet" if depth > 0.0 else "dry"]
			var over: float = (hit["position"] as Vector3).y - SHEET_M
			if depth <= 0.0 and over < 0.05:
				return "Water is drawn on dry land at %s" % at
			if depth > 0.0 and (over < -0.01 or depth > LAP_DEPTH_M or _from_edge_m(edge, at) > LAP_M):
				return "The wet ground at %s, %.2f m deep and %.2f m from the drawn water, is not covered" % [at, depth, _from_edge_m(edge, at)]
	return "" if wet > 3000 and open > wet * 0.8 else "Only %d of %d wet places show water" % [open, wet]


func test_every_deep_place_has_a_blocker_over_the_drawn_water() -> String:
	var ford: Ford = _ford()
	var edge: PackedVector2Array = _edge(ford)
	var blockers: Array[AABB] = _blockers(ford)
	ford.free()
	var deep: int = 0
	for x: int in range(-80, 81):
		for z: int in range(-60, 61):
			var at: Vector2 = Terrain.WASH_AT + Vector2(x, z) * 0.1
			if not Terrain.is_deep(at):
				continue
			deep += 1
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
	return "" if deep > 500 else "Only %d deep places were looked at" % deep


func test_the_shallow_crossing_is_free_for_a_rovers_whole_width() -> String:
	var ford: Ford = _ford()
	var edge: PackedVector2Array = _edge(ford)
	var blockers: Array[AABB] = _blockers(ford)
	ford.free()
	var half: float = Terrain.ROVER_HALF_WIDTH_M + 0.1
	var lane := AABB(Vector3(CROSSING_X.x, -20.0, CROSSING_Z - half), Vector3(CROSSING_X.y - CROSSING_X.x, 60.0, half * 2.0))
	for box: AABB in blockers:
		if box.intersects(lane):
			return "A blocker stands in the crossing at %s" % box
	var shown: int = 0
	for step: int in int((CROSSING_X.y - CROSSING_X.x) * 4.0) + 1:
		for side: float in [-half, 0.0, half]:
			var at := Vector2(CROSSING_X.x + step * 0.25, CROSSING_Z + side)
			if Terrain.is_deep(at):
				return "The crossing is deep at %s" % at
			shown += int(side == 0.0 and Geometry2D.is_point_in_polygon(at, edge))
	if blockers.is_empty():
		return "The ford stops nothing, so nothing was checked"
	return "" if shown > 15 else "The crossing shows water for only %d steps" % shown


## What is wrong with the live bank round `hole` (no area: nothing is dug), or "". Each point keeps
## the sand it was made with in its UV.
func _unsettled(ford: Ford, hole: Rect2) -> String:
	var arrays: Array = (ford.get_node("Bank") as MeshInstance3D).mesh.surface_get_arrays(0)
	var over: int = 0
	for index: int in arrays[Mesh.ARRAY_VERTEX].size():
		var point: Vector3 = arrays[Mesh.ARRAY_VERTEX][index]
		var shown: float = arrays[Mesh.ARRAY_COLOR][index].a
		var made: float = arrays[Mesh.ARRAY_TEX_UV][index].x
		var at := Vector2(point.x, point.z)
		if hole.has_point(at) and made > 0.0:
			over += 1
			if shown > 0.0:
				return "sand hangs over the hole at %s" % at
		elif not hole.grow(3.0).has_point(at) and absf(shown - made) > 0.005:
			return "the sand at %s, away from the hole, changed" % at
	return "" if over > 0 or not hole.has_area() else "no sand lay over the hole, so nothing was checked"


func test_the_bank_settles_after_a_real_dig() -> String:
	var ford: Ford = _ford()
	var cell: Vector2i = DUG_CELL
	var hole := Rect2(Vector2(cell * Terrain.CELL_M), Vector2.ONE * Terrain.CELL_M)
	var problem: String = _unsettled(ford, Rect2())
	if problem != "":
		ford.free()
		return "Before the dig %s" % problem
	var refused: String = GameState.dig(Vector3i(cell.x, 0, cell.y))
	if refused != "":
		ford.free()
		return "The ground beside the pool can't be dug: %s" % refused
	problem = _unsettled(ford, hole)
	var late: Ford = _ford()
	var loaded: String = _unsettled(late, hole)
	late.free()
	refused = GameState.fill(Vector3i(cell.x, 0, cell.y))
	var filled: String = _unsettled(ford, Rect2())
	ford.free()
	if problem != "":
		return "After the dig %s" % problem
	if loaded != "":
		return "In a ford built after the dig %s" % loaded
	if refused != "":
		return "The hole can't be filled: %s" % refused
	return "" if filled == "" else "After the hole is filled %s" % filled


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
		if post.position != Vector3(2.0, 0.5, -3.0) or absf(box.position.y) > 0.005 or absf(box.end.y - height) > 0.005:
			problem = "The %.1f m post reaches from %.3f to %.3f m" % [height, box.position.y, box.end.y]
		elif absf(box.get_center().x) > 0.01 or absf(box.get_center().z) > 0.01 or box.size.x > 0.65 or box.size.z > 0.65:
			problem = "The %.1f m post is %s, its middle at %s" % [height, box.size, box.get_center()]
	parent.free()
	return problem


func test_live_clutter_stands_on_the_ground_as_the_right_piece() -> String:
	var scatter := SurfaceScatter.new()
	scatter.build(SEED)
	var kinds: Array[StringName] = SurfaceScatter.SMALL.keys()
	var seen: Dictionary[StringName, bool] = {}
	var problem: String = ""
	for group: Vector3i in scatter._groups:
		var kind: StringName = kinds[group.y]
		var mesh: Mesh = (scatter._drawings[group] as MultiMesh).mesh
		var height: float = float(SurfaceScatter.SMALL[kind][1].y) / 16.0
		var soft: Mesh = CuteNearLook.scatter_mesh(kind, height)
		if (soft != null) != (kind in WITH_MODEL) or (mesh == soft) != (kind in WITH_MODEL):
			problem = "%s is drawn with the wrong piece" % kind
			break
		seen[kind] = true
		var box: AABB = mesh.get_aabb()
		if absf(box.size.y - height) > 0.02:
			problem = "%s is %.3f m tall, not %.3f" % [kind, box.size.y, height]
			break
		for index: int in scatter._groups[group]:
			var place: Transform3D = scatter._transforms[index]
			var foot: float = (place * box).position.y - Terrain.height(Vector2(place.origin.x, place.origin.z), {}, true)
			if absf(foot) > 0.005:
				problem = "%s at %s has its foot %.3f m off the ground" % [kind, place.origin, foot]
	scatter.free()
	if problem != "":
		return problem
	for kind: StringName in WITH_MODEL:
		if not seen.has(kind):
			return "No %s was placed, so it was not checked" % kind
	return ""


func test_the_farms_sinkhole_shows_only_its_spring() -> String:
	var farm: Node = FarmScene.instantiate()
	farm.call(&"_build_sinkhole")
	var world: Node3D = farm.get_node("WorldView/WorldViewport/World")
	CuteFloors.lift(world)
	CuteNearLook.dress_sinkhole(world)
	var problem: String = _sinkhole_problem(world)
	farm.free()
	return problem


func _sinkhole_problem(world: Node3D) -> String:
	var spring := world.get_node_or_null("SoftSinkhole") as MeshInstance3D
	if spring == null or not spring.visible:
		return "The spring is missing"
	for called: String in ["SinkholeRim", "SinkholeHollow"]:
		var disc := world.get_node_or_null(called) as CSGCylinder3D
		if disc == null:
			return "The farm has no %s, so nothing was checked" % called
		if disc.visible:
			return "%s still shows under the spring" % called
	var pad: Vector3 = GameState.AQUIFER_PAD
	var ground: float = LandingDressing.highest_under(Vector4(pad.x, pad.z, 2.6, 2.6), {}, true)
	if spring.position.distance_to(Vector3(pad.x, ground, pad.z)) > 0.001:
		return "The spring is at %s" % spring.position
	var bank: AABB = spring.mesh.get_aabb()
	var water: AABB = (spring.get_node("Water") as MeshInstance3D).mesh.get_aabb()
	# As wide as the rim it replaces, with water in its middle.
	for axis: int in [0, 2]:
		if bank.position[axis] < -2.62 or bank.end[axis] > 2.62 or bank.size[axis] < 4.4:
			return "The spring's bank covers %s" % bank
	if absf(water.position.y - 0.06) > 0.001 or water.size.y > 0.001 or water.size.x < 1.8 or water.size.x > 3.8:
		return "The spring's water covers %s" % water
	return ""
