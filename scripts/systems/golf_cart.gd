class_name GolfCart
extends StaticBody3D

const PRICE := 480
const RANGE_M := 4000.0
const SIZE := Vector3(1.4, 1.93, 2.2)
const SITE := Rect2i(4, -6, 5, 3)
const SEAT := Vector3(0.36, 0.62, 0.21)
const REACH := 2.8
const OUT := "Get out of the cart first."
const ALLOWED := [&"drive_cart", &"npc_conversation", &"npc_prompt", &"npc_choose", &"npc_offer_seen", &"talk_to_npc",
	&"accept_mood_quest", &"decline_mood_quest", &"report_place", &"read_farm_board", &"read_station_log",
	&"book_shuttle", &"book_expedition", &"book_long_haul", &"go_to_bed", &"get_up", &"use_airlock"]
const KEEP := "Leave room for the carts."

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


static func clear(farm: Node, who: String, t: Transform3D, solids: Array[Rect2], foot: bool = false) -> bool:
	var box := bounds(t, Vector3.ONE * 0.6 if foot else SIZE)
	for other: String in farm.carts:
		if other != who and box.intersects(bounds(farm.carts[other].at)):
			return false
	for rid: String in farm.rover_transforms:
		if rid != GameState.TUNNEL_ROVER and not farm.rover_is_away(rid) and box.intersects(bounds(farm.rover_transforms[rid], Vector3(2.4, 1, 3.2))):
			return false
	for solid: Rect2 in solids:
		if box.intersects(solid):
			return false
	var low := Terrain.cell_at(box.position)
	var high := Terrain.cell_at(box.end)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			var cell := Vector2i(x, z)
			if farm.dug.has(cell) or farm.stone_pieces.get(cell) == StonePieces.WALL or (not solids.is_empty() and Structures.covers_cell(cell, farm.structures)):
				return false
	for p: Vector2 in [box.position, box.end, box.get_center(), Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y)]:
		if maxf(absf(p.x), absf(p.y)) > Terrain.HALF_M or FirstWheels.wading(p):
			return false
	return true


static func solids_for(farm: Node) -> Array[Rect2]:
	var solids := Structures.fixed_solids(farm.world_seed, GameState.BOULDERS.filter(farm.is_boulder_broken))
	for prop: Dictionary in BigScatter.props(farm.world_seed):
		solids.append(Structures._box_rect(prop.at, flat(prop.size) * 0.5))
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


func blocked(t: Transform3D, foot: bool = false) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = Walker.capsule() if foot else hull
	query.collision_mask = Walker.MASK
	var omit: Array[RID] = [get_rid()]
	if soil.is_valid():
		omit.append(soil)
	query.exclude = omit
	query.transform = t.translated(Vector3.UP * 1.12)
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


static func exit_at(farm: Node, who: String, passenger: bool = false) -> Vector3:
	var t: Transform3D = farm.carts[who].at
	var cart: GolfCart = CoopWalkers.cart_nodes.get(who) if farm == GameState else null
	var solids: Array[Rect2] = []
	if not cart:
		solids = solids_for(farm)
	for offset: Vector3 in FarmWalkers.SPOTS:
		var p := ground(farm, flat(t * (offset * Vector3(-0.7 if passenger else 0.7, 1, 0.7))))
		var trial := Transform3D(Basis.IDENTITY, p)
		if clear(farm, who, trial, solids, true) and (not cart or not cart.blocked(trial, true)):
			return p
	return Vector3.INF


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
