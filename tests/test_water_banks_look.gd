extends RefCounted
## Slice 633: the drawn water and banks of the West River, its lake and the Badlands pond. The
## drawing may wander a little inside the real shore; the water, the solids and the ways over it
## stay what they were.

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
## Written down from the code before the slice: the count and a hash of every corner of the river's
## sheet (its height, how much current and how much of the bed it shows, its color), and the same
## for the blocks that stop a rover in the river and in the pond.
const SHEET_CORNERS: int = 4967
const SHEET_HASH: int = 2742892355
const RIVER_BLOCKS: int = 181
const RIVER_BLOCKS_HASH: int = 3258878533
const POND_BLOCKS: int = 34
const POND_BLOCKS_HASH: int = 2927033800
const POND_WATER_M: float = 1.73
## The old water's fastest drift in m/s, and its quickest wave in radians a second.
const DRIFT_M_S: float = 0.8
const WAVE_RATE: float = 0.5
## How far a drawn edge may lie from the real shore: in over the water, and out on the land.
const IN_M: float = 0.7
const OUT_M: float = 0.3
## What the slice may add at one place.
const MORE_DRAWS: int = 4
const MORE_TRIANGLES: int = 15000
## Points across the strip; RiverLook's tiles share a row of them.
const ACROSS: int = 9


func _river() -> WestRiver:
	var river := WestRiver.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(river)
	return river


func _ford() -> Ford:
	var ford := Ford.new()
	ford._ready()
	return ford


func _cute(check: Callable) -> String:
	return str(LookHelper.with_fresh_models(check))


