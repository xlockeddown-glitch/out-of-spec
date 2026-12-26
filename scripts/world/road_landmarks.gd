class_name RoadLandmarks
extends RefCounted
## Coordinates are in farm meters. The finished drawings live under the original
## gates, whose origins (and labels) stay at the parking pads.

const WOOD := Color("#995138")
const HONEY := Color("#e99e54")
const BRASS := Color("#ffc453")
const INK := Color("#373346")
const RED := Color("#eb4438")
const CREAM := Color("#ffecbd")
const ROCK: Array[Color] = [Color("#a25145"), Color("#dc7955"), Color("#ffc082"),
		Color("#b75949"), Color("#ea9062"), Color("#ffd199")]

var _st: SurfaceTool = UmbraCamp._begin()
var _root := Node3D.new()
var _hull: SurfaceTool = UmbraCamp._begin()
var _solid: bool = false
## Keep the feet where the stonework is made. Some of them move with the seed.
var _feet: Array[Rect2] = []


static func _ground(p: Vector3) -> float:
	return Terrain.height(Vector2(p.x, p.z), {}, true)


static func _at(p: Vector2) -> Vector3:
	return ClaimPatch.ground(p)


func _finish(title: String, pad: Vector3 = Vector3.ZERO) -> Node3D:
	_root.name = title
	_root.set_meta(&"road_feet", _feet)
	_root.add_to_group(&"road_landmarks")
	_root.position = -pad
	if _solid:
		var body := StaticBody3D.new()
		body.collision_layer = BigScatter.WORLD_LAYER
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var shell := ConcavePolygonShape3D.new()
		shell.set_faces(_hull.commit_to_arrays()[Mesh.ARRAY_VERTEX])
		shape.shape = shell
		body.add_child(shape)
		_root.add_child(body)
	_st.generate_normals()
	var drawing := MeshInstance3D.new()
	drawing.name = "Stonework"
	_st.set_material(VoxelRock.material())
	drawing.mesh = _st.commit()
	_root.add_child(drawing)
	return _root


## Rings run from +X toward +Z. Pairs of rings let a seam turn under the next lip.
func _band(low: PackedVector3Array, high: PackedVector3Array, tint: Color, solid: bool = false, flows: bool = false) -> void:
	for i: int in low.size():
		var j: int = (i + 1) % low.size()
		var tone: Color = tint
		if flows and i % 8 in [2, 3, 4, 5]:
			tone = tint.lightened(0.15) if i % 2 == 0 else tint.darkened(0.18)
		UmbraCamp._tri(_st, low[i], low[j], high[j], tone)
		UmbraCamp._tri(_st, low[i], high[j], high[i], tone)
		if solid:
			_solid = true
			UmbraCamp._tri(_hull, low[i], low[j], high[j], tint)
			UmbraCamp._tri(_hull, low[i], high[j], high[i], tint)


func _lid(ring: PackedVector3Array, center: Vector3, tint: Color) -> void:
	for i: int in ring.size():
		UmbraCamp._tri(_st, center, ring[i], ring[(i + 1) % ring.size()], tint)


## Lengths of the ledges along a row before they are fitted to it [PLACEHOLDER].
const LEDGE_M: Array[float] = [2.7, 1.5, 2.7, 1.2, 2.3, 2.7, 1.7]
const LEDGE: Array[Color] = [Color("#a9584a"), Color("#df8a60"), Color("#cb6b50")]
const LEDGE_GAP_M: float = 0.2


## Only the drawings in the two rows are replaced. The culvert keeps its deck
## and hint, and the low banks leave the stream bed open underneath it.
static func ledges(world: Node3D) -> void:
	var art := RoadLandmarks.new()
	for row: String in ["PlateauRim", "Gulch"]:
		var middles: Array[Vector2] = []
		for tile: Node3D in world.get_node(row).get_children():
			if tile.name == &"CulvertBridge":
				continue
			tile.hide()
			middles.append(Vector2(tile.position.x, tile.position.z))
		middles.sort()
		var from: int = 0
		for i: int in middles.size():
			if i + 1 < middles.size() and middles[i + 1].x - middles[i].x < 2.1:
				continue
			var start := Vector2(middles[from].x - 1.0, middles[i].y)
			var long: float = middles[i].x + 1.0 - start.x
			if row == "PlateauRim":
				art._ledge_row(start, long, 0.86, 1.9, 0)
			else:
				art._ledge_row(start + Vector2(0, -0.62), long, 0.32, 0.68, 1)
				art._ledge_row(start + Vector2(0, 0.62), long, 0.32, 0.62, 3)
			from = i + 1
	world.add_child(art._finish("YardLedges"))


