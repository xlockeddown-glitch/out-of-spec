extends RefCounted
## The second art pass on the ground (slice 504): stones and drifts across the biome borders, rock that is
## not the ground's colour, and a bank that rises past the edge.

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const FillSites: GDScript = preload("res://tests/helpers/fill_sites.gd")
const TracksTest: GDScript = preload("res://tests/test_story_tracks.gd")
const SEEDS: Array[int] = [357, 7]
## A border stone has the other biome no farther off than this.
const NEAR_BORDER_M: float = 10.0
## A small piece lies on the drawn ground, which is this near the true height.
const SMALL_OFF_M: float = 0.08
## [seed, stones, drifts, hash of each one's rock and cell]. Record them again only when the borders are meant to change.
const LAID: Array = [[357, 1117, 55, 205411916], [7, 1173, 54, 3963161933]]  # seed 357 recorded again when the Badlands sign moved past the drive to Bram's bay (before: 1159 and 51)


static func _borders(world_seed: int) -> FarmBorders:
	var borders := FarmBorders.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(borders)
	if borders._seed != world_seed:
		borders.build(world_seed)
	return borders


## The other biome nearest to `at`, or "" when none is within `reach`.
static func _next_biome(at: Vector2, reach: float) -> StringName:
	var here: StringName = BiomeData.biome_at(at)
	var ring: float = 0.5
	while ring <= reach:
		for i: int in 32:
			var there: StringName = BiomeData.biome_at(at + Vector2.from_angle(TAU * i / 32.0) * ring)
			if there != here:
				return there
		ring += 0.5
	return &""


func test_both_kinds_on_both_sides() -> String:
	for world_seed: int in SEEDS:
		var borders: FarmBorders = _borders(world_seed)
		var stones: Array[Dictionary] = borders.stones
		borders.free()
		if stones.size() < 300 or stones.size() > 3000:
			return "%d border stones for seed %d" % [stones.size(), world_seed]
		# For each pair of biomes: [stones of the first on the first's side, of the first on the second's, and so on].
		var counts: Dictionary[String, PackedInt32Array] = {}
		var close: int = 0
		var far: int = 0
		for stone: Dictionary in stones:
			var at: Vector2 = stone["at"]
			var here: StringName = BiomeData.biome_at(at)
			var there: StringName = _next_biome(at, NEAR_BORDER_M)
			if there == &"":
				return "A border stone at %s has no border near it" % at
			close += int(_next_biome(at, 2.5) != &"")
			far += int(_next_biome(at, 5.0) == &"")
			var pair: Array[String] = [str(here), str(there)]
			pair.sort()
			var count: PackedInt32Array = counts.get_or_add("%s and %s" % pair, PackedInt32Array([0, 0, 0, 0]))
			if stone["kind"] == here or stone["kind"] == there:
				count[2 * int(str(here) == pair[1]) + int(stone["kind"] != here)] += 1
			counts["%s and %s" % pair] = count
		if counts.size() < 5:
			return "Only %d borders have stones for seed %d" % [counts.size(), world_seed]
		for pair: String in counts:
			var sum: int = counts[pair][0] + counts[pair][1] + counts[pair][2] + counts[pair][3]
			# A border only a few meters long may miss one.
			if sum >= 40 and counts[pair].has(0):
				return "Between %s one side lacks a kind: %s" % [pair, counts[pair]]
		if far * 4 > close:
			return "The stones do not thin out away from the border: %d near, %d far" % [close, far]
	return ""


func test_nothing_stands_in_reserved_places() -> String:
	for world_seed: int in SEEDS:
		var borders: FarmBorders = _borders(world_seed)
		var outer := OuterFill.new()
		outer.layout(world_seed)
		var problem: String = _reserved_problem(world_seed, borders, outer)
		outer.free()
		borders.free()
		if problem != "":
			return problem
	return ""


