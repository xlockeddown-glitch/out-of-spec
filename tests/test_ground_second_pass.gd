extends RefCounted
## The second art pass on the ground (slice 504): stones and drifts across the biome borders, rock that is
## not the ground's colour, and a bank that rises past the edge.

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const FillSites: GDScript = preload("res://tests/helpers/fill_sites.gd")
const SEEDS: Array[int] = [357, 7]
## A border stone has the other biome no farther off than this.
const NEAR_BORDER_M: float = 10.0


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


## A stone and a drift each go when their ground is dug, paved or built on, and come back.
func test_pieces_go_when_their_ground_is_used() -> String:
	var borders: FarmBorders = _borders(GameState.world_seed)
	var tree := Engine.get_main_loop() as SceneTree
	var dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	var paved: Dictionary[Vector2i, int] = GameState.stone_pieces.duplicate()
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
		for edit: String in ["dug", "paved"]:
			var cells: Dictionary[Vector2i, int] = GameState.dug if edit == "dug" else GameState.stone_pieces
			cells[cell] = 1
			GameState.emit_signal(&"terrain_changed" if edit == "dug" else &"stone_changed")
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
	borders.free()
	return problem


static func _drawn(borders: FarmBorders) -> int:
	return borders._stones_drawn.visible_instance_count + borders._pebbles_drawn.visible_instance_count + borders._drifts_drawn.visible_instance_count


func test_same_seed_same_layout() -> String:
	var first: FarmBorders = _borders(357)
	var again: FarmBorders = _borders(357)
	var other: FarmBorders = _borders(7)
	var problem: String = ""
	if first.stones != again.stones or first.drifts != again.drifts:
		problem = "The same seed gave two layouts"
	elif first.stones == other.stones:
		problem = "Two seeds gave the same border stones"
	for borders: FarmBorders in [first, again, other]:
		borders.free()
	return problem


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
	return LookHelper.with_look(true, func() -> String:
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


func test_plain_look_has_none() -> String:
	return LookHelper.with_look(false, func() -> String:
		var world := Node3D.new()
		FarmBorders.install(world, null)
		var count: int = world.get_child_count()
		world.free()
		return "" if count == 0 else "The plain look has border stones")


## South and east the camera sees the bank's back: a lip that drops behind its top, with gaps in it. The other two
## sides have none.
func test_south_and_east_banks_have_a_broken_lip() -> String:
	return LookHelper.with_look(true, func() -> String:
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
