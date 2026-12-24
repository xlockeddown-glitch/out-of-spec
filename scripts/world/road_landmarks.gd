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
var _mesh := ArrayMesh.new()


static func _ground(p: Vector3) -> float:
	return Terrain.height(Vector2(p.x, p.z), {}, true)


static func _at(p: Vector2) -> Vector3:
	return ClaimPatch.ground(p)


func _finish(title: String, pad: Vector3 = Vector3.ZERO) -> Node3D:
	_root.name = title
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
	drawing.mesh = _st.commit(_mesh)
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


## Only the drawings in the two rows are replaced. The culvert keeps its deck
## and hint, and the low banks leave the stream bed open underneath it.
static func ledges(world: Node3D) -> void:
	var art := RoadLandmarks.new()
	for row: String in ["PlateauRim", "Gulch"]:
		var rim: bool = row == "PlateauRim"
		for tile: Node3D in world.get_node(row).get_children():
			if tile.name == &"CulvertBridge":
				continue
			tile.hide()
			var at := Vector2(tile.position.x, tile.position.z)
			var phase: float = at.x * 3.7
			if rim:
				art._ledge(at + Vector2(0, 0.17 * sin(phase)), Vector2(0.80 + 0.10 * sin(phase), 0.69 + 0.08 * cos(phase)), 1.79 + 0.21 * cos(phase), phase)
			else:
				for side: float in [-1.0, 1.0]:
					art._ledge(at + Vector2(0, side * (0.61 + 0.06 * sin(phase))), Vector2(0.80 + 0.11 * cos(phase + side), 0.29), 0.65 + 0.10 * sin(phase + side), phase + side)
	world.add_child(art._finish("YardLedges"))


func _ledge(at: Vector2, radius: Vector2, height: float, phase: float) -> void:
	var last := PackedVector3Array()
	var beds: int = 3 + int(cos(phase) > 0.0) if height > 1.0 else 2
	for row: int in beds * 3 + 1:
		var t: float = float(row) / (beds * 3)
		var grow: float = [0.91, 1.0, 0.985][row % 3] - (0.17 + 0.09 * cos(phase)) * t
		var ring := PackedVector3Array()
		for i: int in 12:
			var angle: float = TAU * i / 12
			var v := Vector2.from_angle(angle)
			var edge := Vector2(signf(v.x) * pow(absf(v.x), 0.64), signf(v.y) * pow(absf(v.y), 0.64))
			var ripple: float = 0.052 * sin(3 * angle + phase) + 0.035 * sin(5 * angle + row * 0.47)
			var point: Vector2 = at + radius * (edge * (grow + ripple) + Vector2(0.15 * sin(phase), 0.25 * cos(phase)) * t)
			var lift: float = height * t * (1.0 + 0.12 * cos(angle + phase) + 0.035 * sin(3 * angle + t * 4.0))
			ring.append(_at(point) + Vector3.UP * (lift - (0.055 if row == 0 else 0.0)))
		if row > 0:
			var bed: int = (row - 1) / 3
			var tint: Color = ROCK[bed] if bed < beds - 1 else ROCK[5].lerp(ROCK[4], 0.42 + 0.38 * sin(phase))
			_band(last, ring, tint.darkened(0.19 if row % 3 == 1 else 0.04 + 0.04 * sin(phase)))
		last = ring
	_lid(last, _at(at) + Vector3.UP * (height + 0.045), ROCK[5].lerp(ROCK[4], 0.42 + 0.38 * sin(phase)))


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
	var at: Vector3 = _at(Vector2(83.48, 6.08))
	art._butte(at - RIGHT * 0.90, 3.35, -1.0)
	art._butte(at + RIGHT * 0.90, 4.08, 1.0)
	art._lookout(at + FRONT * 1.03)
	art._haze(at - FRONT * 0.84)
	return art._finish("SlotCanyon", pad)


func _butte(at: Vector3, height: float, side: float) -> void:
	at.y = _ground(at)
	var radius := Vector2(0.66, 0.59)
	var low: PackedVector3Array = _ring(at, radius, -0.07, 12, 0.64)
	for bed: int in ROCK.size():
		var bend: float = 0.13 * sin(bed * 1.8) + 0.18 * side
		for step: int in 3:
			var t: float = (bed + (step + 1) / 3.0) / ROCK.size()
			var lip: float = [0.95, 1.0, 0.92][step]
			var center: Vector3 = at + RIGHT * (bend * t + 0.24 * t * t)
			var ring: PackedVector3Array = _ring(center, radius * (lip - 0.09 * t), t * height, 12, 0.64)
			for i: int in ring.size():
				ring[i].y += 0.065 * sin(TAU * i / ring.size() + bed * 0.52 + side)
			_band(low, ring, ROCK[bed].darkened(0.20 if step == 0 else 0.0), bed < 4)
			low = ring
	_lid(low, at + RIGHT * 0.28 + Vector3.UP * (height + 0.08), ROCK[-1])


