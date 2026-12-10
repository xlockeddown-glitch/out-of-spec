extends RefCounted
## EnvScatter and EnvDressing: biome-weighted permanent props and day-driven seasonal scatter.

const SEEDS: Array[int] = [7, 99, 424242]

var _blocked_cache: Dictionary = {}
var _lanes_ready: bool = false
var _lanes: Dictionary[Vector2i, bool] = {}
var _branches: Dictionary[Vector2i, bool] = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		EnvScatter.reset()
		SurfaceScatter.reset()


func _rejection_sets(world_seed: int) -> Dictionary:
	if not _lanes_ready:
		_lanes = BigScatter.lane_cells(2.0)
		_branches = BigScatter.branch_cells(2.0)
		_lanes_ready = true
	if not _blocked_cache.has(world_seed):
		var scatter_cells: Dictionary[Vector2i, bool] = {}
		for prop: Dictionary in SurfaceScatter.props(world_seed):
			for c: Vector2i in prop["cells"]:
				scatter_cells[c] = true
		for prop: Dictionary in BigScatter.props(world_seed):
			for c: Vector2i in prop["cells"]:
				scatter_cells[c] = true
		_blocked_cache[world_seed] = {
			"big_clear": BigScatter.keep_clear(world_seed),
			"small_clear": SurfaceScatter.keep_clear(world_seed),
			"scatter_cells": scatter_cells,
		}
	return _blocked_cache[world_seed]


func _check_props_clear(world_seed: int, props: Array[Dictionary], label: String) -> String:
	var sets: Dictionary = _rejection_sets(world_seed)
	var big_clear: Dictionary = sets["big_clear"]
	var small_clear: Dictionary = sets["small_clear"]
	var scatter_cells: Dictionary = sets["scatter_cells"]
	for prop: Dictionary in props:
		var at: Vector2 = prop["at"]
		var cell: Vector2i = Terrain.cell_at(at)
		var model: StringName = prop["model"]
		if big_clear.has(cell):
			return "%s seed %d: %s at %s sits in BigScatter.keep_clear" % [label, world_seed, model, at]
		if small_clear.has(cell):
			return "%s seed %d: %s at %s sits in SurfaceScatter.keep_clear" % [label, world_seed, model, at]
		if _lanes.has(cell):
			return "%s seed %d: %s at %s sits in BigScatter.lane_cells(2.0)" % [label, world_seed, model, at]
		if _branches.has(cell):
			return "%s seed %d: %s at %s sits in BigScatter.branch_cells(2.0)" % [label, world_seed, model, at]
		if BiomeData.is_road_cell(cell):
			return "%s seed %d: %s at %s sits on a road cell" % [label, world_seed, model, at]
		if scatter_cells.has(cell):
			return "%s seed %d: %s at %s sits on a SurfaceScatter/BigScatter prop cell" % [label, world_seed, model, at]
		if SurfaceScatter.in_open_band(at, BiomeData.biome_at(at)):
			return "%s seed %d: %s at %s sits in SurfaceScatter.in_open_band" % [label, world_seed, model, at]
	return ""


func _models_in(props: Array[Dictionary]) -> Dictionary[StringName, int]:
	var counts: Dictionary[StringName, int] = {}
	for prop: Dictionary in props:
		var model: StringName = prop["model"]
		counts[model] = counts.get(model, 0) + 1
	return counts


func test_permanent_deterministic_and_allowed() -> String:
	for seed_value: int in SEEDS:
		var first: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		var second: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		if first != second:
			return "Seed %d permanent_props differed on repeat call" % seed_value
		EnvScatter.reset()
		var after_reset: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		if first != after_reset:
			return "Seed %d permanent_props changed after reset()" % seed_value
		if first.is_empty():
			return "Seed %d permanent_props is empty" % seed_value
		for prop: Dictionary in first:
			var model: StringName = prop["model"]
			if not model in EnvScatter.ALLOWED_MODELS:
				return "Seed %d emitted disallowed model %s" % [seed_value, model]
	return ""


