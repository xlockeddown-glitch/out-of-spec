class_name MoonGround
extends RefCounted
## The ground of the small worlds' hubs and of the moon cave (slice 468): one smooth mesh per
## place, with real bowls, rims and swells, falling away round its edge like a small moon instead of ending in a cut.
## Art only. The flat colliders, the painted trail and every stand spot stay where they were: where someone can walk
## the mesh keeps within WALK_LOW_M under the collider, and its light is worked out from a form BOOST times as deep, so
## a hollow reads as one without anybody hanging over it. Same seed, same ground, for host and guest.

const PHOBOS := &"phobos"
const DEIMOS := &"deimos"
const BELT := &"belt"
const ICE := &"ice"
const CAVE := &"cave"

## How far under the flat collider the walked ground may dip, and over it, m.
const WALK_LOW_M := -0.045
const WALK_HIGH_M := 0.004
## The form the light sees against the form that is there.
const BOOST := 18.0
## How much ground one turn of the grain covers, m.
const GRAIN_M := 11.0

## reach: half of the walked square, m. step: how far apart the points are. edge: where the ground starts to fall
## away (a rounded square, `bend` its corners). berm: the bank round a place with a solid rim.
## sun: the way to the hub's own sun. A place that has one gets MoonGroundForm's craters and drifts.
const LOOKS: Dictionary = {
	PHOBOS: { "reach": 34.5, "step": 0.46, "edge": 39.4, "bend": 5.0, "drop": 0.17, "berm": 0.0,
		"ground": Color(0.285, 0.285, 0.31), "light": Color(0.40, 0.39, 0.405), "hollow": Color(0.135, 0.14, 0.17), "rim": Color(0.53, 0.505, 0.50),
		"deep": Color(0.03, 0.028, 0.035), "swell": 1.5, "small": 26, "pebbles": 210, "salt": 11,
		"sun": Vector3(0.321, 0.766, 0.557) },
	DEIMOS: { "reach": 34.5, "step": 0.46, "edge": 39.4, "bend": 5.0, "drop": 0.17, "berm": 0.0,
		"ground": Color(0.40, 0.415, 0.445), "light": Color(0.50, 0.50, 0.505), "hollow": Color(0.265, 0.28, 0.33), "rim": Color(0.60, 0.575, 0.54),
		"deep": Color(0.035, 0.038, 0.05), "swell": 1.9, "small": 14, "pebbles": 130, "salt": 23,
		"sun": Vector3(-0.314, 0.669, 0.673) },
	BELT: { "reach": 24.2, "step": 0.40, "edge": 27.0, "bend": 7.0, "drop": 0.26, "berm": 1.25,
		"ground": Color(0.33, 0.285, 0.255), "light": Color(0.45, 0.385, 0.33), "hollow": Color(0.165, 0.145, 0.145), "rim": Color(0.55, 0.46, 0.385),
		"deep": Color(0.03, 0.026, 0.028), "swell": 1.6, "small": 18, "pebbles": 240, "salt": 37 },
	ICE: { "reach": 24.2, "step": 0.40, "edge": 27.0, "bend": 7.0, "drop": 0.24, "berm": 1.05,
		"ground": Color(0.67, 0.80, 0.87), "light": Color(0.86, 0.93, 0.96), "hollow": Color(0.42, 0.60, 0.70), "rim": Color(0.93, 0.97, 0.98),
		"deep": Color(0.05, 0.09, 0.14), "swell": 1.7, "small": 0, "pebbles": 90, "salt": 53 },
}
## The levelled place in the middle of the belt hub, and the frozen pool of the outer moon: middle and half sizes, m.
const COURT := Rect2(-17.0, -11.0, 30.0, 22.0)
const PACKED := Color(0.43, 0.405, 0.40)
const VEIN := Color(0.56, 0.38, 0.26)
const POOL := Color(0.21, 0.44, 0.57)
const POOL_DEEP := Color(0.13, 0.31, 0.46)
const POOL_CRACK := Color(0.42, 0.68, 0.80)
const TAN := Color(0.60, 0.53, 0.435)
const TAN_LIGHT := Color(0.70, 0.625, 0.52)

## Phobos' long grooves: how far from the middle each runs, and how wide it is, m.
const GROOVES: Array[Vector2] = [Vector2(-27.0, 0.9), Vector2(-19.5, 0.7), Vector2(9.0, 0.8), Vector2(16.5, 1.0), Vector2(22.0, 0.7), Vector2(31.0, 1.0)]
const GROOVE_WAY := Vector2(0.86, 0.51)

## The cave: the inner faces of its walls, m.
const CAVE_HALF := Vector2(11.45, 7.45)
const CAVE_STEP := 0.22
const CAVE_OUT_M := 3.4
const CAVE_FLOOR := Color(0.27, 0.47, 0.60)
const CAVE_FLOOR_LIGHT := Color(0.42, 0.64, 0.74)
const CAVE_ROCK := Color(0.25, 0.36, 0.49)
const CAVE_ROCK_LIGHT := Color(0.44, 0.59, 0.71)
const CAVE_DARK := Color(0.085, 0.10, 0.133)
const CAVE_ICE := Color(0.80, 0.94, 1.0)
const CAVE_LAMP := Color(0.30, 0.95, 0.90)
const CAVE_SUN := Vector3(-0.35, 0.72, 0.60)
const MOST_LAID := 8

