class_name WaterBanks
extends RefCounted
## Slice 633: the earth edge round the West River and its lake. One strip follows the real shore
## all the way round: a wet toe under the water, a beach that reaches in here and there as a small
## sand bar, and a low lip of earth with a back to it. Pebbles lie on it in loose groups.
## Only drawn, over RiverLook's flat bank: what stops a rover, the water's level and the real
## shore stay WestRiver's. Every number and color here is a [PLACEHOLDER].

## The drawn water's edge lies this far inside the real shore at most. Outside it is only what
## easing the corners of a shore known a meter apart gives, never more than STRAY_M.
const REACH_M: float = 0.7
const STRAY_M: float = 0.3
## The lip is never higher than this over the bank, nor ends farther than this from the shore.
const LIP_M: float = 0.27
const OUT_M: float = 1.6
const STEP_M: float = 0.5
## Shallow water this far in from the shore is a way through, not only the river's edge.
const WADE_M: float = 2.6
## Points across the strip, from under the water to under the ground.
const ACROSS: int = 9
const TOE := Color("#6B4537")
const DAMP := Color("#8C5B43")
const CREST := Color("#DDB98B")
const EARTH := Color("#B8745B")
const BACK := Color("#84483B")
## What the lip lies low beside, and from how far: the fishing spots and the pump house.
const LOW_BY: Array[Vector3] = [Vector3(-40.0, 20.0, 2.4), Vector3(-64.0, 57.0, 2.4), Vector3(-38.0, 11.3, 3.6)]


static var _road_way := Vector2.ZERO


## How far the drawn bank reaches in over the water at a point by the shore: mostly a little, and
## here and there a small sand bar. The same waves for the banks and for the water's lap line.
static func reach_m(at: Vector2) -> float:
	var waves: float = sin(at.x * 0.61 + at.y * 0.37 + 1.3) + 0.9 * sin(at.x * 0.29 - at.y * 0.83 + 4.0) + 0.5 * sin(at.x * 1.7 + at.y * 1.3)
	var reach: float = 0.46 * smoothstep(0.0, 1.6, waves) + 0.07 * (1.0 + sin(at.x * 2.9 - at.y * 2.3))
	return reach * open_shore(at)


## 1 along the open shore, 0 by the bridge, whose walls hold the banks there.
static func open_shore(at: Vector2) -> float:
	if at.y > 32.0 or at.y < -2.0:
		return 1.0
	if _road_way == Vector2.ZERO:
		var road: PackedVector2Array = WestRiver.bridge_road()
		_road_way = (road[1] - road[0]).normalized()
	var off: float = absf((at - WestRiver.bridge_at()).cross(_road_way))
	return smoothstep(WestRiver.BRIDGE_WALL_M + 0.5, WestRiver.BRIDGE_WALL_M + 2.6, off)


## How high the lip stands at a point: high banks and open beaches by turns.
static func _lip_m(at: Vector2, reach: float, low_by: Array[Vector3]) -> float:
	var waves: float = sin(at.x * 0.47 - at.y * 0.31 + 0.6) + 0.8 * sin(at.x * 0.23 + at.y * 0.71 + 2.0) + 0.3 * sin(at.x * 2.1 + at.y * 1.6)
	var high: float = lerpf(0.05, LIP_M, smoothstep(-0.9, 1.1, waves)) * (1.0 - 0.6 * smoothstep(0.2, 0.5, reach)) * open_shore(at)
	for spot: Vector3 in low_by:
		if absf(spot.x - at.x) < spot.z and absf(spot.y - at.y) < spot.z:
			high *= smoothstep(0.35, 1.0, Vector2(spot.x, spot.y).distance_to(at) / spot.z)
	return high


