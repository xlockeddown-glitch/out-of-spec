class_name HillDressing
extends Node3D
## Plants and rocks on the hills, the same on every PC. Only to look at, but a
## rock stops rovers and the uplink, as a boulder does [ASSUMPTION].

enum Plant { SHRUB, POPPY }
enum Rock { BUTTE, BASALT, ARCH, OUTCROP, DECK, BLUFF, SHELF, ENDCAP }

## The world's and the uplink's, as a boulder's.
const ROCK_LAYERS: int = 5
const ROCK_MODELS: Dictionary[Rock, String] = {
	Rock.BUTTE: "res://assets/voxels/mesa_butte_stack.glb",
	Rock.BASALT: "res://assets/voxels/basalt_column_cluster.glb",
	Rock.ARCH: "res://assets/voxels/mesa_arch_span.glb",
	Rock.OUTCROP: "res://assets/voxels/rim_inner_corner.glb",
	Rock.DECK: "res://assets/voxels/terrace_mid_deck.glb",
	Rock.BLUFF: "res://assets/voxels/terrace_upper_bluff.glb",
	Rock.SHELF: "res://assets/voxels/rim_overhang_shelf.glb",
	Rock.ENDCAP: "res://assets/voxels/retaining_wall_endcap.glb",
}
const ROCK_VOXEL_M: float = 0.2
## The season's tint over a rock [PLACEHOLDER]: spring none, summer moss, autumn rain-dark, winter snow.
const SEASON_TINT: Dictionary[StringName, Color] = {
	&"summer": Color(0.30, 0.55, 0.30, 0.22),
	&"autumn": Color(0.20, 0.17, 0.22, 0.25),
	&"winter": Color(0.92, 0.95, 1.0, 0.45),
}
const DRIFT_TINT := Color(0.75, 0.45, 0.25, 0.30) # [PLACEHOLDER] Dust-drift overrun.
## The arch is drawn larger than its pack size, and its box with it [PLACEHOLDER].
const ROCK_SCALE: Dictionary[Rock, float] = {Rock.ARCH: 1.25}
## A whole box, so nobody drives into the arch, which is too small for a rover.
const ROCK_SIZE_M: Dictionary[Rock, Vector3] = {
	Rock.BUTTE: Vector3(2.4, 2.8, 2.4),
	Rock.BASALT: Vector3(2.0, 2.8, 2.0),
	Rock.ARCH: Vector3(3.5, 3.0, 2.5),
	Rock.OUTCROP: Vector3(2.0, 2.0, 2.0),
	Rock.DECK: Vector3(2.0, 1.4, 2.0),
	Rock.BLUFF: Vector3(2.0, 2.8, 2.0),
	Rock.SHELF: Vector3(2.0, 2.0, 2.0),
	Rock.ENDCAP: Vector3(1.2, 1.8, 2.0),
}
## The arch is wider than deep, and the outcrop's steps face the camera; the others
## can stand any way.
const ROCK_QUARTER_TURNS: Dictionary[Rock, int] = {Rock.ARCH: 0, Rock.OUTCROP: 1}
## Where the rocks stand, in meters, each at the middle of a cell: on high ground,
## far enough apart to drive between (a row of terrace pieces counts as one), and off every line from the farm or the road
## to the relay [PLACEHOLDER].
const ROCKS: Dictionary[Vector2i, Rock] = {
	Vector2i(49, 45): Rock.BUTTE, Vector2i(45, -47): Rock.BUTTE, Vector2i(-47, 49): Rock.BUTTE,
	Vector2i(41, 51): Rock.BASALT, Vector2i(53, 55): Rock.BASALT, Vector2i(53, -41): Rock.BASALT,
	Vector2i(-39, 43): Rock.BASALT, Vector2i(3, 65): Rock.BASALT,
	Vector2i(-65, 15): Rock.BASALT, Vector2i(15, -65): Rock.BASALT,
	Vector2i(63, 3): Rock.ARCH,
	Vector2i(57, 41): Rock.OUTCROP, Vector2i(39, -51): Rock.OUTCROP, Vector2i(-53, 55): Rock.OUTCROP,
	Vector2i(47, 61): Rock.BLUFF, Vector2i(49, 61): Rock.DECK, Vector2i(51, 61): Rock.ENDCAP,
	Vector2i(63, 47): Rock.SHELF, Vector2i(63, 49): Rock.DECK,
	Vector2i(45, -33): Rock.SHELF, Vector2i(47, -33): Rock.DECK, Vector2i(49, -33): Rock.ENDCAP,
	Vector2i(-31, 47): Rock.BLUFF, Vector2i(-31, 49): Rock.DECK, Vector2i(-31, 51): Rock.ENDCAP,
	# A row at the plateau's east edge, where the rim is 1.6 m to 1.9 m high [PLACEHOLDER].
	Vector2i(77, 45): Rock.ENDCAP, Vector2i(77, 47): Rock.DECK, Vector2i(77, 49): Rock.SHELF,
}
## The terrace pieces stand in short rows with their backs to a hillside (or, for the
## row at the plateau's east edge, to the edge), stepped ends at one end, and face
## downhill or inland: +X is 3, +Z is 2, -X is 1, -Z is 0 [ASSUMPTION].
const ROCK_TURNS: Dictionary[Vector2i, int] = {
	Vector2i(47, 61): 2, Vector2i(49, 61): 2, Vector2i(51, 61): 3,
	Vector2i(63, 47): 3, Vector2i(63, 49): 3,
	Vector2i(45, -33): 2, Vector2i(47, -33): 2, Vector2i(49, -33): 3,
	Vector2i(-31, 47): 3, Vector2i(-31, 49): 3, Vector2i(-31, 51): 2,
	Vector2i(77, 45): 0, Vector2i(77, 47): 1, Vector2i(77, 49): 1,
}

