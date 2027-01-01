class_name ZoneScatter
extends RefCounted
## Small clutter with no collision for the zone hubs and the depths from 2 down (slice 93,
## ZoneScatter 1; docs/design/layout_density.md sections 5, 6 and 8). Decoration only: no
## collision, no clicking, no dig interaction, nothing saved or sent, so CoopSession.PROTOCOL
## stays as it is. Nothing ever needs hiding: the scene is built again (and this freed with
## it) whenever the depth or the day changes.
##
## Stateless and the same on every PC: which props exist depends only on (zone id, depth, the
## layout's seed, the candidate cells, the keep-clear cells), through integer hashes
## (ZoneDepth.mix), never Godot's random numbers, running totals, physics or float tests.
## Every number here is a [PLACEHOLDER] (docs/decisions.md, slice 93).
##
## Public API (generic, so slice 96 can reuse it for the moons):
##   props(zone_id, depth, cells, keep_clear, layout_seed, grades = {}) -> Array[Dictionary]
##       The roll. `cells` are the candidate cells (any grid, any order: each cell rolls on its
##       own, so the result per cell does not depend on the others); no prop is on a cell of
##       `keep_clear`; `layout_seed` is one integer for the place (stream_seed); `grades`
##       overrides the zone's core density grade cell by cell (sub-areas, area_grades). The
##       kinds and weights are the zone's density `clutter` list in data/zones.json (kinds
##       without a recipe in RECIPES are skipped); the chance per cell follows the grade
##       (CHANCE, CLUSTER), moved by the density `deeper` field per level below depth 1.
##       Depth 1 never gets any, in every zone (section 5: depth 1 stays as built).
##       Each prop is { "kind": StringName, "cell": Vector2i, "offset": Vector2i (1/16 m from
##       the cell's middle), "at": Vector2 (in cells, the cell's middle at whole numbers),
##       "turn": int (of TURN_STEPS), "yaw": float, "scale_parts": int (16ths), "scale": float,
##       "grade": int }. A prop's footprint stays inside its own cell.
##   build_scatter(parent, props, grid_size = GRID_SIZE, cell_m = CELL_M) -> Node3D
##       A "ZoneScatter" Node3D with one MultiMeshInstance3D per kind,
##       added to `parent` when it is not null. No CollisionObject3D, body or shape.
##   world_position(prop, grid_size, cell_m) -> Vector3 (as TunnelRock.at_in)
##   transform_of(prop, grid_size, cell_m) -> Transform3D
##   stream_seed(world_seed, zone_id, depth, day) -> int
##   floor_cells(grid) -> Array[Vector2i]
##   area_grades(zone_id, depth, grid, rooms = []) -> Dictionary[Vector2i, int]
##   with_margin(cells, margin = MARGIN) -> Dictionary[Vector2i, bool]
##   chance_for(zone_id, depth, grade) -> int (out of 256)
##   signature(props) -> int
## Zone integration:
##   zone_props(zone_id, depth, world_seed, day, layout_data = {}) -> Array[Dictionary]
##   zone_keep_clear(zone_id, depth, layout_data, world_seed, day) -> Dictionary[Vector2i, bool]
## zone_props answers [] for any zone not in ZONES.

## The zones wired in ZoneScatter (slice 93: four underground; slice 96: moons & far sites;
## slice 104: Polar Caps; the Belt's outpost deck last).
const ZONES: Array[String] = [
	"lava_tubes", "flooded_aquifer", "colony_mine", "ice_caves",
	"phobos", "deimos", "valles_marineris", "olympus_caves", PolarDepth.ZONE, BeltDepth.ZONE,
]
## The depth grid every underground/far zone uses (ZoneDepth.WIDTH by ZoneDepth.HEIGHT, TunnelRock.CELL_M).
const GRID_SIZE := Vector2i(24, 22)
const CELL_M: float = TunnelRock.CELL_M
## The moon hub deck grid (22 x 22 at 3 m = 66 x 66 m, inside the 72 m DeckPlate and PhobosWalker.EDGE_M).
const MOON_GRID_SIZE := Vector2i(22, 22)
## The Belt's outpost deck uses the moon grid's cells that lie wholly inside this half width (m): the
## rim's inner face is at 24.4 (BeltHub.HALF_M less half a rim rock) [PLACEHOLDER].
const BELT_HALF_M: float = 21.0
## The Belt has no density row in data/zones.json, so its grade is here; its kinds are
## ZoneEnvDressing's [PLACEHOLDER].
const BELT_GRADE: int = 5
const BELT_ROLLS: int = 2
## Kept clear on the Belt deck (m) [PLACEHOLDER]: round each site and the way in, round the dock's
## pad (8.6 m across its rim) and hab, and to each side of the straight walk from the dock to a site.
const BELT_SITE_CLEAR_M: float = 3.0
const BELT_DOCK_CLEAR_M: float = 9.0
const BELT_HAB_CLEAR_M: float = 5.0
const BELT_CAT_CLEAR_M: float = 2.6
const BELT_WALK_CLEAR_M: float = 1.0
## Room for one of the deck's hand-placed props.
const BELT_PROP_CLEAR_M: float = 1.2
## Most small instances in a zone depth or hub (section 6). A test ceiling, not a cutoff.
const BUDGET: int = 300
## Cells kept clear round a fixture, so the rover's way stays visibly clear.
const MARGIN: int = 1
## Slice 286: cells kept clear round the lift, hatch, comms tower and landing pad, in a hub and
## in a depth (the rooms there are smaller) [PLACEHOLDER].
const RING_HUB: int = 3
const RING_DEPTH: int = 2
## Hubs too small for the full ring keep the depth ring instead.
const SMALL_HUBS: Array[String] = ["colony_mine"]
## Chance out of 256 that a 3 m cell has props, and the most props in it, by grade 0 to 5
## (SurfaceScatter's idea, tuned for 3 m cave cells) [PLACEHOLDER].
const CHANCE: Array[int] = [0, 10, 24, 44, 64, 84]
const CLUSTER: Array[int] = [0, 1, 2, 3, 3, 4]
## The density `deeper` field (-1, 0 or 1) moves the chance by this much per level below
## depth 1 [PLACEHOLDER]: the Mine fills up, the Ice Caves open out.
const DEEPER_STEP: int = 6
const TURN_STEPS: int = 64
## Sizes and positions are in sixteenths of a metre.
const PARTS: int = 16
const CELL_TICKS: int = 48
## A prop's footprint keeps this far inside its cell's edge.
const EDGE_TICKS: int = 2
const SCALES: Array[int] = [12, 14, 16, 18]
const FLOOR: String = "."
const WATER: String = "w"
## The tunnels scene's beacon mast (it has a body) stands here at every depth and hub.
const BEACON_CELL := Vector2i(10, 19)
## The Lava hub's pool hollow (TunnelRock.POOL), where the Sentinel lives.
const LAVA_POOL_CELLS: Array[Vector2i] = [
	Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2),
	Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3),
]
## Cells the existing decor stands on (pipe runs, racks, probes, timber sets, rails, signs),
## from the positions in FloodedAquifer, ColonyMine and IceCaves. Kept clear without a margin.
const AQUIFER_HUB_DECOR: Array[Vector2i] = [
	Vector2i(6, 7), Vector2i(6, 8), Vector2i(6, 9), Vector2i(6, 10),
	Vector2i(9, 5), Vector2i(10, 5), Vector2i(11, 5), Vector2i(12, 5),
]
const AQUIFER_DEPTH_DECOR: Array[Vector2i] = [
	Vector2i(8, 15), Vector2i(8, 16), Vector2i(8, 17), Vector2i(2, 9), Vector2i(2, 10), Vector2i(2, 11),
	Vector2i(4, 8), Vector2i(5, 8), Vector2i(6, 8), Vector2i(17, 8), Vector2i(18, 8), Vector2i(19, 8),
	Vector2i(9, 1), Vector2i(10, 1), Vector2i(11, 1), Vector2i(12, 1),
]
## How many of AQUIFER_DEPTH_DECOR's cells are the landing's own (a drawn plan keeps only those).
const AQUIFER_LANDING_DECOR: int = 3
const MINE_HUB_DECOR: Array[Vector2i] = [
	Vector2i(10, 19), Vector2i(11, 19), Vector2i(12, 19), Vector2i(7, 14), Vector2i(8, 14),
	Vector2i(9, 14), Vector2i(8, 15), Vector2i(12, 18), Vector2i(9, 13), Vector2i(10, 13),
]
const MINE_DEPTH_DECOR: Array[Vector2i] = [
	Vector2i(11, 7), Vector2i(12, 7), Vector2i(11, 8), Vector2i(12, 8), Vector2i(11, 9), Vector2i(12, 9),
	Vector2i(11, 10), Vector2i(12, 10), Vector2i(11, 11), Vector2i(12, 11), Vector2i(11, 12), Vector2i(12, 12),
	Vector2i(11, 14), Vector2i(12, 14), Vector2i(9, 10), Vector2i(10, 10), Vector2i(13, 10), Vector2i(14, 10),
	Vector2i(14, 15), Vector2i(15, 15),
]
const ICE_HUB_DECOR: Array[Vector2i] = [
	Vector2i(13, 17), Vector2i(9, 15), Vector2i(9, 16), Vector2i(10, 15), Vector2i(10, 16),
]
const ICE_DEPTH_DECOR: Array[Vector2i] = [
	Vector2i(8, 15), Vector2i(8, 16), Vector2i(14, 15), Vector2i(14, 16), Vector2i(14, 17),
]