func _ledge_row(start: Vector2, long: float, deep: float, height: float, first: int) -> void:
	var count: int = 0
	var total: float = 0.0
	while total < long - 0.6:
		total += LEDGE_M[(first + count) % LEDGE_M.size()] + LEDGE_GAP_M
		count += 1
	var x: float = start.x
	for i: int in count:
		var room: float = (LEDGE_M[(first + i) % LEDGE_M.size()] + LEDGE_GAP_M) * long / total
		var phase: float = start.y * 1.3 + (first + i) * 2.4
		_ledge(Vector2(x + room * 0.5, start.y), Vector2((room - LEDGE_GAP_M) * 0.5, deep), height * (1.0 + 0.11 * sin(phase * 1.7)), phase)
		x += room


## Two or three beds of rock, each set back from the one below and pushed a
## little to one side, so a row reads as a broken shelf and not as a wall.
func _ledge(at: Vector2, half: Vector2, height: float, phase: float) -> void:
	_feet.append(LandmarkDressing.footprint(at, half))
	var beds: int = 3 if height > 1.0 else 2
	var tops: Array[float] = [0.40, 0.72, 1.0]
	if beds == 2:
		tops = [0.56, 1.0]
	var edges := PackedVector2Array()
	var bites := PackedFloat32Array()
	for i: int in 18:
		var way := Vector2.from_angle(TAU * i / 18)
		edges.append(Vector2(signf(way.x) * pow(absf(way.x), 0.55), signf(way.y) * pow(absf(way.y), 0.62)))
		bites.append(0.03 * sin(5.0 * way.angle() + phase) - 0.075)
	# Every bed stands on the ground under the foot, so it is asked for once.
	var ground := PackedFloat32Array()
	var last := PackedVector3Array()
	var floor_m: float = 0.0
	for bed: int in beds:
		var back: float = 0.11 * bed + 0.04 * bed * sin(phase + bed)
		var middle: Vector2 = at + Vector2(half.x * 0.10 * bed * sin(phase * 1.3 + bed), -half.y * 0.13 * bed)
		for step: int in 4:
			var ring := PackedVector3Array()
			var grow: float = [0.93, 0.985, 0.97, 0.90][step]
			var t: float = lerpf(floor_m, tops[bed], [0.0, 0.28, 0.78, 1.0][step])
			for i: int in 18:
				var edge: Vector2 = edges[i]
				# Bites and bulges are about as long as they are deep, whatever the length.
				var bite: float = 0.055 * sin(edge.x * half.x * 4.1 + phase + bed * 1.9) + bites[i]
				var size := Vector2(half.x - back * 0.9 - 0.03, half.y * (1.0 - back * 0.9) + bite)
				var point: Vector2 = middle + edge * size * Vector2(lerpf(1.0, grow, 0.7), grow)
				var lift: float = height * t + 0.05 * t * sin(edge.x * half.x * 2.3 + phase)
				if bed + step == 0:
					ground.append(_at(point).y)
				ring.append(Vector3(point.x, ground[i] + lift - (0.055 if bed + step == 0 else 0.0), point.y))
			if bed + step > 0:
				var tint: Color = LEDGE[bed] if beds == 3 else LEDGE[bed * 2]
				if step == 0:
					tint = tint.lightened(0.04)
				elif step == 1:
					tint = tint.darkened(0.14)
				elif step == 3:
					tint = tint.lightened(0.10)
				_band(last, ring, tint)
			last = ring
		floor_m = tops[bed] - 0.015
	var top := Vector3.ZERO
	for p: Vector3 in last:
		top += p / last.size()
	_lid(last, top + Vector3.UP * 0.03, ROCK[4].lerp(ROCK[2], 0.40 + 0.25 * sin(phase)))


# The camera looks northwest. Keep both lips of the slot and all five ice tips in silhouette.
const RIGHT := Vector3(0.707107, 0, -0.707107)
const FRONT := Vector3(0.707107, 0, 0.707107)


func _bar(a: Vector3, b: Vector3, radius: float, tint: Color, solid: bool = false) -> void:
	UmbraCamp._tube(_st, a, b, Vector2.ONE * radius, tint)
	if solid:
		UmbraCamp._tube(_hull, a, b, Vector2.ONE * radius, tint)
		_solid = true


## The first ring follows the whole footprint. Only the lower courses need
## collision, so the undercuts at the rim and the little trim stay out of physics.
func _ring(at: Vector3, radius: Vector2, height: float, count: int, power: float = 1.0) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i: int in count:
		var way := Vector2.from_angle(TAU * i / count)
		var p: Vector3 = at + RIGHT * radius.x * signf(way.x) * pow(absf(way.x), power)
		p += FRONT * radius.y * signf(way.y) * pow(absf(way.y), power)
		p.y = (_ground(p) if height < 0 else at.y) + height
		ring.append(p)
	return ring


