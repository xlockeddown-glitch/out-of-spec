class_name RoverAutopilot
extends RefCounted
## Pure rules and stop data for multi-rover farm autopilot routes (slice 69b).

const TABLE: StringName = &"farm_stops"
const MIN_STOPS: int = 2
const MAX_STOPS: int = 4
## Cruise speed along an autopilot route, m/s [PLACEHOLDER].
const SPEED_MPS: float = 4.0
## Distance from a stop's origin at which the rover advances to the next stop, m [PLACEHOLDER].
const ARRIVE_M: float = 0.5


## All named farm stops in data order.
static func stops() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in DataManager.get_records(TABLE):
		out.append(entry)
	return out


## All known stop ids in data order.
static func stop_ids() -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in DataManager.get_records(TABLE):
		out.append(str(entry["id"]))
	return out


static func is_known_stop(stop_id: String) -> bool:
	return not DataManager.get_record(TABLE, stop_id).is_empty()


static func stop_name(stop_id: String) -> String:
	var rec: Dictionary = DataManager.get_record(TABLE, stop_id)
	return str(rec.get("name", stop_id))


static func stop_position(stop_id: String) -> Vector3:
	var rec: Dictionary = DataManager.get_record(TABLE, stop_id)
	var pos: Variant = rec.get("position", [])
	if pos is Array and (pos as Array).size() == 3:
		return Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	return Vector3.ZERO


## Validates a saved `rover_routes` dictionary, or returns "".
static func routes_problem(routes: Variant) -> String:
	if not routes is Dictionary:
		return "'rover_routes' is not a dictionary."
	var dict: Dictionary = routes
	if dict.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return "'rover_routes' has too many entries."
	for rid: Variant in dict:
		if not rid is String or rid == "" or (rid as String).length() > CoopSession.MAX_TEXT or rid == GameState.TUNNEL_ROVER:
			return "'rover_routes' has a bad rover id."
		var entry: Variant = dict[rid]
		if not entry is Dictionary or (entry as Dictionary).size() != 2 or not (entry as Dictionary).has_all(["stops", "index"]):
			return "'rover_routes' has a malformed route."
		var stops_val: Variant = (entry as Dictionary)["stops"]
		var index_val: Variant = (entry as Dictionary)["index"]
		if not stops_val is Array or (stops_val as Array).size() < MIN_STOPS or (stops_val as Array).size() > MAX_STOPS:
			return "'rover_routes' has a route with too few or too many stops."
		for stop: Variant in stops_val:
			if not stop is String or not is_known_stop(stop as String):
				return "'rover_routes' has an unknown stop."
		if (stops_val as Array).count((stops_val as Array)[0]) == (stops_val as Array).size():
			return "'rover_routes' has a route of one repeated stop."
		if not index_val is int or (index_val as int) < 0 or (index_val as int) >= (stops_val as Array).size():
			return "'rover_routes' has a bad stop index."
	return ""


## Advances `current` toward `target` for `delta_s` seconds at SPEED_MPS.
## Returns { "transform": Transform3D, "arrived": bool }.
static func step_toward(current: Transform3D, target: Vector3, delta_s: float) -> Dictionary:
	var flat := Vector3(target.x - current.origin.x, 0.0, target.z - current.origin.z)
	var dist: float = flat.length()
	var step_m: float = SPEED_MPS * maxf(delta_s, 0.0)
	if dist <= ARRIVE_M or dist <= step_m:
		var basis: Basis = Basis.looking_at(flat.normalized(), Vector3.UP) if dist > 0.001 else current.basis
		return { "transform": Transform3D(basis, Vector3(target.x, current.origin.y, target.z)), "arrived": true }
	var dir: Vector3 = flat / dist
	var next_origin: Vector3 = current.origin + dir * step_m
	return { "transform": Transform3D(Basis.looking_at(dir, Vector3.UP), next_origin), "arrived": false }