func test_permanent_keep_clear() -> String:
	for seed_value: int in SEEDS:
		var problem: String = _check_props_clear(seed_value, EnvScatter.permanent_props(seed_value), "permanent")
		if not problem.is_empty():
			return problem
	return ""


func test_wind_sock_near_farm() -> String:
	var farm_centre: Vector2 = BiomeData.centre(BiomeData.FARM)
	var farm_reach: float = BiomeData.reach(BiomeData.FARM)
	for seed_value: int in SEEDS:
		var found: Array[Vector2] = []
		for prop: Dictionary in EnvScatter.permanent_props(seed_value):
			if prop["model"] == &"env_wind_sock_mast":
				found.append(prop["at"])
		if found.size() != 1:
			return "Seed %d has %d wind socks, expected 1" % [seed_value, found.size()]
		var gap: float = absf(found[0].distance_to(farm_centre) - farm_reach)
		if gap > 20.0:
			return "Seed %d wind sock at %s is %.1f m from the farm circle (limit 20 m)" % [seed_value, found[0], gap]
	return ""


func test_season_for_day_boundaries() -> String:
	var cases: Dictionary[int, StringName] = {
		0: &"spring",
		1: &"spring",
		7: &"spring",
		8: &"summer",
		14: &"summer",
		15: &"autumn",
		21: &"autumn",
		22: &"winter",
		28: &"winter",
		29: &"spring",
	}
	for day: int in cases:
		var got: StringName = EnvScatter.season_for_day(day)
		if got != cases[day]:
			return "season_for_day(%d) was %s, expected %s" % [day, got, cases[day]]
	return ""


func test_seasonal_models_by_season() -> String:
	for seed_value: int in SEEDS:
		var winter: Array[Dictionary] = EnvScatter.seasonal_props(seed_value, 22)
		var winter_counts: Dictionary[StringName, int] = _models_in(winter)
		if winter_counts.get(&"env_frost_patch", 0) == 0:
			return "Seed %d winter has no env_frost_patch" % seed_value
		if winter_counts.get(&"env_greenhouse_moss_patch_dormant", 0) == 0:
			return "Seed %d winter has no env_greenhouse_moss_patch_dormant" % seed_value
		if winter_counts.get(&"env_greenhouse_moss_patch", 0) > 0:
			return "Seed %d winter has green env_greenhouse_moss_patch" % seed_value

		var summer: Array[Dictionary] = EnvScatter.seasonal_props(seed_value, 8)
		var summer_counts: Dictionary[StringName, int] = _models_in(summer)
		if summer_counts.get(&"env_greenhouse_moss_patch", 0) == 0:
			return "Seed %d summer has no env_greenhouse_moss_patch" % seed_value
		if summer_counts.get(&"env_dust_devil_track", 0) == 0:
			return "Seed %d summer has no env_dust_devil_track" % seed_value
		if summer_counts.get(&"env_frost_patch", 0) > 0 or summer_counts.get(&"env_frost_rock", 0) > 0:
			return "Seed %d summer has frost props" % seed_value

		var autumn: Array[Dictionary] = EnvScatter.seasonal_props(seed_value, 15)
		var autumn_counts: Dictionary[StringName, int] = _models_in(autumn)
		for forbidden: StringName in [&"env_frost_patch", &"env_frost_rock", &"env_greenhouse_moss_patch", &"env_greenhouse_moss_patch_dormant", &"env_dust_devil_track"]:
			if autumn_counts.get(forbidden, 0) > 0:
				return "Seed %d autumn has forbidden prop %s" % [seed_value, forbidden]

		for list: Array[Dictionary] in [winter, summer, autumn]:
			for prop: Dictionary in list:
				if prop.get("group") != &"season":
					return "Seed %d seasonal prop missing group=&'season'" % seed_value
				if not prop["model"] in EnvScatter.ALLOWED_MODELS:
					return "Seed %d seasonal prop has disallowed model %s" % [seed_value, prop["model"]]
	return ""


