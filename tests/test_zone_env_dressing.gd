extends RefCounted
## Slice 278: env models in the zone and hub scatter. Deterministic, off keep-clear cells,
## and each zone gets only its own models.

const SEEDS: Array[int] = [7, 99, 424242]
const ZONES: Array[String] = [
	"lava_tubes", "flooded_aquifer", "colony_mine", "ice_caves", "phobos", "deimos",
	"valles_marineris", "olympus_caves", "polar_caps",
]
const MOONS: Array[String] = ["phobos", "deimos"]


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		ZoneScatter.reset()


func _env(list: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for prop: Dictionary in list:
		if ZoneEnvDressing.KINDS.has(StringName(prop["kind"])):
			out.append(prop)
	return out


func test_every_env_kind_has_a_model_and_recipe() -> String:
	var used: Dictionary = {}
	for zone: String in ZoneEnvDressing.WEIGHTS:
		for kind: StringName in ZoneEnvDressing.extra(zone):
			used[kind] = true
			if not ZoneEnvDressing.KINDS.has(kind):
				return "%s is weighted but not in KINDS" % kind
	for kind: StringName in ZoneEnvDressing.KINDS:
		if not used.has(kind):
			return "%s is in KINDS but no zone uses it" % kind
		if not ZoneScatter.RECIPES.has(kind):
			return "%s has no recipe" % kind
		if String(kind).begins_with("env_") and not kind in EnvScatter.ALLOWED_MODELS:
			return "%s is not an env model" % kind
		var recipe: Array = ZoneScatter.RECIPES[kind]
		if recipe.size() < 4 or not ResourceLoader.exists(CuteLook.model_path(recipe[3])):
			return "%s has no model file" % kind
		ZoneScatter.reset()
		if ZoneScatter._model_mesh(kind, recipe[3]) == null:
			return "%s model did not load" % kind
	ZoneScatter.reset()
	if not ZoneScatter._model_meshes.is_empty():
		return "reset left cached models"
	return ""


func test_each_zone_only_gets_its_allowed_models() -> String:
	var seen: Dictionary = {}
	for zone: String in ZONES:
		var allowed: Dictionary = ZoneEnvDressing.extra(zone)
		for seed_value: int in SEEDS:
			for depth: int in [0, 2, 3]:
				for prop: Dictionary in _env(ZoneScatter.zone_props(zone, depth, seed_value, 0)):
					if not allowed.has(StringName(prop["kind"])):
						return "%s got %s" % [zone, prop["kind"]]
					seen[zone] = true
	for zone: String in ZONES:
		if not seen.has(zone):
			return "%s never got an env model" % zone
	return ""


func test_zone_themes() -> String:
	for zone: String in ["lava_tubes", "valles_marineris", "olympus_caves"]:
		var extra: Dictionary = ZoneEnvDressing.extra(zone)
		if not (extra.has(&"env_basalt_rubble_variant") and (extra.has(&"env_ventifact_rock") or extra.has(&"env_ventifact_rock_b")) and extra.has(&"env_layered_outcrop")):
			return "%s misses its rock set" % zone
	for zone: String in ["ice_caves", "polar_caps"]:
		var extra: Dictionary = ZoneEnvDressing.extra(zone)
		if not (extra.has(&"env_frost_patch") and extra.has(&"env_frost_rock") and extra.has(&"env_ice_cliff_chunk")):
			return "%s misses its frost set" % zone
	var aquifer: Dictionary = ZoneEnvDressing.extra("flooded_aquifer")
	if not (aquifer.has(&"env_lichen_crust_rock") and aquifer.has(&"env_greenhouse_moss_patch")):
		return "aquifer misses lichen or moss"
	for zone: String in MOONS:
		var extra: Dictionary = ZoneEnvDressing.extra(zone)
		if not (extra.has(&"env_old_lander_debris") and extra.has(&"env_survey_stake_flag")):
			return "%s misses debris or stakes" % zone
		if extra.has(&"env_hematite_blueberries"):
			return "%s has hematite" % zone
	for zone: String in ZONES:
		if not zone in MOONS and not ZoneEnvDressing.extra(zone).has(&"env_hematite_blueberries"):
			return "%s has no hematite" % zone
	return ""


func test_deterministic() -> String:
	for zone: String in ZONES:
		for seed_value: int in SEEDS:
			for depth: int in [0, 2]:
				var a: Array[Dictionary] = ZoneScatter.zone_props(zone, depth, seed_value, 0)
				ZoneScatter.reset() # A guest rebuilds the weight table from nothing.
				var b: Array[Dictionary] = ZoneScatter.zone_props(zone, depth, seed_value, 0)
				if ZoneScatter.signature(a) != ZoneScatter.signature(b):
					return "%s depth %d seed %d differs between two rolls" % [zone, depth, seed_value]
	return ""


func test_off_keep_clear_cells() -> String:
	for zone: String in ZONES:
		for seed_value: int in SEEDS:
			for depth: int in [0, 2, 3]:
				var data: Dictionary = {}
				if depth > 0:
					data = ZoneScatter._plain_layout(zone, depth, seed_value, 0)
					if data.is_empty():
						continue
				var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(zone, depth, data, seed_value, int(data.get("day", 0)))
				for prop: Dictionary in _env(ZoneScatter.zone_props(zone, depth, seed_value, 0, data)):
					if keep.has(prop["cell"]):
						return "%s depth %d %s sits on keep-clear cell %s" % [zone, depth, prop["kind"], prop["cell"]]
	return ""


func test_zone_models_stay_in_their_own_zones() -> String:
	var homes: Dictionary = {
		&"zone_aquifer_mineral_crust": ["flooded_aquifer"],
		&"zone_basalt_pillar_stub": ["lava_tubes", "olympus_caves"],
		&"zone_cave_drip_pool": ["ice_caves"],
		&"zone_lava_glass_shard": ["lava_tubes"],
		&"zone_moon_regolith_boulder": ["phobos", "deimos"],
		&"zone_olympus_lava_bomb": ["olympus_caves"],
		&"zone_phobos_grooved_rock": ["phobos"],
		&"zone_polar_co2_slab": ["polar_caps"],
		&"zone_salt_crust": ["colony_mine", "valles_marineris", "olympus_caves"],
		&"zone_valles_layered_slab": ["valles_marineris"],
		&"zone_belt_ore_chunk": ["asteroid_belt"],
	}
	for kind: StringName in homes:
		if not ZoneEnvDressing.KINDS.has(kind):
			return "%s missing from KINDS" % kind
		for zone: String in ZoneScatter.ZONES:
			if ZoneEnvDressing.extra(zone).has(kind) != (zone in homes[kind]):
				return "%s weighted wrongly in %s" % [kind, zone]
	for zone: String in ZoneEnvDressing.WEIGHTS:
		if ZoneEnvDressing.extra(zone).has(&"zone_ice_stalactite"):
			return "zone_ice_stalactite should stay unplaced"
	return ""


func test_zone_boxes_match_readme_sizes() -> String:
	# README sizes (metres) x 10, the same convention as the env_* boxes.
	var sizes: Dictionary = {
		&"zone_aquifer_mineral_crust": Vector3i(14, 5, 12), &"zone_basalt_pillar_stub": Vector3i(16, 16, 16),
		&"zone_cave_drip_pool": Vector3i(12, 5, 12), &"zone_lava_glass_shard": Vector3i(10, 12, 10),
		&"zone_moon_regolith_boulder": Vector3i(16, 12, 16), &"zone_olympus_lava_bomb": Vector3i(12, 9, 10),
		&"zone_phobos_grooved_rock": Vector3i(16, 10, 12), &"zone_polar_co2_slab": Vector3i(14, 6, 12),
		&"zone_salt_crust": Vector3i(16, 3, 16), &"zone_valles_layered_slab": Vector3i(16, 12, 12),
		&"zone_belt_ore_chunk": Vector3i(10, 8, 10),
	}
	for kind: StringName in sizes:
		if ZoneEnvDressing.KINDS.get(kind) != sizes[kind]:
			return "%s box is %s, README says %s" % [kind, ZoneEnvDressing.KINDS.get(kind), sizes[kind]]
	return ""


func test_zone_boxes_match_mesh_proportions() -> String:
	# The scatter scales each mesh to its box, so the box must have the mesh's proportions.
	for kind: StringName in ZoneEnvDressing.KINDS:
		if not String(kind).begins_with("zone_"):
			continue
		ZoneScatter.reset()
		var mesh: Mesh = ZoneScatter._model_mesh(kind, ZoneScatter.RECIPES[kind][3])
		if mesh == null:
			return "%s model did not load" % kind
		var size: Vector3 = mesh.get_aabb().size
		var box: Vector3i = ZoneEnvDressing.KINDS[kind]
		var scale_x: float = float(box.x) / size.x
		if absf(float(box.y) / size.y / scale_x - 1.0) > 0.15 or absf(float(box.z) / size.z / scale_x - 1.0) > 0.15:
			return "%s box %s does not match mesh %s" % [kind, box, size]
	ZoneScatter.reset()
	return ""
