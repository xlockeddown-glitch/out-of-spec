extends RefCounted
## The field's soil (slice 631): tilled cells have rows of ridges and furrows in the mesh and untilled ones are packed.
## The look changes no rule: a cell's item, place, height and outer size stay as they were.

const SHADER: String = "res://assets/shaders/ground.gdshader"
const TILES: String = "res://assets/voxels/soil_tiles.tres"
## The least height from a ridge down to the furrow beside it, and how far apart two cells' rows may end at their border, m.
const LEAST_FURROW_M: float = 0.06
const SEAM_M: float = 0.001
const CROP_GAP_M: float = 0.02
## The field may be drawn in this many batches more than before, and with this many triangles, all 64 cells tilled.
## Measured in the game at 52,704 here: 29,000 triangles more than before, of the 40,000 allowed. The room left here is
## small enough that the limit holds even when each new triangle is drawn again for the shadows.
const MORE_DRAWS: int = 5
const TRIANGLES: int = 56000
const SCENE: String = "res://scenes/main_farm.tscn"
## The plot in the farm scene, written down here: 8 cells of 2 m each way with the world's middle in its middle.
const CELLS: int = 8
const CELL_M: float = 2.0
const FIRST_CELL: int = -4
const EDGE_M: float = 8.0
## The GridMap draws each of the two tiles once for each of its blocks of 8 by 8 cells: four blocks, before and now.
const TILE_DRAWS: int = 8
## Where a tilled cell meets one that isn't, the two edges have their points at other places along one line, and the soil's
## slow waves pass between them: 0.8 mm at most as it is.
const DRAWN_STEP_M: float = 0.0015
## The soil's sides at the plot's edge end this far under the land there at most: 13.5 mm as it is.
const RIM_M: float = 0.015


## Engine errors told while it listens.
class Errors extends Logger:
	var told: PackedStringArray = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		told.append(rationale if rationale != "" else code)


## ground.gdshader's vertex step for the field's tiles, worked out here with the numbers that stand in the shader, the
## uniforms that the tiles' materials have and the picture that the shader reads. Headless Godot draws nothing.
## What it can't see: a change of the steps' order that leaves each line as it is, what a graphics card rounds, the
## colors and the light. A line that reads differently ends up in `lost`, and then this has to be read against it.
class DrawnSoil:
	const LINES: Dictionary[String, String] = {
		"plot": "const float FIELD_M = #;",
		"field_cell": "field_cell = floor(middle / #);",
		"stretch": "VERTEX.xz *= # / #;",
		"deepest": "if (low < #) {",
		"sunk": "float sunk = # * value_noise(at * #);",
		"margin": "float margin = tilled_margin(at, field_cell) - # * value_noise(at * # + #);",
		"worked": "float worked = smoothstep(#, #, margin);",
		"ridge": "ridge = worked * clamp(1.0 - low / furrow_m, 0.0, 1.0);",
		"low": "low = mix(packed_m, low, worked) + # * ridge * value_noise(vec2(at.x * #, floor(at.y * # + #) * #));",
		"bend": "VERTEX.z += # * (value_noise(vec2(at.x * #, at.y * #) + #) - 0.5) * worked;",
		"off": "vec2 off = # - abs(at - middle);",
		"inner": "float inner = smoothstep(#, #, min(off.x, off.y));",
		"swell": "float swell = value_noise(at * # + #);",
		"swollen": "low += inner * (packed_swell_m - # * swell);",
		"height": "VERTEX.y = soil_top - low - sunk;",
		"here": "ivec2 here = ivec2(cell + # * FIELD_M);",
		"reach": "float near = #;",
		"beside": "ivec2 step_to = ivec2(i % 3, i / 3) - 1;",
		"on_plot": "bool on_plot = all(greaterThanEqual(next, ivec2(0))) && all(lessThan(next, ivec2(int(FIELD_M))));",
		"other": "bool other = on_plot && texelFetch(tilled_cells, next, 0).r > 0.5;",
		"away": "vec2 off = abs(at - # * (cell + vec2(step_to)) - #) - #;",
		"near": "near = min(near, length(max(off, vec2(0.0))));",
		"signed": "return worked ? near : -near;",
		"let_down": "vec2 inside = FIELD_M - abs((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz);",
		"down": "VERTEX.y -= under_field_m * clamp(min(inside.x, inside.y), #, #);",
	}
	## The numbers in each line, by its name, and the lines that aren't in the shader once.
	var n: Dictionary[String, PackedFloat64Array] = {}
	var lost: PackedStringArray = []
	var picture: Image
	var _materials: Array[ShaderMaterial] = []

	func _init(grid: FarmGrid) -> void:
		var text: String = FileAccess.get_file_as_string(SHADER)
		for name: String in LINES:
			var pattern: String = ""
			for letter: String in LINES[name]:
				pattern += "(-?[0-9.]+)" if letter == "#" else (letter if letter.is_valid_identifier() or letter.is_valid_int() or letter == " " else "\\" + letter)
			var found: Array[RegExMatch] = RegEx.create_from_string(pattern).search_all(text)
			if found.size() != 1:
				lost.append(name)
				continue
			n[name] = PackedFloat64Array()
			for i: int in range(1, found[0].get_group_count() + 1):
				n[name].append(found[0].get_string(i).to_float())
		picture = grid._soil._picture
		for id: int in [FarmGrid.Tile.SOIL_UNTILLED, FarmGrid.Tile.SOIL_TILLED]:
			_materials.append(grid.mesh_library.get_item_mesh(id).surface_get_material(0) as ShaderMaterial)

	static func _hash(x: int, y: int) -> float:
		var h: int = ((x & 0xffffffff) * 0x8da6b343 + (y & 0xffffffff) * 0xd8163841) & 0xffffffff
		h = ((h ^ (h >> 16)) * 0x7feb352d) & 0xffffffff
		h = ((h ^ (h >> 15)) * 0x846ca68b) & 0xffffffff
		return float(h ^ (h >> 16)) / 4294967296.0

	static func _noise(p: Vector2) -> float:
		var x: int = floori(p.x)
		var y: int = floori(p.y)
		var along: float = smoothstep(0.0, 1.0, p.x - x)
		return lerpf(lerpf(_hash(x, y), _hash(x + 1, y), along), lerpf(_hash(x, y + 1), _hash(x + 1, y + 1), along), smoothstep(0.0, 1.0, p.y - y))

	func _is_tilled(pixel: Vector2i) -> bool:
		return picture.get_pixelv(pixel).r > 0.5

	func margin(at: Vector2, cell: Vector2) -> float:
		var wide: int = int(n["plot"][0])
		var here := Vector2i(cell + Vector2.ONE * n["here"][0] * n["plot"][0])
		var worked: bool = _is_tilled(here.clampi(0, wide - 1))
		var near: float = n["reach"][0]
		for i: int in 9:
			var next: Vector2i = here + Vector2i(i % 3, i / 3) - Vector2i.ONE
			var other: bool = Rect2i(0, 0, wide, wide).has_point(next) and _is_tilled(next)
			if other != worked:
				var off: Vector2 = (at - n["away"][0] * (cell + Vector2(next - here)) - Vector2.ONE * n["away"][1]).abs() - Vector2.ONE * n["away"][2]
				near = minf(near, off.max(Vector2.ZERO).length())
		return near if worked else -near

	## Where a point of a tile's mesh is drawn, for a tile whose middle stands at `middle`.
	func point(tilled: bool, vertex: Vector3, middle: Vector2) -> Vector3:
		var material: ShaderMaterial = _materials[1 if tilled else 0]
		var top: float = material.get_shader_parameter("soil_top")
		var packed: float = material.get_shader_parameter("packed_m")
		var cell: Vector2 = (middle / n["field_cell"][0]).floor()
		var out := Vector2(vertex.x, vertex.z) * n["stretch"][0] / n["stretch"][1]
		var at: Vector2 = middle + out
		var low: float = top - vertex.y
		if low >= n["deepest"][0]:
			return Vector3(at.x, vertex.y, at.y)
		var sunk: float = n["sunk"][0] * _noise(at * n["sunk"][1])
		if tilled:
			var worked: float = smoothstep(n["worked"][0], n["worked"][1], margin(at, cell) - n["margin"][0] * _noise(at * n["margin"][1] + Vector2.ONE * n["margin"][2]))
			var ridge: float = worked * clampf(1.0 - low / float(material.get_shader_parameter("furrow_m")), 0.0, 1.0)
			var l: PackedFloat64Array = n["low"]
			low = lerpf(packed, low, worked) + l[0] * ridge * _noise(Vector2(at.x * l[1], floorf(at.y * l[2] + l[3]) * l[4]))
			var b: PackedFloat64Array = n["bend"]
			out.y += b[0] * (_noise(Vector2(at.x * b[1], at.y * b[2]) + Vector2.ONE * b[3]) - 0.5) * worked
		else:
			var off: Vector2 = Vector2.ONE * n["off"][0] - out.abs()
			var inner: float = smoothstep(n["inner"][0], n["inner"][1], minf(off.x, off.y))
			low += inner * (float(material.get_shader_parameter("packed_swell_m")) - n["swollen"][0] * _noise(at * n["swell"][0] + Vector2.ONE * n["swell"][1]))
		return Vector3(middle.x + out.x, top - low - sunk, middle.y + out.y)

	## How far the land is let down at a point of its mesh.
	func land_down(at: Vector2, under: float) -> float:
		return under * clampf(n["plot"][0] - maxf(absf(at.x), absf(at.y)), n["down"][0], n["down"][1])


