class_name DrawnPosts
extends RefCounted
## Where the cute look draws its lamps and signs (slice 364): just outside the drawn path, never on
## it or on a doorstep, and well apart from each other. Display only. The rules keep reading
## RoadLamps.spots(), StationPlazas and ExitSignposts.signs(); this moves only the drawn posts.
## The spots come from the layout data and a fixed hash, so every farm, seed and guest with the
## look on sees the same posts, whatever was built first.

## No two lamps, of the roads or the plazas, stand closer than this.
const LAMP_GAP_M: float = 5.0
## A lamp stands this far outside the drawn edge, plus up to LAMP_VARY_M more.
const LAMP_OFF_M: float = 0.5
const LAMP_VARY_M: float = 0.45
## A post keeps at least this much off the drawn edge everywhere.
const CLEAR_M: float = 0.35
const LAMP_FROM_SIGN_M: float = 2.2
const SIGN_FROM_SIGN_M: float = 2.6
## Nothing stands this far in front of a door, or of a plaza sign's face.
const DOOR_FRONT_M: float = 3.5
const SIGN_FRONT_M: float = 3.0
const PAD_CLEAR_M: float = 0.5
## Steps along the path tried when a lamp's own place is taken.
const ALONG_M: Array[float] = [0.0, 1.5, -1.5, 3.0, -3.0, 4.5, -4.5]

static var _key: Array = []
static var _lamps: Dictionary[StringName, Array] = {}
static var _plaza_lamps: Dictionary[String, Array] = {}
static var _plaza_signs: Dictionary[String, Vector2] = {}
static var _exit_signs: Dictionary[StringName, Vector2] = {}
static var _solid: Array[Rect2] = []
static var _doors: Array[Dictionary] = []


## A road's drawn lamps. A lamp with no good place near its road is left out.
static func lamps(id: StringName) -> Array[Vector2]:
	_work_out()
	var out: Array[Vector2] = []
	out.assign(_lamps.get(id, []))
	return out


static func plaza_lamps(plaza: Dictionary) -> Array[Vector2]:
	_work_out()
	var out: Array[Vector2] = []
	out.assign(_plaza_lamps[String(plaza.get("id", ""))])
	return out


static func plaza_sign(plaza: Dictionary) -> Vector2:
	_work_out()
	return _plaza_signs[String(plaza.get("id", ""))]


static func plaza_sign_yaw(plaza: Dictionary) -> float:
	var toward: Vector2 = StationLayout.point(plaza.at) - plaza_sign(plaza)
	return atan2(toward.x, toward.y)


static func exit_sign(entry: Dictionary) -> Vector2:
	_work_out()
	return _exit_signs.get(entry["id"], entry["at"])


## Always in the same order: signs, then plaza lamps, then road lamps.
static func _work_out() -> void:
	if is_same(PathNetwork.lines(), _key):
		return
	_key = PathNetwork.lines()
	_lamps.clear()
	_plaza_lamps.clear()
	_plaza_signs.clear()
	_exit_signs.clear()
	_solid = _solid_boxes()
	_doors = DrawnPaths.aprons()
	for entry: Dictionary in ExitSignposts.signs():
		_exit_signs[entry["id"]] = _exit_sign_spot(entry)
	for plaza: Dictionary in StationLayout.plazas():
		_plaza_signs[String(plaza.get("id", ""))] = _plaza_sign_spot(plaza)
	var taken: Array[Vector2] = []
	for plaza: Dictionary in StationLayout.plazas():
		var ring: Array[Vector2] = _plaza_ring(plaza, taken)
		_plaza_lamps[String(plaza.get("id", ""))] = ring
		taken.append_array(ring)
	# Roads with few lamps choose first, so a short branch is never left dark by its neighbour.
	var ids: Array[StringName] = RoadLamps.lamp_ids()
	var order: Array = range(ids.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var gap: int = RoadLamps.spots(ids[a]).size() - RoadLamps.spots(ids[b]).size()
		return gap < 0 or (gap == 0 and a < b))
	for at_index: int in order:
		var id: StringName = ids[at_index]
		var found: Array[Vector2] = []
		for spot: Vector2 in RoadLamps.spots(id):
			var at: Vector2 = _beside_path(spot, taken)
			if at != Vector2.INF:
				found.append(at)
				taken.append(at)
		_lamps[id] = found


## 0..1 from the place itself, the same on every machine.
static func _vary(at: Vector2, salt: int) -> float:
	return float(SurfaceScatter.cell_hash(0, roundi(at.x * 10.0), roundi(at.y * 10.0), salt) & 255) / 255.0