static func _reserved_problem(world_seed: int, borders: FarmBorders, outer: OuterFill) -> String:
	var kept: Dictionary[Vector2i, bool] = FarmEdges.keep_clear(world_seed)
	var ore: Dictionary = {}
	for cell: Vector2i in OrePocket.cells(world_seed):
		ore[cell] = true
	var boulders: Dictionary[StringName, Vector2] = FarmBoulders.layout(world_seed)
	for piece: Dictionary in borders.stones + borders.drifts:
		var at: Vector2 = piece["at"]
		var half: float = piece["size"].x if piece.has("size") else 1.25 * float(piece["scale"])
		var site: String = FillSites.problem(at, half)
		if site != "":
			return "A border piece at %s stands on %s" % [at, site]
		if at.distance_to(Vector2(94.0, 64.0)) < 10.0 + half:
			return "A border piece at %s stands at the old glass house" % at
		if maxf(absf(at.x), absf(at.y)) + half > Terrain.HALF_M:
			return "A border piece at %s reaches past the land" % at
		if not (piece["cells"] as Array).has(Terrain.cell_at(at)):
			return "The piece at %s does not count its own cell" % at
		for cell: Vector2i in piece["cells"]:
			if kept.has(cell) or ore.has(cell) or BiomeData.is_road_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
				return "A border piece at %s lies on or hides the kept cell %s" % [at, cell]
		for id: StringName in boulders:
			if ((at - boulders[id]).abs() - FarmBoulders.half_size(id)).max(Vector2.ZERO).length() < half:
				return "A border piece at %s stands in %s" % [at, id]
		for box: Rect2 in WonkyColony.footprints():
			if at.distance_to(at.clamp(box.position, box.end)) < half:
				return "A border piece at %s stands in a colony wreck" % at
		for other: Dictionary in outer.pieces:
			if at.distance_to(other["at"]) < half + float(other["radius"]):
				return "A border piece at %s stands in a fill piece at %s" % [at, other["at"]]
	return ""


## A stone and a drift each go when their ground is dug, paved or built on, and come back. Each change is told
## by its own signal alone.
func test_pieces_go_when_their_ground_is_used() -> String:
	var borders: FarmBorders = _borders(GameState.world_seed)
	var tree := Engine.get_main_loop() as SceneTree
	var dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	var paved: Dictionary[Vector2i, int] = GameState.stone_pieces.duplicate()
	var built: Dictionary[Vector2i, Dictionary] = GameState.structures.duplicate()
	var problem: String = ""
	for list: Array[Dictionary] in [borders.stones, borders.drifts]:
		var cell := Vector2i.MAX
		for piece: Dictionary in list:
			if borders.shown_on(Terrain.cell_at(piece["at"])) > 0:
				cell = Terrain.cell_at(piece["at"])
				break
		if cell == Vector2i.MAX:
			problem = "No border piece is shown at all"
			break
		var here: int = borders.shown_on(cell)
		var drawn: int = _drawn(borders)
		for edit: String in ["dug", "paved", "built"]:
			var cells: Dictionary = {"dug": GameState.dug, "paved": GameState.stone_pieces, "built": GameState.structures}[edit]
			if edit == "built":
				GameState.structures[cell] = {"kind": "fence", "rot": 0, "wear": 0}
			else:
				cells[cell] = 1
			GameState.emit_signal({"dug": &"terrain_changed", "paved": &"stone_changed", "built": &"structures_changed"}[edit])
			await tree.process_frame
			await tree.process_frame
			if borders.shown_on(cell) != 0 or _drawn(borders) != drawn - here:
				problem = "A border piece still lies on the %s cell %s" % [edit, cell]
			cells.erase(cell)
			borders._refresh()
			if problem == "" and (borders.shown_on(cell) != here or _drawn(borders) != drawn):
				problem = "The border pieces did not come back on %s" % cell
	GameState.dug = dug
	GameState.stone_pieces = paved
	GameState.structures = built
	borders.free()
	return problem


static func _drawn(borders: FarmBorders) -> int:
	return borders._stones_drawn.visible_instance_count + borders._pebbles_drawn.visible_instance_count + borders._drifts_drawn.visible_instance_count


