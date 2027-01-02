extends RefCounted
## The farm ground's form (slice 551): what lies along the edges of roads, lawn and pads, the relief the wheel
## tracks are drawn with, and the numbers in the ground's shader that must agree with the masks it reads.

const SEEDS: Array[int] = [357, 7]
const CuteProps: GDScript = preload("res://scripts/world/cute_props.gd")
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
			var inset: float = maxf(DrawnPaths.inset_at(clod["at"]), DrawnPaths.FootPaths.trail_inset(clod["at"]))
			if inset > -GroundPieces.CLOD_NEAR_M or inset < -GroundPieces.CLOD_FAR_M:
				return "A clod lies %.2f m from the sand at %s" % [-inset, clod["at"]]
		for tuft: Dictionary in tufts:
			if DrawnPaths.on_drawn_path(tuft["at"], 0.2) or DrawnPaths.FootPaths.trail_inset(tuft["at"]) > -0.2:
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


## Named spots: open soil takes a piece; a pad, the river, the lake, the notice board, the plot, a road and the
## map's edge take none. Building twice lays the same pieces and no more.
func test_pieces_only_on_open_ground_and_never_twice() -> String:
	for world_seed: int in SEEDS:
		var taken: Dictionary[Vector2i, bool] = GroundPieces._taken(world_seed)
		for at: Vector2 in [Vector2(-24, 22), Vector2(30, 30)]:
			if GroundPieces._free(at, 0.3, taken).is_empty():
				return "Open soil at %s takes no piece" % at
		var closed: Dictionary[String, Vector2] = {"the Badlands pad": BiomeData.marker(&"badlands"), "the river": Vector2(-47, 21),
			"the lake": Vector2(85, -89), "the notice board": Vector2(NoticeBoard.FARM_POSITION.x, NoticeBoard.FARM_POSITION.z),
			"the plot": Vector2.ZERO, "a road": Vector2(22, 12), "the map's edge": Vector2(Terrain.HALF_M - 1.0, 0.0)}
		for place: String in closed:
			if not GroundPieces._free(closed[place], 0.3, taken).is_empty():
				return "A piece may lie on %s" % place
	var pieces: GroundPieces = _pieces()
	var counts: Array[int] = [pieces.get_child_count(), pieces.clods.size(), pieces.tufts.size(), pieces.heaps.size()]
	var problem: String = ""
	for piece: Dictionary in pieces.clods + pieces.tufts:
		var at: Vector2 = piece["at"]
		for pad: Dictionary in GroundPieces.pads():
			var off: Vector2 = (at - pad["at"]).abs()
			if maxf(off.x, off.y) < GroundPieces.PAD_HALF_M:
				problem = "Something lies on the pad at %s" % pad["at"]
		if WestRiver.is_near(Terrain.cell_at(at)) or PuckerLake.reserved(at):
			problem = "Something lies in the water at %s" % at
	pieces.build(GameState.world_seed)
	var again: Array[int] = [pieces.get_child_count(), pieces.clods.size(), pieces.tufts.size(), pieces.heaps.size()]
	if counts != again or counts[0] != 4:
		problem = "%s drawings and pieces, and %s after a second build" % [counts, again]
	for drawn: Array in [["Clods", counts[1]], ["Tufts", counts[2]], ["Heaps", counts[3]]]:
		if (pieces.get_node(NodePath(drawn[0])) as MultiMeshInstance3D).multimesh.instance_count != drawn[1]:
			problem = "%s are drawn twice, or not at all" % drawn[0]
	pieces.free()
	return problem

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
	var arrays: Array = StoryTracks.mesh_of(line, {}, {}).surface_get_arrays(0)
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


## The ground pieces beside the field's and the tunnel's pads, dressed as the farm dresses them.
static func _with_farm_pads() -> GroundPieces:
	var world := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	for label: String in ["FieldCalPad", "TunnelPad"]:
		var pad := Area3D.new()
		pad.name = label
		pad.position = Vector3(StationLayout.FIELD_CAL_PAD.x, 0.0, StationLayout.FIELD_CAL_PAD.y) if label == "FieldCalPad" else GameState.TUNNEL_PAD
		world.add_child(pad)
		CuteProps.cal_pad(pad, label == "TunnelPad")
	var pieces := GroundPieces.new()
	pieces.name = "GroundPieces"
	world.add_child(pieces)
	return pieces


