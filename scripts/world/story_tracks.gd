class_name StoryTracks
extends Node3D
## Worn wheel tracks from the roads out to the seven places the stories take you: two sandy ruts
## that leave a road at a fork and thin out at the place's own door. Ryan, Dec 13: "in game paths
## just randomly start and end". The roads all end at something; these places had nothing.
## Only drawn. Not in PathNetwork: digging, building, rocks and driving stay as they are, and
## nothing is saved or sent. A track is there once its place is (is_open), never before, and not
## while finding the place is the puzzle: quest_places.json's "finds" has the knocking pipe.
## Its way is worked out from the world seed and what is open, so every screen in the same look
## draws the same one. It goes round water, steep ground, rocks and buildings, and in the cute
## look also round the decorations only that look has. With no clean way there is no track.
## Where the ground is dug or built on, that piece of it is left out.
## Every number here is a [PLACEHOLDER].

## The places, nearest the road first: the well's track leaves the claim's, the bridge's the hatch's.
const IDS: Array[String] = ["camp", "claim", "well", "hatch", "bridge", "house", "ship"]
const AFTER: Dictionary[String, String] = {"well": "claim", "bridge": "hatch"}
## Where a track leaves the roads, best first: [road from, road to, metres back from the `to` end].
const FORKS: Dictionary[String, Array] = {
	"camp": [["gate_west", "polar_gate", 0.0], ["gate_west", "polar_gate", 9.0]],
	"claim": [["gate_west", "polar_gate", 0.0]],
	"hatch": [["east_hub", "colony_ruin", 0.0]],
	"house": [["science_hub", "frost_gate", 20.0], ["science_hub", "frost_gate", 29.0]],
	"ship": [["gate_north", "frost_gate", 0.0], ["frost_gate", "frost_flats", 3.0]],
}

## Half the way between the ruts' middles, half a rut's width, and the soft edge outside it.
const GAUGE_HALF_M: float = 0.72
const RUT_HALF_M: float = 0.15
const SOFT_M: float = 0.16
## The cute look presses the ruts into the ground: shade and light on what lies there, this far to each side.
const PRESSED_HALF_M: float = 0.42
## Beside a road the pressed marks thin out over this strip and are gone at its sandy edge, m from the drawn path.
const ROAD_FADE_FROM_M: float = 0.15
const ROAD_FADE_TO_M: float = 0.70
const PRESSED_SHADER: Shader = preload("res://assets/shaders/pressed_shade.gdshader")
## From the middle line to the outer edge of a rut.
const HALF_M: float = GAUGE_HALF_M + RUT_HALF_M + SOFT_M
const STEP_M: float = 0.6
const LIFT_M: float = 0.05
## The start comes out from under the road; the end thins out.
const FADE_IN_M: float = 1.5
const FADE_OUT_M: float = 4.5
const ALPHA: float = 0.42
const CUTE_TINT := Color("#d9c9a0")
const CLASSIC_TINT := Color("#a08a66")
## The line sways this much, over about this far, so it looks driven and not surveyed.
const SWAY_M: float = 0.45
const SWAY_LONG_M: float = 17.0
const BEND_M: float = 7.0

## The search looks this far outside the box round both ends, on points 1 m apart.
const MARGIN_M: float = 16.0
## Clutter a rover rolls past (shrubs, frost) is gone round unless that is this much longer.
const CLUTTER_COST: float = 4.0
## Ground beside a road, a building or a rock.
const BESIDE_COST: float = 1.4
## A way up to this many times the straight line is taken at once; else the next fork is tried too.
const STRAIGHT: float = 1.35
## A way longer than this many times the straight line, and this much more, is no way.
const DETOUR: float = 1.6
const DETOUR_M: float = 15.0
## A track may lie on road ground only this near its fork.
const FORK_ZONE_M: float = 9.0
## Dressing smaller than this may stand on a track.
const SMALL_M: float = 0.5
const WELL_FRONT_M: float = 4.4
## How far the first and the last free point may be from the fork and from the door.
const FORK_GAP_M: float = 2.9
const DOOR_GAP_M: float = 8.0
const SHORE_M: float = 2.5
const CLEAR_M: float = HALF_M + 0.1

static var _pressed: ShaderMaterial