## The real shore as one closed walk with the water on one side, a point every STEP_M:
## [where, which way is out]. Empty if the walk finds no way on or never comes round again.
static func _shore() -> Array[PackedVector2Array]:
	var line: Array[Vector3] = WestRiver.line_points()
	var at := Vector2(line[0].x + line[0].z, line[0].y)
	var spots := PackedVector2Array()
	var outs := PackedVector2Array()
	var closed: bool = false
	for i: int in 1500:
		var out := Vector2(
			WestRiver.shore_m(at + Vector2(0.4, 0.0)) - WestRiver.shore_m(at - Vector2(0.4, 0.0)),
			WestRiver.shore_m(at + Vector2(0.0, 0.4)) - WestRiver.shore_m(at - Vector2(0.0, 0.4))).normalized()
		if out == Vector2.ZERO:
			break
		at -= out * WestRiver.shore_m(at)
		if i > 10 and at.distance_to(spots[0]) < STEP_M * 0.75:
			closed = true
			break
		spots.append(at)
		outs.append(out)
		at += out.orthogonal() * STEP_M
	if not closed:
		push_error("The river's shore does not close, so its edge is not drawn.")
		return [PackedVector2Array(), PackedVector2Array()]
	# The shore is known a meter apart, so its corners are eased a little.
	for turn: int in 2:
		var eased := spots.duplicate()
		var ways := outs.duplicate()
		for i: int in spots.size():
			var next: int = (i + 1) % spots.size()
			eased[i] = spots[i - 1] * 0.25 + spots[i] * 0.5 + spots[next] * 0.25
			ways[i] = (outs[i - 1] + outs[i] + outs[next]).normalized()
		spots = eased
		outs = ways
	return [spots, outs]


## The strip in one mesh for each of the river's tiles, null where a tile has none of it.
## `bank_m` gives the flat bank's height at a point, `bank_color` its color at a point and a
## distance from the shore, and beside `plants` the lip lies low.
static func meshes(tiles: Array[Rect2i], bank_m: Callable, bank_color: Callable, plants: Array[Vector2]) -> Array[ArrayMesh]:
	var walk: Array[PackedVector2Array] = _shore()
	var spots: PackedVector2Array = walk[0]
	var outs: PackedVector2Array = walk[1]
	var rows: int = spots.size()
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for i: int in rows:
		var at: Vector2 = spots[i]
		var low_by: Array[Vector3] = LOW_BY.duplicate()
		for plant: Vector2 in plants:
			if absf(plant.x - at.x) < 1.7 and absf(plant.y - at.y) < 1.7:
				low_by.append(Vector3(plant.x, plant.y, 1.2))
		_row(points, colors, at, outs[i], low_by, bank_m, bank_color)
	var normals := PackedVector3Array()
	for i: int in rows:
		for k: int in ACROSS:
			var along: Vector3 = points[(i + 1) % rows * ACROSS + k] - points[(i + rows - 1) % rows * ACROSS + k]
			var over: Vector3 = points[i * ACROSS + mini(k + 1, ACROSS - 1)] - points[i * ACROSS + maxi(k - 1, 0)]
			normals.append(over.cross(along).normalized())
	var out: Array[ArrayMesh] = []
	for tile: Rect2i in tiles:
		out.append(_piece(tile, points, normals, colors, spots, low_places(plants)))
	return out


