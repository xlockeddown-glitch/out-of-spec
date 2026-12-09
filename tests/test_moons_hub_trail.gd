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
	for wall_name: String in WALL_NAMES:
		var wall := hub.get_node_or_null(wall_name) as MeshInstance3D
		if wall != null and wall.mesh != null:
			var box: AABB = wall.transform * wall.mesh.get_aabb()
			out.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	return out


func _placed(found: Dictionary, marks: Array[Dictionary]) -> Array[Vector3]:
	var flats: Array = found["flats"]
	var out: Array[Vector3] = []
	for placed: Transform3D in ZoneTrail.transforms(marks, func(at: Vector2) -> float: return ZoneTrailsOpen.height_at(flats, at)):
		out.append(placed.origin)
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
	return ""


func test_no_dash_lies_inside_shelter_walls() -> String:
	var hub: Node3D = _hub()
	var walls: Array[Rect2] = _shelter_walls(hub)
	var found: Dictionary = ZoneTrailsOpen.survey(hub, Shuttle.OUTER_MOONS)
	hub.free()
	if walls.size() != WALL_NAMES.size():
		return "Expected %d shelter walls, found %d." % [WALL_NAMES.size(), walls.size()]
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
	var seen: Array[PackedByteArray] = []
	var counts: Array[int] = []
	for world_seed: int in [7, 7, 99]:
		GameState.world_seed = world_seed
		var guest_state: bool = seen.size() == 1
		GameState.belt_weigh_day = GameClock.get_day_index() if guest_state else -1
		GameState.camps_open.clear()
		if guest_state:
			GameState.camps_open.append(Shuttle.OUTER_MOONS)
		var hub: Node3D = _hub()
		var drawn := hub.get_node_or_null("ZoneTrail") as MultiMeshInstance3D
		var count: int = drawn.multimesh.instance_count if drawn != null and drawn.multimesh != null else 0
		var found: Dictionary = ZoneTrailsOpen.survey(hub, Shuttle.OUTER_MOONS)
		var marks: Array[Dictionary] = ZoneTrailsOpen.markers(found, Shuttle.OUTER_MOONS, world_seed)
		counts.append(count)
		seen.append(var_to_bytes([count, marks, _placed(found, marks)]))
		hub.free()
	GameState.world_seed = held_seed
	GameState.belt_weigh_day = held_day
	GameState.camps_open.assign(held_camps)
	if counts[0] <= 0 or counts[1] <= 0:
		return "Outer Moons trail was empty for seed 7."
	if seen[0] != seen[1]:
		return "Outer Moons trail differs between two builds with the same seed (host/guest parity)."
	if counts[2] <= 0:
		return "Outer Moons trail was not drawn for a different seed (99)."
	if seen[0] == seen[2]:
		return "Outer Moons trail ignored the world seed."
	return ""