## A script that is `path` with some calls to the engine in `functions` sent to `more` instead. The functions run as they
## stand in the file. Headless Godot keeps no batch's places and no later change of a texture, so a test must hear of them here.
func _noting(path: String, functions: PackedStringArray, instead: Dictionary[String, String], more: String) -> GDScript:
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).replace("\r", "").split("\n")
	var body: String = ""
	for name: String in functions:
		var inside: bool = false
		for line: String in lines:
			if line.begins_with("func %s(" % name):
				inside = true
			elif inside and line != "" and not line.begins_with("\t"):
				break
			if inside:
				body += line + "\n"
	for call: String in instead:
		if body.count(call) != 1:
			return null
		body = body.replace(call, instead[call])
	var script := GDScript.new()
	script.source_code = "extends \"%s\"\n%s\n%s" % [path, more, body]
	return script if script.reload() == OK else null


## The field where the farm scene has it, with a soil that tells in `lain` each clod's place, in `painted` its color and in
## `shown` what the texture was given last. Null if the code no longer reads as _noting() needs it.
func _noted_grid() -> FarmGrid:
	var soil: GDScript = _noting("res://scripts/world/field_soil.gd", ["lay_clods", "show_cells"], {
		"clods.multimesh.set_instance_transform(": "_lay(", "clods.multimesh.set_instance_color(": "_paint(", "texture.update(": "_show("}, """
var lain: Dictionary[int, Transform3D] = {}
var painted: Dictionary[int, Color] = {}
var shown: Image
func _lay(i: int, at: Transform3D) -> void:
	lain[i] = at
	clods.multimesh.set_instance_transform(i, at)
func _paint(i: int, color: Color) -> void:
	painted[i] = color
	clods.multimesh.set_instance_color(i, color)
func _show(picture: Image) -> void:
	shown = picture.duplicate()
	texture.update(picture)
""")
	var field: GDScript = _noting("res://scripts/world/farm_grid.gd", ["_cute_border"], {
		"batch.set_instance_transform(": "_stand(", "batch.set_instance_color(": "_tint("}, """
var stands_at: Dictionary[int, Transform3D] = {}
var tints: Dictionary[int, Color] = {}
func _stand(i: int, at: Transform3D) -> void:
	stands_at[i] = at
func _tint(i: int, color: Color) -> void:
	tints[i] = color
""")
	if soil == null or field == null:
		return null
	var grid := field.new() as FarmGrid
	grid.cell_size = Vector3(2.0, 0.2, 2.0)
	grid.mesh_library_override = load(TILES) as MeshLibrary
	grid.position = Vector3(0.0, -0.05, 0.0)
	grid._soil = soil.new() as FieldSoil
	(Engine.get_main_loop() as SceneTree).root.add_child(grid)
	return grid


## What is wrong with the picture that both tiles' materials read, or "". `tilled` are the only cells it may show.
func _picture_problem(grid: FarmGrid, tilled: Array[Vector3i]) -> String:
	for id: int in [FarmGrid.Tile.SOIL_UNTILLED, FarmGrid.Tile.SOIL_TILLED]:
		var material := grid.mesh_library.get_item_mesh(id).surface_get_material(0) as ShaderMaterial
		if material.get_shader_parameter("tilled_cells") != grid._soil.texture:
			return "tile %d doesn't read the soil's own texture" % id
	# Headless Godot keeps the picture that a texture was made with, so there the last one given counts, if any was.
	var given: Image = grid._soil.get("shown") if DisplayServer.get_name() == "headless" else null
	if given == null:
		given = grid._soil.texture.get_image()
	if given.get_size() != Vector2i(CELLS, CELLS) or Vector2i(grid._soil.texture.get_size()) != Vector2i(CELLS, CELLS):
		return "the texture is %s" % given.get_size()
	for x: int in CELLS:
		for z: int in CELLS:
			var cell := Vector3i(x + FIRST_CELL, 0, z + FIRST_CELL)
			if (given.get_pixel(x, z).r > 0.5) != tilled.has(cell) or (grid.get_cell_item(cell) == FarmGrid.Tile.SOIL_TILLED) != tilled.has(cell):
				return "cell %s is %s in the texture and item %d in the grid" % [cell, given.get_pixel(x, z).r, grid.get_cell_item(cell)]
	return ""