## Slice 300: per world seed, each free-standing rock (butte, basalt column, outcrop) may
## stand up to 4 m from its base cell, a butte or column may swap kind and take any turn.
## The shifts are the ones that keep every rock rule (height, level ground, edge, wash,
## relay line, buried depth) true for both kinds; flat dx,dz pairs [PLACEHOLDER].
const SHIFTS: Dictionary[Vector2i, Array] = {
	Vector2i(49, 45): [-4,-4,-4,-2,-4,0,-2,-4,-2,-2,-2,0,-2,2,-2,4,0,-4,0,-2,0,0,0,2,0,4,2,-4,2,-2,2,0,2,2,2,4,4,2,4,4],
	Vector2i(45, -47): [-4,2,-4,4,-2,2,-2,4,0,-4,0,-2,0,0,0,2,0,4,2,-4,2,-2,2,0,2,2,2,4,4,-4,4,-2,4,0],
	Vector2i(-47, 49): [-4,-4,-4,-2,-4,0,-2,-4,-2,-2,-2,0,0,-4,0,-2,0,0,0,2,0,4,2,-4,2,-2,2,0,2,2,2,4,4,0,4,2,4,4],
	Vector2i(41, 51): [-4,-4,-4,-2,-4,0,-4,2,-4,4,-2,-4,-2,-2,-2,0,-2,2,-2,4,0,-4,0,-2,0,0,0,2,0,4,2,-4,2,-2,2,0,2,2,2,4,4,0,4,2,4,4],
	Vector2i(53, 55): [-4,-4,-4,-2,-4,0,-2,-4,-2,-2,-2,0,0,-4,0,-2,0,0,2,-4,2,-2,2,0,4,-4,4,-2,4,0,4,2,4,4],
	Vector2i(53, -41): [-4,0,-4,2,-2,-4,-2,-2,-2,0,-2,2,0,-4,0,-2,0,0,0,2,2,-4,2,-2,2,0,2,2,2,4,4,-4,4,-2,4,0,4,2,4,4],
	Vector2i(-39, 43): [-4,-4,-4,-2,-4,0,-2,-4,-2,-2,-2,0,-2,2,-2,4,0,-4,0,-2,0,0,0,2,0,4,2,-4,2,-2,2,0,2,2,2,4,4,-4,4,-2],
	Vector2i(3, 65): [-4,-4,-4,-2,-4,0,-4,2,-4,4,-2,-4,-2,-2,-2,0,-2,2,-2,4,0,-4,0,-2,0,0,0,2,0,4,2,-4,2,-2,2,0,2,2,2,4,4,-4,4,-2,4,0,4,2,4,4],
	Vector2i(-65, 15): [-4,-4,-4,-2,-4,0,-4,2,-4,4,-2,-4,-2,-2,-2,0,-2,2,-2,4,0,-4,0,-2,0,0,0,2,0,4,2,-4,2,-2,2,0,2,2,2,4,4,-4,4,-2,4,0,4,2,4,4],
	Vector2i(15, -65): [-4,-4,-4,-2,-4,0,-4,2,-4,4,-2,-4,-2,-2,-2,0,-2,2,-2,4,0,-4,0,-2,0,0,0,2,0,4,2,-4,2,-2,2,0,2,2,2,4,4,-4,4,-2,4,0,4,2,4,4],
	Vector2i(57, 41): [-4,-4,-4,-2,-2,-4,-2,-2,-2,0,-2,2,-2,4,0,-4,0,-2,0,0,0,2,0,4,2,-4,2,-2,2,0,4,-4,4,-2,4,0],
	Vector2i(39, -51): [-4,-4,-4,-2,-4,0,-4,2,-4,4,-2,-4,-2,-2,-2,0,-2,2,-2,4,0,-4,0,-2,0,0,0,2,0,4,2,-4,2,-2,4,-4,4,-2],
	Vector2i(-53, 55): [-4,-4,-4,-2,-4,0,-4,2,-4,4,-2,-4,-2,-2,-2,0,-2,2,-2,4,0,-4,0,-2,0,0,0,2,0,4,2,0,2,2,2,4,4,0,4,2,4,4],
}
const LAYOUT_SALT: int = 300
## Rocks stand at least this far apart, as the tests demand (two rovers).
const LAYOUT_GAP_M: float = 3.2

