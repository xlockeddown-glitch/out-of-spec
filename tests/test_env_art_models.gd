extends RefCounted
## The Gemini environment props and season variants (slice 263) load and hold a mesh.
## None is placed in the world yet; slice 264 does that.

const ENV_MODELS: Array[String] = [
	"zone_aquifer_walkway", "env_ventifact_rock", "env_ventifact_rock_b", "env_dust_drift",
	"env_frost_patch", "env_frost_rock", "env_crater_rim_small", "env_layered_outcrop",
	"env_hematite_blueberries", "env_dust_devil_track", "env_dust_devil_track_b", "env_dust_devil_track_c",
	"env_old_lander_debris",
	"env_survey_stake_flag", "env_greenhouse_moss_patch", "env_greenhouse_moss_patch_dormant",
	"env_lichen_crust_rock", "env_storm_marker_beacon", "env_wind_sock_mast",
	"env_ice_cliff_chunk", "env_basalt_rubble_variant",
]
const VARIANT_BASES: Array[String] = [
	"boulder_a", "boulder_b", "boulder_c", "boulder_d", "bitterberry_shrub",
	"basalt_column_cluster",
]
## Models whose glow part must exist as its own mesh node.
const GLOW_PARTS: Dictionary = {
	"env_survey_stake_flag": "emit_flag_light", "env_storm_marker_beacon": "emit_beacon",
}
const SEASONS: Array[String] = ["mossy", "overrun", "rain", "snow"]


func _first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for child: Node in node.get_children():
		var found: MeshInstance3D = _first_mesh(child)
		if found != null:
			return found
	return null


func _check(model: String) -> String:
	var path: String = CuteLook.model_path("res://assets/voxels/%s.glb" % model)
	if not ResourceLoader.exists(path):
		return "%s is missing." % path
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return "%s did not load as a scene." % path
	var root: Node = scene.instantiate()
	var mesh: MeshInstance3D = _first_mesh(root)
	var has_mesh: bool = mesh != null and mesh.mesh != null and mesh.mesh.get_surface_count() > 0
	root.free()
	return "" if has_mesh else "%s has no mesh." % path


func test_env_props_load() -> String:
	for model: String in ENV_MODELS:
		var problem: String = _check(model)
		if not problem.is_empty():
			return problem
	return ""


func test_season_variants_load() -> String:
	for base: String in VARIANT_BASES:
		for season: String in SEASONS:
			var problem: String = _check("%s_%s" % [base, season])
			if not problem.is_empty():
				return problem
	return ""


func test_glow_parts_are_split_out() -> String:
	for model: String in GLOW_PARTS:
		var scene: PackedScene = load(CuteLook.model_path("res://assets/voxels/%s.glb" % model)) as PackedScene
		if scene == null:
			return "%s did not load." % model
		var root: Node = scene.instantiate()
		var part: Node = root.find_child("*%s*" % GLOW_PARTS[model], true, false)
		var ok: bool = part is MeshInstance3D and (part as MeshInstance3D).mesh != null
		root.free()
		if not ok:
			return "%s has no %s mesh." % [model, GLOW_PARTS[model]]
	return ""
