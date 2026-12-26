class_name WayfindingAudit
extends RefCounted
## Slice 213: can the player find the way? (1) every surface pad is at the end of a road,
## (2) every road is signed at its farm end, (3) every depth of every zone has a way-up
## beacon, and every lift an amber one. Pads, roads, zones and depths come from the game's
## data and code, so a new one without wayfinding fails here. Used by
## tools/layout_sweep.gd and tests/test_wayfinding_audit.gd.
## Only these depend on the world seed: the big props (they could cut a road or stand on a
## sign) and the depth grids (a beacon could end up in a wall). Roads, pads, signs and
## which depths have beacons do not, and are checked once.

## Zones with no surface pad on purpose: the shuttle flies there from the Landing Field,
## whose own pad is audited like every biome pad.
const OFF_WORLD_ZONES: Array[StringName] = [&"phobos", &"deimos", &"asteroid_belt", &"outer_moons", &"own_moon", &"hullabaloo"]
## Pads allowed without a road because they already stand at the farm (the audit checks
## that they still do): the tunnel mouth's pad is inside the farm's level ground. The Basalt
## Ridge marker has its own road since slice 302 and is no longer exempt.
const AT_THE_FARM: Array[String] = ["lava_tubes pad"]
const AT_THE_FARM_M: float = Terrain.FARM_LEVEL_M + BiomeData.PAD_HALF_M * 1.5 + 2.0
## A road's sign stands within this of the road's farm-side start.
const FARM_END_M: float = 16.0
## The Badlands road's near end is taken up by the fork to Bram's bay, so its sign stands just past it.
const PAST_A_FORK_M: Dictionary[StringName, float] = {&"badlands": 23.0}
## main_farm's builders of the zone pads that are not in the scene file.
const PAD_BUILDERS: Array[StringName] = [
	&"_build_sinkhole", &"_build_mine_gate", &"_build_ice_ramp",
	&"_build_valles_road", &"_build_olympus_track", &"_build_polar_track",
]


## label -> (x, z): every zone's surface pad and every biome's marker pad. A zone with no
## pad that is not OFF_WORLD_ZONES gets INF, which fails pad_problems.
static func pads() -> Dictionary[String, Vector2]:
	var out: Dictionary[String, Vector2] = {}
	for zone: StringName in ZoneData.ids():
		if OFF_WORLD_ZONES.has(zone):
			continue
		var at: Vector2 = BiomeData.zone_pad(zone)
		if String(zone) == GameState.TUNNELS_ZONE:
			at = Vector2(GameState.TUNNEL_PAD.x, GameState.TUNNEL_PAD.z)
		out["%s pad" % zone] = at
	# A pad constant that no zone claims above is audited too.
	var constants: Dictionary = (GameState.get_script() as GDScript).get_script_constant_map()
	for constant: String in constants:
		if constant.ends_with("_PAD") and constants[constant] is Vector3:
			var spot: Vector3 = constants[constant]
			if not out.values().has(Vector2(spot.x, spot.z)):
				out[constant] = Vector2(spot.x, spot.z)
	for id: StringName in BiomeMarkers.spoke_ids():
		out["%s marker" % id] = BiomeData.marker(id)
	return out


## Signs and lamps share the approach to each destination, including the lead-in
## from the preceding junction when the final branch is short.
static func roads() -> Dictionary[StringName, Array]:
	var out: Dictionary[StringName, Array] = {}
	for id: StringName in RoadLamps.lamp_ids():
		out[id] = PathNetwork.lit_road(id)
	return out


## The road that ends at `at`, or &"".
static func road_to(at: Vector2, lines: Dictionary[StringName, Array]) -> StringName:
	for id: StringName in lines:
		var end: Vector2 = lines[id].back()
		if maxf(absf(end.x - at.x), absf(end.y - at.y)) <= BiomeData.PAD_HALF_M + BiomeData.ROAD_END_SLACK_M:
			return id
	return &""


static func pad_problems(spots: Dictionary[String, Vector2], lines: Dictionary[StringName, Array]) -> Array[String]:
	var out: Array[String] = []
	for label: String in spots:
		var at: Vector2 = spots[label]
		if road_to(at, lines) != &"":
			continue
		if AT_THE_FARM.has(label) and at.length() <= AT_THE_FARM_M:
			continue
		out.append("%s at %s is not at the end of any road" % [label, at])
	return out


