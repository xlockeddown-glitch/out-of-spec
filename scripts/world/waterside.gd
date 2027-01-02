class_name Waterside
extends Node3D
## Garden banks. Read the finished farm and the day's places, never reserve ground or
## draw from their streams. The little landings are entirely inside existing deep water.

const PATH := "res://data/waterside.json"
const COTTAGE_PATH := "res://data/waterside_cottages.json"
const JETTY := &"jetty"
const LOOK_EVERY_S := 0.5
static var _table: Dictionary = {}
static var _cottages: Dictionary = {}
static var _glow: Array[Vector2] = []
static var _glow_key: Array = []

var street: StreetKit
var placed: Array[Dictionary] = []
var shown: Array[Dictionary] = []
var _standing: Array[Dictionary] = []
var _zones: Dictionary[int, MeshInstance3D] = {}
var _parked: Array[Vector3] = []
var _day: int = -1
var _night := false
## Pieces that came back with a new day while somebody was looking. They wait until the camera turns away.
var _held: Array[Dictionary] = []
var _look_wait := 0.0
var _dirty := true
var _rebuild := true
var _carts_changed := false


static func install(world: Node, kit: StreetKit) -> Waterside:
	var banks := Waterside.new()
	banks.name = "Waterside"
	banks.street = kit
	world.add_child(banks)
	return banks


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _table


## TownFronts owns the solids, placement checks and refresh for both kinds of building.
static func cottages() -> Dictionary:
	if _cottages.is_empty():
		_cottages = JSON.parse_string(FileAccess.get_file_as_string(COTTAGE_PATH))
	return _cottages


## The scatter mask skips some ground that can still hold buried blocks.
static func cottage_reserved(row: Dictionary, world_seed: int) -> bool:
	for cell: Vector2i in row.cells:
		if cell in EnvScatter.reserved_cells(world_seed) or not ReferenceBlock.at(world_seed, cell).is_empty():
			return true
	return false


static func _under_cottage(row: Dictionary, points: Array, margin: float) -> bool:
	var box: Rect2 = row.box.grow(margin)
	for at: Vector2 in points:
		if box.has_point(at) and PuckerLook.plan_gap_m(row.plan, at) < margin:
			return true
	return false


## A game's spare places don't count: one comes into use only after a player has covered the place before
## it, and from then on it is one of today's places like any other.
static func cottage_covers(row: Dictionary, fixed: Array, today: Array[Rect2], finds: Array[Vector2]) -> bool:
	if _under_cottage(row, fixed, table().numbers.find_margin_m):
		return true
	# A stand or a find behind a roof can be just as hard to reach as one under it.
	var roof := {"at": row.at, "behind": row.at - Vector2.ONE * float(cottages().roof_m),
			"radius": (row.half as Vector2).length()}
	for place: Rect2 in today:
		if covers(roof, place.get_center(), 0.0):
			return true
	for at: Vector2 in finds:
		if at.is_finite() and covers(roof, at, 0.0):
			return true
	return false


## The whole silhouette toward the back of the camera, including a tree's outer leaves.
static func covers(row: Dictionary, point: Vector2, margin: float) -> bool:
	return BiomeData.segment_gap(point, row.at, row.behind) < row.radius + margin


## Include cells behind the crown so a tree cannot hide crops or a player's fence.
static func _cells(row: Dictionary) -> Array[Vector2i]:
	var area := Rect2(row.at, Vector2.ZERO).expand(row.behind).grow(row.radius)
	var half := Vector2.ONE * Terrain.CELL_M * 0.5
	return StreetKit.cells(area).filter(func(cell: Vector2i) -> bool:
		return covers(row, Vector2(cell) * Terrain.CELL_M + half, half.length()))


