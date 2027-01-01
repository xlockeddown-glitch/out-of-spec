extends RefCounted
## The ice bubbles of Frostline Base (IceBubbleField): the clear bubble with frost creeping up it, what is inside, the
## shards it breaks into, and the shelf. Each find is about one metre across here, like those of DriftFindModels.

const Art: GDScript = preload("res://scripts/world/drift_find_models.gd")
const Animals: GDScript = preload("res://scripts/world/moon_animal_models.gd")
const WIDE: float = 1.3
const SNOW := Color("#f4fbff")
const FROST := Color("#cdeaf8")
const ICE := Color("#8ccff2")

static var _ice: ShaderMaterial


## What is inside a bubble with `kind`.
static func find(parent: Node3D, kind: String) -> Node3D:
	var draws: Dictionary[String, Callable] = {"sea_pebble": sea_pebble, "blue_ice_ball": blue_ice_ball, "striped_stone": striped_stone,
		"ice_star": ice_star, "pea_pod": pea_pod, "purple_quartz": purple_quartz, "soup_tin": soup_tin, "strawberry": strawberry,
		"salt_cubes": salt_cubes, "snow_globe": snow_globe}
	var out: MeshInstance3D = Art.piece(parent, "Find", draws[kind])
	if kind == "snow_globe":
		Animals.bubble(out, "Glass", 0.72, Vector3(0, 0.1, 0))
	return out


## The bubble around its own middle. It is clear enough to see what is inside, blue at its edge so that it shows on the
## pale ice, and frost grows up it from the ground.
static func shell(parent: Node3D, index: int) -> Node3D:
	if _ice == null:
		_ice = ShaderMaterial.new()
		_ice.shader = Shader.new()
		_ice.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
