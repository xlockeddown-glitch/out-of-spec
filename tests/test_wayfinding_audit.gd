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
	problems.append_array(WayfindingAudit.uncalled_builders(FileAccess.get_file_as_string("res://scripts/main_farm.gd")))
	return "; ".join(problems)


func test_every_road_is_signed_at_the_farm_end() -> String:
	var roads: Dictionary[StringName, Array] = WayfindingAudit.roads()
	# Slice 335: only the signed roads are counted here (each zone's branch and each
	# spoke biome's lit stretch); the network itself has many more paths.
	var signed: int = BiomeData.branches().size()
	for id: StringName in BiomeData.ids():
		if not BiomeData.road(id).is_empty() and not BiomeData.branches().has(id):
			signed += 1
	if roads.size() < 10 or roads.size() != signed:
		return "Found %d signed roads of %d" % [roads.size(), signed]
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
		# The grids change with the day too: a week of days across the seeds.
		var problems: Array[String] = WayfindingAudit.seed_beacon_problems(world_seed, DAY + world_seed % 7, spots)
		if not problems.is_empty():
			return "; ".join(problems)
	return ""


func test_walker_beacons_stand_clear_on_floor_on_every_seed() -> String:
	var seeds: Array[int] = []
	seeds.assign(range(SEED_COUNT))
	return "; ".join(WayfindingAudit.walker_beacon_problems(seeds))


## The moon and belt claims change depth in place: one way-up beacon, never a stale one.
func test_depth_changes_in_place_keep_one_beacon() -> String:
	var held: Dictionary = WayfindingAudit._hold()
	if GameState.local_player_id == "":
		GameState.local_player_id = GameState.HOST_PLAYER_ID
	var problem: String = ""
	for zone: String in [MoonDepth.ZONE, BeltDepth.ZONE]:
		var scene: Node = WayfindingAudit.build_walker_depth(zone, 1)
		(Engine.get_main_loop() as SceneTree).root.add_child(scene)
		var targets: int = scene.find_children("*", "Area3D", true, false).size()
		for depth: int in [2, 1]:
			MoonCave.local_depth = depth
			BeltClaim.local_depth = depth
			WayfindingAudit.rebuild_walker_depth(scene)
			var found: int = scene.find_children("*WayUpBeacon*", "Node3D", true, false).size()
			if found != 1:
				problem = "%s at depth %d has %d way-up beacons" % [zone, depth, found]
		if scene.find_children("*", "Area3D", true, false).size() != targets:
			problem = "%s keeps old targets after a depth change" % zone
		scene.get_parent().remove_child(scene)
		scene.free()
	WayfindingAudit._release(held)
	return problem


func test_the_walker_placement_check_can_fail() -> String:
	var held: Dictionary = WayfindingAudit._hold()
	if GameState.local_player_id == "":
		GameState.local_player_id = GameState.HOST_PLAYER_ID
	var problem: String = ""
	for zone: String in [PhobosDepth.ZONE, DeimosDepth.ZONE, MoonDepth.ZONE, BeltDepth.ZONE]:
		var scene: Node = WayfindingAudit.build_walker_depth(zone, 1)
		(Engine.get_main_loop() as SceneTree).root.add_child(scene)
		var beacon: Node3D = scene.find_child("WayUpBeacon", true, false) as Node3D
		var at: Vector3 = beacon.global_position
		beacon.global_position = Vector3(500.0, at.y, 500.0)
		if WayfindingAudit.placement_problems(scene).is_empty():
			problem = "%s: a beacon off the floor passed" % zone
		if scene is MoonCave:
			var slope: Node3D = scene.find_child("Slope", true, false) as Node3D
			if WayfindingAudit._floor_under(scene, Vector3(slope.global_position.x, 0.0, slope.global_position.z)):
				problem = "%s: the slope counted as flat floor" % zone
		var hatch: Node3D = scene.find_child("Hatch*", true, false) as Node3D
		beacon.global_position = Vector3(hatch.global_position.x, at.y, hatch.global_position.z)
		if not "; ".join(WayfindingAudit.placement_problems(scene)).contains("runs into"):
			problem = "%s: a beacon in the hatch passed" % zone
		scene.get_parent().remove_child(scene)
		scene.free()
	WayfindingAudit._release(held)
	return problem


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
	if WayfindingAudit.seed_road_problems(0, fixed, roads).is_empty():
		return "A blocked road passed"
	if WayfindingAudit.uncalled_builders("\nfunc _ready() -> void:\n\tif false:\n\t\t_build_sinkhole()\n").size() != WayfindingAudit.PAD_BUILDERS.size():
		return "A farm that skips its pad builders passed"
	var commented: String = "\nfunc _ready() -> void:\n"
	for builder: StringName in WayfindingAudit.PAD_BUILDERS:
		commented += "\t%s()  # pad \n" % builder
	if not WayfindingAudit.uncalled_builders(commented).is_empty():
		return "A builder call with a trailing comment was missed"
	var buried: Array = [{"id": &"test", "at": BigScatter.props(0)[0]["at"]}]
	var found: Array[String] = WayfindingAudit.seed_road_problems(0, _farm_context()["fixed"], roads, buried)
	return "" if "; ".join(found).contains("stands in the test sign") else "A prop on a sign passed"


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
	var post: Node3D = posts.get_node("Sign_%s" % id) as Node3D
	(post.get_node("Board/Text") as Label3D).text = " "
	var signed: Dictionary[StringName, Array] = {id: roads[id]}
	if problem == "" and WayfindingAudit.sign_problems(signed, posts).is_empty():
		problem = "An empty sign passed"
	posts.free()
	return problem