func _lookout(at: Vector3) -> void:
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


func _haze(at: Vector3) -> void:
	var haze := UmbraCamp._begin()
	var a: Vector3 = at - RIGHT * 0.57
	var b: Vector3 = at + RIGHT * 0.57
	var lift: Vector3 = Vector3.UP * 3.35
	for point: Vector3 in [a, a + lift, b + lift, a, b + lift, b]:
		haze.set_color(Color("#bdeaff", 0.88 if point.y < at.y + 1 else 0.0))
		haze.add_vertex(point)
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
	# Each accent needs its own blend or emission state but shares the mesh.
	st.set_material(mat)
	st.commit(_mesh)
	_mesh.surface_set_name(_mesh.get_surface_count() - 1, title)


static func olympus() -> Node3D:
	var art := RoadLandmarks.new()
	var pad: Vector3 = GameState.OLYMPUS_PAD
	art._posts(pad, [INK, Color("#676078"), INK, HONEY, RED, INK, Color("#918295")])
	# The permanent terrace's east shoulder is only two meters wide at the endcap.
	art._shield(_at(Vector2(52.65, 59.76)))
	art._cairn(_at(Vector2(50.58, 59.76)))
	return art._finish("ShieldVolcano", pad)


func _shield(at: Vector3) -> void:
	var sizes: Array[float] = [1.0, 0.98, 0.90, 0.76, 0.61, 0.49, 0.42, 0.33, 0.28]
	var levels: Array[float] = [-0.07, 0.23, 0.42, 0.65, 0.96, 1.36, 1.66, 1.74, 1.57]
	var basalt: Array[Color] = [INK, Color("#544660"), Color("#65546a"), Color("#443f56"),
			Color("#564a60"), Color("#716074"), Color("#9a6059"), Color("#d86539")]
	var last := PackedVector3Array()
	# Two ripples per fold. Build the relief into the slope so the solid
	# face follows even the outer edges of the cooled flows.
	var folds: Array[float] = [0.0, 0.0, 0.012, 0.074, 0.028, 0.079, 0.018, 0.0]
	for row: int in levels.size():
		var ring := PackedVector3Array()
		for i: int in 56:
			var angle: float = TAU * i / 56
			angle += 0.062 * sin(row * 1.2 + (i / 8) * 2.0) * sin(PI * (i % 8) / 8)
			var ridge: float = folds[i % 8] if row > 0 and row < 7 else 0.0
			var radius: float = sizes[row] * (0.963 + 0.024 * sin(5 * angle + row * 0.6) + ridge * 0.42)
			var p: Vector3 = at + Vector3(cos(angle) * 1.31, 0, sin(angle) * 1.73) * radius
			# Curl around the stepped end of the terrace.
			var setback: float = smoothstep(-0.65, 0.42, sin(angle)) * maxf(-cos(angle), 0.0)
			p.x += 0.79 * radius * setback * (1.0 - smoothstep(0.65, 1.5, levels[row]))
			p.y = lerpf(_ground(p), at.y, smoothstep(0.0, 1.2, levels[row])) + levels[row]
			p.y += 0.034 * sin(3.0 * angle + row * 0.46) + ridge
			ring.append(p)
		if row > 0:
			_band(last, ring, basalt[row - 1], row <= 6, row < 7)
		last = ring
	var pool := UmbraCamp._begin()
	for i: int in last.size():
		UmbraCamp._tri(pool, at + Vector3.UP * 1.6, last[i], last[(i + 1) % last.size()], OlympusLook.EMBER_ORANGE)
	_accent(pool, "Embers", true)


func _cairn(at: Vector3) -> void:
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
	var low: PackedVector3Array = _ring(at, Vector2.ONE * 0.083, -0.055, 8)
	for i: int in 7:
		var next: PackedVector3Array = _ring(at, Vector2.ONE * (0.083 if i < 6 else 0.12), 0.22 * (i + 1), 8)
		_band(low, next, RED if i % 2 == 0 else PolarLook.SNOW_WHITE)
		low = next
	_lid(low, at + Vector3.UP * 1.61, PolarLook.SNOW_WHITE)