## Cut each planted end to the local slope, including the angled runners.
func _upright(foot: Vector3, head: Vector3, radius: float, color: Color) -> void:
	var bottom: PackedVector3Array = _ring(foot, Vector2.ONE * radius, -0.055, 8)
	var top: PackedVector3Array = _ring(head, Vector2.ONE * radius, 0.0, 8)
	_band(bottom, top, color, true)
	_lid(top, head, color)


## Recast the gate markers in the colors of their destination. Like the old
## posts they are pass-through, including the one on the paved approach.
func _posts(pad: Vector3, colors: Array[Color]) -> void:
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = _at(Vector2(pad.x + side * 2.4, pad.z))
		_feet.append(LandmarkDressing.footprint(Vector2(at.x, at.z), Vector2.ONE * 0.35))
		var low: PackedVector3Array = _ring(at, Vector2.ONE * 0.32, -0.05, 10)
		var heights: Array[float] = [0.12, 0.24, 0.94, 1.02, 1.24, 1.36, 1.44]
		var radii: Array[float] = [0.35, 0.29, 0.25, 0.31, 0.30, 0.25, 0.14]
		for i: int in heights.size():
			var high: PackedVector3Array = _ring(at, Vector2.ONE * radii[i], heights[i], 10)
			_band(low, high, colors[i])
			low = high
		_lid(low, at + Vector3.UP * 1.46, colors[-1])


static func valles() -> Node3D:
	var art := RoadLandmarks.new()
	var pad: Vector3 = GameState.VALLES_PAD
	art._posts(pad, [ROCK[0], ROCK[1], ROCK[3], ROCK[4], ROCK[2], ROCK[5], CREAM])
	# The northwest corner of the old colony's reserved ground is past the
	# canyon's turning circle and west of the colony's own parking box.
	var at: Vector3 = _at(CANYON_AT)
	# The slot between them is wider than a player, so nobody can wedge in it.
	art._butte(at - RIGHT * 1.58, Vector2(0.92, 0.90), 3.35, 0.0)
	art._butte(at + RIGHT * 1.49, Vector2(1.01, 0.90), 4.05, 0.0)
	# Fallen shelves at the outer feet make it a piece of canyon, not two towers.
	art._butte(at - RIGHT * 1.62 + FRONT * 0.86, Vector2(0.78, 0.50), 1.45, 1.1)
	art._butte(at + RIGHT * 1.95 + FRONT * 0.80, Vector2(0.52, 0.48), 0.95, 2.3)
	art._lookout(at + FRONT * 1.68)
	art._haze(at - FRONT * 0.30)
	return art._finish("SlotCanyon", pad)


const CANYON_AT := Vector2(85.3, 6.4)
const CANYON_HOLDS_M: float = 2.6
## This far from the middle a rover stands clear of every rock of it.
const CANYON_ASIDE_M: float = 4.2


## Out of the slot, for a rover an older save parked where the canyon now stands.
## One parked for the old colony only steps aside, so the colony's door still opens for it.
## The other landmarks are single solids, and their one-sided shells let it drive out.
static func clear_of_canyon(at: Vector2) -> Vector2:
	if at.distance_to(CANYON_AT) > CANYON_HOLDS_M:
		return at
	var best: Vector2 = CANYON_AT - Vector2(RIGHT.x, RIGHT.z) * 5.0
	if at.distance_to(ColonyRuin.PARK_AT) <= ColonyRuin.PARK_REACH_M:
		best = ColonyRuin.PARK_AT
		for i: int in 32:
			var out: Vector2 = CANYON_AT + Vector2.from_angle(TAU * i / 32.0) * CANYON_ASIDE_M
			if out.distance_to(ColonyRuin.PARK_AT) <= ColonyRuin.PARK_REACH_M - 0.2 and out.distance_to(at) < best.distance_to(at):
				best = out
	return best


## The road's own strata, bottom up. The lower wall stops at a light bed too.
const CANYON: Array[Color] = [Color("#a25145"), Color("#ffc082"), Color("#dc7955"), Color("#b75949"),
		Color("#ea9062"), Color("#ffd199"), Color("#d06a4c"), Color("#ea9062")]