static func _water_clear(row: Dictionary) -> bool:
	var at: Vector2 = row.at
	var radius: float = row.radius
	if row.kind != JETTY:
		return WestRiver.shore_m(at) >= Fishing.RIVER_REACH_M + radius
	# Check every half-meter block touched by the bounding square. There is no
	# board on walkable shallows, even at the corners, and no new collision.
	var low := Vector2i(((at - Vector2.ONE * radius) / Ford.BLOCK_M).floor())
	var high := Vector2i(((at + Vector2.ONE * radius) / Ford.BLOCK_M).floor())
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			if WestRiver.gap_m((Vector2(x, z) + Vector2.ONE * 0.5) * Ford.BLOCK_M) > 0.0:
				return false
	var course := RiverSpeedQuest.tune()
	for m: int in range(floori(course.moor_m), ceili(course.end_m) + 1):
		if at.distance_to(RiverSpeedQuest.river_at(m)) < radius + table().numbers.boat_margin_m:
			return false
	return true


## The drawing only. The games continue to use their own dealt layouts.
static func candidates(world_seed: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not Terrain.river_cut:
		return out
	var ground := FarmBorders.open_ground(world_seed)
	var kept := FarmEdges.keep_clear(world_seed)
	var ore := SurfaceScatter._seed_delta(world_seed)
	kept.merge(Structures.Lots.cells())
	var prompts: Array[Vector2] = [StationLayout.LAKE_SHORE_AT, StationLayout.RIVER_BANK_AT,
			Fishing.RACK, Fishing.BENCH, RiverSpeedQuest.LANDING, RiverSpeedQuest.STAND,
			RiverSpeedQuest.BOARD, GameState.Bottles.BANK, DownstreamCase.RILL_AT]
	prompts.append_array(GameState.Bottles.COURSE)
	var walks: Array[Array] = []
	for id: String in NpcRounds.ids():
		var route := NpcRounds.route_points(id)
		for i: int in route.size():
			if route[i].zone == "farm" and route[i - 1].zone == "farm":
				walks.append([route[i - 1].at, route[i].at])
	var props: Array[Dictionary] = MapFillNear.layout(world_seed)
	var data := table()
	var no_dig: Dictionary[Vector2i, int] = {}
	var heights: Dictionary[Vector2i, float] = {}
	for entry: Array in data.pieces:
		var kind := StringName(entry[0])
		var at := Vector2(entry[1], entry[2])
		var size: float = entry[4]
		var dimensions: Array = data.models[entry[0]]
		var radius: float = dimensions[0] * size
		var margin: float = radius + data.numbers.path_margin_m
		if DrawnPaths.on_drawn_path(at, margin) or DrawnPaths.FootPaths.trail_inset(at) > -margin:
			continue
		if BiomeData.road_gap(at) < RoadEdges.LANE_HALF_M + radius or BiomeData._gap_to(at, walks) < data.numbers.walk_margin_m + radius:
			continue
		var cells := StreetKit.cells(Rect2(at, Vector2.ZERO).grow(radius))
		var row := {"kind": kind, "at": at, "radius": radius,
				"behind": at - Vector2.ONE * float(dimensions[1]) * size,
				"zone": floori(at.y / float(data.numbers.zone_m))}
		if not _water_clear(row) or cells.any(func(cell: Vector2i) -> bool: return kept.has(cell) or Footbridge.on_footprint(cell)):
			continue
		if prompts.any(func(p: Vector2) -> bool: return covers(row, p, data.numbers.prompt_margin_m)):
			continue
		if kind != JETTY and not ground.clear_of_things(at, radius):
			continue
		if props.any(func(piece: Dictionary) -> bool: return not piece.patch and at.distance_to(piece.at) < radius + piece.radius):
			continue
		if ground.border_stones.any(func(rock: Dictionary) -> bool: return at.distance_to(rock.at) < radius + rock.size.x):
			continue
		row.cells = _cells(row)
		if row.cells.any(func(cell: Vector2i) -> bool: return ore.has(cell)):
			continue
		var basis := Basis(Vector3.UP, deg_to_rad(entry[3])).scaled(Vector3.ONE * size)
		var y := WestRiver.level_m(at)
		if kind != JETTY:
			y = RoadSurface.ground_m(at, no_dig, heights)
			if kind != &"birch":
				basis = FarmEdges._lie(at) * basis
		row.pose = Transform3D(basis, Vector3(at.x, y, at.y))
		out.append(row)
	return out


## Both dew mornings, animal homes, old shapes and knock stones are already collected
## by MugTrays. Read the actual slots too, including kept or replacement sites on old farms.
static func _places(farm: Node, day: int) -> Array[Vector2]:
	# Looking up the night's lights can ask for a different dew morning.
	var kept := [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]
	Forage._sites = Forage._sites.duplicate()
	var points: Array[Vector2] = MugTrays._sites(farm.world_seed, day).duplicate()
	points.append_array(SurveyNails.spots(farm, day))
	points.append_array(_glow_spots(farm, day))
	if farm.well_state.has("site"):
		points.append(PatchQuests.stake_at(farm))
	for book: String in KeptSpots._games():
		var game: GDScript = KeptSpots._games()[book]
		for slot: int in game.COUNT:
			var at: Vector2 = PollenPuffs.site(farm, slot, day) if game == PollenPuffs else game.place(farm, slot, day)
			if not at.is_finite():
				continue
			points.append(at)
			if game == PuffBoat:
				# The basket stands back from the water. Keep the whole run clear too.
				var start := PuffBoat.point(slot, at, 0.0, 0.0)
				var end := PuffBoat.point(slot, at, 0.0, 1.0)
				var steps := ceili(start.distance_to(end) / Ford.BLOCK_M)
				for step: int in steps + 1:
					points.append(start.lerp(end, float(step) / steps))
			elif game == PollenPuffs:
				var span: Vector2 = PollenPuffs.deal(farm.world_seed, day, slot, 1).span
				points.append_array([at - span, at + span])
	Forage._ground = kept[0]
	Forage._morning = kept[1]
	Forage._sites = kept[2]
	Forage._pearls = kept[3]
	return points


## Dealing the night's lights takes longer than all the rest together, and every edit asks for
## them. KeptSpots holds them still once they are out, so a new deal is only needed by dusk.
static func _glow_spots(farm: Node, day: int) -> Array[Vector2]:
	var covered: Array = _glow.map(func(at: Vector2) -> bool: return at.is_finite() and farm.forage_covered(at))
	var key: Array = [farm.get_instance_id(), farm.world_seed, day, farm.forage_night(),
			KeptSpots._book(farm).get("today", {}).get(KeptSpots.GLOW, {}), covered]
	if key != _glow_key:
		_glow = GameState.Gnats.spots(farm, day).duplicate()
		key[-1] = _glow.map(func(at: Vector2) -> bool: return at.is_finite() and farm.forage_covered(at))
		_glow_key = key.duplicate(true)
	return _glow


## Where tonight's lights will be, also asked by day. Leaves the finds' own dew morning as it was.
static func lights_tonight(farm: Node, day: int) -> Array[Vector2]:
	var kept := [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]
	Forage._sites = Forage._sites.duplicate()
	var out := _glow_spots(farm, day)
	Forage._ground = kept[0]
	Forage._morning = kept[1]
	Forage._sites = kept[2]
	Forage._pearls = kept[3]
	return out


static func _taken(farm: Node) -> Dictionary[Vector2i, bool]:
	var taken: Dictionary[Vector2i, bool] = {}
	for origin: Vector2i in farm.structures:
		var rec: Dictionary = farm.structures[origin]
		for cell: Vector2i in Structures.footprint(origin, rec.kind, rec.get("rot", 0)):
			taken[cell] = true
	for work: Dictionary in [farm.tilled_cells, farm.plantings]:
		for cell: Vector3i in work:
			taken[Vector2i(cell.x, cell.z)] = true
	for cell: Vector2i in PingCase.pod_cells(PingCase.of(farm.second_state)) + NanaCase.kept_cells(NanaCase.of(farm.second_state)):
		taken[cell] = true
	for cell: Vector2i in farm.new_pockets:
		taken[cell] = true
	var numbers: Dictionary = table().numbers
	taken.merge(GameState.Castles.cells(GameState.Castles.site(farm), numbers.castle_margin_m))
	taken.merge(GameState.Shoes.cells(GameState.Shoes.site(farm), numbers.pit_margin_m))
	return taken


static func layout(farm: Node, day: int, rows: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if rows.is_empty():
		return out
	var taken := _taken(farm)
	var points := _places(farm, day)
	var margin: float = table().numbers.find_margin_m
	for row: Dictionary in rows:
		if row.cells.any(func(cell: Vector2i) -> bool:
			return taken.has(cell) or farm.dug.has(cell) or farm.stone_pieces.has(cell) or WellRig.on_pad(farm.well_state, cell)):
			continue
		if points.any(func(at: Vector2) -> bool: return at.is_finite() and covers(row, at, margin)):
			continue
		out.append(row)
	return out


## Parking changes much more often than the day's finds.
static func visible_rows(farm: Node, rows: Array[Dictionary], parked: Array[Vector3]) -> Array[Dictionary]:
	var carts: Array[Rect2] = []
	for cart: Dictionary in farm.carts.values():
		carts.append(GolfCart.bounds(cart.at))
	return rows.filter(func(row: Dictionary) -> bool:
		return not parked.any(func(p: Vector3) -> bool: return covers(row, Vector2(p.x, p.y), p.z)) \
				and not carts.any(func(box: Rect2) -> bool: return box.grow(row.radius).has_point(row.at)))


func _ready() -> void:
	GameState.world_seed_changed.connect(_reseed)
	GameState.farm_loaded.connect(_reseed)
	GameState.carts_changed.connect(func() -> void: _carts_changed = true)
	GameClock.day_started.connect(_changed.unbind(1))
	for change: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed,
			GameState.second_changed, GameState.crops_changed, GameState.pockets_changed, GameState.nails_changed,
			GameState.gem_pouch_changed, GameState.well_changed, GameState.boulders_changed]:
		change.connect(_changed)
	_refresh()


func _reseed() -> void:
	_rebuild = true
	_changed()


func _changed() -> void:
	_dirty = true


func _process(delta: float) -> void:
	_look_wait += delta
	var looked_away := false
	if not _held.is_empty() and _look_wait >= LOOK_EVERY_S:
		_look_wait = 0.0
		var count := _held.size()
		_held = _held.filter(_in_view)
		looked_away = _held.size() < count
	# Guests also see the clock move without a local day_started signal.
	if looked_away or _dirty or _day != GameClock.get_day_index() or _night != GameState.forage_night() \
			or _parked != street._parked or _carts_changed:
		_refresh()


func _in_view(row: Dictionary) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var at: Vector3 = row.pose.origin
	var tall: float = (row.at - row.behind).x
	for side: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var foot: Vector3 = at + Vector3(side.x, 0.0, side.y) * (row.radius + 0.5)
		if camera.is_position_in_frustum(foot) or camera.is_position_in_frustum(foot + Vector3.UP * tall):
			return true
	return false


func _refresh() -> void:
	_parked = street._parked
	_carts_changed = false
	var fresh := _rebuild
	var new_deal := _day != GameClock.get_day_index() or _night != GameState.forage_night()
	if _rebuild:
		placed = candidates(GameState.world_seed)
		_rebuild = false
	if _dirty or new_deal:
		_dirty = false
		_day = GameClock.get_day_index()
		_night = GameState.forage_night()
		_standing = layout(GameState, _day, placed)
	var next := visible_rows(GameState, _standing, _parked)
	var occupied := TownFronts.shown_cells()
	if not occupied.is_empty():
		next = next.filter(func(row: Dictionary) -> bool:
			return not row.cells.any(func(cell: Vector2i) -> bool: return occupied.has(cell)))
	if fresh:
		_held.clear()
	elif new_deal:
		_held.append_array(next.filter(func(row: Dictionary) -> bool:
			return row not in shown and row not in _held and _in_view(row)))
	if not _held.is_empty():
		next = next.filter(func(row: Dictionary) -> bool: return row not in _held)
	if next == shown:
		return
	var stale: Dictionary[int, bool] = {}
	for row: Dictionary in shown:
		if row not in next:
			stale[row.zone] = true
	for row: Dictionary in next:
		if row not in shown:
			stale[row.zone] = true
	shown = next
	for zone: int in stale:
		var bag := StreetKit.Bag.new()
		for row: Dictionary in shown:
			if row.zone == zone:
				bag.put(StreetKit.model(row.kind), row.pose)
		if bag.verts.is_empty():
			_zones[zone].queue_free()
			_zones.erase(zone)
			continue
		if not _zones.has(zone):
			_zones[zone] = MeshInstance3D.new()
			add_child(_zones[zone])
		_zones[zone].mesh = bag.mesh()
