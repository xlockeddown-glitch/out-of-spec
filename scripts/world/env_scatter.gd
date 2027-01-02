class_name EnvScatter
extends RefCounted
## Pure, deterministic placement of decorative Mars surface props by biome and season.
## Never reads live farm state or nodes; every roll comes from SurfaceScatter.cell_hash.

const SEASON_DAYS: int = 7 # [PLACEHOLDER] Days per season.
const SEASONS: Array[StringName] = [&"spring", &"summer", &"autumn", &"winter"]

## Scatter grid spacing in metres over -Terrain.HALF_M..Terrain.HALF_M [PLACEHOLDER].
const CELL_M: int = 8
const _PARTS: int = 16
const _TURN_STEPS: int = 64
const _SCALES: Array[int] = [13, 15, 16, 18, 20] # [PLACEHOLDER] 0.8125..1.25.

## Deterministic salts (200+, disjoint from SurfaceScatter and BigScatter).
# 201 is reserved: Weather.SALT_STORM.
const SALT_PERM_ROLL: int = 210
const SALT_PERM_MODEL: int = 211
const SALT_PERM_YAW: int = 212
const SALT_PERM_SCALE: int = 213
const SALT_PERM_JX: int = 214
const SALT_PERM_JZ: int = 215
const SALT_SEASON_ROLL: int = 220
const SALT_SEASON_MODEL: int = 221
const SALT_SEASON_YAW: int = 222
const SALT_SEASON_SCALE: int = 223
const SALT_SEASON_JX: int = 224
const SALT_SEASON_JZ: int = 225
const SALT_DRIFT_ROLL: int = 230
const SALT_DECAL_ROLL: int = 226
const SALT_DECAL_YAW: int = 227
const SALT_DECAL_SIZE: int = 228
## Largest height difference across a decal's footprint. [PLACEHOLDER]
## Spacing of the footprint sample lattice. [PLACEHOLDER]
const FOOTPRINT_GRID_M: float = 0.5
const FOOTPRINT_STEP_M: float = 0.08
const SALT_DECAL_JX: int = 236
const SALT_DECAL_JZ: int = 237
const SALT_SAND_ROLL: int = 233
const SALT_SAND_YAW: int = 234
const SALT_SAND_SIZE: int = 235
const SALT_DRIFT_YAW: int = 231
const SALT_DRIFT_SCALE: int = 232
const SALT_CLUSTER_COUNT: int = 250
const SALT_CLUSTER_MODEL: int = 251
const SALT_CLUSTER_ANGLE: int = 252
const SALT_CLUSTER_DIST: int = 253
const SALT_CLUSTER_YAW: int = 254
const SALT_CLUSTER_SCALE: int = 255
const SALT_BEACON_PHASE: int = 240
const SALT_BEACON_YAW: int = 241

## Dust drift lingers on the storm day and the two days after [PLACEHOLDER].
const DRIFT_WINDOW_DAYS: int = 3

## Roll thresholds out of 256 [PLACEHOLDER].
## [PLACEHOLDER] Cluster anchors: ~21/256 of cells, each with 1-3 satellites (~2), so about 1.3x the old prop count.
const CLUSTER_CHANCE: int = 21
const CLUSTER_MAX_SATELLITES: int = 3
## Satellite distance from its anchor, in sixteenths of a metre [PLACEHOLDER] (1.5..2.5 m). Props are drawn at
## VOXEL_M, so a rock is about 1 m across and the old 1.5..3.5 m gap no longer read as one cluster; one prop
## per 2 m terrain cell keeps the minimum above 1.5 m.
const CLUSTER_DIST_MIN_16: int = 24
const CLUSTER_DIST_SPAN_16: int = 16
## Satellite scale as a fraction (sixteenths) of the anchor's [PLACEHOLDER] (0.5..0.8).
const _SATELLITE_SCALES: Array[int] = [8, 10, 12, 13]
const SEASON_FROST_CHANCE: int = 32 # ~1 in 8 cells in winter.
const SEASON_MOSS_CHANCE: int = 128 # ~1 in 2 cells in the farm ring.
const SEASON_TRACK_CHANCE: int = 10 # About one in 25 flat cells in spring and summer.
const TRACKS: Array[StringName] = [&"env_dust_devil_track", &"env_dust_devil_track_b", &"env_dust_devil_track_c"]
const SEASON_DRIFT_CHANCE: int = 85 # ~1 in 3 permanent rocks when drift is active.

