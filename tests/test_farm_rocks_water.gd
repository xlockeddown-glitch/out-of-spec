extends RefCounted
## Boulders, the sinkhole's bank, the Valles haze and Burrow End's panes: drawn anew over the
## solids, places and budgets they had.

const SEEDS: Array[int] = [0, 1, 3, 5, 7, 357]
## How far a boulder may be drawn past its solid.
const MARGIN_M: float = 0.02
## The old boulder models and the old sinkhole model together, in triangles.
const OLD_ROCK_TRIANGLES: int = 11516
const OLD_ROCK_DRAWS: int = 11
const SPRING_TRIANGLES: int = 5000
const SPRING_DRAWS: int = 3
const HAZE_TRIANGLES: int = 40
const STRAIGHT_M: float = 1.0
## Closer to a chord than this and the edge between its ends looks ruled.
const RULED_M: float = 0.02
## A walker's height, and the most the haze may cover of one.
const WALKER_M: float = 0.8
const THIN: float = 0.2
## Written down from the code before these pieces were drawn anew: every shape's size, place and
## layer on the boulders, and a digest of the solids of the canyon gate and Burrow End.
const SOLIDS: Dictionary[String, String] = {
	"RockA": "(5.0, 4.0, 4.0) (0.0, 2.0, 0.0) layer 5 picks true",
	"RockB": "(4.0, 3.5, 5.0) (0.0, 1.75, 0.0) layer 5 picks true",
	"RockC": "(4.0, 4.0, 4.0) (0.0, 2.0, 0.0) layer 5 picks true",
	"RockD": "(3.0, 3.0, 3.0) (0.0, 1.5, 0.0) layer 5 picks true",
	"canyon": "1 741f1c95cee4",
	"burrow": "1 49fc9e8ff711",
}


func test_boulders_stand_in_the_ground_inside_their_solids() -> String:
	var saved: int = GameState.world_seed
	var rocks: Node3D = _rocks()
	var problem: String = ""
	var none: Dictionary[Vector2i, int] = {}
	for value: int in SEEDS:
		GameState.world_seed = value
		for id: StringName in FarmBoulders.ROCKS:
			var drawing := rocks.get_node("%s/Model/Layers" % id) as MeshInstance3D
			if drawing == null or not drawing.is_visible_in_tree():
				problem = "%s is not drawn" % id
				break
			var shape := rocks.get_node("%s/Shape" % id) as CollisionShape3D
			var size: Vector3 = (shape.shape as BoxShape3D).size
			var solid := AABB(shape.position - size * 0.5, size)
			var at: Vector2 = FarmBoulders.position_of(id)
			var height: float = Terrain.height(at, none, true)
			var pose: Transform3D = (rocks.get_node(String(id)) as Node3D).global_transform.affine_inverse() * drawing.global_transform
			var top: float = -INF
			var spokes: Dictionary[int, Vector2] = {}
			for raw: Vector3 in _points(drawing.mesh) + _along_the_foot(drawing.mesh):
				var p: Vector3 = pose * raw
				top = maxf(top, p.y)
				if not solid.grow(MARGIN_M).has_point(Vector3(p.x, maxf(p.y, solid.position.y), p.z)):
					problem = "%s is drawn past its solid at %s" % [id, p]
				# Every way out from the middle, the foot must end under the ground.
				var way: int = roundi(Vector2(p.x, p.z).angle() / TAU * 16.0)
				var clear: float = height + p.y - CuteNearLook._ground_m(at + Vector2(p.x, p.z))
				var known: Vector2 = spokes.get(way, Vector2(INF, 0.0))
				spokes[way] = Vector2(minf(known.x, clear), 0.0)
			for way: int in spokes:
				if spokes[way].x > -0.05:
					problem = "%s hangs %.2f m over the ground on seed %d" % [id, spokes[way].x, value]
			if absf(top - solid.end.y) > 0.1:
				problem = "%s is %.2f m high and its solid %.2f m" % [id, top, solid.end.y]
	GameState.world_seed = saved
	rocks.get_parent().queue_free()
	return problem


## Mined out it goes, and it shrinks with each hit, as the old model did.
func test_boulders_keep_their_own_model_slot() -> String:
	var rocks: Node3D = _rocks()
	var problem: String = ""
	for id: StringName in FarmBoulders.ROCKS:
		var slot := rocks.get_node("%s/Model" % id) as ModelSlot
		for part: Node in slot.get_children():
			if part is Node3D and (part as Node3D).visible != (part.name == "Layers"):
				problem = "%s shows the wrong part, %s" % [id, part.name]
		var held: int = slot.get_child_count()
		FarmBoulderLook.dress(id, slot, rocks.get_node("%s/Shape" % id) as CollisionShape3D)
		if slot.get_child_count() != held:
			problem = "%s was dressed twice" % id
	rocks.get_parent().queue_free()
	return problem


func test_solids_are_the_old_ones() -> String:
	var now: Dictionary[String, String] = _solids()
	for title: String in now:
		if SOLIDS.get(title, "") != now[title]:
			return "The solids of %s are now %s" % [title, now[title]]
	return "" if now.size() == SOLIDS.size() else "Some solids are gone"