## The lumps and the hole: a fixed few, the same in every world.
static var _made: Dictionary = {}
## The grounds laid last, oldest first. They change with the world and the depth, so only these few are kept.
static var _laid: Dictionary[String, ArrayMesh] = {}
static var _skin: StandardMaterial3D
static var _ice_skin: StandardMaterial3D


static func material(icy: bool = false) -> StandardMaterial3D:
	if _skin == null:
		_skin = StandardMaterial3D.new()
		_skin.vertex_color_use_as_albedo = true
		_skin.vertex_color_is_srgb = true
		_skin.roughness = 0.95
		_skin.albedo_texture = _grain()
		_ice_skin = _skin.duplicate()
		_ice_skin.roughness = 0.5
	return _ice_skin if icy else _skin


## Clean-edged patches of slightly darker soil, the same for every ground: the points of a mesh alone look blurred up
## close.
static func _grain() -> NoiseTexture2D:
	var spread: FastNoiseLite = _noise(5, 0.011)
	spread.fractal_octaves = 4
	var steps := Gradient.new()
	steps.offsets = PackedFloat32Array([0.0, 0.33, 0.36, 0.50, 0.53, 0.70, 0.73])
	steps.colors = PackedColorArray([Color(0.83, 0.83, 0.85), Color(0.83, 0.83, 0.85), Color(0.90, 0.90, 0.91), Color(0.90, 0.90, 0.91), Color(0.96, 0.96, 0.96), Color(0.96, 0.96, 0.96), Color.WHITE])
	var made := NoiseTexture2D.new()
	made.width = 512
	made.height = 512
	made.seamless = true
	made.generate_mipmaps = true
	made.noise = spread
	made.color_ramp = steps
	return made


## The ground of a hub. `pits` and `dust` are MoonPlans' (x, z, radius). The painted trail takes no notice of it: it is
## laid on what the hub's own flat parts say, which the ground never rises above where anyone walks.
static func add(parent: Node3D, place: StringName, pits: Array[Vector3], dust: Array[Vector3] = []) -> MeshInstance3D:
	var key: String = "%s:%s:%s" % [place, pits, dust]
	if not _laid.has(key):
		_keep(key, _hub_mesh(place, pits, dust))
	var ground := MeshInstance3D.new()
	ground.name = "Relief"
	ground.mesh = _laid[key]
	ground.material_override = material(place == ICE)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	unseen_by_trail(ground)
	parent.add_child(ground)
	return ground


static func _keep(key: String, mesh: ArrayMesh) -> void:
	while _laid.size() >= MOST_LAID:
		_laid.erase(_laid.keys()[0])
	_laid[key] = mesh


## Marks a node the trail survey must not read as a block or a step.
static func unseen_by_trail(node: Node3D) -> void:
	node.set_meta(ZoneTrailsOpen.GROUND_META, { "radius": 0.0, "top": 0.0, "stands": [] as Array[Vector3] })


static func _noise(salt: int, frequency: float) -> FastNoiseLite:
	var made := FastNoiseLite.new()
	made.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	made.seed = salt
	made.frequency = frequency
	made.fractal_octaves = 3
	return made


## The points along one side: even where people walk, wider and wider apart past the edge.
static func _axis(reach: float, step: float, out: float) -> PackedFloat32Array:
	var half := PackedFloat32Array([0.0])
	while half[-1] < reach:
		half.append(half[-1] + step)
	var wide: float = step
	while half[-1] < out:
		wide *= 1.13
		half.append(half[-1] + wide)
	var made := PackedFloat32Array()
	for i: int in range(half.size() - 1, 0, -1):
		made.append(-half[i])
	made.append_array(half)
	return made


## 0 in the middle of the levelled court, 1 at its (rounded, a little ragged) outline.
static func _court(x: float, z: float, ragged: float) -> float:
	var middle: Vector2 = COURT.get_center()
	var u: float = absf(x - middle.x) / (COURT.size.x * 0.5)
	var v: float = absf(z - middle.y) / (COURT.size.y * 0.5)
	return pow(pow(u, 3.2) + pow(v, 3.2), 1.0 / 3.2) + ragged * 0.22


## How high the walked ground lies for a form of `form` m.
static func walked(form: float) -> float:
	return clampf(form / BOOST - 0.02, WALK_LOW_M, WALK_HIGH_M)


