extends RefCounted

const ZONES := {
	ZoneDepth.ZONE: "basalt_tunnels",
	MineDepth.ZONE: "colony_mine",
	AquiferDepth.ZONE: "flooded_aquifer",
	OlympusDepth.ZONE: "olympus_caves",
	VallesDepth.ZONE: "valles_marineris",
	PolarDepth.ZONE: "polar_caps",
}


func test_way_up_beacon_starts_at_depth_one() -> String:
	if WayUpBeacon.wanted(0) or WayUpBeacon.wanted(-1):
		return "A hub wants a beacon."
	if not WayUpBeacon.wanted(1) or not WayUpBeacon.wanted(2) or not WayUpBeacon.wanted(6):
		return "Depth 1, 2 or 6 does not want a beacon."
	return ""


func test_way_up_beacon_is_off_centre_on_every_depth_exit_pad() -> String:
	var held_zone := GameState.rover_zone
	var held_depth := GameState.rover_depth
	var held_lent := GameState.rover_lent
	var held_local_zone := ZoneDepth.local_zone
	var held_local_depth := ZoneDepth.local_depth
	var held_layout := ZoneDepth.local_layout
	var held_pending := ZoneDepth.arrive_pending
	GameState.rover_lent = true
	ZoneDepth.arrive_pending = false

	var problem := ""
	for zone: String in ZONES:
		var packed := load("res://scenes/%s.tscn" % ZONES[zone]) as PackedScene
		GameState.rover_zone = zone
		var last_depth: int = 4 if zone == VallesDepth.ZONE else (3 if zone == PolarDepth.ZONE else 2)
		for depth: int in range(last_depth + 1):
			GameState.rover_depth = depth
			ZoneDepth.set_local(depth, {}, zone)
			var scene := packed.instantiate()
			(Engine.get_main_loop() as SceneTree).root.add_child(scene)
			var pad := scene.get_node("%ExitPad") as Node3D
			var beacon := scene.find_child("WayUpBeacon", true, false) as Node3D
			if depth < 1 and beacon != null:
				problem = "%s hub has a beacon." % [zone, depth]
			elif depth >= 1 and (beacon == null or beacon.get_parent() != pad \
					or is_zero_approx(beacon.position.x) or absf(beacon.position.x) >= 2.0
					or absf(beacon.position.z) >= 2.0):
				problem = "%s depth %d is missing the beacon at the corner of the exit pad." % [zone, depth]
			scene.free()
			if problem != "":
				break
		if problem != "":
			break

	GameState.rover_zone = held_zone
	GameState.rover_depth = held_depth
	GameState.rover_lent = held_lent
	ZoneDepth.local_zone = held_local_zone
	ZoneDepth.local_depth = held_local_depth
	ZoneDepth.local_layout = held_layout
	ZoneDepth.arrive_pending = held_pending
	return problem


func test_way_up_beacon_has_emission_without_collision_or_lights() -> String:
	var beacon := WayUpBeacon.make()
	var problem := ""
	for type: String in ["CollisionShape3D", "CollisionObject3D", "Light3D"]:
		if not beacon.find_children("*", type, true, false).is_empty():
			problem = "The beacon contains a %s." % type
			break
	if problem == "":
		var meshes := beacon.find_children("*", "MeshInstance3D", true, false)
		var lamp := beacon.find_child("emit_light", true, false) as MeshInstance3D
		if lamp == null and not ResourceLoader.exists(WayUpBeacon.MODEL_PATH, "PackedScene") and not meshes.is_empty():
			lamp = meshes[0] as MeshInstance3D
		var material := lamp.get_active_material(0) as StandardMaterial3D if lamp != null else null
		if material == null or not material.emission_enabled or material.emission_energy_multiplier <= 1.0:
			problem = "The beacon is missing a boosted emissive lamp."
	beacon.free()
	return problem
