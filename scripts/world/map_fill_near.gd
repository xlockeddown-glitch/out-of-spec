class_name MapFillNear
extends Node3D
## Cosmetic surface vignettes. All distances and offsets are in metres in the XZ plane.
## Salts 3690–3691 choose site offset and turn, 3693–3699 choose cluster centres,
## 3700–3712 choose plants, scales, turns, shoulders and open ground. No gameplay random stream.

# [PLACEHOLDER] Maximum rise per metre under a prop, and spacing between sites.
const MAX_SLOPE := 0.25
const SITE_SLOPE := 0.22
const CHUNK_M := 64.0
# Three chunks span -80 to +112, including the outlying plazas.
const CHUNK_ORIGIN := Vector2(-80, -80)
const SMALL_KINDS := [&"cute_fill_grass_a", &"cute_fill_grass_b", &"cute_fill_fern",
	&"cute_fill_flower_a", &"cute_fill_flower_b", &"cute_fill_succulent",
	&"cute_fill_pebbles_a", &"cute_fill_pebbles_b"]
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
	&"boulder_b": Vector2(20, 25), &"harvest_crate": Vector2(10, 8),
	&"field_survey_tripod": Vector2(7, 7), &"mesa_scrub_bush": Vector2(10, 10),
	&"shipping_pallet": Vector2(14, 12), &"plateau_poppy": Vector2(8, 8),
}
## [PLACEHOLDER] Metres between the centres of separate beds, and of beds in one drift.
const BED_GAP := 4.25
const JOINED_GAP := 2.5
const LIBRARY := [&"boulder_a", &"boulder_b", &"harvest_crate", &"field_survey_tripod",
	&"mesa_scrub_bush", &"shipping_pallet", &"plateau_poppy"]