## The layout is worked out anew each time here: the kept ones are dropped in between.
func test_same_seed_same_layout() -> String:
	var borders: FarmBorders = _borders(357)
	var stones: Array[Dictionary] = borders.stones.duplicate(true)
	var drifts: Array[Dictionary] = borders.drifts.duplicate(true)
	FarmBorders.forget_layout()
	OuterFill.forget()
	borders.build(357)
	var same: bool = borders.stones == stones and borders.drifts == drifts
	borders.free()
	return "" if same and not stones.is_empty() and not drifts.is_empty() else "The same seed gave two layouts"


## Another farm gets its own layout, coming back gives the first one again, and nobody writes into the kept one.
func test_each_farm_has_its_own_layout() -> String:
	var borders: FarmBorders = _borders(357)
	var stones: Array[Dictionary] = borders.stones.duplicate(true)
	var drifts: Array[Dictionary] = borders.drifts.duplicate(true)
	var problem: String = ""
	borders.build(7)
	if borders.stones == stones or borders.drifts == drifts:
		problem = "Two seeds gave the same border pieces"
	borders.build(357)
	if problem == "" and (borders.stones != stones or borders.drifts != drifts):
		problem = "The first farm came back with other border pieces"
	# The kept layout serves the next build, whatever was done to the pieces handed out.
	for piece: Dictionary in borders.stones + borders.drifts:
		piece["at"] = Vector2.ZERO
	borders.build(357)
	if problem == "" and (borders.stones != stones or borders.drifts != drifts):
		problem = "A change to the handed out pieces got into the kept layout"
	borders.free()
	return problem


## The worn tracks still end at their doors with the border boulders on the land, and go round those.
func test_story_tracks_still_reach_their_doors() -> String:
	return LookHelper.with_fresh_models(func() -> String:
		var open: Dictionary[String, Vector2] = TracksTest.new()._all_open()
		for world_seed: int in SEEDS:
			# The farm's own names, so that the tracks find the pieces the way they do in play.
			var farm := Node3D.new()
			var outer := OuterFill.new()
			var borders := FarmBorders.new()
			var tracks := StoryTracks.new()
			var near := Node3D.new()
			for part: Array in [[near, "MapFillNear"], [outer, "OuterFill"], [borders, "FarmBorders"], [tracks, "StoryTracks"]]:
				part[0].name = part[1]
				farm.add_child(part[0])
			outer.layout(world_seed)
			borders.build(world_seed)
			tracks._seed = world_seed
			var big: Array[Vector3] = borders.big_ones()
			var dressing: Array[Vector3] = tracks._dressing()
			farm.free()
			if big.is_empty() or not big.all(func(stone: Vector3) -> bool: return dressing.has(stone)):
				return "The tracks do not know the border boulders of seed %d" % world_seed
			var lines: Dictionary[String, PackedVector2Array] = StoryTracks.plan(world_seed, open, dressing)
			for id: String in StoryTracks.IDS:
				var line: PackedVector2Array = lines[id]
				if line.size() < 5 or line[-1].distance_to(open[id]) > 0.1:
					return "Seed %d: the track to the %s does not reach its door" % [world_seed, id]
				for stone: Vector3 in big:
					for at: Vector2 in line:
						if at.distance_to(Vector2(stone.x, stone.y)) < stone.z:
							return "Seed %d: the track to the %s goes through a border boulder at %s" % [world_seed, id, stone]
		return "")