## The least ground height a rock may stand on [PLACEHOLDER]. It was 2 m, which kept
## rows off the plateau's rim (1.5 m, up to 1.9 m near the east hill). The hills are
## no steeper for this change.
const ROCK_MIN_HEIGHT_M: float = 1.5
## Cells this near a rock can't be dug [PLACEHOLDER].
const ROCK_MARGIN_M: float = 0.5
## A rover whose middle is this near a rock is inside it, and one this far
## from a rock's corner is clear however it faces.
const ROVER_INSIDE_M: float = 0.7
const ROVER_CLEAR_M: float = 1.5

const PLANT_MODELS: Dictionary[Plant, String] = {
	Plant.SHRUB: "res://assets/voxels/bitterberry_shrub.glb",
	Plant.POPPY: "res://assets/voxels/plateau_poppy.glb",
}
const PLANT_VOXEL_M: float = 0.1
## Half as wide as each plant at full size.
const PLANT_HALF_M: Dictionary[Plant, float] = {Plant.SHRUB: 0.5, Plant.POPPY: 0.4}
const PLANT_SEED: int = 24
## Plants keep this far from level ground, the land's edge and rocks [PLACEHOLDER].
const LEVEL_MARGIN_M: float = 3.0
const EDGE_MARGIN_M: float = 2.0
const ROCK_GAP_M: float = 1.0
## One chance of a shrub in each square this wide, likelier on a slope this steep
## or more than on flatter ground [PLACEHOLDER].
const SHRUB_EVERY_M: int = 5
const SLOPE: float = 0.08
const SHRUB_CHANCE_SLOPE: float = 0.45
const SHRUB_CHANCE_FLAT: float = 0.1
const SHRUB_SCALE := Vector2(0.75, 1.2)
## A second, looser shrub shape mixed in [ASSUMPTION], from Ryan's pack.
const LOOSE_SHRUB_MODEL: String = "res://assets/voxels/mesa_scrub_bush.glb"
const LOOSE_SHRUB_SHARE: float = 0.4
## Width and height factors per shrub; width stays under 1 so half_m holds [PLACEHOLDER].
const SHRUB_WIDTH := Vector2(0.8, 1.0)
const SHRUB_HEIGHT := Vector2(0.85, 1.25)
## Muted green and ochre tints, multiplied onto the model's colors [PLACEHOLDER].
const SHRUB_TINTS: Array[Color] = [
	Color("ffffff"), Color("d9ebc7"), Color("c9dba6"), Color("ecdcab"), Color("e0c48a"), Color("b8cf9a"),
]
## Poppies come in drifts: this many tries, how many each, how far out, and only
## where the ground is this high. At full size the model is 1.1 m tall [PLACEHOLDER].
const DRIFT_TRIES: int = 90
const DRIFT_COUNT := Vector2i(5, 11)
const DRIFT_M: float = 2.2
const DRIFT_ABOVE_M: float = 0.8
const POPPY_SCALE := Vector2(0.4, 0.6)
const POPPY_GAP_M: float = 0.5
## How far a base is below the lowest ground under it.
const SINK_M: float = 0.05
## Plants are drawn by squares this wide.
const CHUNK_M: int = 40

var _rocks: Dictionary[Vector2i, StaticBody3D] = {}
## The plant drawings this node added, so a rebuild frees these and no other child.
var _plant_nodes: Array[Node] = []
## The plants of each drawing.
var _drawn: Dictionary[MultiMesh, Array] = {}
## The base model path of each drawing, so a season can swap it.
var _drawn_path: Dictionary[MultiMesh, String] = {}
var _plant_meshes: Dictionary[String, Mesh] = {}
var _variant_key: String = ""
## No flowers in winter (slice 299): the poppies are not drawn.
var _winter: bool = false
var _seen_day: int = -1
var _seen_seed: int = -1


## One plant: what, where its base is, how big and which way.
class Placed:
	var plant: Plant
	var at: Vector3
	var size: float
	var quarter_turns: int

	func half_m() -> float:
		return PLANT_HALF_M[plant] * size

	## Same spot, same look, from the position alone, so the random stream is not touched.
	func roll(salt: float) -> float:
		return fposmod(sin(at.x * 12.9898 + at.z * 78.233 + salt * 37.719) * 43758.5453, 1.0)

	## Only shrubs vary in shape.
	func is_loose() -> bool:
		return plant == Plant.SHRUB and roll(1.0) < LOOSE_SHRUB_SHARE

	func tint() -> Color:
		if plant != Plant.SHRUB:
			return Color.WHITE
		return SHRUB_TINTS[int(roll(2.0) * SHRUB_TINTS.size())]

	func stretch() -> Vector3:
		if plant != Plant.SHRUB:
			return Vector3.ONE
		var wide: float = lerpf(SHRUB_WIDTH.x, SHRUB_WIDTH.y, roll(3.0))
		return Vector3(wide, lerpf(SHRUB_HEIGHT.x, SHRUB_HEIGHT.y, roll(4.0)), wide)

	func place() -> Transform3D:
		var turned := Basis(Vector3.UP, PI / 2.0 * quarter_turns)
		return Transform3D(turned.scaled(stretch() * size * PLANT_VOXEL_M), at)


