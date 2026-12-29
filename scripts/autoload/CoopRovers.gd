extends Node
## Rovers with friends in. Whoever drives one moves it on their own PC, so it
## answers as it does alone, and it can be driven while the host is in the dome.
## The host says who drives, checks where they say it is, counts the distance and
## tells everyone. Alone nothing here does anything. Autoloaded as `CoopRovers`.
##
## A pose is [x, y, z, yaw, speed in m/s, whether it sees the relay], and from either side
## one more number: the rover epoch (GameState.rover_epoch) it has been told.

## A driver is done this long after the rover stops, or is last heard from
## [PLACEHOLDER].
const HOLD_MS: int = 500
## A guest drives this long before it needs the host's word that it may [PLACEHOLDER].
const CLAIM_MS: int = 1500
## A moving rover's pose is sent this often, and a still one's this often
## [PLACEHOLDER].
const MOVING_MS: int = 50
const STILL_MS: int = 1000
## A guest's rover may go this far at once, and this fast after that: above the
## rover's 7.5 m/s top (9.075 with the best parts), for a late message [PLACEHOLDER]. At once is past the 16 m a dig
## that floods the spot sends a rover (PIT_SEARCH_M).
const REACH_M: float = 18.0
const REACH_MPS: float = 9.5
## A rover reports its speed along the ground, so a climb costs the budget only its
## horizontal distance, up to this rise per metre run. The steepest drivable ground is
## the dug pit's corner at about 44 degrees (rise 0.97) and the rover's 45 degree floor
## limit (1.0); this leaves room above both. Rise beyond it is charged in full, so a
## pose cannot be teleported up.
const CLIMB_PER_M: float = 1.2
## How far a guest's rover may still roll once its tank is empty: braking, and the time
## until the guest hears of it [PLACEHOLDER].
const EMPTY_COAST_M: float = 10.0
## No rover is farther out than this [PLACEHOLDER].
const FARTHEST_M: float = 500.0
## A rover on the farm may be this far past the land's edge [PLACEHOLDER].
const EDGE_M: float = 2.0

## Only tests set others.
var session: Node
var farm: Node
var walkers: Node

## Rover id -> [player, until when]. A guest's holds only itself.
var _drivers: Dictionary = {}
## Guest: rover id -> who the host says drives.
var _told_driver: Dictionary = {}
## Rover id -> [pose, when it came].
var _poses: Dictionary = {}
## Guest: rover id -> when it began to drive.
var _claimed_at: Dictionary = {}
## Rover id -> when its pose was last sent.
var _sent_at: Dictionary = {}
## Host: rover id -> who was last said to drive it.
var _said_driver: Dictionary = {}
## Host: rover id -> [metres a guest may still move it, when that was].
var _reach: Dictionary = {}
## Host: rover id -> metres a guest may still roll an empty one.
var _coast: Dictionary = {}
## Rover id -> when the farm scene here last had it.
var _here_at: Dictionary = {}
## Rover id -> when the farm scene here last simulated it locally.
var _local_sim_at: Dictionary = {}
## Host/solo: last tick timestamp for stepping autopilot routes.
var _last_autopilot_ms: int = -1
## Host/solo: surface rover id -> its unsaved crossing tracker.
var _biome_crossings: Dictionary[String, BiomeCrossing] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	start(CoopSession, GameState)


func start(with_session: Node, with_farm: Node) -> void:
	session = with_session
	farm = with_farm
	session.rover_driven.connect(_on_driven)
	session.rover_told.connect(_on_told)
	session.player_left.connect(_on_left)
	session.joined.connect(_forget.unbind(1))
	farm.farm_loaded.connect(_forget)
	farm.rover_place_changed.connect(_forget)


func _process(_delta: float) -> void:
	tick(Time.get_ticks_msec())


## Six values, the last whether it sees the relay: what the sender must get right,
## or be dropped.
func is_shape(pose: Array) -> bool:
	if (pose.size() != 6 and pose.size() != 7) or typeof(pose[5]) != TYPE_BOOL:
		return false
	# A guest's pose may end with the epoch it knows the rover's place by.
	if pose.size() == 7 and typeof(pose[6]) != TYPE_INT:
		return false
	for i: int in 5:
		if typeof(pose[i]) != TYPE_FLOAT:
			return false
	return true