## `posts` is a built ExitSignposts.
static func sign_problems(lines: Dictionary[StringName, Array], posts: Node) -> Array[String]:
	var out: Array[String] = []
	for id: StringName in lines:
		var post: Node3D = posts.get_node_or_null("Sign_%s" % id) as Node3D
		if post == null:
			out.append("road %s has no sign" % id)
			continue
		var text: Label3D = post.get_node_or_null("Board/Text") as Label3D
		var at := Vector2(post.position.x, post.position.z)
		var start: Vector2 = lines[id].front()
		if text == null or text.text.strip_edges().is_empty():
			out.append("road %s: its sign says nothing" % id)
		elif at.distance_to(start) > PAST_A_FORK_M.get(id, FARM_END_M):
			out.append("road %s: its sign at %s is not at the farm end %s" % [id, at, start])
	return out


## Instantiates the farm once: its fixed obstacles, and the pad nodes it really builds.
static func farm_context() -> Dictionary:
	var farm: Node = (load(LandMeasure.SCENE_PATH) as PackedScene).instantiate()
	var world: Node3D = farm.get_node("WorldView/WorldViewport/World")
	for builder: StringName in PAD_BUILDERS:
		farm.call(builder)
	var fixed: Dictionary[Vector2i, String] = LayoutSweep._fixed_obstacles(world)
	var built: Array[Vector2] = []
	for node: Node in world.get_children():
		if node is ParkingPad:
			built.append(Vector2((node as Node3D).position.x, (node as Node3D).position.z))
	farm.free()
	return {"fixed": fixed, "built": built}


## The audit calls PAD_BUILDERS itself, so check that main_farm._ready (whose source is
## `source`) still calls each one, unconditionally.
static func uncalled_builders(source: String) -> Array[String]:
	var body: String = source.replace("\r", "").get_slice("\nfunc _ready(", 1).get_slice("\nfunc ", 0)
	var out: Array[String] = []
	for builder: StringName in PAD_BUILDERS:
		# One tab only (a gated call is indented further); a trailing comment is fine.
		var call_line := RegEx.create_from_string("\\n\\t%s\\(\\)[ \\t]*(#[^\\n]*)?(\\n|$)" % builder)
		if call_line.search(body) == null:
			out.append("main_farm._ready does not call %s" % builder)
	return out


## Zone pads (not biome markers) that the farm builds no ParkingPad at.
static func unbuilt_pads(spots: Dictionary[String, Vector2], built: Array[Vector2]) -> Array[String]:
	var out: Array[String] = []
	for label: String in spots:
		if label.ends_with(" marker"):
			continue
		var at: Vector2 = spots[label]
		if not built.any(func(node_at: Vector2) -> bool: return node_at.distance_to(at) <= GameState.TUNNEL_PAD_REACH_M):
			out.append("%s: the farm builds no pad at %s" % [label, at])
	return out


## The seeded part of (1) and (2): from the farm along road cells and level ground, every
## road's end is still reached past this seed's big props, and no prop overlaps a sign's board.
static func seed_road_problems(world_seed: int, fixed: Dictionary[Vector2i, String], lines: Dictionary[StringName, Array], signs: Array = ExitSignposts.signs()) -> Array[String]:
	var obstacles: Dictionary[Vector2i, String] = fixed.duplicate()
	var placed: Array[Dictionary] = BigScatter.props(world_seed)
	for prop: Dictionary in placed:
		var size: Vector3 = prop["size"]
		LayoutSweep._box(obstacles, prop["at"], Vector2(size.x, size.z) * 0.5, str(prop["kind"]))
	var start: Vector2i = Terrain.cell_at(BiomeData.centre(BiomeData.FARM))
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var pending: Array[Vector2i] = [start]
	var reach_m: float = Terrain.FARM_LEVEL_M + BiomeData.ROAD_START_SLACK_M
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_back()
		for step: Vector2i in LayoutSweep.DIRECTIONS:
			var next: Vector2i = cell + step
			if seen.has(next) or obstacles.has(next):
				continue
			if ((Vector2(next) + Vector2.ONE * 0.5) * Terrain.CELL_M).length() > reach_m and not BiomeData.is_road_cell(next):
				continue
			seen[next] = true
			pending.append(next)
	var out: Array[String] = []
	for id: StringName in lines:
		if not LayoutSweep._has_approach(seen, lines[id].back()):
			out.append("seed %d: no route along the roads to the end of %s" % [world_seed, id])
	for entry: Dictionary in signs:
		for prop: Dictionary in placed:
			var half := Vector2((prop["size"] as Vector3).x, (prop["size"] as Vector3).z) * 0.5
			var gap: float = (((entry["at"] as Vector2) - (prop["at"] as Vector2)).abs() - half).max(Vector2.ZERO).length()
			if gap < ExitSignposts.BOARD_SIZE.x * 0.5:
				out.append("seed %d: %s at %s stands in the %s sign at %s" % [world_seed, prop["kind"], prop["at"], entry["id"], entry["at"]])
	return out