# [PLACEHOLDER] Anchor, composition. Entries in each recipe are model, x, z, yaw, scale.
const SITES := [
	[Vector2(6, 32), "cafe"], [Vector2(90, 28), "cafe"],
	[Vector2(-14, 88), "cafe"], [Vector2(-40, -60), "lab"], [Vector2(6, -43), "workshop"],
	[Vector2(-21, -5), "garden"], [Vector2(-22, 9), "bath"],
	[Vector2(-9, 23), "picnic"], [Vector2(6, 43), "spinner"],
	[Vector2(-16, -22), "stars"], [Vector2(0, -21), "pipe"],
	[Vector2(-10, 36), "garden"], [Vector2(-36, 10), "survey"],
	[Vector2(-6, -43), "drop"], [Vector2(-48, -56), "bath"],
	[Vector2(-33, -68), "survey"], [Vector2(-46, -21), "rocks"],
	[Vector2(86, -4), "wreck"], [Vector2(74, 4), "survey"],
	[Vector2(71, 35), "pipe"], [Vector2(97, 22), "drop"],
	[Vector2(96, 36), "stars"], [Vector2(80, 54), "rocks"],
	[Vector2(68, 55), "picnic"], [Vector2(-57, -36), "drop"],
	[Vector2(-31, 68), "wreck"], [Vector2(-23, 89), "spinner"],
	[Vector2(-9, 80), "stall"], [Vector2(-57, 20), "pipe"],
	[Vector2(-34, 36), "spinner"], [Vector2(-53, 39), "garden"],
	[Vector2(-56, -6), "wreck"], [Vector2(32, 39), "bath"],
	[Vector2(19, 30), "rocks"], [Vector2(-28, 22), "stars"],
	[Vector2(48, 53), "trail"], [Vector2(-42, 23), "trail"],
	[Vector2(85, 42), "trail"], [Vector2(-4, 52), "stall"],
	[Vector2(-44, -6), "stall"], [Vector2(55, 24), "stall"],
]
const RECIPES := {
	"cafe": [["cafe_table", 0, 0], ["cafe_stool", 0.87, 0], ["cafe_stool", -0.87, 0], ["cafe_stool", 0, 0.87], ["parasol", 0.35, -1.24], ["flower_b", -0.85, -0.83]],
	"trail": [["wind_spinner", 0, 0], ["boulder_b", -1.1, 0.3, 0.3, 0.05], ["fern", 0.65, 0.44], ["pebbles_b", 0.4, -0.6]],
	"stall": [["harvest_crate", 0, 0, 0, 0.11], ["harvest_crate", -1.3, -0.25, 0.35, 0.09], ["planter", 1.6, 0.1, 1.4], ["watering_can", -0.5, 1.0], ["flower_a", -1.35, 0.75]],
	"lab": [["field_survey_tripod", 0, 0, 0, 0.13], ["bench_telescope", -2.1, 0.2, 0.3], ["toolbox", 1.2, 0.5, -0.4], ["camp_stool", 0.35, -1.35, 2.2], ["flower_b", -0.9, 1.15]],
	"workshop": [["pipe_straight", 0, 0], ["pipe_elbow", 0.2, 1.0, 0.5], ["rover_wheel", -1.75, 0.35, 0.3], ["toolbox", 1.55, 0.45, -0.5], ["shipping_pallet", 1.0, -1.35, 0.2, 0.1]],
	"garden": [["planter", 0, 0], ["low_fence", -0.3, -1.1], ["watering_can", 1.3, 0.55, -0.5], ["flower_a", -1, 0.85]],
	"bath": [["bird_bath", 0, 0], ["mesa_scrub_bush", -1, -0.65, 0, 0.11], ["fern", 0.75, 0.6], ["flower_b", -0.55, 0.85]],
	"picnic": [["picnic_table", 0, 0], ["parasol", -1.85, -0.6], ["picnic_blanket", 1.9, 0.65, -0.23], ["grass_b", -1.15, 1.05]],
	"spinner": [["wind_spinner", 0, 0], ["low_fence", 1, -0.83, 0.24], ["planter", -1.28, 0.35, -1.2], ["flower_b", 0.64, 0.55]],
	"stars": [["bench_telescope", 0, 0], ["camp_stool", 1.55, 0.48, -0.55], ["plateau_poppy", -1.35, -0.5, 0, 0.08], ["grass_b", -1.23, 0.53]],
	"pipe": [["pipe_valve", 0, 0], ["pipe_straight", -1.6, 0], ["pipe_elbow", 1.05, 0], ["fern", 1.08, 0.86], ["grass_a", 0.38, 0.63]],
	"survey": [["field_survey_tripod", 0, 0, 0, 0.13], ["camp_stool", -1.25, 0.4, 0.6], ["harvest_crate", 1.08, -0.7, -0.25, 0.1], ["succulent", 0.7, 0.72]],
	"drop": [["supply_drop", 0, 0], ["shipping_pallet", -2, 0.22, -0.28, 0.1], ["toolbox", 1.55, 0.88, 0.42], ["grass_a", 1.42, -0.9]],
	"rocks": [["boulder_a", 0, 0, 0, 0.097], ["boulder_b", 1.63, 0.83, 1.4, 0.05], ["mesa_scrub_bush", -1.42, 0.87, 0, 0.09], ["flower_b", -0.56, 1.37]],
	"wreck": [["rover_wreck", 0, 0], ["rover_wheel", 1.94, 0.54, 0.3], ["toolbox", -1.38, 1.24, -0.6], ["succulent", 0.75, -1.22]],
}
const GREEN := ["grass_a", "grass_b", "grass_a", "flower_a", "flower_b", "succulent"]
const DRY := ["succulent", "grass_b", "flower_b", "grass_a", "succulent"]

static var _site_slopes: Dictionary[Vector2i, bool] = {}
static var _slopes: Dictionary[Vector2i, bool] = {}
static var _seed: int
static var _ready_grid := false
static var _pieces: Array[Dictionary] = []
static var _blocked: Dictionary[Vector2i, bool] = {}
static var _heroes: Dictionary[Vector2i, bool] = {}
static var _paths: Dictionary[Vector2i, Array] = {}
static var _plazas: Array[Vector3] = []
static var _occupied: Dictionary[Vector2i, Array] = {}
static var _beds: Array[Vector2] = []
static var _centres: Array[Vector2] = []
static var _themes: Array[String] = []


## Drop the seed-dependent layout. Road geometry and natural slopes are fixed.
static func reset() -> void:
	_ready_grid = false
	_pieces = []
	_beds.clear()
	_centres.clear()
	_themes.clear()
	_occupied.clear()


## File lookup is confined to rendering and the asset completeness test.
static func model_path(kind: StringName) -> String:
	return ROOT + String(kind) + ".glb"


