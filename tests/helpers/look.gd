extends RefCounted
## Drops the models, meshes and worked-out layouts that are cached for one look (slice 300 cute look).
## The runner parses before the autoloads exist, so scripts are reached with load(), not class names.


## Call it when the look changes, and again when it changes back, so each look is built fresh.
static func forget_models() -> void:
	for file: String in ["zone_scatter", "env_scatter", "hill_dressing", "frost_dressing", "landing_dressing",
			"basalt_dressing", "road_lamps", "map_fill_near"]:
		(load("res://scripts/world/%s.gd" % file) as GDScript).call(&"reset")
	(load("res://scripts/world/big_scatter.gd") as GDScript).call(&"clear_stone_cache")
	((load("res://scripts/world/env_dressing.gd") as GDScript).get(&"_decal_meshes") as Dictionary).clear()
	# The path network resets most of the rest (and what hangs off it); the two after it are named
	# so that this stays true if that list changes.
	for file: String in ["path_network", "exit_signposts", "surface_scatter"]:
		(load("res://scripts/world/%s.gd" % file) as GDScript).call(&"reset")


## Runs `check` with the look forced (1 cute, 0 classic), dropping the caches on the way in and out.
static func with_look(cute: bool, check: Callable) -> Variant:
	var look: GDScript = load("res://scripts/world/cute_look.gd") as GDScript
	var was: int = int(look.get(&"_forced"))
	look.set(&"_forced", int(cute))
	forget_models()
	var result: Variant = check.call()
	look.set(&"_forced", was)
	forget_models()
	return result