## The rocks of a world seed: the base list for seed 0, else each free-standing rock
## shifted, re-kinded and turned from the seed alone, so every PC agrees (slice 300).
## Terrace rows and the arch stay put (they are tied to hills and the wash).
static func rocks(world_seed: int = GameState.world_seed) -> Dictionary[Vector2i, Rock]:
	return _layout(world_seed).rocks


## A free-standing rock's quarter turns for its seed (a terrace piece uses ROCK_TURNS).
static func spin(at: Vector2i, world_seed: int = GameState.world_seed) -> int:
	return _layout(world_seed).spin.get(at, ROCK_QUARTER_TURNS.get(rocks(world_seed).get(at, Rock.BUTTE), 0))


const KEPT_SEEDS: int = 4
static var _layouts: Dictionary[int, Dictionary] = {}


static func _layout(world_seed: int) -> Dictionary:
	_sync_with_biomes()
	if _layouts.has(world_seed):
		return _layouts[world_seed]
	var placed: Dictionary[Vector2i, Rock] = {}
	var spins: Dictionary[Vector2i, int] = {}
	if world_seed == 0:
		placed = ROCKS.duplicate()
		# Seed 0 turns as the old build did: by build index.
		var index: int = 0
		for base: Vector2i in ROCKS:
			if not ROCK_TURNS.has(base) and not ROCK_QUARTER_TURNS.has(ROCKS[base]):
				spins[base] = index
			index += 1
		# Slice 304: the fallback layout keeps off the roads too; a rock that sits on one takes
		# the first of its shifts that clears the roads and the other rocks.
		for base: Vector2i in SHIFTS:
			var kind0: Rock = ROCKS[base]
			if _off_roads(base, kind0):
				continue
			var others: Dictionary[Vector2i, Rock] = placed.duplicate()
			others.erase(base)
			var offsets0: Array = SHIFTS[base]
			for i: int in offsets0.size() / 2:
				var tried0 := Vector2i(base.x + offsets0[i * 2], base.y + offsets0[i * 2 + 1])
				if _off_roads(tried0, kind0) and _fits(tried0, kind0, others):
					placed.erase(base)
					placed[tried0] = kind0
					if spins.has(base):
						spins[tried0] = spins[base]
						spins.erase(base)
					break
	else:
		var free: Array[Vector2i] = []
		for base: Vector2i in ROCKS:
			if SHIFTS.has(base):
				free.append(base)
			else:
				placed[base] = ROCKS[base]
		var waiting: Dictionary[Vector2i, Rock] = {}
		for base: Vector2i in free:
			waiting[base] = ROCKS[base]
		for base: Vector2i in free:
			waiting.erase(base)
			var kind: Rock = ROCKS[base]
			var roll: int = SurfaceScatter.cell_hash(world_seed, base.x, base.y, LAYOUT_SALT) & 0x7fffffff
			if kind != Rock.OUTCROP:
				kind = Rock.BUTTE if (roll >> 3) % 2 == 0 else Rock.BASALT
			var offsets: Array = SHIFTS[base]
			var count: int = offsets.size() / 2
			var at: Vector2i = base
			var found: bool = false
			for i: int in count:
				var pick: int = ((roll >> 8) + i) % count
				var tried := Vector2i(base.x + offsets[pick * 2], base.y + offsets[pick * 2 + 1])
				if _off_roads(tried, kind) and _fits(tried, kind, placed) and _fits(tried, kind, waiting):
					at = tried
					found = true
					break
			if not found:
				kind = ROCKS[base]
			placed[at] = kind
			spins[at] = ROCK_QUARTER_TURNS[kind] if ROCK_QUARTER_TURNS.has(kind) else (roll >> 5) % 4
	# The caches are shared by every caller, so nobody may edit them (slice 304).
	placed.make_read_only()
	spins.make_read_only()
	var result: Dictionary = {"rocks": placed, "spin": spins}
	result.make_read_only()
	if _layouts.size() >= KEPT_SEEDS:
		_layouts.erase(_layouts.keys()[0])
	_layouts[world_seed] = result
	return result


static var _road_cache: Array = []
static var _road_ready: bool = false
static var _plants: Array[Placed] = []
static var _plants_ready: bool = false
static var _plants_seed: int = 0
static var _plants_levels: Dictionary[Vector2i, float] = {}


## Forget the worked-out layouts and road lines, so the next reader works them out again
## (every reader first checks that BiomeData has not been reloaded, as the layouts follow the roads).
static func reset() -> void:
	_layouts.clear()
	_road_cache = []
	_road_ready = false
	_plants_ready = false
	SurfaceScatter._anchor_ready = false # The anchor and the sock and beacon spots follow the biomes too.
	EnvScatter.reset() # The spots, permanents and blocked cells follow the biomes too.
	SurfaceScatter._big_table_ready = false
	BiomeData.ring_mark = RING_MARK


