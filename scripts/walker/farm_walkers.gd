class_name FarmWalkers
extends Node3D
## Everyone on foot on the farm, as CoopWalkers has them.

## The caption after the key, when the rover is in reach (the world prompt says "Get in rover").
const GET_IN_CAPTION: String = "get in the rover"
## Where to get out, from the rover's middle: left, right, behind, in front.
const SPOTS: Array[Vector3] = [Vector3(-2, 0, 0), Vector3(2, 0, 0), Vector3(0, 0, 2.6), Vector3(0, 0, -2.6)]
## The spot is tried this far above the ground, for a slope.
const LIFT_M: float = 0.35
## A friend's walker catches up at this rate, and beyond this far goes at once [PLACEHOLDER].
const SMOOTH_PER_S: float = 12.0
const JUMP_M: float = 4.0
## Farther than this from where it was, this screen's own was moved by the host.
const MOVED_M: float = 0.5

var shovel: FarmShovel
var rover: RoverController
var camera: IsoCamera
## Returns the RoverController for a rover_id on this farm, or null.
var rover_for_id: Callable
## Returns Array[RoverController] of other players' farm rovers on this farm.
var other_rovers: Callable

## How the rover-distance caption starts (slice 349 drops it during the errand; slice 1071 says it only from far off).
const AWAY_PREFIX: String = "The rover is"
## A driver's name over the middle of their rover, clear of its mast and under a signal
## (PingMarkers.ROVER_M) [PLACEHOLDER].
const DRIVER_TAG_M: float = 2.7
const Passenger := preload("res://scripts/walker/tractor_passenger.gd")

var _own: Walker
## Whether the cart hides the own figure now. Only a change touches `visible`, so other scenes may hide it too.
var _own_in_cart := false
## Player -> model (on foot).
var _friends: Dictionary[String, WalkerModel] = {}
## Player -> model (seated as a passenger on a rover).
var _riders: Dictionary[String, WalkerModel] = {}
## Player -> the name over the rover they drive. Nobody is drawn at the wheel.
var _drivers: Dictionary[String, NameTag] = {}
## Player -> their parts, coat color, and name tag, cached until loadouts/skills/farm change.
var _parts: Dictionary = {}
var _coat_colors: Dictionary = {}
var _name_tags: Dictionary = {}
## Who was in the session when those tags were made: a name shows (1) or (2) next to a twin.
var _tag_roster: Array[String] = []


func _ready() -> void:
	GameState.loadouts_changed.connect(_forget_cosmetics)
	GameState.farm_loaded.connect(_forget_cosmetics)
	GameState.skill_leveled.connect(_forget_name_tag_for)
	GameState.skill_xp_changed.connect(_forget_name_tag_xp)


func _forget_cosmetics() -> void:
	_parts.clear()
	_coat_colors.clear()
	_name_tags.clear()


func _forget_name_tag_for(player_id: String, _skill_id: String, _level: int) -> void:
	_name_tags.erase(player_id)


func _forget_name_tag_xp(player_id: String, _skill_id: String) -> void:
	_name_tags.erase(player_id)


func _parts_of(player_id: String) -> Dictionary:
	if not _parts.has(player_id):
		_parts[player_id] = GameState.loadout_of(player_id)["parts"]
	return _parts[player_id]


func _coat_of(player_id: String) -> String:
	if not _coat_colors.has(player_id):
		_coat_colors[player_id] = GameState.lab_coat_color(player_id)
	return _coat_colors[player_id]


func _name_tag_of(player_id: String) -> String:
	if _tag_roster != CoopSession.players:
		_name_tags.clear()
		_tag_roster = CoopSession.players.duplicate()
	if not _name_tags.has(player_id):
		_name_tags[player_id] = Cosmetics.name_tag_text(GameState, player_id)
	return _name_tags[player_id]


func _exit_tree() -> void:
	CoopWalkers.cart_nodes.clear()
	CoopWalkers.bike_nodes.clear()
	# Whoever leaves the farm is in the rover. A sidecar empties first, while the bike has a place.
	CoopWalkers._empty_sidecar(GameState.local_player_id)
	CoopWalkers.out.erase(GameState.local_player_id)
	CoopWalkers.riding.erase(GameState.local_player_id)


## Points the camera at `node`, and only when that is not already what it follows.
func _aim(node: Node3D) -> void:
	if camera.target != node:
		camera.target = node


