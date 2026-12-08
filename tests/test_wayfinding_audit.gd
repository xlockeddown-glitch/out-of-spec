extends RefCounted
## Slice 213: wayfinding audit (WayfindingAudit) over 100 seeds, with negative controls.

const SEED_COUNT: int = 100
const DAY: int = 1

var _farm: Dictionary = {}
var _beacons: Dictionary = {}


func _farm_context() -> Dictionary:
	if _farm.is_empty():
		_farm = WayfindingAudit.farm_context()
	return _farm


func _beacon_audit() -> Dictionary:
	if _beacons.is_empty():
		_beacons = WayfindingAudit.beacon_audit()
	return _beacons


func _signposts() -> ExitSignposts:
	var posts := ExitSignposts.new()
	var none: Dictionary[Vector2i, int] = {}
	posts.build(none)
	return posts


func test_every_pad_is_on_a_road_and_built() -> String:
	var pads: Dictionary[String, Vector2] = WayfindingAudit.pads()
	var zones: int = ZoneData.ids().size() - WayfindingAudit.OFF_WORLD_ZONES.size()
	if zones < 7 or pads.size() < zones + BiomeMarkers.spoke_ids().size():
		return "Only %d pads for %d surface zones were found" % [pads.size(), zones]
	for zone: StringName in WayfindingAudit.OFF_WORLD_ZONES:
		if not ZoneData.has_zone(zone) or BiomeData.zone_pad(zone) != Vector2.INF:
			return "The off-world exemption %s is stale" % zone
	var problems: Array[String] = WayfindingAudit.pad_problems(pads, WayfindingAudit.roads())
	problems.append_array(WayfindingAudit.unbuilt_pads(pads, _farm_context()["built"]))
	return "; ".join(problems)


func test_every_road_is_signed_at_the_farm_end() -> String:
	var roads: Dictionary[StringName, Array] = WayfindingAudit.roads()
	if roads.size() < 10 or roads.size() != BiomeData.road_lines().size():
		return "Found %d roads of %d" % [roads.size(), BiomeData.road_lines().size()]
	var posts: ExitSignposts = _signposts()
	var problems: Array[String] = WayfindingAudit.sign_problems(roads, posts)
	posts.free()
	return "; ".join(problems)


func test_every_depth_has_a_beacon_and_every_lift_its_own() -> String:
	var audit: Dictionary = _beacon_audit()
	var expected: int = 0
	for zone: StringName in ZoneData.ids():
		expected += WayfindingAudit.depth_count(zone)
	if audit["depths"] != expected or expected < 40 or audit["lifts"] < 8:
		return "Checked %d of %d depths and %d lifts" % [audit["depths"], expected, audit["lifts"]]
	return "; ".join(audit["problems"] as Array[String])


func test_roads_stay_open_and_signs_clear_on_every_seed() -> String:
	var fixed: Dictionary[Vector2i, String] = _farm_context()["fixed"]
	var roads: Dictionary[StringName, Array] = WayfindingAudit.roads()
	for world_seed: int in SEED_COUNT:
		var problems: Array[String] = WayfindingAudit.seed_road_problems(world_seed, fixed, roads)
		if not problems.is_empty():
			return "; ".join(problems)
	return ""


func test_depth_beacons_stand_on_floor_on_every_seed() -> String:
	var spots: Array[Array] = _beacon_audit()["spots"]
	if spots.size() < 30:
		return "Only %d beacon spots to check" % spots.size()
	for world_seed: int in SEED_COUNT:
		var problems: Array[String] = WayfindingAudit.seed_beacon_problems(world_seed, DAY, spots)
		if not problems.is_empty():
			return "; ".join(problems)
	return ""


func test_the_pad_and_road_checks_can_fail() -> String:
	var roads: Dictionary[StringName, Array] = WayfindingAudit.roads()
	var off: Dictionary[String, Vector2] = {"new_zone pad": Vector2(90.0, -90.0), "lava_tubes pad": Vector2(90.0, -90.0)}
	if WayfindingAudit.pad_problems(off, roads).size() != 2:
		return "A pad off every road, or an exempt pad moved off the farm, passed"
	var none: Array[Vector2] = []
	if WayfindingAudit.unbuilt_pads(off, none).size() != 2:
		return "A pad with no built node passed"
	var fixed: Dictionary[Vector2i, String] = (_farm_context()["fixed"] as Dictionary[Vector2i, String]).duplicate()
	var id: StringName = roads.keys()[0]
	var middle: Vector2 = (roads[id][roads[id].size() - 2] as Vector2).lerp(roads[id].back(), 0.5)
	LayoutSweep._box(fixed, middle, Vector2.ONE * 5.0, "block")
	return "" if not WayfindingAudit.seed_road_problems(0, fixed, roads).is_empty() else "A blocked road passed"


func test_the_sign_check_can_fail() -> String:
	var posts: ExitSignposts = _signposts()
	var roads: Dictionary[StringName, Array] = WayfindingAudit.roads()
	var unsigned: Dictionary[StringName, Array] = {&"new_road": [Vector2(33.0, 0.0), Vector2(90.0, 0.0)]}
	var id: StringName = &"landing_field"  # A long road, so its far end is far from the sign.
	var backwards: Array = roads[id].duplicate()
	backwards.reverse()
	var turned: Dictionary[StringName, Array] = {id: backwards}
	var problem: String = ""
	if WayfindingAudit.sign_problems(unsigned, posts).is_empty():
		problem = "A road with no sign passed"
	elif WayfindingAudit.sign_problems(turned, posts).is_empty():
		problem = "A sign at the wrong end passed"
	posts.free()
	return problem


func test_the_beacon_checks_can_fail() -> String:
	var bare := Node3D.new()
	var lift := Node3D.new()
	lift.name = "Lift"
	bare.add_child(lift)
	var found: int = WayfindingAudit.scene_problems("bare", bare, 1, false).size()
	bare.free()
	if found != 2:
		return "A depth with a lift and no beacons gave %d problems" % found
	var wall: Array[Array] = [[ZoneDepth.ZONE, 1, "WayUpBeacon", Vector3(500.0, 0.0, 500.0)]]
	return "" if not WayfindingAudit.seed_beacon_problems(0, DAY, wall).is_empty() else "A beacon in a wall passed"
