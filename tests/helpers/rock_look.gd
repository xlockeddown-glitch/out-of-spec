class_name RockLook
extends RefCounted
## What each underground zone's rock must be drawn with, for the tests. The blocks' own colors
## can't be read without a window, so this reads the shader that draws them and the arches.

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


## Why `rock`, just built, is not drawn as the rock of `zone`, or "".
static func problem(rock: TunnelRock, zone: String) -> String:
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
