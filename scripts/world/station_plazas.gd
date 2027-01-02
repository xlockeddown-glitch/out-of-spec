class_name StationPlazas
extends Node3D
## The station's plazas in the world (slice 334): for each plaza in data/station_layout.json, four
## lamp posts around it and a sign with the plaza's name. The ground under a plaza is painted by
## TerrainGround and kept free of digging and building by BiomeData.is_plaza_cell (dig, stone, structures and scatter all check it).
## All plazas glow at night and in storms, whatever the lab level.
## The market and outer squares use the street kit. Their scenery gives way to the farm, including
## places where a find or a stand could appear. Nothing here reserves land, saves or sends data.

const CuteProps := preload("res://scripts/world/cute_props.gd")
const FarmSpots := preload("res://scripts/world/farm_spots.gd")

const LAMPS_PER_PLAZA: int = 4
## Lamps stand at this fraction of the plaza's radius from its middle.
const LAMP_RING: float = 0.72
const POST_HEIGHT_M: float = 1.1
const HEAD_SIZE_M: float = 0.28
const SIGN_POST_M: float = 1.8
const BOARD_SIZE := Vector3(2.2, 0.6, 0.06)
## The sign stands this far inside the plaza's radius, at its north edge.
const SIGN_INSET_M: float = 1.0


var _heads: Array[MeshInstance3D] = []
var _glowing: bool = false
var _poll_s: float = 0.0
var _market: Array[Dictionary] = []
var _market_day: int = -1
var _floor: MarketFloor
var _shown: Array[bool] = []
var _batches: Dictionary[String, MeshInstance3D] = {}
var _parked: Array[Vector3] = []


## The lamp spots (x, z) of one plaza: LAMPS_PER_PLAZA around it, the first at the north-east.
static func lamp_spots(plaza: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var middle: Vector2 = StationLayout.point(plaza.get("at"))
	var ring: float = StationLayout.plaza_radius(plaza) * LAMP_RING
	for i: int in LAMPS_PER_PLAZA:
		out.append(_off_the_roads(middle, ring, 45.0 + 360.0 * i / LAMPS_PER_PLAZA))
	return out


## Where a plaza's sign post stands (x, z): at its north edge, SIGN_INSET_M inside the radius, so the
## plaza's middle stays free for the junction. Its board faces the middle (see sign_yaw). A road that
## comes in from the north moves the post along the rim to the next clear spot.
static func sign_at(plaza: Dictionary) -> Vector2:
	return _off_the_roads(StationLayout.point(plaza.get("at")), StationLayout.plaza_radius(plaza) - SIGN_INSET_M, 90.0)


## The spot `ring_m` from `middle` at `degrees` (0 = east, 90 = north), turned along the ring in steps
## until it stands off every road: a path comes into a plaza to its middle (slice 335), so a fixed spot
## can lie under it.
static func _off_the_roads(middle: Vector2, ring_m: float, degrees: float) -> Vector2:
	var angle_default: float = deg_to_rad(degrees)
	var fallback: Vector2 = middle + Vector2(cos(angle_default), -sin(angle_default)) * ring_m
	for step: int in 18:
		@warning_ignore("integer_division")
		var turn: float = float((step + 1) / 2) * 10.0 * (1.0 if step % 2 == 0 else -1.0)
		var angle: float = deg_to_rad(degrees + turn)
		var spot: Vector2 = middle + Vector2(cos(angle), -sin(angle)) * ring_m
		if not BiomeData.is_road_cell(Terrain.cell_at(spot)) and not BiomeData.on_road(spot):
			return spot
	return fallback


## The turn (about y) that points a sign's front (+z) at its plaza's middle.
static func sign_yaw(plaza: Dictionary) -> float:
	var toward: Vector2 = StationLayout.point(plaza.get("at")) - sign_at(plaza)
	return atan2(toward.x, toward.y)


## Whether the cell's middle is on a plaza's ground (its radius, and half a cell for the cell's own reach).
static func is_plaza_cell(cell: Vector2i) -> bool:
	var middle: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * Terrain.CELL_M
	for plaza: Dictionary in StationLayout.plazas():
		if middle.distance_to(StationLayout.point(plaza.get("at"))) < StationLayout.plaza_radius(plaza) + Terrain.CELL_M * 0.5:
			return true
	return false


## Whether a thing at `at` is within `margin_m` of a plaza (its radius plus the margin), or on a
## plaza cell. Scatter, dressing and lamps keep off the plazas with this (slice 335).
static func near(at: Vector2, margin_m: float = 1.0) -> bool:
	if is_plaza_cell(Vector2i(floori(at.x / Terrain.CELL_M), floori(at.y / Terrain.CELL_M))):
		return true
	for plaza: Dictionary in StationLayout.plazas():
		if at.distance_to(StationLayout.point(plaza.get("at"))) < StationLayout.plaza_radius(plaza) + margin_m:
			return true
	return false


func _ready() -> void:
	name = "StationPlazas"
	build(GameState.dug)
	GameState.terrain_changed.connect(_on_terrain_changed)
	# Let the farm finish its scatter and stands before asking what ground they left.
	_build_market.call_deferred()
	GameState.world_seed_changed.connect(_build_market, CONNECT_DEFERRED)
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed,
			GameState.crops_changed, GameState.well_changed, GameState.second_changed, GameState.farm_loaded,
			GameState.nails_changed, GameState.gem_pouch_changed, GameState.pitch_changed, GameState.castles_changed,
			GameState.pockets_changed]:
		changed.connect(_refresh_market, CONNECT_DEFERRED)
	GameClock.day_started.connect(_refresh_market.unbind(1), CONNECT_DEFERRED)
	GameState.soil_tilled.connect(_refresh_market.unbind(1), CONNECT_DEFERRED)