static func _plaza_ring(plaza: Dictionary, taken: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var middle: Vector2 = StationLayout.point(plaza.at)
	for i: int in StationPlazas.LAMPS_PER_PLAZA:
		var around: float = 45.0 + 90.0 * i
		var home: Vector2 = middle + Vector2.from_angle(deg_to_rad(-around))
		around += lerpf(-14.0, 14.0, _vary(home, 361))
		var ring_m: float = DrawnPaths.plaza_m(plaza) + LAMP_OFF_M + LAMP_VARY_M * _vary(home, 362)
		out.append(_ring_spot(middle, ring_m, around, taken + out))
	return out.filter(func(spot: Vector2) -> bool: return spot != Vector2.INF)


## The nearest free place round the ring, then a little further out.
static func _ring_spot(middle: Vector2, ring_m: float, around: float, taken: Array[Vector2]) -> Vector2:
	for out_m: float in [0.0, 0.8, 1.6]:
		for step: int in 25:
			@warning_ignore("integer_division")
			var turn: float = float((step + 1) / 2) * 6.0 * (1.0 if step % 2 == 0 else -1.0)
			var spot: Vector2 = middle + Vector2.from_angle(deg_to_rad(-around - turn)) * (ring_m + out_m)
			if _lamp_fits(spot, taken):
				return spot
	return Vector2.INF


## The drawn place for the road lamp whose gameplay spot is `from`.
static func _beside_path(from: Vector2, taken: Array[Vector2]) -> Vector2:
	var home: Dictionary = _nearest_path(from)
	var first: float = 1.0 if _vary(from, 363) < 0.5 else -1.0
	var off: float = LAMP_OFF_M + LAMP_VARY_M * _vary(from, 364)
	var slide: float = lerpf(-1.2, 1.2, _vary(from, 365))
	for along: float in ALONG_M:
		var here: Dictionary = _nearest_path(home.at + home.way * (along + slide))
		for side: float in [first, -first]:
			var way: Vector2 = here.way
			var spot: Vector2 = here.at + way.orthogonal() * side * (here.half + off)
			if _lamp_fits(spot, taken):
				return spot
	return Vector2.INF


## The nearest point of any drawn path's middle line, its direction and half width there.
static func _nearest_path(from: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var gap: float = INF
	for piece: Array in DrawnPaths.strokes():
		var a: Vector2 = piece[0]
		var b: Vector2 = piece[1]
		var at: Vector2 = Geometry2D.get_closest_point_to_segment(from, a, b)
		if a != b and from.distance_squared_to(at) < gap:
			gap = from.distance_squared_to(at)
			best = {"at": at, "way": (b - a).normalized(), "half": lerpf(piece[2], piece[3], a.distance_to(at) / a.distance_to(b))}
	return best


static func _lamp_fits(at: Vector2, taken: Array[Vector2]) -> bool:
	if not _post_fits(at, RoadLamps.HEAD_SIZE_M * 0.5) or not _apart(at, taken, LAMP_GAP_M):
		return false
	for id: StringName in _exit_signs:
		if at.distance_to(_exit_signs[id]) < LAMP_FROM_SIGN_M:
			return false
	for plaza: Dictionary in StationLayout.plazas():
		var board: Vector2 = _plaza_signs[String(plaza.get("id", ""))]
		var front: Vector2 = (StationLayout.point(plaza.at) - board).normalized()
		if at.distance_to(board) < LAMP_FROM_SIGN_M \
				or _in_front(at, board, front, StationPlazas.BOARD_SIZE.x * 0.5, SIGN_FRONT_M):
			return false
	return true


static func _apart(at: Vector2, others: Array[Vector2], gap_m: float) -> bool:
	return others.all(func(other: Vector2) -> bool: return at.distance_to(other) >= gap_m)


static func _in_front(at: Vector2, door: Vector2, out: Vector2, half_m: float, reach_m: float) -> bool:
	var from: Vector2 = at - door
	return from.dot(out) > 0.0 and from.dot(out) < reach_m and absf(from.dot(out.orthogonal())) < half_m


## Off the path, the plot, the pads, every built thing and the front of every door.
static func _post_fits(at: Vector2, half_m: float) -> bool:
	if maxf(absf(at.x), absf(at.y)) > Terrain.HALF_M - 1.0 \
			or maxf(absf(at.x), absf(at.y)) < BiomeData.PLOT_HALF_M + PAD_CLEAR_M:
		return false
	if DrawnPaths.on_drawn_path(at, half_m + CLEAR_M):
		return false
	for apron: Dictionary in _doors:
		if _in_front(at, apron.at, apron.out, apron.half + CLEAR_M, DOOR_FRONT_M):
			return false
	for box: Rect2 in _solid:
		if box.grow(half_m).has_point(at):
			return false
	return true


## Both ends of a board are clear as well as its post.
static func _board_fits(at: Vector2, yaw: float, half_m: float) -> bool:
	var across := Vector2(cos(yaw), -sin(yaw)) * half_m
	return _post_fits(at, 0.1) and not RiverPumpSite.sign_blocked(at) and not DrawnPaths.on_drawn_path(at + across, 0.1) \
		and not DrawnPaths.on_drawn_path(at - across, 0.1)


static func _exit_sign_spot(entry: Dictionary) -> Vector2:
	var home: Vector2 = entry["at"]
	var direction: Vector2 = entry["direction"]
	var yaw: float = atan2(-direction.x, -direction.y)
	var others: Array[Vector2] = []
	others.assign(_exit_signs.values())
	# Its own place if it can, else the nearest free one.
	for ring: int in 17:
		for step: int in (1 if ring == 0 else 16):
			var spot: Vector2 = home + Vector2.from_angle(TAU * step / 16.0) * ring * 0.5
			if _board_fits(spot, yaw, ExitSignposts.BOARD_SIZE.x * 0.5) and _apart(spot, others, SIGN_FROM_SIGN_M):
				return spot
	return home


static func _plaza_sign_spot(plaza: Dictionary) -> Vector2:
	var middle: Vector2 = StationLayout.point(plaza.at)
	var home: Vector2 = StationPlazas.sign_at(plaza) - middle
	var others: Array[Vector2] = []
	others.assign(_exit_signs.values())
	var ring_m: float = maxf(home.length(), DrawnPaths.plaza_m(plaza) + 0.8)
	for out_m: float in [0.0, 0.6, 1.2]:
		for step: int in 36:
			@warning_ignore("integer_division")
			var turn: float = float((step + 1) / 2) * 10.0 * (1.0 if step % 2 == 0 else -1.0)
			var away: Vector2 = home.normalized().rotated(deg_to_rad(turn))
			var spot: Vector2 = middle + away * (ring_m + out_m)
			if _board_fits(spot, atan2(-away.x, -away.y), StationPlazas.BOARD_SIZE.x * 0.5) and _apart(spot, others, SIGN_FROM_SIGN_M):
				return spot
	return middle + home


## Everything fixed a post must not stand in: the same for every seed, so no lamp moves with it.
## Seeded rocks stay out of the way themselves: they keep off the paths and the plazas, and
## test_drawn_paths checks them against every post on several seeds.
static func _solid_boxes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var boxes: Array[Vector4] = BiomeData.spots(0)
	boxes.append_array(LandingDressing.parts().values())
	for box: Vector4 in boxes:
		out.append(LandmarkDressing.footprint(Vector2(box.x, box.y), Vector2(box.z, box.w)).grow(RoadLamps.SPOT_CLEAR_M))
	for feet: Dictionary in [LabQuarterDressing.landmark_footprints(), FrostDressing.landmark_footprints(),
			LandingDressing.landmark_footprints(), BasaltDressing.landmark_footprints(), FarmYard.landmark_footprints(),
			RelayArchLandmarks.landmark_footprints(), ColonyRuin.landmark_footprints(), MaybeShed.landmark_footprints(),
			ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(),
			GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(),
			QuietHouseDoor.landmark_footprints(), QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints(),
			Structures.Lots.footprints(), UmbraCamp.landmark_footprints(), CupboardCrack.landmark_footprints(), SnowBank.landmark_footprints(), {"SnowPlay": SnowPlay.PATCH.grow(2)}]:
		for foot: Rect2 in feet.values():
			out.append(foot.grow(0.2))
	for spot: Vector2 in [Fishing.DINER, Fishing.FALLBACK]:
		out.append(Rect2(spot - Vector2.ONE, Vector2(2, 2)).grow(0.4))
	out.append(RobotStand.FOOTPRINT.grow(0.2))
	for id: StringName in BiomeMarkers.spoke_ids():
		var pad: Vector2 = BiomeData.marker(id)
		out.append(LandmarkDressing.footprint(pad, Vector2.ONE * (BiomeData.PAD_HALF_M + PAD_CLEAR_M)))
		out.append(LandmarkDressing.footprint(pad + Vector2(BiomeMarkers.SIGN_OFFSET_M, 0.0), Vector2(0.9, 1.5)))
	out.append(LandmarkDressing.footprint(Vector2(GameState.TUNNEL_PAD.x, GameState.TUNNEL_PAD.z), Vector2.ONE * (BiomeData.PAD_HALF_M + PAD_CLEAR_M)))
	return out