var _seed: int = 0
var _doors: Dictionary[String, Vector2] = {}
var _lines: Dictionary[String, PackedVector2Array] = {}
var _seen: Dictionary[String, Array] = {}  # What was dug and built by each track when it was drawn.
var _todo: Array[String] = []
var _ground: Clear
var _queued: bool = false


# --- The places ----------------------------------------------------------------------

## Whether `farm` (the GameState) has the place, as its own script shows it.
static func is_open(id: String, farm: Node) -> bool:
	match id:
		"camp":
			return farm.groundfall_stage != ""
		"claim":
			return farm.claim_stage != ""  # Roz's patch always stands there; her call opens it.
		"well":
			return is_open("claim", farm) and WellRig.has_rig(farm.well_state)
		"hatch":
			return SticksCase.is_open(farm)  # Not from the call on: following the knocking is the hunt.
		"bridge":
			return is_open("hatch", farm) and farm.bridge_stage != ""
		"house":
			return farm.quiet_stage != ""
		"ship":
			return SecondCase.open(farm)
	return false


## Where the place's track ends: the open ground in front of its door or sign.
static func door(id: String, farm: Node) -> Vector2:
	var front: Vector2 = Vector2.from_angle(deg_to_rad(ClaimPatch.FACE_VIEW_DEG - 90.0))
	match id:
		"camp":
			return GroundfallCase.CENTER + Vector2(0.0, 2.6)
		"claim":
			return ClaimCase.BOARD_AT + front * 2.2
		"well":
			return Vector2(float(farm.well_state.site[0]), float(farm.well_state.site[1])) + front * WELL_FRONT_M
		"hatch":
			return SticksCase.DOOR_AT
		"bridge":
			return Vector2(SticksBridge.DECK_X, SticksBridge.deck_rect().end.y + 1.0)
		"house":
			return QuietCase.DOOR_AT
		"ship":
			return SecondCase.LANDING + Vector2(-1.2, 6.0)
	return Vector2.INF


## Every open place and its door.
static func doors(farm: Node) -> Dictionary[String, Vector2]:
	var out: Dictionary[String, Vector2] = {}
	for id: String in IDS:
		if is_open(id, farm):
			out[id] = door(id, farm)
	return out


## What stands by a door, as circles (x, z, radius). The well stands wherever it was drilled.
static func _things(id: String, at: Vector2) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var add: Callable = func(spot: Vector2, radius: float) -> void: out.append(Vector3(spot.x, spot.y, radius))
	match id:
		"camp":
			add.call(GroundfallCamp.POD_AT, 1.8)
			add.call(GroundfallCamp.SHELTER_AT, 1.7)
			add.call(GroundfallCamp.PLANTER_AT, 1.2)
			add.call(GroundfallCamp.TOOLBOX_AT, 0.4)
			add.call(GroundfallCamp.LINE_AT, 1.2)
			add.call(RingCase.RADIO_AT, 0.4)
		"claim":
			add.call(ClaimCase.ROVER_AT, 3.4)
			add.call(ClaimCase.BOARD_AT, 1.4)
			add.call(ClaimCase.FLAG_AT, 0.9)
			add.call(ClaimCase.ROZ_AT, 0.5)
			add.call(ClaimCase.POST_AT, 0.5)
		"well":
			add.call(at - Vector2.from_angle(deg_to_rad(ClaimPatch.FACE_VIEW_DEG - 90.0)) * WELL_FRONT_M, 2.8)
		"hatch", "bridge":
			add.call(BShiftHatch.ROCK_AT, 1.9)
			add.call(BShiftHatch.PIPE_AT, 0.6)
			add.call(SticksCase.HATCH_AT, 1.0)
			add.call(SticksBridge.HUT_AT, 1.7)
			add.call(BridgeCase.TABLE_AT, 1.1)
			for z: float in range(int(SticksBridge.SPAN_SOUTH), int(SticksBridge.SPAN_NORTH + SticksBridge.RAMP_M) + 1, 2):
				add.call(Vector2(SticksBridge.DECK_X, z), SticksBridge.DECK_HALF_X)
		"house":
			add.call(QuietHouseDoor.HOUSE_AT, 2.9)
		"ship":
			add.call(SecondCase.LANDING, 3.0)
			for who: String in SecondCase.CREW:
				add.call(SecondCase.spot(who), 0.6)
			add.call(StarCase.SHIP_STAND, 0.6)
			add.call(PingCase.CASE_AT, 0.6)
			add.call(LiarCase.BOARD_AT, 1.0)
			add.call(NanaCase.RADIO_AT, 1.0)
			add.call(SomewhereCase.STONE_AT, SomewhereCase.STONE_HALF_M)
			add.call(SomewhereCase.KEEP_AT, 1.75)
	return out