const RING_MARK: int = 1


## Drops the caches when BiomeData has been reloaded since they were built (it forgets its mark).
static func _sync_with_biomes() -> void:
	if BiomeData.ring_mark != RING_MARK:
		reset()


## Every surface road line: the path network's (slice 335). PathNetwork reads the biomes raw,
## as BiomeData.rows() checks the file against the rocks and asking it from here would recurse.
static func _road_lines() -> Array:
	_sync_with_biomes()
	if not _road_ready:
		for line: Array in PathNetwork.lines():
			if line.size() > 1:
				_road_cache.append(line)
		_road_cache.make_read_only()
		_road_ready = true
	return _road_cache


static func _gap_to_road(at: Vector2) -> float:
	return BiomeData._gap_to(at, _road_lines())


## Slices 302 and 303: whether a rock of this kind at `at` stands clear of every surface road, a
## rover's width to spare, whatever the seed and however it turns (the footprint is taken as the
## circle round its longest side, so a turned terrace piece is covered).
static func _off_roads(at: Vector2i, kind: Rock) -> bool:
	# The ore draw skips rock cells. Keep the previously excluded shifts of the
	# two basalt columns so reopening a route cannot reshuffle old pockets.
	if (at.x == 37 and at.y in [53, 55]) or (at.x >= -1 and at.x <= 3 and at.y >= 61 and at.y <= 69):
		return false
	var size: Vector3 = ROCK_SIZE_M[kind]
	var reach: float = maxf(size.x, size.z) * 0.5 * sqrt(2.0) + BiomeData.ROAD_HALF_M + ROCK_GAP_M
	# Off the plazas (slice 335).
	if StationPlazas.near(Vector2(at), maxf(size.x, size.z) * 0.5):
		return false
	return _gap_to_road(Vector2(at)) > reach


## Whether a rock of this kind at `at` keeps the test's gap from all of `others`.
static func _fits(at: Vector2i, kind: Rock, others: Dictionary[Vector2i, Rock]) -> bool:
	var half: Vector2 = Vector2(ROCK_SIZE_M[kind].x, ROCK_SIZE_M[kind].z) / 2.0
	for other: Vector2i in others:
		var other_size: Vector3 = ROCK_SIZE_M[others[other]]
		# A terrace piece turned a quarter swaps its sides.
		var other_half: Vector2 = Vector2(other_size.z, other_size.x) / 2.0 if ROCK_TURNS.get(other, 0) % 2 == 1 else Vector2(other_size.x, other_size.z) / 2.0
		var gap: Vector2 = (Vector2(at) - Vector2(other)).abs() - half - other_half
		if maxf(gap.x, gap.y) < LAYOUT_GAP_M:
			return false
	return true


func _ready() -> void:
	for at: Vector2i in rocks():
		_add_rock(at)
	_add_plants()
	GameState.terrain_changed.connect(_refresh)
	GameState.stone_changed.connect(_refresh)
	GameState.world_seed_changed.connect(_rebuild_on_seed, CONNECT_DEFERRED)
	_refresh()
	_refresh_variants()


## A new world seed means a new ring: the rocks and plants are made again (slice 300).
func _rebuild_on_seed() -> void:
	# Only what this node made: another script may have added children of its own (slice 304).
	var mine: Array[Node] = _plant_nodes.duplicate()
	for body: StaticBody3D in _rocks.values():
		mine.append(body)
	for child: Node in mine:
		if is_instance_valid(child):
			child.queue_free()
			if child.get_parent() == self:
				remove_child(child)
	_plant_nodes.clear()
	_rocks.clear()
	_drawn.clear()
	_drawn_path.clear()
	for at: Vector2i in rocks():
		_add_rock(at)
	_add_plants()
	_refresh()
	_refresh_variants()


## Basalt columns and shrubs wear the season's look (snow, rain, moss, dust). The key comes from
## the seed and the synced day, so every PC agrees and no message is needed (slice 264).
func _process(_delta: float) -> void:
	var day: int = GameClock.get_day_index()
	if day == _seen_day and GameState.world_seed == _seen_seed:
		return
	_seen_day = day
	_seen_seed = GameState.world_seed
	if EnvScatter.state_key(_seen_seed, day) != _variant_key:
		_refresh_variants()


func _apply_season(season: StringName, drift: bool) -> void:
	# A rock keeps one shape all year: the base model, with the season as a tint wash, so it never changes footprint or height and never goes missing (slice 289).
	var tint: Color = SEASON_TINT.get(season, Color(0, 0, 0, 0))
	if drift:
		tint = DRIFT_TINT
	for at: Vector2i in _rocks:
		if rocks().get(at, Rock.ARCH) != Rock.BASALT:
			continue
		for child: Node in _rocks[at].get_children():
			var slot := child as ModelSlot
			if slot == null:
				continue
			if slot.model_path != ROCK_MODELS[Rock.BASALT]:
				slot.swap_model(ROCK_MODELS[Rock.BASALT])
			_tint_rock(slot, tint)


