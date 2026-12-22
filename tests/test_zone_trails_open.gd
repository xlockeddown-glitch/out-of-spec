extends RefCounted
## Slice 211: zone trails in the open zones. The far sites' grid trails share test_zone_trails.gd's
## checks (they are in ZoneTrails.ZONES); here are their decor and sites, and the moon hub decks.

const SEEDS: Array[int] = [0, 7, 99, 424242]
const FAR_SITES: Array[String] = ["valles_marineris", "olympus_caves", "polar_caps"]
const SCENES: Dictionary = {
	"phobos": "res://scenes/phobos_hub.tscn",
	"deimos": "res://scenes/deimos_hub.tscn",
	"asteroid_belt": "res://scenes/belt_hub.tscn",
	"outer_moons": "res://scenes/moon_hub.tscn",
}


func _hub(moon: String) -> Node3D:
	var hub: Node3D = (load(SCENES[moon]) as PackedScene).instantiate() as Node3D
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	return hub


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func test_far_sites_trail_reaches_sites_and_keeps_off_decor() -> String:
	return _far_sites_trail_reaches_sites_and_keeps_off_decor()


func _far_sites_trail_reaches_sites_and_keeps_off_decor() -> String:
	for world_seed: int in SEEDS:
		for zone: String in FAR_SITES:
			for depth: int in range(0, ZoneDepth.max_depth_of(zone) + 1):
				var data: Dictionary = ZoneTrails.layout_of(zone, depth, world_seed, 1)
				var grid: PackedStringArray = ZoneTrails.grid_of(zone, depth, data, world_seed)
				var open: PackedStringArray = ZoneTrails.open_grid(zone, depth, data, grid, world_seed)
				var tree: Dictionary = ZoneTrails.tree_of(zone, depth, data, grid, world_seed)
				var targets: Array[Vector2i] = ZoneTrails.target_cells(zone, depth, open, data, tree, world_seed)
				var where := "%s depth %d seed %d" % [zone, depth, world_seed]
				for site: Vector2i in ZoneTrails.site_cells(zone, depth, world_seed):
					if not site in targets:
						return "%s: site %s has no trail." % [where, site]
				if ZoneTrails.has_way_down(zone, depth) and not ZoneDepth.hatch_cell_for(depth, zone, world_seed) in targets:
					return "%s: no trail to the way down." % where
				if depth > 0:
					for room: Rect2i in data["rooms"]:
						if not targets.any(func(cell: Vector2i) -> bool: return room.has_point(cell)):
							return "%s: a chamber has no trail." % where
				var blocks: Array[Rect2] = ZoneTrails.decor_footprints(zone, depth, data, grid, world_seed)
				for mark: Dictionary in ZoneTrails.markers(zone, depth, world_seed, 1):
					var at: Vector3 = mark["at"]
					if not ZoneTrails.is_floor(grid, ZoneTrails.cell_at(grid, at)):
						return "%s: a dash is off the floor." % where
					for block: Rect2 in blocks:
						if block.has_point(_flat(at)):
							return "%s: a dash runs through decor at %s." % [where, at]
	return ""


