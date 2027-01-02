class_name BiomeData
extends RefCounted
## Reads data/biomes.json (docs/design/biomes.md section 6, build step 3): the
## farm hub and the five biomes on the 240 m land, with each one's centre,
## reach, level band, ground tint, sign line, marker and zone entrances. Pure
## static readers and a data check; no node, no scene, and nothing in play
## reads it yet.
##
## It loads its own file, not through DataManager, because DataManager's table
## list is another script's to change, and nothing in play needs the table yet.
## The load reports every fault with push_error, checks the table before it is
## kept, and keeps nothing usable if the check fails.

const PATH: String = "res://data/biomes.json"
const FARM: StringName = &"farm"

## The land the table is laid on is Terrain.HALF_M each way from the middle (120 m,
## 240 m across; biomes.md 7.1, Question 5). The old middle, which keeps its
## ground, is the inner Terrain.OLD_HALF_M.
## A marker keeps this far from the edge, so its pad has ground under it.
const EDGE_MARGIN_M: float = 4.0
## The farm plot is 12 by 12 cells of 2 m (GameState.PLOT), half-width in metres.
const PLOT_HALF_M: float = 12.0
## A marker's middle keeps this far outside the plot's edge.
const PLOT_CLEAR_M: float = 3.0

## A marker's rover pad is 4 by 4 m, like the tunnel pad and the calibration pad.
const PAD_HALF_M: float = 2.0
## A pad keeps this much clear of anything solid or built [PLACEHOLDER].
const PAD_CLEAR_M: float = 1.0
## The ground under a pad may differ this much between its corners, edges and
## middle [PLACEHOLDER]. The old land's heights cannot change, so a pad goes where
## the land is already near flat.
const PAD_SPREAD_MAX_M: float = 0.25

## The bands are zone levels, as in zones.json (the Badlands' is the Earthworks
## level of biomes.md section 2).
const LEVEL_MIN: int = 1
const LEVEL_MAX: int = 99
## How far a biome's centre may lie from its bearing, in degrees [PLACEHOLDER].
const BEARING_SLACK_DEG: float = 20.0

## A road runs from the edge of the farm's level circle to its pad (step 8). Its
## strip is this wide each side of the line, so 3 m across [PLACEHOLDER]; its
## edge runs out over the next ROAD_EDGE_M. The path you see is drawn by DrawnPaths.
const ROAD_HALF_M: float = 1.5
const ROAD_EDGE_M: float = 1.0
## How far back from its end a path's strip may brush the building that holds that end.
const DOOR_REACH_M: float = 2.0 * ROAD_HALF_M
## The first waypoint lies this near the farm's level circle (Terrain.FARM_LEVEL_M).
const ROAD_START_SLACK_M: float = 2.0
## The last waypoint lies on or this near the pad's edge, as the Chebyshev
## distance from the marker (the pad's half-width plus a little).
const ROAD_END_SLACK_M: float = 0.5
## A road's end may sit this far inside its pad's edge, no more.
const ROAD_END_LOW_M: float = 0.1
const PLAZA_TEXT: String = "That's a plaza. Keep it clear."
const ROAD_TEXT: String = "Keep the road clear."

## What a biome's "opens" may name (step 9): the lab level to reach and the audits
## done. A hint only; nothing is ever blocked.
const OPENS_KEYS: Array[String] = ["lab_level", "audits"]

const ROLES: Array[String] = ["hub", "spoke", "open"]

const FIELDS: Dictionary = {
	"id": TYPE_STRING,
	"name": TYPE_STRING,
	"role": TYPE_STRING,
	"centre": TYPE_ARRAY,
	"reach_m": TYPE_FLOAT,
	"band": TYPE_ARRAY,
	"tint": TYPE_STRING,
	"ground_tint": TYPE_STRING,
	"sign": TYPE_STRING,
	"marker": TYPE_ARRAY,
	"opens": TYPE_DICTIONARY,
	"entrances": TYPE_ARRAY,
}