# --- The way there -------------------------------------------------------------------

## Every open place's track on `world_seed`, from its road to its door; empty for one with no
## clean way. `open` is what doors() gives, `dressing` what a look adds (x, z, radius).
static func plan(world_seed: int, open: Dictionary[String, Vector2], dressing: Array[Vector3] = []) -> Dictionary[String, PackedVector2Array]:
	var out: Dictionary[String, PackedVector2Array] = {}
	var ground := Clear.new(world_seed, open, dressing)
	for id: String in IDS:
		if open.has(id):
			out[id] = _way(id, open[id], out, ground)
	return out


static func _way(id: String, to: Vector2, earlier: Dictionary[String, PackedVector2Array], ground: Clear) -> PackedVector2Array:
	var best := PackedVector2Array()
	for from: Vector2 in _starts(id, to, earlier):
		var line: PackedVector2Array = _search(from, to, ground)
		if line.is_empty() or line.size() * STEP_M > from.distance_to(to) * DETOUR + DETOUR_M:
			continue
		if best.is_empty() or line.size() < best.size():
			best = line
		if line.size() * STEP_M <= from.distance_to(to) * STRAIGHT:
			break  # Straight enough: no need to try the next fork.
	return best


## The points the track may leave from: its forks, or the track it carries on from, before
## that one starts to fade.
static func _starts(id: String, to: Vector2, earlier: Dictionary[String, PackedVector2Array]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if AFTER.has(id):
		var trunk: PackedVector2Array = earlier.get(AFTER[id], PackedVector2Array())
		var best: float = INF
		for i: int in trunk.size() - ceili(FADE_OUT_M / STEP_M):
			var gap: float = trunk[i].distance_to(to)
			if gap < best:
				best = gap
				out = [trunk[i]]
		return out
	for fork: Array in FORKS[id]:
		var line: Array[Vector2] = PathNetwork.leg(fork[0], fork[1])
		line.reverse()
		var left: float = fork[2]
		for i: int in line.size() - 1:
			var run: float = line[i].distance_to(line[i + 1])
			if left <= run:
				out.append(line[i].move_toward(line[i + 1], left))
				break
			left -= run
	return out


static func _search(from: Vector2, to: Vector2, ground: Clear) -> PackedVector2Array:
	var edge: int = floori((Terrain.HALF_M - 4.0) / Terrain.CELL_M)
	var low: Vector2i = Terrain.cell_at(from.min(to) - Vector2.ONE * MARGIN_M).clampi(-edge, edge)
	var high: Vector2i = Terrain.cell_at(from.max(to) + Vector2.ONE * MARGIN_M).clampi(-edge, edge)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(low * Terrain.CELL_M, (high - low) * Terrain.CELL_M)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var square := Rect2i(0, 0, Terrain.CELL_M, Terrain.CELL_M)
	for z: int in range(low.y, high.y):
		for x: int in range(low.x, high.x):
			var cell := Vector2i(x, z)
			square.position = cell * Terrain.CELL_M
			var kind: int = ground.cell_kind(cell)
			if kind == Clear.OPEN:
				continue
			grid.fill_weight_scale_region(square, CLUTTER_COST if ground.has_clutter(cell) else BESIDE_COST)
			if kind == Clear.ASK:
				for n: int in 4:
					var spot: Vector2i = square.position + Vector2i(n & 1, n >> 1)
					if not ground.is_free(Vector2(spot), from):
						grid.set_point_solid(spot)
	var start: Vector2i = _open_cell(grid, from, FORK_GAP_M)
	var end: Vector2i = _open_cell(grid, to, DOOR_GAP_M)
	if start == Vector2i.MAX or end == Vector2i.MAX:
		return PackedVector2Array()
	var way: PackedVector2Array = grid.get_point_path(start, end)
	if way.size() < 3:
		return PackedVector2Array()
	way[0] = from
	if to.distance_to(Vector2(end)) <= FORK_GAP_M:
		way[-1] = to  # Else something stands before the door, and the track ends by it.
	return _swayed(_rounded(_pulled(way, grid), grid), grid)


## The free point nearest to `at`, within `within_m`; MAX for none.
static func _open_cell(grid: AStarGrid2D, at: Vector2, within_m: float) -> Vector2i:
	var best := Vector2i.MAX
	var best_m: float = within_m + 0.001
	var reach: int = ceili(within_m)
	for z: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			var cell := Vector2i(at.round()) + Vector2i(x, z)
			var gap: float = at.distance_to(Vector2(cell))
			if gap < best_m and grid.is_in_boundsv(cell) and not grid.is_point_solid(cell):
				best = cell
				best_m = gap
	return best


static func _is_open_point(grid: AStarGrid2D, at: Vector2) -> bool:
	var cell := Vector2i(at.round())
	return grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)