## Ground decals (slice 299), all [PLACEHOLDER]: puddles in autumn, snow patches in winter, sand drifts against rocks on drift days.
## Roll thresholds out of 256 over the flat accepted cells; radii in metres.
const PUDDLE_CHANCE: int = 40
const SNOW_PATCH_CHANCE: int = 56
const SAND_DRIFT_CHANCE: int = 120 # of the permanent rocks, on a drift day.
const PUDDLE_RADIUS_M := Vector2(0.7, 1.5)
const SNOW_RADIUS_M := Vector2(1.0, 2.2)
const SAND_RADIUS_M := Vector2(0.9, 1.6)
## The season's tint over the ground, as an sRGB colour whose alpha says how far the ground leans to it [PLACEHOLDER].
const SEASON_GROUND: Dictionary[StringName, Color] = {
	&"spring": Color(0.36, 0.70, 0.28, 0.45), # [PLACEHOLDER] Slice 315: green.
	&"summer": Color(0.95, 0.68, 0.26, 0.42), # [PLACEHOLDER] Slice 315: gold.
	&"autumn": Color(0.64, 0.26, 0.10, 0.55), # [PLACEHOLDER] Slice 315: russet umber.
	&"winter": Color(0.86, 0.91, 1.0, 0.38),
}
## Slice 315: the season's sky (ProceduralSkyMaterial top and horizon) [PLACEHOLDER].
## Winter has no entry: it keeps the scene's own sky.
const SEASON_SKY: Dictionary[StringName, Dictionary] = {
	&"spring": { # [PLACEHOLDER] Cool teal top, mint horizon.
		&"sky_top": Color(0.30, 0.52, 0.62),
		&"sky_horizon": Color(0.68, 0.82, 0.72),
	},
	&"summer": { # [PLACEHOLDER] Dusty top, amber horizon.
		&"sky_top": Color(0.55, 0.46, 0.38),
		&"sky_horizon": Color(0.96, 0.78, 0.50),
	},
	&"autumn": { # [PLACEHOLDER] Slate-violet top, rose-grey horizon.
		&"sky_top": Color(0.30, 0.30, 0.44),
		&"sky_horizon": Color(0.74, 0.58, 0.54),
	},
}

## Ring width beyond the farm circle for greenhouse moss [PLACEHOLDER].
const MOSS_RING_M: float = 14.0
## Wind sock target distance beyond the farm circle along +x [PLACEHOLDER].
const WIND_SOCK_OFFSET_M: float = 6.0
## Lee-side offset from permanent rock props for dust drift, in metres [PLACEHOLDER].
const DRIFT_LEE := Vector2(1.5, 0.0)
## Extra clearance around lanes and branch roads, in metres.
const LANE_EXTRA_M: float = 2.0
## Flat-ground slope limit for dust devil tracks [PLACEHOLDER].
const FLAT_SLOPE_MAX: float = 0.08

## Storm marker beacons raised on a storm day [PLACEHOLDER].
const BEACON_COUNT: int = 5 # [PLACEHOLDER]
## Ring radius past the farm reach, metres [PLACEHOLDER].
const BEACON_RING_OFFSET_M: float = 10.0 # [PLACEHOLDER]

## The env_* models are built at one unit per voxel; every prop is drawn at a sixteenth of a metre
## per voxel (the same convention as ZoneEnvDressing's boxes), times the prop's own "scale".
const VOXEL_M: float = 1.0 / 16.0
## Models drawn larger than VOXEL_M so they read beside the rover [PLACEHOLDER]. Metres per voxel.
const LANDMARK_VOXEL_M: Dictionary[StringName, float] = {
	&"env_wind_sock_mast": 3.0 / 16.0,
	&"env_storm_marker_beacon": 4.0 / 16.0,
}

## Every voxel model this scatter may emit.
const ALLOWED_MODELS: Array[StringName] = [
	&"env_ventifact_rock",
	&"env_ventifact_rock_b",
	&"env_layered_outcrop",
	&"env_crater_rim_small",
	&"env_hematite_blueberries",
	&"env_basalt_rubble_variant",
	&"env_ice_cliff_chunk",
	&"env_lichen_crust_rock",
	&"env_old_lander_debris",
	&"env_survey_stake_flag",
	&"env_wind_sock_mast",
	&"env_frost_patch",
	&"env_frost_rock",
	&"env_greenhouse_moss_patch",
	&"env_greenhouse_moss_patch_dormant",
	TRACKS[0], TRACKS[1], TRACKS[2],
	&"env_dust_drift",
	&"env_storm_marker_beacon",
]

## Permanent rock models that can collect lee-side dust drifts.
const ROCK_MODELS: Array[StringName] = [
	&"env_ventifact_rock",
	&"env_ventifact_rock_b",
	&"env_layered_outcrop",
	&"env_crater_rim_small",
	&"env_basalt_rubble_variant",
	&"env_lichen_crust_rock",
	&"env_ice_cliff_chunk",
]

## Model bases that support seasonal/drift variant files.
const VARIANT_BASES: Array[String] = [
	"bitterberry_shrub.glb",
	"boulder_a.glb",
	"boulder_b.glb",
	"boulder_c.glb",
	"boulder_d.glb",
	"basalt_column_cluster.glb",
]

## Anchor model -> models that may sit round it as a cluster. Satellites must also be in the
## biome's weight table, so ice and lichen never leak into biomes that lack them.
const CLUSTER_SATELLITES: Dictionary = {
	&"env_ventifact_rock": [&"env_basalt_rubble_variant", &"env_hematite_blueberries"],
	&"env_ventifact_rock_b": [&"env_basalt_rubble_variant", &"env_hematite_blueberries"],
	&"env_layered_outcrop": [&"env_basalt_rubble_variant", &"env_hematite_blueberries"],
	&"env_crater_rim_small": [&"env_basalt_rubble_variant", &"env_hematite_blueberries"],
	&"env_basalt_rubble_variant": [&"env_basalt_rubble_variant", &"env_hematite_blueberries"],
	&"env_lichen_crust_rock": [&"env_lichen_crust_rock", &"env_basalt_rubble_variant"],
	&"env_ice_cliff_chunk": [&"env_ice_cliff_chunk", &"env_basalt_rubble_variant"],
	&"env_hematite_blueberries": [&"env_basalt_rubble_variant"],
	&"env_old_lander_debris": [&"env_survey_stake_flag", &"env_basalt_rubble_variant"],
	&"env_survey_stake_flag": [&"env_basalt_rubble_variant"],
}