func _sync_carts(delta: float) -> void:
	for who: String in CoopWalkers.cart_nodes.keys():
		if not GameState.carts.has(who):
			CoopWalkers.cart_nodes[who].queue_free()
			CoopWalkers.cart_nodes.erase(who)
	for who: String in GameState.carts:
		var cart: GolfCart = CoopWalkers.cart_nodes.get(who)
		if not cart:
			cart = GolfCart.new()
			add_child(cart)
			CoopWalkers.cart_nodes[who] = cart
		cart.global_transform = GolfCart.transform_of(CoopWalkers.out[who]) if CoopWalkers.driving.has(who) and CoopWalkers.out.has(who) else GameState.carts[who].at
		cart.animate(rover.ground if rover else null, CoopWalkers.out[who][4] if CoopWalkers.driving.has(who) and CoopWalkers.out.has(who) else 0.0, delta)


func cart_target() -> Dictionary:
	if not _own:
		return {}
	var own := GameState.local_player_id
	if CoopWalkers.driving.has(own):
		return {"at": _own.global_position, "verb": "Park the cart", "action": &"get_out_in", "cart": own, "id": GolfCart.ID + own}
	var best := GolfCart.REACH
	var result := {}
	var other := nearby_other_rover()
	if other:
		best = minf(best, _own.global_position.distance_to(other.global_position))
	if rover_in_reach():
		best = minf(best, _own.global_position.distance_to(rover.global_position))
	var ids: Array[String] = []
	for who: String in GameState.carts:
		ids.append(GolfCart.ID + who)
	for who: String in CoopWalkers.rolling:
		if who != own and Motorcycle.here(CoopWalkers, who):
			ids.append(Motorcycle.ID + who)
	for id: String in ids:
		var info := CoopWalkers.vehicle(id)
		var who: String = info.owner
		if absf(info.speed) >= 0.5:
			continue
		var pos: Vector3 = info.at.origin
		var gap := _own.global_position.distance_to(pos)
		if gap <= best and (who == own or CoopWalkers.free_seats(id) > 0):
			best = gap
			result = {"at": pos, "verb": "Drive the cart" if who == own else "Ride along", "action": &"get_out_in", "cart": who, "id": id}
	return result


func _physics_process(_delta: float) -> void:
	_sync_carts(_delta)
	var own: String = GameState.local_player_id
	if CoopWalkers.is_riding(own):
		var rid := CoopWalkers.riding_rover(own)
		var ride_node: Node3D = CoopWalkers.vehicle(rid, _rover_node).node
		if ride_node != null and not GameState.rover_is_away(rid):
			_sync_rider(own, ride_node)
			_aim(_riders.get(own, ride_node))
		else:
			_aim(rover)
		if _own != null:
			_own.queue_free()
			_own = null
		return
	if not CoopWalkers.is_out_on_farm(own):
		if _own != null:
			_own.queue_free()
			_own = null
		_aim(rover)
		return
	var at: Vector3 = CoopWalkers.spot(CoopWalkers.out[own])
	if _own == null:
		if GameState.within_reach(at, GameState.TUNNEL_PAD):
			at = _clear_mouth(at)
		_own = Walker.new()
		_own_in_cart = false
		_own.name = "Walker"
		_own.camera = camera
		_own.position = at
		_own.rotation.y = rover.global_rotation.y
		add_child(_own)
	elif _own.global_position.distance_to(at) > MOVED_M:
		_own.global_position = at
		_own.velocity = Vector3.ZERO
		# The host may have refused its way out of water that turned deep.
		_own.leave_deep_water()
	# Every step, so the view stays on the walker for the whole time they are out.
	_show_own(own)


func _show_own(own: String) -> void:
	_aim(RiverBoat.followed if is_instance_valid(RiverBoat.followed) else _own)
	if _own_in_cart != (CoopWalkers.driving.has(own) or RiverBoat.aboard == own):
		_own_in_cart = not _own_in_cart
		_own.model.visible = not _own_in_cart
	_own.model.show_gear(own)
	_own.model.dress_suit(own)
	_own.model.set_loadout(_parts_of(own))
	_own.model.set_coat_color(_coat_of(own))
	_own.model.set_name_tag(_name_tag_of(own) if CoopSession.players.size() > 1 else "")


## After a dig or a stone changed the water: this screen's walker, if it is in deep
## water now, is moved out.
func leave_deep_water() -> void:
	if _own != null:
		_own.leave_deep_water()


## After the ground rose: this screen's walker is lifted out of it.
func keep_above_ground() -> void:
	if _own != null:
		_own.keep_above_ground()


