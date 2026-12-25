class_name RockLook
extends RefCounted
## What each underground zone's rock must be drawn with, for the tests: the shader that draws the
## blocks, the arches, and the color painted on each block. A MultiMesh keeps no colors without a
## window, so those are read from what the rock notes on its Blocks.

const SHADER: String = "res://assets/shaders/cute_rock.gdshader"
## Written out, not read from the game, so that a changed or borrowed color shows.
## No entry for "vein" or "floor" means the zone leaves it to the shader or to its own blocks; none
## for "arch" means the zone's maps have no arch.
const DRAWN: Dictionary[String, Dictionary] = {
	"lava_tubes": { "tint": Color.WHITE, "rough": 1.0, "vein": Color("#CD9DFF"), "floor": Color("#9082AE"), "wall": Color("#78639F"),
		"flatten": 0.93, "arch": Color("#8A76B4"), "trim": Color("#A87B58") },
	"colony_mine": { "tint": Color.WHITE, "rough": 1.0 },
	"ice_caves": { "tint": Color.WHITE, "rough": 1.0 },
	# White with a quarter of the scope's teal: wet rock.
	"flooded_aquifer": { "tint": Color(0.804902, 0.970588, 0.944118), "rough": 0.5, "vein": Color("#CFEFFF") },
	"olympus_caves": { "tint": Color.WHITE, "rough": 1.0, "vein": Color("#FFAD73"), "floor": Color("#C3735B"), "flatten": 0.91, "rust": true },
	"polar_caps": { "tint": Color.WHITE, "rough": 1.0 },
	"valles_marineris": { "tint": Color.WHITE, "rough": 1.0 },
}

## The mean color of the floor blocks and of the wall blocks, as [red, green, blue], in the hub and
## at depth 1. Measured from the game, then written out.
const PAINTED: Dictionary[String, Array] = {
	"lava_tubes": [[[0.3233, 0.3319, 0.3714], [0.2709, 0.3004, 0.3497]], [[0.3548, 0.3496, 0.3850], [0.2711, 0.3007, 0.3499]]],
	"colony_mine": [[[0.3780, 0.3226, 0.3339], [0.3470, 0.2889, 0.2909]], [[0.3786, 0.3235, 0.3350], [0.3372, 0.2870, 0.2952]]],
	"ice_caves": [[[0.5443, 0.5934, 0.6430], [0.5083, 0.5849, 0.6471]], [[0.5439, 0.5931, 0.6428], [0.5118, 0.5849, 0.6441]]],
	"flooded_aquifer": [[[0.2866, 0.3487, 0.3837], [0.2359, 0.2962, 0.3279]], [[0.2856, 0.3479, 0.3829], [0.2372, 0.2965, 0.3282]]],
	"olympus_caves": [[[0.2817, 0.2723, 0.2911], [0.2595, 0.2524, 0.2676]], [[0.2819, 0.2724, 0.2911], [0.2550, 0.2495, 0.2659]]],
	"polar_caps": [[[0.6087, 0.6432, 0.6875], [0.5958, 0.6479, 0.6986]], [[0.6219, 0.6529, 0.6966], [0.5983, 0.6504, 0.7008]]],
	"valles_marineris": [[[0.4924, 0.3993, 0.3646], [0.4814, 0.3584, 0.3298]], [[0.4927, 0.3997, 0.3651], [0.4784, 0.3696, 0.3421]]],
}
## Farther than another seed's or day's map moves a mean at depth 1 (0.002).
const PAINT_TOLERANCE: float = 0.003


## The material the rock blocks are drawn with, or null if it is not the rock shader.
static func skin(rock: Node) -> ShaderMaterial:
	var blocks: MultiMeshInstance3D = rock.get_node_or_null("Blocks") as MultiMeshInstance3D
	if blocks == null or blocks.multimesh == null or blocks.multimesh.mesh == null:
		return null
	var drawn: Material = blocks.material_override
	if drawn == null:
		drawn = (blocks.multimesh.mesh as PrimitiveMesh).material
	var made := drawn as ShaderMaterial
	return made if made != null and made.shader != null and made.shader.resource_path == SHADER else null


## Why `rock`, just built at `depth` (0 or 1), is not drawn as the rock of `zone`, or "".
static func problem(rock: TunnelRock, zone: String, depth: int = 0) -> String:
	var wrong: String = skin_problem(rock, zone)
	return wrong if wrong != "" else paint_problem(rock, zone, depth)