## Per-biome relative weights for permanent scatter [PLACEHOLDER].
## ice_cliff_chunk is rare and only in frost_flats; lichen_crust_rock only in damp/low biomes.
const BIOME_WEIGHTS: Dictionary[StringName, Dictionary] = {
	&"badlands": {
		&"env_ventifact_rock": 20,
		&"env_ventifact_rock_b": 18,
		&"env_layered_outcrop": 16,
		&"env_crater_rim_small": 12,
		&"env_hematite_blueberries": 14,
		&"env_basalt_rubble_variant": 10,
		&"env_lichen_crust_rock": 6,
		&"env_old_lander_debris": 2,
		&"env_survey_stake_flag": 2,
	},
	&"lab_quarter": {
		&"env_ventifact_rock": 16,
		&"env_ventifact_rock_b": 14,
		&"env_layered_outcrop": 12,
		&"env_crater_rim_small": 10,
		&"env_hematite_blueberries": 12,
		&"env_basalt_rubble_variant": 10,
		&"env_lichen_crust_rock": 10,
		&"env_survey_stake_flag": 5,
		&"env_old_lander_debris": 2,
	},
	&"basalt_ridge": {
		&"env_basalt_rubble_variant": 24,
		&"env_layered_outcrop": 18,
		&"env_ventifact_rock": 16,
		&"env_ventifact_rock_b": 14,
		&"env_crater_rim_small": 12,
		&"env_hematite_blueberries": 10,
		&"env_survey_stake_flag": 2,
		&"env_old_lander_debris": 1,
	},
	&"frost_flats": {
		&"env_ventifact_rock": 18,
		&"env_ventifact_rock_b": 16,
		&"env_layered_outcrop": 14,
		&"env_crater_rim_small": 12,
		&"env_hematite_blueberries": 12,
		&"env_basalt_rubble_variant": 10,
		&"env_ice_cliff_chunk": 4,
		&"env_survey_stake_flag": 2,
		&"env_old_lander_debris": 1,
	},
	&"landing_field": {
		&"env_ventifact_rock": 16,
		&"env_ventifact_rock_b": 14,
		&"env_crater_rim_small": 14,
		&"env_hematite_blueberries": 14,
		&"env_basalt_rubble_variant": 12,
		&"env_layered_outcrop": 10,
		&"env_old_lander_debris": 5,
		&"env_survey_stake_flag": 4,
	},
}

const _FALLBACK_WEIGHTS: Dictionary[StringName, int] = {
	&"env_ventifact_rock": 20,
	&"env_ventifact_rock_b": 18,
	&"env_layered_outcrop": 16,
	&"env_crater_rim_small": 12,
	&"env_hematite_blueberries": 14,
	&"env_basalt_rubble_variant": 10,
	&"env_old_lander_debris": 2,
	&"env_survey_stake_flag": 2,
}

static var _extra_lanes_ready: bool = false
static var _extra_lanes: Dictionary[Vector2i, bool] = {}
static var _cache_ready: bool = false
static var _cache_seed: int = 0
static var _blocked: Dictionary[Vector2i, bool] = {}
static var _accepted_cells: Array[Vector2i] = []
static var _permanent_ready: bool = false
static var _permanent_seed: int = 0
static var _permanent_cache: Array[Dictionary] = []
## Slice 310: where the wind sock mast (first) and the storm beacons (the rest) stand, and the
## cells kept clear round them. Worked out from the clearance without big props, which keep off these.
const PROP_CLEAR_M: float = 3.0 # [PLACEHOLDER] No block or stone nearer than this to the mast or a beacon.
static var _spots_ready: bool = false
static var _spots_seed: int = 0
static var _spots: Array[Vector2] = []
static var _reserved: Dictionary[Vector2i, bool] = {}
static var _beacons_at: Array[Vector2] = []


## Clears all static caches.
static func reset() -> void:
	_extra_lanes_ready = false
	_extra_lanes.clear()
	_cache_ready = false
	_cache_seed = 0
	_blocked.clear()
	_accepted_cells.clear()
	_permanent_ready = false
	_permanent_seed = 0
	_permanent_cache.clear()
	_spots_ready = false
	_spots_seed = 0
	_spots.clear()
	_beacons_at.clear()
	_reserved.clear()
	SurfaceScatter.forget_props()


## Season name for a 1-based game day (GameClock.get_day_index()).
static func season_for_day(day: int) -> StringName:
	var clamped: int = maxi(day, 1)
	@warning_ignore("integer_division")
	var index: int = ((clamped - 1) / SEASON_DAYS) % SEASONS.size()
	return SEASONS[index]


## Deterministic dust storm for `world_seed` on 1-based `day`; delegates to Weather.
static func storm_on(world_seed: int, day: int) -> bool:
	return Weather.storm_on(world_seed, day)


## True when a storm happened on `day`, `day - 1`, or `day - 2`.
static func drift_active(world_seed: int, day: int) -> bool:
	for offset: int in DRIFT_WINDOW_DAYS:
		var check_day: int = day - offset
		if check_day >= 1 and storm_on(world_seed, check_day):
			return true
	return false