func _process(delta: float) -> void:
	if _own != null and shovel != null:
		_own.model.shovel_pose(shovel.pose, rover.ground)
	for player_id: String in _riders.keys():
		if CoopWalkers.driving.has(player_id):
			continue
		var rid: String = CoopWalkers.riding_rover(player_id)
		var ride_node: Node3D = CoopWalkers.vehicle(rid, _rover_node).node if rid != "" else null
		if rid == "" or ride_node == null or GameState.rover_is_away(rid):
			# The next physics step picks a new target. Until then sounds must not find a freed one.
			if camera != null and camera.target == _riders[player_id]:
				camera.target = null
			_riders[player_id].queue_free()
			_riders.erase(player_id)
	for player_id: String in CoopWalkers.riding:
		var rid: String = CoopWalkers.riding_rover(player_id)
		var ride_node: Node3D = CoopWalkers.vehicle(rid, _rover_node).node
		if ride_node != null and not GameState.rover_is_away(rid):
			_sync_rider(player_id, ride_node)
	for who: String in CoopWalkers.driving:
		if CoopWalkers.cart_nodes.has(who):
			_sync_rider(who, CoopWalkers.cart_nodes[who])
	_show_friends(CoopWalkers.out, delta)
	# The drivers have only now moved, and a sidecar's seat goes along with one of them.
	for who: String in CoopWalkers.riding:
		var figure: Variant = CoopWalkers.vehicle(CoopWalkers.riding_rover(who), _rover_node).node
		if figure is WalkerModel and _riders.has(who):
			_riders[who].follow(figure, 0)
	_name_drivers()


## With company, everyone who sits in their own rover on this farm has their name over it.
func _name_drivers() -> void:
	for player_id: String in _drivers.keys():
		if _driven_by(player_id) == null:
			_drivers[player_id].queue_free()
			_drivers.erase(player_id)
	for player_id: String in CoopSession.players:
		var driven: RoverController = _driven_by(player_id)
		if driven == null:
			continue
		if not _drivers.has(player_id):
			_drivers[player_id] = NameTag.make("")
			_drivers[player_id].player_id = player_id
			add_child(_drivers[player_id])
		var tag: NameTag = _drivers[player_id]
		tag.words = _name_tag_of(player_id)
		# Leave room above the far passenger when seen over the cab.
		var height: float = 4.4 if CoopWalkers.riding.find_key(driven.rover_id) != null else DRIVER_TAG_M
		tag.global_position = driven.global_position + Vector3.UP * (height + tag.lift_m)


## The rover `player_id` drives here, or null: alone, on foot, riding, indoors or in a zone.
func _driven_by(player_id: String) -> RoverController:
	if CoopSession.players.size() < 2 or not player_id in CoopSession.players:
		return null
	if CoopWalkers.out.has(player_id) or CoopWalkers.is_riding(player_id) or GameState.place_of(player_id) != ZonePresence.FARM:
		return null
	var rid: String = CoopWalkers.driven_rover(player_id)
	return null if GameState.rover_is_away(rid) else _rover_node(rid)


func pet_target(player_id: String) -> Node3D:
	if player_id == GameState.local_player_id and is_instance_valid(_own):
		return _own
	if _friends.has(player_id):
		return _friends[player_id]
	if CoopWalkers.is_riding(player_id):
		return _riders.get(player_id)
	var rid := GameState.rover_for(player_id)
	return null if GameState.rover_is_away(rid) else _rover_node(rid)


func _rover_node(rover_id: String) -> RoverController:
	if rover_id == "":
		return null
	if rover != null and rover.rover_id == rover_id:
		return rover
	if rover_for_id.is_valid():
		var found: Variant = rover_for_id.call(rover_id)
		if found is RoverController and is_instance_valid(found):
			return found as RoverController
	return null


func _sync_rider(player_id: String, ride_node: Node3D) -> void:
	if not _riders.has(player_id):
		var made := Passenger.new()
		made.name = "Rider_" + player_id
		add_child(made)
		_riders[player_id] = made
		# Keep the last standing picture until the seated one is ready.
		var last: WalkerModel = _friends.get(player_id)
		_friends.erase(player_id)
		if player_id == GameState.local_player_id and _own != null and not CoopWalkers.driving.has(player_id):
			last = _own.model
		if last != null:
			made.board(last, _ground_spot(ride_node, player_id) if ride_node is RoverController else Vector3.INF, ride_node.global_position)
			# The seat has the walker's picture now. A ride can end before the next physics
			# step, so the empty walker must not wait for one.
			if _own != null and last == _own.model:
				_aim(made)
				_own.set_physics_process(false)
				_own.queue_free()
				_own = null
	var model: Passenger = _riders[player_id]
	model.dress_suit(player_id)
	model.set_loadout(_parts_of(player_id))
	model.set_coat_color(_coat_of(player_id))
	var show_tag: bool = player_id != GameState.local_player_id or CoopSession.players.size() > 1
	model.set_name_tag(_name_tag_of(player_id) if show_tag else "", false, player_id)
	model.follow(ride_node, CoopWalkers.seat_index(player_id))