func test_moon_trails_reach_every_site_and_miss_solid_things() -> String:
	for moon: String in ZoneTrailsOpen.MOONS:
		var hub: Node3D = _hub(moon)
		var found: Dictionary = ZoneTrailsOpen.survey(hub, moon)
		var routes: Dictionary = ZoneTrailsOpen.routes(found, moon)
		var solids: Array[Rect2] = _solids(hub)
		var drawn := hub.get_node_or_null("ZoneTrail") as MultiMeshInstance3D
		var drawn_count: int = drawn.multimesh.instance_count if drawn != null else 0
		var planned: int = ZoneTrailsOpen.markers(found, moon, GameState.world_seed).size()
		var trails: int = hub.find_children("ZoneTrail*", "MultiMeshInstance3D", false, false).size()
		var collides: bool = drawn != null and not drawn.find_children("*", "CollisionObject3D", true, false).is_empty()
		hub.free()
		if trails != 1 or collides or drawn_count != planned:
			return "%s: the hub drew %d trails, %d of %d dashes (collision %s)." % [moon, trails, drawn_count, planned, collides]
		if solids.size() < 4:
			return "%s: the test found too few solid bodies." % moon
		for site: String in ZoneTrailsOpen.sites(moon):
			if not routes.has(site):
				return "%s: no route to %s." % [moon, site]
			var route: Array = routes[site]
			if _flat(route[0]).distance_to(_flat(ZoneTrailsOpen.entrance(moon))) > 0.5:
				return "%s: the route to %s does not start at the way in." % [moon, site]
			if _flat(route.back()).distance_to(_flat(ZoneTrailsOpen.sites(moon)[site])) > ZoneTrailsOpen.NEAR_SITE_M:
				return "%s: the route to %s stops short." % [moon, site]
		for world_seed: int in SEEDS:
			var marks: Array[Dictionary] = ZoneTrailsOpen.markers(found, moon, world_seed)
			if marks.size() < 10:
				return "%s: only %d dashes." % [moon, marks.size()]
			for mark: Dictionary in marks:
				var at: Vector2 = _flat(mark["at"])
				for solid: Rect2 in solids:
					if solid.grow(0.2).has_point(at):
						return "%s: a dash is inside a solid body at %s." % [moon, at]
				for crater: Vector3 in ZoneTrailsOpen.craters(moon):
					if at.distance_to(Vector2(crater.x, crater.y)) < crater.z:
						return "%s: a dash is in a crater at %s." % [moon, at]
				for prop: Dictionary in ZoneScatter.zone_props(moon, 0, world_seed, 0):
					if at.distance_to(_flat(ZoneScatter.world_position(prop, ZoneScatter.MOON_GRID_SIZE))) < ZoneTrail.SMALL_CLEAR_M - 0.001:
						return "%s: scatter sits on the trail at %s." % [moon, at]
		if drawn_count < 10:
			return "%s: the hub drew no trail." % moon
	return ""


## The flat footprints of every collision box and cylinder standing on the deck.
func _solids(root: Node3D) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for node: Node in root.find_children("*", "CollisionShape3D", true, false):
		if not node.get_parent() is StaticBody3D or node.get_parent().name == &"Deck":
			continue
		var to_root := Transform3D.IDENTITY
		var step: Node = node
		while step != root:
			if step is Node3D:
				to_root = (step as Node3D).transform * to_root
			step = step.get_parent()
		var shape: Shape3D = (node as CollisionShape3D).shape
		var size := Vector3.ZERO
		if shape is BoxShape3D:
			size = (shape as BoxShape3D).size
		elif shape is CylinderShape3D:
			var radius: float = (shape as CylinderShape3D).radius
			size = Vector3(radius * 2.0, (shape as CylinderShape3D).height, radius * 2.0)
		var box: AABB = to_root * AABB(-size * 0.5, size)
		if size != Vector3.ZERO and box.position.y < ZoneTrailsOpen.HEAD_M and box.end.y > ZoneTrailsOpen.FLAT_TOP_M:
			out.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	return out


## Where the built hub actually drew its dashes (headless MultiMeshes do not give their transforms back,
## so the trail node keeps them in PLACED_META). The hub must still be alive.
func _placed(hub: Node3D) -> Array[Vector3]:
	var trail := hub.get_node("ZoneTrail") as MultiMeshInstance3D
	assert(trail.has_meta(ZoneTrail.PLACED_META), "the trail node must keep PLACED_META")
	var list: Array = trail.get_meta(ZoneTrail.PLACED_META, [])
	assert(list.size() == trail.multimesh.instance_count, "PLACED_META must match the instance count")
	var out: Array[Vector3] = []
	for placed: Transform3D in list:
		out.append(placed.origin)
	return out