## Compact key `"season|drift"` so callers detect when seasonal dressing must rebuild.
static func state_key(world_seed: int, day: int) -> String:
	return "%s|%d" % [String(season_for_day(day)), 1 if drift_active(world_seed, day) else 0]


## Metres per voxel for `model` as drawn on the surface (multiply by the prop's "scale").
static func voxel_m(model: StringName) -> float:
	return LANDMARK_VOXEL_M.get(model, VOXEL_M)


## How far a prop's middle must stay from a drawn path. EnvDressing leaves out any prop that is closer.
## The wind sock is a thin mast that the kite rack and the finds are placed around, so it stays put.
static func path_gap(model: StringName, scale: float) -> float:
	if model == &"env_wind_sock_mast":
		return 0.5
	return maxf(0.5, 14.0 * scale * voxel_m(model))


## Resource path for a voxel prop model.
static func model_path(model: StringName) -> String:
	return "res://assets/voxels/%s.glb" % String(model)


## Seasonal/drift variant path for supported bases, falling back to `base_path` if missing.
## A variant counts when the file that would be drawn for it exists. The answer is the asked-for path, not that file.
static func variant_path(base_path: String, season: StringName, drift: bool) -> String:
	var file_name: String = base_path.get_file()
	if not file_name in VARIANT_BASES:
		return base_path
	var stem: String = base_path.get_basename()
	var ext: String = base_path.get_extension()
	if drift:
		var overrun: String = "%s_overrun.%s" % [stem, ext]
		if ResourceLoader.exists(CuteLook.model_path(overrun)):
			return overrun
	var suffix: String = ""
	match season:
		&"winter":
			suffix = "_snow"
		&"autumn":
			suffix = "_rain"
		&"summer":
			suffix = "_mossy"
		_:
			suffix = ""
	if suffix != "":
		var seasonal: String = "%s%s.%s" % [stem, suffix, ext]
		if ResourceLoader.exists(CuteLook.model_path(seasonal)):
			return seasonal
	return base_path


## The cells no big prop or permanent prop may take: the mast's and every beacon's, with a margin.
static func reserved_cells(world_seed: int) -> Dictionary[Vector2i, bool]:
	_ensure_spots(world_seed)
	return _reserved


static func _ensure_spots(world_seed: int) -> void:
	if _spots_ready and _spots_seed == world_seed:
		return
	if not _extra_lanes_ready:
		_extra_lanes = BigScatter.lane_cells(LANE_EXTRA_M)
		_extra_lanes.merge(BigScatter.branch_cells(LANE_EXTRA_M))
		_extra_lanes_ready = true
	var taken: Dictionary[Vector2i, bool] = BigScatter.keep_clear(world_seed, false, false)
	taken.merge(SurfaceScatter.keep_clear(world_seed))
	taken.merge(_extra_lanes)
	for small: Dictionary in SurfaceScatter.props(world_seed):
		for c: Vector2i in small["cells"]:
			taken[c] = true
	var targets: Array[Vector2] = [
		BiomeData.centre(BiomeData.FARM) + Vector2(BiomeData.reach(BiomeData.FARM) + WIND_SOCK_OFFSET_M, 0.0)]
	var centre: Vector2 = BiomeData.centre(BiomeData.FARM)
	var radius: float = BiomeData.reach(BiomeData.FARM) + BEACON_RING_OFFSET_M
	var phase: float = float(SurfaceScatter.cell_hash(world_seed, 0, 0, SALT_BEACON_PHASE) % _TURN_STEPS) * TAU / float(_TURN_STEPS) / float(BEACON_COUNT)
	for i: int in BEACON_COUNT:
		var angle: float = phase + TAU * float(i) / float(BEACON_COUNT)
		targets.append(centre + Vector2(cos(angle), sin(angle)) * radius)
	var spots: Array[Vector2] = []
	var reserved: Dictionary[Vector2i, bool] = {}
	for target: Vector2 in targets:
		var start: Vector2i = Terrain.cell_at(target)
		var clear: Vector2i = start if not taken.has(start) else SurfaceScatter.nearest_clear_cell(start, taken)
		taken[clear] = true
		var at: Vector2 = (Vector2(clear) + Vector2(0.5, 0.5)) * Terrain.CELL_M
		spots.append(at)
		SurfaceScatter._mark_circle(reserved, at, PROP_CLEAR_M)
	_spots = spots
	_beacons_at.clear()
	_reserved = reserved
	_spots_seed = world_seed
	_spots_ready = true


## Where the storm beacons really stand, clear of the mast, the small dressing and each other.
static func _beacon_stands(world_seed: int) -> Array[Vector2]:
	_ensure_spots(world_seed)
	if _beacons_at.is_empty():
		var taken: Dictionary[Vector2i, bool] = {}
		for prop: Dictionary in permanent_props(world_seed):
			taken[Terrain.cell_at(prop["at"])] = true
		var stands: Array[Vector2] = []
		for i: int in BEACON_COUNT:
			var at: Vector2 = _off_path(world_seed, _spots[i + 1], &"env_storm_marker_beacon", taken)
			taken[Terrain.cell_at(at)] = true
			stands.append(at)
		_beacons_at = stands
	return _beacons_at


