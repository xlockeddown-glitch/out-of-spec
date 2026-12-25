extends RefCounted
## Roads out of the farm (docs/design/biomes.md section 6, step 8): a painted strip
## from the farm's level circle to each biome's pad. Paint only: no height changes,
## and the land hashes (test_hills, test_land_240) stay as they are. No digging or
## stone on a road, but an old save with a dug road cell still loads.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

## The road's two swatches, written down.
const SAND := Color("#F0CD8C")
const RIM := Color("#C58F55")

const WITH_ROAD: Array[StringName] = [&"lab_quarter", &"badlands", &"basalt_ridge", &"frost_flats", &"landing_field"]


func _cell_at(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / Terrain.CELL_M), floori(at.y / Terrain.CELL_M))


func _ground() -> TerrainGround:
	var ground := TerrainGround.new()
	ground._ready()
	return ground


## The game's ground with its shader and the roads beside it, in the tree and ready. `roads` false
## leaves the roads out.
func _shipped(roads: bool = true) -> Node3D:
	var holder := Node3D.new()
	var ground := TerrainGround.new()
	ground.name = "Ground"
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/ground.gdshader")
	ground.material = mat
	holder.add_child(ground)
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	if roads:
		var surface := RoadSurface.new()
		surface.name = "Roads"
		holder.add_child(surface)
	return holder


func _picture(ground: TerrainGround, key: String) -> Image:
	return ((ground.material as ShaderMaterial).get_shader_parameter(key) as Texture2D).get_image()


## A road picture at `at`, as metres inside (over zero) or outside its edge.
func _inset(picture: Image, at: Vector2) -> float:
	return picture.get_pixelv(Vector2i((at + RoadSurface.ORIGIN) * RoadSurface.SCALE)).r * 2.0 - 1.0