func _refresh_variants() -> void:
	var day: int = GameClock.get_day_index()
	_variant_key = EnvScatter.state_key(GameState.world_seed, day)
	var season: StringName = EnvScatter.season_for_day(day)
	var drift: bool = EnvScatter.drift_active(GameState.world_seed, day)
	_apply_season(season, drift)
	_winter = season == &"winter"
	_refresh()
	for multi: MultiMesh in _drawn:
		var path: String = _drawn_path.get(multi, "")
		if path != "":
			var variant: String = EnvScatter.variant_path(path, season, drift)
			# Always set, so spring goes back to the base model after winter.
			var variant_mesh: Mesh = _mesh_of(variant)
			multi.mesh = variant_mesh if variant_mesh != null else _mesh_of(path)


## Half a rock's size along x and z.
static func rock_half_m(rock: Vector2i, world_seed: int = GameState.world_seed) -> Vector2:
	var size: Vector3 = ROCK_SIZE_M[rocks(world_seed).get(rock, Rock.BUTTE)]
	# A quarter turn swaps the sides.
	return Vector2(size.z, size.x) / 2.0 if ROCK_TURNS.get(rock, 0) % 2 == 1 else Vector2(size.x, size.z) / 2.0


## Whether a cell is under a rock or at its side, so it can't be dug [ASSUMPTION].
static func is_at_rock(cell: Vector2i, world_seed: int = GameState.world_seed) -> bool:
	var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
	return _is_near_rock(middle, ROCK_MARGIN_M + Terrain.CELL_M * 0.5, world_seed)


## `at`, or just clear of a rock if a rover there would be inside it.
static func clear_of_rocks(at: Vector2, world_seed: int = GameState.world_seed) -> Vector2:
	# Out of one rock may be into the next of its row, and one that is moved must
	# end clear of them all.
	for i: int in rocks(world_seed).size():
		var clear: Vector2 = _out_of_rock(at, ROVER_INSIDE_M if i == 0 else ROVER_CLEAR_M - 0.01, world_seed)
		if clear == at:
			break
		at = clear
	return at


static func _out_of_rock(at: Vector2, within_m: float, world_seed: int = GameState.world_seed) -> Vector2:
	for rock: Vector2i in rocks(world_seed):
		if _rover_gap(at, rock, world_seed) < within_m:
			var away: Vector2 = at - Vector2(rock)
			var way: Vector2 = Vector2.RIGHT if away.is_zero_approx() else away.normalized()
			return Vector2(rock) + way * (rock_half_m(rock, world_seed).length() + ROVER_CLEAR_M)
	return at


## The lowest ground under a footprint, so a base there has no corner in the air.
static func lowest_under(at: Vector2, half_m: Vector2, dug: Dictionary[Vector2i, int]) -> float:
	var lowest_m: float = INF
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			lowest_m = minf(lowest_m, Terrain.height(at + Vector2(x, z) * half_m, dug))
	return lowest_m


## Every plant of the natural land. Drawn over the old land only (OLD_HALF_M), so
## every plant stays where it was; the ring outside has none for now.
## Kept for the latest farm. The list is the caller's own; nobody may edit the plants in it.
static func plants(world_seed: int = GameState.world_seed) -> Array[Placed]:
	_sync_with_biomes()
	# A pad's level is the ground a plant stands on, so new pads mean working it out again.
	if not _plants_ready or _plants_seed != world_seed or _plants_levels != Terrain.level_points:
		_plants = _plants_for(world_seed)
		_plants_seed = world_seed
		_plants_levels = Terrain.level_points.duplicate()
		_plants_ready = true
	return _plants.duplicate()


