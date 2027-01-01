extends RefCounted
## The small moons' ground has form (slice 638): dust in drifts, craters with a lit and a shaded wall, ice on the cave
## floor, worn hollows on the own moon and worn claim rocks. Read off the finished meshes; where people walk stays put.

const SEEDS: Array[int] = [0, 7, 357, 4242]
## The way to each place's sun, as its scene has it.
const DEIMOS_SUN := Vector3(-0.314, 0.669, 0.673)
const PHOBOS_SUN := Vector3(0.321, 0.766, 0.557)
const OWN_SUN := Vector3(-0.159, 0.643, 0.749)
const HALF_WALK_M := 34.5  # half of the hubs' walked square
const LOW_M := -0.045
const HIGH_M := 0.004
const CLEAR_M := 0.00001
## The own moon's ground in mm at x and z = -12.5, -10 ... 12.5 (x runs first), measured before slice 638;
## the places round the seesaw were measured again when slice 1057 moved it.
const OWN_HEIGHTS: Dictionary[String, Array] = {
	"snowball": [
		-21, 1389, 2288, 2777, 3110, 3237, 3104, 2772, 2289, 1416, 10,
		1549, 2509, 3395, 3785, 3913, 3942, 3780, 3698, 3185, 2542, 1402,
		2395, 3828, 4417, 4475, 4460, 4108, 3757, 3757, 3698, 3690, 2643,
		3217, 4454, 4491, 4491, 4491, 4576, 4012, 4174, 3693, 3693, 3244,
		3673, 4491, 4491, 4491, 4491, 4564, 4888, 4727, 4038, 3753, 2988,
		3539, 4476, 4491, 4491, 4491, 4638, 4954, 4790, 4115, 3614, 3488,
		3090, 4196, 4486, 4495, 4570, 4827, 4831, 4762, 3842, 3594, 3594,
		2888, 3243, 4217, 4528, 4709, 4808, 4533, 4476, 4054, 3603, 3297,
		2253, 3208, 3528, 3885, 3833, 4302, 3955, 3574, 3634, 3197, 2299,
		1447, 2493, 3228, 3562, 3562, 3691, 3610, 3571, 3556, 2458, 1045,
		10, 1409, 2291, 3475, 3562, 3254, 3195, 3401, 2769, 1455, 131,
	],
	"potato": [
		-1087, 840, 2005, 2615, 3095, 3397, 3467, 3341, 3122, 2775, 1788,
		902, 2174, 3163, 3652, 3903, 3957, 3973, 4020, 3817, 3544, 2042,
		1983, 3681, 4396, 4469, 4463, 4246, 3948, 3948, 3985, 3974, 3446,
		3168, 4445, 4487, 4487, 4487, 4604, 4145, 4366, 3975, 3975, 3675,
		3675, 4487, 4487, 4487, 4487, 4549, 4865, 4858, 4245, 4012, 3522,
		3697, 4475, 4487, 4487, 4487, 4635, 5018, 4803, 4264, 3651, 3548,
		3434, 4305, 4490, 4492, 4573, 4875, 4750, 4472, 3854, 3623, 3623,
		3507, 3725, 4451, 4591, 4817, 4739, 4506, 4163, 3921, 3603, 3270,
		3241, 3713, 3993, 4029, 4031, 4400, 3932, 3499, 3541, 2975, 2015,
		2482, 3423, 3858, 3764, 3764, 3863, 3536, 3497, 3477, 2093, 856,
		1351, 2789, 3075, 3725, 3764, 3508, 3248, 3314, 2557, 885, -1067,
	],
	"thimble": [
		-778, 1029, 1984, 2622, 3014, 3178, 3059, 2903, 2361, 1672, 445,
		1043, 2166, 3188, 3667, 3767, 3903, 4067, 3857, 3349, 2734, 1650,
		2127, 3702, 4356, 4418, 4429, 4289, 4096, 4096, 3752, 3740, 2732,
		3090, 4396, 4434, 4434, 4434, 4549, 4246, 4246, 3743, 3743, 3294,
		3611, 4434, 4434, 4434, 4434, 4509, 4869, 4708, 4028, 3797, 3103,
		3537, 4421, 4434, 4434, 4434, 4598, 5123, 4980, 4164, 3587, 3435,
		3147, 4186, 4432, 4439, 4514, 4972, 4524, 4183, 3828, 3567, 3567,
		3002, 3310, 4253, 4548, 4653, 5003, 3873, 3393, 3910, 3566, 3243,
		2399, 3292, 3777, 3902, 3862, 4525, 3856, 3541, 3631, 2989, 1949,
		1720, 2687, 3298, 3583, 3583, 3718, 3587, 3539, 3520, 2269, 1002,
		445, 1649, 2478, 3508, 3583, 3287, 3136, 3344, 2603, 984, -793,
	],
}


