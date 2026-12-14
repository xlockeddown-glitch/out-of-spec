class_name LabQuarterDressing
extends LandmarkDressing
## Fixed visual pads and comms antennas along the relay road.

# [PLACEHOLDER] Metres along and signed metres across the relay road.
# The square pads need 6 m of offset to keep their inside corners off the road.
const ROAD_SPOTS: Array[Vector2] = [
	# Slice 335: the gate_northwest-science_hub path takes the south side past about 46 m, so
	# both south pads now stand before it (they were at 42 and 63). Sides still alternate.
	Vector2(38.0, -6.0),
	Vector2(59.0, 6.0),
	Vector2(44.0, -6.0),
	Vector2(81.0, 6.0),
]
const PAD_HALF_M: float = 2.4
const PAD_HEIGHT_M: float = 0.3
# The pad's top layer is only a rim and corner bolts; the solid deck ends at 0.2 m.
const PAD_DECK_M: float = 0.2
const ANTENNA_HALF_M: float = 0.75
const ANTENNA_INSET_M: float = 1.4
const CLEAR_M: float = 1.0
const ROAD_CLEAR_M: float = 2.5
const BIOME: StringName = &"lab_quarter"


static func spots() -> Array[Vector2]:
	var pads: Array[Vector2] = []
	for spot: Vector2 in ROAD_SPOTS:
		pads.append(Terrain.RELAY_WAY * spot.x + Terrain.RELAY_WAY.orthogonal() * spot.y)
	return pads


static func _antenna_at(at: Vector2) -> Vector2:
	var across: Vector2 = Terrain.RELAY_WAY.orthogonal()
	return at + across.sign() * signf(at.dot(across)) * ANTENNA_INSET_M


static func landmark_footprints() -> Dictionary[String, Rect2]:
	var feet: Dictionary[String, Rect2] = {}
	var pads: Array[Vector2] = spots()
	for i: int in pads.size():
		feet["Pad_%d" % i] = footprint(pads[i], Vector2.ONE * PAD_HALF_M)
		feet["Antenna_%d" % i] = footprint(_antenna_at(pads[i]), Vector2.ONE * ANTENNA_HALF_M)
	return feet


static func all_clear() -> bool:
	for at: Vector2 in spots():
		if not clear(at):
			return false
	return true


static func clear(at: Vector2) -> bool:
	if BiomeData.biome_at(at) != BIOME or BiomeData.biome_at(_antenna_at(at)) != BIOME:
		return false
	var foot: Rect2 = footprint(at, Vector2.ONE * PAD_HALF_M)
	var margin: Rect2 = foot.grow(CLEAR_M)
	var road_half: float = absf(Terrain.RELAY_WAY.x) * PAD_HALF_M + absf(Terrain.RELAY_WAY.y) * PAD_HALF_M
	if absf(at.dot(Terrain.RELAY_WAY.orthogonal())) - road_half < ROAD_CLEAR_M:
		return false
	# Off the plazas (slice 335).
	if StationPlazas.near(at, PAD_HALF_M + CLEAR_M):
		return false
	if _point_gap(margin, Vector2.ZERO) <= Terrain.FARM_LEVEL_M or _point_gap(margin, Terrain.RELAY) <= Terrain.RELAY_LEVEL_M:
		return false
	var marker: Vector2 = BiomeData.marker(BIOME)
	var sign_at: Vector2 = marker + Vector2(BiomeMarkers.SIGN_OFFSET_M, 0.0)
	var sign_half := Vector2(BiomeMarkers.BOARD_SIZE.x, BiomeMarkers.SIGN_DEPTH_M) * 0.5
	if margin.intersects(footprint(marker, Vector2.ONE * BiomeData.PAD_HALF_M), true) or margin.intersects(footprint(sign_at, sign_half), true):
		return false
	for road: Array in BiomeData.road_lines():
		for i: int in range(road.size() - 1):
			if _near_segment(margin, road[i], road[i + 1], BiomeData.ROAD_HALF_M + BiomeData.ROAD_EDGE_M):
				return false
	for id: StringName in RoadLamps.lamp_ids():
		for lamp: Vector2 in RoadLamps.spots(id):
			if margin.intersects(footprint(lamp, Vector2.ONE * RoadLamps.HEAD_SIZE_M * 0.5), true):
				return false
	for box: Vector4 in BiomeData.spots():
		if margin.intersects(footprint(Vector2(box.x, box.y), Vector2(box.z, box.w)), true):
			return false
	# Every big prop fits in its scatter cell. Check every candidate cell the
	# margin touches against the seed-independent recipe and grade rules.
	var first := Vector2i((margin.position / SurfaceScatter.CELL_M).floor())
	var last := Vector2i((margin.end / SurfaceScatter.CELL_M).floor())
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var middle: Vector2 = (Vector2(x, z) + Vector2.ONE * 0.5) * SurfaceScatter.CELL_M
			var grade: int = SurfaceScatter.grade_for(middle)
			if BigScatter.CHANCE[grade] == 0:
				continue
			for entry: Dictionary in DensityData.clutter(BiomeData.density(BiomeData.biome_at(middle))):
				if BigScatter.RECIPES.has(StringName(entry["kind"])):
					return false
	return _ground_spread(foot) <= BiomeData.PAD_SPREAD_MAX_M


static func _point_gap(box: Rect2, at: Vector2) -> float:
	return at.distance_to(at.clamp(box.position, box.end))


static func _near_segment(box: Rect2, a: Vector2, b: Vector2, reach: float) -> bool:
	if _point_gap(box, a) <= reach or _point_gap(box, b) <= reach:
		return true
	var corners: Array[Vector2] = [box.position, Vector2(box.end.x, box.position.y),
		box.end, Vector2(box.position.x, box.end.y)]
	for i: int in corners.size():
		if BiomeData.segment_gap(corners[i], a, b) <= reach:
			return true
		if Geometry2D.segment_intersects_segment(a, b, corners[i], corners[(i + 1) % corners.size()]) != null:
			return true
	return false


static func _ground_spread(foot: Rect2) -> float:
	var low: float = INF
	var high: float = -INF
	# Interpolated terrain has extrema at the clipped 1 m grid vertices.
	for z: int in range(floori(foot.position.y), ceili(foot.end.y) + 1):
		for x: int in range(floori(foot.position.x), ceili(foot.end.x) + 1):
			var at: Vector2 = Vector2(x, z).clamp(foot.position, foot.end)
			var height_m: float = Terrain.height(at, {}, true)
			low = minf(low, height_m)
			high = maxf(high, height_m)
	return high - low


func _ready() -> void:
	build(GameState.dug)
	cover(GameState.stone_pieces)
	GameState.terrain_changed.connect(func() -> void: settle(GameState.dug))
	GameState.stone_changed.connect(func() -> void: cover(GameState.stone_pieces))


func build(dug: Dictionary[Vector2i, int]) -> void:
	var feet: Dictionary[String, Rect2] = landmark_footprints()
	for i: int in ROAD_SPOTS.size():
		var pad_name: String = "Pad_%d" % i
		var antenna_name: String = "Antenna_%d" % i
		var pad: Node3D = place(pad_name, feet[pad_name])
		model(pad, "lab_quarter_pad", 0.1).scale *= Vector3(2.0, 1.0, 2.0)
		var antenna: Node3D = place(antenna_name, feet[antenna_name])
		antenna.position.y = pad.position.y + PAD_DECK_M
		LabTowerKinds.build(antenna, LabTowerKinds.kind_for(i))
		watch_footprint(antenna, feet[pad_name])
	settle(dug)