## Numbers that are real and on the map.
func is_pose(pose: Array) -> bool:
	if not is_shape(pose):
		return false
	for i: int in 5:
		if not is_finite(pose[i]) or absf(pose[i]) > FARTHEST_M:
			return false
	return true


## What a move costs the driver's budget: the ground covered, plus any rise beyond what
## a climb of CLIMB_PER_M explains. At the loadout speed cap (9.075 m/s along the ground)
## a rover on the steepest drivable slope stays inside REACH_MPS; measured in 3D it
## would not.
func _charged_distance(from: Vector3, to: Vector3) -> float:
	var run: float = Vector2(to.x - from.x, to.z - from.z).length()
	var extra: float = maxf(0.0, absf(to.y - from.y) - run * CLIMB_PER_M)
	return sqrt(run * run + extra * extra)


## Host: a guest's pose that it may say: not faster than a rover goes. A pose that
## is not is refused, not the guest.
func is_sane(pose: Array) -> bool:
	return is_pose(pose) and absf(pose[4]) <= REACH_MPS


## There is someone to share a rover with, or a farm that is not ours.
func together() -> bool:
	return _is_guest() or (session.is_hosting() and session.players.size() > 1)


## Who drives, or "".
func driver(rover_id: String) -> String:
	if _drivers.has(rover_id):
		return _drivers[rover_id][0]
	return _told_driver.get(rover_id, "") if _is_guest() else ""


## True if the rover moves here: alone (for the player's own rover), if this player
## drives it, or on the host if nobody drives an owned/shared rover. `wants` is whether
## this player drives or tries to. Each tick.
func moves_here(rover_id: String, wants: bool, now: int = Time.get_ticks_msec()) -> bool:
	_here_at[rover_id] = now
	var own: String = farm.local_player_id
	var allowed: bool = farm.can_drive_rover(own, rover_id) and not _walkers().is_riding(own)
	if not allowed:
		return false
	_local_sim_at[rover_id] = now
	if not _is_guest() and farm.get("rover_routes") is Dictionary and (farm.rover_routes as Dictionary).has(rover_id):
		if wants and driver(rover_id) in ["", own]:
			farm.clear_rover_route(rover_id)
		elif not wants:
			return false
	if not together():
		return true
	_expire(now)
	if wants and driver(rover_id) in ["", own] and _may_drive(rover_id):
		if not _drivers.has(rover_id):
			_claimed_at[rover_id] = now
		_drivers[rover_id] = [own, now + HOLD_MS]
	if _is_guest():
		return _drivers.has(rover_id)
	return driver(rover_id) in ["", own]


## Where a rover that moves here is now.
func moved(rover_id: String, at: Transform3D, speed_mps: float, has_los: bool, now: int = Time.get_ticks_msec()) -> void:
	_sample_biome(rover_id, at.origin, speed_mps)
	if not together():
		return
	var pose: Array = [at.origin.x, at.origin.y, at.origin.z, at.basis.get_euler().y, speed_mps, has_los]
	_poses[rover_id] = [pose, now]
	if _is_guest() and _is_due(rover_id, now, MOVING_MS):
		session.drive(rover_id, pose + [farm.rover_epoch])


## Start the next surface sample silently after a scene placement.
func reset_biome_crossing(rover_id: String) -> void:
	if _biome_crossings.has(rover_id):
		_biome_crossings[rover_id].reset()


## The host posts from local motion and accepted guest poses.
func _sample_biome(rover_id: String, at: Vector3, speed_mps: float) -> void:
	if _is_guest() or not farm.has_method("post_phone"):
		return
	# Only surface rovers. farm.rover_transforms does hold TUNNEL_ROVER during a zone trip
	# (park_rover), and tunnel coordinates are not the surface map. A rover that is away
	# (lent to a zone trip) is not on it either.
	if rover_id == farm.TUNNEL_ROVER or not farm.rover_transforms.has(rover_id) or farm.rover_is_away(rover_id):
		return
	if MaybeShed.parked_at_entrance(at, speed_mps) and farm.get("maybe_invited") == false:
		MaybeCase.invite(farm)  # slice 376
	if not _biome_crossings.has(rover_id):
		_biome_crossings[rover_id] = BiomeCrossing.new()
	var line: String = _biome_crossings[rover_id].sample(Vector2(at.x, at.z), absf(speed_mps) > BiomeCrossing.MOVING_MPS)
	if not line.is_empty():
		farm.post_phone(line)