func _process(delta: float) -> void:
	_poll_s -= delta
	if _poll_s > 0.0:
		return
	_poll_s = RoadLamps.POLL_S
	var street := get_node_or_null("../StreetKit") as StreetKit
	# A guest hears no morning signal, so the day is looked up here too.
	if _market_day >= 0 and (_market_day != GameClock.get_day_index() or (street != null and street._parked != _parked)):
		if street != null:
			_parked = street._parked
		_refresh_market()
	var now: bool = RoadLamps.glow_now()
	if now != _glowing:
		_glowing = now
		if _floor != null:
			_floor.light(now)
		for head: MeshInstance3D in _heads:
			head.material_override = RoadLamps.head_material(now)


## Digging only changes the ground's height: the posts and signs are set back on it, not rebuilt.
func _on_terrain_changed() -> void:
	for child: Node in get_children():
		var spot: Vector2 = child.get_meta("spot", Vector2.INF)
		if spot != Vector2.INF:
			(child as Node3D).position.y = Terrain.height(spot, GameState.dug)


## Puts the posts and signs in on the ground as `dug` leaves it.
func build(dug: Dictionary[Vector2i, int]) -> void:
	for child: Node in get_children():
		if child is MeshInstance3D:
			continue
		remove_child(child)
		child.queue_free()
	_heads.clear()
	_glowing = RoadLamps.glow_now()
	var lamp_material := RoadLamps.head_material(_glowing)
	for plaza: Dictionary in StationLayout.plazas():
		var id: String = String(plaza.get("id", ""))
		var index: int = 0
		for at: Vector2 in DrawnPosts.plaza_lamps(plaza):
			var post := Node3D.new()
			post.name = "Lamp_%s_%d" % [id, index]
			post.position = Vector3(at.x, Terrain.height(at, dug), at.y)
			post.set_meta("spot", at)
			var pole := MeshInstance3D.new()
			pole.position = Vector3(0.0, POST_HEIGHT_M * 0.5, 0.0)
			post.add_child(pole)
			var head := MeshInstance3D.new()
			head.name = "Head"
			head.material_override = lamp_material
			_heads.append(head)
			head.position = Vector3(0.0, POST_HEIGHT_M + HEAD_SIZE_M * 0.5, 0.0)
			post.add_child(head)
			CuteProps.lantern(pole, head, POST_HEIGHT_M, HEAD_SIZE_M)
			add_child(post)
			index += 1
		var sign_spot: Vector2 = DrawnPosts.plaza_sign(plaza)
		var board_post := Node3D.new()
		board_post.name = "Sign_%s" % id
		board_post.position = Vector3(sign_spot.x, Terrain.height(sign_spot, dug), sign_spot.y)
		board_post.rotation.y = DrawnPosts.plaza_sign_yaw(plaza)
		board_post.set_meta("spot", sign_spot)
		var sign_pole := MeshInstance3D.new()
		sign_pole.position = Vector3(0.0, SIGN_POST_M * 0.5, 0.0)
		board_post.add_child(sign_pole)
		var board := MeshInstance3D.new()
		board.name = "Board"
		board.position = Vector3(0.0, SIGN_POST_M - BOARD_SIZE.y * 0.5 - 0.05, 0.0)
		board_post.add_child(board)
		var label := Label3D.new()
		label.name = "Text"
		label.text = String(plaza.get("name", id))
		label.font_size = 28
		label.pixel_size = 0.0045
		label.width = 440.0
		label.outline_size = 0
		label.position = Vector3(0.0, 0.0, BOARD_SIZE.z * 0.5 + 0.005)
		board.add_child(label)
		CuteProps.sign(sign_pole, board, SIGN_POST_M, BOARD_SIZE)
		board.material_override = TunnelLook.flat_mat(CuteProps.INK)
		label.modulate = CuteProps.CREAM
		add_child(board_post)


