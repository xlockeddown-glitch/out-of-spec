class_name MapFillNear
extends Node3D
## Cosmetic surface vignettes. All distances and offsets are in metres in the XZ plane.
## Salts 3690–3691 choose site offset and turn, 3693–3699 choose cluster centres,
## 3700–3717 choose plants, scales, turns, lobes and open ground. No gameplay random stream.

const Tidy := preload("res://scripts/world/fill_tidy.gd")
# [PLACEHOLDER] Maximum rise per metre under a prop, and spacing between sites.
const MAX_SLOPE := 0.25
const SITE_SLOPE := 0.22
const CHUNK_M := 64.0
# Three chunks span -80 to +112, including the outlying plazas.
const CHUNK_ORIGIN := Vector2(-80, -80)
const SMALL_KINDS := [&"cute_fill_grass_a", &"cute_fill_grass_b", &"cute_fill_fern",
	&"cute_fill_flower_a", &"cute_fill_flower_b", &"cute_fill_succulent",
	&"cute_fill_pebbles_a", &"cute_fill_pebbles_b", &"cute_fill_bush_a", &"cute_fill_bush_b",
	&"cute_fill_tall_grass", &"cute_fill_flower_mound", &"cute_fill_ground_cover"]
const SITE_GAP := 10.0
const REPEAT_GAP := 22.0
const ROOT := "res://assets/voxels_cute/"
# Full width and depth. Library models are in voxel units, new models in metres.
const SIZE := {
	&"cafe_table": Vector2(1.04, 1.04), &"cafe_stool": Vector2(0.34, 0.34),
	&"picnic_table": Vector2(1.9, 1.6), &"picnic_blanket": Vector2(1.8, 1.5),
	&"parasol": Vector2(1.7, 1.7), &"rover_wreck": Vector2(2.6, 1.9),
	&"rover_wheel": Vector2(0.8, 0.8), &"toolbox": Vector2(0.6, 0.4),
	&"pipe_straight": Vector2(2, 0.6), &"pipe_elbow": Vector2(0.9, 0.9),
	&"pipe_valve": Vector2(1.2, 0.6), &"bench_telescope": Vector2(1.9, 1.2),
	&"wind_spinner": Vector2(0.9, 0.4), &"supply_drop": Vector2(2.4, 2),
	&"camp_stool": Vector2(0.9, 0.6), &"planter": Vector2(1.8, 0.9),
	&"watering_can": Vector2(0.6, 0.35), &"low_fence": Vector2(1.6, 0.15),
	&"bird_bath": Vector2(0.8, 0.8), &"grass_a": Vector2(0.45, 0.45),
	&"grass_b": Vector2(0.6, 0.55), &"flower_a": Vector2(0.4, 0.4),
	&"flower_b": Vector2(0.4, 0.4), &"succulent": Vector2(0.4, 0.4),
	&"pebbles_a": Vector2(0.7, 0.55), &"pebbles_b": Vector2(0.5, 0.4),
	&"fern": Vector2(0.7, 0.7), &"boulder_a": Vector2(25, 20),
	&"boulder_b": Vector2(20, 25),
	&"field_survey_tripod": Vector2(7, 7), &"mesa_scrub_bush": Vector2(10, 10),
	&"shipping_pallet": Vector2(14, 12), &"plateau_poppy": Vector2(8, 8),
	&"shelter": Vector2(2.8, 1.6), &"parcel_cart": Vector2(1.5, 0.9),
	&"hoop_ruin": Vector2(3, 2.1), &"old_dish": Vector2(1.8, 1.6),
	&"old_tank": Vector2(2.2, 1.3), &"flower_cart": Vector2(2, 1.3),
	&"bunting": Vector2(3.2, 0.4), &"basket": Vector2(0.8, 0.7),
	&"pot_tree": Vector2(1.3, 1.3), &"sapling": Vector2(1, 1),
	&"beehive": Vector2(0.8, 0.8), &"seedling_rack": Vector2(1.8, 0.8),
	&"bush_a": Vector2(1.5, 1.3), &"bush_b": Vector2(1.3, 1.1),
	&"tall_grass": Vector2(0.95, 0.95), &"flower_mound": Vector2(1.1, 1),
	&"ground_cover": Vector2(1.8, 1.5),
}
## [PLACEHOLDER] Metres of clear ground between the rims of separate clumps.
const CLEAR_GAP := 5.0
const LIBRARY := [&"boulder_a", &"boulder_b", &"field_survey_tripod",
	&"mesa_scrub_bush", &"shipping_pallet", &"plateau_poppy"]
## Nearly circular models, which never reach the corners of their square.
const ROUND := [&"pot_tree", &"sapling", &"beehive", &"bush_a", &"bush_b", &"tall_grass", &"flower_mound"]
## Props tall enough to lean past their own base on a slope.
const TALL := [&"wind_spinner", &"parasol", &"field_survey_tripod", &"shelter", &"flower_cart",
	&"bunting", &"pot_tree", &"sapling"]