## Both walls of the slot swing the same way at the same height, as if one flood
## had cut them, and every bed lies at one level right across the gap.
func _butte(at: Vector3, radius: Vector2, height: float, phase: float) -> void:
	_feet.append(LandmarkDressing.footprint(Vector2(at.x, at.z), radius))
	at.y = _ground(at)
	var low: PackedVector3Array = _ring(at, radius * 0.97, -0.07, 16, 0.66)
	var tops: Array[float] = [0.62, 1.02, 1.60, 1.95, 2.62, 3.02, 3.62, 4.05]
	var wide: Array[float] = [1.0, 0.91, 0.98, 0.88, 0.95, 0.85, 0.92, 0.84]
	var floor_m: float = 0.0
	for bed: int in tops.size():
		var top: float = minf(tops[bed], height)
		# A sliver of a bed at the top would look like a coin on the stack.
		if height - top < 0.25:
			top = height
		for step: int in 4:
			var up: float = lerpf(floor_m, top, [0.06, 0.30, 0.74, 1.0][step])
			var grow: float = wide[bed] * [0.95, 1.0, 0.99, 0.93][step]
			var sway: float = (0.15 * sin(up * 1.55) + 0.05 * up) * minf(height / 3.0, 1.0)
			var ring: PackedVector3Array = _ring(at + RIGHT * sway, radius * grow, up, 16, 0.66)
			for i: int in ring.size():
				var a: float = TAU * i / ring.size()
				var out: Vector3 = ring[i] - at - RIGHT * sway
				out.y = 0.0
				ring[i] += out * 0.05 * sin(3.0 * a + bed * 1.3 + phase)
				ring[i].y += 0.045 * sin(a + bed * 0.8 + phase) * minf(up, 1.0)
			_band(low, ring, CANYON[bed].darkened([0.16, 0.05, 0.0, 0.0][step]), up < 2.2)
			low = ring
		floor_m = top
		if top == height:
			break
	var middle := Vector3.ZERO
	for p: Vector3 in low:
		middle += p / low.size()
	_lid(low, middle + Vector3.UP * 0.06, ROCK[4].lerp(ROCK[2], 0.45))
	if height < 2.2:
		for i: int in low.size():
			UmbraCamp._tri(_hull, middle + Vector3.UP * 0.06, low[i], low[(i + 1) % low.size()], ROCK[2])


func _lookout(at: Vector3) -> void:
	_feet.append(LandmarkDressing.footprint(Vector2(at.x, at.z), Vector2(1.18, 0.32)))
	var rail: Vector3 = at + Vector3.UP * 0.94
	for x: float in [-1.04, 0.08, 1.04]:
		var foot: Vector3 = at + RIGHT * x
		var head: Vector3 = rail + RIGHT * x + Vector3.UP * 0.15
		_upright(foot, head, 0.105, WOOD)
		_bar(head, head + Vector3.UP * 0.05, 0.108, HONEY)
	for y: float in [-0.46, 0.0]:
		var center: Vector3 = rail + Vector3.UP * y + FRONT * 0.055
		_bar(center - RIGHT * 1.18, center + RIGHT * 1.18, 0.085, HONEY, true)
	var mount: Vector3 = rail + RIGHT * 0.57 + FRONT * 0.26
	var pivot: Vector3 = mount + Vector3.UP * 0.61
	_upright(mount, pivot, 0.074, INK)
	_bar(pivot - Vector3.UP * 0.23, pivot, 0.11, BRASS)
	var aim: Vector3 = (RIGHT + Vector3.UP * 0.48 + FRONT * 0.48).normalized()
	_bar(pivot - aim * 0.48, pivot + aim * 0.47, 0.14, HONEY)
	_bar(pivot - aim * 0.25, pivot + aim * 0.41, 0.175, BRASS)
	_bar(pivot + aim * 0.36, pivot + aim * 0.51, 0.217, BRASS)
	_bar(pivot + aim * 0.51, pivot + aim * 0.53, 0.167, Color("#235167"))
	_bar(pivot - aim * 0.52, pivot - aim * 0.39, 0.115, INK)
	var hook: Vector3 = rail - RIGHT * 0.51
	for turn: int in 3:
		var last := PackedVector3Array()
		for i: int in 17:
			var a: float = TAU * (i % 16) / 16
			var outward: Vector3 = RIGHT * cos(a) + Vector3.UP * sin(a)
			var p: Vector3 = hook + RIGHT * (0.22 + 0.024 * turn) * cos(a)
			p += Vector3.UP * (0.30 * sin(a) - 0.16 - turn * 0.022) + FRONT * (0.16 + turn * 0.058)
			var ring := PackedVector3Array()
			for j: int in 6:
				var b: float = TAU * j / 6
				ring.append(p + (outward * cos(b) + FRONT * sin(b)) * 0.038)
			if i > 0:
				_band(last, ring, CREAM if turn == 1 else BRASS, true)
			last = ring
	_bar(hook + Vector3.UP * 0.13 - FRONT * 0.1, hook + Vector3.UP * 0.13 + FRONT * 0.3, 0.056, CREAM)