static func _hub_mesh(place: StringName, pits: Array[Vector3], dust: Array[Vector3]) -> ArrayMesh:
	var look: Dictionary = LOOKS[place]
	var reach: float = look["reach"]
	var edge: float = look["edge"]
	var salt: int = look["salt"]
	var axis: PackedFloat32Array = _axis(edge + 1.5, look["step"], edge + 11.0)
	var n: int = axis.size()
	var broad: FastNoiseLite = _noise(salt, 0.035)
	var fine: FastNoiseLite = _noise(salt + 1, 0.16)
	# The form (m, as deep as it looks), how much of it is hollow and rim.
	var worn: bool = look.has("sun")
	var field := MoonGroundForm.Field.new(axis, reach) if worn else null
	var form := PackedFloat32Array()
	var hollow := PackedFloat32Array()
	var rim := PackedFloat32Array()
	form.resize(n * n)
	hollow.resize(n * n)
	rim.resize(n * n)
	var tan_dust := PackedFloat32Array()  # how much laid dust covers a point, and how light and thick it lies
	var heap := PackedFloat32Array()
	tan_dust.resize(n * n)
	heap.resize(n * n)
	var grit := PackedFloat32Array()
	grit.resize(n * n)
	var swell: float = look["swell"]
	for j: int in n:
		for i: int in n:
			grit[j * n + i] = fine.get_noise_2d(axis[i], axis[j])
			form[j * n + i] = swell * broad.get_noise_2d(axis[i], axis[j]) + 0.16 * grit[j * n + i]
	# The planned craters, then a few small ones of the ground's own.
	var bowls: Array[Vector3] = pits.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = salt * 7919 + hash(pits)
	for _k: int in int(look["small"]):
		var small := Vector3(rng.randf_range(-reach, reach), rng.randf_range(-reach, reach), lerpf(1.1, 2.4, pow(rng.randf(), 2.0)))
		if place != BELT or not COURT.has_point(Vector2(small.x, small.y)):
			bowls.append(small)
	if worn:
		for i: int in bowls.size():
			MoonGroundForm.crater(field, bowls[i], look["sun"], 1.0 if i < pits.size() else 0.5, fine)
		for pool: Vector3 in dust:
			MoonGroundForm.drift(axis, tan_dust, heap, form, pool, broad, fine)
	else:
		for bowl: Vector3 in bowls:
			var deep: float = 0.44 * bowl.z
			for j: int in range(axis.bsearch(bowl.y - bowl.z * 1.7), axis.bsearch(bowl.y + bowl.z * 1.7)):
				for i: int in range(axis.bsearch(bowl.x - bowl.z * 1.7), axis.bsearch(bowl.x + bowl.z * 1.7)):
					var off: float = Vector2(axis[i] - bowl.x, axis[j] - bowl.y).length() / bowl.z
					off *= 1.0 + 0.10 * fine.get_noise_2d(axis[i] * 1.6 + 40.0, axis[j] * 1.6)
					var k: int = j * n + i
					var lip: float = exp(-pow((off - 1.06) / 0.14, 2.0))
					form[k] += deep * (-1.0 + smoothstep(0.32, 1.0, off)) + 0.36 * deep * lip
					hollow[k] = maxf(hollow[k], 1.0 - smoothstep(0.70, 0.95, off))
					rim[k] = maxf(rim[k], lip)
	if place == PHOBOS:
		for j: int in n:
			for i: int in n:
				var at := Vector2(axis[i], axis[j])
				var across: float = at.dot(GROOVE_WAY) + 2.2 * broad.get_noise_2d(at.x * 0.5, at.y * 0.5)
				for groove: Vector2 in GROOVES:
					var off: float = (across - groove.x) / groove.y
					if absf(off) < 2.4:
						# A groove is a string of soft pits, deeper here and shallower there.
						var along: float = at.dot(GROOVE_WAY.orthogonal())
						var much: float = exp(-off * off) * (0.62 + 0.38 * sin(along * 1.15 + groove.x)) * smoothstep(-0.25, 0.1, broad.get_noise_2d(along * 0.8, groove.x * 9.0))
						form[j * n + i] -= 0.34 * much
						hollow[j * n + i] = maxf(hollow[j * n + i], 0.55 * much)
	var verts := PackedVector3Array()
	var light := PackedFloat32Array()  # the height the light sees
	var tints := PackedColorArray()
	verts.resize(n * n)
	light.resize(n * n)
	tints.resize(n * n)
	var bare := PackedColorArray()  # the tint and the form without craters
	var level := PackedFloat32Array()
	bare.resize(n * n)
	level.resize(n * n)
	var bend: float = look["bend"]
	var berm: float = look["berm"]
	var ground: Color = look["ground"]
	var bright: Color = look["light"]
	for j: int in n:
		for i: int in n:
			var k: int = j * n + i
			var x: float = axis[i]
			var z: float = axis[j]
			var rough: float = grit[k]
			var wide: float = broad.get_noise_2d(x + 200.0, z)
			var f: float = form[k]
			var tint: Color = ground.lerp(bright, smoothstep(-0.40, 0.55, wide + 0.6 * rough))
			if place == BELT or place == ICE:
				var court: float = _court(x, z, wide + 0.5 * rough)
				var on: float = 1.0 - smoothstep(0.965, 1.01, court)
				var shore: float = exp(-pow((court - 1.045) / 0.04, 2.0))
				if place == ICE:
					f = lerpf(f, 0.05 * f - 0.25, on) + 0.34 * shore
					tint = tint.lerp(POOL_DEEP.lerp(POOL, smoothstep(0.25, 0.95, court + 0.7 * wide)), on).lerp(look["rim"], 0.85 * shore)
				else:
					f = lerpf(f, 0.22 * f + 0.10, on) + 0.10 * shore
					tint = tint.lerp(PACKED.lightened(0.10 * wide).darkened(maxf(0.0, -0.25 * rough)), 0.86 * on)
			tint = tint.lerp(look["hollow"], 0.55 * hollow[k]).lerp(look["rim"], 0.70 * rim[k])
			tint = tint.darkened(clampf(-0.30 * rough, 0.0, 0.18))
			if worn:
				var at_field: int = (j * field.wide + i) * 2
				if tan_dust[k] > 0.0:
					tint = tint.lerp(TAN.lerp(TAN_LIGHT, heap[k]), tan_dust[k])
				bare[k] = tint
				level[k] = f
				if field.crest[at_field] > 0.0:  # a crater reaches here
					tint = MoonGroundForm.paint(field, at_field, tint, look)
					f += field.form[at_field]
			var low: float = walked(f)
			var apart: float = maxf(absf(x), absf(z)) - reach
			var y: float = low
			var seen: float = f
			if apart > 0.0:
				var free: float = smoothstep(0.0, 1.6, apart)
				var bank: float = berm * (0.92 + 1.1 * broad.get_noise_2d(x * 2.6, z * 2.6)) * smoothstep(0.0, 1.35, apart)
				var out: float = pow(pow(absf(x), bend) + pow(absf(z), bend), 1.0 / bend) + 3.0 * broad.get_noise_2d(x * 0.8 + 70.0, z * 0.8)
				var fall: float = maxf(0.0, out - edge)
				y = lerpf(low, f * 0.8 * exp(-fall * 0.25), free) + bank - float(look["drop"]) * fall * fall
				seen = lerpf(seen, y, free)
				if berm > 0.0:
					tint = tint.lerp(bright if place == BELT else look["rim"], 0.5 * clampf(bank, 0.0, 1.0))
				tint = tint.lerp(look["deep"], smoothstep(0.0, 7.5, fall))
			verts[k] = Vector3(x, y, z)
			light[k] = seen
			tints[k] = tint
	var normals := PackedVector3Array()
	normals.resize(n * n)
	for j: int in n:
		for i: int in n:
			var i0: int = maxi(i - 1, 0)
			var i1: int = mini(i + 1, n - 1)
			var j0: int = maxi(j - 1, 0)
			var j1: int = mini(j + 1, n - 1)
			normals[j * n + i] = Vector3(-(light[j * n + i1] - light[j * n + i0]) / (axis[i1] - axis[i0]), 1.0,
					-(light[j1 * n + i] - light[j0 * n + i]) / (axis[j1] - axis[j0])).normalized()
	var index := PackedInt32Array()
	if worn:
		MoonGroundForm.weave(verts, normals, tints, index, field, bare, level, look)
	else:
		_weave(index, n, n)
	# Stones and cracks lie on the same mesh, so all of it is one draw.
	var stones := 0
	while stones < int(look["pebbles"]):
		stones += 1
		var at := Vector2(rng.randf_range(-reach, reach), rng.randf_range(-reach, reach))
		var size: float = lerpf(0.07, 0.24, pow(rng.randf(), 2.2))
		if place == ICE and _court(at.x, at.y, 0.0) < 1.12:
			continue
		_stone(verts, normals, tints, index, Vector3(at.x, -0.02, at.y), size, ground.lerp(look["rim"], rng.randf_range(0.15, 0.8)), rng)
	for pool: Vector3 in dust:
		MoonGroundForm.grains(verts, normals, tints, index, axis, tan_dust, pool, TAN, reach)
	if place == ICE:
		for _k: int in 9:
			var from := Vector2(rng.randf_range(-13.0, 9.0), rng.randf_range(-8.0, 8.0))
			_crack(verts, normals, tints, index, from, rng.randf_range(0.0, TAU), rng.randi_range(5, 11), rng.randf_range(0.035, 0.075), POOL_CRACK, rng, 0.95)
	elif place == BELT:
		for _k: int in 7:
			var from := Vector2(rng.randf_range(-22.0, 22.0), rng.randf_range(-22.0, 22.0))
			_crack(verts, normals, tints, index, from, rng.randf_range(0.0, TAU), rng.randi_range(5, 9), rng.randf_range(0.07, 0.15), VEIN, rng, 0.0)
		for _k: int in 8:
			var from := Vector2(rng.randf_range(-14.0, 10.0), rng.randf_range(-8.0, 8.0))
			_crack(verts, normals, tints, index, from, rng.randf_range(0.0, TAU), rng.randi_range(3, 7), rng.randf_range(0.04, 0.08), look["hollow"], rng, 0.9)
	return _arrays(verts, normals, tints, index)