## What the straight line costs, by the metre; INF where something is in the way.
static func _cost(grid: AStarGrid2D, a: Vector2, b: Vector2) -> float:
	var steps: int = maxi(1, ceili(a.distance_to(b) * 2.0))
	var sum: float = 0.0
	for i: int in range(1, steps):
		var cell := Vector2i(a.lerp(b, float(i) / steps).round())
		if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
			return INF
		sum += grid.get_point_weight_scale(cell)
	return sum * a.distance_to(b) / steps


## The same way with every corner left out that can be cut without going through more clutter.
static func _pulled(way: PackedVector2Array, grid: AStarGrid2D) -> PackedVector2Array:
	var spent := PackedFloat32Array([0.0])
	for i: int in range(1, way.size()):
		spent.append(spent[i - 1] + way[i - 1].distance_to(way[i]) * grid.get_point_weight_scale(Vector2i(way[i].round())))
	var out := PackedVector2Array([way[0]])
	var at: int = 0
	while at < way.size() - 1:
		# Double the reach while the line stays free, then close in on the last one that is.
		var good: int = at + 1
		var reach: int = 2
		while at + reach < way.size() and _cost(grid, way[at], way[at + reach]) <= spent[at + reach] - spent[at] + 1.0:
			good = at + reach
			reach *= 2
		var bad: int = mini(at + reach, way.size())
		while bad - good > 1:
			@warning_ignore("integer_division")
			var middle: int = (good + bad) / 2
			if _cost(grid, way[at], way[middle]) <= spent[middle] - spent[at] + 1.0:
				good = middle
			else:
				bad = middle
		out.append(way[good])
		at = good
	return out


## Wide bends for corners, as points STEP_M apart.
static func _rounded(way: PackedVector2Array, grid: AStarGrid2D) -> PackedVector2Array:
	var bent := PackedVector2Array([way[0]])
	for i: int in range(1, way.size() - 1):
		var corner: Vector2 = way[i]
		var trim: float = minf(BEND_M, 0.48 * minf(corner.distance_to(way[i - 1]), corner.distance_to(way[i + 1])))
		var arc := PackedVector2Array([corner])
		for halving: int in 3:
			var a: Vector2 = corner.move_toward(way[i - 1], trim)
			var b: Vector2 = corner.move_toward(way[i + 1], trim)
			var tried := PackedVector2Array()
			for k: int in 9:
				var t: float = k / 8.0
				var at: Vector2 = a.lerp(corner, t).lerp(corner.lerp(b, t), t)
				if not _is_open_point(grid, at):
					break
				tried.append(at)
			if tried.size() == 9:
				arc = tried
				break
			trim *= 0.5
		bent.append_array(arc)
	bent.append(way[-1])
	var out := PackedVector2Array([bent[0]])
	var need: float = STEP_M
	for i: int in bent.size() - 1:
		var along: float = 0.0
		var run: float = bent[i].distance_to(bent[i + 1])
		while run - along >= need:
			along += need
			out.append(bent[i].move_toward(bent[i + 1], along))
			need = STEP_M
		need -= run - along
	if out[-1].distance_to(bent[-1]) > 0.05:
		out.append(bent[-1])
	return out