## A mesh's points, and which of them are ground: its stones, grains and cracks are not.
class Laid:
	var points: PackedVector3Array
	var normals: PackedVector3Array
	var tints: PackedColorArray
	var index: PackedInt32Array
	var of_ground := PackedByteArray()

	func _init(mesh: ArrayMesh, all_ground: bool = false) -> void:
		var parts: Array = mesh.surface_get_arrays(0)
		points = parts[Mesh.ARRAY_VERTEX]
		normals = parts[Mesh.ARRAY_NORMAL]
		tints = parts[Mesh.ARRAY_COLOR]
		index = parts[Mesh.ARRAY_INDEX]
		of_ground.resize(points.size())
		if all_ground:
			of_ground.fill(1)
			return
		# The ground is all that hangs together with its point nearest the middle; each stone is a piece of its own.
		var first: int = 0
		for i: int in points.size():
			if Vector2(points[i].x, points[i].z).length_squared() < Vector2(points[first].x, points[first].z).length_squared():
				first = i
		of_ground[first] = 1
		var more: bool = true
		var forth: bool = true
		while more:
			more = false
			for k: int in index.size() / 3:
				var t: int = (k if forth else index.size() / 3 - 1 - k) * 3
				var held: int = of_ground[index[t]] + of_ground[index[t + 1]] + of_ground[index[t + 2]]
				if held == 1 or held == 2:
					more = true
					for c: int in 3:
						of_ground[index[t + c]] = 1
			forth = not forth

	## Points of the ground no farther than `far` from (x, z).
	func near(x: float, z: float, far: float) -> PackedInt32Array:
		var out := PackedInt32Array()
		for i: int in points.size():
			var p: Vector3 = points[i]
			if of_ground[i] == 1 and absf(p.x - x) <= far and absf(p.z - z) <= far and Vector2(p.x - x, p.z - z).length() <= far:
				out.append(i)
		return out

	## How bright point `i` is under a sun that lies `sun`-ward.
	func light(i: int, sun: Vector3) -> float:
		return tints[i].get_luminance() * maxf(normals[i].dot(sun), 0.0)


func _hub(place: StringName, world_seed: int) -> ArrayMesh:
	var holder := Node3D.new()
	var zone: String = Shuttle.DEIMOS if place == MoonGround.DEIMOS else Shuttle.PHOBOS
	var dust: Array[Vector3] = []
	if place == MoonGround.DEIMOS:
		dust = MoonPlans.dust(world_seed)
	var mesh := MoonGround.add(holder, place, MoonPlans.craters(zone, world_seed), dust).mesh as ArrayMesh
	holder.free()
	return mesh


func _cave() -> ArrayMesh:
	return MoonGround._cave_mesh([Vector3(-7.0, 0.0, -2.0)] as Array[Vector3])


func _mean(sum: float, count: int) -> float:
	return sum / count if count > 0 else NAN


## How much of a point is tan dust: Deimos' own ground is bluish, its dust yellowish.
func _tan(tint: Color) -> float:
	return clampf((tint.r - tint.b + 0.03) / 0.18, 0.0, 1.0)