## Cells whose middle is nearer than PROP_CLEAR_M to a block or stone. Those keep clear of the
## reserved spots only, so a marker that leaves its spot has to keep clear of them.
static func _near_big_props(world_seed: int) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for big: Dictionary in BigScatter.props(world_seed):
		var size: Vector3 = big["size"]
		var body := Rect2(big["at"] - Vector2(size.x, size.z) * 0.5, Vector2(size.x, size.z))
		var from: Vector2i = Terrain.cell_at(body.position - Vector2.ONE * PROP_CLEAR_M)
		var to: Vector2i = Terrain.cell_at(body.end + Vector2.ONE * PROP_CLEAR_M)
		for z: int in range(from.y, to.y + 1):
			for x: int in range(from.x, to.x + 1):
				var at: Vector2 = (Vector2(x, z) + Vector2(0.5, 0.5)) * Terrain.CELL_M
				if at.distance_to(at.clamp(body.position, body.end)) < PROP_CLEAR_M:
					out[Vector2i(x, z)] = true
	return out


## EnvDressing never draws a prop on a path, so a marker whose spot is on one steps aside to free
## ground. The reserved cells stay where they were: moving them would move rocks on existing farms.
static func _off_path(world_seed: int, spot: Vector2, model: StringName, taken: Dictionary[Vector2i, bool]) -> Vector2:
	var gap: float = path_gap(model, 1.0)
	if not DrawnPaths.on_dealt_path(spot, gap):
		return spot
	_ensure_seed_cache(world_seed)
	var busy: Dictionary[Vector2i, bool] = _blocked.duplicate()
	busy.merge(taken)
	busy.merge(_near_big_props(world_seed))
	var start: Vector2i = Terrain.cell_at(spot)
	while true:
		var cell: Vector2i = SurfaceScatter.nearest_clear_cell(start, busy)
		if busy.has(cell):
			return spot
		var at: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * Terrain.CELL_M
		if not BiomeData.is_road_cell(cell) and not DrawnPaths.on_dealt_path(at, gap):
			return at
		busy[cell] = true
	return spot


## Fixed permanent props (currently the wind sock mast near the farm circle).
static func fixed_props(world_seed: int) -> Array[Dictionary]:
	_ensure_spots(world_seed)
	return [{
		"model": &"env_wind_sock_mast",
		"at": _spots[0],
		"yaw": 0.0,
		"scale": 1.0,
		"kind": &"fixed",
	}]


## Storm marker beacons: [] unless a dust storm blows on `day`. Same spots every storm
## (seeded by `world_seed` only), spaced round the farm and cleared like fixed_props.
static func storm_props(world_seed: int, day: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not Weather.storm_on(world_seed, day):
		return out
	var stands: Array[Vector2] = _beacon_stands(world_seed)
	for i: int in BEACON_COUNT:
		out.append({
			"model": &"env_storm_marker_beacon",
			"at": stands[i],
			"yaw": float(SurfaceScatter.cell_hash(world_seed, i, 0, SALT_BEACON_YAW) % _TURN_STEPS) * TAU / float(_TURN_STEPS),
			"scale": 1.0,
			"kind": &"beacon",
		})
	return out


## Permanent decorative props across the Mars surface, including fixed_props.
static func permanent_props(world_seed: int) -> Array[Dictionary]:
	if _permanent_ready and _permanent_seed == world_seed:
		return _duplicate_props(_permanent_cache)
	_ensure_seed_cache(world_seed)
	var out: Array[Dictionary] = fixed_props(world_seed)
	var fixed_cells: Dictionary[Vector2i, bool] = {}
	for entry: Dictionary in out:
		fixed_cells[Terrain.cell_at(entry["at"])] = true
	for cell: Vector2i in _accepted_cells:
		var roll: int = SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, SALT_PERM_ROLL) & 255
		if roll >= CLUSTER_CHANCE:
			continue
		var at: Vector2 = _jitter_in_cell(world_seed, cell, SALT_PERM_JX, SALT_PERM_JZ)
		var terrain_cell: Vector2i = Terrain.cell_at(at)
		if fixed_cells.has(terrain_cell) or not _is_point_clear(at, terrain_cell):
			continue
		var biome: StringName = BiomeData.biome_at(at)
		if biome == BiomeData.FARM or biome == &"":
			continue
		fixed_cells[terrain_cell] = true
		var model: StringName = _pick_biome_model(world_seed, cell, biome)
		var yaw: float = float(SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, SALT_PERM_YAW) % _TURN_STEPS) * TAU / float(_TURN_STEPS)
		var scale_val: float = float(_SCALES[SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, SALT_PERM_SCALE) % _SCALES.size()]) / float(_PARTS)
		out.append({
			"model": model,
			"at": at,
			"yaw": yaw,
			"scale": scale_val,
			"kind": _kind_for_model(model),
			"cluster": terrain_cell,
		})
		_append_satellites(out, world_seed, cell, terrain_cell, at, biome, model, scale_val, fixed_cells)
	_permanent_cache = out
	_permanent_seed = world_seed
	_permanent_ready = true
	return _duplicate_props(out)


