class_name ZoneEnvDressing
extends RefCounted
## Slice 278: zone and hub dressing from the slice 264 env models (env_*.glb). A pure table,
## merged into ZoneScatter's per-zone weights (ZoneScatter._weights), so placement stays
## seed-derived (host and guest identical), keeps off every keep-clear cell ZoneScatter already
## computes (trails, pads, lifts, boards, hatches, fixtures), saves nothing and sends nothing.
## Every number here is a [PLACEHOLDER].

## Kind -> box size in 16ths of a metre (x, height, z). Kinds are the env
## model names, so ZoneScatter.RECIPES draws each as its glb.
const KINDS: Dictionary[StringName, Vector3i] = {
	&"env_ventifact_rock": Vector3i(10, 18, 5),
	&"env_ventifact_rock_b": Vector3i(10, 5, 11),
	&"env_layered_outcrop": Vector3i(18, 14, 7),
	&"env_basalt_rubble_variant": Vector3i(11, 7, 12),
	&"env_hematite_blueberries": Vector3i(8, 2, 3),
	&"env_frost_patch": Vector3i(11, 1, 16),
	&"env_frost_rock": Vector3i(7, 10, 11),
	&"env_ice_cliff_chunk": Vector3i(10, 15, 5),
	&"env_lichen_crust_rock": Vector3i(5, 7, 11),
	&"env_greenhouse_moss_patch": Vector3i(20, 5, 11),
	&"env_old_lander_debris": Vector3i(16, 10, 13),
	&"env_survey_stake_flag": Vector3i(5, 3, 5),
	# Slice 282: the slice 281 zone models; boxes are the README size in tenths of a metre (the env_* convention).
	&"zone_aquifer_mineral_crust": Vector3i(14, 5, 12),
	&"zone_basalt_pillar_stub": Vector3i(16, 16, 16),
	&"zone_cave_drip_pool": Vector3i(12, 5, 12),
	&"zone_lava_glass_shard": Vector3i(10, 12, 10),
	&"zone_moon_regolith_boulder": Vector3i(16, 12, 16),
	&"zone_olympus_lava_bomb": Vector3i(12, 9, 10),
	&"zone_phobos_grooved_rock": Vector3i(16, 10, 12),
	&"zone_polar_co2_slab": Vector3i(14, 6, 12),
	&"zone_salt_crust": Vector3i(16, 3, 16),
	&"zone_valles_layered_slab": Vector3i(16, 12, 12),
	&"zone_belt_ore_chunk": Vector3i(10, 8, 10),
}

## Zone id -> { kind: weight }, added to the zone's density clutter list [PLACEHOLDER].
const WEIGHTS: Dictionary[String, Dictionary] = {
	"lava_tubes": {&"env_ventifact_rock": 0.5, &"env_layered_outcrop": 0.5, &"env_basalt_rubble_variant": 1.0, &"env_hematite_blueberries": 0.25, &"zone_lava_glass_shard": 0.5, &"zone_basalt_pillar_stub": 0.5},
	"valles_marineris": {&"env_ventifact_rock": 0.5, &"env_layered_outcrop": 1.0, &"env_basalt_rubble_variant": 0.5, &"env_hematite_blueberries": 0.25, &"zone_valles_layered_slab": 0.5, &"zone_salt_crust": 0.5},
	"olympus_caves": {&"env_ventifact_rock_b": 0.5, &"env_layered_outcrop": 0.5, &"env_basalt_rubble_variant": 0.5, &"env_hematite_blueberries": 0.25, &"zone_olympus_lava_bomb": 0.5, &"zone_basalt_pillar_stub": 0.5, &"zone_salt_crust": 0.25},
	"ice_caves": {&"env_frost_patch": 1.0, &"env_frost_rock": 1.0, &"env_ice_cliff_chunk": 0.5, &"env_hematite_blueberries": 0.25, &"zone_cave_drip_pool": 0.5},
	"polar_caps": {&"env_frost_patch": 1.0, &"env_frost_rock": 1.0, &"env_ice_cliff_chunk": 0.5, &"env_hematite_blueberries": 0.25, &"zone_polar_co2_slab": 0.5},
	"flooded_aquifer": {&"env_lichen_crust_rock": 1.0, &"env_greenhouse_moss_patch": 1.0, &"env_hematite_blueberries": 0.25, &"zone_aquifer_mineral_crust": 1.0},
	"colony_mine": {&"env_hematite_blueberries": 0.5, &"env_basalt_rubble_variant": 0.5, &"zone_salt_crust": 0.5},
	"phobos": {&"env_old_lander_debris": 0.5, &"env_survey_stake_flag": 0.5, &"zone_phobos_grooved_rock": 0.5, &"zone_moon_regolith_boulder": 0.5},
	"deimos": {&"env_old_lander_debris": 0.5, &"env_survey_stake_flag": 0.5, &"zone_moon_regolith_boulder": 0.5},
	"asteroid_belt": {&"zone_belt_ore_chunk": 1.0, &"env_basalt_rubble_variant": 0.5, &"env_old_lander_debris": 0.125},
}


## The extra weighted kinds for `zone_id` (empty for a zone with none).
static func extra(zone_id: String) -> Dictionary:
	return WEIGHTS.get(zone_id, {})



## Slice 282 follow-up: zone_ice_stalactite hangs from a ceiling the scatter has no height for, so it
## stays unplaced.