func _ice(rock: Vector2) -> void:
	# At the closest shifts the clear strip clips the corner of the collar.
	# Pull the roots together there, keeping the height and spread of the tips.
	var room: float = -rock.x - rock.y
	var width: float = 0.35
	var span: float = 4.0
	if room < 48:
		span = 0.38
		width = 0.11
	elif room < 50:
		span = 1.12
		width = 0.25
	elif room < 52:
		span = 2.04 if rock.x < -68 else 2.64
	var center: Vector2 = rock - Vector2.ONE * (2.92 - width)
	var heights: Array[float] = [1.43, 2.72, 3.54, 2.16, 1.2]
	for i: int in 5:
		var side: float = (i - 2) * 0.5
		var wing := Vector2(maxf(side, 0), maxf(-side, 0))
		var at: Vector3 = _at(center + wing * span * 0.80)
		var lean := Vector3(wing.x, 0, wing.y) * span * 0.20
		var low: PackedVector3Array = _ring(at, Vector2.ONE * width, -0.065, 10)
		var colors: Array[Color] = [PolarLook.ICE_DEEP_BLUE, Color("#70c8ed"), Color("#95e1f2"),
				PolarLook.ICE_PALE_BLUE, PolarLook.ICE_WHITE, PolarLook.SNOW_WHITE]
		var levels: Array[float] = [0.13, 0.49, 0.77, 0.91, 0.97, 0.997]
		var sizes: Array[float] = [1.0, 0.92, 0.80, 0.71, 0.54, 0.27]
		for j: int in levels.size():
			var t: float = levels[j]
			var tip: Vector3 = at + lean * t
			var high: PackedVector3Array = _ring(tip, Vector2.ONE * width * sizes[j], heights[i] * t, 10, 0.85)
			_band(low, high, colors[j], j <= 3 or heights[i] < 1.8)
			low = high
		_lid(low, at + lean + Vector3.UP * heights[i], PolarLook.SNOW_WHITE)
	_sled(_at(center), width)
	_frost(center + Vector2.ONE * span * 0.24, span)


func _sled(at: Vector3, width: float) -> void:
	var foot: Vector3 = at + FRONT * width * 1.74 - RIGHT * width * 0.21
	var shoulder: Vector3 = at + FRONT * width * 0.85 + RIGHT * width * 0.32 + Vector3.UP * 1.59
	var half: Vector3 = RIGHT * width * 0.88
	for side: float in [-1.0, 1.0]:
		var base: Vector3 = foot + half * side
		var head: Vector3 = shoulder + half * side
		_upright(base, head, 0.05, RED)
		var curl: Vector3 = head + FRONT * 0.21 + Vector3.UP * 0.16
		_bar(head, curl, 0.05, RED)
		_bar(curl, curl + FRONT * 0.20 - Vector3.UP * 0.14, 0.049, RED)
	for i: int in 6:
		var p: Vector3 = foot.lerp(shoulder, 0.18 + 0.129 * i) + FRONT * 0.04
		var radius := Vector2(0.052, 0.092)
		UmbraCamp._tube(_st, p - half, p + half, radius, WOOD if i % 2 else HONEY)
		UmbraCamp._tube(_hull, p - half, p + half, radius, WOOD)


func _frost(center: Vector2, span: float) -> void:
	var frost := UmbraCamp._begin()
	var middle: Vector3 = _at(center) + Vector3.UP * 0.04
	var last := PackedVector3Array()
	for j: int in 5:
		var ring := PackedVector3Array()
		for i: int in 24:
			var a: float = TAU * i / 24
			var p: Vector2 = center + Vector2.from_angle(a) * Vector2.ONE * (span * 0.72 + 0.67) * (j + 1) * (0.18 + 0.019 * sin(a * 5))
			ring.append(_at(p) + Vector3.UP * 0.034)
		var inner := Color(PolarLook.FLOOR_SNOW, 0.82 * (1.0 - smoothstep(1.0, 5.0, j)))
		var outer := Color(PolarLook.FLOOR_SNOW, 0.82 * (1.0 - smoothstep(1.0, 5.0, j + 1)))
		for i: int in ring.size():
			var next: int = (i + 1) % ring.size()
			frost.set_color(inner)
			frost.add_vertex(middle if j == 0 else last[i])
			frost.set_color(outer)
			frost.add_vertex(ring[i])
			frost.add_vertex(ring[next])
			if j > 0:
				frost.add_vertex(ring[next])
				frost.set_color(inner)
				frost.add_vertex(last[next])
				frost.add_vertex(last[i])
		last = ring
	_accent(frost, "Frost")