func test_drifts() -> String:
	for world_seed: int in SEEDS:
		var skin := Laid.new(_hub(MoonGround.DEIMOS, world_seed))
		for pool: Vector3 in MoonPlans.dust(world_seed):
			# How much dust lies in each of 24 ways and 0.4 m steps from the middle.
			var sum := PackedFloat32Array()
			var count := PackedInt32Array()
			sum.resize(24 * 30)
			count.resize(24 * 30)
			var middle := Vector2.ZERO
			var rim := Vector2.ZERO
			var sunny := Vector2.ZERO
			var away := Vector2.ZERO
			var toward := Vector2(DEIMOS_SUN.x, DEIMOS_SUN.z).normalized()
			for i: int in skin.near(pool.x, pool.y, 9.5):
				var at := Vector2(skin.points[i].x - pool.x, skin.points[i].z - pool.y)
				if maxf(absf(skin.points[i].x), absf(skin.points[i].z)) > HALF_WALK_M:
					continue
				var dust: float = _tan(skin.tints[i])
				var cell: int = int(fposmod(at.angle(), TAU) / TAU * 24.0) % 24 * 30 + int(at.length() / 0.4)
				sum[cell] += dust
				count[cell] += 1
				if at.length() < 1.6:
					middle += Vector2(skin.tints[i].get_luminance(), 1.0)
				elif dust > 0.35 and dust < 0.75:
					rim += Vector2(skin.tints[i].get_luminance(), 1.0)
				if at.length() > 1.2 and dust > 0.3:
					var side: float = at.normalized().dot(toward)
					if side > 0.6:
						sunny += Vector2(skin.normals[i].dot(DEIMOS_SUN), 1.0)
					elif side < -0.6:
						away += Vector2(skin.normals[i].dot(DEIMOS_SUN), 1.0)
			var least: float = INF
			var most: float = 0.0
			var fades: float = 0.0
			var ways: int = 0
			for way: int in 24:
				var last_full: int = -1
				var first_bare: int = -1
				for step: int in 23:
					if count[way * 30 + step] == 0:
						continue
					var much: float = sum[way * 30 + step] / count[way * 30 + step]
					if much > 0.75:
						last_full = step
					elif much < 0.15 and last_full >= 0 and first_bare < last_full:
						first_bare = step
				if last_full < 0 or first_bare < last_full:
					continue  # runs off the walked square
				ways += 1
				least = minf(least, last_full * 0.4)
				most = maxf(most, last_full * 0.4)
				fades += (first_bare - last_full) * 0.4
			if ways < 12:
				return "Drift %s of world %d has an outline in %d of 24 ways only." % [pool, world_seed, ways]
			if fades / ways < 0.8:
				return "Drift %s of world %d ends within %.2f m." % [pool, world_seed, fades / ways]
			if most - least < 1.2:
				return "Drift %s of world %d is round: its outline lies %.1f to %.1f m out." % [pool, world_seed, least, most]
			if middle.x / middle.y < rim.x / rim.y + 0.02:
				return "Drift %s of world %d is not lighter in the middle than at its edge." % [pool, world_seed]
			if sunny.x / sunny.y < away.x / away.y + 0.10:
				return "Drift %s of world %d: the side toward the sun gets %.3f, the other %.3f." % [pool, world_seed, sunny.x / sunny.y, away.x / away.y]
	return ""


func test_craters() -> String:
	for place: StringName in [MoonGround.DEIMOS, MoonGround.PHOBOS]:
		var sun: Vector3 = DEIMOS_SUN if place == MoonGround.DEIMOS else PHOBOS_SUN
		var zone: String = Shuttle.DEIMOS if place == MoonGround.DEIMOS else Shuttle.PHOBOS
		for world_seed: int in SEEDS:
			var skin := Laid.new(_hub(place, world_seed))
			for bowl: Vector3 in MoonPlans.craters(zone, world_seed):
				var why: String = _bowl(skin, bowl, sun, 0.03, 0.25)
				if why != "":
					return "%s, world %d: %s" % [place, world_seed, why]
	return ""