## Where the rover is as last heard, moved on by its speed for `lead_s` at most.
func place(rover_id: String, lead_s: float = 0.0, now: int = Time.get_ticks_msec()) -> Transform3D:
	if not _poses.has(rover_id):
		return farm.parked_rover_transform(rover_id)
	var at: Transform3D = _transform(_poses[rover_id][0])
	at.origin -= at.basis.z * speed(rover_id) * minf((now - _poses[rover_id][1]) / 1000.0, lead_s)
	return at


## The pose the host last told for a rover, or null. A change of place forgets
## these, so one that is here is from the rover's present epoch.
func told_pose(rover_id: String) -> Variant:
	return place(rover_id) if _poses.has(rover_id) else null


func has_place(rover_id: String) -> bool:
	return _poses.has(rover_id) or farm.rover_transforms.has(rover_id)


func speed(rover_id: String) -> float:
	if not _poses.has(rover_id):
		return 0.0
	if driver(rover_id) != "" or _autopilot_moving(rover_id):
		return _poses[rover_id][0][4]
	return 0.0


func _autopilot_moving(rover_id: String) -> bool:
	return farm.has_method("is_autopilot_moving") and farm.is_autopilot_moving(rover_id)


## Host: says where the rovers are.
func tick(now: int) -> void:
	_expire(now)
	if "settle_due" in farm and farm.settle_due:
		farm.settle_rover_depth()
	if is_inside_tree() and get_tree().paused:
		_last_autopilot_ms = -1
	elif not _is_guest() and farm.has_method("step_autopilot"):
		var dt: float = 0.0 if _last_autopilot_ms < 0 else clampf(float(now - _last_autopilot_ms) / 1000.0, 0.0, 0.25)
		_last_autopilot_ms = now
		if dt > 0.0:
			farm.step_autopilot(dt)
	if not together():
		# Where it was with friends in isn't where it is when the next one joins.
		for known: Dictionary in [_drivers, _poses, _sent_at, _said_driver, _reach, _coast]:
			known.clear()
	if not session.is_hosting() or session.players.size() < 2:
		return
	var routes: Variant = farm.get("rover_routes")
	for rover_id: String in farm.rover_transforms:
		if farm.rover_is_away(rover_id):
			continue
		var who: String = driver(rover_id)
		if who == "" and routes is Dictionary and (routes as Dictionary).has(rover_id):
			var auto_speed: float = RoverAutopilot.SPEED_MPS if _autopilot_moving(rover_id) else 0.0
			var uplinks: Variant = farm.get("rover_uplinks")
			var has_los: bool = uplinks.get(rover_id, true) if uplinks is Dictionary else true
			_poses[rover_id] = [_pose(farm.rover_transforms[rover_id], auto_speed, has_los), now]
		elif not _poses.has(rover_id):
			# A rover simulated in the scene here says where it is itself; the farm may lag it.
			if now - _local_sim_at.get(rover_id, -STILL_MS) < STILL_MS:
				continue
			_poses[rover_id] = [_pose(farm.rover_transforms[rover_id]), now]
		# At once, so that someone else may drive.
		if _said_driver.get(rover_id, "") != who:
			_sent_at.erase(rover_id)
		var moving: bool = who != "" or _autopilot_moving(rover_id)
		if _is_due(rover_id, now, MOVING_MS if moving else STILL_MS):
			_said_driver[rover_id] = who
			session.tell_rover(rover_id, who, _poses[rover_id][0] + [farm.rover_epoch])