## RoadSurface.drawing_line asks for raw biome data at every endpoint to
## avoid a dependency cycle during road generation. Here the biome table is
## ready. Use the cached junctions and marker pads for ordinary links, and
## keep the renderer in charge of custom forks, doors and apron adjustments.
static func _drawing_line(i: int) -> Array:
	var path: Dictionary = PathNetwork.paths()[i]
	var line: Array = PathNetwork.lines()[i]
	if path.from == "farm" and PathNetwork.is_junction(path.to):
		var farm := PathNetwork.footprint("farm").grow(-PathNetwork.DOOR_CLEAR_M)
		var exit_line := line.duplicate()
		var at: Vector2 = line[0]
		exit_line[0] = at.clamp(farm.position, farm.end)
		if at.x > BiomeData.PLOT_HALF_M and at.y < -BiomeData.PLOT_HALF_M:
			exit_line[0] = Vector2(BiomeData.PLOT_HALF_M - BiomeData.ROAD_HALF_M, -BiomeData.PLOT_HALF_M)
		return exit_line
	if not PathNetwork.is_junction(path.from) or path.to == "badlands":
		return RoadSurface.drawing_line(i)
	if PathNetwork.is_junction(path.to):
		return line
	if path.to in ["landing_slab", "colony_ruin"]:
		var margin := PathNetwork.APRON_CLEAR_M if path.to == "landing_slab" else PathNetwork.DOOR_CLEAR_M
		var box := PathNetwork.footprint(path.to).grow(-margin)
		var approach := line.duplicate()
		approach[-1] = line[-1].clamp(box.position, box.end)
		return approach
	var pad: Vector2
	if path.to in PathNetwork.PAD_SITES:
		pad = StationLayout.site_at(path.to)
	elif StringName(path.to) in BiomeData.ids() and path.to != "farm":
		pad = BiomeData.marker(path.to)
	else:
		return RoadSurface.drawing_line(i)
	# The drawn cap stops one spur radius short of the pad face.
	var result := line.duplicate()
	var axis := ((line[-1] as Vector2) - pad).abs().max_axis_index()
	var landing := pad
	landing[axis] += signf(line[-1][axis] - pad[axis]) * (BiomeData.PAD_HALF_M + RoadSurface.SPUR_HALF_M)
	result[-1] = landing
	return result


## Index rounded spans together with the original road and branch segments.
static func _index_paths() -> void:
	var lines: Array[Array] = BiomeData.road_lines().duplicate()
	for i: int in PathNetwork.lines().size():
		var arc: Array[Vector2] = []
		for row: Array in RoadSurface._rounded_samples(_drawing_line(i), true):
			arc.append(row[0])
		lines.append(arc)
	lines.append_array(BiomeData.branches().values())
	for line: Array in lines:
		for i: int in range(1, line.size()):
			var a: Vector2 = line[i - 1]
			var b: Vector2 = line[i]
			var low := Vector2i(((a.min(b) - Vector2.ONE * 10) / 8).floor())
			var high := Vector2i(((a.max(b) + Vector2.ONE * 10) / 8).floor())
			for x: int in range(low.x, high.x + 1):
				for z: int in range(low.y, high.y + 1):
					_paths.get_or_add(Vector2i(x, z), []).append(Vector4(a.x, a.y, b.x, b.y))
	for plaza: Dictionary in StationLayout.plazas():
		var at := StationLayout.point(plaza.at)
		_plazas.append(Vector3(at.x, at.y, RoadSurface.plaza_m(plaza)))