func test_the_beacon_checks_can_fail() -> String:
	var bare := Node3D.new()
	var lift := Node3D.new()
	lift.name = "Lift"
	bare.add_child(lift)
	var found: int = WayfindingAudit.scene_problems("bare", bare, 1, false).size()
	bare.remove_child(lift)
	lift.free()
	var missing: int = WayfindingAudit.scene_problems("bare", bare, 0, true).size()
	var hidden := Node3D.new()
	hidden.name = "WayUpBeacon"
	hidden.visible = false
	bare.add_child(hidden)
	var unseen: int = WayfindingAudit.scene_problems("bare", bare, 1, false).size()
	bare.free()
	if found != 2:
		return "A depth with a lift and no beacons gave %d problems" % found
	if missing != 1 or unseen != 1:
		return "A missing lift (%d) or a hidden beacon (%d) passed" % [missing, unseen]
	var wall: Array[Array] = [[ZoneDepth.ZONE, 1, "WayUpBeacon", Vector3(500.0, 0.0, 500.0)]]
	return "" if not WayfindingAudit.seed_beacon_problems(0, DAY, wall).is_empty() else "A beacon in a wall passed"


## Shaped ground is measured by its faces: a rise through a beacon's foot counts, the same rise further off does not,
## though the box round the whole ground holds both.
func test_a_beacon_in_a_rise_of_the_ground_is_found() -> String:
	var held: Dictionary = WayfindingAudit._hold()
	if GameState.local_player_id == "":
		GameState.local_player_id = GameState.HOST_PLAYER_ID
	var scene: Node = WayfindingAudit.build_walker_depth(PhobosDepth.ZONE, 1)
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var ground := MeshInstance3D.new()
	MoonGround.unseen_by_trail(ground)
	scene.add_child(ground)
	ground.global_position = (scene.find_child("WayUpBeacon", true, false) as Node3D).global_position
	var told: Array[bool] = []
	for middle: float in [0.0, 6.0]:
		ground.mesh = _rise(middle)
		var found: String = "; ".join(WayfindingAudit.placement_problems(scene))
		told.append(found.contains("runs into"))
	scene.free()
	WayfindingAudit._release(held)
	return "" if told == ([true, false] as Array[bool]) else "A rise at the beacon and one 6 m off gave %s" % [told]


## Level ground 20 m wide with a rise 1 m high and 2 m wide at x = `middle`.
func _rise(middle: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge: Array[Vector2] = [Vector2(-10.0, 0.0), Vector2(middle - 1.0, 0.0), Vector2(middle, 1.0), Vector2(middle + 1.0, 0.0), Vector2(10.0, 0.0)]
	for i: int in edge.size() - 1:
		var a := Vector3(edge[i].x, edge[i].y, -10.0)
		var b := Vector3(edge[i + 1].x, edge[i + 1].y, -10.0)
		var out := Vector3(0.0, 0.0, 20.0)
		for at: Vector3 in [a, b, b + out, a, b + out, a + out]:
			tool.add_vertex(at)
	return tool.commit()


func test_only_the_last_few_moon_grounds_are_kept() -> String:
	var holder := Node3D.new()
	var first: MeshInstance3D = MoonGround.add(holder, MoonGround.PHOBOS, [Vector3(20.0, 20.0, 2.0)] as Array[Vector3])
	var again: MeshInstance3D = MoonGround.add(holder, MoonGround.PHOBOS, [Vector3(20.0, 20.0, 2.0)] as Array[Vector3])
	var same: bool = first.mesh == again.mesh
	for i: int in MoonGround.MOST_LAID + 2:
		MoonGround.slope(4.0 + i, 2.0)
	var kept: int = MoonGround._laid.size()
	holder.free()
	if not same:
		return "The same ground was built twice"
	return "" if kept == MoonGround.MOST_LAID else "%d grounds are kept" % kept