func test_moon_trail_is_seeded_and_the_same_for_a_guest() -> String:
	var held_farm: int = GameState.world_seed
	var held_day: int = GameState.belt_weigh_day
	var held_cache: Dictionary = GameState.deimos_cache
	var held_camps: Array[String] = GameState.camps_open.duplicate()
	var problem := ""
	for moon: String in ZoneTrailsOpen.MOONS:
		var seen: Array[PackedByteArray] = []
		for world_seed: int in [7, 7, 99]:
			GameState.world_seed = world_seed
			# The second build stands in for a guest's screen, with other runtime state:
			# the cache opened, the camp pitched, the day's sample weighed.
			var other: bool = seen.size() == 1
			GameState.belt_weigh_day = GameClock.get_day_index() if other else -1
			var cache: Dictionary = { "day": GameClock.get_day_index(), "opened": true }
			GameState.deimos_cache = cache if other else {}
			GameState.camps_open.clear()
			if other:
				GameState.camps_open.append(moon)
			var hub: Node3D = _hub(moon)
			var count: int = (hub.get_node("ZoneTrail") as MultiMeshInstance3D).multimesh.instance_count
			var found: Dictionary = ZoneTrailsOpen.survey(hub, moon)
			var marks: Array[Dictionary] = ZoneTrailsOpen.markers(found, moon, world_seed)
			seen.append(var_to_bytes([count, marks, _placed(hub)]))
			hub.free()
		if seen[0] != seen[1]:
			problem = "%s: host and guest trails differ." % moon
		elif seen[0] == seen[2]:
			problem = "%s: the trail ignores the seed." % moon
	GameState.world_seed = held_farm
	GameState.belt_weigh_day = held_day
	GameState.deimos_cache = held_cache
	GameState.camps_open.assign(held_camps)
	return problem


func test_survey_reads_nothing_inside_a_site() -> String:
	var root := Node3D.new()
	var before: Dictionary = ZoneTrailsOpen.survey(root, Shuttle.DEIMOS)
	var at: Vector3 = DeimosHub.DEIMOS_SPOTS["Cache"]
	# A flat pad, and a standing lid well off the site's middle.
	for entry: Array in [[Vector3(0.0, 0.05, 0.0), Vector3(3.0, 0.1, 3.0)], [Vector3(1.2, 1.0, -1.0), Vector3(0.8, 1.0, 0.8)]]:
		var mesh_node := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = entry[1]
		mesh_node.mesh = box
		mesh_node.position = at + (entry[0] as Vector3)
		root.add_child(mesh_node)
	var after: Dictionary = ZoneTrailsOpen.survey(root, Shuttle.DEIMOS)
	root.free()
	return "" if var_to_bytes(before) == var_to_bytes(after) else "A mesh inside a site changed the survey."


func test_a_thing_that_says_it_is_ground_is_read_from_its_word() -> String:
	var root := Node3D.new()
	var pad := Node3D.new()
	pad.position = Vector3(5.0, 0.2, -3.0)
	pad.set_meta(ZoneTrailsOpen.GROUND_META, { "radius": 4.0, "top": 0.1, "stands": [Vector3(3.0, 1.0, 0.5)] as Array[Vector3] })
	var tall := MeshInstance3D.new()
	tall.mesh = BoxMesh.new()
	pad.add_child(tall)
	var before: Dictionary = ZoneTrailsOpen.survey(root, Shuttle.PHOBOS)
	root.add_child(pad)
	var after: Dictionary = ZoneTrailsOpen.survey(root, Shuttle.PHOBOS)
	root.free()
	if after["blocks"] != before["blocks"]:
		return "A mesh inside it blocks the way."
	if (after["circles"] as Array).slice((before["circles"] as Array).size()) != [Vector3(8.0, -2.0, 0.5)]:
		return "What stands on it is walked round: %s" % [after["circles"]]
	var heights: Array = [Vector2(5.0, -3.0), Vector2(8.9, -3.0), Vector2(8.5, 0.5)].map(func(at: Vector2) -> float:
		return ZoneTrailsOpen.height_at(after["flats"], at))
	return "" if is_equal_approx(heights[0], 0.3) and is_equal_approx(heights[1], 0.3) and heights[2] == 0.0 else "Its floor is a disc at its own height: %s" % [heights]


func test_string_pulling_cuts_no_corner() -> String:
	var pinch: Dictionary = { Vector2i(1, 0): true, Vector2i(0, 1): true }
	var one: Dictionary = { Vector2i(1, 0): true }
	for case: Array in [[pinch, Vector2i(1, 1)], [one, Vector2i(1, 1)], [one, Vector2i(5, 1)]]:
		if ZoneTrailsOpen._clear_line(case[0], Vector2i.ZERO, case[1]):
			return "The line to %s cuts a blocked corner." % case[1]
	if not ZoneTrailsOpen._clear_line(one, Vector2i.ZERO, Vector2i(-4, -3)):
		return "A free line was refused."
	return ""