func _distance(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


## Points along a road, about a metre apart.
func _along(id: StringName) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var line: Array[Vector2] = BiomeData.road(id)
	for i: int in range(line.size() - 1):
		var steps: int = ceili(line[i].distance_to(line[i + 1]))
		for k: int in steps + 1:
			out.append(line[i].lerp(line[i + 1], float(k) / steps))
	return out


## A point on the first stretch of a road, and one 5 m to the side of it.
func _on_and_off(id: StringName) -> Array[Vector2i]:
	var line: Array[Vector2] = BiomeData.road(id)
	var mid: Vector2 = line[0].lerp(line[1], 0.5)
	var off: Vector2 = mid + (line[1] - line[0]).orthogonal().normalized() * 5.0
	return [Vector2i(mid.round()), Vector2i(off.round())]


func test_every_spoke_has_a_road_that_runs_farm_to_pad() -> String:
	for id: StringName in WITH_ROAD:
		var line: Array[Vector2] = BiomeData.road(id)
		if line.size() < 2:
			return "%s has no road" % id
		# Slice 335: the road leaves from one of the farm's doors (the path network's farm node).
		if not ExitSignposts.leaves_farm(line):
			return "%s: the road starts at %s, not at a farm door" % [id, line[0]]
		var at: Vector2 = BiomeData.marker(id)
		var end: Vector2 = line[line.size() - 1]
		if maxf(absf(end.x - at.x), absf(end.y - at.y)) > BiomeData.PAD_HALF_M + 0.5:
			return "%s: the road ends at %s, not at its pad %s" % [id, end, at]
	if not BiomeData.road(&"farm").is_empty():
		return "The farm hub has a road"
	# Slice 302: the Basalt Ridge's marker is only just past the farm, so its road is short
	# [PLACEHOLDER]; slice 335 runs it through the Works Gate, about 30 m.
	var basalt: Array[Vector2] = BiomeData.road(&"basalt_ridge")
	var length: float = ExitSignposts.line_length(basalt)
	if length < 8.0 or length > 45.0:
		return "The Basalt Ridge road is %.1f m long" % length
	return ""


func test_roads_keep_off_the_plot_the_props_the_rocks_and_the_fissures() -> String:
	for line: String in BiomeData.problems(BiomeData.raw_rows()):
		if "road" in line:
			return line
	for line: String in PathNetwork.problems():
		return line
	# The same check from the other side: no sample of a road is within the strip of a thing.
	for id: StringName in WITH_ROAD:
		for at: Vector2 in _along(id):
			for spot: Vector4 in BiomeData.spots():
				var dx: float = maxf(absf(at.x - spot.x) - spot.z, 0.0)
				var dz: float = maxf(absf(at.y - spot.y) - spot.w, 0.0)
				if dx * dx + dz * dz < BiomeData.ROAD_HALF_M * BiomeData.ROAD_HALF_M:
					return "%s: the road at %s touches the thing at (%s, %s)" % [id, at, spot.x, spot.y]
			if absf(at.x) < BiomeData.PLOT_HALF_M + BiomeData.ROAD_HALF_M and absf(at.y) < BiomeData.PLOT_HALF_M + BiomeData.ROAD_HALF_M:
				return "%s: the road at %s is on the plot" % [id, at]
	return ""


func test_a_bad_road_is_refused_with_a_line_that_names_it() -> String:
	# Slice 335: a path's line is checked by BiomeData.road_problems (PathNetwork.problems runs it
	# on every path). Each case is [name, line, pad ids at its ends, expected text].
	var cases: Array = [
		["through a fissure", "badlands", [[31, 11], [46, 8], [67, 21]], "road touches the thing at (46.0, 8.0)"],
		["through the plot", "frost_flats", [[0, -34], [0, 0], [0, -76]], "road touches the farm plot"],
		["off the land", "landing_field", [[0, 33], [119, 119]], "road leaves the land"],
		["short of the pad", "frost_flats", [[0, -34], [0, -60]], "not at the edge of its pad"],
		["one waypoint", "frost_flats", [[0, -34]], "at least two waypoints"],
		["through the pad's sign", "frost_flats", [[0, -34], [8, -78], [2, -78]], "road touches the thing at (2.7"],
		["through another pad", "badlands", [[31, 11], [28, -17], [67, 21]], "road touches the thing at (28.0, -17.0)"],
		["through another pad's sign", "badlands", [[31, 11], [30.7, -17], [67, 21]], "road touches the thing at (30.7"],
		["over a placed entrance", "frost_flats", [[0, -34], [12, -34], [0, -76]], "road touches the thing at (12.0, -34.0)"],
		["ending at its pad's middle", "frost_flats", [[0, -34], [0, -78]], "not at the edge of its pad"],
		["across its own pad", "frost_flats", [[0, -34], [0, -76], [0, -80]], "road runs over its own pad"],
	]
	for c: Array in cases:
		var line: Array[Vector2] = []
		for point: Variant in c[2]:
			line.append(Vector2(float((point as Array)[0]), float((point as Array)[1])))
		var pad: Vector2 = BiomeData.raw_marker(StringName(c[1]))
		var found: bool = false
		var lines: Array[String] = BiomeData.road_problems(str(c[1]), line, [], [pad])
		for text: String in lines:
			found = found or str(c[3]).replace("not at the edge of its pad", "does not end at the edge of its pad") in text
		if not found:
			return "%s: no line holding '%s' in %s" % [c[0], c[3], lines]
	return ""


func test_a_row_with_a_road_field_is_refused() -> String:
	# The roads moved to the path network: a biome row that still holds one is named.
	var rows: Array = BiomeData.raw_rows()
	(rows[1] as Dictionary)["road"] = [[0, -34], [0, -76]]
	for line: String in BiomeData.problems(rows):
		if "belongs to the path network" in line:
			return ""
	return "A row with a road field passed"


## Where the drawing leaves a road's own line: at a fork, a door or a pad it takes a shorter way.
## Numbers of points of _along; everywhere else on its line a road must be painted.
const DRAWN_ELSEWHERE: Dictionary[StringName, Array] = {
	&"lab_quarter": [73, 77, 78],
	&"badlands": [71, 72],
	&"basalt_ridge": [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29],
	&"frost_flats": [0, 1, 2, 3, 4, 76, 77],
	&"landing_field": [],
}
## Stretches with nothing else drawn near them: their number, counted from the farm.
const LONE_STRETCHES: Dictionary[StringName, Array] = {
	&"lab_quarter": [0, 1, 2],
	&"badlands": [1, 3, 4],
	&"frost_flats": [1, 3, 4],
	&"landing_field": [2, 3, 4],
}


func test_a_road_is_painted_and_ground_off_it_is_not() -> String:
	var holder: Node3D = _shipped()
	var fail: String = _paint_fault(holder.get_node("Ground") as TerrainGround)
	holder.free()
	return fail


func _paint_fault(ground: TerrainGround) -> String:
	var shader := ground.material as ShaderMaterial
	if shader.get_shader_parameter("cute_sand") != SAND or shader.get_shader_parameter("cute_rim") != RIM:
		return "The roads are not painted in the written sand and rim"
	var field: Image = _picture(ground, "path_field")
	var cuts: Image = _picture(ground, "path_cuts")
	var lean: PackedColorArray = ground._biome_lean()
	for id: StringName in WITH_ROAD:
		var points: Array[Vector2] = _along(id)
		for i: int in points.size():
			if not i in DRAWN_ELSEWHERE[id] and _inset(field, points[i]) <= 0.0:
				return "%s: point %d of the road, %s, is not painted" % [id, i, points[i]]
		var pair: Array[Vector2i] = _on_and_off(id)
		var on: Vector2i = pair[0]
		var off: Vector2i = pair[1]
		if BiomeData.road_gap(Vector2(on)) > BiomeData.ROAD_HALF_M or BiomeData.road_gap(Vector2(off)) < 3.0:
			return "%s: the test points %s and %s are not on and off the road" % [id, on, off]
		# The drawn frost road leaves the mine door beside its line; it is back on it at the next stretch.
		var shown := Vector2(15, -25) if id == &"frost_flats" else Vector2(on)
		if BiomeData.road_gap(shown) > BiomeData.ROAD_HALF_M or _inset(field, shown) < 0.4 or _inset(cuts, shown) > 0.0:
			return "%s: the road at %s is not painted" % [id, shown]
		if _inset(field, Vector2(off)) > -0.99:
			return "%s: ground 5 m off the road at %s was painted" % [id, off]
		# The paint is the shader's alone: the ground's own tints know no road.
		for at: Vector2i in [on, off]:
			var i: int = ground._index(at.x, at.y)
			if _distance(ground._tints[i], ground._tint(Terrain.natural(at)) * lean[i]) > 0.001:
				return "%s: the road is mixed into the ground's own tint at %s" % [id, at]
		var line: Array[Vector2] = BiomeData.road(id)
		for i: int in LONE_STRETCHES.get(id, []):
			var mid: Vector2 = line[i].lerp(line[i + 1], 0.5)
			var side: Vector2 = (line[i + 1] - line[i]).orthogonal().normalized()
			for s: float in [-1.0, 1.0]:
				if _inset(field, mid + side * s * 1.1) <= 0.0 or _inset(field, mid + side * s * 1.8) >= 0.0:
					return "%s: the paint does not end at the road's edge beside %s" % [id, mid]
	return ""


func _colours_at(ground: TerrainGround, at: Vector2i) -> Color:
	var chunk: Vector2i = ground._chunk_of(at)
	var colours: PackedColorArray = (ground._chunks[chunk].mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	return colours[(at.x - chunk.x) * (TerrainGround.CHUNK_M + 1) + (at.y - chunk.y)]



func test_the_paint_stays_inside_the_ribbon_and_digging_keeps_it() -> String:
	if BiomeData.road_weight(BiomeData.ROAD_HALF_M) != 1.0 or BiomeData.road_weight(BiomeData.ROAD_HALF_M + BiomeData.ROAD_EDGE_M) != 0.0:
		return "The weight is not 1 in the strip and 0 past the soft edge"
	var mid: float = BiomeData.road_weight(BiomeData.ROAD_HALF_M + BiomeData.ROAD_EDGE_M * 0.5)
	if mid <= 0.0 or mid >= 1.0:
		return "The weight in the soft edge is %f" % mid
	if TerrainGround.ROAD_PAINT_FADE_M > 0.5:
		return "The road paint's fade is %.2f m, a blur again" % TerrainGround.ROAD_PAINT_FADE_M
	# Paint fades out before the last point under the ribbon, so the 1 m blend between
	# points ends under the ribbon's edge, not beside it.
	var last: float = BiomeData.ROAD_HALF_M - TerrainGround.ROAD_PAINT_INSET_M + TerrainGround.ROAD_PAINT_FADE_M
	if TerrainGround.paint_weight(last) != 0.0 or last + 1.0 > 1.85:
		return "Road paint reaches %.2f m, blending past the road's edge" % (last + 1.0)
	var saved: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	var holder: Node3D = _shipped()
	var fail: String = _dig_fault(holder.get_node("Ground") as TerrainGround, holder.get_node("Roads") as RoadSurface)
	GameState.dug = saved
	holder.free()
	return fail


## Digging under the frost road takes the paint off the dug cell alone.
func _dig_fault(ground: TerrainGround, roads: RoadSurface) -> String:
	var lean: PackedColorArray = ground._biome_lean()
	for at: Vector2 in _along(&"frost_flats"):
		var vertex := Vector2i(at.round())
		var i: int = ground._index(vertex.x, vertex.y)
		if _distance(ground._tints[i], ground._tint(Terrain.natural(vertex)) * lean[i]) > 0.001:
			return "The road's ground at %s is tinted besides the paint" % vertex
	var on := Vector2i(15, -25)
	var cell: Vector2i = Terrain.cell_at(Vector2(on) + Vector2(0.5, 0.5))
	var field: Image = _picture(ground, "path_field")
	# The mask itself: a headless run never copies a changed picture into its texture.
	var cuts: Image = roads._coverage_mask()
	if roads._mask == null or (ground.material as ShaderMaterial).get_shader_parameter("path_cuts") != roads._mask:
		return "The ground does not use the roads' own mask"
	var tints: PackedColorArray = ground._tints.duplicate()
	if _inset(field, Vector2(on) + Vector2(0.5, 0.5)) < 0.4:
		return "The road is not painted at %s" % on
	GameState.dug[cell] = 1
	ground.show_dug(GameState.dug)
	GameState.terrain_changed.emit()
	if ground._tints != tints or _picture(ground, "path_field").get_data() != field.get_data():
		return "Digging changed the road's paint"
	if _distance(_colours_at(ground, on), tints[ground._index(on.x, on.y)]) > 0.02:
		return "The redrawn chunk at %s shows %s, not its own tint" % [on, _colours_at(ground, on)]
	# The dug cell is cut out of the paint, whole; every other part of it is as before.
	var want: Image = cuts.duplicate()
	var texels: int = Terrain.CELL_M * RoadSurface.SCALE
	want.fill_rect(Rect2i(Vector2i((Vector2(cell * Terrain.CELL_M) + RoadSurface.ORIGIN) * RoadSurface.SCALE), Vector2i.ONE * texels), Color.WHITE)
	if want.get_data() == cuts.get_data():
		return "The cell %s was cut before it was dug" % cell
	if roads._coverage_mask().get_data() != want.get_data():
		return "Digging %s did not cut that cell, and only that cell, out of the paint" % cell
	return ""


## The shader multiplies a vertex colour by this base, so it is what the eye sees.
const SHADER_BASE := TerrainGround.GROUND_BASE
const MIN_SEPARATION: float = 0.06


func test_a_road_shows_against_the_ground_of_its_own_biome_flat_and_on_a_hill() -> String:
	var ground := _ground()
	var lean: PackedColorArray = ground._biome_lean()
	var fail: String = ""
	for id: StringName in WITH_ROAD:
		var on: Vector2i = _on_and_off(id)[0]
		var leaned: Color = lean[ground._index(on.x, on.y)]
		for height: float in [0.0, 3.0]:
			var plain: Color = ground._tint(height) * leaned
			for swatch: Color in [SAND, RIM]:
				var road: Color = swatch.srgb_to_linear()
				var seen: float = absf((plain.r - road.r) * SHADER_BASE.r) + absf((plain.g - road.g) * SHADER_BASE.g) + absf((plain.b - road.b) * SHADER_BASE.b)
				if seen < MIN_SEPARATION:
					fail = "%s: a road on ground %.0f m high differs from its ground by only %.3f after the shader" % [id, height, seen]
	ground.free()
	return fail


## Everything of the ground that has a height: its points, its collision, its drawn chunks, its place.
func _heights_of(ground: TerrainGround) -> Array:
	var drawn: Array[PackedVector3Array] = []
	for chunk: Vector2i in ground._chunks:
		drawn.append((ground._chunks[chunk].mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	var places: Array[Transform3D] = [ground.transform]
	for child: Node in ground.get_children():
		if child is Node3D:
			places.append((child as Node3D).transform)
	return [ground._heights.duplicate(), ground._shape.map_data, drawn, places]


func test_the_road_changes_no_height() -> String:
	# The heights are Terrain's alone; the paint only reads them.
	var holder: Node3D = _shipped(false)
	var ground := holder.get_node("Ground") as TerrainGround
	var fail: String = ""
	for id: StringName in WITH_ROAD:
		for at: Vector2 in _along(id):
			var on := Vector2i(at.round())
			var natural: float = Terrain.point_height(on, GameState.dug)
			var shown: float = ground._heights[ground._index(on.x, on.y)]
			if not is_equal_approx(natural, shown):
				fail = "%s: a road point stands at %f, the natural ground at %f" % [id, shown, natural]
	var before: Array = _heights_of(ground)
	holder.add_child(RoadSurface.new())
	var after: Array = _heights_of(ground)
	for i: int in before.size():
		if fail == "" and before[i] != after[i]:
			fail = "The roads moved the ground's %s" % ["points", "collision", "drawn chunks", "place"][i]
	if fail == "" and (ground.material as ShaderMaterial).get_shader_parameter("path_field") == null:
		fail = "The roads were not built"
	holder.free()
	return fail


func test_a_road_cell_cannot_be_dug_or_built_on_but_old_digging_loads() -> String:
	var none: Dictionary[Vector2i, int] = {}
	var no_rovers: Array[Transform3D] = []
	var pieces: Dictionary[Vector2i, int] = {}
	var tried: int = 0
	for id: StringName in WITH_ROAD:
		for at: Vector2 in _along(id):
			var cell: Vector2i = _cell_at(at)
			if not Terrain.can_dig(cell) or HillDressing.is_at_rock(cell) or BiomeMarkers.is_blocked_cell(cell):
				continue
			tried += 1
			if not BiomeData.is_road_cell(cell):
				return "%s: the cell %s under the road is not a road cell" % [id, cell]
			var why: String = Terrain.dig_problem(cell, none, GameState.world_seed, {})
			if why != BiomeData.ROAD_TEXT:
				return "%s: digging the road cell %s said '%s'" % [id, cell, why]
			var stone: String = StonePieces.problem(cell, StonePieces.WALL, pieces, no_rovers, none, GameState.world_seed)
			if stone != BiomeData.ROAD_TEXT:
				return "%s: a wall on the road cell %s said '%s'" % [id, cell, stone]
			if Terrain.dug_problem({cell: 1}) != "":
				return "%s: an old dug road cell %s is refused on load: %s" % [id, cell, Terrain.dug_problem({cell: 1})]
			if StonePieces.pieces_problem({cell: StonePieces.WALL}) != "":
				return "%s: an old piece on the road is refused on load" % id
			# A pocket's cell can still be dug, as under a pad.
			if Terrain.dig_problem(cell, none, GameState.world_seed, {}, true) != "":
				return "%s: a pocket on the road can not be dug: %s" % [id, Terrain.dig_problem(cell, none, GameState.world_seed, {}, true)]
	return "" if tried > 20 else "Only %d road cells could be tried" % tried


func test_points_off_a_road_are_not_road() -> String:
	for id: StringName in WITH_ROAD:
		var off: Vector2i = _on_and_off(id)[1]
		if BiomeData.is_road_cell(_cell_at(Vector2(off))):
			return "%s: a cell 5 m off the road is a road cell" % id
		if BiomeData.on_road(Vector2(off)):
			return "%s: a point 5 m off the road is on it" % id
	return ""


## A road cell that is not an ore pocket and can be dug: on the frost road.
func _plain_road_cell() -> Vector3i:
	for at: Vector2 in _along(&"frost_flats"):
		var cell: Vector2i = _cell_at(at)
		if Terrain.can_dig(cell) and BiomeData.is_road_cell(cell) and not BiomeMarkers.is_blocked_cell(cell) and not HillDressing.is_at_rock(cell):
			return Vector3i(cell.x, 0, cell.y)
	return Vector3i.ZERO


func _state() -> Node:
	var gs: Node = load("res://scripts/autoload/GameState.gd").new()
	gs.build_registry()
	gs.set_world_seed(424242)
	return gs



func test_digging_a_road_cell_through_the_game_is_refused() -> String:
	var gs: Node = _state()
	var cell: Vector3i = _plain_road_cell()
	var bad: String = ""
	if cell == Vector3i.ZERO or gs.is_live_pocket(Vector2i(cell.x, cell.z)):
		bad = "No plain road cell to test"
	else:
		var out: String = gs.dig(cell)
		if out != BiomeData.ROAD_TEXT:
			bad = "Digging a road cell through the game said '%s'" % out
	gs.free()
	return bad


func test_the_host_refuses_a_road_dig_and_a_road_wall() -> String:
	var gs: Node = _state()
	var commands: Node = load("res://scripts/autoload/FarmCommands.gd").new()
	commands.state = gs
	var cell: Vector3i = _plain_road_cell()
	var bad: String = ""
	var dug: Variant = commands.execute("player_1", &"dig", [cell])
	if dug != BiomeData.ROAD_TEXT:
		bad = "The host's road dig answered %s" % [dug]
	var wall: Variant = commands.execute("player_1", &"place_stone", [cell, StonePieces.WALL])
	if bad == "" and wall != BiomeData.ROAD_TEXT:
		bad = "The host's road wall answered %s" % [wall]
	commands.free()
	gs.free()
	return bad


func test_an_ore_pocket_on_a_road_digs_once_then_fills() -> String:
	var gs: Node = _state()
	var cell: Vector3i = _plain_road_cell()
	var at := Vector2i(cell.x, cell.z)
	gs.new_pockets.append(at)
	var bad: String = ""
	if gs.dig(cell) != "" or gs.dug.get(at, 0) != 1:
		bad = "The pocket on the road did not dig once"
	elif gs.dig(cell) != BiomeData.ROAD_TEXT:
		bad = "A second dig on the road pocket was not refused"
	elif gs.fill(cell) != "":
		bad = "The road pocket's cell could not be filled"
	gs.free()
	return bad


func test_an_old_save_with_digging_and_stone_on_a_road_loads_and_can_be_put_right() -> String:
	var gs: Node = _state()
	var cells: Array[Vector2i] = []
	for at: Vector2 in _along(&"landing_field"):
		var cell: Vector2i = _cell_at(at)
		# Slice 425: old digging and stone on the coffee truck's way are cleared on a load.
		if CoffeeTruck.on_lane(cell):
			continue
		if Terrain.can_dig(cell) and BiomeData.is_road_cell(cell) and not BiomeMarkers.is_blocked_cell(cell) and not HillDressing.is_at_rock(cell) and not cells.has(cell):
			cells.append(cell)
		if cells.size() == 5:
			break
	if cells.size() < 5:
		gs.free()
		return "Only %d road cells found" % cells.size()
	gs.dug[cells[0]] = 1
	gs.stone_pieces[cells[4]] = StonePieces.WALL
	gs.stone = 0
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var other: Node = _state()
	var bad: String = other.farm_from_dict(data)
	if bad == "" and (not other.dug.has(cells[0]) or not other.stone_pieces.has(cells[4])):
		bad = "The old digging or stone on the road did not load"
	if bad == "" and other.fill(Vector3i(cells[0].x, 0, cells[0].y)) != "":
		bad = "An old dug road cell could not be filled"
	if bad == "" and other.place_stone(Vector3i(cells[4].x, 0, cells[4].y), StonePieces.TAKE_UP) != "":
		bad = "An old stone piece on the road could not be taken up"
	other.free()
	gs.free()
	return bad


func test_the_protocol_is_38() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "The protocol is %d, not %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]
