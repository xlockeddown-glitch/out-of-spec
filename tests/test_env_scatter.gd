extends RefCounted
## EnvScatter and EnvDressing: biome-weighted permanent props and day-driven seasonal scatter.

## Its checks fill or swap cached models, so the runner drops them after each test.
const FRESH_MODELS_EACH_TEST := true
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


func test_sparse_swirls_keep_the_same_cells_and_turns() -> String:
	var models: Array[StringName] = [&"env_dust_devil_track", &"env_dust_devil_track_b", &"env_dust_devil_track_c"]
	var seen: Array[StringName] = []
	for world: int in SEEDS:
		var spring := EnvScatter._seasonal_for(world, &"spring", false)
		var expected: Dictionary[Vector2, StringName] = {}
		for cell: Vector2i in EnvScatter._accepted_cells:
			# Ten of 256 rolls, down from 28. The other salts stay independent.
			if (SurfaceScatter.cell_hash(world, cell.x, cell.y, EnvScatter.SALT_SEASON_ROLL) & 255) >= 10:
				continue
			var at := EnvScatter._jitter_in_cell(world, cell, EnvScatter.SALT_SEASON_JX, EnvScatter.SALT_SEASON_JZ)
			if EnvScatter._is_point_clear(at, Terrain.cell_at(at)) and EnvScatter._is_flat(at):
				expected[at] = models[SurfaceScatter.cell_hash(world, cell.x, cell.y, EnvScatter.SALT_SEASON_MODEL) % 3]
		if spring.size() != expected.size():
			return "Seed %d had %d spring tracks instead of %d." % [world, spring.size(), expected.size()]
		for prop: Dictionary in spring:
			if prop.kind != &"track" or expected.get(prop.at) != prop.model:
				return "A swirl lost its steady position or shape."
			var cell := Vector2i((prop.at / EnvScatter.CELL_M).floor())
			var turn := SurfaceScatter.cell_hash(world, cell.x, cell.y, EnvScatter.SALT_SEASON_YAW) % 64
			if not is_equal_approx(prop.yaw, turn * TAU / 64.0):
				return "A swirl lost its turn."
			if prop.model not in seen:
				seen.append(prop.model)
		for prop: Dictionary in EnvScatter._seasonal_for(world, &"summer", false):
			if prop.model in models or prop.kind == &"track":
				if prop.kind != &"track" or expected.get(prop.at) != prop.model:
					return "A summer swirl changed its place or shape."
		for prop: Dictionary in EnvScatter._seasonal_for(world, &"winter", false):
			if prop.model in models:
				return "A swirl replaced winter frost."
	return "" if seen.size() == 3 else "Missing a dust swirl."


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
		if not summer.any(func(prop: Dictionary) -> bool: return prop.kind == &"track" and prop.model in EnvScatter.TRACKS):
			return "Seed %d summer has no dust swirl" % seed_value
		if summer_counts.get(&"env_frost_patch", 0) > 0 or summer_counts.get(&"env_frost_rock", 0) > 0:
			return "Seed %d summer has frost props" % seed_value

		var autumn: Array[Dictionary] = EnvScatter.seasonal_props(seed_value, 15)
		var autumn_counts: Dictionary[StringName, int] = _models_in(autumn)
		for forbidden: StringName in [&"env_frost_patch", &"env_frost_rock", &"env_greenhouse_moss_patch", &"env_greenhouse_moss_patch_dormant", &"env_dust_devil_track", &"env_dust_devil_track_b", &"env_dust_devil_track_c"]:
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


## The suffix each season asks for.
const SEASON_SUFFIX: Dictionary[StringName, String] = {&"spring": "", &"summer": "_mossy", &"autumn": "_rain", &"winter": "_snow"}


## No model is in this folder, so its variants exist only as the files that are drawn for them.
func test_a_variant_that_exists_only_as_the_drawn_file_is_picked() -> String:
	var base: String = "res://assets/voxels_gone/boulder_a.glb"
	for season: StringName in SEASON_SUFFIX:
		var want: String = "res://assets/voxels_gone/boulder_a%s.glb" % SEASON_SUFFIX[season]
		if ResourceLoader.exists(want) or not ResourceLoader.exists("res://assets/voxels_cute/" + want.get_file()):
			return "%s must exist only as the drawn file." % want
		var got: String = EnvScatter.variant_path(base, season, false)
		if got != want:
			return "%s picked %s, not the asked-for path %s." % [season, got, want]
	return ""


func test_a_drift_wins_over_every_season() -> String:
	for folder: String in ["voxels", "voxels_gone"]:
		for season: StringName in SEASON_SUFFIX:
			var got: String = EnvScatter.variant_path("res://assets/%s/boulder_b.glb" % folder, season, true)
			if got != "res://assets/%s/boulder_b_overrun.glb" % folder:
				return "%s with a drift picked %s." % [season, got]
	return ""


