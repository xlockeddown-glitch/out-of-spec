class_name PastimeSites
extends RefCounted
## A last pass over the surface. Activities have no reserved cells and never
## enter an existing layout or its random stream. An activity can give way.

const Stand := preload("res://scripts/world/stand_clearance.gd")
const FarmSpots := preload("res://scripts/world/farm_spots.gd")


static func place(farm: Node, id: String, day: int) -> Vector2:
	if (id == TownWaterPlay.RIVER and not Terrain.river_cut) or (id == TownWaterPlay.SKINK and not Terrain.pucker_cut):
		return Vector2.INF
	var row := TownWaterPlay.spec(id)
	var home := StationLayout.point(row.home)
	var radius := TownWaterPlay.setting("footprint_m")
	var clear_m := TownWaterPlay.setting("clear_m")
	var ground := Waterside._taken(farm)
	var points := FarmSpots.fixed(farm.world_seed, day).duplicate()
	var boxes := TownFronts.places_today(farm, day)
	boxes.append_array(DrawnPosts._solid_boxes())
	points.append_array(Waterside._places(farm, day))
	for plaza: Dictionary in StationLayout.plazas():
		points.append_array(DrawnPosts.plaza_lamps(plaza))
		points.append(DrawnPosts.plaza_sign(plaza))
	for entry: Dictionary in StreetKit.rows():
		boxes.append(StreetKit.footprint(entry))
	for cart: Dictionary in farm.carts.values():
		boxes.append(GolfCart.bounds(cart.at))
	match id:
		TownWaterPlay.PARCEL:
			points.append_array([TryoutCorner.NETTIE_AT, TryoutCorner.CRATE])
		TownWaterPlay.RIVER:
			points.append_array([StationLayout.RIVER_BANK_AT, StationLayout.LAKE_SHORE_AT,
				DownstreamCase.RILL_AT, GameState.Bottles.BANK])
			points.append_array(GameState.Bottles.COURSE)
			for piece: Array in Waterside.table().pieces:
				var model: Array = Waterside.table().models[piece[0]]
				boxes.append(Rect2(Vector2(piece[1], piece[2]), Vector2.ZERO).grow(float(model[0]) * float(piece[4])))
		TownWaterPlay.SKINK:
			points.append_array([PuckerCase.ODILE_AT, PuckerLook.CHAIR_AT, PuckerLook.HUT_AT,
				PuckerLook.TOWEL_AT, PuckerLook.SIGN_AT, PuckerLook.PAN_AT, PuckerLook.DRUM_AT,
				PuckerLook.HEADWALL_AT, PuckerLook.DOCK_AT, PuckerLook.RING_AT])
			points.append_array(PuckerLook.UMBRELLAS_AT)
			points.append_array(GameState.Skipping.for_day(farm.world_seed, day))
			points.append_array(PuckerLake.Opening.SAND)
			for rock: Vector4 in PuckerLook.stone_places():
				boxes.append(Rect2(Vector2(rock.x, rock.y), Vector2.ZERO).grow(rock.z))
	var ore := SurfaceScatter._seed_delta(farm.world_seed)
	var lanes := BigScatter.lane_cells()
	lanes.merge(BigScatter.branch_cells())
	# What is drawn is fixed by the seed, so every player's game agrees on the same free spot.
	var plants := MapFillNear.layout(farm.world_seed)
	for candidate: Vector2 in _choices(home):
		var foot := Rect2(candidate, Vector2.ZERO).grow(radius)
		if not _dry_side(id, row, candidate):
			continue
		if BiomeData.road_gap(candidate) < RoadEdges.LANE_HALF_M + radius or DrawnPaths.on_drawn_path(candidate, radius) \
				or DrawnPaths.FootPaths.trail_inset(candidate) > -radius:
			continue
		if StreetKit.cells(foot).any(func(cell: Vector2i) -> bool: return _covered(farm, cell, ground, ore, lanes)):
			continue
		if FarmSpots.near(points, candidate, radius + clear_m):
			continue
		if boxes.any(func(box: Rect2) -> bool: return box.grow(clear_m).intersects(foot)):
			continue
		if plants.any(func(plant: Dictionary) -> bool:
				return not plant.patch and candidate.distance_to(plant.at) < radius + plant.radius):
			continue
		if Stand.person_fits(farm.world_seed, day, candidate, radius) and Terrain.water_depth_m(candidate, true) == 0.0:
			return candidate
	return Vector2.INF


static func _choices(home: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = [home]
	var step := TownWaterPlay.setting("search_step_m")
	var bearings := int(TownWaterPlay.setting("search_bearings"))
	for distance: int in range(1, int(TownWaterPlay.setting("search_rings")) + 1):
		for i: int in bearings:
			out.append(home + Vector2.from_angle(TAU * i / bearings) * distance * step)
	return out


static func _dry_side(id: String, row: Dictionary, at: Vector2) -> bool:
	if id == TownWaterPlay.PARCEL:
		return true
	var shore := WestRiver.shore_m(at) if id == TownWaterPlay.RIVER else PuckerLake.shore_m(at)
	return shore >= float(row.shore_m[0]) and shore <= float(row.shore_m[1])


static func _covered(farm: Node, cell: Vector2i, ground: Dictionary, ore: Dictionary, lanes: Dictionary) -> bool:
	var middle := (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
	return TownFronts.plot_at(cell) >= 0 or Footbridge.on_footprint(cell) or CoffeeTruck.on_lane(cell) \
		or BiomeData.is_road_cell(cell) or lanes.has(cell) or ground.has(cell) or ore.has(cell) or cell in farm.dug \
		or farm.forage_covered(middle)


static func foot(farm: Node, who: String) -> Vector2:
	var walkers: Node = farm._walkers()
	if who in walkers.rolling or who in walkers.driving or who in CoopBeds.in_bed:
		return Vector2.INF
	return TryoutCorner.standing(farm, who)


static func near(at: Vector2, spot: Vector2, slack: float = 0.0) -> bool:
	return at.is_finite() and spot.is_finite() and at.distance_to(spot) <= TownWaterPlay.setting("reach_m") + slack


static func in_reach(farm: Node, who: String, id: String, day: int, host_slack: bool = false) -> Vector2:
	var at := foot(farm, who)
	if not at.is_finite():
		return Vector2.INF
	var spot := place(farm, id, day)
	var slack := TownWaterPlay.setting("guest_slack_m") if host_slack and who != farm.HOST_PLAYER_ID else 0.0
	return spot if near(at, spot, slack) else Vector2.INF
