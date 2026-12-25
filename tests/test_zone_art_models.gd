extends RefCounted
## The zone art models (slice 281) load and hold a mesh. None is placed yet; slice 282 does that.

const ZONE_MODELS: Array[String] = [
	"zone_ice_stalactite", "zone_lava_glass_shard", "zone_basalt_pillar_stub",
	"zone_aquifer_mineral_crust", "zone_moon_regolith_boulder", "zone_belt_ore_chunk",
	"zone_phobos_grooved_rock", "zone_valles_layered_slab", "zone_olympus_lava_bomb",
	"zone_salt_crust", "zone_polar_co2_slab", "zone_cave_drip_pool",
	"maybe_shed", "maybe_chute", "maybe_robot",
	"marmalade_rover", "claim_board", "claim_stake",
	"sighting_mark", "check_post", "patch_sign",
]


func _first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for child: Node in node.get_children():
		var found: MeshInstance3D = _first_mesh(child)
		if found != null:
			return found
	return null


func test_zone_models_load() -> String:
	for model: String in ZONE_MODELS:
		var path: String = CuteLook.model_path("res://assets/voxels/%s.glb" % model)
		if not ResourceLoader.exists(path):
			return "%s is missing." % path
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			return "%s did not load as a scene." % path
		var root: Node = scene.instantiate()
		var mesh: MeshInstance3D = _first_mesh(root)
		var ok: bool = mesh != null and mesh.mesh != null and mesh.mesh.get_surface_count() > 0
		root.free()
		if not ok:
			return "%s has no mesh." % path
	return ""


func test_models_listed_in_readme() -> String:
	var text: String = FileAccess.get_file_as_string("res://assets/voxels/README.md")
	for model: String in ZONE_MODELS:
		if not text.contains("`%s.glb`" % model):
			return "%s is not listed in the asset README." % model
	return ""