func test_a_variant_that_exists_nowhere_keeps_the_base() -> String:
	# These two have variants in the old folder only, so none in the folder that is not there.
	for base: String in ["res://assets/voxels_gone/basalt_column_cluster.glb", "res://assets/voxels_gone/bitterberry_shrub.glb"]:
		for season: StringName in SEASON_SUFFIX:
			for drift: bool in [false, true]:
				var got: String = EnvScatter.variant_path(base, season, drift)
				if got != base:
					return "%s picked %s, which nothing is drawn for." % [season, got]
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
		var groups: Dictionary = _clusters_of(first)
		for key: Vector2i in groups:
			if groups[key].size() >= 2:
				multi += 1
		if multi == 0:
			return "Seed %d has no cluster with 2 or more members" % seed_value
		# Cached duplicates must be isolated: mutating one result must not leak into the next.
		var baseline: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		var victim: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		var clustered: int = -1
		for i: int in victim.size():
			if victim[i].has("cluster"):
				clustered = i
				break
		if clustered < 0:
			return "Seed %d has no clustered prop" % seed_value
		var orig_size: int = victim.size()
		var orig_cluster: Vector2i = victim[clustered]["cluster"]
		var orig_scale: float = victim[clustered]["scale"]
		victim[clustered]["cluster"] = Vector2i(999, 999)
		victim[clustered]["scale"] = 99.0
		victim.clear()
		var after: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		if after.size() != orig_size or after[clustered]["cluster"] != orig_cluster or after[clustered]["scale"] != orig_scale or after != baseline:
			return "Seed %d permanent_props result was affected by mutating an earlier copy" % seed_value
	return ""


func test_wind_sock_first_without_cluster() -> String:
	for seed_value: int in SEEDS:
		var props: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		if props.is_empty() or props[0].has("cluster"):
			return "Seed %d: index 0 is missing or carries a cluster key" % seed_value
		var fixed: Array[Dictionary] = EnvScatter.fixed_props(seed_value)
		if props[0]["model"] != fixed[0]["model"] or props[0]["at"] != fixed[0]["at"]:
			return "Seed %d: index 0 is not the fixed wind sock" % seed_value
	return ""


func test_cluster_members_respect_keep_clear() -> String:
	var min_m: float = float(EnvScatter.CLUSTER_DIST_MIN_16) / 16.0
	var max_m: float = float(EnvScatter.CLUSTER_DIST_MIN_16 + EnvScatter.CLUSTER_DIST_SPAN_16) / 16.0
	for seed_value: int in SEEDS:
		var props: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		var groups: Dictionary = _clusters_of(props)
		# One prop per terrain cell across the whole scatter, fixed props included.
		var seen: Dictionary[Vector2i, bool] = {}
		for prop: Dictionary in props:
			var prop_cell: Vector2i = Terrain.cell_at(prop["at"])
			if seen.has(prop_cell):
				return "Seed %d has two props in terrain cell %s" % [seed_value, prop_cell]
			seen[prop_cell] = true
		for key: Vector2i in groups:
			var members: Array = groups[key]
			if members.size() > 1 + EnvScatter.CLUSTER_MAX_SATELLITES:
				return "Seed %d cluster %s has %d members (max 4)" % [seed_value, key, members.size()]
			var anchor: Dictionary = members[0]
			var anchor_at: Vector2 = anchor["at"]
			var anchor_biome: StringName = BiomeData.biome_at(anchor_at)
			var satellites: Array = EnvScatter.CLUSTER_SATELLITES.get(anchor["model"], [])
			for member: Dictionary in members:
				var at: Vector2 = member["at"]
				var problem: String = _check_props_clear(seed_value, [member] as Array[Dictionary], "cluster member")
				if not problem.is_empty():
					return problem
				var biome: StringName = BiomeData.biome_at(at)
				if not member["model"] in EnvScatter.ALLOWED_MODELS or biome == BiomeData.FARM:
					return "Seed %d cluster %s member %s is not allowed there" % [seed_value, key, member["model"]]
				if biome != anchor_biome:
					return "Seed %d cluster %s member %s is in biome %s, anchor in %s" % [seed_value, key, member["model"], biome, anchor_biome]
				var table: Dictionary = EnvScatter.BIOME_WEIGHTS.get(biome, {})
				if int(table.get(member["model"], 0)) <= 0:
					return "Seed %d cluster %s member %s has no weight in biome %s" % [seed_value, key, member["model"], biome]
				if member == anchor:
					continue
				var distance: float = at.distance_to(anchor_at)
				if distance < min_m - 0.001 or distance > max_m + 0.001:
					return "Seed %d cluster %s member %s is %.2f m from its anchor (want %.2f-%.2f)" % [seed_value, key, member["model"], distance, min_m, max_m]
				if not member["model"] in satellites:
					return "Seed %d cluster %s satellite %s is not listed for anchor %s" % [seed_value, key, member["model"], anchor["model"]]
				var ratio: float = float(member["scale"]) / float(anchor["scale"])
				if ratio > 1.0 or ratio < 0.2:
					return "Seed %d cluster %s satellite scale ratio %.2f outside 0.2-1.0" % [seed_value, key, ratio]
	return ""


