extends "res://tests/coop_net.gd"
## The amber lift beacon stands beside every lift, from the lift's seeded position only.

const LookProbe := preload("res://tests/look_probe.gd")

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")

## Zones whose lift is a ZoneDepthProps station.
const STATION_ZONES: Array[String] = [ZoneDepth.ZONE, AquiferDepth.ZONE, MineDepth.ZONE, IceDepth.ZONE]


## Every (zone, depth) pair with a repairable lift, read from the zone table.
func _lifts() -> Array[Array]:
	var out: Array[Array] = []
	for id: StringName in ZoneData.ids():
		var zone := String(id)
		for depth: int in range(0, ZoneDepth.max_depth_of(zone) + 1):
			if QuestEngine.has_repairable_lift(zone, depth):
				out.append([zone, depth])
	return out


func test_every_lift_zone_is_handled() -> String:
	var seen: Array[String] = []
	for pair: Array in _lifts():
		if not pair[0] in seen:
			seen.append(pair[0])
	if seen.is_empty():
		return "No zone has a repairable lift."
	for zone: String in seen:
		if not zone in STATION_ZONES and zone != MoonDepth.ZONE and zone != BeltDepth.ZONE:
			return "%s has a lift but no lift beacon." % zone
	return ""


## Half the lift deck (2.55 m) and half the beacon's widest part (the 0.34 m lamp).
const DECK_HALF := 1.275
const LAMP_HALF := 0.17


## Every station depth that draws a lift: the hub (0) and each lift depth of the zone.
func _station_depths(zone: String) -> Array[int]:
	var out: Array[int] = [0]
	for depth: int in range(1, ZoneDepth.max_depth_of(zone) + 1):
		if ZoneDepth.is_lift_depth(depth, zone):
			out.append(depth)
	return out


## The beacon's world position (lift position plus its own offset), or INF if there is none.
func _beacon_world(props: ZoneDepthProps) -> Vector3:
	var beacon := props.find_child("LiftBeacon", true, false) as Node3D
	if beacon == null or beacon.get_parent() != props.get_node("Lift"):
		return Vector3.INF
	return beacon.position + beacon.get_parent().position


func test_station_lifts_get_a_beacon_beside_the_deck() -> String:
	var held_seed: int = GameState.world_seed
	GameState.set_world_seed(424242)
	var checked := 0
	var problem := ""
	for zone: String in STATION_ZONES:
		for depth: int in _station_depths(zone):
			# Repaired and broken lifts take the same build path; both get a beacon.
			for repaired: bool in [false, true]:
				var props := ZoneDepthProps.new()
				props.build_lift(depth, repaired)
				var at := _beacon_world(props)
				var lift_at: Vector3 = ZoneDepth.lift_position(depth)
				var gap: Vector3 = at - lift_at
				var beacon := props.find_child("LiftBeacon", true, false) as Node3D
				if at == Vector3.INF:
					problem = "%s depth %d has no lift beacon." % [zone, depth]
				elif absf(gap.x) < DECK_HALF + LAMP_HALF and absf(gap.z) < DECK_HALF + LAMP_HALF:
					problem = "%s depth %d: the beacon lamp touches the lift deck." % [zone, depth]
				elif not beacon.find_children("*", "CollisionObject3D", true, false).is_empty():
					problem = "The lift beacon has collision."
				props.free()
				if problem != "":
					break
				checked += 1
			if problem != "":
				break
		if problem != "":
			break
	GameState.set_world_seed(held_seed)
	if problem != "":
		return problem
	return "" if checked >= STATION_ZONES.size() * 2 * 2 else "Too few station lifts were checked (%d)." % checked