## Built things in scenes/main_farm.tscn a marker's pad must stay clear of: x, z,
## and the half-width in x and in z, in metres (from the scene's collision shapes
## and models; the pads, the board and the bay are their real sizes). The land's
## own rocks are read from HillDressing.ROCKS, not listed here.
const SCENE_SPOTS: Array[Vector4] = [
	Vector4(0, 2, 1.2, 1.6),        # rover start
	Vector4(LabDome.CENTER.x, LabDome.CENTER.y, LabDome.R, LabDome.R),  # the lab dome
	Vector4(LabDome.PORCH_AT.x, LabDome.PORCH_AT.y, 2.4, 2.4),  # the lab's airlock vestibule
	Vector4(13.5, 14.5, 3.5, 3.0),  # field calibration pad, with its tripod, jig and table
	Vector4(-3, 14, 2.0, 2.0),      # drop pod
	Vector4(1.5, 17.5, 3.5, 3.5),   # farm notice board (its pad is 7 by 7)
	Vector4(16.5, -2, 4.0, 3.5),    # Bram's bay, the rover pad and the air dryer
	Vector4(19.7, -5.1, 0.7, 0.4),  # Bram's fuel stand
	Vector4(-16.0, 4.0, 1.0, 0.55), # farm fuel tank (2.0 x 1.1 m)
	Vector4(-14.5, 4.0, 0.3, 0.25), # farm fuel pump (0.6 x 0.5 m)
	Vector4(-11.6, 13.2, 1.5, 1.5), # water cistern
	Vector4(-9, 13.2, 1.0, 1.0),    # irrigation junction
	Vector4(-7.8, 12.5, 0.5, 0.5),  # soil probe
	Vector4(3, 13, 1.0, 1.0),       # harvest crate
	Vector4(1, 13.3, 1.5, 1.5),     # shipping pallet
	Vector4(-20, 8, 1.0, 1.0),      # scrub bush A
	Vector4(9, -20, 1.0, 1.0),      # scrub bush B
	Vector4(-6, 19, 1.0, 1.0),      # dry stump A
	Vector4(17, -14, 1.0, 1.0),     # dry stump B
	Vector4(20.5, -19, 4.0, 3.0),   # tunnel mouth
	Vector4(20.5, -15.5, 2.0, 2.0), # tunnel pad
	Vector4(-70, -70, 4.0, 4.0),    # satellite relay
	Vector4(63, 8, 8.0, 6.0),       # the wash
	Vector4(-17, -10, 2.5, 2.0),    # RockA, solid
	Vector4(-9, -17, 2.0, 2.5),     # RockB, solid
	Vector4(27, 3, 2.0, 2.0),       # RockC, solid
	Vector4(5, -16, 1.5, 1.5),      # RockD, solid
	Vector4(5.5, 16.5, 0.5, 0.5),   # weather mast
	Vector4(-9.5, 17, 0.8, 0.6),    # solar skid
	Vector4(-17.5, 5.4, 0.6, 0.6),  # core drill
	Vector4(-14, 1, 0.7, 0.6),      # sorting skip
	Vector4(-17, -4.6, 0.4, 0.4),   # seismic thumper
	Vector4(-14, -14, 1.0, 1.0),    # cobbles A
	Vector4(27.5, 11.3, 1.0, 1.0),  # cobbles B
	Vector4(-1, -25, 7.0, 1.5),     # the gulch, x -8 to 6
	Vector4(0, -30, 10.0, 1.5),     # the plateau rim
	Vector4(46, 8, 1.5, 1.5), Vector4(52, 14, 1.5, 1.5), Vector4(46, 20, 1.5, 1.5),
	Vector4(56, 22, 1.5, 1.5), Vector4(50, 28, 1.5, 1.5), Vector4(44, 32, 1.5, 1.5),
	Vector4(58, 30, 1.5, 1.5), Vector4(52, 36, 1.5, 1.5),  # ore fissures, in the Badlands
]

## The rows that were different before the dome grew (slice 1239): that box to its box then. A farm's
## boulders and ore are still drawn round those, so that nothing moves on a farm already saved.
static func first_scene() -> Array[Vector4]:
	var out: Array[Vector4] = SCENE_SPOTS.duplicate()
	out[1] = Vector4(18.5, 7, 5.5, 5.5)
	out[2] = Vector4(21.5, 10.2, 2.0, 2.0)
	out[out.find(Vector4(27.5, 11.3, 1.0, 1.0))] = Vector4(20, 13, 1.0, 1.0)
	return out


static func first_spots(world_seed: int) -> Array[Vector4]:
	return first_scene() + spots(world_seed).slice(SCENE_SPOTS.size())

static var _cache: Array[Dictionary] = []
static var _loaded: bool = false
## What biome_at needs of each row in _cache, in its order: the farm's opening asks it over
## 100,000 times, and reading the numbers out of the rows each time was most of that wait.
static var _places: Array[Place] = []
static var _road_cells: Dictionary[Vector2i, bool] = {}
static var _road_cells_ready: bool = false


## A row's id, role, centre and reach, read once.
class Place:
	var id: StringName
	var role: String
	var centre: Vector2
	var reach_m: float


# --- Loading --------------------------------------------------------------------

## The table, read and checked once. If the file is missing, unreadable or fails
## the check, each fault is reported and the list is empty. reload() tries again.
static func rows() -> Array[Dictionary]:
	if not _loaded:
		var found: Dictionary = read_file(PATH)
		for line: String in found["errors"] as Array:
			push_error(line)
		_cache = []
		if (found["errors"] as Array).is_empty():
			_cache.assign(found["rows"])
			for row: Dictionary in _cache:
				DataManager.freeze(row)
		_cache.make_read_only()
		_places = places_of(_cache)
		_loaded = true
	return _cache


## HillDressing sets this to RING_MARK when it fills its caches. BiomeData.reload() is the engine's
## own Script.reload() (a script's static functions don't shadow it), which recompiles this script
## and so puts every static back to its start, 0 here; HillDressing sees that and starts again.
static var ring_mark: int = 0
## Script.reload() clears this marker, prompting PathNetwork to invalidate on its next read.
static var path_mark: bool = false


## Forget what was read, so the next reader reads the file again (for tests).
static func reload() -> void:
	PathNetwork.reset()


## Drop the checked biome table and the road cells derived from the network.
static func invalidate_road_data() -> void:
	_cache = []
	_places = []
	_loaded = false
	_road_cells.clear()
	_road_cells_ready = false


## The rows exactly as the file holds them, unchecked and not read-only (so a
## test can feed problems() a bad file). Empty if the file is unreadable.
static func raw_rows() -> Array:
	return read_raw(PATH)["rows"] as Array


## Reads one file, without checking the rows: {"rows": the rows, "errors": one
## line each}. A missing file, a JSON fault (with its line) or a missing "biomes"
## list gives errors, and then rows is empty.
static func read_raw(path: String) -> Dictionary:
	var out: Dictionary = {"rows": [], "errors": []}
	var errors: Array = out["errors"]
	if not FileAccess.file_exists(path):
		errors.append("%s: file not found" % path)
		return out
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s: line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return out
	var data: Variant = json.data
	if not data is Dictionary or not (data as Dictionary).get("biomes") is Array:
		errors.append("%s: no \"biomes\" list" % path)
		return out
	out["rows"] = (data as Dictionary)["biomes"]
	return out