## Far canyon air in the gap, warm with dust. It thins out to nothing at the ground, at the top and toward both
## rocks, so it hangs in the distance and does not close the way through like a wall.
func _haze(at: Vector3) -> void:
	var haze := UmbraCamp._begin()
	var levels: Array[float] = [0.05, 0.7, 1.2, 1.7, 2.15, 2.6]
	var air: Array[Color] = [Color("#e3b7ae", 0.0), Color("#e6c1b4", 0.12), Color("#ecd0bf", 0.32), Color("#f2dfcc", 0.44), Color("#f4e3cb", 0.26), Color("#f6e6cb", 0.0)]
	var sides: Array[float] = [-0.76, -0.36, 0.0, 0.36, 0.76]
	var thick: Array[float] = [0.0, 0.75, 1.0, 0.75, 0.0]
	for i: int in levels.size() - 1:
		for side: int in sides.size() - 1:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				var up: float = levels[i + corner.y]
				var sway: float = 0.15 * sin(up * 1.55) + 0.05 * up
				var tint: Color = air[i + corner.y]
				tint.a *= thick[side + corner.x]
				haze.set_color(tint)
				haze.add_vertex(at + RIGHT * (sides[side + corner.x] - 0.08 + sway) + Vector3.UP * up)
	_accent(haze, "Haze")


func _accent(st: SurfaceTool, title: String, glow: bool = false) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	if glow:
		mat.emission_enabled = true
		mat.emission = OlympusLook.EMBER_ORANGE
		mat.emission_energy_multiplier = 0.45
	else:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st.generate_normals()
	st.set_material(mat)
	# Apart from the stonework, so that haze, embers and frost cast no shadow.
	var drawing := MeshInstance3D.new()
	drawing.name = title
	drawing.mesh = st.commit()
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(drawing)


static func olympus() -> Node3D:
	var art := RoadLandmarks.new()
	var pad: Vector3 = GameState.OLYMPUS_PAD
	art._posts(pad, [INK, Color("#676078"), INK, HONEY, RED, INK, Color("#918295")])
	# The free ground beside the terrace is 3.5 m wide, so the volcano is a little
	# smaller than its road deserves and leans its flows on the terrace's last step.
	art._shield(_at(Vector2(52.22, 59.78)))
	art._cairn(_at(Vector2(49.45, 59.05)))
	return art._finish("ShieldVolcano", pad)


## A round, low cone under a skin of cooled flows. Each flow has its own length and
## ends in a fat toe, and three of them still show a warm crack.
func _shield(at: Vector3) -> void:
	_feet.append(LandmarkDressing.footprint(Vector2(at.x, at.z), Vector2.ONE * 1.68))
	var sizes: Array[float] = [1.0, 0.99, 0.93, 0.85, 0.76, 0.67, 0.58, 0.50, 0.43, 0.375, 0.33, 0.27, 0.225]
	var levels: Array[float] = [-0.07, 0.15, 0.30, 0.43, 0.58, 0.76, 0.97, 1.20, 1.43, 1.62, 1.70, 1.66, 1.48]
	var toes: Array[float] = [0.96, 0.74, 0.90, 0.66, 1.0, 0.80, 0.70, 0.94, 0.78]
	var flows: int = toes.size()
	var each: int = 7
	var rings: Array[PackedVector3Array] = []
	for row: int in levels.size():
		var ring := PackedVector3Array()
		for i: int in flows * each:
			var flow: int = i / each
			var across: float = float(i % each) / each
			var hump: float = sin(PI * across)
			var angle: float = TAU * i / (flows * each) + 0.07 * sin(row * 0.75 + flow * 2.1) * (1.0 - sizes[row])
			# Rope folds: the hump swells and sinks a little on its way down.
			var rope: float = 0.75 + 0.25 * sin(row * 2.3 + flow)
			var over: float = smoothstep(toes[flow] + 0.05, toes[flow] - 0.10, sizes[row]) if row < 10 else 0.0
			var size: float = 1.68 * sizes[row] * (0.955 + 0.02 * sin(3.0 * angle)) + 0.075 * hump * over
			var p: Vector3 = at + Vector3(cos(angle), 0, sin(angle)) * size
			p.y = lerpf(_ground(p), at.y, smoothstep(0.0, 1.0, levels[row])) + levels[row]
			if row > 0:
				p.y += 0.12 * hump * over * rope + 0.02 * sin(4.0 * angle)
			ring.append(p)
		rings.append(ring)
	var dark := Color("#4d4458")
	var light := Color("#8a7a88")
	for row: int in range(1, rings.size()):
		for i: int in flows * each:
			var j: int = (i + 1) % (flows * each)
			var hump: float = sin(PI * (i % each + 0.5) / each)
			var tone: Color = dark.lerp(light, 0.10 + 0.40 * hump + 0.05 * sin(i / each * 2.7))
			if row >= 9:
				tone = tone.lerp(Color("#d8683f"), [0.12, 0.35, 0.65, 0.9][row - 9])
			for corner: Vector3 in [rings[row - 1][i], rings[row - 1][j], rings[row][j], rings[row - 1][i], rings[row][j], rings[row][i]]:
				_st.set_color(tone)
				_st.add_vertex(corner)
				if row <= 8:
					_hull.set_color(tone)
					_hull.add_vertex(corner)
	_solid = true
	var embers := UmbraCamp._begin()
	var last: PackedVector3Array = rings[-1]
	var pool: Vector3 = at + Vector3.UP * 1.50
	for i: int in last.size():
		UmbraCamp._tri(embers, pool, last[i], last[(i + 1) % last.size()], OlympusLook.EMBER_ORANGE)
	# The cracks run down the seams that face the camera, thinner as they cool.
	for crack: Vector2i in [Vector2i(0, 4), Vector2i(1, 2), Vector2i(2, 5)]:
		var seam: int = crack.x * each
		for row: int in range(crack.y, rings.size() - 1):
			var lift := Vector3.UP * 0.02
			var thin: float = clampf((row - crack.y) * 0.22, 0.0, 0.8)
			var thick: float = clampf((row + 1 - crack.y) * 0.22, 0.0, 0.8)
			var back: int = posmod(seam - 1, last.size())
			var a: Vector3 = rings[row][seam].lerp(rings[row][back], thin) + lift
			var b: Vector3 = rings[row][seam].lerp(rings[row][seam + 1], thin) + lift
			var c: Vector3 = rings[row + 1][seam].lerp(rings[row + 1][seam + 1], thick) + lift
			var d: Vector3 = rings[row + 1][seam].lerp(rings[row + 1][back], thick) + lift
			var heat: Color = OlympusLook.EMBER_ORANGE.darkened(0.45 * (1.0 - float(row) / rings.size()))
			UmbraCamp._tri(embers, a, b, c, heat)
			UmbraCamp._tri(embers, a, c, d, heat)
	_accent(embers, "Embers", true)