static func _plants_for(world_seed: int, natural_only := false) -> Array[Placed]:
	var rng := RandomNumberGenerator.new()
	rng.seed = PLANT_SEED if world_seed == 0 else SurfaceScatter.cell_hash(world_seed, PLANT_SEED, 0, LAYOUT_SALT)
	var found: Array[Placed] = []
	for x: int in range(-Terrain.OLD_HALF_M, Terrain.OLD_HALF_M, SHRUB_EVERY_M):
		for z: int in range(-Terrain.OLD_HALF_M, Terrain.OLD_HALF_M, SHRUB_EVERY_M):
			var at := Vector2(x + rng.randf() * SHRUB_EVERY_M, z + rng.randf() * SHRUB_EVERY_M)
			var chance: float = SHRUB_CHANCE_SLOPE if _slope(at, natural_only) >= SLOPE else SHRUB_CHANCE_FLAT
			var wanted: bool = rng.randf() < chance
			var shrub: Placed = _placed(rng, Plant.SHRUB, at, SHRUB_SCALE)
			if wanted and _is_free(at, world_seed, natural_only):
				found.append(shrub)
	for i: int in DRIFT_TRIES:
		var middle := Vector2(rng.randf_range(-Terrain.OLD_HALF_M, Terrain.OLD_HALF_M), rng.randf_range(-Terrain.OLD_HALF_M, Terrain.OLD_HALF_M))
		var high: bool = Terrain.height(middle, {}, natural_only) >= DRIFT_ABOVE_M
		var drift: Array[Vector2] = []
		for j: int in rng.randi_range(DRIFT_COUNT.x, DRIFT_COUNT.y):
			var out := Vector2(rng.randf_range(-DRIFT_M, DRIFT_M), rng.randf_range(-DRIFT_M, DRIFT_M))
			var poppy: Placed = _placed(rng, Plant.POPPY, middle + out, POPPY_SCALE)
			var crowded: bool = drift.any(func(other: Vector2) -> bool: return other.distance_to(middle + out) < POPPY_GAP_M)
			if high and not crowded and _is_free(middle + out, world_seed, natural_only):
				drift.append(middle + out)
				found.append(poppy)
	# Filter after the draw to preserve the random sequence and the spacing within each drift.
	var kept: Array[Placed] = []
	for placed: Placed in found:
		var at := Vector2(placed.at.x, placed.at.z)
		var half: Vector2 = Vector2.ONE * placed.half_m()
		if MaybeShed.footprint().grow(placed.half_m()).has_point(at):  # slice 376
			continue
		if ClaimPatch.covers(at, placed.half_m()):  # slice 381
			continue
		if at.distance_to(Fishing.BENCH) < 1.0 + placed.half_m():
			continue
		if RiverPumpSite.covers(at, placed.half_m()):  # slice 389
			continue
		if GroundfallCamp.covers(at, placed.half_m()):  # slice 416
			continue
		if BShiftHatch.covers(at, placed.half_m()):  # slice 420
			continue
		if QuietHouseDoor.covers(at, placed.half_m()):  # slice 422
			continue
		if BurrowEndDoor.covers(at, placed.half_m()):  # slice 510
			continue
		if QuillShip.covers(at, placed.half_m()):  # slice 408
			continue
		if OreFissure.covers(at, placed.half_m()):  # slice 779
			continue
		if BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + placed.half_m():
			continue
		var first: Vector2i = Terrain.cell_at(at - half)
		var last: Vector2i = Terrain.cell_at(at + half)
		var on_road: bool = false
		for x: int in range(first.x, last.x + 1):
			for z: int in range(first.y, last.y + 1):
				if BiomeData.is_road_cell(Vector2i(x, z)):
					on_road = true
		if not on_road and not DrawnPaths.on_dealt_path(at, placed.half_m()):
			kept.append(placed)
	return kept


## Whether a plant stands with this digging. It is gone while any cell under it is
## dug, and back when that is filled [ASSUMPTION].
static func stands(placed: Placed, dug: Dictionary[Vector2i, int]) -> bool:
	var at := Vector2(placed.at.x, placed.at.z)
	var half: Vector2 = Vector2.ONE * placed.half_m()
	var first: Vector2i = Terrain.cell_at(at - half)
	var last: Vector2i = Terrain.cell_at(at + half)
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			if dug.has(Vector2i(x, z)):
				return false
	return true


static func _placed(rng: RandomNumberGenerator, plant: Plant, at: Vector2, sizes: Vector2) -> Placed:
	var placed := Placed.new()
	placed.plant = plant
	placed.size = rng.randf_range(sizes.x, sizes.y)
	placed.quarter_turns = rng.randi_range(0, 3)
	placed.at = Vector3(at.x, lowest_under(at, Vector2.ONE * placed.half_m(), {}) - SINK_M, at.y)
	return placed


## Off level ground, the land's edge and the rocks, with their margins.
static func _is_free(at: Vector2, world_seed: int, natural_only := false) -> bool:
	if maxf(absf(at.x), absf(at.y)) > Terrain.OLD_HALF_M - EDGE_MARGIN_M:
		return false
	# Nothing grows in the wash or its banks [ASSUMPTION].
	if Terrain.wash_out(at) < Terrain.WASH_REACH:
		return false
	var shore_m: float = WestRiver.shore_m(at)
	if shore_m < WestRiver.PLANTS_M or (shore_m < WestRiver.REACH_M and _slope(at, natural_only) > WestRiver.PLANTS_SLOPE):
		return false
	if PuckerLake.barren(at):
		return false
	# Off the plazas (slice 335).
	if StationPlazas.near(at):
		return false
	# Nor where the coffee truck drives (slice 425).
	if CoffeeTruck.on_lane(Terrain.cell_at(at)):
		return false
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			if Terrain.is_level(at + Vector2(x, z) * LEVEL_MARGIN_M):
				return false
	return not _is_near_rock(at, ROCK_GAP_M, world_seed)


static func _slope(at: Vector2, natural_only := false) -> float:
	var rise_x: float = Terrain.height(at + Vector2.RIGHT, {}, natural_only) - Terrain.height(at + Vector2.LEFT, {}, natural_only)
	var rise_z: float = Terrain.height(at + Vector2.DOWN, {}, natural_only) - Terrain.height(at + Vector2.UP, {}, natural_only)
	return Vector2(rise_x, rise_z).length() / 2.0