static func _arrays(verts: PackedVector3Array, normals: PackedVector3Array, tints: PackedColorArray, index: PackedInt32Array) -> ArrayMesh:
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = verts
	parts[Mesh.ARRAY_NORMAL] = normals
	parts[Mesh.ARRAY_COLOR] = tints
	var over := PackedVector2Array()
	for at: Vector3 in verts:
		over.append(Vector2(at.x, at.z) / GRAIN_M)
	parts[Mesh.ARRAY_TEX_UV] = over
	parts[Mesh.ARRAY_INDEX] = index
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return made


## The triangles of a `wide` by `deep` field of points, seen from above.
static func _weave(index: PackedInt32Array, wide: int, deep: int, first: int = 0) -> void:
	for j: int in deep - 1:
		for i: int in wide - 1:
			var a: int = first + j * wide + i
			# Cut the other way every second square, so no slanted grain shows.
			if (i + j) % 2 == 0:
				index.append_array([a, a + 1, a + wide, a + 1, a + wide + 1, a + wide])
			else:
				index.append_array([a, a + 1, a + wide + 1, a, a + wide + 1, a + wide])


## A small round stone, half in the ground.
static func _stone(verts: PackedVector3Array, normals: PackedVector3Array, tints: PackedColorArray, index: PackedInt32Array,
		at: Vector3, size: float, tint: Color, rng: RandomNumberGenerator) -> void:
	var first: int = verts.size()
	var turn: float = rng.randf_range(0.0, TAU)
	var long: float = rng.randf_range(0.75, 1.35)
	for ring: int in 2:
		for i: int in 6:
			var way := Vector3(cos(turn + TAU * i / 6.0) * long, 0.0, sin(turn + TAU * i / 6.0) / long) * rng.randf_range(0.85, 1.1)
			verts.append(at + way * size * (1.0 if ring == 0 else 0.68) + Vector3.UP * size * 0.5 * ring)
			normals.append((way.normalized() * (1.0 if ring == 0 else 0.7) + Vector3.UP * (0.25 if ring == 0 else 0.8)).normalized())
			tints.append(tint.darkened(0.35) if ring == 0 else tint)
	verts.append(at + Vector3.UP * size * 0.66)
	normals.append(Vector3.UP)
	tints.append(tint.lightened(0.06))
	for i: int in 6:
		var next: int = (i + 1) % 6
		index.append_array([first + i, first + next, first + 6 + i, first + next, first + 6 + next, first + 6 + i,
				first + 6 + i, first + 6 + next, first + 12])