func _grid() -> FarmGrid:
	var grid := FarmGrid.new()
	# The size it has in the farm scene.
	grid.cell_size = Vector3(2.0, 0.2, 2.0)
	grid.mesh_library_override = load(TILES) as MeshLibrary
	(Engine.get_main_loop() as SceneTree).root.add_child(grid)
	return grid


## The heights over the tile's top, by place: the points of the tile's upper side.
func _top_points(mesh: Mesh) -> Dictionary[Vector2, float]:
	var out: Dictionary[Vector2, float] = {}
	var box: AABB = mesh.get_aabb()
	for point: Vector3 in PackedVector3Array(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]):
		if point.y > box.position.y + 0.01:
			out[Vector2(snappedf(point.x, 0.0001), snappedf(point.z, 0.0001))] = point.y - box.end.y
	return out


## The heights along z through the cell at `x`, in order.
func _line(points: Dictionary[Vector2, float], x: float) -> Array[float]:
	var at: Array[float] = []
	for point: Vector2 in points:
		if absf(point.x - x) < 0.001:
			at.append(point.y)
	at.sort()
	var out: Array[float] = []
	for z: float in at:
		out.append(points[Vector2(snappedf(x, 0.0001), z)])
	return out


## Ridges that stand at least `deep` over the lowest places on both their sides.
func _ridges(line: Array[float], deep: float) -> int:
	var found: int = 0
	var low: float = line[0]
	var high: float = -INF
	for y: float in line:
		if high == -INF:
			low = minf(low, y)
			if y >= low + deep:
				high = y
		else:
			high = maxf(high, y)
			if y <= high - deep:
				found += 1
				low = y
				high = -INF
	return found


func _triangles(mesh: Mesh) -> int:
	var count: int = 0
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var faces: Variant = arrays[Mesh.ARRAY_INDEX]
		count += (faces as PackedInt32Array).size() / 3 if faces != null else PackedVector3Array(arrays[Mesh.ARRAY_VERTEX]).size() / 3
	return count


func _number(name: String) -> float:
	var found: RegExMatch = RegEx.create_from_string("uniform float %s = ([0-9.]+);" % name).search(FileAccess.get_file_as_string(SHADER))
	return found.get_string(1).to_float() if found != null else NAN


## Packed soil as the shader draws it at its lowest: the mesh swells up to the tile's old top, and is worn down again.
func _worn_points(mesh: Mesh) -> Dictionary[Vector2, float]:
	var points: Dictionary[Vector2, float] = _top_points(mesh)
	if not FileAccess.get_file_as_string(SHADER).contains("low += inner * (packed_swell_m - 0.020 * swell);"):
		return points
	var half: float = mesh.get_aabb().end.x
	for point: Vector2 in points:
		points[point] -= FieldSoil.PACKED_M * smoothstep(0.0, 0.5, 1.0 - maxf(absf(point.x), absf(point.y)) / half)
	return points


func test_tilled_soil_has_rows_and_packed_soil_has_none() -> String:
	var grid := _grid()
	var tilled: Dictionary[Vector2, float] = _top_points(grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_TILLED))
	var packed: Dictionary[Vector2, float] = _worn_points(grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_UNTILLED))
	grid.free()
	var rows: Dictionary[float, int] = {}
	for point: Vector2 in tilled:
		if not rows.has(point.x):
			rows[point.x] = _ridges(_line(tilled, point.x), LEAST_FURROW_M - (FieldSoil.RIDGE_DIP_M if absf(point.x) > 0.8 else 0.0))
	for x: float in rows:
		if rows[x] != FieldSoil.ROWS:
			return "The tilled tile has %d rows at x %.2f, not %d" % [rows[x], x, FieldSoil.ROWS]
	for point: Vector2 in packed:
		if _ridges(_line(packed, point.x), 0.02) != 0:
			return "Packed soil has rows at x %.2f" % point.x
	return "" if rows.size() >= 4 else "The tilled tile has points at only %d places along a row" % rows.size()


func test_neighbors_meet_without_a_step() -> String:
	var grid := _grid()
	var problem: String = ""
	for id: int in [FarmGrid.Tile.SOIL_UNTILLED, FarmGrid.Tile.SOIL_TILLED]:
		var mesh: Mesh = grid.mesh_library.get_item_mesh(id)
		var points: Dictionary[Vector2, float] = _top_points(mesh)
		var half: float = mesh.get_aabb().end.x
		var met: int = 0
		for point: Vector2 in points:
			for over: Vector2 in [Vector2(-point.x, point.y), Vector2(point.x, -point.y)]:
				var on_border: bool = absf(absf(point.x) - half) < 0.001 if over.x != point.x else absf(absf(point.y) - half) < 0.001
				if not on_border:
					continue
				met += 1
				if not points.has(over) or absf(points[over] - points[point]) > SEAM_M:
					problem = "Tile %d ends at %s in another height than its neighbor begins" % [id, point]
		if met < 16:
			problem = "Tile %d has only %d points on its borders" % [id, met]
		var normals: Dictionary[Vector2, Vector3] = {}
		var arrays: Array = mesh.surface_get_arrays(0)
		for i: int in points.size():
			var at: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
			normals[Vector2(snappedf(at.x, 0.0001), snappedf(at.z, 0.0001))] = arrays[Mesh.ARRAY_NORMAL][i]
		for point: Vector2 in points:
			if absf(absf(point.x) - half) < 0.001 and normals[point].distance_to(normals[Vector2(-point.x, point.y)]) > 0.01:
				problem = "The light breaks at the border of tile %d at %s" % [id, point]
	grid.free()
	return problem


## The points of a tile's upper side as drawn, relative to the cells' top.
func _drawn_points(soil: DrawnSoil, mesh: Mesh, tilled: bool, middle: Vector2) -> PackedVector3Array:
	var out := PackedVector3Array()
	var box: AABB = mesh.get_aabb()
	for vertex: Vector3 in PackedVector3Array(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]):
		if vertex.y > box.position.y + 0.01:
			out.append(soil.point(tilled, vertex, middle) - Vector3(0.0, box.end.y, 0.0))
	return out


## The drawn edge of a cell that lies on the line x = `at` (or z = `at`): (along, height), in order.
func _drawn_edge(points: PackedVector3Array, on_x: bool, at: float) -> PackedVector2Array:
	var out: Array[Vector2] = []
	for point: Vector3 in points:
		if absf((point.x if on_x else point.z) - at) < 0.0005:
			out.append(Vector2(point.z if on_x else point.x, point.y))
	out.sort()
	return PackedVector2Array(out)


## The edge of a tilled cell toward `side` of z, where the rows were bent off its line: the outermost point of each line
## along z, with its height or, for `across`, its z.
func _bent_edge(points: PackedVector3Array, side: float, across: bool) -> PackedVector2Array:
	var nearest: Dictionary[float, Vector3] = {}
	for point: Vector3 in points:
		var x: float = snappedf(point.x, 0.001)
		if not nearest.has(x) or point.z * side > nearest[x].z * side:
			nearest[x] = point
	var out: Array[Vector2] = []
	for x: float in nearest:
		out.append(Vector2(x, nearest[x].z if across else nearest[x].y))
	out.sort()
	return PackedVector2Array(out)