func test_drawn_only_and_cheap() -> String:
	var borders: FarmBorders = _borders(GameState.world_seed)
	var problem: String = ""
	if not borders.find_children("*", "CollisionObject3D", true, false).is_empty():
		problem = "Something here can be bumped into"
	var drawings: Array[Node] = borders.find_children("*", "GeometryInstance3D", true, false)
	if drawings.size() > 3:
		problem = "%d draws" % drawings.size()
	for drawing: GeometryInstance3D in drawings:
		if drawing.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			problem = "%s casts a shadow" % drawing.name
	# The farthest zoom, over the longest borders.
	var stone: int = _triangles(FarmEdges.boulder_mesh())
	var pebble: int = _triangles(FarmBorders.pebble_mesh())
	var drift: int = _triangles(FarmBorders.drift_mesh())
	var turn := Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0))
	for at: Vector2 in [Vector2(36, -80), Vector2(-20, -72), Vector2(12, -20), Vector2(20, 78), Vector2(-46, -46)]:
		var seen: Vector3 = Vector3(at.x, 0.0, at.y) * turn
		borders._seen = [Vector2(seen.x, seen.y).snappedf(FarmEdges.VIEW_STEP_M), Vector2(72.0, 42.0), turn]
		borders._pack()
		var count: int = borders._stones_drawn.visible_instance_count * stone + borders._pebbles_drawn.visible_instance_count * pebble + borders._drifts_drawn.visible_instance_count * drift
		if count > 25000:
			problem = "%d triangles in view at %s" % [count, at]
	borders.free()
	return problem