## Conservative distance to paint. Include the fillet and use the full width on narrow spurs.
static func path_gap(at: Vector2) -> float:
	if _paths.is_empty():
		_index_paths()
	var gap := 7.0
	for span: Vector4 in _paths.get(Vector2i((at / 8).floor()), []):
		gap = minf(gap, BiomeData.segment_gap(at, Vector2(span.x, span.y), Vector2(span.z, span.w)) - RoadSurface.reach_m(true))
	for plaza: Vector3 in _plazas:
		gap = minf(gap, at.distance_to(Vector2(plaza.x, plaza.y)) - plaza.z)
	return gap - RoadSurface.FILLET_M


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
	_blocked.merge(SurfaceScatter.lab_quarter_blocked())
	# The live scatter already indexed every footprint, including hidden props.
	# Offline layout queries have no sibling and must produce the same mask.
	if scatter != null and scatter._built_seed == world_seed and is_instance_valid(scatter.big):
		for cell: Vector2i in scatter._props_at:
			_blocked[cell] = true
		for cell: Vector2i in scatter.big._props_at:
			_blocked[cell] = true
	else:
		for prop: Dictionary in SurfaceScatter.props(world_seed) + BigScatter.props(world_seed):
			for cell: Vector2i in prop.cells:
				_blocked[cell] = true
	_heroes = BigScatter.lane_cells()
	var farm: Dictionary[Vector2i, bool] = {}
	SurfaceScatter._mark_circle(farm, BiomeData.centre(BiomeData.FARM), BiomeData.reach(BiomeData.FARM))
	for cell: Vector2i in farm:
		if ReferenceBlock.at(world_seed, cell).is_empty():
			_blocked.erase(cell)
	for cell: Vector2i in OrePocket.cells(world_seed):
		_blocked[cell] = true
	_blocked.merge(EnvScatter.reserved_cells(world_seed))
	_blocked.merge(BigScatter.branch_cells())
	SurfaceScatter._mark_biomes(_blocked)
	SurfaceScatter._mark_footprints(_blocked, FarmYard.landmark_footprints())
	for box: Vector4 in BiomeData.spots(world_seed):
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
	for id: String in ["cal_lab", "bram_bay", "notice_board", "tunnel_exit", "shuttle_terminal", "satellite_relay"]:
		SurfaceScatter._mark_circle(_blocked, PathNetwork.node_at(id), 4.0)
	for plaza: Dictionary in StationLayout.plazas():
		SurfaceScatter._mark_circle(_blocked, StationLayout.point(plaza.at), StationLayout.plaza_radius(plaza) + 1)
	_pad(Vector2(18.5, 7), Vector2(5.5, 5.5))
	_pad(Vector2(13.5, 14.5), Vector2(3.5, 3))
	_pad(Vector2(16.5, -2), Vector2(4, 3.5))
	_pad(Vector2(1.5, 17.5), Vector2.ONE * 3.5)
	for lamp_id: StringName in RoadLamps.lamp_ids():
		for at: Vector2 in RoadLamps.spots(lamp_id):
			SurfaceScatter._mark_circle(_blocked, at, 1.0)
	# Summer covers the spring tracks too. Include drift and winter variants.
	for season: StringName in [&"summer", &"winter"]:
		env.append_array(EnvScatter._seasonal_for(world_seed, season, season == &"summer"))
	for prop: Dictionary in env:
		SurfaceScatter._mark_circle(_blocked, prop.at, 1.6 * float(prop.scale))
	_ready_grid = true
	if _paths.is_empty():
		_index_paths()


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
	# The rounded fence post caps reach 1.6 mm past the nominal diagonal.
	if key == &"low_fence":
		radius += 0.002 * size
	# Allow room for tall props leaning downhill.
	if key in [&"wind_spinner", &"parasol", &"field_survey_tripod"]:
		radius += 0.4 * minf(1.0, size * 8.0)
	var kind := key if patch or key in LIBRARY else StringName("cute_fill_" + String(key))
	return {"at": at, "radius": radius, "scale": size, "turn": turn, "kind": kind, "place": place, "patch": patch}


static func _add(piece: Dictionary) -> void:
	_pieces.append(piece)
	if not piece.patch:
		for cell: Vector2i in _cells(piece.at, piece.radius):
			_occupied.get_or_add(cell, []).append(piece)


static func _fits(piece: Dictionary) -> bool:
	if problem(piece, _seed) != "":
		return false
	var at: Vector2 = piece.at
	for cell: Vector2i in _cells(at, piece.radius):
		for other: Dictionary in _occupied.get(cell, []):
			if at.distance_to(other.at) < piece.radius + other.radius:
				return false
	return true