func test_the_spring_has_no_ruled_edge() -> String:
	var world: Node3D = _spring_world()
	var spring := world.get_node("SoftSinkhole") as MeshInstance3D
	var water := spring.get_node("Water") as MeshInstance3D
	var spokes: Array[PackedVector3Array] = _spokes(_points(spring.mesh))
	var line: PackedVector2Array = _waterline(spokes, water.mesh.get_aabb().position.y)
	var outer := PackedVector2Array()
	var low: float = INF
	var high: float = 0.0
	var turns: int = CuteNearLook.TURNS
	for i: int in turns:
		var p: Vector3 = spokes[i][spokes[i].size() - 1]
		outer.append(Vector2(p.x, p.z))
		if outer[i].length() > CuteNearLook.SPRING_REACH_M + 0.001:
			world.free()
			return "The bank reaches %.2f m out" % outer[i].length()
		var clear: float = spring.position.y + p.y - CuteNearLook._ground_m(outer[i] + Vector2(spring.position.x, spring.position.z))
		if absf(clear) > 0.05:
			world.free()
			return "The bank ends %.2f m off the ground" % clear
	world.free()
	if line.size() != turns:
		return "The bank does not close round the water: %d of %d spokes" % [line.size(), turns]
	for p: Vector2 in line:
		low = minf(low, p.length())
		high = maxf(high, p.length())
	if high - low < 0.2:
		return "The water's edge is a plain ring"
	for edge: PackedVector2Array in [line, outer]:
		var run: float = _straight_run(edge)
		if run > STRAIGHT_M:
			return "%.2f m of the edge is straight" % run
	return ""


## The measure itself finds a ruled edge.
func test_a_square_edge_counts_as_straight() -> String:
	var square := PackedVector2Array()
	for side: int in 4:
		for step: int in 10:
			square.append(Vector2(-1.0 + step * 0.2, -1.0).rotated(side * PI / 2.0))
	return "" if _straight_run(square) > 1.7 else "A square's side passed as uneven"


func test_the_haze_is_thin_where_people_walk() -> String:
	var gate: Node3D = RoadLandmarks.valles()
	var haze := gate.find_child("Haze", true, false) as MeshInstance3D
	var arrays: Array = haze.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tints: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var box: AABB = haze.mesh.get_aabb()
	var middle: float = 0.0
	var problem: String = "" if haze.mesh.surface_get_array_len(0) / 3 <= HAZE_TRIANGLES else "The haze is too fine"
	for i: int in points.size():
		var up: float = points[i].y - box.position.y
		middle = maxf(middle, tints[i].a)
		if up < 0.01 and tints[i].a > 0.01:
			problem = "The haze stands on the ground"
		if up < WALKER_M and tints[i].a > THIN:
			problem = "The haze covers %.2f of a walker, %.2f m up" % [tints[i].a, up]
		if up > box.size.y - 0.01 and tints[i].a > 0.01:
			problem = "The haze ends in a line at the top"
	if middle < 0.25 or middle > 0.6:
		problem = "The thickest haze covers %.2f" % middle
	gate.free()
	return problem


func test_only_the_house_outside_wears_the_deep_panes() -> String:
	var house: Node3D = BurrowEndDoor.build()
	var panes: int = 0
	var problem: String = ""
	for one: Node in house.find_child("Shell", true, false).find_children("*", "MeshInstance3D", true, false):
		var piece := one as MeshInstance3D
		for surface: int in piece.mesh.get_surface_count():
			var glass: bool = piece.mesh.surface_get_material(surface) == BurrowEndDoor.pane_paint()
			panes += int(glass)
			if glass != (piece.get_active_material(surface) == BurrowEndDoor.house_glass()):
				problem = "The panes and the rest are mixed up"
	house.free()
	return problem if panes > 0 else "The house has no panes"


func test_no_bare_boxes_and_inside_the_budget() -> String:
	var rocks: Node3D = _rocks()
	var world: Node3D = _spring_world()
	var gate: Node3D = RoadLandmarks.valles()
	var problem: String = ""
	var spent: Array[Vector2i] = []
	for root: Node3D in [rocks, world.get_node("SoftSinkhole") as Node3D, gate]:
		var sum := Vector2i.ZERO
		for one: Node in root.find_children("*", "GeometryInstance3D", true, false) + [root]:
			if not one is GeometryInstance3D or not _shown(one as Node3D, root):
				continue
			if one is CSGShape3D or not one is MeshInstance3D or (one as MeshInstance3D).mesh is PrimitiveMesh:
				problem = "%s is a bare shape" % one.name
				continue
			var mesh: Mesh = (one as MeshInstance3D).mesh
			sum += Vector2i(mesh.get_surface_count(), mesh.get_faces().size() / 3)
		spent.append(sum)
	if spent[0].x > OLD_ROCK_DRAWS or spent[0].y > OLD_ROCK_TRIANGLES:
		problem = "The boulders take %d draws and %d triangles" % [spent[0].x, spent[0].y]
	if spent[1].x > SPRING_DRAWS or spent[1].y > SPRING_TRIANGLES:
		problem = "The spring takes %d draws and %d triangles" % [spent[1].x, spent[1].y]
	rocks.get_parent().queue_free()
	world.free()
	gate.free()
	return problem