func test_season_boundary_and_same_season_stability() -> String:
	for seed_value: int in SEEDS:
		var day_a: int = 7 # spring
		var day_b: int = 8 # summer
		if EnvScatter.state_key(seed_value, day_a) == EnvScatter.state_key(seed_value, day_b):
			return "Seed %d state_key did not change across spring->summer boundary" % seed_value
		if EnvScatter.seasonal_props(seed_value, day_a) == EnvScatter.seasonal_props(seed_value, day_b):
			return "Seed %d seasonal_props did not change across spring->summer boundary" % seed_value

		# Find two days in the same season with matching drift_active state.
		var checked_same: bool = false
		for d1: int in range(1, 28):
			var s1: StringName = EnvScatter.season_for_day(d1)
			var dr1: bool = EnvScatter.drift_active(seed_value, d1)
			for d2: int in range(d1 + 1, 29):
				if EnvScatter.season_for_day(d2) == s1 and EnvScatter.drift_active(seed_value, d2) == dr1:
					if EnvScatter.state_key(seed_value, d1) != EnvScatter.state_key(seed_value, d2):
						return "Seed %d state_key differed for same-season same-drift days %d and %d" % [seed_value, d1, d2]
					if EnvScatter.seasonal_props(seed_value, d1) != EnvScatter.seasonal_props(seed_value, d2):
						return "Seed %d seasonal_props differed for same-season same-drift days %d and %d" % [seed_value, d1, d2]
					checked_same = true
					break
			if checked_same:
				break
		if not checked_same:
			return "Seed %d could not find two same-season days with equal drift state" % seed_value
	return ""


func test_drift_window_and_drift_props() -> String:
	for seed_value: int in SEEDS:
		var drift_day: int = -1
		var clear_day: int = -1
		for day: int in range(1, 201):
			var expected: bool = EnvScatter.storm_on(seed_value, day) \
					or (day > 1 and EnvScatter.storm_on(seed_value, day - 1)) \
					or (day > 2 and EnvScatter.storm_on(seed_value, day - 2))
			var got: bool = EnvScatter.drift_active(seed_value, day)
			if got != expected:
				return "Seed %d day %d drift_active=%s, expected %s" % [seed_value, day, got, expected]
			if got and drift_day < 0:
				drift_day = day
			if not got and clear_day < 0:
				clear_day = day
		if drift_day < 0 or clear_day < 0:
			return "Seed %d days 1..200 did not have both drift and non-drift days" % seed_value
		var with_drift: Dictionary[StringName, int] = _models_in(EnvScatter.seasonal_props(seed_value, drift_day))
		var without_drift: Dictionary[StringName, int] = _models_in(EnvScatter.seasonal_props(seed_value, clear_day))
		if with_drift.get(&"env_dust_drift", 0) == 0:
			return "Seed %d drift day %d produced no env_dust_drift props" % [seed_value, drift_day]
		if without_drift.get(&"env_dust_drift", 0) > 0:
			return "Seed %d non-drift day %d produced env_dust_drift props" % [seed_value, clear_day]
	return ""


func test_seasonal_keep_clear() -> String:
	for seed_value: int in SEEDS:
		var days_to_check: Array[int] = [1, 8, 15, 22]
		for day: int in range(1, 201):
			if EnvScatter.drift_active(seed_value, day):
				if not day in days_to_check:
					days_to_check.append(day)
				break
		for day: int in days_to_check:
			var problem: String = _check_props_clear(seed_value, EnvScatter.seasonal_props(seed_value, day), "seasonal day %d" % day)
			if not problem.is_empty():
				return problem
	return ""


func test_env_dressing_and_main_farm_wiring() -> String:
	var dressing := EnvDressing.new()
	dressing.build(SEEDS[0], 22)
	var has_groups: bool = dressing.get_node_or_null("Permanent") != null and dressing.get_node_or_null("Season") != null
	var colliders: int = dressing.find_children("*", "CollisionObject3D", true, false).size() \
			+ dressing.find_children("*", "CollisionShape3D", true, false).size()
	dressing.free()
	if not has_groups:
		return "EnvDressing.build() did not create Permanent and Season groups"
	if colliders > 0:
		return "EnvDressing added %d collision nodes" % colliders
	var main_farm: GDScript = load("res://scripts/main_farm.gd") as GDScript
	if main_farm == null or not main_farm.source_code.contains("EnvDressing"):
		return "scripts/main_farm.gd does not reference EnvDressing"
	var fallback: String = EnvScatter.variant_path("res://assets/voxels/unknown_prop.glb", &"winter", true)
	if fallback != "res://assets/voxels/unknown_prop.glb":
		return "variant_path altered an unsupported base path: %s" % fallback
	return ""