## Adds 1-3 smaller related props round an accepted anchor. A satellite that fails any
## check (clear ground, same biome, allowed there, unshared cell) is skipped, never moved.
static func _append_satellites(out: Array[Dictionary], world_seed: int, cell: Vector2i, anchor_cell: Vector2i, anchor_at: Vector2, biome: StringName, anchor_model: StringName, anchor_scale: float, fixed_cells: Dictionary[Vector2i, bool]) -> void:
	var options: Array = CLUSTER_SATELLITES.get(anchor_model, [])
	if options.is_empty():
		return
	var table: Dictionary = BIOME_WEIGHTS.get(biome, _FALLBACK_WEIGHTS)
	var count: int = 1 + SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, SALT_CLUSTER_COUNT) % CLUSTER_MAX_SATELLITES
	for i: int in count:
		var key_x: int = cell.x * 8 + i
		var angle: float = float(SurfaceScatter.cell_hash(world_seed, key_x, cell.y, SALT_CLUSTER_ANGLE) % _TURN_STEPS) * TAU / float(_TURN_STEPS)
		var dist: float = float(CLUSTER_DIST_MIN_16 + SurfaceScatter.cell_hash(world_seed, key_x, cell.y, SALT_CLUSTER_DIST) % CLUSTER_DIST_SPAN_16) / float(_PARTS)
		var sat_at: Vector2 = anchor_at + Vector2(cos(angle), sin(angle)) * dist
		var sat_cell: Vector2i = Terrain.cell_at(sat_at)
		if fixed_cells.has(sat_cell) or not _is_point_clear(sat_at, sat_cell):
			continue
		if BiomeData.biome_at(sat_at) != biome:
			continue
		var sat_model: StringName = options[SurfaceScatter.cell_hash(world_seed, key_x, cell.y, SALT_CLUSTER_MODEL) % options.size()]
		if int(table.get(sat_model, 0)) <= 0:
			continue
		fixed_cells[sat_cell] = true
		var factor: float = float(_SATELLITE_SCALES[SurfaceScatter.cell_hash(world_seed, key_x, cell.y, SALT_CLUSTER_SCALE) % _SATELLITE_SCALES.size()]) / float(_PARTS)
		out.append({
			"model": sat_model,
			"at": sat_at,
			"yaw": float(SurfaceScatter.cell_hash(world_seed, key_x, cell.y, SALT_CLUSTER_YAW) % _TURN_STEPS) * TAU / float(_TURN_STEPS),
			"scale": anchor_scale * factor,
			"kind": _kind_for_model(sat_model),
			"cluster": anchor_cell,
		})


## Seasonal props for `world_seed` and 1-based `day`. Depends only on (world_seed, season, drift).
static func seasonal_props(world_seed: int, day: int) -> Array[Dictionary]:
	var season: StringName = season_for_day(day)
	var drift: bool = drift_active(world_seed, day)
	var props: Array[Dictionary] = _seasonal_for(world_seed, season, drift)
	if not Weather.storm_on(world_seed, day):
		return props
	# Beacon cells stay free of seasonal props on storm days.
	var beacon_cells: Dictionary[Vector2i, bool] = {}
	for beacon: Dictionary in storm_props(world_seed, day):
		beacon_cells[Terrain.cell_at(beacon["at"])] = true
	var kept: Array[Dictionary] = []
	for prop: Dictionary in props:
		if not beacon_cells.has(Terrain.cell_at(prop["at"])):
			kept.append(prop)
	return kept


## The ground's season colour for the shader: rgb in linear terms, alpha the strength.
static func ground_season(season: StringName) -> Color:
	var tint: Color = SEASON_GROUND.get(season, Color(1, 1, 1, 0))
	var linear: Color = tint.srgb_to_linear()
	return Color(linear.r, linear.g, linear.b, tint.a)


## The season's sky colours {sky_top, sky_horizon}, or {} for winter and unknown seasons (scene default).
static func sky_season(season: StringName) -> Dictionary:
	var sky: Dictionary = SEASON_SKY.get(season, {})
	return sky.duplicate()


## Flat ground decals for `world_seed` and `day` (as GameClock.get_day_index gives it): {kind, at, yaw, rx, rz}.
## Display only. Depends on the seed and the day alone, so host and guest draw the same.
static func season_decals(world_seed: int, day: int) -> Array[Dictionary]:
	_ensure_seed_cache(world_seed)
	var season: StringName = season_for_day(day)
	var out: Array[Dictionary] = []
	if season == &"autumn" or season == &"winter":
		var kind: StringName = &"puddle" if season == &"autumn" else &"snow"
		var chance: int = PUDDLE_CHANCE if season == &"autumn" else SNOW_PATCH_CHANCE
		var radius: Vector2 = PUDDLE_RADIUS_M if season == &"autumn" else SNOW_RADIUS_M
		for cell: Vector2i in _accepted_cells:
			if SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, SALT_DECAL_ROLL) & 255 >= chance:
				continue
			var at: Vector2 = _jitter_in_cell(world_seed, cell, SALT_DECAL_JX, SALT_DECAL_JZ)
			var decal: Dictionary = _decal(world_seed, cell, kind, at, radius, SALT_DECAL_YAW, SALT_DECAL_SIZE)
			if _footprint_ok(at, decal["rx"]):
				out.append(decal)
	if drift_active(world_seed, day):
		for prop: Dictionary in permanent_props(world_seed):
			if not prop["model"] in ROCK_MODELS:
				continue
			var base_cell: Vector2i = Terrain.cell_at(prop["at"])
			if SurfaceScatter.cell_hash(world_seed, base_cell.x, base_cell.y, SALT_SAND_ROLL) & 255 >= SAND_DRIFT_CHANCE:
				continue
			var lee: Vector2 = prop["at"] + DRIFT_LEE * 0.7
			var sand: Dictionary = _decal(world_seed, base_cell, &"sand", lee, SAND_RADIUS_M, SALT_SAND_YAW, SALT_SAND_SIZE)
			if _footprint_ok(lee, sand["rx"]):
				out.append(sand)
	return out