func test_density_band_per_biome() -> String:
	var pooled_cells: Dictionary = {}
	var pooled_props: Dictionary = {}
	for seed_value: int in SEEDS:
		var props: Array[Dictionary] = EnvScatter.permanent_props(seed_value)
		var accepted: Array[Vector2i] = EnvScatter._accepted_cells
		for cell: Vector2i in accepted:
			var centre := Vector2((float(cell.x) + 0.5) * EnvScatter.CELL_M, (float(cell.y) + 0.5) * EnvScatter.CELL_M)
			var b: StringName = BiomeData.biome_at(centre)
			pooled_cells[b] = int(pooled_cells.get(b, 0)) + 1
		var total: int = 0
		for prop: Dictionary in props:
			if not prop.has("cluster"):
				continue
			total += 1
			var pb: StringName = BiomeData.biome_at(prop["at"])
			pooled_props[pb] = int(pooled_props.get(pb, 0)) + 1
		# The old scatter placed one prop per accepted cell at 40/256.
		var old_total: float = float(accepted.size()) * 40.0 / 256.0
		var ratio: float = float(total) / old_total
		var report: String = "seed %d: accepted %d, total %d, old-equivalent %.0f, ratio %.2f" % [seed_value, accepted.size(), total, old_total, ratio]
		if ratio < 0.35 or ratio > 0.8:
			return "total ratio vs old scatter outside 0.35-0.8 (observed 0.46-0.58): " + report
		if total < 30 or total > 90:
			return "cluster prop total %d outside 30-90: %s" % [total, report]
	var summary: String = ""
	for b: StringName in EnvScatter.BIOME_WEIGHTS:
		var cells: int = int(pooled_cells.get(b, 0))
		var n: int = int(pooled_props.get(b, 0))
		var per_cell: float = float(n) / float(maxi(cells, 1))
		summary += " | %s %d/%d=%.3f" % [b, n, cells, per_cell]
		if per_cell > 0.45:
			return "%s pooled density above 0.45 per cell:%s" % [b, summary]
		if b == &"badlands" and per_cell < 0.06:
			return "badlands pooled density below 0.06 per cell (observed 0.083):%s" % summary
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


func _model_bounds(node: Node, parent_xf: Transform3D, acc: Array, is_root: bool = true) -> void:
	var xf: Transform3D = parent_xf
	# EnvDressing overwrites the root's position, yaw and scale, so the root's own transform is ignored.
	if node is Node3D and not is_root:
		xf = parent_xf * (node as Node3D).transform
	var mesh_node := node as MeshInstance3D
	if mesh_node != null and mesh_node.mesh != null:
		var box: AABB = xf * mesh_node.mesh.get_aabb()
		acc[0] = box if acc[0] == null else (acc[0] as AABB).merge(box)
	for child: Node in node.get_children():
		_model_bounds(child, xf, acc, false)


## The slice 283 bug: props were drawn at one unit per voxel, 16x too big. Measures every
## allowed model's drawn size in metres (glb bounds x EnvDressing's scale) for the smallest
## and largest scale the scatter emits.
func test_drawn_prop_sizes_are_sane() -> String:
	# Smallest is a cluster satellite (anchor scale x the smallest satellite factor).
	var lo: float = float(EnvScatter._SCALES.min()) / float(EnvScatter._PARTS) * float(EnvScatter._SATELLITE_SCALES.min()) / float(EnvScatter._PARTS)
	var hi: float = float(EnvScatter._SCALES.max()) / float(EnvScatter._PARTS)
	for model: StringName in EnvScatter.ALLOWED_MODELS:
		var scene := load(CuteLook.model_path(EnvScatter.model_path(model))) as PackedScene
		if scene == null:
			return "%s did not load" % model
		var root: Node = scene.instantiate()
		var acc: Array = [null]
		_model_bounds(root, Transform3D.IDENTITY, acc)
		root.free()
		if acc[0] == null:
			return "%s has no mesh bounds" % model
		var size: Vector3 = (acc[0] as AABB).size
		var longest: float = maxf(size.x, maxf(size.y, size.z))
		var height: float = size.y
		# The scale EnvDressing really applies to a prop of this model, at each end of the range.
		var small: float = EnvDressing.draw_scale({"model": model, "scale": lo})
		var big: float = EnvDressing.draw_scale({"model": model, "scale": hi})
		if longest * small < 0.1:
			return "%s is drawn only %.2f m long at its smallest scale" % [model, longest * small]
		if longest * big > 5.0:
			return "%s is drawn %.1f m long at its largest scale (max 5 m)" % [model, longest * big]
		if height * big > 5.0:
			return "%s is drawn %.1f m tall (max 5 m)" % [model, height * big]
	return ""
