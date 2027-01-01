class_name OwnMoonGround
extends RefCounted
## OwnMoonHub uses this ground for the height of the farm's own moon, its mesh, and
## what a walker stands on. A cushion of a rock some 40 m across: flat enough on top to walk, and going
## away under one's feet on every side. The three rocks (OwnMoon) differ in outline, hollows and colours;
## the spots things stand on are the same on all three. Looks and sizes are [PLACEHOLDER].
##
## The middle is (0, 0). Everything a walker can reach is above y 0 (PhobosWalker never goes under it).

## How far from the middle a walker gets, m.
const WALK_M: float = 14.5
## The top of the ground, and how far the rock goes down from its widest place to the top and to the bottom.
const TOP_M: float = 5.0
const DOME_M: float = 9.5
const BELLY_M: float = 11.0
## 2 is a ball's bend. More is flatter on top and steeper at the edge.
const BEND: float = 2.2
const RINGS: int = 72
const SEGMENTS: int = 120

## Level places: where (x, z), out to where it is level, and over how far it runs out into the ground.
## The ship's, the console's, and the five where part 3 builds: hut, garden dome, tarantula hall and
## observatory (the pad is the ship's), and the seesaw's (moon_play.json has its place too). They are level now, so that nothing on the moon ever moves.
const LEVELS: Dictionary[String, Array] = {
	"Ship": [Vector2(-5.6, -2.4), 4.6, 4.2],
	"Console": [Vector2(-10.4, 5.6), 1.2, 1.6],
	"Hut": [Vector2(9.0, -5.6), 2.0, 3.0],
	"Observatory": [Vector2(10.6, 2.4), 2.0, 3.0],
	"Garden": [Vector2(5.2, 9.6), 2.0, 3.0],
	"Hall": [Vector2(-3.2, 10.6), 2.0, 3.0],
	"Seesaw": [Vector2(3.0, -7.6), 2.0, 2.0],
}
## Each rock's half length along the picture and away from it, m, how rough it is, m, and its hollows as
## [where (x, z), how wide (radius, m), how deep, m]. Those beyond WALK_M are only seen.
const SHAPES: Dictionary[String, Dictionary] = {
	"snowball": { "half": Vector2(19.5, 19.5), "rough": 0.10, "hollows": [
		[Vector2(3.4, 4.0), 2.3, 0.45], [Vector2(6.9, -0.6), 1.5, 0.30], [Vector2(0.4, 6.6), 1.4, 0.28], [Vector2(3.4, -7.6), 2.4, 0.45],
		[Vector2(-6.6, 7.4), 2.0, 0.40], [Vector2(13.0, -1.6), 1.7, 0.35], [Vector2(1.0, 13.2), 2.0, 0.40], [Vector2(9.4, 6.2), 1.4, 0.25],
		[Vector2(14.0, 9.5), 2.8, 0.8], [Vector2(-1.5, -14.6), 2.6, 0.7], [Vector2(-14.6, -8.6), 2.4, 0.6], [Vector2(8.4, 15.4), 2.0, 0.6]] },
	"potato": { "half": Vector2(23.0, 18.6), "rough": 0.18, "hollows": [
		[Vector2(4.0, 3.6), 3.0, 0.55], [Vector2(3.0, -7.8), 2.2, 0.40], [Vector2(-6.4, 8.0), 2.4, 0.45], [Vector2(13.4, -10.4), 3.4, 1.0],
		[Vector2(-13.0, 12.0), 3.0, 0.8]] },
	"thimble": { "half": Vector2(20.0, 18.8), "rough": 0.14, "hollows": [
		[Vector2(4.2, 4.6), 4.2, 1.25], [Vector2(3.6, -8.0), 1.6, 0.30], [Vector2(-14.4, -9.0), 2.4, 0.6]] },
}
## Along the picture and away from the camera, on the ground (x, z): IsoCamera's yaw is 45 degrees.
const RIGHT := Vector2(0.70710678, -0.70710678)
const AWAY := Vector2(-0.70710678, -0.70710678)
## The way to OwnMoonHub's sun (its SUN_DEG): which wall of a hollow lies in shade.
const SUN := Vector3(-0.159, 0.643, 0.749)

static var _made: Dictionary[String, ArrayMesh] = {}
static var _dented: Dictionary[String, ArrayMesh] = {}
static var _noises: Dictionary[String, FastNoiseLite] = {}
static var _level_at: Dictionary[String, Dictionary] = {}


static func shape_of(rock: String) -> Dictionary:
	return SHAPES.get(rock, SHAPES["snowball"])


static func _noise(rock: String) -> FastNoiseLite:
	if not _noises.has(rock):
		var made := FastNoiseLite.new()
		made.seed = SHAPES.keys().find(rock) * 53 + 9
		made.frequency = 0.16
		_noises[rock] = made
	return _noises[rock]


## 0 in the middle, 1 at the widest place.
static func out_at(rock: String, at: Vector2) -> float:
	var half: Vector2 = shape_of(rock)["half"]
	return Vector2(at.dot(RIGHT) / half.x, at.dot(AWAY) / half.y).length()


## The ground before anything is levelled: the dome, a little rough, and its hollows with low rims.
static func _raw(rock: String, at: Vector2) -> float:
	var shape: Dictionary = shape_of(rock)
	var out: float = minf(out_at(rock, at), 1.0)
	var high: float = TOP_M - DOME_M * (1.0 - pow(maxf(1.0 - pow(out, BEND), 0.0), 1.0 / BEND))
	high += float(shape["rough"]) * _noise(rock).get_noise_2dv(at) * (1.0 - smoothstep(0.9, 1.0, out))
	for hollow: Array in shape["hollows"]:
		var off: float = at.distance_to(hollow[0]) / float(hollow[1])
		if off < 1.6:
			high -= float(hollow[2]) * (1.0 - smoothstep(0.0, 1.0, off))
			high += 0.16 * float(hollow[2]) * exp(-pow((off - 1.08) / 0.2, 2.0))
	return high