func _cairn(at: Vector3) -> void:
	_feet.append(LandmarkDressing.footprint(Vector2(at.x, at.z), Vector2.ONE * 0.68))
	var tones: Array[Color] = [Color("#706173"), Color("#aa8677"), Color("#776779"), Color("#dab492")]
	var low: PackedVector3Array = _ring(at, Vector2(0.58, 0.46), -0.07, 10)
	for stone: int in 4:
		var center: Vector3 = at + RIGHT * (0.046 * sin(stone * 4.0))
		for j: int in 3:
			var size: float = (0.65 - stone * 0.105) * (1.0 if j == 1 else 0.78)
			var ring: PackedVector3Array = _ring(center, Vector2(size, size * 0.78), stone * 0.31 + (j + 1) * 0.103, 10)
			_band(low, ring, tones[stone].darkened(0.12 if j == 0 else 0.0), true)
			low = ring
	_lid(low, at + Vector3.UP * 1.29, tones[-1])
	var top: Vector3 = at + Vector3.UP * 2.72
	_bar(at + Vector3.UP * 1.20, top, 0.046, WOOD, true)
	_bar(top, top + Vector3.UP * 0.1, 0.07, BRASS)
	var point: Vector3 = top + RIGHT * 0.99 - Vector3.UP * 0.26 + FRONT * 0.19
	var hem: Vector3 = top - Vector3.UP * 0.56
	UmbraCamp._tri(_st, top, point, hem, RED)
	UmbraCamp._tri(_st, top, hem, point, RED)
	for side: float in [-1.0, 1.0]:
		var foot: Vector3 = at + FRONT * 0.47 - RIGHT * side * 0.53
		var tip: Vector3 = at + FRONT * 0.39 + RIGHT * side * 0.68 + Vector3.UP * 1.72
		_upright(foot, tip, 0.048, CREAM)
		_bar(tip.lerp(foot, 0.14), tip, 0.071, RED)


class PolarGate:
	extends Node3D

	func refresh() -> void:
		for child: Node in get_children():
			child.free()
		add_child(RoadLandmarks._markers())


static func polar() -> Node3D:
	var gate := PolarGate.new()
	gate.name = "PolarLandmark"
	gate.refresh()
	GameState.world_seed_changed.connect(gate.refresh, CONNECT_DEFERRED)
	return gate