## The same for the colors painted on the blocks alone.
static func paint_problem(rock: TunnelRock, zone: String, depth: int) -> String:
	var node: Node = rock.get_node("Blocks")
	var blocks: Array[Transform3D] = node.get_meta(&"blocks")
	var colors: Array[Color] = node.get_meta(&"colors")
	if colors.size() != blocks.size() or colors.size() != (node as MultiMeshInstance3D).multimesh.instance_count:
		return "%s: %d places and %d colors are noted for the blocks." % [zone, blocks.size(), colors.size()]
	var sums: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var counts: Array[int] = [0, 0]
	for i: int in blocks.size():
		var wall: int = int(blocks[i].origin.y > -0.3)
		sums[wall] += Vector3(colors[i].r, colors[i].g, colors[i].b)
		counts[wall] += 1
	for wall: int in 2:
		var part: String = ["floor", "wall"][wall]
		if counts[wall] < 100:
			return "%s: only %d %s blocks at depth %d." % [zone, counts[wall], part, depth]
		var real: Vector3 = sums[wall] / counts[wall]
		if apart(real, painted(zone, depth, wall)) > PAINT_TOLERANCE:
			return "%s: the %s blocks at depth %d are painted %s, not %s." % [zone, part, depth, real, painted(zone, depth, wall)]
	return ""


## The written mean of the floor (0) or wall (1) blocks.
static func painted(zone: String, depth: int, wall: int) -> Vector3:
	var tone: Array = PAINTED[zone][depth][wall]
	return Vector3(tone[0], tone[1], tone[2])


## How far apart two colors are, in the channel that differs most.
static func apart(left: Vector3, right: Vector3) -> float:
	var gap: Vector3 = (left - right).abs()
	return maxf(gap.x, maxf(gap.y, gap.z))


## The same for the material and the arches alone.
static func skin_problem(rock: TunnelRock, zone: String) -> String:
	var want: Dictionary = DRAWN[zone]
	var made: ShaderMaterial = skin(rock)
	if made == null:
		return "%s: the blocks are not drawn with the rock shader." % zone
	# [shader parameter, the color or null when the zone sets none]
	for pair: Array in [["tint", want["tint"]], ["vein_color", want.get("vein")], ["floor_mean", want.get("floor")], ["wall_mean", want.get("wall")]]:
		var real: Variant = made.get_shader_parameter(pair[0])
		if (real == null) != (pair[1] == null) or (real != null and not _same(real, pair[1])):
			return "%s: the rock's %s is %s, not %s." % [zone, pair[0], real, pair[1]]
	if not is_equal_approx(float(made.get_shader_parameter("roughness_value")), float(want["rough"])):
		return "%s: the rock's roughness is %s, not %s." % [zone, made.get_shader_parameter("roughness_value"), want["rough"]]
	if made.get_shader_parameter("flatten") != want.get("flatten"):
		return "%s: the rock's flatten is %s, not %s." % [zone, made.get_shader_parameter("flatten"), want.get("flatten")]
	if made.get_shader_parameter("rust_strata") != want.get("rust"):
		return "%s: the rock's rust strata are %s, not %s." % [zone, made.get_shader_parameter("rust_strata"), want.get("rust")]
	if made.get_shader_parameter("relief") == null or not is_equal_approx(float(made.get_shader_parameter("relief_deep")), 0.6):
		return "%s: the rock has lost its relief." % zone
	if rock.has_node("Blocks/WallCrystals") != (zone == "lava_tubes"):
		return "%s: wall crystals belong in the Lava Tubes, and only there." % zone
	return _arch_problem(rock, zone, want)


static func _arch_problem(rock: TunnelRock, zone: String, want: Dictionary) -> String:
	if rock._lintels.size() != rock._lintel_trims.size():
		return "%s: %d arches have %d trims." % [zone, rock._lintels.size(), rock._lintel_trims.size()]
	if not want.has("arch"):
		return "" if rock._lintels.is_empty() else "%s: it has arches now, so write down their colors here." % zone
	for middle: Vector3 in rock._lintels:
		if not _same(rock._lintels[middle].albedo_color, want["arch"]):
			return "%s: the arch at %s is %s, not %s." % [zone, middle, rock._lintels[middle].albedo_color, want["arch"]]
		if not _same(rock._lintel_trims[middle].albedo_color, want["trim"]):
			return "%s: the arch trim at %s is %s, not %s." % [zone, middle, rock._lintel_trims[middle].albedo_color, want["trim"]]
	return ""


## The same color; an arch fades when the rover is near, so alpha is left out.
static func _same(real: Color, want: Color) -> bool:
	return Color(real, 1.0).is_equal_approx(Color(want, 1.0))