## The greatest height between two edges, each a line through its points, at the points of either.
func _greatest_step(one: PackedVector2Array, two: PackedVector2Array) -> float:
	var most: float = 0.0
	for pair: Array in [[one, two], [two, one]]:
		var line: PackedVector2Array = pair[1]
		for point: Vector2 in pair[0] as PackedVector2Array:
			for i: int in line.size() - 1:
				if point.x >= line[i].x - 0.0005 and point.x <= line[i + 1].x + 0.0005:
					most = maxf(most, absf(lerpf(line[i].y, line[i + 1].y, inverse_lerp(line[i].x, line[i + 1].x, point.x)) - point.y))
	return most


## All 16 ways to till the four cells round a corner: along each of the four borders that meet there both cells' soil
## is drawn to the same line and height. See DrawnSoil for what this can't see.
func test_tilled_and_untilled_soil_meet_as_drawn() -> String:
	var saved: Dictionary = GameState.tilled_cells.duplicate()
	GameState.tilled_cells = {}
	var grid := _grid()
	var soil := DrawnSoil.new(grid)
	var problem: String = "" if soil.lost.is_empty() else "The shader's lines read differently: %s" % ", ".join(soil.lost)
	var meshes: Array[Mesh] = [grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_UNTILLED), grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_TILLED)]
	var around: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(3, -3)] if problem == "" else []:
		for way: int in 16:
			var drawn: Array[PackedVector3Array] = []
			for i: int in 4:
				grid._soil.mark(Vector3i(corner.x + around[i].x, 0, corner.y + around[i].y), (way >> i) & 1 == 1)
			for i: int in 4:
				var tilled: bool = (way >> i) & 1 == 1
				drawn.append(_drawn_points(soil, meshes[1 if tilled else 0], tilled, Vector2(corner + around[i]) * CELL_M + Vector2.ONE))
			# The two cells beside each other, and whether their border runs along z.
			for pair: Array in [[0, 1, true], [2, 3, true], [0, 2, false], [1, 3, false]]:
				var on_x: bool = pair[2]
				var line_m: float = (corner.x if on_x else corner.y) * CELL_M
				var one: PackedVector2Array = _drawn_edge(drawn[pair[0]], on_x, line_m)
				var two: PackedVector2Array = _drawn_edge(drawn[pair[1]], on_x, line_m)
				var both: bool = ((way >> int(pair[0])) & (way >> int(pair[1])) & 1) == 1
				if both and not on_x:
					# The rows bend a little across the border of two tilled cells, the same in both.
					one = _bent_edge(drawn[pair[0]], 1.0, false)
					two = _bent_edge(drawn[pair[1]], -1.0, false)
					if _greatest_step(_bent_edge(drawn[pair[0]], 1.0, true), _bent_edge(drawn[pair[1]], -1.0, true)) > 0.0005:
						problem = "Cells %s and %s at %s, tilled as %d: the rows bend apart" % [around[pair[0]], around[pair[1]], corner, way]
				if one.size() < 6 or two.size() < 6 or absf(one[0].x - two[0].x) > 0.0005 or absf(one[-1].x - two[-1].x) > 0.0005 or absf(one[-1].x - one[0].x - CELL_M) > (0.11 if both else 0.0005):
					problem = "Cells %s and %s at %s, tilled as %d: their edges aren't one line" % [around[pair[0]], around[pair[1]], corner, way]
				elif _greatest_step(one, two) > DRAWN_STEP_M:
					problem = "Cells %s and %s at %s, tilled as %d: a step of %.4f m" % [around[pair[0]], around[pair[1]], corner, way, _greatest_step(one, two)]
	grid.free()
	GameState.tilled_cells = saved
	return problem


## Marking what isn't a cell of the plot changes nothing and tells no error.
func test_marking_off_the_plot_changes_nothing() -> String:
	var soil := FieldSoil.new()
	soil.mark(Vector3i(2, 0, 3), true)
	var before: PackedByteArray = soil._picture.get_data()
	var log := Errors.new()
	OS.add_logger(log)
	for cell: Vector3i in [Vector3i(4, 0, 0), Vector3i(-5, 0, 0), Vector3i(0, 0, 4), Vector3i(0, 0, -5), Vector3i(6, 0, 0), Vector3i(-7, 0, 0), Vector3i(0, 0, 6), Vector3i(0, 0, -7), Vector3i(50, 0, 50), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
		soil.mark(cell, true)
	soil.mark(Vector3i(2, 1, 3), false)
	soil.show_cells()
	OS.remove_logger(log)
	if not log.told.is_empty():
		return "Marking a cell off the plot tells: %s" % log.told[0]
	return "" if soil._picture.get_data() == before and before.count(255) == 1 else "Marking a cell off the plot changed the picture"


## Through the ways that the game goes: tilling, a loaded farm, a new farm and what a host sends to a guest. After a load
## and for a new farm the scene opens again, so a new grid is built.
func test_the_texture_follows_the_farm() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var problem: String = await _follow_the_farm()
	return problem + SaveGame.restore(held)


func _follow_the_farm() -> String:
	var mine := Vector3i(-4, 0, 3)
	var hosts := Vector3i(3, 0, -3)
	GameState.new_farm()
	var grid: FarmGrid = _noted_grid()
	if grid == null:
		return "The code reads differently from what _noted_grid() needs"
	var why: String = _picture_problem(grid, [])
	if why == "" and await grid.till_cell(mine) != FarmGrid.TillResult.TILLED:
		why = "it can't be tilled"
	if why == "":
		why = _picture_problem(grid, [mine])
	if why != "":
		grid.free()
		return "After tilling: " + why
	var farm: Dictionary = SaveGame.snapshot().duplicate(true)
	# The host tills one more. This machine is then its guest, as it was before that.
	GameState.tilled_cells[hosts] = true
	var sent: PackedByteArray = FarmSync.capture()
	GameState.tilled_cells.erase(hosts)
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	why = FarmSync.update(sent)
	FarmCommands.guest = was_guest
	if why == "":
		why = _picture_problem(grid, [mine, hosts])
	grid.free()
	if why != "":
		return "After a cell came from the host: " + why
	GameState.new_farm()
	grid = _noted_grid()
	why = _picture_problem(grid, [])
	grid.free()
	if why != "":
		return "In a new farm: " + why
	why = SaveGame.restore(farm)
	grid = _noted_grid()
	if why == "":
		why = _picture_problem(grid, [mine])
	grid.free()
	return "" if why == "" else "After a load: " + why


func test_nothing_leaves_the_old_outer_size_and_crops_stand_on_the_soil() -> String:
	var source := load(TILES) as MeshLibrary
	var grid := _grid()
	var problem: String = ""
	for id: int in [FarmGrid.Tile.SOIL_UNTILLED, FarmGrid.Tile.SOIL_TILLED]:
		var old: AABB = source.get_item_mesh_transform(id) * source.get_item_mesh(id).get_aabb()
		var now: AABB = grid.mesh_library.get_item_mesh_transform(id) * grid.mesh_library.get_item_mesh(id).get_aabb()
		if now.end.y > old.end.y - CuteLook.SOIL_DROP_M + 0.0001 or now.position.y < old.position.y - CuteLook.SOIL_DROP_M - 0.0001:
			problem = "Tile %d now goes from %.3f to %.3f m" % [id, now.position.y, now.end.y]
		if absf(now.size.y - old.size.y) > 0.0001:
			problem = "Tile %d is %.3f m high, not %.3f" % [id, now.size.y, old.size.y]
		if now.size.x > 1.9881 or now.size.z > 1.9881:
			problem = "Tile %d is %s wide" % [id, now.size]
	var cell := Vector3i(1, 0, 1)
	var saved: Dictionary = GameState.plantings.duplicate()
	GameState.plantings[cell] = {"crop_id": "dust_turnip", "planted_day": 1, "planted_at": 1.0, "days_grown": 0, "setpoint": 0.3, "out_of_band_days": 0, "out_today": false, "advance": 0}
	grid.refresh_crops()
	var foot: float = (grid._crop_models[cell] as Node3D).position.y
	GameState.plantings = saved
	var tile: Mesh = grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_TILLED)
	var top: float = (grid.mesh_library.get_item_mesh_transform(FarmGrid.Tile.SOIL_TILLED) * tile.get_aabb()).end.y + grid.map_to_local(cell).y
	# The shader lets the soil down by up to these two for its unevenness.
	var text: String = FileAccess.get_file_as_string(SHADER)
	var sunk: float = 0.0
	for pattern: String in ["float sunk = ([0-9.]+) \\*", "low = mix\\(packed_m, low, worked\\) \\+ ([0-9.]+) \\*"]:
		var found: RegExMatch = RegEx.create_from_string(pattern).search(text)
		sunk += found.get_string(1).to_float() if found != null else 1.0
	var soil: float = top + FieldSoil.height_at(true, 0.0, 0.0)
	if absf(foot - soil) > 0.001 or foot - (soil - sunk) > CROP_GAP_M:
		problem = "A crop's foot is at %.3f and the soil under it at %.3f, down to %.3f" % [foot, soil, soil - sunk]
	for i: int in grid._soil.clods.multimesh.instance_count if DisplayServer.get_name() != "headless" else 0:
		if grid._soil.clods.multimesh.get_instance_transform(i).origin.y > top:
			problem = "Clod %d lies over the soil" % i
	grid.free()
	return problem