static func _markers() -> Node3D:
	var art := RoadLandmarks.new()
	var pad: Vector3 = GameState.POLAR_PAD
	var ice: Color = PolarLook.ICE_PALE_BLUE
	var snow: Color = PolarLook.SNOW_WHITE
	art._posts(pad, [PolarLook.ICE_DEEP_BLUE, ice, ice, RED, snow, ice, snow])
	# Flexible markers on the uphill shoulder, like the gate posts. The first
	# straddles the turn onto the short paved sill.
	var pole := Vector2(-72.6, 26.16)
	for i: int in 4:
		art._pole(_at(pole))
		pole += Vector2(2.74, -1.22) if i == 0 else Vector2(2.4, -1.8)
	# The west hill's undiggable collar moves with its rock.
	for rock: Vector2i in HillDressing.rocks():
		if absi(rock.x + 65) <= 4 and absi(rock.y - 15) <= 4:
			art._ice(Vector2(rock))
			break
	return art._finish("IceFan", pad)


func _pole(at: Vector3) -> void:
	_feet.append(LandmarkDressing.footprint(Vector2(at.x, at.z), Vector2.ONE * 0.12))
	var low: PackedVector3Array = _ring(at, Vector2.ONE * 0.083, -0.055, 8)
	for i: int in 7:
		var next: PackedVector3Array = _ring(at, Vector2.ONE * (0.083 if i < 6 else 0.12), 0.22 * (i + 1), 8)
		_band(low, next, RED if i % 2 == 0 else PolarLook.SNOW_WHITE)
		low = next
	_lid(low, at + Vector3.UP * 1.61, PolarLook.SNOW_WHITE)


## Where the ice may grow round the rock, best first: x and z from the rock's middle,
## half its width, and its height. The first list has the big spire and the sled in
## plain view on the rock's west side. The others are for the seeds that push the
## rock toward the kept lane, and stay behind it [PLACEHOLDER].
const ICE: Array[Array] = [
	[[-2.42, 0.42, 0.45, 3.5], [-2.38, -0.92, 0.40, 2.55], [-2.30, -2.25, 0.44, 3.1], [0.45, -2.38, 0.42, 2.45], [1.52, -2.45, 0.34, 1.35]],
	[[-2.35, -2.35, 0.48, 3.5], [-2.42, -1.35, 0.40, 2.6], [-1.35, -2.42, 0.40, 2.9], [-2.55, -0.50, 0.32, 1.7], [-0.50, -2.55, 0.32, 1.9]],
	[[-2.66, -2.57, 0.31, 3.4], [-2.42, -2.80, 0.17, 1.5], [-2.81, -2.41, 0.16, 2.5], [-2.39, -2.55, 0.14, 0.9], [-2.62, -2.82, 0.15, 2.1]],
]
## Solid feet keep this far from the lanes, as they do from the road.
const LANE_CLEAR_M: float = 1.2
static var _lane: Dictionary[Vector2i, bool] = {}


## Whether a round foot stays outside the ground the farm keeps free for driving.
static func _clear_foot(at: Vector2, radius: float) -> bool:
	if _lane.is_empty():
		BigScatter.mark_keep_clear(_lane)
	var reach: float = radius + LANE_CLEAR_M
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			var cell: Vector2i = Terrain.cell_at(at) + Vector2i(x, z)
			var low := Vector2(cell * Terrain.CELL_M)
			if _lane.has(cell) and at.distance_to(at.clamp(low, low + Vector2.ONE * Terrain.CELL_M)) < reach:
				return false
	return true


func _ice(rock: Vector2) -> void:
	var spires: Array = ICE[-1]
	for list: Array in ICE:
		if list.all(func(spire: Array) -> bool: return _clear_foot(rock + Vector2(spire[0], spire[1]), spire[2] * 1.08)):
			spires = list
			break
	var middle := Vector2.ZERO
	for i: int in spires.size():
		var off := Vector2(spires[i][0], spires[i][1])
		middle += (rock + off) / spires.size()
		# They fan out along the rock's two sides, so no tip hangs over ground that can be built on.
		var fan: float = clampf((off.x - off.y) * 0.45, -1.0, 1.0)
		var lean: Vector3 = (Vector3.RIGHT if fan > 0.0 else Vector3.FORWARD) * fan * 0.13 * spires[i][3]
		_spire(_at(rock + off), lean, spires[i][2], spires[i][3], i)
	var big := Vector3(rock.x + spires[0][0], 0, rock.y + spires[0][1])
	var open: bool = spires == ICE[0]
	# The tightest corner has no room for the sled.
	if spires != ICE[-1]:
		_sled(big, spires[0][2], Vector3(0.10, 0, 0.995).normalized() if open else FRONT, 1.0 if open else 0.5)
	_frost(middle if not open else rock - Vector2(0.95, 0.95), 3.0 if open else 2.1)