# [PLACEHOLDER] Anchor, composition, and how far the search may wander (23 m if left out).
# The quiet spots come first, so nothing else takes their ground.
const SITES := [
	[Vector2(6, 32), "cafe"], [Vector2(90, 28), "cafe"], [Vector2(-14, 88), "cafe"],
	# East Post: somewhere to wait for the mail.
	[Vector2(101, 24), "mailstop", 8], [Vector2(96, 41), "mailstop", 9],
	# Old Colony Hab: what its first settlers left outside.
	[Vector2(107, 8), "homestead", 9], [Vector2(88, -2), "homestead", 9],
	[Vector2(88, -1), "relics", 9], [Vector2(104, 18), "relics", 9],
	# The one gap between the dome and the east road that is off every keep-clear area.
	[Vector2(35, 17), "potting", 2], [Vector2(41, 17), "potting", 2], [Vector2(41, 23), "potting", 2],
	# Between the south forks: hives beside a young orchard.
	[Vector2(32, 33), "apiary", 5], [Vector2(0, 50), "orchard", 10], [Vector2(34, 55), "orchard", 8],
	# Market Square: a flower cart and a decorated table.
	[Vector2(-25, 80), "market", 9], [Vector2(-25, 94), "fair", 9], [Vector2(0, 76), "nursery", 8],
	[Vector2(-40, -60), "lab"], [Vector2(6, -43), "workshop"],
	[Vector2(-21, -5), "garden"], [Vector2(-22, 9), "bath"],
	[Vector2(-9, 23), "picnic"], [Vector2(-16, -22), "stars"], [Vector2(0, -21), "pipe"],
	[Vector2(-10, 36), "garden"], [Vector2(-36, 10), "survey"],
	[Vector2(-6, -43), "drop"], [Vector2(-48, -56), "bath"],
	[Vector2(-46, -21), "rocks"], [Vector2(74, 4), "survey"],
	[Vector2(71, 35), "pipe"], [Vector2(80, 54), "rocks"],
	[Vector2(68, 55), "picnic"], [Vector2(-57, -36), "drop"],
	[Vector2(-31, 68), "wreck"], [Vector2(-57, 20), "pipe"],
	[Vector2(-34, 36), "spinner"], [Vector2(-53, 39), "nursery"],
	[Vector2(-56, -6), "wreck"], [Vector2(-28, 22), "apiary"],
	[Vector2(48, 53), "trail"], [Vector2(85, 42), "trail"], [Vector2(55, 24), "orchard"],
]
## Scenes with their own reason to be where they are. Later anchors are fallbacks.
const ONCE := ["mailstop", "homestead", "relics", "potting", "market", "fair"]
const RECIPES := {
	"cafe": [["cafe_table", 0, 0], ["cafe_stool", 0.87, 0], ["cafe_stool", -0.87, 0], ["cafe_stool", 0, 0.87], ["parasol", 0.35, -1.24], ["flower_b", -0.85, -0.83]],
	"trail": [["wind_spinner", 0, 0], ["boulder_b", -1.1, 0.3, 0.3, 0.05], ["fern", 0.65, 0.44], ["pebbles_b", 0.4, -0.6]],
	"mailstop": [["shelter", 0, 0], ["parcel_cart", 2.35, 0.7, -0.35], ["basket", -0.95, 1.4, 0.3], ["flower_mound", -2.1, 0.15]],
	"homestead": [["hoop_ruin", 0, 0], ["planter", 2.45, 0.6, 1.4], ["low_fence", 0.1, -1.5, 0.08], ["watering_can", 0.95, 1.4, -0.5], ["sapling", -2.2, 0.5]],
	"relics": [["old_dish", 0, 0], ["old_tank", 2.25, 0.35, 0.2], ["toolbox", 0.75, 1.4, -0.4], ["bush_b", -1.65, 0.7]],
	"potting": [["seedling_rack", 0, 0, 1.57, 0.9], ["watering_can", 0.1, 1.3, 0.4], ["flower_mound", -0.05, -1.45, 0, 0.8]],
	"nursery": [["seedling_rack", 0, 0], ["pot_tree", -1.75, 0.1], ["sapling", 1.6, -0.3], ["basket", 0.45, 1.05, -0.3]],
	"apiary": [["beehive", 0, 0], ["beehive", 1.2, 0.4, -0.3], ["beehive", -1.15, 0.45, 0.3], ["sapling", -0.2, -1.25], ["flower_mound", 0.15, 1.5]],
	"orchard": [["sapling", 0, 0], ["sapling", 1.9, 0.5, 2], ["sapling", 0.8, -1.65, 4], ["basket", 0.85, 1.2, 0.3], ["tall_grass", -1.05, -0.95]],
	"market": [["flower_cart", 0, 0], ["basket", 1.55, 0.5, 0.2], ["basket", -0.85, 1.15, -0.3, 0.85], ["planter", -1.95, -0.1, 1.4], ["flower_mound", 1.6, -0.7]],
	"fair": [["bunting", 0, -1.3], ["picnic_table", 0, 0.65], ["pot_tree", -2.1, 0.2], ["basket", 1.6, 0.9, 0.3]],
	"lab": [["field_survey_tripod", 0, 0, 0, 0.13], ["bench_telescope", -2.1, 0.2, 0.3], ["toolbox", 1.2, 0.5, -0.4], ["camp_stool", 0.35, -1.35, 2.2], ["flower_b", -0.9, 1.15]],
	"workshop": [["pipe_straight", 0, 0], ["pipe_elbow", 0.2, 1.0, 0.5], ["rover_wheel", -1.75, 0.35, 0.3], ["toolbox", 1.55, 0.45, -0.5], ["shipping_pallet", 1.0, -1.35, 0.2, 0.1]],
	"garden": [["planter", 0, 0], ["low_fence", -0.3, -1.1], ["watering_can", 1.3, 0.55, -0.5], ["flower_a", -1, 0.85]],
	"bath": [["bird_bath", 0, 0], ["mesa_scrub_bush", -1, -0.65, 0, 0.11], ["fern", 0.75, 0.6], ["flower_b", -0.55, 0.85]],
	"picnic": [["picnic_table", 0, 0], ["parasol", -1.85, -0.6], ["picnic_blanket", 1.9, 0.65, -0.23], ["grass_b", -1.15, 1.05]],
	"spinner": [["wind_spinner", 0, 0], ["low_fence", 1, -0.83, 0.24], ["planter", -1.28, 0.35, -1.2], ["flower_b", 0.64, 0.55]],
	"stars": [["bench_telescope", 0, 0], ["camp_stool", 1.55, 0.48, -0.55], ["plateau_poppy", -1.35, -0.5, 0, 0.08], ["grass_b", -1.23, 0.53]],
	"pipe": [["pipe_valve", 0, 0], ["pipe_straight", -1.6, 0], ["pipe_elbow", 1.05, 0], ["fern", 1.08, 0.86], ["grass_a", 0.38, 0.63]],
	"survey": [["field_survey_tripod", 0, 0, 0, 0.13], ["camp_stool", -1.25, 0.4, 0.6], ["basket", 1.08, -0.7, -0.25], ["succulent", 0.7, 0.72]],
	"drop": [["supply_drop", 0, 0], ["shipping_pallet", -2, 0.22, -0.28, 0.1], ["toolbox", 1.55, 0.88, 0.42], ["grass_a", 1.42, -0.9]],
	"rocks": [["boulder_a", 0, 0, 0, 0.097], ["boulder_b", 1.63, 0.83, 1.4, 0.05], ["mesa_scrub_bush", -1.42, 0.87, 0, 0.09], ["flower_b", -0.56, 1.37]],
	"wreck": [["rover_wreck", 0, 0], ["rover_wheel", 1.94, 0.54, 0.3], ["toolbox", -1.38, 1.24, -0.6], ["succulent", 0.75, -1.22]],
}
# [PLACEHOLDER] What one clump is made of: large plants (model, number in a large clump,
# number in a small one), then the little ones gathered along one side of it.
const CLUMPS := {
	"bush": [[["bush_a", 3, 1], ["bush_b", 1, 0], ["tall_grass", 1, 1]], ["fern", "flower_b"]],
	"meadow": [[["flower_mound", 4, 2], ["bush_b", 1, 0], ["tall_grass", 1, 1]], ["flower_b", "flower_a"]],
	"straw": [[["tall_grass", 5, 2], ["bush_b", 1, 1]], ["grass_b", "pebbles_a"]],
	"dry": [[["bush_b", 2, 1], ["tall_grass", 2, 1], ["flower_mound", 1, 0]], ["succulent", "pebbles_b"]],
}