static func _triangles(mesh: ArrayMesh) -> int:
	return (mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3


## Each biome's rock differs from the ground it lies on, and from the other biomes' rock.
func test_rock_has_its_own_colour() -> String:
	for kind: StringName in FarmEdges.ROCKS:
		for other: StringName in FarmEdges.ROCKS:
			var a: Color = FarmEdges.ROCKS[kind]
			var b: Color = FarmEdges.ROCKS[other]
			if kind != other and Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < 0.04:
				return "%s and %s have the same rock" % [kind, other]
	for id: StringName in BiomeData.ids():
		if not FarmEdges.ROCKS.has(id):
			return "%s has no rock" % id
	return ""


## The bank past the edge clearly rises, and the land itself stays as it was.
func test_the_bank_rises_past_the_edge() -> String:
	return LookHelper.with_fresh_models(func() -> String:
		var low: float = INF
		var sum: float = 0.0
		for i: int in 400:
			var along: float = float(i) * 0.6 - 120.0
			if GroundRelief.rise(Vector2(Terrain.HALF_M, along), 0.0) != 0.0:
				return "The bank starts on the land at %.1f" % along
			var top: float = 0.0
			for out_m: float in [3.0, 4.0, 5.0, 6.0]:
				top = maxf(top, GroundRelief.rise(Vector2(Terrain.HALF_M + out_m, along), out_m))
			low = minf(low, top)
			sum += top / 400.0
		return "" if low > 0.9 and sum > 1.6 else "The bank is %.2f m high on average and %.2f m at its lowest" % [sum, low])


## The numbers of the pieces that something covers: a dug, paved or built cell, or what stands there for the story.
static func _covered(pieces: Array) -> Array[int]:
	var over: Dictionary = {}
	for cells: Dictionary in [UmbraCamp.cells(), CupboardCrack.cells(), SnowBank.cells(), SnowPlay.cells(), GameState.Castles.clearing(), GameState.Shoes.clearing(), Structures.Lots.cells(), GameState.dug, GameState.stone_pieces]:
		over.merge(cells)
	for cell: Vector2i in PingCase.pod_cells(PingCase.of(GameState.second_state)) + NanaCase.kept_cells(NanaCase.of(GameState.second_state)):
		over[cell] = true
	for origin: Vector2i in GameState.structures:
		var built: Dictionary = GameState.structures[origin]
		for cell: Vector2i in Structures.footprint(origin, str(built.get("kind", "")), int(built.get("rot", 0))):
			over[cell] = true
	var out: Array[int] = []
	for i: int in pieces.size():
		if pieces[i]["cells"].any(func(cell: Vector2i) -> bool: return over.has(cell)):
			out.append(i)
	return out


## Whether exactly these pieces are hidden.
static func _hides(edges: FarmEdges, want: Array[int]) -> bool:
	var hidden: Array = edges._hidden.keys()
	hidden.sort()
	return hidden == want


## The small pieces: each kind drawn once with its own mesh, on the ground, and none hidden but what is covered.
static func _small_problem(small: GroundPieces, world_seed: int) -> String:
	if small.get_children().map(func(child: Node) -> String: return child.name) != ["Clods", "Tufts", "Heaps", "PadShade"]:
		return "Seed %d has the small drawings %s" % [world_seed, small.get_children()]
	var covered: Array[int] = _covered(small.clods + small.tufts + small.heaps)
	if not _hides(small, covered):
		return "Seed %d hides the small pieces %s, not %s" % [world_seed, small._hidden.keys(), covered]
	small._seen = []
	small._hidden.clear()
	small._pack()
	for part: Array in [["Clods", GroundPieces.clod_mesh(), small.clods], ["Tufts", GroundPieces.tuft_mesh(), small.tufts], ["Heaps", GroundPieces.heap_mesh(), small.heaps]]:
		var multi: MultiMesh = (small.get_node(str(part[0])) as MultiMeshInstance3D).multimesh
		var pieces: Array = part[2]
		if multi.mesh != part[1] or pieces.is_empty() or multi.visible_instance_count != pieces.size():
			return "Seed %d draws %d of %d %s, or with another mesh" % [world_seed, multi.visible_instance_count, pieces.size(), part[0]]
		for i: int in pieces.size():
			var pose: Transform3D = pieces[i]["pose"]
			var at: Vector2 = pieces[i]["at"]
			# The drawn ground is flat between its points, so it leaves the true height by a little.
			if Vector2(pose.origin.x, pose.origin.z).distance_to(at) > 0.001 or absf(pose.origin.y - Terrain.height(at, {}, true)) > SMALL_OFF_M:
				return "Seed %d has one of its %s off its place %s: %s" % [world_seed, part[0], at, pose.origin]
			if DisplayServer.get_name() != "headless" and not multi.get_instance_transform(i).is_equal_approx(pose):
				return "Seed %d draws one of its %s of %s elsewhere" % [world_seed, part[0], at]
	# Three rings of 40 points round every pad.
	var shade := (small.get_node(^"PadShade") as MeshInstance3D).mesh as ArrayMesh
	var points: PackedVector3Array = shade.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if shade != null and shade.get_surface_count() == 1 else PackedVector3Array()
	var pads: Array[StringName] = []
	pads.assign(BiomeMarkers.spoke_ids())
	if points.size() != 120 * pads.size():
		return "Seed %d has %d points of shade round %d pads" % [world_seed, points.size(), pads.size()]
	for i: int in points.size():
		var off: float = Vector2(points[i].x, points[i].z).distance_to(BiomeData.marker(pads[i / 120]))
		if off < 1.9 or off > 3.1:
			return "Seed %d has the shade of %s %.2f m from its middle" % [world_seed, pads[i / 120], off]
	return ""


## All that is laid of the small pieces, to compare two visits: each one's pose and color, and the shade.
static func _small_laid(small: GroundPieces) -> int:
	var laid: Array = (small.clods + small.tufts + small.heaps).map(func(piece: Dictionary) -> Array: return [piece["pose"], piece["colour"]])
	laid.append((small.get_node(^"PadShade") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	return hash(laid)


## The recorded places all have their piece, drawn once and where it was laid. The other tests here keep them off
## the ground that is not theirs.
static func _set_problem(borders: FarmBorders, world_seed: int) -> String:
	if borders.get_children().map(func(child: Node) -> String: return child.name) != ["Stones", "Pebbles", "Drifts"]:
		return "Seed %d has the drawings %s" % [world_seed, borders.get_children()]
	var laid: Array = (borders.stones + borders.drifts + borders._fingers).map(func(piece: Dictionary) -> Array:
		var at: Vector3 = (piece["pose"] as Transform3D).origin
		return [str(piece.get("kind", "")), Terrain.cell_at(Vector2(at.x, at.z))])
	for pin: Array in LAID:
		if pin[0] == world_seed and (borders.stones.size() != pin[1] or borders.drifts.size() != pin[2] or str(laid).hash() != pin[3]):
			return "The borders of seed %d changed: %d stones, %d drifts, hash %d" % [world_seed, borders.stones.size(), borders.drifts.size(), str(laid).hash()]
	# The fingers are counted last.
	var covered: Array[int] = _covered(borders.stones + borders.drifts + borders._fingers)
	if not _hides(borders, covered):
		return "Seed %d hides the border pieces %s, not %s" % [world_seed, borders._hidden.keys(), covered]
	# No camera's view and nothing hidden: every piece is drawn, in the order it was laid.
	borders._seen = []
	borders._hidden.clear()
	borders._pack()
	var large: int = borders._large
	for part: Array in [["Stones", borders.stones.slice(0, large), FarmEdges.boulder_mesh()], ["Pebbles", borders.stones.slice(large) + borders._fingers, FarmBorders.pebble_mesh()], ["Drifts", borders.drifts, FarmBorders.drift_mesh()]]:
		var multi: MultiMesh = (borders.get_node(str(part[0])) as MultiMeshInstance3D).multimesh
		if multi.mesh != part[2]:
			return "Seed %d draws its %s with another mesh" % [world_seed, part[0]]
		var pieces: Array = part[1]
		if multi.visible_instance_count != pieces.size():
			return "Seed %d draws %d pieces of %d" % [world_seed, multi.visible_instance_count, pieces.size()]
		for i: int in pieces.size():
			var pose: Transform3D = pieces[i]["pose"]
			# Without a display the engine keeps no drawn places to read.
			if DisplayServer.get_name() != "headless" and not multi.get_instance_transform(i).is_equal_approx(pose):
				return "Seed %d draws the border piece of %s elsewhere" % [world_seed, pose.origin]
			if pieces[i].has("at") and pose.origin.distance_to(Vector3(pieces[i]["at"].x, Terrain.height(pieces[i]["at"], {}, true), pieces[i]["at"].y)) > 0.01:
				return "Seed %d has a border piece off its place %s" % [world_seed, pieces[i]["at"]]
	return ""


static func _listeners() -> Array[int]:
	var out: Array[int] = []
	for change: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed, GameState.second_changed, GameState.world_seed_changed]:
		out.append(change.get_connections().size())
	return out


## The farm gets one set of border stones and one of the small ground pieces. Another farm lays its own in place
## of them, a second visit gives the same again, and nothing outlives its world.
func test_every_border_has_its_pieces_once() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var saved: int = GameState.world_seed
	# What earlier tests put away has to be gone before anything is counted.
	await tree.process_frame
	await tree.process_frame
	var listeners: Array[int] = _listeners()
	var at_root: int = tree.root.get_child_count()
	var orphans: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var small: Dictionary[int, int] = {}
	var problem: String = ""
	for visit: int in 2:
		GameState.world_seed = SEEDS[0]
		var world := Node3D.new()
		tree.root.add_child(world)
		OuterFill.install(world)
		FarmBorders.install(world, null)
		GroundPieces.install(world, null)
		var borders := world.get_node_or_null(^"FarmBorders") as FarmBorders
		var pieces := world.get_node_or_null(^"GroundPieces") as GroundPieces
		if borders == null or pieces == null or world.get_child_count() != 3:
			problem = "Installing gave %s" % [world.get_children()]
		for world_seed: int in [SEEDS[0], SEEDS[1], SEEDS[0]]:
			if problem != "":
				break
			GameState.world_seed = world_seed
			GameState.world_seed_changed.emit()
			await tree.process_frame
			await tree.process_frame
			problem = _set_problem(borders, world_seed)
			if problem == "":
				problem = _small_problem(pieces, world_seed)
			if problem == "" and small.get_or_add(world_seed, _small_laid(pieces)) != _small_laid(pieces):
				problem = "The small pieces of seed %d are not the ones laid the first time" % world_seed
		world.free()
		if problem == "" and (_listeners() != listeners or tree.root.get_child_count() != at_root or Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) > orphans):
			problem = "The borders left something behind on visit %d" % visit
	GameState.world_seed = saved
	SurfaceScatter.reset()
	EnvScatter.reset()
	return problem


## Each floor goes up by its own height, so none lies level with the ground or with its neighbor.
func test_every_floor_is_lifted_by_its_own_height() -> String:
	var world := Node3D.new()
	var want: Dictionary[String, float] = {"BramBay/Visual": 0.05, "RoverPadModel": 0.12, "Gulch/One": 0.03, "Gulch/Two": 0.03, "BramBay": 0.0, "Gulch": 0.0}
	for i: int in LabQuarterDressing.ROAD_SPOTS.size():
		want["LabQuarterDressing/Pad_%d" % i] = 0.015 * i
		want["LabQuarterDressing/Antenna_%d" % i] = 0.015 * i
	for path: String in want:
		var parent: Node = world
		for part: String in path.split("/"):
			if not parent.has_node(part):
				var node := Node3D.new()
				node.name = part
				node.position.y = 1.0
				parent.add_child(node)
			parent = parent.get_node(part)
	CuteFloors.lift(world)
	var problem: String = ""
	for path: String in want:
		var up: float = (world.get_node(path) as Node3D).position.y - 1.0
		if problem == "" and absf(up - want[path]) > 0.0001:
			problem = "%s goes up %.3f m, not %.3f" % [path, up, want[path]]
	world.free()
	return problem


## The slab of the ice ramp comes out just over the ground in front of it.
func test_the_ice_ramp_comes_out_over_the_ground() -> String:
	var world := Node3D.new()
	var ramp := Node3D.new()
	ramp.name = "IceRamp"
	ramp.position = GameState.ICE_PAD
	world.add_child(ramp)
	# As main_farm.gd lays it: 4 m wide, 0.3 m thick, 3 m long, 12 degrees down toward the front.
	var slab := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(4.0, 0.3, 3.0)
	slab.mesh = box
	slab.position = Vector3(0.0, 0.3, 1.2)
	slab.rotation_degrees.x = 12.0
	ramp.add_child(slab)
	CuteFloors.lift(world)
	var up: float = ramp.position.y
	world.free()
	# The slab's front top edge is 0.135 m over the ramp's own height and 2.698 m in front of it.
	var ground: float = -INF
	for x: float in [-2.0, 0.0, 2.0]:
		ground = maxf(ground, Terrain.height(Vector2(GameState.ICE_PAD.x + x, GameState.ICE_PAD.z + 2.698), {}, true))
	if absf(ground - 1.064) > 0.01:
		return "The ground in front of the ramp is %.4f m high" % ground
	var over: float = up + 0.135 - ground
	return "" if absf(over - 0.03) < 0.005 else "The ramp ends %.4f m over the ground, not 0.03" % over


## South and east the camera sees the bank's back: a lip that drops behind its top, with gaps in it. The other two
## sides have none.
func test_south_and_east_banks_have_a_broken_lip() -> String:
	return LookHelper.with_fresh_models(func() -> String:
		for side: Vector2 in [Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT]:
			var lips: int = 0
			var gaps: int = 0
			for along: int in range(-90, 91, 2):
				var edge: Vector2 = side * float(Terrain.HALF_M) + Vector2(side.y, side.x).abs() * float(along)
				var top: float = 0.0
				for k: int in 12:
					top = maxf(top, GroundRelief.rise(edge + side * (3.0 + 0.25 * k), 3.0 + 0.25 * k))
				var drop: float = top - GroundRelief.rise(edge + side * 7.5, 7.5)
				lips += int(drop > 0.7)
				gaps += int(drop < 0.4)
			var seen: bool = side.x + side.y > 0.0
			if seen and (lips < 30 or gaps < 5):
				return "Side %s: %d lips and %d gaps of 91" % [side, lips, gaps]
			if not seen and lips > 5:
				return "Side %s has a lip in %d places of 91" % [side, lips]
		return "")