## The small games use the inner grid. Keep even their spare places clear.
## The outer ring only needs the finds that were dealt for this day.
static func _could_hold_stand(foot: Rect2, ground: FarmBorders.Taken, gap: float) -> bool:
	if foot.position.y - gap >= Forage.WIDTH * Terrain.CELL_M * 0.5:
		return false
	for cell: Vector2i in StreetKit.cells(foot.grow(gap)):
		var at := (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
		if at.distance_to(at.clamp(foot.position, foot.end)) >= gap:
			continue
		if at.y < Forage.WIDTH * Terrain.CELL_M * 0.5 and ground.is_free(at, CoreHalves.RADIUS_M, {}):
			return true
	return false


## Keep the market query local to the road, square and port.
static func market_layout(world_seed: int, day: int) -> Array[Dictionary]:
	return _scenery_layout(world_seed, day, false)


## The market and the three outer squares share one survey of the farm. Only try
## another spot for permanent scenery, never in response to a player's edits.
static func _scenery_layout(world_seed: int, day: int, include_outer: bool = true, paving: MarketFloor = null) -> Array[Dictionary]:
	var market: Dictionary = StationLayout._table()["market"]
	var gap: float = market.clear_m
	var ground := FarmBorders.open_ground(world_seed)
	# Both dew mornings, homes and hollow stones. Never append to the shared list.
	var finds := MugTrays._sites(world_seed, day).duplicate()
	var taken := _market_obstacles(world_seed, ground)
	var ore := SurfaceScatter._seed_delta(world_seed)
	var rows: Array[Dictionary] = []
	for area: String in ["road", "square", "port"]:
		for raw: Dictionary in market[area]:
			var row := _piece(area, raw.kind, StationLayout.point(raw.at), raw.get("turn", 0), market.half_m)
			if _fits(row, taken, ground, finds, gap, ore):
				rows.append(row)
				taken.append(row.foot)
	if paving != null:
		var scenery: Array[Rect2] = []
		for row: Dictionary in StreetKit.rows() + rows:
			scenery.append(StreetKit.footprint(row) if not row.has("foot") else row.foot)
		for plaza: Dictionary in StationLayout.plazas():
			for at: Vector2 in DrawnPosts.plaza_lamps(plaza):
				scenery.append(Rect2(at, Vector2.ZERO).grow(RoadLamps.HEAD_SIZE_M))
		# The stalls only ask about the finds near them. Stones lie closer to a stall or a lamp.
		var kept: Array[Vector2] = finds.duplicate()
		kept.append_array(FarmSpots.fixed(world_seed, day))
		paving.plan(world_seed, taken, ground, kept, ore, scenery)
	if not include_outer:
		return rows
	var outer: Dictionary = StationLayout._table()["outer_squares"]
	var walks: Array = GameState.Shoes.BRAM_WAYS.values()
	for id: String in NpcRounds.ids():
		var route := NpcRounds.route_points(id)
		for i: int in route.size():
			if route[i].zone == NpcRounds.FARM and route[i - 1].zone == NpcRounds.FARM:
				walks.append([route[i - 1].at, route[i].at])
	finds.append_array([WasherQuest.FRONT, WasherQuest.BIG, WasherQuest.SMALL, WonkyColony.DOOR_AT])
	for entry: Dictionary in ExitSignposts.signs():
		finds.append(DrawnPosts.exit_sign(entry))
	for plaza: Dictionary in StationLayout.plazas():
		var area := String(plaza.id)
		if not outer.areas.has(area):
			continue
		var middle := StationLayout.point(plaza.at)
		var stop := CoffeeTruck.stop(area)
		finds.append_array([stop.post, stop.hatch, stop.at])
		for i: int in CoffeeTruckQueue.PLACES[area].size():
			finds.append(CoffeeTruckQueue.place(area, i, stop.at, stop.yaw))
		for raw: Dictionary in outer.areas[area]:
			for spot: Array in raw.spots:
				var row := _piece(area, raw.kind, StationLayout.point(spot), spot[2], outer.half_m)
				if not _off_routes(row, middle, stop.at, outer, walks, gap):
					continue
				if _fits(row, taken, ground, finds, gap, ore):
					rows.append(row)
					taken.append(row.foot)
					break
	return rows


static func _piece(area: String, kind: StringName, at: Vector2, degrees: float, sizes: Dictionary) -> Dictionary:
	var turn := deg_to_rad(degrees)
	var row := {"kind": kind, "at": at, "turn": turn, "area": area}
	var foot: Rect2
	if sizes.has(String(kind)):
		var half := StationLayout.point(sizes[String(kind)])
		foot = Transform2D(-turn, at) * Rect2(-half, half * 2.0)
	else:
		foot = StreetKit.footprint(row)
	row["foot"] = foot
	row["cells"] = StreetKit.cells(foot)
	return row


static func _fits(row: Dictionary, taken: Array[Rect2], ground: FarmBorders.Taken, finds: Array[Vector2],
		gap: float, ore: Dictionary) -> bool:
	var foot: Rect2 = row.foot
	if RoadEdges._hits(taken, foot) or _could_hold_stand(foot, ground, gap):
		return false
	if finds.any(func(p: Vector2) -> bool: return p.distance_to(p.clamp(foot.position, foot.end)) < gap):
		return false
	return not row.cells.any(func(cell: Vector2i) -> bool: return ore.has(cell))


## The diagonal covers every corner, including a turned board or the wind cups.
static func _off_routes(row: Dictionary, middle: Vector2, stop: Vector2, outer: Dictionary, walks: Array, gap: float) -> bool:
	var foot: Rect2 = row.foot
	var at: Vector2 = row.at
	var reach := foot.size.length() * 0.5
	for turn: Vector2 in [middle, stop]:
		if turn.distance_to(turn.clamp(foot.position, foot.end)) < outer.turn_clear_m:
			return false
	for heap: Vector2 in BeetleQuest.HEAPS:
		if heap.distance_to(heap.clamp(foot.position, foot.end)) < outer.beetle_clear_m:
			return false
	if BiomeData.road_gap(at) < RoadEdges.LANE_HALF_M + reach:
		return false
	if DrawnPaths.on_drawn_path(at, reach) or DrawnPaths.FootPaths.trail_inset(at) >= -reach:
		return false
	for line: Array in walks:
		for i: int in range(1, line.size()):
			if BiomeData.segment_gap(at, line[i - 1], line[i]) < reach + gap:
				return false
	return not row.cells.any(func(cell: Vector2i) -> bool: return CoffeeTruck.on_lane(cell))


static func _market_obstacles(world_seed: int, ground: FarmBorders.Taken) -> Array[Rect2]:
	var taken := DrawnPosts._solid_boxes()
	taken.append_array(ground.boxes)
	for row: Dictionary in StreetKit.rows():
		taken.append(StreetKit.footprint(row))
	for row: Dictionary in RoadEdges.pieces(world_seed):
		taken.append(row.foot)
	for row: Dictionary in MapFillNear.layout(world_seed) + ground.pieces:
		if not row.get("patch", false):
			taken.append(LandmarkDressing.footprint(row.at, Vector2.ONE * float(row.radius)))
	for prop: Dictionary in BigScatter.props(world_seed):
		var size: Vector3 = prop["size"]
		taken.append(LandmarkDressing.footprint(prop.at, Vector2(size.x, size.z) * 0.5))
	for prop: Dictionary in SurfaceScatter.props(world_seed):
		var size: Vector3i = SurfaceScatter.SMALL[prop.kind][1]
		var reach := Vector2(size.x, size.z).length() * float(prop.scale) / (2 * SurfaceScatter._PARTS)
		taken.append(Rect2(prop.at, Vector2.ZERO).grow(reach))
	for plant: HillDressing.Placed in HillDressing.plants(world_seed):
		taken.append(Rect2(Vector2(plant.at.x, plant.at.z), Vector2.ZERO).grow(plant.half_m()))
	for rock: Vector2i in HillDressing.rocks(world_seed):
		taken.append(LandmarkDressing.footprint(Vector2(rock), HillDressing.rock_half_m(rock, world_seed)))
	for stone: Dictionary in ground.border_stones:
		taken.append(Rect2(stone.at, Vector2.ZERO).grow(maxf(stone.size.x, stone.size.z)))
	for plaza: Dictionary in StationLayout.plazas():
		for at: Vector2 in DrawnPosts.plaza_lamps(plaza):
			taken.append(Rect2(at, Vector2.ZERO).grow(RoadLamps.HEAD_SIZE_M))
		taken.append(Rect2(DrawnPosts.plaza_sign(plaza), Vector2.ZERO).grow(BOARD_SIZE.x * 0.5))
	for id: StringName in RoadLamps.lamp_ids():
		for at: Vector2 in DrawnPosts.lamps(id):
			taken.append(Rect2(at, Vector2.ZERO).grow(RoadLamps.HEAD_SIZE_M))
	return taken


func _build_market() -> void:
	_market_day = GameClock.get_day_index()
	if _floor == null:
		_floor = MarketFloor.new()
		add_child(_floor)
	_floor.light(RoadLamps.glow_now())
	var rows := _scenery_layout(GameState.world_seed, _market_day, true, _floor)
	if rows != _market:
		_market = rows
		_shown.clear()
	_refresh_market()


## Spare survey nails can fall between cell centres. Read the shared spots after
## the farm has dealt them. Keep found nails clear for every player, too.
func _kept_places() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var nails := get_node_or_null("../LostNails") as SurveyNailsView if get_parent() else null
	if nails != null:
		out.append_array(nails.sites)
	var day := GameClock.get_day_index()
	for row: Dictionary in GameState.survey_rows.values():
		out.append_array(row.get("sites", {}).get(day, {}).values())
	var book := KeptSpots._book(GameState)
	out.append_array(book.get("last", {}).values())
	if book.get("day") == day:
		for slots: Dictionary in book.today.values():
			out.append_array(slots.values())
	return out


## The same whole footprints for the stands, paving and strings of lights.
static func _market_work(farm: Node) -> Array:
	var built: Dictionary[Vector2i, bool] = {}
	for origin: Vector2i in farm.structures:
		var rec: Dictionary = farm.structures[origin]
		for cell: Vector2i in Structures.footprint(origin, str(rec.get("kind", "")), int(rec.get("rot", 0))):
			built[cell] = true
	for cell: Vector2i in PingCase.pod_cells(PingCase.of(farm.second_state)) + NanaCase.kept_cells(NanaCase.of(farm.second_state)):
		built[cell] = true
	return [built, farm.dug, farm.stone_pieces, Structures.Lots.cells(), GameState.Castles.clearing(), GameState.Shoes.clearing()]


## The street's parked rover list covers both players. Hide a whole piece, including
## all its stock and hanging lamps, when any of the cells under it belongs to a player.
func _refresh_market() -> void:
	if _market_day != GameClock.get_day_index():
		_build_market()
		return
	var places := _kept_places()
	var gap: float = StationLayout._table()["market"]["clear_m"]
	var work := _market_work(GameState)
	if _floor != null:
		_floor.refresh(GameState, work, places, _parked)
	var now: Array[bool] = []
	for row: Dictionary in _market:
		var foot: Rect2 = row.foot
		var hidden := places.any(func(at: Vector2) -> bool: return foot.grow(gap).has_point(at))
		for cell: Vector2i in row.cells:
			var plot := Vector3i(cell.x, 0, cell.y)
			if plot in GameState.plantings or plot in GameState.tilled_cells or WellRig.on_pad(GameState.well_state, cell) \
					or work.any(func(edits: Dictionary) -> bool: return edits.has(cell)):
				hidden = true
				break
		for spot: Vector3 in _parked:
			if foot.intersects(Rect2(Vector2(spot.x, spot.y), Vector2.ZERO).grow(spot.z)):
				hidden = true
				break
		now.append(not hidden)
	if now == _shown and not now.is_empty():
		return
	var stale: Dictionary[String, bool] = {}
	if _shown.is_empty():
		for area: String in _batches:
			stale[area] = true
	for k: int in now.size():
		if _shown.is_empty() or now[k] != _shown[k]:
			stale[_market[k].area] = true
	_shown = now
	for area: String in stale:
		_draw_market(area)


## One surface each for the approach, landing field and individual squares, so the camera
## can cull them separately. StreetKit owns the shared night glow and player cutout.
func _draw_market(area: String) -> void:
	var bag := StreetKit.Bag.new()
	for k: int in _market.size():
		var row: Dictionary = _market[k]
		if not _shown[k] or row.area != area:
			continue
		var at: Vector2 = row.at
		var foot: Rect2 = row.foot
		var base := HillDressing.lowest_under(at, foot.size * 0.5, {})
		var pose := Transform3D(Basis(Vector3.UP, row.turn), Vector3(at.x, base, at.y))
		bag.put(StreetKit.look(row), pose)
	if bag.verts.is_empty():
		if _batches.has(area):
			_batches[area].hide()
		return
	if not _batches.has(area):
		var batch := MeshInstance3D.new()
		batch.name = "Market_" + area
		_batches[area] = batch
		add_child(batch)
	_batches[area].mesh = bag.mesh()
	_batches[area].show()