func test_variants_swap_with_season() -> String:
	var base: String = "res://assets/voxels/basalt_column_cluster.glb"
	var cases: Dictionary = {&"winter": "_snow", &"autumn": "_rain", &"summer": "_mossy"}
	for season: StringName in cases:
		var want: String = base.get_basename() + String(cases[season]) + ".glb"
		if EnvScatter.variant_path(base, season, false) != want:
			return "%s did not pick %s" % [season, want]
	if EnvScatter.variant_path(base, &"spring", false) != base:
		return "spring should keep the base model"
	if EnvScatter.variant_path(base, &"winter", true) != base.get_basename() + "_overrun.glb":
		return "a drift should pick the overrun look"
	var hill: GDScript = load("res://scripts/world/hill_dressing.gd") as GDScript
	if hill == null or not hill.source_code.contains("EnvScatter.variant_path"):
		return "HillDressing does not swap variants"
	return ""


func test_seeds_differ_and_dressing_places_models() -> String:
	EnvScatter.reset()
	var a: Array[Dictionary] = EnvScatter.permanent_props(SEEDS[0])
	var b: Array[Dictionary] = EnvScatter.permanent_props(SEEDS[1])
	var a_again: Array[Dictionary] = EnvScatter.permanent_props(SEEDS[0])
	if a.is_empty() or a == b:
		return "different seeds should give different, non-empty scatter"
	if a != a_again:
		return "seed A, B, A should give the same A"
	var dressing := EnvDressing.new()
	dressing.build(SEEDS[0], 22)
	var perm_children: int = dressing.get_node("Permanent").get_child_count()
	var season_children: int = dressing.get_node("Season").get_child_count()
	dressing.free()
	if perm_children == 0 or season_children == 0:
		return "EnvDressing placed no models (permanent %d, season %d)" % [perm_children, season_children]
	return ""


func _clusters_of(props: Array[Dictionary]) -> Dictionary:
	var groups: Dictionary = {}
	for prop: Dictionary in props:
		if not prop.has("cluster"):
			continue
		var key: Vector2i = prop["cluster"]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(prop)
	return groups


func test_clusters_deterministic() -> String:
	for seed_value: int in SEEDS:
		var first: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		var second: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		EnvScatter.reset()
		var third: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		if first != second or first != third:
			return "Seed %d cluster scatter differed between calls or after reset()" % seed_value
		var multi: int = 0
		for key: Vector2i in _clusters_of(first):
			if _clusters_of(first)[key].size() >= 2:
				multi += 1
		if multi == 0:
			return "Seed %d has no cluster with 2 or more members" % seed_value
	return ""


func test_cluster_members_respect_keep_clear() -> String:
	for seed_value: int in SEEDS:
		var groups: Dictionary = _clusters_of(EnvScatter.permanent_props(seed_value))
		for key: Vector2i in groups:
			var members: Array = groups[key]
			var anchor: Dictionary = members[0]
			var seen: Dictionary[Vector2i, bool] = {}
			for member: Dictionary in members:
				var at: Vector2 = member["at"]
				var cell: Vector2i = Terrain.cell_at(at)
				if seen.has(cell):
					return "Seed %d cluster %s has two members in terrain cell %s" % [seed_value, key, cell]
				seen[cell] = true
				var problem: String = _check_props_clear(seed_value, [member] as Array[Dictionary], "cluster member")
				if not problem.is_empty():
					return problem
				var anchor_at: Vector2 = anchor["at"]
				if at.distance_to(anchor_at) > 4.5:
					return "Seed %d cluster %s member %s is %.1f m from its anchor (limit 4.5)" % [seed_value, key, member["model"], at.distance_to(anchor_at)]
				if not member["model"] in EnvScatter.ALLOWED_MODELS or BiomeData.biome_at(at) == BiomeData.FARM:
					return "Seed %d cluster %s member %s is not allowed there" % [seed_value, key, member["model"]]
	return ""


