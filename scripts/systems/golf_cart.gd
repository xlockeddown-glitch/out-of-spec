class_name GolfCart
extends StaticBody3D

const PRICE := 480
const RANGE_M := 4000.0
const SIZE := Vector3(1.4, 1.93, 2.2)
const SITE := Rect2i(4, -6, 5, 3)
const ID := "cart_"
const SEAT := Vector3(0.36, 0.62, 0.21)
const REACH := 2.8
const OUT := "Get out of the cart first."
const ALLOWED := [&"drive_cart", &"skip_first", &"npc_conversation", &"npc_prompt", &"npc_choose", &"npc_offer_seen", &"talk_to_npc",
	&"accept_mood_quest", &"decline_mood_quest", &"report_place", &"read_farm_board", &"read_station_log",
	&"book_shuttle", &"book_expedition", &"book_long_haul", &"go_to_bed", &"get_up", &"use_airlock"]
const KEEP := "Leave room for the carts."
const IN_THE_WAY := "The cart is in the way. Move it."
const FAR := Transform3D(Basis.IDENTITY, Vector3(1e6, 0, 1e6))
const ROVER_HALF := Vector2(1.2, 1.6)
const CORNERS: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]
## Less than this is standing against something, not in it.
const TOUCH_M := 0.001

var body := ModelSlot.new()
var wheels: Array[Node3D] = []
var previous_yaw: float = NAN
var roll := 0.0
var soil: RID
var hull := BoxShape3D.new()


static func valid(rows: Variant, guests: Array) -> bool:
	if not rows is Dictionary or rows.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	for who: Variant in rows:
		var row: Variant = rows[who]
		if not who is String or (who != GameState.HOST_PLAYER_ID and not who in guests):
			return false
		if not row is Dictionary or row.size() != 2 or not row.get("at") is Transform3D:
			return false
		if not row.get("used") is float or not is_finite(row.used) or row.used < 0 or row.used > RANGE_M:
			return false
		var t: Transform3D = row.at
		if not t.is_finite() or not t.basis.is_equal_approx(Basis(Vector3.UP, t.basis.get_euler().y)):
			return false
		if t.origin.abs()[t.origin.abs().max_axis_index()] > Terrain.HALF_M:
			return false
	return true


static func problem(farm: Node, who: String) -> String:
	if farm.carts.has(who):
		return "You've got a cart, Doc."
	if not FirstWheels.owns(farm.rides, who, FirstWheels.ELECTRIC):
		return "Try the electric scooter first, Doc."
	if farm.skill_level("driving", who) < 8:
		return "Needs Driving 8"
	return "Short on credits." if farm.credits < PRICE else ""


static func ground(farm: Node, p: Vector2) -> Vector3:
	return Vector3(p.x, Terrain.height(p, farm.dug), p.y)


static func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


static func bounds(t: Transform3D, size: Vector3 = SIZE) -> Rect2:
	var span := flat(t.basis.x.abs() * size.x + t.basis.z.abs() * size.z)
	return Rect2(flat(t.origin) - span * 0.5, span)


## How deep two upright boxes overlap on the ground: 0 or less when they are apart.
## Plain numbers, as it runs for every solid on every step. `side` is a box's own x.
static func depth(at: Vector2, side: Vector2, half: Vector2, other_at: Vector2, other_side: Vector2, other_half: Vector2) -> float:
	var gap := other_at - at
	var along := absf(side.dot(other_side))
	var across := absf(side.cross(other_side))
	var deep := half.x + other_half.x * along + other_half.y * across - absf(gap.dot(side))
	if deep <= 0.0:
		return deep
	deep = minf(deep, half.y + other_half.x * across + other_half.y * along - absf(side.cross(gap)))
	if deep <= 0.0:
		return deep
	deep = minf(deep, other_half.x + half.x * along + half.y * across - absf(gap.dot(other_side)))
	return minf(deep, other_half.y + half.x * across + half.y * along - absf(other_side.cross(gap)))


## True if the box may not stand at `t`. One already in the way at `from` may only come out.
static func _hits(t: Transform3D, from: Transform3D, half: Vector2, at: Vector2, side: Vector2, other_half: Vector2) -> bool:
	if depth(flat(t.origin), flat(t.basis.x).normalized(), half, at, side, other_half) <= TOUCH_M:
		return false
	if depth(flat(from.origin), flat(from.basis.x).normalized(), half, at, side, other_half) <= TOUCH_M:
		return true
	return _off_spine(flat(t.origin), at, side, other_half) < _off_spine(flat(from.origin), at, side, other_half) - 0.00001