const _SALT: int = 0x5CA77E93

enum Shape { BOX, PRISM, CYLINDER, PIPE }

## Kinds drawn as rounded stones (CaveRocks) in place of a box or a prism, in the same box. They take
## their tones from the canyon or the lava cave, whichever the kind belongs to.
const VOXEL_KINDS: Array[StringName] = [&"breakdown_block", &"breakdown_rubble", &"talus", &"fallen_layer"]
static var _voxel_meshes: Dictionary[StringName, Mesh] = {}

## Recipes: shape, size in sixteenths of a metre (x, height, z; a PIPE lies along x with
## height as its thickness), tint [PLACEHOLDER], and optional model path.
const RECIPES: Dictionary[StringName, Array] = {
	&"breakdown_rubble": [Shape.PRISM, Vector3i(10, 6, 8), Color(0.22, 0.23, 0.26)],
	&"lava_drip": [Shape.CYLINDER, Vector3i(4, 9, 4), Color(0.30, 0.16, 0.12)],
	&"glass_wall": [Shape.PRISM, Vector3i(7, 10, 3), Color(0.16, 0.19, 0.24)],
	&"pipe": [Shape.PIPE, Vector3i(24, 3, 3), Color(0.30, 0.40, 0.33)],
	&"old_pump": [Shape.BOX, Vector3i(8, 9, 7), Color(0.36, 0.30, 0.24)],
	&"mineral_crust": [Shape.PRISM, Vector3i(12, 3, 9), Color(0.80, 0.82, 0.76)],
	&"prop_beam": [Shape.BOX, Vector3i(22, 3, 3), Color(0.42, 0.32, 0.22)],
	&"ore_cart": [Shape.BOX, Vector3i(10, 7, 7), Color(0.45, 0.26, 0.18)],
	&"old_crate": [Shape.BOX, Vector3i(8, 8, 8), Color(0.50, 0.38, 0.24)],
	&"cable": [Shape.BOX, Vector3i(26, 1, 2), Color(0.12, 0.12, 0.13)],
	&"collapsed_timber": [Shape.PRISM, Vector3i(18, 5, 8), Color(0.38, 0.28, 0.19)],
	&"ice_column": [Shape.CYLINDER, Vector3i(6, 20, 6), Color(0.78, 0.90, 0.96)],
	&"ice_block": [Shape.BOX, Vector3i(9, 7, 8), Color(0.70, 0.86, 0.94)],
	&"frozen_probe": [Shape.CYLINDER, Vector3i(4, 8, 4), Color(0.55, 0.60, 0.66)],
	&"service_crate": [Shape.BOX, Vector3i(9, 7, 7), Color(0.62, 0.62, 0.58)],
	&"regolith_pile": [Shape.PRISM, Vector3i(14, 5, 11), Color(0.55, 0.42, 0.32)],
	&"abandoned_kit": [Shape.BOX, Vector3i(10, 4, 6), Color(0.45, 0.47, 0.50)],
	&"pod": [Shape.CYLINDER, Vector3i(8, 10, 8), Color(0.80, 0.80, 0.76)],
	&"talus": [Shape.PRISM, Vector3i(12, 6, 10), Color(0.58, 0.40, 0.28)],
	&"fallen_layer": [Shape.BOX, Vector3i(16, 4, 10), Color(0.68, 0.48, 0.36)],
	&"breakdown_block": [Shape.BOX, Vector3i(22, 14, 18), Color(0.24, 0.20, 0.19)],
	&"polar_ice_spire": [Shape.CYLINDER, Vector3i(11, 20, 11), Color(0.78, 0.90, 0.96), "res://assets/voxels/polar_ice_spire.glb"],
	&"polar_frost_drift": [Shape.PRISM, Vector3i(18, 8, 11), Color(0.88, 0.94, 0.98), "res://assets/voxels/polar_frost_drift.glb"],
	# Slice 278: env models (ZoneEnvDressing weights them per zone).
	&"env_ventifact_rock": [Shape.PRISM, ZoneEnvDressing.KINDS[&"env_ventifact_rock"], Color(0.52, 0.36, 0.28), "res://assets/voxels/env_ventifact_rock.glb"],
	&"env_ventifact_rock_b": [Shape.PRISM, ZoneEnvDressing.KINDS[&"env_ventifact_rock_b"], Color(0.52, 0.36, 0.28), "res://assets/voxels/env_ventifact_rock_b.glb"],
	&"env_layered_outcrop": [Shape.PRISM, ZoneEnvDressing.KINDS[&"env_layered_outcrop"], Color(0.58, 0.40, 0.30), "res://assets/voxels/env_layered_outcrop.glb"],
	&"env_basalt_rubble_variant": [Shape.PRISM, ZoneEnvDressing.KINDS[&"env_basalt_rubble_variant"], Color(0.24, 0.24, 0.27), "res://assets/voxels/env_basalt_rubble_variant.glb"],
	&"env_hematite_blueberries": [Shape.BOX, ZoneEnvDressing.KINDS[&"env_hematite_blueberries"], Color(0.35, 0.33, 0.40), "res://assets/voxels/env_hematite_blueberries.glb"],
	&"env_frost_patch": [Shape.BOX, ZoneEnvDressing.KINDS[&"env_frost_patch"], Color(0.88, 0.94, 0.98), "res://assets/voxels/env_frost_patch.glb"],
	&"env_frost_rock": [Shape.PRISM, ZoneEnvDressing.KINDS[&"env_frost_rock"], Color(0.80, 0.88, 0.94), "res://assets/voxels/env_frost_rock.glb"],
	&"env_ice_cliff_chunk": [Shape.PRISM, ZoneEnvDressing.KINDS[&"env_ice_cliff_chunk"], Color(0.78, 0.90, 0.96), "res://assets/voxels/env_ice_cliff_chunk.glb"],
	&"env_lichen_crust_rock": [Shape.PRISM, ZoneEnvDressing.KINDS[&"env_lichen_crust_rock"], Color(0.40, 0.46, 0.34), "res://assets/voxels/env_lichen_crust_rock.glb"],
	&"env_greenhouse_moss_patch": [Shape.BOX, ZoneEnvDressing.KINDS[&"env_greenhouse_moss_patch"], Color(0.30, 0.46, 0.28), "res://assets/voxels/env_greenhouse_moss_patch.glb"],
	&"env_old_lander_debris": [Shape.BOX, ZoneEnvDressing.KINDS[&"env_old_lander_debris"], Color(0.50, 0.50, 0.48), "res://assets/voxels/env_old_lander_debris.glb"],
	&"env_survey_stake_flag": [Shape.CYLINDER, ZoneEnvDressing.KINDS[&"env_survey_stake_flag"], Color(0.80, 0.50, 0.20), "res://assets/voxels/env_survey_stake_flag.glb"],
	# Slice 282: the slice 281 zone models.
	&"zone_aquifer_mineral_crust": [Shape.BOX, ZoneEnvDressing.KINDS[&"zone_aquifer_mineral_crust"], Color(0.80, 0.82, 0.76), "res://assets/voxels/zone_aquifer_mineral_crust.glb"],
	&"zone_basalt_pillar_stub": [Shape.PRISM, ZoneEnvDressing.KINDS[&"zone_basalt_pillar_stub"], Color(0.22, 0.22, 0.25), "res://assets/voxels/zone_basalt_pillar_stub.glb"],
	&"zone_cave_drip_pool": [Shape.BOX, ZoneEnvDressing.KINDS[&"zone_cave_drip_pool"], Color(0.55, 0.75, 0.88), "res://assets/voxels/zone_cave_drip_pool.glb"],
	&"zone_lava_glass_shard": [Shape.PRISM, ZoneEnvDressing.KINDS[&"zone_lava_glass_shard"], Color(0.16, 0.19, 0.24), "res://assets/voxels/zone_lava_glass_shard.glb"],
	&"zone_moon_regolith_boulder": [Shape.PRISM, ZoneEnvDressing.KINDS[&"zone_moon_regolith_boulder"], Color(0.50, 0.48, 0.46), "res://assets/voxels/zone_moon_regolith_boulder.glb"],
	&"zone_olympus_lava_bomb": [Shape.PRISM, ZoneEnvDressing.KINDS[&"zone_olympus_lava_bomb"], Color(0.30, 0.20, 0.17), "res://assets/voxels/zone_olympus_lava_bomb.glb"],
	&"zone_phobos_grooved_rock": [Shape.PRISM, ZoneEnvDressing.KINDS[&"zone_phobos_grooved_rock"], Color(0.45, 0.42, 0.40), "res://assets/voxels/zone_phobos_grooved_rock.glb"],
	&"zone_polar_co2_slab": [Shape.BOX, ZoneEnvDressing.KINDS[&"zone_polar_co2_slab"], Color(0.90, 0.93, 0.96), "res://assets/voxels/zone_polar_co2_slab.glb"],
	&"zone_salt_crust": [Shape.BOX, ZoneEnvDressing.KINDS[&"zone_salt_crust"], Color(0.90, 0.88, 0.82), "res://assets/voxels/zone_salt_crust.glb"],
	&"zone_valles_layered_slab": [Shape.PRISM, ZoneEnvDressing.KINDS[&"zone_valles_layered_slab"], Color(0.62, 0.44, 0.32), "res://assets/voxels/zone_valles_layered_slab.glb"],
	&"zone_belt_ore_chunk": [Shape.PRISM, ZoneEnvDressing.KINDS[&"zone_belt_ore_chunk"], Color(0.38, 0.34, 0.32), "res://assets/voxels/zone_belt_ore_chunk.glb"],
}