func _edges(river: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	out.assign(river.find_children("ShoreEdge*", "MeshInstance3D", false, false))
	return out


func _said(problems: Array[String]) -> String:
	return "\n".join(problems.slice(0, 4))


## Where the faces of `mesh` cut the water, whose level at a point `level` gives.
func _waterline(mesh: Mesh, level: Callable) -> PackedVector2Array:
	var out := PackedVector2Array()
	var faces: PackedVector3Array = mesh.get_faces()
	for i: int in range(0, faces.size(), 3):
		for k: int in 3:
			var a: Vector3 = faces[i + k]
			var b: Vector3 = faces[i + (k + 1) % 3]
			var over_a: float = a.y - level.call(Vector2(a.x, a.z))
			var over_b: float = b.y - level.call(Vector2(b.x, b.z))
			if over_a * over_b < 0.0:
				var cut: Vector3 = a.lerp(b, over_a / (over_a - over_b))
				out.append(Vector2(cut.x, cut.z))
	return out


func _river_level(at: Vector2) -> float:
	return WestRiver.level_m(at) + RiverLook.WATER_LIFT_M


func test_the_rivers_drawn_shore_keeps_to_the_real_one() -> String:
	return _cute(func() -> String:
		var river: WestRiver = _river()
		var problems: Array[String] = []
		var met: Dictionary[Vector2i, bool] = {}
		var least: float = INF
		var most: float = -INF
		for edge: MeshInstance3D in _edges(river):
			for at: Vector2 in _waterline(edge.mesh, _river_level):
				# Under the bridge's walls the strip dives below the flat bank, and shows no edge.
				if WaterBanks.open_shore(at) < 0.5:
					continue
				var shore: float = WestRiver.shore_m(at)
				met[Vector2i((at / 2.0).floor())] = true
				least = minf(least, shore)
				most = maxf(most, shore)
				if shore < -IN_M or shore > OUT_M:
					problems.append("The drawn edge at %s lies %.2f m from the real shore." % [at, shore])
		# Every stretch of the real shore has it: both sides of the river and all round the lake.
		var asked: int = 0
		for x: int in range(WestRiver.AREA.position.x, WestRiver.AREA.end.x):
			for z: int in range(WestRiver.AREA.position.y + 2, WestRiver.AREA.end.y - 1):
				var at := Vector2(x, z)
				if absf(WestRiver.shore_m(at)) > 0.3 or WaterBanks.open_shore(at) < 0.99:
					continue
				asked += 1
				var cell := Vector2i((at / 2.0).floor())
				var near: bool = false
				for by_x: int in [-1, 0, 1]:
					for by_z: int in [-1, 0, 1]:
						near = near or met.has(cell + Vector2i(by_x, by_z))
				if not near:
					problems.append("No drawn edge by the shore at %s." % at)
		if asked < 100:
			problems.append("Only %d places on the shore were asked." % asked)
		if most - least < 0.4:
			problems.append("The drawn edge only wanders %.2f m." % (most - least))
		river.free()
		return _said(problems))


func test_the_ponds_drawn_shore_keeps_to_the_real_one() -> String:
	return _cute(func() -> String:
		var ford: Ford = _ford()
		var shore: PackedFloat32Array = CuteNearLook.shoreline()
		var level: float = Terrain.WASH_LEVEL_M + CuteNearLook.WATER_LIFT_M
		var problems: Array[String] = []
		# The first dry ground on each side, seen from the middle: the hill falls below the water farther out.
		var met: Dictionary[int, float] = {}
		var least: float = INF
		var most: float = -INF
		for at: Vector2 in _waterline((ford.get_node("Bank") as MeshInstance3D).mesh, func(_at: Vector2) -> float: return level):
			var way: Vector2 = (at - Terrain.WASH_AT) / Terrain.WASH_RADII
			var turn: float = fposmod(way.angle(), TAU) / TAU * shore.size()
			var real: float = lerpf(shore[int(turn) % shore.size()], shore[(int(turn) + 1) % shore.size()], turn - floorf(turn))
			var from_m: float = (at - Terrain.WASH_AT).length() * (1.0 - real / way.length())
			met[int(turn) / 4] = minf(met.get(int(turn) / 4, INF), from_m)
		for side: int in met:
			least = minf(least, met[side])
			most = maxf(most, met[side])
			if met[side] < -IN_M or met[side] > OUT_M:
				problems.append("The pond's drawn edge on side %d lies %.2f m from the real one." % [side, met[side]])
		if met.size() < shore.size() / 4:
			problems.append("The pond has a drawn edge on %d of %d sides." % [met.size(), shore.size() / 4])
		if most - least < 0.3:
			problems.append("The pond's drawn edge only wanders %.2f m." % (most - least))
		ford.free()
		return _said(problems))


func _blocks_hash(blocks: Array[Rect2]) -> int:
	var sum: int = 17
	for box: Rect2 in blocks:
		sum = (sum * 31 + roundi(box.position.x * 2) * 7 + roundi(box.position.y * 2) * 13 + roundi(box.size.x * 2) * 3 + roundi(box.size.y * 2)) & 0xFFFFFFFF
	return sum


func test_the_water_and_what_stops_a_rover_stay_as_they_were() -> String:
	return _cute(func() -> String:
		var river: WestRiver = _river()
		var problems: Array[String] = []
		var corners: int = 0
		var sum: int = 17
		for part: MeshInstance3D in river.find_children("SoftWater*", "MeshInstance3D", false, false):
			var a: Array = part.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i: int in points.size():
				var bed: Vector2 = a[Mesh.ARRAY_TEX_UV2][i]
				var color: Color = a[Mesh.ARRAY_COLOR][i]
				sum = (sum * 31 + roundi(points[i].y * 1000) + roundi(a[Mesh.ARRAY_TEX_UV][i].x * 100) * 7 + roundi(bed.x * 100) * 13 + roundi(bed.y * 100) * 17 + color.to_rgba32() % 9973) & 0xFFFFFFFF
			corners += points.size()
		if corners != SHEET_CORNERS or sum != SHEET_HASH:
			problems.append("The river's sheet is not the old one: %d corners, %d." % [corners, sum])
		river.free()
		if WestRiver.blocks().size() != RIVER_BLOCKS or _blocks_hash(WestRiver.blocks()) != RIVER_BLOCKS_HASH:
			problems.append("The river stops a rover in other places: %d, %d." % [WestRiver.blocks().size(), _blocks_hash(WestRiver.blocks())])
		if Ford.blocks().size() != POND_BLOCKS or _blocks_hash(Ford.blocks()) != POND_BLOCKS_HASH:
			problems.append("The pond stops a rover in other places: %d, %d." % [Ford.blocks().size(), _blocks_hash(Ford.blocks())])
		var ford: Ford = _ford()
		for point: Vector3 in ((ford.get_node("Water") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			if absf(point.y - POND_WATER_M) > 0.0005:
				problems.append("The pond's water stands at %.4f m." % point.y)
				break
		ford.free()
		return _said(problems))


## How high the strip stands over the flat bank: the highest in each 2 m of the shore.
func _lips(river: Node) -> Dictionary[Vector2i, float]:
	var out: Dictionary[Vector2i, float] = {}
	for edge: MeshInstance3D in _edges(river):
		for point: Vector3 in (edge.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			var at := Vector2(point.x, point.z)
			if WaterBanks.open_shore(at) < 1.0 or WestRiver.shore_m(at) < 0.3 or WestRiver.shore_m(at) > 1.2:
				continue
			var cell := Vector2i((at / 2.0).floor())
			out[cell] = maxf(out.get(cell, 0.0), point.y - RiverLook._lake_height(at))
	return out


func test_the_banks_have_a_lip_that_changes_along_the_shore() -> String:
	return _cute(func() -> String:
		var problems: Array[String] = []
		var river: WestRiver = _river()
		var highs: Array[float] = _lips(river).values()
		river.free()
		highs.sort()
		var low: float = highs[highs.size() / 10]
		var high: float = highs[highs.size() * 9 / 10]
		if high < 0.2:
			problems.append("The river's lip is only %.2f m thick." % high)
		if high - low < 0.12:
			problems.append("The river's lip is the same all along: %.2f to %.2f m." % [low, high])
		if highs[-1] > 0.5:
			problems.append("The river's lip stands %.2f m high." % highs[-1])
		var ford: Ford = _ford()
		var rises: Array[float] = []
		var points: PackedVector3Array = (ford.get_node("Bank") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var best: Dictionary[int, float] = {}
		for point: Vector3 in points:
			var at := Vector2(point.x, point.z)
			var turn: int = int(fposmod(((at - Terrain.WASH_AT) / Terrain.WASH_RADII).angle(), TAU) / TAU * 24.0)
			best[turn] = maxf(best.get(turn, 0.0), point.y - CuteNearLook._ground_m(at))
		rises.assign(best.values())
		rises.sort()
		ford.free()
		if rises[rises.size() / 2] < 0.15 or rises[-1] - rises[0] < 0.08:
			problems.append("The pond's lip is %.2f to %.2f m, %.2f in the middle." % [rises[0], rises[-1], rises[rises.size() / 2]])
		return _said(problems))


func test_neighboring_tiles_meet_in_one_row() -> String:
	return _cute(func() -> String:
		var river: WestRiver = _river()
		var problems: Array[String] = []
		var seen: Dictionary[Vector3, Array] = {}
		var shared: int = 0
		var edges: Array[MeshInstance3D] = _edges(river)
		for tile: int in edges.size():
			var a: Array = edges[tile].mesh.surface_get_arrays(0)
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i: int in points.size():
				var key: Vector3 = points[i].snappedf(0.001)
				var here: Array = [tile, a[Mesh.ARRAY_COLOR][i], a[Mesh.ARRAY_NORMAL][i]]
				if seen.has(key) and seen[key][0] != tile:
					shared += 1
					if seen[key][1] != here[1] or not (seen[key][2] as Vector3).is_equal_approx(here[2]):
						problems.append("Two tiles shade the bank at %s differently." % points[i])
				seen[key] = here
		# The shore crosses each border at least twice, with a whole row each time.
		var least: int = (edges.size() - 1) * 2 * ACROSS
		if shared < least:
			problems.append("The bank's tiles share %d points, not %d: there is a gap." % [shared, least])
		river.free()
		return _said(problems))


## The strip stops at the bridge's walls, in four places: up and down the river on both banks.
func test_the_bank_dives_on_each_side_of_the_bridge() -> String:
	return _cute(func() -> String:
		var river: WestRiver = _river()
		var points := PackedVector3Array()
		for edge: MeshInstance3D in _edges(river):
			points.append_array(edge.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		river.free()
		var walk: Array[PackedVector2Array] = WaterBanks._shore()
		var rows: int = walk[0].size()
		var ends: int = 0
		var problems: Array[String] = []
		for i: int in rows:
			var next: int = (i + 1) % rows
			var shut: bool = WaterBanks.open_shore(walk[0][i]) <= 0.0
			if shut == (WaterBanks.open_shore(walk[0][next]) <= 0.0):
				continue
			ends += 1
			# The strip has to start or stop at the row by the wall, which lies under the ground.
			var row: int = i if shut else next
			var at: Vector2 = walk[0][row]
			var drawn: int = 0
			var over: float = -INF
			for point: Vector3 in points:
				var from: Vector2 = Vector2(point.x, point.z) - at
				if from.length() < 2.5 and absf(from.cross(walk[1][row])) < 0.002:
					drawn += 1
					over = maxf(over, point.y - RiverLook._lake_height(Vector2(point.x, point.z)))
			if drawn < WaterBanks.ACROSS or over > -0.1:
				problems.append("at %s it has %d points, the highest %.3f m over the flat bank" % [at, drawn, over])
		if ends != 4:
			problems.append("it ends in %d places, not 4" % ends)
		return "" if problems.is_empty() else "By the bridge the bank ends in the open: %s." % "; ".join(problems))


## What is drawn once is kept for the next farm, so a farm without the river must keep nothing.
func test_a_farm_without_the_river_keeps_no_water() -> String:
	return _cute(func() -> String:
		var kept: Dictionary = RiverLook._tiles.duplicate()
		var was: bool = Terrain.river_cut
		RiverLook._tiles.clear()
		Terrain.river_cut = false
		var holder := Node3D.new()
		RiverLook.add_water(holder)
		var drawn: int = holder.get_child_count()
		var left: int = RiverLook._tiles.size()
		holder.free()
		Terrain.river_cut = was
		RiverLook._tiles.clear()
		RiverLook._tiles.merge(kept)
		return "" if drawn == 0 and left == 0 else "Without the river, %d pieces are drawn and %d kept." % [drawn, left])


func test_no_plant_and_no_fishing_spot_is_buried() -> String:
	return _cute(func() -> String:
		var river: WestRiver = _river()
		var problems: Array[String] = []
		var spots: Array[Vector2] = [StationLayout.RIVER_BANK_AT, StationLayout.LAKE_SHORE_AT]
		for poses: Array in RiverLook.plant_places().values():
			for pose: Transform3D in poses:
				spots.append(Vector2(pose.origin.x, pose.origin.z))
		var strip: Dictionary[Vector2i, PackedVector3Array] = {}
		for edge: MeshInstance3D in _edges(river):
			for point: Vector3 in (edge.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var cell := Vector2i(floori(point.x), floori(point.z))
				if not strip.has(cell):
					strip[cell] = PackedVector3Array()
				strip[cell].append(point)
		river.free()
		var worst: float = 0.0
		for spot: Vector2 in spots:
			var cell := Vector2i(spot.floor())
			for x: int in [-1, 0, 1]:
				for z: int in [-1, 0, 1]:
					for point: Vector3 in strip.get(cell + Vector2i(x, z), PackedVector3Array()):
						var at := Vector2(point.x, point.z)
						if at.distance_to(spot) > 0.4:
							continue
						var over: float = point.y - maxf(RiverLook._lake_height(at), _river_level(at))
						worst = maxf(worst, over)
						if over > 0.18:
							problems.append("The bank stands %.2f m over the foot of what is at %s." % [over, spot])
		return _said(problems))


func test_the_water_moves_no_faster_and_can_hold_still() -> String:
	return _cute(func() -> String:
		var problems: Array[String] = []
		var look: ShaderMaterial = RiverLook.water_look()
		var code: String = look.shader.code
		if code.count("TIME") != 1 or not code.contains("float t = TIME * moving;"):
			problems.append("Something on the water moves past the reduced effects.")
		var speed := RegEx.create_from_string("SPEED = ([0-9.]+);").search(code)
		if speed == null or speed.get_string(1).to_float() > DRIFT_M_S:
			problems.append("The river drifts faster than it did.")
		var waves: Array[RegExMatch] = RegEx.create_from_string("\\bt \\* ([0-9.]+)").search_all(code)
		if waves.size() < 5:
			problems.append("The water's waves are not where this test looks for them.")
		for wave: RegExMatch in waves:
			if wave.get_string(1).to_float() > WAVE_RATE:
				problems.append("A wave on the water runs at %s." % wave.get_string(1))
		if code.count("texture(") > 1 or code.contains("for ("):
			problems.append("The water costs more than one texture read.")
		var was: bool = GameSettings.reduced_effects()
		GameSettings.set_reduced_effects(true)
		if look.get_shader_parameter(&"moving") != 0.0:
			problems.append("The water moves with reduced effects.")
		GameSettings.set_reduced_effects(false)
		if look.get_shader_parameter(&"moving") != 1.0:
			problems.append("The water stands still without reduced effects.")
		GameSettings.set_reduced_effects(was)
		return _said(problems))


func test_the_ford_still_shows_from_afar() -> String:
	return _cute(func() -> String:
		var river: WestRiver = _river()
		var plain: int = 0
		var hidden: int = 0
		for part: MeshInstance3D in river.find_children("SoftWater*", "MeshInstance3D", false, false):
			var a: Array = part.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i: int in points.size():
				var at := Vector2(points[i].x, points[i].z)
				# The shallows out in the river, past where the bank reaches in.
				if WestRiver.shore_m(at) < -1.0 and WestRiver.gap_m(at) > 0.2 and RiverLook.shallow(at) > 0.9:
					plain += 1
					hidden += int((a[Mesh.ARRAY_TEX_UV2][i] as Vector2).y < 0.9)
		river.free()
		var code: String = RiverLook.water_look().shader.code
		if plain < 40 or hidden > 0:
			return "The ford shows its bed at %d of %d points." % [plain - hidden, plain]
		return "" if code.contains("0.5 * bed") else "The water no longer shows the bed of a ford.")


func test_the_banks_stay_cheap() -> String:
	return _cute(func() -> String:
		var problems: Array[String] = []
		var river: WestRiver = _river()
		var triangles: int = 0
		var lake: int = 0
		for edge: MeshInstance3D in _edges(river):
			triangles += edge.mesh.get_faces().size() / 3
			lake += int(edge.mesh.get_aabb().end.z > WestRiver.LAKE_Z)
			if edge.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or edge.mesh.get_surface_count() != 1:
				problems.append("%s is drawn more than once." % edge.name)
		river.free()
		if triangles > MORE_TRIANGLES or lake > MORE_DRAWS:
			problems.append("The river's banks take %d triangles, and %d draws at the lake." % [triangles, lake])
		var ford: Ford = _ford()
		var names: Array[String] = []
		for part: Node in ford.get_children():
			if part is MeshInstance3D:
				names.append(part.name)
		if ",".join(names) != "Water,Bank,PondStones,PondGrass":
			problems.append("The pond is drawn as %s." % [names])
		var grass: int = (ford.get_node("PondGrass") as MeshInstance3D).mesh.get_faces().size() / 3
		if grass > MORE_TRIANGLES / 4:
			problems.append("The pond's grass takes %d triangles." % grass)
		ford.free()
		return _said(problems))
