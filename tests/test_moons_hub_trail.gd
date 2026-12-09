extends RefCounted
## Slice 249: the Outer Moons hub (Frostline Base) gets the faint wayfinding trail like Phobos,
## Deimos and the Belt hub, reaching every site (including Shelter and Camp), keeping clear of the
## shelter walls, and staying identical across host and guest for a given seed.

const SCENE_PATH: String = "res://scenes/moon_hub.tscn"
const SEEDS: Array[int] = [0, 7, 42, 99, 424242]
const WALL_NAMES: Array[String] = ["ShelterBack", "ShelterWest", "ShelterEast"]


func _hub() -> Node3D:
	var hub: Node3D = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	return hub


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _shelter_walls(hub: Node3D) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var hub_inv: Transform3D = hub.global_transform.affine_inverse()
	for wall_name: String in WALL_NAMES:
		var wall := hub.find_child(wall_name, true, false) as MeshInstance3D
		if wall != null and wall.mesh != null:
			var box: AABB = (hub_inv * wall.global_transform) * wall.mesh.get_aabb()
			out.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	return out


## The trail the built hub plans: its instance count, then each dash's transform as ZoneTrail.build
## places it, from this hub's own survey. (Headless Godot keeps no multimesh instance transforms, so
## the built MultiMesh can't be read back; this is the same call build() makes.)
func _trail_transforms(hub: Node3D) -> Array:
	var drawn := hub.get_node_or_null("ZoneTrail") as MultiMeshInstance3D
	if drawn == null or drawn.multimesh == null or drawn.multimesh.instance_count == 0:
		return []
	var found: Dictionary = ZoneTrailsOpen.survey(hub, Shuttle.OUTER_MOONS)
	var flats: Array = found["flats"]
	var marks: Array[Dictionary] = ZoneTrailsOpen.markers(found, Shuttle.OUTER_MOONS, GameState.world_seed)
	var out: Array = [drawn.multimesh.instance_count]
	out.append_array(ZoneTrail.transforms(marks, func(at: Vector2) -> float: return ZoneTrailsOpen.height_at(flats, at)))
	return out


func test_outer_moons_hub_draws_one_trail() -> String:
	var hub: Node3D = _hub()
	var trails: Array[Node] = hub.find_children("ZoneTrail*", "MultiMeshInstance3D", false, false)
	var drawn := hub.get_node_or_null("ZoneTrail") as MultiMeshInstance3D
	var count: int = drawn.multimesh.instance_count if drawn != null and drawn.multimesh != null else 0
	var collides: bool = drawn != null and not drawn.find_children("*", "CollisionObject3D", true, false).is_empty()
	hub.free()
	if trails.size() != 1:
		return "Expected 1 ZoneTrail MultiMeshInstance3D on MoonHub, got %d." % trails.size()
	if count <= 0:
		return "Outer Moons hub drew a ZoneTrail with %d dashes." % count
	if collides:
		return "Outer Moons hub ZoneTrail has collision."
	return ""


func test_routes_reach_every_site_including_shelter_and_camp() -> String:
	if not Shuttle.OUTER_MOONS in ZoneTrailsOpen.MOONS:
		return "Shuttle.OUTER_MOONS is missing from ZoneTrailsOpen.MOONS."
	var sites: Dictionary = ZoneTrailsOpen.sites(Shuttle.OUTER_MOONS)
	if sites.has("Dock"):
		return "Dock is the way in and should not be a site."
	for required: String in ["Console", "Board", "Hatch", "Shop", "Can", "Balance", "Camp", "Shelter"]:
		if not sites.has(required):
			return "Outer Moons sites is missing %s." % required
	var shelter_target: Vector3 = sites["Shelter"]
	if shelter_target.z <= MoonHub.SHELTER_AT.z + MoonHub.SHELTER_HALF.y:
		return "Shelter target %s is not in front of the shelter's open side." % shelter_target
	var hub: Node3D = _hub()
	var found: Dictionary = ZoneTrailsOpen.survey(hub, Shuttle.OUTER_MOONS)
	var routes: Dictionary = ZoneTrailsOpen.routes(found, Shuttle.OUTER_MOONS)
	hub.free()
	var way_in: Vector2 = _flat(ZoneTrailsOpen.entrance(Shuttle.OUTER_MOONS))
	for site: String in sites:
		if not routes.has(site):
			return "Outer Moons: no route to %s." % site
		var route: Array = routes[site]
		if route.is_empty():
			return "Outer Moons: empty route to %s." % site
		if _flat(route[0]).distance_to(way_in) > 0.5:
			return "Outer Moons: route to %s does not start at the entrance." % site
		if _flat(route.back()).distance_to(_flat(sites[site])) > ZoneTrailsOpen.NEAR_SITE_M:
			return "Outer Moons: route to %s stops short." % site
	var shelter_route: Array = routes["Shelter"]
	var shelter_end: Vector2 = _flat(shelter_route.back())
	# survey() blocks a SITE_BLOCK_M square centered on sites["Shelter"], grown by BODY_M,
	# so the closest free routing cell in front of the opening sits within half-block + BODY_M + STEP_M.
	var max_shelter_dist: float = ZoneTrailsOpen.SITE_BLOCK_M * 0.5 + ZoneTrailsOpen.BODY_M + ZoneTrailsOpen.STEP_M
	if shelter_end.distance_to(_flat(shelter_target)) > max_shelter_dist:
		return "Outer Moons: route to Shelter ends too far from its open front (%s vs %s)." % [shelter_end, _flat(shelter_target)]
	if absf(shelter_end.x - MoonHub.SHELTER_AT.x) > MoonHub.SHELTER_HALF.x:
		return "Outer Moons: route to Shelter ends outside the side walls at %s." % shelter_end
	if shelter_end.y < MoonHub.SHELTER_AT.z + MoonHub.SHELTER_HALF.y:
		return "Outer Moons: route to Shelter does not end in front of the opening at %s." % shelter_end
	return ""


