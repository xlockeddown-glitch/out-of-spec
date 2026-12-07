extends RefCounted
## The amber lift beacon stands beside every lift, from the lift's seeded position only.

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


func test_station_lifts_get_a_beacon_beside_the_deck() -> String:
	var checked := 0
	for pair: Array in _lifts():
		var zone: String = pair[0]
		if not zone in STATION_ZONES:
			continue
		for repaired: bool in [false, true]:
			var props := ZoneDepthProps.new()
			props.build_lift(pair[1], repaired)
			var beacon := props.find_child("LiftBeacon", true, false) as Node3D
			var lift := props.get_node("Lift") as Node3D
			var problem := ""
			if beacon == null or beacon.get_parent() != lift:
				problem = "%s depth %d has no lift beacon." % [zone, pair[1]]
			elif absf(beacon.position.x) < 1.3 or absf(beacon.position.z) < 1.3:
				problem = "%s depth %d: the beacon is on the lift deck." % [zone, pair[1]]
			elif not beacon.find_children("*", "CollisionObject3D", true, false).is_empty():
				problem = "The lift beacon has collision."
			props.free()
			if problem != "":
				return problem
			checked += 1
	return "" if checked > 0 else "No station lift was checked."


func test_lift_beacon_is_amber_not_teal_and_emissive() -> String:
	var beacon := LiftBeacon.make()
	var post := beacon.get_node("Post") as MeshInstance3D
	var material := post.mesh.material as StandardMaterial3D
	var problem := ""
	if not material.emission_enabled or material.emission_energy_multiplier <= 1.0:
		problem = "The lift beacon is not glowing."
	elif material.albedo_color.is_equal_approx(Color("#38e1c6")) or material.albedo_color.r < material.albedo_color.b:
		problem = "The lift beacon is not amber."
	elif not beacon.find_children("*", "Light3D", true, false).is_empty():
		problem = "The lift beacon has a light."
	beacon.free()
	return problem


func test_lift_beacon_position_is_the_same_for_host_and_guest() -> String:
	var held_seed: int = GameState.world_seed
	var found: Array[Vector3] = []
	for peer: int in 2:
		GameState.world_seed = 424242  # host and guest share the seed
		var props := ZoneDepthProps.new()
		props.build_lift(ZoneDepth.LIFT_EVERY, false)
		var beacon := props.find_child("LiftBeacon", true, false) as Node3D
		found.append(beacon.position + beacon.get_parent().position if beacon != null else Vector3.INF)
		props.free()
	GameState.world_seed = held_seed
	if found[0] == Vector3.INF or found[0] != found[1]:
		return "Host and guest put the lift beacon in different places."
	var lift_at: Vector3 = ZoneDepth.lift_position(ZoneDepth.LIFT_EVERY)
	if not (found[0] - lift_at).is_equal_approx(LiftBeacon.LIFT_OFFSET):
		return "The beacon is not at the lift's offset."
	return ""


func test_moon_lift_beacon_keeps_clear_of_the_console() -> String:
	var gap: Vector3 = LiftBeacon.LIFT_OFFSET
	if absf(gap.x) < 0.8 + 0.2 or absf(gap.z) < 0.8 + 0.2:
		return "The beacon is inside the moon lift's click box."
	return ""