static var _site_slopes: Dictionary[Vector2i, bool] = {}
static var _slopes: Dictionary[Vector2i, bool] = {}
static var _seed: int
static var _ready_grid := false
static var _pieces: Array[Dictionary] = []
static var _blocked: Dictionary[Vector2i, bool] = {}
static var _heroes: Dictionary[Vector2i, bool] = {}
static var _plazas: Array[Vector3] = []
static var _occupied: Dictionary[Vector2i, Array] = {}
static var _beds: Array[Vector3] = []
static var _centres: Array[Vector2] = []
static var _bench: Vector2 = Vector2.INF
static var _bench_radius: float = 1.0
## The replacement star camp is searched for once per layout, found or not.
static var _rescue: Array[Dictionary] = []
static var _laid := false
## What is drawn: the roll after FillTidy has been over it.
static var _tidied: Array[Dictionary] = []
static var rescue_runs: int = 0
static var telescope_checks: int = 0
static var _themes: Array[String] = []

## How much of the ground's own light a plant bed keeps [PLACEHOLDER].
const SOIL := Color(0.80, 0.72, 0.70)
const SOIL_DARK := Color(0.74, 0.66, 0.66)
const MOSS := Color(0.74, 0.86, 0.70)
const MOSS_DARK := Color(0.68, 0.80, 0.66)


## Drop the seed-dependent layout. Road geometry and natural slopes are fixed.
static func reset() -> void:
	_bench = Vector2.INF
	_rescue = []
	_laid = false
	_ready_grid = false
	_pieces = []
	_tidied = []
	_beds.clear()
	_centres.clear()
	_themes.clear()
	_occupied.clear()


## The cells this look has dressed on `world_seed`, or {} when it hasn't been laid out.
static func laid_out(world_seed: int) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	if _ready_grid and world_seed == _seed:
		for piece: Dictionary in _pieces:
			for cell: Vector2i in _cells(piece.at, piece.radius):
				out[cell] = true
	return out


## File lookup is confined to rendering and the asset completeness test.
static func model_path(kind: StringName) -> String:
	return ROOT + String(kind) + ".glb"


static func _index_plazas() -> void:
	for plaza: Dictionary in StationLayout.plazas():
		var at := StationLayout.point(plaza.at)
		_plazas.append(Vector3(at.x, at.y, DrawnPaths.plaza_m(plaza)))


## Distance to the paths, plazas and doorsteps as the cute look draws them (up to 8 m).
static func path_gap(at: Vector2) -> float:
	return -DrawnPaths.dealt_inset(at)


static func _pad(at: Vector2, half: Vector2) -> void:
	SurfaceScatter._mark_box(_blocked, at, half + Vector2.ONE * 2)
	SurfaceScatter._mark_box(_heroes, at, half + Vector2.ONE * 4)


## Use the driving mask, then test the slope locally. The planting mask rejects
## low rolling ground too. Reopen only the farm circle, restoring its real obstacles.
static func _prepare(world_seed: int, scatter: SurfaceScatter = null) -> void:
	if _ready_grid and world_seed == _seed:
		return
	reset()
	_seed = world_seed
	var env := EnvScatter.permanent_props(world_seed)
	_blocked = SurfaceScatter.shared_keep_clear(world_seed, true)
	var props: Dictionary[Vector2i, bool] = SurfaceScatter.lab_quarter_blocked().duplicate()
	# The live scatter already indexed every footprint, including hidden props.
	# Offline layout queries have no sibling and must produce the same mask.
	if scatter != null and scatter._built_seed == world_seed and is_instance_valid(scatter.big):
		for cell: Vector2i in scatter._props_at:
			props[cell] = true
		for cell: Vector2i in scatter.big._props_at:
			props[cell] = true
	else:
		for prop: Dictionary in SurfaceScatter.props(world_seed) + BigScatter.props(world_seed):
			for cell: Vector2i in prop.cells:
				props[cell] = true
	_heroes = BigScatter.lane_cells()
	var farm: Dictionary[Vector2i, bool] = {}
	SurfaceScatter._mark_circle(farm, BiomeData.centre(BiomeData.FARM), BiomeData.reach(BiomeData.FARM))
	for cell: Vector2i in farm:
		if ReferenceBlock.at(world_seed, cell).is_empty():
			_blocked.erase(cell)
	_blocked.merge(props)
	for cell: Vector2i in OrePocket.cells(world_seed):
		_blocked[cell] = true
	_blocked.merge(EnvScatter.reserved_cells(world_seed))
	_blocked.merge(BigScatter.branch_cells())
	SurfaceScatter._mark_biomes(_blocked)
	# Reopening the farm circle opened these too.
	for feet: Dictionary in [FarmYard.landmark_footprints(), MaybeShed.landmark_footprints(),
			ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(),
			GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(),
			QuietHouseDoor.landmark_footprints(), QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints(),
			UmbraCamp.landmark_footprints()]:
		SurfaceScatter._mark_footprints(_blocked, feet)
	for box: Vector4 in BiomeData.first_spots(world_seed):
		SurfaceScatter._mark_box(_blocked, Vector2(box.x, box.y), Vector2(box.z, box.w))
	for id: StringName in FarmBoulders.ROCKS:
		var rock := FarmBoulders.position_of(id, world_seed)
		SurfaceScatter._mark_box(_blocked, rock, FarmBoulders.half_size(id))
	for entry: Dictionary in ExitSignposts.signs():
		SurfaceScatter._mark_circle(_blocked, entry.at, 1.5)
	for at: Vector2 in PathNetwork.entrances():
		SurfaceScatter._mark_circle(_blocked, at, 4.0)
	for door: Vector3 in BigScatter.surface_ways_in():
		SurfaceScatter._mark_circle(_blocked, Vector2(door.x, door.z), 4.0)
	for at: Vector2 in RoadLamps._pads():
		_pad(at, Vector2.ONE * BiomeData.PAD_HALF_M)
	SurfaceScatter._mark_circle(_blocked, FirstDome.DOOR, 4.0)
	for id: String in ["bram_bay", "notice_board", "tunnel_exit", "shuttle_terminal", "satellite_relay"]:
		SurfaceScatter._mark_circle(_blocked, PathNetwork.node_at(id), 4.0)
	for plaza: Dictionary in StationLayout.plazas():
		SurfaceScatter._mark_circle(_blocked, StationLayout.point(plaza.at), StationLayout.plaza_radius(plaza) + 1)
	_pad(FirstDome.CENTER, Vector2.ONE * (FirstDome.R + 0.5))
	_pad(Vector2(13.5, 14.5), Vector2(3.5, 3))
	_pad(Vector2(16.5, -2), Vector2(4, 3.5))
	_pad(Vector2(1.5, 17.5), Vector2.ONE * 3.5)
	# The cute look draws its posts beside the drawn path, away from the rules' own spots.
	for entry: Dictionary in ExitSignposts.signs():
		SurfaceScatter._mark_circle(_blocked, DrawnPosts.exit_sign(entry), 1.5)
	for plaza: Dictionary in StationLayout.plazas():
		SurfaceScatter._mark_circle(_blocked, DrawnPosts.plaza_sign(plaza), 1.5)
		for at: Vector2 in DrawnPosts.plaza_lamps(plaza):
			SurfaceScatter._mark_circle(_blocked, at, 1.0)
	for lamp_id: StringName in RoadLamps.lamp_ids():
		for at: Vector2 in RoadLamps.spots(lamp_id) + DrawnPosts.lamps(lamp_id):
			SurfaceScatter._mark_circle(_blocked, at, 1.0)
	# Summer covers the spring tracks too. Include drift and winter variants.
	for season: StringName in [&"summer", &"winter"]:
		env.append_array(EnvScatter._seasonal_for(world_seed, season, season == &"summer"))
	for prop: Dictionary in env:
		SurfaceScatter._mark_circle(_blocked, prop.at, 1.6 * float(prop.scale))
	_ready_grid = true
	if _plazas.is_empty():
		_index_plazas()