static func low_places(plants: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = plants.duplicate()
	for spot: Vector3 in LOW_BY:
		out.append(Vector2(spot.x, spot.y))
	return out


## One row across the strip, from under the water to under the ground behind the lip.
static func _row(points: PackedVector3Array, colors: PackedColorArray, at: Vector2, out: Vector2, low_by: Array[Vector3], bank_m: Callable, bank_color: Callable) -> void:
	var reach: float = reach_m(at)
	var lip: float = _lip_m(at, reach, low_by)
	# Where a rover wades out of the ford the lip is worn down to a beach.
	lip *= 1.0 - 0.75 * RiverLook.shallow(at - out * WADE_M)
	var open: float = open_shore(at)
	var sheet: float = WestRiver.level_m(at) + RiverLook.WATER_LIFT_M
	var crest: float = 0.62 + 0.24 * sin(at.x * 0.9 + at.y * 0.7) * sin(at.x * 0.31 - at.y * 0.47) + 0.08 * sin(at.x * 2.7 - at.y * 1.9)
	var ways: Array[float] = [-reach - 0.42, -reach - 0.03, -reach + 0.14, lerpf(-reach, crest, 0.52), crest - 0.17, crest, crest + 0.13, crest + 0.25, crest + 0.5]
	# The flat bank under it, worked out in three places and even between them.
	var under: Array[float] = [bank_m.call(at), bank_m.call(at + out * crest), bank_m.call(at + out * ways[8])]
	var grain: float = 0.5 + 0.5 * sin(at.x * 3.1 + at.y * 2.3) * sin(at.x * 1.3 - at.y * 3.7)
	var sand: Color = RiverLook.SAND.darkened(0.1 * grain)
	var lifted: float = smoothstep(0.05, 0.17, lip)
	for k: int in ACROSS:
		var far: float = ways[k]
		var spot: Vector2 = at + out * far
		var lie: float = under[0]
		if far > crest:
			lie = lerpf(under[1], under[2], (far - crest) / 0.5)
		elif far > 0.0:
			lie = lerpf(under[0], under[1], far / crest)
		var beach: float = maxf(lie + 0.022, sheet + 0.024 + 0.13 * (far + reach))
		var y: float = [sheet - 0.17, sheet - 0.02, beach, beach + 0.16 * lip, beach + 0.8 * lip, beach + lip, beach + 0.78 * lip, lie + 0.01, lie - 0.09][k]
		var tone: Color = bank_color.call(spot, far) if k > 3 else TOE
		match k:
			2: tone = TOE.lerp(DAMP, 0.3 + 0.5 * grain)
			3: tone = DAMP.lerp(sand, 0.35 + 0.5 * smoothstep(0.1, 0.5, reach + 0.3 * grain))
			4: tone = tone.lerp(sand, maxf(0.35, lifted))
			5: tone = tone.lerp(CREST.darkened(0.08 * grain), maxf(0.3, lifted))
			6: tone = tone.lerp(EARTH, lifted)
			7: tone = tone.lerp(BACK, lifted)
		tone = tone.lerp(TOE if k < 3 else RiverLook.GROUND, 1.0 - open)
		# By the bridge the strip goes under the flat bank instead of ending in a cut edge.
		points.append(Vector3(spot.x, y - 0.2 * (1.0 - smoothstep(0.0, 0.35, open)), spot.y))
		colors.append(tone)


static func _piece(tile: Rect2i, points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, spots: PackedVector2Array, keep_off: Array[Vector2]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = spots.size()
	var count: int = 0
	var last: int = -1
	for i: int in rows:
		if spots[i].y < tile.position.y or spots[i].y >= tile.end.y:
			continue
		# Only what has a closed row at both ends is left out, so the strip dives on each side of the bridge.
		if open_shore(spots[i]) <= 0.0 and open_shore(spots[(i + 1) % rows]) <= 0.0:
			continue
		for row: int in [i, (i + 1) % rows]:
			if row == last:
				continue
			for k: int in ACROSS:
				tool.set_color(colors[row * ACROSS + k])
				tool.set_normal(normals[row * ACROSS + k])
				tool.add_vertex(points[row * ACROSS + k])
			count += ACROSS
			last = row
		var far: int = count - ACROSS
		var near: int = far - ACROSS
		for k: int in ACROSS - 1:
			for index: int in [near + k, far + k, near + k + 1, near + k + 1, far + k, far + k + 1]:
				tool.add_index(index)
		if i % 8 == 0:
			count = _pebbles(tool, count, i, spots, points, keep_off)
			last = -1
	if count == 0:
		return null
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.roughness = 1.0
	tool.set_material(look)
	return tool.commit()


## A loose group of pebbles on the beach by row `i`, or none: a big flat one and small ones round it.
static func _pebbles(tool: SurfaceTool, count: int, i: int, spots: PackedVector2Array, points: PackedVector3Array, keep_off: Array[Vector2]) -> int:
	var roll: int = hash(i * 7 + 633)
	if roll % 10 < 3:
		return count
	for n: int in 3 + roll % 4:
		var die: int = hash(i * 31 + n * 101)
		var row: int = (i + die % 5) % spots.size()
		# Between the wet edge and the crest, most of them low down.
		var part: float = float(die / 7 % 100) / 100.0
		var from: Vector3 = points[row * ACROSS + 2]
		var to: Vector3 = points[row * ACROSS + 3]
		var at: Vector3 = from.lerp(to, part * 1.1 - 0.3)
		var flat := Vector2(at.x, at.z)
		if open_shore(flat) < 0.6 or keep_off.any(func(spot: Vector2) -> bool: return spot.distance_to(flat) < 0.7):
			continue
		var wide: float = (0.17 + 0.08 * part) if n == 0 else 0.06 + 0.07 * float(die / 700 % 100) / 100.0
		count = pebble(tool, count, at, wide, wide * (0.42 if n == 0 else 0.62), float(die % 63) * 0.1)
	return count


## One smooth pebble with its foot in the ground at `at`.
static func pebble(tool: SurfaceTool, count: int, at: Vector3, wide: float, high: float, turn: float) -> int:
	const SIDES: int = 7
	var tone: Color = [Color("#D9B08B"), Color("#B98472"), Color("#9A8088"), Color("#E4C9A4")][int(turn * 10.0) % 4]
	for ring: int in 2:
		for side: int in SIDES:
			var angle: float = TAU * side / SIDES
			var way: Vector2 = (Vector2.from_angle(angle) * Vector2(1.0, 0.72) * (1.0 + 0.1 * sin(angle * 2.0 + turn))).rotated(turn)
			tool.set_color(tone.darkened(0.45) if ring == 0 else tone)
			tool.set_normal(Vector3(way.x, 0.25 if ring == 0 else 1.1, way.y).normalized())
			var spread: float = wide * (1.0 if ring == 0 else 0.74)
			tool.add_vertex(at + Vector3(way.x * spread, -0.06 if ring == 0 else high * 0.78, way.y * spread))
	tool.set_color(tone.lightened(0.12))
	tool.set_normal(Vector3.UP)
	tool.add_vertex(at + Vector3.UP * high)
	for side: int in SIDES:
		var next: int = (side + 1) % SIDES
		for index: int in [side, next, side + SIDES, next, next + SIDES, side + SIDES, side + SIDES, next + SIDES, 2 * SIDES]:
			tool.add_index(count + index)
	return count + 2 * SIDES + 1


## Dry grass and pebbles round the pond, one bunch at each of its `turns`. `foot` gives the place
## on the bank for a turn and a distance out from the water.
static func growth(turns: Array[int], foot: Callable) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = 0
	for n: int in turns.size():
		var turn: int = turns[n]
		if n % 3 != 2:
			count = _tuft(tool, count, foot.call(turn, 0.5), 0.38 + 0.06 * (n % 4), n)
			count = _tuft(tool, count, foot.call(turn + 1, 0.62), 0.29, n + 20)
		for i: int in 3:
			var wide: float = [0.15, 0.08, 0.06][i]
			count = pebble(tool, count, foot.call(turn - 1 - i, [0.12, 0.3, 0.05][i]), wide, wide * 0.55, n * 1.7 + i)
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.roughness = 1.0
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(look)
	return tool.commit()


## A tuft of broad dry blades that lean out from one root.
static func _tuft(tool: SurfaceTool, count: int, at: Vector3, high: float, which: int) -> int:
	const BLADES: int = 13
	for i: int in BLADES:
		var way: Vector2 = Vector2.from_angle(TAU * i / BLADES + 0.5 * sin(which * 3.0 + i * 5.0))
		var tall: float = high * (0.72 + 0.28 * sin(which + i * 2.4))
		var lean: float = tall * (0.25 + 0.5 * float(i % 3) / 2.0)
		var side: Vector2 = way.orthogonal() * 0.055
		var tip: Color = Color("#E9C46F").lerp(Color("#C98F4B"), float(i % 4) / 4.0)
		tool.set_normal(Vector3(way.x * 0.5, 1.0, way.y * 0.5).normalized())
		for part: Vector3 in [Vector3(0.0, -0.05, 0.6), Vector3(0.35, 0.55, 1.0), Vector3(1.0, 1.0, 0.0)]:
			tool.set_color(Color("#A8743F").lerp(tip, clampf(part.y * 1.3, 0.0, 1.0)))
			var spot: Vector2 = way * (0.03 + lean * part.x)
			for hand: float in [-1.0, 1.0] if part.z > 0.0 else [0.0]:
				tool.add_vertex(at + Vector3(spot.x + side.x * hand * part.z, tall * part.y, spot.y + side.y * hand * part.z))
		for index: int in [0, 1, 2, 1, 3, 2, 2, 3, 4]:
			tool.add_index(count + index)
		count += 5
	return count