func _show_friends(poses: Dictionary, delta: float) -> void:
	for player_id: String in _friends.keys():
		if not poses.has(player_id):
			_friends[player_id].queue_free()
			_friends.erase(player_id)
	for player_id: String in poses:
		if player_id != GameState.local_player_id and not CoopWalkers.is_riding(player_id) and not CoopWalkers.driving.has(player_id):
			_show_friend(player_id, poses[player_id], delta)


func _show_friend(player_id: String, pose: Array, delta: float) -> void:
	var at: Vector3 = CoopWalkers.spot(pose)
	var share: float = 1.0 - exp(-SMOOTH_PER_S * delta)
	if not _friends.has(player_id):
		_friends[player_id] = WalkerModel.new(player_id)
		add_child(_friends[player_id])
		share = 1.0
	var model: WalkerModel = _friends[player_id]
	model.show_gear(player_id)
	model.set_seated(false)
	model.dress_suit(player_id)
	model.set_loadout(_parts_of(player_id))
	model.set_coat_color(_coat_of(player_id))
	model.set_name_tag(_name_tag_of(player_id))
	model.visible = RiverBoat.aboard != player_id
	if model.position.distance_to(at) > JUMP_M:
		share = 1.0
	model.position = model.position.lerp(at, share)
	model.rotation.y = lerp_angle(model.rotation.y, pose[3], share)
	model.speed_mps = pose[4]
	var play: Dictionary = CoopWalkers.shovels.get(player_id, {})
	if not play.is_empty() and (rover == null or rover.ground == null or CoopWalkers.shovel_problem(player_id) != ""):
		play = {}
	model.shovel_pose(play, rover.ground if rover != null else null)


func _clear_mouth(start: Vector3) -> Vector3:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = Walker.capsule()
	query.collision_mask = Walker.MASK
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3.ZERO] + SPOTS:
		var at: Vector3 = start + offset
		at.y = Terrain.height(Vector2(at.x, at.z), GameState.dug)
		query.transform.origin = at + Vector3.UP * (Walker.TALL_M * 0.5 + LIFT_M)
		if not Terrain.is_deep(Vector2(at.x, at.z)) and space.intersect_shape(query, 1).is_empty():
			CoopWalkers.moved(at, 0.0, 0.0)
			return at
	return start


## Clear ground beside `for_rover` (defaults to the local rover), or not finite if
## there is none. Each player has a spot of their own to try first, and one someone
## stands on comes last.
func clear_spot(for_rover: RoverController = null) -> Vector3:
	return _ground_spot(for_rover, GameState.local_player_id)


func _ground_spot(for_rover: RoverController, who: String) -> Vector3:
	var target: RoverController = for_rover if for_rover != null else rover
	if target == null:
		return Vector3.INF
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var middle: Vector3 = target.global_position
	var shared := Vector3.INF
	var spots: Array[Vector3] = spots_for(CoopSession.players.find(who))
	if for_rover != null and CoopWalkers.riding_rover(who) == target.rover_id:
		spots = seat_spots(CoopWalkers.seat_index(who))
	for offset: Vector3 in spots:
		var at: Vector3 = middle + offset.rotated(Vector3.UP, target.global_rotation.y)
		if maxf(absf(at.x), absf(at.z)) > Terrain.HALF_M - Walker.RADIUS_M:
			continue
		if for_rover != null and Terrain.is_deep(Vector2(at.x, at.z)):
			continue
		at.y = Terrain.height(Vector2(at.x, at.z), GameState.dug)
		var shape := PhysicsShapeQueryParameters3D.new()
		shape.shape = Walker.capsule()
		shape.collision_mask = Walker.MASK
		shape.transform.origin = at + Vector3.UP * (Walker.TALL_M / 2.0 + LIFT_M)
		var way := PhysicsRayQueryParameters3D.create(
			middle + Vector3.UP, at + Vector3.UP, 1, [target.get_rid()])
		if space.intersect_shape(shape, 1).is_empty() and space.intersect_ray(way).is_empty():
			if not _is_taken(at, who):
				return at
			if not shared.is_finite():
				shared = at
	return shared


