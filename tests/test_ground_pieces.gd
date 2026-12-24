extends RefCounted
## The farm ground's form (slice 551): what lies along the edges of roads, lawn and pads, the relief the wheel
## tracks are drawn with, and the numbers in the ground's shader that must agree with the masks it reads.

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const SEEDS: Array[int] = [357, 7]
const FEET_M: float = 0.03
const GROUND_SHADER := "res://assets/shaders/ground.gdshader"
const PRESSED_SHADER := "res://assets/shaders/pressed_shade.gdshader"


static func _pieces() -> GroundPieces:
	var pieces := GroundPieces.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(pieces)
	return pieces


static func _triangles(mesh: Mesh) -> int:
	return (mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3


## The number after `name` (as in `const float RUT_M = 0.17;`) in a shader.
static func _number(code: String, before: String) -> float:
	var at: int = code.find(before)
	return NAN if at < 0 else code.substr(at + before.length(), 8).to_float()


func test_clods_lie_on_the_bank_and_tufts_off_the_road() -> String:
	for world_seed: int in SEEDS:
		var taken: Dictionary[Vector2i, bool] = GroundPieces._taken(world_seed)
		var clods: Array[Dictionary] = GroundPieces.layout_clods(world_seed, taken)
		var tufts: Array[Dictionary] = GroundPieces.layout_tufts(world_seed, taken)
		if clods.size() < 150 or clods.size() > 700 or tufts.size() < 50 or tufts.size() > 400:
			return "%d clods and %d tufts for seed %d" % [clods.size(), tufts.size(), world_seed]
		for clod: Dictionary in clods:
			var inset: float = DrawnPaths.inset_at(clod["at"])
			if inset > -GroundPieces.CLOD_NEAR_M or inset < -GroundPieces.CLOD_FAR_M:
				return "A clod lies %.2f m from the sand at %s" % [-inset, clod["at"]]
		for tuft: Dictionary in tufts:
			if DrawnPaths.on_drawn_path(tuft["at"], 0.2):
				return "A tuft grows on the road at %s" % tuft["at"]
		for piece: Dictionary in clods + tufts:
			var at: Vector2 = piece["at"]
			if maxf(absf(at.x), absf(at.y)) < BiomeData.PLOT_HALF_M + 0.5:
				return "Something lies on the plot at %s" % at
			for cell: Vector2i in piece["cells"]:
				if taken.has(cell):
					return "Something lies on a kept cell at %s" % at
	return ""


## Earth laps over a pad's rim, but never so high that a foot on the pad would vanish in it.
func test_earth_at_a_pad_hides_no_foot() -> String:
	var pieces: GroundPieces = _pieces()
	var problem: String = ""
	var over: float = 0.0
	for heap: Dictionary in pieces.heaps:
		var pose: Transform3D = heap["pose"]
		var middle: Vector2 = Vector2.INF
		for pad: Dictionary in pieces._pads():
			if (heap["at"] as Vector2).distance_to(pad["at"]) < (heap["at"] as Vector2).distance_to(middle):
				middle = pad["at"]
		for vertex: Vector3 in GroundPieces.heap_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var there: Vector3 = pose * vertex
			var from: Vector2 = Vector2(there.x, there.z) - middle
			if there.y - (heap["pose"] as Transform3D).origin.y > GroundPieces.DRIFT_MOST_M + 0.08:
				problem = "Earth stands knee high at %s" % middle
			if from.length() > GroundPieces.rim_m(from.normalized()):
				continue
			over = maxf(over, there.y - float(heap["rim"]))
			# What is under the rim is inside the pad and not seen.
			if there.y > float(heap["rim"]) and from.length() < GroundPieces.rim_m(from.normalized()) - 0.5:
				problem = "Earth reaches far over the pad at %s" % middle
	if pieces.heaps.size() < 10:
		problem = "Only %d drifts at the pads" % pieces.heaps.size()
	elif over > FEET_M + 0.005 or over < 0.005:
		problem = "Earth stands %.3f m over a pad's rim" % over
	pieces.free()
	return problem


## The shade lies on the ground that is drawn, and never on the pad's top.
func test_a_pads_shade_lies_on_the_ground() -> String:
	var all: Array[Dictionary] = GroundPieces.pads()
	var arrays: Array = GroundPieces.shade_mesh(all).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var each: int = points.size() / all.size()
	for i: int in points.size():
		var up: float = points[i].y - RoadSurface.ground_m(Vector2(points[i].x, points[i].z), {}, {})
		if up > GroundPieces.SHADE_LIFT_M + 0.001:
			return "The shade floats %.2f m over the ground at %s" % [up, points[i]]
		if (arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[i].x < 0.0 and points[i].y > float(all[i / each]["rim"]):
			return "The shade lies on the pad at %s" % points[i]
		if (arrays[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[i].length() > 0.1:
			return "The pad's shade would be drawn as a rut"
	return ""


func test_same_seed_same_pieces() -> String:
	var lists: Array[String] = []
	for world_seed: int in [357, 357, 7]:
		var taken: Dictionary[Vector2i, bool] = GroundPieces._taken(world_seed)
		lists.append(str(GroundPieces.layout_clods(world_seed, taken), GroundPieces.layout_tufts(world_seed, taken), GroundPieces.layout_heaps(world_seed, GroundPieces.pads())))
	if lists[0] != lists[1]:
		return "The same farm got two layouts"
	if lists[0] == lists[2]:
		return "Another farm got the same layout"
	# On the same free ground too, so it is the seed that moves them.
	return "" if str(GroundPieces.layout_clods(357, {})) != str(GroundPieces.layout_clods(7, {})) else "Every farm's clods lie alike"


func test_drawn_only_and_cheap() -> String:
	var pieces: GroundPieces = _pieces()
	var problem: String = ""
	if not pieces.find_children("*", "CollisionObject3D", true, false).is_empty():
		problem = "Something here can be bumped into"
	var drawings: Array[Node] = pieces.find_children("*", "GeometryInstance3D", true, false)
	if drawings.size() != 4:
		problem = "%d draws" % drawings.size()
	for drawing: GeometryInstance3D in drawings:
		if drawing.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			problem = "%s casts a shadow" % drawing.name
	var turn := Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0))
	for at: Vector2 in [Vector2.ZERO, Vector2(6, 32), Vector2(69, 21), Vector2(-41, -29)]:
		var seen: Vector3 = Vector3(at.x, 0.0, at.y) * turn
		pieces._seen = [Vector2(seen.x, seen.y).snappedf(FarmEdges.VIEW_STEP_M), Vector2(72.0, 42.0), turn]
		pieces._pack()
		var count: int = _triangles((pieces.get_node("PadShade") as MeshInstance3D).mesh)
		for drawn: MultiMesh in [pieces._clods_drawn, pieces._tufts_drawn, pieces._heaps_drawn]:
			count += drawn.visible_instance_count * _triangles(drawn.mesh)
		if count > 24000:
			problem = "%d triangles in view at %s" % [count, at]
	pieces.free()
	return problem


## A dug cell loses its clod, and gets it back when it is filled.
func test_pieces_go_when_their_ground_is_used() -> String:
	var pieces: GroundPieces = _pieces()
	var dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	var problem: String = ""
	var all: Array[Dictionary] = pieces.clods + pieces.tufts + pieces.heaps
	for spot: Vector2i in pieces._by_cell:
		for index: int in pieces._by_cell[spot]:
			if not (all[index]["cells"] as Array).has(spot):
				problem = "Digging %s would hide a piece that lies elsewhere" % spot
	for list: Array[Dictionary] in [pieces.clods, pieces.tufts]:
		var cell := Vector2i.MAX
		for piece: Dictionary in list:
			if pieces.shown_on(piece["cells"][0]) > 0:
				cell = piece["cells"][0]
				break
		if cell == Vector2i.MAX:
			problem = "Nothing is shown at all"
			break
		var here: int = pieces.shown_on(cell)
		GameState.dug[cell] = 1
		pieces._refresh()
		if pieces.shown_on(cell) != 0:
			problem = "Something still lies on a dug cell"
		GameState.dug.erase(cell)
		pieces._refresh()
		if pieces.shown_on(cell) != here:
			problem = "It did not come back when the cell was filled"
	GameState.dug = dug
	pieces.free()
	return problem


func test_plain_look_has_none() -> String:
	return LookHelper.with_look(false, func() -> String:
		var world := Node3D.new()
		GroundPieces.install(world, null)
		var count: int = world.get_child_count()
		world.free()
		return "" if count == 0 else "The plain look has ground pieces")


## The ruts: closed from step to step, fading at both ends, no wider than the strip they are drawn on.
func test_ruts_are_pressed_in_and_fade() -> String:
	var code: String = FileAccess.get_file_as_string(PRESSED_SHADER)
	if not code.contains("blend_mul") or not code.contains("unshaded"):
		return "The ruts no longer only shade the lit ground, so they could shine at night"
	var half: float = _number(code, "const float RUT_M = ")
	if absf(half - StoryTracks.RUT_HALF_M) > FEET_M:
		return "The shader's rut is %.2f m, the track's %.2f m" % [half, StoryTracks.RUT_HALF_M]
	# The pushed-up side ends 0.26 m past the rut's wall.
	if StoryTracks.PRESSED_HALF_M < half + 0.24:
		return "The rut's sides are cut off"
	var line := PackedVector2Array()
	for i: int in 80:
		line.append(Vector2(-100.0 + i * StoryTracks.STEP_M, 4.0))
	var arrays: Array = StoryTracks.mesh_of(line, {}, {}, true).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var press: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var ways: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var most: float = 0.0
	for i: int in points.size():
		most = maxf(most, press[i].y)
		if absf(ways[i].length() - 1.0) > 0.01:
			return "A rut has no way across at %s" % points[i]
		if absf(points[i].y - StoryTracks.LIFT_M - RoadSurface.ground_m(Vector2(points[i].x, points[i].z), {}, {})) > 0.001:
			return "A rut leaves the drawn ground at %s" % points[i]
	# The first and the last step that is drawn at all.
	var first: float = press[0].y
	var last: float = press[-1].y
	if most < 0.8 or first > 0.35 or last > 0.35:
		return "A rut should fade at both ends: %.2f, %.2f in the middle, %.2f" % [first, most, last]
	# Steps share their corners, so there is no gap between them.
	var used: Dictionary[int, bool] = {}
	for corner: int in arrays[Mesh.ARRAY_INDEX]:
		used[corner] = true
	if (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 6 != (points.size() / 4 - 2) * 3 or used.size() != points.size():
		return "There is a gap along a rut"
	return ""


## A shoulder drawn wider than the mask reaches would end in a straight cut.
func test_the_road_sits_in_its_bank() -> String:
	var code: String = FileAccess.get_file_as_string(GROUND_SHADER)
	var reach: float = -_number(code, "if (inset > ")
	# The mask holds a metre each way (red * 2 - 1).
	if is_nan(reach) or reach >= 1.0 or reach < GroundPieces.CLOD_FAR_M:
		return "The bank reaches %.2f m: past the mask, or short of its own clods" % reach
	var bank: float = _number(code, "raised += open * (")
	var bed: float = _number(code, "smoothstep(-0.8, -0.3, inset) - ")
	if is_nan(bank) or bank < 0.15 or is_nan(bed) or bed < 0.2:
		return "The road no longer lies lower than its bank: %.2f and %.2f" % [bank, bed]
	return ""