func test_station_beacons_stand_on_the_walkable_floor() -> String:
	var held_seed: int = GameState.world_seed
	GameState.set_world_seed(424242)
	var problem := ""
	var checked := 0
	for zone: String in STATION_ZONES:
		for depth: int in _station_depths(zone):
			var props := ZoneDepthProps.new()
			props.build_lift(depth, false)
			var at := _beacon_world(props)
			props.free()
			var grid: PackedStringArray = ZoneDepth.grid_for(depth, 424242, 1, zone)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
				var foot := Vector3(at.x + corner.x * LAMP_HALF, 0.0, at.z + corner.y * LAMP_HALF)
				if not TunnelRock.holds_in(grid, foot):
					problem = "%s depth %d: the lift beacon stands in a wall." % [zone, depth]
					break
			if problem != "":
				break
			checked += 1
		if problem != "":
			break
	GameState.set_world_seed(held_seed)
	if problem != "":
		return problem
	return "" if checked > 0 else "No station beacon was checked."


func test_lift_beacon_is_amber_not_teal_and_emissive() -> String:
	var beacon := LiftBeacon.make()
	var post := beacon.get_node("Post") as MeshInstance3D
	var material: StandardMaterial3D = LookProbe.material_of(post)
	var problem := ""
	if not material.emission_enabled or material.emission_energy_multiplier <= 1.0:
		problem = "The lift beacon is not glowing."
	elif material.albedo_color.is_equal_approx(Color("#38e1c6")) or material.albedo_color.r < material.albedo_color.b:
		problem = "The lift beacon is not amber."
	elif not beacon.find_children("*", "Light3D", true, false).is_empty():
		problem = "The lift beacon has a light."
	beacon.free()
	return problem


## Runs `build` (a Callable returning where a beacon stands) once as the host and once as a real
## guest: a second session joins over loopback and gets the farm from the host, and the guest's
## screen is built from the seed and player id that arrived. { "problem", "host", "guest" }.
func _both_sides(world_seed: int, build: Callable) -> Dictionary:
	var snap := _snapshot()
	var held_open: bool = SaveGame.farm_open
	var held_guest: bool = FarmCommands.guest
	var held_remote: Callable = FarmCommands.remote
	var host: Node = _host()
	var host_sync: Node = SyncScript.new()
	host_sync.start(host, host.commands.state)
	var host_state: GameStateScript = host.commands.state
	host_state.set_world_seed(world_seed)
	FarmCommands.guest = true  # the joining side takes the farm as a guest does
	var guest: Node = _session()
	var guest_sync: Node = SyncScript.new()
	guest_sync.start(guest, guest.commands.state)
	guest.join(LOCAL, host.port())
	var out := { "problem": "The farm did not reach the guest." }
	if _until(func() -> bool: return guest_sync.has_farm()):
		var guest_state: GameStateScript = guest.commands.state
		var host_id: String = host_state.local_player_id
		var guest_id: String = guest_state.local_player_id
		if not guest.is_guest() or guest_id == host_id or guest_state.world_seed != world_seed:
			out["problem"] = "Not a real guest of seed %d: %s, seed %d." % [world_seed, guest_id, guest_state.world_seed]
		else:
			out["problem"] = ""
			FarmCommands.guest = false
			GameState.local_player_id = host_id
			GameState.set_world_seed(host_state.world_seed)
			out["host"] = build.call()
			# The guest's screen starts from its own farm's seed, then takes the one it was sent.
			GameState.set_world_seed(world_seed + 1)
			FarmCommands.guest = true
			FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant: return ""
			GameState.local_player_id = guest_id
			GameState.set_world_seed(guest_state.world_seed)
			out["guest"] = build.call()
	FarmCommands.guest = held_guest
	FarmCommands.remote = held_remote
	_finish("")
	host_sync.free()
	guest_sync.free()
	_restore(snap)
	SaveGame.farm_open = held_open
	return out


## The station beacon's world position at the first lift depth, from the current seed.
func _station_beacon() -> Vector3:
	var props := ZoneDepthProps.new()
	props.build_lift(ZoneDepth.LIFT_EVERY, false)
	var at := _beacon_world(props)
	props.free()
	return at


