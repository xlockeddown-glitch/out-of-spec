extends RefCounted
## Drops the models, meshes and worked-out layouts that are cached while the farm is built (slice 300).
## The runner parses before the autoloads exist, so scripts are reached with load(), not class names.


## Call it before a check that must see models built fresh, and again after one that changed them.
static func forget_models() -> void:
	for file: String in ["zone_scatter", "env_scatter", "hill_dressing", "frost_dressing", "landing_dressing",
			"basalt_dressing", "road_lamps", "map_fill_near", "street_kit"]:
		(load("res://scripts/world/%s.gd" % file) as GDScript).call(&"reset")
	(load("res://scripts/world/big_scatter.gd") as GDScript).call(&"clear_stone_cache")
	((load("res://scripts/world/env_dressing.gd") as GDScript).get(&"_decal_meshes") as Dictionary).clear()
	# The path network resets most of the rest (and what hangs off it); the two after it are named
	# so that this stays true if that list changes.
	for file: String in ["path_network", "exit_signposts", "surface_scatter"]:
		(load("res://scripts/world/%s.gd" % file) as GDScript).call(&"reset")


## Runs `check` on models built fresh for it, and leaves none of them behind.
static func with_fresh_models(check: Callable) -> Variant:
	forget_models()
	var result: Variant = check.call()
	forget_models()
	return result