func test_tilled_soil_is_darker_than_packed_soil() -> String:
	var text: String = FileAccess.get_file_as_string(SHADER)
	var swatches: Dictionary[String, Color] = {}
	for name: String in ["soil_brown", "soil_rust", "soil_tilled"]:
		var found: RegExMatch = RegEx.create_from_string("uniform vec4 %s : source_color = vec4\\(([0-9.]+), ([0-9.]+), ([0-9.]+)" % name).search(text)
		if found == null:
			return "No swatch %s" % name
		swatches[name] = Color(found.get_string(1).to_float(), found.get_string(2).to_float(), found.get_string(3).to_float()).srgb_to_linear()
	var shades: RegExMatch = RegEx.create_from_string("return soil \\* mix\\(vec3\\(([0-9.]+), ([0-9.]+), ([0-9.]+)\\), vec3\\(([0-9.]+), ([0-9.]+), ([0-9.]+)\\), dry\\)").search(text)
	if shades == null:
		return "Turned soil has no moist furrow and dry ridge"
	var soil: Color = swatches["soil_tilled"].lerp(swatches["soil_brown"], 0.2)
	var light: Array[float] = []
	for first: int in [1, 4]:
		light.append(Color(soil.r * shades.get_string(first).to_float(), soil.g * shades.get_string(first + 1).to_float(), soil.b * shades.get_string(first + 2).to_float()).get_luminance())
	# The darker of the two colors that packed soil goes between.
	var packed: float = minf(swatches["soil_brown"].get_luminance(), swatches["soil_rust"].get_luminance())
	if light[0] > 0.45 * packed:
		return "A furrow has %.2f of the light of packed soil" % (light[0] / packed)
	if (light[0] + light[1]) * 0.5 > 0.75 * packed:
		return "Tilled soil has %.2f of the light of packed soil" % ((light[0] + light[1]) * 0.5 / packed)
	if light[1] < 1.6 * light[0]:
		return "A ridge has only %.2f times the light of its furrow" % (light[1] / light[0])
	return ""


## The old line was a gap down to the tile's foot between two rounded edges. In pictures from the game's camera by day
## the soil on a border was 24 % darker than the soil beside it, and is 9 % darker now.
func test_the_border_between_cells_is_weaker_than_it_was_but_there() -> String:
	var grid := _grid()
	var points: Dictionary[Vector2, float] = _worn_points(grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_UNTILLED))
	var mesh: Mesh = grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_UNTILLED)
	var old: Mesh = CuteLook.box_mesh(mesh.get_aabb().size, 0.07)
	grid.free()
	var middle: float = -INF
	var border: float = INF
	for point: Vector2 in points:
		middle = maxf(middle, points[point])
		border = minf(border, points[point])
	var groove: float = middle - border
	if groove < 0.005 or groove > 0.1 * old.get_aabb().size.y:
		return "The worn border is %.3f m deep" % groove
	var steep: Array[float] = []
	for each: Mesh in [old, mesh]:
		var least: float = 1.0
		for normal: Vector3 in PackedVector3Array(each.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]):
			least = minf(least, maxf(normal.y, 0.0))
		steep.append(rad_to_deg(acos(least)))
	if steep[1] > 0.5 * steep[0]:
		return "The border leans %.0f degrees, the old one %.0f" % [steep[1], steep[0]]
	var hint: float = _number("border_hint")
	if not (hint >= 0.1 and hint <= 0.3):
		return "The border is painted %.2f darker" % hint
	return "" if FileAccess.get_file_as_string(SHADER).contains("ALBEDO *= 1.0 - border_hint * worn_border(at);") else "The border's trace isn't painted"