## A gentle sway where there is room for it, evened out so it never starts with a kink.
static func _swayed(way: PackedVector2Array, grid: AStarGrid2D) -> PackedVector2Array:
	var last: int = way.size() - 1
	var amounts := PackedFloat32Array()
	var sides := PackedVector2Array()
	for i: int in way.size():
		var side: Vector2 = (way[mini(i + 1, last)] - way[maxi(i - 1, 0)]).normalized().orthogonal()
		var room: bool = _is_open_point(grid, way[i] + side * (SWAY_M + 1.0)) and _is_open_point(grid, way[i] - side * (SWAY_M + 1.0))
		sides.append(side)
		amounts.append(SWAY_M * minf(1.0, minf(i, last - i) * STEP_M / 8.0) if room else 0.0)
	# The least over a window and then its mean: nothing at all by a rock, and no step on the way there.
	const WINDOW: int = 8
	var least := PackedFloat32Array()
	for i: int in way.size():
		var low: float = SWAY_M
		for k: int in range(-WINDOW, WINDOW + 1):
			low = minf(low, amounts[clampi(i + k, 0, last)])
		least.append(low)
	var out: PackedVector2Array = way.duplicate()
	for i: int in range(1, last):
		var sum: float = 0.0
		for k: int in range(-WINDOW, WINDOW + 1):
			sum += least[clampi(i + k, 0, last)]
		out[i] = way[i] + sides[i] * sin(i * STEP_M * TAU / SWAY_LONG_M) * sum / (WINDOW * 2 + 1)
	return out