func test_lift_beacon_position_is_the_same_for_host_and_guest() -> String:
	var sides := _both_sides(424242, _station_beacon)
	if sides["problem"] != "":
		return sides["problem"]
	var host_at: Vector3 = sides["host"]
	if host_at == Vector3.INF or host_at != sides["guest"]:
		return "Host and guest put the lift beacon in different places."
	var lift_at: Vector3 = ZoneDepth.lift_position(ZoneDepth.LIFT_EVERY)
	if not (host_at - lift_at).is_equal_approx(LiftBeacon.LIFT_OFFSET):
		return "The beacon is not at the lift's offset."
	return ""


func _snapshot() -> Dictionary:
	return {
		"seed": GameState.world_seed,
		"local": GameState.local_player_id,
		"places": GameState.player_places.duplicate(true),
		"trips": GameState.shuttle_trips.duplicate(true),
		"belt_depth": BeltClaim.local_depth,
		"moon_depth": MoonCave.local_depth,
		"elapsed_days": GameClock.elapsed_days,
	}


func _restore(snap: Dictionary) -> void:
	GameState.set_world_seed(int(snap["seed"]))
	GameState.local_player_id = str(snap["local"])
	GameState.player_places = (snap["places"] as Dictionary).duplicate(true)
	GameState.shuttle_trips = (snap["trips"] as Dictionary).duplicate(true)
	BeltClaim.local_depth = int(snap["belt_depth"])
	MoonCave.local_depth = int(snap["moon_depth"])
	GameClock.elapsed_days = snap["elapsed_days"]


func _free(node: Node) -> void:
	if node != null and is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()


