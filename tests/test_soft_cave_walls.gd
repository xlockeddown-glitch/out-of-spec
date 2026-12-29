extends RefCounted
## Slice 927. Check the drawn rock, including the rooms that share its shader.

const Zones := preload("res://tests/test_zone_rock.gd")
const VEINS: Dictionary[String, Color] = {
	"lava_crawl": Color("#ff8a3c"), "ice_crawl": Color("#dff6ff"), "polar_crawl": Color.WHITE,
	"aquifer_crawl": Color("#cfefff"), "singing_cave": Color("#ffc9f2"),
	"olympus_crawl": Color("#ffad73"), "valles_crawl": Color("#ffc08a"),
}


func test_only_the_crawl_mesh_uses_soft_rock() -> String:
	var met_white := false
	for id: String in WalkArea.ids():
		if UmbraStone.post_of(id) > 0:
			continue
		var area: WalkArea = WalkArea.get_area(id)
		var root := Node3D.new()
		CrawlGround.lay(root, area, StandardMaterial3D.new())
		var part := root.get_node_or_null("CrawlGround") as MeshInstance3D
		var skin: ShaderMaterial = part.material_override as ShaderMaterial if part != null else null
		root.free()
		if skin == null or skin.shader == null or skin.shader.resource_path != RockLook.SHADER:
			return "Missing rock material in " + id
		if skin.get_shader_parameter("soft") != (0.0 if id == WhiteWalk.ID else 1.0):
			return "Wrong rock lighting in " + id
		if skin.get_shader_parameter("vein_color") != VEINS.get(id, Color("#e0a860")):
			return "Changed mineral color in " + id
		for key: String in ["warp_m", "lift_m", "flatten"]:
			if skin.get_shader_parameter(key) != 0.0:
				return "%s changes %s on the shared mesh" % [id, key]
		if id == WhiteWalk.ID:
			met_white = true
			if skin.get_shader_parameter("relief") != GroundRelief.picture() or skin.get_shader_parameter("relief_deep") != 0.42:
				return "The White Walk lost its ground relief"
			if skin.get_shader_parameter("painted") != 1.0 or skin.get_shader_parameter("roughness_value") != null:
				return "The White Walk changed its finish"
	return "" if met_white else "The White Walk was skipped"


func test_zone_rocks_and_ledges_keep_their_shader_default() -> String:
	return Zones.new()._with_rocks([0], 1, func(built: Array[Array]) -> String:
		for entry: Array in built:
			var rock: TunnelRock = entry[2]
			var skin: ShaderMaterial = RockLook.skin(rock)
			# Headless materials return null for a uniform left at its shader default.
			if skin == null or not skin.shader.code.contains("uniform float soft = 0.0;"):
				return "Missing rock shader or changed default in " + str(entry[0])
			var value: Variant = skin.get_shader_parameter("soft")
			if value != null and value != 0.0:
				return "Soft rock on zone blocks in " + str(entry[0])
			var ledge := rock.get_node_or_null("Blocks/Ledge") as MultiMeshInstance3D
			if ledge != null and (ledge.multimesh.mesh as PrimitiveMesh).material != skin:
				return "The ledge has different rock in " + str(entry[0])
		return "" if built.size() == RockLook.DRAWN.size() else "Missing zone rocks")