## What is wrong with the light of the hollow at `bowl` (x, z, radius), or nothing. `rim` and `walls` are how much
## brighter the rim is than the ground outside, and the lit wall than the one in shade. `outer` has the ground outside,
## where that is a skin of its own.
func _bowl(skin: Laid, bowl: Vector3, sun: Vector3, rim: float, walls: float, low: float = -INF, outer: Laid = null) -> String:
	var toward := Vector2(sun.x, sun.z).normalized()
	var at_rim := Vector2.ZERO
	var outside := Vector2.ZERO
	var shaded := Vector2.ZERO
	var lit := Vector2.ZERO
	for i: int in skin.near(bowl.x, bowl.y, bowl.z * 2.4):
		if skin.points[i].y < low:
			continue
		var at := Vector2(skin.points[i].x - bowl.x, skin.points[i].z - bowl.y)
		var off: float = at.length() / bowl.z
		var one := Vector2(skin.light(i, sun), 1.0)
		if off > 0.95 and off < 1.12:
			at_rim += Vector2(skin.tints[i].get_luminance(), 1.0)
		elif off > 1.8 and outer == null:
			outside += Vector2(skin.tints[i].get_luminance(), 1.0)
		elif off > 0.6 and off < 0.88:
			if at.normalized().dot(toward) > 0.75:
				shaded += one
			elif at.normalized().dot(toward) < -0.75:
				lit += one
	if outer != null:
		for i: int in outer.near(bowl.x, bowl.y, bowl.z * 2.4):
			if outer.points[i].y > low and Vector2(outer.points[i].x - bowl.x, outer.points[i].z - bowl.y).length() > bowl.z * 1.8:
				outside += Vector2(outer.tints[i].get_luminance(), 1.0)
	if at_rim.y < 8.0 or outside.y < 8.0 or shaded.y < 3.0 or lit.y < 3.0:
		return "too few points round the hollow at %s" % bowl
	if at_rim.x / at_rim.y < outside.x / outside.y + rim:
		return "the rim at %s is %.3f, the ground round it %.3f" % [bowl, at_rim.x / at_rim.y, outside.x / outside.y]
	if lit.x / lit.y < shaded.x / shaded.y + walls:
		return "the wall in the sun at %s is %.3f, the one in shade %.3f" % [bowl, lit.x / lit.y, shaded.x / shaded.y]
	return ""


func test_walked_ground_keeps_its_place() -> String:
	for place: StringName in [MoonGround.DEIMOS, MoonGround.PHOBOS]:
		for world_seed: int in SEEDS:
			var why: String = _limits(Laid.new(_hub(place, world_seed)), Vector2.ONE * HALF_WALK_M)
			if why != "":
				return "%s, world %d: %s" % [place, world_seed, why]
	var cave: String = _limits(Laid.new(_cave()), Vector2(10.6, 6.6))
	return "" if cave == "" else "cave: " + cave


func _limits(skin: Laid, half: Vector2) -> String:
	var seen: int = 0
	for i: int in skin.points.size():
		var p: Vector3 = skin.points[i]
		if skin.of_ground[i] == 0 or absf(p.x) > half.x or absf(p.z) > half.y:
			continue
		seen += 1
		if p.y < LOW_M - CLEAR_M or p.y > HIGH_M + CLEAR_M:
			return "the ground at (%.2f, %.2f) lies at %.4f m" % [p.x, p.z, p.y]
	return "" if seen > 5000 or half.x < 30.0 and seen > 2000 else "only %d points walked on" % seen