## How many depths `zone` has below its hub. Phobos and Deimos keep theirs in their own
## classes (ZoneDepth.max_depth_of says 0 for them).
static func depth_count(zone: StringName) -> int:
	if String(zone) == PhobosDepth.ZONE:
		return PhobosDepth.MAX_DEPTH
	if String(zone) == DeimosDepth.ZONE:
		return DeimosDepth.MAX_DEPTH
	return ZoneDepth.max_depth_of(String(zone))


## The scene of a walker zone's depths, or "" for a rover zone (its hub scene draws them).
static func walker_scene(zone: String) -> String:
	var scenes: Dictionary = {
		PhobosDepth.ZONE: PhobosDeep.SCENE_PATH,
		DeimosDepth.ZONE: DeimosDeep.SCENE_PATH,
		MoonDepth.ZONE: MoonCave.SCENE_PATH,
		BeltDepth.ZONE: BeltClaim.SCENE_PATH,
	}
	return scenes.get(zone, "")


## What a built depth (or hub) scene lacks.
static func scene_problems(label: String, scene: Node, depth: int, lift: bool) -> Array[String]:
	var out: Array[String] = []
	if depth >= 1 and not _shown(scene, "WayUpBeacon"):
		out.append("%s has no way-up beacon" % label)
	if (lift or scene.find_child("Lift", true, false) != null) and not _shown(scene, "LiftBeacon"):
		out.append("%s has a lift and no lift beacon" % label)
	return out


## True if `scene` has a node of this name that is not hidden. (A scene outside the tree,
## as in the negative controls, is judged by the nodes' own `visible`.)
static func _shown(scene: Node, node_name: String) -> bool:
	var node: Node = scene.find_child(node_name, true, false)
	if node == null:
		return false
	while node != null and node != scene:
		if node is Node3D and not (node as Node3D).visible:
			return false
		node = node.get_parent()
	return true


## (3): builds the real scene of every depth of every zone (and each rover zone's hub, for
## its lift) once. Returns {problems, depths, lifts, spots}: `spots` are the rover zones'
## beacons as [zone, depth, name, world position], for the seeded wall check.
static func beacon_audit() -> Dictionary:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var held: Dictionary = _hold()
	var problems: Array[String] = []
	var spots: Array[Array] = []
	var depths: int = 0
	var lifts: int = 0
	var me: String = GameState.local_player_id if GameState.local_player_id != "" else GameState.HOST_PLAYER_ID
	GameState.local_player_id = me
	for id: StringName in ZoneData.ids():
		var zone := String(id)
		if zone in [Shuttle.OWN, Shuttle.HULLABALOO]:
			continue  # solid all through, and a town with nothing under it
		if depth_count(id) < 1:
			problems.append("%s: no depths known, so its beacons cannot be checked" % zone)
		var walker: String = walker_scene(zone)
		var path: String = walker if walker != "" else ZoneData.hub_scene(id)
		for depth: int in range(1 if walker != "" else 0, depth_count(id) + 1):
			GameState.rover_lent = true
			GameState.rover_zone = zone
			GameState.rover_depth = depth
			ZoneDepth.arrive_pending = false
			ZoneDepth.set_local(depth, {}, zone)
			MoonCave.local_depth = depth
			BeltClaim.local_depth = depth
			GameState.player_places[me] = [zone, depth]
			if walker != "":
				GameState.shuttle_trips[me] = {"moon": zone, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true}
			var scene: Node = (load(path) as PackedScene).instantiate()
			var pad: Node3D = scene.find_child("ExitPad", true, false) as Node3D
			var authored: Vector3 = pad.position if pad != null else Vector3.INF
			root.add_child(scene)
			var lift: bool = QuestEngine.has_repairable_lift(zone, depth)
			problems.append_array(scene_problems("%s depth %d" % [zone, depth], scene, depth, lift))
			depths += int(depth >= 1)
			lifts += int(lift)
			if walker == "":
				for beacon_name: String in ["WayUpBeacon", "LiftBeacon"]:
					var beacon: Node3D = scene.find_child(beacon_name, true, false) as Node3D
					if beacon != null:
						spots.append([zone, depth, beacon_name, beacon.global_position])
						# `spots` are reused for every seed, so they must not move with the layout.
						var fixed_at: Vector3 = authored + WayUpBeacon.PAD_OFFSET if beacon_name == "WayUpBeacon" \
								else ZoneDepth.lift_position(depth) + LiftBeacon.LIFT_OFFSET
						if not beacon.global_position.is_equal_approx(fixed_at):
							problems.append("%s depth %d: the %s moved to %s, so check it per seed" % [zone, depth, beacon_name, beacon.global_position])
			root.remove_child(scene)
			scene.free()
	_release(held)
	return {"problems": problems, "depths": depths, "lifts": lifts, "spots": spots}