## Six sides, a soft belly and a melted tip, with every other face a shade lighter.
func _spire(at: Vector3, lean: Vector3, width: float, height: float, turn: int) -> void:
	_feet.append(LandmarkDressing.footprint(Vector2(at.x, at.z), Vector2.ONE * width))
	var levels: Array[float] = [0.0, 0.10, 0.45, 0.78, 0.89, 0.96, 1.0]
	var sizes: Array[float] = [0.94, 1.0, 0.98, 0.90, 0.68, 0.40, 0.17]
	var colors: Array[Color] = [PolarLook.ICE_DEEP_BLUE, Color("#6cc6ec"), Color("#9be2f4"),
			PolarLook.ICE_PALE_BLUE, PolarLook.ICE_WHITE, PolarLook.SNOW_WHITE]
	var last := PackedVector3Array()
	for j: int in levels.size():
		var ring := PackedVector3Array()
		for i: int in 12:
			# Two points to a corner, so the long edges are cut and not sharp.
			var a: float = TAU * (i / 2 + (0.13 if i % 2 else -0.13)) / 6.0 + turn * 0.7
			var p: Vector3 = at + lean * levels[j] + Vector3(cos(a), 0, sin(a)) * width * sizes[j]
			# The tip is cut at a slant like a real crystal.
			p.y = (_ground(p) - 0.065) if j == 0 else at.y + height * levels[j] + 0.62 * width * sin(a + 1.0 + turn) * smoothstep(0.4, 0.9, levels[j]) * sizes[j]
			ring.append(p)
		if j > 0:
			var solid: bool = height * levels[j - 1] < 2.0
			for i: int in 12:
				var k: int = (i + 1) % 12
				var tone: Color = colors[j - 1]
				tone = tone.lightened(0.28) if i % 2 == 0 else tone.darkened(0.07 * (i / 2 % 3))
				for corner: Vector3 in [last[i], last[k], ring[k], last[i], ring[k], ring[i]]:
					_st.set_color(tone)
					_st.add_vertex(corner)
					if solid:
						_hull.set_color(tone)
						_hull.add_vertex(corner)
		last = ring
	_solid = true
	_lid(last, at + lean + Vector3.UP * (height + 0.01), PolarLook.SNOW_WHITE)


## Leaning on the biggest spire: `way` points from the ice to its feet.
func _sled(ice: Vector3, width: float, way: Vector3, size: float) -> void:
	var across: Vector3 = way.cross(Vector3.UP).normalized()
	var foot: Vector3 = ice + way * (width + 0.72 * size)
	_feet.append(LandmarkDressing.footprint(Vector2(foot.x, foot.z), Vector2.ONE * 0.31 * size))
	var shoulder: Vector3 = ice + way * (width + 0.24)
	var half: Vector3 = across * 0.31 * size
	var tall: float = 1.62 * size
	for side: float in [-1.0, 1.0]:
		var base: Vector3 = foot + half * side
		base.y = _ground(base)
		var head: Vector3 = shoulder + half * side
		head.y = _ground(ice) + tall
		_upright(base, head, 0.055 * size, RED)
		var curl: Vector3 = head + (way * 0.16 + Vector3.UP * 0.17) * size
		_bar(head, curl, 0.055 * size, RED)
		_bar(curl, curl + (way * 0.20 - Vector3.UP * 0.05) * size, 0.055 * size, RED)
	foot.y = _ground(foot)
	shoulder.y = _ground(ice) + tall
	for i: int in 6:
		var p: Vector3 = foot.lerp(shoulder, 0.16 + 0.135 * i) + way * 0.05 * size
		var plank := Vector2(0.035, 0.085) * size
		UmbraCamp._tube(_st, p - half * 1.25, p + half * 1.25, plank, WOOD if i % 2 else HONEY)
		UmbraCamp._tube(_hull, p - half * 1.25, p + half * 1.25, plank, WOOD)


## Snow blown in round the ice: thick and white in the middle, thin at a ragged rim.
func _frost(center: Vector2, reach: float) -> void:
	var frost := UmbraCamp._begin()
	var shares: Array[float] = [0.0, 0.40, 0.66, 0.84, 1.0]
	var cover: Array[float] = [0.96, 0.94, 0.86, 0.46, 0.0]
	var last := PackedVector3Array()
	for j: int in shares.size():
		var ring := PackedVector3Array()
		for i: int in 36:
			var a: float = TAU * i / 36
			var wave: float = 0.88 + 0.08 * sin(a * 5.0 + 0.6) + 0.05 * sin(a * 8.0)
			ring.append(_at(center + Vector2.from_angle(a) * reach * shares[j] * wave) + Vector3.UP * 0.034)
		if j > 0:
			for i: int in ring.size():
				var k: int = (i + 1) % ring.size()
				for corner: Array in [[last[i], j - 1], [ring[k], j], [last[k], j - 1], [last[i], j - 1], [ring[i], j], [ring[k], j]]:
					frost.set_color(Color(PolarLook.FLOOR_SNOW, cover[corner[1]]))
					frost.add_vertex(corner[0])
		last = ring
	_accent(frost, "Frost")