## Reads and checks one file: {"rows": the rows, "errors": one line each}. Any
## fault of read_raw or of problems() gives errors, and then rows is empty.
static func read_file(path: String) -> Dictionary:
	var out: Dictionary = read_raw(path)
	var errors: Array = out["errors"]
	if errors.is_empty():
		for line: String in problems(out["rows"] as Array):
			errors.append("%s: %s" % [path, line])
	if not errors.is_empty():
		out["rows"] = []
	return out


# --- Readers --------------------------------------------------------------------

static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for row: Dictionary in rows():
		out.append(StringName(str(row.get("id", ""))))
	return out


static func has_biome(id: StringName) -> bool:
	return not biome(id).is_empty()


## The row for `id`, or an empty Dictionary. Read-only.
static func biome(id: StringName) -> Dictionary:
	for row: Dictionary in rows():
		if str(row.get("id", "")) == String(id):
			return row
	return {}


## The optional density block from the frozen row.
static func density(id: StringName) -> Dictionary:
	return biome(id).get("density", {})


static func density_grade_at(at: Vector2) -> int:
	# The Badlands fallback covers unclaimed land within the map.
	if absf(at.x) > Terrain.HALF_M or absf(at.y) > Terrain.HALF_M:
		return 0
	return DensityData.grade_at(density(biome_at(at)), at)


static func display_name(id: StringName) -> String:
	return str(biome(id).get("name", ""))


static func centre(id: StringName) -> Vector2:
	return _point(biome(id).get("centre"))


static func reach(id: StringName) -> float:
	return float(biome(id).get("reach_m", 0.0))


## The sign and the rover pad of `id`, in metres (x, z). (0, 0) for an unknown id.
static func marker(id: StringName) -> Vector2:
	return _point(biome(id).get("marker"))


## The road of `id` as waypoints (x, z): the shortest way along the path network (slice 335)
## from the farm's door to its pad's edge. Empty for the farm and for an unknown id.
static func road(id: StringName) -> Array[Vector2]:
	if id == FARM or raw_marker(id) == Vector2.INF:
		return []
	return PathNetwork.route(PathNetwork.FARM, String(id))


## The branch roads to zone pads (slices 205 and 206): zone id -> waypoints, from the fork
## where the zone's route leaves the biomes' roads to its pad (PathNetwork.branches).
static func branches() -> Dictionary[StringName, Array]:
	return PathNetwork.branches()


## Every road line: each path of the network once (slice 335).
static func road_lines() -> Array[Array]:
	return PathNetwork.lines()


## How far `at` is from the nearest branch road line, in metres (INF if there is none).
static func branch_gap(at: Vector2) -> float:
	return PathNetwork.branch_gap(at)


## The marker (x, z) of biome `id` read raw from the file, or INF for an unknown id or the hub.
## For the path network: rows() checks the table against the rocks, which keep off the roads.
static func raw_marker(id: StringName) -> Vector2:
	for row: Variant in raw_rows():
		if row is Dictionary and str((row as Dictionary).get("id", "")) == String(id):
			if str((row as Dictionary).get("role", "")) == "hub" or not (row as Dictionary).get("marker") is Array:
				return Vector2.INF
			return _point((row as Dictionary)["marker"])
	return Vector2.INF


## The centre (x, z) of biome `id` read raw from the file (see raw_marker), or INF.
static func raw_centre(id: StringName) -> Vector2:
	for row: Variant in raw_rows():
		if row is Dictionary and str((row as Dictionary).get("id", "")) == String(id) and (row as Dictionary).get("centre") is Array:
			return _point((row as Dictionary)["centre"])
	return Vector2.INF


## Where a branch road's zone has its pad (x, z), or INF for a zone with none.
static func zone_pad(zone: StringName) -> Vector2:
	var pads: Dictionary[StringName, Vector3] = {
		&"flooded_aquifer": GameState.AQUIFER_PAD,
		&"colony_mine": GameState.MINE_PAD,
		&"ice_caves": GameState.ICE_PAD,
		&"valles_marineris": GameState.VALLES_PAD,
		&"olympus_caves": GameState.OLYMPUS_PAD,
		&"polar_caps": GameState.POLAR_PAD,
	}
	if not pads.has(zone):
		return Vector2.INF
	return Vector2(pads[zone].x, pads[zone].z)


## How far `at` is from the nearest road line, in metres (INF if there is no road).
static func road_gap(at: Vector2) -> float:
	return _gap_to(at, road_lines())


static func _gap_to(at: Vector2, lines: Array) -> float:
	var best: float = INF
	for line: Array in lines:
		for i: int in range(line.size() - 1):
			best = minf(best, segment_gap(at, line[i], line[i + 1]))
	return best


## Whether `at` lies in a road's strip.
static func on_road(at: Vector2) -> bool:
	return road_gap(at) <= ROAD_HALF_M


## How much road paint `gap` metres from a road line gets: 1 in the strip, falling
## smoothly to 0 over ROAD_EDGE_M beyond it.
static func road_weight(gap: float) -> float:
	if gap <= ROAD_HALF_M:
		return 1.0
	if gap >= ROAD_HALF_M + ROAD_EDGE_M:
		return 0.0
	return smoothstep(1.0, 0.0, (gap - ROAD_HALF_M) / ROAD_EDGE_M)