static func _region(at: Vector2, radius: float) -> bool:
	for id: StringName in [&"basalt_ridge", &"frost_flats"]:
		if at.distance_to(BiomeData.centre(id)) <= BiomeData.reach(id) + radius:
			return false
	if at.length() + radius <= 80 or at.distance_to(BiomeData.centre(&"badlands")) + radius <= BiomeData.reach(&"badlands"):
		return true
	for plaza: Vector3 in _plazas:
		if at.distance_to(Vector2(plaza.x, plaza.y)) + radius <= 22:
			return true
	return false


## Every terrain cell touched by the enclosing disk, including boundary tangencies.
static func _cells(at: Vector2, radius: float) -> Array[Vector2i]:
	var cells: Dictionary[Vector2i, bool] = {}
	SurfaceScatter._mark_circle(cells, at, radius + 0.001)
	return cells.keys()


## Check immutable world geometry only. The generating pass also checks its own neighbours.
static func problem(piece: Dictionary, world_seed: int) -> String:
	_prepare(world_seed)
	var at: Vector2 = piece.at
	var radius: float = piece.radius
	var hero: bool = piece.place != &""
	if maxf(absf(at.x), absf(at.y)) <= BiomeData.PLOT_HALF_M + 1 + radius:
		return "crop plot"
	var footprint := _cells(at, radius)
	for cell: Vector2i in footprint:
		if _blocked.has(cell):
			return "reserved terrain %s" % cell
		if hero and _heroes.has(cell):
			return "rover approach"
		var slopes := _site_slopes if hero else _slopes
		if not slopes.has(cell):
			slopes[cell] = SurfaceScatter._rough_ground(cell, SITE_SLOPE if hero else MAX_SLOPE)
		if slopes[cell]:
			return "slope"
	if path_gap(at) < radius + (1.2 if hero else 0.6):
		return "path or plaza"
	if not _region(at, radius):
		return "outside near ground"
	return ""


static func _roll(i: int, j: int, salt: int) -> float:
	return float(SurfaceScatter.cell_hash(_seed, i, j, salt) & 65535) / 65536.0


static func _piece(key: StringName, at: Vector2, turn: float, size: float, place: StringName = &"") -> Dictionary:
	var patch := key == &"patch"
	var radius := size if patch else (SIZE[key] as Vector2).length() * 0.5 * size
	if key in ROUND:
		radius = maxf(SIZE[key].x, SIZE[key].y) * 0.565 * size
	# The rounded fence post caps reach 1.6 mm past the nominal diagonal.
	if key == &"low_fence":
		radius += 0.002 * size
	# Allow room for tall props leaning downhill.
	if key in TALL:
		radius += 0.4 * minf(1.0, size * 8.0)
	var kind := key if patch or key in LIBRARY else StringName("cute_fill_" + String(key))
	return {"at": at, "radius": radius, "scale": size, "turn": turn, "kind": kind, "place": place, "patch": patch}


static func _add(piece: Dictionary) -> void:
	_pieces.append(piece)
	if not piece.patch:
		for cell: Vector2i in _cells(piece.at, piece.radius):
			_occupied.get_or_add(cell, []).append(piece)


## `sites_only` lets a joined bed overlap loose plants, but never a small place.
static func _fits(piece: Dictionary, sites_only := false) -> bool:
	if problem(piece, _seed) != "":
		return false
	var at: Vector2 = piece.at
	for cell: Vector2i in _cells(at, piece.radius):
		for other: Dictionary in _occupied.get(cell, []):
			if sites_only and other.place == &"":
				continue
			if at.distance_to(other.at) < piece.radius + other.radius:
				return false
	return true