## The seeded part of (3): each rover-zone beacon stands on floor in this seed's grid.
static func seed_beacon_problems(world_seed: int, day: int, spots: Array[Array]) -> Array[String]:
	var out: Array[String] = []
	var grids: Dictionary = {}
	for spot: Array in spots:
		var key: String = "%s %d" % [spot[0], spot[1]]
		if not grids.has(key):
			grids[key] = ZoneDepth.grid_for(spot[1], world_seed, day, spot[0])
		if not TunnelRock.holds_in(grids[key], spot[3]):
			out.append("seed %d: the %s of %s depth %d is in a wall" % [world_seed, spot[2], spot[0], spot[1]])
	return out


## The seeded part of (3) for the walker depths: builds each one once, then lays it out
## again for every seed and checks where its beacons really stand.
static func walker_beacon_problems(seeds: Array[int]) -> Array[String]:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var held: Dictionary = _hold()
	var out: Array[String] = []
	var me: String = GameState.local_player_id if GameState.local_player_id != "" else GameState.HOST_PLAYER_ID
	GameState.local_player_id = me
	for id: StringName in ZoneData.ids():
		var zone := String(id)
		if walker_scene(zone) == "":
			continue
		for depth: int in range(1, depth_count(id) + 1):
			var scene: Node = build_walker_depth(zone, depth)
			root.add_child(scene)
			var before: int = out.size()
			for world_seed: int in seeds:
				GameState.world_seed = world_seed
				# The decks change with the day too: a week of days across the seeds.
				GameClock.elapsed_days = float(held["days"]) + float(world_seed % 7)
				rebuild_walker_depth(scene)
				for problem: String in placement_problems(scene):
					out.append("seed %d: %s depth %d: %s" % [world_seed, zone, depth, problem])
				if out.size() > before:
					break
			GameClock.elapsed_days = held["days"]
			root.remove_child(scene)
			scene.free()
	_release(held)
	return out


## A walker depth's scene, not yet in the tree, with the state it reads set.
static func build_walker_depth(zone: String, depth: int) -> Node:
	MoonCave.local_depth = depth
	BeltClaim.local_depth = depth
	GameState.player_places[GameState.local_player_id] = [zone, depth]
	GameState.shuttle_trips[GameState.local_player_id] = {"moon": zone, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true}
	return (load(walker_scene(zone)) as PackedScene).instantiate()


## Lays a walker depth out again in place, as the game does on a new day or depth.
static func rebuild_walker_depth(scene: Node) -> void:
	if scene is MoonCave:
		(scene as MoonCave)._build_depth()
	elif scene is BeltClaim:
		(scene as BeltClaim)._build_claim(false)
	else:
		scene.call(&"_build_deck", GameClock.get_day_index())


## Each beacon of a built walker depth has floor under all four corners of its foot (deck
## cell, cave floor inside the walls, or a rock's top) and runs into no other mesh.
static func placement_problems(scene: Node) -> Array[String]:
	var out: Array[String] = []
	var meshes: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	for beacon: Node in scene.find_children("*Beacon*", "Node3D", true, false):
		if beacon is MeshInstance3D:
			continue
		var box := AABB()
		var own: Array[Node] = beacon.find_children("*", "MeshInstance3D", true, false)
		for part: MeshInstance3D in own:
			var part_box: AABB = part.global_transform * part.get_aabb()
			box = part_box if box.size == Vector3.ZERO else box.merge(part_box)
		var base: Vector3 = (beacon as Node3D).global_position
		# The post's foot: the lamp above may overhang.
		var half: float = (LiftBeacon.POST_SIZE.x if str(beacon.name) == "LiftBeacon" else minf(box.size.x, box.size.z)) * 0.5
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
			if not _floor_under(scene, base + Vector3(corner.x, 0.0, corner.y) * half):
				out.append("the %s at %s has no floor under it" % [beacon.name, base])
				break
		var inner: AABB = box.grow(-0.02)
		for mesh: MeshInstance3D in meshes:
			if own.has(mesh) or not mesh.is_visible_in_tree() or mesh.mesh == null:
				continue
			var other: AABB = mesh.global_transform * mesh.get_aabb()
			# What it stands on is not in its way.
			if other.end.y > base.y + 0.02 and inner.intersects(other) and (not mesh.has_meta(ZoneTrailsOpen.GROUND_META) or _face_in(mesh, inner, base.y + 0.02)):
				out.append("the %s at %s runs into %s at %s" % [beacon.name, base, mesh.get_parent().name, mesh.global_position])
	return out