## Whether a cell lies on a road, so it can not be dug or built on: its middle is
## within the strip's half-width plus half a cell. Not part of Terrain.can_dig,
## which ore pockets and old-save hashes read; dug_problem still accepts old digging.
static func is_road_cell(cell: Vector2i) -> bool:
	if not _road_cells_ready:
		_road_cells.clear()
		var reach: float = ROAD_HALF_M + Terrain.CELL_M * 0.5
		for line: Array in road_lines():
			for i: int in range(line.size() - 1):
				var low: Vector2 = line[i].min(line[i + 1]) - Vector2(reach, reach)
				var high: Vector2 = line[i].max(line[i + 1]) + Vector2(reach, reach)
				var first := Vector2i(floori(low.x / Terrain.CELL_M), floori(low.y / Terrain.CELL_M))
				var last := Vector2i(floori(high.x / Terrain.CELL_M), floori(high.y / Terrain.CELL_M))
				for x: int in range(first.x, last.x + 1):
					for z: int in range(first.y, last.y + 1):
						var middle := (Vector2(x, z) + Vector2(0.5, 0.5)) * Terrain.CELL_M
						if segment_gap(middle, line[i], line[i + 1]) < reach:
							_road_cells[Vector2i(x, z)] = true
		_road_cells_ready = true
	return _road_cells.has(cell)


## Whether a cell lies on a station plaza's ground (slice 334), so it can not be dug or built on.
## Apart from is_road_cell on purpose: road lamps and the land's dressing do not see plazas.
static func is_plaza_cell(cell: Vector2i) -> bool:
	return StationPlazas.is_plaza_cell(cell)


## The distance from `at` to the segment a-b.
static func segment_gap(at: Vector2, a: Vector2, b: Vector2) -> float:
	var run: Vector2 = b - a
	var length_sq: float = run.length_squared()
	var t: float = 0.0 if length_sq <= 0.0 else clampf((at - a).dot(run) / length_sq, 0.0, 1.0)
	return at.distance_to(a + run * t)


## The box (x, z, half x, half z) of a pad's sign, from BiomeMarkers' own sizes.
static func _sign_box(marker_at: Vector2) -> Vector4:
	return Vector4(marker_at.x + BiomeMarkers.SIGN_OFFSET_M, marker_at.y, BiomeMarkers.BOARD_SIZE.x * 0.5, BiomeMarkers.SIGN_DEPTH_M * 0.5)


## How far `at` is from the walls of a built thing, 0 inside. The lab dome is round and its porch stands at a
## slant, so a square round either would reach over the road that comes to the door: their real walls count.
static func _wall_gap(box: Vector4, at: Vector2) -> float:
	var middle := Vector2(box.x, box.y)
	if middle.is_equal_approx(LabDome.CENTER):
		return maxf(at.distance_to(middle) - LabDome.R, 0.0)
	if middle.is_equal_approx(LabDome.PORCH_AT):
		var local: Vector2 = (at - middle).rotated(-LabDome.PORCH_TURN).abs() - LabDome.PORCH_HALF
		return local.max(Vector2.ZERO).length()
	return ((at - middle).abs() - Vector2(box.z, box.w)).max(Vector2.ZERO).length()


## What is wrong with one path's line (slice 335; PathNetwork.problems runs it on every path):
## its waypoints, a pad end that is not at its pad's edge, and what its strip touches (the
## land's edge, the plot, built things, rocks, fissures, other pads, every pad's sign and the
## ways in). `ends` are the points of the two nodes it joins: a built thing holding one of them
## is that end's own (the path stops at its door). `pads` are the ends that are rover pads: the
## line must end at the pad's edge and not run over it. Reads the biomes raw (see raw_marker).
static func road_problems(label: String, line: Array[Vector2], ends: Array[Vector2] = [], pads: Array[Vector2] = []) -> Array[String]:
	var out: Array[String] = []
	if line.size() < 2:
		out.append("%s: road needs at least two waypoints" % label)
		return out
	for pad: Vector2 in pads:
		var gaps: Array[float] = []
		for end: Vector2 in [line[0], line[line.size() - 1]]:
			gaps.append(maxf(absf(end.x - pad.x), absf(end.y - pad.y)))
		if not gaps.any(func(gap: float) -> bool: return gap <= PAD_HALF_M + ROAD_END_SLACK_M and gap >= PAD_HALF_M - ROAD_END_LOW_M):
			out.append("%s: road does not end at the edge of its pad at (%s, %s)" % [label, pad.x, pad.y])
	var plot := Rect2(Vector2(-PLOT_HALF_M, -PLOT_HALF_M), Vector2(PLOT_HALF_M, PLOT_HALF_M) * 2.0)
	var boxes: Array[Vector4] = spots()
	# Match an endpoint to its own scene footprint. Rocks and other obstacles
	# never get this exemption.
	var doors: Dictionary[int, Array] = {}
	for n: int in SCENE_SPOTS.size():
		var box: Vector4 = boxes[n]
		for end_index: int in mini(ends.size(), 2):
			var end: Vector2 = ends[end_index]
			if absf(end.x - box.x) <= box.z and absf(end.y - box.y) <= box.w:
				if not doors.has(n):
					doors[n] = []
				doors[n].append(end_index)
	for row: Variant in raw_rows():
		if not row is Dictionary or str((row as Dictionary).get("role", "")) == "hub":
			continue
		var other: Dictionary = row
		if other.get("marker") is Array:
			var m: Vector2 = _point(other["marker"])
			if not pads.has(m):
				boxes.append(Vector4(m.x, m.y, PAD_HALF_M, PAD_HALF_M))
			boxes.append(_sign_box(m))
		if other.get("entrances") is Array:
			for entrance: Variant in other["entrances"]:
				if entrance is Dictionary and (entrance as Dictionary).get("at") is Array:
					var e: Vector2 = _point((entrance as Dictionary)["at"])
					# A lane may end at its own zone's way in (the pad is on it); running over it is checked below.
					if not pads.has(e):
						boxes.append(Vector4(e.x, e.y, PAD_HALF_M, PAD_HALF_M))
	for i: int in range(line.size() - 1):
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		if a.distance_to(b) < 1.0:
			out.append("%s: road waypoints %d and %d are under 1 m apart" % [label, i, i + 1])
			continue
		var steps: int = ceili(a.distance_to(b) / 0.25)
		var hit_plot: bool = false
		var hit: Dictionary[int, bool] = {}
		for k: int in range(steps + 1):
			var at: Vector2 = a.lerp(b, float(k) / steps)
			if absf(at.x) > Terrain.HALF_M - ROAD_HALF_M or absf(at.y) > Terrain.HALF_M - ROAD_HALF_M:
				out.append("%s: road leaves the land at (%s, %s)" % [label, at.x, at.y])
				break
			if pads.any(func(pad: Vector2) -> bool: return absf(at.x - pad.x) < PAD_HALF_M - ROAD_END_LOW_M and absf(at.y - pad.y) < PAD_HALF_M - ROAD_END_LOW_M):
				out.append("%s: road runs over its own pad at (%s, %s)" % [label, at.x, at.y])
				break
			if not hit_plot and plot.grow(ROAD_HALF_M).has_point(at):
				hit_plot = true
				out.append("%s: road touches the farm plot at (%s, %s)" % [label, at.x, at.y])
			for n: int in boxes.size():
				var box: Vector4 = boxes[n]
				var gap: float = _wall_gap(box, at)
				if not hit.has(n) and gap <= ROAD_HALF_M:
					# Allow the strip to brush its own door at the approach (a slanted approach
					# brushes it up to ROAD_HALF_M / sin(angle) back, so allow twice the half width).
					# The centreline still has to stay outside the building.
					var outside: bool = gap > 0.0 or absf(at.x - box.x) >= box.z - 0.001 or absf(at.y - box.y) >= box.w - 0.001
					if outside and doors.has(n):
						if (doors[n].has(0) and i == 0 and at.distance_to(line.front()) <= DOOR_REACH_M) \
								or (doors[n].has(1) and i == line.size() - 2 and at.distance_to(line.back()) <= DOOR_REACH_M):
							continue
					hit[n] = true
					out.append("%s: road touches the thing at (%s, %s)" % [label, box.x, box.y])
	return out