## A wandering line, thin at both ends, laid just over the ground. `held`: over 0, it stays this far inside the court.
static func _crack(verts: PackedVector3Array, normals: PackedVector3Array, tints: PackedColorArray, index: PackedInt32Array,
		from: Vector2, way: float, steps: int, wide: float, tint: Color, rng: RandomNumberGenerator, held: float) -> void:
	var first: int = verts.size()
	var at: Vector2 = from
	var laid := 0
	for i: int in steps + 1:
		if held > 0.0 and _court(at.x, at.y, 0.0) > held:
			break
		if absf(at.x) > 23.6 or absf(at.y) > 23.6:
			break
		var side: Vector2 = Vector2.from_angle(way + PI * 0.5) * wide * sin(PI * clampf((i + 0.12) / (steps + 0.24), 0.0, 1.0))
		for sign: float in [-1.0, 1.0]:
			verts.append(Vector3(at.x + side.x * sign, 0.009, at.y + side.y * sign))
			normals.append(Vector3.UP)
			tints.append(tint)
		laid += 1
		way += rng.randf_range(-0.55, 0.55)
		at += Vector2.from_angle(way) * rng.randf_range(0.7, 1.5)
	for i: int in laid - 1:
		var a: int = first + i * 2
		index.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])


# --- loose rock and drifts --------------------------------------------------------

## A rounded boulder (or, `flat`, a soft low drift) that fills a box of 1 x 1 x 1 round its middle, so it goes where a
## box of any size went. A few shapes, shared by every one there is.
static func lump(which: int, flat: bool) -> ArrayMesh:
	which = posmod(which, 5)
	var key: String = "lump:%d:%s" % [which, flat]
	if _made.has(key):
		return _made[key]
	var rough: FastNoiseLite = _noise(300 + which, 0.55 if not flat else 0.4)
	var round: int = 14
	var rings: int = 6 if not flat else 5
	var verts := PackedVector3Array()
	for ring: int in rings + 1:
		for i: int in round:
			var turn: float = TAU * i / round
			var way: Vector3
			if flat:
				var out: float = float(ring) / rings
				way = Vector3(cos(turn) * out, 0.0, sin(turn) * out) * (1.0 + 0.55 * rough.get_noise_2d(cos(turn) * 2.0, sin(turn) * 2.0))
				way.y = 1.0 - smoothstep(0.0, 1.0, out)
			else:
				var down: float = lerpf(0.0, PI * 0.72, float(ring) / rings)
				way = Vector3(cos(turn) * sin(down), cos(down), sin(turn) * sin(down))
				# A boulder is more block than ball: pushed out toward its corners, then worn.
				way /= pow(pow(absf(way.x), 3.4) + pow(absf(way.y), 3.4) + pow(absf(way.z), 3.4), 1.0 / 3.4)
				way *= 1.0 + 0.62 * rough.get_noise_3dv(way * 1.3)
			verts.append(way)
	var box := AABB(verts[0], Vector3.ZERO)
	for at: Vector3 in verts:
		box = box.expand(at)
	for i: int in verts.size():
		verts[i] = (verts[i] - box.position) / box.size - Vector3.ONE * 0.5
	var index := PackedInt32Array()
	for ring: int in rings:
		for i: int in round:
			var a: int = ring * round + i
			var b: int = ring * round + (i + 1) % round
			index.append_array([a, a + round, b, b, a + round, b + round])
	var normals: PackedVector3Array = _soft(verts, index, Vector3.ZERO if not flat else Vector3.DOWN * 9.0)
	var tints := PackedColorArray()
	for at: Vector3 in verts:
		tints.append(Color.WHITE.darkened(clampf((0.5 - (at.y + 0.5)) * 0.7, 0.0, 0.35)) if not flat else Color.WHITE)
	_made[key] = _arrays(verts, normals, tints, index)
	return _made[key]