## The ground a track may lie on, for one seed and what is open on it. Buried things (ore, reference blocks) are not asked about: a track that
## went round one would show where it is.
class Clear:
	enum { OPEN, CLUTTER, ASK }
	## Cells by a landmark, a road, a pad, water or a slope, with a wide margin: is_free looks closer.
	var _kept: Dictionary[Vector2i, bool]
	## Cells by the seed's plants, vents and frost: they cost more, and what is solid is in _boxes.
	var _soft: Array[Dictionary] = []
	## Grown by half a track's width: what stands on each cell.
	var _boxes: Dictionary[Vector2i, Array] = {}
	var _circles: Array[Vector3] = []
	## Slopes asked about so far. The land is the same on every farm, so they are kept.
	static var _steep: Dictionary[Vector2i, bool] = {}

	func _init(world_seed: int, open: Dictionary[String, Vector2], dressing: Array[Vector3] = []) -> void:
		PathNetwork.paths()  # The first look at the paths can empty the lists below.
		_kept = SurfaceScatter._fixed_for_driving()
		_soft = [SurfaceScatter._layout_cells(world_seed), SurfaceScatter._frost_cells(world_seed)]
		for spot: Vector4 in BiomeData.spots(world_seed):
			_box(Vector2(spot.x, spot.y), Vector2(spot.z, spot.w))
		for foot: Rect2 in FrostDressing.feature_footprints(world_seed).values() + WonkyColony.footprints():
			_box(foot.get_center(), foot.size * 0.5)
		for vent: Vector2 in BasaltDressing.spots(world_seed):
			_box(vent, Vector2.ONE * BasaltDressing.VENT_HALF_M)
		for prop: Dictionary in BigScatter.props(world_seed):
			var size: Vector3 = prop["size"]
			_box(prop["at"], Vector2(size.x, size.z) * 0.5)
		for prop: Dictionary in EnvScatter.permanent_props(world_seed):
			_box(prop["at"], Vector2.ONE * 0.8 * float(prop["scale"]))
		# The mast, and the storm beacons with the ring of clear ground round each.
		EnvScatter.reserved_cells(world_seed)
		for at: Vector2 in EnvScatter._spots:
			_box(at, Vector2.ONE * EnvScatter.PROP_CLEAR_M)
		var boulders: Dictionary[StringName, Vector2] = FarmBoulders.layout(world_seed)
		for id: StringName in boulders:
			_box(boulders[id], FarmBoulders.half_size(id))
		# Built things a fork may stand by: the landmarks and the zones' gates.
		for feet: Dictionary in [FrostDressing.landmark_footprints(), LandingDressing.landmark_footprints(),
				BasaltDressing.landmark_footprints(), FarmYard.landmark_footprints(), LabQuarterDressing.landmark_footprints(),
				RelayArchLandmarks.landmark_footprints(), MaybeShed.landmark_footprints(),
				RiverPumpSite.landmark_footprints(), SurveyPins.landmark_footprints(), BurrowEndDoor.landmark_footprints(),
				{"plot": Rect2(Vector2.ONE * -BiomeData.PLOT_HALF_M, Vector2.ONE * BiomeData.PLOT_HALF_M * 2.0),
				"yard": GroundfallCamp.YARD, "gap": SticksBridge.footprint().grow_side(SIDE_BOTTOM, -3.0)}]:
			for foot: Rect2 in feet.values():
				_box(foot.get_center(), foot.size * 0.5)
		# The ruin's rock alone: the track to the hatch goes on past its parking place, where the road ends.
		for block: Array in ColonyRuin.OUTCROP_BLOCKS:
			_box(ColonyRuin.ENTRANCE_AT + Vector2(block[1].x, block[1].z), Vector2(block[0].x, block[0].z) * 0.5)
		for gate: Vector3 in BigScatter.surface_ways_in():
			_box(Vector2(gate.x, gate.z), Vector2.ONE * BiomeData.PAD_HALF_M)
		# Signs and lamps, where this look draws them.
		var cute: bool = CuteLook.enabled()
		for entry: Dictionary in ExitSignposts.signs():
			_box(DrawnPosts.exit_sign(entry) if cute else entry["at"], Vector2.ONE * 0.6)
		for id: StringName in RoadLamps.lamp_ids():
			for at: Vector2 in DrawnPosts.lamps(id) if cute else RoadLamps.spots(id):
				_box(at, Vector2.ONE * 0.4)
		for id: String in ["camp", "claim", "hatch", "house", "ship"]:
			_circles.append_array(StoryTracks._things(id, Vector2.ZERO))
		if open.has("well"):
			_circles.append_array(StoryTracks._things("well", open["well"]))
		for piece: Vector3 in dressing:
			if piece.z >= SMALL_M:
				_box(Vector2(piece.x, piece.y), Vector2.ONE * piece.z * 0.8)  # The radius reaches its corners.
		for thing: Vector3 in _circles:  # Marks their cells; is_free then asks the circle itself.
			_mark(Rect2(thing.x, thing.y, 0.0, 0.0).grow(thing.z + CLEAR_M), Rect2())

	func _box(at: Vector2, half: Vector2) -> void:
		var box: Rect2 = LandmarkDressing.footprint(at, half + Vector2.ONE * CLEAR_M)
		_mark(box, box)

	func _mark(reach: Rect2, box: Rect2) -> void:
		var last: Vector2i = Terrain.cell_at(reach.end)
		var first: Vector2i = Terrain.cell_at(reach.position)
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				(_boxes.get_or_add(Vector2i(x, z), []) as Array).append(box)

	## Whether all, some (ASK) or none of a cell is free.
	func cell_kind(cell: Vector2i) -> int:
		if _kept.has(cell) or _boxes.has(cell):
			return ASK
		return CLUTTER if has_clutter(cell) else OPEN

	func has_clutter(cell: Vector2i) -> bool:
		return _soft[0].has(cell) or _soft[1].has(cell)

	## Whether the middle of a track that starts at `from` may be at `at`.
	func is_free(at: Vector2, from: Vector2) -> bool:
		var cell: Vector2i = Terrain.cell_at(at)
		for box: Rect2 in _boxes.get(cell, []):
			if box.has_point(at):
				return false
			if not box.has_area():
				for thing: Vector3 in _circles:
					if Vector2(thing.x, thing.y).distance_squared_to(at) < (thing.z + CLEAR_M) * (thing.z + CLEAR_M):
						return false
		if not _kept.has(cell):
			return true
		if WestRiver.shore_m(at) < SHORE_M or Terrain.wash_out(at) < 1.35 or PuckerLake.barren(at):
			return false
		if at.distance_squared_to(from) > FORK_ZONE_M * FORK_ZONE_M and (BiomeData.is_road_cell(cell)
				or BiomeData.is_plaza_cell(cell) or BiomeMarkers.is_pad_cell(cell) or BiomeMarkers.is_blocked_cell(cell)):
			return false
		if not _steep.has(cell):
			_steep[cell] = SurfaceScatter._rough_ground(cell, Terrain.PAD_STEP_M)
		return not _steep[cell]


# --- The drawing ---------------------------------------------------------------------

func _ready() -> void:
	name = "StoryTracks"
	for changed: Signal in [GameState.groundfall_changed, GameState.claim_changed, GameState.well_changed,
			GameState.sticks_changed, GameState.quiet_changed, GameState.second_changed, GameState.quests_changed,
			GameState.farm_loaded, GameState.world_seed_changed]:
		changed.connect(_queue)
	for edited: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed]:
		edited.connect(_on_edited)
	refresh()