## Start outside the step. Try along the same side before going around.
static func seat_spots(slot: int) -> Array[Vector3]:
	var hip: Vector3 = CoopWalkers.seat_offset(slot)
	var side := Vector3(signf(hip.x), 0, 0) if slot != 2 else Vector3.BACK
	var at := Vector3(hip.x, 0, hip.z) + side * (1.2 if slot == 2 else 1.0)
	var along: Vector3 = side.cross(Vector3.UP)
	var spots: Array[Vector3] = [at, at + along, at - along]
	spots.append_array(SPOTS)
	return spots


## `SPOTS` from the player's own on; `place` is theirs in the roster, or -1.
static func spots_for(place: int) -> Array[Vector3]:
	var first: int = maxi(place, 0) % SPOTS.size()
	return SPOTS.slice(first) + SPOTS.slice(0, first)


static func _is_taken(at: Vector3, who: String = GameState.local_player_id) -> bool:
	for player_id: String in CoopWalkers.out:
		if player_id != who and CoopWalkers.spot(CoopWalkers.out[player_id]).distance_to(at) < 2.0 * Walker.RADIUS_M:
			return true
	return false


## True when the local walker stands within reach of the rover and the rover is here.
func rover_in_reach() -> bool:
	if _own == null or rover.away_text() != "":
		return false
	if rover.rover_id == GameState.TUNNEL_ROVER:
		return CoopWalkers.zone_rover_in_reach(_own.global_position, rover.global_position)
	return _own.global_position.distance_to(rover.global_position) <= CoopWalkers.REACH_M


## Nearest other player's farm rover within reach of the local walker, or null.
func nearby_other_rover() -> RoverController:
	if _own == null or not other_rovers.is_valid():
		return null
	var best: RoverController = null
	var best_dist: float = INF
	var own_pos: Vector3 = _own.global_position
	var list: Variant = other_rovers.call()
	if not list is Array:
		return null
	for entry: Variant in list:
		if not entry is RoverController or not is_instance_valid(entry):
			continue
		var peer: RoverController = entry as RoverController
		if peer == rover or peer.rover_id == GameState.TUNNEL_ROVER or GameState.rover_is_away(peer.rover_id):
			continue
		var dist: float = own_pos.distance_to(peer.global_position)
		if dist <= CoopWalkers.REACH_M and (best == null or dist < best_dist - 0.001 or (absf(dist - best_dist) <= 0.001 and peer.rover_id < best.rover_id)):
			best = peer
			best_dist = dist
	return best


## This screen's walker's (x, z) on the farm, or Vector2.INF when the player is not on foot.
func own_at() -> Vector2:
	if not is_instance_valid(_own):
		return Vector2.INF
	return Vector2(_own.global_position.x, _own.global_position.z)


func hint() -> String:
	var own: String = GameState.local_player_id
	if CoopWalkers.is_riding(own):
		return "%s: Hop off" % Controls.prompt(&"get_out_in")
	# The walker itself goes on the next physics tick, which can be some drawn frames after getting in.
	if _own == null or not CoopWalkers.is_out_on_farm(own) or is_instance_valid(RiverBoat.followed):
		return ""
	var cart := cart_target()
	if not cart.is_empty():
		return "%s: %s" % [Controls.prompt(&"get_out_in"), cart.verb]
	if rover_in_reach() and not GameState.tractor_locked(rover.rover_id):
		return "%s: %s" % [Controls.prompt(&"get_out_in"), GET_IN_CAPTION]
	var other: RoverController = nearby_other_rover()
	if other != null:
		if GameState.tractor_locked(other.rover_id):
			return GameState.TRACTOR_GUEST_TEXT
		if CoopWalkers.free_seats(other.rover_id) > 0:
			if CoopWalkers.offer_borrow(other.rover_id):
				return "%s: Borrow tractor" % Controls.prompt(&"get_out_in")
			return "%s: Ride with %s" % [Controls.prompt(&"get_out_in"), CoopUI.player_name(CoopWalkers.driver_of(other.rover_id))]
		return "No free seat"
	if rover_in_reach():
		return GameState.TRACTOR_LOCK_TEXT
	if rover.away_text() != "":
		return ""
	var far_m: float = _own.global_position.distance_to(rover.global_position)
	# Nearer than this it is no news. `rover_far_m` is a [PLACEHOLDER].
	if far_m < DataManager.get_number(QuestGuide.TABLE, "rover_far_m", 0.0):
		return ""
	return "%s %d m away." % [AWAY_PREFIX, ceili(far_m)]