static func _is_near_rock(at: Vector2, within_m: float, world_seed: int = GameState.world_seed) -> bool:
	for rock: Vector2i in rocks(world_seed):
		if _rock_gap(at, rock, world_seed) < within_m:
			return true
	return false


## How far a point is from a rock's side along x or z, whichever is more.
static func _rock_gap(at: Vector2, rock: Vector2i, world_seed: int) -> float:
	var gap: Vector2 = (at - Vector2(rock)).abs() - rock_half_m(rock, world_seed)
	return maxf(gap.x, gap.y)


## As the crow flies, so a rover resting diagonally at a corner is outside.
static func _rover_gap(at: Vector2, rock: Vector2i, world_seed: int = GameState.world_seed) -> float:
	var gap: Vector2 = (at - Vector2(rock)).abs() - rock_half_m(rock, world_seed)
	return gap.max(Vector2.ZERO).length()


## Lays `tint` over the whole rock (a wash, not only its top); a zero alpha clears it.
static func _tint_rock(slot: Node, tint: Color) -> void:
	for node: Node in slot.find_children("*", "MeshInstance3D", true, false):
		var drawn := node as MeshInstance3D
		if tint.a <= 0.0:
			drawn.material_overlay = null
			continue
		drawn.material_overlay = OccluderFade.overlay_material(tint)


func _add_rock(at: Vector2i) -> void:
	var kind: Rock = rocks()[at]
	var box := BoxShape3D.new()
	var half: Vector2 = rock_half_m(at)
	box.size = Vector3(half.x * 2.0, ROCK_SIZE_M[kind].y, half.y * 2.0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = box.size.y / 2.0
	var model := ModelSlot.new()
	model.model_path = ROCK_MODELS[kind]
	model.fade_when_hiding = true
	model.model_scale = ROCK_VOXEL_M * ROCK_SCALE.get(kind, 1.0)
	model.rotation.y = PI / 2.0 * ROCK_TURNS.get(at, spin(at))
	var body := StaticBody3D.new()
	body.collision_layer = ROCK_LAYERS
	body.collision_mask = 0
	body.add_child(shape)
	body.add_child(model)
	add_child(body)
	_rocks[at] = body


func _add_plants() -> void:
	var groups: Dictionary[Vector3i, Array] = {}
	for placed: Placed in plants():
		var chunk: Vector2i = Vector2i((Vector2(placed.at.x, placed.at.z) / CHUNK_M).floor())
		# y is the plant, plus 2 for the loose shrub.
		var kind: int = placed.plant + (2 if placed.is_loose() else 0)
		groups.get_or_add(Vector3i(chunk.x, kind, chunk.y), []).append(placed)
	for group: Vector3i in groups:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		var base_path: String = LOOSE_SHRUB_MODEL if group.y >= 2 else PLANT_MODELS[group.y]
		multi.mesh = _mesh_of(base_path)
		_drawn_path[multi] = base_path
		multi.instance_count = groups[group].size()
		var drawing := MultiMeshInstance3D.new()
		drawing.multimesh = multi
		add_child(drawing)
		_plant_nodes.append(drawing)
		_drawn[multi] = groups[group]


## One mesh for each model file, shared by every chunk that draws it.
func _mesh_of(path: String) -> Mesh:
	# After the season variant is chosen, so a missing cute variant falls back to the shipped one.
	var file: String = CuteLook.model_path(path)
	if not _plant_meshes.has(file):
		_plant_meshes[file] = _make_mesh(file)
	return _plant_meshes[file]


func _make_mesh(file: String) -> Mesh:
	var model: Node = (load(file) as PackedScene).instantiate()
	var mesh: Mesh = (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate()
	model.free()
	# Instance colors only show on materials that read vertex colors.
	for surface: int in mesh.get_surface_count():
		var own := mesh.surface_get_material(surface) as StandardMaterial3D
		if own == null:
			continue
		var material: StandardMaterial3D = own.duplicate()
		material.vertex_color_use_as_albedo = true
		mesh.surface_set_material(surface, material)
	return mesh


func _refresh() -> void:
	# An older save may have dug under a rock: it sits down with the ground.
	for at: Vector2i in _rocks:
		_rocks[at].position = Vector3(at.x, lowest_under(at, rock_half_m(at), GameState.dug) - SINK_M, at.y)
	# A plant is gone under a stone piece as under digging.
	var gone: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	gone.merge(GameState.stone_pieces)
	for cell: Vector2i in Structures.Lots.cells():
		gone[cell] = 1
	for multi: MultiMesh in _drawn:
		var shown: int = 0
		for placed: Placed in _drawn[multi]:
			if stands(placed, gone) and not (_winter and placed.plant == Plant.POPPY):
				multi.set_instance_transform(shown, placed.place())
				multi.set_instance_color(shown, placed.tint())
				shown += 1
		multi.visible_instance_count = shown