## Try the intended location first, then widen the search in small steps.
static func _site(i: int, rescue: bool = false) -> Array[Dictionary]:
	var key: String = SITES[i][1]
	var place := StringName("%s_%02d" % [key, i])
	var recipe: Array = RECIPES[key].duplicate(true)
	# Change supporting plants and tools between visits to the same theme.
	if key in _themes:
		match key:
			"picnic":
				recipe[1] = ["pot_tree", -1.85, -0.5]
				recipe[3][0] = "fern"
			"garden": recipe[3][0] = "flower_b"
			"bath": recipe[3][0] = "flower_a"
			"pipe": recipe[4][0] = "succulent"
			"wreck": recipe[3][0] = "grass_a"
			"spinner": recipe[3][0] = "flower_a"
			"drop": recipe[2][0] = "watering_can"
			"stars": recipe[3][0] = "pebbles_a"
			"rocks": recipe[3][0] = "grass_a"
			"survey": recipe[3][0] = "grass_b" if _themes.count(key) == 1 else "flower_b"
			# One parasol each for the cafes and the picnics. Trees shade the rest.
			"cafe": recipe[4] = ["pot_tree", 0.2, -1.4]
	if not rescue and _themes.count(key) >= (1 if key in ONCE else 3):
		return []
	var tries := 1200 if SITES[i].size() > 2 else 300
	var reach: float = SITES[i][2] if SITES[i].size() > 2 else 23.4
	if rescue:
		tries = 40000
		reach = 110.0
	for j: int in tries:
		var distance := reach * j / tries
		if key in ["cafe", "lab", "workshop"]:
			distance = 9.5 + j * 0.024
		var offset := Vector2.from_angle(TAU * _roll(i, j, 3690)) * distance
		var at: Vector2 = SITES[i][0] + offset.snapped(Vector2.ONE / 16)
		var turn := TAU * floorf(_roll(i, j, 3691) * 32) / 32
		var group: Array[Dictionary] = []
		for part: Array in recipe:
			var pos := Vector2(part[1], part[2]).rotated(-turn)
			var yaw: float = turn + (part[3] if part.size() > 3 else 0.0)
			var size: float = part[4] if part.size() > 4 else 1.0
			var shrink := 1.0 if j < 65 or tries > 300 else 0.84
			var piece := _piece(part[0], at + (pos * shrink).snapped(Vector2.ONE / 1024), yaw, size * shrink, place)
			if not _fits(piece) or not _seats_well(piece) or (rescue and not _visible_site(piece)):
				break
			group.append(piece)
		if group.size() != recipe.size():
			continue
		for k: int in _centres.size():
			if _centres[k].distance_to(at) < (REPEAT_GAP if _themes[k] == key else SITE_GAP):
				group.clear()
				break
		if group.is_empty():
			continue
		if rescue:
			return group
		_centres.append(at)
		_themes.append(key)
		for piece: Dictionary in group:
			_add(piece)
		return group
	return []


## Central differences for seating props.
static func _gradient(at: Vector2) -> Vector2:
	var dx := Terrain.height(at + Vector2.RIGHT, {}, true) - Terrain.height(at + Vector2.LEFT, {}, true)
	var dz := Terrain.height(at + Vector2.DOWN, {}, true) - Terrain.height(at + Vector2.UP, {}, true)
	return Vector2(dx, dz) * 0.5


## Reject a rigid prop straddling a crest or a hollow. Check its four feet
## against the plane through its base before accepting the whole site.
static func _seats_well(piece: Dictionary) -> bool:
	var at: Vector2 = piece.at
	var slope := _gradient(at)
	var height := Terrain.height(at, {}, true)
	var key := StringName(String(piece.kind).trim_prefix("cute_fill_"))
	var half: Vector2 = SIZE[key] * (0.5 * piece.scale)
	for corner: Vector2 in [half, -half, Vector2(half.x, -half.y), Vector2(-half.x, half.y)]:
		var offset := corner.rotated(-piece.turn)
		var error := Terrain.height(at + offset, {}, true) - height - slope.dot(offset)
		if absf(error) > 0.025:
			return false
	return true


## Plant one clump: a few large plants packed against each other in the middle, a moss
## mat or two under them, and small plants along one side. A patch of soil holds it all.
## `chain` holds the earlier lobes of the same clump: this one runs into the last of them
## and may brush the rest. Every other clump stays CLEAR_GAP away.
static func _bed(at: Vector2, i: int, large: bool, chain: Array[Vector3] = []) -> bool:
	var joined := not chain.is_empty()
	var radius := (2.5 if large else 1.55) + _roll(i, 0, 3697) * (0.8 if large else 0.35)
	at = at.snapped(Vector2.ONE / 64)
	if _blocked.has(Terrain.cell_at(at)):
		return false
	for other: Vector3 in _beds:
		var gap := at.distance_to(Vector2(other.x, other.y)) - radius - other.z
		var wanted_gap := CLEAR_GAP
		if joined and other in chain:
			wanted_gap = -1.2 if other == chain[-1] else 0.0
		if gap < wanted_gap:
			return false
	var turn := TAU * _roll(i, 0, 3696)
	var patch := _piece(&"patch", at, turn, radius)
	if not _fits(patch, joined):
		return false
	var style: Array = CLUMPS[_style_at(Vector2(chain[0].x, chain[0].y) if joined else at)]
	var plants: Array[Dictionary] = []
	var low: Array[Dictionary] = []
	var squash := 0.68 + 0.25 * _roll(i, 1, 3700)
	for j: int in (2 if large else 1):
		var out := Vector2.from_angle(turn + PI * j + 0.6) * radius * 0.4
		var mat := _piece(&"ground_cover", at + out.snapped(Vector2.ONE / 64), TAU * _roll(i, j, 3698), 1.0 + 0.2 * _roll(i, j, 3699))
		if at.distance_to(mat.at) + mat.radius <= radius and (not joined or _fits(mat)):
			low.append(mat)
	var wanted: Array[StringName] = []
	for part: Array in style[0]:
		for j: int in (part[1] if large else part[2]):
			wanted.append(part[0])
	# Largest first along a golden spiral, so the mass grows outward from one heart.
	for k: int in wanted.size():
		var size := (1.2 if k == 0 else 1.0) + 0.22 * _roll(i, k, 3704)
		for j: int in 40:
			var out := Vector2.from_angle(j * 2.39996 + turn) * sqrt(j / 40.0) * radius
			var pos := (out * Vector2(1, squash)).rotated(turn)
			if _plant(plants, _piece(wanted[k], at + pos.snapped(Vector2.ONE / 64), TAU * _roll(i, k, 3703), size), at, radius, joined, 0.62):
				break
	if plants.size() < (4 if large else 2):
		return false
	var little: Array = style[1]
	var accents := (6 if large else 3) + int(3 * _roll(i, 2, 3698))
	for k: int in accents:
		var key: StringName = little[0] if k % 4 < 3 else little[1]
		for j: int in 10:
			var angle := turn + 2.2 * (_roll(i, k * 10 + j, 3700) - 0.5)
			var out := Vector2.from_angle(angle) * radius * lerpf(0.35, 0.92, _roll(i, k * 10 + j, 3701))
			if _plant(plants, _piece(key, at + out.snapped(Vector2.ONE / 64), TAU * _roll(i, k, 3712), 1.2 + 0.5 * _roll(i, k, 3706)), at, radius, joined, 0.75):
				break
	_beds.append(Vector3(at.x, at.y, radius))
	_add(patch)
	for piece: Dictionary in low + plants:
		_add(piece)
	return true