func test_hub_scenes_show_this_ground() -> String:
	for path: String in ["res://scenes/deimos_hub.tscn", "res://scenes/phobos_hub.tscn"]:
		var hub: Node = (load(path) as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(hub)
		var ground := hub.find_child("Relief", true, false) as MeshInstance3D
		var sun: Vector3 = Vector3.ZERO
		for light: Node in hub.find_children("*", "DirectionalLight3D", true, false):
			if sun == Vector3.ZERO:
				sun = (light as DirectionalLight3D).global_basis.z
		var triangles: int = 0 if ground == null else (ground.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
		hub.get_parent().remove_child(hub)
		hub.free()
		if triangles < 85000:
			return "%s shows %d triangles of ground." % [path, triangles]
		if sun.distance_to(DEIMOS_SUN if path.contains("deimos") else PHOBOS_SUN) > 0.01:
			return "%s has its sun at %s." % [path, sun]
	return ""


func test_same_world_same_ground() -> String:
	for place: StringName in [MoonGround.DEIMOS, MoonGround.PHOBOS]:
		var made: Array[int] = []
		for world_seed: int in [7, 7]:
			MoonGround._laid.clear()
			made.append(hash(_hub(place, world_seed).surface_get_arrays(0)))
		if made[0] != made[1]:
			return "%s: one world has two grounds." % place
		var zone: String = Shuttle.DEIMOS if place == MoonGround.DEIMOS else Shuttle.PHOBOS
		var other: int = 0
		while MoonPlans.variant(zone, other) == MoonPlans.variant(zone, 7):
			other += 1
		if hash(_hub(place, other).surface_get_arrays(0)) == made[0]:
			return "%s: worlds 7 and %d have the same ground." % [place, other]
	for rock: String in OWN_HEIGHTS:
		if hash(OwnMoonGround._soft(rock).surface_get_arrays(0)) != hash(OwnMoonGround._soft(rock).surface_get_arrays(0)):
			return "%s comes out in two ways." % rock
	return "" if hash(_cave().surface_get_arrays(0)) == hash(_cave().surface_get_arrays(0)) else "The cave comes out in two ways."


## Every triangle can be seen from the side its light comes from, and no normal is broken.
func test_faces_and_normals() -> String:
	var meshes: Dictionary[String, ArrayMesh] = {"cave": _cave()}
	for world_seed: int in SEEDS:
		meshes["deimos %d" % world_seed] = _hub(MoonGround.DEIMOS, world_seed)
		meshes["phobos %d" % world_seed] = _hub(MoonGround.PHOBOS, world_seed)
	for rock: String in OWN_HEIGHTS:
		meshes[rock] = OwnMoonGround.dents(rock)
	var stone: Node3D = BeltClaim.rock_for(Vector3(4.0, 1.0, -2.0), 1)
	meshes["claim pits"] = (stone.get_node("Pits") as MeshInstance3D).mesh as ArrayMesh
	stone.free()
	for what: String in meshes:
		var skin := Laid.new(meshes[what])
		for normal: Vector3 in skin.normals:
			if not normal.is_finite() or absf(normal.length() - 1.0) > 0.01:
				return "%s has a normal %s." % [what, normal]
		for tint: Color in skin.tints:
			if not is_finite(tint.r + tint.g + tint.b):
				return "%s has a color that is no number." % what
		for t: int in range(0, skin.index.size(), 3):
			var a: Vector3 = skin.points[skin.index[t]]
			var b: Vector3 = skin.points[skin.index[t + 1]]
			var c: Vector3 = skin.points[skin.index[t + 2]]
			var face: Vector3 = (c - a).cross(b - a)
			if face.length() < 0.0000001:
				continue  # the poles of a ball
			var out: Vector3 = skin.normals[skin.index[t]] + skin.normals[skin.index[t + 1]] + skin.normals[skin.index[t + 2]]
			if face.y <= 0.0 and face.dot(out) <= 0.0:
				return "%s: the triangle at %s faces away." % [what, a]
	return ""


func test_own_moon_keeps_its_shape() -> String:
	for rock: String in OWN_HEIGHTS:
		var known: Array = OWN_HEIGHTS[rock]
		if known.size() != 121:
			return "%s has %d heights." % [rock, known.size()]
		var ground: StaticBody3D = OwnMoonGround.body(rock)
		var shape := ground.get_child(0) as CollisionShape3D
		var net := shape.shape as HeightMapShape3D
		var side: int = net.map_width
		var why: String = ""
		for k: int in 121:
			var at := Vector2(k % 11 - 5, k / 11 - 5) * 2.5
			var high: float = OwnMoonGround.height(rock, at)
			if absf(high * 1000.0 - float(known[k])) > 0.6:
				why = "%s at %s is %.4f m high, not %d mm." % [rock, at, high, known[k]]
				break
			var cell: Vector2i = Vector2i(at * 2.0) + Vector2i.ONE * ((side - 1) / 2)
			var stood: float = shape.position.y + net.map_data[cell.y * side + cell.x] * shape.scale.y
			if absf(stood * 1000.0 - float(known[k])) > 0.6:
				why = "%s carries a walker at %s %.4f m high, not at %d mm." % [rock, at, stood, known[k]]
				break
		ground.free()
		if why != "":
			return why
		# What is drawn lies on what is walked on. The hollows' own skin follows the rock's flat triangles, so it may cut
		# across a rough place.
		var lifted: float = OwnMoonDents.PROUD_M
		for drawn: ArrayMesh in [OwnMoonGround.mesh(rock), OwnMoonGround.dents(rock)]:
			var on_rock: bool = drawn == OwnMoonGround.mesh(rock)
			for p: Vector3 in Laid.new(drawn).points:
				if Vector2(p.x, p.z).length() < 14.0 and p.y > 0.0:
					var gap: float = absf(p.y - OwnMoonGround.height(rock, Vector2(p.x, p.z)))
					if gap > (0.001 if on_rock else 0.10 + lifted):
						return "%s is drawn %.3f m off its ground at %s." % [rock, gap, p]
	return ""


func test_own_moon_hollows() -> String:
	for rock: String in OWN_HEIGHTS:
		var skin := Laid.new(OwnMoonGround.dents(rock), true)
		var outer := Laid.new(OwnMoonGround.mesh(rock))
		# The snowball is almost white already, so its rims can be only a touch paler.
		var paler: float = 0.002 if rock == "snowball" else 0.02
		for hollow: Array in OwnMoonGround.shape_of(rock)["hollows"]:
			var at: Vector2 = hollow[0]
			var why: String = _bowl(skin, Vector3(at.x, at.y, hollow[1]), OWN_SUN, paler, 0.08, -4.5, outer)
			if why != "":
				return "%s: %s" % [rock, why]
			# The shade is in the colors too, not only in the way the wall leans.
			var toward := Vector2(OWN_SUN.x, OWN_SUN.z).normalized()
			var shade := Vector2.ZERO
			var middle := Vector2.ZERO
			for i: int in skin.near(at.x, at.y, float(hollow[1]) * 0.88):
				var off: Vector2 = (Vector2(skin.points[i].x, skin.points[i].z) - at) / float(hollow[1])
				var one := Vector2(skin.tints[i].get_luminance(), 1.0)
				if off.length() < 0.35:
					middle += one
				elif off.length() > 0.6 and off.normalized().dot(toward) > 0.75:
					shade += one
			if shade.y < 3.0 or middle.y < 3.0 or shade.x / shade.y > middle.x / middle.y - 0.04:
				return "%s: the shaded wall at %s is colored %.3f, the hollow's middle %.3f" % [rock, at, _mean(shade.x, int(shade.y)), _mean(middle.x, int(middle.y))]
	return ""


## The cave floor is clear ice and frost, not one gray, and has form for the light.
func test_cave_floor() -> String:
	var skin := Laid.new(_cave())
	var lights: Array[float] = []
	var blues: Array[float] = []  # how much of the color is blue: clear ice is deep, frost is pale
	var leans: Array[float] = []
	for i: int in skin.points.size():
		var p: Vector3 = skin.points[i]
		if skin.of_ground[i] == 1 and absf(p.x) < 10.0 and absf(p.z) < 6.0:
			lights.append(skin.tints[i].get_luminance())
			blues.append(skin.tints[i].s)
			leans.append(1.0 - skin.normals[i].y)
	lights.sort()
	blues.sort()
	leans.sort()
	var lean: float = leans[leans.size() * 9 / 10]
	if _spread(lights) < 0.25 or _spread(blues) < 0.25:
		return "The cave floor is one color: its light spans %.3f, its blue %.3f." % [_spread(lights), _spread(blues)]
	if lean < 0.03:
		return "The cave floor is flat for the light: it leans %.3f only." % lean
	return ""


## How far the tenth from the top lies over the tenth from the bottom of a sorted list.
func _spread(sorted: Array[float]) -> float:
	return sorted[sorted.size() * 9 / 10] - sorted[sorted.size() / 10]


func test_claim_rocks() -> String:
	var at := Vector3(4.0, 1.0, -2.0)
	var plain: ArrayMesh = BeltLook.asteroid(roundi(at.x * 10.0) + 31, Vector3(3.8, 1.4, 3.1), BeltClaim.rock_tones())
	var before: int = hash(plain.surface_get_arrays(0))
	var rock := BeltClaim.rock_for(at, 1) as MeshInstance3D
	var worn: Array = (rock.mesh as ArrayMesh).surface_get_arrays(0)
	var pits: Array = ((rock.get_node("Pits") as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)
	var turned: float = rock.rotation.y + (rock.get_node("Pits") as Node3D).rotation.y
	rock.free()
	var own: Array = plain.surface_get_arrays(0)
	if hash(own) != before:
		return "The belt's own stone changed."
	if worn[Mesh.ARRAY_VERTEX] != own[Mesh.ARRAY_VERTEX]:
		return "The claim's rock lost its shape."
	if absf(turned) > 0.0001:
		return "The pits turn with the rock, under the grip."
	var edge := Vector2.ZERO
	var middle := Vector2.ZERO
	var points: PackedVector3Array = own[Mesh.ARRAY_VERTEX]
	for i: int in points.size():
		var out: float = Vector2(points[i].x / 1.9, points[i].z / 1.55).length()
		var gain: float = (worn[Mesh.ARRAY_COLOR] as PackedColorArray)[i].get_luminance() - (own[Mesh.ARRAY_COLOR] as PackedColorArray)[i].get_luminance()
		if out > 0.86 and (own[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i].y > 0.5:
			edge += Vector2(gain, 1.0)
		elif out < 0.6:
			middle += Vector2(absf(gain), 1.0)
	if edge.y < 5.0 or edge.x / edge.y < 0.08:
		return "The rock's edge is only %.3f lighter over %d points." % [_mean(edge.x, int(edge.y)), edge.y]
	if middle.x / middle.y > 0.01:
		return "The rock's middle changed its color."
	# Three pits, each darker in the middle than on its rim, clear of the grip and of one another.
	var spots: Array[Vector2] = []
	var crown: PackedVector3Array = pits[Mesh.ARRAY_VERTEX]
	var tints: PackedColorArray = pits[Mesh.ARRAY_COLOR]
	var each: int = crown.size() / 3
	for k: int in 3:
		var low: float = INF
		var high: float = 0.0
		var spot := Vector2.ZERO
		for i: int in range(k * each, (k + 1) * each):
			low = minf(low, tints[i].get_luminance())
			high = maxf(high, tints[i].get_luminance())
			spot += Vector2(crown[i].x, crown[i].z) / each
		if high - low < 0.2:
			return "Pit %d is %.3f to %.3f bright." % [k, low, high]
		if spot.length() < 0.7:
			return "Pit %d lies under the grip at %s." % [k, spot]
		for other: Vector2 in spots:
			if other.distance_to(spot) < 0.6:
				return "Two pits lie at %s." % spot
		spots.append(spot)
	return ""


## No more than 40,000 triangles more than before slice 638, in the one mesh a place had; the own moon's hollows are a second one.
func test_budget() -> String:
	var most: Dictionary[String, int] = {"deimos": 120700, "phobos": 122100, "cave": 53100, "snowball": 57200, "potato": 57200, "thimble": 57200}
	for what: String in most:
		var mesh: ArrayMesh
		match what:
			"deimos", "phobos": mesh = _hub(StringName(what), 357)
			"cave": mesh = _cave()
			_: mesh = OwnMoonGround.dents(what)
		var triangles: int = mesh.surface_get_array_index_len(0) / 3 + (17280 if OWN_HEIGHTS.has(what) else 0)
		if mesh.get_surface_count() != 1 or triangles > most[what]:
			return "%s has %d triangles in %d surfaces." % [what, triangles, mesh.get_surface_count()]
	var rock: Node3D = BeltClaim.rock_for(Vector3(4.0, 1.0, -2.0), 1)
	var parts: int = rock.find_children("*", "MeshInstance3D", true, false).size()
	rock.free()
	return "" if parts == 1 else "A claim rock has %d parts more than its stone." % parts