## Try the intended location first, then widen the search in small steps.
static func _site(i: int) -> void:
	var key: String = SITES[i][1]
	var place := StringName("%s_%02d" % [key, i])
	var recipe: Array = RECIPES[key].duplicate(true)
	# Change supporting plants and tools between visits to the same theme.
	if key in _themes:
		match key:
			"picnic": recipe[3][0] = "fern"
			"garden": recipe[3][0] = "flower_b"
			"bath": recipe[3][0] = "flower_a"
			"pipe": recipe[4][0] = "succulent"
			"wreck": recipe[3][0] = "grass_a"
			"spinner": recipe[3][0] = "flower_a"
			"drop": recipe[2][0] = "watering_can"
			"stars": recipe[3][0] = "pebbles_a"
			"rocks": recipe[3][0] = "grass_a"
			"survey": recipe[3][0] = "grass_b" if _themes.count(key) == 1 else "flower_b"
	if _themes.count(key) >= 3:
		return
	for j: int in 300:
		var distance := 9.5 + j * 0.024 if key in ["cafe", "lab", "workshop"] else j * 0.078
		var offset := Vector2.from_angle(TAU * _roll(i, j, 3690)) * distance
		var at: Vector2 = SITES[i][0] + offset.snapped(Vector2.ONE / 16)
		var turn := TAU * floorf(_roll(i, j, 3691) * 32) / 32
		var group: Array[Dictionary] = []
		for part: Array in recipe:
			var pos := Vector2(part[1], part[2]).rotated(-turn)
			var yaw: float = turn + (part[3] if part.size() > 3 else 0.0)
			var size: float = part[4] if part.size() > 4 else 1.0
			var shrink := 1.0 if j < 65 else 0.84
			var piece := _piece(part[0], at + (pos * shrink).snapped(Vector2.ONE / 1024), yaw, size * shrink, place)
			if not _fits(piece) or not _seats_well(piece):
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
		_centres.append(at)
		_themes.append(key)
		for piece: Dictionary in group:
			_add(piece)
		return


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


## Irregular rings leave the tallest foliage in the heart and stones on the rim.
## A patch reserves the whole disk, so only overhanging leaves need a second
## terrain check. Reject sparse beds rather than painting empty ground.
## `gap` is the least distance to the next bed; a joined drift passes a short one.
static func _bed(at: Vector2, i: int, large: bool, gap: float = BED_GAP) -> bool:
	var radius := 1.96 if large else 1.05 + _roll(i, 0, 3697) * 0.45
	at = at.snapped(Vector2.ONE / 64)
	if _blocked.has(Terrain.cell_at(at)):
		return false
	var turn := TAU * _roll(i, 0, 3696)
	var patch := _piece(&"patch", at, turn, radius)
	# A joined bed may share its neighbour's rim: its own plants are checked below.
	var joined := gap < BED_GAP
	if problem(patch, _seed) != "" or (not joined and not _fits(patch)):
		return false
	for other: Vector2 in _beds:
		if at.distance_to(other) < gap:
			return false
	var palette: Array = GREEN if at.length() < 44 else DRY
	var plants: Array[Dictionary] = []
	var target := (14 if large else 6) + int(_roll(i, 0, 3698) * (7 if large else 5))
	# A loose oval clump: a golden-angle spiral, crowded and tall in the middle,
	# thinning to small plants and pebbles at the edge.
	var squash := 0.6 + 0.3 * _roll(i, 1, 3700)
	var slots := target * 2
	for j: int in slots:
		var t := sqrt((j + 0.35 * _roll(i, j, 3701)) / float(slots))
		var angle := j * 2.39996 + 0.9 * (_roll(i, j, 3700) - 0.5)
		var pos := (Vector2.from_angle(angle) * t * (radius - 0.3) * Vector2(1, squash)).rotated(turn)
		# Runs of the same plant read as drifts; a new kind starts every few slots.
		var key: StringName = palette[int(_roll(i, j / 3, 3702) * palette.size())]
		var size := lerpf(1.95, 0.95, t) * (0.85 + 0.3 * _roll(i, j, 3704))
		if j == 0:
			key = &"fern" if i % 3 == 0 else &"grass_b"
		elif t > 0.6 and _roll(i, j, 3706) < 0.24:
			key = &"pebbles_b" if i % 2 else &"pebbles_a"
			size = minf(size, 1.2)
		var piece := _piece(key, at + pos.snapped(Vector2.ONE / 64), TAU * _roll(i, j, 3703), size)
		var clear := true
		for neighbour: Dictionary in plants:
			# Leaves may mingle; stems stay apart.
			if piece.at.distance_to(neighbour.at) < (piece.radius + neighbour.radius) * 0.62:
				clear = false
				break
		if clear and ((not joined and at.distance_to(piece.at) + piece.radius <= radius) or _fits(piece)):
			plants.append(piece)
			if plants.size() == target:
				break
	if plants.size() < (9 if large else 5):
		return false
	_beds.append(at)
	_add(patch)
	for plant: Dictionary in plants:
		_add(plant)
	return true