## The ground colour of `id`, or magenta for an unknown id so it shows.
static func tint(id: StringName) -> Color:
	var text: String = str(biome(id).get("tint", ""))
	return Color(text) if Color.html_is_valid(text) else Color.MAGENTA


## The colour the real ground of `id` leans toward in play, or white for an unknown id
## (no change). It is a multiplier on the height tint, not the F8 overlay's colour.
static func ground_tint(id: StringName) -> Color:
	var text: String = str(biome(id).get("ground_tint", ""))
	return Color(text) if Color.html_is_valid(text) else Color.WHITE


## The zone-level band of `id` as (min, max), or (0, 0) for an unknown id.
static func band(id: StringName) -> Vector2i:
	var raw: Variant = biome(id).get("band")
	if raw is Array and (raw as Array).size() == 2:
		return Vector2i(int((raw as Array)[0]), int((raw as Array)[1]))
	return Vector2i.ZERO


## The line on the biome's sign, or "" for an unknown id.
static func sign_text(id: StringName) -> String:
	return str(biome(id).get("sign", ""))


## When the biome's road lights up (step 9): {lab_level: n} and/or {audits: n}, all
## to be met. Empty means always open.
static func opens(id: StringName) -> Dictionary:
	var raw: Variant = biome(id).get("opens")
	return raw as Dictionary if raw is Dictionary else {}


## Whether a player at `lab_level` with `audits_done` audits behind them has reached
## the biome's step (biomes.md section 4). A hint only: it lights a road and clears a
## sign's next-step line, and blocks nothing. An unknown id is not open.
static func is_open(id: StringName, lab_level: int, audits_done: int) -> bool:
	if not has_biome(id):
		return false
	var need: Dictionary = opens(id)
	return (not need.has("lab_level") or lab_level >= int(need["lab_level"])) and (not need.has("audits") or audits_done >= int(need["audits"]))


## The one line a closed biome's sign adds, naming the next step, or "" when it is
## open. `audit_day` is the morning of the next audit (GameState.next_audit_day), 0 while
## the Compliance Zone sign keeps audits away.
static func next_step_text(id: StringName, lab_level: int, audits_done: int, audit_day: int) -> String:
	if not has_biome(id) or is_open(id, lab_level, audits_done):
		return ""
	var need: Dictionary = opens(id)
	if need.has("lab_level") and lab_level < int(need["lab_level"]):
		return "Lights up at lab level %d." % int(need["lab_level"])
	return ZoneSign.line("no_audits") if audit_day <= 0 else "Next: the auditor comes on morning %d." % audit_day