func test_tilling_a_cell_changes_that_cell_and_no_other() -> String:
	var saved: Dictionary = GameState.tilled_cells.duplicate()
	var source := load(TILES) as MeshLibrary
	var given: Array = [source.get_item_mesh(0), source.get_item_mesh(1), source.get_item_mesh(0).get_aabb(), source.get_item_mesh(1).get_aabb(), source.get_item_mesh_transform(0), source.get_item_mesh_transform(1)]
	GameState.tilled_cells = {}
	GameState.tilled_cells[Vector3i(-4, 0, 3)] = true
	var grid: FarmGrid = _noted_grid()
	if grid == null:
		GameState.tilled_cells = saved
		return "The code reads differently from what _noted_grid() needs"
	var here := Vector3i(3, 0, -2)
	var before: Array = _shown(grid)
	var mesh: Mesh = grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_TILLED)
	var clods: Array[Dictionary] = [grid._soil.get("lain").duplicate(), grid._soil.get("painted").duplicate()]
	var shapes: Array = [grid.mesh_library.get_item_mesh(0).surface_get_arrays(0), grid.mesh_library.get_item_mesh(1).surface_get_arrays(0)]
	var result: int = await grid.till_cell(here)
	var after: Array = _shown(grid)
	var same_mesh: bool = grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_TILLED) == mesh
	var clods_now: Array[Dictionary] = [grid._soil.get("lain").duplicate(), grid._soil.get("painted").duplicate()]
	var same_shapes: bool = shapes == [grid.mesh_library.get_item_mesh(0).surface_get_arrays(0), grid.mesh_library.get_item_mesh(1).surface_get_arrays(0)]
	grid.free()
	GameState.tilled_cells = saved
	# Three clods a cell, the cells row by row: this one is the eighth of the third row.
	if clods[0].size() != 192 or clods[1].size() != 192 or clods_now[0].size() != 192:
		return "%d clods lie on the field" % clods[0].size()
	for i: int in 192:
		var its_own: bool = i >= 69 and i <= 71
		if (clods[0][i] != clods_now[0][i]) != its_own or (clods[1][i] != clods_now[1][i]) != its_own:
			return "Tilling %s: clod %d %s" % [here, i, "stayed as it was" if its_own else "of another cell changed"]
		var at: Vector3 = clods_now[0][i].origin
		if its_own and (at.x < 6.0 or at.x > 8.0 or at.z < -4.0 or at.z > -2.0):
			return "Clod %d of %s lies at %s" % [i, here, at]
	if not same_shapes:
		return "Tilling a cell changed a tile's mesh"
	var changed: Array[Vector3i] = []
	for i: int in before.size():
		if before[i] != after[i]:
			changed.append(before[i][0])
	if result != FarmGrid.TillResult.TILLED or changed != [here]:
		return "Tilling %s gave %d and changed %s" % [here, result, changed]
	for state: Array in after:
		var tilled: bool = state[0] == here or state[0] == Vector3i(-4, 0, 3)
		if state[1] != (FarmGrid.Tile.SOIL_TILLED if tilled else FarmGrid.Tile.SOIL_UNTILLED) or state[2] != tilled:
			return "Cell %s shows %s" % [state[0], state]
	if not same_mesh:
		return "Tilling a cell built a new mesh"
	if given != [source.get_item_mesh(0), source.get_item_mesh(1), source.get_item_mesh(0).get_aabb(), source.get_item_mesh(1).get_aabb(), source.get_item_mesh_transform(0), source.get_item_mesh_transform(1)]:
		return "The library that was given to the grid has changed"
	return ""


## Each cell of the plot, its item and whether the shader is told that it is tilled.
func _shown(grid: FarmGrid) -> Array:
	var out: Array = []
	for x: int in range(GameState.FIELD.position.x, GameState.FIELD.end.x):
		for z: int in range(GameState.FIELD.position.y, GameState.FIELD.end.y):
			var cell := Vector3i(x, 0, z)
			out.append([cell, grid.get_cell_item(cell), grid._soil.is_marked(cell)])
	return out


func test_other_ground_keeps_its_settings() -> String:
	var text: String = FileAccess.get_file_as_string(SHADER)
	for line: String in ["uniform bool farm_tile = false;", "uniform float farm_shade = 1.0;", "uniform float under_field_m = 0.0;", "uniform float cute_amount = 0.0;"]:
		if not text.contains(line):
			return "Ground that sets nothing no longer has: %s" % line
	var scene: String = FileAccess.get_file_as_string("res://scenes/main_farm.tscn")
	for name: String in ["farm_tile", "under_field_m", "tilled_cells", "border_hint"]:
		if scene.contains("shader_parameter/%s " % name):
			return "The land's own material sets %s" % name
	var material := ShaderMaterial.new()
	material.shader = load(SHADER) as Shader
	# Only the land that has the field on it is let down there. What is asked for its height isn't.
	for size: int in [16, Terrain.HALF_M]:
		var ground := TerrainGround.new()
		ground.half_m = size
		ground.material = material
		ground._ready()
		var down: Variant = (ground.material as ShaderMaterial).get_shader_parameter("under_field_m")
		var high: float = Terrain.height(Vector2(1.0, 1.0), {})
		ground.free()
		if (down != null) != (size == Terrain.HALF_M) or high != 0.0:
			return "Land of %d m is let down by %s and stands at %.3f m" % [size, down, high]
	return ""


## The numbers that are fixed in the shader are those of the field in the farm scene.
func test_the_shader_has_the_plots_place_and_sizes() -> String:
	var plot: Rect2i = GameState.FIELD
	if plot != Rect2i(FIRST_CELL, FIRST_CELL, CELLS, CELLS):
		return "The plot is %s" % plot
	var scene: String = FileAccess.get_file_as_string(SCENE)
	var node: String = scene.get_slice("[node name=\"SoilGrid\"", 1).get_slice("[node ", 0)
	if not node.contains("\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.05, 0)\n") or not node.contains("\ncell_size = Vector3(2, 0.2, 2)\n"):
		return "The farm scene has the field at another place or in another size"
	if not scene.contains("parent=\"WorldView/WorldViewport/World\"") or node.contains("cell_center"):
		return "The field hangs elsewhere in the farm scene"
	var grid := _grid()
	var soil := DrawnSoil.new(grid)
	var first: Vector3 = grid.map_to_local(Vector3i(plot.position.x, 0, plot.position.y))
	grid.free()
	if not soil.lost.is_empty():
		return "The shader's lines read differently: %s" % ", ".join(soil.lost)
	# FIELD_M is both how many cells the plot has each way and how many meters it reaches from the world's middle.
	if soil.n["plot"][0] != EDGE_M or soil.n["here"][0] * soil.n["plot"][0] != -plot.position.x:
		return "The shader's plot is %s, its first cell %s" % [soil.n["plot"][0], -soil.n["here"][0] * soil.n["plot"][0]]
	if soil.n["field_cell"][0] != CELL_M or soil.n["away"] != PackedFloat64Array([CELL_M, 1.0, 1.0]) or soil.n["off"][0] != 1.0:
		return "The shader's cells aren't %s m" % CELL_M
	if first.x != -7.0 or first.z != -7.0:
		return "The first cell's middle is at %s" % first
	return "" if absf(soil.n["stretch"][0] / soil.n["stretch"][1] * 1.988 - CELL_M) < 0.0001 else "A tile isn't drawn out to its cell's edge"