func test_a_disc_is_measured_in_world_space() -> String:
	var root := Node3D.new()
	var mesh_node := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.04
	mesh_node.mesh = disc
	mesh_node.scale = Vector3(3.0, 1.0, 3.0)
	mesh_node.position = Vector3(0.0, 0.03, 0.0)
	root.add_child(mesh_node)
	var found: Dictionary = ZoneTrailsOpen.survey(root, Shuttle.PHOBOS)
	root.free()
	if ZoneTrailsOpen.height_at(found["flats"], Vector2(2.5, 0.0)) <= 0.0:
		return "A scaled disc was measured unscaled."
	var bare := Node3D.new()
	var drawn: MultiMeshInstance3D = ZoneTrailsOpen.add(bare, "olympus_caves", 7)
	bare.free()
	if drawn != null:
		return "A place with no deck got a trail."
	return ""


func test_decor_between_cells_stops_the_step() -> String:
	var grid := PackedStringArray(["...."])
	var middle: float = (TunnelRock.at_in(grid, Vector2i(1, 0)).x + TunnelRock.at_in(grid, Vector2i(2, 0)).x) * 0.5
	var blocks: Array[Rect2] = [Rect2(middle - 0.3, -0.3, 0.6, 0.6)]
	var tree: Dictionary = ZoneTrails.tree_from(grid, Vector2i.ZERO, blocks)
	return "" if tree.has(Vector2i(1, 0)) and not tree.has(Vector2i(2, 0)) else "A step ran through decor between cells."


func test_moon_dashes_lie_on_the_flat_things_under_them() -> String:
	var flats: Array = [
		{ "rect": Rect2(-5.0, -5.0, 10.0, 10.0), "radius": 5.0, "top": 0.05 },
		{ "rect": Rect2(-1.0, -1.0, 2.0, 2.0), "radius": 0.0, "top": 0.1 },
	]
	var heights: Array = [ZoneTrailsOpen.height_at(flats, Vector2.ZERO), ZoneTrailsOpen.height_at(flats, Vector2(3.0, 0.0)),
			ZoneTrailsOpen.height_at(flats, Vector2(4.5, 4.5))]
	if heights != [0.1, 0.05, 0.0]:
		return "Ground heights are wrong: %s." % [heights]
	for moon: String in ZoneTrailsOpen.MOONS:
		var hub: Node3D = _hub(moon)
		var found: Dictionary = ZoneTrailsOpen.survey(hub, moon)
		var problem := ""
		var placed: Array[Vector3] = _placed(hub)
		if moon == BeltHub.BELT or moon == Shuttle.OUTER_MOONS:
			# Against the real mesh: dashes over the deck plate sit on its top, not the rock.
			var plate := hub.get_node("DeckPlate") as MeshInstance3D
			var plate_box: AABB = plate.transform * plate.mesh.get_aabb()
			var on_plate := 0
			for origin: Vector3 in placed:
				if Rect2(plate_box.position.x, plate_box.position.z, plate_box.size.x, plate_box.size.z).has_point(_flat(origin)):
					on_plate += 1
					if origin.y < plate_box.end.y + ZoneTrail.HEIGHT_M - 0.001:
						problem = "%s: a dash is under the deck plate at %s." % [moon, origin]
			if on_plate == 0:
				problem = "%s: no dash crosses the deck plate." % moon
		for origin: Vector3 in placed:
			var want: float = ZoneTrailsOpen.height_at(found["flats"], _flat(origin)) + ZoneTrail.HEIGHT_M
			if absf(origin.y - want) > 0.001:
				problem = "%s: a dash is off the ground at %s." % [moon, origin]
				break
		hub.free()
		if problem != "":
			return problem
	return ""


func test_no_clearance_is_safe() -> String:
	var route: Array = [[Vector3.ZERO, Vector3(12.0, 0.0, 0.0)]]
	var avoid: Array[Vector3] = [Vector3(6.0, 0.0, 0.0)]
	if ZoneTrail.plan(route, 5, avoid, 0.0).size() != ZoneTrail.plan(route, 5).size():
		return "A zero clearance dropped dashes."
	return ""