## The zone ids with a way in inside the biome, in table order.
static func zones(id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var raw: Variant = biome(id).get("entrances")
	if raw is Array:
		for entrance: Variant in raw as Array:
			out.append(StringName(str((entrance as Dictionary).get("zone", ""))))
	return out


## Where `zone`'s way in is inside biome `id`, or null when it is not placed.
static func entrance_at(id: StringName, zone: StringName) -> Variant:
	var raw: Variant = biome(id).get("entrances")
	if raw is Array:
		for entrance: Variant in raw as Array:
			var spot: Dictionary = entrance
			if str(spot.get("zone", "")) == String(zone):
				return _point(spot["at"]) if spot.get("at") is Array else null
	return null


## Which biome holds the ground at `at` (x, z in metres).
##
## The rule: the farm hub wins inside its reach, so the middle is always the
## farm. Outside it, the spoke biome whose reach covers the point wins, the
## nearest centre if more than one does. A point no reach covers is the open
## land and belongs to the "open" biome (the Badlands). Why this and not
## nearest-centre everywhere: biomes.md 2.2 says the land between the roads is
## Badlands, so the Badlands is whatever the others do not claim; and a plain
## nearest-centre rule would hand the far corners to whichever spoke is closest
## and make the sizes depend on how many biomes there are. Every point answers.
static func biome_at(at: Vector2) -> StringName:
	if not _loaded:
		rows()
	return _place_at(_places, at)


## The same rule over any list of rows, so a test can feed it a table.
static func at_in(table: Array, at: Vector2) -> StringName:
	return _place_at(places_of(table), at)


static func places_of(table: Array) -> Array[Place]:
	var out: Array[Place] = []
	for item: Variant in table:
		if not item is Dictionary:
			continue
		var row: Dictionary = item
		var place := Place.new()
		place.id = StringName(str(row.get("id", "")))
		place.role = str(row.get("role", ""))
		place.centre = _point(row.get("centre"))
		place.reach_m = _number(row.get("reach_m"))
		out.append(place)
	return out


static func _place_at(places: Array[Place], at: Vector2) -> StringName:
	var open_id: StringName = &""
	var best: StringName = &""
	var best_distance: float = INF
	for place: Place in places:
		var distance: float = at.distance_to(place.centre)
		var covers: bool = distance <= place.reach_m
		if place.role == "hub" and covers:
			return place.id
		if place.role == "open":
			open_id = place.id
		elif place.role == "spoke" and covers and distance < best_distance:
			best = place.id
			best_distance = distance
	return best if best != &"" else open_id


# --- Ground the markers sit on --------------------------------------------------

## Every built thing and solid rock a pad must keep off, as x, z, half-width x,
## half-width z. The rocks come from HillDressing.ROCKS, each as the square its
## longest side makes (a rock may stand any way).
static func spots(world_seed: int = GameState.world_seed) -> Array[Vector4]:
	var out: Array[Vector4] = SCENE_SPOTS.duplicate()
	var rocks: Dictionary[Vector2i, HillDressing.Rock] = HillDressing.rocks(world_seed)
	for at: Vector2i in rocks:
		var size: Vector3 = HillDressing.ROCK_SIZE_M[rocks[at]]
		var half: float = maxf(size.x, size.z) * 0.5
		out.append(Vector4(at.x, at.y, half, half))
	return out


## The height spread (highest less lowest) of the ground under a 4 by 4 m pad
## whose middle is `at`: every 1 m point of the 5 by 5 grid over the pad, read with
## Terrain.height (which blends between the 1 m points, so a middle that is not on
## a whole metre is read right) on the land as it is with no digging.
static func pad_spread_m(at: Vector2) -> float:
	var low: float = INF
	var high: float = -INF
	var none: Dictionary[Vector2i, int] = {}
	for dx: int in range(-2, 3):
		for dz: int in range(-2, 3):
			var h: float = Terrain.height(Vector2(at.x + dx, at.y + dz), none)
			low = minf(low, h)
			high = maxf(high, h)
	return high - low


## What is wrong with putting a rover pad (4 by 4 m) at `at`: the plot, built
## things and rocks, the relay road, and ground that is not near flat.
static func pad_problems(label: String, field: String, at: Vector2) -> Array[String]:
	var out: Array[String] = []
	var plot: float = PLOT_HALF_M + PLOT_CLEAR_M
	if absf(at.x) < plot and absf(at.y) < plot:
		out.append("%s: %s is on the farm plot" % [label, field])
	var reach_m: float = PAD_HALF_M + PAD_CLEAR_M
	for spot: Vector4 in spots():
		if absf(at.x - spot.x) < spot.z + reach_m and absf(at.y - spot.y) < spot.w + reach_m:
			out.append("%s: %s pad is on or too near the thing at (%s, %s)" % [label, field, spot.x, spot.y])
	var along: float = clampf(at.dot(Terrain.RELAY_WAY), 0.0, Terrain.RELAY.length())
	var road_gap: float = at.distance_to(Terrain.RELAY_WAY * along)
	if road_gap < Terrain.ROAD_LEVEL_M + PAD_HALF_M * sqrt(2.0):
		out.append("%s: %s pad is %.1f m from the relay road, inside its %d m level strip" % [label, field, road_gap, int(Terrain.ROAD_LEVEL_M)])
	var spread: float = pad_spread_m(at)
	if spread > PAD_SPREAD_MAX_M:
		out.append("%s: %s pad ground varies by %.2f m, over the %.2f m limit" % [label, field, spread, PAD_SPREAD_MAX_M])
	return out


# --- The check ------------------------------------------------------------------

## What is wrong with a list of rows: one line each, empty when it is sound.
## Types are checked with JSON in mind (numbers arrive as floats).
static func problems(table: Array) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	var roles: Dictionary = {}
	var sound: Array[Dictionary] = []
	for i: int in table.size():
		if not table[i] is Dictionary:
			out.append("row %d is not an object" % i)
			continue
		var row: Dictionary = table[i]
		var label: String = _label(row, i)
		if typeof(row.get("role")) == TYPE_STRING:
			roles[row["role"]] = int(roles.get(row["role"], 0)) + 1
		var before: int = out.size()
		for field: String in FIELDS:
			if not row.has(field):
				out.append("%s: missing %s" % [label, field])
			elif not _type_ok(row[field], int(FIELDS[field])):
				out.append("%s: %s has the wrong type" % [label, field])
		if typeof(row.get("id")) == TYPE_STRING:
			if str(row["id"]).strip_edges().is_empty():
				out.append("row %d: empty id" % i)
			elif seen.has(row["id"]):
				out.append("%s: duplicate id" % label)
			seen[row["id"]] = true
		if out.size() > before:
			continue
		out.append_array(_row_problems(label, row))
		sound.append(row)
	for role: String in ["hub", "open"]:
		if int(roles.get(role, 0)) != 1:
			out.append("the table needs exactly one %s row, not %d" % [role, int(roles.get(role, 0))])
	# Only when every row is sound can the points be asked where they fall.
	if out.is_empty():
		out.append_array(_table_problems(sound))
	return out


## The name a row goes by in a message.
static func _label(row: Dictionary, index: int) -> String:
	var id: Variant = row.get("id")
	if id is String and not (id as String).strip_edges().is_empty():
		return id
	return "row %d" % index


static func _row_problems(label: String, row: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if not ROLES.has(str(row["role"])):
		out.append("%s: unknown role %s" % [label, row["role"]])
	if str(row["name"]).strip_edges().is_empty():
		out.append("%s: empty name" % label)
	if str(row["sign"]).strip_edges().is_empty():
		out.append("%s: empty sign" % label)
	if float(row["reach_m"]) <= 0.0:
		out.append("%s: reach_m must be above 0" % label)
	if not Color.html_is_valid(str(row["tint"])):
		out.append("%s: tint %s is not a colour" % [label, row["tint"]])
	if not Color.html_is_valid(str(row["ground_tint"])):
		out.append("%s: ground_tint %s is not a colour" % [label, row["ground_tint"]])
	out.append_array(_band_problems(label, row["band"]))
	for field: String in ["centre", "marker"]:
		out.append_array(_point_problems(label, field, row[field]))
	out.append_array(_opens_problems(label, row))
	# Slice 335: the roads are the path network's (data/station_layout.json), not the rows'.
	for field: String in ["road", "branches"]:
		if row.has(field):
			out.append("%s: %s belongs to the path network now (data/station_layout.json)" % [label, field])
	var bearing: Variant = row.get("bearing_deg")
	if str(row["role"]) == "hub":
		if bearing != null:
			out.append("%s: the hub has no bearing_deg" % label)
	elif bearing == null or (typeof(bearing) != TYPE_FLOAT and typeof(bearing) != TYPE_INT):
		out.append("%s: a spoke or open biome needs a bearing_deg" % label)
	elif float(bearing) < 0.0 or float(bearing) >= 360.0:
		out.append("%s: bearing_deg %s must be from 0 up to 360" % [label, bearing])
	for i: int in (row["entrances"] as Array).size():
		out.append_array(_entrance_problems(label, i, (row["entrances"] as Array)[i]))
	if row.has("density"):
		out.append_array(_density_problems(label + " density", row))
	return out


static func _density_problems(label: String, row: Dictionary) -> Array[String]:
	var raw: Variant = row["density"]
	var out: Array[String] = DensityData.problems(label, raw, true)
	if not out.is_empty():
		return out
	var block: Dictionary = raw
	var middle: Vector2 = _point(row["centre"])
	var limit: float = float(row["reach_m"]) + EDGE_MARGIN_M
	var shapes: Array[Dictionary] = DensityData.areas(block)
	shapes.append_array(DensityData.lanes(block))
	shapes.append_array(DensityData.pockets(block))
	shapes.append_array(DensityData.clearings(block))
	for shape: Dictionary in shapes:
		if shape.has("at"):
			_check_density_reach(out, label, shape["id"], shape["at"], middle, limit)
		elif shape.has("points"):
			for point: Vector2 in shape["points"]:
				_check_density_reach(out, label, shape["id"], point, middle, limit)
	return out


static func _check_density_reach(out: Array[String], label: String, id: String, point: Vector2, middle: Vector2, limit: float) -> void:
	if point.distance_to(middle) > limit:
		out.append("%s: %s point %s is outside the biome's reach" % [label, id, point])


## "opens" names only lab_level (1 to 99) and audits (1 or more), whole numbers;
## the hub's is empty.
static func _opens_problems(label: String, row: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var need: Dictionary = row["opens"]
	if str(row["role"]) == "hub" and not need.is_empty():
		out.append("%s: the hub is always open" % label)
	for key: Variant in need.keys():
		var value: Variant = need[key]
		if not OPENS_KEYS.has(str(key)):
			out.append("%s: opens has an unknown key %s" % [label, key])
		elif (typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT) or float(value) != floorf(float(value)):
			out.append("%s: opens %s must be a whole number" % [label, key])
		elif int(value) < 1 or (str(key) == "lab_level" and int(value) > LEVEL_MAX):
			out.append("%s: opens %s %s is out of range" % [label, key, value])
	return out


static func _entrance_problems(label: String, index: int, entrance: Variant) -> Array[String]:
	var out: Array[String] = []
	if not entrance is Dictionary or not (entrance as Dictionary).has("zone") or not (entrance as Dictionary).has("at"):
		out.append("%s: entrance %d must be {zone, at}" % [label, index])
		return out
	var spot: Dictionary = entrance
	if not spot["zone"] is String or not ZoneData.has_zone(StringName(spot["zone"] as String)):
		out.append("%s: entrance %d zone %s is not a zones.json id" % [label, index, spot["zone"]])
	if spot["at"] != null:
		out.append_array(_point_problems(label, "entrance %d at" % index, spot["at"]))
	return out


static func _type_ok(value: Variant, want: int) -> bool:
	if want == TYPE_FLOAT:
		return typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT
	return typeof(value) == want


## A point is [x, z]: two numbers, inside the land (a marker, inside the edge
## margin too).
static func _point_problems(label: String, field: String, raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if not raw is Array or (raw as Array).size() != 2:
		out.append("%s: %s must be [x, z]" % [label, field])
		return out
	for part: Variant in raw as Array:
		if typeof(part) != TYPE_FLOAT and typeof(part) != TYPE_INT:
			out.append("%s: %s must be two numbers" % [label, field])
			return out
	var is_marker: bool = field == "marker"
	var limit: float = Terrain.HALF_M - (EDGE_MARGIN_M if is_marker else 0.0)
	var p: Vector2 = _point(raw)
	if absf(p.x) > limit or absf(p.y) > limit:
		var rule: String = "%d m land's %d m edge margin" % [int(Terrain.HALF_M * 2.0), int(EDGE_MARGIN_M)] if is_marker else "%d m land" % int(Terrain.HALF_M * 2.0)
		out.append("%s: %s (%s, %s) is outside the %s" % [label, field, p.x, p.y, rule])
	return out


static func _band_problems(label: String, raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if (raw as Array).size() != 2:
		out.append("%s: band must be [min, max]" % label)
		return out
	for edge: Variant in raw as Array:
		if (typeof(edge) != TYPE_FLOAT and typeof(edge) != TYPE_INT) or float(edge) != floorf(float(edge)):
			out.append("%s: band edges must be whole levels" % label)
			return out
	var lo: int = int((raw as Array)[0])
	var hi: int = int((raw as Array)[1])
	if lo > hi or lo < LEVEL_MIN or hi > LEVEL_MAX:
		out.append("%s: band %d to %d must have min <= max within %d to %d" % [label, lo, hi, LEVEL_MIN, LEVEL_MAX])
	return out


## The rules that need the whole table: zones claimed once, where every centre,
## marker and entrance falls and what they sit on, and whether a biome's centre
## lies on its bearing.
static func _table_problems(table: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	var claimed: Dictionary = {}
	var pads: Array[Dictionary] = []
	for row: Dictionary in table:
		var id: String = str(row["id"])
		out.append_array(_place_problems(id, row, table))
		for entrance: Dictionary in row["entrances"]:
			var zone: String = str(entrance["zone"])
			if claimed.has(zone):
				out.append("%s: zone %s is also an entrance of %s" % [id, zone, claimed[zone]])
			claimed[zone] = id
		pads.append({"id": id, "at": _point(row["marker"])})
	for row: Dictionary in table:
		for entrance: Dictionary in row["entrances"]:
			if entrance["at"] == null:
				continue
			var at: Vector2 = _point(entrance["at"])
			for pad: Dictionary in pads:
				var m: Vector2 = pad["at"]
				if absf(at.x - m.x) < PAD_HALF_M + PAD_CLEAR_M and absf(at.y - m.y) < PAD_HALF_M + PAD_CLEAR_M:
					out.append("%s: marker is on the %s entrance of %s" % [pad["id"], entrance["zone"], row["id"]])
	for i: int in pads.size():
		for j: int in range(i + 1, pads.size()):
			var a: Vector2 = pads[i]["at"]
			var b: Vector2 = pads[j]["at"]
			if absf(a.x - b.x) < PAD_HALF_M * 2.0 + PAD_CLEAR_M and absf(a.y - b.y) < PAD_HALF_M * 2.0 + PAD_CLEAR_M:
				out.append("%s: marker is on the marker of %s" % [pads[i]["id"], pads[j]["id"]])
	return out


static func _place_problems(label: String, row: Dictionary, table: Array) -> Array[String]:
	var out: Array[String] = []
	var id := StringName(label)
	var marker_at: Vector2 = _point(row["marker"])
	out.append_array(pad_problems(label, "marker", marker_at))
	var centre_at: Vector2 = _point(row["centre"])
	for spot: Vector4 in spots():
		if absf(centre_at.x - spot.x) < spot.z and absf(centre_at.y - spot.y) < spot.w:
			out.append("%s: centre is on the thing at (%s, %s)" % [label, spot.x, spot.y])
	if at_in(table, centre_at) != id:
		out.append("%s: its own centre falls in %s" % [label, at_in(table, centre_at)])
	if at_in(table, marker_at) != id:
		out.append("%s: its marker falls in %s" % [label, at_in(table, marker_at)])
	for entrance: Dictionary in row["entrances"]:
		if entrance["at"] == null:
			continue
		var at: Vector2 = _point(entrance["at"])
		if at_in(table, at) != id:
			out.append("%s: its %s entrance falls in %s" % [label, entrance["zone"], at_in(table, at)])
	if str(row["role"]) != "hub":
		var actual: float = fposmod(rad_to_deg(atan2(centre_at.x, -centre_at.y)), 360.0)
		var gap: float = absf(fposmod(float(row["bearing_deg"]) - actual + 180.0, 360.0) - 180.0)
		if gap > BEARING_SLACK_DEG:
			out.append("%s: bearing_deg %s is %d degrees off its centre's bearing %d" % [label, row["bearing_deg"], int(gap), int(actual)])
	return out


static func _point(raw: Variant) -> Vector2:
	if raw is Array and (raw as Array).size() == 2:
		return Vector2(_number((raw as Array)[0]), _number((raw as Array)[1]))
	return Vector2.ZERO


## A number out of JSON, or 0 for anything else (null, text), so a reader never
## trips on a bad value.
static func _number(raw: Variant) -> float:
	return float(raw) if typeof(raw) == TYPE_FLOAT or typeof(raw) == TYPE_INT else 0.0