func test_density_band_per_biome() -> String:
	for seed_value: int in SEEDS:
		var props: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		var accepted: Array[Vector2i] = EnvScatter._accepted_cells
		var cells_by_biome: Dictionary = {}
		for cell: Vector2i in accepted:
			var centre := Vector2((float(cell.x) + 0.5) * EnvScatter.CELL_M, (float(cell.y) + 0.5) * EnvScatter.CELL_M)
			var b: StringName = BiomeData.biome_at(centre)
			cells_by_biome[b] = int(cells_by_biome.get(b, 0)) + 1
		var props_by_biome: Dictionary = {}
		var total: int = 0
		for prop: Dictionary in props:
			if not prop.has("cluster"):
				continue
			total += 1
			var b: StringName = BiomeData.biome_at(prop["at"])
			props_by_biome[b] = int(props_by_biome.get(b, 0)) + 1
		# Old scatter placed one prop per anchor at 40/256; the same anchors now roll CLUSTER_CHANCE.
		var anchors: int = _clusters_of(props).size()
		var old_total: float = float(anchors) * 40.0 / float(EnvScatter.CLUSTER_CHANCE)
		var ratio: float = float(total) / old_total
		var report: String = "seed %d: anchors %d, total %d, old-equivalent %.0f, ratio %.2f" % [seed_value, anchors, total, old_total, ratio]
		for b: StringName in EnvScatter.BIOME_WEIGHTS:
			var cells: int = int(cells_by_biome.get(b, 0))
			var n: int = int(props_by_biome.get(b, 0))
			var per_cell: float = float(n) / float(maxi(cells, 1))
			report += " | %s %d/%d=%.3f" % [b, n, cells, per_cell]
			# Observed per-cell: badlands 0.070-0.095; the small biomes swing too much for a tight band.
			if b == &"badlands" and (per_cell < 0.045 or per_cell > 0.125):
				return "badlands density out of band 0.045-0.125: " + report
			if per_cell > 0.45:
				return "%s density above 0.45 per cell: %s" % [b, report]
		if ratio < 1.1 or ratio > 1.6:
			return "total ratio vs old scatter outside 1.1-1.6: " + report
		if total < 30 or total > 90 or total >= 1200:
			return "cluster prop total %d outside 30-90 (observed 46-58): %s" % [total, report]
	return ""


func test_cluster_models_allowed_and_drift() -> String:
	for seed_value: int in SEEDS:
		for prop: Dictionary in EnvScatter.permanent_props(seed_value):
			if not prop["model"] in EnvScatter.ALLOWED_MODELS:
				return "Seed %d permanent prop %s is not allowed" % [seed_value, prop["model"]]
		var perm_rocks: Array[Vector2] = []
		for prop: Dictionary in EnvScatter.permanent_props(seed_value):
			if prop["model"] in EnvScatter.ROCK_MODELS:
				perm_rocks.append(prop["at"])
		var drift_day: int = -1
		for day: int in range(1, 201):
			if EnvScatter.drift_active(seed_value, day):
				drift_day = day
				break
		if drift_day < 0:
			return "Seed %d has no drift day in 1..200" % seed_value
		var drifts: int = 0
		for prop: Dictionary in EnvScatter.seasonal_props(seed_value, drift_day):
			if prop["model"] != &"env_dust_drift":
				continue
			drifts += 1
			var near: bool = false
			for rock: Vector2 in perm_rocks:
				if (rock + EnvScatter.DRIFT_LEE).is_equal_approx(prop["at"]):
					near = true
					break
			if not near:
				return "Seed %d drift at %s is not beside a rock" % [seed_value, prop["at"]]
		if drifts == 0:
			return "Seed %d drift day %d placed no drifts" % [seed_value, drift_day]
	return ""