## The tractor faces along the step, so its whole path is one long rectangle.
## Check nearby wall cells on the grid axes, then on the tractor's two axes.
static func crosses_wall(a: Vector2, b: Vector2, pieces: Dictionary[Vector2i, int]) -> bool:
	if pieces.is_empty() or a == b:
		return false
	var ahead := a.direction_to(b)
	var side := ahead.orthogonal()
	var centre := (a + b) * 0.5
	var length := a.distance_to(b) * 0.5 + Terrain.ROVER_HALF_LENGTH_M
	var extent := ahead.abs() * length + side.abs() * Terrain.ROVER_HALF_WIDTH_M
	var first := Terrain.cell_at(centre - extent)
	var last := Terrain.cell_at(centre + extent)
	var reach := (absf(ahead.x) + absf(ahead.y)) * Terrain.CELL_M * 0.5
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			if pieces.get(cell, -1) != StonePieces.WALL:
				continue
			var wall := (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
			if Structures.may_leave_solid(a, ahead, wall, Vector2.ONE * Terrain.CELL_M * 0.5):
				continue
			var gap := wall - centre
			if absf(gap.dot(ahead)) < length + reach and absf(gap.dot(side)) < Terrain.ROVER_HALF_WIDTH_M + reach:
				return true
	return false


## Where the gnat shelf usually stands (GlowGnats.TREE). See keep_off_shelf.
const SHELF_AT := Vector2(29.0, 7.0)

## Solids on the farm a tractor must not drive through: [centre, half size, turn] boxes and a round
## one, as the ground plan (x, z) of scenes/main_farm.tscn. Bram's bay is a back and two sides, open
## to the east; the fuel stand; the lab dome and the vestibule on its south-east side; the big rock, the badlands
## sign and the gnat shelf. tests/test_rover_lanes.gd checks every shape in the scene lies inside these.
const SOLID_BOXES: Array[Array] = [
	[Vector2(13.8, -2.0), Vector2(0.3, 2.4), 0.0],
	[Vector2(15.5, -4.1), Vector2(2.0, 0.3), 0.0],
	[Vector2(15.5, 0.1), Vector2(2.0, 0.3), 0.0],
	[Vector2(19.7, -5.1), Vector2(0.7, 0.4), 0.0],
	[LabDome.PORCH_AT, LabDome.PORCH_HALF, LabDome.PORCH_TURN],
	[Vector2(27.0, 3.0), Vector2(2.0, 2.0), 0.0],
	[Vector2(26.4, -0.55), Vector2(0.35, 0.2), 0.0],
	[SHELF_AT, Vector2(0.675, 0.37), -PI * 0.25],
	[Vector2(17.5, 2.4), Vector2(0.97, 0.15), -PI * 25.0 / 180.0],  # The job board by Bram's bay.
	[Vector2(17.0, -5.3), Vector2(-1.0, 0.56), 0.0],  # Dr. Lin's basket (BramBay.BASKET): a round one.
]
const DOME_AT := LabDome.CENTER
const DOME_R: float = LabDome.R
## Room kept round a solid: Terrain.ROVER_REACH_M less a hair, so a turn on the spot never touches it.
const CLEAR_M: float = 1.2
## Room kept when an end is already within CLEAR_M of it: the tractor's half width and a hair.
const SNUG_M: float = 0.85
## Where the bay opens on to its apron: the one place a tractor lines up with the deck.
const MOUTH := Vector2(19.0, -2.0)
const _EDGE_M: float = 0.05
const _HOPS: int = 12

static var _raw: Array[PackedVector2Array] = []
static var _snug: Array[PackedVector2Array] = []
static var _grown: Array[PackedVector2Array] = []
static var _nodes: PackedVector2Array = PackedVector2Array()
static var _dist: PackedFloat64Array = PackedFloat64Array()
static var _shelf: Vector2 = SHELF_AT


## A convex outline, anticlockwise on the (x, z) plane: a box turned by `turn`, or a round solid
## when `half.x < 0` (an octagon round it, `half.y` being the radius).
static func _outline(centre: Vector2, half: Vector2, turn: float, grow: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if half.x < 0.0:
		var apothem: float = half.y + grow
		for k: int in 8:
			out.append(centre + Vector2.from_angle(TAU * (k + 0.5) / 8.0) * (apothem / cos(PI / 8.0)))
		return out
	var u: Vector2 = Vector2.from_angle(turn) * (half.x + grow)
	var v: Vector2 = Vector2(-u.normalized().y, u.normalized().x) * (half.y + grow)
	out.append_array([centre - u - v, centre + u - v, centre + u + v, centre - u + v])
	var area: float = 0.0
	for i: int in out.size():
		area += out[i].cross(out[(i + 1) % out.size()])
	if area < 0.0:
		out.reverse()
	return out


static func _prepare() -> void:
	if not _nodes.is_empty():
		return
	# Not in `solids`: the deals of old farms are worked out from those alone.
	_lay_out(solids(_shelf) + TownFronts.hulls())


## Every solid, with the gnat shelf at `shelf`.
static func solids(shelf: Vector2 = SHELF_AT) -> Array[Array]:
	var shapes: Array[Array] = SOLID_BOXES.duplicate()
	for i: int in shapes.size():
		if shapes[i][0] == SHELF_AT:
			shapes[i] = [shelf, shapes[i][1], shapes[i][2]]
	shapes.append([DOME_AT, Vector2(-1.0, DOME_R), 0.0])
	return shapes


## The gnat shelf has two places (GlowGnats.shelf). Called before a route is priced or driven.
static func keep_off_shelf(shelf: Vector2) -> void:
	if shelf == _shelf:
		return
	_shelf = shelf
	_raw = []
	_snug = []
	_grown = []
	_nodes = PackedVector2Array()
	_dist = PackedFloat64Array()


## Runs `work` as if `solids` stood on the farm, then puts the real ones back.
static func among(solids: Array[Array], work: Callable) -> void:
	var kept := [_raw, _snug, _grown, _nodes, _dist]
	_raw = []
	_snug = []
	_grown = []
	_nodes = PackedVector2Array()
	_dist = PackedFloat64Array()
	_lay_out(solids)
	work.call()
	_raw = kept[0]
	_snug = kept[1]
	_grown = kept[2]
	_nodes = kept[3]
	_dist = kept[4]


static func _lay_out(shapes: Array[Array]) -> void:
	for shape: Array in shapes:
		_raw.append(_outline(shape[0], shape[1], shape[2], 0.0))
		_snug.append(_outline(shape[0], shape[1], shape[2], SNUG_M))
		_grown.append(_outline(shape[0], shape[1], shape[2], CLEAR_M))
	# A corner of each, just outside the room kept, unless another solid's room swallows it.
	var found: Array[Vector2] = [MOUTH]
	for shape: Array in shapes:
		for corner: Vector2 in _outline(shape[0], shape[1], shape[2], CLEAR_M + _EDGE_M):
			var inside: bool = false
			for poly: PackedVector2Array in _grown:
				inside = inside or _inside(poly, corner)
			if not inside:
				found.append(corner)
	_nodes = PackedVector2Array(found)
	var count: int = _nodes.size()
	_dist.resize(count * count)
	for a: int in count:
		for b: int in count:
			_dist[a * count + b] = 0.0 if a == b else (_nodes[a].distance_to(_nodes[b]) if _clear(_nodes[a], _nodes[b]) else INF)
	for k: int in count:
		for a: int in count:
			for b: int in count:
				_dist[a * count + b] = minf(_dist[a * count + b], _dist[a * count + k] + _dist[k * count + b])


## The solids' bare outlines on the (x, z) plane, for tests and for anything that must keep out.
static func solid_outlines() -> Array[PackedVector2Array]:
	_prepare()
	return _raw.duplicate()


static func _inside(poly: PackedVector2Array, at: Vector2) -> bool:
	for i: int in poly.size():
		var edge: Vector2 = poly[(i + 1) % poly.size()] - poly[i]
		if edge.cross(at - poly[i]) <= _EDGE_M * 0.1 * edge.length():
			return false
	return true


## Whether the straight run a to b goes through the inside of `poly`, more than a hair.
static func _cuts(poly: PackedVector2Array, a: Vector2, b: Vector2) -> bool:
	var along: Vector2 = b - a
	var enters: float = 0.0
	var leaves: float = 1.0
	for i: int in poly.size():
		var edge: Vector2 = poly[(i + 1) % poly.size()] - poly[i]
		var unit: Vector2 = edge.normalized()
		var at_a: float = unit.cross(a - poly[i])
		var speed: float = unit.cross(along)
		if absf(speed) < 0.000001:
			if at_a <= 0.0:
				return false
		elif speed > 0.0:
			enters = maxf(enters, -at_a / speed)
		else:
			leaves = minf(leaves, -at_a / speed)
		if leaves - enters <= 0.0:
			return false
	return (leaves - enters) * along.length() > 0.01


## Whether a to b is open ground. A solid whose room an end is already in is given less room, down
## to none, so a tractor parked tight by the bay can still drive out.
static func _clear(a: Vector2, b: Vector2) -> bool:
	for i: int in _grown.size():
		var poly: PackedVector2Array = _grown[i]
		if _inside(poly, a) or _inside(poly, b):
			poly = _snug[i]
			if _inside(poly, a) or _inside(poly, b):
				poly = _raw[i]
		if _cuts(poly, a, b):
			return false
	return true


## Use the pose as the cursor, so a save halfway round the shed needs no extra state: the next
## place to aim at is worked out from `here` alone. Straight at the target when that clears the
## bay, the fuel stand and the dome, else the shortest way through a few fixed corners.
static func waypoint(here: Vector3, target: Vector3) -> Vector3:
	_prepare()
	var at := Vector2(here.x, here.z)
	var goal := Vector2(target.x, target.z)
	var next: Vector2 = goal
	if not _clear(at, goal):
		var count: int = _nodes.size()
		var last: PackedFloat64Array = PackedFloat64Array()
		last.resize(count)
		for m: int in count:
			last[m] = _nodes[m].distance_to(goal) if _clear(_nodes[m], goal) else INF
		var best: float = INF
		for n: int in count:
			var first: float = at.distance_to(_nodes[n])
			if first < 0.05 or first >= best:
				continue
			var rest: float = INF
			for m: int in count:
				rest = minf(rest, _dist[n * count + m] + last[m])
			if first + rest < best and _clear(at, _nodes[n]):
				best = first + rest
				next = _nodes[n]
	return Vector3(next.x, here.y, next.y)


static func leg_m(here: Vector3, target: Vector3) -> float:
	target.y = here.y
	var metres: float = 0.0
	for i: int in _HOPS:
		var next: Vector3 = waypoint(here, target)
		metres += here.distance_to(next)
		here = next
		if here == target:
			return metres
	return metres + here.distance_to(target)