## Leaves may mingle up to `close` of the combined radii. The soil patch already reserves
## the ground inside its rim, except where a joined lobe shares it with a neighbour.
static func _plant(plants: Array[Dictionary], piece: Dictionary, at: Vector2, radius: float, joined: bool, close: float) -> bool:
	if at.distance_to(piece.at) + piece.radius > radius or (joined and not _fits(piece)):
		return false
	for other: Dictionary in plants:
		if piece.at.distance_to(other.at) < (piece.radius + other.radius) * close:
			return false
	plants.append(piece)
	return true


## Plants change by district, about 50 m across, so places look different from each other
## and one clump stays one kind. The farm's own ground is always green.
static func _style_at(at: Vector2) -> String:
	if at.length() < 48:
		return "bush" if at.y < 0 else "meadow"
	var district := Vector2i((at / 50).round())
	return ["dry", "straw", "meadow", "bush"][posmod(district.x + 2 * district.y, 4)]


## Grow the clump just planted by a few smaller lobes down a wandering line, so the
## biggest ones are long and uneven and still find their way between rocks.
static func _spread(i: int, lobes: int) -> void:
	var heading := TAU * _roll(i, 0, 3713)
	var chain: Array[Vector3] = [_beds[-1]]
	for lobe: int in lobes:
		var from := chain[-1]
		for k: int in 16:
			var bend := heading + (_roll(i, lobe * 16 + k, 3714) - 0.5) * (1.4 + k * 0.4)
			if _bed(Vector2(from.x, from.y) + Vector2.from_angle(bend) * (from.z + 0.9), i * 100 + 20 + lobe * 16 + k, false, chain):
				heading = bend
				chain.append(_beds[-1])
				break
		if chain[-1] == from:
			return


## One mass of plants: a wide clump if there is room, else a run of small ones.
## `lobes` is how far it may spread from there.
static func _mass(source: Vector2, i: int, distance: float, lobes: int) -> bool:
	if _drift(source, i, distance, 24, true):
		_spread(i, lobes)
		return true
	if _drift(source, i + 5000, distance, 24, false):
		_spread(i, lobes + 1)
		return true
	return false


## Look around a spot for room, close in first.
static func _drift(source: Vector2, i: int, distance: float, tries: int, large: bool) -> bool:
	for j: int in tries:
		var at := source + Vector2.from_angle(TAU * _roll(i, j, 3694)) * (distance + _roll(i, j, 3693) * (2 + 5.0 * j / tries))
		if _bed(at, i * 100 + j, large):
			return true
	return false


## What is drawn, and where: see FillTidy. Ask this for looks. Anything that deals finds asks dealt_layout.
static func layout(world_seed: int) -> Array[Dictionary]:
	var dealt: Array[Dictionary] = dealt_layout(world_seed)
	if _tidied.is_empty():
		_tidied = Tidy.tidy(world_seed, dealt)
	return _tidied.duplicate()


## The roll without what a fixed thing covers, before anything is tidied. Stands and the star camp are
## placed by this, so they are where they always were.
## Cache only the last seed, like the underlying scatter tables.
static func dealt_layout(world_seed: int) -> Array[Dictionary]:
	var visible: Array[Dictionary] = rolled_layout(world_seed).filter(_visible_site)
	for piece: Dictionary in visible:
		if piece.kind == &"cute_fill_bench_telescope" and String(piece.place).begins_with("stars_"):
			_set_bench(piece)
			return visible
	# Search again only after every other prop has settled, and only once per layout,
	# even when nothing is found. Keep the original roll for forage.
	if not _laid:
		rescue_runs += 1
		for i: int in SITES.size():
			if SITES[i][1] == "stars":
				_rescue = _site(i, true)
				break
	if not _rescue.is_empty():
		_set_bench(_rescue[0])
		visible.append_array(_rescue)
	_laid = true
	return visible


static func _set_bench(piece: Dictionary) -> void:
	_bench = piece.at
	_bench_radius = piece.radius
	_laid = true


static func _visible_site(piece: Dictionary) -> bool:
	return not CupboardCrack.covers(piece.at, piece.radius) and not SnowBank.covers(piece.at, piece.radius) and not SnowPlay.covers(piece.at, piece.radius) \
			and not Fishing.covers_bench(piece.at, piece.radius) and not Fishing.covers_counter(piece.at, piece.radius)


static func telescope(world_seed: int) -> Vector2:
	if world_seed != _seed or not _laid:
		dealt_layout(world_seed)
	return _bench


## The telescope as it stands now: gone when a hole, a stone or a build covers it, as it is drawn.
static func usable_telescope(world_seed: int, state: Node = GameState) -> Vector2:
	telescope_checks += 1
	var at: Vector2 = telescope(world_seed)
	return Vector2.INF if at.is_finite() and covered(at, _bench_radius, state) else at


## Whether the player's own digging or building hides a prop that stands here.
static func covered(at: Vector2, radius: float, state: Node = GameState) -> bool:
	var cells: Array[Vector2i] = _cells(at, radius)
	for edits: Dictionary in [state.dug, state.stone_pieces]:
		for cell: Vector2i in cells:
			if edits.has(cell):
				return true
	for cell: Vector2i in PingCase.pod_cells(PingCase.of(state.second_state)) + NanaCase.kept_cells(NanaCase.of(state.second_state)):
		if cell in cells:
			return true
	for origin: Vector2i in state.structures:
		var rec: Dictionary = state.structures[origin]
		for cell: Vector2i in Structures.footprint(origin, str(rec.get("kind", "")), int(rec.get("rot", 0))):
			if cell in cells:
				return true
	return false