func _queue() -> void:
	if not _queued:
		_queued = true
		refresh.call_deferred()


## Looks at what is open now and, if that is new, lays the tracks again, a piece each frame.
func refresh() -> void:
	_queued = false
	var open: Dictionary[String, Vector2] = doors(GameState)
	if open == _doors and _seed == GameState.world_seed:
		return
	_doors = open
	_seed = GameState.world_seed
	_lines.clear()
	_ground = null
	_todo.clear()
	for id: String in IDS:
		if _doors.has(id):
			_todo.append(id)
		else:
			_drop(id)
	set_process(not _todo.is_empty())


func _process(_delta: float) -> void:
	step()


## The next small piece of the work: the seed's rocks first, then each track's way and its drawing.
func step() -> void:
	if _todo.is_empty():
		set_process(false)
		_ground = null
	elif _ground == null:
		_ground = Clear.new(_seed, _doors, _dressing())
	elif not _lines.has(_todo[0]):
		_lines[_todo[0]] = _way(_todo[0], _doors[_todo[0]], _lines, _ground)
	else:
		_draw_track(_todo.pop_front())


## What the cute look has put on the land round here.
func _dressing() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var pieces: Array[Dictionary] = []
	if get_parent().has_node(^"MapFillNear"):
		pieces.append_array(MapFillNear.layout(_seed))
	var outer := get_parent().get_node_or_null(^"OuterFill") as OuterFill
	if outer != null:
		pieces.append_array(outer.pieces)
	for piece: Dictionary in pieces:
		if not piece.get("patch", false):
			out.append(Vector3(piece.at.x, piece.at.y, piece.radius))
	var borders := get_parent().get_node_or_null(^"FarmBorders") as FarmBorders
	if borders != null:
		out.append_array(borders.big_ones())
	return out


## Every track at once, for tests and pictures.
func finish() -> void:
	while is_processing():
		step()


## The tracks as laid: place id -> its middle line.
func lines() -> Dictionary[String, PackedVector2Array]:
	return _lines


func _drop(id: String) -> void:
	_seen.erase(id)
	var old: Node = get_node_or_null(NodePath(id))
	if old != null:
		remove_child(old)
		old.free()


func _draw_track(id: String) -> void:
	_drop(id)
	_seen[id] = _edits_by(_lines[id], _covered())
	var mesh: ArrayMesh = mesh_of(_lines[id], GameState.dug, _covered(), CuteLook.enabled(), AFTER.has(id))
	if mesh == null:
		return
	var drawn := MeshInstance3D.new()
	drawn.name = id
	drawn.mesh = mesh
	drawn.material_override = pressed_material() if CuteLook.enabled() else _material()
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drawn)


## Redraws only the tracks beside which something was dug or built since.
func _on_edited() -> void:
	var covered: Dictionary[Vector2i, bool] = _covered()
	for id: String in _lines:
		if _edits_by(_lines[id], covered) != _seen.get(id, []):
			_draw_track(id)


## The cells that are dug or built on.
static func _covered() -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in GameState.dug:
		out[cell] = true
	for cell: Vector2i in GameState.stone_pieces:
		out[cell] = true
	for origin: Vector2i in GameState.structures:
		var built: Dictionary = GameState.structures[origin]
		for cell: Vector2i in Structures.footprint(origin, str(built.get("kind", "")), int(built.get("rot", 0))):
			out[cell] = true
	return out


## What is dug and built (`covered`, _covered()) on the track's cells and the ones beside them.
static func _edits_by(line: PackedVector2Array, covered: Dictionary[Vector2i, bool]) -> Array:
	var out: Array = []
	if covered.is_empty():
		return out
	var asked: Dictionary[Vector2i, bool] = {}
	for at: Vector2 in line:
		var middle: Vector2i = Terrain.cell_at(at)
		for z: int in range(-1, 2):
			for x: int in range(-1, 2):
				var cell: Vector2i = middle + Vector2i(x, z)
				if not asked.has(cell):
					asked[cell] = true
					if covered.has(cell):
						out.append([cell, int(GameState.dug.get(cell, 0)), int(GameState.stone_pieces.get(cell, -1))])
	return out