## The land that carries the rovers is as flat as it was, and the drawn land stays under the soil.
func test_the_land_under_the_field_is_hidden_and_carries_as_before() -> String:
	var ground := TerrainGround.new()
	var source := ShaderMaterial.new()
	source.shader = load(SHADER) as Shader
	ground.half_m = Terrain.HALF_M
	ground.material = source
	ground._ready()
	var under: Variant = (ground.material as ShaderMaterial).get_shader_parameter("under_field_m")
	var shapes: Array[Node] = ground.find_children("*", "CollisionShape3D", true, false)
	var problem: String = ""
	if not under is float or absf(float(under) - 0.17) > 0.0001:
		problem = "The land is let down by %s m, not 0.17" % under
	if shapes.size() != 1 or (shapes[0] as CollisionShape3D).disabled or (shapes[0] as CollisionShape3D).transform != Transform3D.IDENTITY:
		problem = "The land has %d colliders, or it lies elsewhere" % shapes.size()
	else:
		var map := (shapes[0] as CollisionShape3D).shape as HeightMapShape3D
		for x: int in range(-14, 15):
			for z: int in range(-14, 15):
				var high: float = map.map_data[(z + map.map_depth / 2) * map.map_width + x + map.map_width / 2]
				if high != 0.0:
					problem = "The land's collider is %.3f m high at %d, %d" % [high, x, z]
	# The real triangles of the drawn land round the plot, not let down yet.
	var land := PackedVector3Array()
	for chunk: Vector2i in ground._chunks:
		if Rect2i(-32, -32, 48, 48).has_point(chunk):
			land.append_array((ground._chunks[chunk] as MeshInstance3D).mesh.get_faces())
	ground.free()
	if problem != "":
		return problem
	var saved: Dictionary = GameState.tilled_cells
	for all_tilled: bool in [false, true]:
		GameState.tilled_cells = {}
		for x: int in CELLS if all_tilled else 0:
			for z: int in CELLS:
				GameState.tilled_cells[Vector3i(x + FIRST_CELL, 0, z + FIRST_CELL)] = true
		var grid := _grid()
		var why: String = _land_shows(grid, all_tilled, under, land)
		grid.free()
		if why != "":
			problem = why
	GameState.tilled_cells = saved
	return problem