## Grow a finished bed into one long, uneven drift with two to four smaller beds
## down a wandering line.
static func _spread(i: int) -> void:
	var at: Vector2 = _beds[-1]
	var heading := TAU * _roll(i, 0, 3713)
	for j: int in 2 + int(_roll(i, 1, 3713) * 3):
		# Bend further each time the way ahead is taken.
		for k: int in 8:
			var bend := heading + (_roll(i, j * 8 + k, 3714) - 0.5) * (1.5 + k * 0.6)
			var next := at + Vector2.from_angle(bend) * (JOINED_GAP + 0.1 + 0.4 * _roll(i, j * 8 + k, 3715))
			if _bed(next, i * 100 + 20 + j * 8 + k, j == 0, JOINED_GAP):
				at = _beds[-1]
				heading = bend
				break


## Try nearby gaps in the 2 m obstacle grid. Four neighbouring clear cells can
## carry a four metre bed even where the next cell is already reserved.
static func _drift(source: Vector2, i: int, distance: float, tries: int, large: bool) -> bool:
	for j: int in tries:
		var at := source + Vector2.from_angle(TAU * _roll(i, j, 3694)) * (distance + _roll(i, j, 3693) * 6)
		if large:
			at = at.snapped(Vector2.ONE * Terrain.CELL_M)
		if _bed(at, i * 100 + j, large):
			return true
	return false


## Cache only the last seed, like the underlying scatter tables.
static func layout(world_seed: int) -> Array[Dictionary]:
	_prepare(world_seed)
	if not _pieces.is_empty():
		return _pieces
	for i: int in SITES.size():
		_site(i)
	var sources: Array[Vector2] = _centres.duplicate()
	sources.append_array(FarmBoulders.layout(world_seed).values())
	for rock: Vector2i in HillDressing.rocks(world_seed):
		if _region(Vector2(rock), 1):
			sources.append(Vector2(rock))
	for plaza: Vector3 in _plazas:
		for j: int in 4:
			sources.append(Vector2(plaza.x, plaza.y))
	for k: int in sources.size():
		var distance := 3.5 if k < _centres.size() else 6.0
		if _drift(sources[k], k, distance, 22, true) and _roll(k, 0, 3717) < 0.3:
			_spread(k)
		_drift(sources[k], k + 500, distance, 12, false)
	# Search the wedges between the south spokes and the bare sides of East
	# Post more closely than the open hills. Prefer the mouths of the wedges.
	for plaza: Vector2 in [Vector2(6, 32), Vector2(90, 28)]:
		for j: int in 10:
			_drift(plaza, 800 + int(plaza.x) + j, 8, 12, j % 3 == 0)
	# Skip whole spans, then pick one shoulder and a short run along it.
	var serial := 1000
	for line: Array in BiomeData.road_lines():
		for k: int in range(1, line.size()):
			var start: Vector2 = line[k - 1]
			var delta: Vector2 = line[k] - start
			var side := delta.normalized().orthogonal()
			for step: int in ceili(delta.length() / 18):
				serial += 1
				if _roll(serial, 0, 3705) < 0.42:
					continue
				var shoulder := side if serial % 2 else -side
				for j: int in 5:
					var f := (step + _roll(serial, j, 3706)) / ceili(delta.length() / 18)
					var at := start + delta * f + shoulder * (4.2 + 2.4 * _roll(serial, j, 3707))
					if _bed(at, serial * 100 + j, false):
						break
	# Roam the open ground too, sampling in seeded order so no compass
	# direction gets all the planting budget.
	var squares: Array[Vector2] = []
	for x: int in range(-12, 12):
		for z: int in range(-12, 12):
			var at := Vector2(x, z) * 10 + Vector2.ONE * 5
			if _region(at, -7.1):
				squares.insert(int(_roll(x, z, 3708) * (squares.size() + 1)), at)
	for i: int in squares.size():
		var at := squares[i]
		# A few long drifts, some single clumps, and quiet ground between them.
		var kind := _roll(i, 0, 3716)
		if _pieces.size() < 2120 and kind < 0.72 and _drift(at, i + 2000, 0, 9, kind < 0.4):
			if kind < 0.3:
				_spread(i + 2000)
			continue
		if _roll(i, 0, 3709) < 0.52:
			for j: int in 5:
				var pos := at + Vector2.from_angle(TAU * _roll(i, j, 3710)) * 4
				var tuft := _piece(&"grass_a", pos, TAU * _roll(i, j, 3711), 0.8 + _roll(i, j, 3712) * 0.8)
				if _fits(tuft):
					_add(tuft)
					break
	return _pieces


