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
		if String(prop["kind"]).begins_with("env_"):
			out.append(prop)
	return out


func test_every_env_kind_has_a_model_and_recipe() -> String:
	for zone: String in ZoneEnvDressing.WEIGHTS:
		for kind: StringName in ZoneEnvDressing.extra(zone):
			if not ZoneScatter.RECIPES.has(kind):
				return "%s has no recipe" % kind
			if not kind in EnvScatter.ALLOWED_MODELS:
				return "%s is not an env model" % kind
			var recipe: Array = ZoneScatter.RECIPES[kind]
			if recipe.size() < 4 or not ResourceLoader.exists(recipe[3]):
				return "%s has no model file" % kind
	return ""


func test_each_zone_only_gets_its_allowed_models() -> String:
	var seen: Dictionary = {}
	for zone: String in ZONES:
		var allowed: Dictionary = ZoneEnvDressing.extra(zone)
		for seed_value: int in SEEDS:
			for depth: int in [0, 2, 3]:
				for prop: Dictionary in _env(ZoneScatter.zone_props(zone, depth, seed_value, 0)):
					if not allowed.has(prop["kind"]):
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
		var a: Array[Dictionary] = ZoneScatter.zone_props(zone, 0, 99, 0)
		var b: Array[Dictionary] = ZoneScatter.zone_props(zone, 0, 99, 0)
		if ZoneScatter.signature(a) != ZoneScatter.signature(b):
			return "%s hub differs between two rolls" % zone
	return ""


func test_off_keep_clear_cells() -> String:
	for zone: String in ZONES:
		for seed_value: int in SEEDS:
			var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(zone, 0, {}, seed_value, 0)
			for prop: Dictionary in _env(ZoneScatter.zone_props(zone, 0, seed_value, 0)):
				if keep.has(prop["cell"]):
					return "%s %s sits on keep-clear cell %s" % [zone, prop["kind"], prop["cell"]]
	return ""