## What a pad's slab looks like from above, from the meshes that are drawn, around the pad's middle.
static func _slab(pieces: GroundPieces, index: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var first: int = GroundPieces.pads().size()
	var made: Node3D
	if index < first:
		var deck := MeshInstance3D.new()
		CuteProps.marker_deck(deck, Vector3(BiomeData.PAD_HALF_M * 2.0, BiomeMarkers.SLAB_THICKNESS_M, BiomeData.PAD_HALF_M * 2.0))
		made = deck
	else:
		made = pieces.get_node("../" + ["FieldCalPad", "TunnelPad"][index - first])
	for part: Node in [made] + made.find_children("*", "MeshInstance3D", true, false):
		if part is MeshInstance3D and (part as MeshInstance3D).mesh is ArrayMesh:
			var pose := Transform3D.IDENTITY if part == made else (part as Node3D).transform
			for vertex: Vector3 in (part as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var there: Vector3 = pose * vertex
				points.append(Vector2(there.x, there.z))
	if index < first:
		made.free()
	return Geometry2D.convex_hull(points)


## How far a point lies outside an outline; 0 inside it.
static func _outside(at: Vector2, outline: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(at, outline):
		return 0.0
	var least: float = INF
	for i: int in outline.size() - 1:
		least = minf(least, at.distance_to(Geometry2D.get_closest_point_to_segment(at, outline[i], outline[i + 1])))
	return least


## The shade and the earth follow the slab that is drawn, round its corners too.
func test_shade_and_earth_meet_every_slab_at_its_corners() -> String:
	var pieces: GroundPieces = _with_farm_pads()
	var all: Array[Dictionary] = pieces._pads()
	var problem: String = "" if all.size() == GroundPieces.pads().size() + 2 else "The field's and the tunnel's pads are not among the %d" % all.size()
	var arrays: Array = GroundPieces.shade_mesh(all).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var outs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var each: int = points.size() / all.size()
	for i: int in all.size():
		var middle: Vector2 = all[i]["at"]
		var slab: PackedVector2Array = _slab(pieces, i)
		var corners: int = 0
		for corner: Vector2 in slab:
			corners += int(minf(absf(corner.x), absf(corner.y)) > 1.2)
			if absf(corner.length() - GroundPieces.rim_m(corner.normalized())) > 0.03:
				problem = "The slab at %s ends %.2f m out, its earth is laid for %.2f m" % [middle, corner.length(), GroundPieces.rim_m(corner.normalized())]
		if corners < 4:
			problem = "No corner was measured at %s" % middle
		for k: int in range(i * each, (i + 1) * each):
			var from: Vector2 = Vector2(points[k].x, points[k].z) - middle
			if outs[k].x < 0.0 and _outside(from, slab) > 0.001:
				problem = "Bare ground shows between the slab and its shade at %s" % (middle + from)
			elif outs[k].x > 0.0 and absf(_outside(from, slab) - outs[k].x) > 0.09:
				problem = "The shade at %s is made for %.2f m, but lies %.2f m from the slab" % [middle + from, outs[k].x, _outside(from, slab)]
		for heap: Dictionary in pieces.heaps:
			var at: Vector2 = (heap["at"] as Vector2) - middle
			if at.length() < 4.0 and absf(_outside(at, slab) - 0.20) > 0.04:
				problem = "Earth at %s lies %.2f m from its slab" % [heap["at"], _outside(at, slab)]
	pieces.get_parent().free()
	return problem


## How much of a mesh lies in a box, m2, seen from above.
static func _area_in(mesh: Mesh, box: Rect2) -> float:
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var square := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
	var out: float = 0.0
	for i: int in range(0, index.size(), 3):
		var three := PackedVector2Array()
		for k: int in 3:
			three.append(Vector2(points[index[i + k]].x, points[index[i + k]].z))
		for shape: PackedVector2Array in Geometry2D.intersect_polygons(three, square):
			for k: int in shape.size():
				out += shape[k].cross(shape[(k + 1) % shape.size()]) * 0.5 * (-1.0 if Geometry2D.is_polygon_clockwise(shape) else 1.0)
	return absf(out)


static func _use(kind: String, cell: Vector2i, on: bool) -> void:
	if not on:
		GameState.dug.erase(cell)
		GameState.structures.erase(cell)
	elif kind == "dug":
		GameState.dug[cell] = 1
	else:
		GameState.structures[cell] = { "kind": kind, "rot": 0, "wear": 0 }


## Beside a pad a cell is dug, paved or built on: the shade ends at its edge, and comes back with the ground.
func test_a_pads_shade_leaves_the_cells_that_are_used() -> String:
	var pieces: GroundPieces = _with_farm_pads()
	var drawn := pieces.get_node("PadShade") as MeshInstance3D
	var all: Array[Dictionary] = pieces._pads()
	var problem: String = ""
	var whole: Array = drawn.mesh.surface_get_arrays(0)
	for i: int in [0, all.size() - 2, all.size() - 1]:
		var middle: Vector2 = all[i]["at"]
		var near := Rect2(middle - Vector2.ONE * 3.0, Vector2.ONE * 6.0)
		for way: Vector2 in [Vector2(-2.3, 0.4), Vector2(2.2, 2.2)]:
			var cell: Vector2i = Terrain.cell_at(middle + way)
			var square := Rect2(cell * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M)
			var before: float = _area_in(drawn.mesh, square)
			var round_it: float = _area_in(drawn.mesh, near)
			if before < 0.05:
				problem = "No shade reaches %s, so nothing is tested" % cell
			for kind: String in ["dug", "path", "fence"]:
				_use(kind, cell, true)
				pieces._refresh()
				if _area_in(drawn.mesh, square.grow(-0.002)) > 0.001:
					problem = "%s at %s: the pad's shade still lies there" % [kind, cell]
				elif absf(_area_in(drawn.mesh, near) + before - round_it) > 0.01:
					problem = "%s at %s: %.2f m2 of shade went, not %.2f" % [kind, cell, round_it - _area_in(drawn.mesh, near), before]
				_use(kind, cell, false)
				pieces._refresh()
				if drawn.mesh.surface_get_arrays(0) != whole:
					problem = "%s at %s: the shade did not come back" % [kind, cell]
	var same: Mesh = drawn.mesh
	var far := Vector2i(-9, 9)
	_use("dug", far, true)
	pieces._refresh()
	if drawn.mesh != same:
		problem = "Digging far from every pad made the shade anew"
	_use("dug", far, false)
	pieces.get_parent().free()
	return problem


## Every cell that a clod, a tuft or a heap lies on takes it away, not only the cell under its middle.
func test_a_piece_goes_with_any_cell_it_lies_on() -> String:
	var pieces: GroundPieces = _with_farm_pads()
	var problem: String = ""
	var first: int = 0
	var meshes: Array[ArrayMesh] = [GroundPieces.clod_mesh(), GroundPieces.tuft_mesh(), GroundPieces.heap_mesh()]
	var lists: Array = [pieces.clods, pieces.tufts, pieces.heaps]
	var names: Array[String] = ["clod", "tuft", "heap"]
	var wide: int = 0
	for n: int in 3:
		var corners: PackedVector3Array = meshes[n].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i: int in lists[n].size():
			var pose: Transform3D = lists[n][i]["pose"]
			var own: Vector2i = Terrain.cell_at(lists[n][i]["at"])
			var over: Dictionary[Vector2i, bool] = {}
			for corner: Vector3 in corners:
				var there: Vector3 = pose * corner
				over[Terrain.cell_at(Vector2(there.x, there.z))] = true
			for cell: Vector2i in over:
				if not (pieces._by_cell.get(cell, PackedInt32Array()) as PackedInt32Array).has(first + i):
					problem = "A %s at %s lies on %s too, which does not take it away" % [names[n], lists[n][i]["at"], cell]
				# The sand castles keep their own ground clear: a heap there is away before any digging.
				elif n == 2 and cell != own and not pieces._hidden.has(first + i):
					wide += 1
					GameState.dug[cell] = 1
					pieces._refresh()
					if not pieces._hidden.has(first + i):
						problem = "The earth at %s still stands over the dug cell %s" % [lists[n][i]["at"], cell]
					GameState.dug.erase(cell)
					pieces._refresh()
					if pieces._hidden.has(first + i):
						problem = "The earth at %s did not come back" % lists[n][i]["at"]
		first += lists[n].size()
	pieces.get_parent().free()
	return problem if problem != "" or wide > 5 else "Only %d far cells were dug" % wide


## The marks a story track presses are gone before the road it leaves: nothing of them is drawn on its sand.
func test_a_track_beside_a_road_leaves_the_road_clean() -> String:
	# Below this the shader draws nothing, however broad its patch.
	var least: float = (0.36 - 0.14) / 1.15
	if not FileAccess.get_file_as_string(PRESSED_SHADER).contains("smoothstep(-0.14, 0.20, UV.y * 1.15 - 0.36 - 0.80 * (1.0 - broad))"):
		return "The shader fades another way now: work out anew what it draws"
	var problem: String = ""
	var was: int = GameState.world_seed
	for world_seed: int in [357, 1000]:
		GameState.set_world_seed(world_seed)
		var open: Dictionary[String, Vector2] = {}
		for id: String in ["claim", "ship", "hatch"]:
			open[id] = StoryTracks.door(id, GameState)
		var lines: Dictionary[String, PackedVector2Array] = StoryTracks.plan(world_seed, open)
		var on_road: int = 0
		var most: float = 0.0
		for id: String in lines:
			if lines[id].is_empty():
				continue
			var arrays: Array = StoryTracks.mesh_of(lines[id], {}, {}, StoryTracks.AFTER.has(id)).surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var press: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i: int in range(0, index.size(), 3):
				for part: Vector3 in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0.5, 0, 0.5)]:
					var there: Vector3 = points[index[i]] * part.x + points[index[i + 1]] * part.y + points[index[i + 2]] * part.z
					var show: float = press[index[i]].y * part.x + press[index[i + 1]].y * part.y + press[index[i + 2]].y * part.z
					most = maxf(most, show)
					if DrawnPaths.on_drawn_path(Vector2(there.x, there.z)):
						on_road += 1
						if show > least:
							problem = "Seed %d: the %s track is pressed into the road at %s (%.2f)" % [world_seed, id, there, show]
		if problem == "" and (on_road < 10 or most < 0.9):
			problem = "Seed %d: %d places on a road, %.2f pressed at most: nothing is tested" % [world_seed, on_road, most]
	GameState.set_world_seed(was)
	return problem