## True when every point within `reach` metres of `at` (1 m grid) is clear and flat and no higher or lower
## than the centre by more than a hand's width, so a decal never hangs over a road, a keep-clear cell or a step.
static func _footprint_ok(at: Vector2, reach: float) -> bool:
	# Off the plazas (slice 335).
	if StationPlazas.near(at, reach):
		return false
	var centre_h: float = Terrain.height(at, {}, true)
	var steps: int = int(ceilf(reach / FOOTPRINT_GRID_M))
	for dz: int in range(-steps, steps + 1):
		for dx: int in range(-steps, steps + 1):
			var off := Vector2(dx, dz) * FOOTPRINT_GRID_M
			if off.length() > reach:
				off = off.normalized() * reach # pull outer lattice points onto the rim
			var p: Vector2 = at + off
			if not _is_point_clear(p, Terrain.cell_at(p)) or not _is_flat(p):
				return false
			if absf(Terrain.height(p, {}, true) - centre_h) > FOOTPRINT_STEP_M:
				return false
	return true


static func _decal(world_seed: int, cell: Vector2i, kind: StringName, at: Vector2, radius: Vector2, salt_yaw: int, salt_size: int) -> Dictionary:
	var size: int = SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, salt_size)
	var rx: float = lerpf(radius.x, radius.y, float(size & 255) / 255.0)
	var squash: float = lerpf(0.55, 1.0, float((size >> 8) & 255) / 255.0)
	return {
		"kind": kind,
		"at": at,
		"yaw": float(SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, salt_yaw) % _TURN_STEPS) * TAU / float(_TURN_STEPS),
		"rx": rx,
		"rz": rx * squash,
	}


static func _seasonal_for(world_seed: int, season: StringName, drift: bool) -> Array[Dictionary]:
	_ensure_seed_cache(world_seed)
	var out: Array[Dictionary] = []
	var farm_centre: Vector2 = BiomeData.centre(BiomeData.FARM)
	var farm_reach: float = BiomeData.reach(BiomeData.FARM)
	var moss_max_r: float = farm_reach + MOSS_RING_M

	if season != &"autumn":
		for cell: Vector2i in _accepted_cells:
			var at: Vector2 = _jitter_in_cell(world_seed, cell, SALT_SEASON_JX, SALT_SEASON_JZ)
			var terrain_cell: Vector2i = Terrain.cell_at(at)
			if not _is_point_clear(at, terrain_cell):
				continue
			var dist_farm: float = at.distance_to(farm_centre)
			var in_moss_ring: bool = dist_farm > farm_reach and dist_farm <= moss_max_r
			var roll: int = SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, SALT_SEASON_ROLL) & 255
			var model: StringName = &""
			var kind: StringName = &"season"
			if season == &"winter":
				if in_moss_ring and roll < SEASON_MOSS_CHANCE:
					model = &"env_greenhouse_moss_patch_dormant"
					kind = &"moss"
				elif roll < SEASON_FROST_CHANCE:
					var pick: int = SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, SALT_SEASON_MODEL) & 3
					model = &"env_frost_rock" if pick == 0 else &"env_frost_patch"
					kind = &"frost"
			elif season == &"summer" and in_moss_ring and roll < SEASON_MOSS_CHANCE:
				model = &"env_greenhouse_moss_patch"
				kind = &"moss"
			elif season in [&"spring", &"summer"] and roll < SEASON_TRACK_CHANCE and _is_flat(at):
				var pick := SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, SALT_SEASON_MODEL)
				model = TRACKS[pick % TRACKS.size()]
				kind = &"track"
			if model == &"":
				continue
			var yaw: float = float(SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, SALT_SEASON_YAW) % _TURN_STEPS) * TAU / float(_TURN_STEPS)
			var scale_val: float = float(_SCALES[SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, SALT_SEASON_SCALE) % _SCALES.size()]) / float(_PARTS)
			out.append({
				"model": model,
				"at": at,
				"yaw": yaw,
				"scale": scale_val,
				"kind": kind,
				"group": &"season",
			})

	if drift:
		var perm: Array[Dictionary] = permanent_props(world_seed)
		for prop: Dictionary in perm:
			var base_model: StringName = prop["model"]
			if not base_model in ROCK_MODELS:
				continue
			var base_at: Vector2 = prop["at"]
			var base_cell: Vector2i = Terrain.cell_at(base_at)
			var droll: int = SurfaceScatter.cell_hash(world_seed, base_cell.x, base_cell.y, SALT_DRIFT_ROLL) & 255
			if droll >= SEASON_DRIFT_CHANCE:
				continue
			var drift_at: Vector2 = base_at + DRIFT_LEE
			if absf(drift_at.x) >= float(Terrain.HALF_M) or absf(drift_at.y) >= float(Terrain.HALF_M):
				continue
			var drift_cell: Vector2i = Terrain.cell_at(drift_at)
			if not _is_point_clear(drift_at, drift_cell):
				continue
			var yaw: float = float(SurfaceScatter.cell_hash(world_seed, base_cell.x, base_cell.y, SALT_DRIFT_YAW) % _TURN_STEPS) * TAU / float(_TURN_STEPS)
			var scale_val: float = float(_SCALES[SurfaceScatter.cell_hash(world_seed, base_cell.x, base_cell.y, SALT_DRIFT_SCALE) % _SCALES.size()]) / float(_PARTS)
			out.append({
				"model": &"env_dust_drift",
				"at": drift_at,
				"yaw": yaw,
				"scale": scale_val,
				"kind": &"drift",
				"group": &"season",
			})

	return out