## Host: a guest says where the rover it drives is.
func _on_driven(player_id: String, rover_id: String, pose: Array, now: int = Time.get_ticks_msec()) -> void:
	_expire(now)
	if not farm.rover_transforms.has(rover_id) or farm.rover_is_away(rover_id):
		return
	if not farm.can_drive_rover(player_id, rover_id):
		session.note_refusal(player_id, "refused another player's rover %s" % rover_id, now)
		return
	if not driver(rover_id) in ["", player_id] or not together() or _walkers().is_out(player_id) or _walkers().is_riding(player_id):
		return
	# On a day trip a player is off the farm: a late drive packet must not lease its rover.
	var trips: Variant = farm.get("shuttle_trips")
	if trips is Dictionary and (trips as Dictionary).has(player_id):
		return
	# Only one in the rover's zone drives it: a guest carried out at 02:00 may still have
	# a drive in flight.
	if rover_id == farm.TUNNEL_ROVER and farm.place_of(player_id) != farm.rover_zone:
		return
	# A pose sent before the guest knew the rover was moved is old news, not a fault.
	if rover_id == farm.TUNNEL_ROVER and (pose.size() != 7 or pose[6] != farm.rover_epoch):
		return
	if pose.size() == 7:
		pose = pose.slice(0, 6)
	if not is_sane(pose):
		_refuse(player_id, rover_id, "a rover at %s" % [pose], now)
		return
	var to: Transform3D = _transform(pose)
	var from: Transform3D = place(rover_id)
	var reach: Array = _reach.get(rover_id, [REACH_M, now])
	var left: float = minf(REACH_M, reach[0] + (now - reach[1]) * REACH_MPS / 1000.0)
	var distance: float = _charged_distance(from.origin, to.origin)
	if distance > left:
		_refuse(player_id, rover_id, "a rover %.1f m away, %.1f m allowed" % [distance, left], now)
		return
	# In the rock nobody could get it out again.
	if not _in_bounds(rover_id, to.origin) or (rover_id == farm.TUNNEL_ROVER and not TunnelRock.holds_in(ZoneDepth.grid_for(farm.rover_depth, farm.world_seed, GameClock.get_day_index(), farm.rover_zone, farm.basalt_cleared), to.origin)):
		_refuse(player_id, rover_id, "a rover out of bounds at %s" % [to.origin], now)
		return
	var was_empty: bool = farm.has_method("rover_fuel_liters") and RoverFuel.is_empty(farm.rover_fuel_liters(rover_id))
	var flood_rescue: bool = false
	if was_empty:
		var run: float = Vector2(to.origin.x - from.origin.x, to.origin.z - from.origin.z).length()
		var coast: float = _coast.get(rover_id, 0.0)
		# One flooded on the farm where it stopped is still moved to the nearest dry spot.
		flood_rescue = false
		if rover_id != farm.TUNNEL_ROVER:
			var at := Vector2(from.origin.x, from.origin.z)
			var ahead := Vector2(-from.basis.z.x, -from.basis.z.z)
			var clear: Vector2 = RoverController.clear_of_pit_water(at, ahead, Terrain.HALF_M)
			if clear != at and Vector2(to.origin.x, to.origin.z).distance_to(clear) <= 1.0:
				flood_rescue = true
		if not flood_rescue:
			if run > coast:
				_refuse(player_id, rover_id, "an empty rover", now)
				return
			_coast[rover_id] = maxf(0.0, coast - run)
	else:
		_coast.erase(rover_id)
	_reach[rover_id] = [left - distance, now]
	_drivers[rover_id] = [player_id, now + HOLD_MS]
	_poses[rover_id] = [pose, now]
	if farm.has_method("clear_rover_route") and farm.get("rover_routes") is Dictionary and (farm.rover_routes as Dictionary).has(rover_id):
		farm.clear_rover_route(rover_id)
		CoopSync.send_farm.call_deferred()
	# A flood rescue is a shove to dry ground, not driving, so it wears nothing into Driving XP.
	farm.add_rover_usage(Vector2(to.origin.x - from.origin.x, to.origin.z - from.origin.z).length(), player_id, rover_id, not flood_rescue)
	if not was_empty and farm.has_method("rover_fuel_liters") and RoverFuel.is_empty(farm.rover_fuel_liters(rover_id)):
		_coast[rover_id] = EMPTY_COAST_M
	farm.park_rover(rover_id, to)
	_sample_biome(rover_id, to.origin, pose[4])
	farm.watch_sentinel(rover_id, to.origin, pose[4])
	farm.watch_vents(rover_id, to.origin, player_id)
	# A rover in the host's own scene looks for the relay itself.
	if now - _here_at.get(rover_id, -STILL_MS) >= STILL_MS:
		farm.set_rover_uplink(rover_id, pose[5])
	# The host decides a skid on the Ice Caves' slick ice from the poses it accepts (the guest sends no request).
	if rover_id == farm.TUNNEL_ROVER:
		if farm.ice_rolled(player_id, ZoneHazards.cell_of(from.origin), ZoneHazards.cell_of(to.origin), to.basis):
			CoopSync.send_farm.call_deferred()  # guests are told the new place now, not up to a second later