## Even normals for a closed or open skin, turned away from `middle`.
static func _soft(verts: PackedVector3Array, index: PackedInt32Array, middle: Vector3) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for t: int in range(0, index.size(), 3):
		var face: Vector3 = (verts[index[t + 2]] - verts[index[t]]).cross(verts[index[t + 1]] - verts[index[t]])
		for c: int in 3:
			normals[index[t + c]] += face
	# Points that share a place (a pole, a seam) share the light too.
	var shared: Dictionary[Vector3, Vector3] = {}
	for i: int in verts.size():
		var spot: Vector3 = verts[i].snappedf(0.0005)
		shared[spot] = shared.get(spot, Vector3.ZERO) + normals[i]
	for i: int in verts.size():
		var way: Vector3 = shared[verts[i].snappedf(0.0005)].normalized()
		normals[i] = way if way.dot(verts[i] - middle) >= 0.0 else -way
	return normals


## The rounded shape in place of a TunnelLook box of the same size, spot and turn.
static func soften(box: MeshInstance3D, which: int, flat: bool = false) -> MeshInstance3D:
	var size: Vector3 = box.mesh.get_aabb().size
	box.mesh = lump(which, flat)
	box.basis = box.basis * Basis.from_scale(size)
	return box


## A chipped lump of `tint`, one box of 1 x 1 x 1 big, with the cave's light painted on its faces.
static func cave_lump(tint: Color) -> ArrayMesh:
	var key: String = "find:%s" % tint
	if _made.has(key):
		return _made[key]
	var faces: PackedVector3Array = lump(2, false).get_faces()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var index := PackedInt32Array()
	for i: int in range(0, faces.size(), 3):
		var way: Vector3 = (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized()
		for c: int in 3:
			normals.append(way)
			tints.append(_cave_light(tint, faces[i + c], way, []).lightened(0.25 * maxf(0.0, way.y)))
			index.append(i + c)
	_made[key] = _arrays(faces, normals, tints, index)
	return _made[key]


# --- the moon cave ----------------------------------------------------------------

## The cave's floor and the rock round it, with its light painted in: no lamp or sun reaches down here.
static func add_cave(parent: Node3D, lamps: Array[Vector3]) -> MeshInstance3D:
	var key: String = "cave:%s" % [lamps]
	if not _laid.has(key):
		_keep(key, _cave_mesh(lamps))
	var ground := MeshInstance3D.new()
	ground.name = "Relief"
	ground.mesh = _laid[key]
	ground.material_override = material()
	unseen_by_trail(ground)
	parent.add_child(ground)
	return ground


## The painted light on a face turned `way` at `at`: a dim fill from the open side, and the lamps' own glow.
static func _cave_light(tint: Color, at: Vector3, way: Vector3, lamps: Array[Vector3]) -> Color:
	var lit: float = 0.50 + 0.72 * maxf(0.0, way.dot(CAVE_SUN.normalized()))
	var made: Color = Color(tint.r * lit, tint.g * lit, tint.b * lit)
	for lamp: Vector3 in lamps:
		var to: Vector3 = lamp + Vector3.UP * 1.6 - at
		var glow: float = maxf(0.0, way.dot(to.normalized())) * exp(-to.length_squared() / 11.0)
		made = made + Color(tint.r * CAVE_LAMP.r, tint.g * CAVE_LAMP.g, tint.b * CAVE_LAMP.b) * glow * 0.85
	made.a = 1.0
	return made


static func _cave_mesh(lamps: Array[Vector3]) -> ArrayMesh:
	var out := CAVE_HALF + Vector2.ONE * CAVE_OUT_M
	var wide: int = int(ceilf(out.x * 2.0 / CAVE_STEP)) + 1
	var deep: int = int(ceilf(out.y * 2.0 / CAVE_STEP)) + 1
	var broad: FastNoiseLite = _noise(71, 0.09)
	var lumps: FastNoiseLite = _noise(72, 0.32)
	var verts := PackedVector3Array()
	var seen := PackedVector3Array()
	var fade := PackedFloat32Array()  # out into the dark round the cave
	var tints := PackedColorArray()
	for j: int in deep:
		for i: int in wide:
			var x: float = -out.x + CAVE_STEP * i
			var z: float = -out.y + CAVE_STEP * j
			var big: float = broad.get_noise_2d(x, z)
			var small: float = lumps.get_noise_2d(x, z)
			# Rounded in the corners, ragged along the walls, never inside the walked floor by more than a hand.
			var past := Vector2(absf(x) - CAVE_HALF.x, absf(z) - CAVE_HALF.y)
			var corner := Vector2(maxf(past.x + 2.0, 0.0), maxf(past.y + 2.0, 0.0)).length() - 2.0
			var into: float = maxf(maxf(past.x, past.y), corner * 0.8) + 0.55 * small + 0.12
			# The sides toward the camera are low, so nobody is hidden behind them.
			var near: float = smoothstep(-0.6, 0.6, (past.x if x > 0.0 else -9.0) - (past.y if z < 0.0 else -9.0)) if x > 0.0 or z > 0.0 else 0.0
			if z > 0.0 and past.y >= past.x or x > 0.0 and past.x >= past.y:
				near = 1.0
			var high: float = lerpf(2.5, 0.95, near) * (1.0 + 0.75 * big + 0.35 * small)
			var up: float = smoothstep(0.0, 1.15, into)
			var f: float = 0.75 * big + 0.22 * small
			var tint: Color = CAVE_FLOOR.lerp(CAVE_FLOOR_LIGHT, smoothstep(-0.18, 0.4, big + 0.5 * small))
			if into < 0.4:
				var lie: Vector3 = MoonGroundForm.cave_floor(x, z, into, broad, lumps)
				f = f * (1.0 - 0.6 * lie.x) + lie.z
				tint = MoonGroundForm.cave_tint(tint, x, z, lie, into, lumps)
			var y: float = lerpf(clampf(f / 18.0 - 0.02, WALK_LOW_M, WALK_HIGH_M), maxf(high, 0.3), up)
			y += up * 0.35 * lumps.get_noise_2d(x * 2.2 + 30.0, z * 2.2)
			y -= 0.5 * pow(maxf(0.0, into - 1.6), 2.0)
			# Bands of old ice run through the rock.
			var band: float = smoothstep(0.55, 0.95, sin(y * 5.2 + big * 7.0 + x * 0.35))
			var rock: Color = CAVE_ROCK.lerp(CAVE_ROCK_LIGHT, clampf(0.35 + small + 0.35 * band, 0.0, 1.0))
			tint = tint.darkened(0.30 * smoothstep(-0.25, 0.10, into)).lerp(rock, smoothstep(0.05, 0.35, into))
			fade.append(smoothstep(0.95, 1.9, into))
			verts.append(Vector3(x, y, z))
			seen.append(Vector3(x, lerpf(f, y, up), z))
			tints.append(tint)
	var all := PackedInt32Array()
	_weave(all, wide, deep)
	# Rock that is all dark is left out, so the cave ends in a ragged round edge.
	var index := PackedInt32Array()
	for t: int in range(0, all.size(), 3):
		if fade[all[t]] < 1.0 or fade[all[t + 1]] < 1.0 or fade[all[t + 2]] < 1.0:
			index.append_array([all[t], all[t + 1], all[t + 2]])
	var normals: PackedVector3Array = _soft(seen, index, Vector3.DOWN * 90.0)
	for k: int in verts.size():
		tints[k] = _cave_light(tints[k], verts[k], normals[k], lamps).lerp(CAVE_DARK, fade[k])
	var rng := RandomNumberGenerator.new()
	rng.seed = 4681
	# Ice crystals and loose stones stand along the walls, where nobody walks.
	for k: int in 15:
		var along: float = rng.randf_range(-0.92, 0.92)
		var at := Vector3(along * CAVE_HALF.x, 0.0, -CAVE_HALF.y + rng.randf_range(-0.2, 0.1))
		if k % 3 == 1:
			at = Vector3(-CAVE_HALF.x + rng.randf_range(-0.2, 0.1), 0.0, along * CAVE_HALF.y)
		elif k % 3 == 2:
			at = Vector3(CAVE_HALF.x + 0.1, 0.0, along * CAVE_HALF.y) if k % 2 == 0 else Vector3(along * CAVE_HALF.x, 0.0, CAVE_HALF.y + 0.1)
		for _s: int in rng.randi_range(2, 4):
			var tall: float = rng.randf_range(0.8, 2.1) * (0.45 if k % 3 == 2 else 1.0)
			_shard(verts, normals, tints, index, at + Vector3(rng.randf_range(-0.45, 0.45), -0.05, rng.randf_range(-0.2, 0.2)), tall,
					Vector3(rng.randf_range(-0.3, 0.3), 1.0, rng.randf_range(-0.1, 0.35)).normalized(), rng, lamps)
	for _k: int in 70:
		var at := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		at = at.sign() * Vector2(pow(absf(at.x), 0.45), pow(absf(at.y), 0.45)) * (CAVE_HALF - Vector2.ONE * 0.2)
		var first: int = verts.size()
		_stone(verts, normals, tints, index, Vector3(at.x, -0.02, at.y), rng.randf_range(0.06, 0.2), CAVE_ROCK_LIGHT, rng)
		for v: int in range(first, verts.size()):
			tints[v] = _cave_light(tints[v], verts[v], normals[v], lamps)
	var first_crack: int = verts.size()
	MoonGroundForm.cave_cracks(verts, normals, tints, index, CAVE_HALF, lamps)
	for v: int in range(first_crack, verts.size()):
		tints[v] = _cave_light(tints[v], verts[v], normals[v], lamps)
	return _arrays(verts, normals, tints, index)


## One six-sided crystal of ice with a point.
static func _shard(verts: PackedVector3Array, normals: PackedVector3Array, tints: PackedColorArray, index: PackedInt32Array,
		at: Vector3, tall: float, up: Vector3, rng: RandomNumberGenerator, lamps: Array[Vector3]) -> void:
	var wide: float = tall * rng.randf_range(0.13, 0.19)
	var side: Vector3 = up.cross(Vector3.FORWARD).normalized()
	var front: Vector3 = side.cross(up)
	var turn: float = rng.randf_range(0.0, TAU)
	for i: int in 6:
		var a: Vector3 = side * cos(turn + TAU * i / 6.0) + front * sin(turn + TAU * i / 6.0)
		var b: Vector3 = side * cos(turn + TAU * (i + 1) / 6.0) + front * sin(turn + TAU * (i + 1) / 6.0)
		var first: int = verts.size()
		var way: Vector3 = (a + b).normalized()
		var neck: Vector3 = at + up * tall * 0.74
		verts.append_array([at + a * wide * 0.8, at + b * wide * 0.8, neck + a * wide, neck + b * wide, neck + a * wide, neck + b * wide, at + up * tall])
		for v: int in 7:
			var face: Vector3 = way if v < 4 else (way + up * 0.6).normalized()
			normals.append(face)
			var tint: Color = CAVE_ICE.lerp(POOL, 0.75 if v < 2 else (0.25 if v < 4 else 0.0))
			tints.append(_cave_light(tint, verts[first + v], face, lamps))
		for t: Array in [[0, 1, 2], [1, 3, 2], [4, 5, 6]]:
			_face(index, verts, first + int(t[0]), first + int(t[1]), first + int(t[2]), way)


## One triangle, wound so that it is seen from the side `way` points to.
static func _face(index: PackedInt32Array, verts: PackedVector3Array, a: int, b: int, c: int, way: Vector3) -> void:
	if (verts[b] - verts[a]).cross(verts[c] - verts[a]).dot(way) > 0.0:
		index.append_array([a, c, b])
	else:
		index.append_array([a, b, c])


## The slick slope: a tongue of old clear ice, `long` m along z and as wide as the slope was.
static func slope(long: float, wide: float) -> ArrayMesh:
	var key: String = "slope:%.2f:%.2f" % [long, wide]
	if _laid.has(key):
		return _laid[key]
	var rough: FastNoiseLite = _noise(91, 0.35)
	var across: int = 13
	var along: int = maxi(8, int(long / 0.25))
	var verts := PackedVector3Array()
	var tints := PackedColorArray()
	for j: int in along + 1:
		var z: float = (float(j) / along - 0.5) * long
		var end: float = pow(1.0 - pow(absf(float(j) / along * 2.0 - 1.0), 5.0), 0.5)
		for i: int in across:
			var u: float = float(i) / (across - 1) * 2.0 - 1.0
			var half: float = wide * 0.5 * end * (1.0 + 0.30 * rough.get_noise_2d(signf(u) * 9.0, z))
			var streak: float = rough.get_noise_2d(u * 9.0, z * 0.35)
			verts.append(Vector3(u * half, 0.075 * (1.0 - pow(absf(u), 3.0)) * end - 0.03 + 0.012 * streak, z))
			var tint: Color = Color(0.52, 0.76, 0.88).lerp(Color(0.93, 0.98, 1.0), smoothstep(-0.15, 0.35, streak + 0.25 * absf(u)))
			tints.append(tint.darkened(0.12 if absf(u) > 0.95 else 0.0))
	var index := PackedInt32Array()
	_weave(index, across, along + 1)
	_keep(key, _arrays(verts, _soft(verts, index, Vector3.DOWN * 9.0), tints, index))
	return _laid[key]


## A way through the floor: a dark hole with a worn collar of ice round it.
static func ice_hole() -> ArrayMesh:
	if _made.has("hole"):
		return _made["hole"]
	var rough: FastNoiseLite = _noise(97, 0.7)
	var rows: Array[Array] = [[0.0, 0.012, Color(0.02, 0.05, 0.10)], [0.36, 0.012, Color(0.04, 0.10, 0.18)], [0.43, 0.05, Color(0.12, 0.28, 0.42)],
			[0.49, 0.15, Color(0.62, 0.84, 0.94)], [0.60, 0.18, Color(0.90, 0.97, 1.0)], [0.71, 0.11, Color(0.62, 0.82, 0.92)], [0.81, -0.03, Color(0.30, 0.50, 0.64)]]
	var round: int = 24
	var verts := PackedVector3Array()
	var tints := PackedColorArray()
	for r: int in rows.size():
		for i: int in round + 1:
			var way := Vector2.from_angle(TAU * i / round)
			var bump: float = 1.0 + (0.28 * rough.get_noise_2d(way.x * 2.0, way.y * 2.0 + r) if r > 2 else 0.0)
			verts.append(Vector3(way.x * float(rows[r][0]) * bump, float(rows[r][1]) * bump, way.y * float(rows[r][0]) * bump))
			tints.append(rows[r][2])
	var index := PackedInt32Array()
	for r: int in rows.size() - 1:
		for i: int in round:
			var a: int = r * (round + 1) + i
			_face(index, verts, a, a + 1, a + round + 1, Vector3.UP + Vector3(verts[a].x, 0.0, verts[a].z) * 0.01)
			_face(index, verts, a + 1, a + round + 2, a + round + 1, Vector3.UP)
	var normals: PackedVector3Array = _soft(verts, index, Vector3.DOWN * 9.0)
	for v: int in verts.size():
		tints[v] = _cave_light(tints[v], verts[v], normals[v], [])
	_made["hole"] = _arrays(verts, normals, tints, index)
	return _made["hole"]