## Model kind -> imported mesh, or null if the primitive fallback is needed.
static var _model_meshes: Dictionary[StringName, Mesh] = {}
## Model kind -> the mesh node's transform relative to the GLB scene root.
static var _model_offsets: Dictionary[StringName, Transform3D] = {}
## Model kind -> the glb path its cached mesh came from (shipped or cute copy).
static var _model_sources: Dictionary[StringName, String] = {}

## Zone id -> [[kind, running weight end], ...] for the kinds that have a recipe.
static var _weights_by_zone: Dictionary = {}


static func reset() -> void:
	_weights_by_zone.clear()
	_model_meshes.clear()
	_model_offsets.clear()
	_model_sources.clear()


# --- The roll (generic) ----------------------------------------------------------

static func props(zone_id: String, depth: int, cells: Array[Vector2i], keep_clear: Dictionary[Vector2i, bool], layout_seed: int, grades: Dictionary[Vector2i, int] = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _scatters_at_depth(zone_id, depth):
		return out
	var weights: Array = _weights(zone_id)
	if weights.is_empty():
		return out
	var core: int = DensityData.grade(ZoneData.density(StringName(zone_id)))
	var chances: Array[int] = []
	for level: int in CHANCE.size():
		chances.append(chance_for(zone_id, depth, level))
	for cell: Vector2i in cells:
		if keep_clear.has(cell):
			continue
		var grade: int = clampi(int(grades.get(cell, core)), 0, CHANCE.size() - 1)
		if grade <= 0:
			continue
		var base: int = _cell_base(layout_seed, cell)
		if (ZoneDepth.mix(base, 0) & 255) >= chances[grade]:
			continue
		var count: int = 1 + ZoneDepth.mix(base, 1) % CLUSTER[grade]
		for index: int in count:
			out.append(_prop(base, cell, index, grade, weights))
	return out


## The chance out of 256 that a cell of `grade` has props in `zone_id` at `depth`.
static func chance_for(zone_id: String, depth: int, grade: int) -> int:
	if grade <= 0 or grade >= CHANCE.size():
		return 0
	var deeper: int = DensityData.deeper(ZoneData.density(StringName(zone_id)))
	return clampi(CHANCE[grade] + deeper * DEEPER_STEP * maxi(depth - 1, 0), 0, 255)


## One integer for a place's scatter: its layout's stream (ZoneDepth.stream), salted.
static func stream_seed(world_seed: int, zone_id: String, depth: int, day: int) -> int:
	return ZoneDepth.mix(ZoneDepth.stream(world_seed, zone_id, depth, day), _SALT)


## The hash of question `salt` for `cell` of the place `layout_seed`.
static func cell_hash(layout_seed: int, cell: Vector2i, salt: int) -> int:
	return ZoneDepth.mix(_cell_base(layout_seed, cell), salt)


static func _cell_base(layout_seed: int, cell: Vector2i) -> int:
	return ZoneDepth.mix(ZoneDepth.mix(ZoneDepth.fold(_SALT, layout_seed), cell.x), cell.y)


static func _weights(zone_id: String) -> Array:
	if not _weights_by_zone.has(zone_id):
		var ends: Array = []
		var total: int = 0
		for entry: Dictionary in DensityData.clutter(ZoneData.density(StringName(zone_id))):
			var kind := StringName(str(entry["kind"]))
			var weight: int = roundi(float(entry["weight"]) * PARTS)
			if RECIPES.has(kind) and weight > 0:
				total += weight
				ends.append([kind, total])
		var extras: Dictionary = ZoneEnvDressing.extra(zone_id)
		for kind: StringName in extras:
			var extra_weight: int = roundi(float(extras[kind]) * PARTS)
			if RECIPES.has(kind) and extra_weight > 0:
				total += extra_weight
				ends.append([kind, total])
		_weights_by_zone[zone_id] = ends
	return _weights_by_zone[zone_id]


static func _prop(base: int, cell: Vector2i, index: int, grade: int, weights: Array) -> Dictionary:
	var salt: int = 2 + index * 5
	var last: Array = weights.back()
	var pick: int = ZoneDepth.mix(base, salt) % int(last[1])
	var kind: StringName = last[0]
	for pair: Array in weights:
		if pick < int(pair[1]):
			kind = pair[0]
			break
	var turn: int = ZoneDepth.mix(base, salt + 1) % TURN_STEPS
	var scale_parts: int = SCALES[ZoneDepth.mix(base, salt + 2) % SCALES.size()]
	var room: int = maxi(0, (CELL_TICKS >> 1) - EDGE_TICKS - half_ticks(kind, scale_parts))
	var span: int = room * 2 + 1
	var offset := Vector2i(ZoneDepth.mix(base, salt + 3) % span - room, ZoneDepth.mix(base, salt + 4) % span - room)
	return {
		"kind": kind, "cell": cell, "offset": offset, "at": Vector2(cell) + Vector2(offset) / float(CELL_TICKS),
		"turn": turn, "yaw": TAU * turn / TURN_STEPS, "scale_parts": scale_parts,
		"scale": float(scale_parts) / PARTS, "grade": grade,
	}


## Half the widest the kind's footprint can be at any turn, in sixteenths of a metre
## (rounded up): half the sum of width and depth for boxes and models, or half the
## diameter for a primitive cylinder.
static func half_ticks(kind: StringName, scale_parts: int) -> int:
	var recipe: Array = RECIPES[kind]
	var size: Vector3i = recipe[1]
	var span: int = size.x + size.z
	if recipe.size() == 3 and int(recipe[0]) == Shape.CYLINDER:
		span = size.x
	elif int(recipe[0]) == Shape.PIPE:
		span = size.x + size.y
	return (span * scale_parts + 31) >> 5


## A number for a prop list, the same for the same list on every PC.
static func signature(list: Array[Dictionary]) -> int:
	var h: int = 17
	for prop: Dictionary in list:
		for byte: int in str(prop["kind"]).to_utf8_buffer():
			h = ZoneDepth.mix(h, byte)
		var cell: Vector2i = prop["cell"]
		var offset: Vector2i = prop["offset"]
		for value: int in [cell.x, cell.y, offset.x, offset.y, int(prop["turn"]), int(prop["scale_parts"])]:
			h = ZoneDepth.mix(h, value)
	return h


# --- Cells and grades (generic) --------------------------------------------------

## The plain floor cells of a grid ("."), in reading order. Arches, water and rock are not.
static func floor_cells(grid: PackedStringArray) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in grid.size():
		for x: int in grid[y].length():
			if grid[y][x] == FLOOR:
				out.append(Vector2i(x, y))
	return out


## The cells whose grade a density sub-area sets (the first matching area wins): "hub" at
## depth 0, "beside_water" next to a w cell (eight ways), "wall_foot" next to rock, and
## "junction" a floor cell open on all four sides outside `rooms` (Rect2i). Others keep the core.
static func area_grades(zone_id: String, depth: int, grid: PackedStringArray, rooms: Array = []) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	var areas: Array[Dictionary] = DensityData.areas(ZoneData.density(StringName(zone_id)))
	if areas.is_empty():
		return out
	for cell: Vector2i in floor_cells(grid):
		for area: Dictionary in areas:
			if _in_area(str(area.get("where", "")), depth, grid, cell, rooms):
				out[cell] = int(area["grade"])
				break
	return out


static func _in_area(where: String, depth: int, grid: PackedStringArray, cell: Vector2i, rooms: Array) -> bool:
	match where:
		"hub":
			return depth == 0
		"beside_water":
			return _touches(grid, cell, WATER)
		"wall_foot":
			return _touches(grid, cell, "#")
		"junction":
			for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if not _tile(grid, cell + side) in [".", "A", "B"]:
					return false
			for room: Variant in rooms:
				if room is Rect2i and (room as Rect2i).has_point(cell):
					return false
			return true
	return false


static func _tile(grid: PackedStringArray, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= grid.size() or cell.x < 0 or cell.x >= grid[cell.y].length():
		return "#"
	return grid[cell.y][cell.x]


static func _touches(grid: PackedStringArray, cell: Vector2i, tile: String) -> bool:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if (dx != 0 or dy != 0) and _tile(grid, cell + Vector2i(dx, dy)) == tile:
				return true
	return false


## Every cell within `margin` (eight ways) of one of `cells`.
static func with_margin(cells: Array[Vector2i], margin: int = MARGIN) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cells:
		for dy: int in range(-margin, margin + 1):
			for dx: int in range(-margin, margin + 1):
				out[cell + Vector2i(dx, dy)] = true
	return out


static func _scatters_at_depth(zone_id: String, depth: int) -> bool:
	# Depth 1 never gets scatter.
	return depth >= 0 and depth != 1 and (zone_id != OlympusDepth.ZONE or depth < OlympusDepth.BLOCK_FROM_DEPTH)


# --- The wired zones ---------------------------------------------------------------

## The props of `zone_id` at `depth` (0 the hub) for this farm. A hub uses day 0 (it is not
## built again at 06:00); a depth uses its layout's day. `layout_data` is the layout the scene
## shows (ZoneDepth.local_layout); left empty, the zone's plain layout for (seed, depth, day)
## is used. Today's drained pools and shored rooms do not change the result (the pools,
## seals and rockfalls are kept clear whatever their state).
static func zone_props(zone_id: String, depth: int, world_seed: int, day: int, layout_data: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not zone_id in ZONES or not _scatters_at_depth(zone_id, depth) or depth > ZoneDepth.max_depth_of(zone_id):
		return out
	if zone_id == Shuttle.PHOBOS or zone_id == Shuttle.DEIMOS:
		if depth != 0:
			return out
		var moon_keep: Dictionary[Vector2i, bool] = zone_keep_clear(zone_id, 0, {}, world_seed, 0)
		return props(zone_id, 0, moon_cells(), moon_keep, stream_seed(world_seed, zone_id, 0, 0))
	if zone_id == BeltDepth.ZONE:
		if depth != 0:
			return out  # the claims are rocks in the open, not a deck
		var belt_grades: Dictionary[Vector2i, int] = {}
		for cell: Vector2i in belt_cells():
			belt_grades[cell] = BELT_GRADE
		# So little of the deck is free that one roll leaves some farms' decks bare: the later rolls
		# fill cells the earlier ones left empty.
		var taken: Dictionary[Vector2i, bool] = belt_keep_clear(world_seed)
		for roll: int in BELT_ROLLS:
			var on: int = ZoneDepth.mix(stream_seed(world_seed, zone_id, 0, 0), roll)
			var more: Array[Dictionary] = props(zone_id, 0, belt_cells(), taken, on, belt_grades)
			for prop: Dictionary in more:
				taken[prop["cell"]] = true
			out.append_array(more)
		return out
	var data: Dictionary = {}
	var grid: PackedStringArray
	var on_day: int = 0
	if depth == 0:
		grid = ZoneDepth.grid_for(0, world_seed, 0, zone_id)
	else:
		data = layout_data if not layout_data.is_empty() else _plain_layout(zone_id, depth, world_seed, day)
		if data.is_empty() or not data.has("grid"):
			return out
		grid = data["grid"]
		on_day = int(data.get("day", day))
	var keep: Dictionary[Vector2i, bool] = zone_keep_clear(zone_id, depth, data, world_seed, on_day)
	var rooms: Array = data.get("rooms", [])
	var grades: Dictionary[Vector2i, int] = area_grades(zone_id, depth, grid, rooms)
	return props(zone_id, depth, floor_cells(grid), keep, stream_seed(world_seed, zone_id, depth, on_day), grades)


## All walkable cells of a moon hub deck (MOON_GRID_SIZE), in reading order.
static func moon_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in MOON_GRID_SIZE.y:
		for x: int in MOON_GRID_SIZE.x:
			out.append(Vector2i(x, y))
	return out


## The cells of MOON_GRID_SIZE wholly on the Belt's smaller deck, in reading order.
static func belt_cells() -> Array[Vector2i]:
	return moon_cells().filter(func(cell: Vector2i) -> bool:
		var middle: Vector2 = _moon_cell_middle(cell).abs()
		return maxf(middle.x, middle.y) + CELL_M * 0.5 <= BELT_HALF_M)


## The world (x, z) of the middle of a moon grid cell.
static func _moon_cell_middle(cell: Vector2i) -> Vector2:
	return (Vector2(cell) - Vector2(MOON_GRID_SIZE - Vector2i.ONE) * 0.5) * CELL_M


## The Belt deck's cells no prop may sit on: every site, the way in, the walks from the dock to the
## sites, the dock, the hab, the camp, the crater pits and what BeltHub already dresses the deck with.
static func belt_keep_clear(world_seed: int) -> Dictionary[Vector2i, bool]:
	var clear: Dictionary[Vector2i, bool] = {}
	var cells: Array[Vector2i] = belt_cells()
	var from := Vector2(BeltHub.DOCK_ARRIVE_AT.x, BeltHub.DOCK_ARRIVE_AT.z)
	_add_belt_circle(clear, cells, from, BELT_SITE_CLEAR_M)
	var out_at: Vector3 = BeltHub.BELT_SPOTS["Hatch"] + PhobosHub.HATCH_ARRIVE_OFFSET
	_add_belt_circle(clear, cells, Vector2(out_at.x, out_at.z), BELT_SITE_CLEAR_M)
	var spots: Array = BeltHub.BELT_SPOTS.values()
	spots.append_array([Camp.position(BeltDepth.ZONE), BeltHub.RACK_AT])
	for spot: Vector3 in spots:
		var at := Vector2(spot.x, spot.z)
		_add_belt_circle(clear, cells, at, BELT_SITE_CLEAR_M)
		for step: int in ceili(from.distance_to(at)) + 1:
			_add_belt_circle(clear, cells, from.move_toward(at, float(step)), BELT_WALK_CLEAR_M)
	var dock: Vector3 = BeltHub.BELT_SPOTS["Dock"]
	_add_belt_circle(clear, cells, Vector2(dock.x, dock.z), BELT_DOCK_CLEAR_M)
	_add_belt_circle(clear, cells, Vector2(FalseWeight.TABLE.x, FalseWeight.TABLE.z), FalseWeight.REACH)
	_add_belt_circle(clear, cells, Vector2(15.25, 4.75), 2.6)
	_add_belt_circle(clear, cells, Vector2(KettleRoom.MIDDLE.x, KettleRoom.MIDDLE.z), KettleRoom.CLEAR_M)
	_add_belt_circle(clear, cells, Vector2(BeltHub.HAB_AT.x, BeltHub.HAB_AT.z), BELT_HAB_CLEAR_M)
	_add_belt_circle(clear, cells, Vector2(BeltHub.CAT_AT.x, BeltHub.CAT_AT.z), BELT_CAT_CLEAR_M)
	var pits: Array[Vector3] = MoonPlans.craters(BeltDepth.ZONE, world_seed)
	for pit: Vector3 in pits:
		_add_belt_circle(clear, cells, Vector2(pit.x, pit.y), pit.z + MoonPlans.RIM_REACH_M)
	for prop: Array in BeltHub.DRESS_PROPS:
		_add_belt_circle(clear, cells, Vector2(float(prop[1]), float(prop[2])), BELT_PROP_CLEAR_M)
	for rock: Dictionary in BeltHub.deck_rocks(pits):
		_add_belt_circle(clear, cells, Vector2(rock["at"].x, rock["at"].z), float(rock["wide"]) * 0.5)
	return clear


## Marks those of `cells` any part of which is within `radius_m` of `center`. A prop's footprint stays inside its own
## cell, so none ends up nearer than that.
static func _add_belt_circle(into: Dictionary[Vector2i, bool], cells: Array[Vector2i], center: Vector2, radius_m: float) -> void:
	for cell: Vector2i in cells:
		var gap: Vector2 = ((center - _moon_cell_middle(cell)).abs() - Vector2.ONE * CELL_M * 0.5).max(Vector2.ZERO)
		if gap.length() <= radius_m:
			into[cell] = true


## Converts a world (x, z) position on a moon hub deck to its cell in MOON_GRID_SIZE.
static func moon_cell_of(pos: Vector3) -> Vector2i:
	return Vector2i(
		roundi(pos.x / CELL_M + (MOON_GRID_SIZE.x - 1) * 0.5),
		roundi(pos.z / CELL_M + (MOON_GRID_SIZE.y - 1) * 0.5)
	)


static func _add_moon_circle(into: Array[Vector2i], center: Vector2, radius_m: float) -> void:
	for y: int in MOON_GRID_SIZE.y:
		for x: int in MOON_GRID_SIZE.x:
			var wx: float = (float(x) - (MOON_GRID_SIZE.x - 1) * 0.5) * CELL_M
			var wz: float = (float(y) - (MOON_GRID_SIZE.y - 1) * 0.5) * CELL_M
			if Vector2(wx - center.x, wz - center.y).length() <= radius_m + CELL_M * 0.7071:
				into.append(Vector2i(x, y))


## The world place (x, z) of the middle of a depth-grid cell.
static func _cell_centre(cell: Vector2i) -> Vector3:
	return Vector3((float(cell.x) - (GRID_SIZE.x - 1) * 0.5) * CELL_M, 0.0, (float(cell.y) - (GRID_SIZE.y - 1) * 0.5) * CELL_M)


## Slice 301: the cells of the Polar hub's spires and ice layers for the outline `world_seed` gets
## (PolarDepth.HUB_PLANS), each in its own 3 m cell.
static func polar_hub_decor(world_seed: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var spec: Dictionary = PolarDepth.plan_for(world_seed)
	for entry: Array in spec["spires"]:
		out.append(entry[0])
	for entry: Array in spec["layers"]:
		out.append(entry[0])
	return out


## The cells of the depth grid (GRID_SIZE) whose footprint a circle of `radius_m` reaches.
static func _add_grid_circle(into: Array[Vector2i], center: Vector3, radius_m: float) -> void:
	for y: int in GRID_SIZE.y:
		for x: int in GRID_SIZE.x:
			var wx: float = (float(x) - (GRID_SIZE.x - 1) * 0.5) * CELL_M
			var wz: float = (float(y) - (GRID_SIZE.y - 1) * 0.5) * CELL_M
			if Vector2(wx - center.x, wz - center.z).length() <= radius_m + CELL_M * 0.7071:
				into.append(Vector2i(x, y))


static func _add_moon_rect(into: Array[Vector2i], min_xz: Vector2, max_xz: Vector2) -> void:
	for y: int in MOON_GRID_SIZE.y:
		for x: int in MOON_GRID_SIZE.x:
			var wx: float = (float(x) - (MOON_GRID_SIZE.x - 1) * 0.5) * CELL_M
			var wz: float = (float(y) - (MOON_GRID_SIZE.y - 1) * 0.5) * CELL_M
			if wx >= min_xz.x - CELL_M * 0.5 and wx <= max_xz.x + CELL_M * 0.5 and wz >= min_xz.y - CELL_M * 0.5 and wz <= max_xz.y + CELL_M * 0.5:
				into.append(Vector2i(x, y))


## The scatter keeps this far from a moon deck's crater centre (slice 306: the pits are MoonPlans').
const MOON_CRATER_CLEAR_M: Dictionary[String, float] = { "phobos": 4.5, "deimos": 4.2 }  # [PLACEHOLDER]


## The cells no prop may sit on: the start, the way up, the beacon, the hatch and lift (and
## the cells a rover comes out at beside them), the finds, rockfalls, vents, pools, seals,
## the camp and each hub's fixtures, all with MARGIN round them; and the existing decor and
## slick patches, without one. Water and rock are never floor, so floor_cells leaves them out.
static func zone_keep_clear(zone_id: String, depth: int, layout_data: Dictionary, world_seed: int, day: int) -> Dictionary[Vector2i, bool]:
	if zone_id == BeltDepth.ZONE:
		return belt_keep_clear(world_seed)
	if zone_id == Shuttle.PHOBOS or zone_id == Shuttle.DEIMOS:
		var moon_fixtures: Array[Vector2i] = [moon_cell_of(PhobosHub.ARRIVE_AT)]
		var moon_plain: Array[Vector2i] = []
		# Lander pad, shuttle and landing apron (-14, 1), radius 10.2 m.
		_add_moon_circle(moon_plain, Vector2(-14.0, 1.0), 10.2)
		if zone_id == Shuttle.PHOBOS:
			for spot: Vector3 in PhobosHub.SPOTS.values():
				moon_fixtures.append(moon_cell_of(spot))
			moon_fixtures.append(moon_cell_of(PhobosHub.SPOTS["Hatch"] + PhobosHub.HATCH_ARRIVE_OFFSET))
			moon_fixtures.append(moon_cell_of(PhobosHub.SPOTS["Hatch"] + Vector3(1.85, 0.0, -1.5)))
			_add_moon_rect(moon_plain, Vector2(-12.0, -19.2), Vector2(15.6, -9.0))
			for crater: Vector3 in MoonPlans.craters(zone_id, world_seed):
				_add_moon_circle(moon_plain, Vector2(crater.x, crater.y), MOON_CRATER_CLEAR_M[zone_id])
		else:
			for spot: Vector3 in DeimosHub.DEIMOS_SPOTS.values():
				moon_fixtures.append(moon_cell_of(spot))
			moon_fixtures.append(moon_cell_of(DeimosHub.DEEP_HATCH_AT))
			moon_fixtures.append(moon_cell_of(DeimosHub.DEEP_HATCH_AT + DeimosHub.DEEP_HATCH_ARRIVE_OFFSET))
			_add_moon_circle(moon_plain, Vector2(4.0, -15.0), 7.6)
			var camp_at: Vector3 = Camp.position(Shuttle.DEIMOS)
			moon_fixtures.append(moon_cell_of(camp_at))
			_add_moon_circle(moon_plain, Vector2(camp_at.x, camp_at.z), 3.8)
			for crater: Vector3 in MoonPlans.craters(zone_id, world_seed):
				_add_moon_circle(moon_plain, Vector2(crater.x, crater.y), MOON_CRATER_CLEAR_M[zone_id])
		var moon_out: Dictionary[Vector2i, bool] = with_margin(moon_fixtures, MARGIN)
		for cell: Vector2i in moon_plain:
			moon_out[cell] = true
		return moon_out
	var fixtures: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, BEACON_CELL]
	var plain: Array[Vector2i] = []
	if depth <= 0:
		var hub_hatch: Vector2i = ZoneDepth.hub_hatch_cell_for(zone_id, world_seed)
		fixtures.append(hub_hatch)
		fixtures.append(hub_hatch + Vector2i.DOWN)
		if ZoneDepth.is_lift_depth(ZoneDepth.LIFT_EVERY, zone_id):
			fixtures.append(ZoneDepth.HUB_LIFT_CELL)
			fixtures.append(ZoneDepth.HUB_LIFT_CELL + Vector2i.DOWN)
		if Camp.CELLS.has(zone_id):
			fixtures.append(Camp.CELLS[zone_id])
		if zone_id == ZoneDepth.ZONE:
			for spot: Vector2i in LavaHub.SPOTS.values():
				fixtures.append(spot)
			fixtures.append(LavaHub.RACK_CELL)
			fixtures.append(LavaHub.BOARD_CELL)
			fixtures.append_array(LAVA_POOL_CELLS)
			fixtures.append_array(ElevenHooksQuest.CELLS)
		elif zone_id == AquiferDepth.ZONE:
			fixtures.append(AquiferDepth.CRATE_CELL)
			fixtures.append(AquiferDepth.SIGN_CELL)
			fixtures.append(AquiferDepth.PUMP_HOUSE_CELL)
			plain.append_array(AQUIFER_HUB_DECOR)
		elif zone_id == MineDepth.ZONE:
			fixtures.append(MineDepth.CRATE_CELL)
			fixtures.append(MineDepth.SIGN_CELL)
			fixtures.append(MineDepth.WINCH_CELL)
			plain.append_array(MINE_HUB_DECOR)
		elif zone_id == IceDepth.ZONE:
			fixtures.append(IceDepth.CRATE_CELL)
			fixtures.append(IceDepth.SIGN_CELL)
			fixtures.append(IceDepth.POD_CELL)
			plain.append_array(ICE_HUB_DECOR)
		elif zone_id == PolarDepth.ZONE:
			# The common start cell covers the scene and farm arrival at (-1.5, 0.05, 22.5).
			# The common hatch and its walk-up cell cover arrival from below.
			fixtures.append(PolarDepth.plan_for(world_seed)["sign"])
			fixtures.append(PolarDepth.plan_for(world_seed)["centre"])
			# Every spire (radius <= 0.8 m) and layer (<= 2.6 m wide) fits its own 3 m cell.
			plain.append_array(polar_hub_decor(world_seed))
			# The drift (radius 1.1 m) can reach a neighbour, so it gets a margin.
			var drift_at: Vector3 = _cell_centre(PolarDepth.plan_for(world_seed)["hatch"]) + PolarHub.DRIFT_OFFSET
			fixtures.append(AquiferDepth.cell_in(PolarDepth.hub_grid_for(world_seed), drift_at))
		elif zone_id == VallesDepth.ZONE:
			fixtures.append(VallesDepth.plan_for(world_seed)["sign"])
			# The elevator's door and the step before it (slice 531).
			var door_cell: Vector2i = ElevatorDoor.cell_for(VallesDepth.plan_for(world_seed))
			fixtures.append(door_cell)
			fixtures.append(door_cell + Vector2i.DOWN)
			# The hub decor (VallesHub._build_hub_decor): talus along both wall feet, the core
			# rack by the sign and the post pair at the hatch.
			var valles_plan: Dictionary = VallesDepth.plan_for(world_seed)
			for spot: Array in VallesHub.talus_spots(valles_plan):
				var spot_at: Vector3 = spot[0]
				_add_grid_circle(plain, spot_at, float(spot[1]) * 0.5)
			var valles_sign: Vector3 = _cell_centre(valles_plan["sign"])
			_add_grid_circle(plain, Vector3(valles_sign.x + 3.0, 0.0, valles_sign.z), 1.5)
			var valles_hatch: Vector3 = _cell_centre(valles_plan["hatch"])
			_add_grid_circle(plain, Vector3(valles_hatch.x, 0.0, valles_hatch.z - 1.6), 2.5)
			_add_grid_circle(plain, _cell_centre(valles_plan["picnic"]), PicnicSpot.CLEAR_M)
		elif zone_id == OlympusDepth.ZONE:
			fixtures.append(OlympusDepth.plan_for(world_seed)["sign"])
			fixtures.append(OlympusDepth.plan_for(world_seed)["skylight"])
			for entry: Array in OlympusDepth.plan_for(world_seed)["blocks"]:
				var block_cell: Vector2i = entry[0]
				var block_size: Vector3 = entry[1]
				fixtures.append(block_cell)
				_add_grid_circle(plain, Vector3((block_cell.x - (GRID_SIZE.x - 1) * 0.5) * CELL_M, 0.0, (block_cell.y - (GRID_SIZE.y - 1) * 0.5) * CELL_M), maxf(block_size.x, block_size.z) * 0.5)
	else:
		var start: Variant = layout_data.get("start")
		if start is Vector2i:
			fixtures.append(start)
		if _has_way_down(zone_id, depth):
			fixtures.append(ZoneDepth.HATCH_CELL)
			fixtures.append(ZoneDepth.HATCH_CELL + Vector2i.DOWN)
		if ZoneDepth.is_lift_depth(depth, zone_id):
			fixtures.append(ZoneDepth.LIFT_CELL)
			fixtures.append(ZoneDepth.LIFT_CELL + Vector2i.DOWN)
		_add_cells(fixtures, layout_data.get("finds", []))
		_add_cells(fixtures, layout_data.get("rockfalls", []))
		_add_cells(fixtures, layout_data.get("seals", []))
		for pool: Variant in layout_data.get("pools", []):
			if pool is Dictionary and (pool as Dictionary).get("rect") is Rect2i:
				var rect: Rect2i = (pool as Dictionary)["rect"]
				for y: int in range(rect.position.y, rect.end.y):
					for x: int in range(rect.position.x, rect.end.x):
						fixtures.append(Vector2i(x, y))
		if zone_id == ZoneDepth.ZONE:
			var skylight: Vector2i = LavaSkylight.cell(layout_data, world_seed, zone_id, depth, day)
			if skylight != LavaSkylight.NO_CELL:
				fixtures.append(skylight)
			_add_cells(fixtures, ZoneHazards.vents_for(world_seed, zone_id, depth, day))
			var fall: Variant = layout_data.get("fall", {})
			if fall is Dictionary and not (fall as Dictionary).is_empty():
				var beside: Variant = (fall as Dictionary).get("beside")
				if beside is Vector2i:
					fixtures.append(beside)
				for blocked: Variant in (fall as Dictionary).get("cells", []):
					if blocked is Vector2i:
						fixtures.append(blocked)
		elif zone_id == AquiferDepth.ZONE:
			var shore: Dictionary = AquiferPlans.plan_of(layout_data)
			if shore.is_empty():
				plain.append_array(AQUIFER_DEPTH_DECOR)
			else:
				plain.append_array(AQUIFER_DEPTH_DECOR.slice(0, AQUIFER_LANDING_DECOR))
				plain.append_array(AquiferPlans.decor_cells(shore))
		elif zone_id == MineDepth.ZONE:
			var plan: Dictionary = MinePlans.plan_of(layout_data)
			if plan.is_empty():
				plain.append_array(MINE_DEPTH_DECOR)
			else:
				plain.append_array(MinePlans.decor_cells(plan))
				plain.append(Vector2i(14, 15))  # the landing's stencil sign
		elif zone_id == IceDepth.ZONE:
			plain.append_array(IceSlick.slick_cells(world_seed, depth, day))
			plain.append_array(ICE_DEPTH_DECOR)
		elif zone_id == PolarDepth.ZONE:
			for room: Rect2i in layout_data.get("rooms", []):
				plain.append(room.position)
			fixtures.append(PolarHub.DEPTH_DRIFT_CELL)
		elif zone_id == OlympusDepth.ZONE:
			var sky: Variant = layout_data.get("skylight")
			if sky is Vector2i:
				fixtures.append(sky)
	var out: Dictionary[Vector2i, bool] = with_margin(fixtures, MARGIN)
	for cell: Vector2i in plain:
		out[cell] = true
	out.merge(keep_ring(zone_id, depth, layout_data, world_seed))
	return out


## Slice 286: the cells round the lift, hatch (WAY DOWN), comms tower (beacon) and landing pad that
## no scatter or dressing goes on, RING_HUB cells out in a hub and RING_DEPTH in a depth. Empty for
## the moon hubs and the Belt's, which have their own fixtures.
static func keep_ring(zone_id: String, depth: int, layout_data: Dictionary = {}, world_seed: Variant = null) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	if zone_id == Shuttle.PHOBOS or zone_id == Shuttle.DEIMOS or zone_id == BeltDepth.ZONE:
		return out
	var anchors: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, BEACON_CELL]
	if depth <= 0:
		anchors.append(ZoneDepth.hub_hatch_cell_for(zone_id, GameState.world_seed if world_seed == null else int(world_seed)))
		if ZoneDepth.is_lift_depth(ZoneDepth.LIFT_EVERY, zone_id):
			anchors.append(ZoneDepth.HUB_LIFT_CELL)
		if Camp.CELLS.has(zone_id):
			anchors.append(Camp.CELLS[zone_id])
	else:
		var start: Variant = layout_data.get("start")
		if start is Vector2i:
			anchors.append(start)
		if _has_way_down(zone_id, depth):
			anchors.append(ZoneDepth.HATCH_CELL)
		if ZoneDepth.is_lift_depth(depth, zone_id):
			anchors.append(ZoneDepth.LIFT_CELL)
	return with_margin(anchors, RING_HUB if depth <= 0 and not zone_id in SMALL_HUBS else RING_DEPTH)


## The "cell" of each entry of `entries` (finds, rockfalls, seals, vents).
static func _add_cells(into: Array[Vector2i], entries: Variant) -> void:
	if not entries is Array:
		return
	for entry: Variant in entries:
		if entry is Dictionary and (entry as Dictionary).get("cell") is Vector2i:
			into.append((entry as Dictionary)["cell"])


static func _has_way_down(zone_id: String, depth: int) -> bool:
	if zone_id == IceDepth.ZONE:
		return IceDepth.has_way_down(depth)
	return depth >= 0 and depth < ZoneDepth.max_depth_of(zone_id)


## The zone's layout for (seed, depth, day) with nothing drained or shored: the same cells
## the scene's layout has (state only flags pools and rockfalls, which are kept clear).
static func _plain_layout(zone_id: String, depth: int, world_seed: int, day: int) -> Dictionary:
	if zone_id == ZoneDepth.ZONE:
		return ZoneDepth.layout(world_seed, zone_id, depth, day)
	if zone_id == AquiferDepth.ZONE:
		return AquiferDepth.layout(world_seed, depth, day)
	if zone_id == MineDepth.ZONE:
		return MineDepth.layout(world_seed, depth, day)
	if zone_id == IceDepth.ZONE:
		return IceDepth.layout(world_seed, depth, day)
	if zone_id == VallesDepth.ZONE:
		return VallesDepth.layout(world_seed, depth, day)
	if zone_id == OlympusDepth.ZONE:
		return OlympusDepth.layout(world_seed, depth, day)
	if zone_id == PolarDepth.ZONE:
		return PolarDepth.layout(world_seed, depth, day)
	return {}


# --- Drawing (generic) -------------------------------------------------------------

## Where a prop stands on a grid of `grid_size` cells of `cell_m` metres (as TunnelRock.at_in).
static func world_position(prop: Dictionary, grid_size: Vector2i = GRID_SIZE, cell_m: float = CELL_M) -> Vector3:
	var at: Vector2 = prop["at"]
	return Vector3((at.x - (grid_size.x - 1) * 0.5) * cell_m, 0.0, (at.y - (grid_size.y - 1) * 0.5) * cell_m)


## The prop's transform, standing on the floor (y 0); a pipe lies on its side.
static func transform_of(prop: Dictionary, grid_size: Vector2i = GRID_SIZE, cell_m: float = CELL_M) -> Transform3D:
	var recipe: Array = RECIPES[prop["kind"]]
	var size: Vector3i = recipe[1]
	var scale_m: float = float(prop["scale_parts"]) / PARTS
	var turned := Basis(Vector3.UP, float(prop["yaw"]))
	if int(recipe[0]) == Shape.PIPE:
		turned = turned * Basis(Vector3.BACK, PI * 0.5)
	turned = turned.scaled(Vector3.ONE * scale_m)
	var lift_m: float = float(size.y) / PARTS * scale_m * 0.5
	return Transform3D(turned, world_position(prop, grid_size, cell_m) + Vector3.UP * lift_m)


static func build_scatter(parent: Node, list: Array[Dictionary], grid_size: Vector2i = GRID_SIZE, cell_m: float = CELL_M, place: String = "") -> Node3D:
	var root := Node3D.new()
	root.name = "ZoneScatter"
	var by_kind: Dictionary[StringName, Array] = {}
	for prop: Dictionary in list:
		var kind: StringName = prop["kind"]
		if RECIPES.has(kind):
			by_kind.get_or_add(kind, []).append(prop)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = TunnelLook.MATTE_ROUGHNESS
	for kind: StringName in RECIPES:
		if by_kind.has(kind):
			root.add_child(_drawing(kind, by_kind[kind], grid_size, cell_m, material, place))
	if parent != null:
		parent.add_child(root)
	return root


static func _drawing(kind: StringName, list: Array, grid_size: Vector2i, cell_m: float, material: Material, place: String = "") -> MultiMeshInstance3D:
	var recipe: Array = RECIPES[kind]
	var tint: Color = recipe[2]
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	var model: Mesh = _model_mesh(kind, recipe[3]) if recipe.size() > 3 else null
	var fit := Transform3D.IDENTITY
	var hub := place == Shuttle.PHOBOS or place == Shuttle.DEIMOS
	if hub:
		fit = model_fit(kind)
		model = HubRocks.scatter(place, kind, Vector3(recipe[1]) / PARTS, model, fit)
		multi.mesh = model
	elif model == null and kind in VOXEL_KINDS:
		model = voxel_mesh(kind)
		multi.mesh = model
	elif model == null:
		multi.mesh = _mesh(recipe, material)
	else:
		multi.mesh = model
		fit = model_fit(kind)
	var placed: Array[Transform3D] = []
	multi.instance_count = list.size()
	for i: int in list.size():
		var pose := transform_of(list[i], grid_size, cell_m) * fit
		multi.set_instance_transform(i, pose)
		if hub:
			placed.append(pose)
		multi.set_instance_color(i, tint if model == null else Color.WHITE)
	var drawing := MultiMeshInstance3D.new()
	drawing.name = kind
	drawing.multimesh = multi
	if hub:
		# Headless MultiMeshes do not retain the transforms for readback.
		drawing.set_meta(ZoneTrail.PLACED_META, placed)
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return drawing


## The stones of a VOXEL_KINDS kind: its recipe box exactly, centred on the origin (as the box was).
static func voxel_mesh(kind: StringName) -> Mesh:
	if not _voxel_meshes.has(kind):
		var recipe: Array = RECIPES[kind]
		var canyon: bool = kind == &"talus" or kind == &"fallen_layer"
		_voxel_meshes[kind] = CaveRocks.scatter(kind, Vector3(recipe[1]) / PARTS, VallesLook.TALUS_TONES if canyon else OlympusLook.STONE_TONES,
			VallesLook.TALUS_DUST if canyon else OlympusLook.BLOCK_DUST)
	return _voxel_meshes[kind]


## The transform that centres a model kind's mesh on its origin and scales it to the recipe box
## (identity if the kind has no loaded model).
static func model_fit(kind: StringName) -> Transform3D:
	var recipe: Array = RECIPES[kind]
	var model: Mesh = _model_mesh(kind, recipe[3]) if recipe.size() > 3 else null
	if model == null:
		return Transform3D.IDENTITY
	var bounds: AABB = _model_offsets[kind] * model.get_aabb()
	var scale_to_size: Vector3 = Vector3(recipe[1]) / PARTS / bounds.size
	return Transform3D(Basis.from_scale(scale_to_size), -bounds.get_center() * scale_to_size) * _model_offsets[kind]


static func _model_mesh(kind: StringName, path: String) -> Mesh:
	path = CuteLook.model_path(path)
	# Toggling the cute look must not reuse the other look's mesh.
	if _model_meshes.has(kind) and _model_sources.get(kind, path) != path:
		_model_meshes.erase(kind)
		_model_offsets.erase(kind)
	if not _model_meshes.has(kind):
		_model_sources[kind] = path
		var mesh: Mesh
		var offset := Transform3D.IDENTITY
		if ResourceLoader.exists(path, "PackedScene"):
			var model := load(path) as PackedScene
			if model != null:
				var scene: Node = model.instantiate()
				if scene != null:
					for instance: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
						if instance.mesh != null:
							var size: Vector3 = instance.mesh.get_aabb().size
							if size.x > 0.0 and size.y > 0.0 and size.z > 0.0:
								mesh = instance.mesh
								offset = _offset_in(instance, scene)
								break
					scene.free()
		_model_meshes[kind] = mesh
		_model_offsets[kind] = offset
	return _model_meshes[kind]


## `node`'s transform relative to `root` (the scene is not in a tree, so walk the parents).
static func _offset_in(node: Node3D, root: Node) -> Transform3D:
	var offset: Transform3D = node.transform
	var parent := node.get_parent() as Node3D
	while parent != null and parent != root:
		offset = parent.transform * offset
		parent = parent.get_parent() as Node3D
	return offset


static func _mesh(recipe: Array, material: Material) -> Mesh:
	var size: Vector3 = Vector3(recipe[1]) / PARTS
	var mesh: PrimitiveMesh
	match int(recipe[0]):
		Shape.PRISM:
			var prism := PrismMesh.new()
			prism.size = size
			mesh = prism
		Shape.CYLINDER:
			var cylinder := CylinderMesh.new()
			cylinder.radial_segments = 6
			cylinder.rings = 0
			cylinder.top_radius = size.x * 0.3
			cylinder.bottom_radius = size.x * 0.5
			cylinder.height = size.y
			mesh = cylinder
		Shape.PIPE:
			var pipe := CylinderMesh.new()
			pipe.radial_segments = 6
			pipe.rings = 0
			pipe.top_radius = size.y * 0.5
			pipe.bottom_radius = size.y * 0.5
			pipe.height = size.x
			mesh = pipe
		_:
			var box := BoxMesh.new()
			box.size = size
			mesh = box
	mesh.material = material
	return mesh