## Everything the seed rolls, also what the cupboard's rock now stands on, so nothing else moves.
static func rolled_layout(world_seed: int) -> Array[Dictionary]:
	_prepare(world_seed)
	if not _pieces.is_empty():
		return _pieces
	for i: int in SITES.size():
		_site(i)
	# One clump beside each small place and about half the rocks, and a few around each plaza.
	var sources: Array[Vector2] = _centres.duplicate()
	for plaza: Vector3 in _plazas:
		for j: int in 4:
			sources.append(Vector2(plaza.x, plaza.y))
	sources.append_array(FarmBoulders.layout(world_seed).values())
	for rock: Vector2i in HillDressing.rocks(world_seed):
		if _region(Vector2(rock), 1) and _roll(rock.x, rock.y, 3718) < 0.5:
			sources.append(Vector2(rock))
	# Open ground first, while there is room: a few long colonies, in seeded order.
	var squares: Array[Vector2] = []
	for x: int in range(-5, 5):
		for z: int in range(-5, 5):
			var at := Vector2(x, z) * 24 + Vector2.ONE * 12
			if _region(at, -10.6):
				squares.insert(int(_roll(x, z, 3708) * (squares.size() + 1)), at)
	for i: int in squares.size():
		if _roll(i, 0, 3716) < 0.7:
			_mass(squares[i], i + 2000, 0, 4 + int(_roll(i, 0, 3717) * 4))
	for k: int in sources.size():
		_mass(sources[k], k, 4.5 if k < _centres.size() else 6.0, int(_roll(k, 0, 3717) * 3))
	return _pieces


# Immutable geometry and the natural height field are common to every farm.
static var _models: Dictionary[StringName, Mesh] = {}
## Keep the drawn layout for inspection without rolling or filtering it again.
var pieces: Array[Dictionary] = []
var _batches: Array[MultiMesh] = []
var _members: Array[Array] = []
var _patch_data: Dictionary[int, Color] = {}
var _stones: Dictionary[Vector2i, int] = {}
var _poses: Array[Transform3D] = []
var _by_cell: Dictionary[Vector2i, Array] = {}
## Where Nana Bea's pod stands, so no bed grows through it.
var _pod_cells: Array[Vector2i] = []


## Spending or picking up loose stone leaves the map alone.
func _on_stone_changed() -> void:
	if _stones != GameState.stone_pieces:
		_refresh()


func _ready() -> void:
	build(GameState.world_seed)
	GameState.terrain_changed.connect(_refresh)
	GameState.stone_changed.connect(_on_stone_changed)
	GameState.structures_changed.connect(_refresh)
	GameState.second_changed.connect(_on_second_changed)
	GameState.world_seed_changed.connect(_rebuild, CONNECT_DEFERRED)


func _on_second_changed() -> void:
	if PingCase.pod_cells(PingCase.of(GameState.second_state)) + NanaCase.kept_cells(NanaCase.of(GameState.second_state)) != _pod_cells:
		_refresh()


func _rebuild() -> void:
	build(GameState.world_seed)


## Each filler kind has its own 64 m chunks. Rare site props share one batch per model.
func build(world_seed: int) -> void:
	for child: Node in get_children():
		child.free()
	_batches.clear()
	_members.clear()
	_poses.clear()
	_patch_data.clear()
	_by_cell.clear()
	# Overlap imported scene reads with layout. The dummy renderer cannot
	# allocate mesh and material RIDs concurrently, so load serially there.
	var pending: Dictionary[StringName, String] = {}
	var loaded: Dictionary[StringName, PackedScene] = {}
	for key: StringName in SIZE:
		var kind := key if key in LIBRARY else StringName("cute_fill_" + String(key))
		if _models.has(kind):
			continue
		var path := model_path(kind)
		if DisplayServer.get_name() != "headless" and ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
			pending[kind] = path
		else:
			loaded[kind] = ResourceLoader.load(path, "PackedScene") as PackedScene
	var scatter := get_node_or_null("../SurfaceScatter") as SurfaceScatter if get_parent() else null
	_prepare(world_seed, scatter)
	pieces = layout(world_seed)
	for kind: StringName in pending:
		loaded[kind] = ResourceLoader.load_threaded_get(pending[kind]) as PackedScene
	for kind: StringName in loaded:
		if loaded[kind] != null:
			_models[kind] = _model(loaded[kind].instantiate())
	if not _models.has(&"patch"):
		_models[&"patch"] = _patch_mesh()
	var groups := {}
	for piece: Dictionary in pieces:
		var at: Vector2 = piece.at
		var kind: StringName = piece.kind
		if not _models.has(kind):
			continue
		var chunk := Vector2i(((at - CHUNK_ORIGIN) / CHUNK_M).floor())
		var hero: bool = piece.place != &"" and kind not in SMALL_KINDS
		# The two sparse pebble varieties can each share one shadowless draw.
		if kind in [&"cute_fill_pebbles_a", &"cute_fill_pebbles_b"]:
			chunk = Vector2i.ZERO
		var key := [kind, Vector2i.MAX if hero else chunk]
		if not groups.has(key):
			groups[key] = _members.size()
			_members.append([])
		var group: int = groups[key]
		var y := Terrain.height(at, {}, true)
		var index := _poses.size()
		var basis3 := Basis(Vector3.UP, piece.turn).scaled(Vector3.ONE * piece.scale)
		if piece.patch:
			basis3 = Basis.IDENTITY
			_patch_data[index] = Color(piece.radius, piece.turn, 0, 1)
		else:
			var slope := _gradient(at)
			var normal := Vector3(-slope.x, 1, -slope.y).normalized()
			var up := Vector3.UP.lerp(normal, 0.94).normalized()
			basis3 = Basis(Quaternion(Vector3.UP, up)) * basis3
			y -= 0.006 + slope.length() * piece.radius * 0.06
		_poses.append(Transform3D(basis3, Vector3(at.x, y, at.y)))
		_members[group].append(index)
		for cell: Vector2i in _cells(at, piece.radius):
			_by_cell.get_or_add(cell, []).append(index)
	for key: Array in groups:
		var group: int = groups[key]
		var drawing := MultiMeshInstance3D.new()
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		var hero: bool = key[1] == Vector2i.MAX
		var kind: StringName = key[0]
		multi.mesh = _models[kind]
		multi.use_colors = kind == &"patch"
		multi.use_custom_data = multi.use_colors
		multi.instance_count = _members[group].size()
		drawing.name = String(kind) if hero else "%s_%d_%d" % [kind, key[1].x, key[1].y]
		drawing.multimesh = multi
		# Use frustum culling alone. The orthographic overview backs up
		# 150 m, beyond the small scatter's 90 m distance cutoff.
		# Reserve shadow passes for substantial props, including the tall
		# library models whose meshes are measured in voxel units.
		if not hero or multi.mesh.get_aabb().size.y < 0.75:
			drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_batches.append(multi)
		add_child(drawing)
	_refresh()