## Two square meters of the land, in two of the plot's corners, are split along the other diagonal, so none of it stays up
## in the furrows. The collider, road_surface.gd and cute_near_look.gd read the usual split. They still agree with the
## drawn land, for these squares are level at 0 and nobody can dig there. The list that all chunks share stays as it was.
func test_only_two_squares_of_the_land_are_split_the_other_way() -> String:
	var side: int = TerrainGround.CHUNK_M + 1
	var usual := PackedInt32Array()
	for x: int in side - 1:
		for z: int in side - 1:
			var here: int = x * side + z
			usual.append_array([here, here + side, here + 1, here + side, here + side + 1, here + 1])
	var ground := TerrainGround.new()
	var source := ShaderMaterial.new()
	source.shader = load(SHADER) as Shader
	ground.material = source
	ground._ready()
	var turned: Array[Vector2i] = []
	for chunk: Vector2i in ground._chunks:
		var faces: PackedInt32Array = (ground._chunks[chunk] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		if faces.size() != usual.size():
			ground.free()
			return "The land at %s has %d corners" % [chunk, faces.size()]
		if faces == usual:
			continue
		for square: int in usual.size() / 6:
			if faces.slice(square * 6, square * 6 + 6) != usual.slice(square * 6, square * 6 + 6):
				turned.append(chunk + Vector2i(square / (side - 1), square % (side - 1)))
	ground.free()
	turned.sort()
	if turned != ([Vector2i(-8, -8), Vector2i(7, 7)] as Array[Vector2i]):
		return "The squares split the other way: %s" % [turned]
	if TerrainGround._faces != usual:
		return "The list of triangles that all chunks share was changed"
	for square: Vector2i in turned:
		for corner: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			var at: Vector2i = square + corner
			if Terrain.natural(at) != 0.0:
				return "The land is %.3f m high at %s" % [Terrain.natural(at), at]
			for x: int in [-1, 0]:
				for z: int in [-1, 0]:
					if Terrain.can_dig(Terrain.cell_at(Vector2(at + Vector2i(x, z)))):
						return "The land at %s can be dug" % at
	return ""


## Where the drawn land would show through or beside the soil, or "".
func _land_shows(grid: FarmGrid, tilled: bool, under: float, land: PackedVector3Array) -> String:
	var soil := DrawnSoil.new(grid)
	if not soil.lost.is_empty():
		return "The shader's lines read differently: %s" % ", ".join(soil.lost)
	# From the plot's edge on out it isn't let down at all, so it closes up to the lip.
	for x: int in range(-14, 15):
		for z: int in range(-14, 15):
			if maxi(absi(x), absi(z)) >= 8 and soil.land_down(Vector2(x, z), under) != 0.0:
				return "The land beside the field is let down at %d, %d" % [x, z]
	var corners := PackedVector3Array()
	for corner: Vector3 in land:
		corners.append(corner - Vector3(0.0, soil.land_down(Vector2(corner.x, corner.z), under), 0.0))
	var drawn := TriangleMesh.new()
	drawn.create_from_faces(corners)
	var id: int = FarmGrid.Tile.SOIL_TILLED if tilled else FarmGrid.Tile.SOIL_UNTILLED
	var mesh: Mesh = grid.mesh_library.get_item_mesh(id)
	var top: float = (grid.mesh_library.get_item_mesh_transform(id) * mesh.get_aabb()).end.y + grid.map_to_local(Vector3i.ZERO).y - 0.05
	for cell: Vector2i in [Vector2i(-4, -4), Vector2i(-4, 3), Vector2i(3, -4), Vector2i(-4, 0), Vector2i(3, -2), Vector2i(1, -4), Vector2i(2, 3), Vector2i(3, 3), Vector2i(-3, 2), Vector2i(0, 0)]:
		for point: Vector3 in _drawn_points(soil, mesh, tilled, Vector2(cell) * CELL_M + Vector2.ONE):
			# A hair inside, for a ray along the triangles' own edges may miss both.
			var hit: Dictionary = drawn.intersect_ray(Vector3(point.x * 0.9999, 5.0, point.z * 0.9997), Vector3.DOWN)
			if hit.is_empty():
				return "There's no land at %.2f, %.2f" % [point.x, point.z]
			var over: float = top + point.y - (hit["position"] as Vector3).y
			var inside_m: float = EDGE_M - maxf(absf(point.x), absf(point.z))
			# At the very edge the land closes over the soil's side by a hair, under the lip.
			if over < (-RIM_M if inside_m < 0.2 else 0.0):
				return "At %.2f, %.2f the soil lies %.3f m over the drawn land (cells tilled: %s)" % [point.x, point.z, over, tilled]
			if inside_m < 0.001 and over > 0.0:
				return "At %.2f, %.2f there's an open side of %.3f m" % [point.x, point.z, over]
	return ""


## The grass and stones round the field, pinned to seed 357 at the smaller edge.
func test_the_grass_and_stones_stand_where_they_stood() -> String:
	var grid: FarmGrid = _noted_grid()
	if grid == null:
		return "The code reads differently from what _noted_grid() needs"
	var stand: Dictionary[int, Transform3D] = grid.get("stands_at")
	var tints: Dictionary[int, Color] = grid.get("tints")
	var border := grid.get_node("FieldBorder") as MultiMeshInstance3D
	var place: Transform3D = border.transform
	var count: int = border.multimesh.instance_count
	grid.free()
	if stand.size() != 244 or tints.size() != 244 or count != 244 or place != Transform3D.IDENTITY:
		return "%d pieces of grass and stone in a batch of %d at %s" % [stand.size(), count, place]
	var pieces: Dictionary[int, Array] = {
		0: [Vector3(-7.862224, 0.163896, -8.42933), Vector3(0.320409, 0.264874, 0.0)],
		49: [Vector3(4.725425, 0.05, -8.983394), Vector3(0.0, 0.161715, 0.0)],
		99: [Vector3(0.967255, 0.05, 9.054008), Vector3(0.0, 0.173914, 0.0)],
		199: [Vector3(9.024998, 0.234794, -2.526479), Vector3(0.0, 0.429753, 0.0)],
		230: [Vector3(8.457372, 0.05, 4.496433), Vector3(0.0, 0.064349, 0.0)],
	}
	for i: int in pieces:
		if stand[i].origin.distance_to(pieces[i][0]) > 0.0005 or stand[i].basis.y.distance_to(pieces[i][1]) > 0.0005:
			return "Piece %d stands at %s" % [i, stand[i]]
	var places := Vector3.ZERO
	var heights := Vector3.ZERO
	var colors := Color(0.0, 0.0, 0.0, 0.0)
	# Each piece counts by its number too, so two that change places are seen.
	var in_order: float = 0.0
	for i: int in 244:
		places += stand[i].origin
		heights += stand[i].basis.y
		colors += tints[i]
		in_order += (i + 1) * (stand[i].origin.x + 2.0 * stand[i].origin.z)
	if places.distance_to(Vector3(108.4209, 35.04179, 181.4)) > 0.01 or heights.distance_to(Vector3(-0.499275, 59.90043, 0.335821)) > 0.01 or absf(in_order - 184418.88) > 1.0:
		return "The pieces together: %s, %s, %.2f" % [places, heights, in_order]
	return "" if Vector3(colors.r, colors.g, colors.b).distance_to(Vector3(43.4367, 75.7771, 21.7381)) < 0.01 else "The pieces' colors together: %s" % colors


## No road runs into a bank of clay: over a road's whole width the lip stays under the land, which is at 0 here.
func test_the_lip_is_flat_where_a_road_crosses() -> String:
	var grid: FarmGrid = _noted_grid()
	if grid == null:
		return "The code reads differently from what _noted_grid() needs"
	var lip := grid.get_node("FieldLip") as MeshInstance3D
	var shape: TriangleMesh = lip.mesh.generate_triangle_mesh()
	var set_off: Vector3 = lip.global_position
	grid.free()
	var met: int = 0
	var highest: float = -INF
	var where := Vector2.ZERO
	for line: Variant in BiomeData.road_lines():
		var points := PackedVector2Array(line)
		# Each road meets the lip through the gate on its side of the yard.
		for i: int in [0, points.size() - 1]:
			var end: Vector2 = points[i]
			if maxf(absf(end.x), absf(end.y)) > BiomeData.PLOT_HALF_M + 2.0:
				continue
			var axis: int = end.abs().max_axis_index()
			for gate: Vector2 in FieldSoil.GATES:
				if gate[axis] == signf(end[axis]) * 9.0:
					end = gate
					break
			met += 1
			var toward: Vector2 = end.direction_to(end.clampf(-EDGE_M, EDGE_M))
			var hits: int = 0
			for x: int in range(-25, 26):
				for z: int in range(-25, 26):
					var at: Vector2 = end + Vector2(x, z) * 0.1
					var on_road: bool = at.distance_to(end) <= 1.5
					# And the way straight on from it to the field's edge, half a meter wide.
					var ahead: bool = Rect2(0.0, -0.25, end.distance_to(end.clampf(-EDGE_M, EDGE_M)), 0.5).has_point(Vector2((at - end).dot(toward), (at - end).dot(toward.orthogonal())))
					if not on_road and not ahead:
						continue
					var hit: Dictionary = shape.intersect_ray(Vector3(at.x, 5.0, at.y) - set_off, Vector3.DOWN)
					if hit.is_empty():
						continue
					hits += 1
					var high: float = (hit["position"] as Vector3).y + set_off.y
					if high > highest:
						highest = high
						where = at
			if hits < 10:
				return "The road at %s meets no lip (%d)" % [end, hits]
	if met != 4:
		return "%d roads meet the field" % met
	return "" if highest <= 0.0 else "The lip is %.3f m high on a road at %s" % [highest, where]


func test_the_field_stays_inside_its_budget() -> String:
	var grid := _grid()
	var tile: Mesh = grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_TILLED)
	var clods: MultiMesh = grid._soil.clods.multimesh
	var lip := grid.get_node("FieldLip") as MeshInstance3D
	var cells: int = GameState.FIELD.get_area()
	var now: int = cells * _triangles(tile) + clods.instance_count * _triangles(clods.mesh) + _triangles(lip.mesh)
	var drawn: int = 0
	# The grid itself: a draw for each surface of each tile in each of its blocks, and four more if it casts a shadow.
	var blocks: Dictionary[Vector2i, bool] = {}
	for cell: Vector3i in grid.get_used_cells():
		blocks[Vector2i(floori(float(cell.x) / grid.cell_octant_size), floori(float(cell.z) / grid.cell_octant_size))] = true
	var surfaces: Array[int] = [clods.mesh.get_surface_count(), lip.mesh.get_surface_count()]
	for id: int in [FarmGrid.Tile.SOIL_UNTILLED, FarmGrid.Tile.SOIL_TILLED]:
		surfaces.append(grid.mesh_library.get_item_mesh(id).get_surface_count())
		var shadow: bool = grid.mesh_library.get_item_mesh_cast_shadow(id) != RenderingServer.SHADOW_CASTING_SETTING_OFF
		drawn += blocks.size() * surfaces[-1] * (5 if shadow else 1)
		if shadow:
			surfaces.append(-1)
	drawn += surfaces[0] - 1 + surfaces[1] - 1 - TILE_DRAWS
	for child: Node in grid.get_children():
		if child is GeometryInstance3D:
			drawn += 1
			if (child as GeometryInstance3D).name != &"FieldBorder" and (child as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				drawn += 4
	var lights: int = grid.find_children("*", "Light3D", true, false).size()
	var named: bool = grid.has_node("FieldBorder")
	grid.free()
	if now > TRIANGLES:
		return "All cells tilled, the field draws %d triangles" % now
	if surfaces != [1, 1, 1, 1]:
		return "The clods, the lip and the two tiles have %s surfaces (-1 is a shadow)" % [surfaces]
	# FieldBorder was there before.
	if drawn - 1 > MORE_DRAWS or lights != 0 or not named:
		return "The field has %d batches more, %d lights, FieldBorder: %s" % [drawn - 1, lights, named]
	return ""