## Builds the real scene for a moon or belt depth with `world_seed`; the caller frees it.
func _scene(path: String, zone: String, depth: int, world_seed: int) -> Node:
	var me: String = GameState.local_player_id if GameState.local_player_id != "" else GameState.HOST_PLAYER_ID
	GameState.local_player_id = me
	GameState.set_world_seed(world_seed)
	GameState.player_places[me] = [zone, depth]
	GameState.shuttle_trips[me] = { "moon": zone, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	var scene: Node = (load(path) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	return scene


func _beacon_under(parent: Node) -> Node3D:
	return parent.find_child("LiftBeacon", true, false) as Node3D


## The moon cave's beacon at `depth` in the real scene: its world position, or INF if none.
func _moon_beacon(depth: int, world_seed: int) -> Vector3:
	MoonCave.local_depth = depth
	var scene := _scene(MoonCave.SCENE_PATH, MoonDepth.ZONE, depth, world_seed) as MoonCave
	var beacon := _beacon_under(scene._cave)
	var at: Vector3 = beacon.position if beacon != null else Vector3.INF
	if beacon != null:
		var lift := scene.get_node_or_null("Depth/Lift") as Clickable  # the target; its part is a child
		var size := Vector3(1.6, 1.0, 1.6)  # the Lift target's box (moon_cave.gd)
		var centre: Vector3 = lift.position if lift != null else Vector3.INF
		if lift == null or absf(at.x - centre.x) < size.x * 0.5 + LAMP_HALF and absf(at.z - centre.z) < size.z * 0.5 + LAMP_HALF:
			at = Vector3.INF
		elif absf(at.x) + LAMP_HALF > MoonCave.HALF_X - 0.5 or absf(at.z) + LAMP_HALF > MoonCave.HALF_Z - 0.5:
			at = Vector3.INF
	_free(scene)
	return at


func test_moon_lift_beacon_is_built_clear_of_the_lift_and_the_walls() -> String:
	var snap := _snapshot()
	var at := _moon_beacon(MoonDepth.LIFT_DEPTH, 424242)
	_restore(snap)
	if at == Vector3.INF:
		return "The moon lift depth has no beacon clear of the lift target and the walls. "
	if not at.is_equal_approx(MoonDepth.LIFT_AT + LiftBeacon.LIFT_OFFSET):
		return "The moon beacon is not at the lift's offset."
	return ""


func test_moon_depths_without_a_lift_have_no_beacon() -> String:
	var snap := _snapshot()
	var found := false
	for depth: int in range(1, MoonDepth.MAX_DEPTH + 1):
		if depth == MoonDepth.LIFT_DEPTH:
			continue
		MoonCave.local_depth = depth
		var scene := _scene(MoonCave.SCENE_PATH, MoonDepth.ZONE, depth, 424242) as MoonCave
		found = found or _beacon_under(scene) != null
		_free(scene)
	_restore(snap)
	return "A moon depth with no lift has a lift beacon." if found else ""


## The moon lift depth's beacon, and the seeded slope of the same built cave.
func _moon_build() -> Dictionary:
	var held_depth: int = MoonCave.local_depth
	MoonCave.local_depth = MoonDepth.LIFT_DEPTH
	var scene := _scene(MoonCave.SCENE_PATH, MoonDepth.ZONE, MoonDepth.LIFT_DEPTH, GameState.world_seed) as MoonCave
	var beacon := _beacon_under(scene._cave)
	var slope := scene._cave.get_node_or_null("Slope") as Node3D
	var out := {
		"beacon": beacon.position if beacon != null else Vector3.INF,
		"slope": slope.position if slope != null else Vector3.INF,
	}
	_free(scene)
	MoonCave.local_depth = held_depth
	return out


## The moon lift stands at a fixed MoonDepth.LIFT_AT, so its beacon does not move with the seed.
## The slope does: it shows each side really built its cave from the seed that was set.
func test_moon_beacon_position_is_the_same_for_host_and_guest() -> String:
	var built: Array[Dictionary] = []
	for world_seed: int in [777, 31338]:
		var sides := _both_sides(world_seed, _moon_build)
		if sides["problem"] != "":
			return "Seed %d: %s" % [world_seed, sides["problem"]]
		var host: Dictionary = sides["host"]
		if host["beacon"] == Vector3.INF or host["slope"] == Vector3.INF or host != sides["guest"]:
			return "Seed %d: host and guest built the moon lift depth differently: %s, %s." % [world_seed, host, sides["guest"]]
		built.append(host)
	if built[0]["slope"] == built[1]["slope"]:
		return "Both seeds built the same cave, so this parity check proves nothing about the seed."
	if built[0]["beacon"] != built[1]["beacon"]:
		return "The moon beacon moved with the seed, away from the fixed lift."
	return ""


## The belt's beacon in the real claim at the tether station depth, relative to the last hold.
func _belt_beacon(world_seed: int, depth: int) -> Dictionary:
	BeltClaim.local_depth = depth
	var scene := _scene(BeltClaim.SCENE_PATH, BeltDepth.ZONE, depth, world_seed) as BeltClaim
	var beacon := _beacon_under(scene._claim)
	var out := { "found": beacon != null }
	if beacon != null:
		var last: Vector3 = scene.drift.holds[scene.drift.holds.size() - 1]
		out["at"] = beacon.position
		out["offset"] = beacon.position - last
		var station: Node3D = scene._station
		var station_at: Vector3 = station.position if station != null else Vector3.INF
		out["clear_of_station"] = station != null and (absf(beacon.position.x - station_at.x) >= 0.5 + LAMP_HALF \
			or absf(beacon.position.z - station_at.z) >= 0.5 + LAMP_HALF)
	_free(scene)
	return out


func test_belt_station_depth_has_a_beacon_on_the_rock_clear_of_the_station() -> String:
	var snap := _snapshot()
	var built := _belt_beacon(424242, BeltHazards.STATION_DEPTH)
	_restore(snap)
	if not built["found"]:
		return "The belt tether station depth has no lift beacon."
	if not (built["offset"] as Vector3).is_equal_approx(BeltClaim.BEACON_OFFSET):
		return "The belt beacon is not at BeltClaim.BEACON_OFFSET from the last hold."
	if not built["clear_of_station"]:
		return "The belt beacon sits in the tether station."
	return ""


func test_belt_depths_without_the_station_have_no_beacon() -> String:
	var snap := _snapshot()
	var other: int = 1 if BeltHazards.STATION_DEPTH != 1 else 2
	var built := _belt_beacon(424242, other)
	_restore(snap)
	return "A belt depth with no tether station has a lift beacon." if built["found"] else ""


func test_belt_beacon_position_is_the_same_for_host_and_guest() -> String:
	var build := func() -> Dictionary: return _belt_beacon(GameState.world_seed, BeltHazards.STATION_DEPTH)
	var sides := _both_sides(31337, build)
	if sides["problem"] != "":
		return sides["problem"]
	var first: Dictionary = sides["host"]
	var second: Dictionary = sides["guest"]
	if not first["found"] or not second["found"] or first["at"] != second["at"]:
		return "Host and guest put the belt beacon in different places."
	var snap := _snapshot()
	var other := _belt_beacon(31338, BeltHazards.STATION_DEPTH)
	_restore(snap)
	if not other["found"]:
		return "A second seed has no belt beacon."
	if other["at"] == first["at"]:
		return "The belt beacon ignores the seed, so this parity check proves nothing."
	return ""


func test_broken_lift_beacon_looks_broken_and_repaired_looks_amber() -> String:
	var held_seed: int = GameState.world_seed
	GameState.set_world_seed(424242)
	var problem := ""
	for repaired: bool in [false, true]:
		var props := ZoneDepthProps.new()
		props.build_lift(0, repaired)
		var beacon := props.find_child("LiftBeacon", true, false) as Node3D
		if beacon == null:
			problem = "No beacon."
		elif LiftBeacon.is_broken(beacon) == repaired:
			problem = "Beacon broken look is wrong for repaired=%s." % repaired
		else:
			var mat: StandardMaterial3D = LookProbe.material_of(beacon.get_node("Lamp") as MeshInstance3D)
			var want: Color = LiftBeacon.AMBER if repaired else LiftBeacon.BROKEN
			if not mat.emission.is_equal_approx(want):
				problem = "Beacon colour is wrong for repaired=%s." % repaired
			LiftBeacon.set_repaired(beacon, not repaired)
			if LiftBeacon.is_broken(beacon) != repaired:
				problem = "set_repaired did not flip the look."
		props.free()
		if problem != "":
			break
	GameState.set_world_seed(held_seed)
	return problem


func test_beacon_restyle_covers_post_and_lamp_and_is_null_safe() -> String:
	var parent := Node3D.new()
	LiftBeacon.add_at(parent, Vector3.ZERO, false)
	var beacon := parent.get_node("LiftBeacon") as Node3D
	var problem := ""
	if not LiftBeacon.is_broken(beacon):
		problem = "add_at(repaired=false) is not broken."
	LiftBeacon.set_repaired(beacon, true)
	for part: String in ["Post", "Lamp"]:
		var mat: StandardMaterial3D = LookProbe.material_of(beacon.get_node(part) as MeshInstance3D)
		if problem == "" and not mat.emission.is_equal_approx(LiftBeacon.AMBER):
			problem = "%s did not turn amber on repair." % part
	LiftBeacon.set_repaired(null, true)
	if problem == "" and LiftBeacon.is_broken(null):
		problem = "is_broken(null) should be false."
	parent.free()
	return problem


## The marker is a round post with a round lamp on it. Both wear the color of the lift's state, and nothing else changes.
func test_beacon_is_a_round_post_and_lamp_in_the_color_of_its_state() -> String:
	var problem := ""
	for start: bool in [false, true]:
		var beacon: Node3D = LiftBeacon.make(start)
		for repaired: bool in [start, not start, start]:
			LiftBeacon.set_repaired(beacon, repaired)
			var post := beacon.get_node("Post") as MeshInstance3D
			var lamp := beacon.get_node("Lamp") as MeshInstance3D
			var pole := post.mesh as CylinderMesh
			var globe := lamp.mesh as SphereMesh
			if beacon.get_child_count() != 2 or post.get_child_count() != 2 or lamp.get_child_count() != 2:
				problem = "The beacon has other parts than its post, its lamp and their two rings each."
			elif pole == null or not is_equal_approx(pole.height, 2.4) or not is_equal_approx(pole.bottom_radius, 0.068):
				problem = "The post is not the round one."
			elif globe == null or not is_equal_approx(globe.radius, 0.17):
				problem = "The lamp is not the round one."
			elif not post.position.is_equal_approx(Vector3(0.0, 1.2, 0.0)) or not lamp.position.is_equal_approx(Vector3(0.0, 2.57, 0.0)):
				problem = "The post is at %s and the lamp at %s." % [post.position, lamp.position]
			elif LiftBeacon.is_broken(beacon) == repaired:
				problem = "is_broken is wrong for repaired=%s." % repaired
			for part: MeshInstance3D in [post, lamp]:
				var paint := part.material_override as StandardMaterial3D
				var want: Color = Color("#ffb000") if repaired else Color("#6a2418")
				if paint == null or not paint.albedo_color.is_equal_approx(want) or not paint.emission.is_equal_approx(want):
					problem = "%s has the wrong color for repaired=%s." % [part.name, repaired]
				elif not paint.emission_enabled or not is_equal_approx(paint.emission_energy_multiplier, 2.6 if repaired else 0.25):
					problem = "%s glows wrongly for repaired=%s." % [part.name, repaired]
		beacon.free()
	var bare := Node3D.new()
	LiftBeacon.set_repaired(bare, true)
	if LiftBeacon.is_broken(bare):
		problem = "A beacon without a lamp is not broken."
	bare.free()
	return problem


func test_moon_beacon_restyles_on_lifts_changed() -> String:
	var snap := _snapshot()
	var held_lifts: Dictionary = GameState.lifts_repaired.duplicate(true)
	GameState.lifts_repaired.erase(MoonDepth.ZONE)
	MoonCave.local_depth = MoonDepth.LIFT_DEPTH
	var scene := _scene(MoonCave.SCENE_PATH, MoonDepth.ZONE, MoonDepth.LIFT_DEPTH, 424242) as MoonCave
	var beacon := _beacon_under(scene._cave)
	var problem := ""
	if beacon == null:
		problem = "The moon lift depth has no lift beacon."
	elif not LiftBeacon.is_broken(beacon):
		problem = "The moon lift beacon is not broken before repair."
	else:
		GameState.lifts_repaired[MoonDepth.ZONE] = [MoonDepth.LIFT_DEPTH]
		GameState.lifts_changed.emit()
		if LiftBeacon.is_broken(beacon):
			problem = "The moon lift beacon did not restyle on repair."
		else:
			GameState.lifts_repaired.erase(MoonDepth.ZONE)
			GameState.lifts_changed.emit()
			if not LiftBeacon.is_broken(beacon):
				problem = "The moon lift beacon did not turn broken again when cleared."
	GameState.lifts_repaired = held_lifts
	_free(scene)
	_restore(snap)
	return problem


func test_belt_beacon_restyles_on_lifts_changed() -> String:
	var snap := _snapshot()
	var held_lifts: Dictionary = GameState.lifts_repaired.duplicate(true)
	GameState.lifts_repaired.erase(BeltDepth.ZONE)
	BeltClaim.local_depth = BeltHazards.STATION_DEPTH
	var scene := _scene(BeltClaim.SCENE_PATH, BeltDepth.ZONE, BeltHazards.STATION_DEPTH, 424242) as BeltClaim
	var beacon := _beacon_under(scene._claim)
	var problem := ""
	if beacon == null:
		problem = "The belt tether station depth has no lift beacon."
	elif not is_instance_valid(scene._station):
		problem = "The belt tether station depth has no station."
	elif not LiftBeacon.is_broken(beacon) or not scene._station.visible:
		problem = "The belt beacon or station state is wrong before repair."
	else:
		GameState.lifts_repaired[BeltDepth.ZONE] = [BeltClaim.local_depth]
		GameState.lifts_changed.emit()
		if LiftBeacon.is_broken(beacon) or scene._station.visible:
			problem = "The belt beacon or station did not update on repair."
		else:
			GameState.lifts_repaired.erase(BeltDepth.ZONE)
			GameState.lifts_changed.emit()
			if not LiftBeacon.is_broken(beacon) or not scene._station.visible:
				problem = "The belt beacon or station did not reset when cleared."
	GameState.lifts_repaired = held_lifts
	_free(scene)
	_restore(snap)
	return problem