static func _ensure_seed_cache(world_seed: int) -> void:
	if _cache_ready and _cache_seed == world_seed:
		return
	if not _extra_lanes_ready:
		_extra_lanes = BigScatter.lane_cells(LANE_EXTRA_M)
		_extra_lanes.merge(BigScatter.branch_cells(LANE_EXTRA_M))
		_extra_lanes_ready = true
	var blocked: Dictionary[Vector2i, bool] = BigScatter.keep_clear(world_seed)
	blocked.merge(reserved_cells(world_seed))
	blocked.merge(SurfaceScatter.keep_clear(world_seed))
	blocked.merge(_extra_lanes)
	for prop: Dictionary in SurfaceScatter.props(world_seed):
		for c: Vector2i in prop["cells"]:
			blocked[c] = true
	for prop: Dictionary in BigScatter.props(world_seed):
		for c: Vector2i in prop["cells"]:
			blocked[c] = true
	_blocked = blocked
	var accepted: Array[Vector2i] = []
	var edge: int = SurfaceScatter._floor_div(Terrain.HALF_M, CELL_M)
	var across: int = SurfaceScatter._floor_div(CELL_M, Terrain.CELL_M)
	for cz: int in range(-edge, edge):
		for cx: int in range(-edge, edge):
			var first := Vector2i(
				SurfaceScatter._floor_div(cx * CELL_M, Terrain.CELL_M),
				SurfaceScatter._floor_div(cz * CELL_M, Terrain.CELL_M))
			var has_clear: bool = false
			for dz: int in across:
				for dx: int in across:
					var tc: Vector2i = first + Vector2i(dx, dz)
					if not blocked.has(tc) and not BiomeData.is_road_cell(tc):
						has_clear = true
						break
				if has_clear:
					break
			if has_clear:
				accepted.append(Vector2i(cx, cz))
	_accepted_cells = accepted
	_cache_seed = world_seed
	_cache_ready = true


static func _is_point_clear(at: Vector2, terrain_cell: Vector2i) -> bool:
	if absf(at.x) >= float(Terrain.HALF_M) or absf(at.y) >= float(Terrain.HALF_M):
		return false
	if _blocked.has(terrain_cell) or BiomeData.is_road_cell(terrain_cell):
		return false
	# Off the plazas (slice 335).
	if StationPlazas.near(at):
		return false
	if WestRiver.shore_m(at) < WestRiver.PROPS_M or PuckerLake.barren(at):
		return false
	var biome: StringName = BiomeData.biome_at(at)
	if biome == BiomeData.FARM or biome == &"":
		return false
	if SurfaceScatter.in_open_band(at, biome):
		return false
	return true


static func _jitter_in_cell(world_seed: int, cell: Vector2i, salt_x: int, salt_z: int) -> Vector2:
	var span: int = CELL_M * _PARTS
	var ox: int = SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, salt_x) % span
	var oz: int = SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, salt_z) % span
	return Vector2(float(cell.x * span + ox) / float(_PARTS), float(cell.y * span + oz) / float(_PARTS))


static func _pick_biome_model(world_seed: int, cell: Vector2i, biome: StringName) -> StringName:
	var table: Dictionary = BIOME_WEIGHTS.get(biome, _FALLBACK_WEIGHTS)
	var total: int = 0
	for w: int in table.values():
		total += w
	var pick: int = SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, SALT_PERM_MODEL) % total
	var acc: int = 0
	var chosen: StringName = &"env_ventifact_rock"
	for model: StringName in table:
		acc += int(table[model])
		if pick < acc:
			chosen = model
			break
	return chosen


static func _kind_for_model(model: StringName) -> StringName:
	if model in ROCK_MODELS:
		return &"rock"
	if model == &"env_hematite_blueberries":
		return &"mineral"
	if model == &"env_old_lander_debris":
		return &"debris"
	if model == &"env_survey_stake_flag":
		return &"marker"
	return &"permanent"


static func _is_flat(at: Vector2) -> bool:
	var rise_x: float = Terrain.height(at + Vector2.RIGHT, {}, true) - Terrain.height(at + Vector2.LEFT, {}, true)
	var rise_z: float = Terrain.height(at + Vector2.DOWN, {}, true) - Terrain.height(at + Vector2.UP, {}, true)
	return Vector2(rise_x, rise_z).length() * 0.5 <= FLAT_SLOPE_MAX


static func _duplicate_props(list: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for prop: Dictionary in list:
		out.append(prop.duplicate())
	return out