## How high the ground is at (x, z), m.
static func height(rock: String, at: Vector2) -> float:
	var high: float = _raw(rock, at)
	for spot: String in LEVELS:
		var row: Array = LEVELS[spot]
		var off: float = at.distance_to(row[0])
		if off < float(row[1]) + float(row[2]):
			high = lerpf(level_of(rock, spot), high, smoothstep(float(row[1]), float(row[1]) + float(row[2]), off))
	return high


## The height a level place lies at: the ground's own in its middle, a little lower, so it digs in at the
## back as much as it stands out in front.
static func level_of(rock: String, spot: String) -> float:
	var known: Dictionary = _level_at.get_or_add(rock, {})
	if not known.has(spot):
		known[spot] = _raw(rock, LEVELS[spot][0]) - 0.12
	return known[spot]


static func on(rock: String, at: Vector2) -> Vector3:
	return Vector3(at.x, height(rock, at), at.y)


## How much of a hollow it is there, 0 to 1.
static func _hollow(rock: String, at: Vector2) -> float:
	var most: float = 0.0
	for hollow: Array in shape_of(rock)["hollows"]:
		most = maxf(most, 1.0 - smoothstep(0.45, 1.05, at.distance_to(hollow[0]) / float(hollow[1])))
	return most


static func _tint(rock: String, at: Vector3) -> Color:
	var look: Dictionary = OwnMoonModel.LOOKS.get(rock, OwnMoonModel.LOOKS["snowball"])
	var flat := Vector2(at.x, at.z)
	return grained((look["ground"] as Color).lerp(look["hollow"], 0.85 * _hollow(rock, flat)), at, _noise(rock))


## `tint` with the rock's own grain at `at`.
static func grained(tint: Color, at: Vector3, noise: FastNoiseLite) -> Color:
	var grain: float = noise.get_noise_3dv(at * 3.0)
	return tint.darkened(clampf(0.05 + 0.14 * grain, 0.0, 0.25))


## The whole rock, shared between landings.
static func mesh(rock: String) -> ArrayMesh:
	if not _made.has(rock):
		_made[rock] = _soft(rock)
	return _made[rock]


## The form of its hollows, laid over the rock's skin where they lie. Shared between landings too.
static func dents(rock: String) -> ArrayMesh:
	if not _dented.has(rock):
		var shape: Dictionary = shape_of(rock)
		var look: Dictionary = OwnMoonModel.LOOKS.get(rock, OwnMoonModel.LOOKS["snowball"])
		_dented[rock] = OwnMoonDents.over(mesh(rock), SEGMENTS, RINGS, shape["half"], shape["hollows"], SUN, look, _noise(rock))
	return _dented[rock]


## A point of the rock's skin: `down` 0 on top, PI at the bottom, `round` the way round.
static func _skin(rock: String, down: float, round: float) -> Vector3:
	var half: Vector2 = shape_of(rock)["half"]
	var flat: Vector2 = (RIGHT * half.x * cos(round) + AWAY * half.y * sin(round)) * sin(down)
	if down < PI * 0.5:
		return on(rock, flat)
	return Vector3(flat.x, TOP_M - DOME_M + BELLY_M * cos(down), flat.y)


static func _soft(rock: String) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(0)
	for ring: int in RINGS + 1:
		for segment: int in SEGMENTS:
			var at: Vector3 = _skin(rock, PI * ring / RINGS, TAU * segment / SEGMENTS)
			surface.set_color(_tint(rock, at))
			surface.add_vertex(at)
	for ring: int in RINGS:
		for segment: int in SEGMENTS:
			var next: int = (segment + 1) % SEGMENTS
			var a: int = ring * SEGMENTS + segment
			var b: int = ring * SEGMENTS + next
			for corner: int in [a, b, a + SEGMENTS, b, b + SEGMENTS, a + SEGMENTS]:
				surface.add_index(corner)
	surface.generate_normals()
	return surface.commit()


## What a walker stands on: the ground out to a little past WALK_M, as one even net of heights. It shows the hollows.
static func body(rock: String) -> StaticBody3D:
	var made := StaticBody3D.new()
	made.name = "Ground"
	made.collision_layer = 1
	made.collision_mask = 0
	var net := HeightMapShape3D.new()
	var side: int = 2 * ceili(WALK_M * 2.0) + 9  # half a meter apart
	net.map_width = side
	net.map_depth = side
	var heights := PackedFloat32Array()
	heights.resize(side * side)
	for z: int in side:
		for x: int in side:
			heights[z * side + x] = height(rock, (Vector2(x, z) - Vector2.ONE * (side - 1) * 0.5) * 0.5) * 2.0
	net.map_data = heights
	var shape := CollisionShape3D.new()
	shape.shape = net
	shape.scale = Vector3.ONE * 0.5  # evenly, as a shape must be scaled: so the heights above are twice as high
	made.add_child(shape)
	# What the hollows look like hangs under the net, so that the ground stays one body with one shape.
	var worn := MeshInstance3D.new()
	worn.name = "Dents"
	worn.mesh = dents(rock)
	worn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# As OwnMoonHub's rock under it.
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = 0.95
	worn.material_override = skin
	worn.scale = Vector3.ONE / shape.scale
	shape.add_child(worn)
	return made
