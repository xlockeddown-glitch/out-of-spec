extends RefCounted
## The field's soil (slice 631): tilled cells have rows of ridges and furrows in the mesh and untilled ones are packed.
## The look changes no rule: a cell's item, place, height and outer size stay as they were.

const SHADER: String = "res://assets/shaders/ground.gdshader"
const TILES: String = "res://assets/voxels/soil_tiles.tres"
## The least height from a ridge down to the furrow beside it, and how far apart two cells' rows may end at their border, m.
const LEAST_FURROW_M: float = 0.06
const SEAM_M: float = 0.001
const CROP_GAP_M: float = 0.02
## The field may be drawn in this many batches more than before, and with this many triangles, all 144 cells tilled.
## Measured in the game at 52,704 here: 29,000 triangles more than before, of the 40,000 allowed. The room left here is
## small enough that the limit holds even when each new triangle is drawn again for the shadows.
const MORE_DRAWS: int = 5
const TRIANGLES: int = 56000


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
	GameState.tilled_cells[Vector3i(-6, 0, 5)] = true
	var grid := _grid()
	var here := Vector3i(3, 0, -2)
	var before: Array = _shown(grid)
	var mesh: Mesh = grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_TILLED)
	var result: int = await grid.till_cell(here)
	var after: Array = _shown(grid)
	var same_mesh: bool = grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_TILLED) == mesh
	grid.free()
	GameState.tilled_cells = saved
	var changed: Array[Vector3i] = []
	for i: int in before.size():
		if before[i] != after[i]:
			changed.append(before[i][0])
	if result != FarmGrid.TillResult.TILLED or changed != [here]:
		return "Tilling %s gave %d and changed %s" % [here, result, changed]
	for state: Array in after:
		var tilled: bool = state[0] == here or state[0] == Vector3i(-6, 0, 5)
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
	for x: int in range(GameState.PLOT.position.x, GameState.PLOT.end.x):
		for z: int in range(GameState.PLOT.position.y, GameState.PLOT.end.y):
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


func test_the_field_stays_inside_its_budget() -> String:
	var grid := _grid()
	var tile: Mesh = grid.mesh_library.get_item_mesh(FarmGrid.Tile.SOIL_TILLED)
	var clods: MultiMesh = grid._soil.clods.multimesh
	var lip := grid.get_node("FieldLip") as MeshInstance3D
	var cells: int = GameState.PLOT.get_area()
	var now: int = cells * _triangles(tile) + clods.instance_count * _triangles(clods.mesh) + _triangles(lip.mesh)
	var drawn: int = 0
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
	# FieldBorder was there before.
	if drawn - 1 > MORE_DRAWS or lights != 0 or not named:
		return "The field has %d batches more, %d lights, FieldBorder: %s" % [drawn - 1, lights, named]
	return ""