## Repack visible instances on edits only. Patches share the same footprint index.
func _refresh() -> void:
	if _stones != GameState.stone_pieces:
		_stones = GameState.stone_pieces.duplicate()
	var hidden: Dictionary[int, bool] = {}
	for edits: Dictionary in [GameState.dug, GameState.stone_pieces, Structures.Lots.cells(), GameState.Castles.clearing(), GameState.Shoes.clearing(), TownFronts.shown_cells()]:
		for cell: Vector2i in edits:
			for index: int in _by_cell.get(cell, []):
				hidden[index] = true
	for origin: Vector2i in GameState.structures:
		var rec: Dictionary = GameState.structures[origin]
		for cell: Vector2i in Structures.footprint(origin, str(rec.get("kind", "")), int(rec.get("rot", 0))):
			for index: int in _by_cell.get(cell, []):
				hidden[index] = true
	_pod_cells = PingCase.pod_cells(PingCase.of(GameState.second_state)) + NanaCase.kept_cells(NanaCase.of(GameState.second_state))
	for cell: Vector2i in _pod_cells:
		for index: int in _by_cell.get(cell, []):
			hidden[index] = true
	for group: int in _batches.size():
		var multi := _batches[group]
		var shown := 0
		for index: int in _members[group]:
			if not hidden.has(index):
				multi.set_instance_transform(shown, _poses[index])
				if multi.use_colors:
					var p := _poses[index].origin
					var data := _patch_data[index]
					var tint := SOIL if data.g < PI else SOIL_DARK
					if Vector2(p.x, p.z).length() < 44:
						tint = MOSS if data.g < PI else MOSS_DARK
					multi.set_instance_color(shown, tint)
					multi.set_instance_custom_data(shown, data)
				shown += 1
		multi.visible_instance_count = shown


## Flatten the library's solid material colours into one draw surface per kind.
static func _model(source: Node) -> Mesh:
	var parts: Array[Dictionary] = []
	BigScatter._gather_stone(source, Transform3D.IDENTITY, parts)
	source.free()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	for part: Dictionary in parts:
		var base := vertices.size()
		vertices.append_array(part.verts)
		normals.append_array(part.norms)
		var tint: Color = part.color
		var palette := PackedColorArray()
		palette.resize(part.verts.size())
		palette.fill(tint)
		colours.append_array(palette)
		if part.indices.is_empty():
			indices.append_array(PackedInt32Array(range(base, vertices.size())))
		else:
			for index: int in part.indices:
				indices.append(base + index)
	return _mesh(vertices, normals, colours, indices)


static func _mesh(vertices: PackedVector3Array, normals: PackedVector3Array, colours: PackedColorArray,
		indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	# Merging the parts drops the detail levels made at import, so make them again.
	var source := ImporterMesh.new()
	source.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat)
	source.generate_lods(60, 25, [])
	return source.get_mesh()


## Drape a shared grid on the exact metre vertices and diagonal of TerrainGround.
## Only the feathered disk inside the tested footprint contributes colour.
static func _patch_mesh() -> Mesh:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for x: int in 10:
		for z: int in 10:
			vertices.append(Vector3(x - 4, 0, z - 4))
			if x < 9 and z < 9:
				var a := x * 10 + z
				indices.append_array([a, a + 10, a + 1, a + 10, a + 11, a + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-5, -2, -5), Vector3(10, 4, 10))
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, unshaded, blend_mul, fog_disabled, shadows_disabled;
uniform sampler2D heights : filter_nearest, repeat_disable;
varying vec2 offset;
varying float angle;
varying vec2 place;
void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec2 point = floor(centre.xz) + VERTEX.xz;
	ivec2 extent = textureSize(heights, 0);
	ivec2 texel = clamp(ivec2(point) + extent / 2, ivec2(0), extent - 1);
	VERTEX.xz = point - centre.xz;
	offset = VERTEX.xz / INSTANCE_CUSTOM.x;
	VERTEX.y = texelFetch(heights, texel, 0).r + 0.015 - centre.y;
	angle = INSTANCE_CUSTOM.y;
	place = point;
}
float speck(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float clods(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(speck(i), speck(i + vec2(1, 0)), f.x), mix(speck(i + vec2(0, 1)), speck(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float a = atan(offset.y, offset.x + 0.00001) + angle;
	float rim = 0.91 + 0.055 * sin(3.0 * a) + 0.035 * cos(5.0 * a);
	float reach = length(offset);
	vec2 grain = mod(place, 512.0);
	float lumps = 0.65 * clods(grain * 2.3) + 0.35 * clods(grain * 5.7);
	// The edge breaks up into clods, and the lip turns down into the ground.
	float lip = reach / rim + 0.34 * (lumps - 0.5);
	vec2 out_way = offset / max(reach, 0.001);
	float fall = smoothstep(0.35, 0.8, lip) * 0.45;
	vec2 bumps = vec2(clods(grain * 2.3 + vec2(0.35, 0.0)) - clods(grain * 2.3 - vec2(0.35, 0.0)),
			clods(grain * 2.3 + vec2(0.0, 0.35)) - clods(grain * 2.3 - vec2(0.0, 0.35)));
	vec2 lean = out_way * fall - bumps * 0.22;
	// It darkens the ground that is already there, so it is turned soil of
	// the same colour in every biome, lit from the side the sun stands on.
	float light = clamp(0.5 - 1.1 * lean.x - 0.25 * lean.y, 0.0, 1.0);
	vec3 soil = COLOR.rgb * mix(0.80, 1.18, light) * mix(0.92, 1.06, lumps);
	float cover = 1.0 - smoothstep(0.62, 1.0, lip);
	ALBEDO = mix(vec3(1.0), min(soil, vec3(1.0)), cover);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var side := Terrain.SIZE_M + 1
	var image := Image.create_from_data(side, side, false, Image.FORMAT_RF, Terrain._natural.to_byte_array())
	mat.set_shader_parameter("heights", ImageTexture.create_from_image(image))
	mesh.surface_set_material(0, mat)
	return mesh