func _shown(one: Node3D, root: Node3D) -> bool:
	while one != root:
		if not one.visible:
			return false
		one = one.get_parent() as Node3D
	return true


## The farm's four boulders as the farm's scene has them, in the tree.
func _rocks() -> Node3D:
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var rocks: Node3D = farm.get_node("WorldView/WorldViewport/World/Rocks") as Node3D
	rocks.get_parent().remove_child(rocks)
	rocks.owner = null
	farm.free()
	var holder := Node3D.new()
	holder.add_child(rocks)
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	return rocks


func _spring_world() -> Node3D:
	var world := Node3D.new()
	for called: String in ["SinkholeRim", "SinkholeHollow"]:
		var disc := CSGCylinder3D.new()
		disc.name = called
		world.add_child(disc)
	CuteNearLook.dress_sinkhole(world)
	return world


func _points(mesh: Mesh) -> PackedVector3Array:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


## Points along the edges of the lowest ring: between two corners the foot must be in the ground too.
func _along_the_foot(mesh: Mesh) -> PackedVector3Array:
	var foot := PackedVector3Array()
	var faces: PackedVector3Array = mesh.get_faces()
	var low: float = mesh.get_aabb().position.y + 0.01
	for i: int in faces.size():
		var next: Vector3 = faces[i - 2 if i % 3 == 2 else i + 1]
		if faces[i].y < low and next.y < low:
			for step: int in range(1, 4):
				foot.append(faces[i].lerp(next, step / 4.0))
	return foot


## The bank's points on each spoke, from the middle out. The mesh does not keep them in order.
func _spokes(points: PackedVector3Array) -> Array[PackedVector3Array]:
	var spokes: Array[PackedVector3Array] = []
	spokes.resize(CuteNearLook.TURNS)
	for p: Vector3 in points:
		spokes[posmod(roundi(Vector2(p.x, p.z).angle() / TAU * CuteNearLook.TURNS), CuteNearLook.TURNS)].append(p)
	for turn: int in spokes.size():
		var spoke: Array = Array(spokes[turn])
		spoke.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Vector2(a.x, a.z).length() < Vector2(b.x, b.z).length())
		spokes[turn] = PackedVector3Array(spoke)
	return spokes


## Where the bank comes up through the water on each spoke.
func _waterline(spokes: Array[PackedVector3Array], level: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for spoke: PackedVector3Array in spokes:
		for ring: int in spoke.size() - 1:
			var a: Vector3 = spoke[ring]
			var b: Vector3 = spoke[ring + 1]
			if a.y <= level and b.y > level:
				var p: Vector3 = a.lerp(b, (level - a.y) / (b.y - a.y))
				line.append(Vector2(p.x, p.z))
				break
	return line


## The longest stretch of a closed outline that keeps within RULED_M of a straight line.
func _straight_run(line: PackedVector2Array) -> float:
	var longest: float = 0.0
	for first: int in line.size():
		var a: Vector2 = line[first]
		for count: int in range(1, line.size() / 2):
			var b: Vector2 = line[(first + count) % line.size()]
			var ruled: bool = true
			for i: int in range(1, count):
				var p: Vector2 = line[(first + i) % line.size()]
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) > RULED_M:
					ruled = false
					break
			if not ruled:
				break
			longest = maxf(longest, a.distance_to(b))
	return longest


func _solids() -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	var saved: int = GameState.world_seed
	GameState.world_seed = 0
	var rocks: Node3D = _rocks()
	for id: StringName in FarmBoulders.ROCKS:
		var body := rocks.get_node(String(id)) as StaticBody3D
		var shape := body.get_node("Shape") as CollisionShape3D
		found[String(id)] = "%s %s layer %d picks %s" % [(shape.shape as BoxShape3D).size, shape.position, body.collision_layer, body.input_ray_pickable]
	rocks.get_parent().queue_free()
	for title: String in ["canyon", "burrow"]:
		var root: Node3D = RoadLandmarks.valles() if title == "canyon" else BurrowEndDoor.build()
		var lines := PackedStringArray()
		for one: Node in root.find_children("*", "CollisionShape3D", true, false):
			var shape := one as CollisionShape3D
			var pose := Transform3D.IDENTITY
			var up: Node = shape
			while up != root:
				if up is Node3D:
					pose = (up as Node3D).transform * pose
				up = up.get_parent()
			var body := shape.get_parent() as CollisionObject3D
			var faces: PackedVector3Array = shape.shape.get_debug_mesh().get_faces()
			var box: AABB = pose * shape.shape.get_debug_mesh().get_aabb()
			lines.append("%s %d %s %s %d %s" % [shape.shape.get_class(), faces.size(), box.position.snappedf(0.01), box.size.snappedf(0.01), body.collision_layer, body.input_ray_pickable])
		lines.sort()
		found[title] = "%d %s" % [lines.size(), "\n".join(lines).md5_text().left(12)]
		root.free()
	GameState.world_seed = saved
	return found