## Every trail drawn anywhere in the tree, found by its colour (a duplicate would be renamed).
func _drawn_trails() -> Array[Node]:
	var out: Array[Node] = []
	for node: Node in (Engine.get_main_loop() as SceneTree).root.find_children("*", "MultiMeshInstance3D", true, false):
		var multi: MultiMesh = (node as MultiMeshInstance3D).multimesh
		if multi == null or multi.mesh == null or multi.mesh.get_surface_count() == 0:
			continue
		var material := multi.mesh.surface_get_material(0) as StandardMaterial3D
		if material != null and material.albedo_color.is_equal_approx(ZoneTrail.COLOUR):
			out.append(node)
	return out


## Builds the scene as the game does, checks its one trail, and frees it.
func _visit(path: String, where: String) -> String:
	var scene: Node = (load(path) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var trails: Array[Node] = _drawn_trails()
	var problem := ""
	if trails.size() != 1:
		problem = "%s: %d trails." % [where, trails.size()]
	elif trails[0].name != &"ZoneTrail" or not trails[0].find_children("*", "CollisionObject3D", true, false).is_empty() \
			or trails[0].find_children("*", "CollisionShape3D", true, false).size() > 0:
		problem = "%s: the trail is misnamed or has collision." % where
	scene.free()
	if problem == "" and not _drawn_trails().is_empty():
		problem = "%s: a trail outlived its scene." % where
	return problem


func test_far_site_scenes_draw_one_trail_through_rebuilds() -> String:
	var held_zone: String = GameState.rover_zone
	var held_depth: int = GameState.rover_depth
	var held_local: Array = [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	var problem := ""
	for zone: String in FAR_SITES:
		# Hub, down, back up, and the hub again: each is the fresh scene a depth change swaps in.
		for depth: int in [0, 1, 1, 0, 0]:
			GameState.rover_zone = zone
			GameState.rover_depth = depth
			ZoneDepth.set_local(depth, ZoneTrails.layout_of(zone, depth, GameState.world_seed, GameClock.get_day_index()), zone)
			if problem == "":
				problem = _visit(SceneSwitcher.scene_for_zone(zone), "%s depth %d" % [zone, depth])
	GameState.rover_zone = held_zone
	GameState.rover_depth = held_depth
	ZoneDepth.local_depth = held_local[0]
	ZoneDepth.local_layout = held_local[1]
	ZoneDepth.local_zone = held_local[2]
	return problem


## The moon and belt decks never rebuild in place; coming back builds them anew.
func test_moon_scenes_draw_one_trail_on_re_entry() -> String:
	for moon: String in ZoneTrailsOpen.MOONS:
		for visit: int in 2:
			var problem: String = _visit(SCENES[moon], "%s visit %d" % [moon, visit])
			if problem != "":
				return problem
	return ""


func test_polar_footprints_come_from_the_builders() -> String:
	for world_seed: int in range(120):
		var grid: PackedStringArray = ZoneTrails.grid_of(PolarDepth.ZONE, 0, {}, world_seed)
		var blocks: Array[Rect2] = ZoneTrails.decor_footprints(PolarDepth.ZONE, 0, {}, grid, world_seed)
		if blocks.size() < 2 or blocks[0].size != PolarLook.SPIRE_FOOTPRINT_M or blocks.back().size != CampProps.FOOTPRINT_M:
			return "Seed %d: the trail's spire or camp footprint is not the builder's." % world_seed
	var root := Node3D.new()
	var spire: Node3D = PolarLook.add_spire(root, Vector3.ZERO, 3.0)
	var widest := 0.0
	for node: Node in spire.find_children("*", "MeshInstance3D", true, false):
		widest = maxf(widest, (node as MeshInstance3D).mesh.get_aabb().size.x)
	root.free()
	return "" if widest <= PolarLook.SPIRE_FOOTPRINT_M.x else "A spire is wider than its footprint."


func test_no_moon_dash_reaches_a_sites_ring() -> String:
	for moon: String in ZoneTrailsOpen.MOONS:
		var hub: Node3D = _hub(moon)
		var found: Dictionary = ZoneTrailsOpen.survey(hub, moon)
		hub.free()
		if (found["places"] as Array).size() != ZoneTrailsOpen.sites(moon).size():
			return "%s: a site has no ring." % moon
		for world_seed: int in SEEDS:
			var marks: Array[Dictionary] = ZoneTrailsOpen.markers(found, moon, world_seed)
			if marks.size() < 3:
				return "%s seed %d: the rings left only %d dashes." % [moon, world_seed, marks.size()]
			for mark: Dictionary in marks:
				var quad: PackedVector2Array = _dash_corners(mark)
				for place: Rect2 in found["places"]:
					var ring := PackedVector2Array([place.position, Vector2(place.end.x, place.position.y),
							place.end, Vector2(place.position.x, place.end.y)])
					if not Geometry2D.intersect_polygons(quad, ring).is_empty():
						return "%s seed %d: a dash reaches into a site's ring at %s." % [moon, world_seed, mark["at"]]
	return ""


## A circle by the way in keeps its own ground blocked; only the room kept round it is freed.
func test_the_start_clearing_keeps_a_circle_blocked() -> String:
	var way_in: Vector3 = ZoneTrailsOpen.entrance(Shuttle.PHOBOS)
	var start := Vector2i(roundi(way_in.x / ZoneTrailsOpen.STEP_M), roundi(way_in.z / ZoneTrailsOpen.STEP_M))
	var middle: Vector2 = Vector2(start + Vector2i(2, 0)) * ZoneTrailsOpen.STEP_M
	var found := {"blocks": [] as Array[Rect2], "circles": [Vector3(middle.x, middle.y, 0.3)] as Array[Vector3], "flats": []}
	var blocked: Dictionary = ZoneTrailsOpen.blocked_cells(found)
	var beside: Vector2i = start + Vector2i(2, 2)
	if not blocked.has(beside) or not blocked.has(start + Vector2i(2, 0)):
		return "Precondition: the circle does not block its cells."
	ZoneTrailsOpen._clear_start(blocked, found, start)
	if not blocked.has(start + Vector2i(2, 0)) or not blocked.has(start + Vector2i(3, 0)):
		return "The start clearing freed the circle itself."
	if blocked.has(beside):
		return "The start clearing kept the room round the circle."
	return ""


## The dash's four corners on the ground, from the transform it is drawn with (not dash_rect).
func _dash_corners(mark: Dictionary) -> PackedVector2Array:
	var list: Array[Dictionary] = [mark]
	var drawn: Transform3D = ZoneTrail.transforms(list)[0]
	var out := PackedVector2Array()
	for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		out.append(_flat(drawn * Vector3(corner.x, 0.0, corner.y)))
	return out


## Three walls and a narrow way out: the room kept round them would shut a one-cell start in.
func test_the_start_clearing_is_more_than_one_cell() -> String:
	var way_in: Vector3 = ZoneTrailsOpen.entrance(Shuttle.PHOBOS)
	var at := Vector2(way_in.x, way_in.z)
	var blocks: Array[Rect2] = []
	for wall: Rect2 in [Rect2(-1.0, -1.0, 2.0, 0.2), Rect2(-1.0, -1.0, 0.2, 2.0), Rect2(0.8, -1.0, 0.2, 2.0),
			Rect2(-1.0, 0.8, 0.4, 0.2), Rect2(0.6, 0.8, 0.4, 0.2)]:
		blocks.append(Rect2(wall.position + at, wall.size))
	var found := {"blocks": blocks, "circles": [] as Array[Vector3], "flats": []}
	var routes: Dictionary = ZoneTrailsOpen.routes(found, Shuttle.PHOBOS)
	if routes.size() != ZoneTrailsOpen.sites(Shuttle.PHOBOS).size():
		return "The walker is shut in at the way in (%d routes)." % routes.size()
	for route: Array in routes.values():
		for index: int in route.size() - 1:
			for step: int in 21:
				var point: Vector3 = (route[index] as Vector3).lerp(route[index + 1], step / 20.0)
				if blocks.any(func(block: Rect2) -> bool: return block.has_point(_flat(point))):
					return "A route walks through a thing by the way in."
	return ""