## How far a point is from the line down the middle of a box. It never falls on the way
## out, whichever side that is, and always falls on the way across.
static func _off_spine(p: Vector2, at: Vector2, side: Vector2, half: Vector2) -> float:
	var local := Vector2((p - at).dot(side), side.cross(p - at))
	var spine := Vector2(maxf(half.x - half.y, 0.0), maxf(half.y - half.x, 0.0))
	return local.distance_to(local.clamp(-spine, spine))


## Where a rover is now. rover_transforms only follows a driven rover when it is parked or saved.
static func _rover_at(farm: Node, rid: String) -> Transform3D:
	var now: Variant = farm._rover_transform_now(rid) if farm == GameState or farm.rovers_node != null else null
	return now if now != null else farm.rover_transforms[rid]


static func clear(farm: Node, who: String, t: Transform3D, solids: Array[Rect2], foot: bool = false, from: Transform3D = FAR) -> bool:
	var size := Vector3.ONE * 0.6 if foot else SIZE
	var half := flat(size) * 0.5
	for other: String in farm.carts:
		var parked: Transform3D = farm.carts[other].at
		if other != who and _hits(t, from, half, flat(parked.origin), flat(parked.basis.x).normalized(), flat(SIZE) * 0.5):
			return false
	for rid: String in farm.rover_transforms:
		if rid != GameState.TUNNEL_ROVER and not farm.rover_is_away(rid):
			var rover := _rover_at(farm, rid)
			if _hits(t, from, half, flat(rover.origin), flat(rover.basis.x).normalized(), ROVER_HALF):
				return false
	for solid: Rect2 in solids:
		if _hits(t, from, half, solid.get_center(), Vector2.RIGHT, solid.size * 0.5):
			return false
	var box := bounds(t, size)
	var low := Terrain.cell_at(box.position)
	var high := Terrain.cell_at(box.end)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			var cell := Vector2i(x, z)
			if farm.dug.has(cell) or farm.stone_pieces.get(cell) == StonePieces.WALL:
				if _hits(t, from, half, (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M, Vector2.RIGHT, Vector2.ONE * 0.5 * Terrain.CELL_M):
					return false
			var origin := Structures.NO_ORIGIN if solids.is_empty() else Structures.find_origin(cell, farm.structures)
			if origin == Structures.NO_ORIGIN or not Structures.blocks(farm.structures[origin].kind):
				continue
			# The same box as its body on the farm scene (StructuresView).
			var wide := Vector2(Structures.footprint_size(farm.structures[origin].kind, int(farm.structures[origin].get("rot", 0)))) * 0.5 * Terrain.CELL_M
			if _hits(t, from, half, Vector2(origin) * Terrain.CELL_M + wide, Vector2.RIGHT, wide * 0.92):
				return false
	for corner: Vector2 in CORNERS:
		var p := flat(t * Vector3(corner.x * half.x, 0, corner.y * half.y))
		if maxf(absf(p.x), absf(p.y)) > Terrain.HALF_M or FirstWheels.wading(p):
			return false
	return true


## True if a cart is over any of the cell.
static func covers(t: Transform3D, cell: Vector2i) -> bool:
	return depth(flat(t.origin), flat(t.basis.x).normalized(), flat(SIZE) * 0.5,
			(Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M, Vector2.RIGHT, Vector2.ONE * 0.5 * Terrain.CELL_M) > TOUCH_M


static func solids_for(farm: Node) -> Array[Rect2]:
	var solids := Structures.fixed_solids(farm.world_seed, GameState.BOULDERS.filter(farm.is_boulder_broken), Fishing.counter(farm))
	for prop: Dictionary in BigScatter.props(farm.world_seed):
		solids.append(Structures._box_rect(prop.at, flat(prop.size) * 0.5))
	solids.append_array(TownFronts.solids(farm))
	return solids


static func parking(farm: Node, who: String, start: Transform3D = Transform3D.IDENTITY) -> Transform3D:
	var solids := solids_for(farm)
	var t := start
	if farm.carts.has(who):
		for ring: int in 25:
			for i: int in maxi(1, ring * 6):
				t.origin = ground(farm, flat(start.origin) + Vector2.from_angle(TAU * i / maxi(1, ring * 6)) * ring * 0.5)
				if clear(farm, who, t, solids):
					return t
	for z: float in [-7.5, -10.5]:
		for x: float in [15.0, 12.5, 10.0]:
			t = Transform3D(Basis.IDENTITY, ground(farm, Vector2(x, z)))
			if clear(farm, who, t, solids):
				return t
	return Transform3D(Basis.IDENTITY, Vector3.INF)


func _init() -> void:
	input_ray_pickable = false
	collision_mask = 0
	hull.size = SIZE
	var shape := CollisionShape3D.new()
	shape.shape = hull
	shape.position.y = SIZE.y * 0.5
	add_child(shape)


## True if something solid stands at `t`. A cart already in something at `from` may only come out of it.
func blocked(t: Transform3D, foot: bool = false, from: Transform3D = FAR) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = Walker.capsule() if foot else hull
	query.collision_mask = Walker.MASK
	var omit: Array[RID] = [get_rid()]
	if soil.is_valid():
		omit.append(soil)
	query.exclude = omit
	query.transform = t.translated(Vector3.UP * 1.12)
	var space := get_world_3d().direct_space_state
	var hits := space.intersect_shape(query, 8)
	if hits.is_empty():
		return false
	if from == FAR:
		return true
	query.transform = from.translated(Vector3.UP * 1.12)
	var before: Array[RID] = []
	for hit: Dictionary in space.intersect_shape(query, 8):
		before.append(hit.rid)
	for hit: Dictionary in hits:
		if not hit.rid in before:
			return true
	var points := space.collide_shape(query, 8)
	if points.is_empty():
		return false
	var middle := Vector2.ZERO
	for point: Vector3 in points:
		middle += flat(point) / points.size()
	return flat(t.origin).distance_to(middle) < flat(from.origin).distance_to(middle) - 0.00001


## Whose cart or sidecar `id` is, or "" for a rover. These two share one kind of passenger seat.
static func owner_of(id: String) -> String:
	for prefix: String in [ID, Motorcycle.ID]:
		if id.begins_with(prefix):
			return id.trim_prefix(prefix)
	return ""


## Clear ground beside a sidecar. Its driver may still sit there, so that spot counts as taken.
static func exit_beside(farm: Node, t: Transform3D) -> Vector3:
	# The open side first: the sidecar takes up the near spot on the other.
	return _exit_from(farm, t, "", 0.7, "", null)


static func exit_at(farm: Node, who: String, passenger: bool = false) -> Vector3:
	var t: Transform3D = farm.carts[who].at
	if farm == GameState and CoopWalkers.driving.has(who) and CoopWalkers.out.has(who):
		t = transform_of(CoopWalkers.out[who])  # a guest's row is up to a second old
	var cart: GolfCart = CoopWalkers.cart_nodes.get(who) if farm == GameState else null
	var skip := who if not passenger or farm._walkers().driving.has(who) else ""
	return _exit_from(farm, t, who, -0.7 if passenger else 0.7, skip, cart)


static func _exit_from(farm: Node, t: Transform3D, who: String, side: float, skip: String, cart: GolfCart) -> Vector3:
	var solids: Array[Rect2] = []
	if not cart:
		solids = solids_for(farm)
	var walkers: Node = farm._walkers()
	for offset: Vector3 in FarmWalkers.SPOTS:
		var p := ground(farm, flat(t * (offset * Vector3(side, 1, 0.7))))
		if walkers.spot_taken(p, skip):
			continue
		var trial := Transform3D(Basis.IDENTITY, p)
		if clear(farm, who, trial, solids, true) and not (cart.blocked(trial, true) if cart else body_at(walkers, p)):
			return p
	return Vector3.INF


## True if a body on the open farm scene stands where a walker would. The farm's data can't see those.
static func body_at(walkers: Node, p: Vector3) -> bool:
	var scene: FarmWalkers = walkers.farm_walkers
	if not is_instance_valid(scene) or not scene.is_inside_tree():
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = Walker.capsule()
	query.collision_mask = Walker.MASK
	if scene.rover and scene.rover.ground:
		query.exclude = [scene.rover.ground.get_rid()]
	query.transform.origin = p + Vector3.UP * 1.12
	return not scene.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


static func transform_of(pose: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, pose[3]), CoopWalkers.spot(pose))


func _ready() -> void:
	body.model_path = "res://assets/voxels_cute/golf_cart.glb"
	body.model_scale = 0.1
	add_child(body)
	for wheel: Node3D in body.find_children("wheel_*", "MeshInstance3D", true, false):
		wheels.append(wheel)


func animate(ground_view: TerrainGround, speed: float, delta: float) -> void:
	soil = ground_view.get_rid() if ground_view else RID()
	if GameClock.paused or delta <= 0:
		return
	if ground_view and not GameSettings.reduced_effects():
		body.global_basis = ground_view.lie_at(global_position, -global_basis.z, 0.72, 0.575)
	else:
		body.basis = Basis.IDENTITY
	var step := speed * delta
	var steer := angle_difference(previous_yaw, rotation.y) / step if is_finite(previous_yaw) and absf(step) > 0.001 else 0.0
	previous_yaw = rotation.y
	roll = wrapf(roll - step / 0.225, -PI, PI)
	for wheel: Node3D in wheels:
		wheel.rotation = Vector3(roll, clampf(steer * 1.44, -0.48, 0.48) if wheel.position.z < 0 else 0.0, 0)