# Immutable geometry and the natural height field are common to every farm.
static var _models: Dictionary[StringName, Mesh] = {}
var _batches: Array[MultiMesh] = []
var _members: Array[Array] = []
var _patch_data: Dictionary[int, Color] = {}
var _poses: Array[Transform3D] = []
var _by_cell: Dictionary[Vector2i, Array] = {}


func _ready() -> void:
	build(GameState.world_seed)
	GameState.terrain_changed.connect(_refresh)
	GameState.stone_changed.connect(_refresh)
	GameState.structures_changed.connect(_refresh)
	GameState.world_seed_changed.connect(_rebuild, CONNECT_DEFERRED)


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
	var raw: Array[StringName] = []
	for key: StringName in SIZE:
		var kind := key if key in LIBRARY else StringName("cute_fill_" + String(key))
		if _models.has(kind):
			continue
		var path := model_path(kind)
		if key in [&"cafe_stool", &"cafe_table"] and not ResourceLoader.exists(path):
			raw.append(kind)
		elif DisplayServer.get_name() == "headless":
			loaded[kind] = ResourceLoader.load(path, "PackedScene") as PackedScene
		elif ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
			pending[kind] = path
	var scatter := get_node_or_null("../SurfaceScatter") as SurfaceScatter if get_parent() else null
	_prepare(world_seed, scatter)
	var pieces := layout(world_seed)
	for kind: StringName in pending:
		loaded[kind] = ResourceLoader.load_threaded_get(pending[kind]) as PackedScene
	for kind: StringName in loaded:
		if loaded[kind] != null:
			_models[kind] = _model(loaded[kind].instantiate())
	# New GLBs can precede their first editor import in a headless checkout.
	for kind: StringName in raw:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(model_path(kind), state) == OK:
			_models[kind] = _model(doc.generate_scene(state))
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
	var hidden: Dictionary[int, bool] = {}
	for edits: Dictionary in [GameState.dug, GameState.stone_pieces, GameState.structures]:
		for cell: Vector2i in edits:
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
					var tint := Color("cc9978") if data.g < PI else Color("904d40")
					if Vector2(p.x, p.z).length() < 44:
						tint = Color("89a678") if data.g < PI else Color("74936e")
					multi.set_instance_color(shown, tint.srgb_to_linear())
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
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mesh.surface_set_material(0, mat)
	return mesh


## Drape a shared grid on the exact metre vertices and diagonal of TerrainGround.
## Only the feathered disk inside the tested footprint contributes colour.
static func _patch_mesh() -> Mesh:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for x: int in 6:
		for z: int in 6:
			vertices.append(Vector3(x - 2, 0, z - 2))
			if x < 5 and z < 5:
				var a := x * 6 + z
				indices.append_array([a, a + 6, a + 1, a + 6, a + 7, a + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 2, 6))
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D heights : filter_nearest, repeat_disable;
varying vec2 offset;
varying float angle;
void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec2 point = floor(centre.xz) + VERTEX.xz;
	ivec2 extent = textureSize(heights, 0);
	ivec2 texel = clamp(ivec2(point) + extent / 2, ivec2(0), extent - 1);
	VERTEX.xz = point - centre.xz;
	VERTEX.y = texelFetch(heights, texel, 0).r + 0.015 - centre.y;
	float dx = texelFetch(heights, min(texel + ivec2(1, 0), extent - 1), 0).r - texelFetch(heights, texel - ivec2(1, 0), 0).r;
	float dz = texelFetch(heights, min(texel + ivec2(0, 1), extent - 1), 0).r - texelFetch(heights, texel - ivec2(0, 1), 0).r;
	NORMAL = normalize(vec3(-dx, 2.0, -dz));
	offset = VERTEX.xz / INSTANCE_CUSTOM.x;
	angle = INSTANCE_CUSTOM.y;
}
void fragment() {
	float a = atan(offset.y, offset.x + 0.00001) + angle;
	float rim = 0.91 + 0.055 * sin(3.0 * a) + 0.035 * cos(5.0 * a);
	ALBEDO = COLOR.rgb;
	ALPHA = 0.48 * (1.0 - smoothstep(0.2, rim, length(offset)));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var side := Terrain.SIZE_M + 1
	var image := Image.create_from_data(side, side, false, Image.FORMAT_RF, Terrain._natural.to_byte_array())
	mat.set_shader_parameter("heights", ImageTexture.create_from_image(image))
	mesh.surface_set_material(0, mat)
	return mesh