## How strongly the track shows `along` metres from its start: it comes out from under the road,
## and is worn less and less towards the end.
static func strength(along: float, whole: float) -> float:
	return smoothstep(0.0, FADE_IN_M, along) * smoothstep(0.0, minf(FADE_OUT_M, whole * 0.6), whole - along)


## Both ruts along `line`, lying on the drawn ground; no piece where a corner is on a covered
## cell. `from_track`: it leaves another track, not a road. Null when nothing shows.
static func mesh_of(line: PackedVector2Array, dug: Dictionary[Vector2i, int], covered: Dictionary[Vector2i, bool], cute: bool, from_track: bool = false) -> ArrayMesh:
	if line.size() < 2:
		return null
	var tint: Color = (CUTE_TINT if cute else CLASSIC_TINT).srgb_to_linear()
	var heights: Dictionary[Vector2i, float] = {}
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var presses := PackedVector2Array()
	var ways := PackedVector2Array()
	var order := PackedInt32Array()
	var whole: float = (line.size() - 1) * STEP_M
	var hide_m: float = 0.0 if from_track else BiomeData.ROAD_HALF_M - 0.5
	var beside := PackedByteArray()
	if cute:
		for at: Vector2 in line:
			beside.append(int(DrawnPaths.on_drawn_path(at, GAUGE_HALF_M + PRESSED_HALF_M + ROAD_FADE_TO_M)))
	for side: float in [-1.0, 1.0]:
		var before: bool = false
		for i: int in line.size():
			var along: float = i * STEP_M
			var ahead: Vector2 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
			var across := Vector2(-ahead.y, ahead.x)
			var middle: Vector2 = line[i] + across * side * GAUGE_HALF_M
			# Worn unevenly: a slow change in strength and a small one in width.
			var worn: float = 0.86 + 0.14 * sin(along * 0.9 + side * 1.7) * sin(along * 0.37)
			var show: float = strength(along - hide_m, whole - hide_m) * worn
			var wide: float = RUT_HALF_M * lerpf(0.55, 1.0, show)
			var corners := PackedVector2Array()
			# Room for the crumbled sides, which the pressed look has (slice 551).
			var outer: float = PRESSED_HALF_M if cute else wide + SOFT_M
			var offs: Array[float] = [-outer, -wide, wide, outer]
			for off: float in offs:
				corners.append(middle + across * off)
			var free: bool = show > 0.004 and not covered.has(Terrain.cell_at(corners[0])) and not covered.has(Terrain.cell_at(corners[3]))
			if not free:
				before = false
				continue
			var first: int = points.size()
			for k: int in 4:
				var y: float = RoadSurface.ground_m(corners[k], dug, heights) + LIFT_M
				points.append(Vector3(corners[k].x, y, corners[k].y))
				tints.append(Color(tint, ALPHA * show if k == 1 or k == 2 else 0.0))
				var press: float = show
				if cute and beside[i] == 1:
					press *= smoothstep(ROAD_FADE_FROM_M, ROAD_FADE_TO_M, -DrawnPaths.inset_at(corners[k]))
				presses.append(Vector2(offs[k], press))
				ways.append(across)
			var back: Vector3 = Vector3(ahead.x, (RoadSurface.ground_m(middle + ahead * 0.5, dug, heights) - RoadSurface.ground_m(middle - ahead * 0.5, dug, heights)), ahead.y)
			var normal: Vector3 = (points[first] - points[first + 3]).cross(back).normalized()
			normal *= signf(normal.y)
			for k: int in 4:
				normals.append(normal)
			if before:
				for k: int in 3:
					var a: int = first - 4 + k
					order.append_array([a, a + 4, a + 1, a + 1, a + 4, a + 5])
			before = true
	if order.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	if cute:
		arrays[Mesh.ARRAY_TEX_UV] = presses
		arrays[Mesh.ARRAY_TEX_UV2] = ways
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Lit like the ground and never brighter: no glow and no shine, so night and storms cover it.
static func _material() -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out.vertex_color_use_as_albedo = true
	out.roughness = 1.0
	out.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	out.cull_mode = BaseMaterial3D.CULL_DISABLED
	out.render_priority = -1
	return out


## The cute look's ruts: they darken and lighten the lit ground under them, so they never shine either.
static func pressed_material() -> ShaderMaterial:
	if _pressed == null:
		_pressed = ShaderMaterial.new()
		_pressed.shader = PRESSED_SHADER
		_pressed.render_priority = -1
	return _pressed