## Farm rovers stay on the land. The tunnels have their own bounds (the rock).
func _in_bounds(rover_id: String, at: Vector3) -> bool:
	return rover_id == farm.TUNNEL_ROVER or maxf(absf(at.x), absf(at.z)) <= Terrain.HALF_M + EDGE_M


func _refuse(player_id: String, rover_id: String, what: String, now: int) -> void:
	session.note_refusal(player_id, "refused " + what, now)
	# The guest is told where the rover is, and drives on from there.
	_drivers.erase(rover_id)
	_sent_at.erase(rover_id)


## Guest: the host says who drives and where the rover is.
func _on_told(rover_id: String, driver_id: String, pose: Array, now: int = Time.get_ticks_msec()) -> void:
	if not farm.rover_transforms.has(rover_id) or farm.rover_is_away(rover_id):
		return
	# A pose the host sent before it moved the rover (a late hub pose after the descent)
	# is old news: it must not refill the cache and beat the new parking spot.
	# Under protocol 20 a tunnel-rover pose has an epoch; one without, or from an epoch
	# this guest has not been told yet (it may be for a depth it has not loaded), is
	# not applied: the next pose replaces it.
	if rover_id == farm.TUNNEL_ROVER and (pose.size() != 7 or pose[6] != farm.rover_epoch):
		return
	if pose.size() == 7:
		pose = pose.slice(0, 6)
	_told_driver[rover_id] = driver_id
	var own: String = farm.local_player_id
	if _drivers.has(rover_id) and driver_id != own and (driver_id != "" or now - _claimed_at.get(rover_id, 0) > CLAIM_MS):
		_drivers.erase(rover_id)
	if not _drivers.has(rover_id):
		_poses[rover_id] = [pose, now]


func _on_left(player_id: String) -> void:
	release(player_id)


## A player's drive leases and told places end (they left, or were carried out).
func release(player_id: String) -> void:
	for rover_id: String in _told_driver.keys():
		if _told_driver[rover_id] == player_id:
			_told_driver[rover_id] = ""  # the key stays: the rover is still told about
	for rover_id: String in _drivers.keys():
		if _drivers[rover_id][0] == player_id:
			_drivers.erase(rover_id)


func _expire(now: int) -> void:
	for rover_id: String in _drivers.keys():
		if now > _drivers[rover_id][1]:
			_drivers.erase(rover_id)


func _forget() -> void:
	# A change that is only one rover's (a field rover starting or going) leaves
	# every other rover's lease, pose and reach alone.
	var only: Variant = farm.get("rover_place_scope")
	for known: Dictionary in [_drivers, _told_driver, _poses, _claimed_at, _sent_at, _said_driver, _reach, _coast, _here_at, _local_sim_at]:
		if only is String and only != "":
			known.erase(only)
		else:
			known.clear()
	if only is String and only != "":
		_biome_crossings.erase(only)
	else:
		_last_autopilot_ms = -1
		_biome_crossings.clear()


func _may_drive(rover_id: String) -> bool:
	if farm.rover_is_away(rover_id):
		return false
	return session.is_hosting() or (session.is_guest() and _told_driver.has(rover_id))


func _is_due(rover_id: String, now: int, every_ms: int) -> bool:
	if _sent_at.has(rover_id) and now - _sent_at[rover_id] < every_ms:
		return false
	_sent_at[rover_id] = now
	return true


func _is_guest() -> bool:
	return session._farm_commands().guest


func _walkers() -> Node:
	return walkers if walkers != null else CoopWalkers


static func _pose(at: Transform3D, speed_mps: float = 0.0, has_los: bool = true) -> Array:
	return [at.origin.x, at.origin.y, at.origin.z, at.basis.get_euler().y, speed_mps, has_los]


static func _transform(pose: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, pose[3]), Vector3(pose[0], pose[1], pose[2]))