func test_moon_hub_builds_expected_site_parts() -> String:
	var expected: Dictionary = {
		"CanPlinth": "Can",
		"CanBody": "Can",
		"BalanceBench": "Balance",
		"ShopCounter": "Shop",
		"DepthHatch": "Hatch",
	}
	var hub: Node3D = _hub()
	var hub_inv: Transform3D = hub.global_transform.affine_inverse()
	var failure := ""
	for part_name: String in expected:
		var spot_name: String = expected[part_name]
		var part := hub.find_child(part_name, true, false) as Node3D
		if part == null:
			failure = "MoonHub is missing %s for site %s." % [part_name, spot_name]
			break
		var at: Vector2 = _flat((hub_inv * part.global_transform).origin)
		var spot: Vector2 = _flat(BeltHub.BELT_SPOTS[spot_name])
		if at.distance_to(spot) > 0.5:
			failure = "MoonHub part %s at %s is not near BeltHub.BELT_SPOTS[%s] (%s)." % [part_name, at, spot_name, spot]
			break
	hub.free()
	return failure


func test_no_dash_lies_inside_shelter_walls() -> String:
	var hub: Node3D = _hub()
	var walls: Array[Rect2] = _shelter_walls(hub)
	var found: Dictionary = ZoneTrailsOpen.survey(hub, Shuttle.OUTER_MOONS)
	var routes: Dictionary = ZoneTrailsOpen.routes(found, Shuttle.OUTER_MOONS)
	hub.free()
	if walls.size() != WALL_NAMES.size():
		return "Expected %d shelter walls, found %d." % [WALL_NAMES.size(), walls.size()]
	var blocks: Array = found["blocks"]
	for wall_index: int in walls.size():
		var wall: Rect2 = walls[wall_index]
		if not blocks.any(func(block: Rect2) -> bool: return block.intersects(wall)):
			return "Outer Moons survey did not register %s in blocks." % WALL_NAMES[wall_index]
	for site: String in routes:
		var route: Array = routes[site]
		for i: int in range(route.size() - 1):
			var a: Vector2 = _flat(route[i])
			var b: Vector2 = _flat(route[i + 1])
			var steps: int = maxi(1, ceili(a.distance_to(b) / 0.1))
			for step: int in range(steps + 1):
				var sample: Vector2 = a.lerp(b, float(step) / float(steps))
				for wall_index: int in walls.size():
					if walls[wall_index].has_point(sample):
						return "Outer Moons: route to %s crosses %s at %s." % [site, WALL_NAMES[wall_index], sample]
	for world_seed: int in SEEDS:
		var marks: Array[Dictionary] = ZoneTrailsOpen.markers(found, Shuttle.OUTER_MOONS, world_seed)
		if marks.is_empty():
			return "seed %d: Outer Moons produced no dashes." % world_seed
		for mark: Dictionary in marks:
			var at: Vector2 = _flat(mark["at"])
			var box: Rect2 = ZoneTrailsOpen.dash_rect(mark)
			for wall: Rect2 in walls:
				if wall.has_point(at) or wall.intersects(box):
					return "seed %d: a dash overlaps a shelter wall at %s." % [world_seed, at]
	return ""


func test_trail_has_guest_parity_and_works_across_seeds() -> String:
	var held_seed: int = GameState.world_seed
	var held_day: int = GameState.belt_weigh_day
	var held_camps: Array[String] = GameState.camps_open.duplicate()
	var built: Array = []
	for world_seed: int in [7, 7, 99]:
		GameState.world_seed = world_seed
		var guest_state: bool = built.size() == 1
		GameState.belt_weigh_day = GameClock.get_day_index() if guest_state else -1
		GameState.camps_open.clear()
		if guest_state:
			GameState.camps_open.append(Shuttle.OUTER_MOONS)
		var hub: Node3D = _hub()
		built.append(_trail_transforms(hub))
		hub.free()
	GameState.world_seed = held_seed
	GameState.belt_weigh_day = held_day
	GameState.camps_open.assign(held_camps)
	var host_trail: Array = built[0]
	var guest_trail: Array = built[1]
	var other_trail: Array = built[2]
	if host_trail.is_empty() or guest_trail.is_empty():
		return "Outer Moons trail was empty for seed 7."
	if host_trail[0] != host_trail.size() - 1:
		return "Outer Moons trail drew %d dashes but planned %d." % [host_trail[0], host_trail.size() - 1]
	if host_trail != guest_trail:
		return "Outer Moons trail differs between host and guest for seed 7."
	if other_trail.is_empty():
		return "Outer Moons trail was not drawn for a different seed (99)."
	if host_trail == other_trail:
		return "Outer Moons trail ignored the world seed."
	return ""