varying vec3 way;
void vertex() {
	way = normalize(VERTEX);
}
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float shine = smoothstep(0.95, 0.965, dot(NORMAL, normalize(vec3(-0.45, 0.56, 0.7))));
	shine = max(shine, smoothstep(0.988, 0.992, dot(NORMAL, normalize(vec3(-0.12, 0.72, 0.68)))));
	// Frost in feathers: tall ones and short ones in turn, each with a soft saw edge.
	float round_it = atan(way.x, way.z);
	float feather = 0.3 * abs(sin(round_it * 4.5)) + 0.16 * abs(sin(round_it * 11.0 + way.y * 9.0)) + 0.05 * sin(way.y * 60.0);
	float frost = smoothstep(0.03, -0.14, way.y + 0.62 - feather);
	vec3 tint = mix(vec3(0.34, 0.68, 0.95), vec3(0.9, 0.97, 1.0), frost);
	tint = mix(tint, vec3(1.0), shine);
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
	ALPHA = clamp(0.08 + edge * 0.85 + frost * 0.62 + shine * 0.85, 0.0, 0.94);
}
"""
	var out := MeshInstance3D.new()
	out.name = "Shell"
	var ball := SphereMesh.new()
	ball.radius = WIDE * 0.5
	ball.height = WIDE
	ball.radial_segments = 36
	ball.rings = 18
	ball.material = _ice
	out.mesh = ball
	out.rotation.y = index * 1.1
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(out)
	return out


## It breaks: shards fly off and drop, with a little snow between them.
static func burst(parent: Node3D, at: Vector3) -> void:
	var calm := GameSettings.reduced_effects()
	for i: int in 14:
		var turn := i * TAU / 7.0 + (0.4 if i > 6 else 0.0)
		var way := Vector3(cos(turn), 0.75 - 0.5 * (i % 3), sin(turn)).normalized()
		var bit: MeshInstance3D = Art.piece(parent, "IceBit", ice_shard_bit if i % 7 < 5 else snow_bit)
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bit.global_position = at + way * WIDE * 0.48
		bit.rotation = Vector3(i * 0.9, i * 1.7, i * 0.6)
		var tween := bit.create_tween()
		if calm:
			tween.tween_interval(0.3)
		else:
			var from := bit.global_position
			var drop := func(t: float) -> void:
				bit.global_position = (from + way * 1.5 * t + Vector3.UP * (1.3 * t - 2.4 * t * t)).max(Vector3(-INF, 0.06, -INF))
				bit.scale = Vector3.ONE * (1.0 - t * t * 0.95)
			tween.tween_method(drop, 0.0, 1.0, 0.75)
		tween.tween_callback(bit.queue_free)


static func ice_shard_bit(kit: RoundKit) -> void:
	kit.lathe([Vector2(0, -0.17), Vector2(0.11, -0.04), Vector2(0.07, 0.1), Vector2(0, 0.19)] as Array[Vector2],
			[ICE.darkened(0.08), ICE, ICE.lightened(0.5)] as Array[Color], Vector3.ZERO, Vector3.ZERO, 5)


static func snow_bit(kit: RoundKit) -> void:
	kit.ball(Vector3.ONE * 0.16, SNOW, Vector3.ZERO, Vector3.ZERO, 8)


## Snow piled up round the foot of a bubble, with frost growing out over the ground. It is still there after the pop.
static func frost_ring(kit: RoundKit) -> void:
	for i: int in 11:
		var turn := i * TAU / 11.0
		var way := Vector3(sin(turn), 0, cos(turn))
		var big := 0.2 + 0.06 * ((i * 5) % 4)
		kit.ball(Vector3(big * 1.35, big * 0.62, big), SNOW if i % 3 else FROST, way * 0.4 + Vector3.UP * 0.03, Vector3(0, rad_to_deg(turn), 0), 10)
		var far := 0.72 + 0.16 * ((i * 3) % 4) / 3.0
		kit.tube([way * 0.42 + Vector3.UP * 0.02, way * far + Vector3.UP * 0.015] as Array[Vector3], 0.045, FROST, 6, 0.15)
		for s: int in [-1, 1]:
			var side := way.rotated(Vector3.UP, s * 0.3)
			kit.tube([way * far * 0.76 + Vector3.UP * 0.015, side * (far * 0.9) + Vector3.UP * 0.015] as Array[Vector3], 0.03, FROST, 5, 0.2)


# --- What is inside ---------------------------------------------------------------

static func sea_pebble(kit: RoundKit) -> void:
	var stone := Color("#6f8aa6")
	var line: Array[Vector2] = []
	var tints: Array[Color] = []
	for i: int in 19:
		var up := -PI / 2.0 + i * PI / 18.0
		line.append(Vector2(0.47 * cos(up), 0.31 * sin(up)))
		tints.append(Color("#f3f0e6") if i in [10, 12] else stone.lightened(0.16) if i > 12 else stone.darkened(0.06) if i < 6 else stone)
	tints.pop_back()
	kit.lathe(line, tints, Vector3.ZERO, Vector3(24, 0, -20), 26)
	kit.ball(Vector3(0.2, 0.09, 0.04), Color("#dbe8f2"), Vector3(-0.17, 0.2, 0.25), Vector3(-40, -20, 16), 10)


static func blue_ice_ball(kit: RoundKit) -> void:
	var blue := Color("#2f8fe6")
	kit.ball(Vector3.ONE * 0.86, blue, Vector3.ZERO, Vector3.ZERO, 22)
	# Long white cracks, and the light on it.
	for crack: Array in [[Vector3(-0.5, -0.2, 0.8), Vector3(-0.1, -0.35, 0.9), Vector3(0.25, -0.2, 0.9)], [Vector3(0.1, 0.15, 1), Vector3(0.45, 0.3, 0.8), Vector3(0.75, 0.2, 0.5)],
			[Vector3(-0.1, -0.35, 0.9), Vector3(0.0, -0.65, 0.7)], [Vector3(-0.9, 0.1, -0.2), Vector3(-0.5, 0.3, -0.8), Vector3(0.1, 0.1, -1)]]:
		var path: Array[Vector3] = []
		for way: Vector3 in crack:
			path.append(way.normalized() * 0.425)
		kit.tube(path, 0.026, Color("#a9dcff"), 6, 0.4)
	kit.ball(Vector3(0.24, 0.15, 0.05), Color.WHITE, Vector3(-0.17, 0.25, 0.305), Vector3(-38, -28, 14), 12)
	kit.ball(Vector3(0.08, 0.08, 0.04), Color.WHITE, Vector3(-0.28, 0.1, 0.31), Vector3(-12, -40, 0), 8)


static func striped_stone(kit: RoundKit) -> void:
	var mud: Array[Color] = [Color("#8a5a44"), Color("#e2a35c"), Color("#f6e3bd"), Color("#c4633f"), Color("#f0c27a"), Color("#6c7f92")]
	var tall: Array[float] = [0.17, 0.12, 0.09, 0.16, 0.1, 0.14]
	var y := -0.39
	for i: int in mud.size():
		var wide := 0.9 - 0.05 * absi(i - 2) - 0.03 * (i % 2)
		kit.box(Vector3(wide, tall[i] + 0.03, wide * 0.72), mud[i], Vector3(0.025 * sin(i * 2.1), y + tall[i] * 0.5, 0.02 * cos(i * 1.7)), Vector3(0, i * 5.0 - 12.0, 3.0 * sin(i * 1.3)), 0.2, 0.045)
		y += tall[i]


static func ice_star(kit: RoundKit) -> void:
	var blue := Color("#4db2f0")
	var pale := Color("#c9efff")
	kit.ball(Vector3(0.26, 0.26, 0.15), pale, Vector3.ZERO, Vector3.ZERO, 12)
	kit.ball(Vector3(0.13, 0.13, 0.19), Color.WHITE, Vector3.ZERO, Vector3.ZERO, 10)
	for i: int in 6:
		var turn := i * TAU / 6.0
		var way := Vector3(sin(turn), cos(turn), 0)
		kit.rod(way * 0.08, way * 0.44, 0.05, blue)
		kit.ball(Vector3(0.14, 0.14, 0.12), pale, way * 0.46, Vector3.ZERO, 10)
		for at: float in [0.2, 0.32]:
			for s: int in [-1, 1]:
				var side := way.rotated(Vector3.BACK, s * 1.0)
				var long := 0.17 if at < 0.3 else 0.12
				kit.rod(way * at, way * at + side * long, 0.034, blue.lightened(0.2))
				kit.ball(Vector3.ONE * 0.07, pale, way * at + side * long, Vector3.ZERO, 8)


static func pea_pod(kit: RoundKit) -> void:
	var green := Color("#3f9f4e")
	# The pod lies like a smile, open to the front.
	var bow := func(x: float, z: float, up: float = 0.0) -> Vector3: return Vector3(x, 0.55 * x * x - 0.06 + up + x * 0.25, z)
	var path: Array[Vector3] = []
	var inside: Array[Vector3] = []
	for i: int in 13:
		var x := -0.5 + i / 12.0
		path.append(bow.call(x, -0.04))
		inside.append(bow.call(x * 0.86, 0.02))
	for i: int in path.size() - 1:
		var wide := 0.17 * sqrt(maxf(1.0 - pow((i + 0.5) / 6.0 - 1.0, 2.0), 0.05))
		kit.rod(path[i], path[i + 1], wide, green)
		kit.ball(Vector3.ONE * wide * 2.02, green, path[i + 1], Vector3.ZERO, 10)
	kit.tube(inside, 0.12, Color("#a5dd7c"), 9, 0.4)
	for i: int in 5:
		var big: float = [0.16, 0.2, 0.23, 0.2, 0.16][i]
		var at: Vector3 = bow.call(-0.34 + i * 0.17, 0.12, 0.01)
		kit.ball(Vector3.ONE * big, Color("#7ccb4f"), at, Vector3.ZERO, 14)
		kit.ball(Vector3.ONE * big * 0.28, Color("#e2f9bf"), at + Vector3(-0.2, 0.28, 0.34) * big, Vector3.ZERO, 7)
	# The little cap and the stalk it hung from.
	var tip: Vector3 = bow.call(0.5, -0.04)
	for s: int in [-1, 0, 1]:
		kit.tube([tip, tip + Vector3(-0.1, 0.05 * s + 0.03, 0.08 - 0.06 * absi(s))] as Array[Vector3], 0.045, Color("#2f7f3f"), 7, 0.25)
	kit.tube([tip, tip + Vector3(0.06, 0.08, 0), tip + Vector3(0.05, 0.19, 0)] as Array[Vector3], 0.03, Color("#2f7f3f"), 7)


static func purple_quartz(kit: RoundKit) -> void:
	var purple := Color("#9a55dc")
	kit.ball(Vector3(0.84, 0.3, 0.66), Color("#77708c"), Vector3(0, -0.34, 0), Vector3.ZERO, 12)
	kit.ball(Vector3(0.4, 0.26, 0.4), Color("#8d86a3"), Vector3(-0.2, -0.3, 0.14), Vector3.ZERO, 10)
	for gem: Array in [[Vector3(0, -0.3, -0.04), 0.16, 0.78, Vector3(0, 10, 2), 0.0], [Vector3(-0.15, -0.3, 0.02), 0.13, 0.58, Vector3(8, 30, 24), 0.12],
			[Vector3(0.17, -0.3, 0.02), 0.13, 0.52, Vector3(6, 0, -26), 0.08], [Vector3(0.05, -0.3, 0.17), 0.11, 0.42, Vector3(28, 20, -6), 0.24],
			[Vector3(-0.27, -0.28, 0.12), 0.08, 0.28, Vector3(22, 0, 38), 0.3], [Vector3(0.29, -0.28, 0.1), 0.08, 0.24, Vector3(26, 0, -40), 0.3], [Vector3(-0.05, -0.28, -0.2), 0.11, 0.4, Vector3(-30, 0, 8), 0.05]]:
		Art._gem(kit, gem[0], gem[1], gem[2], gem[3], purple.lightened(gem[4]))


static func soup_tin(kit: RoundKit) -> void:
	var tin := Color("#b9c6d3")
	var red := Color("#e5493c")
	kit.lathe([Vector2(0, -0.44), Vector2(0.32, -0.44), Vector2(0.34, -0.41), Vector2(0.32, -0.37), Vector2(0.32, 0.37), Vector2(0.34, 0.41), Vector2(0.32, 0.44),
			Vector2(0.29, 0.43), Vector2(0.28, 0.4), Vector2(0, 0.4)] as Array[Vector2],
			[tin.darkened(0.2), tin, tin.darkened(0.12), tin, tin.darkened(0.12), tin.lightened(0.3), tin.lightened(0.1), tin.darkened(0.15), tin.lightened(0.12)] as Array[Color], Vector3.ZERO, Vector3.ZERO, 24)
	kit.lathe([Vector2(0.325, -0.31), Vector2(0.335, -0.3), Vector2(0.335, -0.12), Vector2(0.335, 0.2), Vector2(0.335, 0.3), Vector2(0.325, 0.31)] as Array[Vector2],
			[red, red, Color("#fff3dc"), red, red] as Array[Color], Vector3.ZERO, Vector3.ZERO, 24)
	# A tomato on the label, and the ring to open it with.
	kit.ball(Vector3(0.24, 0.21, 0.07), red, Vector3(0, 0.02, 0.325), Vector3.ZERO, 14)
	for s: int in [-1, 0, 1]:
		kit.tube([Vector3(0, 0.11, 0.35), Vector3(s * 0.07, 0.15 - absi(s) * 0.04, 0.35)] as Array[Vector3], 0.026, Color("#3f9f54"), 6, 0.4)
	kit.ring(0.1, 0.025, tin.darkened(0.25), Vector3(0, 0.43, 0.08), Vector3(12, 0, 0), 16)
	kit.ball(Vector3(0.1, 0.04, 0.1), tin.darkened(0.25), Vector3(0, 0.42, -0.04), Vector3.ZERO, 8)
	for frost: Vector3 in [Vector3(-0.2, 0.4, 0.24), Vector3(-0.28, 0.35, 0.16), Vector3(0.24, -0.38, 0.22), Vector3(0.13, -0.41, 0.3)]:
		kit.ball(Vector3(0.14, 0.1, 0.1), SNOW, frost, Vector3.ZERO, 9)


static func strawberry(kit: RoundKit) -> void:
	var red := Color("#ec3f4e")
	var line: Array[Vector2] = [Vector2(0, -0.46), Vector2(0.1, -0.44), Vector2(0.21, -0.32), Vector2(0.31, -0.13), Vector2(0.38, 0.06), Vector2(0.37, 0.19), Vector2(0.27, 0.28), Vector2(0, 0.31)]
	kit.lathe(line, [red.darkened(0.1), red.darkened(0.06), red, red, red.lightened(0.06), red.lightened(0.1), red.lightened(0.1)] as Array[Color], Vector3.ZERO, Vector3.ZERO, 22)
	for row: Array in [[-0.31, 0.215, 5], [-0.14, 0.305, 7], [0.02, 0.365, 9], [0.16, 0.373, 9]]:
		for i: int in row[2]:
			var turn: float = i * TAU / row[2] + row[0] * 7.0
			kit.ball(Vector3(0.04, 0.062, 0.03), Color("#ffd978"), Vector3(sin(turn) * row[1], row[0], cos(turn) * row[1]), Vector3(0, rad_to_deg(turn), 0), 7)
	for i: int in 7:
		var turn := i * TAU / 7.0 + 0.2
		var way := Vector3(sin(turn), 0, cos(turn))
		kit.tube([Vector3(0, 0.31, 0), way * 0.17 + Vector3.UP * 0.34, way * 0.36 + Vector3.UP * 0.22] as Array[Vector3], 0.075, Color("#4aa84f"), 7, 0.2)
	kit.tube([Vector3(0, 0.32, 0), Vector3(0.02, 0.42, 0), Vector3(0.08, 0.5, 0)] as Array[Vector3], 0.04, Color("#35803f"), 7)
	for frost: Vector3 in [Vector3(-0.27, 0.14, 0.27), Vector3(-0.19, 0.2, 0.31), Vector3(0.26, -0.02, 0.26), Vector3(0.02, -0.36, 0.16)]:
		kit.ball(Vector3(0.13, 0.09, 0.07), SNOW, frost, Vector3(-15, frost.x * 130, 0), 9)


static func salt_cubes(kit: RoundKit) -> void:
	var pink := Color("#f79aa6")
	for cube: Array in [[0.5, Vector3(-0.06, -0.14, 0), Vector3(6, 24, -8), 0.0], [0.34, Vector3(0.27, -0.24, 0.12), Vector3(-12, -14, 18), 0.25], [0.32, Vector3(-0.26, -0.27, 0.24), Vector3(10, 50, 8), 0.35],
			[0.3, Vector3(0.1, 0.2, 0.03), Vector3(20, 10, 24), 0.3], [0.2, Vector3(-0.2, 0.19, 0.06), Vector3(-16, 40, 12), 0.5], [0.16, Vector3(0.12, -0.34, 0.34), Vector3(0, 30, 0), 0.6], [0.22, Vector3(0.2, 0.02, -0.24), Vector3(30, 30, 0), 0.15]]:
		var wide: float = cube[0]
		kit.box(Vector3.ONE * wide, pink.lightened(cube[3]), cube[1], cube[2], 0.035, 0.03)
		kit.box(Vector3(wide * 0.62, wide * 0.62, wide * 1.03), pink.lightened(minf(float(cube[3]) + 0.22, 0.8)), cube[1], cube[2], 0.03, 0.02)


static func snow_globe(kit: RoundKit) -> void:
	# The stand is the crystal.
	var stand := Color("#7a63d8")
	kit.lathe([Vector2(0, -0.46), Vector2(0.38, -0.46), Vector2(0.41, -0.42), Vector2(0.31, -0.2), Vector2(0, -0.2)] as Array[Vector2],
			[stand.darkened(0.2), stand.lightened(0.15), stand, stand.lightened(0.3)] as Array[Color], Vector3.ZERO, Vector3(0, 22, 0), 8)
	kit.lathe([Vector2(0, -0.2), Vector2(0.3, -0.2), Vector2(0.27, -0.14), Vector2(0.12, -0.1), Vector2(0, -0.1)] as Array[Vector2],
			[SNOW, SNOW, SNOW, SNOW] as Array[Color], Vector3.ZERO, Vector3.ZERO, 18)
	# The base: a round hut with a door, a window and snow on its roof, and a flag.
	kit.ball(Vector3(0.36, 0.36, 0.34), Color("#f0b24a"), Vector3(-0.03, -0.06, 0), Vector3.ZERO, 16)
	kit.ball(Vector3(0.34, 0.16, 0.32), SNOW, Vector3(-0.03, 0.07, 0), Vector3.ZERO, 14)
	kit.box(Vector3(0.1, 0.15, 0.06), Color("#d8473f"), Vector3(-0.03, -0.06, 0.16), Vector3.ZERO, 0.04, 0.02)
	kit.ball(Vector3(0.07, 0.07, 0.05), Color("#fff0a8"), Vector3(0.075, -0.01, 0.13), Vector3(0, 30, 0), 8)
	kit.rod(Vector3(0.21, -0.14, 0.02), Vector3(0.21, 0.2, 0.02), 0.014, Color("#5b6785"))
	kit.box(Vector3(0.12, 0.08, 0.02), Color("#3fb0c8"), Vector3(0.15, 0.17, 0.02), Vector3.ZERO, 0.01, 0.01)
	for flake: Vector3 in [Vector3(-0.2, 0.2, 0.1), Vector3(0.05, 0.3, 0.05), Vector3(-0.08, 0.24, 0.18), Vector3(0.14, 0.05, 0.2), Vector3(-0.24, 0.05, 0.12), Vector3(0.0, 0.16, 0.24), Vector3(0.22, 0.28, -0.05)]:
		kit.ball(Vector3.ONE * 0.04, Color.WHITE, flake, Vector3.ZERO, 7)


## The belt's rack in Frostline's colours, with snow on its roof.
static func shelf(kit: RoundKit) -> void:
	Art.stand(kit, Color("#3f9db8"), Color("#f2a541"))
	for heap: Vector4 in [Vector4(-1.25, 2.03, 0.06, 0.66), Vector4(-0.72, 2.05, 0.0, 0.8), Vector4(-0.08, 2.05, 0.04, 0.86), Vector4(0.55, 2.04, 0.0, 0.74), Vector4(1.12, 2.03, 0.05, 0.7)]:
		kit.ball(Vector3(heap.w, heap.w * 0.26, 0.6), SNOW, Vector3(heap.x, heap.y, heap.z), Vector3.ZERO, 14)
	for ice: Vector3 in [Vector3(-1.5, 0.24, 0), Vector3(-1.38, 0.13, 0), Vector3(-0.3, 0.12, 0), Vector3(0.62, 0.2, 0), Vector3(0.74, 0.11, 0), Vector3(1.46, 0.17, 0)]:
		kit.tube([Vector3(ice.x, 1.95, 0.4), Vector3(ice.x, 1.95 - ice.y, 0.4)] as Array[Vector3], 0.045, ICE, 7, 0.15)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.6, 0.2, 0.5), SNOW, Vector3(s * 1.38, 0.05, 0.1), Vector3.ZERO, 12)