## Whether a face of `mesh` over `low` reaches into `box`. A place's whole ground is one mesh, floor and walls, so the
## box round it says nothing.
static func _face_in(mesh: MeshInstance3D, box: AABB, low: float) -> bool:
	var local: AABB = mesh.global_transform.affine_inverse() * box
	low -= mesh.global_position.y
	var faces: PackedVector3Array = mesh.mesh.get_faces()
	for i: int in range(0, faces.size(), 3):
		var face := AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
		if face.end.y > low and local.intersects(face):
			return true
	return false


static func _floor_under(scene: Node, at: Vector3) -> bool:
	if scene is MoonCave:
		# The slope is a raised slab: a foot on the flat floor stays off it.
		var slope := scene.find_child("Slope", true, false) as MeshInstance3D
		var area: AABB = slope.global_transform * slope.get_aabb()
		if at.x >= area.position.x and at.x <= area.end.x and at.z >= area.position.z and at.z <= area.end.z:
			return false
		# The walls are 1 m thick, centred on the floor's edges.
		return absf(at.x) < MoonCave.HALF_X - 0.5 and absf(at.z) < MoonCave.HALF_Z - 0.5 and absf(at.y) < 0.1
	if scene is BeltClaim:
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var size: Vector3 = mesh.get_aabb().size
			if not size.is_equal_approx(BeltClaim.ROCK_SIZE):
				continue
			var local: Vector3 = mesh.global_transform.affine_inverse() * at
			if absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.z * 0.5 and absf(local.y - size.y * 0.5) < 0.05:
				return true
		return false
	var grid: PackedStringArray = scene.get(&"layout_data")["grid"]
	var cell_m: float = PhobosDepth.CELL_M if scene is PhobosDeep else DeimosDepth.CELL_M
	var cell := Vector2i(roundi(at.x / cell_m + (grid[0].length() - 1) * 0.5), roundi(at.z / cell_m + (grid.size() - 1) * 0.5))
	return cell.y >= 0 and cell.y < grid.size() and cell.x >= 0 and cell.x < grid[cell.y].length() \
			and grid[cell.y][cell.x] == "." and absf(at.y) < 0.1


static func _hold() -> Dictionary:
	return {
		"seed": GameState.world_seed, "days": GameClock.elapsed_days,
		"zone": GameState.rover_zone, "depth": GameState.rover_depth, "lent": GameState.rover_lent,
		"local": GameState.local_player_id, "places": GameState.player_places.duplicate(true),
		"trips": GameState.shuttle_trips.duplicate(true), "belt": BeltClaim.local_depth,
		"moon": MoonCave.local_depth, "zd_zone": ZoneDepth.local_zone, "zd_depth": ZoneDepth.local_depth,
		"zd_layout": ZoneDepth.local_layout, "pending": ZoneDepth.arrive_pending,
	}


static func _release(held: Dictionary) -> void:
	GameState.world_seed = held["seed"]
	GameClock.elapsed_days = held["days"]
	GameState.rover_zone = held["zone"]
	GameState.rover_depth = held["depth"]
	GameState.rover_lent = held["lent"]
	GameState.local_player_id = held["local"]
	GameState.player_places = held["places"]
	GameState.shuttle_trips = held["trips"]
	BeltClaim.local_depth = held["belt"]
	MoonCave.local_depth = held["moon"]
	ZoneDepth.local_zone = held["zd_zone"]
	ZoneDepth.local_depth = held["zd_depth"]
	ZoneDepth.local_layout = held["zd_layout"]
	ZoneDepth.arrive_pending = held["pending"]
